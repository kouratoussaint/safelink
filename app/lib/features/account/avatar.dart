import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';

/// Côté d'une photo de profil envoyée, en pixels.
const avatarSide = 512;

/// Photo de profil : le centre de l'image, carré, réduit à [side] pixels,
/// en PNG (petite, et sans les données EXIF de l'appareil photo : ni lieu
/// ni date de prise de vue).
Future<Uint8List> squareAvatar(Uint8List image, {int side = avatarSide}) async {
  final codec = await ui.instantiateImageCodec(image);
  final source = (await codec.getNextFrame()).image;
  codec.dispose();
  final crop = math.min(source.width, source.height).toDouble();
  final from = Rect.fromLTWH(
    (source.width - crop) / 2,
    (source.height - crop) / 2,
    crop,
    crop,
  );
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    source,
    from,
    Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
    Paint()..filterQuality = FilterQuality.high,
  );
  final picture = recorder.endRecording();
  final out = await picture.toImage(side, side);
  picture.dispose();
  source.dispose();
  final data = await out.toByteData(format: ui.ImageByteFormat.png);
  out.dispose();
  return data!.buffer.asUint8List();
}

/// Préparation des photos de profil ; remplacée dans les tests (le
/// décodage d'image n'y tourne pas sans horloge réelle).
final Provider<Future<Uint8List> Function(Uint8List)> avatarProcessorProvider =
    Provider((ref) => squareAvatar);

/// Photo de profil du compte connecté, par chemin et date (la date change
/// quand la photo change).
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final avatarImageProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>((ref, key) async {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) return null;
      final path = key.split('?').first;
      return await ref.watch(communityApiProvider).avatarImage(session, path);
    }, retry: (_, _) => null);
