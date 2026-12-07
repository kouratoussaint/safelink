import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/app.dart';
import 'package:safelink/core/platform/platform_features.dart';

import '../features/analysis_flow_test.dart' as flow;
import '../helpers/pump_app.dart';

// Version Mac : seules les fonctions qui marchent sur Mac sont proposées.
void main() {
  test('fonctions par système', () {
    const android = PlatformFeatures(TargetPlatform.android);
    const mac = PlatformFeatures(TargetPlatform.macOS);
    expect(android.desktop, isFalse);
    expect(android.cameraScanner && android.apkCheck, isTrue);
    expect(android.installedApps && android.systemShortcuts, isTrue);
    expect(mac.desktop, isTrue);
    expect(mac.captureReading, isTrue);
    expect([
      mac.cameraScanner,
      mac.apkCheck,
      mac.installedApps,
      mac.systemShortcuts,
      mac.scamNotifications,
      mac.inAppUpdates,
    ], everyElement(isFalse));
  });

  testWidgets(
    'Accueil sur Mac : capture et conseils, sans les fonctions d’Android',
    (tester) async {
      await pumpSafeLinkApp(tester);
      await flow.scrollTo(tester, find.text('Reconnaître les arnaques'));
      expect(find.text('Vérifier une capture d’écran'), findsOneWidget);
      expect(find.textContaining('son QR code sont lus'), findsOneWidget);
      for (final hidden in [
        'Scanner un QR code',
        'Vérifier un fichier APK',
        'Vérifier sans ouvrir SafeLink',
        'Vérifier mes applis',
      ]) {
        expect(find.text(hidden), findsNothing, reason: hidden);
      }
      await tester.tap(find.text('Reconnaître les arnaques'));
      await tester.pumpAndSettle();
      expect(find.text('Conseils'), findsWidgets);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'Paramètres sur Mac : ni raccourcis, ni alertes, ni mise à jour',
    (tester) async {
      await pumpSafeLinkApp(tester);
      await tapDestination(tester, 'Paramètres');
      await flow.scrollTo(tester, find.text('À propos de SafeLink'));
      expect(find.text('Raccourcis'), findsNothing);
      expect(find.text('Alertes'), findsNothing);
      expect(find.text('Mise à jour de SafeLink'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('fenêtre large : contenu limité à une colonne lisible', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, size: const Size(1400, 900));
    final scaffold = tester.getSize(find.byType(Scaffold).first);
    expect(scaffold.width, desktopMaxWidth);
    final context = tester.element(find.byType(Scaffold).first);
    expect(MediaQuery.textScalerOf(context).scale(10), closeTo(11.2, 0.01));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
