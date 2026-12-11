import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/motion/appear.dart';

/// Chiffre qui monte de 0 jusqu'à sa valeur à son arrivée à l'écran
/// (lot E des recommandations du 10/12/2026). Un texte qui n'est pas un
/// nombre entier (« 3 h », « 12 % ») s'affiche tel quel ; avec « Réduire
/// les animations », la valeur s'affiche d'emblée. TalkBack lit toujours la
/// valeur finale.
class CountUpText extends StatelessWidget {
  const new(this.text, {this.style, this.textAlign, super.key});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  static final _integer = RegExp(r'^\d{1,9}$');

  @override
  Widget build(BuildContext context) {
    if (!_integer.hasMatch(text) || reduceMotion(context)) {
      return Text(text, style: style, textAlign: textAlign);
    }
    final value = int.parse(text);
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.toDouble()),
          duration: Duration(milliseconds: value == 0 ? 0 : 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) =>
              Text('${v.round()}', style: style, textAlign: textAlign),
        ),
      ),
    );
  }
}
