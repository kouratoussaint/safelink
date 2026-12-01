import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_capture.dart';

/// Sortie réelle de Tesseract 5 (modèle `tessdata_fast` français) sur une
/// capture de SMS inventée de 1080 × 2400 : coupures de lignes et de
/// paragraphes au milieu des phrases, d'un lien et d'un numéro.
const tesseractOutput =
    '12:41\n'
    '\n'
    '+226 70 21 43 65\n'
    '\n'
    'Service client Orange : votre compte\n'
    'Orange Money sera suspendu\n'
    "aujourd'hui. Pour le garder, composez\n"
    '*144*2*1*70123456*5000# et envoyez le\n'
    '\n'
    'code reçu. 10:20\n'
    '\n'
    'Cliquez vite sur https://orange-money-\n'
    'bonus.xyz/retrait pour recevoir vos\n'
    '\n'
    '500 000 FCFA. 10:27\n'
    '\n'
    'Appelez notre conseiller au 76 21 43\n'
    '\n'
    '65 avant 18 h. 10:21\n';

void main() {
  group('texte reconnu remis en forme', () {
    test('lien, numéro et code recollés ; phrases gardées', () {
      final text = tidyRecognizedText(tesseractOutput);
      expect(
        text,
        '12:41 +226 70 21 43 65 Service client Orange : votre compte Orange '
        "Money sera suspendu aujourd'hui. Pour le garder, composez "
        '*144*2*1*70123456*5000# et envoyez le code reçu. 10:20\n'
        'Cliquez vite sur https://orange-money-bonus.xyz/retrait pour '
        'recevoir vos 500 000 FCFA. 10:27\n'
        'Appelez notre conseiller au 76 21 43 65 avant 18 h. 10:21',
      );
      final extraction = MessageExtractor().extract(
        MessagePreprocessor.prepare(text),
      );
      expect(extraction.links.map((l) => l.url), [
        'https://orange-money-bonus.xyz/retrait',
      ]);
      expect(extraction.ussdCodes.map((u) => u.code), [
        '*144*2*1*70123456*5000#',
      ]);
      expect(
        extraction.phoneNumbers.map((p) => p.digits),
        containsAll(['+22670214365', '76214365']),
      );
    });

    test('lien www coupé, retours Windows, texte vide', () {
      expect(
        tidyRecognizedText('Voir www.exemple-\r\nfaux.bf/promo maintenant'),
        'Voir www.exemple-faux.bf/promo maintenant',
      );
      // Un mot coupé hors d'un lien garde son espace.
      expect(tidyRecognizedText('rendez-\nvous'), 'rendez- vous');
      expect(tidyRecognizedText('Fin !\nSuite'), 'Fin !\nSuite');
      expect(tidyRecognizedText('  \n\n '), '');
    });
  });

  group('lecture de la réponse d’Android', () {
    test('image lue', () {
      final reading = CaptureReading.fromPlatform({
        'status': 'ok',
        'text': 'Bonjour',
        'confidence': 140,
        'path': '/cache/capture/a.img',
        'width': 1080,
        'height': 2400,
      });
      expect(reading, isA<CaptureRead>());
      final CaptureRead(:text, :confidence, :path) = reading as CaptureRead;
      expect(text, 'Bonjour');
      expect(confidence, 100);
      expect(path, '/cache/capture/a.img');
    });

    test('champs manquants, trop lourde, illisible', () {
      final empty = CaptureReading.fromPlatform({'status': 'ok', 'path': '/x'});
      expect((empty as CaptureRead).text, '');
      expect(empty.confidence, 0);
      for (final raw in [
        {'status': 'ok'},
        {'status': 'ok', 'path': ''},
        {'status': 'unreadable'},
        {'status': 'autre'},
        null,
        'ok',
      ]) {
        expect(
          CaptureReading.fromPlatform(raw),
          isA<CaptureUnreadable>(),
          reason: '$raw',
        );
      }
      expect(
        CaptureReading.fromPlatform({'status': 'tooLarge'}),
        isA<CaptureTooLarge>(),
      );
    });
  });

  group('canal Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(PlatformCapture.name);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('sélecteur, lecture, effacement', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'pick' => 'content://media/picker/1',
          'read' => {'status': 'ok', 'text': 'Salut', 'path': '/c/a.img'},
          _ => null,
        };
      });
      final platform = PlatformCapture();
      expect(await platform.pick(), 'content://media/picker/1');
      expect(
        await platform.read('content://media/picker/1'),
        isA<CaptureRead>(),
      );
      await platform.discard('/c/a.img');
      expect(calls.map((c) => c.method), ['pick', 'read', 'discard']);
      expect(calls[1].arguments, {'uri': 'content://media/picker/1'});
      expect(calls[2].arguments, {'path': '/c/a.img'});
    });

    test('erreur ou absence d’Android : rien, sans planter', () async {
      final platform = PlatformCapture();
      expect(await platform.pick(), isNull);
      expect(await platform.read('content://x'), isA<CaptureUnreadable>());
      await platform.discard('/c/a.img');
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'boom'),
      );
      expect(await platform.pick(), isNull);
      expect(await platform.read('content://x'), isA<CaptureUnreadable>());
      await platform.discard('/c/a.img');
    });
  });

  group('lecture d’une capture', () {
    const image = 'test/fixtures/capture/sms.png';

    ProviderContainer containerWith(
      FakeCapturePlatform platform, {
      QrImageReader? qr,
    }) {
      final container = ProviderContainer(
        overrides: [
          capturePlatformProvider.overrideWithValue(platform),
          captureQrReaderProvider.overrideWithValue(qr ?? fakeQrReader()),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test(
      'texte remis en forme, image gardée en mémoire, copie effacée',
      () async {
        final platform = FakeCapturePlatform(
          images: {
            'content://a': const CaptureRead(
              text: tesseractOutput,
              confidence: 91,
              path: image,
            ),
          },
        );
        final container = containerWith(
          platform,
          qr: fakeQrReader('https://wa.me/22670123456'),
        );
        final outcome = await container.read(
          captureCheckProvider(const CaptureRequest('content://a')).future,
        );
        expect(outcome.text, tidyRecognizedText(tesseractOutput));
        expect(outcome.qr, 'https://wa.me/22670123456');
        expect(outcome.image, File(image).readAsBytesSync());
        expect(platform.discarded, [image]);
      },
    );

    test('QR code : vrai lecteur zxing-cpp, rien d’inventé', () async {
      final platform = FakeCapturePlatform(
        images: {
          'content://qr': const CaptureRead(
            text: '',
            confidence: 0,
            path: 'test/fixtures/qr/pale-moyen.jpg',
          ),
          'content://sans': const CaptureRead(
            text: 'Bonjour',
            confidence: 90,
            path: image,
          ),
        },
      );
      final container = containerWith(platform, qr: readQrInImage);
      final withQr = await container.read(
        captureCheckProvider(const CaptureRequest('content://qr')).future,
      );
      expect(withQr.qr, 'https://wa.me/22670123456?text=Bonjour');
      final without = await container.read(
        captureCheckProvider(const CaptureRequest('content://sans')).future,
      );
      expect(without.qr, isNull);
    });

    test('lecteur de QR en panne ou contenu vide : ignoré', () async {
      final platform = FakeCapturePlatform(
        images: {
          'content://a': const CaptureRead(
            text: 'Bonjour',
            confidence: 90,
            path: image,
          ),
        },
      );
      for (final qr in <QrImageReader>[
        (_) async => throw StateError('panne'),
        fakeQrReader('  '),
      ]) {
        final container = containerWith(platform, qr: qr);
        final outcome = await container.read(
          captureCheckProvider(const CaptureRequest('content://a')).future,
        );
        expect(outcome.qr, isNull);
        expect(outcome.text, 'Bonjour');
      }
    });

    test('illisible ou trop lourde : ni texte ni copie', () async {
      final platform = FakeCapturePlatform(
        images: {'content://lourde': const CaptureTooLarge()},
      );
      final container = containerWith(platform);
      final heavy = await container.read(
        captureCheckProvider(const CaptureRequest('content://lourde')).future,
      );
      expect(heavy.reading, isA<CaptureTooLarge>());
      expect(heavy.text, '');
      final unreadable = await container.read(
        captureCheckProvider(const CaptureRequest('content://x')).future,
      );
      expect(unreadable.reading, isA<CaptureUnreadable>());
      expect(platform.discarded, isEmpty);
    });

    test('l’adresse n’apparaît jamais dans les journaux', () {
      const request = CaptureRequest('content://media/secret.png');
      expect(request.toString(), isNot(contains('secret')));
      expect(request, const CaptureRequest('content://media/secret.png'));
      expect(request.hashCode, 'content://media/secret.png'.hashCode);
      expect(request, isNot(const CaptureRequest('content://autre')));
    });
  });
}
