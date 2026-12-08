import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/community/photo_redaction.dart';

import '../capture/capture_reader_test.dart' show tesseractOutput;
import '../helpers/fake_capture.dart';

/// Texte des mots couverts par [boxes].
List<String> covered(String raw, List<Rect> boxes) {
  final layout = fakeLayout(raw);
  return [
    for (final word in layout.words)
      if (boxes.any((b) => b.contains(word.box.center))) word.text,
  ];
}

Future<Uint8List> solidPng(int width, int height, Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = color,
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<(ui.Image, ByteData)> decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  return (image, (await image.toByteData())!);
}

void main() {
  group('ce qui est flouté', () {
    test('numéros, codes USSD, heures ; pas les montants ni les mots', () {
      final words = covered(
        tesseractOutput,
        sensitiveBoxes(fakeLayout(tesseractOutput)),
      );
      expect(words, containsAll(['+226', '70', '21', '43', '65']));
      expect(words, contains('*144*2*1*70123456*5000#'));
      expect(words, containsAll(['12:41', '10:20', '10:27']));
      // « 500 000 FCFA » : le montant dit l'arnaque, il reste lisible.
      expect(words, isNot(contains('500')));
      expect(words, isNot(contains('000')));
      expect(words, isNot(contains('Orange')));
    });

    test('adresse e-mail, identifiant mêlé de lettres, pas « 5000F »', () {
      const raw =
          'Écrivez à agent.wave@gmail.com code:4821 frais 5000F\n'
          'Envoyez 5 000 F au 70 12 34 56 ou 25';
      final words = covered(raw, sensitiveBoxes(fakeLayout(raw)));
      expect(words, containsAll(['agent.wave@gmail.com', 'code:4821']));
      expect(words, containsAll(['70', '12', '34', '56']));
      expect(words, isNot(contains('5000F')));
      expect(words, isNot(contains('5')));
      // Moins de 4 chiffres : rien de privé.
      expect(words, isNot(contains('25')));
    });
  });

  testWidgets('image réduite, voile sur les cadres seulement', (tester) async {
    await tester.runAsync(() async {
      const red = Color(0xFFD32F2F);
      final png = await solidPng(800, 2000, red);
      final out = await redactCapture(png, const [
        Rect.fromLTRB(0.1, 0.1, 0.5, 0.15),
      ]);
      final (image, pixels) = await decode(out);
      // Côté le plus long réduit à 1400 pixels.
      expect(image.height, maxSentSide);
      expect(image.width, 560);
      Color at(int x, int y) {
        final i = (y * image.width + x) * 4;
        return Color.fromARGB(
          pixels.getUint8(i + 3),
          pixels.getUint8(i),
          pixels.getUint8(i + 1),
          pixels.getUint8(i + 2),
        );
      }

      // Hors du cadre : intact.
      expect(at(500, 1000), red);
      // Dans le cadre : voile clair, le rouge a presque disparu.
      final inside = at(168, 175);
      expect(inside.r * 255, greaterThan(200));
      expect(inside.g * 255, greaterThan(180));
      image.dispose();
    });
  });
}
