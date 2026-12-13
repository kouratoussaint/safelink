import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/community/community_api.dart'
    show ContentImageRef;
import 'package:safelink/features/community/content_image_view.dart';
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

/// « Arnaques du moment » en tête de l'onglet Alertes (choix du porteur du
/// 09/12/2026, elles quittent les Conseils) : un carrousel de cartes, la
/// plus récente d'abord ; la liste des signalements reste dessous, telle
/// quelle.
class ScamAlertsCarousel extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(scamAlertsProvider);
    if (alerts.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.scamAlertsTitle,
              style: LumiereType.section(context),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 196,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: alerts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => _CarouselCard(alert: alerts[i]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte du carrousel : bandeau illustré, titre, date, « Voir les
/// signes ».
class _CarouselCard extends ConsumerWidget {
  const new({required this.alert});

  final ScamAlert alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final image = ref.watch(scamImagesProvider)[alert.id];
    return SizedBox(
      width: 232,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: LumiereTile(
            padding: EdgeInsets.zero,
            onTap: () => context.goBelow(AppRoutes.scamAlert(alert.id)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 76,
                  color: t.dangerSoft,
                  alignment: Alignment.center,
                  child: image == null
                      ? const ExcludeSemantics(
                          child: Illustration(Illustrations.alert, width: 56),
                        )
                      : SizedBox.expand(child: _CoverImage(path: image.path)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alert.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: LumiereType.card(context),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.scamAlertSince(alert.since),
                        style: LumiereType.meta(context),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.scamAlertSeeSigns,
                        style: LumiereType.small(
                          context,
                          color: t.accentStrong,
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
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
          radius: 14,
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

/// Contenu de la fiche d'une arnaque du moment, tel que le voient les
/// utilisateurs. Repris tel quel dans l'aperçu de la console.
class ScamAlertView extends StatelessWidget {
  const new({required this.alert, this.image, this.listen = true, super.key});

  final ScamAlert alert;
  final ContentImageRef? image;

  /// Montre « Écouter » (pas dans l'aperçu de la console).
  final bool listen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final speech = [
      alert.title,
      alert.summary,
      l10n.scamAlertSigns,
      ...alert.signs,
      l10n.scamAlertAdvice,
    ].join('. ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (image case final image?)
          ContentImage(path: image.path, alt: image.alt)
        else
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
        if (listen) ...[
          const SizedBox(height: 12),
          Center(child: ListenButton(text: speech)),
        ],
        const SizedBox(height: 16),
        SoftCard(child: Text(alert.summary, style: theme.textTheme.bodyLarge)),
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
      ],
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
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scamAlertsTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            ScamAlertView(
              alert: alert,
              image: ref.watch(scamImagesProvider)[alert.id],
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

/// Image d'une arnaque du moment qui couvre le bandeau de sa carte ; le
/// bandeau illustré reste tant qu'elle se charge.
class _CoverImage extends ConsumerWidget {
  const new({required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(contentImageProvider('contenus/$path')).value;
    if (bytes == null) {
      return const ExcludeSemantics(
        child: Center(child: Illustration(Illustrations.alert, width: 56)),
      );
    }
    return ExcludeSemantics(
      child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
    );
  }
}
