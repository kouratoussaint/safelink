import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/share/shortcuts.dart';
import 'package:safelink/features/tips/scam_alerts.dart';

// Notifications des nouvelles « Arnaques du moment » (issue #79) : au choix
// de l'utilisateur, désactivées par défaut. Android vérifie une fois par
// jour le fichier de données signé (ADR 0019) et prévient seulement pour
// une arnaque que l'utilisateur n'a pas encore vue dans l'appli.

/// APK des tests sur émulateur : la vérification part aussi tout de suite,
/// sans arnaque déjà vue, pour qu'une notification apparaisse.
const _e2e = bool.fromEnvironment('SAFELINK_E2E');

/// Vérification en arrière-plan sur Android.
abstract interface class ScamAlertsPlatform {
  /// Active la vérification quotidienne ; [seen] ne sera jamais notifiée.
  Future<bool> schedule({
    required String publicKey,
    required Uri url,
    required List<String> seen,
    required bool runNow,
  });

  /// Arrête la vérification.
  Future<void> cancel();

  /// Arnaques vues dans l'appli : elles ne seront pas notifiées.
  Future<void> markSeen(List<String> ids);
}

/// Canal `com.fasosoft.safelink/arnaques` vers ScamAlerts.kt.
final class PlatformScamAlerts implements ScamAlertsPlatform {
  const new();

  static const name = 'com.fasosoft.safelink/arnaques';
  static const _channel = MethodChannel(name);

  @override
  Future<bool> schedule({
    required String publicKey,
    required Uri url,
    required List<String> seen,
    required bool runNow,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('schedule', {
            'publicKey': publicKey,
            'url': url.toString(),
            'seen': seen,
            'runNow': runNow,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> cancel() => _call('cancel', null);

  @override
  Future<void> markSeen(List<String> ids) => _call('markSeen', {'ids': ids});

  Future<void> _call(String method, Object? arguments) async {
    try {
      await _channel.invokeMethod<bool>(method, arguments);
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }
}

/// Plateforme utilisée ; remplacée dans les tests.
final Provider<ScamAlertsPlatform> scamAlertsPlatformProvider = Provider(
  (ref) => const PlatformScamAlerts(),
);

/// Vrai si l'utilisateur veut être prévenu (désactivé par défaut).
final NotifierProvider<ScamNotificationsController, bool>
scamNotificationsProvider = NotifierProvider(ScamNotificationsController.new);

/// Choix de l'utilisateur, et mise en place côté Android.
class ScamNotificationsController extends Notifier<bool> {
  static const storageKey = 'scam_alert_notifications';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? false;

  /// Vrai si la vérification peut tourner : clé du projet présente et
  /// vérification en ligne acceptée.
  bool get available =>
      ref.read(dataPublicKeyProvider).isNotEmpty &&
      ref.read(onlineChoiceProvider) == OnlineChoice.enabled;

  /// Active les notifications ; `false` si Android les refuse.
  Future<bool> enable() async {
    if (!await ref.read(shortcutsProvider).requestNotifications()) {
      return false;
    }
    await ref.read(sharedPreferencesProvider).setBool(storageKey, true);
    state = true;
    await sync();
    return true;
  }

  /// Désactive les notifications.
  Future<void> disable() async {
    await ref.read(sharedPreferencesProvider).setBool(storageKey, false);
    state = false;
    await ref.read(scamAlertsPlatformProvider).cancel();
  }

  /// Met Android en accord avec le choix : vérification programmée si les
  /// notifications sont voulues et possibles, arrêtée sinon.
  Future<void> sync() async {
    final platform = ref.read(scamAlertsPlatformProvider);
    if (!state || !available) {
      await platform.cancel();
      return;
    }
    await platform.schedule(
      publicKey: ref.read(dataPublicKeyProvider),
      url: dataBundleUrl,
      seen: _e2e ? const [] : _visibleIds(),
      runNow: _e2e,
    );
  }

  /// Arnaques montrées dans l'appli, à ne pas notifier ensuite.
  Future<void> markVisibleSeen() async {
    if (!state || _e2e) return;
    final ids = _visibleIds();
    if (ids.isNotEmpty) {
      await ref.read(scamAlertsPlatformProvider).markSeen(ids);
    }
  }

  List<String> _visibleIds() => [
    for (final alert in ref.read(scamAlertsProvider)) alert.id,
  ];
}
