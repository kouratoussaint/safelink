import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:safelink/features/qr_trial/qr_bench.dart';
import 'package:safelink/features/qr_trial/qr_engines.dart';

/// Image encodée (JPEG, PNG…) en niveaux de gris, réduite si besoin pour
/// que son plus grand côté ne dépasse pas [maxSide].
Future<Luminance> decodeLuminance(Uint8List encoded, {int? maxSide}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  int? width;
  int? height;
  if (maxSide != null) {
    final longest = descriptor.width > descriptor.height
        ? descriptor.width
        : descriptor.height;
    if (longest > maxSide) {
      width = (descriptor.width * maxSide / longest).round();
      height = (descriptor.height * maxSide / longest).round();
    }
  }
  final codec = await descriptor.instantiateCodec(
    targetWidth: width,
    targetHeight: height,
  );
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final data = await image.toByteData();
  final result = luminanceOfRgba(
    data!.buffer.asUint8List(),
    image.width,
    image.height,
  );
  image.dispose();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return result;
}

/// Luminosité moyenne et écart-type (contraste) de [image], sur un pixel
/// sur huit dans chaque sens.
(double, double) lumaStats(Luminance image) {
  var sum = 0.0;
  var squares = 0.0;
  var n = 0;
  for (var y = 0; y < image.height; y += 8) {
    for (var x = 0; x < image.width; x += 8) {
      final i = y * image.rowStride + x;
      if (i >= image.bytes.length) continue;
      final v = image.bytes[i];
      sum += v;
      squares += v * v;
      n++;
    }
  }
  if (n == 0) return (0, 0);
  final mean = sum / n;
  final variance = squares / n - mean * mean;
  return (mean, variance <= 0 ? 0 : math.sqrt(variance));
}

/// Vignette de [image] telle que le lecteur la reçoit, large de [width].
Future<ui.Image> thumbnailOf(Luminance image, {int width = 160}) {
  final height = (image.height * width / image.width).round();
  final rgba = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    final sy = y * image.height ~/ height;
    for (var x = 0; x < width; x++) {
      final i = sy * image.rowStride + x * image.width ~/ width;
      final v = i < image.bytes.length ? image.bytes[i] : 0;
      final o = (y * width + x) * 4;
      rgba
        ..[o] = v
        ..[o + 1] = v
        ..[o + 2] = v
        ..[o + 3] = 255;
    }
  }
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}
