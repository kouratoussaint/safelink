import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/admin/admin_console.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/community/community_api.dart';

import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'admin_console_test.dart' show adminServer, openConsole, openTab;
import 'analysis_flow_test.dart' as flow;

// Console, lots B « Piloter » et C « Équipe et sécurité » (10/12/2026).

AdminUser _user(String role, {String provider = 'email', bool ok = true}) =>
    AdminUser(
      id: role,
      email: '$role@exemple.bf',
      provider: provider,
      isAdmin: role == 'admin',
      confirmed: ok,
      createdAt: DateTime(2026, 12, 2),
      reports: 0,
      role: role == 'admin' || role == 'moderateur' ? role : null,
    );

void main() {
  test('filtres des comptes', () {
    final now = DateTime(2026, 12, 10);
    final users = [
      _user('admin'),
      _user('moderateur'),
      _user('a', provider: 'google'),
      _user('b', ok: false),
    ];
    int n(UserFilter f) => users.where((u) => userMatches(u, f, now)).length;
    expect(n(UserFilter.all), 4);
    expect(n(UserFilter.team), 2);
    expect(n(UserFilter.google), 1);
    expect(n(UserFilter.unconfirmed), 1);
    expect(n(UserFilter.blocked), 0);
  });

  test('brouillons et publications programmées : pas encore visibles', () {
    final now = DateTime.utc(2026, 12, 10, 12);
    RemoteScam scam(Map<String, Object?> extra) => RemoteScam.tryParse({
      'id': 'x',
      'title': 'Faux recrutement',
      'summary': 'On demande de payer une formation.',
      'since': '2026-12-10',
      ...extra,
    })!;
    expect(scam({}).visibleAt(now), isTrue);
    expect(scam({'published': false}).visibleAt(now), isFalse);
    expect(
      scam({'publish_at': '2026-12-14T08:00:00Z'}).visibleAt(now),
      isFalse,
    );
    expect(scam({'publish_at': '2026-12-09T08:00:00Z'}).visibleAt(now), isTrue);
    final later = Announcement.fromJson(const {
      'id': 'a',
      'title': 'Mise à jour',
      'body': 'Bientôt',
      'starts_at': '2026-12-14T08:00:00Z',
    });
    expect(later.visibleAt(now), isFalse);
  });

  testWidgets('accueil : tout est à jour', (tester) async {
    final server = adminServer({
      'POST /rest/v1/rpc/admin_stats': (
        200,
        {
          ...statsJson(),
          'reports': {'pending': 0},
        },
      ),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    expect(find.text('Tout est à jour'), findsOneWidget);
    expect(find.text('À faire'), findsNothing);
  });

  testWidgets('réglages de l’appli : seulement pour les administrateurs', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Réglages de l’appli');
    expect(find.text('Maintenance'), findsOneWidget);
  });

  testWidgets('vie d’une alerte : reçue, historique, suggestion', (
    tester,
  ) async {
    final server = adminServer({
      'GET /rest/v1/alerts': (
        200,
        [alertJson(publishedAt: '2026-12-01T10:00:00Z')],
      ),
      'POST /rest/v1/rpc/admin_alert_life': (
        200,
        {
          'per_day': [
            for (var d = 4; d <= 10; d++)
              {'day': '2026-12-${d.toString().padLeft(2, '0')}', 'count': 0},
          ],
          'total': 6,
          'last': '2026-12-02T10:00:00Z',
          'history': [
            {
              'at': '2026-12-01T10:00:00Z',
              'action': 'notifier',
              'admin_email': 'admin@fasosoft.com',
            },
          ],
        },
      ),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Alertes');
    await tester.tap(find.text('Faux bonus Orange').first);
    await tester.pumpAndSettle();
    expect(find.byType(AdminAlertLifeScreen), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(
      find.text('Plus personne ne la reçoit depuis 3 jours'),
      findsOneWidget,
    );
    expect(find.textContaining('admin@fasosoft.com'), findsOneWidget);
    await flow.scrollTo(tester, find.text('Voir comme les utilisateurs'));
  });

  testWidgets('notifications de l’équipe : mon téléphone', (tester) async {
    final server = adminServer({
      'POST /rest/v1/rpc/my_team_push': (200, ['signalement']),
      'POST /rest/v1/rpc/my_team_push_save': (204, null),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Notifications');
    expect(find.text('Sur mon téléphone'), findsOneWidget);
    final feedback = find.widgetWithText(
      SwitchListTile,
      '«\u00a0Ce résultat est faux\u00a0?\u00a0»',
    );
    await tester.tap(feedback.first);
    await tester.pumpAndSettle();
    expect(server.bodies('/rest/v1/rpc/my_team_push_save').single, {
      'p_events': ['signalement', 'retour'],
    });
  });

  testWidgets('action sensible : mot de passe redemandé, puis refaite', (
    tester,
  ) async {
    final server = adminServer({
      'POST /functions/v1/admin': (401, {'error': 'REAUTH'}),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Comptes');
    await flow.scrollTo(tester, find.text('Awa'));
    await tester.tap(find.text('Awa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rendre modérateur (signalements et alertes)'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmez que c’est vous'), findsOneWidget);
    // Le serveur accepte après la nouvelle connexion.
    server.routes['POST /functions/v1/admin'] = (200, {'status': 'ok'});
    await tester.enterText(find.byType(TextField).last, 'mot-de-passe');
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();
    expect(server.bodies('/auth/v1/token').last['password'], 'mot-de-passe');
    final actions = server.bodies('/functions/v1/admin');
    expect(actions, hasLength(2));
    expect(actions.last['role'], 'moderateur');
  });
}
