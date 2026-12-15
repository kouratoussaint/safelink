import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/iphone_store.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/skeleton.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/account_screen.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/reject_reason.dart';
import 'package:safelink/features/community/report_analysis_view.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// « Mes signalements » (maquette validée le 09/12/2026) : chiffres, « En
// cours » et « Archivés », une carte par signalement avec son état ; menu
// « ⋯ » ou appui long : modifier et renvoyer, archiver, supprimer.

/// Élément signalé tel qu'il est montré : lien sans « https:// » ni point
/// cliquable, numéro groupé, extrait entre guillemets.
String myReportTitle(MyReport report) => switch (report.kind) {
  ReportKind.phone => groupDigits(report.element),
  ReportKind.link =>
    report.element
        .replaceFirst(RegExp('^https?://'), '')
        .replaceAll('.', '[.]'),
  ReportKind.message ||
  ReportKind.photo => '« ${report.excerpt ?? report.element} »',
  _ => report.element,
};

IconData _kindIcon(ReportKind kind) => switch (kind) {
  ReportKind.link => SafeIcons.link,
  ReportKind.phone => SafeIcons.phone,
  ReportKind.message => SafeIcons.sms,
  ReportKind.document => SafeIcons.description,
  ReportKind.app => iphoneApp ? SafeIcons.apps : SafeIcons.android,
  ReportKind.photo => SafeIcons.photoLibrary,
};

String _date(DateTime at) {
  final d = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// Écran « Mes signalements ».
class MyReportsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends ConsumerState<MyReportsScreen> {
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final reports = ref.watch(myReportsProvider);
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(title: Text(l10n.accountMyReports)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(myReportsProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              LumiereSpace.screen,
              8,
              LumiereSpace.screen,
              32,
            ),
            children: switch (reports) {
              AsyncData(:final value) when value.isEmpty => [
                LumiereTile(child: Text(l10n.accountMyReportsEmpty)),
              ],
              AsyncData(:final value) => _content(context, value),
              AsyncError() => [
                LumiereTile(child: Text(l10n.accountMyReportsError)),
              ],
              _ => const [
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: SkeletonList(rows: 3),
                ),
              ],
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, List<MyReport> all) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final current = all.where((r) => !r.archived).toList();
    final archived = all.where((r) => r.archived).toList();
    final shown = _archived ? archived : current;
    Widget figure(int value, String label, Color color) => Expanded(
      child: Semantics(
        container: true,
        label: '$label : $value',
        child: ExcludeSemantics(
          child: LumiereTile(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style: LumiereType.section(context)
                      .copyWith(fontSize: 22, color: color),
                ),
                Text(label, style: LumiereType.meta(context)),
              ],
            ),
          ),
        ),
      ),
    );
    return [
      Row(
        children: [
          figure(all.length, l10n.myReportsSent, t.ink),
          const SizedBox(width: 8),
          figure(
            all.where((r) => r.validated).length,
            l10n.myReportsPublished,
            t.success,
          ),
          const SizedBox(width: 8),
          figure(
            all.where((r) => r.pending).length,
            l10n.myReportsInReview,
            t.attention,
          ),
        ],
      ),
      const SizedBox(height: 16),
      SegmentedFilter<bool>(
        choices: [
          (value: false, label: l10n.myReportsCurrent, count: current.length),
          (value: true, label: l10n.myReportsArchived, count: archived.length),
        ],
        selected: _archived,
        onChanged: (v) => setState(() => _archived = v),
      ),
      const SizedBox(height: 16),
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            _archived ? l10n.myReportsNoArchived : l10n.myReportsNoCurrent,
            textAlign: TextAlign.center,
            style: LumiereType.body(context, color: t.muted),
          ),
        ),
      for (final report in shown) ...[
        _ReportCard(report: report),
        const SizedBox(height: 12),
      ],
      const SizedBox(height: 4),
      Text(l10n.myReportsHelp, style: LumiereType.meta(context)),
    ];
  }
}

/// Action sur un signalement.
enum _Action { edit, archive, delete }

class _ReportCard extends ConsumerWidget {
  const new({required this.report});

  final MyReport report;

  Future<void> _run(BuildContext context, WidgetRef ref, _Action action) async {
    final l10n = AppLocalizations.of(context);
    switch (action) {
      case _Action.edit:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MyReportEditScreen(report: report),
          ),
        );
        return;
      case _Action.delete:
        final sure = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.myReportsDeleteTitle),
            content: Text(
              report.validated
                  ? l10n.myReportsDeleteBodyPublished
                  : l10n.myReportsDeleteBody,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.adminCancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.myReportsDelete),
              ),
            ],
          ),
        );
        if (!(sure ?? false) || !context.mounted) return;
      case _Action.archive:
        break;
    }
    if (!context.mounted) return;
    final messenger = Toaster.of(context);
    final api = ref.read(communityApiProvider);
    try {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) return;
      if (action == _Action.delete) {
        await api.deleteMyReport(session, report.id);
      } else {
        await api.archiveMyReport(
          session,
          report.id,
          archived: !report.archived,
        );
      }
      ref.invalidate(myReportsProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (action) {
            _Action.delete => l10n.myReportsDeleted,
            _ when report.archived => l10n.myReportsUnarchived,
            _ => l10n.myReportsArchivedDone,
          }),
        ),
      );
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(accountErrorText(e, l10n))),
      );
    }
  }

  List<(_Action, IconData, String)> _actions(AppLocalizations l10n) => [
    if (report.editable)
      (_Action.edit, SafeIcons.notePencil, l10n.myReportsEdit),
    (
      _Action.archive,
      SafeIcons.archive,
      report.archived ? l10n.myReportsUnarchive : l10n.myReportsArchive,
    ),
    (_Action.delete, SafeIcons.delete, l10n.myReportsDelete),
  ];

  Future<void> _sheet(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final chosen = await showModalBottomSheet<_Action>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (action, icon, label) in _actions(l10n))
              ListTile(
                leading: Icon(
                  icon,
                  color: action == _Action.delete ? t.danger : null,
                ),
                title: Text(
                  label,
                  style: action == _Action.delete
                      ? TextStyle(color: t.danger)
                      : null,
                ),
                onTap: () => Navigator.pop(context, action),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && context.mounted) await _run(context, ref, chosen);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final alertReports = report.alertReports;
    return Semantics(
      onTapHint: l10n.myReportOpen,
      onLongPressHint: l10n.myReportsActions,
      child: LumiereTile(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MyReportScreen(id: report.id, initial: report),
          ),
        ),
        child: GestureDetector(
          onLongPress: () => _sheet(context, ref),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconBadge(_kindIcon(report.kind), size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          myReportTitle(report),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: LumiereType.card(context),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${reportMotiveLabel(report.motive, l10n)} · '
                          '${_date(report.createdAt)}',
                          style: LumiereType.meta(context),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<_Action>(
                    tooltip: l10n.myReportsActions,
                    icon: Icon(SafeIcons.moreHoriz, color: t.ink2),
                    onSelected: (action) => _run(context, ref, action),
                    itemBuilder: (context) => [
                      for (final (action, icon, label) in _actions(l10n))
                        PopupMenuItem(
                          value: action,
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                size: 20,
                                color: action == _Action.delete
                                    ? t.danger
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Text(label),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _StatusPill(report: report),
              if (report.validated && alertReports != null) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.myReportsReach(alertReports, report.alertConfirmations),
                  style: LumiereType.small(context),
                ),
              ],
              if (report.rejected) ...[
                const SizedBox(height: 8),
                _TeamReply(report: report),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(SafeIcons.notePencil),
                    label: Text(l10n.myReportsEdit),
                    onPressed: () => _run(context, ref, _Action.edit),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// État d'un signalement, en pastille.
class _StatusPill extends StatelessWidget {
  const new({required this.report});

  final MyReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final (label, fg, bg) = switch (report) {
      MyReport(validated: true) => (
        l10n.myReportsStatusPublished,
        t.success,
        t.successSoft,
      ),
      MyReport(rejected: true) => (
        l10n.myReportsStatusRejected,
        t.ink2,
        t.neutralSoft,
      ),
      MyReport(editedAt: _?) => (
        l10n.myReportsStatusEdited,
        t.info,
        t.infoSoft,
      ),
      _ => (l10n.myReportsStatusPending, t.attention, t.attentionSoft),
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(LumiereSpace.radiusPill),
        ),
        child: Text(
          label,
          style: LumiereType.meta(
            context,
            color: fg,
          ).copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

/// Réponse de l'équipe à un signalement refusé : le motif du refus, en
/// mots bienveillants (console du 10/12/2026).
class _TeamReply extends StatelessWidget {
  const new({required this.report});

  final MyReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final reason = RejectReason.of(report.rejectReason);
    if (reason == null) {
      return Text(
        l10n.myReportsRejectedHint,
        style: LumiereType.small(context),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.neutralSoft,
        borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.reportReplyTitle,
              style: LumiereType.small(
                context,
                color: t.ink,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(reason.reply(l10n), style: LumiereType.small(context)),
          ],
        ),
      ),
    );
  }
}

/// Fiche d'un signalement : ce qui a été envoyé, tel qu'au moment du
/// signalement (élément, texte, motif, commentaire, analyse jointe), et
/// « Modifier et renvoyer » tant qu'il peut l'être.
class MyReportScreen extends ConsumerWidget {
  const new({required this.id, required this.initial, super.key});

  final String id;

  /// Signalement tel qu'il était dans la liste, montré tout de suite.
  final MyReport initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    // Version à jour après « Modifier et renvoyer ».
    final report =
        ref
            .watch(myReportsProvider)
            .value
            ?.where((r) => r.id == id)
            .firstOrNull ??
        initial;
    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: LumiereSpace.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: LumiereType.section(context)),
          ),
          const SizedBox(height: 8),
          LumiereTile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
    Widget field(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: LumiereType.meta(context)),
          const SizedBox(height: 2),
          Text(value, style: LumiereType.body(context)),
        ],
      ),
    );
    final shown = switch (report.kind) {
      ReportKind.message || ReportKind.photo => switch (report) {
        MyReport(excerpt: final e?) => e,
        MyReport(element: final e) when e != photoElement => e,
        _ => '',
      },
      _ => myReportTitle(report),
    };
    final alertReports = report.alertReports;
    final analysis = report.analysis;
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(title: Text(l10n.myReportFicheTitle)),
      bottomNavigationBar: report.editable
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  8,
                  LumiereSpace.screen,
                  12,
                ),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  icon: const Icon(SafeIcons.notePencil),
                  label: Text(l10n.myReportsEdit),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MyReportEditScreen(report: report),
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            LumiereSpace.screen,
            8,
            LumiereSpace.screen,
            32,
          ),
          children: [
            Row(
              children: [
                IconBadge(_kindIcon(report.kind), size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _StatusPill(report: report),
                      const SizedBox(height: 4),
                      Text(
                        l10n.myReportSent(_date(report.createdAt)),
                        style: LumiereType.meta(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (report.validated && alertReports != null) ...[
              const SizedBox(height: 12),
              Text(
                l10n.myReportsReach(alertReports, report.alertConfirmations),
                style: LumiereType.small(context),
              ),
            ],
            if (report.rejected) ...[
              const SizedBox(height: 12),
              _TeamReply(report: report),
            ],
            section(l10n.myReportWhatSent, [
              SelectableText(shown, style: LumiereType.card(context)),
              if (report.hasImage)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Icon(SafeIcons.photoLibrary, size: 18, color: t.ink2),
                      const SizedBox(width: 6),
                      Text(
                        l10n.myReportCapture,
                        style: LumiereType.small(context),
                      ),
                    ],
                  ),
                ),
              field(
                l10n.myReportMotive,
                reportMotiveLabel(report.motive, l10n),
              ),
              if (report.comment case final c? when c.trim().isNotEmpty)
                field(l10n.myReportComment, c),
            ]),
            section(l10n.myReportShown, [
              if (analysis != null && !analysis.isEmpty)
                ReportAnalysisView(analysis: analysis)
              else
                Text(
                  l10n.myReportNoAnalysis,
                  style: LumiereType.small(context),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Modifier un signalement : motif et commentaire ; il repasse en examen.
class MyReportEditScreen extends ConsumerStatefulWidget {
  const new({required this.report, super.key});

  final MyReport report;

  @override
  ConsumerState<MyReportEditScreen> createState() => _MyReportEditScreenState();
}

class _MyReportEditScreenState extends ConsumerState<MyReportEditScreen> {
  late ReportMotive _motive = widget.report.motive;
  late final _comment = TextEditingController(
    text: widget.report.comment ?? '',
  );

  /// Texte d'un signalement « photo », corrigé ici aussi.
  bool get _photo => widget.report.kind == ReportKind.photo;
  late final _text = TextEditingController(
    text: switch (widget.report) {
      MyReport(excerpt: final e?) => e,
      MyReport(element: final e) when e != photoElement => e,
      _ => '',
    },
  );
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final navigator = Navigator.of(context);
    setState(() => _sending = true);
    try {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) return;
      await ref
          .read(communityApiProvider)
          .editMyReport(
            session,
            widget.report.id,
            motive: _motive,
            comment: _comment.text.trim(),
            text: _photo ? _text.text.trim() : null,
          );
      ref.invalidate(myReportsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.myReportsResent)));
      navigator.pop();
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(accountErrorText(e, l10n))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final report = widget.report;
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(title: Text(l10n.myReportsEditTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            LumiereSpace.screen,
            8,
            LumiereSpace.screen,
            32,
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.infoSoft,
                borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(SafeIcons.info, color: t.info),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.myReportsEditInfo,
                      style: LumiereType.body(context, color: t.info),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            LumiereTile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_photo)
                    TextField(
                      controller: _text,
                      minLines: 3,
                      maxLines: 8,
                      maxLength: maxReportElement,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: l10n.reportPhotoText,
                        helperText: l10n.reportPhotoTextHelp,
                        helperMaxLines: 4,
                        alignLabelWithHint: true,
                      ),
                    )
                  else ...[
                    Text(l10n.myReportsWhat, style: LumiereType.small(context)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: t.neutralSoft,
                        borderRadius: BorderRadius.circular(
                          LumiereSpace.radiusControl,
                        ),
                      ),
                      child: Text(
                        myReportTitle(report),
                        style: LumiereType.body(context),
                      ),
                    ),
                  ],
                  if (report.hasImage) ...[
                    const SizedBox(height: 6),
                    Text(
                      l10n.myReportsImageKept,
                      style: LumiereType.meta(context),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(l10n.myReportsMotive, style: LumiereType.small(context)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final motive in ReportMotive.values)
                        ChoiceChip(
                          label: Text(reportMotiveLabel(motive, l10n)),
                          selected: _motive == motive,
                          onSelected: (_) => setState(() => _motive = motive),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _comment,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: l10n.myReportsComment,
                      helperText: l10n.myReportsCommentHelp,
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _sending ? null : _send,
              child: Text(l10n.myReportsResend),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(l10n.adminCancel),
            ),
          ],
        ),
      ),
    );
  }
}
