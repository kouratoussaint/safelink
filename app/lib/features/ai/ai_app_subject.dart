import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Description d'une appli pour l'audit approfondi (ADR 0028) : seulement ce
// que le téléphone sait de l'appli (nom, identifiant, origine, autorisations),
// jamais ce qu'elle contient ni ce que la personne en fait.

/// Nombre maximal d'autorisations décrites.
const _maxPermissions = 40;

/// Sujet de l'audit approfondi pour un fichier APK ; `null` pour un fichier
/// illisible ou pour SafeLink lui-même.
AiSubject? aiSubjectForApk(ApkAnalysisResult result) {
  final facts = result.facts;
  if (facts == null ||
      result.verdict == ApkVerdict.invalidApk ||
      result.verdict == ApkVerdict.officialSafeLinkApk) {
    return null;
  }
  final lines = [
    'Fichier APK reçu, examiné sans être installé.',
    if (_clean(facts.label) case final label?) 'Nom affiché : $label',
    'Identifiant : ${facts.packageName}',
    if (_clean(facts.fileName) case final file?) 'Nom du fichier : $file',
    if (_clean(facts.versionName) case final version?) 'Version : $version',
    if (facts.targetSdk case final sdk?) 'Version d’Android visée : API $sdk',
    if (facts.debugCertificate) 'Signée avec une clé de débogage.',
    if (facts.accessibilityService) 'Déclare un service d’accessibilité.',
    if (facts.notificationListener) 'Déclare un lecteur de notifications.',
    if (facts.deviceAdmin) 'Déclare un administrateur de l’appareil.',
    'Autorisations demandées : ${_permissions(facts.permissions)}',
  ];
  return AiSubject(
    type: 'appli',
    text: lines.join('\n'),
    level: result.level,
    reasons: _reasons(result.signals),
  );
}

/// Sujet de l'audit approfondi pour une appli installée ; `null` pour
/// SafeLink lui-même.
AiSubject? aiSubjectForInstalledApp(InstalledAppResult result) {
  if (result.signals.any(
    (s) => s.code == InstalledAppSignalCodes.safeLinkOfficial,
  )) {
    return null;
  }
  final app = result.facts;
  final origin = switch (app.source) {
    InstallSource.playStore => 'installée depuis Google Play',
    InstallSource.otherStore =>
      'installée depuis le magasin ${app.storeName ?? app.installer}',
    InstallSource.outsideStore => switch (_clean(app.initiatorLabel)) {
      final via? => 'installée depuis un fichier, via $via',
      null => 'installée depuis un fichier',
    },
  };
  final otherRequested = app.requestedPermissions.difference(
    app.grantedPermissions,
  );
  final lines = [
    'Appli installée sur le téléphone, $origin.',
    if (_clean(app.label) case final label?) 'Nom affiché : $label',
    'Identifiant : ${app.packageName}',
    if (_clean(app.versionName) case final version?) 'Version : $version',
    if (app.debugCertificate) 'Signée avec une clé de débogage.',
    if (app.accessibilityEnabled) 'Son accessibilité est activée.',
    if (app.notificationListenerEnabled) 'Elle lit les notifications (activé).',
    if (app.deviceAdminActive) 'Elle est administrateur du téléphone.',
    'Autorisations accordées : ${_permissions(app.grantedPermissions)}',
    if (otherRequested.isNotEmpty)
      'Autres autorisations demandées : ${_permissions(otherRequested)}',
  ];
  return AiSubject(
    type: 'appli',
    text: lines.join('\n'),
    level: result.verdict.level,
    reasons: _reasons(result.signals),
  );
}

String? _clean(String? value) {
  final trimmed = value?.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed.length > 120 ? trimmed.substring(0, 120) : trimmed;
}

/// Autorisations sans le préfixe Android, triées, limitées.
String _permissions(Set<String> permissions) {
  if (permissions.isEmpty) return 'aucune';
  const prefix = 'android.permission.';
  final names = [for (final p in permissions) p.replaceFirst(prefix, '')]
    ..sort();
  final shown = names.take(_maxPermissions).join(', ');
  return names.length > _maxPermissions
      ? '$shown (et ${names.length - _maxPermissions} autres)'
      : shown;
}

List<String> _reasons(List<RiskSignal> signals) => [
  for (final s in signals)
    if (s.severity.rank > Severity.info.rank && s.reason.length <= 160)
      s.reason,
];
