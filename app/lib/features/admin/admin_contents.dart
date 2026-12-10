import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/admin/admin_catalog.dart';
import 'package:safelink/features/admin/admin_numbers.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/admin/content_image.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/remote_content.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Onglet « Contenus » de la console (étape 4a, choix E1 du porteur) :
// arnaques du moment publiées sans nouvelle version de l'appli, annonces
// montrées à l'Accueil et, pour les administrateurs, réglages à distance.

/// Onglet « Contenus ».
class AdminContentsTab extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final admin = ref.watch(accountProvider).value?.isAdmin ?? false;
    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(adminScamsProvider)
          ..invalidate(adminAnnouncementsProvider)
          ..invalidate(adminContentRowsProvider);
        await ref.read(remoteSettingsProvider.notifier).refresh();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          ContentHeader(
            icon: SafeIcons.lightbulb,
            title: l10n.contentsScams,
            hint: l10n.contentsScamsHint,
            action: FilledButton.tonalIcon(
              icon: const Icon(SafeIcons.newItem),
              label: Text(l10n.contentsNewScam),
              onPressed: () => _editScam(context, ref, null),
            ),
          ),
          _ScamList(onEdit: (scam) => _editScam(context, ref, scam)),
          const SizedBox(height: 24),
          ContentHeader(
            icon: SafeIcons.campaign,
            title: l10n.contentsAnnouncements,
            hint: l10n.contentsAnnouncementsHint,
            action: FilledButton.tonalIcon(
              icon: const Icon(SafeIcons.newItem),
              label: Text(l10n.contentsNewAnnouncement),
              onPressed: () => _editAnnouncement(context, ref, null),
            ),
          ),
          _AnnouncementList(onEdit: (a) => _editAnnouncement(context, ref, a)),
          const AdminCatalogSections(),
          if (admin) ...[
            const SizedBox(height: 24),
            const AdminNumbersSection(),
            const SizedBox(height: 24),
            ContentHeader(
              icon: SafeIcons.tune,
              title: l10n.contentsSettings,
              hint: l10n.contentsSettingsHint,
            ),
            const _SettingsCard(),
          ],
        ],
      ),
    );
  }

  Future<void> _editScam(
    BuildContext context,
    WidgetRef ref,
    RemoteScam? scam,
  ) async {
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _ScamDialog(scam: scam),
    );
    if (result == null || !context.mounted) return;
    await runAdminAction(context, ref, {
      'action': 'arnaque_enregistrer',
      ...result,
    });
  }

  Future<void> _editAnnouncement(
    BuildContext context,
    WidgetRef ref,
    Announcement? announcement,
  ) async {
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => _AnnouncementDialog(announcement: announcement),
    );
    if (result == null || !context.mounted) return;
    await runAdminAction(context, ref, {
      'action': 'annonce_enregistrer',
      ...result,
    });
  }
}

/// En-tête d'une section de la console : pastille, titre, aide, action.
class ContentHeader extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.hint,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconBadge(icon),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: LumiereType.section(context)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(hint, style: LumiereType.small(context)),
        if (action case final a?) ...[const SizedBox(height: 10), a],
      ],
    ),
  );
}

/// Chargement, erreur ou contenu d'une liste de la console.
Widget adminLoading<T>(
  BuildContext context,
  AsyncValue<T> value,
  Widget Function(T data) builder,
) => switch (value) {
  // Pendant un rechargement, la liste déjà là reste affichée.
  AsyncValue(hasValue: true) => builder(value.requireValue),
  AsyncError() => LumiereTile(
    child: Text(AppLocalizations.of(context).consoleLoadError),
  ),
  _ => const Padding(
    padding: EdgeInsets.all(16),
    child: Center(child: CircularProgressIndicator()),
  ),
};

class _ScamList extends ConsumerWidget {
  const new({required this.onEdit});

  final ValueChanged<RemoteScam> onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    return adminLoading(context, ref.watch(adminScamsProvider), (scams) {
      if (scams.isEmpty) return SoftCard(child: Text(l10n.contentsNoScam));
      return GroupedCard(
        children: [
          for (final scam in scams)
            CardRow(
              leading: Icon(
                scam.published ? SafeIcons.lightbulb : SafeIcons.visibilityOff,
                color: scam.published ? colors.warning : colors.textSecondary,
              ),
              title: scam.alert.title,
              subtitle: [
                alertDate(scam.alert.since),
                if (!scam.published) l10n.contentsWithdrawn,
                ?scam.alert.source,
              ].join(' · '),
              trailing: PopupMenuButton<String>(
                tooltip: l10n.contentsActions,
                onSelected: (choice) async {
                  if (choice == 'edit') return onEdit(scam);
                  await runAdminAction(
                    context,
                    ref,
                    choice == 'withdraw'
                        ? {'action': 'arnaque_retirer', 'id': scam.alert.id}
                        : {
                            'action': 'arnaque_enregistrer',
                            'id': scam.alert.id,
                            'title': scam.alert.title,
                            'summary': scam.alert.summary,
                            'signs': scam.alert.signs,
                            'since': scam.alert.since
                                .toIso8601String()
                                .substring(0, 10),
                            'source': scam.alert.source,
                          },
                  );
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'edit', child: Text(l10n.consoleEdit)),
                  if (scam.published)
                    PopupMenuItem(
                      value: 'withdraw',
                      child: Text(l10n.adminRetract),
                    )
                  else
                    PopupMenuItem(
                      value: 'republish',
                      child: Text(l10n.consoleRepublish),
                    ),
                ],
              ),
            ),
        ],
      );
    });
  }
}

class _AnnouncementList extends ConsumerWidget {
  const new({required this.onEdit});

  final ValueChanged<Announcement> onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final now = DateTime.now();
    return adminLoading(context, ref.watch(adminAnnouncementsProvider), (list) {
      if (list.isEmpty) {
        return SoftCard(child: Text(l10n.contentsNoAnnouncement));
      }
      return GroupedCard(
        children: [
          for (final a in list)
            CardRow(
              leading: Icon(
                a.important ? SafeIcons.campaign : SafeIcons.info,
                color: a.important ? colors.danger : colors.info,
              ),
              title: a.title,
              subtitle: [
                if (!a.published)
                  l10n.contentsWithdrawn
                else if (a.endsAt case final end? when end.isBefore(now))
                  l10n.contentsEnded
                else if (a.endsAt case final end?)
                  l10n.alertUntil(alertDate(end))
                else
                  l10n.contentsOngoing,
              ].join(' · '),
              trailing: PopupMenuButton<String>(
                tooltip: l10n.contentsActions,
                onSelected: (choice) async {
                  if (choice == 'edit') return onEdit(a);
                  await runAdminAction(context, ref, {
                    'action': 'annonce_retirer',
                    'id': a.id,
                  });
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'edit', child: Text(l10n.consoleEdit)),
                  if (a.published)
                    PopupMenuItem(
                      value: 'withdraw',
                      child: Text(l10n.adminRetract),
                    ),
                ],
              ),
            ),
        ],
      );
    });
  }
}

/// Durées proposées pour une date de fin (annonces, alertes).
const contentDurations = [1, 7, 30];

class _ScamDialog extends StatefulWidget {
  const new({this.scam});

  final RemoteScam? scam;

  @override
  State<_ScamDialog> createState() => _ScamDialogState();
}

class _ScamDialogState extends State<_ScamDialog> {
  late final _title = TextEditingController(text: widget.scam?.alert.title);
  late final _summary = TextEditingController(text: widget.scam?.alert.summary);
  late final _signs = TextEditingController(
    text: widget.scam?.alert.signs.join('\n'),
  );
  late final _source = TextEditingController(text: widget.scam?.alert.source);
  late var _image = ContentImageValue(
    path: widget.scam?.image?.path,
    alt: widget.scam?.image?.alt ?? '',
  );

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _signs.dispose();
    _source.dispose();
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().length >= 3 &&
      _summary.text.trim().length >= 10 &&
      _signs.text.split('\n').where((s) => s.trim().isNotEmpty).length <= 5 &&
      _image.valid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        widget.scam == null ? l10n.contentsNewScam : l10n.consoleEdit,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              maxLength: 80,
              decoration: InputDecoration(labelText: l10n.adminAlertTitle),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _summary,
              maxLength: 400,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(labelText: l10n.contentsSummary),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _signs,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: l10n.contentsSigns,
                helperText: l10n.contentsSignsHelp,
              ),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _source,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: l10n.contentsSource,
                helperText: l10n.contentsSourceHelp,
              ),
            ),
            ContentImageField(
              initial: _image,
              onChanged: (v) => setState(() => _image = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(context, {
                  'id': ?widget.scam?.alert.id,
                  'title': _title.text.trim(),
                  'summary': _summary.text.trim(),
                  'signs': [
                    for (final s in _signs.text.split('\n'))
                      if (s.trim().isNotEmpty) s.trim(),
                  ],
                  if (widget.scam case final s?)
                    'since': s.alert.since.toIso8601String().substring(0, 10),
                  if (_source.text.trim().isNotEmpty)
                    'source': _source.text.trim(),
                  ..._image.fields,
                })
              : null,
          child: Text(l10n.adminPublish),
        ),
      ],
    );
  }
}

class _AnnouncementDialog extends StatefulWidget {
  const new({this.announcement});

  final Announcement? announcement;

  @override
  State<_AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<_AnnouncementDialog> {
  late final _title = TextEditingController(text: widget.announcement?.title);
  late final _body = TextEditingController(text: widget.announcement?.body);
  late bool _important = widget.announcement?.important ?? false;
  late var _image = ContentImageValue(
    path: widget.announcement?.image?.path,
    alt: widget.announcement?.image?.alt ?? '',
  );

  /// Durée en jours ; `null` : sans date de fin.
  int? _days = 7;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().length >= 3 &&
      _body.text.trim().length >= 10 &&
      _image.valid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        widget.announcement == null
            ? l10n.contentsNewAnnouncement
            : l10n.consoleEdit,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              maxLength: 80,
              decoration: InputDecoration(labelText: l10n.adminAlertTitle),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _body,
              maxLength: 400,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(labelText: l10n.adminAlertBody),
              onChanged: (_) => setState(() {}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.contentsImportant),
              value: _important,
              onChanged: withTap((v) => setState(() => _important = v)),
            ),
            DropdownButtonFormField<int?>(
              initialValue: _days,
              decoration: InputDecoration(labelText: l10n.contentsDuration),
              items: [
                for (final d in contentDurations)
                  DropdownMenuItem(
                    value: d,
                    child: Text(l10n.contentsDays('$d')),
                  ),
                DropdownMenuItem(child: Text(l10n.contentsNoEnd)),
              ],
              onChanged: (v) => setState(() => _days = v),
            ),
            ContentImageField(
              initial: _image,
              onChanged: (v) => setState(() => _image = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(context, {
                  'id': ?widget.announcement?.id,
                  'title': _title.text.trim(),
                  'body': _body.text.trim(),
                  'level': _important ? 'important' : 'info',
                  'ends_at': ?(_days == null
                      ? null
                      : DateTime.now()
                            .toUtc()
                            .add(Duration(days: _days!))
                            .toIso8601String()),
                  ..._image.fields,
                })
              : null,
          child: Text(l10n.adminPublish),
        ),
      ],
    );
  }
}

/// Réglages à distance (administrateurs) : maintenance, version minimale,
/// fonctions activables.
class _SettingsCard extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(remoteSettingsProvider);
    Future<void> save(String key, Map<String, Object?> value) => runAdminAction(
      context,
      ref,
      {'action': 'reglage', 'key': key, 'value': value},
    );
    Map<String, Object?> features(String key, bool value) => {
      for (final k in const ['signalements', 'audit_ia', 'photos'])
        k: k == key ? value : settings.allows(k),
    };
    return GroupedCard(
      children: [
        SwitchListTile(
          secondary: const Icon(SafeIcons.tune),
          title: Text(l10n.contentsMaintenance),
          subtitle: Text(
            settings.maintenance && settings.maintenanceMessage.isNotEmpty
                ? settings.maintenanceMessage
                : l10n.contentsMaintenanceHint,
          ),
          value: settings.maintenance,
          onChanged: withTap((on) async {
            final message = on
                ? await showDialog<String>(
                    context: context,
                    builder: (context) => _MessageDialog(
                      title: l10n.contentsMaintenance,
                      initial: settings.maintenanceMessage,
                    ),
                  )
                : '';
            if (message == null || !context.mounted) return;
            await save('maintenance', {'active': on, 'message': message});
          }),
        ),
        ListTile(
          leading: const Icon(SafeIcons.systemUpdate),
          title: Text(l10n.contentsMinVersion),
          subtitle: Text(
            settings.minBuild == 0
                ? l10n.contentsMinVersionNone
                : l10n.contentsMinVersionBuild('${settings.minBuild}'),
          ),
          trailing: const Icon(SafeIcons.chevronRight),
          onTap: () async {
            final build = await ref.read(appBuildNumberProvider.future);
            if (!context.mounted) return;
            final value = await showDialog<int>(
              context: context,
              builder: (context) =>
                  _BuildDialog(initial: settings.minBuild, current: build),
            );
            if (value == null || !context.mounted) return;
            await save('min_version', {
              'build': value,
              'message': settings.minVersionMessage,
            });
          },
        ),
        for (final (key, label, icon) in [
          ('signalements', l10n.contentsFeatureReports, SafeIcons.campaign),
          ('photos', l10n.contentsFeaturePhotos, SafeIcons.photoLibrary),
          ('audit_ia', l10n.contentsFeatureAi, SafeIcons.magic),
        ])
          SwitchListTile(
            secondary: Icon(icon),
            title: Text(label),
            value: settings.allows(key),
            onChanged: withTap((on) => save('features', features(key, on))),
          ),
      ],
    );
  }
}

class _MessageDialog extends StatefulWidget {
  const new({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_MessageDialog> createState() => _MessageDialogState();
}

class _MessageDialogState extends State<_MessageDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        maxLength: 200,
        maxLines: 3,
        decoration: InputDecoration(labelText: l10n.contentsMessage),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(l10n.consoleSave),
        ),
      ],
    );
  }
}

class _BuildDialog extends StatefulWidget {
  const new({required this.initial, this.current});

  final int initial;
  final int? current;

  @override
  State<_BuildDialog> createState() => _BuildDialogState();
}

class _BuildDialogState extends State<_BuildDialog> {
  late final _controller = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = int.tryParse(_controller.text.trim());
    return AlertDialog(
      title: Text(l10n.contentsMinVersion),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: l10n.contentsBuildNumber,
          helperText: widget.current == null
              ? l10n.contentsBuildHelp
              : l10n.contentsBuildCurrent('${widget.current}'),
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: value != null && value >= 0 && value < 100000
              ? () => Navigator.pop(context, value)
              : null,
          child: Text(l10n.consoleSave),
        ),
      ],
    );
  }
}
