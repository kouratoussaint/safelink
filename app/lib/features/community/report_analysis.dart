import 'package:flutter/foundation.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/ai/ai_masking.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/quick/quick_screen.dart' show mainReasons;
import 'package:safelink/features/results/sentence_readings.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Signalement complet (15/12/2026, demande du porteur) : ce que SafeLink a
// montré à la personne part avec son signalement, pour que l'équipe voie
// clairement ce qu'elle a trouvé suspect. Le serveur raccourcit et masque
// chaque texte ; rien de cette analyse n'est publié.

/// Raison montrée sous un résultat.
@immutable
final class AnalysisReason {
  const new({required this.title, this.detail, this.severity});

  final String title;
  final String? detail;

  /// `high`, `medium`, `low` ou `info`.
  final String? severity;

  Map<String, Object?> toJson() => {
    'title': title,
    'detail': ?detail,
    'severity': ?severity,
  };
}

/// Phrase suspecte et son sens.
@immutable
final class AnalysisPhrase {
  const new({required this.text, this.meaning, this.severity});

  final String text;
  final String? meaning;
  final String? severity;

  Map<String, Object?> toJson() => {
    'text': text,
    'meaning': ?meaning,
    'severity': ?severity,
  };
}

/// Lien trouvé (ou vraie destination d'un lien raccourci) et son résultat.
@immutable
final class AnalysisLink {
  const new({required this.url, this.level, this.summary});

  final String url;

  /// `danger`, `attention`, `uncertain` ou `nothing`.
  final String? level;
  final String? summary;

  Map<String, Object?> toJson() => {
    'url': url,
    'level': ?level,
    'summary': ?summary,
  };
}

/// Avis de l'IA SafeLink (« Audit approfondi »), s'il a été demandé.
@immutable
final class AnalysisAi {
  const new({
    this.level,
    this.summary,
    this.points = const [],
    this.advice = const [],
    this.at,
  });

  final String? level;
  final String? summary;
  final List<String> points;
  final List<String> advice;
  final DateTime? at;

  Map<String, Object?> toJson() => {
    'level': ?level,
    'summary': ?summary,
    'points': points,
    'advice': advice,
    'at': ?at?.toUtc().toIso8601String(),
  };
}

/// Analyse jointe à un signalement.
@immutable
final class ReportAnalysis {
  const new({
    this.at,
    this.version,
    this.level,
    this.summary,
    this.reasons = const [],
    this.phrases = const [],
    this.links = const [],
    this.ai,
  });

  /// Analyse montrée pour [outcome], avec l'avis de l'IA [ai] s'il a été
  /// reçu.
  factory fromOutcome(
    AnalysisOutcome outcome,
    AppLocalizations l10n, {
    AiAdviceReady? ai,
    String? version,
  }) {
    final List<RiskSignal> signals;
    final List<AnalysisPhrase> phrases;
    final List<AnalysisLink> links;
    final String summary;
    switch (outcome) {
      case LinkOutcome(:final result):
        signals = [
          ...result.signals,
          for (final d in outcome.destinations.values) ...d.signals,
        ];
        phrases = const [];
        links = [
          for (final d in outcome.destinations.values)
            if (d.url case final url?)
              AnalysisLink(
                url: '${url.host}${url.path}',
                level: levelCode(d.level),
                summary: VerdictPresentation.forUrl(d, l10n).simple,
              ),
        ];
        summary = VerdictPresentation.forUrl(result, l10n).simple;
      case MessageOutcome(:final result, :final document):
        final message = result.message;
        signals = [...?document?.signals, ...message.signals];
        phrases = [
          for (final r in visibleReadings(message).take(6))
            AnalysisPhrase(
              text: r.excerpt,
              meaning: sentenceMeaningText(r.meaning, l10n),
              severity: severityCode(r.severity),
            ),
        ];
        links = [
          for (final l in result.links)
            if (l.result.url case final url?)
              AnalysisLink(
                url: '${url.host}${url.path}',
                level: levelCode(l.result.level),
                summary: VerdictPresentation.forUrl(l.result, l10n).simple,
              ),
          for (final d in outcome.destinations.values)
            if (d.url case final url?)
              AnalysisLink(
                url: '${url.host}${url.path}',
                level: levelCode(d.level),
                summary: VerdictPresentation.forUrl(d, l10n).simple,
              ),
        ];
        summary = document != null
            ? VerdictPresentation.forDocument(document, l10n).simple
            : VerdictPresentation.forCombined(outcome.level, l10n).simple;
    }
    final advice = ai?.advice;
    return ReportAnalysis(
      at: outcome.analyzedAt,
      version: version,
      level: levelCode(outcome.level),
      summary: summary,
      reasons: [
        for (final s in mainReasons(signals, expert: false).take(12))
          AnalysisReason(
            title: _mask(s.reason),
            detail: switch (s.evidence) {
              final e? => _mask(e),
              null => null,
            },
            severity: severityCode(s.severity),
          ),
      ],
      phrases: phrases,
      links: links.take(5).toList(),
      ai: advice == null
          ? null
          : AnalysisAi(
              level: levelCode(advice.level),
              summary: switch (advice.summary) {
                final t? => _mask(t),
                null => null,
              },
              points: [for (final p in advice.points) _mask(p)],
              advice: [for (final a in advice.advice) _mask(a)],
              at: ai?.receivedAt,
            ),
    );
  }

  /// Numéros, codes et e-mails masqués, comme pour l'IA (le serveur masque
  /// aussi).
  static String _mask(String text) => maskForAi(text, maxLength: 600);

  /// Analyse relue (serveur) ; `null` si absente ou vide.
  static ReportAnalysis? fromJson(Object? json) {
    if (json is! Map) return null;
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    List<Map<Object?, Object?>> maps(Object? v) => [
      if (v is List)
        for (final e in v)
          if (e is Map) e,
    ];
    List<String> strings(Object? v) => [
      if (v is List)
        for (final e in v) ?text(e),
    ];
    final ai = json['ai'];
    final analysis = ReportAnalysis(
      at: date(json['at']),
      version: text(json['version']),
      level: text(json['level']),
      summary: text(json['summary']),
      reasons: [
        for (final r in maps(json['reasons']))
          if (text(r['title']) case final title?)
            AnalysisReason(
              title: title,
              detail: text(r['detail']),
              severity: text(r['severity']),
            ),
      ],
      phrases: [
        for (final p in maps(json['phrases']))
          if (text(p['text']) case final t?)
            AnalysisPhrase(
              text: t,
              meaning: text(p['meaning']),
              severity: text(p['severity']),
            ),
      ],
      links: [
        for (final l in maps(json['links']))
          if (text(l['url']) case final url?)
            AnalysisLink(
              url: url,
              level: text(l['level']),
              summary: text(l['summary']),
            ),
      ],
      ai: ai is Map
          ? AnalysisAi(
              level: text(ai['level']),
              summary: text(ai['summary']),
              points: strings(ai['points']),
              advice: strings(ai['advice']),
              at: date(ai['at']),
            )
          : null,
    );
    return analysis.isEmpty ? null : analysis;
  }

  /// Moment de l'analyse.
  final DateTime? at;

  /// Version de SafeLink qui l'a faite.
  final String? version;

  /// Résultat : `danger`, `attention`, `uncertain` ou `nothing`.
  final String? level;

  /// Phrase du résultat.
  final String? summary;
  final List<AnalysisReason> reasons;
  final List<AnalysisPhrase> phrases;
  final List<AnalysisLink> links;
  final AnalysisAi? ai;

  bool get isEmpty =>
      level == null &&
      summary == null &&
      reasons.isEmpty &&
      phrases.isEmpty &&
      links.isEmpty &&
      ai == null;

  /// Corps envoyé au serveur (`analyse`).
  Map<String, Object?> toJson() => {
    'v': 1,
    'at': ?at?.toUtc().toIso8601String(),
    'version': ?version,
    'level': ?level,
    'summary': ?summary,
    'reasons': [for (final r in reasons) r.toJson()],
    'phrases': [for (final p in phrases) p.toJson()],
    'links': [for (final l in links) l.toJson()],
    'ai': ?ai?.toJson(),
  };

  /// Code d'un niveau, tel que le serveur le garde.
  static String? levelCode(RiskLevel level) => switch (level) {
    RiskLevel.danger => 'danger',
    RiskLevel.attention => 'attention',
    RiskLevel.uncertain => 'uncertain',
    RiskLevel.nothingObvious => 'nothing',
    RiskLevel.notAnalyzable => null,
  };

  /// Niveau relu d'un code.
  static RiskLevel? levelOf(String? code) => switch (code) {
    'danger' => RiskLevel.danger,
    'attention' => RiskLevel.attention,
    'uncertain' => RiskLevel.uncertain,
    'nothing' => RiskLevel.nothingObvious,
    _ => null,
  };

  /// Code d'une gravité.
  static String severityCode(Severity severity) => switch (severity) {
    Severity.high => 'high',
    Severity.medium => 'medium',
    Severity.low => 'low',
    Severity.info => 'info',
  };
}
