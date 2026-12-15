part of 'admin_console.dart';

// Console, lot A « Mieux décider » (maquettes « Console — 10/12 »
// validées par le porteur le 10/12/2026) : signalements regroupés et triés
// par urgence, examen avec les indices en mots simples et un panneau
// « Enquête », boutons fixes en bas, refus avec un motif, aperçu avant
// publication, « Annuler » pendant 5 secondes puis le signalement suivant.

// --- Groupes et urgence -------------------------------------------------

/// Signalements d'un même élément (même type, même lien, numéro ou texte) :
/// une seule carte, une seule décision pour tous.
final class ReportGroup {
  /// Crée le groupe ; [reports] n'est pas vide.
  new(List<PendingReport> reports)
    : reports = [...reports]
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  /// Du plus ancien au plus récent.
  final List<PendingReport> reports;

  /// Signalement montré : celui avec une capture, sinon le plus récent.
  PendingReport get primary =>
      reports.lastWhere((r) => r.imagePath != null, orElse: () => reports.last);

  /// Identifiants de tous les signalements du groupe.
  List<String> get ids => [for (final r in reports) r.id];

  /// Nombre de signalements de l'élément (y compris ceux déjà examinés).
  int get count => math.max(
    reports.length,
    reports.map((r) => r.duplicates).fold(1, math.max),
  );

  /// Plus ancien signalement du groupe.
  DateTime get oldest => reports.first.createdAt;

  /// Avis le plus grave du groupe.
  String get level =>
      reports.any((r) => r.level == 'danger') ? 'danger' : primary.level;

  /// Vrai si l'un des signalements concerne l'argent mobile.
  bool get money => reports.any((r) => r.motive == ReportMotive.mobileMoney);

  /// Contient le signalement [id].
  bool contains(String id) => reports.any((r) => r.id == id);
}

/// Regroupe [reports] par élément, dans l'ordre de leur première
/// apparition.
List<ReportGroup> groupReports(Iterable<PendingReport> reports) {
  final byKey = <String, List<PendingReport>>{};
  for (final report in reports) {
    (byKey['${report.kind.code}\u0000${report.element}'] ??= []).add(report);
  }
  return [for (final list in byKey.values) ReportGroup(list)];
}

/// Ordre « Plus urgent d'abord » : Danger, puis le nombre de signalements,
/// l'argent mobile, et enfin le plus ancien.
int compareUrgency(ReportGroup a, ReportGroup b) {
  int flag(bool value) => value ? 0 : 1;
  final level = flag(a.level == 'danger') - flag(b.level == 'danger');
  if (level != 0) return level;
  final count = b.count - a.count;
  if (count != 0) return count;
  final money = flag(a.money) - flag(b.money);
  if (money != 0) return money;
  return a.oldest.compareTo(b.oldest);
}

/// Ordre de la file : vrai pour « Plus urgent d'abord » (par défaut).
final NotifierProvider<ValueController<bool>, bool> adminUrgentFirstProvider =
    NotifierProvider(() => ValueController(true));

/// File des signalements à examiner, regroupés et triés.
List<ReportGroup> pendingQueue(
  Iterable<PendingReport> reports, {
  required bool urgentFirst,
  Set<String> hidden = const {},
}) {
  final groups = groupReports(
    reports.where((r) => r.status == 'pending' && !hidden.contains(r.id)),
  );
  if (urgentFirst) {
    groups.sort(compareUrgency);
  } else {
    groups.sort(
      (a, b) => b.reports.last.createdAt.compareTo(a.reports.last.createdAt),
    );
  }
  return groups;
}

// --- Motifs de refus ------------------------------------------------------

/// Motif et note choisis dans la feuille « Pourquoi refuser ? ».
typedef RejectChoice = ({RejectReason reason, String note});

/// Feuille « Pourquoi refuser ? » ; `null` si elle est fermée.
Future<RejectChoice?> showRejectSheet(BuildContext context) =>
    showModalBottomSheet<RejectChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _RejectSheet(),
    );

class _RejectSheet extends StatefulWidget {
  const new();

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  RejectReason _reason = RejectReason.notScam;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// « Autre » demande de préciser.
  bool get _valid =>
      _reason != RejectReason.other || _note.text.trim().length >= 3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            LumiereSpace.screen,
            0,
            LumiereSpace.screen,
            20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.consoleRejectWhy,
                  style: LumiereType.section(context),
                ),
              ),
              const SizedBox(height: 12),
              RadioGroup<RejectReason>(
                groupValue: _reason,
                onChanged: (value) {
                  if (value == null) return;
                  confirmTap();
                  setState(() => _reason = value);
                },
                child: Column(
                  children: [
                    for (final reason in RejectReason.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ReasonTile(
                          reason: reason,
                          selected: reason == _reason,
                          onTap: () {
                            confirmTap();
                            setState(() => _reason = reason);
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _note,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: _reason == RejectReason.other
                      ? l10n.consoleRejectNoteRequired
                      : l10n.consoleRejectNote,
                  helperText: l10n.consoleRejectNoteHelp,
                ),
              ),
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: t.neutralSoft,
                  borderRadius: BorderRadius.circular(
                    LumiereSpace.radiusControl,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.consoleRejectUserSees,
                        style: LumiereType.small(
                          context,
                          color: t.ink,
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '« ${_reason.reply(l10n)} »',
                        style: LumiereType.small(context),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: LumiereButtons.danger(context),
                icon: const Icon(SafeIcons.close),
                label: Text(l10n.consoleRejectConfirm),
                onPressed: _valid
                    ? () => Navigator.pop<RejectChoice>(context, (
                        reason: _reason,
                        note: _note.text.trim(),
                      ))
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  const new({
    required this.reason,
    required this.selected,
    required this.onTap,
  });

  final RejectReason reason;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    return Material(
      color: selected ? t.accentSoft : t.tile,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
        side: BorderSide(
          color: selected ? t.accent : t.strokeStrong,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              Radio<RejectReason>(value: reason),
              Expanded(
                child: Text(
                  reason.label(l10n),
                  style: LumiereType.body(context)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Décisions : « Annuler » pendant 5 secondes ---------------------------

/// Délai pendant lequel une décision peut être annulée : rien n'est
/// envoyé avant.
const decisionDelay = Duration(seconds: 5);

/// Décision en attente : envoyée après [decisionDelay], sauf « Annuler ».
final class _PendingDecision {
  new(this.ids, this.action, this.done, this.timer);

  final List<String> ids;
  final Map<String, Object?> action;
  final String Function(Map<String, Object?> reply) done;
  final Timer timer;
}

/// Signalements dont la décision attend ou vient d'être envoyée : ils
/// quittent la file tout de suite.
final NotifierProvider<ConsoleDecisions, Set<String>> consoleDecisionsProvider =
    NotifierProvider(ConsoleDecisions.new);

/// Décisions de l'examen, envoyées après 5 secondes.
class ConsoleDecisions extends Notifier<Set<String>> {
  _PendingDecision? _pending;
  Toaster? _toaster;
  AppLocalizations? _l10n;

  @override
  Set<String> build() {
    ref.onDispose(() => _pending?.timer.cancel());
    return const {};
  }

  /// Prépare l'envoi de [action] pour les signalements [ids] ; la
  /// précédente décision en attente part tout de suite.
  void schedule({
    required List<String> ids,
    required Map<String, Object?> action,
    required String Function(Map<String, Object?> reply) done,
    required Toaster toaster,
    required AppLocalizations l10n,
  }) {
    final previous = _pending;
    if (previous != null) {
      previous.timer.cancel();
      unawaited(_send(previous));
    }
    _toaster = toaster;
    _l10n = l10n;
    late final _PendingDecision decision;
    decision = _PendingDecision(
      ids,
      action,
      done,
      Timer(decisionDelay, () => unawaited(_send(decision))),
    );
    _pending = decision;
    state = {...state, ...ids};
  }

  /// Annule la décision en attente sur [ids] ; faux si elle est déjà
  /// partie.
  bool undo(List<String> ids) {
    final pending = _pending;
    if (pending == null || pending.ids.first != ids.first) return false;
    pending.timer.cancel();
    _pending = null;
    state = {...state}..removeAll(ids);
    return true;
  }

  Future<void> _send(_PendingDecision decision) async {
    if (identical(_pending, decision)) _pending = null;
    final toaster = _toaster;
    final l10n = _l10n;
    void show(String text) => toaster
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    try {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) {
        if (l10n != null) show(l10n.adminSessionEnded);
        state = {...state}..removeAll(decision.ids);
        return;
      }
      final reply = await ref
          .read(communityApiProvider)
          .adminAction(session, decision.action);
      show(decision.done(reply));
    } on CommunityException {
      if (l10n != null) show(l10n.adminActionFailed);
      state = {...state}..removeAll(decision.ids);
    }
    ref
      ..invalidate(adminStatsProvider)
      ..invalidate(adminReportsProvider)
      ..invalidate(adminAlertsProvider)
      ..invalidate(adminLogProvider);
  }
}

// --- Panneau « Enquête » --------------------------------------------------

/// Contexte d'un élément signalé (décisions passées, personnes).
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final adminReportContextProvider = FutureProvider.autoDispose
    .family<ReportContext, (ReportKind, String)>((ref, key) async {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) throw const CommunityException(401);
      return await ref
          .read(communityApiProvider)
          .adminReportContext(session, key.$1, key.$2);
    }, retry: (_, _) => null);

/// Analyse SafeLink refaite sur le téléphone pour l'élément signalé ;
/// `null` pour un numéro ou une appli.
AnalysisOutcome? reportAnalysis(PendingReport report) => alertAnalysis(
  CommunityAlert(
    id: report.id,
    kind: report.kind,
    element: report.element,
    title: '',
    body: '',
    level: report.level,
    publishedAt: report.createdAt,
    excerpt: report.excerpt,
  ),
);

/// Hôte d'un lien, sans « www. ».
String? _host(String element) {
  final uri = Uri.tryParse(
    element.contains('://') ? element : 'https://$element',
  );
  final host = uri?.host.toLowerCase();
  if (host == null || host.isEmpty) return null;
  return host.startsWith('www.') ? host.substring(4) : host;
}

/// Alertes publiées proches de [report] : même élément, même site, ou
/// même numéro.
List<CommunityAlert> relatedAlerts(
  PendingReport report,
  Iterable<CommunityAlert> alerts,
) {
  String digits(String s) {
    final d = s.replaceAll(RegExp(r'\D'), '');
    return d.length > 8 ? d.substring(d.length - 8) : d;
  }

  final host = report.kind == ReportKind.link ? _host(report.element) : null;
  return [
    for (final alert in alerts)
      if (alert.retractedAt == null &&
          ((alert.kind == report.kind && alert.element == report.element) ||
              (host != null &&
                  alert.kind == ReportKind.link &&
                  _host(alert.element) == host) ||
              (report.kind == ReportKind.phone &&
                  alert.kind == ReportKind.phone &&
                  digits(alert.element) == digits(report.element))))
        alert,
  ];
}

class _InquiryPanel extends ConsumerWidget {
  const new({required this.report});

  final PendingReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final analysis = reportAnalysis(report);
    final related = relatedAlerts(
      report,
      ref.watch(adminAlertsProvider).value ?? const [],
    );
    final context_ = ref.watch(
      adminReportContextProvider((report.kind, report.element)),
    );
    final rows = <Widget>[
      if (analysis != null)
        _InquiryRow(
          icon: SafeIcons.shield,
          family: switch (analysis.level) {
            RiskLevel.danger => IconFamily.danger,
            RiskLevel.attention => IconFamily.amber,
            RiskLevel.nothingObvious => IconFamily.success,
            _ => IconFamily.neutral,
          },
          title: l10n.consoleInquiryAnalysis(switch (analysis.level) {
            RiskLevel.danger => l10n.consoleLevelDanger,
            RiskLevel.attention => l10n.consoleLevelAttention,
            RiskLevel.nothingObvious => l10n.consoleLevelNothing,
            _ => l10n.consoleLevelUncertain,
          }),
          hint: l10n.consoleInquiryAnalysisHint,
        ),
      _InquiryRow(
        icon: SafeIcons.notificationsActive,
        family: related.isEmpty ? IconFamily.neutral : IconFamily.amber,
        title: related.isEmpty
            ? l10n.consoleInquiryAlertsNone
            : l10n.consoleInquiryAlerts(related.length),
        hint: related.isEmpty
            ? null
            : l10n.consoleInquiryAlertsHint(
                related.first.title,
                _day(related.first.publishedAt),
              ),
      ),
      ...switch (context_) {
        AsyncData(:final value) => [
          _InquiryRow(
            icon: SafeIcons.history,
            family: IconFamily.neutral,
            title: value.validated + value.rejected == 0
                ? l10n.consoleInquiryHistoryNone
                : l10n.consoleInquiryHistory,
            hint: value.validated + value.rejected == 0
                ? l10n.consoleInquiryHistoryNoneHint
                : l10n.consoleInquiryHistoryHint(
                    value.validated,
                    value.rejected,
                    value.lastDecision == null
                        ? '—'
                        : _day(value.lastDecision!),
                  ),
          ),
          _peopleRow(value, l10n),
        ],
        AsyncError() => [
          _InquiryRow(
            icon: SafeIcons.cloudOff,
            family: IconFamily.neutral,
            title: l10n.consoleInquiryUnavailable,
          ),
        ],
        _ => [const LinearProgressIndicator(minHeight: 2)],
      },
    ];
    return LumiereTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(SafeIcons.personSearch, size: 20, color: t.ink),
              const SizedBox(width: 8),
              Semantics(
                header: true,
                child: Text(
                  l10n.consoleInquiry,
                  style: LumiereType.card(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, color: t.separator),
            row,
          ],
        ],
      ),
    );
  }

  /// Personnes qui ont signalé : nouvelles, fiables ou à vérifier, selon
  /// leurs signalements publiés.
  Widget _peopleRow(ReportContext c, AppLocalizations l10n) {
    if (c.people == 0) {
      return _InquiryRow(
        icon: SafeIcons.personOff,
        family: IconFamily.neutral,
        title: l10n.consoleInquiryPeopleAnonymous,
        hint: l10n.consoleInquiryAnonymous(c.anonymous),
      );
    }
    final rate = c.peopleReports == 0
        ? 0.0
        : c.peopleValidated / c.peopleReports;
    final (title, family) = c.peopleReports < 3
        ? (l10n.consoleInquiryPeopleNew, IconFamily.info)
        : rate >= 0.6
        ? (l10n.consoleInquiryPeopleReliable, IconFamily.success)
        : (l10n.consoleInquiryPeopleMixed, IconFamily.amber);
    return _InquiryRow(
      icon: SafeIcons.groups,
      family: family,
      title: title,
      hint: [
        l10n.consoleInquiryPeopleHint(
          c.people,
          c.peopleReports,
          c.peopleValidated,
        ),
        if (c.anonymous > 0) l10n.consoleInquiryAnonymous(c.anonymous),
      ].join(' · '),
    );
  }
}

class _InquiryRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.family,
    required this.title,
    this.hint,
  });

  final IconData icon;
  final IconFamily family;
  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final hint = this.hint;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconBadge(icon, family: family),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: LumiereType.body(context)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                if (hint != null) Text(hint, style: LumiereType.meta(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// « Ce que SafeLink a vu » : les indices du signalement en mots simples,
/// avec leurs pictogrammes (plus de codes comme MSG_OFF_CHANNEL).
class _SeenSignals extends StatelessWidget {
  const new({required this.signals});

  final List<String> signals;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final items = [
      for (final code in {...signals})
        signalPictogram(code, l10n) ??
            (icon: SafeIcons.info, label: l10n.consoleSignalOther),
    ];
    // Un même libellé (deux codes voisins) n'apparaît qu'une fois.
    final seen = <String>{};
    final unique = [
      for (final item in items)
        if (seen.add(item.label)) item,
    ];
    return LumiereTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.consoleSeenTitle,
              style: LumiereType.card(context),
            ),
          ),
          const SizedBox(height: 4),
          if (unique.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.consoleSeenNone,
                style: LumiereType.small(context),
              ),
            ),
          for (final (i, item) in unique.indexed) ...[
            if (i > 0) Divider(height: 1, color: t.separator),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  IconBadge(item.icon, family: IconFamily.danger, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      style: LumiereType.body(context)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// --- Aperçu avant publication ---------------------------------------------

/// Ce que les utilisateurs recevront : la notification (si elle part) et
/// la ligne de l'alerte dans l'appli. Vrai si « Publier » est touché.
class AlertPreviewScreen extends StatelessWidget {
  const new({required this.alert, required this.notify, super.key});

  /// Alerte telle qu'elle sera publiée.
  final CommunityAlert alert;

  /// Une notification part à tous.
  final bool notify;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final danger = alert.level == 'danger';
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  8,
                  LumiereSpace.screen,
                  24,
                ),
                children: [
                  Row(
                    children: [
                      RoundIconButton(
                        icon: SafeIcons.arrowBack,
                        tooltip: MaterialLocalizations.of(context)
                            .backButtonTooltip,
                        onPressed: () => Navigator.pop(context, false),
                      ),
                      const SizedBox(width: 12),
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.consolePreviewTitle,
                          style: LumiereType.section(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.consolePreviewLead,
                    style: LumiereType.body(context, color: t.ink3),
                  ),
                  const SizedBox(height: 14),
                  if (notify) ...[
                    _NotificationMock(alert: alert),
                    if (danger) ...[
                      const SizedBox(height: 12),
                      _Notice(
                        icon: SafeIcons.warning,
                        text: l10n.consolePreviewDangerWarning,
                        color: t.danger,
                        soft: t.dangerSoft,
                      ),
                    ],
                  ] else
                    _Notice(
                      icon: SafeIcons.info,
                      text: l10n.consolePreviewNoNotify,
                      color: t.ink2,
                      soft: t.neutralSoft,
                    ),
                  const SizedBox(height: LumiereSpace.section),
                  Text(
                    l10n.consolePreviewInApp,
                    style: LumiereType.section(context),
                  ),
                  const SizedBox(height: 10),
                  GroupedBlock(children: [AlertListRow(alert: alert)]),
                ],
              ),
            ),
            _BottomBar(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(SafeIcons.edit),
                    label: Text(l10n.consolePreviewEdit),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: LumiereSpace.gap),
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    icon: const Icon(SafeIcons.check),
                    label: Text(
                      notify
                          ? l10n.consolePreviewPublishNotify
                          : l10n.consolePreviewPublish,
                    ),
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationMock extends StatelessWidget {
  const new({required this.alert});

  final CommunityAlert alert;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final now = TimeOfDay.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B2B44), Color(0xFF0E1A2B)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
        child: Column(
          children: [
            ExcludeSemantics(
              child: Text(
                '${two(now.hour)}:${two(now.minute)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: t.accent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            SafeIcons.shield,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            alert.level == 'danger'
                                ? l10n.consolePreviewChannelUrgent
                                : l10n.consolePreviewChannel,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF33405A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      alert.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0E1A2B),
                      ),
                    ),
                    Text(
                      alert.body,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF33405A),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const new({
    required this.icon,
    required this.text,
    required this.color,
    required this.soft,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color soft;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: soft,
      borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: LumiereType.small(
                context,
                color: color,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Barre de boutons fixée en bas de l'écran.
class _BottomBar extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.tile,
        border: Border(top: BorderSide(color: t.stroke)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0E1A2B),
            blurRadius: 24,
            offset: Offset(0, -8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          LumiereSpace.screen,
          12,
          LumiereSpace.screen,
          12,
        ),
        child: Row(children: children),
      ),
    );
  }
}

// --- Examen d'un signalement ------------------------------------------------

/// Examen d'un signalement en plein écran : indices en mots simples,
/// panneau « Enquête », formulaire de l'alerte ; « Refuser » et « Voir et
/// publier » restent en bas. Après une décision, le signalement suivant de
/// la file s'ouvre.
class ReportReviewScreen extends ConsumerStatefulWidget {
  const new({
    required this.report,
    this.group,
    this.queue = const [],
    super.key,
  });

  /// Signalement montré.
  final PendingReport report;

  /// Signalements du même élément (lui compris).
  final ReportGroup? group;

  /// File des éléments à examiner, dans l'ordre affiché.
  final List<ReportGroup> queue;

  @override
  ConsumerState<ReportReviewScreen> createState() => _ReportReviewState();
}

class _ReportReviewState extends ConsumerState<ReportReviewScreen> {
  late final AppLocalizations _l10n = AppLocalizations.of(context);
  late final ReportGroup _group = widget.group ?? ReportGroup([widget.report]);
  late final _title = TextEditingController(
    text: defaultAlertTitle(widget.report.motive, _l10n),
  );
  late final _body = TextEditingController(
    text: defaultAlertBody(widget.report, _l10n),
  );

  /// Capture : texte montré dans l'alerte, repris du signalement.
  bool get _photo => widget.report.kind == ReportKind.photo;
  late final String _sentText = _photo
      ? (widget.report.excerpt ??
            (widget.report.element == photoElement
                ? ''
                : widget.report.element))
      : '';
  late final _text = TextEditingController(text: _sentText);
  late final _initialLevel = _group.level == 'danger' ? 'danger' : 'attention';
  late String _level = _initialLevel;
  late bool _notify = !_recent;
  bool _withImage = true;

  PendingReport get _report => widget.report;

  /// Alerte en cours de rédaction : Retour demande avant de la perdre.
  bool get _dirty =>
      _report.status == 'pending' &&
      (_title.text != defaultAlertTitle(_report.motive, _l10n) ||
          _body.text != defaultAlertBody(_report, _l10n) ||
          _text.text != _sentText ||
          _level != _initialLevel);

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    final l10n = _l10n;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.consoleDiscardTitle),
        content: Text(l10n.consoleDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.consoleDiscardKeep),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.consoleDiscardConfirm),
          ),
        ],
      ),
    );
    if ((leave ?? false) && mounted) navigator.pop();
  }

  /// Une notification est déjà partie dans les dernières 24 heures.
  bool get _recent {
    final alerts = ref.read(adminAlertsProvider).value ?? const [];
    return alerts.any(
      (a) =>
          a.notifiedAt != null &&
          DateTime.now().difference(a.notifiedAt!) < const Duration(days: 1),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _text.dispose();
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().length >= 3 && _body.text.trim().length >= 10;

  /// Place dans la file (« 1 sur 3 »), si la file en compte plusieurs.
  (int, int)? get _position {
    final queue = widget.queue;
    if (_report.status != 'pending' || queue.length < 2) return null;
    final index = queue.indexWhere((g) => g.contains(_report.id));
    return index < 0 ? null : (index + 1, queue.length);
  }

  /// Élément suivant de la file, pas encore décidé.
  ReportGroup? get _nextGroup {
    final hidden = ref.read(consoleDecisionsProvider);
    final queue = widget.queue;
    final index = queue.indexWhere((g) => g.contains(_report.id));
    for (final group in [
      ...queue.skip(index + 1),
      ...queue.take(math.max(index, 0)),
    ]) {
      if (!group.ids.any(hidden.contains)) return group;
    }
    return null;
  }

  /// Décision prise : l'envoi attend 5 secondes (« Annuler »), puis le
  /// signalement suivant s'ouvre, ou la liste s'il n'y en a plus.
  void _decide(
    Map<String, Object?> action, {
    required String pendingText,
    required String Function(Map<String, Object?> reply) done,
  }) {
    final l10n = _l10n;
    final toaster = Toaster.of(context);
    final decisions = ref.read(consoleDecisionsProvider.notifier);
    final ids = _group.ids;
    final next = _nextGroup;
    decisions.schedule(
      ids: ids,
      action: action,
      done: done,
      toaster: toaster,
      l10n: l10n,
    );
    toaster
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: decisionDelay,
          content: Text(
            next == null ? pendingText : l10n.consoleDecidedNext(pendingText),
          ),
          action: SnackBarAction(
            label: l10n.consoleUndo,
            onPressed: () {
              if (decisions.undo(ids)) {
                toaster.showSnackBar(
                  SnackBar(content: Text(l10n.consoleUndone)),
                );
              }
            },
          ),
        ),
      );
    final navigator = Navigator.of(context);
    if (next == null) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ReportReviewScreen(
            report: next.primary,
            group: next,
            queue: widget.queue,
          ),
        ),
      );
    }
  }

  Future<void> _publish() async {
    final l10n = _l10n;
    final report = _report;
    final notify = _notify;
    final alert = CommunityAlert(
      id: report.id,
      kind: report.kind,
      element: report.element,
      title: _title.text.trim(),
      body: _body.text.trim(),
      level: _level,
      publishedAt: DateTime.now(),
      excerpt: _photo
          ? (_text.text.trim().isEmpty ? null : _text.text.trim())
          : report.excerpt,
      signals: report.signals,
      reportsCount: _group.count,
    );
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AlertPreviewScreen(alert: alert, notify: notify),
      ),
    );
    if (ok != true || !mounted) return;
    _decide(
      {
        'action': 'valider',
        'id': report.id,
        'title': alert.title,
        'body': alert.body,
        'level': _level,
        'notifier': notify,
        if (_photo) 'texte': _text.text.trim(),
        if (report.imagePath != null && !_withImage) 'sans_image': true,
      },
      pendingText: l10n.consoleDecidedPublished,
      done: (reply) => switch (reply['notified']) {
        true => l10n.consolePublishedNotified,
        _ when notify => l10n.adminValidatedNotSent,
        _ => l10n.adminValidated,
      },
    );
  }

  Future<void> _reject() async {
    final l10n = _l10n;
    final choice = await showRejectSheet(context);
    if (choice == null || !mounted) return;
    _decide(
      {
        'action': 'refuser',
        'ids': _group.ids,
        'motif': choice.reason.code,
        'note': choice.note,
      },
      pendingText: l10n.consoleDecidedRejected,
      done: (_) => l10n.adminRejected,
    );
  }

  Future<void> _note() async {
    final note = await _askNote(
      context,
      _l10n.consoleAddNote,
      initial: _report.adminNote ?? '',
      confirm: _l10n.consoleSave,
    );
    if (note == null || !mounted) return;
    await runAdminAction(context, ref, {
      'action': 'note',
      'id': _report.id,
      'note': note,
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_title, _body]),
    builder: (context, child) => PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: child!,
    ),
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final report = _report;
    final pending = report.status == 'pending';
    final severity = _severityOf(_group.level);
    final position = _position;
    final reason = RejectReason.of(report.rejectReason);
    final comments = {for (final r in _group.reports) ?r.comment}.toList();
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Barre du haut fixe : Retour, place dans la file, note.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                LumiereSpace.screen,
                8,
                LumiereSpace.screen,
                0,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: SafeIcons.arrowBack,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const Spacer(),
                  if (position case (final index, final total))
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        l10n.consoleQueuePosition(index, total),
                        style: LumiereType.meta(context),
                      ),
                    ),
                  IconButton(
                    tooltip: l10n.consoleAddNote,
                    icon: const Icon(SafeIcons.notePencil),
                    onPressed: _note,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  8,
                  LumiereSpace.screen,
                  24,
                ),
                children: [
                  const SizedBox(height: 12),
                  Text(
                    l10n.consoleReviewTitle,
                    style: LumiereType.body(context, color: t.muted),
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      consoleElement(report.kind.code, report.element),
                      style: LumiereType.consoleScreen(context)
                          .copyWith(fontSize: 24),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SeverityBadge(
                        severity,
                        _levelLabel(_group.level, l10n),
                        filled: true,
                      ),
                      TagChip(
                        _kindLabel(report.kind.code, l10n),
                        icon: _kindIcon(report.kind.code),
                      ),
                      TagChip(_statusLabel(report.status, l10n)),
                      TagChip(reportMotiveLabel(report.motive, l10n)),
                      if (_group.count > 1)
                        TagChip(
                          l10n.consoleDuplicates('${_group.count}'),
                          icon: SafeIcons.layers,
                        ),
                      if (report.withAccount) TagChip(l10n.consoleWithAccount),
                      if (reason != null) TagChip(reason.label(l10n)),
                    ],
                  ),
                  if (report.imagePath case final path?) ...[
                    const SizedBox(height: 16),
                    ReportPhoto(path: path),
                  ],
                  const SizedBox(height: 16),
                  _SeenSignals(signals: report.signals),
                  const SizedBox(height: 12),
                  LumiereTile(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (report.excerpt case final excerpt?) ...[
                          Text(
                            '« $excerpt »',
                            style: LumiereType.body(context),
                          ),
                          const SizedBox(height: 10),
                        ],
                        for (final comment in comments) ...[
                          Text(
                            l10n.adminComment(comment),
                            style: LumiereType.body(context, color: t.ink2),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (report.adminNote case final note?) ...[
                          Text(
                            l10n.consoleNote(note),
                            style: LumiereType.small(context)
                                .copyWith(fontStyle: FontStyle.italic),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          [
                            _dayTime(report.createdAt),
                            if (report.reviewedAt case final at?)
                              l10n.consoleReviewedOn(_day(at)),
                            ?report.appVersion,
                          ].join(' · '),
                          style: LumiereType.meta(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SeenPanel(report: report),
                  const SizedBox(height: 12),
                  _InquiryPanel(report: report),
                  if (pending) ...[
                    const SizedBox(height: LumiereSpace.section),
                    Text(
                      l10n.consolePublishForm,
                      style: LumiereType.section(context),
                    ),
                    const SizedBox(height: 12),
                    LumiereTile(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _title,
                            maxLength: 80,
                            decoration: InputDecoration(
                              labelText: l10n.adminAlertTitle,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          if (_photo) ...[
                            const SizedBox(height: 4),
                            TextField(
                              controller: _text,
                              minLines: 3,
                              maxLines: 8,
                              maxLength: maxReportElement,
                              decoration: InputDecoration(
                                labelText: l10n.reportPhotoText,
                                helperText: l10n.consolePhotoTextHelp,
                                helperMaxLines: 3,
                                alignLabelWithHint: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ],
                          const SizedBox(height: 4),
                          TextField(
                            controller: _body,
                            maxLength: 400,
                            maxLines: 4,
                            decoration: InputDecoration(
                              labelText: l10n.adminAlertBody,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.consoleAlertLevel,
                            style: LumiereType.meta(context),
                          ),
                          const SizedBox(height: 6),
                          SegmentedFilter<String>(
                            choices: [
                              (
                                value: 'danger',
                                label: l10n.consoleLevelDanger,
                                count: null,
                              ),
                              (
                                value: 'attention',
                                label: l10n.consoleLevelAttention,
                                count: null,
                              ),
                            ],
                            selected: _level,
                            onChanged: (v) => setState(() => _level = v),
                          ),
                          if (report.imagePath != null)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(l10n.consolePublishPhoto),
                              subtitle: Text(l10n.consolePublishPhotoHelp),
                              value: _withImage,
                              onChanged: withTap(
                                (v) => setState(() => _withImage = v),
                              ),
                            ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.adminNotifyAll),
                            subtitle: Text(
                              _recent
                                  ? l10n.adminNotifiedToday
                                  : l10n.consoleNotifyNoneToday,
                              style: LumiereType.small(
                                context,
                                color: _recent ? t.attention : t.muted,
                              ),
                            ),
                            value: _notify,
                            onChanged: withTap(
                              (v) => setState(() => _notify = v),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _BottomBar(
              children: pending
                  ? [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(SafeIcons.close),
                          label: Text(l10n.adminReject),
                          onPressed: _reject,
                        ),
                      ),
                      const SizedBox(width: LumiereSpace.gap),
                      Expanded(
                        flex: 3,
                        child: FilledButton.icon(
                          icon: const Icon(SafeIcons.visibility),
                          label: Text(l10n.consoleSeeAndPublish),
                          onPressed: _valid ? _publish : null,
                        ),
                      ),
                    ]
                  : [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final reply = await runAdminAction(context, ref, {
                              'action': 'rouvrir',
                              'id': report.id,
                            });
                            if (reply != null && context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          child: Text(l10n.consoleReopen),
                        ),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

/// « Ce que la personne a vu » : l'analyse jointe au signalement
/// (maquettes « Signalement complet — 15/12 »), ou un avis pour un ancien
/// signalement.
class _SeenPanel extends StatelessWidget {
  const new({required this.report});

  final PendingReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final analysis = report.analysis;
    return LumiereTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(SafeIcons.visibility, size: 20, color: t.ink),
              const SizedBox(width: 8),
              Semantics(
                header: true,
                child: Text(
                  l10n.analysisSeen,
                  style: LumiereType.card(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (analysis == null || analysis.isEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(SafeIcons.info, size: 20, color: t.ink2),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.analysisOld,
                    style: LumiereType.small(context),
                  ),
                ),
              ],
            )
          else
            ReportAnalysisView(analysis: analysis),
        ],
      ),
    );
  }
}
