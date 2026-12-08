import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/apps/apps_reminder.dart';
import 'package:safelink/features/apps/apps_screen.dart';
import 'package:safelink/features/share/shared_content.dart';

import '../helpers/fake_apps_reminder.dart';
import '../helpers/fake_share.dart';
import '../helpers/fake_shortcuts.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _title = 'Rappel mensuel : vérifier mes applis';

void main() {
  testWidgets('rappel mensuel : activé puis arrêté depuis les Paramètres', (
    tester,
  ) async {
    final reminder = FakeAppsReminder();
    final prefs = await pumpSafeLinkApp(tester, appsReminder: reminder);
    await openSettings(tester, SettingsSection.notifications);
    await flow.scrollTo(tester, find.text(_title));
    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(reminder.scheduled, 1);
    expect(prefs.getBool(AppsReminderController.storageKey), isTrue);
    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(reminder.cancelled, 1);
    expect(prefs.getBool(AppsReminderController.storageKey), isFalse);
  });

  testWidgets('notifications refusées : rappel non programmé, expliqué', (
    tester,
  ) async {
    final reminder = FakeAppsReminder();
    await pumpSafeLinkApp(
      tester,
      appsReminder: reminder,
      shortcuts: FakeShortcuts(notificationsAnswer: false),
    );
    await openSettings(tester, SettingsSection.notifications);
    await flow.scrollTo(tester, find.text(_title));
    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(reminder.scheduled, 0);
    expect(
      find.textContaining('Android a refusé les notifications'),
      findsOneWidget,
    );
  });

  test('notification touchée : « Mes applis » à ouvrir', () {
    final content = SharedContent.fromPlatform({'source': 'apps-reminder'});
    expect(content, const SharedOpenApps());
    expect(planShare(content!), isA<OpenApps>());
  });

  testWidgets('notification touchée : « Mes applis » s’ouvre', (tester) async {
    await pumpSafeLinkApp(
      tester,
      shareSource: FakeShareSource([const SharedOpenApps()]),
    );
    expect(find.byType(AppsScreen), findsOneWidget);
  });
}
