import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/community/content_image_view.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/tips/quiz.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// « Question de la semaine » de l'onglet Conseils : une situation à
/// juger, puis la bonne réponse expliquée.
class QuizCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final now = ref.watch(quizClockProvider)();
    final question = quizQuestionFor(now, ref.watch(quizQuestionsProvider));
    final answers = ref.watch(quizProvider);
    final answered = answers[quizWeek(now)];
    final right = answers.values.where((r) => r).length;
    void answer({required bool scam}) =>
        ref.read(quizProvider.notifier).answer(scam: scam).ignore();
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PictoBadge(
                icon: SafeIcons.help,
                color: theme.colorScheme.primary,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.quizTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      l10n.quizIntro,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (question.imagePath case final path?) ...[
            ContentImage(path: path, alt: question.imageAlt),
            const SizedBox(height: 12),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                question.text(l10n),
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ListenButton(
              text: [
                question.text(l10n),
                if (answered != null) question.explain(l10n),
              ].join(' '),
              parts: [
                question.text(l10n),
                if (answered != null) question.explain(l10n),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (answered == null) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: colors.danger,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(SafeIcons.shieldWarning),
              label: Text(l10n.quizScam),
              onPressed: () => answer(scam: true),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(SafeIcons.checkCircle),
              label: Text(l10n.quizNotScam),
              onPressed: () => answer(scam: false),
            ),
          ] else ...[
            Row(
              children: [
                Icon(
                  answered ? SafeIcons.checkCircle : SafeIcons.info,
                  color: answered ? colors.success : colors.warning,
                ),
                const SizedBox(width: 8),
                Text(
                  answered ? l10n.quizRight : l10n.quizWrong,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(question.explain(l10n), style: theme.textTheme.bodyLarge),
            const SizedBox(height: 10),
            Text(
              '${l10n.quizScore(right, answers.length)} · ${l10n.quizNext}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
