import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/google_auth.dart';
import 'package:safelink/features/account/rewards_views.dart';
import 'package:safelink/features/admin/admin_console.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Comptes SafeLink (ADR 0032, choix du porteur du 08/12/2026) : facultatifs,
// par e-mail et mot de passe ou avec Google. Le compte sert à suivre ses
// signalements ; un compte administrateur ouvre la console.

/// Signalements envoyés avec le compte connecté.
final FutureProvider<List<MyReport>> myReportsProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) return const [];
      return await ref.watch(communityApiProvider).myReports(session);
    }, retry: (_, _) => null);

/// Message d'erreur d'un appel au serveur des comptes.
String accountErrorText(Object error, AppLocalizations l10n) => switch (error) {
  CommunityException(status: 0) => l10n.accountErrorOffline,
  CommunityException(code: 'invalid_credentials' || 'invalid_grant') =>
    l10n.accountErrorWrongPassword,
  CommunityException(code: 'email_not_confirmed') =>
    l10n.accountErrorNotConfirmed,
  CommunityException(code: 'user_already_exists' || 'email_exists') =>
    l10n.accountErrorExists,
  CommunityException(code: 'weak_password') => l10n.accountErrorWeakPassword,
  CommunityException(code: 'email_address_invalid' || 'validation_failed') =>
    l10n.accountErrorEmail,
  CommunityException(code: 'otp_expired' || 'otp_disabled') =>
    l10n.accountErrorCode,
  CommunityException(status: 429) ||
  CommunityException(code: 'over_email_send_rate_limit') ||
  CommunityException(
    code: 'over_request_rate_limit',
  ) => l10n.accountErrorTooMany,
  CommunityException(status: 400 || 401 || 403) =>
    l10n.accountErrorWrongPassword,
  _ => l10n.accountErrorOther,
};

/// « Mon compte » : connexion ou création, puis profil, signalements,
/// console d'administration, déconnexion et suppression.
class AccountScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  @override
  void initState() {
    super.initState();
    // Le rôle ou le nom ont pu changer sur le serveur.
    unawaited(
      Future.microtask(() => ref.read(accountProvider.notifier).reload()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (ref.watch(accountProvider)) {
      AsyncData(value: final session?) => _ProfileView(session: session),
      AsyncData() || AsyncError() => const _SignInView(),
      _ => Scaffold(
        appBar: AppBar(title: Text(l10n.accountTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

enum _Step { signIn, signUp, confirm, forgot, reset }

class _SignInView extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_SignInView> createState() => _SignInViewState();
}

class _SignInViewState extends ConsumerState<_SignInView> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  final _code = TextEditingController();
  _Step _step = _Step.signIn;
  bool _busy = false;
  bool _showPassword = false;
  bool _showRepeat = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _password2.dispose();
    _code.dispose();
    super.dispose();
  }

  AccountController get _account => ref.read(accountProvider.notifier);

  void _go(_Step step) => setState(() {
    _step = step;
    _error = null;
    _code.clear();
    if (step == _Step.reset) _password.clear();
    _password2.clear();
  });

  /// Création ou nouveau mot de passe : il est saisi deux fois.
  bool get _repeats => _step == _Step.signUp || _step == _Step.reset;

  bool get _mismatch =>
      _repeats &&
      _password2.text.isNotEmpty &&
      _password2.text != _password.text;

  bool get _canSubmit =>
      !_busy &&
      (!_repeats ||
          (_password.text.isNotEmpty && _password2.text == _password.text));

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on CommunityException catch (e) {
      _error = accountErrorText(e, l10n);
      if (e.code == 'email_not_confirmed') {
        _step = _Step.confirm;
        _code.clear();
      }
    } on Object {
      _error = _step == _Step.signIn || _step == _Step.signUp
          ? l10n.accountErrorGoogle
          : l10n.accountErrorOther;
    }
    if (mounted) setState(() => _busy = false);
  }

  void _welcome() {
    final session = ref.read(accountProvider).value;
    if (session == null || !mounted) return;
    Toaster.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).accountWelcome(session.displayName),
          ),
        ),
      );
  }

  Future<void> _submit() => switch (_step) {
    _Step.signIn => _run(() async {
      await _account.signIn(_email.text, _password.text);
      _welcome();
    }),
    _Step.signUp => _run(() async {
      final open = await _account.signUp(
        _email.text,
        _password.text,
        name: _name.text,
      );
      if (open) {
        _welcome();
      } else {
        _step = _Step.confirm;
      }
    }),
    _Step.confirm => _run(() async {
      await _account.confirm(_email.text, _code.text);
      _welcome();
    }),
    _Step.forgot => _run(() async {
      await _account.recover(_email.text);
      _step = _Step.reset;
    }),
    _Step.reset => _run(() async {
      await _account.resetPassword(_email.text, _code.text, _password.text);
      if (!mounted) return;
      Toaster.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).accountPasswordChanged),
          ),
        );
    }),
  };

  Future<void> _google() => _run(() async {
    if (await _account.signInWithGoogle()) _welcome();
  });

  Future<void> _resend() => _run(() async {
    await _account.resendCode(_email.text);
    if (!mounted) return;
    Toaster.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).accountResent)),
      );
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final google = ref.watch(googleAuthProvider).available;
    final entry = _step == _Step.signIn || _step == _Step.signUp;
    final title = switch (_step) {
      _Step.confirm => l10n.accountCodeTitle,
      _Step.forgot || _Step.reset => l10n.accountForgotTitle,
      _ => l10n.accountTitle,
    };
    final submit = switch (_step) {
      _Step.signIn => l10n.accountSignIn,
      _Step.signUp => l10n.accountSignUp,
      _Step.confirm => l10n.accountConfirm,
      _Step.forgot => l10n.accountSendCode,
      _Step.reset => l10n.accountSavePassword,
    };
    final passwordField = TextField(
      controller: _password,
      obscureText: !_showPassword,
      autofillHints: [
        if (_step == _Step.signIn)
          AutofillHints.password
        else
          AutofillHints.newPassword,
      ],
      decoration: InputDecoration(
        labelText: _step == _Step.reset
            ? l10n.accountNewPassword
            : l10n.accountPassword,
        helperText: _step == _Step.signIn ? null : l10n.accountPasswordHelp,
        suffixIcon: IconButton(
          tooltip: _showPassword
              ? l10n.accountHidePassword
              : l10n.accountShowPassword,
          icon: Icon(
            _showPassword ? SafeIcons.visibilityOff : SafeIcons.visibility,
          ),
          onPressed: () => setState(() => _showPassword = !_showPassword),
        ),
      ),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _submit(),
    );
    final repeatField = TextField(
      controller: _password2,
      obscureText: !_showRepeat,
      autofillHints: const [AutofillHints.newPassword],
      decoration: InputDecoration(
        labelText: l10n.accountPasswordRepeat,
        suffixIcon: IconButton(
          tooltip: _showRepeat
              ? l10n.accountHidePassword
              : l10n.accountShowPassword,
          icon: Icon(
            _showRepeat ? SafeIcons.visibilityOff : SafeIcons.visibility,
          ),
          onPressed: () => setState(() => _showRepeat = !_showRepeat),
        ),
        errorText: _mismatch ? l10n.accountPasswordMismatch : null,
        helperText: _password2.text.isNotEmpty && !_mismatch
            ? l10n.accountPasswordMatch
            : null,
      ),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) {
        if (_canSubmit) unawaited(_submit());
      },
    );
    final codeField = TextField(
      controller: _code,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      maxLength: 8,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: l10n.accountCode),
    );
    return PopScope<Object?>(
      // Retour remonte d'une étape avant de quitter l'écran.
      canPop: entry,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_Step.signIn);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: AutofillGroup(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (entry) ...[
                  Text(l10n.accountIntro, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 16),
                  SegmentedButton<_Step>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: _Step.signIn,
                        label: Text(l10n.accountModeSignIn),
                      ),
                      ButtonSegment(
                        value: _Step.signUp,
                        label: Text(l10n.accountModeSignUp),
                      ),
                    ],
                    selected: {_step},
                    onSelectionChanged: (s) => _go(s.single),
                  ),
                  const SizedBox(height: 20),
                ],
                if (_step == _Step.confirm || _step == _Step.reset) ...[
                  Text(
                    l10n.accountCodeBody(_email.text.trim()),
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                ],
                if (_step == _Step.forgot) ...[
                  Text(
                    l10n.accountForgotBody,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                ],
                if (_step == _Step.signUp) ...[
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    decoration: InputDecoration(labelText: l10n.accountName),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_step != _Step.confirm && _step != _Step.reset) ...[
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    decoration: InputDecoration(labelText: l10n.accountEmail),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_step == _Step.confirm || _step == _Step.reset) ...[
                  codeField,
                  const SizedBox(height: 4),
                ],
                if (entry || _step == _Step.reset) passwordField,
                if (_repeats) ...[const SizedBox(height: 12), repeatField],
                if (_error case final error?) ...[
                  const SizedBox(height: 12),
                  Text(error, style: TextStyle(color: colors.danger)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _canSubmit ? _submit : null,
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(submit),
                ),
                if (_step == _Step.signIn)
                  TextButton(
                    onPressed: _busy ? null : () => _go(_Step.forgot),
                    child: Text(l10n.accountForgot),
                  ),
                if (_step == _Step.confirm)
                  TextButton(
                    onPressed: _busy ? null : _resend,
                    child: Text(l10n.accountResend),
                  ),
                if (!entry)
                  TextButton(
                    onPressed: _busy ? null : () => _go(_Step.signIn),
                    child: Text(l10n.accountBack),
                  ),
                if (entry && google) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(l10n.accountOr),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(SafeIcons.account),
                    label: Text(l10n.accountGoogle),
                    onPressed: _busy ? null : _google,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileView extends ConsumerWidget {
  const new({required this.session});

  final AccountSession session;

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => TextPromptDialog(
        title: l10n.accountRename,
        label: l10n.accountName,
        confirm: l10n.accountRenameSave,
        initial: session.name ?? '',
        maxLength: 40,
        capitalization: TextCapitalization.words,
      ),
    );
    if (name == null || !context.mounted) return;
    try {
      await ref.read(accountProvider.notifier).rename(name);
    } on Object catch (e) {
      if (!context.mounted) return;
      Toaster.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(accountErrorText(e, l10n))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final rewards = ref.watch(rewardsProvider);
    final stats = rewards.value;
    // Nouveaux points depuis la dernière visite : « Bravo ».
    ref.listen(rewardsProvider, (_, next) {
      if (next case AsyncData(value: final value?)) {
        final news = takeRewardNews(ref, session.userId, value);
        if (news != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) unawaited(showBravo(context, news));
          });
        }
      }
    });
    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountTitle)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(accountProvider.notifier).reload();
            ref
              ..invalidate(myReportsProvider)
              ..invalidate(rewardsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              SoftCard(
                child: Row(
                  children: [
                    ProfileAvatar(
                      name: session.displayName,
                      stats: stats,
                      onEdit: profilePhotoAvailable() && stats != null
                          ? () => editProfilePhoto(context, ref, stats)
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.displayName,
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            session.email,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _Chip(
                                session.provider == 'google'
                                    ? l10n.accountGoogleAccount
                                    : l10n.accountEmailAccount,
                                color: colors.textSecondary,
                              ),
                              if (session.isAdmin)
                                _Chip(
                                  l10n.accountAdminBadge,
                                  color: theme.colorScheme.primary,
                                ),
                              if (session.isModerator)
                                _Chip(
                                  l10n.accountModeratorBadge,
                                  color: theme.colorScheme.primary,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.accountRename,
                      icon: const Icon(SafeIcons.textFields),
                      onPressed: () => _rename(context, ref),
                    ),
                  ],
                ),
              ),
              if (stats != null) ...[
                const SizedBox(height: 16),
                RewardsCard(stats: stats),
                const SizedBox(height: 20),
                GroupLabel(l10n.badgesTitle),
                BadgesGrid(stats: stats),
              ] else if (rewards is AsyncLoading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              const SizedBox(height: 20),
              GroupLabel(l10n.accountMyReports),
              const _MyReports(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const new(this.label, {required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
      ),
    ),
  );
}

class _MyReports extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final theme = Theme.of(context);
    return switch (ref.watch(myReportsProvider)) {
      AsyncData(:final value) when value.isEmpty => SoftCard(
        child: Text(l10n.accountMyReportsEmpty),
      ),
      AsyncData(:final value) => GroupedCard(
        children: [
          for (final report in value)
            CardRow(
              leading: PictoBadge(
                icon: switch (report.kind) {
                  ReportKind.link => SafeIcons.link,
                  ReportKind.phone => SafeIcons.phone,
                  ReportKind.message => SafeIcons.sms,
                  ReportKind.document => SafeIcons.description,
                  ReportKind.app => SafeIcons.android,
                  ReportKind.photo => SafeIcons.photoLibrary,
                },
                color: colors.textSecondary,
                size: 40,
              ),
              title: switch (report.kind) {
                ReportKind.phone => groupDigits(report.element),
                ReportKind.link =>
                  report.element
                      .replaceFirst(RegExp('^https?://'), '')
                      .replaceAll('.', '[.]'),
                _ => report.element,
              },
              subtitle:
                  '${_date(report.createdAt)} · ${switch (report.status) {
                    'validated' => l10n.accountReportValidated,
                    'rejected' => l10n.accountReportRejected,
                    _ => l10n.accountReportPending,
                  }}',
            ),
        ],
      ),
      AsyncError() => SoftCard(
        child: Text(
          l10n.accountMyReportsError,
          style: theme.textTheme.bodyMedium,
        ),
      ),
      _ => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }

  static String _date(DateTime at) {
    final d = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }
}

/// Ligne « Mon compte » en tête des Paramètres.
class AccountCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final session = ref.watch(accountProvider).value;
    final stats = session == null ? null : ref.watch(rewardsProvider).value;
    return GroupedCard(
      children: [
        CardRow(
          leading: session == null
              ? PictoBadge(
                  icon: SafeIcons.account,
                  color: theme.colorScheme.primary,
                  size: 40,
                )
              : ProfileAvatar(
                  name: session.displayName,
                  stats: stats,
                  radius: 12,
                ),
          title: session?.displayName ?? l10n.accountCardSignedOut,
          subtitle: switch (session) {
            null => l10n.accountCardSignedOutSubtitle,
            _ when stats != null => l10n.accountCardLevel(
              stats.level.label(l10n),
              '${stats.points}',
            ),
            final s when s.isAdmin => l10n.accountCardAdmin(s.email),
            final s => s.email,
          },
          onTap: () => context.goBelow(AppRoutes.accountSegment),
        ),
      ],
    );
  }
}

/// Supprime le compte connecté après confirmation.
Future<void> deleteAccountFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.accountDeleteTitle),
      content: Text(l10n.accountDeleteBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.accountCancel),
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
  if (ok != true || !context.mounted) return;
  final messenger = Toaster.of(context);
  try {
    await ref.read(accountProvider.notifier).deleteAccount();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.accountDeleted)));
  } on Object catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(accountErrorText(e, l10n))));
  }
}

/// Signalements à examiner (console d'administration), pour la carte des
/// Paramètres.
final FutureProvider<int> adminPendingCountProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null || !session.isStaff) return 0;
      return (await ref.watch(communityApiProvider).pendingReports(session))
          .length;
    }, retry: (_, _) => null);

/// Carte « Console d'administration » des Paramètres, pour un
/// administrateur seulement.
class AdminConsoleCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(accountProvider).value;
    if (session == null || !session.isStaff) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final pending = ref.watch(adminPendingCountProvider).value ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GroupedCard(
        children: [
          CardRow(
            leading: PictoBadge(
              icon: SafeIcons.adminPanel,
              color: theme.colorScheme.primary,
              size: 40,
              filled: true,
            ),
            title: session.isAdmin
                ? l10n.accountAdminConsole
                : l10n.consoleTitleModerator,
            subtitle: pending > 0
                ? l10n.settingsAdminPending('$pending')
                : l10n.settingsAdminNoPending,
            trailing: pending > 0
                ? Badge(label: Text('$pending'), backgroundColor: colors.danger)
                : null,
            onTap: () => context.goBelow(AppRoutes.adminSegment),
          ),
        ],
      ),
    );
  }
}

/// « Supprimer mon compte » et « Se déconnecter », en bas des Paramètres,
/// seulement quand un compte est connecté.
class AccountActions extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accountProvider).value == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: colors.danger,
              side: BorderSide(color: colors.danger, width: 1.5),
            ),
            icon: const Icon(SafeIcons.delete),
            label: Text(l10n.accountDelete),
            onPressed: () => deleteAccountFlow(context, ref),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(SafeIcons.exchange),
            label: Text(l10n.accountSignOut),
            onPressed: () => ref.read(accountProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}
