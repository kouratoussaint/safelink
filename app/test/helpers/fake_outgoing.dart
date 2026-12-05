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

  /// Numéros composés.
  final dialed = <String>[];

  /// Textes partagés et titre du menu.
  final texts = <(String, String)>[];

  /// Pages officielles ouvertes.
  final opened = <Uri>[];

  /// E-mails préparés.
  final mails = <Uri>[];

  @override
  Future<bool> shareImage(Uint8List png, String title) async {
    shared.add((png, title));
    return opens;
  }

  @override
  Future<bool> dial(String number) async {
    if (!OfficialNumbers.allows(number)) return false;
    dialed.add(number);
    return opens;
  }

  @override
  Future<bool> shareText(String text, String title) async {
    texts.add((text, title));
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
  Future<bool> openMail(Uri mail) async {
    if (mail.scheme != 'mailto') return false;
    mails.add(mail);
    return opens;
  }
}
