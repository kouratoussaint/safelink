import 'dart:typed_data';

import 'package:safelink/features/capture/capture_reader.dart';

/// Android simulé pour les captures : jamais de vrai sélecteur ni de vraie
/// reconnaissance de texte dans les tests.
class FakeCapturePlatform implements CapturePlatform {
  new({this.picked, Map<String, CaptureReading>? images, this.failure})
    : images = images ?? {};

  /// Adresse que rend le sélecteur ; `null` : rien de choisi.
  String? picked;

  /// Lecture rendue pour chaque adresse ; illisible par défaut.
  final Map<String, CaptureReading> images;

  /// Erreur levée par la lecture, une seule fois.
  Exception? failure;

  /// Ouvertures du sélecteur.
  int picks = 0;

  /// Adresses lues, dans l'ordre.
  final reads = <String>[];

  /// Copies effacées.
  final discarded = <String>[];

  @override
  Future<String?> pick() async {
    picks++;
    return picked;
  }

  @override
  Future<CaptureReading> read(String uri) async {
    reads.add(uri);
    if (failure case final error?) {
      failure = null;
      throw error;
    }
    return images[uri] ?? const CaptureUnreadable();
  }

  @override
  Future<void> discard(String path) async => discarded.add(path);

  /// Octets rendus pour chaque adresse (photo de profil).
  final files = <String, Uint8List>{};

  @override
  Future<Uint8List?> bytes(String uri) async => files[uri];
}

/// Lecteur de QR code simulé : rend [content] pour toute image.
QrImageReader fakeQrReader([String? content]) =>
    (bytes) async => content;

/// Mots placés simulés pour le texte brut [raw] de Tesseract : une ligne
/// lue par ligne non vide, des mots côte à côte, sur une image de
/// [width] × [height] pixels. [confidence] est la confiance de chaque mot.
CaptureLayout fakeLayout(
  String raw, {
  int width = 270,
  int height = 600,
  int confidence = 90,
}) {
  final words = <Map<String, Object>>[];
  var line = 0;
  for (final text in raw.split('\n')) {
    if (text.trim().isEmpty) continue;
    var x = 8;
    for (final word in text.trim().split(RegExp(r'\s+'))) {
      final w = word.length * 6;
      words.add({
        'text': word,
        'line': line,
        'l': x,
        't': 20 + line * 26,
        'r': x + w,
        'b': 38 + line * 26,
        'c': confidence,
      });
      x += w + 5;
    }
    line++;
  }
  return CaptureLayout.fromPlatform(words, width: width, height: height)!;
}
