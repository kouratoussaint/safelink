import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Fiche de SafeLink sur Google Play, envoyée aux proches.
const safeLinkStoreUrl =
    'https://play.google.com/store/apps/details?id=com.fasosoft.safelink';

/// Ouvre le menu de partage d'Android avec un court message et le lien du
/// Play Store. Rien n'est envoyé par SafeLink : la personne choisit l'appli
/// et le destinataire.
Future<void> inviteFriend(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final opened = await ref
      .read(outgoingShareProvider)
      .shareText(l10n.inviteMessage(safeLinkStoreUrl), l10n.inviteTitle);
  if (!opened) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.inviteFailed)));
  }
}

/// Ligne « Faire connaître SafeLink » des Paramètres.
class InviteRow extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return CardRow(
      leading: PictoBadge(
        icon: SafeIcons.groupAdd,
        color: Theme.of(context).colorScheme.primary,
        size: 40,
      ),
      title: l10n.inviteTitle,
      subtitle: l10n.inviteSubtitle,
      onTap: () => inviteFriend(context, ref),
    );
  }
}

/// Carte « Aidez vos proches » de l'onglet Conseils.
class InviteCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PictoBadge(
                icon: SafeIcons.groupAdd,
                color: theme.colorScheme.primary,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.inviteCardTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l10n.inviteCardBody, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(SafeIcons.share),
            label: Text(l10n.inviteButton),
            onPressed: () => inviteFriend(context, ref),
          ),
        ],
      ),
    );
  }
}
