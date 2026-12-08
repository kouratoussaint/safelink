import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/account/avatar.dart';

void main() {
  testWidgets('photo de profil : centre carré, 512 pixels, PNG', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawRect(
          const Rect.fromLTWH(0, 0, 1200, 800),
          Paint()..color = const Color(0xFF1565C0),
        )
        // Bandes hors du carré central : coupées.
        ..drawRect(
          const Rect.fromLTWH(0, 0, 150, 800),
          Paint()..color = const Color(0xFFD32F2F),
        );
      final picture = recorder.endRecording();
      final image = await picture.toImage(1200, 800);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      final out = await squareAvatar(png);
      expect(out.sublist(0, 4), [0x89, 0x50, 0x4e, 0x47]);
      final codec = await ui.instantiateImageCodec(out);
      final square = (await codec.getNextFrame()).image;
      expect((square.width, square.height), (avatarSide, avatarSide));
      final pixels = (await square.toByteData())!;
      // Coin gauche : bleu (la bande rouge est hors du carré).
      expect(pixels.getUint8(0), lessThan(60));
      expect(pixels.getUint8(2), greaterThan(150));
    });
  });
}
