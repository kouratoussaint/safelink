import 'dart:typed_data';

import 'package:safelink/core/speech/verdict_sound.dart';
import 'package:safelink/core/speech/voice.dart';
import 'package:safelink/core/web/browser.dart';
import 'package:safelink/features/results/report.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/tips/official_numbers.dart';

/// Adresse, dans le site, de la copie `.m4a` d'un enregistrement ou d'un
/// son de l'appli : `assets/voix/fr/x.webm` → `voix/fr/x.m4a`. Safari ne lit
/// ni le WebM ni l'Ogg ; les copies sont faites par `tools/web/sons_web.py`
/// et servies avec le site (`app/web/`), sans alourdir l'APK.
String webAudioUrl(String asset) {
  final path = asset.startsWith('assets/') ? asset.substring(7) : asset;
  final dot = path.lastIndexOf('.');
  return '${dot < 0 ? path : path.substring(0, dot)}.m4a';
}

/// Voix enregistrées dans un navigateur (SafeLink Web).
final class WebVoicePlayer implements VoicePlayer {
  /// Crée le lecteur.
  const new();

  @override
  Future<bool> play(List<String> assets) =>
      browserPlay([for (final asset in assets) webAudioUrl(asset)]);

  @override
  Future<void> stop() async => browserStopAudio();
}

/// Sons des résultats dans un navigateur.
final class WebEarconPlayer implements EarconPlayer {
  /// Crée le lecteur.
  const new();

  @override
  Future<bool> play(String asset) => browserPlay([webAudioUrl(asset)]);
}

/// Partage, pages officielles et e-mail dans un navigateur : menu de
/// partage du système (Web Share) si le navigateur l'a, téléchargement
/// sinon.
final class WebOutgoingShare implements OutgoingSharePlatform {
  /// Crée l'accès.
  const new();

  @override
  Future<bool> shareImage(Uint8List png, String title, {String? text}) async {
    final shared = await browserShare(
      text: text,
      fileBytes: png,
      fileName: 'safelink.png',
      fileType: 'image/png',
    );
    return shared || browserDownload(png, 'safelink.png', 'image/png');
  }

  @override
  Future<bool> dial(String number) async {
    if (!OfficialNumber.validDial(number)) return false;
    return browserNavigate('tel:${number.replaceAll(' ', '')}');
  }

  @override
  Future<bool> shareText(String text, String title) =>
      browserShare(text: text, title: title);

  @override
  Future<bool> shareFile(
    Uint8List bytes,
    String name,
    String title, {
    String mime = 'text/csv',
  }) async {
    final shared = await browserShare(
      fileBytes: bytes,
      fileName: name,
      fileType: mime,
    );
    return shared || browserDownload(bytes, name, mime);
  }

  @override
  Future<bool> openOfficial(Uri page) async =>
      OfficialPages.allows(page) && browserOpen(page.toString());

  @override
  Future<bool> openMail(Uri mail) async =>
      mail.scheme == 'mailto' && browserNavigate(mail.toString());

  @override
  Future<String?> systemVersion() async => null;

  @override
  Future<String?> deviceModel() async => null;
}
