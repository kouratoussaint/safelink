import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/results/permissions_view.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));

  test('autorisations sensibles en mots simples, les plus graves d’abord', () {
    final (:sensitive, :ordinary) = sortPermissions(const [
      'android.permission.INTERNET',
      'android.permission.CAMERA',
      'android.permission.READ_SMS',
      'android.permission.RECEIVE_SMS',
      'android.permission.ACCESS_FINE_LOCATION',
      'android.permission.ACCESS_COARSE_LOCATION',
      'android.permission.POST_NOTIFICATIONS',
      'com.google.android.c2dm.permission.RECEIVE',
      'android.permission.SYSTEM_ALERT_WINDOW',
    ], l10n);
    expect(
      [for (final p in sensitive) p.label],
      [
        'Lire vos SMS, donc vos codes',
        'S’afficher par-dessus les autres applis',
        'Prendre des photos et des vidéos',
        'Savoir où vous êtes',
      ],
    );
    expect(ordinary, 3);
  });

  test('détail technique : la phrase, puis le nom Android', () {
    expect(
      permissionDetail('android.permission.RECORD_AUDIO', l10n),
      'Écouter avec le micro (RECORD_AUDIO)',
    );
    expect(permissionDetail('android.permission.INTERNET', l10n), 'INTERNET');
    expect(
      permissionDetail('com.example.permission.X', l10n),
      'com.example.permission.X',
    );
  });

  test('aucun nom Android dans les phrases montrées', () {
    for (final name in [
      'READ_SMS',
      'SEND_SMS',
      'CALL_PHONE',
      'READ_CONTACTS',
      'ACCESS_BACKGROUND_LOCATION',
      'RECORD_AUDIO',
      'READ_MEDIA_IMAGES',
      'MANAGE_EXTERNAL_STORAGE',
      'REQUEST_INSTALL_PACKAGES',
      'QUERY_ALL_PACKAGES',
      'BIND_ACCESSIBILITY_SERVICE',
    ]) {
      final plain = plainPermission('android.permission.$name', l10n)!;
      expect(plain.label, isNot(contains('_')), reason: name);
      expect(plain.label, isNot(contains(name)), reason: name);
    }
  });
}
