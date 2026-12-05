import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/apk/apk_check.dart';
import 'package:safelink/features/apk/apk_screen.dart';
import 'package:safelink/features/home/home_screen.dart';
import 'package:safelink/features/share/shared_content.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_apk.dart';
import '../helpers/fake_share.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _nbsp = '\u00a0';

/// Empreinte de la clé de développement de SafeLink.
const _devCert =
    '8127fb60c75d11dda39c5b8c10419c3f6e8f34a53d5936f56c6db4fb99c47553';

/// Fausse « mise à jour » d'argent mobile : lit les SMS et contrôle
/// l'écran.
final stealer = ApkInspected(
  const ApkFacts(
    packageName: 'com.om.update.service',
    label: 'Orange Money Mise à jour',
    fileName: 'OrangeMoney-update.apk',
    versionName: '5.2',
    targetSdk: 34,
    accessibilityService: true,
    permissions: {
      'android.permission.READ_SMS',
      'android.permission.RECEIVE_SMS',
      'android.permission.INTERNET',
    },
    certificateSha256: 'AA:BB:CC',
    sizeBytes: 12897485,
  ),
  icon: Uint8List.fromList([0, 1, 2]),
);

/// Appli sans pouvoir dangereux.
final calculator = ApkInspected(
  const ApkFacts(
    packageName: 'org.exemple.calculatrice',
    label: 'Calculatrice',
    targetSdk: 34,
    permissions: {'android.permission.INTERNET'},
  ),
);

/// Ouvre la vérification d'APK depuis l'accueil.
Future<void> openApkCheck(WidgetTester tester) async {
  await flow.scrollTo(tester, find.text('Vérifier un fichier APK'));
  await tester.tap(find.text('Vérifier un fichier APK'));
  await tester.pumpAndSettle();
  expect(find.byType(ApkScreen), findsOneWidget);
}

void main() {
  testWidgets('accueil → choix du fichier → verdict « dangereuse »', (
    tester,
  ) async {
    final apk = FakeApkPlatform(files: {'content://a': stealer});
    await pumpSafeLinkApp(tester, apkPlatform: apk);
    await flow.scrollTo(
      tester,
      find.text('Une appli reçue, examinée sans l’installer'),
    );
    await openApkCheck(tester);
    expect(find.text('Choisir le fichier APK'), findsOneWidget);
    expect(apk.picks, 0);

    // Sélecteur refermé sans choix : rien ne change.
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    expect(apk.picks, 1);
    expect(apk.inspected, isEmpty);
    expect(find.text('Choisir le fichier APK'), findsOneWidget);

    apk.picked = 'content://a';
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    expect(apk.inspected, ['content://a']);
    expect(find.byType(ApkResultView), findsOneWidget);
    expect(find.text('Appli dangereuse probable'), findsOneWidget);
    expect(find.text('Orange Money Mise à jour'), findsOneWidget);
    expect(find.text('Version 5.2 · 12,3${_nbsp}Mo'), findsOneWidget);
    expect(find.text('Examinée sans être installée'), findsOneWidget);
    // L'icône illisible laisse place au pictogramme.
    expect(tester.takeException(), isNull);
    for (final reason in [
      'Vole l’argent mobile',
      'Contrôle l’écran',
      'Lit vos SMS',
      // Nom d'Orange, identifiant inconnu d'Orange.
      'Fausse appli de marque',
      'Hors du Play Store',
    ]) {
      await flow.scrollTo(tester, find.text(reason));
    }
    // Les pouvoirs passent avant l'origine du fichier.
    expect(
      tester.getTopLeft(find.text('Vole l’argent mobile')).dy,
      lessThan(tester.getTopLeft(find.text('Hors du Play Store')).dy),
    );
    // Autorisations en mots simples, sans le nom Android.
    await flow.scrollTo(
      tester,
      find.text('Ce qu’elle pourra faire si vous l’installez'),
    );
    await flow.scrollTo(tester, find.text('Lire vos SMS, donc vos codes'));
    await flow.scrollTo(
      tester,
      find.text('Et 1 autorisation ordinaire (Internet, notifications…).'),
    );
    for (final action in [
      'N’installez pas',
      'Supprimez le fichier',
      'Passez par le Play Store',
      'Déjà installée$_nbsp? Désinstallez',
      'Prévenez l’expéditeur',
    ]) {
      await flow.scrollTo(tester, find.text(action));
    }
    // Mode expert : détails techniques.
    await flow.scrollTo(tester, find.text('Détails techniques'));
    await tester.tap(find.text('Détails techniques'));
    await tester.pumpAndSettle();
    await flow.scrollTo(tester, find.text('com.om.update.service'));
    await flow.scrollTo(tester, find.text('AA:BB:CC'));
    await flow.scrollTo(
      tester,
      find.text(
        'INTERNET\n'
        'Lire vos SMS, donc vos codes (READ_SMS)\n'
        'Lire vos SMS, donc vos codes (RECEIVE_SMS)',
      ),
    );

    // Retour : l'accueil.
    await flow.pressBack(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('appli sans pouvoir dangereux : prudence, jamais « sûr »', (
    tester,
  ) async {
    final apk = FakeApkPlatform(
      picked: 'content://b',
      files: {'content://b': calculator},
    );
    await pumpSafeLinkApp(tester, apkPlatform: apk, expert: false);
    await openApkCheck(tester);
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    // Mode simple : la phrase simple, jamais « sûr ».
    expect(
      find.text(
        'Aucun pouvoir dangereux trouvé. Installez-la seulement si vous '
        'savez d’où elle vient.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('sûr'), findsNothing);
    await flow.scrollTo(tester, find.text('Hors du Play Store'));
    await flow.scrollTo(tester, find.text('Passez par le Play Store'));
    // Mode simple : pas de détails techniques.
    expect(find.text('Détails techniques'), findsNothing);

    // Un autre fichier.
    apk
      ..picked = 'content://a'
      ..files['content://a'] = stealer;
    await flow.scrollTo(tester, find.text('Choisir un autre fichier'));
    await tester.tap(find.text('Choisir un autre fichier'));
    await tester.pumpAndSettle();
    expect(find.text('N’installez surtout pas cette appli.'), findsOneWidget);
  });

  testWidgets('APK de SafeLink signé par FasoSoft : appli officielle', (
    tester,
  ) async {
    final apk = FakeApkPlatform(
      picked: 'content://s',
      files: {
        'content://s': ApkInspected(
          const ApkFacts(
            packageName: 'com.fasosoft.safelink',
            label: 'SafeLink',
            fileName: 'SafeLink-0.1.0-dev-2cce5fb-arm64-v8a.apk',
            targetSdk: 36,
            permissions: {
              'android.permission.INTERNET',
              'android.permission.SYSTEM_ALERT_WINDOW',
              'android.permission.REQUEST_INSTALL_PACKAGES',
            },
            certificateSha256: _devCert,
          ),
        ),
      },
    );
    await pumpSafeLinkApp(tester, apkPlatform: apk);
    await openApkCheck(tester);
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    expect(
      find.text('Appli officielle SafeLink$_nbsp: signature vérifiée'),
      findsOneWidget,
    );
    expect(find.text('Hors du Play Store'), findsNothing);
    expect(find.text('N’installez pas'), findsNothing);
    await flow.scrollTo(tester, find.text('Vous pouvez la garder'));
  });

  testWidgets('fausse copie de SafeLink : dangereuse', (tester) async {
    final apk = FakeApkPlatform(
      picked: 'content://f',
      files: {
        'content://f': ApkInspected(
          const ApkFacts(
            packageName: 'com.fasosoft.safelink',
            label: 'SafeLink',
            targetSdk: 36,
            certificateSha256: 'ab',
          ),
        ),
      },
    );
    await pumpSafeLinkApp(tester, apkPlatform: apk);
    await openApkCheck(tester);
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    expect(find.text('Appli dangereuse probable'), findsOneWidget);
    await flow.scrollTo(tester, find.text('Fausse appli de marque'));
  });

  testWidgets('fichier trop gros : refus expliqué, autre fichier', (
    tester,
  ) async {
    final apk = FakeApkPlatform(
      picked: 'content://gros',
      files: {'content://gros': const ApkTooLarge(), 'content://b': calculator},
    );
    await pumpSafeLinkApp(tester, apkPlatform: apk);
    await openApkCheck(tester);
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    expect(find.text('Fichier trop gros'), findsOneWidget);
    expect(find.byType(ApkResultView), findsNothing);
    apk.picked = 'content://b';
    await tester.tap(find.text('Choisir un autre fichier'));
    await tester.pumpAndSettle();
    expect(find.text('Aucun pouvoir dangereux relevé'), findsOneWidget);
  });

  testWidgets('fichier illisible : « non analysable », sans carte d’appli', (
    tester,
  ) async {
    final apk = FakeApkPlatform(picked: 'content://photo');
    await pumpSafeLinkApp(tester, apkPlatform: apk);
    await openApkCheck(tester);
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    expect(find.text('Fichier illisible'), findsOneWidget);
    expect(find.byType(ApkIdentityCard), findsNothing);
    await flow.scrollTo(tester, find.text('Supprimez le fichier'));
  });

  testWidgets('erreur inattendue : aucun verdict, « Réessayer »', (
    tester,
  ) async {
    final apk = FakeApkPlatform(
      picked: 'content://b',
      files: {'content://b': calculator},
      failure: Exception('panne'),
    );
    await pumpSafeLinkApp(tester, apkPlatform: apk);
    await openApkCheck(tester);
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    expect(find.text('L’analyse n’a pas abouti'), findsOneWidget);
    expect(find.byType(ApkResultView), findsNothing);
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Aucun pouvoir dangereux relevé'), findsOneWidget);
    expect(apk.inspected, ['content://b', 'content://b']);
  });

  testWidgets('APK partagé depuis une autre appli : examiné tout de suite', (
    tester,
  ) async {
    final apk = FakeApkPlatform(files: {'content://wa': stealer});
    final share = FakeShareSource([const SharedApk('content://wa')]);
    await pumpSafeLinkApp(tester, apkPlatform: apk, shareSource: share);
    expect(find.byType(ApkScreen), findsOneWidget);
    expect(find.text('Appli dangereuse probable'), findsOneWidget);
    expect(apk.picks, 0);

    // Un second partage pendant que l'écran est ouvert le remplace.
    apk.files['content://wa2'] = calculator;
    share.send(const SharedApk('content://wa2'));
    await tester.pumpAndSettle();
    expect(find.text('Aucun pouvoir dangereux relevé'), findsOneWidget);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (referenceSize, 1.0),
  ]) {
    testWidgets('mise en page : ${size.width} dp, texte × $scale', (
      tester,
    ) async {
      final apk = FakeApkPlatform(
        picked: 'content://a',
        files: {'content://a': stealer, 'content://gros': const ApkTooLarge()},
      );
      await pumpSafeLinkApp(
        tester,
        apkPlatform: apk,
        size: size,
        textScale: scale,
      );
      await openApkCheck(tester);
      await flow.scrollTo(tester, find.text('Choisir le fichier APK'));
      await tester.tap(find.text('Choisir le fichier APK'));
      await tester.pumpAndSettle();
      await flow.scrollTo(tester, find.text('Détails techniques'));
      await tester.tap(find.text('Détails techniques'));
      await tester.pumpAndSettle();
      await flow.scrollTo(tester, find.text('Choisir un autre fichier'));
      apk.picked = 'content://gros';
      await tester.tap(find.text('Choisir un autre fichier'));
      await tester.pumpAndSettle();
      expect(find.text('Fichier trop gros'), findsOneWidget);
    });
  }
}
