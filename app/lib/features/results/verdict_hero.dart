import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/duo_icon.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/speech/speaker.dart';
import 'package:safelink/core/speech/voice.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Verdict en grand, sur une carte teintée de la couleur du niveau :
/// illustration du niveau, mot d'alerte dans une pastille, phrase simple,
/// barre de niveau en quatre couleurs et bouton « Écouter ». Le téléphone
/// vibre en cas de danger ou d'alerte.
class VerdictHero extends StatefulWidget {
  const new({
    required this.presentation,
    required this.speech,
    this.confidence,
    this.expert = false,
    this.compact = false,
    super.key,
  });

  final VerdictPresentation presentation;

  /// Version resserrée, pour le panneau rapide : pictogramme et textes
  /// plus petits.
  final bool compact;

  /// Texte lu par « Écouter ».
  final Speech speech;

  /// Confiance, affichée en mode expert et toujours lue par TalkBack.
  final Confidence? confidence;

  /// Mode expert : phrase précise au lieu de la phrase simple.
  final bool expert;

  /// Case allumée de la barre de niveau, du vert (0) au rouge (3) ;
  /// `null` : aucune.
  static int? gaugeIndex(RiskLevel level) => switch (level) {
    RiskLevel.nothingObvious => 0,
    RiskLevel.uncertain => 1,
    RiskLevel.attention => 2,
    RiskLevel.danger => 3,
    RiskLevel.notAnalyzable => null,
  };

  /// Illustration du niveau ; « Non analysable » reprend celle de la loupe.
  static Illustrations illustrationOf(RiskLevel level) => switch (level) {
    RiskLevel.danger => Illustrations.danger,
    RiskLevel.attention => Illustrations.warning,
    RiskLevel.uncertain || RiskLevel.notAnalyzable => Illustrations.unknown,
    RiskLevel.nothingObvious => Illustrations.ok,
  };

  @override
  State<VerdictHero> createState() => _VerdictHeroState();
}

class _VerdictHeroState extends State<VerdictHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: widget.presentation.level == RiskLevel.danger ? 1500 : 1100,
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      switch (widget.presentation.level) {
        case RiskLevel.danger:
          HapticFeedback.heavyImpact().ignore();
        case RiskLevel.attention:
          HapticFeedback.mediumImpact().ignore();
        case _:
          break;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (reduceMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward().ignore();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final p = widget.presentation;
    final color = VerdictPresentation.colorOf(context, p.level);
    final word = VerdictPresentation.heroWord(l10n, p.level);
    // Toujours un verdict clair sous le mot d'alerte ; en mode expert, le
    // détail technique vient ensuite, en petit.
    final sentence = p.simple.isEmpty ? p.subtitle : p.simple;
    final caption = widget.expert && p.technicalInHero ? p.label : null;
    final detail =
        widget.expert &&
            p.technicalInHero &&
            p.simple.isNotEmpty &&
            p.subtitle.isNotEmpty &&
            p.subtitle != sentence
        ? p.subtitle
        : null;
    final confidence = widget.confidence == null
        ? null
        : VerdictPresentation.confidenceLabel(l10n, widget.confidence!);
    final index = VerdictHero.gaugeIndex(p.level);
    final compact = widget.compact;
    final onColor = PictoBadge.onColor(color);
    return Container(
      decoration: BoxDecoration(
        color: VerdictPresentation.softColorOf(context, p.level),
        borderRadius: BorderRadius.circular(compact ? 24 : 28),
      ),
      padding: compact
          ? const EdgeInsets.fromLTRB(16, 8, 16, 14)
          : const EdgeInsets.fromLTRB(18, 6, 18, 20),
      child: Column(
        children: [
          _VerdictArt(
            animation: _controller,
            level: p.level,
            width: compact ? 170 : 270,
          ),
          SizedBox(height: compact ? 6 : 10),
          Semantics(
            container: true,
            header: true,
            label: [
              word,
              sentence,
              ?caption,
              ?detail,
              ?confidence,
            ].where((s) => s.isNotEmpty).map(spokenSentence).join(' '),
            child: ExcludeSemantics(
              child: Column(
                children: [
                  FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _controller,
                      curve: const Interval(0.25, 0.6),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 14 : 18,
                          vertical: compact ? 5 : 7,
                        ),
                        child: Text(
                          word,
                          textAlign: TextAlign.center,
                          style:
                              (compact
                                      ? theme.textTheme.titleMedium
                                      : theme.textTheme.titleLarge)
                                  ?.copyWith(
                                    color: onColor,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.2,
                                  ),
                        ),
                      ),
                    ),
                  ),
                  if (sentence.isNotEmpty) ...[
                    SizedBox(height: compact ? 6 : 10),
                    Text(
                      sentence,
                      textAlign: TextAlign.center,
                      style:
                          (compact
                                  ? theme.textTheme.titleMedium
                                  : theme.textTheme.titleLarge)
                              ?.copyWith(
                                fontFamily: AppTheme.headingFont,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                height: 1.3,
                              ),
                    ),
                  ],
                  if (caption != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      caption,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                  if (detail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                  // Danger ou alerte : rassurer sur le bon réflexe.
                  if (p.level == RiskLevel.danger ||
                      p.level == RiskLevel.attention) ...[
                    SizedBox(height: compact ? 6 : 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ExcludeSemantics(
                          child: DuoIcon(
                            SafeIcons.verifiedUser,
                            size: 18,
                            color: colors.textSecondary,
                            accent: colors.success.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            l10n.heroWellDone,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (widget.expert && confidence != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      confidence,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (index != null) ...[
            SizedBox(height: compact ? 10 : 14),
            Semantics(
              label: l10n.gaugeSemantics(
                VerdictPresentation.levelLabel(l10n, p.level),
              ),
              image: true,
              child: _LevelBar(
                animation: _controller,
                active: index,
                colors: [
                  colors.success,
                  colors.info,
                  colors.warning,
                  colors.danger,
                ],
              ),
            ),
          ],
          SizedBox(height: compact ? 12 : 16),
          ListenButton(
            text: widget.speech.text,
            clips: widget.speech.clips,
            parts: widget.speech.parts,
            background: theme.colorScheme.surface,
            foreground: color,
          ),
        ],
      ),
    );
  }
}

/// Illustration du niveau ; elle apparaît en grandissant et tremble un
/// instant en cas de danger.
class _VerdictArt extends StatelessWidget {
  const new({
    required this.animation,
    required this.level,
    required this.width,
  });

  final Animation<double> animation;
  final RiskLevel level;
  final double width;

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.55, curve: Curves.easeOutBack),
    );
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.3),
    );
    final shake = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.6, 1),
    );
    final art = VerdictHero.illustrationOf(level);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = math.min(width, constraints.maxWidth);
        final image = Illustration(art, width: w);
        return SizedBox(
          width: w,
          height: w * art.height / art.width,
          child: AnimatedBuilder(
            animation: animation,
            child: image,
            builder: (context, child) {
              final dx = level == RiskLevel.danger
                  ? math.sin(shake.value * math.pi * 8) * 5 * (1 - shake.value)
                  : 0.0;
              return Opacity(
                opacity: fade.value,
                child: Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform.scale(
                    scale: 0.82 + 0.18 * pop.value,
                    child: child,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// Barre de niveau : quatre cases du vert au rouge, celle du verdict en
/// couleur pleine, les autres pâlies.
class _LevelBar extends StatelessWidget {
  const new({
    required this.animation,
    required this.active,
    required this.colors,
  });

  final Animation<double> animation;
  final int active;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final fill = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.35, 0.9, curve: Curves.easeOutCubic),
    );
    return SizedBox(
      width: double.infinity,
      height: 8,
      child: AnimatedBuilder(
        animation: fill,
        builder: (context, _) => Row(
          children: [
            for (final (i, color) in colors.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: i == active
                        ? Color.lerp(
                            color.withValues(alpha: 0.25),
                            color,
                            fill.value,
                          )
                        : color.withValues(alpha: 0.25),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Texte lu par « Écouter » : mot d'alerte, phrase simple, indices et
/// gestes, en mots courts ; en langue nationale, mot d'alerte, phrase du
/// niveau, indices et gestes enregistrés.
Speech verdictSpeech(
  AppLocalizations l10n,
  VerdictPresentation presentation, {
  required List<RiskSignal> signals,
  required List<RecommendedAction> actions,
  String? about,
}) {
  final spoken = signals
      .where((s) => s.severity.rank >= Severity.low.rank)
      .take(4)
      .toList();
  final parts = <String>[
    VerdictPresentation.heroWord(l10n, presentation.level),
    presentation.label,
    if (presentation.simple.isEmpty)
      presentation.subtitle
    else
      presentation.simple,
    ?about,
    for (final s in spoken) signalPictogram(s.code, l10n)?.label ?? s.reason,
    if (actions.isNotEmpty) l10n.listenWhatToDo,
    for (final a in actions)
      actionPictogram(a.code, l10n)?.label ?? a.description,
  ];
  String? clipOf(String? label) =>
      label == null ? null : voiceClipFor(l10n, label);
  final level = switch (presentation.level) {
    RiskLevel.danger => 'danger',
    RiskLevel.attention => 'attention',
    RiskLevel.uncertain => 'uncertain',
    RiskLevel.nothingObvious => 'nothing',
    RiskLevel.notAnalyzable => 'unreadable',
  };
  final clips = <String>[
    'hero_$level',
    'level_$level',
    for (final s in spoken) ?clipOf(signalPictogram(s.code, l10n)?.label),
    if (actions.isNotEmpty) 'what_to_do',
    for (final a in actions) ?clipOf(actionPictogram(a.code, l10n)?.label),
  ];
  final spokenParts = [
    for (final part in parts)
      if (part.trim().isNotEmpty) part.trim(),
  ];
  return Speech(
    spokenParts.map(spokenSentence).join(' '),
    clips: clips,
    parts: spokenParts,
  );
}
