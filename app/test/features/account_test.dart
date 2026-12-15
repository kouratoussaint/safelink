import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/account/my_reports_screen.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/report_analysis_view.dart';

import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

Future<void> openAccount(WidgetTester tester) async {
  await openSettings(tester);
  await tester.tap(find.text('Se connecter ou créer un compte'));
  await tester.pumpAndSettle();
}

/// Revient aux Paramètres et vérifie qu'un compte est connecté :
/// « Se déconnecter » en bas de la liste.
Future<void> expectSignedIn(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Retour'));
  await tester.pumpAndSettle();
  await flow.scrollTo(tester, find.text('Se déconnecter'));
  expect(find.text('Se déconnecter'), findsOneWidget);
}

Future<void> tapButton(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sans serveur : pas de compte dans les Paramètres', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    await openSettings(tester);
    expect(find.text('Se connecter ou créer un compte'), findsNothing);
  });

  testWidgets('créer un compte : code reçu, puis profil', (tester) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/signup': (200, {'id': 'x', 'email': 'awa@exemple.bf'}),
      'POST /auth/v1/verify': (
        200,
        sessionJson(admin: false, email: 'awa@exemple.bf', name: 'Awa'),
      ),
      'GET /rest/v1/reports': (200, <Object?>[]),
    });
    final vault = MemorySessionVault();
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      sessionVault: vault,
    );
    await openAccount(tester);
    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Awa');
    await tester.enterText(find.byType(TextField).at(1), 'awa@exemple.bf');
    await tester.enterText(find.byType(TextField).at(2), 'motdepasse8');
    await tester.enterText(find.byType(TextField).at(3), 'motdepasse8');
    await tapButton(tester, 'Créer mon compte');

    expect(find.text('Saisissez le code reçu'), findsOneWidget);
    final signup = server.bodies('/auth/v1/signup').single;
    expect(signup['email'], 'awa@exemple.bf');
    expect(signup['data'], {'name': 'Awa'});

    await tester.enterText(find.byType(TextField), '123456');
    await tapButton(tester, 'Confirmer');
    expect(server.bodies('/auth/v1/verify').single, {
      'type': 'email',
      'email': 'awa@exemple.bf',
      'token': '123456',
    });
    expect(find.text('Mon compte'), findsOneWidget);
    expect(find.text('Awa'), findsOneWidget);
    expect(find.text('Aucun signalement envoyé'), findsOneWidget);
    // Session gardée chiffrée sur le téléphone.
    expect(vault.value, contains('jeton-acces'));
    // Pas d'administration pour un compte ordinaire.
    expect(find.text('Console d’administration'), findsNothing);
  });

  testWidgets('inscription sans confirmation : connecté tout de suite', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/signup': (200, sessionJson(admin: false)),
      'GET /rest/v1/reports': (200, <Object?>[]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openAccount(tester);
    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'a@b.bf');
    await tester.enterText(find.byType(TextField).at(2), 'motdepasse8');
    await tester.enterText(find.byType(TextField).at(3), 'motdepasse8');
    await tapButton(tester, 'Créer mon compte');
    await expectSignedIn(tester);
    // Sans nom, pas de champ « data ».
    expect(server.bodies('/auth/v1/signup').single.containsKey('data'), false);
  });

  testWidgets('compte existant : message clair', (tester) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/signup': (422, {'error_code': 'user_already_exists'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openAccount(tester);
    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'a@b.bf');
    await tester.enterText(find.byType(TextField).at(2), 'motdepasse8');
    await tester.enterText(find.byType(TextField).at(3), 'motdepasse8');
    await tapButton(tester, 'Créer mon compte');
    expect(
      find.text('Un compte existe déjà avec cette adresse. Connectez-vous.'),
      findsOneWidget,
    );
  });

  testWidgets('adresse non confirmée : passe au code', (tester) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (400, {'error_code': 'email_not_confirmed'}),
      'POST /auth/v1/resend': (200, <String, Object?>{}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'a@b.bf');
    expect(find.text('Saisissez le code reçu'), findsOneWidget);
    await tester.tap(find.text('Renvoyer le code'));
    await tester.pumpAndSettle();
    expect(find.text('Code renvoyé.'), findsOneWidget);
    expect(server.bodies('/auth/v1/resend').single, {
      'type': 'signup',
      'email': 'a@b.bf',
    });
  });

  testWidgets('mot de passe oublié : code, nouveau mot de passe, connecté', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/recover': (200, <String, Object?>{}),
      'POST /auth/v1/verify': (200, sessionJson(admin: false)),
      'PUT /auth/v1/user': (200, userJson(admin: false)),
      'GET /rest/v1/reports': (200, <Object?>[]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openAccount(tester);
    await tester.tap(find.text('Mot de passe oublié ?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'a@b.bf');
    await tapButton(tester, 'Recevoir un code');
    expect(server.bodies('/auth/v1/recover').single, {'email': 'a@b.bf'});
    await tester.enterText(find.byType(TextField).at(0), '654321');
    await tester.enterText(find.byType(TextField).at(1), 'nouveau-mdp');
    await tester.enterText(find.byType(TextField).at(2), 'nouveau-mdp');
    await tapButton(tester, 'Enregistrer le mot de passe');
    expect(server.bodies('/auth/v1/verify').single['type'], 'recovery');
    expect(server.bodies('/auth/v1/user').single, {'password': 'nouveau-mdp'});
    await expectSignedIn(tester);
  });

  testWidgets('Google : jeton échangé contre une session', (tester) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (
        200,
        sessionJson(admin: false, name: 'Ali', provider: 'google'),
      ),
      'GET /rest/v1/reports': (200, <Object?>[]),
    });
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      googleAuth: FakeGoogleAuth(),
    );
    await openAccount(tester);
    await tester.tap(find.text('Continuer avec Google'));
    await tester.pumpAndSettle();
    final (_, uri, _, body) = server.requests.firstWhere(
      (r) => r.$2.path == '/auth/v1/token',
    );
    expect(uri.queryParameters['grant_type'], 'id_token');
    expect(body, {'provider': 'google', 'id_token': 'jeton-google'});
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Compte Google'), findsOneWidget);
  });

  testWidgets('iPhone : Apple, nonce envoyé, nom gardé, puis Google', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (
        200,
        sessionJson(
          admin: false,
          email: 'x@privaterelay.appleid.com',
          provider: 'apple',
        ),
      ),
      'PUT /auth/v1/user': (
        200,
        userJson(
          admin: false,
          email: 'x@privaterelay.appleid.com',
          name: 'Awa Ouédraogo',
          provider: 'apple',
        ),
      ),
      'GET /rest/v1/reports': (200, <Object?>[]),
    });
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      googleAuth: FakeGoogleAuth(),
      appleAuth: FakeAppleAuth(name: 'Awa Ouédraogo'),
      serverAuthProviders: const {'email', 'google', 'apple'},
    );
    await openAccount(tester);
    expect(find.text('Continuer avec Google'), findsOneWidget);
    final apple = find.byKey(const ValueKey('apple-sign-in'));
    await tester.ensureVisible(apple);
    await tester.pumpAndSettle();
    await tester.tap(apple);
    await tester.pumpAndSettle();
    final (_, uri, _, body) = server.requests.firstWhere(
      (r) => r.$2.path == '/auth/v1/token',
    );
    expect(uri.queryParameters['grant_type'], 'id_token');
    expect(body, {
      'provider': 'apple',
      'id_token': 'jeton-apple',
      'nonce': 'nonce-1',
    });
    expect(server.bodies('/auth/v1/user').single, {
      'data': {'name': 'Awa Ouédraogo'},
    });
    expect(find.text('Awa Ouédraogo'), findsOneWidget);
    expect(find.text('Compte Apple'), findsOneWidget);
  });

  testWidgets('iPhone sans Apple sur le serveur : pas de Google (règle 4.8)', (
    tester,
  ) async {
    await pumpSafeLinkApp(
      tester,
      communityTransport: FakeCommunityTransport(),
      googleAuth: FakeGoogleAuth(),
      appleAuth: FakeAppleAuth(),
    );
    await openAccount(tester);
    expect(find.byKey(const ValueKey('apple-sign-in')), findsNothing);
    expect(find.text('Continuer avec Google'), findsNothing);
    expect(find.text('ou'), findsNothing);
  });

  testWidgets('iPhone : Apple annulé, rien n’est envoyé', (tester) async {
    final server = FakeCommunityTransport();
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      appleAuth: FakeAppleAuth(cancel: true),
      serverAuthProviders: const {'email', 'apple'},
    );
    await openAccount(tester);
    final apple = find.byKey(const ValueKey('apple-sign-in'));
    await tester.ensureVisible(apple);
    await tester.pumpAndSettle();
    await tester.tap(apple);
    await tester.pumpAndSettle();
    expect(
      server.requests.where((r) => r.$2.path == '/auth/v1/token'),
      isEmpty,
    );
    expect(find.text('La connexion avec Apple n’a pas abouti.'), findsNothing);
  });

  testWidgets('Google non configuré : pas de bouton', (tester) async {
    await pumpSafeLinkApp(tester, communityTransport: FakeCommunityTransport());
    await openAccount(tester);
    expect(find.text('Continuer avec Google'), findsNothing);
  });

  testWidgets('mes signalements : état, modifier, archiver, supprimer', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false)),
      'GET /rest/v1/reports': (
        200,
        [
          {
            'id': 'a',
            'created_at': '2026-12-08T09:00:00Z',
            'kind': 'phone',
            'element': '70123456',
            'motive': 'mobile_money',
            'status': 'validated',
            'alerts': [
              {'reports_count': 3, 'confirmations': 14, 'retracted_at': null},
            ],
          },
          {
            'id': 'b',
            'created_at': '2026-12-07T09:00:00Z',
            'kind': 'link',
            'element': 'https://faux.top/x',
            'motive': 'fake_site',
            'comment': 'Reçu par SMS',
            'status': 'rejected',
            'reject_reason': 'not_scam',
          },
        ],
      ),
      'POST /functions/v1/compte': (200, {'status': 'ok'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'a@b.bf');
    final row = find.text('2 signalements envoyés');
    await flow.scrollTo(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(MyReportsScreen), findsOneWidget);
    final (_, uri, headers, _) = server.requests.lastWhere(
      (r) => r.$2.path == '/rest/v1/reports',
    );
    expect(uri.queryParameters['user_id'], startsWith('eq.'));
    expect(headers['authorization'], 'Bearer jeton-acces');

    // Un état par carte, et la portée de l'alerte publiée.
    expect(find.text('70 12 34 56'), findsOneWidget);
    expect(find.text('Publié\u00a0: alerte en ligne'), findsOneWidget);
    expect(
      find.text('Signalé par 3 personnes · reçu aussi par 14 personnes'),
      findsOneWidget,
    );
    expect(find.text('faux[.]top/x'), findsOneWidget);
    expect(find.text('Refusé'), findsOneWidget);
    // Réponse de l'équipe : le motif du refus, en mots bienveillants.
    expect(uri.queryParameters['select'], contains('reject_reason'));
    expect(uri.queryParameters['select'], contains('analysis'));
    expect(find.text('Réponse de l’équipe'), findsOneWidget);
    expect(
      find.textContaining('ce n’est pas une arnaque connue'),
      findsOneWidget,
    );

    // Refusé : modifier et renvoyer en examen.
    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Modifier et renvoyer'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MyReportEditScreen), findsOneWidget);
    await tester.tap(find.text('Autre'));
    await tester.enterText(find.byType(TextField), 'Reçu par SMS hier soir');
    await tester.ensureVisible(find.text('Renvoyer pour examen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renvoyer pour examen'));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/compte').last, {
      'action': 'modifier_signalement',
      'id': 'b',
      'motive': 'other',
      'comment': 'Reçu par SMS hier soir',
    });
    expect(find.byType(MyReportEditScreen), findsNothing);

    // Appui long : archiver le signalement publié.
    await tester.longPress(find.text('70 12 34 56'));
    await tester.pumpAndSettle();
    expect(find.text('Modifier et renvoyer'), findsOneWidget);
    await tester.tap(find.text('Archiver').last);
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/compte').last, {
      'action': 'archiver_signalement',
      'id': 'a',
      'archived': true,
    });

    // Supprimer, après confirmation.
    await tester.longPress(find.text('70 12 34 56'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ce signalement\u00a0?'), findsOneWidget);
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/compte').last, {
      'action': 'supprimer_signalement',
      'id': 'a',
    });
  });

  testWidgets('fiche d’un signalement : ce qui a été envoyé, puis modifier', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false)),
      'GET /rest/v1/reports': (
        200,
        [
          {
            ...reportJson(id: 'c'),
            'kind': 'message',
            'element': 'Envoyez 5 000 F au •• •• •• 56',
            'status': 'pending',
          },
          {
            'id': 'd',
            'created_at': '2026-12-01T09:00:00Z',
            'kind': 'phone',
            'element': '70123456',
            'motive': 'mobile_money',
            'status': 'validated',
          },
        ],
      ),
      'POST /functions/v1/compte': (200, {'status': 'ok'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'a@b.bf');
    final row = find.text('2 signalements envoyés');
    await flow.scrollTo(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();

    // Toucher la carte ouvre sa fiche, telle qu'envoyée.
    await tester.tap(find.text('« Envoyez 5 000 F au •• •• •• 56 »'));
    await tester.pumpAndSettle();
    expect(find.byType(MyReportScreen), findsOneWidget);
    expect(find.text('Mon signalement'), findsOneWidget);
    expect(find.text('Ce que vous avez envoyé'), findsOneWidget);
    expect(find.text('Reçu ce matin'), findsOneWidget);
    expect(find.text('Ce que SafeLink vous a montré'), findsOneWidget);
    expect(find.byType(ReportAnalysisView), findsOneWidget);
    // En examen : « Modifier et renvoyer » en bas.
    await tester.tap(find.widgetWithText(FilledButton, 'Modifier et renvoyer'));
    await tester.pumpAndSettle();
    expect(find.byType(MyReportEditScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(MyReportScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(MyReportScreen), findsNothing);

    // Ancien signalement publié : pas d'analyse jointe, pas de modification.
    await tester.tap(find.text('70 12 34 56'));
    await tester.pumpAndSettle();
    expect(
      find.text('Envoyé avant que l’analyse soit jointe aux signalements.'),
      findsOneWidget,
    );
    expect(find.text('Modifier et renvoyer'), findsNothing);
  });

  testWidgets('supprimer le compte : confirmé, puis déconnecté', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false)),
      'GET /rest/v1/reports': (200, <Object?>[]),
      'POST /functions/v1/compte': (200, {'status': 'deleted'}),
    });
    final vault = MemorySessionVault();
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      sessionVault: vault,
    );
    await signInAccount(tester, email: 'a@b.bf');
    // En bas des Paramètres, seulement avec un compte connecté.
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await flow.scrollTo(tester, find.text('Supprimer mon compte'));
    await tester.tap(find.text('Supprimer mon compte'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer votre compte ?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/compte').single, {
      'action': 'supprimer',
    });
    expect(find.text('Compte supprimé.'), findsOneWidget);
    expect(vault.value, isNull);
    expect(find.text('Supprimer mon compte'), findsNothing);
    expect(find.text('Se déconnecter'), findsNothing);
    await flow.scrollTo(tester, find.text('Se connecter ou créer un compte'));
  });

  testWidgets('création de compte : mot de passe à saisir deux fois', (
    tester,
  ) async {
    final server = FakeCommunityTransport();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openAccount(tester);
    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'a@b.bf');
    await tester.enterText(find.byType(TextField).at(2), 'motdepasse8');
    await tester.enterText(find.byType(TextField).at(3), 'motdepasse9');
    await tester.pumpAndSettle();
    expect(
      find.text('Les mots de passe ne sont pas identiques.'),
      findsOneWidget,
    );
    final button = find.widgetWithText(FilledButton, 'Créer mon compte');
    await tester.ensureVisible(button);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byType(TextField).at(3), 'motdepasse8');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    expect(server.bodies('/auth/v1/signup'), isEmpty);
  });

  testWidgets(
    'Paramètres sans compte : ni « Supprimer » ni « Se déconnecter »',
    (tester) async {
      await pumpSafeLinkApp(
        tester,
        communityTransport: FakeCommunityTransport(),
      );
      await openSettings(tester);
      await flow.scrollTo(tester, find.text('Partager SafeLink'));
      expect(find.text('Supprimer mon compte'), findsNothing);
      expect(find.text('Se déconnecter'), findsNothing);
    },
  );

  testWidgets('signalement avec un compte : envoyé avec son jeton', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false)),
      'GET /rest/v1/reports': (200, <Object?>[]),
      'POST /functions/v1/signaler': (201, {'status': 'pending'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'a@b.bf');
    await tapDestination(tester, 'Accueil');
    await flow.enterText(
      tester,
      'Félicitations ! Vous avez gagné 500 000 F. Envoyez 5 000 F de frais au '
      '70 12 34 56 pour recevoir votre gain sur https://orange-bonus.top/gain',
    );
    await flow.analyze(tester, 'Vérifier');
    final button = find.text('Signaler aux autres utilisateurs');
    await flow.scrollTo(tester, button);
    await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.textContaining('Envoyé avec votre compte'), findsOneWidget);
    await tester.ensureVisible(find.text('Envoyer le signalement'));
    await tester.tap(find.text('Envoyer le signalement'));
    await tester.pumpAndSettle();
    final (_, _, headers, _) = server.requests.lastWhere(
      (r) => r.$2.path == '/functions/v1/signaler',
    );
    expect(headers['authorization'], 'Bearer jeton-acces');
  });

  test('session enregistrée : relue avec son nom et son identifiant', () {
    final session = AccountSession.fromJson(
      sessionJson(name: 'Awa', provider: 'google'),
    );
    final again = AccountSession.decode(session.encode());
    expect(again.name, 'Awa');
    expect(again.provider, 'google');
    expect(again.isAdmin, isTrue);
    expect(again.userId, '33333333-3333-3333-3333-333333333333');
    expect(again.displayName, 'Awa');
    expect(AccountSession.fromJson(sessionJson()).displayName, 'admin');
  });
}
