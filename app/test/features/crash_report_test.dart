import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/feedback/crash_report.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _nbsp = ' ';
const _contact = 'contact@exemple.bf';

String _dartRecord() => CrashRecord(
  at: DateTime(2026, 12, 11, 1, 45),
  origin: CrashOrigin.dart,
  type: 'StateError',
  message: maskCrashText(
    'Bad state: lien https://orange-gain.xyz/retrait au 70 12 34 56',
  ),
  stack: const ['#0 AlertDetailScreen.build (package:safelink/x.dart:12:3)'],
  screen: '/alertes/:id',
).toJson();

String _androidRecord() => jsonEncode({
  'at': DateTime(2026, 12, 11, 1, 40).millisecondsSinceEpoch,
  'origin': 'android',
  'type': 'java.lang.IllegalStateException',
  'cause': 'java.io.IOException',
  'message': "Impossible de lire 'Félicitations, envoyez votre code'",
  'stack': ['com.fasosoft.safelink.CaptureReader.read(CaptureReader.kt:88)'],
  'model': 'TECNO KI5',
});

void main() {
  test('arrêt de l’iPhone (MetricKit) : lu comme un arrêt du système', () {
    final record = CrashRecord.fromJson(
      jsonEncode({
        'at': DateTime(2026, 12, 15, 8).millisecondsSinceEpoch,
        'origin': 'ios',
        'type': 'EXC 1',
        'cause': 'signal 11',
        'message': 'Namespace SIGNAL',
        'stack': ['Runner +1234', 'Flutter +5678'],
        'model': 'iPhone14,5',
      }),
    )!;
    expect(record.origin, CrashOrigin.android);
    expect(record.type, 'EXC 1 (signal 11)');
    expect(record.stack, ['Runner +1234', 'Flutter +5678']);
    expect(record.model, 'iPhone14,5');
  });

  group('masquage', () {
    test('rien de ce que l’utilisateur a vérifié', () {
      final out = maskCrashText(
        "FormatException: 'Envoyez le code' sur https://faux.top/x?id=1, "
        'écrivez à ami@exemple.bf ou au 70 21 43 65, voir orange-bonus.top',
      );
      for (final secret in [
        'Envoyez',
        'faux.top',
        'ami@',
        '21 43',
        'orange-bonus',
      ]) {
        expect(out, isNot(contains(secret)), reason: secret);
      }
      expect(out, startsWith('FormatException'));
      expect(maskCrashText('x' * 400).length, 300);
    });

    test('écran sans identifiants', () {
      expect(
        maskScreen('/alertes/3f2c9a1e-0000-4000-8000-000000000000'),
        '/alertes/:id',
      );
      expect(maskScreen('/historique/12'), '/historique/:id');
      expect(maskScreen('/parametres/compte'), '/parametres/compte');
    });

    test('erreurs d’affichage sans gravité ignorées', () {
      expect(
        CrashRecorder.shouldRecord(
          FlutterErrorDetails(
            exception: Exception('dépassement'),
            library: 'rendering library',
          ),
        ),
        isFalse,
      );
      expect(
        CrashRecorder.shouldRecord(
          FlutterErrorDetails(exception: StateError('x'), library: 'widgets'),
        ),
        isTrue,
      );
    });

    test('une seule erreur gardée par lancement', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      CrashRecorder.screen = '/accueil';
      CrashRecorder(prefs)
        ..record(StateError('première'), StackTrace.current)
        ..record(ArgumentError('seconde'), StackTrace.current);
      final record = CrashRecord.fromJson(
        prefs.getString(CrashRecorder.pendingKey),
      )!;
      expect(record.type, 'StateError');
      expect(record.screen, '/accueil');
      expect(record.stack, isNotEmpty);
    });
  });

  testWidgets('erreur de l’interface : rapport proposé, puis e-mail', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    final prefs = await pumpSafeLinkApp(
      tester,
      outgoingShare: outgoing,
      contactAddress: _contact,
      preferences: {CrashRecorder.pendingKey: _dartRecord()},
    );
    expect(
      find.text('SafeLink a rencontré une erreur la dernière fois'),
      findsOneWidget,
    );
    expect(
      find.text('Jamais vos messages, liens, photos ni votre historique.'),
      findsOneWidget,
    );
    // Lu une fois : il ne sera plus proposé, mais reste pour « Signaler
    // un problème ».
    expect(prefs.getString(CrashRecorder.pendingKey), isNull);
    expect(prefs.getString(CrashRecorder.lastKey), isNotNull);

    await tester.tap(find.text('Voir le rapport complet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Écran$_nbsp: /alertes/:id'), findsOneWidget);

    await tester.tap(find.text('Envoyer le rapport'));
    await tester.pumpAndSettle();
    final mail = outgoing.mails.single;
    expect(mail.path, _contact);
    expect(mail.queryParameters['subject'], 'SafeLink$_nbsp: rapport d’erreur');
    final body = mail.queryParameters['body']!;
    expect(body, contains('Version de SafeLink$_nbsp: 0.0.1 (1)'));
    expect(body, contains('Système$_nbsp: 16 (API 36)'));
    expect(body, contains('Téléphone$_nbsp: TECNO KI5'));
    expect(body, contains('StateError'));
    expect(body, contains('AlertDetailScreen.build'));
    expect(body, isNot(contains('orange-gain')));
    expect(body, isNot(contains('34 56')));
    expect(find.text('Envoyer le rapport'), findsNothing);
  });

  testWidgets('arrêt d’Android : « SafeLink s’est arrêté », Non merci', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(
      tester,
      outgoingShare: outgoing,
      contactAddress: _contact,
      nativeCrash: _androidRecord(),
    );
    expect(find.text('SafeLink s’est arrêté la dernière fois'), findsOneWidget);
    await tester.tap(find.text('Voir le rapport complet'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('IllegalStateException (java.io.IOException)'),
      findsOneWidget,
    );
    expect(find.textContaining('Félicitations'), findsNothing);
    // Rapport déplié : la feuille défile jusqu'aux boutons.
    await tester.ensureVisible(find.text('Non merci'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Non merci'));
    await tester.pumpAndSettle();
    expect(find.text('SafeLink s’est arrêté la dernière fois'), findsNothing);
    expect(outgoing.mails, isEmpty);
  });

  testWidgets('sans erreur : rien n’est proposé', (tester) async {
    await pumpSafeLinkApp(tester, contactAddress: _contact);
    expect(find.text('Envoyer le rapport'), findsNothing);
  });

  testWidgets('« Signaler un problème » cite la dernière erreur', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    final recent = CrashRecord(
      at: DateTime.now().subtract(const Duration(days: 1)),
      origin: CrashOrigin.android,
      type: 'java.lang.IllegalStateException',
      message: '',
      stack: const [],
    ).toJson();
    await pumpSafeLinkApp(
      tester,
      outgoingShare: outgoing,
      contactAddress: _contact,
      preferences: {CrashRecorder.lastKey: recent},
    );
    await openSettings(tester, SettingsSection.info);
    await flow.scrollTo(tester, find.text('Signaler un problème'));
    await tester.tap(find.text('Signaler un problème'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Écrire l’e-mail'));
    await tester.pumpAndSettle();
    final body = outgoing.mails.single.queryParameters['body']!;
    expect(body, contains('Dernière erreur'));
    expect(body, contains('IllegalStateException'));
    expect(body.indexOf('Dernière erreur'), lessThan(body.indexOf('Ce qui')));
  });
}
