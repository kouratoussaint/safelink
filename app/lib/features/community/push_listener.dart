import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/push_alerts.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Démarre les alertes de la communauté et ouvre la liste des alertes
/// quand une notification est touchée. Placé autour des onglets : rien ne
/// se passe avant la fin de la présentation (l'autorisation des
/// notifications est demandée après).
class PushListener extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  StreamSubscription<PushEvent>? _events;

  @override
  void initState() {
    super.initState();
    final platform = ref.read(pushPlatformProvider);
    _events = platform.events.listen(_onEvent);
    unawaited(_start(platform));
  }

  Future<void> _start(PushPlatform platform) async {
    await platform.start(enabled: ref.read(pushChoiceProvider));
    final initial = await platform.initialEvent();
    if (initial != null) _onEvent(initial);
  }

  void _onEvent(PushEvent event) {
    if (!mounted) return;
    ref.invalidate(communityAlertsProvider);
    if (event.opened) {
      GoRouter.of(context).go(AppRoutes.communityAlerts);
      return;
    }
    // L'appli est ouverte : le système n'affiche pas la notification, un
    // bandeau la remplace.
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(event.title ?? l10n.alertsTitle),
          action: SnackBarAction(
            label: l10n.alertsSee,
            onPressed: () => GoRouter.of(context).go(AppRoutes.communityAlerts),
          ),
        ),
      );
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
