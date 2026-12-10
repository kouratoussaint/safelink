import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Formulaires de la console en plein écran (maquette « Formulaire plein
// écran », console du 10/12/2026) : plus de petites fenêtres où le clavier
// et le champ image manquaient de place. Le bouton principal reste en bas.

/// Ouvre le formulaire [form] en plein écran ; rend ce qu'il renvoie en se
/// fermant (`null` : fermé sans enregistrer).
Future<T?> openConsoleForm<T>(BuildContext context, Widget form) =>
    Navigator.of(context, rootNavigator: true).push<T>(
      MaterialPageRoute<T>(fullscreenDialog: true, builder: (_) => form),
    );

/// Page d'un formulaire de la console : fermer, titre, champs, bouton
/// principal fixé en bas.
class ConsoleFormPage extends StatelessWidget {
  const new({
    required this.title,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.submitIcon,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final String submitLabel;

  /// `null` : bouton grisé (formulaire incomplet).
  final VoidCallback? onSubmit;
  final IconData? submitIcon;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final icon = submitIcon;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                LumiereSpace.screen,
                8,
                LumiereSpace.screen,
                4,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: SafeIcons.close,
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: LumiereType.section(context)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  12,
                  LumiereSpace.screen,
                  24,
                ),
                children: children,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: t.tile,
                border: Border(top: BorderSide(color: t.stroke)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  12,
                  LumiereSpace.screen,
                  12,
                ),
                child: icon == null
                    ? FilledButton(
                        onPressed: onSubmit,
                        child: Text(submitLabel),
                      )
                    : FilledButton.icon(
                        icon: Icon(icon),
                        label: Text(submitLabel),
                        onPressed: onSubmit,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Comment publier un contenu : brouillon, à une date, ou tout de suite.
enum PublishMode { draft, schedule, now }

/// Choix de publication d'un contenu (arnaques du moment, annonces).
class PublicationChoice extends StatelessWidget {
  const new({
    required this.mode,
    required this.at,
    required this.onChanged,
    super.key,
  });

  final PublishMode mode;

  /// Date de publication programmée.
  final DateTime? at;
  final void Function(PublishMode mode, DateTime? at) onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final start = at ?? DateTime(now.year, now.month, now.day + 1, 8);
    final day = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
    );
    if (time == null) return;
    final chosen = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    onChanged(
      PublishMode.schedule,
      chosen.isAfter(DateTime.now()) ? chosen : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    Widget option(PublishMode value, IconData icon, String label, String? sub) {
      final selected = mode == value;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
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
            onTap: () {
              confirmTap();
              if (value == PublishMode.schedule) {
                _pick(context).ignore();
              } else {
                onChanged(value, null);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: selected ? t.accent : t.ink2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: LumiereType.body(context)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (sub != null)
                          Text(sub, style: LumiereType.meta(context)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final at = this.at;
    return LumiereTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.publishTitle, style: LumiereType.card(context)),
          const SizedBox(height: 10),
          option(PublishMode.draft, SafeIcons.file, l10n.publishDraft, null),
          option(
            PublishMode.schedule,
            SafeIcons.event,
            l10n.publishSchedule,
            mode == PublishMode.schedule && at != null
                ? publishDate(at)
                : l10n.publishScheduleHint,
          ),
          option(PublishMode.now, SafeIcons.check, l10n.publishNow, null),
        ],
      ),
    );
  }
}

/// « lundi 14/12 à 08:00 ».
String publishDate(DateTime at) {
  final d = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// Libellé du bouton principal selon [mode].
String publishLabel(PublishMode mode, AppLocalizations l10n) => switch (mode) {
  PublishMode.draft => l10n.publishSaveDraft,
  PublishMode.schedule => l10n.publishSchedule,
  PublishMode.now => l10n.adminPublish,
};
