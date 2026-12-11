import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/motion/count_up.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/history/monthly_stats.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Bilan du mois en tête de l'historique ; rien tant qu'aucune vérification
/// n'a été faite ce mois-ci ou le mois dernier.
class MonthlyStatsCard extends ConsumerWidget {
  const new({this.onFigureTap, super.key});

  /// Chiffre touché : l'historique montre la liste correspondante.
  final ValueChanged<MonthFigure>? onFigureTap;

  VoidCallback? _tap(MonthFigure figure) {
    final onFigureTap = this.onFigureTap;
    return onFigureTap == null ? null : () => onFigureTap(figure);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(thisMonthStatsProvider);
    final last = ref.watch(lastMonthStatsProvider);
    if (stats.checks == 0 && last.checks == 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final month = DateFormat(
      'MMMM',
      'fr',
    ).format(ref.watch(statsClockProvider)());
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.statsTitle(month),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Figure(
                value: stats.checks,
                label: l10n.statsChecks(stats.checks),
                color: theme.colorScheme.primary,
                icon: SafeIcons.factCheck,
                onTap: _tap(MonthFigure.checks),
              ),
              _Figure(
                value: stats.scams,
                label: l10n.statsScams(stats.scams),
                color: colors.danger,
                icon: SafeIcons.shieldWarning,
                onTap: _tap(MonthFigure.scams),
              ),
              _Figure(
                value: stats.watch,
                label: l10n.statsWatch,
                color: colors.warning,
                icon: SafeIcons.warning,
                onTap: _tap(MonthFigure.watch),
              ),
            ],
          ),
          if (stats.scams > 0) ...[
            const SizedBox(height: 12),
            Text(l10n.statsWellDone, style: theme.textTheme.bodyLarge),
          ],
          if (last.checks > 0) ...[
            const SizedBox(height: 8),
            Text(
              l10n.statsLastMonth(last.checks, last.scams),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            l10n.statsNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chiffre du bilan : vérifications, arnaques évitées, à surveiller.
enum MonthFigure { checks, scams, watch }

class _Figure extends StatelessWidget {
  const new({
    required this.value,
    required this.label,
    required this.color,
    required this.icon,
    this.onTap,
  });

  final int value;
  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final column = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 4),
          CountUpText(
            '$value',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
    final onTap = this.onTap;
    return Expanded(
      child: MergeSemantics(
        child: onTap == null
            ? column
            : Semantics(
                button: true,
                onTapHint: AppLocalizations.of(context).statsSeeList,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onTap,
                  child: column,
                ),
              ),
      ),
    );
  }
}

/// Ligne du bilan sous le titre de l'accueil ; touchée, elle ouvre
/// l'historique. Rien tant qu'aucune vérification n'a été faite ce mois-ci.
class HomeStatsLine extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(thisMonthStatsProvider);
    if (stats.checks == 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Center(
        child: ActionChip(
          avatar: Icon(
            SafeIcons.factCheck,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          label: Text(l10n.homeStats(stats.checks, stats.scams)),
          onPressed: () => context.go(AppRoutes.history),
        ),
      ),
    );
  }
}
