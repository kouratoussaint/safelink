import 'dart:async';

import 'package:safelink/features/apps/apps_scan.dart';

/// Android simulé pour « Mes applis » : jamais de vraie liste d'applis
/// dans les tests.
class FakeAppsPlatform implements AppsPlatform {
  new({this.inventory = const AppsInventory(apps: [], systemApps: 0)});

  /// Ce que rend la liste ; `null` : Android refuse.
  AppsInventory? inventory;

  /// Nombre de listes demandées.
  int scans = 0;

  /// Réponse retenue : tant qu'elle n'est pas complétée, Android « lit »
  /// encore les applis.
  Completer<AppsInventory?>? pending;

  /// Réglages ouverts, dans l'ordre (`app:<id>`, `accessibility`,
  /// `security`).
  final opened = <String>[];

  @override
  Future<AppsInventory?> scan() async {
    scans++;
    if (pending case final waiting?) return await waiting.future;
    return inventory;
  }

  @override
  Future<bool> openApp(String packageName) async {
    opened.add('app:$packageName');
    return true;
  }

  @override
  Future<bool> openAccessibility() async {
    opened.add('accessibility');
    return true;
  }

  @override
  Future<bool> openSecurity() async {
    opened.add('security');
    return true;
  }
}
