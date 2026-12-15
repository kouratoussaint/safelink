import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/admin/admin_console.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_mail.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/admin/admin_numbers.dart';
import 'package:safelink/features/community/report_analysis_view.dart';
import 'package:safelink/features/tips/official_number_screen.dart';

import '../helpers/fake_community.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

/// Serveur d'un administrateur, avec les réponses de la console.
FakeCommunityTransport adminServer([Map<String, CommunityReplyLike>? more]) =>
    FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson()),
      'GET /rest/v1/reports': (200, <Object?>[]),
      'POST /rest/v1/rpc/admin_stats': (200, statsJson()),
      'POST /rest/v1/rpc/admin_reports': (
        200,
        [
          {...reportJson(), 'status': 'pending', 'duplicates': 3},
        ],
      ),
      'POST /rest/v1/rpc/admin_users': (
        200,
        [
          adminUserJson(),
          adminUserJson(
            id: '33333333-3333-3333-3333-333333333333',
            email: 'admin@fasosoft.com',
            admin: true,
          ),
        ],
      ),
      'GET /rest/v1/alerts': (
        200,
        [alertJson(notifiedAt: '2026-12-01T10:00:00Z')],
      ),
      'GET /rest/v1/admin_log': (
        200,
        [
          {
            'at': '2026-12-08T11:00:00Z',
            'admin_email': 'admin@fasosoft.com',
            'action': 'role',
            'target_type': 'user',
            'detail': {'admin': true, 'email': 'awa@exemple.bf'},
          },
        ],
      ),
      'POST /functions/v1/admin': (200, {'status': 'ok', 'notified': true}),
      'POST /rest/v1/rpc/admin_mail_settings': (
        200,
        {
          'events': ['signalement', 'retour', 'compte_cree'],
          'moderator_events': ['signalement'],
          'moderators': 2,
          'last_sent': '2026-12-09T22:41:00Z',
          'last_error': null,
        },
      ),
      'POST /rest/v1/rpc/admin_mail_save': (200, <String, Object?>{}),
      ...?more,
    });

typedef CommunityReplyLike = (int, Object?);

Future<void> openConsole(
  WidgetTester tester, {
  String title = 'Console d’administration',
}) async {
  await signInAccount(tester);
  // La console est dans les Paramètres, sous « Mon compte ».
  await tester.tap(find.byTooltip('Retour'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String tab) async {
  // Console à cartes (09/12/2026) : on revient à l'accueil de la console,
  // puis on touche la carte de la partie, qui s'ouvre en plein écran.
  while (find.byType(ConsoleSectionScreen).evaluate().isNotEmpty ||
      find.byType(ContentSectionScreen).evaluate().isNotEmpty ||
      find.byType(AdminNumbersScreen).evaluate().isNotEmpty) {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }
  final card = find
      .descendant(of: find.byType(LumiereTile), matching: find.text(tab))
      .first;
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(card);
  await tester.pumpAndSettle();
}

/// Ouvre une rubrique des contenus (cartes, console du 10/12/2026).
Future<void> openContent(WidgetTester tester, String rubric) async {
  await openTab(tester, 'Contenus');
  final card = find
      .descendant(
        of: find.byType(AdminContentsTab),
        matching: find.text(rubric),
      )
      .first;
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(card);
  await tester.pumpAndSettle();
}

/// Fait défiler l'écran [T] jusqu'à [finder].
Future<void> scrollIn<T>(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    250,
    scrollable: find
        .descendant(of: find.byType(T), matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  // Un message en bas d'écran (« Connecté… ») cacherait les boutons.
  Toaster.of(tester.element(find.byType(T))).clearSnackBars();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tableau de bord : chiffres, graphiques, répartitions', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    expect(find.byType(AdminScreen), findsOneWidget);
    expect(find.text('Console d’administration'), findsOneWidget);
    // Accueil à cartes : salutation, ce qui attend, résumé, parties.
    expect(find.text('Bonjour, admin'), findsOneWidget);
    expect(find.text('À faire'), findsOneWidget);
    expect(find.text('1 signalement à examiner'), findsOneWidget);
    expect(
      find.textContaining('Le plus ancien attend depuis le 06/12/2026'),
      findsOneWidget,
    );
    expect(find.text('1 à examiner'), findsOneWidget);
    for (final card in ['Alertes', 'Comptes', 'Contenus', 'Journal']) {
      expect(
        find.descendant(
          of: find.byType(LumiereTile),
          matching: find.text(card),
        ),
        findsOneWidget,
        reason: card,
      );
    }
    await openTab(tester, 'Résumé');
    // Comparaison avec la période précédente : 12 reçus contre 8.
    expect(
      find.bySemanticsLabel(
        RegExp('Reçus sur la période : 12, 50 % par rapport'),
      ),
      findsOneWidget,
    );
    // Période demandée au serveur, puis changée.
    expect(server.bodies('/rest/v1/rpc/admin_stats').last, {'days': 30});
    await tester.tap(find.text('7 jours'));
    await tester.pumpAndSettle();
    expect(server.bodies('/rest/v1/rpc/admin_stats').last, {'days': 7});
    // Tuiles « bento ».
    await tester.ensureVisible(find.text('Taux de validation'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('À examiner : 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Taux de validation : 75 %'), findsOneWidget);
    await tester.ensureVisible(find.text('Délai moyen d’examen'));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Délai moyen d’examen : 5 h 30'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Comptes actifs (période)'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Comptes : 40'), findsOneWidget);

    // Répartitions et éléments les plus signalés.
    await flow.scrollTo(tester, find.text('Par motif'));
    expect(
      find.bySemanticsLabel(RegExp('Arnaque à l’argent mobile : 8')),
      findsOneWidget,
    );
    await flow.scrollTo(tester, find.text('Par opérateur ou service visé'));
    expect(find.bySemanticsLabel(RegExp('Orange : 7')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Moov : 3')), findsOneWidget);
    await flow.scrollTo(tester, find.text('+226 70 12 34 56'));
    expect(find.text('4 fois · 1 à examiner'), findsOneWidget);
    await flow.scrollTo(tester, find.text('ALERTES LES PLUS REÇUES'));
    await flow.scrollTo(tester, find.text('EXAMENS PAR MEMBRE DE L’ÉQUIPE'));
    expect(find.text('8 examinés, 6 validés'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('signalements : valider avec notification', (tester) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    expect(
      server.bodies('/rest/v1/rpc/admin_reports').last['status_filter'],
      'pending',
    );
    expect(find.text('+226 70 12 34 56'), findsOneWidget);
    expect(find.text('Signalé 3 fois'), findsOneWidget);
    // Toucher la ligne ouvre l'examen en plein écran.
    await tester.tap(find.text('+226 70 12 34 56'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportReviewScreen), findsOneWidget);
    expect(find.text('Commentaire : Reçu ce matin'), findsOneWidget);
    expect(find.text('Ce que SafeLink a vu'), findsOneWidget);
    // L'analyse que la personne a vue, jointe au signalement.
    expect(find.text('Ce que la personne a vu'), findsOneWidget);
    expect(find.byType(ReportAnalysisView), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ReportAnalysisView),
        matching: find.text('« Envoyez 5 000 F au •• •• •• 56 »'),
      ),
      findsOneWidget,
    );
    await scrollIn<ReportReviewScreen>(
      tester,
      find.text('Arnaque au faux gain très probable.'),
    );
    // Indices en mots simples, panneau « Enquête ».
    await scrollIn<ReportReviewScreen>(tester, find.text('Enquête'));
    // Texte proposé, prudent, modifiable.
    await scrollIn<ReportReviewScreen>(
      tester,
      find.textContaining('signalé comme suspect'),
    );
    // « Voir et publier » reste en bas ; l'aperçu montre la notification.
    await tester.tap(find.text('Voir et publier'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertPreviewScreen), findsOneWidget);
    expect(
      find.text('SafeLink · Alertes urgentes · maintenant'),
      findsOneWidget,
    );
    await tester.tap(find.text('Publier et prévenir'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportReviewScreen), findsNothing);
    // Rien n'est envoyé pendant 5 secondes (« Annuler »).
    expect(server.bodies('/functions/v1/admin'), isEmpty);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Alerte publiée et envoyée à tous.'), findsOneWidget);
    final body = server.bodies('/functions/v1/admin').single;
    expect(body['action'], 'valider');
    expect(body['id'], reportJson()['id']);
    expect(body['notifier'], isTrue);
    expect(body['level'], 'danger');
    expect(body['title'], 'Arnaque à l’argent mobile signalée');
    final (_, _, headers, _) = server.requests.lastWhere(
      (r) => r.$2.path == '/functions/v1/admin',
    );
    expect(headers['authorization'], 'Bearer jeton-acces');
  });

  testWidgets('capture d’un signalement : vue, publiée ou non', (tester) async {
    const path = '0f0e0d0c-0b0a-4909-8807-060504030201.png';
    final png = File('test/fixtures/capture/sms.png').readAsBytesSync();
    final server = adminServer({
      'POST /rest/v1/rpc/admin_reports': (
        200,
        [
          {
            ...reportJson(),
            'kind': 'photo',
            'element': 'Envoyez 5 000 F au •• •• •• 56',
            'status': 'pending',
            'image_path': path,
            // Envoyé par une ancienne version : sans analyse jointe.
            'analysis': null,
          },
        ],
      ),
    });
    server.files['/storage/v1/object/authenticated/signalements/$path'] = png;
    final semantics = tester.ensureSemantics();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    // Lue dans le dossier privé, avec le jeton de l'administrateur.
    final (_, _, headers, _) = server.requests.firstWhere(
      (r) => r.$2.path.contains('/signalements/'),
    );
    expect(headers['authorization'], 'Bearer jeton-acces');
    await tester.tap(find.byType(AlertRow));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('Capture envoyée avec le signalement')),
      findsOneWidget,
    );
    expect(
      find.textContaining('Envoyé par une ancienne version de SafeLink'),
      findsOneWidget,
    );
    final publish = find.widgetWithText(
      SwitchListTile,
      'Publier aussi la capture',
    );
    await scrollIn<ReportReviewScreen>(tester, publish);
    expect(tester.widget<SwitchListTile>(publish).value, isTrue);
    // Le texte de l'alerte, repris du signalement, se corrige.
    final text = find.widgetWithText(TextField, 'Texte de l’alerte');
    await scrollIn<ReportReviewScreen>(tester, text);
    expect(find.text('Envoyez 5 000 F au •• •• •• 56'), findsOneWidget);
    await tester.enterText(text, 'Faux message : 5 000 F demandés');
    await tester.pumpAndSettle();
    await scrollIn<ReportReviewScreen>(tester, publish);
    await tester.tap(publish);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voir et publier'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publier et prévenir'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    final body = server.bodies('/functions/v1/admin').single;
    expect(body['action'], 'valider');
    expect(body['sans_image'], isTrue);
    expect(body['texte'], 'Faux message : 5 000 F demandés');
    semantics.dispose();
  });

  testWidgets('signalements : refuser avec une note ; filtres', (tester) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    await tester.tap(find.text('+226 70 12 34 56'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refuser'));
    await tester.pumpAndSettle();
    // Motif en un geste ; la phrase vue par la personne suit le motif.
    expect(find.text('Pourquoi refuser\u00a0?'), findsOneWidget);
    await tester.tap(find.text('Déjà dans les alertes'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('déjà dans les alertes de SafeLink'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).last, 'Doublon');
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Refuser'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/admin').single, {
      'action': 'refuser',
      'ids': [reportJson()['id']],
      'motif': 'duplicate',
      'note': 'Doublon',
    });
    // Filtre « Tous » et recherche.
    await tester.tap(find.text('Tous'));
    await tester.pumpAndSettle();
    expect(
      server.bodies('/rest/v1/rpc/admin_reports').last['status_filter'],
      isNull,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Rechercher (lien, numéro, texte)'),
      '7012',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(server.bodies('/rest/v1/rpc/admin_reports').last['search'], '7012');
  });

  testWidgets('signalements : sélection, refus en lot', (tester) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    await tester.tap(find.text('Sélectionner'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('1 sélectionné'), findsOneWidget);
    await tester.tap(find.text('Refuser (1)'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Refuser'),
      ),
    );
    await tester.pumpAndSettle();
    final body = server.bodies('/functions/v1/admin').single;
    expect(body['ids'], [reportJson()['id']]);
    expect(body['motif'], 'not_scam');
  });

  testWidgets('alertes : nouvelle alerte écrite à la main', (tester) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Alertes');
    expect(find.text('Faux bonus Orange'), findsOneWidget);
    expect(find.textContaining('Notifiée le 01/12/2026'), findsOneWidget);
    await tester.tap(find.text('Nouvelle alerte'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Élément (lien, numéro, nom…)'),
      'faux-wave.top',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Titre'),
      'Faux Wave',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Texte'),
      'Un faux site Wave demande votre code : ne le donnez pas.',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Publier'));
    await tester.pumpAndSettle();
    final body = server.bodies('/functions/v1/admin').single;
    expect(body['action'], 'creer');
    expect(body['kind'], 'link');
    expect(body['element'], 'faux-wave.top');
    expect(body['notifier'], isFalse);
  });

  testWidgets('alertes : modifier, retirer', (tester) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Alertes');
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Titre'),
      'Faux bonus Orange Money',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await tester.pumpAndSettle();
    expect(
      server.bodies('/functions/v1/admin').last['title'],
      'Faux bonus Orange Money',
    );
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Retirer'));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/admin').last, {
      'action': 'retirer',
      'id': alertJson()['id'],
    });
  });

  testWidgets('comptes : liste, rendre administrateur ; soi-même exclu', (
    tester,
  ) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Comptes');
    await flow.scrollTo(tester, find.textContaining('(vous)'));
    await flow.scrollTo(tester, find.text('Awa'));
    expect(find.textContaining('3 signalements'), findsWidgets);
    await tester.tap(find.text('Awa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rendre modérateur (signalements et alertes)'));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/admin').single, {
      'action': 'role',
      'id': '44444444-4444-4444-4444-444444444444',
      'role': 'moderateur',
    });
  });

  testWidgets('modérateur : signalements et alertes, ni comptes ni journal', (
    tester,
  ) async {
    final server = adminServer({
      'POST /auth/v1/token': (200, sessionJson(role: 'moderateur')),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester, title: 'Console de modération');
    expect(find.text('Console de modération'), findsOneWidget);
    Finder card(String name) => find.descendant(
      of: find.byType(LumiereTile),
      matching: find.text(name),
    );
    expect(card('Signalements'), findsOneWidget);
    expect(card('Comptes'), findsNothing);
    expect(card('Journal'), findsNothing);
    expect(card('Réglages de l’appli'), findsNothing);
    // Notifications : chacun règle son téléphone (pas les e-mails).
    expect(card('Notifications'), findsOneWidget);
    // Pas de chiffres sur les comptes.
    await openTab(tester, 'Résumé');
    expect(find.text('Comptes actifs (période)'), findsNothing);
    await openTab(tester, 'Signalements');
    expect(find.text('+226 70 12 34 56'), findsOneWidget);
  });

  testWidgets(
    "courriels de l'équipe : un réglage pour soi, un pour les modérateurs",
    (tester) async {
      final server = adminServer();
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester);
      await openTab(tester, 'Notifications');
      expect(find.byType(AdminMailTab), findsOneWidget);
      expect(find.text('Pour moi'), findsOneWidget);
      expect(find.textContaining('Dernier e-mail envoyé'), findsOneWidget);
      SwitchListTile tile(String title) => tester.widget<SwitchListTile>(
        find.ancestor(
          of: find.text(title),
          matching: find.byType(SwitchListTile),
        ),
      );
      expect(tile('Nouveau signalement').value, isTrue);
      expect(tile('Signalement renvoyé').value, isFalse);
      // L'interrupteur change tout de suite ; le réglage part en arrière-plan.
      await tester.tap(find.text('Signalement renvoyé'));
      await tester.pump();
      expect(tile('Signalement renvoyé').value, isTrue);
      await tester.pumpAndSettle();
      expect(tile('Signalement renvoyé').value, isTrue);
      expect(server.bodies('/rest/v1/rpc/admin_mail_save').last, {
        'p_events': [
          'signalement',
          'signalement_renvoye',
          'retour',
          'compte_cree',
        ],
        'p_moderator_events': ['signalement'],
      });
      // Réglage des modérateurs : à part.
      await tester.tap(find.text('Pour les modérateurs'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 modérateurs.'), findsOneWidget);
      expect(tile('Nouveau signalement').value, isTrue);
      expect(tile('Signalement renvoyé').value, isFalse);
      expect(tile('Nouveau compte').value, isFalse);
      await tester.tap(find.text('Nouveau signalement'));
      await tester.pumpAndSettle();
      expect(server.bodies('/rest/v1/rpc/admin_mail_save').last, {
        'p_events': [
          'signalement',
          'signalement_renvoye',
          'retour',
          'compte_cree',
        ],
        'p_moderator_events': <String>[],
      });
      expect(find.textContaining('ne reçoivent aucun e-mail'), findsOneWidget);
      // Retour à son propre réglage : inchangé.
      await tester.tap(find.text('Pour moi'));
      await tester.pumpAndSettle();
      expect(tile('Nouveau signalement').value, isTrue);
      expect(tile('Nouveau compte').value, isTrue);
      // E-mail d'essai.
      await scrollIn<AdminMailTab>(
        tester,
        find.text('Envoyer un e-mail d’essai'),
      );
      await tester.tap(find.text('Envoyer un e-mail d’essai'));
      await tester.pumpAndSettle();
      expect(server.bodies('/functions/v1/admin').last, {
        'action': 'courriels_essai',
      });
      expect(find.textContaining('E-mail d’essai demandé'), findsOneWidget);
    },
  );

  testWidgets('courriels : échec de l’enregistrement, l’interrupteur revient', (
    tester,
  ) async {
    final server = adminServer({
      'POST /rest/v1/rpc/admin_mail_save': (503, <String, Object?>{}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Notifications');
    SwitchListTile tile(String title) => tester.widget<SwitchListTile>(
      find.ancestor(
        of: find.text(title),
        matching: find.byType(SwitchListTile),
      ),
    );
    await tester.tap(find.text('Signalement renvoyé'));
    await tester.pumpAndSettle();
    expect(tile('Signalement renvoyé').value, isFalse);
    expect(find.textContaining('Réglage non enregistré'), findsOneWidget);
  });

  testWidgets('numéros officiels : liste, modification, ajout', (tester) async {
    final row = {
      'id': 'wave',
      'name': 'Wave',
      'purpose': 'Service client, appel gratuit',
      'display': '80 00 12 57',
      'dial': '80001257',
      'source': 'https://apps.apple.com/app/id1523884528',
      'sort': 10,
      'published': true,
    };
    final server = adminServer({
      'GET /rest/v1/official_numbers': (200, [row]),
      'POST /rest/v1/rpc/admin_number_save': (200, {'id': 'wave'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openContent(tester, 'Numéros officiels');
    expect(find.byType(AdminNumbersScreen), findsOneWidget);
    // Toucher la ligne ouvre la fiche : état, aperçu, puis « Modifier ».
    await tester.tap(find.text('Wave'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminNumberFicheScreen), findsOneWidget);
    expect(find.textContaining('Affiché dans'), findsOneWidget);
    expect(find.text('Ce que voient les utilisateurs'), findsOneWidget);
    expect(find.byType(OfficialNumberView), findsOneWidget);
    expect(find.text('Relevé sur apps.apple.com'), findsOneWidget);
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminNumberEditScreen), findsOneWidget);
    // Un code USSD est refusé.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Numéro composé'),
      '*144#',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chiffres seulement, avec'), findsOneWidget);
    expect(server.bodies('/rest/v1/rpc/admin_number_save'), isEmpty);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Numéro composé'),
      '80001258',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(server.bodies('/rest/v1/rpc/admin_number_save').last, {
      'p_id': 'wave',
      'p_name': 'Wave',
      'p_purpose': 'Service client, appel gratuit',
      'p_display': '80 00 12 57',
      'p_dial': '80001258',
      'p_source': 'https://apps.apple.com/app/id1523884528',
      'p_published': true,
    });
    expect(find.byType(AdminNumberEditScreen), findsNothing);
    // La fiche se ferme aussi : retour à la liste.
    expect(find.byType(AdminNumberFicheScreen), findsNothing);
    // « Masquer » depuis la fiche.
    await tester.tap(find.text('Wave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masquer'));
    await tester.pumpAndSettle();
    expect(
      server.bodies('/rest/v1/rpc/admin_number_save').last['p_published'],
      false,
    );
    expect(find.byType(AdminNumberFicheScreen), findsNothing);
    // Nouveau numéro : identifiant tiré de la marque.
    await tester.tap(find.text('Ajouter un numéro'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Marque'),
      'Orange Money',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'À quoi il sert'),
      'Bloquer le compte',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Numéro affiché'),
      '127',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Numéro composé'),
      '127',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Source officielle'),
      'https://www.orange.bf/fr/codes-utiles-new.html',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(
      server.bodies('/rest/v1/rpc/admin_number_save').last['p_id'],
      'orange-money',
    );
  });

  testWidgets('export CSV : signalements et statistiques', (tester) async {
    final server = adminServer();
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      outgoingShare: outgoing,
    );
    await openConsole(tester);
    await tester.tap(find.byTooltip('Exporter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exporter les signalements (CSV)'));
    await tester.pumpAndSettle();
    final (bytes, name, mime) = outgoing.files.single;
    expect(name, startsWith('safelink-signalements-'));
    expect(mime, 'text/csv');
    final csv = utf8.decode(bytes.sublist(3));
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    expect(csv, startsWith('date;type;element;'));
    // « +… » pourrait être lu comme une formule par un tableur : neutralisé.
    expect(csv, contains("phone;'+22670123456;"));
    await tester.tap(find.byTooltip('Exporter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exporter les statistiques (CSV)'));
    await tester.pumpAndSettle();
    final stats = utf8.decode(outgoing.files.last.$1.sublist(3));
    expect(stats, contains('operateur;orange;7;'));
    expect(stats, contains('signalements;period;12;8'));
  });

  testWidgets('comptes : supprimer après confirmation', (tester) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Comptes');
    await flow.scrollTo(tester, find.text('Awa'));
    await tester.tap(find.text('Awa'));
    await tester.pumpAndSettle();
    final delete = find.widgetWithText(FilledButton, 'Supprimer le compte');
    await scrollIn<AccountDetailScreen>(tester, delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.textContaining('awa@exemple.bf'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();
    expect(
      server.bodies('/functions/v1/admin').single['action'],
      'supprimer_compte',
    );
  });

  testWidgets('journal : qui a fait quoi', (tester) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Journal');
    expect(
      find.text('admin@fasosoft.com a nommé un administrateur'),
      findsOneWidget,
    );
    expect(find.textContaining('awa@exemple.bf'), findsOneWidget);
  });

  testWidgets('action refusée sur soi-même : message clair', (tester) async {
    final server = adminServer({
      'POST /functions/v1/admin': (400, {'error': 'SELF'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Comptes');
    await flow.scrollTo(tester, find.text('Awa'));
    await tester.tap(find.text('Awa'));
    await tester.pumpAndSettle();
    final block = find.text('Bloquer le compte');
    await scrollIn<AccountDetailScreen>(tester, block);
    await tester.tap(block);
    await tester.pumpAndSettle();
    expect(find.text('Impossible sur votre propre compte.'), findsOneWidget);
  });

  testWidgets('chargement impossible : réessayer', (tester) async {
    final server = adminServer({'POST /rest/v1/rpc/admin_stats': (500, null)});
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Résumé');
    expect(
      find.text('Chargement impossible. Vérifiez la connexion.'),
      findsOneWidget,
    );
    expect(find.text('Réessayer'), findsOneWidget);
  });

  test('statistiques : taux de validation et valeurs manquantes', () {
    final stats = AdminStats.fromJson(statsJson());
    expect(stats.validationRate, 0.75);
    expect(stats.perDay, hasLength(3));
    expect(stats.top.single.count, 4);
    expect(AdminStats.fromJson(const {}).validationRate, isNull);
    final user = AdminUser.fromJson(
      adminUserJson(bannedUntil: '2126-01-01T00:00:00Z'),
    );
    expect(user.blockedAt(DateTime(2026, 12, 8)), isTrue);
  });
}
