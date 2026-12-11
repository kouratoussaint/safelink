import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:safelink/core/web/browser.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/document/document_check.dart';

// SafeLink Web (ADR 0042, lot W3) : photos et documents choisis dans le
// navigateur. Les octets restent dans la mémoire de la page, désignés par
// une adresse `web:<n>` (jamais le nom du fichier), et sont oubliés dès que
// l'écran n'en a plus besoin. Le texte d'une photo est lu dans la page par
// tesseract.js, avec le même modèle français que l'appli Android
// (web/safelink_web.js). Rien n'est envoyé.

/// Même limite que l'appli Android (CaptureReader.kt, DocumentFiles.kt).
const int webMaxFileBytes = 30 * 1024 * 1024;

/// Choix d'un fichier dans le navigateur ; remplacé dans les tests.
typedef WebFilePicker = Future<PickedFile?> Function(String accept);

/// Lecture du texte d'une image ; remplacée dans les tests.
typedef WebImageReader = Future<Map<Object?, Object?>?> Function(Uint8List);

/// Fichiers choisis, gardés en mémoire jusqu'à leur lecture.
final class _Picked {
  final _files = <String, PickedFile>{};
  var _next = 0;

  String keep(PickedFile file) {
    final id = 'web:${_next++}';
    _files[id] = file;
    return id;
  }

  PickedFile? operator [](String id) => _files[id];

  void forget(String id) => _files.remove(id);
}

/// Photos du navigateur.
final class WebCapture implements CapturePlatform {
  /// Crée l'accès.
  new({WebFilePicker? picker, WebImageReader? reader})
    : _picker = picker ?? browserPickFile,
      _reader = reader ?? browserReadImage;

  final WebFilePicker _picker;
  final WebImageReader _reader;
  final _picked = _Picked();

  @override
  Future<String?> pick() async {
    final file = await _picker('image/*');
    return file == null ? null : _picked.keep(file);
  }

  @override
  Future<CaptureReading> read(String uri) async {
    final file = _picked[uri];
    if (file == null) return const CaptureUnreadable();
    if (file.bytes.length > webMaxFileBytes) {
      _picked.forget(uri);
      return const CaptureTooLarge();
    }
    final raw = await _reader(file.bytes);
    if (raw == null || raw['status'] != 'ok') {
      _picked.forget(uri);
      return const CaptureUnreadable();
    }
    return CaptureReading.fromPlatform({
      ...raw,
      'path': uri,
      'bytes': file.bytes,
    });
  }

  @override
  Future<Uint8List?> bytes(String uri) async {
    final file = _picked[uri];
    _picked.forget(uri);
    return file?.bytes;
  }

  @override
  Future<void> discard(String path) async => _picked.forget(path);
}

/// Documents du navigateur.
final class WebDocuments implements DocumentPlatform {
  /// Crée l'accès.
  new({WebFilePicker? picker}) : _picker = picker ?? browserPickFile;

  /// Types proposés par le sélecteur : ceux que le moteur sait lire
  /// (docs/DOCUMENT_RULES.md).
  static const accept =
      '.pdf,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.odt,.ods,.odp,.rtf,.htm,.html,'
      '.txt,.csv,.zip,application/pdf,text/*';

  final WebFilePicker _picker;
  final _picked = _Picked();

  @override
  Future<String?> pick() async {
    final file = await _picker(accept);
    return file == null ? null : _picked.keep(file);
  }

  @override
  Future<DocumentFile> read(String uri) async {
    final file = _picked[uri];
    _picked.forget(uri);
    if (file == null) {
      return const DocumentFile(status: DocumentFileStatus.unreadable);
    }
    final name = file.name.isEmpty ? null : file.name;
    if (file.bytes.length > webMaxFileBytes) {
      return DocumentFile(status: DocumentFileStatus.tooLarge, name: name);
    }
    return DocumentFile(
      status: DocumentFileStatus.ok,
      name: name,
      bytes: file.bytes,
    );
  }
}
