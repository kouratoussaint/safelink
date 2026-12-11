import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/motion/count_up.dart';
import 'package:safelink/core/motion/sparkle.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/avatar.dart';
import 'package:safelink/features/account/rewards.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Compteurs du compte connecté ; `null` sans compte.
final FutureProvider<RewardStats?> rewardsProvider = FutureProvider.autoDispose(
  (ref) async {
    final userId = ref.watch(accountProvider.select((s) => s.value?.userId));
    if (userId == null) return null;
    final session = await ref.read(accountProvider.notifier).fresh();
    if (session == null) return null;
    return await ref.watch(communityApiProvider).rewards(session);
  },
  retry: (_, _) => null,
);

/// Icône d'un niveau.
IconData levelIcon(RewardLevel level) => switch (level) {
  RewardLevel.vigilant => SafeIcons.visibility,
  RewardLevel.sentinel => SafeIcons.shield,
  RewardLevel.guardian => SafeIcons.verifiedUser,
  RewardLevel.protector => SafeIcons.verified,
  RewardLevel.shield => SafeIcons.trophy,
};

/// Couleur d'un niveau.
Color levelColor(RewardLevel level) => switch (level) {
  RewardLevel.vigilant => const Color(0xFF5C6B7A),
  RewardLevel.sentinel => const Color(0xFF00897B),
  RewardLevel.guardian => const Color(0xFF1E6FD9),
  RewardLevel.protector => const Color(0xFF7B3FC4),
  RewardLevel.shield => const Color(0xFFC98A00),
};

/// Icône d'un badge.
IconData badgeIcon(RewardBadge badge) => switch (badge) {
  RewardBadge.firstStep => SafeIcons.flag,
  RewardBadge.scout => SafeIcons.travelExplore,
  RewardBadge.sharpEye => SafeIcons.visibility,
  RewardBadge.solidarity => SafeIcons.groups,
  RewardBadge.reporter => SafeIcons.camera,
  RewardBadge.versatile => SafeIcons.layers,
  RewardBadge.pillar => SafeIcons.trophy,
  RewardBadge.sleuth => SafeIcons.search,
  RewardBadge.legend => SafeIcons.medal,
  RewardBadge.regular => SafeIcons.calendarCheck,
  RewardBadge.bigHeart => SafeIcons.heart,
  RewardBadge.whistleblower => SafeIcons.campaign,
  RewardBadge.photographer => SafeIcons.images,
  RewardBadge.quizApprentice => SafeIcons.graduationCap,
};

/// Fiche d'un badge (« i ») : ce qu'il faut faire, et où l'on en est.
Future<void> showBadgeSheet(
  BuildContext context,
  RewardBadge badge,
  RewardStats stats,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _BadgeSheet(badge: badge, stats: stats),
);

class _BadgeSheet extends StatelessWidget {
  const new({required this.badge, required this.stats});

  final RewardBadge badge;
  final RewardStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final earned = badge.earned(stats);
    final (now, goal) = badge.progress(stats);
    final color = earned ? theme.colorScheme.primary : colors.textSecondary;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: earned ? color : color.withValues(alpha: 0.15),
                  ),
                  child: Icon(
                    badgeIcon(badge),
                    size: 28,
                    color: earned ? Colors.white : color,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          badge.label(l10n),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      Text(
                        earned
                            ? l10n.badgeEarned
                            : badge.upcoming
                            ? l10n.badgeSoon
                            : l10n.badgeNotYet,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${l10n.badgeToDo}\u00a0: ',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  TextSpan(text: badge.hint(l10n)),
                ],
              ),
              style: theme.textTheme.bodyLarge,
            ),
            if (!badge.upcoming) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.badgeProgressLabel,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    l10n.badgeProgress(now > goal ? goal : now, goal),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: goal == 0 ? 1 : (now / goal).clamp(0, 1),
                  minHeight: 8,
                ),
              ),
            ],
            if (!earned && !badge.upcoming) ...[
              const SizedBox(height: 12),
              Text(l10n.badgeTip, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 20),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.badgeClose),
            ),
          ],
        ),
      ),
    );
  }
}

/// Photo de profil (ou initiale) ; [onEdit] ajoute le bouton « changer ».
class ProfileAvatar extends ConsumerWidget {
  const new({
    required this.name,
    this.stats,
    this.radius = 18,
    this.onEdit,
    super.key,
  });

  final String name;
  final RewardStats? stats;
  final double radius;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final path = stats?.avatarPath;
    final bytes = path == null
        ? null
        : ref
              .watch(avatarImageProvider('$path?${stats?.avatarUpdatedAt}'))
              .value;
    final level = stats?.level;
    final ring = level == null ? null : levelColor(level);
    final avatar = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: ring == null ? null : Border.all(color: ring, width: 2.5),
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: theme.colorScheme.primaryContainer,
        foregroundImage: bytes == null ? null : MemoryImage(bytes),
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style:
              (radius > 24
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.titleSmall)
                  ?.copyWith(color: theme.colorScheme.onPrimaryContainer),
        ),
      ),
    );
    final labelled = Semantics(
      image: bytes != null,
      label: bytes == null ? null : l10n.profilePhotoLabel,
      child: avatar,
    );
    if (onEdit == null) return labelled;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        labelled,
        Positioned(
          right: -6,
          bottom: -6,
          child: IconButton.filled(
            tooltip: l10n.profilePhotoChange,
            iconSize: 16,
            visualDensity: VisualDensity.compact,
            icon: const Icon(SafeIcons.camera),
            onPressed: onEdit,
          ),
        ),
      ],
    );
  }
}

/// Choisir, changer ou retirer la photo de profil.
Future<void> editProfilePhoto(
  BuildContext context,
  WidgetRef ref,
  RewardStats? stats,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = Toaster.of(context);
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(SafeIcons.photoLibrary),
            title: Text(l10n.profilePhotoPick),
            subtitle: Text(l10n.profilePhotoPrivacy),
            onTap: () => Navigator.pop(context, 'pick'),
          ),
          if (stats?.avatarPath != null)
            ListTile(
              leading: const Icon(SafeIcons.delete),
              title: Text(l10n.profilePhotoRemove),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
        ],
      ),
    ),
  );
  if (choice == null) return;
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  try {
    final session = await ref.read(accountProvider.notifier).fresh();
    if (session == null) throw const CommunityException(401);
    final api = ref.read(communityApiProvider);
    if (choice == 'remove') {
      await api.removeAvatar(session);
      say(l10n.profilePhotoRemoved);
    } else {
      final platform = ref.read(capturePlatformProvider);
      final uri = await platform.pick();
      if (uri == null) return;
      final bytes = await platform.bytes(uri);
      if (bytes == null) {
        say(l10n.profilePhotoUnreadable);
        return;
      }
      final Uint8List square;
      try {
        square = await ref.read(avatarProcessorProvider)(bytes);
      } on Object {
        say(l10n.profilePhotoUnreadable);
        return;
      }
      await api.setAvatar(session, square);
      say(l10n.profilePhotoSaved);
    }
    ref.invalidate(rewardsProvider);
  } on Object {
    say(l10n.profilePhotoFailed);
  }
}

/// Vrai si la photo de profil peut être choisie ici (sélecteur d'Android).
bool profilePhotoAvailable() => PlatformFeatures.current().profilePhoto;

/// Points, niveau, progression et encouragement.
class RewardsCard extends StatelessWidget {
  const new({required this.stats, super.key});

  final RewardStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final level = stats.level;
    final next = stats.nextLevel;
    final color = levelColor(level);
    final encouragement = switch (stats) {
      RewardStats(validated: 0, pending: 0) => l10n.rewardsStart,
      RewardStats(pending: final n) when n > 0 => l10n.rewardsPending(n),
      _ => l10n.rewardsThanks,
    };
    return Semantics(
      container: true,
      label: l10n.rewardsSummary(level.label(l10n), '${stats.points}'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color, Color.lerp(color, Colors.black, 0.25)!],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        levelIcon(level),
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.rewardsLevel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          Text(
                            level.label(l10n),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        CountUpText(
                          '${stats.points}',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          l10n.rewardsPointsUnit,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: stats.progress,
                  minHeight: 8,
                  color: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                next == null
                    ? l10n.rewardsTop
                    : l10n.rewardsToNext(
                        '${next.threshold - stats.points}',
                        next.label(l10n),
                      ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ExcludeSemantics(
                        child: Icon(
                          SafeIcons.lightbulb,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          encouragement,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.rewardsScale,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badges, obtenus en couleur, à venir en gris ; toucher dit comment les
/// obtenir.
class BadgesGrid extends StatelessWidget {
  const new({required this.stats, super.key});

  final RewardStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final earned = stats.badges;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 2 * 10) / 3;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final badge in RewardBadge.values)
              SizedBox(
                width: width,
                child: _BadgeTile(
                  badge: badge,
                  stats: stats,
                  earned: earned.contains(badge),
                  label: badge.label(l10n),
                  hint: badge.hint(l10n),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const new({
    required this.badge,
    required this.stats,
    required this.earned,
    required this.label,
    required this.hint,
  });

  final RewardBadge badge;
  final RewardStats stats;
  final bool earned;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final (now, goal) = badge.progress(stats);
    // Sous le nom : « Obtenu », « Bientôt » ou la progression « 2/5 ».
    final status = earned
        ? l10n.badgeEarned
        : badge.upcoming
        ? l10n.badgeSoon
        : l10n.badgeProgressShort(now > goal ? goal : now, goal);
    // Tuile blanche comme sur la maquette « Badges » (09/12/2026) : rond
    // vert pâle quand le badge est obtenu, gris sinon.
    return Semantics(
      button: true,
      label: earned
          ? l10n.badgeEarnedLabel(label)
          : l10n.badgeLockedLabel(label, hint),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.tile,
          borderRadius: BorderRadius.circular(12),
          boxShadow: t.tileShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            // La fiche du badge : ce qu'il faut faire, et la progression.
            onTap: () => showBadgeSheet(context, badge, stats),
            child: Stack(
              children: [
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: Icon(SafeIcons.info, size: 18, color: t.ink3),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: earned ? t.mint : t.track,
                        ),
                        child: Icon(
                          badgeIcon(badge),
                          size: 26,
                          color: earned ? t.accent : t.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        status,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: t.muted,
                        ),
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

/// Compteurs déjà vus sur ce téléphone, par compte : ce qui dépasse est
/// nouveau (« Bravo »).
String _seenKey(String userId) => 'rewards_seen_$userId';

/// Nouveautés depuis la dernière visite du profil, puis les retient.
/// `null` au premier passage (rien à fêter) ou si rien n'a progressé.
RewardNews? takeRewardNews(WidgetRef ref, String userId, RewardStats stats) {
  final prefs = ref.read(sharedPreferencesProvider);
  final stored = prefs.getString(_seenKey(userId));
  unawaited(prefs.setString(_seenKey(userId), jsonEncode(stats.toSnapshot())));
  if (stored == null) return null;
  try {
    final before = RewardStats.fromSnapshot(
      jsonDecode(stored) as Map<String, Object?>,
    );
    return RewardNews.between(before, stats);
  } on Object {
    return null;
  }
}

/// Fenêtre « Bravo » : points gagnés, nouveau niveau, nouveaux badges.
Future<void> showBravo(BuildContext context, RewardNews news) =>
    showDialog<void>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        final theme = Theme.of(context);
        final level = news.level;
        final color = level == null
            ? theme.colorScheme.primary
            : levelColor(level);
        return AlertDialog(
          icon: Sparkle(
            color: color,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.15),
              ),
              child: Icon(
                level == null ? SafeIcons.trophy : levelIcon(level),
                size: 40,
                color: color,
              ),
            ),
          ),
          title: Text(l10n.bravoTitle, textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.bravoPoints('${news.gained}'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (news.validated > 0)
                Text(
                  l10n.bravoValidated(news.validated),
                  textAlign: TextAlign.center,
                ),
              if (news.scout > 0)
                Text(l10n.bravoScout, textAlign: TextAlign.center),
              if (news.confirmations > 0)
                Text(
                  l10n.bravoConfirmations('${news.confirmations}'),
                  textAlign: TextAlign.center,
                ),
              if (level != null) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.bravoLevel(level.label(l10n)),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              for (final badge in news.badges) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon(badge), color: color, size: 20),
                    const SizedBox(width: 6),
                    Flexible(child: Text(l10n.bravoBadge(badge.label(l10n)))),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Text(
                l10n.bravoThanks,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.bravoClose),
            ),
          ],
        );
      },
    );
