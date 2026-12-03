import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// « Ce résultat est faux ? » (issue #76) : l'utilisateur écrit lui-même un
// e-mail préparé, qu'il relit avant de l'envoyer. Il ne contient que le
// type d'analyse, le verdict, les noms de sites, les codes des indices et
// les versions : jamais l'adresse complète d'un lien, le texte d'un message
// ni un numéro.

/// Contenu d'un signalement de résultat faux.
final class FalseResultReport {
  const new({
    required this.kind,
    required this.level,
    required this.sites,
    required this.codes,
    required this.rules,
  });

  /// Résultat d'un lien ou d'un message.
  factory ofOutcome(AnalysisOutcome outcome) {
    final links = switch (outcome) {
      LinkOutcome(:final result) => [result],
      MessageOutcome(:final result) => [for (final l in result.links) l.result],
    };
    final all = [...links, ...outcome.destinations.values];
    return FalseResultReport(
      kind: outcome is LinkOutcome ? 'lien' : 'message',
      level: outcome.level,
      sites: {for (final l in all) ?ShareCardData.domainOf(l)}.toList(),
      codes: {
        if (outcome case MessageOutcome(:final result))
          for (final s in result.message.signals) s.code,
        for (final l in all)
          for (final s in l.signals) s.code,
      }.toList(),
      rules: {
        if (outcome case MessageOutcome(:final result))
          result.message.rulesVersion,
        for (final l in all) l.rulesVersion,
      }.toList(),
    );
  }

  /// Résultat d'un fichier APK : l'identifiant de l'appli tient lieu de site.
  factory ofApk(ApkAnalysisResult result) => FalseResultReport(
    kind: 'apk',
    level: result.level,
    sites: [?result.facts?.packageName],
    codes: [for (final s in result.signals) s.code],
    rules: [result.rulesVersion],
  );

  final String kind;
  final RiskLevel level;
  final List<String> sites;
  final List<String> codes;
  final List<String> rules;

  /// Texte de l'e-mail, montré tel quel avant l'envoi.
  String body(AppLocalizations l10n, String appVersion) => l10n.falseResultBody(
    kind,
    level.name,
    sites.isEmpty ? '-' : sites.join(', '),
    codes.isEmpty ? '-' : codes.join(', '),
    rules.join(', '),
    appVersion,
  );
}

/// Bouton « Ce résultat est faux ? », caché sans adresse de contact.
class FalseResultButton extends ConsumerWidget {
  const new({required this.report, super.key});

  final FalseResultReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = ref.watch(contactAddressProvider);
    if (to == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return TextButton.icon(
      icon: const Icon(SafeIcons.feedback),
      label: Text(l10n.falseResultButton),
      onPressed: () => _confirm(context, ref, to),
    );
  }

  Future<void> _confirm(BuildContext context, WidgetRef ref, String to) async {
    final l10n = AppLocalizations.of(context);
    String version;
    try {
      version = (await ref.read(packageInfoProvider.future)).version;
    } on Exception {
      version = '?';
    }
    if (!context.mounted) return;
    await writeFeedbackMail(
      context,
      ref,
      to: to,
      title: l10n.falseResultTitle,
      intro: l10n.falseResultIntro,
      subject: l10n.falseResultSubject,
      body: report.body(l10n, version),
    );
  }
}
