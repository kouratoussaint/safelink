import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/action_sheet.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/avatar.dart';
import 'package:safelink/features/account/rewards_views.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_export.dart';
import 'package:safelink/features/admin/admin_mail.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/admin/admin_moderation.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/admin/content_image.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/alert_detail_screen.dart';
import 'package:safelink/features/community/alert_views.dart';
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
    final account = ref.watch(accountProvider);
    // Le compte déjà connu reste valable pendant qu'il est relu : la
    // console n'est pas remplacée par un écran de chargement.
    final known = account.hasValue ? AsyncData(account.value) : account;
    return switch (known) {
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

class _Console extends ConsumerStatefulWidget {
  const new({required this.session});

  final AccountSession session;

  @override
  ConsumerState<_Console> createState() => _ConsoleState();
}

/// Accueil de la console : salutation, signalements à examiner, résumé,
/// puis une carte par partie (ouverte en plein écran, voir
/// [ConsoleSectionScreen]).
class _ConsoleState extends ConsumerState<_Console> {
  AccountSession get session => widget.session;

  Future<void> _export(BuildContext context, WidgetRef ref, String what) async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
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

  /// Ouvre une partie de la console en plein écran, Retour ramenant à
  /// l'accueil de la console.
  void _open(BuildContext context, ConsoleSection section) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ConsoleSectionScreen(section: section, session: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final stats = ref.watch(adminStatsProvider).value;
    final pending = stats?.reports['pending'] ?? 0;
    final admin = session.isAdmin;
    final sections = [
      for (final section in ConsoleSection.values)
        if (section != ConsoleSection.dashboard &&
            (admin || !section.adminOnly))
          section,
    ];
    // Accueil de la console en cartes (maquette validée le 09/12/2026) :
    // chaque partie s'ouvre en plein écran, le Journal en dernier.
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(adminStatsProvider.future),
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
                  RoundIconButton(
                    icon: SafeIcons.arrowBack,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: context.goUp,
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    tooltip: l10n.consoleExport,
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
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: t.tile,
                        shape: BoxShape.circle,
                        boxShadow: t.floatingShadow,
                      ),
                      child: SizedBox.square(
                        dimension: LumiereSpace.target,
                        child: Icon(SafeIcons.download, size: 20, color: t.ink),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                admin ? l10n.consoleTitle : l10n.consoleTitleModerator,
                style: LumiereType.body(context, color: t.muted),
              ),
              Semantics(
                header: true,
                child: Text(
                  l10n.consoleHome,
                  style: LumiereType.consoleScreen(context),
                ),
              ),
              const SizedBox(height: 16),
              _Hero(
                session: session,
                pending: pending,
                oldest: stats?.oldestPending,
                onReview: () => _open(context, ConsoleSection.reports),
              ),
              const SizedBox(height: 12),
              _SummaryCard(
                stats: stats,
                onTap: () => _open(context, ConsoleSection.dashboard),
              ),
              const SizedBox(height: LumiereSpace.section),
              Semantics(
                header: true,
                child: Text(
                  l10n.consoleManage,
                  style: LumiereType.section(context),
                ),
              ),
              const SizedBox(height: 10),
              _SectionGrid(
                children: [
                  for (final section in sections)
                    _SectionCard(
                      section: section,
                      subtitle: section.subtitle(l10n, stats),
                      badge: section == ConsoleSection.reports && pending > 0
                          ? pending
                          : null,
                      onTap: () => _open(context, section),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Parties de la console, dans l'ordre des cartes ; le Journal en dernier.
enum ConsoleSection {
  dashboard,
  reports,
  alerts,
  users,
  contents,
  moderation,
  mail,
  log;

  /// Réservée aux administrateurs.
  bool get adminOnly => this == users || this == mail || this == log;

  IconData get icon => switch (this) {
    dashboard => SafeIcons.tune,
    reports => SafeIcons.inbox,
    alerts => SafeIcons.notificationsActive,
    users => SafeIcons.groups,
    contents => SafeIcons.article,
    moderation => SafeIcons.factCheck,
    mail => SafeIcons.mail,
    log => SafeIcons.history,
  };

  IconFamily get family => switch (this) {
    dashboard => IconFamily.accent,
    reports => IconFamily.amber,
    alerts => IconFamily.danger,
    users => IconFamily.info,
    contents => IconFamily.violet,
    moderation => IconFamily.success,
    mail => IconFamily.accent,
    log => IconFamily.neutral,
  };

  String label(AppLocalizations l10n) => switch (this) {
    dashboard => l10n.consoleTabDashboard,
    reports => l10n.consoleTabReports,
    alerts => l10n.consoleTabAlerts,
    users => l10n.consoleTabUsers,
    contents => l10n.consoleTabContents,
    moderation => l10n.consoleTabModeration,
    mail => l10n.consoleTabMail,
    log => l10n.consoleTabLog,
  };

  /// Une ligne d'état sous le nom de la carte.
  String subtitle(AppLocalizations l10n, AdminStats? stats) => switch (this) {
    dashboard => '',
    reports =>
      (stats?.reports['pending'] ?? 0) == 0
          ? l10n.consoleCardReportsNone
          : l10n.consoleCardReportsPending(stats!.reports['pending']!),
    alerts => l10n.consoleCardAlerts(stats?.alerts['active'] ?? 0),
    users => l10n.consoleCardUsers(stats?.accounts['total'] ?? 0),
    contents => l10n.consoleCardContents,
    moderation => l10n.consoleCardModeration,
    mail => l10n.consoleCardMail,
    log => l10n.consoleCardLog,
  };
}

/// Une partie de la console en plein écran : Retour (flèche ou bouton du
/// téléphone) défait d'abord l'étape en cours (mode « Sélectionner »),
/// puis ramène à l'accueil de la console.
class ConsoleSectionScreen extends ConsumerStatefulWidget {
  const new({required this.section, required this.session, super.key});

  final ConsoleSection section;
  final AccountSession session;

  @override
  ConsumerState<ConsoleSectionScreen> createState() =>
      _ConsoleSectionScreenState();
}

class _ConsoleSectionScreenState extends ConsumerState<ConsoleSectionScreen> {
  /// Étape à défaire au prochain Retour, posée par la partie qui en a une.
  final _backStep = ValueNotifier<VoidCallback?>(null);

  @override
  void dispose() {
    _backStep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final session = widget.session;
    final body = switch (widget.section) {
      ConsoleSection.dashboard => _Dashboard(session: session),
      ConsoleSection.reports => _ReportsTab(backStep: _backStep),
      ConsoleSection.alerts => const _AlertsTab(),
      ConsoleSection.users => _UsersTab(selfId: session.userId),
      ConsoleSection.contents => const AdminContentsTab(),
      ConsoleSection.moderation => const AdminModerationTab(),
      ConsoleSection.mail => const AdminMailTab(),
      ConsoleSection.log => const _LogTab(),
    };
    return ListenableBuilder(
      listenable: _backStep,
      builder: (context, child) => PopScope(
        canPop: _backStep.value == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _backStep.value?.call();
        },
        child: child!,
      ),
      child: Scaffold(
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
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  12,
                  LumiereSpace.screen,
                  8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.consoleHome,
                      style: LumiereType.body(context, color: t.muted),
                    ),
                    Semantics(
                      header: true,
                      child: Text(
                        widget.section.label(l10n),
                        style: LumiereType.consoleScreen(context),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// Carte « Résumé » de l'accueil : trois chiffres de la période, et le
/// tableau de bord complet au toucher.
class _SummaryCard extends StatelessWidget {
  const new({required this.stats, required this.onTap});

  final AdminStats? stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final stats = this.stats;
    Widget figure(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: t.background,
          borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: LumiereType.section(context).copyWith(fontSize: 20),
            ),
            Text(label, style: LumiereType.meta(context)),
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: LumiereTile(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconBadge(ConsoleSection.dashboard.icon, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.consoleTabDashboard,
                          style: LumiereType.card(context),
                        ),
                        if (stats != null)
                          Text(
                            l10n.consolePeriod('${stats.days}'),
                            style: LumiereType.meta(context),
                          ),
                      ],
                    ),
                  ),
                  Icon(SafeIcons.chevronRight, color: t.muted),
                ],
              ),
              if (stats != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    figure(
                      '${stats.reports['period'] ?? 0}',
                      l10n.consoleCardReceived,
                    ),
                    const SizedBox(width: 8),
                    figure(
                      '${stats.current['validated'] ?? 0}',
                      l10n.consoleCardPublished,
                    ),
                    const SizedBox(width: 8),
                    figure(
                      stats.reviewHours == null
                          ? '—'
                          : reviewDelayText(stats.reviewHours!, l10n),
                      l10n.consoleCardDelay,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartes des parties, deux par ligne.
class _SectionGrid extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 12),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

/// Carte d'une partie : icône, nom, ligne d'état, pastille de compte.
class _SectionCard extends StatelessWidget {
  const new({
    required this.section,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final ConsoleSection section;
  final String subtitle;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final badge = this.badge;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: LumiereTile(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 108),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconBadge(section.icon, family: section.family, size: 44),
                    const Spacer(),
                    if (badge != null)
                      Container(
                        constraints: const BoxConstraints(minWidth: 24),
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.danger,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$badge',
                          style: LumiereType.meta(
                            context,
                            color: t.tile,
                          ).copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(section.label(l10n), style: LumiereType.card(context)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: LumiereType.meta(context)),
                ],
              ],
            ),
          ),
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
  // Pendant un rechargement (après chaque action), la liste déjà là reste
  // affichée, avec une fine barre en haut ; le rond de chargement plein
  // écran ne sert qu'au premier chargement.
  if (value.hasValue) {
    final content = builder(value.requireValue);
    if (!value.isLoading) return content;
    return Stack(
      children: [
        content,
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: LinearProgressIndicator(minHeight: 2),
        ),
      ],
    );
  }
  return switch (value) {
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
    final t = LumiereTokens.of(context);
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
          String? trendText(int? t) =>
              t == null ? null : l10n.consoleTrendLabel('$t');
          final weekdays = [
            l10n.consoleMon,
            l10n.consoleTue,
            l10n.consoleWed,
            l10n.consoleThu,
            l10n.consoleFri,
            l10n.consoleSat,
            l10n.consoleSun,
          ];
          List<ChartEntry> sorted(
            Map<String, int> map,
            String Function(String) label,
          ) {
            final entries = [
              for (final MapEntry(:key, :value) in map.entries)
                (label: label(key), value: value),
            ]..sort((a, b) => b.value.compareTo(a.value));
            return entries;
          }

          final operators = [...stats.byOperator.entries]
            ..sort((a, b) => b.value.compareTo(a.value));
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              LumiereSpace.screen,
              8,
              LumiereSpace.screen,
              32,
            ),
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.consoleOverview,
                  style: LumiereType.section(context),
                ),
              ),
              const SizedBox(height: 10),
              SegmentedFilter<int>(
                choices: [
                  for (final d in const [7, 30, 90])
                    (value: d, label: l10n.consolePeriod('$d'), count: null),
                ],
                selected: days,
                onChanged: (d) => ref.read(adminPeriodProvider.notifier).set(d),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.consoleTrendNote(l10n.consolePeriod('$days')),
                style: LumiereType.meta(context),
              ),
              const SizedBox(height: 12),
              BentoGrid(
                children: [
                  WideCell(
                    StatTile(
                      hero: true,
                      value: '${stats.reports['period'] ?? 0}',
                      label: l10n.consoleKpiPeriod,
                      icon: SafeIcons.campaign,
                      trend: trend(stats.reports['period'] ?? 0, 'received'),
                      trendLabel: trendText(
                        trend(stats.reports['period'] ?? 0, 'received'),
                      ),
                      footer: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TagChip(
                            l10n.consoleTodayCount(
                              '${stats.reports['today'] ?? 0}',
                            ),
                          ),
                          const SizedBox(height: 12),
                          _DayChart(
                            days: stats.perDay,
                            series: [
                              (
                                l10n.consoleChartReceived,
                                t.series[0],
                                (d) => d.received,
                              ),
                              (
                                l10n.consoleChartReviewed,
                                t.series[1],
                                (d) => d.validated + d.rejected,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  StatTile(
                    value: '$pending',
                    label: l10n.consoleKpiPending,
                    icon: SafeIcons.inbox,
                    family: IconFamily.amber,
                  ),
                  StatTile(
                    value: rate == null
                        ? '—'
                        : l10n.consolePercent('${(rate * 100).round()}'),
                    label: l10n.consoleKpiRate,
                    icon: SafeIcons.factCheck,
                    family: IconFamily.success,
                  ),
                  StatTile(
                    value: '${stats.current['validated'] ?? 0}',
                    label: l10n.consoleKpiValidatedPeriod,
                    icon: SafeIcons.checkCircle,
                    family: IconFamily.success,
                    trend: trend(stats.current['validated'] ?? 0, 'validated'),
                    trendLabel: trendText(
                      trend(stats.current['validated'] ?? 0, 'validated'),
                    ),
                  ),
                  StatTile(
                    value: stats.reviewHours == null
                        ? '—'
                        : reviewDelayText(stats.reviewHours!, l10n),
                    label: l10n.consoleKpiDelay,
                    icon: SafeIcons.timer,
                    family: IconFamily.amber,
                  ),
                  StatTile(
                    value: '${stats.alerts['active'] ?? 0}',
                    label: l10n.consoleKpiAlerts,
                    icon: SafeIcons.notificationsActive,
                    family: IconFamily.danger,
                    trend: trend(stats.alerts['period'] ?? 0, 'alerts'),
                    trendLabel: trendText(
                      trend(stats.alerts['period'] ?? 0, 'alerts'),
                    ),
                  ),
                  StatTile(
                    value: '${stats.current['confirmations'] ?? 0}',
                    label: l10n.consoleKpiConfirmations,
                    icon: SafeIcons.groups,
                    family: IconFamily.violet,
                    trend: trend(
                      stats.current['confirmations'] ?? 0,
                      'confirmations',
                    ),
                    trendLabel: trendText(
                      trend(
                        stats.current['confirmations'] ?? 0,
                        'confirmations',
                      ),
                    ),
                  ),
                ],
              ),
              if (session.isAdmin) ...[
                const SizedBox(height: LumiereSpace.section),
                _SectionTitle(SafeIcons.groups, l10n.consoleCommunity),
                BentoGrid(
                  children: [
                    StatTile(
                      value: '${stats.accounts['total'] ?? 0}',
                      label: l10n.consoleKpiAccounts,
                      icon: SafeIcons.account,
                      family: IconFamily.info,
                    ),
                    StatTile(
                      value: '${stats.accounts['period'] ?? 0}',
                      label: l10n.consoleKpiNewAccounts,
                      icon: SafeIcons.groupAdd,
                      family: IconFamily.info,
                      trend: trend(stats.accounts['period'] ?? 0, 'accounts'),
                      trendLabel: trendText(
                        trend(stats.accounts['period'] ?? 0, 'accounts'),
                      ),
                    ),
                    StatTile(
                      value: '${stats.accounts['active'] ?? 0}',
                      label: l10n.consoleKpiActive,
                      icon: SafeIcons.verifiedUser,
                      family: IconFamily.success,
                    ),
                    WideCell(
                      LumiereTile(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.consoleChartAccounts,
                              style: LumiereType.card(context),
                            ),
                            const SizedBox(height: 10),
                            SeriesBars(
                              values: [
                                for (final d in stats.perDay) d.accounts,
                              ],
                              height: 72,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                TagChip(
                                  l10n.consoleAdminsCount(
                                    '${stats.accounts['admins'] ?? 0}',
                                  ),
                                ),
                                TagChip(
                                  l10n.consoleModeratorsSummary(
                                    '${stats.accounts['moderators'] ?? 0}',
                                  ),
                                ),
                                TagChip(
                                  l10n.consoleGoogleCount(
                                    '${stats.accounts['google'] ?? 0}',
                                  ),
                                ),
                                TagChip(
                                  l10n.consoleBlockedCount(
                                    '${stats.accounts['blocked'] ?? 0}',
                                  ),
                                ),
                                TagChip(
                                  l10n.consoleReportsWithAccount(
                                    '${stats.reports['with_account'] ?? 0}',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: LumiereSpace.section),
              if ((stats.reports['period'] ?? 0) == 0)
                LumiereTile(
                  child: Column(
                    children: [
                      const Illustration(Illustrations.ok, width: 160),
                      const SizedBox(height: 8),
                      Text(
                        l10n.consoleEmptyPeriod,
                        textAlign: TextAlign.center,
                        style: LumiereType.body(context),
                      ),
                    ],
                  ),
                )
              else ...[
                _SectionTitle(SafeIcons.layers, l10n.consoleBreakdown),
                _ChartTile(
                  title: l10n.consoleByKind,
                  child: StackedBar(
                    entries: sorted(stats.byKind, (k) => _kindLabel(k, l10n)),
                  ),
                ),
                const SizedBox(height: LumiereSpace.gap),
                _ChartTile(
                  title: l10n.consoleByLevel,
                  child: Column(
                    children: [
                      for (final e in sorted(stats.byLevel, (k) => k))
                        _LevelLine(
                          level: e.label,
                          value: e.value,
                          total: stats.byLevel.values.fold(0, (a, b) => a + b),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: LumiereSpace.gap),
                _ChartTile(
                  title: l10n.consoleByMotive,
                  child: RankBars(
                    entries: sorted(
                      stats.byMotive,
                      (k) => reportMotiveLabel(ReportMotive.of(k), l10n),
                    ),
                  ),
                ),
                const SizedBox(height: LumiereSpace.gap),
                _ChartTile(
                  title: l10n.consoleByOperator,
                  child: RankBars(
                    entries: [
                      for (final e in operators)
                        (label: operatorLabel(e.key, l10n), value: e.value),
                    ],
                    colors: [for (final e in operators) operatorColor(e.key)],
                  ),
                ),
                const SizedBox(height: LumiereSpace.section),
                _SectionTitle(SafeIcons.event, l10n.consoleWhen),
                _ChartTile(
                  title: l10n.consoleByWeekday,
                  child: SeriesBars(
                    values: [
                      for (var d = 1; d <= 7; d++) stats.byWeekday[d] ?? 0,
                    ],
                    labels: weekdays,
                  ),
                ),
                const SizedBox(height: LumiereSpace.gap),
                _ChartTile(
                  title: l10n.consoleByHour,
                  child: SeriesBars(
                    values: [for (var h = 0; h < 24; h++) stats.byHour[h] ?? 0],
                    labels: [
                      for (var h = 0; h < 24; h++)
                        if (h % 6 == 0) '${h}h' else '',
                    ],
                  ),
                ),
                const SizedBox(height: LumiereSpace.section),
                _SectionTitle(SafeIcons.trophy, l10n.consoleRankings),
                GroupedBlock(
                  label: l10n.consoleTop,
                  children: [
                    for (final top in stats.top)
                      _RankRow(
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
                const SizedBox(height: LumiereSpace.gap + 8),
                GroupedBlock(
                  label: l10n.consoleTopAlerts,
                  children: [
                    for (final (i, alert) in stats.topAlerts.indexed)
                      _RankRow(
                        leading: _RankNumber(i + 1),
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
                const SizedBox(height: LumiereSpace.gap + 8),
                GroupedBlock(
                  label: l10n.consoleByReviewer,
                  children: [
                    for (final r in stats.byReviewer)
                      _RankRow(
                        leading: _ConsoleAvatar(
                          name: r.email,
                          email: r.email,
                          size: 36,
                        ),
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

/// Tuile d'un graphique : titre de carte puis le graphique.
class _ChartTile extends StatelessWidget {
  const new({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => LumiereTile(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: LumiereType.card(context)),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

/// Ligne « Danger 47 · 37 % » de la répartition par avis.
class _LevelLine extends StatelessWidget {
  const new({required this.level, required this.value, required this.total});

  final String level;
  final int value;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final severity = switch (level) {
      'danger' => Severity.danger,
      'attention' => Severity.attention,
      _ => Severity.uncertain,
    };
    final label = _levelLabel(level, l10n);
    final percent = total == 0 ? 0 : (value * 100 / total).round();
    return Semantics(
      label: '$label : $value',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SeverityBadge(severity, label, filled: true),
            const Spacer(),
            Text('$value', style: LumiereType.card(context)),
            const SizedBox(width: 10),
            SizedBox(
              width: 44,
              child: Text(
                l10n.consolePercent('$percent'),
                textAlign: TextAlign.end,
                style: LumiereType.meta(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rang d'un classement.
class _RankNumber extends StatelessWidget {
  const new(this.rank);

  final int rank;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: rank == 1 ? t.ink : t.neutralSoft,
        borderRadius: BorderRadius.circular(LumiereSpace.radiusIcon),
      ),
      child: Text(
        '$rank',
        style: LumiereType.card(context)
            .copyWith(color: rank == 1 ? t.tile : t.ink),
      ),
    );
  }
}

/// Ligne d'un classement dans un bloc groupé.
class _RankRow extends StatelessWidget {
  const new({required this.leading, required this.title, this.subtitle});

  final Widget leading;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: LumiereType.card(context)),
                  if (subtitle != null)
                    Text(subtitle, style: LumiereType.small(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// « À examiner » : nombre en attente, le plus ancien, « Examiner ».
class _Hero extends StatelessWidget {
  const new({
    required this.session,
    required this.pending,
    required this.onReview,
    this.oldest,
  });

  final AccountSession session;
  final int pending;
  final DateTime? oldest;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final oldest = this.oldest;
    return Semantics(
      container: true,
      child: LumiereTile(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.consoleHello(session.displayName),
              style: LumiereType.body(context, color: t.muted),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBadge(
                  pending == 0 ? SafeIcons.checkCircle : SafeIcons.inbox,
                  family: pending == 0 ? IconFamily.success : IconFamily.amber,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pending == 0
                            ? l10n.consoleHeroNothing
                            : l10n.consoleHeroPending(pending),
                        style: LumiereType.card(context),
                      ),
                      if (pending > 0 && oldest != null)
                        Text(
                          l10n.consoleOldestPending(_day(oldest)),
                          style: LumiereType.small(context, color: t.amber),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (pending > 0) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(SafeIcons.inbox),
                  label: Text(l10n.consoleHeroReview),
                  onPressed: onReview,
                ),
              ),
            ],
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

/// Série d'un graphique par jour : nom, couleur, valeur d'une journée.
typedef _Series = (String, Color, int Function(DayCount));

/// Deux séries dans le temps (reçus, examinés), en barres.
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
class _ReportsTab extends ConsumerStatefulWidget {
  const new({required this.backStep});

  /// Retour de la console : quitte le mode « Sélectionner » d'abord.
  final ValueNotifier<VoidCallback?> backStep;

  @override
  ConsumerState<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends ConsumerState<_ReportsTab> {
  final _search = TextEditingController();
  final _selected = <String>{};

  /// Mode « Sélectionner » : cases à cocher pour refuser en lot.
  bool _selecting = false;

  /// Entre dans le mode « Sélectionner » ou en sort ; en mode sélection,
  /// Retour en sort sans quitter l'onglet.
  void _setSelecting(bool on) {
    setState(() {
      _selecting = on;
      if (!on) _selected.clear();
    });
    widget.backStep.value = on ? () => _setSelecting(false) : null;
  }

  @override
  void dispose() {
    // L'onglet quitté perd sa sélection : plus d'étape à défaire.
    widget.backStep.value = null;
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
    await runAdminAction(
      context,
      ref,
      {'action': 'refuser', 'ids': _selected.toList(), 'note': note},
      message: (r) =>
          l10n.consoleRejectedCount((r['count'] as num?)?.toInt() ?? 0),
    );
    if (mounted) _setSelecting(false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final filter = ref.watch(adminReportFilterProvider);
    final pending = ref.watch(adminStatsProvider).value?.reports['pending'];
    final oldest = ref.watch(adminStatsProvider).value?.oldestPending;
    final now = DateTime.now();
    // Signalements affichés qui peuvent être refusés en lot.
    final pendingIds = <String>{
      for (final report
          in ref.watch(adminReportsProvider).value ?? const <PendingReport>[])
        if (report.status == 'pending') report.id,
    };
    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminReportsProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          LumiereSpace.screen,
          8,
          LumiereSpace.screen,
          32,
        ),
        children: [
          if ((pending ?? 0) > 0) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.amberSoft,
                borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
              ),
              child: Row(
                children: [
                  Icon(SafeIcons.hourglass, color: t.amber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.consoleHeroPending(pending ?? 0),
                          style: LumiereType.body(
                            context,
                            color: t.ink,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (oldest != null)
                          Text(
                            l10n.consoleOldestPending(_day(oldest)),
                            style: LumiereType.small(context, color: t.ink2),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          ChipFilters<String?>(
            choices: [
              (value: 'pending', label: l10n.consoleFilterPending, count: null),
              (
                value: 'validated',
                label: l10n.consoleFilterValidated,
                count: null,
              ),
              (
                value: 'rejected',
                label: l10n.consoleFilterRejected,
                count: null,
              ),
              (value: null, label: l10n.consoleFilterAll, count: null),
            ],
            selected: filter.status,
            onChanged: (value) =>
                _setFilter((f) => f.copyWith(status: () => value)),
          ),
          const SizedBox(height: 8),
          ChipFilters<String?>(
            choices: [
              (value: null, label: l10n.consoleFilterAllKinds, count: null),
              for (final kind in ReportKind.values)
                (
                  value: kind.code,
                  label: _kindLabel(kind.code, l10n),
                  count: null,
                ),
            ],
            selected: filter.kind,
            onChanged: (value) =>
                _setFilter((f) => f.copyWith(kind: () => value)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(SafeIcons.search),
              labelText: l10n.consoleSearch,
            ),
            onSubmitted: (text) => _setFilter((f) => f.copyWith(search: text)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _selecting
                    ? Text(
                        _selected.isEmpty
                            ? l10n.consoleSelectHint
                            : l10n.consoleSelected(_selected.length),
                        style: LumiereType.body(context),
                      )
                    : const SizedBox.shrink(),
              ),
              if (_selecting && _selected.isNotEmpty)
                FilledButton.tonal(
                  style: LumiereButtons.danger(context),
                  onPressed: _rejectSelected,
                  child: Text(
                    l10n.consoleRejectSelection('${_selected.length}'),
                  ),
                ),
              // Seuls les signalements à examiner se refusent en lot : pas
              // de « Sélectionner » sans eux.
              if (_selecting || pendingIds.isNotEmpty)
                TextButton(
                  onPressed: () => _setSelecting(!_selecting),
                  child: Text(
                    _selecting ? l10n.adminCancel : l10n.consoleSelect,
                  ),
                ),
            ],
          ),
          if (_selecting &&
              pendingIds.isNotEmpty &&
              !_selected.containsAll(pendingIds))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _selected.addAll(pendingIds)),
                child: Text(l10n.consoleSelectAll),
              ),
            ),
          const SizedBox(height: 8),
          _async(
            context,
            ref.watch(adminReportsProvider),
            () => ref.invalidate(adminReportsProvider),
            (reports) {
              if (reports.isEmpty) {
                return _Centered(
                  icon: SafeIcons.inbox,
                  text: l10n.consoleReportsEmpty,
                );
              }
              final groups = <String, List<PendingReport>>{};
              for (final report in reports) {
                (groups[_dayLabel(report.createdAt, now, l10n)] ??= []).add(
                  report,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final MapEntry(:key, :value) in groups.entries) ...[
                    GroupedBlock(
                      label: key,
                      children: [
                        for (final report in value)
                          _ReportRow(
                            report: report,
                            selecting: _selecting && report.status == 'pending',
                            selected: _selected.contains(report.id),
                            onSelect: (v) => setState(
                              () => v
                                  ? _selected.add(report.id)
                                  : _selected.remove(report.id),
                            ),
                            // Appui long : passe en mode « Sélectionner »
                            // avec ce signalement choisi.
                            onLongPress: report.status == 'pending'
                                ? () {
                                    if (!_selecting) _setSelecting(true);
                                    setState(() => _selected.add(report.id));
                                  }
                                : null,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// « Aujourd'hui », « Hier » ou la date.
String _dayLabel(DateTime at, DateTime now, AppLocalizations l10n) {
  final local = at.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = today.difference(day).inDays;
  if (diff <= 0) return l10n.alertsGroupToday;
  if (diff == 1) return l10n.alertsGroupYesterday;
  return _day(at);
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

/// Ligne d'un signalement (DA « Lumière ») : vignette, avis, élément,
/// étiquettes ; toucher ouvre l'écran d'examen.
class _ReportRow extends ConsumerWidget {
  const new({
    required this.report,
    required this.selecting,
    required this.selected,
    required this.onSelect,
    this.onLongPress,
  });

  final PendingReport report;
  final bool selecting;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final path = report.imagePath;
    final bytes = path == null
        ? null
        : ref.watch(adminReportImageProvider(path)).value;
    final severity = _severityOf(report.level);
    final row = AlertRow(
      thumb: AlertThumb(
        severity: severity,
        typeIcon: _kindIcon(report.kind.code),
        image: bytes == null ? null : MemoryImage(bytes),
        bubble: switch (report.kind) {
          ReportKind.message || ReportKind.photo => report.excerpt,
          _ => null,
        },
        size: 72,
      ),
      severity: severity,
      severityWord: _levelLabel(report.level, l10n),
      title: consoleElement(report.kind.code, report.element),
      tags: [
        reportMotiveLabel(report.motive, l10n),
        if (report.duplicates > 1)
          l10n.consoleDuplicates('${report.duplicates}'),
        if (report.withAccount) l10n.consoleWithAccount,
        if (report.status != 'pending') _statusLabel(report.status, l10n),
      ],
      meta: [_time(report.createdAt), ?report.appVersion].join(' · '),
      onLongPress: selecting ? null : onLongPress,
      longPressHint: l10n.consoleSelectLongPress,
      onTap: selecting
          ? () => onSelect(!selected)
          : () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(
                builder: (_) => ReportReviewScreen(report: report),
              ),
            ),
    );
    if (!selecting) return row;
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Checkbox(
            value: selected,
            onChanged: (v) => onSelect(v ?? false),
          ),
        ),
        Expanded(child: row),
      ],
    );
  }
}

/// Délai moyen d'examen lisible : « 18 min », ou « 2 h 05 » au-delà
/// d'une heure (les heures décimales n'étaient pas comprises).
String reviewDelayText(double hours, AppLocalizations l10n) {
  final minutes = (hours * 60).round();
  if (minutes < 60) return l10n.consoleMinutes(minutes < 1 ? 1 : minutes);
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return l10n.consoleHoursMinutes(h, m.toString().padLeft(2, '0'));
}

Severity _severityOf(String level) => switch (level) {
  'danger' => Severity.danger,
  'attention' => Severity.attention,
  _ => Severity.uncertain,
};

String _statusLabel(String status, AppLocalizations l10n) => switch (status) {
  'validated' => l10n.consoleStatusValidated,
  'rejected' => l10n.consoleStatusRejected,
  _ => l10n.consoleStatusPending,
};

String _time(DateTime at) {
  final d = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)}';
}

/// Examen d'un signalement en plein écran (remplace la carte et la boîte
/// de dialogue) : capture en grand, avis, élément, indices ; formulaire
/// « Publier l'alerte » ; Refuser ; Note dans l'en-tête.
class ReportReviewScreen extends ConsumerStatefulWidget {
  const new({required this.report, super.key});

  final PendingReport report;

  @override
  ConsumerState<ReportReviewScreen> createState() => _ReportReviewState();
}

class _ReportReviewState extends ConsumerState<ReportReviewScreen> {
  late final AppLocalizations _l10n = AppLocalizations.of(context);
  late final _title = TextEditingController(
    text: defaultAlertTitle(widget.report.motive, _l10n),
  );
  late final _body = TextEditingController(
    text: defaultAlertBody(widget.report, _l10n),
  );
  late final _initialLevel = widget.report.level == 'danger'
      ? 'danger'
      : 'attention';
  late String _level = _initialLevel;
  late bool _notify = !_recent;
  bool _withImage = true;

  /// Alerte en cours de rédaction : Retour demande avant de la perdre.
  bool get _dirty =>
      widget.report.status == 'pending' &&
      (_title.text != defaultAlertTitle(widget.report.motive, _l10n) ||
          _body.text != defaultAlertBody(widget.report, _l10n) ||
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
    super.dispose();
  }

  bool get _valid =>
      _title.text.trim().length >= 3 && _body.text.trim().length >= 10;

  Future<void> _publish() async {
    final l10n = _l10n;
    final report = widget.report;
    final notify = _notify;
    final reply = await runAdminAction(
      context,
      ref,
      {
        'action': 'valider',
        'id': report.id,
        'title': _title.text.trim(),
        'body': _body.text.trim(),
        'level': _level,
        'notifier': notify,
        if (report.imagePath != null && !_withImage) 'sans_image': true,
      },
      message: (reply) => switch (reply['notified']) {
        true => l10n.consolePublishedNotified,
        _ when notify => l10n.adminValidatedNotSent,
        _ => l10n.adminValidated,
      },
    );
    if (reply != null && mounted) Navigator.of(context).pop();
  }

  Future<void> _reject() async {
    final note = await _askNote(context, _l10n.consoleRejectTitle);
    if (note == null || !mounted) return;
    final reply = await runAdminAction(context, ref, {
      'action': 'refuser',
      'id': widget.report.id,
      'note': note,
    }, message: (_) => _l10n.adminRejected);
    if (reply != null && mounted) Navigator.of(context).pop();
  }

  Future<void> _note() async {
    final note = await _askNote(
      context,
      _l10n.consoleAddNote,
      initial: widget.report.adminNote ?? '',
      confirm: _l10n.consoleSave,
    );
    if (note == null || !mounted) return;
    await runAdminAction(context, ref, {
      'action': 'note',
      'id': widget.report.id,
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
    final report = widget.report;
    final pending = report.status == 'pending';
    final severity = _severityOf(report.level);
    return Scaffold(
      backgroundColor: t.background,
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
                RoundIconButton(
                  icon: SafeIcons.arrowBack,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const Spacer(),
                TextButton.icon(
                  icon: const Icon(SafeIcons.notePencil),
                  label: Text(l10n.consoleAddNote),
                  onPressed: _note,
                ),
              ],
            ),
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
                  _levelLabel(report.level, l10n),
                  filled: true,
                ),
                TagChip(
                  _kindLabel(report.kind.code, l10n),
                  icon: _kindIcon(report.kind.code),
                ),
                TagChip(_statusLabel(report.status, l10n)),
                TagChip(reportMotiveLabel(report.motive, l10n)),
                if (report.duplicates > 1)
                  TagChip(l10n.consoleDuplicates('${report.duplicates}')),
                if (report.withAccount) TagChip(l10n.consoleWithAccount),
              ],
            ),
            if (report.imagePath case final path?) ...[
              const SizedBox(height: 16),
              ReportPhoto(path: path),
            ],
            const SizedBox(height: 16),
            LumiereTile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (report.excerpt case final excerpt?) ...[
                    Text('« $excerpt »', style: LumiereType.body(context)),
                    const SizedBox(height: 10),
                  ],
                  if (report.comment case final comment?) ...[
                    Text(
                      l10n.adminComment(comment),
                      style: LumiereType.body(context, color: t.ink2),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (report.signals.isNotEmpty) ...[
                    Text(
                      l10n.consoleSignals(report.signals.join(', ')),
                      style: LumiereType.small(context),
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
                      value: _notify,
                      onChanged: withTap((v) => setState(() => _notify = v)),
                    ),
                    if (_recent)
                      Text(
                        l10n.adminNotifiedToday,
                        style: LumiereType.small(context, color: t.attention),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _reject,
                      child: Text(l10n.adminReject),
                    ),
                  ),
                  const SizedBox(width: LumiereSpace.gap),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _valid ? _publish : null,
                      child: Text(l10n.consolePublishAlert),
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 16),
              OutlinedButton(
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
            ],
          ],
        ),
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
    this.image,
  });

  final String title;
  final String body;
  final String level;
  final bool notify;
  final String kind;
  final String element;

  /// Image d'une alerte écrite à la main (lot 5b) ; `null` : pas de champ.
  final ContentImageValue? image;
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
  });

  final String title;
  final String confirm;
  final _AlertDraft initial;
  final bool withElement;
  final bool withNotify;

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
  late ContentImageValue? _image = widget.initial.image;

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
      (!widget.withElement || _element.text.trim().isNotEmpty) &&
      (_image?.valid ?? true);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
          if (widget.withNotify) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.adminNotifyAll),
              value: _notify,
              onChanged: withTap((v) => setState(() => _notify = v)),
            ),
          ],
          if (_image case final image?)
            ContentImageField(
              initial: image,
              bucket: 'alertes',
              onChanged: (v) => setState(() => _image = v),
            ),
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
                    image: _image,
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
          image: ContentImageValue(),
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
        ...?draft.image?.fields,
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
      backgroundColor: LumiereTokens.of(context).background,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              LumiereSpace.screen,
              8,
              LumiereSpace.screen,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedFilter<bool>(
                    choices: [
                      (
                        value: false,
                        label: l10n.consoleAlertsActive,
                        count: null,
                      ),
                      (
                        value: true,
                        label: l10n.consoleAlertsRetracted,
                        count: null,
                      ),
                    ],
                    selected: _retracted,
                    onChanged: (v) => setState(() => _retracted = v),
                  ),
                ),
                const SizedBox(width: LumiereSpace.gap),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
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
                  final pinned = [
                    for (final a in alerts)
                      if (a.pinned) a,
                  ];
                  final others = [
                    for (final a in alerts)
                      if (!a.pinned) a,
                  ];
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      LumiereSpace.screen,
                      12,
                      LumiereSpace.screen,
                      32,
                    ),
                    children: [
                      for (final (label, list) in [
                        (l10n.alertsGroupPinned, pinned),
                        (
                          _retracted
                              ? l10n.consoleAlertsRetracted
                              : l10n.consoleAlertsActive,
                          others,
                        ),
                      ])
                        if (list.isNotEmpty) ...[
                          GroupedBlock(
                            label: label,
                            children: [
                              for (final alert in list)
                                _AdminAlertRow(alert: alert),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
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
          // Seules les alertes écrites à la main ont une image à choisir
          // (celle d'un signalement « photo » est sa capture).
          image: alert.manual
              ? ContentImageValue(
                  path: alert.imagePath,
                  alt: alert.imageAlt ?? '',
                )
              : null,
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
      ...?draft.image?.fields,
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

  Future<void> _expiry(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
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
          : DateTime.now().toUtc().add(Duration(days: days)).toIso8601String(),
    });
  }

  Future<void> _choose(BuildContext context, WidgetRef ref, String c) async {
    final l10n = AppLocalizations.of(context);
    switch (c) {
      case 'edit':
        await _edit(context, ref);
      case 'pin':
        await runAdminAction(context, ref, {
          'action': 'epingler',
          'id': alert.id,
          'pinned': !alert.pinned,
        });
      case 'expiry':
        await _expiry(context, ref);
      case 'notify':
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
      case 'retract':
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
      case 'republish':
        await runAdminAction(context, ref, {
          'action': 'republier',
          'id': alert.id,
        });
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final active = alert.retractedAt == null;
    return PopupMenuButton<String>(
      tooltip: l10n.contentsActions,
      icon: const Icon(SafeIcons.moreHoriz),
      onSelected: (c) => _choose(context, ref, c),
      itemBuilder: (context) => [
        PopupMenuItem(value: 'edit', child: Text(l10n.consoleEdit)),
        if (active) ...[
          PopupMenuItem(
            value: 'pin',
            child: Text(alert.pinned ? l10n.consoleUnpin : l10n.consolePin),
          ),
          PopupMenuItem(value: 'expiry', child: Text(l10n.consoleExpiry)),
          PopupMenuItem(value: 'notify', child: Text(l10n.consoleNotifyAgain)),
          PopupMenuItem(value: 'retract', child: Text(l10n.adminRetract)),
        ] else
          PopupMenuItem(value: 'republish', child: Text(l10n.consoleRepublish)),
      ],
    );
  }
}

/// Ligne d'une alerte publiée, dans la console : vignette, niveau,
/// étiquettes, méta, menu des actions.
class _AdminAlertRow extends ConsumerWidget {
  const new({required this.alert});

  final CommunityAlert alert;

  /// Appui long : les actions du menu, en feuille.
  void _actions(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final menu = _AlertActions(alert: alert);
    final active = alert.retractedAt == null;
    SheetAction item(IconData icon, String label, String code) => SheetAction(
      icon: icon,
      label: label,
      destructive: code == 'retract',
      onSelected: () => unawaited(menu._choose(context, ref, code)),
    );
    unawaited(
      showActionSheet(
        context,
        title: alert.title,
        subtitle: alertPeople(alert, l10n),
        actions: [
          item(SafeIcons.notePencil, l10n.consoleEdit, 'edit'),
          if (active) ...[
            item(
              SafeIcons.pushPin,
              alert.pinned ? l10n.consoleUnpin : l10n.consolePin,
              'pin',
            ),
            item(SafeIcons.timer, l10n.consoleExpiry, 'expiry'),
            item(SafeIcons.notifications, l10n.consoleNotifyAgain, 'notify'),
            item(SafeIcons.visibilityOff, l10n.adminRetract, 'retract'),
          ] else
            item(SafeIcons.refresh, l10n.consoleRepublish, 'republish'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final severity = alert.level == 'danger'
        ? Severity.danger
        : Severity.attention;
    final path = alert.imagePath;
    final bytes = path == null
        ? null
        : ref.watch(alertImageProvider(path)).value;
    return AlertRow(
      thumb: AlertThumb(
        severity: severity,
        typeIcon: _kindIcon(alert.kind.code),
        image: bytes == null ? null : MemoryImage(bytes),
        bubble: switch (alert.kind) {
          ReportKind.message ||
          ReportKind.photo => alert.excerpt ?? alert.element,
          _ => null,
        },
        size: 72,
      ),
      severity: severity,
      severityWord: _levelLabel(alert.level, l10n),
      title: alert.title,
      description:
          alert.kind == ReportKind.link || alert.kind == ReportKind.phone
          ? alertElement(alert)
          : alert.body,
      tags: [
        if (alert.pinned) l10n.alertPinned,
        if (alert.expiresAt case final at?) l10n.alertUntil(_day(at)),
        if (alert.manual) l10n.consoleManual,
      ],
      meta: [
        if (alert.notifiedAt case final at?)
          l10n.consoleNotifiedOn(_day(at))
        else
          l10n.alertsPublished(_day(alert.publishedAt)),
        alertPeople(alert, l10n),
        if (alert.retractedAt != null) l10n.adminRetracted,
      ].join(' · '),
      trailing: _AlertActions(alert: alert),
      onLongPress: () => _actions(context, ref),
      longPressHint: l10n.longPressHint,
      // La fiche de l'alerte, telle que les utilisateurs la voient.
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => AlertDetailScreen(alertId: alert.id, alert: alert),
        ),
      ),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stats = ref.watch(adminStatsProvider).value;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminUsersProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          LumiereSpace.screen,
          8,
          LumiereSpace.screen,
          32,
        ),
        children: [
          if (stats != null) ...[
            Builder(
              builder: (context) {
                final team =
                    (stats.accounts['admins'] ?? 0) +
                    (stats.accounts['moderators'] ?? 0);
                return BentoGrid(
                  children: [
                    StatTile(
                      value: '${stats.accounts['total'] ?? 0}',
                      label: l10n.consoleKpiAccounts,
                      icon: SafeIcons.account,
                      family: IconFamily.info,
                    ),
                    StatTile(
                      value: '$team',
                      label: l10n.consoleTeam,
                      icon: SafeIcons.adminPanel,
                    ),
                    StatTile(
                      value: '${stats.accounts['google'] ?? 0}',
                      label: l10n.consoleUserGoogle,
                      icon: SafeIcons.verifiedUser,
                      family: IconFamily.success,
                    ),
                    StatTile(
                      value: '${stats.accounts['blocked'] ?? 0}',
                      label: l10n.consoleBlockedLabel,
                      icon: SafeIcons.block,
                      family: IconFamily.danger,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
          ],
          TextField(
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
          const SizedBox(height: 16),
          _async(
            context,
            ref.watch(adminUsersProvider),
            () => ref.invalidate(adminUsersProvider),
            (users) {
              if (users.isEmpty) {
                return _Centered(
                  icon: SafeIcons.groups,
                  text: l10n.consoleUsersEmpty,
                );
              }
              final team = [
                for (final u in users)
                  if (u.isAdmin || u.isModerator) u,
              ];
              final community = [
                for (final u in users)
                  if (!u.isAdmin && !u.isModerator) u,
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (label, list) in [
                    (l10n.consoleTeamBlock, team),
                    (l10n.consoleCommunity, community),
                  ])
                    if (list.isNotEmpty) ...[
                      GroupedBlock(
                        label: label,
                        children: [
                          for (final user in list)
                            _UserRow(
                              user: user,
                              self: user.id == widget.selfId,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Ligne d'un compte : avatar et badge de rôle, nom, e-mail, compteurs,
/// étiquettes ; toucher ouvre la fiche.
class _UserRow extends StatelessWidget {
  const new({required this.user, required this.self});

  final AdminUser user;
  final bool self;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final now = DateTime.now();
    final tags = [
      if (user.provider == 'google') l10n.consoleUserGoogle,
      if (!user.confirmed) l10n.consoleUserUnconfirmed,
      if (user.blockedAt(now)) l10n.consoleUserBlocked,
    ];
    return MergeSemantics(
      child: InkWell(
        onTap: () => Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(
            builder: (_) => AccountDetailScreen(user: user, self: self),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ConsoleAvatar(
                name: user.name ?? user.email,
                userId: user.id,
                role: user.isAdmin
                    ? AvatarRole.admin
                    : user.isModerator
                    ? AvatarRole.moderator
                    : null,
                roleLabel: user.isAdmin
                    ? l10n.consoleUserAdmin
                    : user.isModerator
                    ? l10n.consoleModoShort
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        user.name ?? user.email,
                        if (self) '(${l10n.consoleYou})',
                      ].join(' '),
                      style: LumiereType.card(context),
                    ),
                    if (user.name != null)
                      Text(user.email, style: LumiereType.small(context)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        l10n.consoleUserMeta(
                          _day(user.createdAt),
                          '${user.reports}',
                        ),
                        if (user.validated > 0)
                          l10n.consoleUserValidated('${user.validated}'),
                      ].join(' · '),
                      style: LumiereType.meta(context, color: t.ink2),
                    ),
                    Text(switch (user.lastSignInAt) {
                      final at? => l10n.consoleUserLastSeen(_day(at)),
                      null => l10n.consoleUserNeverSeen,
                    }, style: LumiereType.meta(context)),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [for (final tag in tags) TagChip(tag)],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(SafeIcons.chevronRight, color: t.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar d'un compte dans la console : sa photo de profil si elle est
/// connue (lue dans le dossier privé avec la session de l'équipe), sinon
/// ses initiales.
class _ConsoleAvatar extends ConsumerWidget {
  const new({
    required this.name,
    this.userId,
    this.email,
    this.size = 48,
    this.role,
    this.roleLabel,
  });

  final String name;
  final String? userId;
  final String? email;
  final double size;
  final AvatarRole? role;
  final String? roleLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(adminAvatarIndexProvider);
    final avatar = index.byUser[userId] ?? index.byEmail[email?.toLowerCase()];
    final bytes = avatar == null
        ? null
        : ref
              .watch(
                avatarImageProvider(
                  '${avatar.path}?${avatar.updatedAt.toIso8601String()}',
                ),
              )
              .value;
    return AccountAvatar(
      name: name,
      size: size,
      image: bytes == null ? null : MemoryImage(bytes),
      role: role,
      roleLabel: roleLabel,
    );
  }
}

/// Fiche d'un compte : avatar, informations, rôle, bloquer, supprimer.
class AccountDetailScreen extends ConsumerWidget {
  const new({required this.user, required this.self, super.key});

  final AdminUser user;

  /// Le compte de la personne connectée : ni rôle, ni blocage, ni
  /// suppression.
  final bool self;

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?> action,
  ) async {
    final l10n = AppLocalizations.of(context);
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
              style: LumiereButtons.danger(context),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.accountDeleteConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    final reply = await runAdminAction(context, ref, action);
    if (reply != null && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final blocked = user.blockedAt(DateTime.now());
    final name = user.name ?? user.email;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            LumiereSpace.screen,
            8,
            LumiereSpace.screen,
            32,
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: RoundIconButton(
                icon: SafeIcons.arrowBack,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: _ConsoleAvatar(
                name: name,
                userId: user.id,
                size: 96,
                role: user.isAdmin
                    ? AvatarRole.admin
                    : user.isModerator
                    ? AvatarRole.moderator
                    : null,
                roleLabel: user.isAdmin
                    ? l10n.consoleUserAdmin
                    : user.isModerator
                    ? l10n.consoleModoShort
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              name,
              textAlign: TextAlign.center,
              style: LumiereType.section(context).copyWith(fontSize: 22),
            ),
            if (user.name != null)
              Text(
                user.email,
                textAlign: TextAlign.center,
                style: LumiereType.small(context),
              ),
            _PhotoActions(user: user),
            const SizedBox(height: 20),
            _AccountRewards(user: user),
            const SizedBox(height: 20),
            GroupedBlock(
              label: l10n.consoleAccountInfo,
              children: [
                _InfoLine(l10n.consoleAccountCreated, _day(user.createdAt)),
                _InfoLine(
                  l10n.consoleAccountLastSeen,
                  switch (user.lastSignInAt) {
                    final at? => _day(at),
                    null => l10n.consoleUserNeverSeen,
                  },
                ),
                _InfoLine(
                  l10n.consoleAccountProvider,
                  user.provider == 'google' ? l10n.consoleUserGoogle : 'E-mail',
                ),
                if (!user.confirmed)
                  _InfoLine(l10n.consoleUserUnconfirmed, '—'),
                if (blocked) _InfoLine(l10n.consoleUserBlocked, '—'),
              ],
            ),
            if (!self) ...[
              const SizedBox(height: 20),
              GroupedBlock(
                label: l10n.consoleAccountRole,
                children: [
                  for (final (role, label, icon) in [
                    ('admin', l10n.consoleRoleAdmin, SafeIcons.adminPanel),
                    ('moderateur', l10n.consoleRoleModerator, SafeIcons.shield),
                    ('aucun', l10n.consoleRoleNone, SafeIcons.account),
                  ])
                    if ((user.role ?? 'aucun') != role)
                      ListTile(
                        leading: Icon(icon),
                        title: Text(label),
                        onTap: () => _run(context, ref, {
                          'action': 'role',
                          'id': user.id,
                          'role': role,
                        }),
                      ),
                ],
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                icon: const Icon(SafeIcons.block),
                label: Text(blocked ? l10n.consoleUnblock : l10n.consoleBlock),
                onPressed: () => _run(context, ref, {
                  'action': blocked ? 'debloquer' : 'bloquer',
                  'id': user.id,
                }),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: LumiereButtons.danger(context),
                icon: const Icon(SafeIcons.personOff),
                label: Text(l10n.consoleDeleteUser),
                onPressed: () => _run(context, ref, {
                  'action': 'supprimer_compte',
                  'id': user.id,
                }),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.consoleDeleteUserConfirm(user.email),
                style: LumiereType.meta(context),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// « Voir la photo » et « Retirer la photo » (modération, au journal).
class _PhotoActions extends ConsumerWidget {
  const new({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final avatar = ref.watch(adminAvatarIndexProvider).byUser[user.id];
    if (avatar == null) return const SizedBox.shrink();
    final bytes = ref
        .watch(
          avatarImageProvider(
            '${avatar.path}?${avatar.updatedAt.toIso8601String()}',
          ),
        )
        .value;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          if (bytes != null)
            OutlinedButton.icon(
              icon: const Icon(SafeIcons.visibility),
              label: Text(l10n.consoleSeePhoto),
              onPressed: () => showPhoto(context, bytes),
            ),
          FilledButton.icon(
            style: LumiereButtons.danger(context),
            icon: const Icon(SafeIcons.delete),
            label: Text(l10n.moderationPhotoRemove),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(l10n.moderationPhotoRemove),
                  content: Text(
                    l10n.moderationPhotoRemoveConfirm(user.name ?? user.email),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l10n.adminCancel),
                    ),
                    FilledButton(
                      style: LumiereButtons.danger(context),
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(l10n.moderationPhotoRemove),
                    ),
                  ],
                ),
              );
              if (ok != true || !context.mounted) return;
              await runAdminAction(context, ref, {
                'action': 'photo_retirer',
                'id': user.id,
              }, message: (_) => l10n.moderationPhotoRemoved);
            },
          ),
        ],
      ),
    );
  }
}

/// Points, niveau, « reçu aussi » et badges d'un compte.
class _AccountRewards extends ConsumerWidget {
  const new({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final stats = ref.watch(adminRewardsProvider(user.id)).value;
    final next = stats?.nextLevel;
    final bio = stats?.bio ?? '';
    final city = stats?.city ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bio.isNotEmpty || city.isNotEmpty) ...[
          LumiereTile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (bio.isNotEmpty) _InfoLine(l10n.profileBio, bio),
                if (city.isNotEmpty) _InfoLine(l10n.profileCity, city),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        BentoGrid(
          children: [
            StatTile(
              value: '${user.reports}',
              label: l10n.consoleTabReports,
              icon: SafeIcons.inbox,
              family: IconFamily.amber,
            ),
            StatTile(
              value: '${user.validated}',
              label: l10n.consoleFilterValidated,
              icon: SafeIcons.checkCircle,
              family: IconFamily.success,
            ),
            if (stats != null) ...[
              StatTile(
                value: '${stats.confirmations}',
                label: l10n.consoleReceivedToo,
                icon: SafeIcons.groups,
                family: IconFamily.violet,
              ),
              StatTile(
                value: '${stats.points}',
                label: stats.level.label(l10n),
                icon: SafeIcons.trophy,
                footer: next == null
                    ? null
                    : Text(
                        l10n.rewardsToNext(
                          '${next.threshold - stats.points}',
                          next.label(l10n),
                        ),
                        style: LumiereType.meta(context),
                      ),
              ),
            ],
          ],
        ),
        if (stats != null) ...[
          const SizedBox(height: 20),
          Overline(l10n.consoleBadges),
          LumiereTile(child: BadgesGrid(stats: stats)),
        ],
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const new(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: LumiereType.small(context))),
          Text(value, style: LumiereType.body(context)),
        ],
      ),
    ),
  );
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
      'photo_retirer' => l10n.consoleLogPhotoRemoved,
      'retour_traiter' || 'retour_rouvrir' => l10n.consoleLogFeedback,
      'epingler' => l10n.consoleLogPin,
      'expiration' => l10n.consoleLogExpiry,
      'reglage' => l10n.consoleLogSettings,
      'arnaque_enregistrer' ||
      'arnaque_retirer' ||
      'annonce_enregistrer' ||
      'annonce_retirer' ||
      'marque_enregistrer' ||
      'marque_retirer' ||
      'conseil_enregistrer' ||
      'conseil_retirer' ||
      'quiz_enregistrer' ||
      'quiz_retirer' => l10n.consoleLogContent,
      'numero_enregistrer' ||
      'numero_retirer' ||
      'numeros_ordre' => l10n.consoleLogNumbers,
      'courriels_regler' => l10n.consoleLogMail,
      final other => l10n.consoleLogOther(other),
    };

/// Journal : filtres par cible, lignes par jour avec l'auteur.
class _LogTab extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_LogTab> createState() => _LogTabState();
}

class _LogTabState extends ConsumerState<_LogTab> {
  /// Cible affichée ; `null` : tout.
  String? _target;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminLogProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          LumiereSpace.screen,
          8,
          LumiereSpace.screen,
          32,
        ),
        children: [
          ChipFilters<String?>(
            choices: [
              (value: null, label: l10n.consoleLogAll, count: null),
              (value: 'report', label: l10n.consoleTabReports, count: null),
              (value: 'alert', label: l10n.consoleTabAlerts, count: null),
              (value: 'user', label: l10n.consoleTabUsers, count: null),
            ],
            selected: _target,
            onChanged: (v) => setState(() => _target = v),
          ),
          const SizedBox(height: 16),
          _async(
            context,
            ref.watch(adminLogProvider),
            () => ref.invalidate(adminLogProvider),
            (all) {
              final entries = [
                for (final e in all)
                  if (_target == null || e.targetType == _target) e,
              ];
              if (entries.isEmpty) {
                return _Centered(
                  icon: SafeIcons.history,
                  text: l10n.consoleLogEmpty,
                );
              }
              final groups = <String, List<AdminLogEntry>>{};
              for (final e in entries) {
                (groups[_dayLabel(e.at, now, l10n)] ??= []).add(e);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final MapEntry(:key, :value) in groups.entries) ...[
                    GroupedBlock(
                      label: key,
                      children: [
                        for (final entry in value)
                          _RankRow(
                            leading: _ConsoleAvatar(
                              name: entry.adminEmail ?? '?',
                              email: entry.adminEmail,
                              size: 40,
                            ),
                            title:
                                '${entry.adminEmail ?? '?'} '
                                '${_logLabel(entry, l10n)}',
                            subtitle: [
                              _time(entry.at),
                              if (entry.detail['title'] case final String t) t,
                              if (entry.detail['email'] case final String e) e,
                              if (entry.detail['note'] case final String n) n,
                            ].join(' · '),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
