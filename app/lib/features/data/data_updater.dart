import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/online/online_controller.dart';

/// Cherche une mise à jour des données de référence au lancement, quand
/// l'appli revient au premier plan et quand la vérification en ligne est
/// activée ; au plus une fois par jour (ReferenceDataController).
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    unawaited(ref.read(referenceDataProvider.notifier).refreshIfDue());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(onlineChoiceProvider, (previous, next) {
      if (next == OnlineChoice.enabled) _refresh();
    });
    return widget.child;
  }
}
