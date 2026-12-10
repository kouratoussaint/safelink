import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Partie « Courriels » de la console (maquette validée le 10/12/2026,
// revue le même jour), administrateurs seulement : les évènements envoyés à
// soi, et ceux envoyés aux modérateurs (deux réglages) ; e-mail d'essai.
// L'envoi se fait côté serveur (fonction `courriels`, par Brevo).

/// Partie « Courriels ».
class AdminMailTab extends ConsumerStatefulWidget {
  const new({this.header, super.key});

  /// En tête de la liste (« Sur mon téléphone », console du 10/12/2026).
  final Widget? header;

  @override
  ConsumerState<AdminMailTab> createState() => _AdminMailTabState();
}

class _AdminMailTabState extends ConsumerState<AdminMailTab> {
  /// Réglage affiché : pris au chargement, puis changé tout de suite à
  /// chaque interrupteur (enregistré en arrière-plan, sans recharger).
  AdminMailSettings? _settings;

  /// Réglage montré : le sien (faux) ou celui des modérateurs (vrai).
  bool _team = false;

  /// Enregistrements en file : le dernier réglage gagne toujours.
  Future<void> _saving = Future.value();

  void _toggle(AdminMailSettings current, String event, bool on) {
    final before = current;
    final next = current.toggle(event, team: _team, on: on);
    setState(() => _settings = next);
    final messenger = Toaster.of(context);
    final l10n = AppLocalizations.of(context);
    _saving = _saving.then((_) async {
      try {
        await saveMailSettings(ref, next);
      } on Object {
        if (!mounted) return;
        // Échec : l'interrupteur revient à sa place.
        if (identical(_settings, next)) setState(() => _settings = before);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.mailSaveError)));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    return RefreshIndicator(
      onRefresh: () async {
        _settings = null;
        ref.invalidate(adminMailProvider);
        await ref.read(adminMailProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          LumiereSpace.screen,
          8,
          LumiereSpace.screen,
          32,
        ),
        children: [
          if (widget.header case final header?) ...[
            header,
            const SizedBox(height: LumiereSpace.section),
            ContentHeader(
              icon: SafeIcons.mail,
              title: l10n.teamMailTitle,
              hint: l10n.teamMailHint,
            ),
          ],
          adminLoading(context, ref.watch(adminMailProvider), (loaded) {
            final s = _settings ??= loaded;
            final chosen = s.eventsFor(team: _team);
            Widget row(String event) => _EventRow(
              event: event,
              value: chosen.contains(event),
              onChanged: (on) => _toggle(s, event, on),
            );
            final hint = _team
                ? [
                    l10n.mailModerators(s.moderators),
                    if (chosen.isEmpty)
                      l10n.mailModeratorsNone
                    else
                      l10n.mailOwnAction,
                  ].join(' ')
                : l10n.mailForMe;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.mailIntro,
                  style: LumiereType.body(context, color: t.muted),
                ),
                const SizedBox(height: LumiereSpace.section),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.mailWhoAdmin)),
                    ButtonSegment(value: true, label: Text(l10n.mailWhoTeam)),
                  ],
                  selected: {_team},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => _team = v.first),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    hint,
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
      onChanged: withTap(onChanged),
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
