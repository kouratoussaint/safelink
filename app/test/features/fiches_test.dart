import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/community/announcement_screen.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/tips/official_number_screen.dart';
import 'package:safelink/features/tips/scam_alerts.dart';

import '../helpers/fake_community.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'admin_console_test.dart' show adminServer, openConsole, openContent;
import 'analysis_flow_test.dart' as flow;
import 'contents_test.dart' show scamJson;
import 'help_flow_test.dart' as help;

// Fiches des contenus (maquettes « Fiches — 13/12 ») : dans l'appli,
// l'annonce et le numéro officiel ; dans la console, chaque contenu.

const _id = '77777777-7777-7777-7777-777777777777';

Map<String, Object?> announcementJson({
  bool published = true,
  String? startsAt,
}) => {
  'id': _id,
  'title': 'Nouvelle arnaque au faux agent',
  'body':
      'Un faux agent Orange appelle pour « débloquer » votre compte. Il '
      'demande ensuite le code reçu par SMS. Raccrochez et appelez le 127 '
      'vous-même.',
  'level': 'important',
  'published': published,
  'starts_at': ?startsAt,
  'created_at': '2026-12-12T08:00:00Z',
  'updated_at': '2026-12-12T09:30:00Z',
};

void main() {
  testWidgets('Accueil : l’annonce s’ouvre en fiche, puis se masque', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    final server = FakeCommunityTransport({
      'GET /rest/v1/announcements': (200, [announcementJson()]),
    });
    await pumpSafeLinkApp(
      tester,
      communityTransport: server,
      outgoingShare: outgoing,
    );
    expect(find.text('Lire l’annonce'), findsOneWidget);
    await tester.tap(find.text('Nouvelle arnaque au faux agent'));
    await tester.pumpAndSettle();
    expect(find.byType(AnnouncementScreen), findsOneWidget);
    expect(find.text('Important'), findsOneWidget);
    expect(find.textContaining('Raccrochez et appelez le 127'), findsOne);
    expect(find.textContaining('Par l’équipe SafeLink'), findsOneWidget);
    expect(find.byType(ListenButton), findsOneWidget);
    await flow.scrollTo(tester, find.text('Partager à un proche'));
    await tester.tap(find.text('Partager à un proche'));
    await tester.pumpAndSettle();
    expect(outgoing.texts.single.$2, 'Nouvelle arnaque au faux agent');
    await tester.tap(find.text('Ne plus l’afficher sur l’Accueil'));
    await tester.pumpAndSettle();
    expect(find.byType(AnnouncementScreen), findsNothing);
    expect(find.text('Nouvelle arnaque au faux agent'), findsNothing);
  });

  testWidgets('« Déjà piégé ? » : un numéro s’ouvre en fiche', (tester) async {
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(tester, outgoingShare: outgoing);
    await help.goTo(tester, '/conseils/victime');
    await flow.scrollTo(tester, find.text('Orange Money'));
    await tester.tap(find.text('Orange Money'));
    await tester.pumpAndSettle();
    expect(find.byType(OfficialNumberScreen), findsOneWidget);
    expect(find.text('127'), findsOneWidget);
    expect(find.textContaining('jamais votre code secret'), findsOneWidget);
    expect(find.text('Relevé sur orange.bf'), findsOneWidget);
    await tester.tap(find.text('Appeler le 127'));
    await tester.pumpAndSettle();
    expect(outgoing.dialed, ['127']);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.ensureVisible(find.text('Copier le numéro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copier le numéro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(copied, '127');
    expect(find.text('Numéro copié'), findsOneWidget);
    await tester.pumpAndSettle();
    // Retour : la fiche d'urgence est toujours là.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(OfficialNumberScreen), findsNothing);
    expect(find.text('Orange Money'), findsOneWidget);
  });

  group('console', () {
    testWidgets('arnaque retirée : fiche, aperçu, republier avec l’image', (
      tester,
    ) async {
      final server = adminServer({
        'GET /rest/v1/scam_alerts': (
          200,
          [
            {
              ...scamJson(published: false),
              'image_path': '22222222-2222-2222-2222-222222222222.png',
              'image_alt': 'Capture du faux SMS',
            },
          ],
        ),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester);
      await openContent(tester, 'Arnaques du moment');
      await tester.tap(find.text('Faux bonus Orange Money'));
      await tester.pumpAndSettle();
      expect(find.byType(ScamFicheScreen), findsOneWidget);
      expect(find.text('Retiré : pas visible dans l’appli'), findsOne);
      expect(find.text('Ce que voient les utilisateurs'), findsOneWidget);
      expect(find.byType(ScamAlertView), findsOneWidget);
      expect(find.text('Un code à composer'), findsOneWidget);
      await tester.tap(find.text('Republier'));
      await tester.pumpAndSettle();
      expect(server.bodies('/functions/v1/admin').last, {
        'action': 'arnaque_enregistrer',
        'id': 'faux-bonus-orange',
        'title': 'Faux bonus Orange Money',
        'summary': 'Un SMS promet un bonus : ne composez aucun code.',
        'signs': ['Un bonus inattendu', 'Un code à composer'],
        'since': '2026-12-08',
        'source': 'BCLCC, 8 décembre 2026',
        'published': true,
        'image_path': '22222222-2222-2222-2222-222222222222.png',
        'image_alt': 'Capture du faux SMS',
      });
      expect(find.byType(ScamFicheScreen), findsNothing);
    });

    testWidgets('annonce en ligne : fiche, puis retirer', (tester) async {
      final server = adminServer({
        'GET /rest/v1/announcements': (200, [announcementJson()]),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester);
      await openContent(tester, 'Annonces');
      await tester.tap(find.text('Nouvelle arnaque au faux agent').last);
      await tester.pumpAndSettle();
      expect(find.byType(AnnouncementFicheScreen), findsOneWidget);
      expect(find.text('En ligne sur l’Accueil'), findsOneWidget);
      expect(find.byType(AnnouncementView), findsOneWidget);
      expect(find.text('Modifié le'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Retirer'));
      await tester.pumpAndSettle();
      expect(server.bodies('/functions/v1/admin').last, {
        'action': 'annonce_retirer',
        'id': _id,
      });
      expect(find.byType(AnnouncementFicheScreen), findsNothing);
    });

    testWidgets('annonce programmée : publier maintenant', (tester) async {
      final server = adminServer({
        'GET /rest/v1/announcements': (
          200,
          [announcementJson(startsAt: '2099-01-01T08:00:00Z')],
        ),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(tester);
      await openContent(tester, 'Annonces');
      await tester.tap(find.text('Nouvelle arnaque au faux agent').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Programmé'), findsOneWidget);
      await tester.tap(find.text('Publier maintenant'));
      await tester.pumpAndSettle();
      final body = server.bodies('/functions/v1/admin').last;
      expect(body['action'], 'annonce_enregistrer');
      expect(body['id'], _id);
      expect(body['published'], true);
      expect(body.containsKey('starts_at'), isFalse);
    });
  });
}
