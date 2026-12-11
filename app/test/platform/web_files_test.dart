import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/web/browser.dart';
import 'package:safelink/features/analysis/analysis_screen.dart';
import 'package:safelink/features/capture/annotated_capture.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/capture/web_files.dart';
import 'package:safelink/features/document/document_check.dart';
import 'package:safelink/features/results/result_views.dart';
import 'package:safelink/features/scanner/web_scanner_view.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

import '../capture/capture_reader_test.dart' show tesseractOutput;
import '../features/analysis_flow_test.dart' as flow;
import '../features/capture_flow_test.dart' show openCapture, pickCapture;
import '../helpers/fake_capture.dart';
import '../helpers/pump_app.dart';

// SafeLink Web, lot W3 : photo, QR code et documents choisis dans le
// navigateur, lus dans la page. Les octets restent en mémoire et sont
// oubliés après la lecture.

/// Réponse de tesseract.js (web/safelink_web.js) : mêmes champs que le
/// canal Android, nombres entiers.
Map<Object?, Object?> _ocr(String raw) {
  final layout = fakeLayout(raw);
  return {
    'status': 'ok',
    'text': raw,
    'confidence': 88,
    'width': 270,
    'height': 600,
    'words': [
      for (final w in layout.words)
        {
          'text': w.text,
          'line': w.line,
          'l': (w.box.left * 270).round(),
          't': (w.box.top * 600).round(),
          'r': (w.box.right * 270).round(),
          'b': (w.box.bottom * 600).round(),
          'c': w.confidence,
        },
    ],
  };
}

PickedFile _file(Uint8List bytes, [String name = 'capture.png']) =>
    (name: name, type: 'image/png', bytes: bytes);

void main() {
  const iphone = PlatformFeatures(TargetPlatform.iOS, web: true);
  final png = File('test/fixtures/capture/sms.png').readAsBytesSync();

  test('WebCapture : lecture dans la page, octets oubliés ensuite', () async {
    PickedFile? next = _file(png);
    final read = <Uint8List>[];
    final capture = WebCapture(
      picker: (accept) async {
        expect(accept, 'image/*');
        return next;
      },
      reader: (bytes) async {
        read.add(bytes);
        return _ocr(tesseractOutput);
      },
    );
    final id = (await capture.pick())!;
    expect(id, startsWith('web:'));
    expect(id, isNot(contains('capture.png')));
    final reading = await capture.read(id) as CaptureRead;
    expect(read.single, same(png));
    expect(reading.bytes, same(png));
    expect(reading.confidence, 88);
    expect(reading.layout!.words, isNotEmpty);
    await capture.discard(reading.path);
    expect(await capture.read(id), isA<CaptureUnreadable>());

    // Rien de choisi ; lecture impossible ; image trop lourde.
    next = null;
    expect(await capture.pick(), isNull);
    final failing = WebCapture(
      picker: (_) async => _file(png),
      reader: (_) async => null,
    );
    expect(
      await failing.read((await failing.pick())!),
      isA<CaptureUnreadable>(),
    );
    final heavy = WebCapture(
      picker: (_) async => _file(Uint8List(webMaxFileBytes + 1)),
      reader: (_) async => fail('pas de lecture'),
    );
    expect(await heavy.read((await heavy.pick())!), isA<CaptureTooLarge>());
  });

  test(
    'WebDocuments : nom gardé, limite de 30 Mo, lu une seule fois',
    () async {
      var bytes = Uint8List.fromList('Bonjour'.codeUnits);
      final docs = WebDocuments(
        picker: (accept) async {
          expect(accept, contains('.pdf'));
          expect(accept, contains('.docx'));
          return _file(bytes, 'facture.pdf');
        },
      );
      final id = (await docs.pick())!;
      final file = await docs.read(id);
      expect(file.status, DocumentFileStatus.ok);
      expect(file.name, 'facture.pdf');
      expect(file.bytes, same(bytes));
      expect((await docs.read(id)).status, DocumentFileStatus.unreadable);

      bytes = Uint8List(webMaxFileBytes + 1);
      final heavy = await docs.read((await docs.pick())!);
      expect(heavy.status, DocumentFileStatus.tooLarge);
      expect(heavy.name, 'facture.pdf');
    },
  );

  testWidgets('photo vérifiée sur iPhone, capture annotée', (tester) async {
    await pumpSafeLinkApp(
      tester,
      platformFeatures: iphone,
      capturePlatform: WebCapture(
        picker: (_) async => _file(png),
        reader: (_) async => _ocr(tesseractOutput),
      ),
    );
    await openCapture(tester);
    await pickCapture(tester);
    expect(find.byType(AnalysisScreen), findsOneWidget);
    expect(find.byType(MessageResultView), findsOneWidget);
    expect(find.text('Danger !'), findsOneWidget);
    expect(find.byType(AnnotatedCapture), findsOneWidget);
  });

  testWidgets('Accueil sur iPhone : QR code, photo et document proposés', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, platformFeatures: iphone);
    for (final shown in [
      'Scanner un QR code',
      'Vérifier une photo',
      'Vérifier un document',
    ]) {
      await flow.scrollTo(tester, find.text(shown));
      expect(find.text(shown), findsOneWidget, reason: shown);
    }
  });

  group('scanner du site', () {
    Future<List<String>> pumpScanner(
      WidgetTester tester, {
      required String? qr,
      List<bool>? cameras,
    }) async {
      final read = <String>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            webPhotoPickerProvider.overrideWithValue(({required camera}) async {
              cameras?.add(camera);
              return _file(png);
            }),
            captureQrReaderProvider.overrideWithValue((_) async => qr),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('fr'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: WebScannerView(
              onRead: (text) async {
                read.add(text);
                return false;
              },
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return read;
    }

    testWidgets('QR code pris en photo puis vérifié', (tester) async {
      final cameras = <bool>[];
      final read = await pumpScanner(
        tester,
        qr: 'https://orange-verif.top/login',
        cameras: cameras,
      );
      expect(find.text('Prenez le QR code en photo'), findsOneWidget);
      await tester.tap(find.text('Prendre une photo'));
      await tester.pumpAndSettle();
      expect(cameras, [true]);
      expect(read, ['https://orange-verif.top/login']);
      await tester.tap(find.text('Choisir une photo'));
      await tester.pumpAndSettle();
      expect(cameras, [true, false]);
    });

    testWidgets('aucun QR code : conseil pour reprendre la photo', (
      tester,
    ) async {
      final read = await pumpScanner(tester, qr: null);
      await tester.tap(find.text('Choisir une photo'));
      await tester.pumpAndSettle();
      expect(read, isEmpty);
      expect(find.textContaining('Aucun QR code trouvé'), findsOneWidget);
    });
  });
}
