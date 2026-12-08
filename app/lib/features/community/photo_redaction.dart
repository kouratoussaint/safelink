import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/capture/capture_layout.dart';

// Captures jointes aux signalements (étape 1b, choix A2 du porteur du
// 08/12/2026) : avant de quitter le téléphone, les numéros, codes et
// adresses e-mail lus sur l'image sont recouverts d'un voile flou et
// presque opaque. Les montants (« 5 000 F ») restent lisibles : ils disent
// l'arnaque sans dire qui l'a reçue. La personne voit l'image avant
// l'envoi, et l'administrateur la revoit avant de la publier.

final _numeric = RegExp(r'^[+(]?[\d().\-/:]*\d[\d().\-/:]*[,;.!?]?$');
final _currency = RegExp(
  r'^(f|fcfa|f\.?cfa|cfa|xof|francs?)[,;.!?:)]*$',
  caseSensitive: false,
);
final _amountWord = RegExp(
  r'^[\d.\s]+(f|fcfa|cfa|xof)[,;.!?:)]*$',
  caseSensitive: false,
);
final _digit = RegExp(r'\d');

int _digits(String text) => _digit.allMatches(text).length;

/// Chiffres à partir desquels une suite est masquée (numéro, code, PIN).
const minMaskedDigits = 4;

/// Cadres à flouter dans une capture : suites de chiffres (numéros,
/// codes, identifiants), mots qui contiennent des chiffres mêlés à des
/// lettres, adresses e-mail. En fractions de l'image, un peu agrandis.
List<Rect> sensitiveBoxes(CaptureLayout layout) {
  final boxes = <Rect>[];
  final words = layout.words;
  var i = 0;
  while (i < words.length) {
    final word = words[i];
    final text = word.text;
    if (text.contains('@')) {
      boxes.add(word.box);
      i++;
      continue;
    }
    if (_numeric.hasMatch(text)) {
      // Suite de mots faits de chiffres, sur la même ligne : « 70 12 34 56 ».
      var end = i;
      var count = _digits(text);
      while (end + 1 < words.length &&
          words[end + 1].line == word.line &&
          _numeric.hasMatch(words[end + 1].text)) {
        end++;
        count += _digits(words[end].text);
      }
      final next = end + 1 < words.length && words[end + 1].line == word.line
          ? words[end + 1].text
          : '';
      if (count >= minMaskedDigits && !_currency.hasMatch(next)) {
        var box = words[i].box;
        for (var k = i + 1; k <= end; k++) {
          box = box.expandToInclude(words[k].box);
        }
        boxes.add(box);
      }
      i = end + 1;
      continue;
    }
    // « N°70123456 », « code:4821 », mais pas « 5000F ».
    if (_digits(text) >= minMaskedDigits && !_amountWord.hasMatch(text)) {
      boxes.add(word.box);
    }
    i++;
  }
  return [for (final box in boxes) _pad(box, layout.aspectRatio)];
}

/// Agrandit [box] d'environ un quart de sa hauteur de chaque côté.
Rect _pad(Rect box, double aspectRatio) {
  final dy = box.height * 0.25;
  // Même marge en pixels sur les côtés (l'image n'est pas carrée).
  final dx = dy / aspectRatio;
  return Rect.fromLTRB(
    math.max(0, box.left - dx),
    math.max(0, box.top - dy),
    math.min(1, box.right + dx),
    math.min(1, box.bottom + dy),
  );
}

/// Côté le plus long d'une capture envoyée, en pixels.
const maxSentSide = 1400;

/// Copie PNG de [image], réduite à [maxSide] pixels au plus, avec un voile
/// flou et presque opaque sur chaque cadre de [boxes] (en fractions).
Future<Uint8List> redactCapture(
  Uint8List image,
  List<Rect> boxes, {
  int maxSide = maxSentSide,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(image);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  final scale = math.min(
    1,
    maxSide / math.max(descriptor.width, descriptor.height),
  );
  final width = math.max(1, (descriptor.width * scale).round());
  final height = math.max(1, (descriptor.height * scale).round());
  final codec = await descriptor.instantiateCodec(
    targetWidth: width,
    targetHeight: height,
  );
  final source = (await codec.getNextFrame()).image;
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawImage(source, Offset.zero, Paint());
  for (final box in boxes) {
    final rect = Rect.fromLTRB(
      box.left * width,
      box.top * height,
      box.right * width,
      box.bottom * height,
    );
    if (rect.isEmpty) continue;
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height * 0.3),
    );
    final sigma = math.max(6, rect.height * 1.5).toDouble();
    canvas
      ..save()
      ..clipRRect(shape)
      // Flou large : les chiffres se mêlent au fond…
      ..drawImage(
        source,
        Offset.zero,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.clamp,
          ),
      )
      // … puis un voile presque opaque efface ce qui en reste.
      ..drawRect(rect, Paint()..color = const Color(0xE0E4E6EB))
      ..restore();
  }
  final picture = recorder.endRecording();
  final redacted = await picture.toImage(width, height);
  picture.dispose();
  source.dispose();
  final data = await redacted.toByteData(format: ui.ImageByteFormat.png);
  redacted.dispose();
  return data!.buffer.asUint8List();
}

/// Prépare la capture d'un signalement : chiffres floutés, image réduite.
typedef PhotoRedactor = Future<Uint8List> Function(CaptureAttachment capture);

/// Préparation des captures ; remplacée dans les tests (le décodage
/// d'image n'y tourne pas sans horloge réelle).
final Provider<PhotoRedactor> photoRedactorProvider = Provider(
  (ref) =>
      (capture) => redactCapture(
        capture.image,
        sensitiveBoxes(capture.layout ?? CaptureLayout.fromWords(const [])),
      ),
);
