import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/apps/apps_scan.dart';
import 'package:safelink/features/apps/apps_screen.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_apps.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _nbsp = ' ';

/// Fausse appli de films reçue par Xender : lit les SMS et contrôle
/// l'écran.
const movieBox = InstalledAppFacts(
  packageName: 'com.movie.box.free',
  label: 'Movie Box',
  versionName: '2.1',
  versionCode: 21,
  targetSdk: 22,
  minSdk: 21,
  sizeBytes: 12 * 1024 * 1024 + 300 * 1024,
  certificateSha256:
      'ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12',
  certificateSubject: 'CN=Movie, O=Box',
  initiator: 'cn.xender',
  initiatorLabel: 'Xender',
  grantedPermissions: {
    'android.permission.READ_SMS',
    'android.permission.RECEIVE_SMS',
  },
  requestedPermissions: {
    'android.permission.READ_SMS',
    'android.permission.RECEIVE_SMS',
  },
  accessibilityEnabled: true,
);

const wave = InstalledAppFacts(
  packageName: 'com.wave.personal',
  label: 'Wave',
  installer: 'com.android.vending',
);

const lefaso = InstalledAppFacts(
  packageName: 'net.lefaso.app',
  label: 'Lefaso.net',
  installer: 'com.transsnet.store',
);

const torch = InstalledAppFacts(packageName: 'com.torch', label: 'Lampe');

/// Fait défiler la fiche ouverte jusqu'à [finder].
Future<void> scrollSheet(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: find
        .descendant(
          of: find.byType(DraggableScrollableSheet),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

Future<void> openApps(WidgetTester tester) async {
  await flow.scrollTo(tester, find.text('Vérifier mes applis'));
  await tester.tap(find.text('Vérifier mes applis'));
  await tester.pumpAndSettle();
  expect(find.byType(AppsScreen), findsOneWidget);
}

void main() {
  testWidgets('accueil → explication → rapport → fiche de l’appli '
      'dangereuse → réglages Android', (tester) async {
    final apps = FakeAppsPlatform(
      inventory: AppsInventory(
        apps: const [wave, movieBox, lefaso, torch],
        systemApps: 84,
        icons: {'com.wave.personal': Uint8List(0)},
      ),
    );
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);

    expect(find.text('Vos applis, vérifiées une par une'), findsOneWidget);
    expect(find.textContaining('Rien n’est envoyé'), findsOneWidget);
    expect(apps.scans, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();
    expect(apps.scans, 1);

    expect(find.text('Danger$_nbsp!'), findsOneWidget);
    expect(
      find.text(
        'Au moins une appli peut voler vos codes ou votre argent. '
        'Désinstallez-la.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('4 applis installées par vous'), findsOneWidget);
    expect(find.text('Dangereuses probables (1)'), findsOneWidget);
    expect(find.text('Movie Box'), findsOneWidget);
    await flow.scrollTo(tester, find.text('À vérifier (1)'));
    expect(find.text('Lampe'), findsOneWidget);
    await flow.scrollTo(tester, find.text('Sans signe d’arnaque (2)'));
    // Les applis sans signe sont repliées.
    expect(find.text('Lefaso.net'), findsNothing);
    await tester.tap(find.text('Voir les 2 applis'));
    await tester.pumpAndSettle();
    expect(find.text('Lefaso.net'), findsOneWidget);
    expect(find.text('Wave'), findsOneWidget);
    await flow.scrollTo(
      tester,
      find.textContaining('84 applis du système n’ont pas été examinées'),
    );

    // Retour vers le haut de la liste.
    await tester.scrollUntilVisible(
      find.text('Movie Box'),
      -200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Movie Box'));
    await tester.pumpAndSettle();
    expect(
      find.text('Installée depuis un fichier, via Xender'),
      findsOneWidget,
    );
    expect(find.text('Vole l’argent mobile'), findsOneWidget);
    expect(find.text('Contrôle l’écran'), findsOneWidget);
    await scrollSheet(tester, find.text('Couper son accessibilité'));
    await tester.tap(find.text('Couper son accessibilité'));
    await tester.pumpAndSettle();
    await scrollSheet(
      tester,
      find.text('Ouvrir dans Android pour la désinstaller'),
    );
    await tester.tap(find.text('Ouvrir dans Android pour la désinstaller'));
    await tester.pumpAndSettle();
    expect(apps.opened, ['accessibility', 'app:com.movie.box.free']);
    await scrollSheet(tester, find.textContaining('changez vos codes secrets'));
    expect(find.textContaining('changez vos codes secrets'), findsOneWidget);
  });

  testWidgets('aucune appli inquiétante : message rassurant', (tester) async {
    final apps = FakeAppsPlatform(
      inventory: const AppsInventory(apps: [wave, lefaso], systemApps: 0),
    );
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();
    expect(find.text('Rien de suspect'), findsOneWidget);
    expect(
      find.textContaining('Aucune appli inquiétante trouvée'),
      findsOneWidget,
    );
    expect(find.textContaining('applis du système'), findsNothing);
  });

  testWidgets('Android refuse : erreur et « Réessayer »', (tester) async {
    final apps = FakeAppsPlatform(inventory: null);
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();
    expect(find.text('Les applis n’ont pas pu être lues'), findsOneWidget);
    apps.inventory = const AppsInventory(apps: [wave], systemApps: 1);
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(apps.scans, 2);
    expect(find.text('Rien de suspect'), findsOneWidget);
  });

  test('lecture de la réponse d’Android', () {
    final inventory = AppsInventory.fromPlatform({
      'systemApps': 12,
      'apps': [
        {
          'packageName': 'com.movie.box.free',
          'label': ' Movie Box ',
          'versionCode': 21,
          'minSdk': 21,
          'size': 12900000,
          'certificateSha256': 'ab12',
          'previousCertificatesSha256': ['cd34', 7],
          'certificateSubject': 'CN=Movie, O=Box',
          'installer': null,
          'initiator': 'cn.xender',
          'initiatorLabel': 'Xender',
          'granted': ['android.permission.READ_SMS'],
          'requested': ['android.permission.READ_SMS', 42],
          'accessibility': true,
          'notifications': false,
          'deviceAdmin': true,
          'debugCertificate': false,
          'firstInstalled': 1764720000000,
          'icon': Uint8List.fromList([1, 2]),
        },
        {'label': 'sans identifiant'},
        'n’importe quoi',
      ],
    })!;
    expect(inventory.systemApps, 12);
    final app = inventory.apps.single;
    expect(app.label, 'Movie Box');
    expect(app.source, InstallSource.outsideStore);
    expect(app.grantedPermissions, {'android.permission.READ_SMS'});
    expect(app.requestedPermissions, {'android.permission.READ_SMS'});
    expect(app.accessibilityEnabled, isTrue);
    expect(app.deviceAdminActive, isTrue);
    expect(app.firstInstalled, isNotNull);
    expect(app.versionCode, 21);
    expect(app.minSdk, 21);
    expect(app.sizeBytes, 12900000);
    expect(app.certificateSha256, 'ab12');
    expect(app.certificateSubject, 'CN=Movie, O=Box');
    expect(app.previousCertificatesSha256, {'cd34'});
    expect(inventory.icons.keys, ['com.movie.box.free']);
    expect(AppsInventory.fromPlatform('rien'), isNull);
  });

  testWidgets('fiche de l’appli : identifiant, version, détails techniques, '
      'copie', (tester) async {
    final apps = FakeAppsPlatform(
      inventory: const AppsInventory(apps: [movieBox], systemApps: 3),
    );
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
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
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();
    await flow.scrollTo(tester, find.text('Movie Box'));
    await tester.tap(find.text('Movie Box'));
    await tester.pumpAndSettle();

    await scrollSheet(tester, find.text('Fiche de l’appli'));
    await scrollSheet(tester, find.text('Pouvoirs actifs'));
    expect(find.text('com.movie.box.free'), findsOneWidget);
    expect(find.text('2.1 (n° 21)'), findsOneWidget);
    expect(find.textContaining('12,3'), findsOneWidget);
    expect(find.text('Accessibilité (contrôle de l’écran)'), findsOneWidget);

    await scrollSheet(tester, find.text('Détails techniques'));
    await tester.tap(find.text('Détails techniques'));
    await tester.pumpAndSettle();
    await scrollSheet(tester, find.text('Xender (cn.xender)'));
    expect(find.text('aucun (fichier installé à la main)'), findsOneWidget);
    expect(find.text('Xender (cn.xender)'), findsOneWidget);
    await scrollSheet(tester, find.text('API 22 · Android 5.1'));
    expect(find.text('API 21 · Android 5.0'), findsOneWidget);
    await scrollSheet(tester, find.text('CN=Movie, O=Box'));
    expect(find.textContaining('ab12cd34'), findsOneWidget);
    await scrollSheet(tester, find.text('Autorisations accordées (2)'));
    // Mot simple d'abord, nom Android entre parenthèses.
    expect(
      find.text(
        'Lire vos SMS, donc vos codes (READ_SMS)\n'
        'Lire vos SMS, donc vos codes (RECEIVE_SMS)',
      ),
      findsOneWidget,
    );

    await scrollSheet(tester, find.text('Copier la fiche'));
    await tester.tap(find.text('Copier la fiche'));
    await tester.pumpAndSettle();
    expect(find.text('Fiche de l’appli copiée.'), findsOneWidget);
    expect(copied.single, startsWith('Movie Box\n'));
    expect(copied.single, contains('Identifiant$_nbsp: com.movie.box.free'));
    expect(copied.single, contains('(READ_SMS)'));
  });

  testWidgets('copie de Wave signée par quelqu’un d’autre : dangereuse, '
      'signature différente dans la fiche', (tester) async {
    const copy = InstalledAppFacts(
      packageName: 'com.wave.personal',
      label: 'Wave',
      initiator: 'com.whatsapp',
      initiatorLabel: 'WhatsApp',
      certificateSha256:
          '0000000000000000000000000000000000000000000000000000000000000001',
    );
    final apps = FakeAppsPlatform(
      inventory: const AppsInventory(apps: [copy], systemApps: 0),
    );
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();
    expect(find.text('Dangereuses probables (1)'), findsOneWidget);
    await flow.scrollTo(tester, find.text('Wave'));
    await tester.tap(find.text('Wave'));
    await tester.pumpAndSettle();
    expect(find.textContaining('n’est pas signée par Wave'), findsOneWidget);
    await scrollSheet(tester, find.text('Signature'));
    expect(
      find.text('Différente de celle de l’appli officielle Wave'),
      findsOneWidget,
    );
  });

  testWidgets('vraie Wave installée par fichier : même signature', (
    tester,
  ) async {
    const genuine = InstalledAppFacts(
      packageName: 'com.wave.personal',
      label: 'Wave',
      certificateSha256:
          'd9657fa65681441c67a97bd5d19b4e91f0ed1e7a80e483f176c1f54d10611339',
    );
    final apps = FakeAppsPlatform(
      inventory: const AppsInventory(apps: [genuine], systemApps: 0),
    );
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();
    expect(find.text('Dangereuses probables (1)'), findsNothing);
    await flow.scrollTo(tester, find.text('Wave'));
    await tester.tap(find.text('Wave'));
    await tester.pumpAndSettle();
    await scrollSheet(tester, find.text('Signature'));
    expect(
      find.text('Identique à celle de l’appli officielle Wave'),
      findsOneWidget,
    );
  });

  testWidgets('recherche : nom ou identifiant, applis repliées comprises, '
      'aucun résultat, effacer', (tester) async {
    final apps = FakeAppsPlatform(
      inventory: const AppsInventory(
        apps: [wave, movieBox, lefaso, torch],
        systemApps: 84,
      ),
    );
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();

    final field = find.widgetWithText(TextField, 'Chercher une appli');
    await flow.scrollTo(tester, field);
    // Lefaso.net est repliée dans « Sans signe d’arnaque » : la recherche
    // la montre quand même.
    expect(find.text('Lefaso.net'), findsNothing);
    await tester.enterText(field, 'LEFASO');
    await tester.pumpAndSettle();
    expect(find.text('1 appli trouvée'), findsOneWidget);
    expect(find.text('Lefaso.net'), findsOneWidget);
    expect(find.text('Movie Box'), findsNothing);
    expect(find.textContaining('Dangereuses probables'), findsNothing);

    await tester.enterText(field, 'com.');
    await tester.pumpAndSettle();
    expect(find.text('3 applis trouvées'), findsOneWidget);

    await tester.enterText(field, 'calculette');
    await tester.pumpAndSettle();
    expect(
      find.text('Aucune appli ne correspond à «${_nbsp}calculette$_nbsp».'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Effacer la recherche'));
    await tester.pumpAndSettle();
    expect(find.text('Dangereuses probables (1)'), findsOneWidget);
    expect(find.textContaining('trouvée'), findsNothing);
  });

  testWidgets('la recherche reste en haut de l’écran quand on fait défiler', (
    tester,
  ) async {
    final apps = FakeAppsPlatform(
      inventory: AppsInventory(
        apps: [
          movieBox,
          for (var i = 0; i < 30; i++)
            InstalledAppFacts(packageName: 'com.app$i', label: 'Appli $i'),
        ],
        systemApps: 0,
      ),
    );
    await pumpSafeLinkApp(tester, appsPlatform: apps);
    await openApps(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Vérifier mes applis'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Chercher une appli');
    await flow.scrollTo(tester, find.text('Vérifier à nouveau'));
    // Tout en bas de la liste : le champ est toujours là, utilisable.
    expect(field.hitTestable(), findsOneWidget);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(tester.getRect(field).top, greaterThanOrEqualTo(0));
    expect(tester.getRect(field).bottom, lessThan(screen.height / 3));
    await tester.enterText(field, 'appli 2');
    await tester.pumpAndSettle();
    expect(find.text('11 applis trouvées'), findsOneWidget);
  });

  test('recherche sans majuscules ni accents', () {
    final report = InstalledAppAnalyzer().report(
      const [
        InstalledAppFacts(packageName: 'bf.meteo', label: 'Météo Faso'),
        InstalledAppFacts(packageName: 'com.torch', label: 'Lampe'),
      ],
      systemAppsSkipped: 0,
      scannedAt: DateTime.utc(2026, 12, 4),
    );
    expect(appsMatching(report.results, '  '), isNull);
    expect(appsMatching(report.results, 'METEO')!.map((r) => r.facts.label), [
      'Météo Faso',
    ]);
    expect(appsMatching(report.results, 'ampe')!.single.facts.label, 'Lampe');
  });

  test('versions d’Android connues et inconnues', () {
    expect(androidRelease(24), '7.0');
    expect(androidRelease(36), '16');
    expect(androidRelease(99), isNull);
  });

  testWidgets('chaque indice a un pictogramme', (tester) async {
    await pumpSafeLinkApp(tester);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).first),
    );
    for (final code in InstalledAppSignalCodes.all) {
      expect(signalPictogram(code, l10n), isNotNull, reason: code);
    }
  });
}
