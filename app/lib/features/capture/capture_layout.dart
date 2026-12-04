import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show immutable;
import 'package:safelink/features/capture/capture_reader.dart'
    show lineSeparator;

// Place des mots lus dans une capture (04/12/2026, demande du porteur :
// vérifier la capture directement et la marquer). Tesseract donne chaque
// mot et son cadre ; le texte vérifié est rebâti à partir de ces mots, ce
// qui permet de retrouver sur l'image chaque passage relevé par le moteur.

/// Mot lu dans l'image.
@immutable
final class CaptureWord {
  /// Crée un mot ; [box] est en fractions de l'image (0 à 1).
  const new({
    required this.text,
    required this.box,
    required this.line,
    this.confidence = 100,
  });

  /// Texte du mot.
  final String text;

  /// Cadre du mot, en fractions de la largeur et de la hauteur de l'image.
  final Rect box;

  /// Numéro de la ligne lue.
  final int line;

  /// Confiance de la lecture du mot, de 0 à 100.
  final int confidence;

  // Jamais le texte dans les journaux.
  @override
  String toString() => 'CaptureWord(ligne $line)';
}

/// Mots d'une capture, le texte qu'ils forment et leurs positions dans ce
/// texte.
@immutable
final class CaptureLayout {
  /// Rassemble [words] (dans l'ordre de lecture) : les mots d'une ligne
  /// sont séparés par une espace, les lignes comme dans
  /// `tidyRecognizedText`. [aspectRatio] est la largeur de l'image divisée
  /// par sa hauteur.
  factory fromWords(List<CaptureWord> words, {double aspectRatio = 9 / 16}) {
    final buffer = StringBuffer();
    final starts = <int>[];
    int? line;
    for (final word in words) {
      if (buffer.isNotEmpty) {
        buffer.write(
          word.line == line ? ' ' : lineSeparator(buffer.toString()),
        );
      }
      line = word.line;
      starts.add(buffer.length);
      buffer.write(word.text);
    }
    return CaptureLayout._(
      List.unmodifiable(words),
      buffer.toString(),
      List.unmodifiable(starts),
      aspectRatio,
    );
  }

  const new _(this.words, this.text, this._starts, this.aspectRatio);

  /// Lit la réponse d'Android ; `null` si les mots manquent ou sont
  /// illisibles.
  static CaptureLayout? fromPlatform(
    Object? raw, {
    Object? width,
    Object? height,
  }) {
    if (raw is! List || width is! int || height is! int) return null;
    if (width <= 0 || height <= 0) return null;
    final words = <CaptureWord>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final text = item['text'];
      final line = item['line'];
      final l = item['l'];
      final t = item['t'];
      final r = item['r'];
      final b = item['b'];
      if (text is! String || text.trim().isEmpty || line is! int) continue;
      if (l is! int || t is! int || r is! int || b is! int) continue;
      if (r <= l || b <= t) continue;
      final c = item['c'];
      words.add(
        CaptureWord(
          text: text.trim(),
          line: line,
          confidence: c is int ? c.clamp(0, 100) : 100,
          box: Rect.fromLTRB(
            (l / width).clamp(0, 1),
            (t / height).clamp(0, 1),
            (r / width).clamp(0, 1),
            (b / height).clamp(0, 1),
          ),
        ),
      );
    }
    if (words.isEmpty) return null;
    return CaptureLayout.fromWords(words, aspectRatio: width / height);
  }

  /// Mots, dans l'ordre de lecture.
  final List<CaptureWord> words;

  /// Texte formé par les mots.
  final String text;

  /// Début de chaque mot dans [text].
  final List<int> _starts;

  /// Largeur de l'image divisée par sa hauteur.
  final double aspectRatio;

  /// Cadres, un par ligne, du passage [start]–[end] du texte vérifié
  /// [checked]. Si [checked] n'est plus le texte lu (corrigé à la main), le
  /// passage est cherché dans le texte lu, sans tenir compte des espaces ni
  /// des majuscules, au plus près de sa place d'origine. Vide s'il n'est
  /// pas retrouvé.
  List<Rect> boxesFor(String checked, int start, int end) {
    if (start < 0 || end > checked.length || end <= start) return const [];
    final range = checked == text
        ? (start, end)
        : _find(checked.substring(start, end), start / checked.length);
    if (range == null) return const [];
    final (from, to) = range;
    final lines = <int, Rect>{};
    for (var i = 0; i < words.length; i++) {
      final wordStart = _starts[i];
      final wordEnd = wordStart + words[i].text.length;
      if (wordEnd <= from || wordStart >= to) continue;
      final word = words[i];
      lines[word.line] =
          lines[word.line]?.expandToInclude(word.box) ?? word.box;
    }
    return lines.values.toList();
  }

  /// Vrai si l'un des mots du passage [start]–[end] de [checked] a été mal
  /// lu (confiance sous [threshold]).
  bool isDoubtful(String checked, int start, int end, {int threshold = 50}) {
    if (checked != text) return false;
    for (var i = 0; i < words.length; i++) {
      final wordStart = _starts[i];
      final wordEnd = wordStart + words[i].text.length;
      if (wordEnd <= start || wordStart >= end) continue;
      if (words[i].confidence < threshold) return true;
    }
    return false;
  }

  /// Place, dans [text], de [needle] comparé sans espaces ni majuscules ;
  /// l'occurrence la plus proche de la position relative [near] l'emporte.
  (int, int)? _find(String needle, double near) {
    final wanted = _squeeze(needle).$1;
    if (wanted.isEmpty) return null;
    final (haystack, positions) = _squeeze(text);
    (int, int)? best;
    var bestDistance = double.infinity;
    for (
      var at = haystack.indexOf(wanted);
      at >= 0;
      at = haystack.indexOf(wanted, at + 1)
    ) {
      final distance = (at / haystack.length - near).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        best = (positions[at], positions[at + wanted.length - 1] + 1);
      }
    }
    return best;
  }

  /// [source] sans espaces, en minuscules, avec la position d'origine de
  /// chaque caractère gardé.
  static (String, List<int>) _squeeze(String source) {
    final buffer = StringBuffer();
    final positions = <int>[];
    for (var i = 0; i < source.length; i++) {
      final c = source[i];
      if (c.trim().isEmpty) continue;
      buffer.write(c.toLowerCase());
      positions.add(i);
    }
    return (buffer.toString(), positions);
  }

  // Jamais le texte dans les journaux.
  @override
  String toString() => 'CaptureLayout(${words.length} mots)';
}

/// Capture jointe à une vérification : l'image (gardée en mémoire, jamais
/// enregistrée), ses mots placés et le QR code qu'elle contient.
@immutable
final class CaptureAttachment {
  /// Crée la pièce jointe.
  const new({required this.image, this.layout, this.qr, this.confidence = 100});

  /// Octets de l'image.
  final Uint8List image;

  /// Mots lus et leur place ; `null` si Android ne les a pas donnés.
  final CaptureLayout? layout;

  /// Contenu d'un QR code trouvé dans l'image.
  final String? qr;

  /// Confiance de la lecture, de 0 à 100.
  final int confidence;

  /// Vrai si la lecture est peu sûre : le texte est à relire.
  bool get isDoubtful => confidence < lowConfidence;

  /// Confiance de Tesseract en dessous de laquelle on invite à relire.
  static const lowConfidence = 60;

  // Ni image ni texte dans les journaux.
  @override
  String toString() => 'CaptureAttachment';
}
