import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/ai/ai_advice_card.dart';
import 'package:safelink/features/ai/ai_masking.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_ai.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _relay = 'https://ia.exemple/v1/avis';
const _nbsp = ' ';

const _scam =
    'Orange Money : votre compte sera bloqué. Envoyez le code 4821 reçu au '
    '70 12 34 56 ou au +226 76 11 22 33 avant 18h. Montant : 50 000 FCFA. '
    'Écrivez à awa.traore@gmail.com ou https://orange-verif.top/login?token=abcdef123456';

void main() {
  group('masquage avant l’envoi', () {
    test('numéros, codes, e-mails et valeurs privées masqués', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        _scam,
      ) as MessageOutcome;
      final masked = maskForAi(_scam, links: outcome.result.links);
      expect(masked, isNot(contains('4821')));
      expect(masked, isNot(contains('70 12 34 56')));
      expect(masked, isNot(contains('76 11 22 33')));
      expect(masked, isNot(contains('awa.traore')));
      expect(masked, isNot(contains('abcdef123456')));
      expect(masked, contains('[code]'));
      expect(masked, contains('[numéro]'));
      expect(masked, contains('[e-mail]@gmail.com'));
      expect(masked, contains('https://orange-verif.top/login?token='));
      // Montant et heure gardés : ils aident à reconnaître l'arnaque.
      expect(masked, contains('50 000 FCFA'));
      expect(masked, contains('18h'));
    });

    test('USSD : le numéro est masqué, la forme reste', () {
      final masked = maskForAi('Composez *144*2*1*70123456*5000# maintenant');
      expect(masked, isNot(contains('70123456')));
      expect(masked, contains('*144*2*1*'));
    });

    test('texte trop long coupé', () {
      expect(maskForAi('a' * 5000).length, 3501);
    });
  });

  group('demande envoyée au relais', () {
    test('message : texte masqué, niveau et indices du moteur', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        _scam,
      );
      final body = aiRequestBody(
        AnalysisRequest(AnalysisKind.message, _scam),
        outcome,
      )!;
      expect(body['v'], 1);
      expect(body['type'], 'message');
      expect(body['texte'], isNot(contains('4821')));
      final moteur = body['moteur']! as Map<String, Object?>;
      expect(moteur['niveau'], 'danger');
      expect(moteur['indices'], isNotEmpty);
    });

    test('lien : adresse aux valeurs masquées ; lien invalide : rien', () {
      const url = 'https://orange-verif.top/login?token=abcdef123456';
      final body = aiRequestBody(
        AnalysisRequest(AnalysisKind.link, url),
        DeviceAnalysisService.analyzeNow(AnalysisKind.link, url),
      )!;
      expect(body['type'], 'lien');
      expect(body['texte'], isNot(contains('abcdef123456')));
      expect(
        aiRequestBody(
          AnalysisRequest(AnalysisKind.link, 'pas un lien'),
          DeviceAnalysisService.analyzeNow(AnalysisKind.link, 'pas un lien'),
        ),
        isNull,
      );
    });

    test('réponse lue ; niveau inconnu ou vide refusé', () {
      final advice = AiAdvice.fromJson({
        'niveau': 'danger',
        'resume': 'Faux message.',
        'points': ['a', 'b', 'c', 'd'],
        'conseils': ['x'],
      })!;
      expect(advice.level, RiskLevel.danger);
      expect(advice.points, ['a', 'b', 'c']);
      expect(AiAdvice.fromJson({'niveau': 'sûr'}), isNull);
      expect(
        AiAdvice.fromJson({'niveau': 'rien', 'points': <String>[]}),
        isNull,
      );
    });
  });

  group('carte « Audit approfondi »', () {
    Future<void> check(WidgetTester tester, String text) async {
      await flow.enterText(tester, text);
      await flow.analyze(tester, 'Vérifier');
    }

    testWidgets(
      'information d’abord : rien n’est envoyé avant « Audit approfondi »',
      (tester) async {
        final relay = FakeAiTransport(
          reply: (
            200,
            {
              'v': 1,
              'niveau': 'danger',
              'resume': 'C’est le faux message classique d’Orange Money.',
              'points': ['Il demande votre code secret.'],
              'conseils': ['Ne donnez jamais votre code.'],
            },
          ),
        );
        await pumpSafeLinkApp(
          tester,
          aiRelayUrl: _relay,
          online: OnlineChoice.enabled,
          aiTransport: relay,
        );
        await check(tester, _scam);
        await flow.scrollTo(tester, find.text('Un deuxième avis par une IA'));
        expect(relay.requests, isEmpty);
        await tester.tap(find.text('Audit approfondi').last);
        await tester.pumpAndSettle();
        expect(relay.requests, hasLength(1));
        expect(relay.requests.single['texte'], isNot(contains('4821')));
        await flow.scrollTo(
          tester,
          find.text('C’est le faux message classique d’Orange Money.'),
        );
        expect(find.text('Il demande votre code secret.'), findsOneWidget);
        expect(find.text('IA SafeLink · peut se tromper'), findsOneWidget);
        expect(find.textContaining('Gemma'), findsNothing);
        expect(find.text('Audit fait à 15 h 32'), findsOneWidget);
        expect(relay.requests.single.containsKey('relance'), isFalse);
        // Relancer l'audit : nouvelle demande au relais, qui refait un
        // examen indépendant ; l'attente se voit.
        relay.delay = const Duration(seconds: 2);
        final retry = find.text('Relancer l’audit');
        await flow.scrollTo(tester, retry);
        await tester.tap(retry);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Nouvel audit en cours…'), findsOneWidget);
        expect(find.text('Il demande votre code secret.'), findsNothing);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(relay.requests, hasLength(2));
        expect(relay.requests.last['relance'], isTrue);
        await flow.scrollTo(tester, find.text('Nouvel audit fait à 15 h 32'));
        expect(find.text('Il demande votre code secret.'), findsOneWidget);
      },
    );

    testWidgets('« Non merci » : avis coupé, rien envoyé', (tester) async {
      final relay = FakeAiTransport();
      await pumpSafeLinkApp(
        tester,
        aiRelayUrl: _relay,
        online: OnlineChoice.enabled,
        aiTransport: relay,
      );
      await check(tester, _scam);
      final refuse = find.descendant(
        of: find.byType(AiAdviceCard),
        matching: find.text('Non merci'),
      );
      await flow.scrollTo(tester, refuse);
      await tester.tap(refuse);
      await tester.pumpAndSettle();
      expect(find.text('Un deuxième avis par une IA'), findsNothing);
      expect(relay.requests, isEmpty);
    });

    testWidgets('jamais plus doux que le moteur ; indisponible : message', (
      tester,
    ) async {
      final relay = FakeAiTransport(
        reply: (
          200,
          {
            'v': 1,
            'niveau': 'rien',
            'resume': 'Ce message semble normal.',
            'points': ['Il cite Orange Money.'],
            'conseils': <String>[],
          },
        ),
      );
      await pumpSafeLinkApp(
        tester,
        aiRelayUrl: _relay,
        online: OnlineChoice.enabled,
        aiTransport: relay,
        preferences: {AiNoticeController.storageKey: true},
      );
      await check(tester, _scam);
      await flow.scrollTo(tester, find.text('Il cite Orange Money.'));
      expect(find.text('Ce message semble normal.'), findsNothing);

      relay
        ..reply = (503, null)
        ..requests.clear();
      await flow.pressBack(tester);
      await check(tester, 'Bonjour, on se voit demain à 18h ?');
      await flow.scrollTo(
        tester,
        find.text(
          'Audit approfondi indisponible pour le moment. Le résultat ci-dessus '
          'reste valable.',
        ),
      );
      // Relancer après une panne : l'avis arrive.
      relay.reply = (
        200,
        {
          'v': 1,
          'niveau': 'rien',
          'points': ['Un rendez-vous entre proches.'],
          'conseils': <String>[],
        },
      );
      final retry = find.text('Relancer l’audit');
      await flow.scrollTo(tester, retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(relay.requests, hasLength(2));
      await flow.scrollTo(tester, find.text('Un rendez-vous entre proches.'));
    });

    testWidgets('IA plus inquiète : prudence affichée', (tester) async {
      final relay = FakeAiTransport(
        reply: (
          200,
          {
            'v': 1,
            'niveau': 'danger',
            'resume': 'Ce faux concours demande des frais.',
            'points': <String>[],
            'conseils': <String>[],
          },
        ),
      );
      await pumpSafeLinkApp(
        tester,
        aiRelayUrl: _relay,
        online: OnlineChoice.enabled,
        aiTransport: relay,
        preferences: {AiNoticeController.storageKey: true},
      );
      await check(tester, 'Bonjour, on se voit demain à 18h ?');
      await flow.scrollTo(
        tester,
        find.text('L’IA est plus inquiète que l’analyse$_nbsp: prudence.'),
      );
    });

    testWidgets('sans relais ou en ligne coupée : aucune carte', (
      tester,
    ) async {
      final relay = FakeAiTransport();
      await pumpSafeLinkApp(tester, aiTransport: relay);
      await check(tester, _scam);
      expect(find.text('Audit approfondi', skipOffstage: false), findsNothing);
      expect(relay.requests, isEmpty);
    });
  });
}
