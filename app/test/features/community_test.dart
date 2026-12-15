import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/community/alert_detail_screen.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/report_analysis.dart';
import 'package:safelink/features/community/report_analysis_view.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

import '../helpers/fake_capture.dart';
import '../helpers/fake_community.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'capture_flow_test.dart' as capture;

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

    test('analyse jointe : relue comme envoyée, sans entrées vides', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        scam,
      );
      final analysis = ReportAnalysis.fromOutcome(
        outcome,
        lookupAppLocalizations(const Locale('fr')),
        version: 'abc1234',
      );
      expect(analysis.level, 'danger');
      expect(analysis.version, 'abc1234');
      expect(analysis.reasons, isNotEmpty);
      expect(analysis.phrases.length, lessThanOrEqualTo(6));
      final json = analysis.toJson();
      final back = ReportAnalysis.fromJson(jsonDecode(jsonEncode(json)))!;
      expect(back.toJson(), json);
      expect(ReportAnalysis.fromJson(null), isNull);
      expect(ReportAnalysis.fromJson(const <String, Object?>{}), isNull);
      // Le brouillon l'emporte dans « analyse ».
      final draft = reportCandidates(outcome).first.withAnalysis(analysis);
      final body = draft.toJson(installation: 'a' * 32, appVersion: 'abc');
      expect(body['analyse'], json);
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

    test('photo d’écran : élément et extrait trop longs coupés à un mot', () {
      // Une « phrase » lue sur une photo d'écran (page X) peut dépasser
      // les 500 caractères acceptés par le serveur (refus 400, 14/12/2026).
      final long = List.filled(120, 'Bookmarks  Creator\nStudio').join(' ');
      final draft = ReportDraft(
        kind: ReportKind.photo,
        element: long,
        excerpt: long,
        level: 'danger',
        motive: ReportMotive.impersonation,
      );
      final body = draft.toJson(installation: 'a' * 32, appVersion: 'abc');
      final element = body['element']! as String;
      final excerpt = body['excerpt']! as String;
      expect(element.length, lessThanOrEqualTo(maxReportElement));
      expect(excerpt.length, lessThanOrEqualTo(maxReportExcerpt));
      expect(element, endsWith('…'));
      expect(element, isNot(contains('  ')));
      // Coupé à la fin d'un mot.
      final flat = long.replaceAll(RegExp(r'\s+'), ' ');
      final kept = element.substring(0, element.length - 1);
      expect(flat.startsWith(kept), isTrue);
      expect(flat[kept.length], ' ');
      // Un texte court passe tel quel ; un lien n'est jamais coupé.
      expect(clipReportText('Vous avez gagné', 500), 'Vous avez gagné');
      const link = ReportDraft(
        kind: ReportKind.link,
        element: 'https://faux.top/a',
        level: 'danger',
        motive: ReportMotive.fakeSite,
      );
      expect(
        link.toJson(installation: 'a' * 32, appVersion: 'abc')['element'],
        'https://faux.top/a',
      );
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
    // L'analyse vue part avec le signalement (« Signalement complet »).
    expect(find.text('Joint au signalement'), findsOneWidget);
    expect(find.text('Le résultat\u00a0: Danger'), findsOneWidget);
    await tester.ensureVisible(find.text('Voir'));
    await tester.tap(find.text('Voir'));
    await tester.pumpAndSettle();
    expect(find.text('Ce qui sera envoyé'), findsOneWidget);
    expect(find.byType(ReportAnalysisView), findsOneWidget);
    Navigator.of(tester.element(find.byType(ReportAnalysisView))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(ReportSheet), findsOneWidget);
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
      'analyse',
    });
    expect(body['excerpt'], isNot(contains('12 34')));
    final analyse = body['analyse']! as Map<String, Object?>;
    expect(analyse['v'], 1);
    expect(analyse['level'], 'danger');
    expect(analyse['reasons'], isNotEmpty);
    expect(analyse['phrases'], isNotEmpty);
    expect(analyse['links'], isNotEmpty);
    // Ni le numéro en clair, ni autre chose que l'analyse.
    expect(jsonEncode(analyse), isNot(contains('12 34 56')));
    expect(jsonEncode(analyse), isNot(contains('70123456')));
  });

  testWidgets('capture vérifiée : jointe floutée, revue avant l’envoi', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /functions/v1/signaler': (201, {'status': 'pending'}),
    });
    final redacted = File('test/fixtures/capture/sms.png').readAsBytesSync();
    CaptureAttachment? received;
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      capturePlatform: FakeCapturePlatform(
        images: {'content://a': capture.sms},
        picked: 'content://a',
      ),
      photoRedactor: (attachment) async {
        received = attachment;
        return redacted;
      },
    );
    await capture.openCapture(tester);
    await capture.pickCapture(tester);
    await openReport(tester);
    // La capture d'abord : l'arnaque telle qu'elle a été reçue.
    final photo = find.text('La capture d’écran (numéros floutés)');
    expect(photo, findsOneWidget);
    expect(
      tester
          .widget<RadioGroup<ReportDraft>>(find.byType(RadioGroup<ReportDraft>))
          .groupValue
          ?.kind,
      ReportKind.photo,
    );
    // Préparée avec les mots lus et leur place, montrée avant l'envoi.
    expect(received?.layout, isNotNull);
    expect(find.textContaining('numéros, codes et adresses e-mail'), findsOne);
    // Le texte lu sur l'image se corrige avant l'envoi (14/12/2026).
    final text = find.widgetWithText(TextField, 'Texte de l’alerte');
    await tester.ensureVisible(text);
    expect(find.textContaining('Lu sur l’image'), findsOneWidget);
    await tester.enterText(text, 'Faux message : on demande 5 000 F');
    await tester.pumpAndSettle();
    expect(find.textContaining('Corrigé par vous'), findsOneWidget);
    expect(find.text('Remettre le texte lu sur l’image'), findsOneWidget);
    await tester.ensureVisible(find.text('Envoyer le signalement'));
    await tester.tap(find.text('Envoyer le signalement'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Merci'), findsOneWidget);
    final body = server.bodies('/functions/v1/signaler').single;
    expect(body['kind'], 'photo');
    expect(body['image'], base64Encode(redacted));
    expect(body['element'], 'Faux message : on demande 5 000 F');
    expect(body['excerpt'], 'Faux message : on demande 5 000 F');
  });

  testWidgets('capture sans mots placés : pas de capture proposée', (
    tester,
  ) async {
    final server = FakeCommunityTransport();
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      capturePlatform: FakeCapturePlatform(
        images: {
          'content://a': CaptureRead(
            text: capture.sms.text,
            confidence: 91,
            path: capture.sms.path,
          ),
        },
        picked: 'content://a',
      ),
    );
    await capture.openCapture(tester);
    await capture.pickCapture(tester);
    await openReport(tester);
    expect(find.text('La capture d’écran (numéros floutés)'), findsNothing);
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
    await tapDestination(tester, 'Alertes');
    expect(find.byType(CommunityAlertsScreen), findsOneWidget);
    expect(find.text('Faux bonus Orange'), findsOneWidget);
    // DA « Lumière », piste C : mise en garde, niveau écrit, description,
    // méta ; le lien n'apparaît jamais en clair.
    expect(find.text('Vérifiez toujours avant d’agir.'), findsOneWidget);
    expect(find.text('DANGER'), findsOneWidget);
    expect(
      find.text('Un faux site promet un bonus : ne payez rien.'),
      findsOneWidget,
    );
    expect(find.textContaining('Signalé par 1 personne'), findsOneWidget);
    expect(find.textContaining('orange-bonus.top'), findsNothing);
    expect(find.text('Vous avez reçu une arnaque\u00a0?'), findsOneWidget);
    // Lecture publique : la clé publique seulement, pas de compte.
    final (_, _, headers, _) = server.requests.firstWhere(
      (r) => r.$2.path == '/rest/v1/alerts',
    );
    expect(headers['authorization'], 'Bearer ${headers['apikey']}');
  });

  testWidgets('alertes compactes : chaque type tel qu’analysé, filtres', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/alerts': (
        200,
        [
          alertJson(reportsCount: 3, confirmations: 4),
          alertJson(
            id: '33333333-3333-3333-3333-333333333333',
            kind: 'message',
            title: 'Faux proche en détresse',
            element: 'Maman',
            excerpt: 'Maman c’est moi, envoie 20 000 F sur ce numéro',
          ),
          alertJson(
            id: '44444444-4444-4444-4444-444444444444',
            kind: 'phone',
            title: 'Faux agent Orange Money',
            element: '+22670123456',
          ),
          alertJson(
            id: '55555555-5555-5555-5555-555555555555',
            kind: 'app',
            title: 'Fausse appli de prêt',
            element: 'Prêt Rapide BF',
          ),
        ],
      ),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Alertes');
    expect(find.textContaining('Signalé par 7 personnes'), findsOneWidget);
    // Le message en bulle dans la vignette.
    expect(
      find.text('Maman c’est moi, envoie 20 000 F sur ce numéro'),
      findsOneWidget,
    );
    // Filtres avec compteurs : seulement les messages.
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(find.text('Faux proche en détresse'), findsOneWidget);
    expect(find.text('Faux bonus Orange'), findsNothing);
    expect(find.text('Faux agent Orange Money'), findsNothing);
    await tester.tap(find.text('Toutes'));
    await tester.pumpAndSettle();
    expect(find.text('Faux bonus Orange'), findsOneWidget);
    // Recherche dans les titres, textes et éléments.
    await tester.enterText(find.byType(TextField), 'prêt');
    await tester.pumpAndSettle();
    expect(find.text('Fausse appli de prêt'), findsOneWidget);
    expect(find.text('Faux bonus Orange'), findsNothing);
  });

  testWidgets('alerte « photo » : la capture floutée, puis sa fiche', (
    tester,
  ) async {
    const path = '0f0e0d0c-0b0a-4909-8807-060504030201.png';
    final png = File('test/fixtures/capture/sms.png').readAsBytesSync();
    final server = FakeCommunityTransport(
      {
        'GET /rest/v1/alerts': (
          200,
          [
            alertJson(
              kind: 'photo',
              title: 'Faux service client Orange',
              element: 'Votre compte Orange Money sera suspendu',
              excerpt: scam,
              imagePath: path,
            ),
            alertJson(
              id: '66666666-6666-6666-6666-666666666666',
              kind: 'photo',
              title: 'Capture publiée sans image',
              element: 'Envoyez 5 000 F au •• •• •• 56',
            ),
          ],
        ),
      },
      {'/storage/v1/object/public/alertes/$path': png},
    );
    final semantics = tester.ensureSemantics();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Alertes');
    expect(find.byType(Image), findsWidgets);
    // Sans image publiée : le texte lu, en bulle.
    expect(find.text('Envoyez 5 000 F au •• •• •• 56'), findsOneWidget);
    // Lue dans le dossier public, avec la clé publique seulement.
    final (_, _, headers, _) = server.requests.firstWhere(
      (r) => r.$2.path.contains('/alertes/'),
    );
    expect(headers['authorization'], 'Bearer ${headers['apikey']}');
    await tester.tap(find.text('Faux service client Orange'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDetailScreen), findsOneWidget);
    expect(find.text('Tel qu’il a été reçu'), findsOneWidget);
    // Le texte lu est expliqué comme un message.
    await flow.scrollTo(tester, find.text('Pourquoi c’est une arnaque'));
    semantics.dispose();
  });

  testWidgets('fiche d’une alerte : explication, « Je l’ai reçu aussi »', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/alerts': (
        200,
        [
          alertJson(
            kind: 'message',
            title: 'Faux gain Orange',
            element: 'gain',
            excerpt: scam,
            reportsCount: 2,
          ),
        ],
      ),
      'POST /functions/v1/confirmer': (200, {'confirmations': 1}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Alertes');
    await tester.tap(find.text('Faux gain Orange'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDetailScreen), findsOneWidget);
    expect(find.text('Tel qu’il a été reçu'), findsOneWidget);
    expect(find.text('Signalé par 2 personnes'), findsOneWidget);
    // Expliqué avec les mots des résultats de SafeLink.
    await flow.scrollTo(tester, find.text('Pourquoi c’est une arnaque'));
    final received = find.text('Je l’ai reçu aussi');
    await flow.scrollTo(tester, received);
    await Scrollable.ensureVisible(tester.element(received), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(received);
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/confirmer').single, {
      'id': '11111111-1111-1111-1111-111111111111',
      'installation': isA<String>(),
    });
    expect(find.text('Vous l’avez reçu aussi'), findsOneWidget);
    // Le compte, en tête de la fiche, est mis à jour.
    await tester.scrollUntilVisible(
      find.text('Signalé par 3 personnes'),
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Signalé par 3 personnes'), findsOneWidget);
    // Retour : la liste.
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityAlertsScreen), findsOneWidget);
  });

  testWidgets('alerte : signaler un problème par e-mail, puis la masquer', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/alerts': (
        200,
        [
          alertJson(
            kind: 'message',
            title: 'Faux gain Orange',
            element: 'gain',
            excerpt: scam,
          ),
        ],
      ),
    });
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      outgoingShare: outgoing,
      contactAddress: 'contact@fasosoft.com',
    );
    await tapDestination(tester, 'Alertes');
    await tester.tap(find.text('Faux gain Orange'));
    await tester.pumpAndSettle();
    // Signaler : choix du problème, e-mail montré puis préparé.
    final report = find.text('Signaler un problème avec cette alerte');
    await flow.scrollTo(tester, report);
    await tester.tap(report);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contenu choquant ou insultant'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Identifiant : 1111'), findsOneWidget);
    await tester.tap(find.text('Écrire l’e-mail'));
    await tester.pumpAndSettle();
    final mail = outgoing.mails.single;
    expect(mail.path, 'contact@fasosoft.com');
    expect(
      mail.queryParameters['subject'],
      'Alerte signalée : Faux gain Orange',
    );
    expect(mail.queryParameters['body'], contains('Contenu choquant'));
    // Masquer : la fiche se ferme, l'alerte quitte la liste.
    final hide = find.text('Masquer cette alerte');
    await flow.scrollTo(tester, hide);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(find.byType(CommunityAlertsScreen), findsOneWidget);
    expect(find.text('Faux gain Orange'), findsNothing);
    expect(
      find.text('Alerte masquée : vous ne la verrez plus.'),
      findsOneWidget,
    );
    // « Annuler » la réaffiche.
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Faux gain Orange'), findsOneWidget);
  });

  testWidgets('compte sans rôle administrateur : pas de console', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (200, sessionJson(admin: false)),
      'GET /rest/v1/reports': (200, <Object?>[]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'x@y.bf');
    expect(find.text('Mon compte'), findsOneWidget);
    expect(find.text('Console d’administration'), findsNothing);
    // Même par l'adresse directe : refusé.
    GoRouter.of(tester.element(find.byType(Scaffold).last))
        .go('/parametres/administration');
    await tester.pumpAndSettle();
    expect(find.textContaining('n’a pas accès'), findsOneWidget);
    expect(find.text('À examiner'), findsNothing);
  });

  testWidgets('mot de passe refusé : message', (tester) async {
    final server = FakeCommunityTransport({
      'POST /auth/v1/token': (400, {'error_code': 'invalid_credentials'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await signInAccount(tester, email: 'x@y.bf', password: 'faux');
    expect(find.text('Adresse ou mot de passe refusé.'), findsOneWidget);
  });
}
