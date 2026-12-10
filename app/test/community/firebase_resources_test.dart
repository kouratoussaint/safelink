import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/community/push_alerts.dart';

// Les ressources Android de Firebase (démarrage de Firebase appli fermée,
// pour que les alertes s'affichent dans la barre de notifications) doivent
// reprendre les valeurs du projet utilisées par l'appli.
void main() {
  test("res/values/firebase.xml reprend le projet Firebase de l'appli", () {
    final xml = File('android/app/src/main/res/values/firebase.xml')
        .readAsStringSync();
    String value(String name) =>
        RegExp('<string name="$name"[^>]*>([^<]+)</string>')
            .firstMatch(xml)![1]!;
    expect(value('google_app_id'), firebaseDefaults.appId);
    expect(value('google_api_key'), firebaseDefaults.apiKey);
    expect(value('gcm_defaultSenderId'), firebaseDefaults.senderId);
    expect(value('project_id'), firebaseDefaults.projectId);
  });

  test('les ressources lues par leur nom sont gardées en release', () {
    final keep = File('android/app/src/main/res/raw/keep_firebase.xml')
        .readAsStringSync();
    for (final name in [
      '@string/google_app_id',
      '@string/google_api_key',
      '@string/gcm_defaultSenderId',
      '@string/project_id',
      '@drawable/ic_tile',
    ]) {
      expect(keep, contains(name));
    }
  });

  test('SafeLink Dév : sa propre appli Firebase, partout la même', () {
    final dev = File('android/app/src/dev/res/values/dev.xml')
        .readAsStringSync();
    final appId = RegExp('<string name="google_app_id"[^>]*>([^<]+)</string>')
        .firstMatch(dev)![1]!;
    expect(appId, isNot(firebaseDefaults.appId));
    expect(appId, startsWith('1:${firebaseDefaults.senderId}:android:'));
    // Le code Dart reçoit le même identifiant (dev-apk.yml).
    final workflow = File('../.github/workflows/dev-apk.yml')
        .readAsStringSync();
    expect(workflow, contains('--dart-define=SAFELINK_FIREBASE_APP_ID=$appId'));
    expect(workflow, contains('SAFELINK_APP_VARIANT: dev'));
  });
}
