import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Signalements en attente (administrateur connecté).
final FutureProvider<List<PendingReport>> pendingReportsProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) return const [];
      return await ref.watch(communityApiProvider).pendingReports(session);
    }, retry: (_, _) => null);

/// Toutes les alertes, retirées comprises (administrateur connecté).
final FutureProvider<List<CommunityAlert>> adminAlertsProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) return const [];
      return await ref
          .watch(communityApiProvider)
          .alerts(limit: 100, token: session.accessToken);
    }, retry: (_, _) => null);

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
      report.element
          .replaceFirst(RegExp('^https?://'), '')
          .replaceAll('.', '[.]'),
    ),
    ReportKind.phone => l10n.alertWhatPhone(groupDigits(report.element)),
    ReportKind.message => l10n.alertWhatMessage,
    ReportKind.document => l10n.alertWhatDocument,
    ReportKind.app => l10n.alertWhatApp,
  };
  return l10n.alertDefaultBody(what);
}

/// Administration de SafeLink : connexion, puis signalements à examiner et
/// alertes publiées. Réservée aux comptes administrateurs (rôle posé sur
/// le serveur, vérifié par la base et par la fonction `publier`).
class AdminScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final account = ref.watch(accountProvider);
    return switch (account) {
      AsyncData(value: final session?) when session.isAdmin => _AdminTabs(
        session: session,
      ),
      AsyncData(value: final session?) => Scaffold(
        appBar: AppBar(title: Text(l10n.adminTitle)),
        body: _Centered(
          icon: SafeIcons.block,
          text: l10n.adminNotAllowed(session.email),
          action: OutlinedButton(
            onPressed: () => ref.read(accountProvider.notifier).signOut(),
            child: Text(l10n.adminSignOut),
          ),
        ),
      ),
      AsyncData() || AsyncError() => const _SignInScreen(),
      _ => Scaffold(
        appBar: AppBar(title: Text(l10n.adminTitle)),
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

class _SignInScreen extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<_SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(accountProvider.notifier)
          .signIn(_email.text, _password.text);
    } on CommunityException catch (e) {
      _error = e.status == 0 ? l10n.adminOffline : l10n.adminWrongPassword;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminTitle)),
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(l10n.adminSignInIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 20),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.adminEmail),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(labelText: l10n.adminPassword),
                onSubmitted: (_) => _signIn(),
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Text(
                  error,
                  style: TextStyle(color: SafeLinkColors.of(context).danger),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _busy ? null : _signIn,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.adminSignIn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminTabs extends ConsumerWidget {
  const new({required this.session});

  final AccountSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final pending = ref.watch(pendingReportsProvider);
    final count = pending.value?.length;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.adminTitle),
          actions: [
            TextButton(
              onPressed: () => ref.read(accountProvider.notifier).signOut(),
              child: Text(l10n.adminSignOut),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                text: count == null || count == 0
                    ? l10n.adminPendingTab
                    : '${l10n.adminPendingTab} ($count)',
              ),
              Tab(text: l10n.adminPublishedTab),
            ],
          ),
        ),
        body: const TabBarView(children: [_PendingList(), _PublishedList()]),
      ),
    );
  }
}

class _PendingList extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final pending = ref.watch(pendingReportsProvider);
    Future<void> refresh() => ref.refresh(pendingReportsProvider.future);
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: switch (pending) {
          AsyncData(:final value) when value.isEmpty => [
            _Centered(icon: SafeIcons.checkCircle, text: l10n.adminNoPending),
          ],
          AsyncData(:final value) => [
            for (final report in value)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ReportCard(report: report),
              ),
          ],
          AsyncError() => [
            _Centered(
              icon: SafeIcons.error,
              text: l10n.alertsError,
              action: OutlinedButton(
                onPressed: refresh,
                child: Text(l10n.analysisRetry),
              ),
            ),
          ],
          _ => [const Center(child: CircularProgressIndicator())],
        },
      ),
    );
  }
}

class _ReportCard extends ConsumerWidget {
  const new({required this.report});

  final PendingReport report;

  Future<void> _validate(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final alerts = ref.read(adminAlertsProvider).value ?? const [];
    final notifiedToday = alerts.any(
      (a) =>
          a.notifiedAt != null &&
          DateTime.now().difference(a.notifiedAt!) < const Duration(hours: 24),
    );
    final choice = await showDialog<(String, String, bool)>(
      context: context,
      builder: (context) => _ValidateDialog(
        title: defaultAlertTitle(report.motive, l10n),
        body: defaultAlertBody(report, l10n),
        notify: !notifiedToday,
        notifiedToday: notifiedToday,
      ),
    );
    if (choice == null || !context.mounted) return;
    final (title, body, notify) = choice;
    await _run(context, ref, (api, session) async {
      final sent = await api.validate(
        session,
        report.id,
        title: title,
        body: body,
        notify: notify,
      );
      return notify && !sent ? l10n.adminValidatedNotSent : l10n.adminValidated;
    });
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    await _run(context, ref, (api, session) async {
      await api.reject(session, report.id);
      return l10n.adminRejected;
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final element = switch (report.kind) {
      ReportKind.link => report.element.replaceFirst(RegExp('^https?://'), ''),
      ReportKind.phone => groupDigits(report.element),
      _ => report.element,
    };
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            reportMotiveLabel(report.motive, l10n),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(element, style: theme.textTheme.bodyLarge),
          if (report.excerpt case final excerpt?) ...[
            const SizedBox(height: 6),
            Text(
              '« $excerpt »',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (report.comment case final comment?) ...[
            const SizedBox(height: 6),
            Text(l10n.adminComment(comment)),
          ],
          const SizedBox(height: 6),
          Text(
            [
              l10n.adminLevel(report.level),
              alertDate(report.createdAt),
              if (report.signals.isNotEmpty) report.signals.join(', '),
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _reject(context, ref),
                  child: Text(l10n.adminReject),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => _validate(context, ref),
                  child: Text(l10n.adminValidate),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ValidateDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.body,
    required this.notify,
    required this.notifiedToday,
  });

  final String title;
  final String body;
  final bool notify;
  final bool notifiedToday;

  @override
  State<_ValidateDialog> createState() => _ValidateDialogState();
}

class _ValidateDialogState extends State<_ValidateDialog> {
  late final _title = TextEditingController(text: widget.title);
  late final _body = TextEditingController(text: widget.body);
  late bool _notify = widget.notify;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminValidateTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              maxLength: 80,
              decoration: InputDecoration(labelText: l10n.adminAlertTitle),
            ),
            TextField(
              controller: _body,
              maxLength: 400,
              maxLines: 5,
              minLines: 3,
              decoration: InputDecoration(labelText: l10n.adminAlertBody),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _notify,
              onChanged: (value) => setState(() => _notify = value),
              title: Text(l10n.adminNotifyAll),
              subtitle: widget.notifiedToday
                  ? Text(l10n.adminNotifiedToday)
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context)
                  .pop((_title.text.trim(), _body.text.trim(), _notify)),
          child: Text(l10n.adminPublish),
        ),
      ],
    );
  }
}

class _PublishedList extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final alerts = ref.watch(adminAlertsProvider);
    Future<void> refresh() => ref.refresh(adminAlertsProvider.future);
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: switch (alerts) {
          AsyncData(:final value) when value.isEmpty => [
            _Centered(icon: SafeIcons.campaign, text: l10n.alertsEmpty),
          ],
          AsyncData(:final value) => [
            for (final alert in value)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CommunityAlertCard(
                  alert: alert,
                  trailing: alert.retractedAt != null
                      ? null
                      : Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => _retract(context, ref, alert),
                            child: Text(l10n.adminRetract),
                          ),
                        ),
                ),
              ),
          ],
          AsyncError() => [
            _Centered(
              icon: SafeIcons.error,
              text: l10n.alertsError,
              action: OutlinedButton(
                onPressed: refresh,
                child: Text(l10n.analysisRetry),
              ),
            ),
          ],
          _ => [const Center(child: CircularProgressIndicator())],
        },
      ),
    );
  }

  Future<void> _retract(
    BuildContext context,
    WidgetRef ref,
    CommunityAlert alert,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.adminRetractTitle),
        content: Text(l10n.adminRetractBody(alert.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.adminCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.adminRetract),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, ref, (api, session) async {
      await api.retract(session, alert.id);
      return l10n.adminRetractedDone;
    });
  }
}

/// Lance une action d'administration, puis recharge les listes et dit le
/// résultat.
Future<void> _run(
  BuildContext context,
  WidgetRef ref,
  Future<String> Function(CommunityApi api, AccountSession session) action,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  String text;
  try {
    final session = await ref.read(accountProvider.notifier).fresh();
    if (session == null) {
      text = l10n.adminSessionEnded;
    } else {
      text = await action(ref.read(communityApiProvider), session);
    }
  } on CommunityException {
    text = l10n.adminActionFailed;
  }
  ref
    ..invalidate(pendingReportsProvider)
    ..invalidate(adminAlertsProvider);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
