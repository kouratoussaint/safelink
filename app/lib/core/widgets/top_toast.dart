import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Messages brefs (« toasts ») en haut de l'écran, dans toute l'appli
/// (choix du porteur du 09/12/2026) : ils ne cachent plus les boutons du
/// bas ni la barre de navigation.
///
/// Même usage que `ScaffoldMessenger` : `Toaster.of(context)` (à garder
/// avant une attente), puis `showSnackBar(SnackBar(...))` ; le texte,
/// l'action et la durée du [SnackBar] sont repris. Un nouveau message
/// remplace celui qui est affiché.
abstract interface class Toaster {
  /// Montre le message de [snackBar] en haut de l'écran.
  void showSnackBar(SnackBar snackBar);

  /// Retire le message affiché.
  void hideCurrentSnackBar();

  /// Retire le message affiché (même effet, un seul message à la fois).
  void clearSnackBars();

  /// Le messager de l'appli ; sans [TopToastHost] (widget testé seul),
  /// celui du `Scaffold`, en bas.
  static Toaster of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ToasterScope>();
    return scope?.toaster ?? _ScaffoldToaster(ScaffoldMessenger.of(context));
  }
}

/// Repli : le messager du `Scaffold`.
class _ScaffoldToaster implements Toaster {
  new(this.messenger);

  final ScaffoldMessengerState messenger;

  @override
  void showSnackBar(SnackBar snackBar) => messenger.showSnackBar(snackBar);

  @override
  void hideCurrentSnackBar() => messenger.hideCurrentSnackBar();

  @override
  void clearSnackBars() => messenger.clearSnackBars();
}

class _ToasterScope extends InheritedWidget {
  const new({required this.toaster, required super.child});

  final Toaster toaster;

  @override
  bool updateShouldNotify(_ToasterScope oldWidget) =>
      toaster != oldWidget.toaster;
}

/// Accueille les messages en haut de l'écran, au-dessus de tout (pages,
/// boîtes de dialogue).
class TopToastHost extends StatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  State<TopToastHost> createState() => _TopToastHostState();
}

class _TopToastHostState extends State<TopToastHost>
    with SingleTickerProviderStateMixin
    implements Toaster {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 180),
  );
  SnackBar? _current;
  Timer? _timer;

  @override
  void showSnackBar(SnackBar snackBar) {
    _timer?.cancel();
    setState(() => _current = snackBar);
    _controller.forward(from: 0);
    // Comme un SnackBar : pas de disparition automatique pour qui navigue
    // au lecteur d'écran, sinon après la durée demandée.
    if (!MediaQuery.accessibleNavigationOf(context) ||
        snackBar.action == null) {
      _timer = Timer(snackBar.duration, hideCurrentSnackBar);
    }
  }

  @override
  void hideCurrentSnackBar() {
    _timer?.cancel();
    if (_current == null) return;
    unawaited(
      _controller.reverse().then((_) {
        if (mounted && _controller.isDismissed) setState(() => _current = null);
      }),
    );
  }

  @override
  void clearSnackBars() {
    _timer?.cancel();
    _controller.value = 0;
    if (_current != null) setState(() => _current = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    return _ToasterScope(
      toaster: this,
      child: Stack(
        children: [
          widget.child,
          if (current != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                // Sous la barre du haut : le bouton Retour et les actions
                // de l'écran restent touchables pendant le message.
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    12,
                    kToolbarHeight + 8,
                    12,
                    0,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: SlideTransition(
                        position:
                            Tween(
                              begin: const Offset(0, -1.2),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: _controller,
                                curve: Curves.easeOutCubic,
                              ),
                            ),
                        child: FadeTransition(
                          opacity: _controller,
                          child: _Toast(
                            snackBar: current,
                            onClose: hideCurrentSnackBar,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Le message : texte, action facultative. Seule l'action se touche :
/// le reste laisse passer les doigts vers l'écran dessous, pour ne rien
/// bloquer pendant les quelques secondes où il s'affiche.
class _Toast extends StatelessWidget {
  const new({required this.snackBar, required this.onClose});

  final SnackBar snackBar;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final snackTheme = theme.snackBarTheme;
    final background = snackTheme.backgroundColor ?? scheme.inverseSurface;
    final foreground = scheme.onInverseSurface;
    final action = snackBar.action;
    return Semantics(
      liveRegion: true,
      container: true,
      // Fond en forme physique : ni un `Material` opaque ni une
      // décoration n'absorbent les doigts ; seule l'action se touche.
      child: PhysicalShape(
        clipper: ShapeBorderClipper(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        color: background,
        elevation: 6,
        shadowColor: Colors.black45,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: IgnorePointer(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: DefaultTextStyle.merge(
                        style:
                            snackTheme.contentTextStyle ??
                            theme.textTheme.bodyMedium?.copyWith(
                              color: foreground,
                            ),
                        child: snackBar.content,
                      ),
                    ),
                  ),
                ),
                if (action != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor:
                          snackTheme.actionTextColor ?? scheme.inversePrimary,
                    ),
                    onPressed: () {
                      onClose();
                      action.onPressed();
                    },
                    child: Text(action.label),
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
