import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/skeleton.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/admin/admin_catalog.dart';
import 'package:safelink/features/admin/admin_numbers.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/admin/console_form.dart';
import 'package:safelink/features/admin/content_fiche.dart';
import 'package:safelink/features/admin/content_image.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/announcement_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/features/community/remote_content.dart';
import 'package:safelink/features/tips/scam_alerts.dart' show ScamAlertView;
import 'package:safelink/l10n/generated/app_localizations.dart';

// Onglet « Contenus » de la console (étape 4a, choix E1 du porteur) :
// arnaques du moment publiées sans nouvelle version de l'appli, annonces
// montrées à l'Accueil et, pour les administrateurs, réglages à distance.

/// Onglet « Contenus ».
/// Rubriques de l'onglet « Contenus » (cartes, console du 10/12/2026).
enum ContentKind {
  scams,
  announcements,
  tips,
  quiz,
  brands,
  numbers;

  /// Réservée aux administrateurs.
  bool get adminOnly => this == brands || this == numbers;
}

class AdminContentsTab extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final admin = ref.watch(accountProvider).value?.isAdmin ?? false;
    final scams = ref.watch(adminScamsProvider).value;
    final announcements = ref.watch(adminAnnouncementsProvider).value;
    final tips = ref.watch(adminContentRowsProvider(TeamTables.tips)).value;
    final quiz = ref.watch(adminContentRowsProvider(TeamTables.quiz)).value;
    final brands = admin
        ? ref.watch(adminContentRowsProvider(TeamTables.brands)).value
        : null;
    final numbers = admin ? ref.watch(adminNumbersProvider).value : null;
    final now = DateTime.now();
    String? count(List<Object?>? list, String Function(int) text) =>
        list == null ? null : text(list.length);
    final cards = [
      (
        ContentKind.scams,
        SafeIcons.warning,
        IconFamily.danger,
        l10n.contentsScams,
        scams == null
            ? null
            : l10n.contentsCardScams(
                scams.where((s) => s.visibleAt(now)).length,
                scams.where((s) => !s.published).length,
              ),
      ),
      (
        ContentKind.announcements,
        SafeIcons.campaign,
        IconFamily.amber,
        l10n.contentsAnnouncements,
        announcements == null
            ? null
            : l10n.contentsCardAnnouncements(
                announcements.where((a) => a.visibleAt(now)).length,
              ),
      ),
      (
        ContentKind.tips,
        SafeIcons.lightbulb,
        IconFamily.success,
        l10n.contentsTips,
        count(tips, l10n.contentsCardTips),
      ),
      (
        ContentKind.quiz,
        SafeIcons.help,
        IconFamily.violet,
        l10n.contentsQuiz,
        count(quiz, l10n.contentsCardQuiz),
      ),
      if (admin) ...[
        (
          ContentKind.brands,
          SafeIcons.verified,
          IconFamily.info,
          l10n.contentsBrands,
          count(brands, l10n.contentsCardBrands),
        ),
        (
          ContentKind.numbers,
          SafeIcons.call,
          IconFamily.accent,
          l10n.numbersTitle,
          numbers == null ? null : l10n.numbersCount(numbers.length),
        ),
      ],
    ];
    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(adminScamsProvider)
          ..invalidate(adminAnnouncementsProvider)
          ..invalidate(adminContentRowsProvider)
          ..invalidate(adminNumbersProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(l10n.contentsHubLead, style: LumiereType.body(context)),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (kind, icon, family, title, subtitle) in cards)
                    SizedBox(
                      width: width,
                      child: LumiereTile(
                        onTap: () => _open(context, kind, title),
                        child: SizedBox(
                          height: 96,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconBadge(icon, family: family, size: 40),
                              const Spacer(),
                              Text(title, style: LumiereType.card(context)),
                              Text(
                                subtitle ?? '…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: LumiereType.meta(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, ContentKind kind, String title) {
    final navigator = Navigator.of(context, rootNavigator: true);
    if (kind == ContentKind.numbers) {
      navigator
          .push(
            MaterialPageRoute<void>(builder: (_) => const AdminNumbersScreen()),
          )
          .ignore();
      return;
    }
    navigator
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ContentSectionScreen(kind: kind, title: title),
          ),
        )
        .ignore();
  }
}

/// Une rubrique des contenus sur son propre écran.
class ContentSectionScreen extends ConsumerWidget {
  const new({required this.kind, required this.title, super.key});

  final ContentKind kind;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final body = switch (kind) {
      ContentKind.scams => [
        ContentHeader(
          icon: SafeIcons.lightbulb,
          title: l10n.contentsScams,
          hint: l10n.contentsScamsHint,
          action: FilledButton.tonalIcon(
            icon: const Icon(SafeIcons.newItem),
            label: Text(l10n.contentsNewScam),
            onPressed: () => editScam(context, ref, null),
          ),
        ),
        _ScamList(onEdit: (scam) => editScam(context, ref, scam)),
      ],
      ContentKind.announcements => [
        ContentHeader(
          icon: SafeIcons.campaign,
          title: l10n.contentsAnnouncements,
          hint: l10n.contentsAnnouncementsHint,
          action: FilledButton.tonalIcon(
            icon: const Icon(SafeIcons.newItem),
            label: Text(l10n.contentsNewAnnouncement),
            onPressed: () => editAnnouncement(context, ref, null),
          ),
        ),
        _AnnouncementList(onEdit: (a) => editAnnouncement(context, ref, a)),
      ],
      ContentKind.tips => [const AdminCatalogSections(part: CatalogPart.tips)],
      ContentKind.quiz => [const AdminCatalogSections(part: CatalogPart.quiz)],
      ContentKind.brands => [
        const AdminCatalogSections(part: CatalogPart.brands),
      ],
      ContentKind.numbers => [const AdminNumbersSection()],
    };
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                LumiereSpace.screen,
                8,
                LumiereSpace.screen,
                4,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: SafeIcons.arrowBack,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: LumiereType.section(context)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref
                    ..invalidate(adminScamsProvider)
                    ..invalidate(adminAnnouncementsProvider)
                    ..invalidate(adminContentRowsProvider);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: body,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nouvelle arnaque du moment ([scam] nul) ou modification.
Future<bool> editScam(
  BuildContext context,
  WidgetRef ref,
  RemoteScam? scam,
) async {
  final result = await openConsoleForm<Map<String, Object?>>(
    context,
    _ScamDialog(scam: scam),
  );
  if (result == null || !context.mounted) return false;
  final reply = await runAdminAction(context, ref, {
    'action': 'arnaque_enregistrer',
    ...result,
  });
  return reply != null;
}

/// Nouvelle annonce ([announcement] nulle) ou modification.
Future<bool> editAnnouncement(
  BuildContext context,
  WidgetRef ref,
  Announcement? announcement,
) async {
  final result = await openConsoleForm<Map<String, Object?>>(
    context,
    _AnnouncementDialog(announcement: announcement),
  );
  if (result == null || !context.mounted) return false;
  final reply = await runAdminAction(context, ref, {
    'action': 'annonce_enregistrer',
    ...result,
  });
  return reply != null;
}

/// Arnaque du moment republiée (ou publiée tout de suite) telle quelle,
/// image comprise.
Map<String, Object?> scamRepublish(RemoteScam scam) => {
  'action': 'arnaque_enregistrer',
  'id': scam.alert.id,
  'title': scam.alert.title,
  'summary': scam.alert.summary,
  'signs': scam.alert.signs,
  'since': scam.alert.since.toIso8601String().substring(0, 10),
  'source': scam.alert.source,
  'published': true,
  'image_path': scam.image?.path,
  'image_alt': scam.image?.alt,
};

/// Annonce republiée (ou publiée tout de suite) telle quelle : elle
/// commence maintenant et garde sa fin si elle est à venir.
Map<String, Object?> announcementRepublish(Announcement a, DateTime now) => {
  'action': 'annonce_enregistrer',
  'id': a.id,
  'title': a.title,
  'body': a.body,
  'level': a.important ? 'important' : 'info',
  if (a.endsAt case final end? when end.isAfter(now))
    'ends_at': end.toUtc().toIso8601String(),
  'published': true,
  'image_path': a.image?.path,
  'image_alt': a.image?.alt,
};

/// Fiche d'une arnaque du moment dans la console.
class ScamFicheScreen extends ConsumerWidget {
  const new({required this.scam, super.key});

  final RemoteScam scam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final scheduled = scam.published && (scam.publishAt?.isAfter(now) ?? false);
    final (status, tone) = !scam.published
        ? (l10n.ficheHidden, FicheTone.hidden)
        : scheduled
        ? (
            l10n.ficheScheduled(publishDate(scam.publishAt!)),
            FicheTone.scheduled,
          )
        : (l10n.ficheInAlerts, FicheTone.live);
    Future<bool> run(Map<String, Object?> action) async =>
        await runAdminAction(context, ref, action) != null;
    return ContentFicheScreen(
      title: l10n.contentsScams,
      status: status,
      tone: tone,
      preview: ScamAlertView(
        alert: scam.alert,
        image: scam.image,
        listen: false,
      ),
      infos: [
        (l10n.ficheSince, alertDate(scam.alert.since)),
        if (scam.alert.source case final source?) (l10n.contentsSource, source),
        if (scam.updatedAt case final at?) (l10n.ficheUpdated, publishDate(at)),
      ],
      secondary: switch ((scam.published, scheduled)) {
        (true, false) => FicheAction(
          label: l10n.adminRetract,
          icon: SafeIcons.visibilityOff,
          destructive: true,
          run: (_) => run({'action': 'arnaque_retirer', 'id': scam.alert.id}),
        ),
        (true, true) => FicheAction(
          label: l10n.publishNow,
          icon: SafeIcons.play,
          run: (_) => run(scamRepublish(scam)),
        ),
        _ => FicheAction(
          label: l10n.consoleRepublish,
          icon: SafeIcons.visibility,
          run: (_) => run(scamRepublish(scam)),
        ),
      },
      primary: FicheAction(
        label: l10n.consoleEdit,
        icon: SafeIcons.edit,
        run: (context) => editScam(context, ref, scam),
      ),
    );
  }
}

/// Fiche d'une annonce dans la console.
class AnnouncementFicheScreen extends ConsumerWidget {
  const new({required this.announcement, super.key});

  final Announcement announcement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final a = announcement;
    final now = DateTime.now();
    final scheduled = a.published && (a.startsAt?.isAfter(now) ?? false);
    final ended = a.endsAt?.isBefore(now) ?? false;
    final live = a.visibleAt(now);
    final (status, tone) = !a.published
        ? (l10n.ficheHidden, FicheTone.hidden)
        : scheduled
        ? (l10n.ficheScheduled(publishDate(a.startsAt!)), FicheTone.scheduled)
        : ended
        ? (l10n.ficheEnded(alertDate(a.endsAt!)), FicheTone.hidden)
        : a.endsAt != null
        ? (
            l10n.ficheUntil(l10n.ficheOnHome, alertDate(a.endsAt!)),
            FicheTone.live,
          )
        : (l10n.ficheOnHome, FicheTone.live);
    Future<bool> run(Map<String, Object?> action) async =>
        await runAdminAction(context, ref, action) != null;
    return ContentFicheScreen(
      title: l10n.announcementTitle,
      status: status,
      tone: tone,
      preview: AnnouncementView(announcement: a, listen: false),
      infos: [
        if (a.startsAt case final at?) (l10n.ficheStart, publishDate(at)),
        if (a.endsAt case final at?) (l10n.ficheEnd, publishDate(at)),
        if (a.updatedAt case final at?) (l10n.ficheUpdated, publishDate(at)),
      ],
      secondary: live
          ? FicheAction(
              label: l10n.adminRetract,
              icon: SafeIcons.visibilityOff,
              destructive: true,
              run: (_) => run({'action': 'annonce_retirer', 'id': a.id}),
            )
          : FicheAction(
              label: scheduled ? l10n.publishNow : l10n.consoleRepublish,
              icon: scheduled ? SafeIcons.play : SafeIcons.visibility,
              run: (_) => run(announcementRepublish(a, now)),
            ),
      primary: FicheAction(
        label: l10n.consoleEdit,
        icon: SafeIcons.edit,
        run: (context) => editAnnouncement(context, ref, a),
      ),
    );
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
  _ => const Padding(padding: EdgeInsets.all(16), child: SkeletonList(rows: 3)),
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
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ScamFicheScreen(scam: scam),
                ),
              ),
              subtitle: [
                alertDate(scam.alert.since),
                if (!scam.published)
                  l10n.contentsDraftOrWithdrawn
                else if (scam.publishAt case final at?
                    when at.isAfter(DateTime.now()))
                  l10n.contentsScheduled(publishDate(at)),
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
                        : scamRepublish(scam),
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
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AnnouncementFicheScreen(announcement: a),
                ),
              ),
              subtitle: [
                if (!a.published)
                  l10n.contentsDraftOrWithdrawn
                else if (a.startsAt case final at? when at.isAfter(now))
                  l10n.contentsScheduled(publishDate(at))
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

  late PublishMode _mode = switch (widget.scam) {
    RemoteScam(published: false) => PublishMode.draft,
    RemoteScam(:final publishAt?) when publishAt.isAfter(DateTime.now()) =>
      PublishMode.schedule,
    _ => PublishMode.now,
  };
  late DateTime? _at = widget.scam?.publishAt;

  bool get _valid =>
      _title.text.trim().length >= 3 &&
      _summary.text.trim().length >= 10 &&
      _signs.text.split('\n').where((s) => s.trim().isNotEmpty).length <= 5 &&
      _image.valid &&
      (_mode != PublishMode.schedule || _at != null);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConsoleFormPage(
      title: widget.scam == null ? l10n.contentsNewScam : l10n.consoleEdit,
      submitLabel: publishLabel(_mode, l10n),
      onSubmit: _valid ? _submit : null,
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
        const SizedBox(height: 16),
        PublicationChoice(
          mode: _mode,
          at: _at,
          onChanged: (mode, at) => setState(() {
            _mode = mode;
            _at = at;
          }),
        ),
      ],
    );
  }

  void _submit() => Navigator.pop(context, {
    'id': ?widget.scam?.alert.id,
    'title': _title.text.trim(),
    'summary': _summary.text.trim(),
    'signs': [
      for (final s in _signs.text.split('\n'))
        if (s.trim().isNotEmpty) s.trim(),
    ],
    if (widget.scam case final s?)
      'since': s.alert.since.toIso8601String().substring(0, 10),
    if (_source.text.trim().isNotEmpty) 'source': _source.text.trim(),
    'published': _mode != PublishMode.draft,
    'publish_at': _mode == PublishMode.schedule
        ? _at?.toUtc().toIso8601String()
        : null,
    ..._image.fields,
  });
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

  late PublishMode _mode = switch (widget.announcement) {
    Announcement(published: false) => PublishMode.draft,
    Announcement(:final startsAt?) when startsAt.isAfter(DateTime.now()) =>
      PublishMode.schedule,
    _ => PublishMode.now,
  };
  late DateTime? _at = widget.announcement?.startsAt;

  bool get _valid =>
      _title.text.trim().length >= 3 &&
      _body.text.trim().length >= 10 &&
      _image.valid &&
      (_mode != PublishMode.schedule || _at != null);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConsoleFormPage(
      title: widget.announcement == null
          ? l10n.contentsNewAnnouncement
          : l10n.consoleEdit,
      submitLabel: publishLabel(_mode, l10n),
      onSubmit: _valid ? _submit : null,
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
              DropdownMenuItem(value: d, child: Text(l10n.contentsDays('$d'))),
            DropdownMenuItem(child: Text(l10n.contentsNoEnd)),
          ],
          onChanged: (v) => setState(() => _days = v),
        ),
        ContentImageField(
          initial: _image,
          onChanged: (v) => setState(() => _image = v),
        ),
        const SizedBox(height: 16),
        PublicationChoice(
          mode: _mode,
          at: _at,
          onChanged: (mode, at) => setState(() {
            _mode = mode;
            _at = at;
          }),
        ),
      ],
    );
  }

  void _submit() {
    // La durée compte à partir du début, programmé ou non.
    final start = _mode == PublishMode.schedule && _at != null
        ? _at!
        : DateTime.now();
    Navigator.pop(context, {
      'id': ?widget.announcement?.id,
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'level': _important ? 'important' : 'info',
      'ends_at': ?(_days == null
          ? null
          : start.toUtc().add(Duration(days: _days!)).toIso8601String()),
      'published': _mode != PublishMode.draft,
      if (_mode == PublishMode.schedule && _at != null)
        'starts_at': _at!.toUtc().toIso8601String(),
      ..._image.fields,
    });
  }
}

/// « Réglages de l'appli » (administrateurs) : état en tête, puis
/// maintenance, version minimale et fonctions (console du 10/12/2026).
class AppSettingsTab extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final settings = ref.watch(remoteSettingsProvider);
    final normal =
        !settings.maintenance &&
        settings.minBuild == 0 &&
        const ['signalements', 'audit_ia', 'photos'].every(settings.allows);
    final (color, soft, icon, text) = settings.maintenance
        ? (
            t.danger,
            t.dangerSoft,
            SafeIcons.warning,
            l10n.appSettingsMaintenanceOn,
          )
        : normal
        ? (
            t.success,
            t.successSoft,
            SafeIcons.checkCircle,
            l10n.appSettingsNormal,
          )
        : (
            t.attention,
            t.attentionSoft,
            SafeIcons.info,
            l10n.appSettingsChanged,
          );
    return RefreshIndicator(
      onRefresh: () => ref.read(remoteSettingsProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: soft,
              borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(icon, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      text,
                      style: LumiereType.body(
                        context,
                        color: color,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(l10n.contentsSettingsHint, style: LumiereType.small(context)),
          const SizedBox(height: 12),
          const _SettingsCard(),
        ],
      ),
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
                      title: l10n.appSettingsMaintenanceConfirm,
                      initial: settings.maintenanceMessage,
                      warning: l10n.appSettingsMaintenanceWarning,
                      confirmWord: 'MAINTENANCE',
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
  const new({
    required this.title,
    required this.initial,
    this.warning,
    this.confirmWord,
  });

  final String title;
  final String initial;

  /// Avertissement montré au-dessus du message.
  final String? warning;

  /// Mot à recopier pour confirmer (maintenance).
  final String? confirmWord;

  @override
  State<_MessageDialog> createState() => _MessageDialogState();
}

class _MessageDialogState extends State<_MessageDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _confirmed =>
      widget.confirmWord == null ||
      _confirm.text.trim().toUpperCase() == widget.confirmWord;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final word = widget.confirmWord;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.warning case final w?) ...[
              Text(w, style: LumiereType.small(context, color: t.danger)),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _controller,
              maxLength: 200,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.contentsMessage),
            ),
            if (word != null)
              TextField(
                controller: _confirm,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.appSettingsTypeToConfirm(word),
                ),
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
          style: word == null ? null : LumiereButtons.danger(context),
          onPressed: _confirmed
              ? () => Navigator.pop(context, _controller.text.trim())
              : null,
          child: Text(
            word == null ? l10n.consoleSave : l10n.appSettingsActivate,
          ),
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
