import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/account/rewards_views.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_export.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/admin/admin_moderation.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/photo_views.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Console d'administration de SafeLink (ADR 0033, demande du porteur du
// 08/12/2026 : « vraie console complète en statistiques et
// fonctionnalités »). Ouverte depuis « Mon compte » d'un administrateur.
// Statistiques limitées aux signalements et aux comptes : rien sur l'usage
// de l'appli (choix du porteur).

String _day(DateTime at) {
  final d = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

String _dayTime(DateTime at) {
  final d = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_day(d)} ${two(d.hour)}:${two(d.minute)}';
}

/// Élément affiché sans être cliquable : lien neutralisé, numéro groupé.
String consoleElement(String kind, String element) => switch (kind) {
  'link' =>
    element.replaceFirst(RegExp('^https?://'), '').replaceAll('.', '[.]'),
  'phone' => groupDigits(element),
  _ => element,
};

String _kindLabel(String kind, AppLocalizations l10n) => switch (kind) {
  'link' => l10n.consoleKindLink,
  'phone' => l10n.consoleKindPhone,
  'document' => l10n.consoleKindDocument,
  'app' => l10n.consoleKindApp,
  'photo' => l10n.consoleKindPhoto,
  _ => l10n.consoleKindMessage,
};

String _levelLabel(String level, AppLocalizations l10n) => switch (level) {
  'danger' => l10n.consoleLevelDanger,
  'attention' => l10n.consoleLevelAttention,
  _ => l10n.consoleLevelUncertain,
};

IconData _kindIcon(String kind) => switch (kind) {
  'link' => SafeIcons.link,
  'phone' => SafeIcons.phone,
  'document' => SafeIcons.description,
  'app' => SafeIcons.android,
  'photo' => SafeIcons.photoLibrary,
  _ => SafeIcons.sms,
};

/// Titre proposé pour l'alerte d'un signalement.
String defaultAlertTitle(ReportMotive motive, AppLocalizations l10n) =>
    switch (motive) {
      ReportMotive.mobileMoney => l10n.alertTitleMobileMoney,
      ReportMotive.gain => l10n.alertTitleGain,
      ReportMotive.fakeSite => l10n.alertTitleFakeSite,
      ReportMotive.fakeApp => l10n.alertTitleFakeApp,
      ReportMotive.impersonation => l10n.alertTitleImpersonation,
      ReportMotive.other => l10n.alertTitleOther,
    };

/// Texte proposé pour l'alerte d'un signalement (prudent : « signalé
/// comme suspect »).
String defaultAlertBody(PendingReport report, AppLocalizations l10n) {
  final what = switch (report.kind) {
    ReportKind.link => l10n.alertWhatLink(
      consoleElement('link', report.element),
    ),
    ReportKind.phone => l10n.alertWhatPhone(groupDigits(report.element)),
    ReportKind.message => l10n.alertWhatMessage,
    ReportKind.document => l10n.alertWhatDocument,
    ReportKind.app => l10n.alertWhatApp,
    ReportKind.photo => l10n.alertWhatPhoto,
  };
  return l10n.alertDefaultBody(what);
}

/// Console d'administration : réservée aux comptes administrateurs (rôle
/// posé sur le serveur, vérifié par la base et par la fonction `admin`).
class AdminScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return switch (ref.watch(accountProvider)) {
      AsyncData(value: final session?) when session.isStaff => _Console(
        session: session,
      ),
      AsyncData(value: final session?) => Scaffold(
        appBar: AppBar(title: Text(l10n.consoleTitle)),
        body: _Centered(
          icon: SafeIcons.block,
          text: l10n.adminNotAllowed(session.email),
        ),
      ),
      AsyncData() || AsyncError() => Scaffold(
        appBar: AppBar(title: Text(l10n.consoleTitle)),
        body: _Centered(
          icon: SafeIcons.account,
          text: l10n.accountSignInNeeded,
          action: FilledButton(
            onPressed: () => context.goUp(),
            child: Text(l10n.accountSignIn),
          ),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(title: Text(l10n.consoleTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _Centered extends StatelessWidget {
  const new({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 12),
      Text(text, textAlign: TextAlign.center),
      if (action case final a?) ...[const SizedBox(height: 16), a],
    ],
  );
}

class _Console extends ConsumerWidget {
  const new({required this.session});

  final AccountSession session;

  Future<void> _export(BuildContext context, WidgetRef ref, String what) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final share = ref.read(outgoingShareProvider);
    final day = DateTime.now().toIso8601String().substring(0, 10);
    try {
      final fresh = await ref.read(accountProvider.notifier).fresh();
      if (fresh == null) throw const CommunityException(401);
      final api = ref.read(communityApiProvider);
      final bool shared;
      if (what == 'reports') {
        final all = <PendingReport>[];
        for (var page = 0; page < 10; page++) {
          final rows = await api.adminReports(
            fresh,
            limit: 200,
            offset: page * 200,
          );
          all.addAll(rows);
          if (rows.length < 200) break;
        }
        shared = await share.shareFile(
          reportsCsv(all),
          'safelink-signalements-$day.csv',
          l10n.consoleExportReports,
        );
      } else {
        final stats = await ref.read(adminStatsProvider.future);
        shared = await share.shareFile(
          statsCsv(stats),
          'safelink-statistiques-$day.csv',
          l10n.consoleExportStats,
        );
      }
      if (!shared) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.consoleExportFailed)),
        );
      }
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.consoleExportFailed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final pending = ref.watch(adminStatsProvider).value?.reports['pending'];
    final admin = session.isAdmin;
    return DefaultTabController(
      length: admin ? 7 : 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text(admin ? l10n.consoleTitle : l10n.consoleTitleModerator),
          actions: [
            PopupMenuButton<String>(
              tooltip: l10n.consoleExport,
              icon: const Icon(SafeIcons.download),
              onSelected: (what) => _export(context, ref, what),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'reports',
                  child: Text(l10n.consoleExportReports),
                ),
                PopupMenuItem(
                  value: 'stats',
                  child: Text(l10n.consoleExportStats),
                ),
              ],
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(
                icon: const Icon(SafeIcons.tune, size: 20),
                text: l10n.consoleTabDashboard,
              ),
              Tab(
                icon: Badge(
                  isLabelVisible: (pending ?? 0) > 0,
                  label: Text('${pending ?? 0}'),
                  child: const Icon(SafeIcons.inbox, size: 20),
                ),
                text: l10n.consoleTabReports,
              ),
              Tab(
                icon: const Icon(SafeIcons.notificationsActive, size: 20),
                text: l10n.consoleTabAlerts,
              ),
              Tab(
                icon: const Icon(SafeIcons.article, size: 20),
                text: l10n.consoleTabContents,
              ),
              Tab(
                icon: const Icon(SafeIcons.factCheck, size: 20),
                text: l10n.consoleTabModeration,
              ),
              if (admin) ...[
                Tab(
                  icon: const Icon(SafeIcons.groups, size: 20),
                  text: l10n.consoleTabUsers,
                ),
                Tab(
                  icon: const Icon(SafeIcons.history, size: 20),
                  text: l10n.consoleTabLog,
                ),
              ],
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _Dashboard(session: session),
            const _ReportsTab(),
            const _AlertsTab(),
            const AdminContentsTab(),
            const AdminModerationTab(),
            if (admin) ...[_UsersTab(selfId: session.userId), const _LogTab()],
          ],
        ),
      ),
    );
  }
}

/// Chargement, erreur avec « Réessayer », ou contenu.
Widget _async<T>(
  BuildContext context,
  AsyncValue<T> value,
  VoidCallback retry,
  Widget Function(T data) builder,
) {
  final l10n = AppLocalizations.of(context);
  return switch (value) {
    AsyncData(:final value) => builder(value),
    AsyncError() => _Centered(
      icon: SafeIcons.cloudOff,
      text: l10n.consoleLoadError,
      action: OutlinedButton.icon(
        icon: const Icon(SafeIcons.refresh),
        label: Text(l10n.consoleRetry),
        onPressed: retry,
      ),
    ),
    _ => const Center(child: CircularProgressIndicator()),
  };
}

// --- Tableau de bord ---------------------------------------------------

/// Couleur d'un opérateur ou d'un service dans les statistiques.
Color operatorColor(String key) => switch (key) {
  'orange' => const Color(0xFFFF7900),
  'moov' => const Color(0xFF0066B3),
  'wave' => const Color(0xFF1DC8FF),
  'coris' => const Color(0xFFD52B1E),
  'telecel' => const Color(0xFFE4002B),
  'lonab' => const Color(0xFF2E7D32),
  'meta' => const Color(0xFF25D366),
  _ => const Color(0xFF8A94A6),
};

/// Nom d'un opérateur ou d'un service.
String operatorLabel(String key, AppLocalizations l10n) => switch (key) {
  'orange' => 'Orange',
  'moov' => 'Moov',
  'wave' => 'Wave',
  'coris' => 'Coris',
  'telecel' => 'Telecel',
  'lonab' => 'LONAB',
  'meta' => 'WhatsApp, Facebook',
  _ => l10n.consoleOperatorOther,
};

class _Dashboard extends ConsumerWidget {
  const new({required this.session});

  final AccountSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final days = ref.watch(adminPeriodProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminStatsProvider.future),
      child: _async(
        context,
        ref.watch(adminStatsProvider),
        () => ref.invalidate(adminStatsProvider),
        (stats) {
          final rate = stats.validationRate;
          final pending = stats.reports['pending'] ?? 0;
          int? trend(int now, String key) => stats.previous.containsKey(key)
              ? trendPercent(now, stats.previous[key]!)
              : null;
          final weekdays = [
            l10n.consoleMon,
            l10n.consoleTue,
            l10n.consoleWed,
            l10n.consoleThu,
            l10n.consoleFri,
            l10n.consoleSat,
            l10n.consoleSun,
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _Hero(session: session, pending: pending),
              const SizedBox(height: 16),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  for (final d in const [7, 30, 90])
                    ButtonSegment(
                      value: d,
                      label: Text(l10n.consolePeriod('$d')),
                    ),
                ],
                selected: {days},
                onSelectionChanged: (s) =>
                    ref.read(adminPeriodProvider.notifier).set(s.single),
              ),
              const SizedBox(height: 16),
              _KpiGrid(
                tiles: [
                  _kpi(
                    l10n.consoleKpiPending,
                    '$pending',
                    SafeIcons.inbox,
                    colors.warning,
                    highlight: pending > 0,
                  ),
                  _kpi(
                    l10n.consoleKpiPeriod,
                    '${stats.reports['period'] ?? 0}',
                    SafeIcons.campaign,
                    theme.colorScheme.primary,
                    trend: trend(stats.reports['period'] ?? 0, 'received'),
                  ),
                  _kpi(
                    l10n.consoleKpiValidatedPeriod,
                    '${stats.current['validated'] ?? 0}',
                    SafeIcons.checkCircle,
                    colors.success,
                    trend: trend(stats.current['validated'] ?? 0, 'validated'),
                  ),
                  _kpi(
                    l10n.consoleKpiToday,
                    '${stats.reports['today'] ?? 0}',
                    SafeIcons.event,
                    colors.info,
                  ),
                  _kpi(
                    l10n.consoleKpiRate,
                    rate == null
                        ? '—'
                        : l10n.consolePercent('${(rate * 100).round()}'),
                    SafeIcons.factCheck,
                    colors.success,
                  ),
                  _kpi(
                    l10n.consoleKpiDelay,
                    stats.reviewHours == null
                        ? '—'
                        : l10n.consoleHours(
                            stats.reviewHours!
                                .toStringAsFixed(1)
                                .replaceAll('.', ','),
                          ),
                    SafeIcons.timer,
                    colors.warning,
                  ),
                  _kpi(
                    l10n.consoleKpiAlerts,
                    '${stats.alerts['active'] ?? 0}',
                    SafeIcons.notificationsActive,
                    colors.danger,
                    trend: trend(stats.alerts['period'] ?? 0, 'alerts'),
                  ),
                  _kpi(
                    l10n.consoleKpiConfirmations,
                    '${stats.current['confirmations'] ?? 0}',
                    SafeIcons.groups,
                    theme.colorScheme.primary,
                    trend: trend(
                      stats.current['confirmations'] ?? 0,
                      'confirmations',
                    ),
                  ),
                  if (session.isAdmin) ...[
                    _kpi(
                      l10n.consoleKpiAccounts,
                      '${stats.accounts['total'] ?? 0}',
                      SafeIcons.account,
                      colors.info,
                    ),
                    _kpi(
                      l10n.consoleKpiNewAccounts,
                      '${stats.accounts['period'] ?? 0}',
                      SafeIcons.groupAdd,
                      colors.info,
                      trend: trend(stats.accounts['period'] ?? 0, 'accounts'),
                    ),
                    _kpi(
                      l10n.consoleKpiActive,
                      '${stats.accounts['active'] ?? 0}',
                      SafeIcons.verifiedUser,
                      colors.success,
                    ),
                  ],
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.consoleTrendNote(l10n.consolePeriod('$days')),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              if (stats.oldestPending case final at?) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.consoleOldestPending(_day(at)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.warning,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _SectionTitle(SafeIcons.campaign, l10n.consoleChartReports),
              SoftCard(
                child: _DayChart(
                  days: stats.perDay,
                  series: [
                    (
                      l10n.consoleChartReceived,
                      theme.colorScheme.primary,
                      (d) => d.received,
                    ),
                    (
                      l10n.consoleChartReviewed,
                      colors.warning,
                      (d) => d.validated + d.rejected,
                    ),
                  ],
                ),
              ),
              if (session.isAdmin) ...[
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.groupAdd, l10n.consoleChartAccounts),
                SoftCard(
                  child: _DayChart(
                    days: stats.perDay,
                    series: [
                      (l10n.consoleKpiAccounts, colors.info, (d) => d.accounts),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.consoleAccountsSummary(
                    '${stats.accounts['total'] ?? 0}',
                    '${stats.accounts['admins'] ?? 0}',
                    '${stats.accounts['google'] ?? 0}',
                    '${stats.accounts['blocked'] ?? 0}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                Text(
                  l10n.consoleModeratorsSummary(
                    '${stats.accounts['moderators'] ?? 0}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                Text(
                  l10n.consoleReportsWithAccount(
                    '${stats.reports['with_account'] ?? 0}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if ((stats.reports['period'] ?? 0) == 0)
                SoftCard(
                  child: Column(
                    children: [
                      const Illustration(Illustrations.ok, width: 160),
                      const SizedBox(height: 8),
                      Text(
                        l10n.consoleEmptyPeriod,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else ...[
                _SectionTitle(SafeIcons.storefront, l10n.consoleByOperator),
                _Breakdown(
                  bars: [
                    for (final MapEntry(:key, :value)
                        in stats.byOperator.entries)
                      _bar(
                        operatorLabel(key, l10n),
                        value,
                        operatorColor(key),
                        badge: key == 'autre'
                            ? null
                            : operatorLabel(key, l10n).characters.first,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.layers, l10n.consoleByKind),
                _Breakdown(
                  bars: [
                    for (final MapEntry(:key, :value) in stats.byKind.entries)
                      _bar(
                        _kindLabel(key, l10n),
                        value,
                        theme.colorScheme.primary,
                        icon: _kindIcon(key),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.flag, l10n.consoleByMotive),
                _Breakdown(
                  bars: [
                    for (final MapEntry(:key, :value) in stats.byMotive.entries)
                      _bar(
                        reportMotiveLabel(ReportMotive.of(key), l10n),
                        value,
                        colors.warning,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.warning, l10n.consoleByLevel),
                _Breakdown(
                  bars: [
                    for (final MapEntry(:key, :value) in stats.byLevel.entries)
                      _bar(
                        _levelLabel(key, l10n),
                        value,
                        key == 'danger' ? colors.danger : colors.warning,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.event, l10n.consoleByWeekday),
                SoftCard(
                  child: _Columns(
                    labels: weekdays,
                    values: [
                      for (var d = 1; d <= 7; d++) stats.byWeekday[d] ?? 0,
                    ],
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.timer, l10n.consoleByHour),
                SoftCard(
                  child: _Columns(
                    labels: [
                      for (var h = 0; h < 24; h++)
                        if (h % 6 == 0) '${h}h' else '',
                    ],
                    values: [for (var h = 0; h < 24; h++) stats.byHour[h] ?? 0],
                    color: colors.info,
                    semanticsLabels: [
                      for (var h = 0; h < 24; h++) l10n.consoleHourLabel('$h'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.trophy, l10n.consoleTop),
                GroupedCard(
                  children: [
                    for (final top in stats.top)
                      CardRow(
                        leading: _KindBadge(kind: top.kind),
                        title: consoleElement(top.kind, top.element),
                        subtitle: l10n.consoleTopCount(
                          '${top.count}',
                          '${top.pending}',
                        ),
                      ),
                  ],
                ),
              ],
              if (stats.topAlerts.isNotEmpty) ...[
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.groups, l10n.consoleTopAlerts),
                GroupedCard(
                  children: [
                    for (final alert in stats.topAlerts)
                      CardRow(
                        leading: _KindBadge(kind: alert.kind),
                        title: alert.title,
                        subtitle: l10n.consoleTopAlertPeople(
                          '${alert.people}',
                          '${alert.confirmations}',
                        ),
                      ),
                  ],
                ),
              ],
              if (session.isAdmin && stats.byReviewer.isNotEmpty) ...[
                const SizedBox(height: 16),
                _SectionTitle(SafeIcons.adminPanel, l10n.consoleByReviewer),
                GroupedCard(
                  children: [
                    for (final r in stats.byReviewer)
                      CardRow(
                        leading: const Icon(SafeIcons.account),
                        title: r.email,
                        subtitle: l10n.consoleReviewerCount(
                          '${r.count}',
                          '${r.validated}',
                        ),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// En-tête de la console : photo, salutation, rôle, et ce qui attend.
class _Hero extends ConsumerWidget {
  const new({required this.session, required this.pending});

  final AccountSession session;
  final int pending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, Color.lerp(primary, Colors.black, 0.3)!],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ProfileAvatar(
                        name: session.displayName,
                        stats: ref.watch(rewardsProvider).value,
                        radius: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.consoleHello(session.displayName),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              session.isAdmin
                                  ? l10n.accountAdminBadge
                                  : l10n.accountModeratorBadge,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    pending == 0
                        ? l10n.consoleHeroNothing
                        : l10n.consoleHeroPending('$pending'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  if (pending > 0) ...[
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      icon: const Icon(SafeIcons.inbox),
                      label: Text(l10n.consoleHeroReview),
                      onPressed: () =>
                          DefaultTabController.of(context).animateTo(1),
                    ),
                  ],
                ],
              ),
            ),
            ExcludeSemantics(
              child: Illustration(
                pending == 0 ? Illustrations.safe : Illustrations.alert,
                width: 92,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Titre de section avec son icône.
class _SectionTitle extends StatelessWidget {
  const new(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                text,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pastille ronde colorée du type d'un élément.
class _KindBadge extends StatelessWidget {
  const new({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(_kindIcon(kind), size: 20, color: color),
    );
  }
}

typedef _Kpi = (
  String label,
  String value,
  IconData icon,
  Color color, {
  bool highlight,
  int? trend,
});

_Kpi _kpi(
  String label,
  String value,
  IconData icon,
  Color color, {
  bool highlight = false,
  int? trend,
}) => (label, value, icon, color, highlight: highlight, trend: trend);

class _KpiGrid extends StatelessWidget {
  const new({required this.tiles});

  final List<_Kpi> tiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 560 ? 3 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (label, value, icon, color, :highlight, :trend) in tiles)
              SizedBox(
                width: width,
                child: Semantics(
                  container: true,
                  label: [
                    '$label : $value',
                    if (trend != null) l10n.consoleTrendLabel('$trend'),
                  ].join(', '),
                  excludeSemantics: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: highlight
                          ? color.withValues(alpha: 0.14)
                          : theme.colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(18),
                      border: highlight
                          ? Border.all(color: color.withValues(alpha: 0.5))
                          : null,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(icon, size: 18, color: color),
                              ),
                              const Spacer(),
                              if (trend != null) _TrendChip(trend: trend),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            value,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// « ▲ 20 % » par rapport à la période précédente.
class _TrendChip extends StatelessWidget {
  const new({required this.trend});

  final int trend;

  @override
  Widget build(BuildContext context) {
    final colors = SafeLinkColors.of(context);
    final color = trend > 0
        ? colors.success
        : trend < 0
        ? colors.danger
        : colors.textSecondary;
    final arrow = trend > 0
        ? '▲'
        : trend < 0
        ? '▼'
        : '=';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          trend == 0 ? arrow : '$arrow ${trend.abs()} %',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Colonnes simples (jours de la semaine, heures).
class _Columns extends StatelessWidget {
  const new({
    required this.labels,
    required this.values,
    required this.color,
    this.semanticsLabels,
  });

  final List<String> labels;
  final List<int> values;
  final Color color;
  final List<String>? semanticsLabels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final peak = values.fold(0, math.max);
    final names = semanticsLabels ?? labels;
    return Semantics(
      label: [
        for (var i = 0; i < values.length; i++)
          if (values[i] > 0) '${names[i]} : ${values[i]}',
      ].join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: 110,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: FractionallySizedBox(
                          heightFactor: peak == 0
                              ? 0.02
                              : math.max(0.02, values[i] / peak),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: values[i] == peak && peak > 0
                                  ? color
                                  : color.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 14,
                        child: FittedBox(
                          child: Text(
                            labels[i],
                            style: theme.textTheme.labelSmall,
                          ),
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

typedef _Series = (String label, Color color, int Function(DayCount) value);

/// Barres par jour (une couleur par série), avec légende et total.
class _DayChart extends StatelessWidget {
  const new({required this.days, required this.series});

  final List<DayCount> days;
  final List<_Series> series;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final values = [
      for (final (_, _, value) in series) [for (final d in days) value(d)],
    ];
    final peak = values.expand((v) => v).fold(0, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 16,
          children: [
            for (var i = 0; i < series.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: series[i].$2,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${series[i].$1} : ${values[i].fold(0, (a, b) => a + b)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        Semantics(
          label: [
            for (var i = 0; i < series.length; i++)
              '${series[i].$1} : ${values[i].fold(0, (a, b) => a + b)}',
          ].join(', '),
          child: SizedBox(
            height: 120,
            child: CustomPaint(
              painter: _BarsPainter(
                values: values,
                colors: [for (final s in series) s.$2],
                peak: peak,
                grid: colors.divider,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (days.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_day(days.first.day), style: theme.textTheme.labelSmall),
              Text('max $peak', style: theme.textTheme.labelSmall),
              Text(_day(days.last.day), style: theme.textTheme.labelSmall),
            ],
          ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  const new({
    required this.values,
    required this.colors,
    required this.peak,
    required this.grid,
  });

  final List<List<int>> values;
  final List<Color> colors;
  final int peak;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      line,
    );
    if (values.isEmpty || values.first.isEmpty) return;
    final count = values.first.length;
    final slot = size.width / count;
    final barWidth = math.max(1, slot * 0.8 / values.length);
    for (var s = 0; s < values.length; s++) {
      final paint = Paint()..color = colors[s];
      for (var i = 0; i < count; i++) {
        final v = values[s][i];
        if (v == 0 || peak == 0) continue;
        final h = math.max(2, size.height * v / peak);
        final left = i * slot + slot * 0.1 + s * barWidth;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, size.height - h, barWidth - 0.5, h.toDouble()),
            const Radius.circular(2),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.values != values || old.peak != peak || old.colors != colors;
}

/// Barres horizontales : une ligne par catégorie, triées.
/// Une barre d'une répartition : libellé, nombre, couleur, et une icône ou
/// une initiale.
typedef _Bar = (
  String label,
  int value,
  Color color, {
  IconData? icon,
  String? badge,
});

_Bar _bar(
  String label,
  int value,
  Color color, {
  IconData? icon,
  String? badge,
}) => (label, value, color, icon: icon, badge: badge);

class _Breakdown extends StatelessWidget {
  const new({required this.bars});

  final List<_Bar> bars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = [...bars]..sort((a, b) => b.$2.compareTo(a.$2));
    final total = entries.fold(0, (a, e) => a + e.$2);
    return SoftCard(
      child: Column(
        children: [
          for (final (label, value, color, :icon, :badge) in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Semantics(
                label: '$label : $value',
                excludeSemantics: true,
                child: Row(
                  children: [
                    if (icon != null || badge != null) ...[
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: badge != null
                              ? color
                              : color.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: badge != null
                            ? Text(
                                badge,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : Icon(icon, size: 15, color: color),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      flex: 5,
                      child: Text(label, style: theme.textTheme.bodySmall),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : value / total,
                          minHeight: 10,
                          color: color,
                          backgroundColor: color.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '$value',
                        textAlign: TextAlign.end,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// --- Signalements ------------------------------------------------------

class _ReportsTab extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends ConsumerState<_ReportsTab> {
  final _search = TextEditingController();
  final _selected = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setFilter(ReportFilter Function(ReportFilter) change) {
    ref
        .read(adminReportFilterProvider.notifier)
        .set(change(ref.read(adminReportFilterProvider)));
    setState(_selected.clear);
  }

  Future<void> _rejectSelected() async {
    final l10n = AppLocalizations.of(context);
    final note = await _askNote(context, l10n.consoleRejectTitle);
    if (note == null || !mounted) return;
    await runAdminAction(context, ref, {
      'action': 'refuser',
      'ids': _selected.toList(),
      'note': note,
    }, message: (r) => l10n.consoleRejectedCount('${r['count'] ?? 0}'));
    if (mounted) setState(_selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(adminReportFilterProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (value, label) in [
                      ('pending', l10n.consoleFilterPending),
                      ('validated', l10n.consoleFilterValidated),
                      ('rejected', l10n.consoleFilterRejected),
                      (null, l10n.consoleFilterAll),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: filter.status == value,
                          onSelected: (_) => _setFilter(
                            (f) => f.copyWith(status: () => value),
                          ),
                        ),
                      ),
                    DropdownButton<String?>(
                      value: filter.kind,
                      underline: const SizedBox.shrink(),
                      items: [
                        DropdownMenuItem(
                          child: Text(l10n.consoleFilterAllKinds),
                        ),
                        for (final kind in ReportKind.values)
                          DropdownMenuItem(
                            value: kind.code,
                            child: Text(_kindLabel(kind.code, l10n)),
                          ),
                      ],
                      onChanged: (value) =>
                          _setFilter((f) => f.copyWith(kind: () => value)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(SafeIcons.search),
                  labelText: l10n.consoleSearch,
                ),
                onSubmitted: (text) =>
                    _setFilter((f) => f.copyWith(search: text)),
              ),
              if (_selected.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.consoleSelected('${_selected.length}'),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(_selected.clear),
                        child: Text(l10n.adminCancel),
                      ),
                      FilledButton.tonal(
                        onPressed: _rejectSelected,
                        child: Text(
                          l10n.consoleRejectSelection('${_selected.length}'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(adminReportsProvider.future),
            child: _async(
              context,
              ref.watch(adminReportsProvider),
              () => ref.invalidate(adminReportsProvider),
              (reports) => reports.isEmpty
                  ? _Centered(
                      icon: SafeIcons.inbox,
                      text: l10n.consoleReportsEmpty,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        for (final report in reports)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _ReportCard(
                              report: report,
                              selected: _selected.contains(report.id),
                              onSelect: report.status == 'pending'
                                  ? (value) => setState(
                                      () => value
                                          ? _selected.add(report.id)
                                          : _selected.remove(report.id),
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Note demandée avant un refus (vide permise). `null` : annulé.
Future<String?> _askNote(
  BuildContext context,
  String title, {
  String initial = '',
  String? confirm,
}) => showDialog<String>(
  context: context,
  builder: (context) => TextPromptDialog(
    title: title,
    label: AppLocalizations.of(context).consoleNoteHint,
    initial: initial,
    confirm: confirm ?? AppLocalizations.of(context).adminReject,
    maxLength: 500,
    maxLines: 3,
  ),
);

/// Boîte de dialogue avec un champ de texte ; elle garde son champ jusqu'à
/// sa fermeture complète.
class TextPromptDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.label,
    required this.confirm,
    this.initial = '',
    this.maxLength,
    this.maxLines = 1,
    this.capitalization = TextCapitalization.sentences,
    super.key,
  });

  final String title;
  final String label;
  final String confirm;
  final String initial;
  final int? maxLength;
  final int maxLines;
  final TextCapitalization capitalization;

  @override
  State<TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<TextPromptDialog> {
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
        autofocus: true,
        maxLength: widget.maxLength,
        maxLines: widget.maxLines,
        textCapitalization: widget.capitalization,
        decoration: InputDecoration(labelText: widget.label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

class _ReportCard extends ConsumerWidget {
  const new({required this.report, required this.selected, this.onSelect});

  final PendingReport report;
  final bool selected;
  final ValueChanged<bool>? onSelect;

  Future<void> _validate(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final alerts = ref.read(adminAlertsProvider).value ?? const [];
    final recent = alerts.any(
      (a) =>
          a.notifiedAt != null &&
          DateTime.now().difference(a.notifiedAt!) < const Duration(days: 1),
    );
    final result = await showDialog<_AlertDraft>(
      context: context,
      builder: (context) => _AlertDialog(
        title: l10n.adminValidateTitle,
        confirm: l10n.adminPublish,
        initial: _AlertDraft(
          title: defaultAlertTitle(report.motive, l10n),
          body: defaultAlertBody(report, l10n),
          level: report.level == 'danger' ? 'danger' : 'attention',
          notify: !recent,
        ),
        warnRecent: recent,
        withImageChoice: report.imagePath != null,
      ),
    );
    if (result == null || !context.mounted) return;
    await runAdminAction(
      context,
      ref,
      {
        'action': 'valider',
        'id': report.id,
        'title': result.title,
        'body': result.body,
        'level': result.level,
        'notifier': result.notify,
        if (report.imagePath != null && !result.withImage) 'sans_image': true,
      },
      message: (reply) => switch (reply['notified']) {
        true => l10n.consolePublishedNotified,
        _ when result.notify => l10n.adminValidatedNotSent,
        _ => l10n.adminValidated,
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final statusColor = switch (report.status) {
      'validated' => colors.success,
      'rejected' => colors.textSecondary,
      _ => colors.warning,
    };
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onSelect case final select?)
                Checkbox(value: selected, onChanged: (v) => select(v ?? false)),
              _KindBadge(kind: report.kind.code),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  consoleElement(report.kind.code, report.element),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              _Tag(switch (report.status) {
                'validated' => l10n.consoleStatusValidated,
                'rejected' => l10n.consoleStatusRejected,
                _ => l10n.consoleStatusPending,
              }, statusColor),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _Tag(reportMotiveLabel(report.motive, l10n), colors.info),
              _Tag(
                _levelLabel(report.level, l10n),
                report.level == 'danger' ? colors.danger : colors.warning,
              ),
              if (report.duplicates > 1)
                _Tag(
                  l10n.consoleDuplicates('${report.duplicates}'),
                  colors.danger,
                ),
              if (report.withAccount)
                _Tag(l10n.consoleWithAccount, colors.textSecondary),
            ],
          ),
          if (report.imagePath case final path?) ...[
            const SizedBox(height: 8),
            ReportPhoto(path: path),
          ],
          if (report.excerpt case final excerpt?) ...[
            const SizedBox(height: 8),
            Text('« $excerpt »', style: theme.textTheme.bodyMedium),
          ],
          if (report.comment case final comment?) ...[
            const SizedBox(height: 6),
            Text(l10n.adminComment(comment), style: theme.textTheme.bodySmall),
          ],
          if (report.signals.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              l10n.consoleSignals(report.signals.join(', ')),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
          if (report.adminNote case final note?) ...[
            const SizedBox(height: 6),
            Text(
              l10n.consoleNote(note),
              style: theme.textTheme.bodySmall?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            [
              _dayTime(report.createdAt),
              if (report.reviewedAt case final at?)
                l10n.consoleReviewedOn(_day(at)),
              ?report.appVersion,
            ].join(' · '),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 4,
            children: [
              TextButton(
                onPressed: () async {
                  final note = await _askNote(
                    context,
                    l10n.consoleAddNote,
                    initial: report.adminNote ?? '',
                    confirm: l10n.consoleSave,
                  );
                  if (note == null || !context.mounted) return;
                  await runAdminAction(context, ref, {
                    'action': 'note',
                    'id': report.id,
                    'note': note,
                  });
                },
                child: Text(l10n.consoleAddNote),
              ),
              if (report.status == 'pending') ...[
                TextButton(
                  onPressed: () async {
                    final note = await _askNote(
                      context,
                      l10n.consoleRejectTitle,
                    );
                    if (note == null || !context.mounted) return;
                    await runAdminAction(context, ref, {
                      'action': 'refuser',
                      'id': report.id,
                      'note': note,
                    }, message: (_) => l10n.adminRejected);
                  },
                  child: Text(l10n.adminReject),
                ),
                FilledButton(
                  onPressed: () => _validate(context, ref),
                  child: Text(l10n.adminValidate),
                ),
              ] else
                OutlinedButton(
                  onPressed: () => runAdminAction(context, ref, {
                    'action': 'rouvrir',
                    'id': report.id,
                  }),
                  child: Text(l10n.consoleReopen),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Capture d'un signalement « photo », lue dans le dossier privé ;
/// toucher l'agrandit.
class ReportPhoto extends ConsumerWidget {
  const new({required this.path, super.key});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PhotoThumbnail(
      image: ref.watch(adminReportImageProvider(path)),
      label: l10n.consolePhotoLabel,
    );
  }
}

class _Tag extends StatelessWidget {
  const new(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    ),
  );
}

// --- Alertes ------------------------------------------------------------

@immutable
final class _AlertDraft {
  const new({
    required this.title,
    required this.body,
    required this.level,
    required this.notify,
    this.kind = 'link',
    this.element = '',
    this.withImage = true,
  });

  final String title;
  final String body;
  final String level;
  final bool notify;
  final String kind;
  final String element;

  /// Publier la capture d'un signalement « photo ».
  final bool withImage;
}

/// Titre, texte, niveau (et, pour une alerte écrite à la main, type et
/// élément), avec le choix de prévenir tout le monde.
class _AlertDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.confirm,
    required this.initial,
    this.withElement = false,
    this.withNotify = true,
    this.warnRecent = false,
    this.withImageChoice = false,
  });

  final String title;
  final String confirm;
  final _AlertDraft initial;
  final bool withElement;
  final bool withNotify;
  final bool warnRecent;

  /// Propose de publier (ou non) la capture du signalement.
  final bool withImageChoice;

  @override
  State<_AlertDialog> createState() => _AlertDialogState();
}

class _AlertDialogState extends State<_AlertDialog> {
  late final _title = TextEditingController(text: widget.initial.title);
  late final _body = TextEditingController(text: widget.initial.body);
  late final _element = TextEditingController(text: widget.initial.element);
  late String _level = widget.initial.level;
  late String _kind = widget.initial.kind;
  late bool _notify = widget.initial.notify;
  late bool _withImage = widget.initial.withImage;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _element.dispose();
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().length >= 3 &&
      _body.text.trim().length >= 10 &&
      (!widget.withElement || _element.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.withElement) ...[
            DropdownButtonFormField<String>(
              initialValue: _kind,
              decoration: InputDecoration(labelText: l10n.consoleAlertKind),
              items: [
                // Pas d'alerte « photo » écrite à la main (aucune capture).
                for (final kind in ReportKind.values)
                  if (kind != ReportKind.photo)
                    DropdownMenuItem(
                      value: kind.code,
                      child: Text(_kindLabel(kind.code, l10n)),
                    ),
              ],
              onChanged: (v) => setState(() => _kind = v ?? _kind),
            ),
            TextField(
              controller: _element,
              decoration: InputDecoration(labelText: l10n.consoleAlertElement),
              onChanged: (_) => setState(() {}),
            ),
          ],
          TextField(
            controller: _title,
            maxLength: 80,
            decoration: InputDecoration(labelText: l10n.adminAlertTitle),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _body,
            maxLength: 400,
            maxLines: 4,
            decoration: InputDecoration(labelText: l10n.adminAlertBody),
            onChanged: (_) => setState(() {}),
          ),
          DropdownButtonFormField<String>(
            initialValue: _level,
            decoration: InputDecoration(labelText: l10n.consoleAlertLevel),
            items: [
              DropdownMenuItem(
                value: 'danger',
                child: Text(l10n.consoleLevelDanger),
              ),
              DropdownMenuItem(
                value: 'attention',
                child: Text(l10n.consoleLevelAttention),
              ),
            ],
            onChanged: (v) => setState(() => _level = v ?? _level),
          ),
          if (widget.withImageChoice)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.consolePublishPhoto),
              subtitle: Text(l10n.consolePublishPhotoHelp),
              value: _withImage,
              onChanged: (v) => setState(() => _withImage = v),
            ),
          if (widget.withNotify) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.adminNotifyAll),
              value: _notify,
              onChanged: (v) => setState(() => _notify = v),
            ),
            if (widget.warnRecent)
              Text(
                l10n.adminNotifiedToday,
                style: TextStyle(color: colors.warning),
              ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(
                  context,
                  _AlertDraft(
                    title: _title.text.trim(),
                    body: _body.text.trim(),
                    level: _level,
                    notify: widget.withNotify && _notify,
                    kind: _kind,
                    element: _element.text.trim(),
                    withImage: _withImage,
                  ),
                )
              : null,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

class _AlertsTab extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends ConsumerState<_AlertsTab> {
  bool _retracted = false;

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final draft = await showDialog<_AlertDraft>(
      context: context,
      builder: (context) => _AlertDialog(
        title: l10n.consoleNewAlert,
        confirm: l10n.adminPublish,
        withElement: true,
        initial: const _AlertDraft(
          title: '',
          body: '',
          level: 'danger',
          notify: false,
        ),
      ),
    );
    if (draft == null || !mounted) return;
    await runAdminAction(
      context,
      ref,
      {
        'action': 'creer',
        'kind': draft.kind,
        'element': draft.element,
        'title': draft.title,
        'body': draft.body,
        'level': draft.level,
        'notifier': draft.notify,
      },
      message: (reply) => reply['notified'] == true
          ? l10n.consolePublishedNotified
          : l10n.adminValidated,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(l10n.consoleAlertsActive),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(l10n.consoleAlertsRetracted),
                    ),
                  ],
                  selected: {_retracted},
                  onSelectionChanged: (s) =>
                      setState(() => _retracted = s.single),
                ),
                FilledButton.icon(
                  icon: const Icon(SafeIcons.newItem),
                  label: Text(l10n.consoleNewAlert),
                  onPressed: _create,
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(adminAlertsProvider.future),
              child: _async(
                context,
                ref.watch(adminAlertsProvider),
                () => ref.invalidate(adminAlertsProvider),
                (all) {
                  final alerts = [
                    for (final a in all)
                      if ((a.retractedAt != null) == _retracted) a,
                  ];
                  if (alerts.isEmpty) {
                    return _Centered(
                      icon: SafeIcons.notifications,
                      text: l10n.consoleAlertsEmpty,
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      for (final alert in alerts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: CommunityAlertCard(
                            alert: alert,
                            trailing: _AlertActions(alert: alert),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertActions extends ConsumerWidget {
  const new({required this.alert});

  final CommunityAlert alert;

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final draft = await showDialog<_AlertDraft>(
      context: context,
      builder: (context) => _AlertDialog(
        title: l10n.consoleEdit,
        confirm: l10n.consoleSave,
        withNotify: false,
        initial: _AlertDraft(
          title: alert.title,
          body: alert.body,
          level: alert.level,
          notify: false,
        ),
      ),
    );
    if (draft == null || !context.mounted) return;
    await runAdminAction(context, ref, {
      'action': 'modifier',
      'id': alert.id,
      'title': draft.title,
      'body': draft.body,
      'level': draft.level,
    });
  }

  Future<bool> _confirm(BuildContext context, String title, String body) async {
    final l10n = AppLocalizations.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.adminCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(title),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final active = alert.retractedAt == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [
            if (alert.manual) l10n.consoleManual,
            if (alert.notifiedAt case final at?)
              l10n.consoleNotifiedOn(_day(at)),
            if (alert.updatedAt case final at?) l10n.consoleUpdatedOn(_day(at)),
            if (alert.pinned) l10n.alertPinned,
            if (alert.expiresAt case final at?) l10n.alertUntil(_day(at)),
          ].join(' · '),
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        Wrap(
          spacing: 4,
          children: [
            TextButton(
              onPressed: () => _edit(context, ref),
              child: Text(l10n.consoleEdit),
            ),
            if (active) ...[
              TextButton(
                onPressed: () => runAdminAction(context, ref, {
                  'action': 'epingler',
                  'id': alert.id,
                  'pinned': !alert.pinned,
                }),
                child: Text(alert.pinned ? l10n.consoleUnpin : l10n.consolePin),
              ),
              TextButton(
                onPressed: () async {
                  final days = await showModalBottomSheet<int>(
                    context: context,
                    useRootNavigator: true,
                    showDragHandle: true,
                    builder: (context) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final d in contentDurations)
                            ListTile(
                              leading: const Icon(SafeIcons.timer),
                              title: Text(l10n.contentsDays('$d')),
                              onTap: () => Navigator.pop(context, d),
                            ),
                          ListTile(
                            leading: const Icon(SafeIcons.close),
                            title: Text(l10n.consoleExpiryNone),
                            onTap: () => Navigator.pop(context, 0),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (days == null || !context.mounted) return;
                  await runAdminAction(context, ref, {
                    'action': 'expiration',
                    'id': alert.id,
                    'expires_at': days == 0
                        ? null
                        : DateTime.now()
                              .toUtc()
                              .add(Duration(days: days))
                              .toIso8601String(),
                  });
                },
                child: Text(l10n.consoleExpiry),
              ),
              TextButton(
                onPressed: () async {
                  if (!await _confirm(
                        context,
                        l10n.consoleNotifySend,
                        l10n.consoleNotifyConfirm,
                      ) ||
                      !context.mounted) {
                    return;
                  }
                  await runAdminAction(
                    context,
                    ref,
                    {'action': 'notifier', 'id': alert.id},
                    message: (r) => r['notified'] == true
                        ? l10n.consoleNotified
                        : l10n.adminActionFailed,
                  );
                },
                child: Text(l10n.consoleNotifyAgain),
              ),
              TextButton(
                onPressed: () async {
                  if (!await _confirm(
                        context,
                        l10n.adminRetract,
                        l10n.adminRetractBody(alert.title),
                      ) ||
                      !context.mounted) {
                    return;
                  }
                  await runAdminAction(context, ref, {
                    'action': 'retirer',
                    'id': alert.id,
                  }, message: (_) => l10n.adminRetractedDone);
                },
                child: Text(l10n.adminRetract),
              ),
            ] else
              TextButton(
                onPressed: () => runAdminAction(context, ref, {
                  'action': 'republier',
                  'id': alert.id,
                }),
                child: Text(l10n.consoleRepublish),
              ),
          ],
        ),
      ],
    );
  }
}

// --- Comptes -------------------------------------------------------------

class _UsersTab extends ConsumerStatefulWidget {
  const new({required this.selfId});

  final String selfId;

  @override
  ConsumerState<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends ConsumerState<_UsersTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _actions(AdminUser user) async {
    final l10n = AppLocalizations.of(context);
    final blocked = user.blockedAt(DateTime.now());
    final action = await showModalBottomSheet<Map<String, Object?>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(user.name ?? user.email),
              subtitle: Text(user.email),
            ),
            for (final (role, label, icon) in [
              ('admin', l10n.consoleRoleAdmin, SafeIcons.adminPanel),
              ('moderateur', l10n.consoleRoleModerator, SafeIcons.shield),
              ('aucun', l10n.consoleRoleNone, SafeIcons.account),
            ])
              if ((user.role ?? 'aucun') != role)
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  onTap: () => Navigator.pop(context, {
                    'action': 'role',
                    'id': user.id,
                    'role': role,
                  }),
                ),
            ListTile(
              leading: const Icon(SafeIcons.block),
              title: Text(blocked ? l10n.consoleUnblock : l10n.consoleBlock),
              onTap: () => Navigator.pop(context, {
                'action': blocked ? 'debloquer' : 'bloquer',
                'id': user.id,
              }),
            ),
            ListTile(
              leading: Icon(
                SafeIcons.personOff,
                color: SafeLinkColors.of(context).danger,
              ),
              title: Text(l10n.consoleDeleteUser),
              onTap: () => Navigator.pop(context, {
                'action': 'supprimer_compte',
                'id': user.id,
              }),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action['action'] == 'supprimer_compte') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.consoleDeleteUser),
          content: Text(l10n.consoleDeleteUserConfirm(user.email)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.adminCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SafeLinkColors.of(context).danger,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.accountDeleteConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    if (!mounted) return;
    await runAdminAction(context, ref, action);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final now = DateTime.now();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(SafeIcons.search),
              labelText: l10n.consoleUsersSearch,
            ),
            onSubmitted: (text) =>
                ref.read(adminUserSearchProvider.notifier).set(text),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(adminUsersProvider.future),
            child: _async(
              context,
              ref.watch(adminUsersProvider),
              () => ref.invalidate(adminUsersProvider),
              (users) => users.isEmpty
                  ? _Centered(
                      icon: SafeIcons.groups,
                      text: l10n.consoleUsersEmpty,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        GroupedCard(
                          children: [
                            for (final user in users)
                              CardRow(
                                leading: CircleAvatar(
                                  radius: 18,
                                  child: Text(
                                    (user.name ?? user.email).isEmpty
                                        ? '?'
                                        : (user.name ?? user.email)
                                              .characters
                                              .first
                                              .toUpperCase(),
                                  ),
                                ),
                                title: [
                                  user.name ?? user.email,
                                  if (user.id == widget.selfId)
                                    '(${l10n.consoleYou})',
                                ].join(' '),
                                subtitle: [
                                  if (user.name != null) user.email,
                                  l10n.consoleUserMeta(
                                    _day(user.createdAt),
                                    '${user.reports}',
                                  ),
                                  if (user.lastSignInAt case final at?)
                                    l10n.consoleUserLastSeen(_day(at))
                                  else
                                    l10n.consoleUserNeverSeen,
                                  [
                                    if (user.isAdmin) l10n.consoleUserAdmin,
                                    if (user.isModerator)
                                      l10n.consoleUserModerator,
                                    if (user.validated > 0)
                                      l10n.consoleUserValidated(
                                        '${user.validated}',
                                      ),
                                    if (user.provider == 'google')
                                      l10n.consoleUserGoogle,
                                    if (!user.confirmed)
                                      l10n.consoleUserUnconfirmed,
                                    if (user.blockedAt(now))
                                      l10n.consoleUserBlocked,
                                  ].join(' · '),
                                ].where((s) => s.isNotEmpty).join('\n'),
                                trailing: user.blockedAt(now)
                                    ? Icon(
                                        SafeIcons.block,
                                        color: colors.danger,
                                      )
                                    : null,
                                onTap: user.id == widget.selfId
                                    ? null
                                    : () => _actions(user),
                              ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

// --- Journal ------------------------------------------------------------

String _logLabel(AdminLogEntry entry, AppLocalizations l10n) =>
    switch (entry.action) {
      'valider' => l10n.consoleLogValidate,
      'refuser' => l10n.consoleLogReject,
      'rouvrir' => l10n.consoleLogReopen,
      'note' => l10n.consoleLogNote,
      'creer' => l10n.consoleLogCreate,
      'modifier' => l10n.consoleLogEdit,
      'retirer' => l10n.consoleLogRetract,
      'republier' => l10n.consoleLogRepublish,
      'notifier' => l10n.consoleLogNotify,
      'role' when entry.detail['admin'] == true => l10n.consoleLogRoleOn,
      'role' => l10n.consoleLogRoleOff,
      'bloquer' => l10n.consoleLogBlock,
      'debloquer' => l10n.consoleLogUnblock,
      'supprimer_compte' => l10n.consoleLogDeleteUser,
      final other => l10n.consoleLogOther(other),
    };

class _LogTab extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminLogProvider.future),
      child: _async(
        context,
        ref.watch(adminLogProvider),
        () => ref.invalidate(adminLogProvider),
        (entries) => entries.isEmpty
            ? _Centered(icon: SafeIcons.history, text: l10n.consoleLogEmpty)
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  GroupedCard(
                    children: [
                      for (final entry in entries)
                        CardRow(
                          leading: const Icon(SafeIcons.history),
                          title:
                              '${entry.adminEmail ?? '?'} '
                              '${_logLabel(entry, l10n)}',
                          subtitle: [
                            _dayTime(entry.at),
                            if (entry.detail['title'] case final String t) t,
                            if (entry.detail['email'] case final String e) e,
                            if (entry.detail['note'] case final String n) n,
                          ].join(' · '),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
