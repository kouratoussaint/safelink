import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/speech/speaker.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/report.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Lignes « Voix française » des Paramètres : la voix choisie (ou la plus
/// naturelle), et, si le téléphone n'en a pas de naturelle, l'invitation à
/// installer « Services vocaux Google ».
class TtsVoiceRows extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final setup = ref.watch(voiceSetupProvider).value;
    if (setup == null || setup.voices.isEmpty) {
      return setup == null
          ? const SizedBox.shrink()
          : _GoogleTtsRow(setup: setup);
    }
    final chosen = ref.watch(ttsVoiceProvider);
    final index = setup.voices.indexWhere((v) => v.name == chosen);
    return Column(
      children: [
        CardRow(
          leading: PictoBadge(
            icon: SafeIcons.volumeUp,
            color: Theme.of(context).colorScheme.primary,
            size: 40,
          ),
          title: l10n.settingsTtsVoice,
          subtitle: index < 0
              ? l10n.settingsTtsVoiceAuto
              : l10n.settingsTtsVoiceName(index + 1),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (_) => _VoiceSheet(setup: setup),
          ),
        ),
        if (!setup.hasNatural || !setup.googleInstalled)
          _GoogleTtsRow(setup: setup),
        if (setup.voices.isNotEmpty && !setup.hasNatural)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.settingsTtsNoNatural,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.textSecondary),
            ),
          ),
      ],
    );
  }
}

class _GoogleTtsRow extends ConsumerWidget {
  const new({required this.setup});

  final VoiceSetup setup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return CardRow(
      leading: PictoBadge(
        icon: SafeIcons.playStore,
        color: SafeLinkColors.of(context).info,
        size: 40,
      ),
      title: l10n.settingsTtsGoogleTitle,
      subtitle: l10n.settingsTtsGoogleBody,
      onTap: () async {
        final messenger = Toaster.of(context);
        final opened = await ref
            .read(outgoingShareProvider)
            .openOfficial(OfficialPages.googleTtsStore);
        if (!opened) {
          messenger.showSnackBar(SnackBar(content: Text(l10n.reportFailed)));
        }
      },
    );
  }
}

/// Liste des voix françaises du téléphone, avec un essai pour chacune.
class _VoiceSheet extends ConsumerWidget {
  const new({required this.setup});

  final VoiceSetup setup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final chosen = ref.watch(ttsVoiceProvider);
    final speaker = ref.read(speakerProvider);
    String quality(TtsVoice voice) => [
      if (voice.natural)
        l10n.settingsTtsQualityNatural
      else
        l10n.settingsTtsQualityStandard,
      if (voice.networkRequired) l10n.settingsTtsNetwork,
    ].join(' · ');
    void select(String? name) {
      ref.read(ttsVoiceProvider.notifier).select(name).ignore();
      Navigator.of(context).pop();
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: RadioGroup<String>(
          groupValue: chosen ?? '',
          onChanged: (value) =>
              select(value == null || value.isEmpty ? null : value),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l10n.settingsTtsVoice,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              RadioListTile<String>(
                value: '',
                title: Text(l10n.settingsTtsVoiceAuto),
              ),
              for (final (i, voice) in setup.voices.indexed)
                RadioListTile<String>(
                  value: voice.name,
                  title: Text(l10n.settingsTtsVoiceName(i + 1)),
                  subtitle: Text(quality(voice)),
                  secondary: IconButton(
                    tooltip: l10n.settingsTtsListen,
                    icon: const Icon(SafeIcons.volumeUp),
                    onPressed: () =>
                        speaker.preview(l10n.settingsTtsSample, voice).ignore(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
