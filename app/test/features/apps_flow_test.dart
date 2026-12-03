import 'dart:typed_data';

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

    await flow.scrollTo(tester, find.text('Movie Box'));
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
    expect(inventory.icons.keys, ['com.movie.box.free']);
    expect(AppsInventory.fromPlatform('rien'), isNull);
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
