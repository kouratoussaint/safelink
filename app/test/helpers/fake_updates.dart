import 'dart:io';
import 'dart:typed_data';

import 'package:safelink/features/online/transports.dart';
import 'package:safelink/features/update/update_offer.dart';
import 'package:safelink/features/update/update_platform.dart';

/// Clé publique de test qui a signé `test/fixtures/maj/safelink-maj-dev.json`
/// (annonce dev, révision abc1234, APK arm64-v8a de 1 000 octets et
/// armeabi-v7a de 900 octets).
const testUpdateKey = 'AS3riWKAy70vmC3ZsIYIQcHRTXA5BQBrqFAokQ2aLUc=';

/// Empreinte annoncée de l'APK arm64-v8a de l'annonce de test.
const testArm64Sha256 =
    '75345725f5c64f429a9733fe61554251338c7dcfb5ab775c3cd25f8008254513';

/// Date du commit de l'annonce de test.
const testManifestCommitTime = 1796216325;

/// Annonce de test, telle que publiée.
Uint8List testManifestEnvelope() =>
    File('test/fixtures/maj/safelink-maj-dev.json').readAsBytesSync();

/// Version de développement installée, plus ancienne que l'annonce.
const olderDevBuild = InstalledBuild(
  channel: UpdateChannel.dev,
  revision: '1111111',
  commitTime: testManifestCommitTime - 3600,
);

/// Réponses de GitHub : l'annonce de mise à jour (via une redirection
/// vers le stockage, comme le vrai site), 404 pour le reste.
HttpReply githubWithManifest(Uri uri, {Uint8List? envelope}) {
  if (uri.path.endsWith('/releases/download/maj/safelink-maj-dev.json')) {
    return HttpReply(
      302,
      'text/html',
      Uint8List(0),
      location: 'https://release-assets.githubusercontent.com/maj-dev.json',
    );
  }
  if (uri.host == 'release-assets.githubusercontent.com') {
    return HttpReply(
      200,
      'application/octet-stream',
      envelope ?? testManifestEnvelope(),
    );
  }
  return HttpReply(404, 'text/html', Uint8List(0));
}

/// Android simulé pour les mises à jour.
final class FakeUpdatePlatform implements UpdatePlatform {
  new({
    this.phoneAbis = const ['arm64-v8a', 'armeabi-v7a'],
    this.packageName = 'com.fasosoft.safelink',
    this.sameSigner = true,
    this.allowed = true,
    this.starts = true,
  });

  final List<String> phoneAbis;
  final String packageName;
  final bool sameSigner;

  /// SafeLink a le droit de demander une installation.
  bool allowed;

  /// L'installateur d'Android s'ouvre.
  final bool starts;

  final installed = <String>[];
  int settingsOpened = 0;
  String? dir;

  @override
  Future<List<String>> abis() async => phoneAbis;

  @override
  Future<String?> prepare() async =>
      dir ??= Directory.systemTemp.createTempSync('maj').path;

  @override
  Future<ApkIdentity?> inspect(String path) async => ApkIdentity(
    packageName: packageName,
    versionName: '0.0.1',
    sameSigner: sameSigner,
  );

  @override
  Future<bool> canInstall() async => allowed;

  @override
  Future<bool> openInstallSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<bool> install(String path) async {
    installed.add(path);
    return starts;
  }
}

/// Téléchargement simulé : écrit le fichier en deux fois, ou échoue avec
/// [failure].
final class FakeUpdateDownloader implements UpdateDownloader {
  new({this.failure});

  final String? failure;
  final downloads = <Uri>[];

  @override
  Future<void> download(
    Uri url,
    String path, {
    required int size,
    required void Function(int received) onProgress,
    required bool Function() cancelled,
  }) async {
    downloads.add(url);
    if (failure case final code?) throw UpdateException(code);
    onProgress(size ~/ 2);
    if (cancelled()) throw const UpdateException('CANCELLED');
    File(path).writeAsBytesSync(Uint8List(size));
    onProgress(size);
  }
}
