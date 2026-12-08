import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/admin_screen.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/report_sheet.dart';

import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const scam =
    'Félicitations ! Vous avez gagné 500 000 F. Envoyez 5 000 F de frais au '
    '70 12 34 56 pour recevoir votre gain sur https://orange-bonus.top/gain?id=42';

/// Fait défiler jusqu'au bouton « Signaler » (au-dessus de la barre du bas)
/// et le touche.
Future<void> openReport(WidgetTester tester) async {
  final button = find.text('Signaler aux autres utilisateurs');
  await flow.scrollTo(tester, button);
  // Au milieu de l'écran : ni sous la barre du haut, ni sous celle du bas.
  await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  group('éléments à signaler', () {
    test('message : lien, numéro, puis le message masqué', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        scam,
      );
      final candidates = reportCandidates(outcome);
      expect(candidates.map((c) => c.kind), [
        ReportKind.link,
        ReportKind.phone,
        ReportKind.message,
      ]);
      // Lien sans paramètres ; numéro du message (celui de l'escroc).
      expect(candidates[0].element, 'https://orange-bonus.top/gain');
      expect(candidates[1].element, '70123456');
      // L'extrait est masqué : pas le numéro.
      expect(candidates[2].element, isNot(contains('12 34')));
      expect(candidates.last.level, 'danger');
      expect(candidates.first.motive, ReportMotive.gain);
    });

    test('rien à signaler sans risque', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        'On se retrouve à 18 h devant le maquis ?',
      );
      expect(reportCandidates(outcome), isEmpty);
    });

    test('corps envoyé : jamais l’identifiant brut sans empreinte', () {
      const draft = ReportDraft(
        kind: ReportKind.phone,
        element: '70123456',
        level: 'danger',
        motive: ReportMotive.mobileMoney,
        comment: '  ',
      );
      final body = draft.toJson(installation: 'a' * 32, appVersion: 'abc');
      expect(body.containsKey('comment'), isFalse);
      expect(body['kind'], 'phone');
      expect(groupDigits('70123456'), '70 12 34 56');
      expect(groupDigits('+22670123456'), '+226 70 12 34 56');
    });
  });

  testWidgets('résultat dangereux : signalement envoyé, merci affiché', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /functions/v1/signaler': (201, {'status': 'pending'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await flow.enterText(tester, scam);
    await flow.analyze(tester, 'Vérifier');
    await openReport(tester);
    expect(find.byType(ReportSheet), findsOneWidget);
    expect(find.text('Le lien orange-bonus.top/gain'), findsOneWidget);
    expect(find.text('Le numéro 70 12 34 56'), findsOneWidget);
    // Choix du numéro, puis envoi.
    await tester.tap(find.text('Le numéro 70 12 34 56'));
    await tester.enterText(find.byType(TextField), 'Reçu ce matin');
    await tester.ensureVisible(find.text('Envoyer le signalement'));
    await tester.tap(find.text('Envoyer le signalement'));
    await tester.pumpAndSettle();
    expect(find.text('Merci !'), findsOneWidget);
    final body = server.bodies('/functions/v1/signaler').single;
    expect(body['kind'], 'phone');
    expect(body['element'], '70123456');
    expect(body['comment'], 'Reçu ce matin');
    expect(body['installation'], matches(RegExp(r'^[0-9a-f]{32}$')));
    // Ni le message entier, ni d'autre donnée.
    expect(body.keys.toSet(), {
      'kind',
      'element',
      'excerpt',
      'level',
      'signals',
      'motive',
      'comment',
      'installation',
      'app_version',
    });
    expect(body['excerpt'], isNot(contains('12 34')));
  });

  testWidgets('trop de signalements : message, envoi bloqué', (tester) async {
    final server = FakeCommunityTransport({
      'POST /functions/v1/signaler': (429, {'error': 'LIMIT'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await flow.enterText(tester, scam);
    await flow.analyze(tester, 'Vérifier');
    await openReport(tester);
    await tester.ensureVisible(find.text('Envoyer le signalement'));
    await tester.tap(find.text('Envoyer le signalement'));
    await tester.pumpAndSettle();
    expect(find.textContaining('beaucoup de signalements'), findsOneWidget);
  });

  testWidgets('sans serveur configuré : pas de bouton', (tester) async {
    await pumpSafeLinkApp(tester);
    await flow.enterText(tester, scam);
    await flow.analyze(tester, 'Vérifier');
    await flow.scrollTo(tester, find.text('Nouvelle analyse'));
    expect(find.text('Signaler aux autres utilisateurs'), findsNothing);
  });

  testWidgets('alertes de la communauté : liste, liens neutralisés', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/alerts': (200, [alertJson()]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Paramètres');
    await flow.scrollTo(tester, find.text('Voir les alertes'));
    await tester.tap(find.text('Voir les alertes'));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityAlertsScreen), findsOneWidget);
    expect(find.text('Faux bonus Orange'), findsOneWidget);
    expect(find.text('orange-bonus[.]top/retrait'), findsOneWidget);
    expect(find.text('Publiée le 08/12/2026'), findsOneWidget);
    // Lecture publique : la clé publique seulement, pas de compte.
    final (_, _, headers, _) = server.requests.single;
    expect(headers['authorization'], 'Bearer ${headers['apikey']}');
  });

  testWidgets('administration : connexion, validation avec notification', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson()),
      'GET /rest/v1/reports': (200, [reportJson()]),
      'GET /rest/v1/alerts': (200, <Object?>[]),
      'POST /functions/v1/publier': (
        201,
        {'status': 'validated', 'notified': true},
      ),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Paramètres');
    await flow.scrollTo(tester, find.text('Espace administrateur'));
    await tester.tap(find.text('Espace administrateur'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'admin@fasosoft.com');
    await tester.enterText(find.byType(TextField).at(1), 'motdepasse');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminScreen), findsOneWidget);
    expect(find.text('À examiner (1)'), findsOneWidget);
    expect(find.text('+226 70 12 34 56'), findsOneWidget);
    expect(find.text('Commentaire : Reçu ce matin'), findsOneWidget);
    await tester.tap(find.text('Valider…'));
    await tester.pumpAndSettle();
    // Texte proposé, prudent, modifiable ; notification proposée.
    expect(find.textContaining('signalé comme suspect'), findsOneWidget);
    await tester.tap(find.text('Publier'));
    await tester.pumpAndSettle();
    expect(find.text('Alerte publiée.'), findsOneWidget);

    final publish = server.bodies('/functions/v1/publier').single;
    expect(publish['action'], 'valider');
    expect(publish['id'], reportJson()['id']);
    expect(publish['notifier'], isTrue);
    expect(publish['title'], 'Arnaque à l’argent mobile signalée');
    final (_, _, headers, _) = server.requests.lastWhere(
      (r) => r.$2.path == '/functions/v1/publier',
    );
    expect(headers['authorization'], 'Bearer jeton-acces');
  });

  testWidgets('compte sans rôle administrateur : refusé', (tester) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false)),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Paramètres');
    await flow.scrollTo(tester, find.text('Espace administrateur'));
    await tester.tap(find.text('Espace administrateur'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'x@y.bf');
    await tester.enterText(find.byType(TextField).at(1), 'motdepasse');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.textContaining('n’a pas accès'), findsOneWidget);
    expect(find.text('À examiner'), findsNothing);
  });

  testWidgets('mot de passe refusé : message', (tester) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (400, {'error_code': 'invalid_credentials'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Paramètres');
    await flow.scrollTo(tester, find.text('Espace administrateur'));
    await tester.tap(find.text('Espace administrateur'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'x@y.bf');
    await tester.enterText(find.byType(TextField).at(1), 'faux');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('Adresse ou mot de passe refusé.'), findsOneWidget);
  });
}
