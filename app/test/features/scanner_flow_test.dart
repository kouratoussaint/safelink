import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/analysis/analysis_screen.dart';
import 'package:safelink/features/home/home_screen.dart';
import 'package:safelink/features/results/result_views.dart';
import 'package:safelink/features/scanner/scanner_screen.dart';
import 'package:safelink/features/share/share_screen.dart';

import '../helpers/fake_qr_scanner.dart';
import '../helpers/fake_shortcuts.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _nbsp = ' ';

/// Ouvre le scanner depuis l'accueil.
Future<FakeQrScanner> openScanner(
  WidgetTester tester, {
  FakeShortcuts? shortcuts,
  Size size = referenceSize,
  double textScale = 1,
}) async {
  final scanner = FakeQrScanner();
  await pumpSafeLinkApp(
    tester,
    qrScanner: scanner,
    shortcuts: shortcuts,
    size: size,
    textScale: textScale,
  );
  await flow.scrollTo(tester, find.text('Scanner un QR code'));
  await tester.tap(find.text('Scanner un QR code'));
  await tester.pumpAndSettle();
  expect(find.byType(ScannerScreen), findsOneWidget);
  expect(find.text('Caméra simulée'), findsOneWidget);
  return scanner;
}

void main() {
  testWidgets('l’accueil propose le scanner, jamais « bientôt »', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    await flow.scrollTo(tester, find.text('Scanner un QR code'));
    expect(find.text('Le lien est vérifié, jamais ouvert'), findsOneWidget);
    expect(find.textContaining('Bientôt'), findsNothing);
  });

  testWidgets('lien lu : analysé tout de suite, scanner refermé', (
    tester,
  ) async {
    final scanner = await openScanner(tester);
    expect(await scanner.read('https://lefaso.net/'), isFalse);
    await tester.pumpAndSettle();
    expect(find.byType(ScannerScreen), findsNothing);
    expect(find.byType(AnalysisScreen), findsOneWidget);
    expect(find.byType(LinkResultView), findsOneWidget);
    // Retour : l'accueil, pas la caméra.
    await flow.pressBack(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(scanner.resumes, 0);
  });

  testWidgets('code USSD à appeler : analysé comme un message', (tester) async {
    final scanner = await openScanner(tester);
    await scanner.read('tel:*144*2*1*70123456*5000%23');
    await tester.pumpAndSettle();
    expect(find.byType(MessageResultView), findsOneWidget);
    await flow.scrollTo(tester, find.textContaining('*144*2*1').last);
  });

  testWidgets('plusieurs liens : choix, titre « QR code lu »', (tester) async {
    final scanner = await openScanner(tester);
    await scanner.read(
      'Payez ici https://colis-bf.top/payer ou sur www.suivi.exemple.org',
    );
    await tester.pumpAndSettle();
    expect(find.byType(ShareScreen), findsOneWidget);
    expect(find.text('QR code lu'), findsOneWidget);
    expect(find.text('Que voulez-vous vérifier$_nbsp?'), findsOneWidget);
  });

  testWidgets('réseau Wi-Fi : expliqué, puis un autre code', (tester) async {
    final scanner = await openScanner(tester);
    final keep = scanner.read('WIFI:T:WPA;S:Maquis_Wifi;P:secret;;');
    await tester.pumpAndSettle();
    expect(find.text('Un réseau Wi-Fi'), findsOneWidget);
    expect(
      find.text(
        'Ce QR code sert à se connecter au réseau Wi-Fi '
        '«${_nbsp}Maquis_Wifi$_nbsp».',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('secret'), findsNothing);
    await tester.tap(find.text('Scanner un autre code'));
    await tester.pumpAndSettle();
    expect(await keep, isTrue);
    expect(scanner.resumes, 1);
    expect(find.byType(ScannerScreen), findsOneWidget);
  });

  testWidgets('QR code vide : expliqué ; « Fermer » revient à l’accueil', (
    tester,
  ) async {
    final scanner = await openScanner(tester);
    final keep = scanner.read('   ');
    await tester.pumpAndSettle();
    expect(find.text('QR code vide'), findsOneWidget);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(await keep, isFalse);
    expect(find.byType(ScannerScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Retour Android : accueil', (tester) async {
    await openScanner(tester);
    await flow.pressBack(tester);
    expect(find.byType(ScannerScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('explication lisible en 320 dp, texte à 200 %', (tester) async {
    final scanner = await openScanner(
      tester,
      size: const Size(320, 640),
      textScale: 2,
    );
    unawaited(scanner.read('WIFI:T:WPA;S:Un_nom_de_reseau_tres_long;;'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Fermer'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Fermer'), findsOneWidget);
  });

  testWidgets('croix : retour à l’accueil', (tester) async {
    final scanner = await openScanner(tester);
    scanner.close();
    await tester.pumpAndSettle();
    expect(find.byType(ScannerScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('caméra refusée : la fiche des réglages s’ouvre', (tester) async {
    final shortcuts = FakeShortcuts();
    final scanner = await openScanner(tester, shortcuts: shortcuts);
    scanner.openSettings();
    await tester.pump();
    expect(shortcuts.appSettingsOpened, 1);
  });
}
