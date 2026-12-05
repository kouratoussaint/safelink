import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/share/shortcuts.dart';

// Rappel mensuel « Vérifier mes applis » : au choix de l'utilisateur,
// désactivé par défaut. Android montre une notification tous les 30 jours ;
// la toucher ouvre « Mes applis ». Rien n'est lu ni envoyé en arrière-plan.

/// Programmation du rappel sur Android.
abstract interface class AppsReminderPlatform {
  /// Programme le rappel ; `false` en cas d'échec.
  Future<bool> schedule();

  /// Arrête le rappel.
  Future<void> cancel();
}

/// Canal `com.fasosoft.safelink/rappel` vers AppsReminder.kt.
final class PlatformAppsReminder implements AppsReminderPlatform {
  const new();

  /// Nom du canal.
  static const name = 'com.fasosoft.safelink/rappel';
  static const _channel = MethodChannel(name);

  @override
  Future<bool> schedule() async {
    try {
      return await _channel.invokeMethod<bool>('schedule') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<bool>('cancel');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }
}

/// Plateforme utilisée ; remplacée dans les tests.
final Provider<AppsReminderPlatform> appsReminderPlatformProvider = Provider(
  (ref) => const PlatformAppsReminder(),
);

/// Vrai si l'utilisateur veut le rappel mensuel (désactivé par défaut).
final NotifierProvider<AppsReminderController, bool> appsReminderProvider =
    NotifierProvider(AppsReminderController.new);

/// Choix de l'utilisateur, et programmation côté Android.
class AppsReminderController extends Notifier<bool> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'apps_reminder_v1';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? false;

  /// Active le rappel ; `false` si Android refuse les notifications.
  Future<bool> enable() async {
    if (!await ref.read(shortcutsProvider).requestNotifications()) {
      return false;
    }
    await ref.read(sharedPreferencesProvider).setBool(storageKey, true);
    state = true;
    await ref.read(appsReminderPlatformProvider).schedule();
    return true;
  }

  /// Arrête le rappel.
  Future<void> disable() async {
    await ref.read(sharedPreferencesProvider).setBool(storageKey, false);
    state = false;
    await ref.read(appsReminderPlatformProvider).cancel();
  }
}
