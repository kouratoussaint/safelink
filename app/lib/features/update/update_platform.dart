import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/data/reference_data.dart';

/// Erreur d'une mise à jour, avec un code stable et sans détail personnel.
final class UpdateException implements Exception {
  /// Crée une erreur.
  const new(this.code);

  /// `OFFLINE`, `NOT_FOUND`, `TOO_BIG`, `BAD_SIZE`, `BAD_CHECKSUM`,
  /// `BAD_APK`, `OTHER_SIGNER`, `CANCELLED`, `INSTALL_FAILED`…
  final String code;

  @override
  String toString() => 'UpdateException($code)';
}

/// APK téléchargé, tel qu'Android le lit.
@immutable
final class ApkIdentity {
  /// Décrit un APK.
  const new({
    required this.packageName,
    required this.versionName,
    required this.sameSigner,
  });

  /// Identifiant de l'appli.
  final String packageName;

  /// Version affichée.
  final String versionName;

  /// Vrai s'il est signé avec le même certificat que l'appli installée.
  final bool sameSigner;
}

/// Ce que fait Android pour une mise à jour (`AppUpdates.kt`).
abstract interface class UpdatePlatform {
  /// Architectures du téléphone, préférée d'abord.
  Future<List<String>> abis();

  /// Dossier des téléchargements, vidé.
  Future<String?> prepare();

  /// Lit l'APK [path] ; `null` s'il est illisible.
  Future<ApkIdentity?> inspect(String path);

  /// Vrai si SafeLink a le droit de demander une installation.
  Future<bool> canInstall();

  /// Ouvre le réglage « Installer des applis inconnues ».
  Future<bool> openInstallSettings();

  /// Confie l'APK [path] à l'installateur d'Android.
  Future<bool> install(String path);
}

/// Canal `com.fasosoft.safelink/maj`.
final class PlatformUpdates implements UpdatePlatform {
  static const _channel = MethodChannel('com.fasosoft.safelink/maj');

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<List<String>> abis() async => [
    for (final abi in await _call<List<Object?>>('abis') ?? const <Object?>[])
      if (abi is String) abi,
  ];

  @override
  Future<String?> prepare() async {
    final prepared = await _call<Map<Object?, Object?>>('prepare');
    return prepared?['dir'] as String?;
  }

  @override
  Future<ApkIdentity?> inspect(String path) async {
    final info = await _call<Map<Object?, Object?>>('inspect', {'path': path});
    if (info == null) return null;
    return ApkIdentity(
      packageName: info['packageName'] as String? ?? '',
      versionName: info['versionName'] as String? ?? '',
      sameSigner: info['sameSigner'] == true,
    );
  }

  @override
  Future<bool> canInstall() async => await _call<bool>('canInstall') ?? false;

  @override
  Future<bool> openInstallSettings() async =>
      await _call<bool>('openInstallSettings') ?? false;

  @override
  Future<bool> install(String path) async =>
      await _call<bool>('install', {'path': path}) ?? false;
}

/// Android, pour les mises à jour.
final updatePlatformProvider = Provider<UpdatePlatform>(
  (ref) => PlatformUpdates(),
);

/// Téléchargement d'un APK, avec la progression.
abstract interface class UpdateDownloader {
  /// Télécharge [url] dans [path] : exactement [size] octets, sinon
  /// [UpdateException]. [onProgress] reçoit les octets reçus ;
  /// [cancelled] interrompt le téléchargement.
  Future<void> download(
    Uri url,
    String path, {
    required int size,
    required void Function(int received) onProgress,
    required bool Function() cancelled,
  });
}

/// Téléchargement depuis la publication GitHub du projet, en suivant au
/// plus trois redirections vers les seuls hôtes de [dataBundleHosts].
final class IoUpdateDownloader implements UpdateDownloader {
  @override
  Future<void> download(
    Uri url,
    String path, {
    required int size,
    required void Function(int received) onProgress,
    required bool Function() cancelled,
  }) async {
    final client = HttpClient(context: dataSecurityContext())
      ..connectionTimeout = const Duration(seconds: 20)
      ..idleTimeout = const Duration(seconds: 20);
    final file = File(path);
    try {
      var uri = url;
      for (var hop = 0; ; hop++) {
        if (hop > 3) throw const UpdateException('TOO_MANY_REDIRECTS');
        if (uri.scheme != 'https' || !dataBundleHosts.contains(uri.host)) {
          throw const UpdateException('BAD_REDIRECT');
        }
        final request = await client.getUrl(uri)
          ..followRedirects = false;
        final response = await request.close().timeout(
          const Duration(seconds: 30),
        );
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (response.isRedirect && location != null) {
          await response.drain<void>();
          uri = uri.resolve(location);
          continue;
        }
        if (response.statusCode == 404) {
          await response.drain<void>();
          throw const UpdateException('NOT_FOUND');
        }
        if (response.statusCode != 200) {
          await response.drain<void>();
          throw UpdateException('HTTP_${response.statusCode}');
        }
        if (response.contentLength > 0 && response.contentLength != size) {
          await response.drain<void>();
          throw const UpdateException('BAD_SIZE');
        }
        final sink = file.openWrite();
        var received = 0;
        try {
          await for (final chunk in response.timeout(
            const Duration(seconds: 30),
          )) {
            if (cancelled()) throw const UpdateException('CANCELLED');
            received += chunk.length;
            if (received > size) throw const UpdateException('TOO_BIG');
            sink.add(chunk);
            onProgress(received);
          }
        } finally {
          await sink.close();
        }
        if (received != size) throw const UpdateException('BAD_SIZE');
        return;
      }
    } on UpdateException {
      await _delete(file);
      rethrow;
    } on TimeoutException {
      await _delete(file);
      throw const UpdateException('OFFLINE');
    } on IOException {
      await _delete(file);
      throw const UpdateException('OFFLINE');
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _delete(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // Effacé au prochain lancement.
    }
  }
}

/// Téléchargement des mises à jour.
final updateDownloaderProvider = Provider<UpdateDownloader>(
  (ref) => IoUpdateDownloader(),
);

/// Empreinte SHA-256 (hexadécimal) du fichier [path], calculée hors de
/// l'interface. La fermeture ne capture que le chemin (voir PR n° 68).
Future<String> sha256OfFile(String path) => Isolate.run(() => _hash(path));

Future<String> _hash(String path) async =>
    (await sha256.bind(File(path).openRead()).first).toString();

/// Calcul de l'empreinte d'un fichier téléchargé.
final updateHasherProvider = Provider<Future<String> Function(String path)>(
  (ref) => sha256OfFile,
);
