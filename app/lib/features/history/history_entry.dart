import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Indice enregistré : code, gravité et explication, jamais l'extrait.
@immutable
final class StoredSignal {
  /// Crée un indice enregistré.
  const new(this.code, this.severity, this.reason);

  /// Indice relu depuis le stockage.
  factory fromJson(Map<String, Object?> json) => StoredSignal(
    json['code']! as String,
    Severity.values.byName(json['severity']! as String),
    json['reason']! as String,
  );

  /// Indice d'une analyse, sans son extrait.
  factory of(RiskSignal signal) =>
      StoredSignal(signal.code, signal.severity, signal.reason);

  /// Code stable de l'indice.
  final String code;

  /// Gravité.
  final Severity severity;

  /// Explication en français.
  final String reason;

  /// Forme JSON de l'indice.
  Map<String, Object?> toJson() => {
    'code': code,
    'severity': severity.name,
    'reason': reason,
  };

  @override
  bool operator ==(Object other) =>
      other is StoredSignal &&
      other.code == code &&
      other.severity == severity &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(code, severity, reason);
}

/// Lien repéré dans un message : domaine et verdict.
@immutable
final class StoredLink {
  /// Crée un lien enregistré.
  const new(this.domain, this.verdict);

  /// Lien relu depuis le stockage.
  factory fromJson(Map<String, Object?> json) => StoredLink(
    json['domain'] as String?,
    urlVerdictOf(json['verdict']! as String),
  );

  /// Domaine enregistré, ou `null` si l'adresse n'était pas analysable.
  final String? domain;

  /// Verdict du lien.
  final UrlVerdict verdict;

  /// Forme JSON du lien.
  Map<String, Object?> toJson() => {'domain': domain, 'verdict': verdict.code};

  @override
  bool operator ==(Object other) =>
      other is StoredLink && other.domain == domain && other.verdict == verdict;

  @override
  int get hashCode => Object.hash(domain, verdict);
}

/// Verdict de lien correspondant à [code].
UrlVerdict urlVerdictOf(String code) =>
    UrlVerdict.values.firstWhere((verdict) => verdict.code == code);

/// Verdict de message correspondant à [code].
MessageVerdict messageVerdictOf(String code) =>
    MessageVerdict.values.firstWhere((verdict) => verdict.code == code);

/// Nature d'une vérification enregistrée.
enum HistoryKind {
  /// Un lien.
  link,

  /// Un message (ou une capture lue) et ses liens.
  message,

  /// Les applis installées (« Mes applis »).
  apps;

  /// Nature d'une demande d'analyse.
  static HistoryKind of(AnalysisKind kind) => switch (kind) {
    AnalysisKind.link => link,
    AnalysisKind.message => message,
  };
}

/// Partie chiffrée d'une vérification : domaine, liens et raisons ; pour
/// « Mes applis », le résumé du rapport.
@immutable
final class HistoryDetails {
  /// Crée le détail.
  const new({
    required this.domain,
    required this.links,
    required this.signals,
    this.apps,
  });

  /// Détail relu depuis le stockage.
  factory decode(String source) {
    final json = jsonDecode(source) as Map<String, Object?>;
    return HistoryDetails(
      domain: json['domain'] as String?,
      links: [
        for (final link
            in (json['links']! as List).cast<Map<String, Object?>>())
          StoredLink.fromJson(link),
      ],
      signals: [
        for (final signal
            in (json['signals']! as List).cast<Map<String, Object?>>())
          StoredSignal.fromJson(signal),
      ],
      apps: switch (json['apps']) {
        final Map<String, Object?> apps => AppsSummary.fromJson(apps),
        _ => null,
      },
    );
  }

  /// Domaine enregistré du lien analysé (vérification d'un lien).
  final String? domain;

  /// Liens repérés (vérification d'un message).
  final List<StoredLink> links;

  /// Indices relevés, sans extraits.
  final List<StoredSignal> signals;

  /// Résumé d'une vérification des applis.
  final AppsSummary? apps;

  /// Tous les domaines cités, pour la recherche.
  Iterable<String> get domains => [
    ?domain,
    for (final link in links) ?link.domain,
    if (apps case final apps?) ...apps.names,
  ];

  /// Forme JSON du détail.
  String encode() => jsonEncode({
    'domain': domain,
    'links': [for (final link in links) link.toJson()],
    'signals': [for (final signal in signals) signal.toJson()],
    if (apps case final apps?) 'apps': apps.toJson(),
  });

  @override
  bool operator ==(Object other) =>
      other is HistoryDetails &&
      other.domain == domain &&
      listEquals(other.links, links) &&
      listEquals(other.signals, signals) &&
      other.apps == apps;

  @override
  int get hashCode =>
      Object.hash(domain, Object.hashAll(links), Object.hashAll(signals), apps);
}

/// Vérification enregistrée.
///
/// En clair : nature, niveau, verdict, date, version des règles et codes des
/// indices. Chiffrés : le [details] (domaine, liens, raisons) et, seulement
/// sur demande explicite, le contenu complet [content] (lien ou texte).
@immutable
final class HistoryEntry {
  /// Crée une vérification.
  const new({
    required this.id,
    required this.kind,
    required this.level,
    required this.verdictCode,
    required this.analyzedAt,
    required this.rulesVersion,
    required this.signalCodes,
    required this.details,
    this.content,
  });

  /// Vérification minimale tirée d'un résultat, sans contenu complet.
  factory fromOutcome(String id, AnalysisOutcome outcome) {
    switch (outcome) {
      case LinkOutcome(:final result):
        final technical = result.technicalDetails;
        return HistoryEntry(
          id: id,
          kind: HistoryKind.link,
          level: outcome.level,
          verdictCode: result.verdict.code,
          analyzedAt: result.analyzedAt,
          rulesVersion: result.rulesVersion,
          signalCodes: [for (final s in result.signals) s.code],
          details: HistoryDetails(
            domain: technical?.registrableDomain ?? technical?.host,
            links: const [],
            signals: [for (final s in result.signals) StoredSignal.of(s)],
          ),
        );
      case MessageOutcome(:final result):
        final message = result.message;
        return HistoryEntry(
          id: id,
          kind: HistoryKind.message,
          level: outcome.level,
          verdictCode: message.verdict.code,
          analyzedAt: result.analyzedAt,
          rulesVersion: message.rulesVersion,
          signalCodes: [for (final s in message.signals) s.code],
          details: HistoryDetails(
            domain: null,
            links: [
              for (final link in result.links)
                StoredLink(
                  link.result.technicalDetails?.registrableDomain ??
                      link.result.technicalDetails?.host,
                  link.result.verdict,
                ),
            ],
            signals: [for (final s in message.signals) StoredSignal.of(s)],
          ),
        );
    }
  }

  /// Identifiant aléatoire.
  final String id;

  /// Lien, message ou applis.
  final HistoryKind kind;

  /// Niveau de synthèse (le plus sévère pour un message et ses liens).
  final RiskLevel level;

  /// Code du verdict du lien ou du texte du message.
  final String verdictCode;

  /// Moment de l'analyse, en UTC.
  final DateTime analyzedAt;

  /// Version des règles appliquées.
  final String rulesVersion;

  /// Codes des indices relevés.
  final List<String> signalCodes;

  /// Détail déchiffré ; `null` s'il ne peut plus être déchiffré.
  final HistoryDetails? details;

  /// Lien complet ou texte du message, conservé seulement sur demande ;
  /// pour « Mes applis », le rapport complet de la dernière vérification.
  final String? content;

  /// Vrai si le détail ne peut plus être déchiffré.
  bool get isUnreadable => details == null;

  /// Copie avec un autre contenu complet.
  HistoryEntry withContent(String? content) => HistoryEntry(
    id: id,
    kind: kind,
    level: level,
    verdictCode: verdictCode,
    analyzedAt: analyzedAt,
    rulesVersion: rulesVersion,
    signalCodes: signalCodes,
    details: details,
    content: content,
  );

  @override
  bool operator ==(Object other) =>
      other is HistoryEntry &&
      other.id == id &&
      other.kind == kind &&
      other.level == level &&
      other.verdictCode == verdictCode &&
      other.analyzedAt == analyzedAt &&
      other.rulesVersion == rulesVersion &&
      listEquals(other.signalCodes, signalCodes) &&
      other.details == details &&
      other.content == content;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    level,
    verdictCode,
    analyzedAt,
    rulesVersion,
    Object.hashAll(signalCodes),
    details,
    content,
  );

  /// Ni domaine ni contenu : ils peuvent être privés.
  @override
  String toString() => 'HistoryEntry($id, ${kind.name}, $verdictCode)';
}

/// Appli signalée dans une vérification des applis.
@immutable
final class StoredApp {
  /// Crée l'appli enregistrée.
  const new({
    required this.packageName,
    required this.verdict,
    this.label,
    this.codes = const [],
  });

  /// Appli relue depuis le stockage.
  factory fromJson(Map<String, Object?> json) => StoredApp(
    packageName: json['package']! as String,
    label: json['label'] as String?,
    verdict: InstalledAppVerdict.values.firstWhere(
      (v) => v.code == json['verdict'],
      orElse: () => InstalledAppVerdict.toCheck,
    ),
    codes: [...(json['codes'] as List? ?? const []).cast<String>()],
  );

  /// Identifiant Android.
  final String packageName;

  /// Nom affiché.
  final String? label;

  /// Verdict de l'appli.
  final InstalledAppVerdict verdict;

  /// Codes des indices relevés.
  final List<String> codes;

  /// Nom à montrer : le nom de l'appli, ou son identifiant.
  String get name => label ?? packageName;

  /// Forme JSON.
  Map<String, Object?> toJson() => {
    'package': packageName,
    'label': label,
    'verdict': verdict.code,
    'codes': codes,
  };

  @override
  bool operator ==(Object other) =>
      other is StoredApp &&
      other.packageName == packageName &&
      other.label == label &&
      other.verdict == verdict &&
      listEquals(other.codes, codes);

  @override
  int get hashCode =>
      Object.hash(packageName, label, verdict, Object.hashAll(codes));
}

/// Nature d'un changement entre deux vérifications des applis.
enum AppChangeKind {
  /// Appli installée depuis la vérification précédente.
  added,

  /// Appli désinstallée depuis.
  removed,

  /// Appli dont la signature a changé : elle a été remplacée par une
  /// autre copie (désinstallée puis réinstallée d'ailleurs).
  signature,
}

/// Changement entre deux vérifications des applis.
@immutable
final class AppChange {
  /// Crée le changement.
  const new(this.kind, this.packageName, {this.label});

  /// Changement relu depuis le stockage.
  factory fromJson(Map<String, Object?> json) => AppChange(
    AppChangeKind.values.byName(json['kind']! as String),
    json['package']! as String,
    label: json['label'] as String?,
  );

  /// Nature du changement.
  final AppChangeKind kind;

  /// Identifiant Android.
  final String packageName;

  /// Nom affiché.
  final String? label;

  /// Nom à montrer.
  String get name => label ?? packageName;

  /// Forme JSON.
  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'package': packageName,
    'label': label,
  };

  @override
  bool operator ==(Object other) =>
      other is AppChange &&
      other.kind == kind &&
      other.packageName == packageName &&
      other.label == label;

  @override
  int get hashCode => Object.hash(kind, packageName, label);
}

/// Changements depuis la vérification précédente des applis.
@immutable
final class AppsChanges {
  /// Crée les changements.
  const new({required this.since, this.changes = const [], this.updated = 0});

  /// Changements relus depuis le stockage.
  factory fromJson(Map<String, Object?> json) => AppsChanges(
    since: DateTime.fromMillisecondsSinceEpoch(
      json['since']! as int,
      isUtc: true,
    ),
    changes: [
      for (final c in (json['changes'] as List? ?? const []))
        AppChange.fromJson((c as Map).cast<String, Object?>()),
    ],
    updated: json['updated'] as int? ?? 0,
  );

  /// Compare deux listes d'applis : installées, désinstallées, signature
  /// changée (sans rotation de clé déclarée), mises à jour (comptées).
  factory between(
    List<InstalledAppFacts> previous,
    List<InstalledAppFacts> current, {
    required DateTime since,
  }) {
    final before = {for (final app in previous) app.packageName: app};
    final now = {for (final app in current) app.packageName: app};
    final changes = <AppChange>[];
    var updated = 0;
    for (final app in current) {
      final old = before[app.packageName];
      if (old == null) {
        changes.add(
          AppChange(AppChangeKind.added, app.packageName, label: app.label),
        );
        continue;
      }
      final was = old.certificateSha256;
      final cert = app.certificateSha256;
      if (was != null &&
          cert != null &&
          was != cert &&
          !app.previousCertificatesSha256.contains(was)) {
        changes.add(
          AppChange(AppChangeKind.signature, app.packageName, label: app.label),
        );
      } else if (old.versionCode != app.versionCode ||
          old.versionName != app.versionName) {
        updated++;
      }
    }
    for (final app in previous) {
      if (!now.containsKey(app.packageName)) {
        changes.add(
          AppChange(AppChangeKind.removed, app.packageName, label: app.label),
        );
      }
    }
    // Signature changée d'abord, puis installées, puis désinstallées.
    changes.sort((a, b) => _order(a.kind).compareTo(_order(b.kind)));
    return AppsChanges(since: since, changes: changes, updated: updated);
  }

  static int _order(AppChangeKind kind) => switch (kind) {
    AppChangeKind.signature => 0,
    AppChangeKind.added => 1,
    AppChangeKind.removed => 2,
  };

  /// Date de la vérification précédente, en UTC.
  final DateTime since;

  /// Applis installées, désinstallées ou à la signature changée.
  final List<AppChange> changes;

  /// Nombre d'applis mises à jour.
  final int updated;

  /// Vrai si rien n'a changé, mises à jour comprises.
  bool get isEmpty => changes.isEmpty && updated == 0;

  /// Changements de la nature [kind].
  List<AppChange> of(AppChangeKind kind) => [
    for (final c in changes)
      if (c.kind == kind) c,
  ];

  /// Forme JSON.
  Map<String, Object?> toJson() => {
    'since': since.toUtc().millisecondsSinceEpoch,
    'changes': [for (final c in changes) c.toJson()],
    'updated': updated,
  };

  @override
  bool operator ==(Object other) =>
      other is AppsChanges &&
      other.since == since &&
      listEquals(other.changes, changes) &&
      other.updated == updated;

  @override
  int get hashCode => Object.hash(since, Object.hashAll(changes), updated);
}

/// Résumé chiffré d'une vérification des applis : nombre d'applis,
/// applis signalées et changements depuis la précédente.
@immutable
final class AppsSummary {
  /// Crée le résumé.
  const new({
    required this.checked,
    this.systemSkipped = 0,
    this.flagged = const [],
    this.changes,
  });

  /// Résumé relu depuis le stockage.
  factory fromJson(Map<String, Object?> json) => AppsSummary(
    checked: json['checked']! as int,
    systemSkipped: json['system'] as int? ?? 0,
    flagged: [
      for (final a in (json['flagged'] as List? ?? const []))
        StoredApp.fromJson((a as Map).cast<String, Object?>()),
    ],
    changes: switch (json['changes']) {
      final Map<Object?, Object?> c => AppsChanges.fromJson(
        c.cast<String, Object?>(),
      ),
      _ => null,
    },
  );

  /// Résumé d'un rapport, avec les changements [changes].
  factory ofReport(InstalledAppsReport report, {AppsChanges? changes}) =>
      AppsSummary(
        checked: report.results.length,
        systemSkipped: report.systemAppsSkipped,
        flagged: [
          for (final r in report.results)
            if (r.verdict != InstalledAppVerdict.nothingFound)
              StoredApp(
                packageName: r.facts.packageName,
                label: r.facts.label,
                verdict: r.verdict,
                codes: [for (final s in r.signals) s.code],
              ),
        ],
        changes: changes,
      );

  /// Applis vérifiées.
  final int checked;

  /// Applis du système, non examinées.
  final int systemSkipped;

  /// Applis signalées, les plus graves d'abord.
  final List<StoredApp> flagged;

  /// Changements depuis la vérification précédente ; `null` si c'était la
  /// première.
  final AppsChanges? changes;

  /// Noms et identifiants cités, pour la recherche.
  Iterable<String> get names => [
    for (final a in flagged) ...[a.packageName, ?a.label],
    if (changes case final c?)
      for (final a in c.changes) ...[a.packageName, ?a.label],
  ];

  /// Forme JSON.
  Map<String, Object?> toJson() => {
    'checked': checked,
    'system': systemSkipped,
    'flagged': [for (final a in flagged) a.toJson()],
    if (changes case final c?) 'changes': c.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is AppsSummary &&
      other.checked == checked &&
      other.systemSkipped == systemSkipped &&
      listEquals(other.flagged, flagged) &&
      other.changes == changes;

  @override
  int get hashCode =>
      Object.hash(checked, systemSkipped, Object.hashAll(flagged), changes);
}
