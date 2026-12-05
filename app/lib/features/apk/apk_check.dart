import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/history/monthly_stats.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Vérification d'un fichier APK reçu (issue #72) : Android lit sa
// description sans l'installer (ApkInspector.kt), le moteur juge
// (ApkAnalyzer). Rien ne quitte le téléphone.

/// Ce que le téléphone a pu lire d'un fichier.
@immutable
sealed class ApkInspection {
  const new({this.fileName});

  /// Nom du fichier, s'il est connu.
  final String? fileName;

  /// Lit la réponse du canal Android.
  static ApkInspection fromPlatform(Object? raw) {
    if (raw is! Map) return const ApkUnreadable();
    final fileName = raw['fileName'] is String
        ? raw['fileName'] as String
        : null;
    switch (raw['status']) {
      case 'tooLarge':
        return ApkTooLarge(fileName: fileName);
      case 'ok':
        final package = raw['packageName'];
        if (package is! String || package.isEmpty) {
          return ApkUnreadable(fileName: fileName);
        }
        String? text(String key) =>
            raw[key] is String && (raw[key] as String).trim().isNotEmpty
            ? raw[key] as String
            : null;
        int? number(String key) => raw[key] is int ? raw[key] as int : null;
        final permissions = raw['permissions'];
        final icon = raw['icon'];
        return ApkInspected(
          ApkFacts(
            packageName: package,
            label: text('label'),
            fileName: fileName,
            versionName: text('versionName'),
            targetSdk: number('targetSdk'),
            permissions: {
              if (permissions is List)
                for (final p in permissions)
                  if (p is String) p,
            },
            accessibilityService: raw['accessibility'] == true,
            notificationListener: raw['notifications'] == true,
            deviceAdmin: raw['deviceAdmin'] == true,
            certificateSha256: text('certificateSha256'),
            debugCertificate: raw['debugCertificate'] == true,
            sizeBytes: number('sizeBytes'),
          ),
          icon: icon is Uint8List && icon.isNotEmpty ? icon : null,
        );
      default:
        return ApkUnreadable(fileName: fileName);
    }
  }
}

/// Description lue.
final class ApkInspected extends ApkInspection {
  /// Crée la description.
  new(this.facts, {this.icon}) : super(fileName: facts.fileName);

  /// Description de l'appli.
  final ApkFacts facts;

  /// Icône de l'appli (PNG), si elle a pu être lue.
  final Uint8List? icon;
}

/// Pas une appli Android lisible.
final class ApkUnreadable extends ApkInspection {
  /// Crée l'état.
  const new({super.fileName});
}

/// Fichier trop gros pour être examiné.
final class ApkTooLarge extends ApkInspection {
  /// Crée l'état.
  const new({super.fileName});
}

/// Accès à Android pour les fichiers APK ; remplacé dans les tests.
abstract interface class ApkPlatform {
  /// Sélecteur de fichiers du système, limité aux APK : adresse choisie,
  /// ou `null` si l'utilisateur n'a rien choisi.
  Future<String?> pick();

  /// Lit la description de l'APK désigné par [uri], sans l'installer.
  Future<ApkInspection> inspect(String uri);
}

/// Accès par le canal `com.fasosoft.safelink/apk` de `MainActivity`.
final class PlatformApk implements ApkPlatform {
  /// Crée l'accès.
  new({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(name);

  /// Nom du canal.
  static const name = 'com.fasosoft.safelink/apk';

  final MethodChannel _channel;

  @override
  Future<String?> pick() async {
    try {
      return await _channel.invokeMethod<String>('pick');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<ApkInspection> inspect(String uri) async {
    try {
      return ApkInspection.fromPlatform(
        await _channel.invokeMethod<Object?>('inspect', {'uri': uri}),
      );
    } on PlatformException {
      return const ApkUnreadable();
    } on MissingPluginException {
      return const ApkUnreadable();
    }
  }
}

/// Accès à Android pour les APK.
final apkPlatformProvider = Provider<ApkPlatform>((ref) => PlatformApk());

/// Fichier APK à vérifier.
@immutable
final class ApkCheckRequest {
  /// Crée la demande.
  const new(this.uri);

  /// Adresse `content://` du fichier.
  final String uri;

  @override
  bool operator ==(Object other) =>
      other is ApkCheckRequest && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  // Jamais l'adresse dans les journaux.
  @override
  String toString() => 'ApkCheckRequest';
}

/// Issue d'une vérification.
@immutable
final class ApkCheckOutcome {
  /// Crée l'issue.
  const new({required this.inspection, required this.result});

  /// Ce que le téléphone a lu.
  final ApkInspection inspection;

  /// Verdict ; absent si le fichier est trop gros pour être examiné.
  final ApkAnalysisResult? result;
}

/// Lit puis juge l'APK demandé, avec les marques de référence reçues
/// (sinon celles embarquées) : une appli officielle publiée après la
/// version installée de SafeLink est connue.
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final apkCheckProvider = FutureProvider.autoDispose
    .family<ApkCheckOutcome, ApkCheckRequest>((ref, request) async {
      final brands = ref.read(referenceBrandsProvider);
      final analyzer = brands == null
          ? ApkAnalyzer()
          : ApkAnalyzer(
              brandMatcher: BrandMatcher(registry: BrandRegistry(brands)),
            );
      final inspection = await ref
          .watch(apkPlatformProvider)
          .inspect(request.uri);
      final result = switch (inspection) {
        ApkTooLarge() => null,
        ApkInspected(:final facts) => analyzer.analyze(
          facts,
          const AnalysisContext(),
        ),
        ApkUnreadable() => analyzer.analyze(null, const AnalysisContext()),
      };
      if (result != null) {
        // Bilan du mois : le même fichier n'est compté qu'une fois.
        await countCheck(ref, 'apk:${request.uri}', result.level);
      }
      return ApkCheckOutcome(inspection: inspection, result: result);
    }, retry: (_, _) => null);
