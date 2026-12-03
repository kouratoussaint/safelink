import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/speech/speaker.dart';
import 'package:safelink/features/help/help_widgets.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Aide : comment faire en trois gestes, ce que veut dire chaque couleur,
/// ce que SafeLink ne peut pas faire.
class HelpScreen extends StatelessWidget {
  const new({super.key});

  static const List<RiskLevel> _levels = [
    RiskLevel.danger,
    RiskLevel.attention,
    RiskLevel.uncertain,
    RiskLevel.nothingObvious,
    RiskLevel.notAnalyzable,
  ];

  static String _meaning(AppLocalizations l10n, RiskLevel level) =>
      switch (level) {
        RiskLevel.danger => l10n.helpLegendDanger,
        RiskLevel.attention => l10n.helpLegendAttention,
        RiskLevel.uncertain => l10n.helpLegendUncertain,
        RiskLevel.nothingObvious => l10n.helpLegendNothing,
        RiskLevel.notAnalyzable => l10n.helpLegendNotAnalyzable,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final steps = [
      (SafeIcons.copy, l10n.helpStep1),
      (SafeIcons.paste, l10n.helpStep2),
      (SafeIcons.volumeUp, l10n.helpStep3),
    ];
    final share = [
      (SafeIcons.touch, l10n.helpShare1),
      (SafeIcons.share, l10n.helpShare2),
      (SafeIcons.textFields, l10n.helpShareSelect),
      (SafeIcons.swipeDown, l10n.helpShareTile),
      (SafeIcons.bubbles, l10n.helpShareBubble),
      (SafeIcons.copy, l10n.helpShare3),
    ];
    final limits = [
      (SafeIcons.shieldWarning, l10n.helpLimit1),
      (SafeIcons.personOff, l10n.helpLimit2),
      (SafeIcons.camera, l10n.helpLimit3),
      (SafeIcons.translate, l10n.helpLimit4),
    ];
    final speech = [
      l10n.helpHowTitle,
      for (final (i, (_, text)) in steps.indexed) '${i + 1}. $text',
      l10n.helpShareTitle,
      for (final (_, text) in share) text,
      l10n.helpLegendTitle,
      for (final level in _levels)
        '${VerdictPresentation.heroWord(l10n, level)} ${_meaning(l10n, level)}',
    ].map(spokenSentence).join(' ');
    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpTitle)),
      body: SafeArea(
        child: StaggeredList(
          children: [
            Center(child: ListenButton(text: speech)),
            HelpSection(
              title: l10n.helpHowTitle,
              children: [
                for (final (i, (icon, text)) in steps.indexed)
                  PictoRow(
                    icon: icon,
                    color: primary,
                    title: '${i + 1}',
                    text: text,
                  ),
              ],
            ),
            HelpSection(
              title: l10n.helpShareTitle,
              children: [
                for (final (icon, text) in share)
                  PictoRow(icon: icon, color: primary, text: text),
              ],
            ),
            HelpSection(
              title: l10n.helpLegendTitle,
              children: [
                for (final level in _levels)
                  PictoRow(
                    icon: VerdictPresentation.iconOf(level),
                    color: VerdictPresentation.colorOf(context, level),
                    title: VerdictPresentation.heroWord(l10n, level),
                    text: _meaning(l10n, level),
                  ),
              ],
            ),
            HelpSection(
              title: l10n.helpLimitsTitle,
              children: [
                for (final (icon, text) in limits)
                  PictoRow(
                    icon: icon,
                    color: theme.colorScheme.onSurfaceVariant,
                    text: text,
                  ),
              ],
            ),
            HelpSection(
              title: l10n.helpMoreTitle,
              children: [
                _LinkTile(
                  icon: SafeIcons.lightbulb,
                  label: l10n.helpTipsLink,
                  onTap: () => context.goBelow(AppRoutes.tipsSegment),
                ),
                _LinkTile(
                  icon: SafeIcons.lock,
                  label: l10n.helpPrivacyLink,
                  onTap: () => context.goBelow(AppRoutes.privacySegment),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const new({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(SafeIcons.chevronRight),
    onTap: onTap,
  );
}
