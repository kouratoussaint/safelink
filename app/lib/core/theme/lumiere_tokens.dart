import 'package:material_ui/material_ui.dart';

/// Jetons de la direction artistique « SafeLink Lumière — Console »,
/// validée par le porteur le 08/12/2026 (charte
/// https://claude.ai/artifact/1JqUPBSqK3kgdYcANgwFcE).
///
/// Ils complètent `SafeLinkColors` : surfaces, traits, encres, accent,
/// gravité (texte, point, fond, anneau), familles d'icônes, séries de
/// graphiques et ombres. La charte ne définit qu'un thème clair ; le
/// thème sombre en est une transposition provisoire.
@immutable
class LumiereTokens extends ThemeExtension<LumiereTokens> {
  const new({
    required this.background,
    required this.tile,
    required this.hollow,
    required this.neutralSoft,
    required this.track,
    required this.stroke,
    required this.separator,
    required this.strokeStrong,
    required this.fieldOutline,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.muted,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.mint,
    required this.accentPale,
    required this.danger,
    required this.dangerDot,
    required this.dangerSoft,
    required this.dangerRing,
    required this.attention,
    required this.attentionDot,
    required this.attentionSoft,
    required this.attentionRing,
    required this.amber,
    required this.amberSoft,
    required this.success,
    required this.successSoft,
    required this.info,
    required this.infoSoft,
    required this.violet,
    required this.violetSoft,
    required this.series,
    required this.tileShadow,
    required this.controlShadow,
    required this.floatingShadow,
  });

  /// Thème clair : valeurs de la charte.
  static const light = LumiereTokens(
    background: Color(0xFFF6F8FB),
    tile: Color(0xFFFFFFFF),
    hollow: Color(0xFFEAEEF4),
    neutralSoft: Color(0xFFF1F4F8),
    track: Color(0xFFEEF1F6),
    stroke: Color(0xFFE6EAF0),
    separator: Color(0xFFEDF0F5),
    strokeStrong: Color(0xFFC9D2DE),
    fieldOutline: Color(0xFF8592A5),
    ink: Color(0xFF0E1A2B),
    ink2: Color(0xFF33405A),
    ink3: Color(0xFF4A5568),
    muted: Color(0xFF5B6576),
    accent: Color(0xFF0F7A6C),
    accentStrong: Color(0xFF0B5E53),
    accentSoft: Color(0xFFDDF4EE),
    mint: Color(0xFFD5F3EC),
    accentPale: Color(0xFF9ED3C7),
    danger: Color(0xFFB42318),
    dangerDot: Color(0xFFD92D20),
    dangerSoft: Color(0xFFFDECEC),
    dangerRing: Color(0xFFF7B4AE),
    attention: Color(0xFF9A4A07),
    attentionDot: Color(0xFFE8890C),
    attentionSoft: Color(0xFFFEF3E2),
    attentionRing: Color(0xFFF8D19A),
    amber: Color(0xFFB45309),
    amberSoft: Color(0xFFFEF3E2),
    success: Color(0xFF17663D),
    successSoft: Color(0xFFE3F4EA),
    info: Color(0xFF1D5FA8),
    infoSoft: Color(0xFFE7F0FB),
    violet: Color(0xFF6D4BC4),
    violetSoft: Color(0xFFEFEAFB),
    series: [
      Color(0xFF257DE0),
      Color(0xFFF47230),
      Color(0xFF00B894),
      Color(0xFFF2A600),
      Color(0xFFEE7FAC),
      Color(0xFF6A4CE2),
    ],
    tileShadow: [
      BoxShadow(color: Color(0x0A0E1A2B), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F0E1A2B), blurRadius: 24, offset: Offset(0, 8)),
    ],
    controlShadow: [
      BoxShadow(color: Color(0x1F0E1A2B), blurRadius: 3, offset: Offset(0, 1)),
    ],
    floatingShadow: [
      BoxShadow(color: Color(0x0F0E1A2B), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F0E1A2B), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );

  /// Thème sombre « Lumière — Nuit » (proposition du Laboratoire) :
  /// marine neutre, tuiles éclaircies par niveaux, liseré clair à la place
  /// des ombres, couleurs de sens éclaircies (contraste ≥ 4,5:1 sur tuile).
  static const dark = LumiereTokens(
    background: Color(0xFF0B1220),
    tile: Color(0xFF152035),
    hollow: Color(0xFF050A13),
    neutralSoft: Color(0xFF1F2B42),
    track: Color(0xFF1F2B42),
    stroke: Color(0xFF26344D),
    separator: Color(0xFF1E2A40),
    strokeStrong: Color(0xFF56667F),
    fieldOutline: Color(0xFF7F8DA6),
    ink: Color(0xFFF1F5FA),
    ink2: Color(0xFFD5DEEA),
    ink3: Color(0xFFB4C0D0),
    muted: Color(0xFF97A6BA),
    accent: Color(0xFF2EC4AE),
    accentStrong: Color(0xFF6EE7D4),
    accentSoft: Color(0xFF113A37),
    mint: Color(0xFF123F3A),
    accentPale: Color(0xFF1F6F65),
    danger: Color(0xFFFF8A80),
    dangerDot: Color(0xFFFF6B5E),
    dangerSoft: Color(0xFF3A1619),
    dangerRing: Color(0xFF7A2A2E),
    attention: Color(0xFFFDB45C),
    attentionDot: Color(0xFFF59E0B),
    attentionSoft: Color(0xFF3A2810),
    attentionRing: Color(0xFF7A5418),
    amber: Color(0xFFFDB45C),
    amberSoft: Color(0xFF3A2810),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF0F3323),
    info: Color(0xFF7DB8FF),
    infoSoft: Color(0xFF122A4A),
    violet: Color(0xFFB9A4FF),
    violetSoft: Color(0xFF2A2252),
    series: [
      Color(0xFF5FA8F5),
      Color(0xFFFF9A62),
      Color(0xFF34D8B4),
      Color(0xFFFBC54A),
      Color(0xFFF5A3C7),
      Color(0xFF9D86F5),
    ],
    // Pas d'ombre visible sur fond sombre : un liseré clair d'un point
    // détache les tuiles et le choix actif des sélecteurs.
    tileShadow: [BoxShadow(color: Color(0x14FFFFFF), spreadRadius: 1)],
    controlShadow: [BoxShadow(color: Color(0x29FFFFFF), spreadRadius: 1)],
    floatingShadow: [BoxShadow(color: Color(0x1FFFFFFF), spreadRadius: 1)],
  );

  /// Fond de tous les écrans.
  final Color background;

  /// Tuiles, blocs groupés, barres.
  final Color tile;

  /// Fond d'un sélecteur segmenté.
  final Color hollow;

  /// Pastilles neutres (tendances, compteurs, étiquettes).
  final Color neutralSoft;

  /// Fond des barres de graphique et des jauges.
  final Color track;

  /// Bordure d'un bouton bordé, d'un champ.
  final Color stroke;

  /// Séparateur entre deux lignes d'un bloc groupé.
  final Color separator;

  /// Pointillés d'un encadré d'invitation.
  final Color strokeStrong;

  /// Bordure d'un champ ou d'une case (3:1 sur blanc).
  final Color fieldOutline;

  /// Texte principal, chiffres, titres.
  final Color ink;

  /// Texte secondaire fort.
  final Color ink2;

  /// Libellés d'onglets et de filtres inactifs.
  final Color ink3;

  /// Texte d'appoint : descriptions, heures.
  final Color muted;

  /// Turquoise SafeLink : bouton principal, donnée mise en avant.
  final Color accent;

  /// Texte et icône turquoise sur fond menthe.
  final Color accentStrong;

  /// Pastille d'information positive.
  final Color accentSoft;

  /// Pastille de l'onglet actif.
  final Color mint;

  /// Barres de graphique non mises en avant.
  final Color accentPale;

  /// Gravité « Danger » : texte, point, fond, anneau.
  final Color danger;
  final Color dangerDot;
  final Color dangerSoft;
  final Color dangerRing;

  /// Gravité « Attention » : texte, point, fond, anneau.
  final Color attention;
  final Color attentionDot;
  final Color attentionSoft;
  final Color attentionRing;

  /// Familles d'icônes : en attente, succès, information, « Reçu aussi ».
  final Color amber;
  final Color amberSoft;
  final Color success;
  final Color successSoft;
  final Color info;
  final Color infoSoft;
  final Color violet;
  final Color violetSoft;

  /// Séries des graphiques, dans l'ordre (jamais recyclées).
  final List<Color> series;

  /// Ombre de toute surface blanche.
  final List<BoxShadow> tileShadow;

  /// Ombre du choix actif d'un sélecteur.
  final List<BoxShadow> controlShadow;

  /// Ombre des boutons ronds de l'en-tête.
  final List<BoxShadow> floatingShadow;

  /// Jetons du thème courant.
  static LumiereTokens of(BuildContext context) =>
      Theme.of(context).extension<LumiereTokens>() ?? light;

  @override
  LumiereTokens copyWith() => this;

  @override
  LumiereTokens lerp(LumiereTokens? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// Espaces et rayons de la charte.
abstract final class LumiereSpace {
  /// Marge d'écran.
  static const screen = 20.0;

  /// Écart entre deux tuiles.
  static const gap = 12.0;

  /// Marge intérieure d'une tuile.
  static const inner = 16.0;

  /// Avant un titre de section.
  static const section = 28.0;

  /// Rayons : pastille, icône, contrôle (boutons, images), tuile.
  static const radiusPill = 8.0;
  static const radiusIcon = 12.0;
  static const radiusControl = 16.0;
  static const radiusTile = 24.0;

  /// Cible tactile minimale.
  static const target = 44.0;
}

/// Styles de texte de la charte (Plus Jakarta Sans, jamais en Regular).
abstract final class LumiereType {
  static TextStyle _s(
    BuildContext context,
    double size,
    double height,
    FontWeight weight, {
    double spacing = 0,
    Color? color,
  }) => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: size,
    height: height / size,
    fontWeight: weight,
    letterSpacing: spacing,
    color: color ?? LumiereTokens.of(context).ink,
  );

  /// Titre d'un écran principal (32/800).
  static TextStyle screen(BuildContext c) =>
      _s(c, 32, 38, FontWeight.w800, spacing: -0.64);

  /// Titre d'un onglet de la console (30/800).
  static TextStyle consoleScreen(BuildContext c) =>
      _s(c, 30, 35, FontWeight.w800, spacing: -0.6);

  /// Titre de section (18/800).
  static TextStyle section(BuildContext c) => _s(c, 18, 22, FontWeight.w800);

  /// Titre de carte ou de ligne (15/700).
  static TextStyle card(BuildContext c) => _s(c, 15, 19.5, FontWeight.w700);

  /// Chiffre principal d'une grande tuile (36/800).
  static TextStyle heroNumber(BuildContext c) =>
      _s(c, 36, 36, FontWeight.w800, spacing: -0.72);

  /// Chiffre d'une tuile (28/800).
  static TextStyle number(BuildContext c) => _s(c, 28, 31, FontWeight.w800);

  /// Texte courant (14/500).
  static TextStyle body(BuildContext c, {Color? color}) =>
      _s(c, 14, 20, FontWeight.w500, color: color);

  /// Petit texte (13/500), atténué par défaut.
  static TextStyle small(BuildContext c, {Color? color}) =>
      _s(c, 13, 18, FontWeight.w500, color: color ?? LumiereTokens.of(c).muted);

  /// Méta : heures, compteurs (12/600), atténué par défaut.
  static TextStyle meta(BuildContext c, {Color? color}) =>
      _s(c, 12, 16, FontWeight.w600, color: color ?? LumiereTokens.of(c).muted);

  /// Surtitre en capitales espacées (11/800).
  static TextStyle overline(BuildContext c, {Color? color}) => _s(
    c,
    11,
    14,
    FontWeight.w800,
    spacing: 0.66,
    color: color ?? LumiereTokens.of(c).muted,
  );

  /// Texte de bouton (15/700).
  static TextStyle button(BuildContext c, {Color? color}) =>
      _s(c, 15, 20, FontWeight.w700, color: color);
}
