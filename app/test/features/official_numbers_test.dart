import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/tips/official_numbers.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'help_flow_test.dart' as help;

const _nbsp = ' ';

void main() {
  test('même liste de numéros côté Android', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/fasosoft/safelink/OutgoingShare.kt',
    ).readAsStringSync();
    final block = kotlin.substring(
      kotlin.indexOf('OFFICIAL_NUMBERS = setOf('),
      kotlin.indexOf(')', kotlin.indexOf('OFFICIAL_NUMBERS = setOf(')),
    );
    final android = RegExp('"([^"]+)"')
        .allMatches(block)
        .map((m) => m.group(1))
        .toSet();
    expect(android, {for (final n in OfficialNumbers.all) n.dial});
    // Chaque numéro vient d'une page officielle, en https.
    for (final n in OfficialNumbers.all) {
      expect(Uri.parse(n.source).scheme, 'https', reason: n.name);
    }
  });

  test('aucun autre numéro ne passe', () {
    expect(OfficialNumbers.allows('127'), isTrue);
    expect(OfficialNumbers.allows('+22670123456'), isFalse);
    expect(OfficialNumbers.allows('*144#'), isFalse);
  });

  testWidgets('fiche d’urgence : numéros officiels, clavier ouvert', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(tester, outgoingShare: outgoing);
    await help.goTo(tester, '/conseils/victime');
    await flow.scrollTo(tester, find.text('Numéros officiels'));
    await flow.scrollTo(tester, find.text('Orange Money'));
    expect(find.text('127'), findsOneWidget);
    final calls = find.text('Appeler');
    expect(calls, findsNWidgets(OfficialNumbers.all.length));
    await tester.tap(calls.first);
    await tester.pumpAndSettle();
    expect(outgoing.dialed, ['127']);
  });

  testWidgets('résultat « danger » : lien vers « Déjà piégé ? »', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    await flow.enterText(
      tester,
      'Orange Money : votre compte sera bloqué. Envoyez le code secret au '
      '70 12 34 56 avant 18h.',
    );
    await flow.analyze(tester, 'Vérifier');
    final link = find.text('Déjà piégé$_nbsp? Que faire');
    await flow.scrollTo(tester, link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    await flow.scrollTo(tester, find.text('Numéros officiels'));
  });
}
