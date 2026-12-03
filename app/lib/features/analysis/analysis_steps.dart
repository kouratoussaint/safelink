import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/settings/expert_mode_controller.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Étapes de l'analyse, l'une sous l'autre : à venir (cercle vide), en
/// cours (petit indicateur), faite (coche verte). Elles suivent le travail
/// réellement fait : rien n'est simulé. En mode expert, une ligne dit à
/// quoi sert chaque étape consultée sur internet et ce qui est envoyé.
class AnalysisSteps extends ConsumerWidget {
  const new({
    required this.progress,
    required this.kind,
    this.google = false,
    super.key,
  });

  /// Avancement à montrer.
  final AnalysisProgress progress;

  /// Lien ou message : les mots des premières étapes changent.
  final AnalysisKind kind;

  /// Google Safe Browsing est consulté aussi.
  final bool google;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final expert = ref.watch(expertModeProvider);
    return AnimatedSize(
      duration: reduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, MapEntry(key: step, value: state))
              in progress.steps.entries.indexed)
            Appear(
              key: ValueKey(step),
              index: i,
              child: _StepRow(
                label: stepLabel(l10n, step, kind),
                detail: expert ? _detail(l10n, step) : null,
                state: state,
              ),
            ),
        ],
      ),
    );
  }

  String? _detail(AppLocalizations l10n, AnalysisStep step) => switch (step) {
    AnalysisStep.read || AnalysisStep.traps => null,
    AnalysisStep.shortLinks => l10n.analysisStepShortLinksDetail,
    AnalysisStep.blocklists =>
      google
          ? l10n.analysisStepBlocklistsGoogleDetail
          : l10n.analysisStepBlocklistsDetail,
    AnalysisStep.siteAge => l10n.analysisStepSiteAgeDetail,
  };
}

/// Nom d'une étape, en mots simples.
String stepLabel(AppLocalizations l10n, AnalysisStep step, AnalysisKind kind) =>
    switch (step) {
      AnalysisStep.read =>
        kind == AnalysisKind.link
            ? l10n.analysisStepReadLink
            : l10n.analysisStepReadMessage,
      AnalysisStep.traps =>
        kind == AnalysisKind.link
            ? l10n.analysisStepTrapsLink
            : l10n.analysisStepTrapsMessage,
      AnalysisStep.shortLinks => l10n.analysisStepShortLinks,
      AnalysisStep.blocklists => l10n.analysisStepBlocklists,
      AnalysisStep.siteAge => l10n.analysisStepSiteAge,
    };

class _StepRow extends StatelessWidget {
  const new({required this.label, required this.state, this.detail});

  final String label;
  final String? detail;
  final StepStatus state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final status = switch (state) {
      StepStatus.pending => l10n.analysisStepPending,
      StepStatus.working => l10n.analysisStepWorking,
      StepStatus.done => l10n.analysisStepDone,
    };
    final indicator = switch (state) {
      StepStatus.pending => Icon(
        SafeIcons.radioUnchecked,
        key: const ValueKey(StepStatus.pending),
        size: 24,
        color: colors.textSecondary,
      ),
      StepStatus.working => SizedBox.square(
        key: const ValueKey(StepStatus.working),
        dimension: 24,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: theme.colorScheme.primary,
          ),
        ),
      ),
      StepStatus.done => Icon(
        SafeIcons.checkCircle,
        key: const ValueKey(StepStatus.done),
        size: 24,
        color: colors.success,
      ),
    };
    return Semantics(
      label: '$label, $status',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: reduceMotion(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: indicator,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: state == StepStatus.pending
                            ? colors.textSecondary
                            : null,
                        fontWeight: state == StepStatus.working
                            ? FontWeight.w600
                            : null,
                      ),
                    ),
                    if (detail case final detail?)
                      Text(
                        detail,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
