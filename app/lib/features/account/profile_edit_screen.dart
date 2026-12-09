import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/account_screen.dart';
import 'package:safelink/features/account/rewards_views.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// « Modifier mon profil » (maquette validée le 09/12/2026) : photo, nom,
// bio, ville (visibles de l'équipe seulement) ; adresse e-mail changée par
// un code, mot de passe changé après l'actuel.

/// Écran « Modifier mon profil ».
class ProfileEditScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _city = TextEditingController();
  bool _filled = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(accountProvider.notifier)
          .saveProfile(name: _name.text, bio: _bio.text, city: _city.text);
      ref.invalidate(rewardsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.profileSaved)));
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(accountErrorText(e, l10n))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final session = ref.watch(accountProvider).value;
    final stats = ref.watch(rewardsProvider).value;
    if (session == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.profileEditTitle)));
    }
    if (!_filled && stats != null) {
      _filled = true;
      _name.text = session.name ?? '';
      _bio.text = stats.bio ?? '';
      _city.text = stats.city ?? '';
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileEditTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Center(
              child: ProfileAvatar(
                name: session.displayName,
                stats: stats,
                onEdit: profilePhotoAvailable() && stats != null
                    ? () => editProfilePhoto(context, ref, stats)
                    : null,
              ),
            ),
            const SizedBox(height: 20),
            GroupLabel(l10n.profileSection),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _name,
                    maxLength: 40,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l10n.accountName,
                      helperText: l10n.profileNameHelp,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _bio,
                    maxLength: 160,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.profileBio,
                      helperText: l10n.profileBioHelp,
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _city,
                    maxLength: 60,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l10n.profileCity,
                      helperText: l10n.profileCityHelp,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: _saving || stats == null ? null : _save,
                    child: Text(l10n.profileSave),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            GroupLabel(l10n.profileSignInSection),
            GroupedCard(
              children: [
                CardRow(
                  leading: PictoBadge(
                    icon: SafeIcons.mail,
                    color: colors.info,
                    size: 40,
                  ),
                  title: l10n.profileEmail,
                  subtitle: session.email,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ChangeEmailScreen(),
                    ),
                  ),
                ),
                CardRow(
                  leading: PictoBadge(
                    icon: SafeIcons.password,
                    color: theme.colorScheme.primary,
                    size: 40,
                  ),
                  title: l10n.profilePassword,
                  subtitle: l10n.profilePasswordChange,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChangePasswordScreen(
                        google: session.provider == 'google',
                      ),
                    ),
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

/// Changer d'adresse e-mail : la nouvelle adresse, puis le code reçu.
class ChangeEmailScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<ChangeEmailScreen> createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends ConsumerState<ChangeEmailScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(accountErrorText(e, l10n))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = ref.read(accountProvider.notifier);
    final valid = RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email.text.trim());
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileEmailTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(l10n.profileEmailIntro, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _email,
              enabled: !_codeSent,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(labelText: l10n.profileNewEmail),
              onChanged: (_) => setState(() {}),
            ),
            if (_codeSent) ...[
              const SizedBox(height: 16),
              Text(
                l10n.profileEmailCodeSent(_email.text.trim()),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: 8,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: l10n.accountCode),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _busy
                  ? null
                  : !_codeSent
                  ? valid
                        ? () => _run(() async {
                            await controller.requestEmailChange(_email.text);
                            if (mounted) setState(() => _codeSent = true);
                          })
                        : null
                  : _code.text.trim().length >= 6
                  ? () => _run(() async {
                      final navigator = Navigator.of(context);
                      final messenger = Toaster.of(context);
                      await controller.confirmEmailChange(
                        _email.text,
                        _code.text,
                      );
                      messenger.showSnackBar(
                        SnackBar(content: Text(l10n.profileEmailChanged)),
                      );
                      navigator.pop();
                    })
                  : null,
              child: Text(
                _codeSent ? l10n.accountConfirm : l10n.accountSendCode,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Changer le mot de passe : l'actuel, puis le nouveau deux fois.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const new({required this.google, super.key});

  /// Compte Google : il peut ne pas avoir de mot de passe actuel.
  final bool google;

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _shown = <int>{};
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Widget _field(
    int index,
    TextEditingController controller,
    String label, {
    String? helper,
    String? error,
  }) {
    final l10n = AppLocalizations.of(context);
    final shown = _shown.contains(index);
    return TextField(
      controller: controller,
      obscureText: !shown,
      autofillHints: [
        if (index == 0) AutofillHints.password else AutofillHints.newPassword,
      ],
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        errorText: error,
        suffixIcon: IconButton(
          tooltip: shown ? l10n.accountHidePassword : l10n.accountShowPassword,
          icon: Icon(shown ? SafeIcons.visibilityOff : SafeIcons.visibility),
          onPressed: () =>
              setState(() => shown ? _shown.remove(index) : _shown.add(index)),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(accountProvider.notifier)
          .changePassword(_current.text, _password.text);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.accountPasswordChanged)),
      );
      navigator.pop();
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(accountErrorText(e, l10n))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mismatch = _repeat.text.isNotEmpty && _repeat.text != _password.text;
    final ready =
        (widget.google || _current.text.isNotEmpty) &&
        _password.text.length >= 8 &&
        _repeat.text == _password.text;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profilePasswordTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _field(
              0,
              _current,
              l10n.profileCurrentPassword,
              helper: widget.google ? l10n.profileGoogleNoPassword : null,
            ),
            const SizedBox(height: 16),
            _field(
              1,
              _password,
              l10n.accountNewPassword,
              helper: l10n.accountPasswordHelp,
            ),
            const SizedBox(height: 16),
            _field(
              2,
              _repeat,
              l10n.accountPasswordRepeat,
              error: mismatch ? l10n.accountPasswordMismatch : null,
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _busy || !ready ? null : _save,
              child: Text(l10n.accountSavePassword),
            ),
          ],
        ),
      ),
    );
  }
}
