import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/admin/admin_moderation.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/alert_detail_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/community_match.dart';

import '../helpers/fake_community.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'admin_console_test.dart' show adminServer, openConsole, openTab;
import 'analysis_flow_test.dart' as flow;

// Étape 4b (ADR 0038) : retours « résultat faux » dans la console,
// modération des photos de profil, « Signalé par la communauté » dans les
// résultats.

const _nbsp = ' ';
const _user = '44444444-4444-4444-4444-444444444444';
const _feedbackId = '55555555-5555-5555-5555-555555555555';

Map<String, Object?> feedbackJson({String status = 'nouveau'}) => {
  'id': _feedbackId,
  'created_at': '2026-12-08T12:00:00Z',
  'kind': 'lien',
  'level': 'danger',
  'direction': 'faux_positif',
  'sites': ['orange.bf'],
  'codes': ['URL_BRAND_LOOKALIKE'],
  'rules': ['2026.12.1'],
  'comment': 'C’est le vrai site d’Orange',
  'app_version': '0.1.0 abc1234',
  'status': status,
  'user_id': null,
};

CommunityAlert _alert(String kind, String element) =>
    CommunityAlert.fromJson(alertJson(kind: kind, element: element));

void main() {
  group('correspondance avec les alertes', () {
    test('lien : même site, chemin compris ; paramètres ignorés', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.link,
        'https://www.orange-bonus.top/retrait/bf?id=12',
      );
      final alerts = [
        _alert('link', 'https://orange-bonus.top/retrait'),
        _alert('link', 'https://orange-bonus.top/autre'),
        _alert('link', 'https://autre-site.top'),
      ];
      final found = communityMatches(outcome, alerts);
      expect(found.map((a) => a.element), ['https://orange-bonus.top/retrait']);
    });

    test('message : numéro reconnu sur ses 8 derniers chiffres', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        'Envoyez 5 000 F au 70 12 34 56 pour débloquer votre compte.',
      );
      expect(
        communityMatches(outcome, [_alert('phone', '+22670123456')]),
        hasLength(1),
      );
      expect(
        communityMatches(outcome, [_alert('phone', '+22676999999')]),
        [isEmpty].first,
      );
    });

    test('alerte retirée : ignorée', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.link,
        'https://orange-bonus.top/retrait',
      );
      final retracted = CommunityAlert.fromJson(
        alertJson(retractedAt: '2026-12-08T12:00:00Z'),
      );
      expect(communityMatches(outcome, [retracted]), isEmpty);
    });
  });

  testWidgets('résultat : « Signalé par la communauté », vers l’alerte', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/alerts': (200, [alertJson(reportsCount: 4)]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await flow.enterText(tester, 'https://orange-bonus.top/retrait?x=1');
    await flow.analyze(tester, 'Vérifier');
    await flow.scrollTo(tester, find.text('Signalé par la communauté'));
    expect(find.text('Signalé par la communauté'), findsOneWidget);
    expect(find.text('Faux bonus Orange'), findsOneWidget);
    await tester.tap(find.text('Signalé par la communauté'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDetailScreen), findsOneWidget);
  });

  testWidgets('aucune alerte correspondante : rien de plus', (tester) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/alerts': (200, [alertJson()]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await flow.enterText(tester, 'https://autre-arnaque.top/login');
    await flow.analyze(tester, 'Vérifier');
    expect(find.text('Signalé par la communauté'), findsNothing);
  });

  group('« Ce résultat est faux ? » vers la console', () {
    final button = find.text('Ce résultat est faux$_nbsp?');

    testWidgets('ce qui part, choix, commentaire ; ni lien entier ni texte', (
      tester,
    ) async {
      final server = FakeCommunityTransport({
        'POST /functions/v1/retour': (201, {'ok': true}),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await flow.enterText(
        tester,
        'https://orange-verif.top/login?id=123&token=secret',
      );
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Sites$_nbsp: orange-verif.top'), findsOne);
      // Verdict inquiétant : « s'inquiète pour rien » proposé d'abord.
      await tester.tap(find.text('SafeLink n’a pas vu le danger'));
      await tester.enterText(
        find.byType(TextField).last,
        'Mon agence m’a donné ce lien',
      );
      await tester.tap(find.text('Envoyer à l’équipe'));
      await tester.pumpAndSettle();
      expect(find.text('Merci$_nbsp!'), findsOneWidget);

      final body = server.bodies('/functions/v1/retour').single;
      expect(body['kind'], 'lien');
      expect(body['direction'], 'faux_negatif');
      expect(body['sites'], ['orange-verif.top']);
      expect(body['comment'], 'Mon agence m’a donné ce lien');
      expect(body['installation'], isA<String>());
      final sent = body.toString();
      for (final secret in ['login', 'token', 'id=123']) {
        expect(sent, isNot(contains(secret)), reason: secret);
      }
    });

    testWidgets('échec : l’e-mail reste possible', (tester) async {
      final outgoing = FakeOutgoingShare();
      final server = FakeCommunityTransport({
        'POST /functions/v1/retour': (429, {'error': 'LIMIT'}),
      });
      await pumpSafeLinkApp(
        tester,
        communityTransport: server,
        outgoingShare: outgoing,
        contactAddress: 'contact@exemple.bf',
      );
      await flow.enterText(tester, 'https://orange-verif.top/login');
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer à l’équipe'));
      await tester.pumpAndSettle();
      expect(find.textContaining('beaucoup de retours'), findsOneWidget);
      await tester.tap(find.text('Envoyer plutôt par e-mail'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Écrire l’e-mail'));
      await tester.pumpAndSettle();
      expect(outgoing.mails, hasLength(1));
    });
  });

  testWidgets('console : retours traités, photo de profil retirée', (
    tester,
  ) async {
    final png = File('test/fixtures/capture/sms.png').readAsBytesSync();
    final server = adminServer({
      'GET /rest/v1/feedback': (200, [feedbackJson()]),
      'POST /rest/v1/rpc/admin_avatars': (
        200,
        [
          {
            'user_id': _user,
            'avatar_path': '$_user.png',
            'updated_at': '2026-12-08T10:00:00Z',
            'email': 'awa@exemple.bf',
            'name': 'Awa',
          },
        ],
      ),
    });
    server.files['/storage/v1/object/authenticated/avatars/$_user.png'] = png;
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Modération');

    expect(find.text('SafeLink s’inquiète pour rien'), findsOneWidget);
    expect(find.textContaining('orange.bf'), findsOneWidget);
    expect(find.text('URL_BRAND_LOOKALIKE'), findsOneWidget);
    expect(find.textContaining('vrai site d’Orange'), findsOneWidget);
    await tester.tap(find.text('Marquer traité'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Règle corrigée',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Marquer traité').last);
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/admin').last, {
      'action': 'retour_traiter',
      'id': _feedbackId,
      'note': 'Règle corrigée',
    });

    await tester.scrollUntilVisible(
      find.text('Awa'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(AdminModerationTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // Le message « Terminé » cache le bas de l'écran : on attend qu'il
    // disparaisse.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retirer la photo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Retirer la photo de profil de Awa'), findsOne);
    await tester.tap(find.widgetWithText(FilledButton, 'Retirer la photo'));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/admin').last, {
      'action': 'photo_retirer',
      'id': _user,
    });
    expect(find.text('Photo retirée.'), findsOneWidget);
  });

  testWidgets('modérateur : l’onglet Modération est ouvert', (tester) async {
    final server = adminServer({
      'POST /auth/v1/token': (200, sessionJson(role: 'moderateur')),
      'GET /rest/v1/feedback': (200, <Object?>[]),
      'POST /rest/v1/rpc/admin_avatars': (200, <Object?>[]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester, title: 'Console de modération');
    await openTab(tester, 'Modération');
    expect(find.text('Aucun retour ici.'), findsOneWidget);
    expect(find.text('Aucune photo de profil.'), findsOneWidget);
  });
}
