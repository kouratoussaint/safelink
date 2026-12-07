import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Carte « Audit approfondi » (avis de l'IA) sous le résultat du moteur
/// (ADR 0028). Rien ne s'affiche quand la fonction est absente ou coupée.
class AiAdviceCard extends ConsumerWidget {
  const new({required this.request, super.key});

  /// Vérification dont on demande l'avis.
  final AnalysisRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _AiCard(
    state: ref.watch(aiAdviceProvider(request)),
    engineLevel: ref.watch(analysisProvider(request)).value?.level,
    onRetry: () {
      ref.read(aiRetriesProvider.notifier).mark(request);
      ref.invalidate(aiAdviceProvider(request));
    },
  );
}

/// Carte « Audit approfondi » pour une appli (fichier APK ou appli
/// installée).
class AiSubjectAdviceCard extends ConsumerWidget {
  const new({required this.subject, super.key});

  /// Appli décrite pour l'IA.
  final AiSubject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _AiCard(
    state: ref.watch(aiSubjectAdviceProvider(subject)),
    engineLevel: subject.level,
    onRetry: () {
      ref.read(aiRetriesProvider.notifier).mark(subject);
      ref.invalidate(aiSubjectAdviceProvider(subject));
    },
  );
}

class _AiCard extends ConsumerWidget {
  const new({
    required this.state,
    required this.engineLevel,
    required this.onRetry,
  });

  final AsyncValue<AiAdviceState> state;
  final RiskLevel? engineLevel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engineLevel = this.engineLevel;
    final child = switch (state) {
      // Pendant une relance, l'ancien avis reste en mémoire : on montre
      // qu'un nouvel audit est en cours.
      AsyncValue(isLoading: true, hasValue: true) => const _Loading(
        again: true,
      ),
      AsyncData(value: AiAdviceOff()) => null,
      AsyncData(value: AiAdviceNeedsNotice()) => const _Notice(),
      AsyncData(value: final AiAdviceReady ready) => _Advice(
        onRetry: onRetry,
        advice: ready.advice,
        receivedAt: ready.receivedAt,
        retried: ready.retried,
        moreWorried:
            engineLevel != null && ready.advice.level.rank > engineLevel.rank,
      ),
      AsyncData(value: AiAdviceUnavailable()) ||
      AsyncError() => _Unavailable(onRetry: onRetry),
      _ => ref.watch(aiAvailableProvider) ? const _Loading() : null,
    };
    if (child == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SoftCard(child: child),
    );
  }
}

class _Header extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    return Row(
      children: [
        PictoBadge(
          icon: SafeIcons.magic,
          color: theme.colorScheme.primary,
          size: 36,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.aiTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                l10n.aiBadge,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const new({this.again = false});

  /// Vrai pendant une relance de l'audit.
  final bool again;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(),
        const SizedBox(height: 12),
        Row(
          children: [
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(again ? l10n.aiLoadingAgain : l10n.aiLoading),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Unavailable extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(),
        const SizedBox(height: 8),
        Text(
          l10n.aiUnavailable,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: SafeLinkColors.of(context).textSecondary,
          ),
        ),
        _RetryButton(onRetry: onRetry),
      ],
    );
  }
}

/// Information avant le premier envoi : rien ne part avant
/// « Audit approfondi ».
class _Notice extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(),
        const SizedBox(height: 12),
        Text(
          l10n.aiNoticeTitle,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(l10n.aiNoticeBody, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              onPressed: () =>
                  ref.read(aiChoiceProvider.notifier).select(enabled: false),
              child: Text(l10n.aiNoticeRefuse),
            ),
            FilledButton(
              onPressed: () => ref.read(aiNoticeSeenProvider.notifier).accept(),
              child: Text(l10n.aiNoticeAccept),
            ),
          ],
        ),
      ],
    );
  }
}

class _Advice extends StatelessWidget {
  const new({
    required this.onRetry,
    required this.advice,
    required this.moreWorried,
    this.receivedAt,
    this.retried = false,
  });

  /// Heure de la réponse.
  final DateTime? receivedAt;

  /// Vrai si l'avis répond à une relance.
  final bool retried;

  final VoidCallback onRetry;

  final AiAdvice advice;

  /// Vrai si l'IA est plus inquiète que le moteur.
  final bool moreWorried;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final levelColor = VerdictPresentation.colorOf(context, advice.level);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header(),
        if (moreWorried) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(VerdictPresentation.iconOf(advice.level), color: levelColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.aiMoreWorried,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: levelColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (advice.summary case final summary?) ...[
          const SizedBox(height: 12),
          Text(summary, style: theme.textTheme.bodyLarge),
        ],
        if (advice.points.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.aiPointsTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          BulletList(items: advice.points),
        ],
        if (advice.advice.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.aiAdviceTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          BulletList(items: advice.advice, icon: SafeIcons.check),
        ],
        const SizedBox(height: 12),
        if (receivedAt case final time?)
          Text(
            retried
                ? l10n.aiReceivedAgainAt(_hour(time))
                : l10n.aiReceivedAt(_hour(time)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        Text(
          l10n.aiFootnote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        _RetryButton(onRetry: onRetry),
      ],
    );
  }
}

/// Relance l'audit approfondi : nouvelle demande au relais.
class _RetryButton extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(SafeIcons.refresh),
          label: Text(AppLocalizations.of(context).aiRetry),
        ),
      ),
    );
  }
}

/// Heure lisible : « 15 h 32 ».
String _hour(DateTime time) {
  final local = time.toLocal();
  return '${local.hour} h ${local.minute.toString().padLeft(2, '0')}';
}
