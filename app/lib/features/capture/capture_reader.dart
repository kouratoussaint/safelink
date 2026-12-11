import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:safelink/core/web/browser.dart';
import 'package:safelink/features/capture/capture_layout.dart';
import 'package:safelink/features/capture/web_files.dart';

export 'package:safelink/features/capture/capture_layout.dart';

// Vérification d'une capture d'écran (issue #74) : Android lit le texte de
// l'image sur le téléphone (CaptureReader.kt, Tesseract), zxing-cpp y
// cherche un QR code, puis le texte est vérifié comme un message ; le
// résultat montre la capture avec les passages suspects marqués
// (capture_layout.dart). Rien n'est envoyé.

/// Ce que le téléphone a lu d'une image.
@immutable
sealed class CaptureReading {
  const new();

  /// Lit la réponse du canal Android.
  static CaptureReading fromPlatform(Object? raw) {
    if (raw is! Map) return const CaptureUnreadable();
    switch (raw['status']) {
      case 'tooLarge':
        return const CaptureTooLarge();
      case 'ok':
        final path = raw['path'];
        if (path is! String || path.isEmpty) return const CaptureUnreadable();
        final text = raw['text'];
        final confidence = raw['confidence'];
        final bytes = raw['bytes'];
        return CaptureRead(
          text: text is String ? text : '',
          confidence: confidence is int ? confidence.clamp(0, 100) : 0,
          path: path,
          bytes: bytes is Uint8List ? bytes : null,
          layout: CaptureLayout.fromPlatform(
            raw['words'],
            width: raw['width'],
            height: raw['height'],
          ),
        );
      default:
        return const CaptureUnreadable();
    }
  }
}

/// Image lue.
final class CaptureRead extends CaptureReading {
  /// Crée la lecture.
  const new({
    required this.text,
    required this.confidence,
    required this.path,
    this.layout,
    this.bytes,
  });

  /// Texte brut reconnu, peut-être vide.
  final String text;

  /// Confiance moyenne de la reconnaissance, de 0 à 100.
  final int confidence;

  /// Copie privée de l'image, effacée à la fermeture de l'écran.
  final String path;

  /// Mots lus et leur place dans l'image ; `null` si Android ne les a pas
  /// donnés.
  final CaptureLayout? layout;

  /// Octets de l'image quand ils sont déjà en mémoire (SafeLink Web : pas
  /// de copie privée sur le disque).
  final Uint8List? bytes;
}

/// Pas une image lisible.
final class CaptureUnreadable extends CaptureReading {
  /// Crée l'état.
  const new();
}

/// Image trop lourde pour être lue.
final class CaptureTooLarge extends CaptureReading {
  /// Crée l'état.
  const new();
}

/// Accès à Android pour les captures ; remplacé dans les tests.
abstract interface class CapturePlatform {
  /// Sélecteur de photos du système : adresse choisie, ou `null`.
  Future<String?> pick();

  /// Lit le texte de l'image désignée par [uri], sur le téléphone.
  Future<CaptureReading> read(String uri);

  /// Efface la copie privée [path].
  Future<void> discard(String path);

  /// Octets de l'image désignée par [uri] (photo de profil) ; `null` si
  /// elle ne se lit pas.
  Future<Uint8List?> bytes(String uri);
}

/// Accès par le canal `com.fasosoft.safelink/capture` de `MainActivity`.
final class PlatformCapture implements CapturePlatform {
  /// Crée l'accès.
  new({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(name);

  /// Nom du canal.
  static const name = 'com.fasosoft.safelink/capture';

  final MethodChannel _channel;

  @override
  Future<String?> pick() async {
    try {
      return await _channel.invokeMethod<String>('pick');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<CaptureReading> read(String uri) async {
    try {
      return CaptureReading.fromPlatform(
        await _channel.invokeMethod<Object?>('read', {'uri': uri}),
      );
    } on PlatformException {
      return const CaptureUnreadable();
    } on MissingPluginException {
      return const CaptureUnreadable();
    }
  }

  @override
  Future<Uint8List?> bytes(String uri) async {
    try {
      return await _channel.invokeMethod<Uint8List>('bytes', {'uri': uri});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> discard(String path) async {
    try {
      await _channel.invokeMethod<void>('discard', {'path': path});
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }
}

/// Accès à Android pour les captures.
final capturePlatformProvider = Provider<CapturePlatform>(
  (ref) => kIsWeb ? WebCapture() : PlatformCapture(),
);

/// Lecteur de QR code dans une image ; remplacé dans les tests.
typedef QrImageReader = Future<String?> Function(Uint8List bytes);

/// zxing-cpp, comme le scanner (ADR 0003).
Future<String?> readQrInImage(Uint8List bytes) async =>
    (await const BarcodeReader(formats: {BarcodeFormat.qrCode}).read(bytes))
        ?.text;

/// Lecteur de QR code des captures.
final captureQrReaderProvider = Provider<QrImageReader>(
  (ref) => kIsWeb ? browserReadQr : readQrInImage,
);

/// Image à lire.
@immutable
final class CaptureRequest {
  /// Crée la demande.
  const new(this.uri);

  /// Adresse `content://` de l'image.
  final String uri;

  @override
  bool operator ==(Object other) => other is CaptureRequest && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  // Jamais l'adresse dans les journaux.
  @override
  String toString() => 'CaptureRequest';
}

/// Issue de la lecture d'une image.
@immutable
final class CaptureOutcome {
  /// Crée l'issue.
  const new({
    required this.reading,
    this.text = '',
    this.qr,
    this.image,
    this.layout,
  });

  /// Ce que le téléphone a lu.
  final CaptureReading reading;

  /// Texte reconnu, remis en forme ([tidyRecognizedText]).
  final String text;

  /// Contenu du QR code trouvé dans l'image, s'il y en a un.
  final String? qr;

  /// Octets de l'image, pour la montrer.
  final Uint8List? image;

  /// Mots lus et leur place dans l'image, pour marquer la capture.
  final CaptureLayout? layout;

  /// Confiance de la lecture, de 0 à 100 (0 si l'image n'a pas été lue).
  int get confidence => switch (reading) {
    CaptureRead(:final confidence) => confidence,
    _ => 0,
  };
}

/// Lit le texte et le QR code de l'image demandée. La copie privée est
/// effacée dès que l'écran n'en a plus besoin.
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final captureCheckProvider = FutureProvider.autoDispose
    .family<CaptureOutcome, CaptureRequest>((ref, request) async {
      final platform = ref.watch(capturePlatformProvider);
      final reading = await platform.read(request.uri);
      if (reading is! CaptureRead) return CaptureOutcome(reading: reading);
      try {
        // Une capture pèse quelques centaines de Ko : lecture directe.
        final bytes = reading.bytes ?? File(reading.path).readAsBytesSync();
        String? qr;
        try {
          qr = await ref.read(captureQrReaderProvider)(bytes);
        } on Object {
          qr = null;
        }
        final layout = reading.layout;
        return CaptureOutcome(
          reading: reading,
          // Le texte rebâti à partir des mots permet de retrouver chaque
          // passage sur l'image.
          text: layout != null && layout.text.trim().isNotEmpty
              ? layout.text
              : tidyRecognizedText(reading.text),
          layout: layout,
          qr: qr == null || qr.trim().isEmpty ? null : qr,
          image: bytes,
        );
      } finally {
        unawaited(platform.discard(reading.path));
      }
    }, retry: (_, _) => null);

/// Remet en forme le texte reconnu. La reconnaissance coupe le texte en
/// lignes, et parfois en paragraphes au milieu d'une phrase ou d'un numéro
/// (« 76 21 43 » puis « 65 ») : les lignes sont rejointes par une espace,
/// et un lien coupé en fin de ligne est recollé sans espace
/// (`https://orange-money-` + `bonus.xyz/retrait`). Une ligne qui finit une
/// phrase (point, point d'exclamation ou d'interrogation, suivis ou non de
/// l'heure d'un message) garde son retour à la ligne.
String tidyRecognizedText(String raw) {
  final buffer = StringBuffer();
  for (final line in raw.replaceAll('\r\n', '\n').split('\n')) {
    final text = line.trim();
    if (text.isEmpty) continue;
    if (buffer.isNotEmpty) buffer.write(lineSeparator(buffer.toString()));
    buffer.write(text);
  }
  return buffer.toString();
}

/// Séparateur entre le texte déjà lu [previous] et la ligne suivante :
/// rien après un lien coupé, un retour à la ligne après une fin de phrase,
/// une espace sinon.
String lineSeparator(String previous) => _continuesLink(previous)
    ? ''
    : _sentenceEnd.hasMatch(previous)
    ? '\n'
    : ' ';

/// Fin de phrase, éventuellement suivie de l'heure d'une bulle de
/// discussion (`10:20`, `10 h 20`).
final _sentenceEnd = RegExp(r'[.!?…»"]\s*(?:\d{1,2} ?[:h] ?\d{2})?$');

/// Vrai si [text] se termine par un lien coupé en fin de ligne.
bool _continuesLink(String text) {
  final last = text.split(RegExp(r'\s')).last;
  final link = last.contains('://') || last.toLowerCase().startsWith('www.');
  return link && RegExp(r'[-/._=?&#]$').hasMatch(last);
}
