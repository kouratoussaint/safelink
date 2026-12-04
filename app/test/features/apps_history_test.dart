import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/apps/apps_scan.dart';
import 'package:safelink/features/apps/apps_screen.dart';
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/history_entry_screen.dart';
import 'package:safelink/features/history/history_store.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_apps.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'apps_flow_test.dart' show lefaso, movieBox, openApps, torch, wave;

const _nbsp = '\u00a0';

/// Wave relevée avec sa signature.
const _waveSigned = InstalledAppFacts(
  packageName: 'com.wave.personal',
  label: 'Wave',
  versionCode: 10,
  installer: 'com.android.vending',
  certificateSha256:
      '1111111111111111111111111111111111111111111111111111111111111111',
);

/// La même, remplacée par une copie signée d'une autre clé.
const _waveReplaced = InstalledAppFacts(
  packageName: 'com.wave.personal',
  label: 'Wave',
  versionCode: 10,
  installer: 'com.android.vending',
  certificateSha256:
      '2222222222222222222222222222222222222222222222222222222222222222',
);

void main() {
  group('changements entre deux vérifications', () {
    final since = DateTime.utc(2026, 12, 1, 9);

    test('installée, désinstallée, signature changée, mises à jour', () {
      final changes = AppsChanges.between(
        const [_waveSigned, lefaso, InstalledAppFacts(packageName: 'a.b')],
        const [
          _waveReplaced,
          InstalledAppFacts(
            packageName: 'net.lefaso.app',
            label: 'Lefaso.net',
            versionCode: 2,
          ),
          movieBox,
        ],
        since: since,
      );
      expect(changes.since, since);
      expect(
        [for (final c in changes.changes) (c.kind, c.packageName)],
        [
          (AppChangeKind.signature, 'com.wave.personal'),
          (AppChangeKind.added, 'com.movie.box.free'),
          (AppChangeKind.removed, 'a.b'),
        ],
      );
      expect(changes.updated, 1);
      expect(changes.isEmpty, isFalse);
      expect(changes.of(AppChangeKind.added).single.name, 'Movie Box');
      expect(changes.of(AppChangeKind.removed).single.name, 'a.b');
    });

    test('changement de clé déclaré par Android : pas d’alerte', () {
      const rotated = InstalledAppFacts(
        packageName: 'com.wave.personal',
        versionCode: 11,
        certificateSha256:
            '3333333333333333333333333333333333333333333333333333333333333333',
        previousCertificatesSha256: {
          '1111111111111111111111111111111111111111111111111111111111111111',
        },
      );
      final changes = AppsChanges.between(
        const [_waveSigned],
        const [rotated],
        since: since,
      );
      expect(changes.changes, isEmpty);
      expect(changes.updated, 1);
    });

    test('résumé et changements : relus à l’identique', () {
      final report = InstalledAppAnalyzer().report(
        const [movieBox, wave, torch],
        systemAppsSkipped: 12,
        scannedAt: since,
      );
      final summary = AppsSummary.ofReport(
        report,
        changes: AppsChanges.between(
          const [wave],
          const [movieBox, wave, torch],
          since: since,
        ),
      );
      expect(summary.checked, 3);
      expect(summary.flagged.first.packageName, 'com.movie.box.free');
      expect(
        summary.flagged.map((a) => a.packageName),
        isNot(contains('com.wave.personal')),
      );
      final details = HistoryDetails(
        domain: null,
        links: const [],
        signals: const [],
        apps: summary,
      );
      final again = HistoryDetails.decode(details.encode());
      expect(again, details);
      expect(again.domains, containsAll(['Movie Box', 'com.torch']));
    });

    test('rapport complet : faits et icônes relus', () {
      final report = InstalledAppAnalyzer().report(
        const [movieBox, wave],
        systemAppsSkipped: 3,
        scannedAt: since,
      );
      final source = encodeAppsSnapshot(
        AppsScan(
          report: report,
          icons: {
            'com.wave.personal': Uint8List.fromList([1, 2, 3]),
          },
        ),
      );
      final snapshot = decodeAppsSnapshot(source)!;
      expect(snapshot.scannedAt, since);
      expect(snapshot.inventory.systemApps, 3);
      final box = snapshot.inventory.apps.first;
      expect(box.packageName, movieBox.packageName);
      expect(box.grantedPermissions, movieBox.grantedPermissions);
      expect(box.accessibilityEnabled, isTrue);
      expect(box.initiatorLabel, 'Xender');
      expect(box.sizeBytes, movieBox.sizeBytes);
      expect(snapshot.inventory.icons['com.wave.personal'], [1, 2, 3]);
      expect(decodeAppsSnapshot('pas du json'), isNull);
      expect(decodeAppsSnapshot('{"v":1}'), isNull);
    });
  });

  group('historique de « Mes applis »', () {
    testWidgets('gardé, comparé, rouvert depuis l’historique', (tester) async {
      final backend = MemoryHistoryBackend();
      final apps = FakeAppsPlatform(
        inventory: const AppsInventory(
          apps: [_waveSigned, lefaso, torch],
          systemApps: 40,
        ),
      );
      var clock = DateTime(2026, 12, 1, 9);
      await pumpSafeLinkApp(
        tester,
        appsPlatform: apps,
        appsClock: () => clock,
        historyBackend: backend,
        preferences: {HistoryChoiceController.storageKey: 'enabled'},
      );
      await openApps(tester);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Vérifier mes applis'),
      );
      await tester.pumpAndSettle();
      var stored = await backend.entries();
      expect(stored.single.kind, HistoryKind.apps);
      expect(stored.single.content, isNotNull);
      expect(stored.single.details!.apps!.changes, isNull);
      await flow.scrollTo(
        tester,
        find.text('Rapport gardé sur ce téléphone, dans l’Historique.'),
      );

      // Deuxième vérification : Movie Box installée, Wave remplacée,
      // Lampe désinstallée.
      apps.inventory = const AppsInventory(
        apps: [_waveReplaced, lefaso, movieBox],
        systemApps: 40,
      );
      clock = DateTime(2026, 12, 3, 22);
      await flow.scrollTo(tester, find.text('Vérifier à nouveau'));
      await tester.tap(find.text('Vérifier à nouveau'));
      await tester.pumpAndSettle();
      await flow.scrollTo(tester, find.text('Désinstallée'));
      expect(find.textContaining('Depuis la vérification du'), findsOneWidget);
      expect(
        find.text(
          'Signature changée$_nbsp: cette appli a été remplacée par une '
          'autre copie. Vérifiez d’où elle vient.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      expect(find.text('Nouvelle appli', skipOffstage: false), findsOneWidget);
      stored = await backend.entries();
      expect(stored, hasLength(2));
      // Seule la dernière garde son rapport complet.
      expect(stored.first.content, isNotNull);
      expect(stored.last.content, isNull);
      final changes = stored.first.details!.apps!.changes!;
      expect(changes.changes.map((c) => c.kind), [
        AppChangeKind.signature,
        AppChangeKind.added,
        AppChangeKind.removed,
      ]);

      // Historique : filtre « Applis », puis fiche.
      await flow.pressBack(tester);
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Applis'));
      await tester.pumpAndSettle();
      expect(find.text('Mes applis · 3 applis'), findsNWidgets(2));
      await tester.tap(find.text('Mes applis · 3 applis').first);
      await tester.pumpAndSettle();
      expect(find.byType(HistoryEntryScreen), findsOneWidget);
      expect(find.text('Applis signalées'), findsOneWidget);
      expect(find.text('Movie Box'), findsWidgets);
      await flow.scrollTo(tester, find.text('Ouvrir le rapport complet'));
      await tester.tap(find.text('Ouvrir le rapport complet'));
      await tester.pumpAndSettle();
      // Rapport rouvert sans nouvelle vérification.
      expect(apps.scans, 2);
      expect(find.text('Danger$_nbsp!'), findsOneWidget);

      // SafeLink relancé : le dernier rapport est relu dans l'historique.
      await tester.pumpWidget(const SizedBox());
      await pumpSafeLinkApp(
        tester,
        appsPlatform: apps,
        historyBackend: backend,
        preferences: {HistoryChoiceController.storageKey: 'enabled'},
      );
      if (find.byType(AppsScreen).evaluate().isEmpty) await openApps(tester);
      expect(find.byType(AppsScreen), findsOneWidget);
      expect(apps.scans, 2);
      expect(find.text('Danger$_nbsp!'), findsOneWidget);
      expect(find.text('Vérifier mes applis'), findsNothing);
      await flow.scrollTo(
        tester,
        find.text(
          'Rapport enregistré. Vérifiez à nouveau pour voir l’état actuel '
          'du téléphone.',
        ),
      );
    });

    testWidgets('historique non activé : proposé, puis gardé', (tester) async {
      final backend = MemoryHistoryBackend();
      final apps = FakeAppsPlatform(
        inventory: const AppsInventory(apps: [wave, torch], systemApps: 2),
      );
      await pumpSafeLinkApp(
        tester,
        appsPlatform: apps,
        historyBackend: backend,
      );
      await openApps(tester);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Vérifier mes applis'),
      );
      await tester.pumpAndSettle();
      expect(await backend.exists(), isFalse);
      await flow.scrollTo(tester, find.text('Activer l’historique'));
      expect(
        find.text('Garder ce rapport$_nbsp?', skipOffstage: false),
        findsOneWidget,
      );
      await tester.tap(find.text('Activer l’historique'));
      await tester.pumpAndSettle();
      expect((await backend.entries()).single.kind, HistoryKind.apps);
      expect(
        find.text('Garder ce rapport$_nbsp?', skipOffstage: false),
        findsNothing,
      );
      await flow.scrollTo(
        tester,
        find.text('Rapport gardé sur ce téléphone, dans l’Historique.'),
      );
    });

    testWidgets('appui : « Vérification… » tout de suite, un seul scan', (
      tester,
    ) async {
      final backend = MemoryHistoryBackend();
      final apps = FakeAppsPlatform(
        inventory: const AppsInventory(apps: [wave, torch], systemApps: 2),
      );
      await pumpSafeLinkApp(
        tester,
        appsPlatform: apps,
        historyBackend: backend,
        preferences: {HistoryChoiceController.storageKey: 'enabled'},
      );
      await openApps(tester);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Vérifier mes applis'),
      );
      await tester.pumpAndSettle();
      expect(apps.scans, 1);

      // Dernier rapport gardé : « Vérifier à nouveau », Android lent.
      apps.pending = Completer();
      await flow.scrollTo(tester, find.text('Vérifier à nouveau'));
      await tester.tap(find.text('Vérifier à nouveau'));
      await tester.pump();
      expect(find.text('Vérification des applis…'), findsOneWidget);
      // Deuxième appui pendant la vérification : rien de relancé.
      await tester.runAsync(
        () =>
            ProviderScope.containerOf(tester.element(find.byType(AppsScreen)))
                .read(appsScanProvider.notifier)
                .scan(),
      );
      expect(apps.scans, 2);
      apps.pending!.complete(
        const AppsInventory(apps: [wave, torch, lefaso], systemApps: 2),
      );
      await tester.pumpAndSettle();
      await flow.scrollTo(tester, find.text('Nouvelle appli'));
    });

    testWidgets('Android ne répond pas : message et « Réessayer »', (
      tester,
    ) async {
      final apps = FakeAppsPlatform()..pending = Completer();
      await pumpSafeLinkApp(tester, appsPlatform: apps);
      await openApps(tester);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Vérifier mes applis'),
      );
      await tester.pump();
      expect(find.text('Vérification des applis…'), findsOneWidget);
      await tester.pump(AppsScanController.scanTimeout);
      await tester.pumpAndSettle();
      expect(find.text('Les applis n’ont pas pu être lues'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
    });
  });
}
