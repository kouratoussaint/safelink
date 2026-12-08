import 'dart:io';
import 'dart:typed_data';

import 'package:safelink/features/document/document_check.dart';

/// Documents simulés : le sélecteur rend [picked], la lecture rend le
/// fichier enregistré pour chaque adresse.
class FakeDocumentPlatform implements DocumentPlatform {
  new({this.picked, Map<String, DocumentFile>? files}) : files = files ?? {};

  /// Adresse que rend le sélecteur ; `null` : rien de choisi.
  String? picked;

  /// Fichier rendu pour chaque adresse ; illisible par défaut.
  final Map<String, DocumentFile> files;

  /// Ouvertures du sélecteur.
  int picks = 0;

  @override
  Future<String?> pick() async {
    picks++;
    return picked;
  }

  @override
  Future<DocumentFile> read(String uri) async =>
      files[uri] ?? const DocumentFile(status: DocumentFileStatus.unreadable);
}

/// Document d'essai du moteur (packages/safelink_engine/test/document).
DocumentFile fixtureDocument(String name, {String? as}) => DocumentFile(
  status: DocumentFileStatus.ok,
  name: as ?? name,
  bytes: Uint8List.fromList(
    File('../packages/safelink_engine/test/document/fixtures/$name')
        .readAsBytesSync(),
  ),
);
