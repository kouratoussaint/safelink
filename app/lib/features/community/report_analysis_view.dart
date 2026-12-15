import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/community/report_analysis.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Analyse jointe à un signalement (maquettes « Signalement complet —
// 15/12 ») : la même vue dans la feuille « Ce qui sera envoyé », dans la
// fiche de Mes signalements et dans la console (« Ce que la personne a
// vu »).

Color _severityColor(BuildContext context, String? severity) {
  final colors = SafeLinkColors.of(context);
  return switch (severity) {
    'high' => colors.danger,
    'medium' => colors.warning,
    _ => colors.textSecondary,
  };
}

/// Analyse jointe, en entier.
class ReportAnalysisView extends StatelessWidget {
  const new({required this.analysis, super.key});

  final ReportAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final a = analysis;
    final level = ReportAnalysis.levelOf(a.level);
    Widget heading(String text, {IconData? icon}) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                text,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    Widget row(IconData icon, Color color, String title, String? detail) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
    final footer = [
      if (a.at case final at?) l10n.analysisFooter(formatAnalysisDate(at)),
      if (a.version case final v?) l10n.analysisFooterVersion(v),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (level != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: VerdictPresentation.softColorOf(context, level),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    VerdictPresentation.iconOf(level),
                    color: VerdictPresentation.colorOf(context, level),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          VerdictPresentation.levelLabel(l10n, level),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: VerdictPresentation.colorOf(context, level),
                          ),
                        ),
                        if (a.summary case final s?)
                          Text(s, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (a.reasons.isNotEmpty) ...[
          heading(l10n.analysisReasons(a.reasons.length)),
          for (final r in a.reasons)
            row(
              r.severity == 'high' || r.severity == 'medium'
                  ? SafeIcons.warning
                  : SafeIcons.info,
              _severityColor(context, r.severity),
              r.title,
              r.detail,
            ),
        ],
        if (a.phrases.isNotEmpty) ...[
          heading(l10n.analysisPhrases(a.phrases.length)),
          for (final p in a.phrases)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _severityColor(
                    context,
                    p.severity,
                  ).withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(8),
                  border: Border(
                    left: BorderSide(
                      color: _severityColor(context, p.severity),
                      width: 4,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('« ${p.text} »', style: theme.textTheme.bodyMedium),
                      if (p.meaning case final m?)
                        Text(
                          m,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _severityColor(context, p.severity),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        if (a.links.isNotEmpty) ...[
          heading(l10n.analysisLinks),
          for (final link in a.links)
            row(
              SafeIcons.link,
              switch (ReportAnalysis.levelOf(link.level)) {
                final l? => VerdictPresentation.colorOf(context, l),
                null => colors.textSecondary,
              },
              link.url.replaceAll('.', '[.]'),
              [
                if (ReportAnalysis.levelOf(link.level) case final l?)
                  VerdictPresentation.levelLabel(l10n, l),
                ?link.summary,
              ].join(' · '),
            ),
        ],
        heading(l10n.analysisAi, icon: SafeIcons.newItem),
        if (a.ai case final ai?)
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.analysisAiTitle,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (ReportAnalysis.levelOf(ai.level) case final l?)
                        Text(
                          VerdictPresentation.levelLabel(l10n, l),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: VerdictPresentation.colorOf(context, l),
                          ),
                        ),
                    ],
                  ),
                  if (ai.summary case final s?) ...[
                    const SizedBox(height: 4),
                    Text(s, style: theme.textTheme.bodyMedium),
                  ],
                  for (final (title, items) in [
                    (l10n.analysisAiPoints, ai.points),
                    (l10n.analysisAiAdvice, ai.advice),
                  ])
                    if (items.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        title,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      for (final item in items)
                        Text('• $item', style: theme.textTheme.bodySmall),
                    ],
                ],
              ),
            ),
          )
        else
          Text(
            l10n.analysisAiNone,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        if (footer.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            footer,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// Carte « Joint au signalement » de la feuille : ce qui part, coché, et
/// « Voir ».
class ReportAnalysisCard extends StatelessWidget {
  const new({required this.analysis, super.key});

  final ReportAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final a = analysis;
    final level = ReportAnalysis.levelOf(a.level);
    final lines = [
      if (level != null)
        l10n.analysisJoinedResult(VerdictPresentation.levelLabel(l10n, level)),
      if (a.reasons.isNotEmpty) l10n.analysisJoinedReasons(a.reasons.length),
      if (a.phrases.isNotEmpty) l10n.analysisJoinedPhrases(a.phrases.length),
      if (a.links.isNotEmpty) l10n.analysisJoinedLinks(a.links.length),
      if (a.ai != null) l10n.analysisJoinedAi,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.analysisJoined,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => showReportAnalysisSheet(context, analysis),
                  child: Text(l10n.analysisView),
                ),
              ],
            ),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Icon(SafeIcons.check, size: 18, color: colors.success),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        line,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                l10n.analysisJoinedHelp,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Feuille « Ce qui sera envoyé ».
Future<void> showReportAnalysisSheet(
  BuildContext context,
  ReportAnalysis analysis,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.analysisSentTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.analysisSentHelp, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          ReportAnalysisView(analysis: analysis),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.analysisCompris),
          ),
        ],
      ),
    );
  },
);

/// Niveau d'un code, pour un test : `RiskLevel.danger` pour `danger`.
@visibleForTesting
RiskLevel? analysisLevel(String? code) => ReportAnalysis.levelOf(code);
