import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink_engine/safelink_engine.dart';

// « Mes applis » (ADR 0024) : Android liste les applis installées
// (AppScanner.kt), le moteur juge (InstalledAppAnalyzer). Rien ne quitte
// le téléphone ; rien n'est enregistré.

/// Ce qu'Android a renvoyé : applis installées par l'utilisateur et
/// nombre d'applis du système.
@immutable
final class AppsInventory {
  /// Crée l'inventaire.
  const new({
    required this.apps,
    required this.systemApps,
    this.icons = const {},
  });

  /// Lit la réponse du canal Android ; `null` si elle est illisible.
  static AppsInventory? fromPlatform(Object? raw) {
    if (raw is! Map) return null;
    final list = raw['apps'];
    if (list is! List) return null;
    final apps = <InstalledAppFacts>[];
    final icons = <String, Uint8List>{};
    for (final item in list) {
      if (item is! Map) continue;
      final package = item['packageName'];
      if (package is! String || package.isEmpty) continue;
      String? text(String key) =>
          item[key] is String && (item[key] as String).trim().isNotEmpty
          ? (item[key] as String).trim()
          : null;
      Set<String> strings(String key) => {
        if (item[key] case final List<Object?> values)
          for (final v in values)
            if (v is String) v,
      };
      int? number(String key) => switch (item[key]) {
        final int n when n >= 0 => n,
        _ => null,
      };
      DateTime? date(String key) => switch (item[key]) {
        final int ms when ms > 0 => DateTime.fromMillisecondsSinceEpoch(ms),
        _ => null,
      };
      apps.add(
        InstalledAppFacts(
          packageName: package,
          label: text('label'),
          versionName: text('versionName'),
          versionCode: number('versionCode'),
          targetSdk: item['targetSdk'] is int ? item['targetSdk'] as int : null,
          minSdk: number('minSdk'),
          sizeBytes: number('size'),
          certificateSha256: text('certificateSha256'),
          previousCertificatesSha256: strings('previousCertificatesSha256'),
          certificateSubject: text('certificateSubject'),
          installer: text('installer'),
          initiator: text('initiator'),
          initiatorLabel: text('initiatorLabel'),
          grantedPermissions: strings('granted'),
          requestedPermissions: strings('requested'),
          accessibilityEnabled: item['accessibility'] == true,
          notificationListenerEnabled: item['notifications'] == true,
          deviceAdminActive: item['deviceAdmin'] == true,
          debugCertificate: item['debugCertificate'] == true,
          firstInstalled: date('firstInstalled'),
          lastUpdated: date('lastUpdated'),
        ),
      );
      if (item['icon'] case final Uint8List icon when icon.isNotEmpty) {
        icons[package] = icon;
      }
    }
    return AppsInventory(
      apps: apps,
      systemApps: raw['systemApps'] is int ? raw['systemApps'] as int : 0,
      icons: icons,
    );
  }

  /// Applis installées par l'utilisateur.
  final List<InstalledAppFacts> apps;

  /// Applis du système, non examinées.
  final int systemApps;

  /// Icônes (PNG) par identifiant.
  final Map<String, Uint8List> icons;
}

/// Accès à Android ; remplacé dans les tests.
abstract interface class AppsPlatform {
  /// Liste les applis installées ; `null` si Android a refusé.
  Future<AppsInventory?> scan();

  /// Ouvre la fiche Android de l'appli (désinstaller, autorisations).
  Future<bool> openApp(String packageName);

  /// Ouvre les réglages d'accessibilité.
  Future<bool> openAccessibility();

  /// Ouvre les réglages de sécurité (administrateurs du téléphone).
  Future<bool> openSecurity();
}

/// Accès par le canal `com.fasosoft.safelink/applis`.
final class PlatformApps implements AppsPlatform {
  /// Crée l'accès.
  new({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(name);

  /// Nom du canal.
  static const name = 'com.fasosoft.safelink/applis';

  final MethodChannel _channel;

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<AppsInventory?> scan() async =>
      AppsInventory.fromPlatform(await _call<Object?>('scan'));

  @override
  Future<bool> openApp(String packageName) async =>
      await _call<bool>('openApp', {'package': packageName}) ?? false;

  @override
  Future<bool> openAccessibility() async =>
      await _call<bool>('openAccessibility') ?? false;

  @override
  Future<bool> openSecurity() async =>
      await _call<bool>('openSecurity') ?? false;
}

/// Accès à Android pour « Mes applis ».
final appsPlatformProvider = Provider<AppsPlatform>((ref) => PlatformApps());

/// Rapport et icônes d'une vérification.
@immutable
final class AppsScan {
  /// Crée le résultat.
  const new({required this.report, this.icons = const {}});

  /// Rapport du moteur.
  final InstalledAppsReport report;

  /// Icônes par identifiant.
  final Map<String, Uint8List> icons;
}

/// Date de la vérification ; remplacée dans les tests.
final appsClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Vérification des applis installées : `null` tant qu'elle n'est pas
/// demandée ; gardée en mémoire jusqu'à la fermeture de l'appli.
final appsScanProvider =
    NotifierProvider<AppsScanController, AsyncValue<AppsScan>?>(
      AppsScanController.new,
    );

/// Lance la vérification et garde le dernier rapport.
class AppsScanController extends Notifier<AsyncValue<AppsScan>?> {
  @override
  AsyncValue<AppsScan>? build() => null;

  /// Liste et juge les applis.
  Future<void> scan() async {
    state = const AsyncLoading();
    final brands = ref.read(referenceBrandsProvider);
    final analyzer = InstalledAppAnalyzer(
      brandMatcher: brands == null
          ? null
          : BrandMatcher(registry: BrandRegistry(brands)),
    );
    final inventory = await ref.read(appsPlatformProvider).scan();
    if (!ref.mounted) return;
    if (inventory == null) {
      state = AsyncError(StateError('scan refusé'), StackTrace.current);
      return;
    }
    state = await AsyncValue.guard(
      () async => AppsScan(
        report: analyzer.report(
          inventory.apps,
          systemAppsSkipped: inventory.systemApps,
          scannedAt: ref.read(appsClockProvider)().toUtc(),
        ),
        icons: inventory.icons,
      ),
    );
  }
}
