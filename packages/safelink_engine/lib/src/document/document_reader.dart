import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:meta/meta.dart';
import 'package:safelink_engine/src/document/pdf_reader.dart';

// Lecture d'un document reçu (08/12/2026, demande du porteur) : son vrai
// type d'après son contenu (et non son nom), son texte, les liens cachés
// derrière des mots et les éléments actifs (macros, JavaScript…). Rien
// n'est ouvert ni exécuté : les octets sont seulement lus.

/// Vrai type d'un fichier, d'après son contenu.
enum DocumentKind {
  /// PDF.
  pdf('pdf'),

  /// Texte Word (.docx, .docm).
  word('word'),

  /// Tableur Excel (.xlsx, .xlsm).
  excel('excel'),

  /// Présentation PowerPoint (.pptx, .pptm).
  powerPoint('powerpoint'),

  /// Document OpenDocument (LibreOffice : .odt, .ods, .odp).
  openDocument('opendocument'),

  /// Ancien format Office (.doc, .xls, .ppt).
  oldOffice('old_office'),

  /// Texte enrichi (.rtf).
  rtf('rtf'),

  /// Page web (.html), souvent envoyée comme « facture » pour imiter une
  /// page de connexion.
  html('html'),

  /// Texte simple (.txt, .csv).
  text('text'),

  /// Archive (.zip) d'autres fichiers.
  archive('archive'),

  /// Appli Android (APK).
  androidApp('android_app'),

  /// Programme Windows (.exe, .scr…).
  windowsProgram('windows_program'),

  /// Script ou raccourci qui lance des commandes (.js, .vbs, .bat, .lnk…).
  script('script'),

  /// Image.
  image('image'),

  /// Type inconnu.
  unknown('unknown');

  new(this.code);

  /// Code stable.
  final String code;

  /// Vrai pour un programme : il ne se lit pas, il s'exécute.
  bool get isProgram =>
      this == androidApp || this == windowsProgram || this == script;

  /// Extensions attendues pour ce type (en minuscules, sans point).
  Set<String> get extensions => switch (this) {
    pdf => {'pdf'},
    word => {'docx', 'docm', 'dotx', 'dotm'},
    excel => {'xlsx', 'xlsm', 'xltx', 'xltm'},
    powerPoint => {'pptx', 'pptm', 'ppsx', 'ppsm'},
    openDocument => {'odt', 'ods', 'odp', 'odg'},
    oldOffice => {'doc', 'xls', 'ppt', 'dot', 'xlt', 'pps', 'msg'},
    rtf => {'rtf', 'doc'},
    html => {'html', 'htm', 'xhtml', 'shtml', 'mhtml'},
    text => {'txt', 'csv', 'md', 'log', 'json', 'xml', 'vcf'},
    archive => {'zip'},
    androidApp => {'apk', 'xapk', 'apks'},
    windowsProgram => {'exe', 'scr', 'com', 'dll', 'msi', 'pif', 'cpl'},
    script => {
      'js', 'jse', 'vbs', 'vbe', 'wsf', 'bat', 'cmd', 'ps1', 'hta', 'lnk', //
      'sh', 'jar',
    },
    image => {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic'},
    unknown => const {},
  };

  /// Type désigné par une extension, ou `null`.
  static DocumentKind? ofExtension(String extension) {
    final e = extension.toLowerCase();
    for (final kind in values) {
      if (kind != rtf && kind.extensions.contains(e)) return kind;
    }
    return null;
  }
}

/// Élément actif ou trompeur relevé dans un document.
enum DocumentFeature {
  /// Macros (programmes Office).
  macros,

  /// JavaScript dans un PDF.
  pdfJavaScript,

  /// Action automatique d'un PDF (à l'ouverture) vers du JavaScript ou un
  /// programme.
  pdfAutomaticAction,

  /// Lancement d'un programme depuis un PDF.
  pdfLaunch,

  /// Fichier caché dans le document.
  embeddedFile,

  /// Formulaire qui envoie ce qu'on tape.
  submitForm,

  /// Modèle ou objet chargé depuis Internet à l'ouverture (Word).
  remoteTemplate,

  /// Champ DDE qui peut lancer une commande (Word, Excel).
  ddeField,

  /// Objet incorporé dans un texte enrichi (RTF), procédé de pièges
  /// connus.
  rtfObject,

  /// Page web qui demande un mot de passe ou un code.
  htmlPasswordForm,

  /// Page web qui envoie un formulaire vers une autre adresse.
  htmlExternalForm,

  /// Page web qui redirige toute seule.
  htmlRedirect,

  /// Archive qui contient un programme.
  archiveWithProgram,
}

/// Ce que SafeLink a lu d'un document.
@immutable
final class DocumentFacts {
  /// Crée la description.
  new({
    required this.kind,
    required this.sizeBytes,
    this.fileName,
    this.text = '',
    List<String> links = const [],
    Set<DocumentFeature> features = const {},
    this.pageCount,
    this.encrypted = false,
    this.textTruncated = false,
    List<String> archivePrograms = const [],
  }) : links = List.unmodifiable(links),
       features = Set.unmodifiable(features),
       archivePrograms = List.unmodifiable(archivePrograms);

  /// Nom du fichier, s'il est connu.
  final String? fileName;

  /// Vrai type, d'après le contenu.
  final DocumentKind kind;

  /// Taille en octets.
  final int sizeBytes;

  /// Texte lu (vide si rien n'a pu être lu).
  final String text;

  /// Adresses cachées derrière des mots, des boutons ou des zones
  /// cliquables, sans doublon.
  final List<String> links;

  /// Éléments actifs ou trompeurs.
  final Set<DocumentFeature> features;

  /// Nombre de pages (PDF), si connu.
  final int? pageCount;

  /// Vrai si le contenu est chiffré (protégé par mot de passe).
  final bool encrypted;

  /// Vrai si le texte a été coupé (document très long).
  final bool textTruncated;

  /// Noms des programmes trouvés dans une archive.
  final List<String> archivePrograms;

  /// Extension du nom (en minuscules, sans point), ou `null`.
  String? get extension {
    final name = fileName;
    if (name == null) return null;
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return null;
    return name.substring(dot + 1).toLowerCase().trim();
  }
}

/// Lit un document.
abstract final class DocumentReader {
  /// Taille maximale lue.
  static const int maxBytes = 30 * 1024 * 1024;

  /// Caractères de texte gardés au plus.
  static const maxText = 40000;

  /// Taille maximale d'une partie d'archive lue (texte XML).
  static const int maxPart = 8 * 1024 * 1024;

  /// Lit [bytes], dont le nom est [fileName].
  static DocumentFacts read(Uint8List bytes, {String? fileName}) {
    final kind = detect(bytes);
    try {
      return switch (kind) {
        DocumentKind.pdf => _pdf(bytes, fileName),
        DocumentKind.word ||
        DocumentKind.excel ||
        DocumentKind.powerPoint ||
        DocumentKind.openDocument ||
        DocumentKind.archive ||
        DocumentKind.androidApp => _zip(bytes, fileName, kind),
        DocumentKind.rtf => _rtf(bytes, fileName),
        DocumentKind.html => _html(bytes, fileName),
        DocumentKind.text => _text(bytes, fileName),
        DocumentKind.oldOffice => _oldOffice(bytes, fileName),
        _ => DocumentFacts(
          kind: kind,
          sizeBytes: bytes.length,
          fileName: fileName,
        ),
      };
    } on Object {
      // Fichier abîmé : son type reste connu, son contenu non.
      return DocumentFacts(
        kind: kind,
        sizeBytes: bytes.length,
        fileName: fileName,
      );
    }
  }

  /// Vrai type de [bytes], d'après leur début.
  static DocumentKind detect(Uint8List bytes) {
    bool starts(List<int> magic, [int at = 0]) {
      if (bytes.length < at + magic.length) return false;
      for (var i = 0; i < magic.length; i++) {
        if (bytes[at + i] != magic[i]) return false;
      }
      return true;
    }

    final head = latin1.decode(
      bytes.sublist(0, bytes.length < 1024 ? bytes.length : 1024),
      allowInvalid: true,
    );
    if (head.contains('%PDF-')) return DocumentKind.pdf;
    if (starts([0x50, 0x4B, 0x03, 0x04]) || starts([0x50, 0x4B, 0x05, 0x06])) {
      return _zipKind(bytes);
    }
    if (starts([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1])) {
      // Les .msi sont aussi des fichiers composés.
      return latin1
              .decode(bytes, allowInvalid: true)
              .contains('Windows Installer')
          ? DocumentKind.windowsProgram
          : DocumentKind.oldOffice;
    }
    if (head.startsWith(r'{\rtf')) return DocumentKind.rtf;
    if (starts([0x4D, 0x5A])) return DocumentKind.windowsProgram;
    if (starts([0x7F, 0x45, 0x4C, 0x46])) return DocumentKind.windowsProgram;
    if (starts([0x4C, 0x00, 0x00, 0x00, 0x01, 0x14, 0x02, 0x00])) {
      return DocumentKind.script; // raccourci Windows (.lnk)
    }
    if (starts([0x89, 0x50, 0x4E, 0x47]) ||
        starts([0xFF, 0xD8, 0xFF]) ||
        starts([0x47, 0x49, 0x46, 0x38]) ||
        (starts([0x52, 0x49, 0x46, 0x46]) &&
            starts([0x57, 0x45, 0x42, 0x50], 8)) ||
        starts([0x66, 0x74, 0x79, 0x70], 4) && head.contains('heic')) {
      return DocumentKind.image;
    }
    if (!_looksLikeText(bytes)) return DocumentKind.unknown;
    final lower = head.toLowerCase().trimLeft();
    if (lower.startsWith('<!doctype html') ||
        lower.startsWith('<html') ||
        RegExp(r'<(html|head|body|form|script|meta)[\s>]').hasMatch(lower)) {
      return DocumentKind.html;
    }
    if (lower.startsWith('#!') ||
        RegExp(r'^(@echo off|wscript\.|createobject\()').hasMatch(lower)) {
      return DocumentKind.script;
    }
    return DocumentKind.text;
  }

  static bool _looksLikeText(Uint8List bytes) {
    final sample = bytes.length < 4096 ? bytes : bytes.sublist(0, 4096);
    if (sample.isEmpty) return false;
    var control = 0;
    for (final b in sample) {
      if (b == 0) return false;
      if (b < 0x09 || (b > 0x0D && b < 0x20)) control++;
    }
    return control * 50 < sample.length;
  }

  static DocumentKind _zipKind(Uint8List bytes) {
    // Les noms des entrées sont lus dans l'en-tête central, sans rien
    // décompresser.
    final names = _zipNames(bytes);
    if (names.contains('AndroidManifest.xml') ||
        names.any((n) => n.startsWith('classes') && n.endsWith('.dex'))) {
      return DocumentKind.androidApp;
    }
    if (names.any((n) => n.startsWith('word/'))) return DocumentKind.word;
    if (names.any((n) => n.startsWith('xl/'))) return DocumentKind.excel;
    if (names.any((n) => n.startsWith('ppt/'))) return DocumentKind.powerPoint;
    if (names.contains('mimetype') && names.contains('content.xml')) {
      return DocumentKind.openDocument;
    }
    if (names.contains('META-INF/MANIFEST.MF') &&
        names.any((n) => n.endsWith('.class'))) {
      return DocumentKind.script; // programme Java (.jar)
    }
    return DocumentKind.archive;
  }

  static List<String> _zipNames(Uint8List bytes) {
    try {
      return [
        for (final file in ZipDecoder().decodeBytes(bytes).files) file.name,
      ];
    } on Object {
      return const [];
    }
  }

  // ---- PDF ---------------------------------------------------------------

  static DocumentFacts _pdf(Uint8List bytes, String? fileName) {
    final pdf = PdfReader.read(bytes);
    final (text, truncated) = _cut(pdf.text);
    return DocumentFacts(
      kind: DocumentKind.pdf,
      sizeBytes: bytes.length,
      fileName: fileName,
      text: text,
      textTruncated: truncated,
      links: pdf.links,
      pageCount: pdf.pageCount,
      encrypted: pdf.encrypted,
      features: {
        for (final f in pdf.features)
          switch (f) {
            PdfFeature.javaScript => DocumentFeature.pdfJavaScript,
            PdfFeature.automaticAction => DocumentFeature.pdfAutomaticAction,
            PdfFeature.launch => DocumentFeature.pdfLaunch,
            PdfFeature.embeddedFile => DocumentFeature.embeddedFile,
            PdfFeature.submitForm => DocumentFeature.submitForm,
          },
      },
    );
  }

  // ---- Archives (Office, OpenDocument, zip) -------------------------------

  static DocumentFacts _zip(
    Uint8List bytes,
    String? fileName,
    DocumentKind kind,
  ) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final files = {
      for (final f in archive.files)
        if (f.isFile) f.name: f,
    };
    String part(String name) {
      final file = files[name];
      if (file == null || file.size > maxPart) return '';
      return utf8.decode(file.content, allowMalformed: true);
    }

    final features = <DocumentFeature>{};
    final links = <String>[];
    final text = StringBuffer();
    final programs = <String>[];
    var encrypted = false;

    void addLinks(String rels) {
      for (final rel in RegExp(r'<Relationship\b[^>]*>').allMatches(rels)) {
        final tag = rel[0]!;
        if (!tag.contains('TargetMode="External"')) continue;
        final target = RegExp('Target="([^"]*)"').firstMatch(tag)?[1];
        if (target == null) continue;
        final url = _xmlText(target).trim();
        final type = RegExp('Type="([^"]*)"').firstMatch(tag)?[1] ?? '';
        // Modèle, cadre ou objet chargé depuis Internet à l'ouverture :
        // procédé de pièges connus (injection de modèle, Follina).
        if (RegExp('attachedTemplate|oleObject|frame|subDocument')
                .hasMatch(type) &&
            RegExp(
              '^(https?|file|mhtml|ms-)',
              caseSensitive: false,
            ).hasMatch(url)) {
          features.add(DocumentFeature.remoteTemplate);
        }
        if (type.endsWith('/hyperlink') &&
            url.isNotEmpty &&
            !links.contains(url)) {
          links.add(url);
        }
      }
    }

    switch (kind) {
      case DocumentKind.word || DocumentKind.excel || DocumentKind.powerPoint:
        if (files.keys.any((n) => n.toLowerCase().endsWith('vbaproject.bin'))) {
          features.add(DocumentFeature.macros);
        }
        if (files.keys.any((n) => n.contains('/embeddings/'))) {
          features.add(DocumentFeature.embeddedFile);
        }
        if (files.containsKey('EncryptedPackage')) encrypted = true;
        final names = files.keys.toList()..sort(_naturalOrder);
        for (final name in names) {
          if (name.endsWith('.rels')) addLinks(part(name));
        }
        final textParts = switch (kind) {
          DocumentKind.word => [
            for (final n in names)
              if (RegExp(
                r'^word/(document|header\d*|footer\d*|footnotes|'
                r'endnotes|comments)\.xml$',
              ).hasMatch(n))
                n,
          ],
          DocumentKind.excel => [
            for (final n in names)
              if (n == 'xl/sharedStrings.xml' ||
                  RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(n))
                n,
          ],
          _ => [
            for (final n in names)
              if (RegExp(r'^ppt/(slides/slide|notesSlides/notesSlide)\d+\.xml$')
                  .hasMatch(n))
                n,
          ],
        };
        for (final name in textParts) {
          final xml = part(name);
          if (RegExp(r'\bDDE(AUTO)?\b').hasMatch(xml) &&
              RegExp('instrText|fldSimple|ddeLink|<f>').hasMatch(xml)) {
            features.add(DocumentFeature.ddeField);
          }
          text.writeln(_officeText(xml));
          if (text.length > maxText) break;
        }
        if (kind == DocumentKind.excel &&
            files.keys.any((n) => n.startsWith('xl/externalLinks/'))) {
          for (final n in files.keys) {
            if (n.startsWith('xl/externalLinks/') &&
                part(n).contains('ddeLink')) {
              features.add(DocumentFeature.ddeField);
            }
          }
        }
      case DocumentKind.openDocument:
        if (files.keys.any(
          (n) =>
              n.startsWith('Basic/') &&
              n.endsWith('.xml') &&
              !n.endsWith('script-lc.xml') &&
              !n.endsWith('script-lb.xml'),
        )) {
          features.add(DocumentFeature.macros);
        }
        if (files.keys.any((n) => n.startsWith('Object '))) {
          features.add(DocumentFeature.embeddedFile);
        }
        final manifest = part('META-INF/manifest.xml');
        if (manifest.contains('encryption-data')) encrypted = true;
        final content = part('content.xml');
        for (final m in RegExp(
          'xlink:href="(https?://[^"]+)"',
        ).allMatches(content)) {
          final url = _xmlText(m[1]!);
          if (!links.contains(url)) links.add(url);
        }
        text.write(_odfText(content));
      case _:
        for (final name in files.keys) {
          final extension = name.contains('.')
              ? name.substring(name.lastIndexOf('.') + 1)
              : '';
          final inner = DocumentKind.ofExtension(extension);
          if (inner != null && inner.isProgram) programs.add(name);
        }
        if (programs.isNotEmpty) {
          features.add(DocumentFeature.archiveWithProgram);
        }
        encrypted = _zipEncrypted(bytes);
    }
    final (cut, truncated) = _cut(_tidy(text.toString()));
    return DocumentFacts(
      kind: kind,
      sizeBytes: bytes.length,
      fileName: fileName,
      text: cut,
      textTruncated: truncated,
      links: links,
      features: features,
      encrypted: encrypted,
      archivePrograms: programs,
    );
  }

  /// Vrai si une entrée de l'archive est chiffrée (bit 0 des drapeaux d'un
  /// en-tête local).
  static bool _zipEncrypted(Uint8List bytes) {
    for (var i = 0; i + 8 < bytes.length; i++) {
      if (bytes[i] == 0x50 &&
          bytes[i + 1] == 0x4B &&
          bytes[i + 2] == 0x03 &&
          bytes[i + 3] == 0x04 &&
          bytes[i + 6] & 1 == 1) {
        return true;
      }
    }
    return false;
  }

  static int _naturalOrder(String a, String b) {
    final na = int.tryParse(RegExp(r'(\d+)\.xml$').firstMatch(a)?[1] ?? '');
    final nb = int.tryParse(RegExp(r'(\d+)\.xml$').firstMatch(b)?[1] ?? '');
    final sa = a.replaceAll(RegExp(r'\d+\.xml$'), '');
    final sb = b.replaceAll(RegExp(r'\d+\.xml$'), '');
    if (sa == sb && na != null && nb != null) return na.compareTo(nb);
    return a.compareTo(b);
  }

  /// Texte d'une partie Office : paragraphes, tabulations, cellules.
  static String _officeText(String xml) => _xmlText(
    xml
        .replaceAll(RegExp(r'<w:instrText\b[^>]*>[\s\S]*?</w:instrText>'), '')
        .replaceAll(RegExp(r'<(w:tab|w:br|a:br)\b[^>]*/>'), ' ')
        .replaceAll(RegExp('</(w:p|a:p|si|row|c)>'), '\n')
        .replaceAll(RegExp('<[^>]+>'), ''),
  );

  static String _odfText(String xml) => _xmlText(
    xml
        .replaceAll(RegExp(r'<text:(tab|line-break)\b[^>]*/>'), ' ')
        .replaceAll(RegExp(r'<text:s\b[^>]*/>'), ' ')
        .replaceAll(RegExp('</text:(p|h)>'), '\n')
        .replaceAll(RegExp('<[^>]+>'), ''),
  );

  static String _xmlText(String text) => text
      .replaceAllMapped(
        RegExp('&#x([0-9A-Fa-f]+);'),
        (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)),
      )
      .replaceAllMapped(
        RegExp(r'&#(\d+);'),
        (m) => String.fromCharCode(int.parse(m[1]!)),
      )
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&');

  // ---- Ancien Office, RTF, HTML, texte -----------------------------------

  static DocumentFacts _oldOffice(Uint8List bytes, String? fileName) {
    final raw = latin1.decode(bytes, allowInvalid: true);
    final features = <DocumentFeature>{
      if (raw.contains('_VBA_PROJECT') ||
          raw.contains('VBA') && raw.contains('Attribut'))
        DocumentFeature.macros,
    };
    // Texte en UTF-16 des anciens .doc : suites de lettres séparées par des
    // zéros. Lecture approximative, seulement pour y chercher des liens et
    // des phrases.
    final words = StringBuffer();
    for (final m in RegExp(
      r'(?:[\x20-\x7E\xA0-\xFF]\x00){6,}',
    ).allMatches(raw)) {
      words.writeln(m[0]!.replaceAll('\x00', ''));
      if (words.length > maxText) break;
    }
    final (text, truncated) = _cut(_tidy(words.toString()));
    return DocumentFacts(
      kind: DocumentKind.oldOffice,
      sizeBytes: bytes.length,
      fileName: fileName,
      text: text,
      textTruncated: truncated,
      features: features,
      encrypted: raw.contains('EncryptedPackage'),
    );
  }

  static DocumentFacts _rtf(Uint8List bytes, String? fileName) {
    final raw = latin1.decode(bytes, allowInvalid: true);
    final features = <DocumentFeature>{
      if (RegExp(r'\\object\b|\\objdata\b|\\objupdate\b').hasMatch(raw))
        DocumentFeature.rtfObject,
    };
    final links = <String>[];
    for (final m in RegExp(r'HYPERLINK\s+"([^"]+)"').allMatches(raw)) {
      if (!links.contains(m[1])) links.add(m[1]!);
    }
    final text = _rtfText(raw);
    final (cut, truncated) = _cut(_tidy(text));
    return DocumentFacts(
      kind: DocumentKind.rtf,
      sizeBytes: bytes.length,
      fileName: fileName,
      text: cut,
      textTruncated: truncated,
      links: links,
      features: features,
    );
  }

  /// Destinations RTF dont le contenu n'est pas du texte à lire.
  static const _rtfSkipped = {
    'fonttbl', 'colortbl', 'stylesheet', 'info', 'pict', 'object', //
    'objdata', 'objclass', 'fldinst', 'themedata', 'colorschememapping',
    'latentstyles', 'datastore', 'xmlnstbl', 'listtable',
    'listoverridetable', 'rsidtbl', 'generator', 'header', 'footer',
    'filetbl', 'revtbl', 'shppict', 'nonshppict', 'bkmkstart', 'bkmkend',
  };

  /// Texte d'un RTF : groupes de mise en forme sautés, caractères
  /// décodés.
  static String _rtfText(String raw) {
    final out = StringBuffer();
    // Profondeur à partir de laquelle on saute, ou -1.
    var skipFrom = -1;
    var depth = 0;
    var groupStart = false;
    var skipBytes = 0;
    final control = RegExp(
      r"\\([a-zA-Z]+)(-?\d+)? ?|\\'([0-9a-fA-F]{2})|\\(.)",
    );
    var i = 0;
    while (i < raw.length && out.length <= maxText) {
      final c = raw[i];
      if (c == '{') {
        depth++;
        groupStart = true;
        i++;
        continue;
      }
      if (c == '}') {
        if (skipFrom == depth) skipFrom = -1;
        depth--;
        groupStart = false;
        i++;
        continue;
      }
      final skipping = skipFrom >= 0;
      if (c == r'\') {
        final m = control.matchAsPrefix(raw, i);
        if (m == null) {
          i++;
          continue;
        }
        i = m.end;
        final word = m[1];
        final first = groupStart;
        groupStart = false;
        if (m[4] == '*') {
          if (first && !skipping) skipFrom = depth;
          continue;
        }
        if (skipping) continue;
        if (word != null) {
          if (first && _rtfSkipped.contains(word)) {
            skipFrom = depth;
          } else if (word == 'par' || word == 'line' || word == 'row') {
            out.write('\n');
          } else if (word == 'tab' || word == 'cell') {
            out.write(' ');
          } else if (word == 'u') {
            var code = int.tryParse(m[2] ?? '') ?? 0;
            if (code < 0) code += 65536;
            out.writeCharCode(code);
            skipBytes = 1;
          }
        } else if (m[3] != null) {
          if (skipBytes > 0) {
            skipBytes--;
          } else {
            out.writeCharCode(_Cp1252.decode(int.parse(m[3]!, radix: 16)));
          }
        } else if (m[4] == '{' || m[4] == '}' || m[4] == r'\') {
          out.write(m[4]);
        } else if (m[4] == '~') {
          out.write(' ');
        }
        continue;
      }
      groupStart = false;
      i++;
      if (skipping || c == '\r' || c == '\n') continue;
      if (skipBytes > 0) {
        skipBytes--;
        continue;
      }
      out.write(c);
    }
    return out.toString();
  }

  static DocumentFacts _html(Uint8List bytes, String? fileName) {
    final raw = utf8.decode(bytes, allowMalformed: true);
    final lower = raw.toLowerCase();
    final features = <DocumentFeature>{};
    if (RegExp(r'''<input[^>]*type\s*=\s*["']?password''').hasMatch(lower) ||
        RegExp(r'''<input[^>]*name\s*=\s*["']?(pin|otp|code|pass|mdp|cvv)''')
            .hasMatch(lower)) {
      features.add(DocumentFeature.htmlPasswordForm);
    }
    for (final m in RegExp(
      r'''<form[^>]*action\s*=\s*["']?([^"'\s>]+)''',
    ).allMatches(lower)) {
      if (RegExp('^(https?:)?//').hasMatch(m[1]!)) {
        features.add(DocumentFeature.htmlExternalForm);
      }
    }
    if (RegExp(r'''<meta[^>]*http-equiv\s*=\s*["']?refresh''')
            .hasMatch(lower) ||
        RegExp(
          r'(window|document|top)\.location(\.href)?\s*=|'
          r'location\.(replace|assign)\(',
        ).hasMatch(lower)) {
      features.add(DocumentFeature.htmlRedirect);
    }
    final links = <String>[];
    for (final m in RegExp(
      r'''(?:href|action|src)\s*=\s*["']?(https?://[^"'\s>]+)''',
      caseSensitive: false,
    ).allMatches(raw)) {
      final url = _xmlText(m[1]!);
      if (!links.contains(url)) links.add(url);
    }
    final text = _xmlText(
      raw
          .replaceAll(
            RegExp(
              r'<(script|style|noscript)\b[\s\S]*?</\1>',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(
            RegExp(
              r'<(br|/p|/div|/h\d|/li|/tr|/title)\b[^>]*>',
              caseSensitive: false,
            ),
            '\n',
          )
          .replaceAll(RegExp('<[^>]+>'), ' '),
    );
    final (cut, truncated) = _cut(_tidy(text));
    return DocumentFacts(
      kind: DocumentKind.html,
      sizeBytes: bytes.length,
      fileName: fileName,
      text: cut,
      textTruncated: truncated,
      links: links,
      features: features,
    );
  }

  static DocumentFacts _text(Uint8List bytes, String? fileName) {
    final (cut, truncated) = _cut(
      _tidy(utf8.decode(bytes, allowMalformed: true)),
    );
    return DocumentFacts(
      kind: DocumentKind.text,
      sizeBytes: bytes.length,
      fileName: fileName,
      text: cut,
      textTruncated: truncated,
    );
  }

  static String _tidy(String text) => text
      .replaceAll('\r', '')
      .replaceAll(RegExp(r'[ \t\u00A0]+'), ' ')
      .replaceAll(RegExp(r' *\n[ \n]*'), '\n')
      .trim();

  static (String, bool) _cut(String text) => text.length > maxText
      ? (text.substring(0, maxText), true)
      : (text, false);
}

abstract final class _Cp1252 {
  static const _high = [
    0x20AC, 0x81, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
    0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x8D, 0x017D, 0x8F,
    0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x9D, 0x017E, 0x0178,
  ];

  static int decode(int byte) =>
      byte >= 0x80 && byte < 0xA0 ? _high[byte - 0x80] : byte;
}
