import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/history_store.dart';
import 'package:safelink/features/history/monthly_stats.dart';
import 'package:safelink_engine/safelink_engine.dart';

// « Mes applis » (ADR 0024) : Android liste les applis installées
// (AppScanner.kt), le moteur juge (InstalledAppAnalyzer). Rien ne quitte
// le téléphone. Si l'historique est activé, chaque vérification y est
// enregistrée, chiffrée (résumé et changements depuis la précédente), et
// la dernière garde son rapport complet pour être rouverte et comparée à
// la suivante (demande du porteur, 04/12/2026).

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
  const new({
    required this.report,
    this.icons = const {},
    this.changes,
    this.restored = false,
    this.saved = false,
  });

  /// Rapport du moteur.
  final InstalledAppsReport report;

  /// Icônes par identifiant.
  final Map<String, Uint8List> icons;

  /// Changements depuis la vérification précédente ; `null` s'il n'y en a
  /// pas eu.
  final AppsChanges? changes;

  /// Vrai si le rapport a été relu dans l'historique (pas une vérification
  /// faite maintenant).
  final bool restored;

  /// Vrai si le rapport est gardé dans l'historique.
  final bool saved;

  /// Copie gardée dans l'historique.
  AppsScan asSaved() => AppsScan(
    report: report,
    icons: icons,
    changes: changes,
    restored: restored,
    saved: true,
  );
}

/// Rapport complet d'une vérification, pour l'historique : les faits de
/// chaque appli (comme Android les donne) et leurs icônes.
String encodeAppsSnapshot(AppsScan scan) {
  final report = scan.report;
  return jsonEncode({
    'v': 1,
    'scannedAt': report.scannedAt.toUtc().millisecondsSinceEpoch,
    'systemApps': report.systemAppsSkipped,
    'apps': [
      for (final r in report.results)
        {
          'packageName': r.facts.packageName,
          'label': ?r.facts.label,
          'versionName': ?r.facts.versionName,
          'versionCode': ?r.facts.versionCode,
          'targetSdk': ?r.facts.targetSdk,
          'minSdk': ?r.facts.minSdk,
          'size': ?r.facts.sizeBytes,
          'certificateSha256': ?r.facts.certificateSha256,
          'previousCertificatesSha256': [...r.facts.previousCertificatesSha256],
          'certificateSubject': ?r.facts.certificateSubject,
          'installer': ?r.facts.installer,
          'initiator': ?r.facts.initiator,
          'initiatorLabel': ?r.facts.initiatorLabel,
          'granted': [...r.facts.grantedPermissions],
          'requested': [...r.facts.requestedPermissions],
          'accessibility': r.facts.accessibilityEnabled,
          'notifications': r.facts.notificationListenerEnabled,
          'deviceAdmin': r.facts.deviceAdminActive,
          'debugCertificate': r.facts.debugCertificate,
          'firstInstalled': ?r.facts.firstInstalled?.millisecondsSinceEpoch,
          'lastUpdated': ?r.facts.lastUpdated?.millisecondsSinceEpoch,
          if (scan.icons[r.facts.packageName] case final icon?)
            'icon': base64Encode(icon),
        },
    ],
  });
}

/// Rapport enregistré relu : applis, icônes et date ; `null` s'il est
/// illisible.
({AppsInventory inventory, DateTime scannedAt})? decodeAppsSnapshot(
  String source,
) {
  try {
    final json = jsonDecode(source) as Map<String, Object?>;
    final at = json['scannedAt'];
    final apps = json['apps'];
    if (at is! int || apps is! List) return null;
    final inventory = AppsInventory.fromPlatform({
      'systemApps': json['systemApps'],
      'apps': [
        for (final app in apps)
          if (app is Map)
            {
              ...app,
              if (app['icon'] case final String icon)
                'icon': base64Decode(icon),
            },
      ],
    });
    if (inventory == null) return null;
    return (
      inventory: inventory,
      scannedAt: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
    );
  } on FormatException {
    return null;
  } on Object {
    // Rapport enregistré d'une forme inattendue.
    return null;
  }
}

/// Date de la vérification ; remplacée dans les tests.
final appsClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Juge des applis, avec les marques de référence reçues.
InstalledAppAnalyzer _analyzer(Ref ref) {
  final brands = ref.read(referenceBrandsProvider);
  return InstalledAppAnalyzer(
    brandMatcher: brands == null
        ? null
        : BrandMatcher(registry: BrandRegistry(brands)),
  );
}

/// Dernière vérification des applis gardée dans l'historique, rejugée avec
/// les règles d'aujourd'hui ; `null` s'il n'y en a pas.
final storedAppsScanProvider = FutureProvider<AppsScan?>((ref) async {
  final entries = await ref.watch(historyProvider.future);
  return _latestStored(entries, _analyzer(ref));
});

AppsScan? _latestStored(
  List<HistoryEntry> entries,
  InstalledAppAnalyzer analyzer,
) {
  for (final entry in entries) {
    if (entry.kind != HistoryKind.apps) continue;
    final content = entry.content;
    if (content == null) continue;
    final snapshot = decodeAppsSnapshot(content);
    if (snapshot == null) return null;
    return AppsScan(
      report: analyzer.report(
        snapshot.inventory.apps,
        systemAppsSkipped: snapshot.inventory.systemApps,
        scannedAt: snapshot.scannedAt,
      ),
      icons: snapshot.inventory.icons,
      changes: entry.details?.apps?.changes,
      restored: true,
      saved: true,
    );
  }
  return null;
}

/// Vérification des applis installées : `null` tant qu'elle n'est pas
/// demandée ; gardée en mémoire jusqu'à la fermeture de l'appli, et dans
/// l'historique s'il est activé.
final appsScanProvider =
    NotifierProvider<AppsScanController, AsyncValue<AppsScan>?>(
      AppsScanController.new,
    );

/// Lance la vérification et garde le dernier rapport.
class AppsScanController extends Notifier<AsyncValue<AppsScan>?> {
  @override
  AsyncValue<AppsScan>? build() => null;

  /// Liste et juge les applis, puis compare à la vérification précédente
  /// et enregistre le rapport si l'historique est activé.
  ///
  /// « Vérification… » s'affiche dès l'appui : la vérification précédente
  /// est relue en même temps que la liste des applis, et un second appui
  /// pendant la vérification ne relance rien.
  Future<void> scan() async {
    if (state is AsyncLoading) return;
    final inMemory = state?.value;
    state = const AsyncLoading();
    final analyzer = _analyzer(ref);
    final previousFuture = inMemory != null
        ? Future.value(inMemory)
        : _stored();
    AppsInventory? inventory;
    try {
      inventory = await ref
          .read(appsPlatformProvider)
          .scan()
          .timeout(scanTimeout);
    } on TimeoutException {
      inventory = null;
    }
    final previous = await previousFuture;
    if (!ref.mounted) return;
    if (inventory == null) {
      state = AsyncError(StateError('scan refusé'), StackTrace.current);
      return;
    }
    final apps = inventory;
    final result = await AsyncValue.guard(() async {
      final report = analyzer.report(
        apps.apps,
        systemAppsSkipped: apps.systemApps,
        scannedAt: ref.read(appsClockProvider)().toUtc(),
      );
      return AppsScan(
        report: report,
        icons: apps.icons,
        changes: previous == null
            ? null
            : AppsChanges.between(
                [for (final r in previous.report.results) r.facts],
                apps.apps,
                since: previous.report.scannedAt,
              ),
      );
    });
    state = result;
    if (result case AsyncData(:final value)) {
      await countCheck(
        ref,
        'apps:${value.report.scannedAt.toIso8601String()}',
        value.report.worst.level,
      );
    }
    if (result case AsyncData(:final value)
        when ref.read(historyChoiceProvider) == HistoryChoice.enabled) {
      await _save(value);
    }
  }

  /// Durée maximale de la lecture des applis par Android : au-delà, un
  /// message propose de réessayer au lieu d'une attente sans fin.
  static const scanTimeout = Duration(seconds: 90);

  /// Dernière vérification gardée dans l'historique ; `null` si elle
  /// manque, est illisible ou tarde (la comparaison est alors sautée).
  Future<AppsScan?> _stored() async {
    try {
      return await ref
          .read(storedAppsScanProvider.future)
          .timeout(const Duration(seconds: 10));
    } on Object {
      return null;
    }
  }

  /// Garde le rapport affiché dans l'historique (qui vient d'être activé).
  Future<void> keep() async {
    if (state case AsyncData(:final value) when !value.saved) {
      await _save(value);
    }
  }

  /// Enregistre [scan] ; seule cette dernière vérification garde son
  /// rapport complet. Un échec laisse le rapport à l'écran.
  Future<void> _save(AppsScan scan) async {
    final report = scan.report;
    final history = ref.read(historyProvider.notifier);
    try {
      final before = await ref.read(historyProvider.future);
      final worst = report.worst;
      await history.add(
        HistoryEntry(
          id: newHistoryId(),
          kind: HistoryKind.apps,
          level: worst.level,
          verdictCode: worst.code,
          analyzedAt: report.scannedAt,
          rulesVersion: InstalledAppAnalyzer.rulesVersion,
          signalCodes: {
            for (final r in report.results)
              for (final s in r.signals) s.code,
          }.toList(),
          details: HistoryDetails(
            domain: null,
            links: const [],
            signals: const [],
            apps: AppsSummary.ofReport(report, changes: scan.changes),
          ),
          content: encodeAppsSnapshot(scan),
        ),
      );
      for (final old in before) {
        if (old.kind == HistoryKind.apps && old.content != null) {
          await history.setContent(old.id, null);
        }
      }
    } on Object {
      return;
    }
    if (!ref.mounted) return;
    if (state case AsyncData(:final value) when identical(value, scan)) {
      state = AsyncData(scan.asSaved());
    }
  }
}
