import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/admin/admin_numbers.dart';
import 'package:safelink/features/tips/official_numbers.dart';
import 'package:safelink/l10n/generated/app_localizations_fr.dart';

import '../helpers/fake_community.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'help_flow_test.dart' as help;

const _nbsp = '\u00A0';

void main() {
  final l10n = AppLocalizationsFr();

  test('numéros livrés avec l’appli : mêmes que la console au départ', () {
    final sql = File(
      '../supabase/migrations/20261210150000_numeros_officiels.sql',
    ).readAsStringSync();
    for (final n in builtInNumbers(l10n)) {
      expect(sql, contains("'${n.id}'"), reason: n.name);
      expect(sql, contains("'${n.dial}'"), reason: n.name);
      expect(Uri.parse(n.source).scheme, 'https', reason: n.name);
      expect(OfficialNumber.validDial(n.dial), isTrue, reason: n.name);
    }
  });

  test('seuls des numéros passent, jamais un code USSD', () {
    expect(OfficialNumber.validDial('127'), isTrue);
    expect(OfficialNumber.validDial('+22625334001'), isTrue);
    expect(OfficialNumber.validDial('*144#'), isFalse);
    expect(OfficialNumber.validDial('70 12 34 56'), isFalse);
    expect(OfficialNumber.validDial('12'), isFalse);
    // Côté Android, la même règle.
    final kotlin = File(
      'android/app/src/main/kotlin/com/fasosoft/safelink/OutgoingShare.kt',
    ).readAsStringSync();
    expect(kotlin, contains(r'Regex("^\\+?[0-9]{3,15}$")'));
  });

  test('ligne de la console : valide ou rejetée', () {
    final row = {
      'id': 'moov',
      'name': 'Moov',
      'purpose': 'Assistance',
      'display': '25 33 40 01',
      'dial': '+22625334001',
      'source': 'https://www.moov-africa.bf',
      'sort': 30,
      'published': true,
    };
    expect(OfficialNumber.fromRow(row)?.dial, '+22625334001');
    expect(OfficialNumber.fromRow({...row, 'dial': '*555#'}), isNull);
    expect(OfficialNumber.fromRow({...row, 'source': 'http://x.bf'}), isNull);
  });

  test('identifiant d’un nouveau numéro', () {
    expect(numberIdFor('Orange Money', const []), 'orange-money');
    expect(
      numberIdFor('Orange Money', const ['orange-money']),
      'orange-money-2',
    );
    expect(numberIdFor('Écobank', const []), 'ecobank');
    expect(numberIdFor('123', const []), 'numero-123');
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
    expect(calls, findsNWidgets(builtInNumbers(l10n).length));
    await tester.tap(calls.first);
    await tester.pumpAndSettle();
    expect(outgoing.dialed, ['127']);
  });

  testWidgets('fiche d’urgence : la liste de la console remplace celle '
      'livrée', (tester) async {
    final outgoing = FakeOutgoingShare();
    final server = FakeCommunityTransport({
      'GET /rest/v1/official_numbers': (
        200,
        [
          {
            'id': 'wave',
            'name': 'Wave',
            'purpose': 'Service client, appel gratuit',
            'display': '80 00 12 57',
            'dial': '80001257',
            'source': 'https://apps.apple.com/app/id1523884528',
            'sort': 10,
            'published': true,
          },
          {
            'id': 'cache',
            'name': 'Masqué',
            'purpose': 'Ne doit pas paraître',
            'display': '11 11 11 11',
            'dial': '11111111',
            'source': 'https://exemple.bf',
            'sort': 20,
            'published': false,
          },
        ],
      ),
    });
    await pumpSafeLinkApp(
      tester,
      outgoingShare: outgoing,
      communityTransport: server,
    );
    await help.goTo(tester, '/conseils/victime');
    await flow.scrollTo(tester, find.text('Numéros officiels'));
    await flow.scrollTo(tester, find.text('80 00 12 57'));
    expect(find.text('Appeler'), findsOneWidget);
    expect(find.text('Masqué'), findsNothing);
    await tester.tap(find.text('Appeler'));
    await tester.pumpAndSettle();
    expect(outgoing.dialed, ['80001257']);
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
