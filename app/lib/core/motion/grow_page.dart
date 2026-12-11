import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/motion/appear.dart';

/// Fiche qui s'agrandit depuis la carte touchée (alerte, élément de
/// l'Historique ; lot E des recommandations du 10/12/2026) : elle apparaît
/// en grandissant légèrement depuis le centre, en fondu. Sans effet avec
/// « Réduire les animations ».
Page<void> growPage(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 320),
  reverseTransitionDuration: const Duration(milliseconds: 240),
  transitionsBuilder: (context, animation, secondary, child) {
    if (reduceMotion(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.9, end: 1).animate(curved),
        child: child,
      ),
    );
  },
);
