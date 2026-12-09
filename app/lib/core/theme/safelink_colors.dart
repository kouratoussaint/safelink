import 'package:material_ui/material_ui.dart';

/// Couleurs sémantiques de SafeLink, absentes du `ColorScheme` Material.
///
/// Elles portent un sens (succès, attention, danger) et ne sont jamais
/// utilisées seules : chaque état est aussi signalé par un texte et une
/// icône. Les variantes claires sont assombries pour atteindre un contraste
/// WCAG AA de 4,5:1 (voir docs/UI_UX.md et test/theme/contrast_test.dart).
@immutable
class SafeLinkColors extends ThemeExtension<SafeLinkColors> {
  const new({
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.textSecondary,
    required this.canvas,
    required this.successSoft,
    required this.warningSoft,
    required this.dangerSoft,
    required this.infoSoft,
    required this.neutralSoft,
    required this.divider,
    required this.cardShadow,
    required this.indicator,
  });

  /// Jetons du thème clair.
  static const light = SafeLinkColors(
    // DA « Lumière — Console » (08/12/2026) : voir LumiereTokens.
    success: Color(0xFF17663D),
    warning: Color(0xFF9A4A07),
    danger: Color(0xFFB42318),
    info: Color(0xFF1D5FA8),
    textSecondary: Color(0xFF5B6576),
    canvas: Color(0xFFF6F8FB),
    successSoft: Color(0xFFE3F4EA),
    warningSoft: Color(0xFFFEF3E2),
    dangerSoft: Color(0xFFFDECEC),
    infoSoft: Color(0xFFE7F0FB),
    neutralSoft: Color(0xFFF1F4F8),
    divider: Color(0xFFEDF0F5),
    cardShadow: [
      BoxShadow(color: Color(0x0A0E1A2B), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F0E1A2B), blurRadius: 24, offset: Offset(0, 8)),
    ],
    indicator: Color(0xFFD5F3EC),
  );

  /// Jetons du thème sombre.
  static const dark = SafeLinkColors(
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFDB45C),
    danger: Color(0xFFFF8A80),
    info: Color(0xFF7DB8FF),
    textSecondary: Color(0xFF97A6BA),
    canvas: Color(0xFF0B1220),
    successSoft: Color(0xFF0F3323),
    warningSoft: Color(0xFF3A2810),
    dangerSoft: Color(0xFF3A1619),
    infoSoft: Color(0xFF122A4A),
    neutralSoft: Color(0xFF1F2B42),
    divider: Color(0xFF1E2A40),
    cardShadow: [],
    indicator: Color(0xFF123F3A),
  );

  /// Aucun indice relevé.
  final Color success;

  /// Indices à examiner.
  final Color warning;

  /// Menace connue ou forts indices.
  final Color danger;

  /// Information neutre.
  final Color info;

  /// Texte secondaire.
  final Color textSecondary;

  /// Fond des pages, sur lequel se posent les cartes.
  final Color canvas;

  /// Fonds teintés associés aux couleurs sémantiques (pastilles, verdict).
  final Color successSoft;

  /// Fond teinté « attention ».
  final Color warningSoft;

  /// Fond teinté « danger ».
  final Color dangerSoft;

  /// Fond teinté « information ».
  final Color infoSoft;

  /// Fond teinté neutre (champs, pistes, pastilles grises).
  final Color neutralSoft;

  /// Séparateurs entre lignes d'une carte.
  final Color divider;

  /// Ombre douce des cartes (aucune en thème sombre).
  final List<BoxShadow> cardShadow;

  /// Pastille de l'onglet choisi dans la barre de navigation.
  final Color indicator;

  /// Récupère les jetons du thème courant.
  static SafeLinkColors of(BuildContext context) =>
      Theme.of(context).extension<SafeLinkColors>()!;

  @override
  SafeLinkColors copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? textSecondary,
    Color? canvas,
    Color? successSoft,
    Color? warningSoft,
    Color? dangerSoft,
    Color? infoSoft,
    Color? neutralSoft,
    Color? divider,
    List<BoxShadow>? cardShadow,
    Color? indicator,
  }) => SafeLinkColors(
    success: success ?? this.success,
    warning: warning ?? this.warning,
    danger: danger ?? this.danger,
    info: info ?? this.info,
    textSecondary: textSecondary ?? this.textSecondary,
    canvas: canvas ?? this.canvas,
    successSoft: successSoft ?? this.successSoft,
    warningSoft: warningSoft ?? this.warningSoft,
    dangerSoft: dangerSoft ?? this.dangerSoft,
    infoSoft: infoSoft ?? this.infoSoft,
    neutralSoft: neutralSoft ?? this.neutralSoft,
    divider: divider ?? this.divider,
    cardShadow: cardShadow ?? this.cardShadow,
    indicator: indicator ?? this.indicator,
  );

  @override
  SafeLinkColors lerp(SafeLinkColors? other, double t) {
    if (other == null) return this;
    return SafeLinkColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      neutralSoft: Color.lerp(neutralSoft, other.neutralSoft, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      cardShadow: BoxShadow.lerpList(cardShadow, other.cardShadow, t)!,
      indicator: Color.lerp(indicator, other.indicator, t)!,
    );
  }
}
