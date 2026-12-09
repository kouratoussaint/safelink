import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/theme/brand_palette.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';

/// Thèmes clair et sombre de SafeLink.
///
/// Les couleurs sont fixées à la main plutôt que dérivées d'une couleur
/// source, pour respecter la charte et des contrastes vérifiés par test.
abstract final class AppTheme {
  /// Police des titres (style « Lumière illustrée »).
  static const headingFont = 'PlusJakartaSans';

  /// Police du texte courant.
  static const bodyFont = 'PlusJakartaSans';

  /// Schéma de couleurs du thème clair.
  static const lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0F7A6C),
    onPrimary: BrandPalette.white,
    primaryContainer: Color(0xFFDDF4EE),
    onPrimaryContainer: Color(0xFF0B5E53),
    secondary: Color(0xFF1D5FA8),
    onSecondary: BrandPalette.white,
    secondaryContainer: Color(0xFFDDF4EE),
    onSecondaryContainer: Color(0xFF0B5E53),
    error: Color(0xFFB42318),
    onError: BrandPalette.white,
    errorContainer: Color(0xFFFDE2E2),
    onErrorContainer: Color(0xFF5F0B0B),
    surface: BrandPalette.white,
    onSurface: Color(0xFF0E1A2B),
    onSurfaceVariant: Color(0xFF5B6576),
    surfaceContainerLowest: BrandPalette.white,
    surfaceContainerLow: Color(0xFFF6F8FB),
    surfaceContainer: Color(0xFFF1F4F8),
    surfaceContainerHigh: Color(0xFFEEF1F6),
    surfaceContainerHighest: Color(0xFFEAEEF4),
    // « contour-champ » de la charte, foncé pour 3:1 sur tous les fonds.
    outline: Color(0xFF7D8A9D),
    outlineVariant: Color(0xFFE6EAF0),
    inverseSurface: BrandPalette.navy,
    onInverseSurface: BrandPalette.white,
    inversePrimary: BrandPalette.turquoise,
  );

  /// Schéma de couleurs du thème sombre, proche des maquettes.
  static const darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF2EC4AE),
    onPrimary: Color(0xFF0B1220),
    primaryContainer: Color(0xFF123F3A),
    onPrimaryContainer: Color(0xFFCFFAF3),
    secondary: BrandPalette.accentBlue,
    onSecondary: BrandPalette.navy,
    secondaryContainer: Color(0xFF123B5E),
    onSecondaryContainer: Color(0xFFDCEEFB),
    error: Color(0xFFFF8A80),
    onError: BrandPalette.navy,
    errorContainer: Color(0xFF5F1A1A),
    onErrorContainer: Color(0xFFFDE2E2),
    surface: Color(0xFF152035),
    onSurface: Color(0xFFF1F5FA),
    onSurfaceVariant: Color(0xFF97A6BA),
    surfaceContainerLowest: Color(0xFF0B1220),
    surfaceContainerLow: Color(0xFF111A2C),
    surfaceContainer: Color(0xFF152035),
    surfaceContainerHigh: Color(0xFF1F2B42),
    surfaceContainerHighest: Color(0xFF26344D),
    outline: Color(0xFF7F8DA6),
    outlineVariant: Color(0xFF26344D),
    inverseSurface: Color(0xFFE2E8F0),
    onInverseSurface: BrandPalette.navy,
    inversePrimary: Color(0xFF0F7A6C),
  );

  /// Thème clair.
  static ThemeData get light =>
      _build(lightScheme, SafeLinkColors.light, LumiereTokens.light);

  /// Thème sombre.
  static ThemeData get dark =>
      _build(darkScheme, SafeLinkColors.dark, LumiereTokens.dark);

  static ThemeData _build(
    ColorScheme scheme,
    SafeLinkColors colors,
    LumiereTokens tokens,
  ) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: bodyFont,
      extensions: [colors, tokens],
    );
    const heading = TextStyle(
      fontFamily: headingFont,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
    );
    final text = base.textTheme;
    final buttonText = text.titleMedium
        ?.merge(heading)
        .copyWith(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0);
    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    const fieldRadius = BorderRadius.all(Radius.circular(12));
    return base.copyWith(
      // Pas de transition « Retour prédictif » d'Android : avec les onglets
      // (une pile d'écrans par onglet) et les écrans ouverts par-dessus, le
      // geste Retour fermait aussi l'écran caché dessous (une partie de la
      // console et l'accueil de la console d'un coup). Le geste passe
      // désormais par le Retour ordinaire, qui ferme un seul écran.
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          ...base.pageTransitionsTheme.builders,
          TargetPlatform.android: const FadeForwardsPageTransitionsBuilder(),
        },
      ),
      scaffoldBackgroundColor: colors.canvas,
      dividerColor: colors.divider,
      textTheme: text.copyWith(
        displaySmall: text.displaySmall?.merge(heading),
        headlineLarge: text.headlineLarge?.merge(heading),
        headlineMedium: text.headlineMedium?.merge(heading),
        headlineSmall: text.headlineSmall?.merge(heading),
        titleLarge: text.titleLarge?.merge(heading),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        // Plus Jakarta Sans est fine en Regular : le texte courant passe en
        // Medium pour rester net en petite taille.
        bodyLarge: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        bodyMedium: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
        bodySmall: text.bodySmall?.copyWith(fontWeight: FontWeight.w500),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        labelMedium: text.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        labelSmall: text.labelSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.canvas,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge
            ?.merge(heading)
            .copyWith(color: scheme.onSurface, fontSize: 18),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: colors.divider, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          foregroundColor: scheme.onSurface,
          backgroundColor: tokens.tile,
          side: BorderSide(color: tokens.stroke, width: 1.5),
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.accentStrong,
          minimumSize: const Size(48, 48),
          shape: buttonShape,
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      // Formulaires (maquette « Retours du 09/12 ») : libellé toujours
      // visible en gras au-dessus du texte, champ de 52 points, aide et
      // compteur en petit sous le champ.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: text.bodyLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => (text.bodyLarge ?? const TextStyle()).copyWith(
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.error)
                ? scheme.error
                : states.contains(WidgetState.focused)
                ? scheme.primary
                : scheme.onSurface,
          ),
        ),
        helperStyle: text.bodySmall?.copyWith(color: colors.textSecondary),
        helperMaxLines: 3,
        errorMaxLines: 3,
        counterStyle: text.bodySmall?.copyWith(color: colors.textSecondary),
        contentPadding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        border: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: tokens.fieldOutline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: tokens.fieldOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        hintStyle: TextStyle(color: colors.textSecondary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.indicator,
        elevation: 0,
        height: 78,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : colors.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : colors.textSecondary,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        minVerticalPadding: 12,
        titleTextStyle: text.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: scheme.onSurface,
        ),
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: colors.textSecondary,
        ),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : scheme.outline,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          // Charte : fond « creux », choix actif en tuile blanche.
          backgroundColor: tokens.hollow,
          foregroundColor: tokens.ink3,
          selectedBackgroundColor: tokens.tile,
          selectedForegroundColor: tokens.ink,
          side: BorderSide(color: tokens.hollow, width: 3),
          minimumSize: const Size(0, 44),
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
