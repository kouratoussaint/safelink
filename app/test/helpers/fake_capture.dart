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
}

/// Lecteur de QR code simulé : rend [content] pour toute image.
QrImageReader fakeQrReader([String? content]) =>
    (bytes) async => content;
