import 'dart:typed_data';

import 'package:safelink/features/results/share_card.dart';

/// Partage vers une autre appli simulé : garde les images partagées.
class FakeOutgoingShare implements OutgoingSharePlatform {
  new({this.opens = true});

  /// Le menu de partage s'ouvre.
  bool opens;

  /// Images partagées et titre du menu.
  final shared = <(Uint8List, String)>[];

  @override
  Future<bool> shareImage(Uint8List png, String title) async {
    shared.add((png, title));
    return opens;
  }
}
