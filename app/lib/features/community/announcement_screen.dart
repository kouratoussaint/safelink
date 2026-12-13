import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/community/alerts_screen.dart' show alertDate;
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/content_image_view.dart';
import 'package:safelink/features/community/remote_content.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Contenu d'une annonce tel que le voient les utilisateurs : image,
/// étiquette, titre, date, texte entier et lecture à voix haute. Repris
/// tel quel dans l'aperçu de la console.
class AnnouncementView extends StatelessWidget {
  const new({required this.announcement, this.listen = true, super.key});

  final Announcement announcement;

  /// Montre « Écouter » (pas dans l'aperçu de la console).
  final bool listen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final a = announcement;
    final color = a.important ? colors.danger : colors.info;
    final when = a.shownAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (a.image case final image?) ...[
          ContentImage(path: image.path, alt: image.alt),
          const SizedBox(height: 14),
        ],
        DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  a.important ? SafeIcons.campaign : SafeIcons.info,
                  size: 16,
                  color: color,
                ),
                const SizedBox(width: 6),
                Text(
                  a.important
                      ? l10n.announcementImportant
                      : l10n.announcementInfo,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text(
            a.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [
            if (when != null) l10n.announcementPublished(alertDate(when)),
            l10n.announcementByTeam,
          ].join(' · '),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        Text(a.body, style: theme.textTheme.bodyLarge),
        if (listen) ...[
          const SizedBox(height: 16),
          ListenButton(text: '${a.title}. ${a.body}'),
        ],
      ],
    );
  }
}

/// Fiche d'une annonce, ouverte depuis son bandeau sur l'Accueil.
class AnnouncementScreen extends ConsumerWidget {
  const new({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(announcementsProvider);
    final announcement = [
      for (final a in async.value ?? const <Announcement>[])
        if (a.id == id) a,
    ].firstOrNull;
    final Widget body;
    if (announcement case final a?) {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AnnouncementView(announcement: a),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(SafeIcons.share),
            label: Text(l10n.announcementShare),
            onPressed: () => ref
                .read(outgoingShareProvider)
                .shareText('${a.title}\n\n${a.body}', a.title),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(SafeIcons.visibilityOff),
            label: Text(l10n.announcementHide),
            onPressed: () {
              unawaited(
                ref.read(dismissedAnnouncementsProvider.notifier).dismiss(a.id),
              );
              if (context.canPop()) {
                context.pop();
              }
            },
          ),
        ],
      );
    } else if (async.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.announcementGone,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.announcementTitle)),
      body: SafeArea(child: body),
    );
  }
}
