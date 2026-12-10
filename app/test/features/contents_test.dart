import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/admin/console_form.dart';

import '../helpers/fake_capture.dart';
import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'admin_console_test.dart'
    show adminServer, openConsole, openContent, openTab;
import 'analysis_flow_test.dart' as flow;

Map<String, Object?> scamJson({
  String id = 'faux-bonus-orange',
  bool published = true,
}) => {
  'id': id,
  'title': 'Faux bonus Orange Money',
  'summary': 'Un SMS promet un bonus : ne composez aucun code.',
  'signs': ['Un bonus inattendu', 'Un code à composer'],
  'since': '2026-12-08',
  'source': 'BCLCC, 8 décembre 2026',
  'published': published,
};

List<Map<String, Object?>> settingsJson({
  bool maintenance = false,
  int minBuild = 0,
  bool reports = true,
}) => [
  {
    'key': 'maintenance',
    'value': {'active': maintenance, 'message': 'Retour prévu à 20 h.'},
  },
  {
    'key': 'min_version',
    'value': {'build': minBuild, 'message': ''},
  },
  {
    'key': 'features',
    'value': {'signalements': reports, 'audit_ia': true, 'photos': true},
  },
];

void main() {
  testWidgets('arnaque publiée depuis la console : dans les Alertes', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/scam_alerts': (200, [scamJson()]),
    });
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      now: DateTime(2026, 12, 9),
    );
    await tapDestination(tester, 'Alertes');
    expect(find.text('Arnaques du moment'), findsOneWidget);
    await tester.tap(find.text('Faux bonus Orange Money'));
    await tester.pumpAndSettle();
    expect(find.text('Un code à composer'), findsOneWidget);
  });

  testWidgets('arnaque avec une image : sur la carte et dans la fiche', (
    tester,
  ) async {
    const path = '22222222-2222-2222-2222-222222222222.png';
    final semantics = tester.ensureSemantics();
    final server =
        FakeCommunityTransport({
            'GET /rest/v1/scam_alerts': (
              200,
              [
                {
                  ...scamJson(),
                  'image_path': path,
                  'image_alt': 'Capture du faux SMS',
                },
              ],
            ),
          })
          ..files['/storage/v1/object/public/contenus/$path'] = File(
            'test/fixtures/capture/sms.png',
          ).readAsBytesSync();
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      now: DateTime(2026, 12, 9),
    );
    await tapDestination(tester, 'Alertes');
    expect(
      server.requests.where(
        (r) => r.$2.path == '/storage/v1/object/public/contenus/$path',
      ),
      isNotEmpty,
    );
    await tester.tap(find.text('Faux bonus Orange Money'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Capture du faux SMS'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Accueil : maintenance et annonce, que l’on peut fermer', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/app_settings': (200, settingsJson(maintenance: true)),
      'GET /rest/v1/announcements': (
        200,
        [
          {
            'id': '77777777-7777-7777-7777-777777777777',
            'title': 'Nouvelle arnaque au faux agent',
            'body':
                'Un faux agent Orange appelle pour « débloquer » votre compte.',
            'level': 'important',
          },
        ],
      ),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    expect(find.text('Maintenance en cours'), findsOneWidget);
    expect(find.text('Retour prévu à 20 h.'), findsOneWidget);
    expect(find.text('Nouvelle arnaque au faux agent'), findsOneWidget);
    await tester.tap(find.byTooltip('Fermer l’annonce'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle arnaque au faux agent'), findsNothing);
    // La maintenance, elle, reste affichée.
    expect(find.text('Maintenance en cours'), findsOneWidget);
  });

  testWidgets('signalements suspendus à distance : pas de bouton', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/app_settings': (200, settingsJson(reports: false)),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await flow.enterText(
      tester,
      'Félicitations ! Vous avez gagné 500 000 F. Envoyez 5 000 F de frais au '
      '70 12 34 56 sur https://orange-bonus.top/gain',
    );
    await flow.analyze(tester, 'Vérifier');
    await flow.scrollTo(tester, find.text('Nouvelle analyse'));
    expect(find.text('Signaler aux autres utilisateurs'), findsNothing);
  });

  testWidgets('alerte épinglée : en tête, avec son repère', (tester) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/alerts': (
        200,
        [
          {
            ...alertJson(),
            'pinned': true,
            'expires_at': '2026-12-31T00:00:00Z',
          },
        ],
      ),
    });
    final semantics = tester.ensureSemantics();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Alertes');
    expect(find.bySemanticsLabel(RegExp('Épinglée')), findsWidgets);
    final (_, uri, _, _) = server.requests.firstWhere(
      (r) => r.$2.path == '/rest/v1/alerts',
    );
    expect(uri.queryParameters['order'], 'pinned.desc,published_at.desc');
    await tester.tap(find.text('Faux bonus Orange'));
    await tester.pumpAndSettle();
    expect(find.text('Jusqu’au 31/12/2026'), findsOneWidget);
    semantics.dispose();
  });

  group('console : contenus', () {
    testWidgets('nouvelle arnaque du moment, puis annonce', (tester) async {
      final server = adminServer({
        'GET /rest/v1/scam_alerts': (200, [scamJson(published: false)]),
        'GET /rest/v1/announcements': (200, <Object?>[]),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester);
      await openContent(tester, 'Arnaques du moment');
      expect(find.textContaining('retirée'), findsOneWidget);
      await tester.tap(find.text('Nouvelle arnaque du moment'));
      await tester.pumpAndSettle();
      // Formulaire en plein écran (10/12/2026).
      final fields = find.descendant(
        of: find.byType(ConsoleFormPage),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'Faux agent Wave');
      await tester.enterText(
        fields.at(1),
        'Un faux agent Wave demande votre code secret par téléphone.',
      );
      await tester.enterText(
        fields.at(2),
        'On demande le code\n\nAppel urgent',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Publier'));
      await tester.pumpAndSettle();
      expect(server.bodies('/functions/v1/admin').last, {
        'action': 'arnaque_enregistrer',
        'title': 'Faux agent Wave',
        'summary':
            'Un faux agent Wave demande votre code secret par téléphone.',
        'signs': ['On demande le code', 'Appel urgent'],
        'published': true,
        'publish_at': null,
        'image_path': null,
        'image_alt': null,
      });

      await openContent(tester, 'Annonces');
      await tester.tap(find.text('Nouvelle annonce'));
      await tester.pumpAndSettle();
      final inDialog = find.descendant(
        of: find.byType(ConsoleFormPage),
        matching: find.byType(TextField),
      );
      await tester.enterText(inDialog.at(0), 'Bonne année');
      await tester.enterText(
        inDialog.at(1),
        'Restez vigilants pendant les fêtes : les arnaques augmentent.',
      );
      final publish = find.widgetWithText(FilledButton, 'Publier');
      await tester.ensureVisible(publish);
      await tester.pumpAndSettle();
      await tester.tap(publish);
      await tester.pumpAndSettle();
      final announcement = server.bodies('/functions/v1/admin').last;
      expect(announcement['action'], 'annonce_enregistrer');
      expect(announcement['level'], 'info');
      expect(announcement['ends_at'], isA<String>());
    });

    testWidgets('arnaque du moment avec une image et sa description', (
      tester,
    ) async {
      const path = '22222222-2222-2222-2222-222222222222.png';
      final png = File('test/fixtures/capture/sms.png').readAsBytesSync();
      final capture = FakeCapturePlatform(picked: 'content://image');
      capture.files['content://image'] = png;
      final server = adminServer({
        'GET /rest/v1/scam_alerts': (200, <Object?>[]),
        'GET /rest/v1/announcements': (200, <Object?>[]),
        'POST /functions/v1/admin': (200, {'image_path': path}),
      })..files['/storage/v1/object/public/contenus/$path'] = png;
      Uint8List? prepared;
      await pumpSafeLinkApp(
        tester,
        communityTransport: server,
        capturePlatform: capture,
        contentImageProcessor: (bytes) async => prepared = bytes,
      );
      await openConsole(tester);
      await openContent(tester, 'Arnaques du moment');
      await tester.tap(find.text('Nouvelle arnaque du moment'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(ConsoleFormPage),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'Fausse vente de motos');
      await tester.enterText(
        fields.at(1),
        'On demande des frais d’inscription par WhatsApp.',
      );
      final pick = find.text('Choisir une image');
      await tester.ensureVisible(pick);
      await tester.pumpAndSettle();
      await tester.tap(pick);
      await tester.pumpAndSettle();
      expect(prepared, png);
      final upload = server.bodies('/functions/v1/admin').last;
      expect(upload['action'], 'image_envoyer');
      expect(upload['dossier'], 'contenus');
      // Sans description, pas de publication.
      final publish = find.widgetWithText(FilledButton, 'Publier');
      expect(tester.widget<FilledButton>(publish).onPressed, isNull);
      expect(find.text('Décrivez l’image en quelques mots.'), findsOneWidget);
      await tester.enterText(fields.last, 'Capture du faux message WhatsApp');
      await tester.pumpAndSettle();
      await tester.ensureVisible(publish);
      await tester.pumpAndSettle();
      await tester.tap(publish);
      await tester.pumpAndSettle();
      final saved = server.bodies('/functions/v1/admin').last;
      expect(saved['action'], 'arnaque_enregistrer');
      expect(saved['image_path'], path);
      expect(saved['image_alt'], 'Capture du faux message WhatsApp');
    });

    testWidgets('réglages : maintenance (administrateur seulement)', (
      tester,
    ) async {
      final server = adminServer({
        'GET /rest/v1/scam_alerts': (200, <Object?>[]),
        'GET /rest/v1/announcements': (200, <Object?>[]),
        'GET /rest/v1/app_settings': (200, settingsJson()),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester);
      // Réglages de l'appli : leur propre partie (10/12/2026).
      await openTab(tester, 'Réglages de l’appli');
      expect(find.text('L’appli fonctionne normalement'), findsOneWidget);
      await tester.tap(find.widgetWithText(SwitchListTile, 'Maintenance'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, 'Retour à 20 h');
      // Confirmation forte : il faut recopier MAINTENANCE.
      final activate = find.widgetWithText(
        FilledButton,
        'Activer la maintenance',
      );
      expect(tester.widget<FilledButton>(activate).onPressed, isNull);
      await tester.enterText(fields.last, 'maintenance');
      await tester.pumpAndSettle();
      await tester.tap(activate);
      await tester.pumpAndSettle();
      expect(server.bodies('/functions/v1/admin').last, {
        'action': 'reglage',
        'key': 'maintenance',
        'value': {'active': true, 'message': 'Retour à 20 h'},
      });
    });

    testWidgets('modérateur : contenus, sans les réglages', (tester) async {
      final server = adminServer({
        'POST /auth/v1/token': (200, sessionJson(role: 'moderateur')),
        'GET /rest/v1/scam_alerts': (200, <Object?>[]),
        'GET /rest/v1/announcements': (200, <Object?>[]),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester, title: 'Console de modération');
      await openTab(tester, 'Contenus');
      expect(find.text('Arnaques du moment'), findsOneWidget);
      expect(find.text('Annonces'), findsOneWidget);
      // Ni marques ni numéros pour un modérateur.
      expect(find.text('Marques et applis officielles'), findsNothing);
      expect(find.text('Numéros officiels'), findsNothing);
    });

    testWidgets('alerte : épingler, puis date de fin', (tester) async {
      final server = adminServer();
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester);
      await openTab(tester, 'Alertes');
      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Épingler en tête'));
      await tester.pumpAndSettle();
      expect(server.bodies('/functions/v1/admin').last, {
        'action': 'epingler',
        'id': alertJson()['id'],
        'pinned': true,
      });
      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Date de fin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('7 jour(s)'));
      await tester.pumpAndSettle();
      final body = server.bodies('/functions/v1/admin').last;
      expect(body['action'], 'expiration');
      final end = DateTime.parse(body['expires_at']! as String);
      expect(
        end.difference(DateTime.now().toUtc()).inDays,
        inInclusiveRange(6, 7),
      );
    });
  });
}
