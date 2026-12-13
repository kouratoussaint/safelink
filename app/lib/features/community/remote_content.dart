import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/content_image_view.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart' show ScamAlert;

// Contenus gérés depuis la console (étape 4a, choix E1 du porteur) :
// arnaques du moment, annonces et réglages à distance, lus sur le serveur
// des signalements. Sans serveur ou sans réseau : rien de nouveau, et les
// derniers réglages reçus restent valables.

/// Arnaques du moment publiées depuis la console, avec leur image.
final FutureProvider<List<RemoteScam>> remoteScamRowsProvider = FutureProvider((
  ref,
) async {
  if (!ref.watch(communityEnabledProvider)) return const [];
  try {
    final scams = await ref.watch(communityApiProvider).scamAlerts();
    final now = DateTime.now();
    // Brouillons et publications programmées : pas encore visibles.
    return [
      for (final s in scams)
        if (s.visibleAt(now)) s,
    ];
  } on Object {
    return const [];
  }
}, retry: (_, _) => null);

/// Arnaques du moment publiées depuis la console.
final FutureProvider<List<ScamAlert>> remoteScamsProvider = FutureProvider(
  (ref) async => [
    for (final s in await ref.watch(remoteScamRowsProvider.future)) s.alert,
  ],
  retry: (_, _) => null,
);

/// Image de chaque arnaque du moment qui en a une, par identifiant.
final Provider<Map<String, ContentImageRef>> scamImagesProvider = Provider(
  (ref) => {
    for (final s
        in ref.watch(remoteScamRowsProvider).value ?? const <RemoteScam>[])
      s.alert.id: ?s.image,
  },
);

/// Annonces en cours.
final FutureProvider<List<Announcement>> announcementsProvider = FutureProvider(
  (ref) async {
    if (!ref.watch(communityEnabledProvider)) return const [];
    try {
      final now = DateTime.now();
      return [
        for (final a in await ref.watch(communityApiProvider).announcements())
          if (a.visibleAt(now)) a,
      ];
    } on Object {
      return const [];
    }
  },
  retry: (_, _) => null,
);

/// Annonces déjà lues et fermées sur ce téléphone.
final NotifierProvider<DismissedAnnouncements, Set<String>>
dismissedAnnouncementsProvider = NotifierProvider(DismissedAnnouncements.new);

/// Voir [dismissedAnnouncementsProvider].
class DismissedAnnouncements extends Notifier<Set<String>> {
  static const _key = 'announcements_dismissed';

  @override
  Set<String> build() =>
      (ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const [])
          .toSet();

  /// Ferme l'annonce [id].
  Future<void> dismiss(String id) async {
    state = {...state, id};
    final kept = state.toList();
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(
          _key,
          kept.length > 100 ? kept.sublist(kept.length - 100) : kept,
        );
  }
}

/// Réglages à distance : ceux du serveur, sinon les derniers reçus, sinon
/// tout permis.
final NotifierProvider<RemoteSettingsController, RemoteSettings>
remoteSettingsProvider = NotifierProvider(RemoteSettingsController.new);

/// Voir [remoteSettingsProvider].
class RemoteSettingsController extends Notifier<RemoteSettings> {
  static const _key = 'remote_settings';

  @override
  RemoteSettings build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(_key);
    if (ref.watch(communityEnabledProvider)) unawaited(_refresh());
    if (stored == null) return const RemoteSettings();
    try {
      return RemoteSettings.fromJson(
        jsonDecode(stored) as Map<String, Object?>,
      );
    } on Object {
      return const RemoteSettings();
    }
  }

  Future<void> _refresh() async {
    try {
      final fresh = await ref.read(communityApiProvider).settings();
      state = fresh;
      await ref
          .read(sharedPreferencesProvider)
          .setString(_key, jsonEncode(fresh.toJson()));
    } on Object {
      // Sans réseau : les derniers réglages reçus restent valables.
    }
  }

  /// Relit les réglages (console, après un changement).
  Future<void> refresh() => _refresh();
}

/// Numéro de version d'Android de l'appli installée ; `null` s'il est
/// inconnu.
final FutureProvider<int?> appBuildNumberProvider = FutureProvider((ref) async {
  try {
    final info = await ref.watch(packageInfoProvider.future);
    return int.tryParse(info.buildNumber);
  } on Object {
    return null;
  }
});

/// Bandeaux de l'Accueil : maintenance, mise à jour demandée, annonces.
class RemoteBanners extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final settings = ref.watch(remoteSettingsProvider);
    final build = ref.watch(appBuildNumberProvider).value;
    final dismissed = ref.watch(dismissedAnnouncementsProvider);
    final announcements = [
      for (final a
          in ref.watch(announcementsProvider).value ?? const <Announcement>[])
        if (!dismissed.contains(a.id)) a,
    ];
    final banners = [
      if (settings.maintenance)
        _Banner(
          icon: SafeIcons.tune,
          color: colors.warning,
          title: l10n.remoteMaintenanceTitle,
          body: settings.maintenanceMessage.isEmpty
              ? l10n.remoteMaintenanceBody
              : settings.maintenanceMessage,
        ),
      if (build != null && settings.minBuild > build)
        _Banner(
          icon: SafeIcons.systemUpdate,
          color: colors.danger,
          title: l10n.remoteUpdateTitle,
          body: settings.minVersionMessage.isEmpty
              ? l10n.remoteUpdateBody
              : settings.minVersionMessage,
        ),
      for (final a in announcements)
        _Banner(
          icon: a.important ? SafeIcons.campaign : SafeIcons.info,
          color: a.important ? colors.danger : colors.info,
          title: a.title,
          body: a.body,
          image: a.image,
          onClose: () =>
              ref.read(dismissedAnnouncementsProvider.notifier).dismiss(a.id),
          onOpen: () => context.push(AppRoutes.announcement(a.id)),
        ),
    ];
    if (banners.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          for (final b in banners)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: b),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const new({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.image,
    this.onClose,
    this.onOpen,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final ContentImageRef? image;
  final VoidCallback? onClose;

  /// Ouvre la fiche (annonces) : texte coupé à deux lignes et « Lire
  /// l'annonce ».
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final open = onOpen;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: color.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 20, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        body,
                        style: theme.textTheme.bodyMedium,
                        maxLines: open == null ? null : 2,
                        overflow: open == null ? null : TextOverflow.ellipsis,
                      ),
                      if (image case final image? when open == null) ...[
                        const SizedBox(height: 8),
                        ContentImage(
                          path: image.path,
                          alt: image.alt,
                          radius: 8,
                        ),
                      ],
                      if (open != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              l10n.announcementRead,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              SafeIcons.chevronRight,
                              size: 18,
                              color: color,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (onClose case final close?)
                  IconButton(
                    tooltip: l10n.remoteClose,
                    icon: const Icon(SafeIcons.close, size: 18),
                    onPressed: close,
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
