import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/iphone_store.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/share/invite_visual.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Fiche de SafeLink sur Google Play, envoyée aux proches.
const safeLinkStoreUrl =
    'https://play.google.com/store/apps/details?id=com.fasosoft.safelink';

/// Fiche de SafeLink dans le magasin de ce téléphone : App Store sur
/// iPhone, Google Play ailleurs.
String get safeLinkStoreLink => iphoneApp ? appStoreUrl : safeLinkStoreUrl;

/// Ouvre la feuille « Partager SafeLink » : image à choisir
/// (discussion ou Statut), envoyée avec un court message et le lien du Play
/// Store. Rien n'est envoyé par SafeLink : la personne choisit l'appli et le
/// destinataire.
Future<void> inviteFriend(BuildContext context, WidgetRef ref) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const InviteSheet(),
    );

/// Feuille « Partager SafeLink » : aperçu exact de l'image, choix du
/// format, puis « Envoyer ».
class InviteSheet extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<InviteSheet> {
  final GlobalKey _boundary = GlobalKey();
  InviteFormat _format = InviteFormat.chat;
  bool _sending = false;

  Future<void> _send() async {
    setState(() => _sending = true);
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final platform = ref.read(outgoingShareProvider);
    var sent = false;
    try {
      final png = await renderCard(
        _boundary,
        pixelRatio: InviteFormat.pixelRatio,
      );
      sent =
          png != null &&
          await platform.shareImage(
            png,
            l10n.inviteTitle,
            text: l10n.inviteMessage(safeLinkStoreLink),
          );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (!sent) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.inviteFailed)));
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final height = MediaQuery.sizeOf(context).height;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.inviteSheetTitle,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.inviteSheetIntro, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          SegmentedButton<InviteFormat>(
            segments: [
              ButtonSegment(
                value: InviteFormat.chat,
                icon: const Icon(SafeIcons.chat),
                label: Text(l10n.inviteFormatChat),
              ),
              ButtonSegment(
                value: InviteFormat.status,
                icon: const Icon(SafeIcons.smartphone),
                label: Text(l10n.inviteFormatStatus),
              ),
            ],
            selected: {_format},
            onSelectionChanged: (value) =>
                setState(() => _format = value.single),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    image: true,
                    label: l10n.inviteImageSemantics,
                    child: ExcludeSemantics(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: height * 0.45),
                        child: FittedBox(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: RepaintBoundary(
                              key: _boundary,
                              child: InviteVisual(format: _format),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.neutralSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        l10n.inviteMessage(safeLinkStoreLink),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(SafeIcons.share),
            label: Text(l10n.inviteSend),
            onPressed: _sending ? null : _send,
          ),
        ],
      ),
    );
  }
}

/// Ligne « Partager SafeLink » des Paramètres.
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
