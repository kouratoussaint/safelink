import 'dart:isolate';

import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/capture/web_files.dart';
import 'package:safelink/features/history/monthly_stats.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Vérification d'un document reçu (08/12/2026, demande du porteur) : le
// système remet les octets du fichier choisi ou partagé (DocumentFiles.kt,
// MainFlutterWindow.swift) ; le moteur lit son vrai type, son texte, ses
// liens cachés et ses éléments actifs, sans jamais l'ouvrir. Le texte et
// les liens sont ensuite vérifiés comme un message. Rien n'est envoyé ni
// gardé : les octets ne quittent pas la mémoire.

/// Fichier lu par le système.
@immutable
final class DocumentFile {
  /// Crée la lecture.
  const new({required this.status, this.name, this.bytes});

  /// Lit la réponse du canal.
  factory fromPlatform(Object? raw) {
    if (raw is! Map) {
      return const DocumentFile(status: DocumentFileStatus.unreadable);
    }
    final name = raw['name'] is String ? raw['name'] as String : null;
    final bytes = raw['bytes'];
    return switch (raw['status']) {
      'ok' when bytes is Uint8List => DocumentFile(
        status: DocumentFileStatus.ok,
        name: name,
        bytes: bytes,
      ),
      'tooLarge' => DocumentFile(
        status: DocumentFileStatus.tooLarge,
        name: name,
      ),
      _ => DocumentFile(status: DocumentFileStatus.unreadable, name: name),
    };
  }

  /// État de la lecture.
  final DocumentFileStatus status;

  /// Nom du fichier, s'il est connu.
  final String? name;

  /// Octets du fichier.
  final Uint8List? bytes;
}

/// État de la lecture d'un fichier.
enum DocumentFileStatus {
  /// Lu.
  ok,

  /// Trop lourd (plus de 30 Mo).
  tooLarge,

  /// Illisible (accès refusé, fichier disparu).
  unreadable,
}

/// Accès au système pour les documents ; remplacé dans les tests.
abstract interface class DocumentPlatform {
  /// Sélecteur de fichiers du système, limité aux documents : adresse
  /// choisie, ou `null`.
  Future<String?> pick();

  /// Lit le fichier désigné par [uri].
  Future<DocumentFile> read(String uri);
}

/// Accès par le canal `com.fasosoft.safelink/document`.
final class PlatformDocument implements DocumentPlatform {
  /// Crée l'accès.
  new({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(name);

  /// Nom du canal.
  static const name = 'com.fasosoft.safelink/document';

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
  Future<DocumentFile> read(String uri) async {
    try {
      return DocumentFile.fromPlatform(
        await _channel.invokeMethod<Object?>('read', {'uri': uri}),
      );
    } on PlatformException {
      return const DocumentFile(status: DocumentFileStatus.unreadable);
    } on MissingPluginException {
      return const DocumentFile(status: DocumentFileStatus.unreadable);
    }
  }
}

/// Accès au système pour les documents.
final documentPlatformProvider = Provider<DocumentPlatform>(
  (ref) => kIsWeb ? WebDocuments() : PlatformDocument(),
);

/// Vrai si l'examen part dans un autre isolat (faux dans les tests de
/// l'interface).
/// Pas d'isolat dans le navigateur (SafeLink Web) : l'examen tourne dans
/// la page.
final documentIsolateProvider = Provider<bool>((ref) => !kIsWeb);

/// Document à vérifier.
@immutable
final class DocumentRequest {
  /// Crée la demande.
  const new(this.uri);

  /// Adresse du fichier (`content://` sur Android, `file://` sur Mac).
  final String uri;

  @override
  bool operator ==(Object other) =>
      other is DocumentRequest && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  // Jamais l'adresse dans les journaux.
  @override
  String toString() => 'DocumentRequest';
}

/// Issue de la lecture d'un document.
@immutable
sealed class DocumentOutcome {
  const new({this.fileName});

  /// Nom du fichier, s'il est connu.
  final String? fileName;
}

/// Document lu et examiné.
final class DocumentChecked extends DocumentOutcome {
  /// Crée l'issue.
  new(this.result) : super(fileName: result.facts.fileName);

  /// Examen du fichier.
  final DocumentAnalysisResult result;
}

/// Fichier trop lourd.
final class DocumentTooLarge extends DocumentOutcome {
  /// Crée l'issue.
  const new({super.fileName});
}

/// Fichier illisible.
final class DocumentUnreadable extends DocumentOutcome {
  /// Crée l'issue.
  const new({super.fileName});
}

/// Document joint à une vérification de texte : son examen (le fichier
/// lui-même n'est pas gardé).
@immutable
final class DocumentAttachment {
  /// Crée la pièce jointe.
  const new(this.result);

  /// Examen du fichier.
  final DocumentAnalysisResult result;
}

/// Examine [bytes] : vrai type, texte, liens, éléments actifs.
DocumentAnalysisResult checkDocumentBytes(Uint8List bytes, String? name) =>
    const DocumentAnalyzer().analyze(
      DocumentReader.read(bytes, fileName: name),
      const AnalysisContext(),
    );

/// Lit puis examine le document demandé.
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final documentCheckProvider = FutureProvider.autoDispose
    .family<DocumentOutcome, DocumentRequest>((ref, request) async {
      final file = await ref.watch(documentPlatformProvider).read(request.uri);
      switch (file.status) {
        case DocumentFileStatus.tooLarge:
          return DocumentTooLarge(fileName: file.name);
        case DocumentFileStatus.unreadable:
          return DocumentUnreadable(fileName: file.name);
        case DocumentFileStatus.ok:
      }
      final bytes = file.bytes!;
      final name = file.name;
      final result = ref.read(documentIsolateProvider)
          ? await Isolate.run(() => checkDocumentBytes(bytes, name))
          : checkDocumentBytes(bytes, name);
      // Bilan du mois : un document sans texte n'est pas vérifié comme un
      // message ensuite, il est donc compté ici.
      if (result.textToCheck.trim().isEmpty) {
        await countCheck(ref, 'document:${request.uri}', result.level);
      }
      return DocumentChecked(result);
    }, retry: (_, _) => null);
