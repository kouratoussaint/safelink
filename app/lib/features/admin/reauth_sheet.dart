import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// « Confirmez que c'est vous » (console du 10/12/2026) : avant un
// changement de rôle, la suppression d'un compte ou un réglage de l'appli,
// le serveur demande une connexion de moins de 10 minutes. Mot de passe pour
// un compte e-mail, Google pour un compte Google.

/// Demande de se reconnecter ; vrai si c'est fait.
Future<bool> showReauthSheet(BuildContext context) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ReauthSheet(),
    ) ??
    false;

class _ReauthSheet extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_ReauthSheet> createState() => _ReauthSheetState();
}

class _ReauthSheetState extends ConsumerState<_ReauthSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm(AccountSession session) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final account = ref.read(accountProvider.notifier);
    try {
      final ok = switch (session.provider) {
        'google' => await account.signInWithGoogle(),
        'apple' => await account.signInWithApple(),
        _ =>
          await account.signIn(session.email, _password.text).then((_) => true),
      };
      if (ok) {
        navigator.pop(true);
        return;
      }
    } on CommunityException {
      if (!mounted) return;
      setState(() => _error = l10n.reauthWrongPassword);
    } on Object {
      if (!mounted) return;
      setState(() => _error = l10n.reauthFailed);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final session = ref.watch(accountProvider).value;
    if (session == null) return const SizedBox.shrink();
    final social = session.provider != 'email';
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
              Row(
                children: [
                  const IconBadge(
                    SafeIcons.key,
                    family: IconFamily.amber,
                    size: 44,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.reauthTitle,
                        style: LumiereType.section(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(l10n.reauthBody, style: LumiereType.body(context)),
              const SizedBox(height: 16),
              if (!social)
                TextField(
                  controller: _password,
                  obscureText: _hidden,
                  autofocus: true,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _confirm(session),
                  decoration: InputDecoration(
                    labelText: l10n.reauthPassword,
                    errorText: _error,
                    suffixIcon: IconButton(
                      tooltip: _hidden
                          ? l10n.accountShowPassword
                          : l10n.accountHidePassword,
                      icon: Icon(
                        _hidden
                            ? SafeIcons.visibility
                            : SafeIcons.visibilityOff,
                      ),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    ),
                  ),
                )
              else if (_error case final error?)
                Text(error, style: LumiereType.small(context, color: t.danger)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : () => _confirm(session),
                child: Text(switch (session.provider) {
                  'google' => l10n.reauthGoogle,
                  'apple' => l10n.accountApple,
                  _ => l10n.reauthConfirm,
                }),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : () => Navigator.pop(context, false),
                child: Text(l10n.adminCancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
