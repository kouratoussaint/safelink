import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Chargement en squelettes (maquettes du 10/12/2026) : formes grises qui
/// brillent doucement à la place de la roue. Immobiles quand « Réduire les
/// animations » est activé. TalkBack lit « Chargement… ».
class SkeletonList extends StatefulWidget {
  const new({this.rows = 4, this.chips = false, super.key});

  /// Nombre de lignes dessinées.
  final int rows;

  /// Ajoute une rangée de pastilles (filtres) au-dessus.
  final bool chips;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final base = t.track;
    final shine = Color.alphaBlend(Colors.white.withValues(alpha: 0.55), base);
    Widget bone({required double height, double? width, double radius = 8}) =>
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final x = _controller.value * 3 - 1.5;
            return Container(
              width: width,
              height: height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: LinearGradient(
                  begin: Alignment(x - 1, 0),
                  end: Alignment(x + 1, 0),
                  colors: [base, shine, base],
                ),
              ),
            );
          },
        );
    Widget row() => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bone(width: 48, height: 48, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bone(width: c.maxWidth * 0.7, height: 14),
                  const SizedBox(height: 8),
                  bone(width: c.maxWidth * 0.9, height: 12),
                  const SizedBox(height: 8),
                  bone(width: c.maxWidth * 0.4, height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      label: AppLocalizations.of(context).loadingLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.chips) ...[
              Row(
                children: [
                  bone(width: 80, height: 36, radius: 999),
                  const SizedBox(width: 8),
                  bone(width: 70, height: 36, radius: 999),
                  const SizedBox(width: 8),
                  bone(width: 90, height: 36, radius: 999),
                ],
              ),
              const SizedBox(height: 12),
            ],
            LumiereTile(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < widget.rows; i++) ...[
                    if (i > 0) Divider(height: 1, color: t.separator),
                    row(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
