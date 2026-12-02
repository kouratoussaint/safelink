import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/help/help_widgets.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// « Arnaques du moment » (issue #79) : courte liste publiée par le projet
// avec le fichier de données signé (ADR 0019). Rien d'embarqué dans l'APK :
// sans fichier reçu, ou s'il est trop ancien, la section n'apparaît pas.

/// Heure courante ; remplacée dans les tests.
final Provider<DateTime Function()> nowProvider = Provider(
  (ref) => DateTime.now,
);

/// Au-delà, le fichier reçu est trop ancien pour parler « du moment ».
const scamAlertsMaxAge = Duration(days: 120);

/// Arnaques du moment à montrer, les plus récentes d'abord ; vide sans
/// fichier reçu ou si sa publication date de plus de [scamAlertsMaxAge].
final Provider<List<ScamAlert>> scamAlertsProvider = Provider((ref) {
  final bundle = ref.watch(referenceDataProvider).value;
  if (bundle == null) return const [];
  final now = ref.watch(nowProvider)();
  if (now.difference(bundle.publishedAt) > scamAlertsMaxAge) return const [];
  return [...bundle.scams]..sort((a, b) => b.since.compareTo(a.since));
});

/// Arnaque du moment d'identifiant [id], si elle est encore publiée.
ScamAlert? scamAlertById(List<ScamAlert> alerts, String id) =>
    alerts.where((a) => a.id == id).firstOrNull;

/// Section « Arnaques du moment » de l'onglet Conseils.
class ScamAlertsSection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(scamAlertsProvider);
    if (alerts.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GroupLabel(l10n.scamAlertsTitle),
          GroupedCard(
            children: [for (final alert in alerts) ScamAlertRow(alert: alert)],
          ),
        ],
      ),
    );
  }
}

/// Ligne d'une arnaque du moment ; ouvre sa fiche dans l'onglet courant.
class ScamAlertRow extends StatelessWidget {
  const new({required this.alert, this.label, super.key});

  final ScamAlert alert;

  /// Texte au-dessus du titre (« Arnaque du moment » sur l'Accueil).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final since = l10n.scamAlertSince(alert.since);
    return CardRow(
      leading: PictoBadge(
        icon: Icons.campaign_outlined,
        color: SafeLinkColors.of(context).warning,
        size: 40,
      ),
      title: alert.title,
      subtitle: label == null ? since : '$label · $since',
      onTap: () => context.goBelow(AppRoutes.scamAlert(alert.id)),
    );
  }
}

/// Arnaque du moment la plus récente, sur l'Accueil.
class LatestScamAlert extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(scamAlertsProvider);
    if (alerts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GroupedCard(
        children: [
          ScamAlertRow(
            alert: alerts.first,
            label: AppLocalizations.of(context).scamAlertLabel,
          ),
        ],
      ),
    );
  }
}

/// Fiche d'une arnaque du moment.
class ScamAlertScreen extends ConsumerWidget {
  const new({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final alert = scamAlertById(ref.watch(scamAlertsProvider), id);
    if (alert == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.scamAlertsTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.scamAlertGone,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
      );
    }
    final speech = [
      alert.title,
      alert.summary,
      l10n.scamAlertSigns,
      ...alert.signs,
      l10n.scamAlertAdvice,
    ].join('. ');
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scamAlertsTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Center(
              child: PictoBadge(
                icon: Icons.campaign_outlined,
                color: colors.warning,
                size: 84,
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              child: Text(
                alert.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [l10n.scamAlertSince(alert.since), ?alert.source].join(' · '),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Center(child: ListenButton(text: speech)),
            const SizedBox(height: 16),
            SoftCard(
              child: Text(alert.summary, style: theme.textTheme.bodyLarge),
            ),
            const SizedBox(height: 16),
            GroupLabel(l10n.scamAlertSigns),
            SoftCard(
              child: Column(
                children: [
                  for (final sign in alert.signs)
                    PictoRow(
                      icon: Icons.warning_amber_rounded,
                      color: colors.warning,
                      text: sign,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SoftCard(
              child: PictoRow(
                icon: Icons.shield_outlined,
                color: theme.colorScheme.primary,
                text: l10n.scamAlertAdvice,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.shield_outlined),
              label: Text(l10n.tipCheckNow),
              onPressed: () => context.go(AppRoutes.home),
            ),
          ],
        ),
      ),
    );
  }
}
