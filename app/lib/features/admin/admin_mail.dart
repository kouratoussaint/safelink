import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Partie « Courriels » de la console (maquette validée le 10/12/2026),
// administrateurs seulement : qui reçoit les e-mails de l'équipe (soi seul,
// ou aussi les modérateurs) et pour quels évènements ; e-mail d'essai.
// L'envoi se fait côté serveur (fonction `courriels`, par Brevo).

/// Partie « Courriels ».
class AdminMailTab extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminMailTab> createState() => _AdminMailTabState();
}

class _AdminMailTabState extends ConsumerState<AdminMailTab> {
  /// Réglage affiché pendant l'enregistrement.
  AdminMailSettings? _pending;

  Future<void> _save(AdminMailSettings next) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _pending = next);
    await runAdminAction(
      context,
      ref,
      next.toAction(),
      message: (_) => l10n.mailSaved,
    );
    if (mounted) setState(() => _pending = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminMailProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          LumiereSpace.screen,
          8,
          LumiereSpace.screen,
          32,
        ),
        children: [
          adminLoading(context, ref.watch(adminMailProvider), (loaded) {
            final s = _pending ?? loaded;
            void toggle(String event, bool on) => _save(
              s.copyWith(
                events: on
                    ? {...s.events, event}
                    : ({...s.events}..remove(event)),
              ),
            );
            Widget row(String event) => _EventRow(
              event: event,
              value: s.events.contains(event),
              onChanged: (on) => toggle(event, on),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.mailIntro,
                  style: LumiereType.body(context, color: t.muted),
                ),
                const SizedBox(height: LumiereSpace.section),
                Overline(l10n.mailWho),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.mailWhoAdmin)),
                    ButtonSegment(value: true, label: Text(l10n.mailWhoTeam)),
                  ],
                  selected: {s.team},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => _save(s.copyWith(team: v.first)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    [
                      l10n.mailModerators(s.moderators),
                      l10n.mailOwnAction,
                    ].join(' '),
                    style: LumiereType.small(context, color: t.muted),
                  ),
                ),
                const SizedBox(height: LumiereSpace.section),
                GroupedBlock(
                  label: l10n.mailToReview,
                  children: [for (final e in mailEvents.take(3)) row(e)],
                ),
                const SizedBox(height: LumiereSpace.section),
                GroupedBlock(
                  label: l10n.mailActivity,
                  children: [for (final e in mailEvents.skip(3)) row(e)],
                ),
                const SizedBox(height: LumiereSpace.section),
                OutlinedButton.icon(
                  icon: const Icon(SafeIcons.outgoingMail),
                  label: Text(l10n.mailTest),
                  onPressed: () => runAdminAction(context, ref, const {
                    'action': 'courriels_essai',
                  }, message: (_) => l10n.mailTestSent),
                ),
                const SizedBox(height: 12),
                _State(settings: loaded),
              ],
            );
          }),
        ],
      ),
    );
  }
}

/// Un évènement et son interrupteur.
class _EventRow extends StatelessWidget {
  const new({
    required this.event,
    required this.value,
    required this.onChanged,
  });

  final String event;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, family, title, hint) = switch (event) {
      'signalement' => (
        SafeIcons.flag,
        IconFamily.danger,
        l10n.mailEventReport,
        l10n.mailEventReportHint,
      ),
      'signalement_renvoye' => (
        SafeIcons.notePencil,
        IconFamily.amber,
        l10n.mailEventResent,
        l10n.mailEventResentHint,
      ),
      'retour' => (
        SafeIcons.feedback,
        IconFamily.info,
        l10n.mailEventFeedback,
        l10n.mailEventFeedbackHint,
      ),
      'compte_cree' => (
        SafeIcons.groupAdd,
        IconFamily.success,
        l10n.mailEventAccount,
        l10n.mailEventAccountHint,
      ),
      'compte_supprime' => (
        SafeIcons.personOff,
        IconFamily.neutral,
        l10n.mailEventDeleted,
        null,
      ),
      'alerte_tres_recue' => (
        SafeIcons.campaign,
        IconFamily.amber,
        l10n.mailEventAlert,
        l10n.mailEventAlertHint,
      ),
      _ => (
        SafeIcons.verifiedUser,
        IconFamily.neutral,
        l10n.mailEventModerator,
        l10n.mailEventModeratorHint,
      ),
    };
    return SwitchListTile(
      secondary: IconBadge(icon, family: family),
      title: Text(title, style: LumiereType.card(context)),
      subtitle: hint == null ? null : Text(hint),
      value: value,
      onChanged: onChanged,
    );
  }
}

/// Dernier envoi, ou dernière erreur.
class _State extends StatelessWidget {
  const new({required this.settings});

  final AdminMailSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final error = settings.lastError;
    final sent = settings.lastSent;
    // Le serveur ne rend que l'erreur arrivée après le dernier envoi réussi.
    final failed = error != null;
    final text = failed
        ? l10n.mailLastError(error)
        : sent != null
        ? l10n.mailLastSent(formatAnalysisDate(sent))
        : l10n.mailNoneSent;
    return Row(
      children: [
        Icon(
          failed ? SafeIcons.warning : SafeIcons.checkCircle,
          size: 16,
          color: failed ? t.danger : t.muted,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: LumiereType.small(context, color: t.muted)),
        ),
      ],
    );
  }
}
