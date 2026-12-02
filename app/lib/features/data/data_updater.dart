import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/tips/scam_alerts.dart';
import 'package:safelink/features/tips/scam_notifications.dart';
import 'package:safelink/features/update/update_controller.dart';

/// Cherche une mise à jour des données de référence au lancement, quand
/// l'appli revient au premier plan et quand la vérification en ligne est
/// activée ; au plus une fois par jour (ReferenceDataController). Garde
/// aussi les notifications des arnaques du moment en accord avec les
/// réglages, et y marque comme vues celles montrées dans l'appli. Cherche
/// enfin une nouvelle version de SafeLink, au plus une fois par jour
/// (ADR 0023).
class DataUpdater extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<DataUpdater> createState() => _DataUpdaterState();
}

class _DataUpdaterState extends ConsumerState<DataUpdater> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
      _syncNotifications();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    unawaited(ref.read(referenceDataProvider.notifier).refreshIfDue());
    final updates = ref.read(updateControllerProvider.notifier);
    unawaited(updates.resumed());
    unawaited(updates.checkIfDue());
  }

  void _syncNotifications() {
    if (!mounted) return;
    unawaited(ref.read(scamNotificationsProvider.notifier).sync());
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(onlineChoiceProvider, (previous, next) {
        if (next == OnlineChoice.enabled) _refresh();
        _syncNotifications();
      })
      ..listen(scamAlertsProvider, (previous, next) {
        unawaited(
          ref.read(scamNotificationsProvider.notifier).markVisibleSeen(),
        );
      });
    return widget.child;
  }
}
