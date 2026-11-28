import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_zxing/flutter_zxing.dart' as fz;
import 'package:zxing2/qrcode.dart' as z2;

// Essai comparatif des lecteurs de QR code (issue #27, ADR 0003). Code de
// la branche d'essai : il ne sera pas fusionné tel quel.

/// Image en niveaux de gris, un octet par pixel : ce que la caméra fournit
/// (plan Y) ou une photo convertie.
@immutable
final class Luminance {
  /// Crée une image. [rowStride] : octets par ligne, si les lignes sont
  /// complétées (fréquent avec la caméra).
  const new(this.bytes, this.width, this.height, {int? rowStride})
    : rowStride = rowStride ?? width;

  /// Pixels.
  final Uint8List bytes;

  /// Largeur en pixels.
  final int width;

  /// Hauteur en pixels.
  final int height;

  /// Octets par ligne.
  final int rowStride;
}

/// Lecteur de QR code comparé pendant l'essai.
abstract interface class QrEngine {
  /// Nom affiché.
  String get name;

  /// Texte du premier QR code trouvé dans [image], ou `null`.
  Future<String?> read(Luminance image);

  /// Libère le lecteur.
  Future<void> close();
}

/// zxing-cpp (C++, Apache-2.0) par `flutter_zxing` (MIT) : bibliothèque
/// native compilée depuis les sources, lecture dans un fil de fond.
final class ZxingCppEngine implements QrEngine {
  /// Crée le lecteur ; [camera] : réglages pour les images de la caméra
  /// (sans recherche des codes inversés, comme le conseille la
  /// bibliothèque).
  new({bool camera = false})
    : _reader = fz.BarcodeReader(
        formats: const {fz.BarcodeFormat.qrCode},
        options: camera
            ? const fz.ReaderOptions.camera()
            : const fz.ReaderOptions(),
      );

  final fz.BarcodeReader _reader;

  @override
  String get name => 'zxing-cpp';

  @override
  Future<String?> read(Luminance image) async {
    final barcode = await _reader.readPixels(
      fz.PixelBuffer(
        image.bytes,
        width: image.width,
        height: image.height,
        rowStride: image.rowStride,
      ),
    );
    return barcode?.text;
  }

  @override
  Future<void> close() async {}
}

/// zxing2 (Dart pur, port de ZXing Java) dans un isolat permanent, pour
/// ne jamais bloquer l'affichage.
final class Zxing2Engine implements QrEngine {
  new _(this._isolate, this._requests, this._replies, this.invert);

  /// Démarre le lecteur ; [invert] : chercher aussi les codes clairs sur
  /// fond foncé si rien n'est trouvé (deuxième passage).
  static Future<Zxing2Engine> start({bool invert = true}) async {
    final replies = ReceivePort();
    final isolate = await Isolate.spawn(_worker, replies.sendPort);
    final events = StreamIterator(replies);
    await events.moveNext();
    final requests = events.current as SendPort;
    return Zxing2Engine._(isolate, requests, events, invert);
  }

  final Isolate _isolate;
  final SendPort _requests;
  final StreamIterator<Object?> _replies;

  /// Deuxième passage sur l'image inversée.
  final bool invert;

  Future<void> _queue = Future.value();

  @override
  String get name => 'zxing2';

  @override
  Future<String?> read(Luminance image) {
    // Une lecture à la fois : les réponses arrivent dans l'ordre.
    final done = Completer<String?>();
    _queue = _queue.then((_) async {
      _requests.send((
        TransferableTypedData.fromList([image.bytes]),
        image.width,
        image.height,
        image.rowStride,
        invert,
      ));
      await _replies.moveNext();
      done.complete(_replies.current as String?);
    });
    return done.future;
  }

  @override
  Future<void> close() async {
    _isolate.kill(priority: Isolate.immediate);
    await _replies.cancel();
  }

  static void _worker(SendPort replies) {
    final requests = ReceivePort();
    replies.send(requests.sendPort);
    requests.listen((message) {
      final (data, width, height, stride, invert) =
          message! as (TransferableTypedData, int, int, int, bool);
      replies.send(
        decode(data.materialize().asInt8List(), width, height, stride, invert),
      );
    });
  }

  /// Lecture dans le fil courant.
  static String? decode(
    Int8List pixels,
    int width,
    int height,
    int stride,
    bool invert,
  ) {
    final hints = z2.DecodeHints()..put(z2.DecodeHintType.tryHarder);
    final source = z2.RGBLuminanceSource.crop(
      pixels,
      stride,
      height,
      0,
      0,
      width,
      height,
    );
    for (final candidate in [
      source,
      if (invert) z2.InvertedLuminanceSource(source),
    ]) {
      try {
        return z2.QRCodeReader()
            .decode(
              z2.BinaryBitmap(z2.HybridBinarizer(candidate)),
              hints: hints,
            )
            .text;
      } on z2.ReaderException {
        continue;
        // Toute autre erreur est comptée : elle dit la maturité du code.
        // ignore: avoid_catches_without_on_clauses
      } catch (error) {
        return '$errorPrefix${error.runtimeType}';
      }
    }
    return null;
  }

  /// Début d'une réponse qui signale une erreur du lecteur (jamais le
  /// début d'un vrai texte).
  static const errorPrefix = '\u0000erreur:';
}
