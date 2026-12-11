import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/motion/appear.dart';

/// Petit éclat autour de [child] à son arrivée (nouveau badge, nouveau
/// niveau ; lot E des recommandations du 10/12/2026) : le pictogramme
/// grossit puis se pose, des points jaillissent et s'effacent. Rien ne
/// bouge avec « Réduire les animations ».
class Sparkle extends StatefulWidget {
  const new({required this.child, required this.color, super.key});

  final Widget child;
  final Color color;

  @override
  State<Sparkle> createState() => _SparkleState();
}

class _SparkleState extends State<Sparkle> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && !_controller.isCompleted) {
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
    final pop = _controller.drive(
      TweenSequence([
        TweenSequenceItem(
          tween: Tween<double>(
            begin: 0.7,
            end: 1.12,
          ).chain(CurveTween(curve: Curves.easeOut)),
          weight: 35,
        ),
        TweenSequenceItem(
          tween: Tween<double>(
            begin: 1.12,
            end: 1,
          ).chain(CurveTween(curve: Curves.easeInOut)),
          weight: 25,
        ),
        TweenSequenceItem(tween: ConstantTween<double>(1), weight: 40),
      ]),
    );
    return CustomPaint(
      foregroundPainter: _SparklePainter(
        progress: _controller,
        color: widget.color,
      ),
      child: ScaleTransition(scale: pop, child: widget.child),
    );
  }
}

class _SparklePainter extends CustomPainter {
  new({required this.progress, required this.color}) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOut.transform(
      ((progress.value - 0.15) / 0.85).clamp(0, 1),
    );
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero);
    final base = size.shortestSide / 2;
    final paint = Paint()..color = color.withValues(alpha: 1 - t);
    for (var i = 0; i < 10; i++) {
      final angle = i * math.pi * 2 / 10 + (i.isEven ? 0 : 0.2);
      final distance = base * (0.9 + 0.7 * t) * (i.isEven ? 1 : 0.8);
      final dot = center + Offset(math.cos(angle), math.sin(angle)) * distance;
      canvas.drawCircle(dot, (i.isEven ? 4 : 3) * (1 - t * 0.6), paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.color != color;
}
