import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/tips/scam_notifications.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_scam_alerts.dart';
import '../helpers/fake_shortcuts.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _title = 'Prévenir des nouvelles arnaques';

final _now = DateTime.utc(2026, 12, 2, 9);

DataBundle _bundle() => DataBundle(
  version: 1,
  publishedAt: DateTime.utc(2026, 12),
  brands: BrandRegistry.embedded.brands,
  scams: [
    ScamAlert(
      id: 'faux-groupe-priere',
      title: 'Faux groupe de prière',
      summary: 'Résumé.',
      signs: const ['Signe'],
      since: DateTime(2026, 1, 7),
    ),
  ],
);

Future<void> _openSwitch(WidgetTester tester) async {
  await openSettings(tester, SettingsSection.notifications);
  await flow.scrollTo(tester, find.text(_title));
}

bool _value(WidgetTester tester) => tester
    .widget<SwitchListTile>(
      find.ancestor(
        of: find.text(_title),
        matching: find.byType(SwitchListTile),
      ),
    )
    .value;

void main() {
  testWidgets('désactivé par défaut ; activé : vérification programmée', (
    tester,
  ) async {
    final alerts = FakeScamAlerts();
    final shortcuts = FakeShortcuts();
    final prefs = await pumpSafeLinkApp(
      tester,
      online: OnlineChoice.enabled,
      scamAlerts: alerts,
      shortcuts: shortcuts,
      referenceData: _bundle(),
      now: _now,
    );
    expect(alerts.scheduled, isEmpty);
    await _openSwitch(tester);
    expect(_value(tester), isFalse);

    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(shortcuts.notificationRequests, 1);
    expect(_value(tester), isTrue);
    expect(prefs.getBool(ScamNotificationsController.storageKey), isTrue);
    final (key, url, seen, runNow) = alerts.scheduled.single;
    expect(key, dataPublicKey);
    expect(url, dataBundleUrl);
    expect(seen, ['faux-groupe-priere'], reason: 'déjà vue dans l’appli');
    expect(runNow, isFalse);

    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(_value(tester), isFalse);
    expect(alerts.cancels, greaterThan(0));
  });

  testWidgets('notifications refusées par Android : reste désactivé', (
    tester,
  ) async {
    final alerts = FakeScamAlerts();
    await pumpSafeLinkApp(
      tester,
      online: OnlineChoice.enabled,
      scamAlerts: alerts,
      shortcuts: FakeShortcuts(notificationsAnswer: false),
    );
    await _openSwitch(tester);
    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(_value(tester), isFalse);
    expect(alerts.scheduled, isEmpty);
    expect(find.textContaining('Android a refusé les notifications'), findsOne);
  });

  testWidgets('sans vérification en ligne : grisée et arrêtée', (tester) async {
    final alerts = FakeScamAlerts();
    await pumpSafeLinkApp(
      tester,
      scamAlerts: alerts,
      preferences: {ScamNotificationsController.storageKey: true},
    );
    expect(alerts.scheduled, isEmpty);
    expect(alerts.cancels, greaterThan(0));
    await openSettings(tester, SettingsSection.notifications);
    final tile = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, _title),
    );
    expect(tile.onChanged, isNull);
    expect(tile.value, isFalse);
  });

  testWidgets('déjà activé : reprogrammé au lancement ; alertes montrées '
      'marquées comme vues', (tester) async {
    final alerts = FakeScamAlerts();
    await pumpSafeLinkApp(
      tester,
      online: OnlineChoice.enabled,
      scamAlerts: alerts,
      referenceData: _bundle(),
      now: _now,
      preferences: {ScamNotificationsController.storageKey: true},
    );
    expect(alerts.scheduled, hasLength(1));
    expect(alerts.seen, [
      ['faux-groupe-priere'],
    ]);
  });

  test('canal Android : arguments transmis', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(PlatformScamAlerts.name);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    const platform = PlatformScamAlerts();
    expect(
      await platform.schedule(
        publicKey: 'cle',
        url: dataBundleUrl,
        seen: const ['a'],
        runNow: false,
      ),
      isTrue,
    );
    await platform.markSeen(const ['b']);
    await platform.cancel();
    expect(calls.map((c) => c.method), ['schedule', 'markSeen', 'cancel']);
    expect(calls.first.arguments, {
      'publicKey': 'cle',
      'url': dataBundleUrl.toString(),
      'seen': ['a'],
      'runNow': false,
    });
    expect(calls[1].arguments, {
      'ids': ['b'],
    });
    messenger.setMockMethodCallHandler(channel, null);
    expect(
      await platform.schedule(
        publicKey: 'cle',
        url: dataBundleUrl,
        seen: const [],
        runNow: false,
      ),
      isFalse,
    );
  });
}
