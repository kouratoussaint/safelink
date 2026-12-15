import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show
        TargetPlatform,
        defaultTargetPlatform,
        immutable,
        kIsWeb,
        visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/community/community_api.dart';

// Notifications des alertes de la communauté (ADR 0031, choix du porteur :
// envoi instantané par Firebase Cloud Messaging). Le téléphone s'abonne au
// sujet « alertes » : le serveur n'envoie qu'un message par sujet, il ne
// connaît ni la liste des téléphones ni leurs identifiants. Activées par
// défaut, avec un réglage pour les couper (désabonnement). Android, et
// iPhone une fois son appli Firebase et la clé APNs en place (lot i2) ; pas
// sur Mac.

// Valeurs publiques du projet Firebase « safelink-50267 » (elles figurent
// dans chaque APK ; la clé est à restreindre à l'appli Android).
const _apiKey = String.fromEnvironment(
  'SAFELINK_FIREBASE_API_KEY',
  defaultValue: _defaultApiKey,
);
const _appId = String.fromEnvironment(
  'SAFELINK_FIREBASE_APP_ID',
  defaultValue: _defaultAppId,
);
const _senderId = String.fromEnvironment(
  'SAFELINK_FIREBASE_SENDER_ID',
  defaultValue: _defaultSenderId,
);
const _projectId = String.fromEnvironment(
  'SAFELINK_FIREBASE_PROJECT_ID',
  defaultValue: _defaultProjectId,
);

// Appli iPhone du même projet Firebase (lot i2) : identifiant et clé de
// GoogleService-Info.plist (publics). Vides : pas de notifications sur
// iPhone. Il faut aussi la clé APNs d'Apple déposée dans Firebase.
const _iosAppId = String.fromEnvironment('SAFELINK_FIREBASE_IOS_APP_ID');
const _iosApiKey = String.fromEnvironment('SAFELINK_FIREBASE_IOS_API_KEY');

bool get _iphone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Vrai si cette version connaît l'appli iPhone du projet Firebase.
bool get iosPushConfigured =>
    _iosAppId.isNotEmpty && _iosApiKey.isNotEmpty && _senderId.isNotEmpty;

// Identifiants publics du projet Firebase « SafeLink » (ils figurent dans
// chaque appli installée), renseignés une fois le projet créé.
@visibleForTesting
const ({String apiKey, String appId, String senderId, String projectId})
firebaseDefaults = (
  apiKey: _defaultApiKey,
  appId: _defaultAppId,
  senderId: _defaultSenderId,
  projectId: _defaultProjectId,
);

const _defaultApiKey = 'AIzaSyAxDMyeNWWPpsH5WwFNlUETWpnuDTe33ig';
const _defaultAppId = '1:259529535055:android:9c8ea9ab5f0d44d876843a';
const _defaultSenderId = '259529535055';
const _defaultProjectId = 'safelink-50267';

/// Sujet auquel tous les téléphones s'abonnent.
const alertsTopic = 'alertes';

/// Vrai si cette version connaît le projet Firebase.
bool get pushConfigured =>
    _apiKey.isNotEmpty &&
    _appId.isNotEmpty &&
    _senderId.isNotEmpty &&
    _projectId.isNotEmpty;

/// Notification reçue ou touchée.
@immutable
final class PushEvent {
  /// Crée l'évènement.
  const new({
    required this.opened,
    this.title,
    this.body,
    this.type = 'alerte',
  });

  /// Vrai si la personne a touché la notification (l'appli s'ouvre).
  final bool opened;
  final String? title;
  final String? body;

  /// « alerte » (alerte de la communauté) ou « points » (« Bravo » : un
  /// signalement du compte est validé).
  final String type;
}

/// Sujet propre à un compte (« Bravo »), comme dans `accountTopic` côté
/// serveur.
String accountTopic(String userId) => 'compte-$userId';

/// Accès aux notifications du système ; remplacé dans les tests.
abstract interface class PushPlatform {
  /// Prépare les notifications ; abonne au sujet si [enabled].
  Future<void> start({required bool enabled});

  /// Abonne ou désabonne.
  Future<void> setEnabled(bool enabled);

  /// Notifications reçues l'appli ouverte, ou touchées.
  Stream<PushEvent> get events;

  /// Notification qui a lancé l'appli, s'il y en a une.
  Future<PushEvent?> initialEvent();

  /// Abonne aux « Bravo » du compte [userId] (et désabonne de ceux de
  /// [previous]) ; `null` : plus de compte.
  Future<void> follow(String? userId, {String? previous});
}

/// Rien : version sans Firebase, Mac, tests.
final class NoPushPlatform implements PushPlatform {
  const new();

  @override
  Future<void> start({required bool enabled}) async {}

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Stream<PushEvent> get events => const Stream.empty();

  @override
  Future<PushEvent?> initialEvent() async => null;

  @override
  Future<void> follow(String? userId, {String? previous}) async {}
}

/// Firebase Cloud Messaging.
final class FirebasePushPlatform implements PushPlatform {
  new();

  bool _ready = false;
  final _events = StreamController<PushEvent>.broadcast();

  Future<bool> _init() async {
    if (_ready) return true;
    try {
      // Android démarre déjà Firebase avec les mêmes valeurs
      // (res/values/firebase.xml), pour les notifications appli fermée ;
      // s'il refuse ces options (valeurs différentes passées à la
      // compilation), on garde celui d'Android.
      try {
        await Firebase.initializeApp(
          options: _iphone
              ? const FirebaseOptions(
                  apiKey: _iosApiKey,
                  appId: _iosAppId,
                  messagingSenderId: _senderId,
                  projectId: _projectId,
                  iosBundleId: 'com.fasosoft.safelink',
                )
              : const FirebaseOptions(
                  apiKey: _apiKey,
                  appId: _appId,
                  messagingSenderId: _senderId,
                  projectId: _projectId,
                ),
        );
      } on FirebaseException catch (e) {
        if (e.code != 'duplicate-app') rethrow;
        Firebase.app();
      }
      FirebaseMessaging.onMessage.listen(
        (m) => _events.add(_event(m, opened: false)),
      );
      FirebaseMessaging.onMessageOpenedApp.listen(
        (m) => _events.add(_event(m, opened: true)),
      );
      _ready = true;
    } on Object {
      _ready = false;
    }
    return _ready;
  }

  /// iPhone : Firebase n'abonne à un sujet qu'une fois le jeton d'Apple
  /// (APNs) reçu, quelques instants après l'autorisation.
  static Future<void> _apnsReady(FirebaseMessaging messaging) async {
    if (!_iphone) return;
    for (var i = 0; i < 10; i++) {
      if (await messaging.getAPNSToken() != null) return;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  static PushEvent _event(RemoteMessage m, {required bool opened}) => PushEvent(
    opened: opened,
    title: m.notification?.title,
    body: m.notification?.body,
    type: m.data['type'] as String? ?? 'alerte',
  );

  @override
  Future<void> follow(String? userId, {String? previous}) async {
    if (!await _init()) return;
    final messaging = FirebaseMessaging.instance;
    try {
      if (previous != null && previous != userId) {
        await messaging.unsubscribeFromTopic(accountTopic(previous));
      }
      if (userId != null) {
        await messaging.requestPermission();
        await _apnsReady(messaging);
        await messaging.subscribeToTopic(accountTopic(userId));
      }
    } on Object {
      // Réessayé au prochain lancement.
    }
  }

  @override
  Future<void> start({required bool enabled}) async {
    if (!await _init()) return;
    await setEnabled(enabled);
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (!await _init()) return;
    final messaging = FirebaseMessaging.instance;
    try {
      if (enabled) {
        // Android 13 et plus, iPhone : autorisation demandée une fois.
        await messaging.requestPermission();
        await _apnsReady(messaging);
        await messaging.subscribeToTopic(alertsTopic);
      } else {
        await messaging.unsubscribeFromTopic(alertsTopic);
      }
    } on Object {
      // Pas de connexion ou services Google absents : on réessaiera au
      // prochain lancement.
    }
  }

  @override
  Stream<PushEvent> get events => _events.stream;

  @override
  Future<PushEvent?> initialEvent() async {
    if (!await _init()) return null;
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      return message == null ? null : _event(message, opened: true);
    } on Object {
      return null;
    }
  }
}

/// Vrai si cette version peut recevoir les alertes : Android, Firebase
/// renseigné, et serveur des alertes configuré (sans lui, il n'y a rien à
/// recevoir : ni abonnement, ni demande d'autorisation).
bool get pushSupported =>
    !kIsWeb &&
    communityConfigured &&
    ((defaultTargetPlatform == TargetPlatform.android && pushConfigured) ||
        (defaultTargetPlatform == TargetPlatform.iOS && iosPushConfigured));

/// Accès aux notifications.
final Provider<PushPlatform> pushPlatformProvider = Provider(
  (ref) => pushSupported ? FirebasePushPlatform() : const NoPushPlatform(),
);

/// Vrai si les alertes de la communauté sont proposées (réglage visible).
final Provider<bool> pushAvailableProvider = Provider((ref) => pushSupported);

/// Choix « Alertes de la communauté » : activé par défaut.
final NotifierProvider<PushChoiceController, bool> pushChoiceProvider =
    NotifierProvider(PushChoiceController.new);

/// Lit et enregistre le choix, et abonne ou désabonne le téléphone.
class PushChoiceController extends Notifier<bool> {
  static const _key = 'community_alerts';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  /// Active ou coupe les alertes.
  Future<void> set(bool enabled) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(_key, enabled);
    await ref.read(pushPlatformProvider).setEnabled(enabled);
  }
}
