import 'dart:typed_data';

import 'package:safelink/features/results/report.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/tips/official_numbers.dart';

/// Partage vers une autre appli simulé : garde les images partagées.
class FakeOutgoingShare implements OutgoingSharePlatform {
  new({this.opens = true});

  /// Le menu de partage s'ouvre.
  bool opens;

  /// Images partagées et titre du menu.
  final shared = <(Uint8List, String)>[];

  /// Message joint à chaque image partagée (`null` : aucun).
  final captions = <String?>[];

  /// Numéros composés.
  final dialed = <String>[];

  /// Textes partagés et titre du menu.
  final texts = <(String, String)>[];

  /// Pages officielles ouvertes.
  final opened = <Uri>[];

  /// E-mails préparés.
  final mails = <Uri>[];

  @override
  Future<bool> shareImage(Uint8List png, String title, {String? text}) async {
    shared.add((png, title));
    captions.add(text);
    return opens;
  }

  @override
  Future<bool> dial(String number) async {
    if (!OfficialNumber.validDial(number)) return false;
    dialed.add(number);
    return opens;
  }

  @override
  Future<bool> shareText(String text, String title) async {
    texts.add((text, title));
    return opens;
  }

  /// Fichiers partagés : octets, nom, type.
  final files = <(Uint8List, String, String)>[];

  @override
  Future<bool> shareFile(
    Uint8List bytes,
    String name,
    String title, {
    String mime = 'text/csv',
  }) async {
    files.add((bytes, name, mime));
    return opens;
  }

  @override
  Future<bool> openOfficial(Uri page) async {
    if (!OfficialPages.allows(page)) return false;
    opened.add(page);
    return opens;
  }

  @override
  Future<String?> systemVersion() async => '16 (API 36)';

  @override
  Future<String?> deviceModel() async => 'TECNO KI5';

  @override
  Future<bool> openMail(Uri mail) async {
    if (mail.scheme != 'mailto') return false;
    mails.add(mail);
    return opens;
  }
}
