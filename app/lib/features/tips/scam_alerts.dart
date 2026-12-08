import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/community/remote_content.dart';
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
  final now = ref.watch(nowProvider)();
  final local =
      bundle == null || now.difference(bundle.publishedAt) > scamAlertsMaxAge
      ? const <ScamAlert>[]
      : bundle.scams;
  // Publiées depuis la console (étape 4a) : elles remplacent celles du
  // fichier signé qui ont le même identifiant.
  final remote = ref.watch(remoteScamsProvider).value ?? const <ScamAlert>[];
  final ids = {for (final s in remote) s.id};
  return [
    ...remote,
    for (final s in local)
      if (!ids.contains(s.id)) s,
  ]..sort((a, b) => b.since.compareTo(a.since));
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
          for (final (i, alert) in alerts.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            ScamAlertCard(alert: alert),
          ],
        ],
      ),
    );
  }
}

/// Carte d'une arnaque du moment, sur fond rosé avec le mégaphone ; ouvre
/// sa fiche dans l'onglet courant.
class ScamAlertCard extends StatelessWidget {
  const new({required this.alert, this.label, super.key});

  final ScamAlert alert;

  /// Petit titre au-dessus (« Arnaque du moment » sur l'Accueil).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final label = this.label;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: SoftCard(
          color: colors.dangerSoft,
          radius: 22,
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          onTap: () => context.goBelow(AppRoutes.scamAlert(alert.id)),
          child: Row(
            children: [
              const Illustration(Illustrations.alert, width: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (label != null)
                      Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.danger,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    Text(
                      alert.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 15,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.scamAlertSince(alert.since),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              ExcludeSemantics(
                child: Icon(
                  SafeIcons.chevronRight,
                  size: 20,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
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
      child: ScamAlertCard(
        alert: alerts.first,
        label: AppLocalizations.of(context).scamAlertLabel,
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
                icon: SafeIcons.campaign,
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
                      icon: SafeIcons.warning,
                      color: colors.warning,
                      text: sign,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SoftCard(
              child: PictoRow(
                icon: SafeIcons.shield,
                color: theme.colorScheme.primary,
                text: l10n.scamAlertAdvice,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(SafeIcons.shield),
              label: Text(l10n.tipCheckNow),
              onPressed: () => context.go(AppRoutes.home),
            ),
          ],
        ),
      ),
    );
  }
}
