import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';

/// Icône bicolore : l'aplat ([SafeIcons.secondaryOf]) dans [accent] (à
/// défaut [color] pâli), puis le trait dans [color].
///
/// Une icône sans aplat connu (icône Material) est dessinée comme [Icon].
class DuoIcon extends StatelessWidget {
  const new(
    this.icon, {
    this.size,
    this.color,
    this.accent,
    this.semanticLabel,
    super.key,
  });

  final IconData icon;
  final double? size;

  /// Couleur du trait ; à défaut, celle de [IconTheme].
  final Color? color;

  /// Couleur de l'aplat ; à défaut, [color] à 20 %.
  final Color? accent;

  /// Texte lu par TalkBack ; sans lui, l'icône est décorative.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final ink = color ?? theme.color ?? const Color(0xFF081E33);
    final secondary = SafeIcons.secondaryOf[icon.codePoint];
    final primary = Icon(icon, size: size, color: ink);
    final drawn = secondary == null || icon.fontFamily != SafeIcons.fontFamily
        ? primary
        : Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                secondary,
                size: size,
                color: accent ?? ink.withValues(alpha: 0.2),
              ),
              primary,
            ],
          );
    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: drawn);
    return Semantics(
      label: label,
      image: true,
      child: ExcludeSemantics(child: drawn),
    );
  }
}
