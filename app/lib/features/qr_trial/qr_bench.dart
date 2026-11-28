import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;
import 'package:safelink/features/qr_trial/qr_engines.dart';

// Banc d'essai des lecteurs de QR code (issue #27). Le même code tourne sur
// le téléphone (écran d'essai) et sur l'ordinateur de développement (test).

/// Image du corpus d'essai (`tools/qr_trial/make_corpus.py`).
@immutable
final class QrSample {
  /// Crée une image.
  const new(this.file, this.category, this.expected, this.image);

  /// Nom du fichier.
  final String file;

  /// Difficulté : net, loin, biais, flou, galerie, vide…
  final String category;

  /// Texte attendu ; `null` : aucun code dans l'image.
  final String? expected;

  /// Pixels.
  final Luminance image;
}

/// Lit le fichier `manifest.tsv` du corpus : (fichier, catégorie, texte).
List<(String, String, String?)> parseManifest(String tsv) => [
  for (final line in tsv.split('\n').skip(1))
    if (line.trim().isNotEmpty)
      switch (line.split('\t')) {
        [final file, final category, final text] => (
          file,
          category,
          text.isEmpty ? null : text,
        ),
        _ => throw FormatException('Ligne illisible : $line'),
      },
];

/// Niveaux de gris d'une image RGBA (pondération ITU-R BT.601).
Luminance luminanceOfRgba(Uint8List rgba, int width, int height) {
  final out = Uint8List(width * height);
  for (var i = 0, j = 0; i < out.length; i++, j += 4) {
    out[i] = (rgba[j] * 299 + rgba[j + 1] * 587 + rgba[j + 2] * 114) ~/ 1000;
  }
  return Luminance(out, width, height);
}

/// Issue d'une lecture.
enum ReadOutcome {
  /// Bon texte lu.
  correct,

  /// Rien trouvé alors qu'il y avait un code.
  missed,

  /// Texte différent de celui attendu, ou code « trouvé » dans une image
  /// sans code : le pire cas.
  wrong,

  /// Rien trouvé dans une image sans code : attendu.
  emptyOk,

  /// Erreur du lecteur.
  error,
}

/// Mesures d'un lecteur sur une image.
@immutable
final class SampleResult {
  /// Crée une mesure.
  const new(this.sample, this.outcome, this.timesMs);

  /// Image.
  final QrSample sample;

  /// Issue (la même à chaque répétition : les lecteurs sont déterministes).
  final ReadOutcome outcome;

  /// Durée de chaque lecture, en millisecondes.
  final List<double> timesMs;

  /// Durée médiane.
  double get medianMs => median(timesMs);
}

/// Médiane de [values].
double median(List<double> values) {
  final sorted = [...values]..sort();
  final n = sorted.length;
  if (n == 0) return double.nan;
  return n.isOdd ? sorted[n ~/ 2] : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
}

/// Lit chaque image [repeats] fois avec [engine], après une lecture
/// d'échauffement non comptée.
Future<List<SampleResult>> runBench(
  QrEngine engine,
  List<QrSample> samples, {
  int repeats = 3,
  void Function(int done, int total)? onProgress,
}) async {
  final results = <SampleResult>[];
  await _read(engine, samples.first.image);
  for (final (index, sample) in samples.indexed) {
    final times = <double>[];
    late ReadOutcome outcome;
    for (var i = 0; i < repeats; i++) {
      final watch = Stopwatch()..start();
      final text = await _read(engine, sample.image);
      watch.stop();
      times.add(watch.elapsedMicroseconds / 1000);
      outcome = _judge(sample.expected, text);
    }
    results.add(SampleResult(sample, outcome, times));
    onProgress?.call(index + 1, samples.length);
  }
  return results;
}

Future<String?> _read(QrEngine engine, Luminance image) async {
  try {
    return await engine.read(image);
    // Toute erreur est comptée comme telle dans les résultats.
    // ignore: avoid_catches_without_on_clauses
  } catch (error) {
    return '${Zxing2Engine.errorPrefix}${error.runtimeType}';
  }
}

ReadOutcome _judge(String? expected, String? text) {
  if (text != null && text.startsWith(Zxing2Engine.errorPrefix)) {
    return ReadOutcome.error;
  }
  if (expected == null) {
    return text == null ? ReadOutcome.emptyOk : ReadOutcome.wrong;
  }
  if (text == null) return ReadOutcome.missed;
  return text == expected ? ReadOutcome.correct : ReadOutcome.wrong;
}

/// Résumé lisible de plusieurs lecteurs sur le même corpus.
String benchReport(Map<String, List<SampleResult>> byEngine) {
  final out = StringBuffer();
  String ms(double v) => v.isNaN ? '–' : v.toStringAsFixed(v < 10 ? 1 : 0);
  for (final MapEntry(key: name, value: results) in byEngine.entries) {
    final frames = results
        .where((r) => r.sample.category != 'galerie')
        .toList();
    final photos = results
        .where((r) => r.sample.category == 'galerie')
        .toList();
    final withCode = results.where((r) => r.sample.expected != null);
    int count(ReadOutcome o) => results.where((r) => r.outcome == o).length;
    final frameTimes = [for (final r in frames) r.medianMs];
    final readTimes = [
      for (final r in frames)
        if (r.outcome == ReadOutcome.correct) r.medianMs,
    ];
    final emptyTimes = [
      for (final r in frames)
        if (r.sample.expected == null) r.medianMs,
    ];
    out
      ..writeln('== $name')
      ..writeln(
        'Lus : ${count(ReadOutcome.correct)}/${withCode.length} ; '
        'manqués : ${count(ReadOutcome.missed)} ; '
        'faux : ${count(ReadOutcome.wrong)} ; '
        'erreurs : ${count(ReadOutcome.error)}',
      )
      ..writeln(
        'Trame 1280×720 : médiane ${ms(median(frameTimes))} ms, '
        'code lu ${ms(median(readTimes))} ms, '
        'sans code ${ms(median(emptyTimes))} ms, '
        'max ${ms(frameTimes.fold(0, (a, b) => a > b ? a : b))} ms',
      );
    for (final r in photos) {
      out.writeln(
        'Photo ${r.sample.image.width}×${r.sample.image.height} '
        '(${r.sample.file}) : ${r.outcome.name}, ${ms(r.medianMs)} ms',
      );
    }
    final missed = [
      for (final r in results)
        if (r.outcome != ReadOutcome.correct &&
            r.outcome != ReadOutcome.emptyOk)
          '${r.sample.file} (${r.outcome.name})',
    ];
    if (missed.isNotEmpty) out.writeln('Échecs : ${missed.join(', ')}');
  }
  return out.toString();
}
