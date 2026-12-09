import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/features/admin/admin_console.dart';

import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'admin_console_test.dart'
    show adminServer, openConsole, openTab, scrollIn;
import 'analysis_flow_test.dart' as flow;

// DA « Lumière — Console », lot 4 : photos de profil et points d'un compte
// dans la console.

const _awa = '44444444-4444-4444-4444-444444444444';

FakeCommunityTransport _server() {
  final server = adminServer({
    'POST /rest/v1/rpc/admin_avatars': (
      200,
      [
        {
          'user_id': _awa,
          'avatar_path': '$_awa.png',
          'updated_at': '2026-12-08T10:00:00Z',
          'email': 'awa@exemple.bf',
          'name': 'Awa',
        },
      ],
    ),
    'POST /rest/v1/rpc/admin_rewards': (
      200,
      {
        'validated': 6,
        'scout': 2,
        'confirmations': 5,
        'pending': 1,
        'kinds': 2,
        'photos': 0,
        'avatar_path': '$_awa.png',
      },
    ),
  });
  server.files['/storage/v1/object/authenticated/avatars/$_awa.png'] = File(
    'test/fixtures/capture/sms.png',
  ).readAsBytesSync();
  return server;
}

void main() {
  testWidgets('fiche d’un compte : photo, points, badges ; retirer la photo', (
    tester,
  ) async {
    final server = _server();
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Comptes');
    await flow.scrollTo(tester, find.text('Awa'));
    // La photo de la liste est lue dans le dossier privé, avec la session.
    final (_, _, headers, _) = server.requests.firstWhere(
      (r) => r.$2.path.contains('/avatars/'),
    );
    expect(headers['authorization'], 'Bearer jeton-acces');
    await tester.tap(find.text('Awa'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountDetailScreen), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    // 6 validés × 10 + 2 éclaireurs × 5 + 5 « reçu aussi » × 2 = 80.
    await scrollIn<AccountDetailScreen>(tester, find.text('80'));
    expect(find.text('Sentinelle'), findsOneWidget);
    expect(server.bodies('/rest/v1/rpc/admin_rewards').last, {'target': _awa});
    await scrollIn<AccountDetailScreen>(tester, find.text('BADGES'));
    final remove = find.widgetWithText(FilledButton, 'Retirer la photo');
    await tester.scrollUntilVisible(
      remove,
      -250,
      scrollable: find
          .descendant(
            of: find.byType(AccountDetailScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Retirer la photo'),
      ),
    );
    await tester.pumpAndSettle();
    expect(server.bodies('/functions/v1/admin').last, {
      'action': 'photo_retirer',
      'id': _awa,
    });
  });

  testWidgets('journal : l’action « retirer la photo » nommée', (tester) async {
    final server = adminServer({
      'GET /rest/v1/admin_log': (
        200,
        [
          {
            'at': '2026-12-09T09:00:00Z',
            'admin_email': 'admin@fasosoft.com',
            'action': 'photo_retirer',
            'target_type': 'user',
            'detail': <String, Object?>{},
          },
        ],
      ),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await openConsole(tester);
    await openTab(tester, 'Journal');
    expect(
      find.text('admin@fasosoft.com a retiré une photo de profil'),
      findsOneWidget,
    );
    expect(find.byType(AccountAvatar), findsWidgets);
  });
}
