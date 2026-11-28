@Tags(['essai-qr'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:safelink/features/qr_trial/qr_bench.dart';
import 'package:safelink/features/qr_trial/qr_engines.dart';

/// Banc d'essai sur l'ordinateur de développement : mêmes images et même
/// code que l'écran d'essai du téléphone. Les durées n'ont de sens qu'entre
/// elles (ordinateur, mode JIT) ; les lectures réussies, elles, sont les
/// mêmes que sur le téléphone.
void main() {
  test('les deux lecteurs sur le corpus d’essai', () async {
    final dir = Directory('assets/qr_trial');
    final manifest = parseManifest(
      File('${dir.path}/manifest.tsv').readAsStringSync(),
    );
    final samples = [
      for (final (file, category, expected) in manifest)
        QrSample(file, category, expected, _load('${dir.path}/$file')),
    ];
    final zxing2 = await Zxing2Engine.start();
    addTearDown(zxing2.close);
    final results = {
      'zxing-cpp (flutter_zxing 4.0.0)': await runBench(
        ZxingCppEngine(),
        samples,
      ),
      'zxing2 0.2.4 (Dart)': await runBench(zxing2, samples),
    };
    // Le résumé des mesures est le résultat attendu de ce test.
    // ignore: avoid_print
    print(benchReport(results));
    for (final list in results.values) {
      expect(list.where((r) => r.outcome == ReadOutcome.wrong), isEmpty);
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}

Luminance _load(String path) {
  final image = img.decodeJpg(File(path).readAsBytesSync())!;
  final rgba = image
      .convert(numChannels: 4)
      .getBytes(order: img.ChannelOrder.rgba);
  return luminanceOfRgba(rgba, image.width, image.height);
}
