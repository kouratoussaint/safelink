import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/analysis/analysis_screen.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/capture/capture_screen.dart';
import 'package:safelink/features/home/home_screen.dart';
import 'package:safelink/features/results/result_views.dart';
import 'package:safelink/features/share/share_screen.dart';
import 'package:safelink/features/share/shared_content.dart';

import '../capture/capture_reader_test.dart' show tesseractOutput;
import '../helpers/fake_capture.dart';
import '../helpers/fake_share.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _image = 'test/fixtures/capture/sms.png';
const _nbsp = ' ';

/// Capture d'un SMS d'arnaque, lue avec une bonne confiance.
const sms = CaptureRead(text: tesseractOutput, confidence: 91, path: _image);

/// Ouvre la lecture d'une capture depuis l'accueil.
Future<void> openCapture(WidgetTester tester) async {
  await flow.scrollTo(tester, find.text('Vérifier une capture d’écran'));
  await tester.tap(find.text('Vérifier une capture d’écran'));
  await tester.pumpAndSettle();
  expect(find.byType(CaptureScreen), findsOneWidget);
}

/// Montre puis touche le bouton [label].
Future<void> showAndTap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> pickCapture(WidgetTester tester) async {
  await tester.tap(find.text('Choisir une capture'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('accueil → choix → texte montré, corrigé, puis vérifié', (
    tester,
  ) async {
    final capture = FakeCapturePlatform(images: {'content://a': sms});
    await pumpSafeLinkApp(tester, capturePlatform: capture);
    await flow.scrollTo(
      tester,
      find.text('Le texte de l’image est lu, puis vérifié'),
    );
    await openCapture(tester);
    expect(capture.picks, 0);

    // Sélecteur refermé sans choix : rien ne change.
    await pickCapture(tester);
    expect(capture.picks, 1);
    expect(capture.reads, isEmpty);

    capture.picked = 'content://a';
    await pickCapture(tester);
    expect(capture.reads, ['content://a']);
    // Le texte lu est montré avant tout verdict.
    expect(find.text('Texte lu dans l’image'), findsWidgets);
    expect(
      find.text('Corrigez une lettre mal lue avant de vérifier.'),
      findsOneWidget,
    );
    expect(find.byType(MessageResultView), findsNothing);
    expect(find.textContaining('orange-money-bonus.xyz'), findsOneWidget);
    // La copie de l'image est effacée dès la lecture.
    expect(capture.discarded, [_image]);

    // Correction d'une lettre, puis vérification.
    await tester.enterText(
      find.byType(EditableText),
      'Service client Orange : votre compte sera suspendu. Envoyez le code '
      'reçu au 76 21 43 65.',
    );
    await tester.pumpAndSettle();
    await showAndTap(tester, 'Vérifier ce texte');
    await tester.pumpAndSettle();
    expect(find.byType(AnalysisScreen), findsOneWidget);
    expect(find.byType(MessageResultView), findsOneWidget);
    expect(find.text('Danger$_nbsp!'), findsOneWidget);
  });

  testWidgets('plusieurs liens : choix, titre « Capture d’écran lue »', (
    tester,
  ) async {
    final capture = FakeCapturePlatform(
      picked: 'content://b',
      images: {
        'content://b': const CaptureRead(
          text:
              'Payez ici https://colis-bf.top/payer ou sur\n'
              'www.suivi.exemple.org',
          confidence: 88,
          path: _image,
        ),
      },
    );
    await pumpSafeLinkApp(tester, capturePlatform: capture);
    await openCapture(tester);
    await pickCapture(tester);
    await showAndTap(tester, 'Vérifier ce texte');
    await tester.pumpAndSettle();
    expect(find.byType(ShareScreen), findsOneWidget);
    expect(appBarTitle('Capture d’écran lue'), findsOneWidget);
  });

  testWidgets('QR code dans l’image : vérifié à part', (tester) async {
    final capture = FakeCapturePlatform(
      picked: 'content://qr',
      images: {
        'content://qr': const CaptureRead(
          text: '',
          confidence: 0,
          path: _image,
        ),
      },
    );
    await pumpSafeLinkApp(
      tester,
      capturePlatform: capture,
      captureQrReader: fakeQrReader('https://lefaso.net/'),
    );
    await openCapture(tester);
    await pickCapture(tester);
    expect(find.text('QR code dans l’image'), findsOneWidget);
    // Pas de texte : ni champ ni bouton de vérification du texte.
    expect(find.text('Vérifier ce texte'), findsNothing);
    await tester.tap(find.text('Vérifier le QR code'));
    await tester.pumpAndSettle();
    expect(find.byType(LinkResultView), findsOneWidget);
  });

  testWidgets('QR code de Wi-Fi : expliqué, rien à vérifier', (tester) async {
    final capture = FakeCapturePlatform(
      picked: 'content://wifi',
      images: {'content://wifi': sms},
    );
    await pumpSafeLinkApp(
      tester,
      capturePlatform: capture,
      captureQrReader: fakeQrReader('WIFI:T:WPA;S:Maquis;P:secret;;'),
    );
    await openCapture(tester);
    await pickCapture(tester);
    expect(
      find.text(
        'Ce QR code donne accès à un réseau Wi-Fi$_nbsp: rien à vérifier.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('secret'), findsNothing);
    expect(find.text('Vérifier le QR code'), findsNothing);
  });

  testWidgets('lecture difficile : invitation à relire', (tester) async {
    final capture = FakeCapturePlatform(
      picked: 'content://flou',
      images: {
        'content://flou': const CaptureRead(
          text: 'Envoyez le c0de',
          confidence: 41,
          path: _image,
        ),
      },
    );
    await pumpSafeLinkApp(tester, capturePlatform: capture);
    await openCapture(tester);
    await pickCapture(tester);
    expect(
      find.text('Lecture difficile$_nbsp: relisez le texte avant de vérifier.'),
      findsOneWidget,
    );
  });

  testWidgets('rien lu, trop lourde, illisible : expliqué, autre image', (
    tester,
  ) async {
    final capture = FakeCapturePlatform(
      picked: 'content://vide',
      images: {
        'content://vide': const CaptureRead(
          text: '  \n ',
          confidence: 0,
          path: _image,
        ),
        'content://lourde': const CaptureTooLarge(),
        'content://a': sms,
      },
    );
    await pumpSafeLinkApp(tester, capturePlatform: capture);
    await openCapture(tester);
    await pickCapture(tester);
    expect(find.text('Aucun texte lu'), findsOneWidget);

    capture.picked = 'content://lourde';
    await showAndTap(tester, 'Choisir une autre image');
    await tester.pumpAndSettle();
    expect(find.text('Image trop lourde'), findsOneWidget);

    capture.picked = 'content://pdf';
    await showAndTap(tester, 'Choisir une autre image');
    await tester.pumpAndSettle();
    expect(find.text('Image illisible'), findsOneWidget);

    capture.picked = 'content://a';
    await showAndTap(tester, 'Choisir une autre image');
    await tester.pumpAndSettle();
    expect(find.text('Vérifier ce texte'), findsOneWidget);
  });

  testWidgets('erreur inattendue : « Réessayer »', (tester) async {
    final capture = FakeCapturePlatform(
      picked: 'content://a',
      images: {'content://a': sms},
      failure: Exception('panne'),
    );
    await pumpSafeLinkApp(tester, capturePlatform: capture);
    await openCapture(tester);
    await pickCapture(tester);
    expect(find.text('L’analyse n’a pas abouti'), findsOneWidget);
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Vérifier ce texte'), findsOneWidget);
  });

  testWidgets('capture partagée depuis la galerie : lue tout de suite', (
    tester,
  ) async {
    final capture = FakeCapturePlatform(images: {'content://g': sms});
    final share = FakeShareSource([const SharedImage('content://g')]);
    await pumpSafeLinkApp(tester, capturePlatform: capture, shareSource: share);
    expect(find.byType(CaptureScreen), findsOneWidget);
    expect(find.text('Vérifier ce texte'), findsOneWidget);
    expect(capture.picks, 0);
    // Retour : l'accueil.
    await flow.pressBack(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 2.0),
    (referenceSize, 1.0),
  ]) {
    testWidgets('mise en page : ${size.width} dp, texte × $scale', (
      tester,
    ) async {
      final capture = FakeCapturePlatform(
        picked: 'content://a',
        images: {
          'content://a': sms,
          'content://lourde': const CaptureTooLarge(),
        },
      );
      await pumpSafeLinkApp(
        tester,
        capturePlatform: capture,
        captureQrReader: fakeQrReader('https://lefaso.net/'),
        size: size,
        textScale: scale,
      );
      await openCapture(tester);
      await flow.scrollTo(tester, find.text('Choisir une capture'));
      await pickCapture(tester);
      capture.picked = 'content://lourde';
      await showAndTap(tester, 'Choisir une autre image');
      await tester.pumpAndSettle();
      expect(find.text('Image trop lourde'), findsOneWidget);
    });
  }
}
