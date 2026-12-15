import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/admin/admin_console.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/reject_reason.dart';

import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'admin_console_test.dart'
    show adminServer, openConsole, openTab, scrollIn;

// Console, lot A « Mieux décider » (maquettes « Console — 10/12 »).

const _a = '22222222-2222-2222-2222-222222222222';
const _b = '44444444-4444-4444-4444-444444444444';
const _c = '55555555-5555-5555-5555-555555555555';

PendingReport _report(
  String id, {
  String element = '+22670123456',
  String level = 'attention',
  String motive = 'other',
  String created = '2026-12-08T09:00:00Z',
  int duplicates = 1,
}) => PendingReport.fromJson({
  ...reportJson(id: id),
  'element': element,
  'level': level,
  'motive': motive,
  'created_at': created,
  'duplicates': duplicates,
});

void main() {
  test('regroupés par élément, le plus urgent d’abord', () {
    final queue = pendingQueue([
      _report(_a, element: '+22670000001', created: '2026-12-08T08:00:00Z'),
      _report(_b, element: '+22670000002', level: 'danger'),
      _report(_c, element: '+22670000001', created: '2026-12-09T08:00:00Z'),
    ], urgentFirst: true);
    expect(queue, hasLength(2));
    // Danger d'abord, même avec un seul signalement.
    expect(queue.first.ids, [_b]);
    expect(queue.last.ids, [_a, _c]);
    expect(queue.last.count, 2);
    // Masqués (décision en attente) : hors de la file.
    expect(
      pendingQueue(
        [_report(_a), _report(_b, element: '+22670000002')],
        urgentFirst: true,
        hidden: {_a},
      ).single.ids,
      [_b],
    );
  });

  test('à égalité : nombre de signalements, argent mobile, ancienneté', () {
    final many = ReportGroup([_report(_a, element: 'x', duplicates: 4)]);
    final money = ReportGroup([
      _report(_b, element: 'y', motive: 'mobile_money'),
    ]);
    final old = ReportGroup([
      _report(_c, element: 'z', created: '2026-12-01T08:00:00Z'),
    ]);
    final sorted = [old, money, many]..sort(compareUrgency);
    expect(sorted, [many, money, old]);
  });

  test('motifs de refus : code et phrase pour la personne', () {
    expect(RejectReason.of('duplicate'), RejectReason.duplicate);
    expect(RejectReason.of('inconnu'), isNull);
    expect(RejectReason.values.map((r) => r.code), [
      'not_scam',
      'duplicate',
      'not_enough',
      'personal_info',
      'other',
    ]);
  });

  testWidgets('enquête, puis « Annuler » : rien n’est envoyé', (tester) async {
    final server = adminServer({
      'POST /rest/v1/rpc/admin_reports': (
        200,
        [
          {...reportJson(), 'status': 'pending'},
          {
            ...reportJson(id: _b),
            'element': '+22676000000',
            'level': 'attention',
            'motive': 'other',
            'status': 'pending',
          },
        ],
      ),
      'POST /rest/v1/rpc/admin_report_context': (
        200,
        {
          'validated': 0,
          'rejected': 0,
          'anonymous': 1,
          'people': 2,
          'people_reports': 14,
          'people_validated': 12,
        },
      ),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    expect(find.text('2 éléments · 2 signalements'), findsOneWidget);
    expect(find.text('Plus urgent d’abord'), findsOneWidget);
    await tester.tap(find.text('+226 70 12 34 56'));
    await tester.pumpAndSettle();
    // Place dans la file ; indices en mots simples ; enquête.
    expect(find.text('1 sur 2'), findsOneWidget);
    expect(find.text('Demande de l’argent'), findsOneWidget);
    expect(find.textContaining('MSG_'), findsNothing);
    await scrollIn<ReportReviewScreen>(
      tester,
      find.text('Jamais examiné avant'),
    );
    expect(find.text('Personnes qui signalent : fiables'), findsOneWidget);
    expect(server.bodies('/rest/v1/rpc/admin_report_context').single, {
      'p_kind': 'phone',
      'p_element': '+22670123456',
    });

    // Refuser : le signalement suivant s'ouvre tout de suite.
    await tester.tap(find.text('Refuser'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Refuser'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('+226 76 00 00 00'), findsOneWidget);
    expect(find.byType(ReportReviewScreen), findsOneWidget);
    // « Annuler » pendant 5 secondes : rien ne part.
    await tester.tap(find.text('Annuler'));
    await tester.pump();
    expect(
      find.text('Décision annulée : le signalement reste à examiner.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/admin'), isEmpty);
  });

  testWidgets('aperçu : « Modifier » revient à l’examen', (tester) async {
    final server = adminServer();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    await tester.tap(find.text('+226 70 12 34 56'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voir et publier'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertPreviewScreen), findsOneWidget);
    expect(find.text('Dans l’appli'), findsOneWidget);
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportReviewScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(server.bodies('/functions/v1/admin'), isEmpty);
  });
}
