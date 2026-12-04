import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/apps/apps_screen.dart' show appVerdictLabel;
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Carte « Depuis la vérification du … » : applis à la signature changée,
/// installées, désinstallées, et nombre de mises à jour.
class AppsChangesCard extends StatelessWidget {
  const new({required this.changes, this.onOpen, super.key});

  final AppsChanges changes;

  /// Ouvre la fiche d'une appli encore installée.
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    Widget row(AppChange change) {
      final (icon, color, text) = switch (change.kind) {
        AppChangeKind.signature => (
          SafeIcons.shieldWarning,
          colors.danger,
          l10n.appsChangeSignature,
        ),
        AppChangeKind.added => (
          SafeIcons.newItem,
          theme.colorScheme.primary,
          l10n.appsChangeAdded,
        ),
        AppChangeKind.removed => (
          SafeIcons.delete,
          colors.textSecondary,
          l10n.appsChangeRemoved,
        ),
      };
      return CardRow(
        leading: PictoBadge(icon: icon, color: color, size: 40),
        title: change.name,
        subtitle: text,
        onTap: onOpen == null || change.kind == AppChangeKind.removed
            ? null
            : () => onOpen!(change.packageName),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupLabel(
          l10n.appsChangesTitle(formatAnalysisDate(changes.since.toUtc())),
        ),
        if (changes.changes.isNotEmpty)
          GroupedCard(children: [for (final c in changes.changes) row(c)]),
        if (changes.updated > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.appsChangesUpdated(changes.updated),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        if (changes.isEmpty)
          Text(l10n.appsChangesNone, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}

/// Appli signalée, dans la fiche d'une vérification enregistrée.
class StoredAppRow extends StatelessWidget {
  const new(this.app, {super.key});

  final StoredApp app;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final level = app.verdict.level;
    final color = VerdictPresentation.colorOf(context, level);
    return CardRow(
      leading: PictoBadge(
        icon: VerdictPresentation.iconOf(level),
        color: color,
        filled: true,
        round: true,
        size: 40,
      ),
      title: app.name,
      subtitle: [
        appVerdictLabel(l10n, app.verdict),
        if (app.label != null) app.packageName,
      ].join(' · '),
    );
  }
}
