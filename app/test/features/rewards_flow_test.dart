import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_capture.dart';
import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _user = '33333333-3333-3333-3333-333333333333';

Map<String, Object?> rewardsJson({
  int validated = 6,
  int scout = 1,
  int confirmations = 2,
  int pending = 0,
  String? avatar,
}) => {
  'validated': validated,
  'scout': scout,
  'confirmations': confirmations,
  'pending': pending,
  'kinds': 2,
  'photos': 0,
  'avatar_path': avatar,
  'avatar_updated_at': avatar == null ? null : '2026-12-08T20:00:00Z',
};

FakeCommunityTransport rewardsServer(Map<String, Object?> rewards) =>
    FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false, name: 'Awa')),
      'GET /rest/v1/reports': (200, <Object?>[]),
      'POST /rest/v1/rpc/my_rewards': (200, rewards),
      'POST /functions/v1/compte': (
        200,
        {
          'avatar_path': '$_user.png',
          'avatar_updated_at': '2026-12-08T21:00:00Z',
        },
      ),
    });

void main() {
  testWidgets('profil : niveau, points, progression, badges', (tester) async {
    final server = rewardsServer(rewardsJson());
    final semantics = tester.ensureSemantics();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'awa@exemple.bf');
    // 6 × 10 + 5 + 2 × 2 = 69 points : Sentinelle.
    expect(
      find.bySemanticsLabel(RegExp('^Niveau Sentinelle, 69 points')),
      findsOne,
    );
    expect(find.text('Sentinelle'), findsOneWidget);
    expect(find.text('69'), findsOneWidget);
    expect(
      find.textContaining('Encore 81 points pour devenir Gardien'),
      findsOne,
    );
    await flow.scrollTo(tester, find.text('Mes badges'));
    expect(
      find.bySemanticsLabel('Badge obtenu\u00a0: Premier pas'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Badge obtenu\u00a0: Œil de lynx'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Badge à obtenir\u00a0: Pilier')),
      findsOneWidget,
    );
    // Premier passage : rien à fêter.
    expect(find.textContaining('Bravo'), findsNothing);
    // Les Paramètres montrent le niveau.
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Sentinelle · 69 points'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('« Bravo » : nouveaux points, niveau et badges', (tester) async {
    final server = rewardsServer(rewardsJson(validated: 5, confirmations: 0));
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      preferences: {
        'rewards_seen_$_user': jsonEncode({
          'validated': 4,
          'scout': 0,
          'confirmations': 0,
        }),
      },
    );
    await signInAccount(tester, email: 'awa@exemple.bf');
    expect(find.textContaining('Bravo'), findsOneWidget);
    expect(find.text('+15 points'), findsOneWidget);
    expect(find.textContaining('premier à signaler'), findsOneWidget);
    expect(find.textContaining('Nouveau niveau'), findsOneWidget);
    expect(find.text('Nouveau badge\u00a0: Éclaireur'), findsOneWidget);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bravo'), findsNothing);
  });

  testWidgets('nouveau compte : encouragement à signaler', (tester) async {
    final server = rewardsServer(
      rewardsJson(validated: 0, scout: 0, confirmations: 0),
    );
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'awa@exemple.bf');
    expect(find.text('Vigilant'), findsOneWidget);
    expect(find.textContaining('+10 points dès que l’équipe'), findsOneWidget);
  });

  testWidgets('photo de profil : choisie, carrée, envoyée', (tester) async {
    final server = rewardsServer(rewardsJson());
    final capture = FakeCapturePlatform(picked: 'content://photo');
    final original = File('test/fixtures/capture/sms.png').readAsBytesSync();
    capture.files['content://photo'] = original;
    Uint8List? processed;
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      capturePlatform: capture,
      avatarProcessor: (bytes) async {
        processed = bytes;
        return original;
      },
    );
    await signInAccount(tester, email: 'awa@exemple.bf');
    await tester.tap(find.byTooltip('Changer la photo de profil'));
    await tester.pumpAndSettle();
    expect(
      find.text('Visible par vous et par l’équipe SafeLink seulement.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Choisir une photo'));
    await tester.pumpAndSettle();
    expect(processed, original);
    final body = server.bodies('/functions/v1/compte').single;
    expect(body['action'], 'photo');
    expect(body['image'], base64Encode(original));
    expect(find.text('Photo de profil enregistrée.'), findsOneWidget);
  });

  testWidgets('photo de profil affichée, puis retirée', (tester) async {
    final png = File('test/fixtures/capture/sms.png').readAsBytesSync();
    final server = rewardsServer(rewardsJson(avatar: '$_user.png'));
    server.files['/storage/v1/object/authenticated/avatars/$_user.png'] = png;
    final semantics = tester.ensureSemantics();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'awa@exemple.bf');
    expect(
      find.bySemanticsLabel(RegExp('Votre photo de profil')),
      findsWidgets,
    );
    final (_, _, headers, _) = server.requests.firstWhere(
      (r) => r.$2.path.contains('/avatars/'),
    );
    expect(headers['authorization'], 'Bearer jeton-acces');
    await tester.tap(find.byTooltip('Changer la photo de profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirer la photo'));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/compte').single, {
      'action': 'retirer_photo',
    });
    semantics.dispose();
  });

  testWidgets('modifier mon profil : bio, ville, e-mail, mot de passe', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false, name: 'Awa')),
      'GET /rest/v1/reports': (200, <Object?>[]),
      'POST /rest/v1/rpc/my_rewards': (
        200,
        {...rewardsJson(), 'bio': 'Commerçante', 'city': 'Bobo'},
      ),
      'POST /functions/v1/compte': (200, {'status': 'ok'}),
      'PUT /auth/v1/user': (200, userJson(admin: false)),
      'POST /auth/v1/verify': (200, sessionJson(admin: false, name: 'Awa')),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'awa@exemple.bf');
    expect(find.text('Commerçante'), findsOneWidget);
    await tester.tap(find.byTooltip('Modifier mon profil'));
    await tester.pumpAndSettle();

    // Bio et ville remplies, puis enregistrées.
    final fields = find.byType(TextField);
    expect(
      tester.widget<TextField>(fields.at(1)).controller!.text,
      'Commerçante',
    );
    await tester.enterText(fields.at(1), 'Vendeuse au marché');
    await tester.enterText(fields.at(2), 'Ouagadougou');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/compte').last, {
      'action': 'profil',
      'bio': 'Vendeuse au marché',
      'city': 'Ouagadougou',
    });
    expect(find.text('Profil enregistré.'), findsOneWidget);

    // Nouvelle adresse : code envoyé, puis confirmé.
    await flow.scrollTo(tester, find.text('Adresse e-mail'));
    await tester.tap(find.text('Adresse e-mail'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'awa@nouveau.bf');
    await tester.pump();
    await tester.tap(find.text('Recevoir un code'));
    await tester.pumpAndSettle();
    expect(server.bodies('/auth/v1/user').last, {'email': 'awa@nouveau.bf'});
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirmer'));
    await tester.pumpAndSettle();
    expect(server.bodies('/auth/v1/verify').last, {
      'type': 'email_change',
      'email': 'awa@nouveau.bf',
      'token': '123456',
    });
    expect(find.text('Adresse e-mail changée.'), findsOneWidget);

    // Mot de passe : l'actuel vérifié, puis le nouveau.
    await tester.tap(find.text('Changer le mot de passe'));
    await tester.pumpAndSettle();
    final passwords = find.byType(TextField);
    await tester.enterText(passwords.at(0), 'ancien-mdp');
    await tester.enterText(passwords.at(1), 'nouveau-mdp');
    await tester.enterText(passwords.at(2), 'nouveau-mdp');
    await tester.pump();
    final tokens = server.bodies('/auth/v1/token').length;
    await tester.tap(
      find.widgetWithText(FilledButton, 'Enregistrer le mot de passe'),
    );
    await tester.pumpAndSettle();
    expect(server.bodies('/auth/v1/token').length, tokens + 1);
    expect(server.bodies('/auth/v1/token').last['password'], 'ancien-mdp');
    expect(server.bodies('/auth/v1/user').last, {'password': 'nouveau-mdp'});
  });
}
