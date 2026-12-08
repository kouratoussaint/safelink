import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/account/avatar.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/feedback/false_result.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Onglet « Modération » de la console (étape 4b, ADR 0038) : retours
// « Ce résultat est faux ? » reçus de l'appli (plus d'e-mail) et photos de
// profil à retirer si elles sont inadaptées. Ouvert aux modérateurs.

/// Onglet « Modération ».
class AdminModerationTab extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final handled = ref.watch(adminFeedbackHandledProvider);
    return RefreshIndicator(
      onRefresh: () async => ref
        ..invalidate(adminFeedbackProvider)
        ..invalidate(adminAvatarsProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          ContentHeader(
            icon: SafeIcons.feedback,
            title: l10n.moderationFeedback,
            hint: l10n.moderationFeedbackHint,
            action: SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(l10n.moderationFeedbackNew),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.moderationFeedbackDone),
                ),
              ],
              selected: {handled},
              onSelectionChanged: (s) =>
                  ref.read(adminFeedbackHandledProvider.notifier).set(s.first),
            ),
          ),
          const _FeedbackList(),
          const SizedBox(height: 24),
          ContentHeader(
            icon: SafeIcons.photoLibrary,
            title: l10n.moderationPhotos,
            hint: l10n.moderationPhotosHint,
          ),
          const _AvatarGrid(),
        ],
      ),
    );
  }
}

class _FeedbackList extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return adminLoading(context, ref.watch(adminFeedbackProvider), (items) {
      if (items.isEmpty) {
        return SoftCard(child: Text(l10n.moderationFeedbackEmpty));
      }
      return Column(
        children: [for (final item in items) _FeedbackCard(item: item)],
      );
    });
  }
}

class _FeedbackCard extends ConsumerWidget {
  const new({required this.item});

  final AdminFeedback item;

  Future<void> _handle(BuildContext context, WidgetRef ref) async {
    // `null` : annulé ; texte vide : sans note.
    final note = await showDialog<String>(
      context: context,
      builder: (context) => const _NoteDialog(),
    );
    if (note == null || !context.mounted) return;
    await runAdminAction(context, ref, {
      'action': 'retour_traiter',
      'id': item.id,
      if (note.isNotEmpty) 'note': note,
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final direction = FalseResultDirection.ofCode(item.direction);
    final color = switch (direction) {
      FalseResultDirection.tooWorried => colors.warning,
      FalseResultDirection.missed => colors.danger,
      FalseResultDirection.other => colors.textSecondary,
    };
    final small = theme.textTheme.bodySmall?.copyWith(
      color: colors.textSecondary,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    direction.label(l10n),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Text(alertDate(item.createdAt), style: small),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.falseResultSummaryKind(item.kind, item.level),
              style: theme.textTheme.titleSmall,
            ),
            if (item.sites.isNotEmpty)
              SelectableText(
                l10n.falseResultSummarySites(item.sites.join(', ')),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            if (item.codes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final code in item.codes)
                    Chip(
                      label: Text(code),
                      visualDensity: VisualDensity.compact,
                      labelStyle: theme.textTheme.labelSmall,
                    ),
                ],
              ),
            ],
            if (item.comment case final comment?) ...[
              const SizedBox(height: 8),
              Text('« $comment »', style: theme.textTheme.bodyMedium),
            ],
            if (item.adminNote case final note?) ...[
              const SizedBox(height: 6),
              Text('${l10n.moderationFeedbackNote} : $note', style: small),
            ],
            const SizedBox(height: 6),
            Text(
              [
                if (item.rules.isNotEmpty) item.rules.join(', '),
                ?item.appVersion,
                if (item.withAccount) l10n.moderationFeedbackAccount,
              ].join(' · '),
              style: small,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: item.handled
                  ? TextButton.icon(
                      icon: const Icon(SafeIcons.refresh),
                      label: Text(l10n.moderationFeedbackReopen),
                      onPressed: () => runAdminAction(context, ref, {
                        'action': 'retour_rouvrir',
                        'id': item.id,
                      }),
                    )
                  : FilledButton.tonalIcon(
                      icon: const Icon(SafeIcons.check),
                      label: Text(l10n.moderationFeedbackHandle),
                      onPressed: () => _handle(context, ref),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// « Marquer traité », avec une note facultative.
class _NoteDialog extends StatefulWidget {
  const new();

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.moderationFeedbackHandle),
      content: TextField(
        controller: _note,
        maxLength: 500,
        maxLines: 3,
        decoration: InputDecoration(
          labelText: l10n.moderationFeedbackNote,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_note.text.trim()),
          child: Text(l10n.moderationFeedbackHandle),
        ),
      ],
    );
  }
}

class _AvatarGrid extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return adminLoading(context, ref.watch(adminAvatarsProvider), (avatars) {
      if (avatars.isEmpty) {
        return SoftCard(child: Text(l10n.moderationPhotosEmpty));
      }
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [for (final a in avatars) _AvatarTile(avatar: a)],
      );
    });
  }
}

class _AvatarTile extends ConsumerWidget {
  const new({required this.avatar});

  final AdminAvatar avatar;

  String get _who => avatar.name ?? avatar.email ?? avatar.userId;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.moderationPhotoRemove),
        content: Text(l10n.moderationPhotoRemoveConfirm(_who)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.adminCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.moderationPhotoRemove),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await runAdminAction(context, ref, {
      'action': 'photo_retirer',
      'id': avatar.userId,
    }, message: (_) => l10n.moderationPhotoRemoved);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final bytes = ref
        .watch(
          avatarImageProvider(
            '${avatar.path}?${avatar.updatedAt.toIso8601String()}',
          ),
        )
        .value;
    return SizedBox(
      width: 104,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 96,
              height: 96,
              color: theme.colorScheme.surfaceContainerHighest,
              child: bytes == null
                  ? Icon(SafeIcons.account, color: colors.textSecondary)
                  : Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      semanticLabel: _who,
                      errorBuilder: (_, _, _) => Icon(
                        SafeIcons.brokenImage,
                        color: colors.textSecondary,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _who,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          IconButton(
            tooltip: l10n.moderationPhotoRemove,
            icon: Icon(SafeIcons.delete, color: colors.danger),
            onPressed: () => _remove(context, ref),
          ),
        ],
      ),
    );
  }
}
