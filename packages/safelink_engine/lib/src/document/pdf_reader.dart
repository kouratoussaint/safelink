import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:meta/meta.dart';

// Lecture d'un PDF sans l'afficher (08/12/2026) : le texte des pages, les
// liens cachés derrière les zones cliquables et les éléments actifs
// (JavaScript, lancement d'un programme, fichier joint, envoi d'un
// formulaire). Lecture tolérante et bornée : un PDF abîmé ou piégé ne doit
// jamais bloquer l'appli. Les PDF chiffrés et les PDF scannés (images
// seulement) ne livrent pas leur texte.

/// Élément actif d'un PDF.
enum PdfFeature {
  /// Code JavaScript.
  javaScript,

  /// Action lancée à l'ouverture ou au passage sur une page, avec du
  /// JavaScript ou un lancement de programme.
  automaticAction,

  /// Lancement d'un programme ou d'un fichier.
  launch,

  /// Fichier joint caché dans le PDF.
  embeddedFile,

  /// Formulaire qui envoie ce qu'on y tape vers une adresse.
  submitForm,
}

/// Ce qu'un PDF a livré.
@immutable
final class PdfContent {
  /// Crée le contenu lu.
  new({
    required this.text,
    required List<String> links,
    required this.pageCount,
    required Set<PdfFeature> features,
    required this.encrypted,
  }) : links = List.unmodifiable(links),
       features = Set.unmodifiable(features);

  /// Texte lu dans les pages (vide si le PDF est chiffré ou scanné).
  final String text;

  /// Adresses des zones cliquables, sans doublon, dans l'ordre.
  final List<String> links;

  /// Nombre de pages trouvées.
  final int pageCount;

  /// Éléments actifs.
  final Set<PdfFeature> features;

  /// Vrai si le contenu est chiffré.
  final bool encrypted;
}

/// Lit un PDF.
abstract final class PdfReader {
  /// Pages lues au plus.
  static const maxPages = 60;

  /// Caractères de texte gardés au plus.
  static const maxText = 40000;

  /// Octets décompressés au plus, pour tout le fichier.
  static const int maxInflated = 64 * 1024 * 1024;

  /// Lit [bytes].
  static PdfContent read(Uint8List bytes) => _PdfParser(bytes).read();
}

final class _Obj {
  new(this.dict, [this.stream]);
  final String dict;
  final Uint8List? stream;
}

final class _PdfParser {
  new(this.bytes) : src = latin1.decode(bytes, allowInvalid: true);

  final Uint8List bytes;
  final String src;
  final Map<int, _Obj> objects = {};
  final Map<int, Uint8List?> _decoded = {};
  int _inflated = 0;

  static final _objStart = RegExp(r'(\d+)\s+(\d+)\s+obj\b');
  static final _ref = RegExp(r'^(\d+)\s+(\d+)\s+R');
  static final _refs = RegExp(r'(\d+)\s+(\d+)\s+R');
  static final _hexName = RegExp('#([0-9A-Fa-f]{2})');
  static final _streamKeyword = RegExp(r'stream\r?\n');
  static final _length = RegExp(r'/Length\s+(\d+)\b(?!\s+\d+\s+R)');

  PdfContent read() {
    _collect();
    _expandObjectStreams();
    final normalized = {
      for (final MapEntry(:key, :value) in objects.entries)
        key: value.dict.replaceAllMapped(
          _hexName,
          (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)),
        ),
    };
    final features = <PdfFeature>{};
    final links = <String>[];
    var encrypted = src.contains('/Encrypt');
    for (final dict in normalized.values) {
      final js = dict.contains('/JavaScript') || dict.contains('/JS');
      if (js) features.add(PdfFeature.javaScript);
      if (dict.contains('/Launch')) features.add(PdfFeature.launch);
      if (dict.contains('/EmbeddedFile') || dict.contains('/EmbeddedFiles')) {
        features.add(PdfFeature.embeddedFile);
      }
      if (dict.contains('/SubmitForm')) features.add(PdfFeature.submitForm);
      if (dict.contains('/Encrypt')) encrypted = true;
      for (final match
          in encrypted ? const <RegExpMatch>[] : _uri.allMatches(dict)) {
        final link = match[1] != null
            ? _latin(_literal(match[1]!))
            : _latin(_hex(match[2]!));
        final clean = link.trim();
        if (clean.isNotEmpty && !links.contains(clean)) links.add(clean);
      }
    }
    // Action automatique : à l'ouverture (/OpenAction) ou sur un
    // événement (/AA), vers du JavaScript ou un lancement.
    for (final dict in normalized.values) {
      for (final key in ['/OpenAction', '/AA']) {
        final value = _value(dict, key);
        if (value == null) continue;
        final target = _resolveText(value, normalized);
        if (target.contains('/JavaScript') ||
            target.contains('/JS') ||
            target.contains('/Launch')) {
          features.add(PdfFeature.automaticAction);
        }
      }
    }

    final pages = [
      for (final MapEntry(:key, :value) in normalized.entries)
        if (RegExp(r'/Type\s*/Page(?![a-zA-Z])').hasMatch(value)) key,
    ]..sort();
    final text = StringBuffer();
    if (!encrypted) {
      final globalFonts = _fontsIn(normalized.values, normalized);
      for (final page in pages.take(PdfReader.maxPages)) {
        if (text.length > PdfReader.maxText) break;
        final dict = normalized[page]!;
        final fonts = {...globalFonts, ..._pageFonts(dict, normalized)};
        final forms = _forms(dict, normalized);
        for (final content in _contents(dict, normalized)) {
          final data = _stream(content);
          if (data == null) continue;
          _ContentText(data, fonts, text, forms: forms, parser: this).run();
        }
        text.write('\n');
      }
    }
    var result = text
        .toString()
        .replaceAll(RegExp(r'[ \t ]+'), ' ')
        .replaceAll(RegExp(r' *\n[ \n]*'), '\n')
        .trim();
    if (result.length > PdfReader.maxText) {
      result = result.substring(0, PdfReader.maxText);
    }
    return PdfContent(
      text: result,
      links: links,
      pageCount: pages.length,
      features: features,
      encrypted: encrypted,
    );
  }

  static final _uri = RegExp(
    r'/URI\s*(?:\(((?:\\.|[^\\)])*)\)|<([0-9A-Fa-f\s]*)>)',
  );

  // ---- Objets ------------------------------------------------------------

  void _collect() {
    for (final match in _objStart.allMatches(src)) {
      final number = int.parse(match[1]!);
      final start = match.end;
      final end = src.indexOf('endobj', start);
      if (end < 0) continue;
      final body = src.substring(start, end);
      final streamAt = _streamKeyword.firstMatch(body);
      if (streamAt == null ||
          !body.substring(0, streamAt.start).contains('<<')) {
        objects[number] = _Obj(body.trim());
        continue;
      }
      final dict = body.substring(0, streamAt.start).trim();
      final dataStart = start + streamAt.end;
      var dataEnd = src.indexOf('endstream', dataStart);
      final declared = _length.firstMatch(dict);
      if (declared != null) {
        final length = int.parse(declared[1]!);
        if (dataStart + length <= bytes.length) dataEnd = dataStart + length;
      }
      if (dataEnd < dataStart) continue;
      objects[number] = _Obj(
        dict,
        Uint8List.sublistView(bytes, dataStart, dataEnd),
      );
    }
  }

  void _expandObjectStreams() {
    for (final entry in objects.entries.toList()) {
      final dict = entry.value.dict;
      if (!RegExp(r'/Type\s*/ObjStm').hasMatch(dict)) continue;
      final data = _stream(entry.key);
      if (data == null) continue;
      final n = int.tryParse(RegExp(r'/N\s+(\d+)').firstMatch(dict)?[1] ?? '');
      final first = int.tryParse(
        RegExp(r'/First\s+(\d+)').firstMatch(dict)?[1] ?? '',
      );
      if (n == null || first == null || first > data.length) continue;
      final text = latin1.decode(data, allowInvalid: true);
      final numbers = RegExp(r'\d+')
          .allMatches(text.substring(0, first))
          .map((m) => int.parse(m[0]!))
          .toList();
      for (var i = 0; i + 1 < numbers.length && i ~/ 2 < n; i += 2) {
        final start = first + numbers[i + 1];
        final end = i + 3 < numbers.length
            ? first + numbers[i + 3]
            : text.length;
        if (start < 0 || end > text.length || start > end) continue;
        objects.putIfAbsent(
          numbers[i],
          () => _Obj(text.substring(start, end).trim()),
        );
      }
    }
  }

  Uint8List? _stream(int number) {
    if (_decoded.containsKey(number)) return _decoded[number];
    final object = objects[number];
    final raw = object?.stream;
    Uint8List? result;
    if (object != null && raw != null) {
      final filter = _value(object.dict, '/Filter') ?? '';
      final names = [
        for (final m in RegExp('/([A-Za-z0-9]+)').allMatches(filter)) m[1]!,
      ];
      Uint8List? data = raw;
      for (final name in names) {
        if (data == null) break;
        data = switch (name) {
          'FlateDecode' || 'Fl' => _inflate(data),
          'ASCII85Decode' || 'A85' => _ascii85(data),
          'ASCIIHexDecode' || 'AHx' => Uint8List.fromList(
            _hex(latin1.decode(data, allowInvalid: true).split('>').first),
          ),
          _ => null,
        };
      }
      result = data;
    }
    return _decoded[number] = result;
  }

  Uint8List? _inflate(Uint8List data) {
    final room = PdfReader.maxInflated - _inflated;
    if (room <= 0) return null;
    try {
      final out = const ZLibDecoder().decodeBytes(
        data,
        throwOnError: false,
        maxOutputSize: room,
      );
      _inflated += out.length;
      return out;
    } on Object {
      return null;
    }
  }

  /// Décodage ASCII85 (filtre `/ASCII85Decode`).
  static Uint8List _ascii85(Uint8List data) {
    final out = BytesBuilder(copy: false);
    final group = <int>[];
    void flush(int count) {
      var value = 0;
      for (var k = 0; k < 5; k++) {
        value = value * 85 + (k < group.length ? group[k] : 84);
      }
      final bytes = [
        (value >> 24) & 0xFF,
        (value >> 16) & 0xFF,
        (value >> 8) & 0xFF,
        value & 0xFF,
      ];
      out.add(bytes.sublist(0, count));
      group.clear();
    }

    for (final c in data) {
      if (c == 0x7E) break; // « ~> » : fin
      if (c == 0x7A && group.isEmpty) {
        out.add(const [0, 0, 0, 0]);
        continue;
      }
      if (c < 0x21 || c > 0x75) continue;
      group.add(c - 0x21);
      if (group.length == 5) flush(4);
    }
    if (group.length > 1) flush(group.length - 1);
    return out.takeBytes();
  }

  // ---- Dictionnaires -----------------------------------------------------

  /// Valeur brute de [key] dans [dict] : dictionnaire, tableau, référence
  /// ou jeton.
  static String? _value(String dict, String key) {
    var at = 0;
    while (true) {
      at = dict.indexOf(key, at);
      if (at < 0) return null;
      final after = at + key.length;
      // Clé entière : pas « /JS » dans « /JSON ».
      if (after < dict.length && RegExp('[A-Za-z0-9]').hasMatch(dict[after])) {
        at = after;
        continue;
      }
      var i = after;
      while (i < dict.length && ' \r\n\t'.contains(dict[i])) {
        i++;
      }
      if (i >= dict.length) return null;
      final rest = dict.substring(i);
      if (rest.startsWith('<<')) return _balanced(rest, '<<', '>>');
      if (rest.startsWith('[')) return _balanced(rest, '[', ']');
      final ref = _ref.firstMatch(rest);
      if (ref != null) return ref[0];
      final token = RegExp(
        r'^(/[^\s/<>\[\]()]+|\([^)]*\)|<[^>]*>|[^\s/<>\[\]]+)',
      ).firstMatch(rest);
      return token?[0];
    }
  }

  static String _balanced(String text, String open, String close) {
    var depth = 0;
    for (var i = 0; i < text.length; i++) {
      if (text.startsWith(open, i)) {
        depth++;
        i += open.length - 1;
      } else if (text.startsWith(close, i)) {
        depth--;
        i += close.length - 1;
        if (depth == 0) return text.substring(0, i + 1);
      }
    }
    return text;
  }

  /// Texte de [value], références suivies une fois.
  static String _resolveText(String value, Map<int, String> dicts) {
    final buffer = StringBuffer(value);
    for (final ref in _refs.allMatches(value)) {
      buffer.write(dicts[int.parse(ref[1]!)] ?? '');
    }
    return buffer.toString();
  }

  static String? _dictOf(String? value, Map<int, String> dicts) {
    if (value == null) return null;
    final ref = _ref.firstMatch(value);
    if (ref != null) return dicts[int.parse(ref[1]!)];
    return value;
  }

  List<int> _contents(String page, Map<int, String> dicts) {
    final value = _value(page, '/Contents');
    if (value == null) return const [];
    final refs = [for (final m in _refs.allMatches(value)) int.parse(m[1]!)];
    // Un tableau de contenus peut être lui-même un objet.
    if (refs.length == 1 && objects[refs.first]?.stream == null) {
      final array = dicts[refs.first];
      if (array != null && array.trim().startsWith('[')) {
        return [for (final m in _refs.allMatches(array)) int.parse(m[1]!)];
      }
    }
    return refs;
  }

  Map<String, _Font> _pageFonts(String page, Map<int, String> dicts) {
    final resources = _dictOf(_value(page, '/Resources'), dicts);
    if (resources == null) return const {};
    final fonts = _dictOf(_value(resources, '/Font'), dicts);
    if (fonts == null) return const {};
    return _fontMap(fonts, dicts);
  }

  /// Formulaires (`/XObject` de sous-type `/Form`) d'un dictionnaire de
  /// page ou de formulaire : leur texte compte aussi.
  Map<String, int> _forms(String owner, Map<int, String> dicts) {
    final resources = _dictOf(_value(owner, '/Resources'), dicts);
    if (resources == null) return const {};
    final xobjects = _dictOf(_value(resources, '/XObject'), dicts);
    if (xobjects == null) return const {};
    return {
      for (final m in RegExp(
        r'/([^\s/<>\[\]()]+)\s+(\d+)\s+\d+\s+R',
      ).allMatches(xobjects))
        if ((dicts[int.parse(m[2]!)] ?? '').contains('/Form'))
          m[1]!: int.parse(m[2]!),
    };
  }

  /// Texte du formulaire [number], à la profondeur [depth].
  void _formText(
    int number,
    Map<String, _Font> fonts,
    StringBuffer out,
    int depth,
  ) {
    if (depth > 3 || !_visitedForms.add(number)) return;
    final dict = objects[number]?.dict ?? '';
    final normalized = {for (final e in objects.entries) e.key: e.value.dict};
    final data = _stream(number);
    if (data == null) return;
    _ContentText(
      data,
      {...fonts, ..._pageFonts(dict, normalized)},
      out,
      forms: _forms(dict, normalized),
      parser: this,
      depth: depth,
    ).run();
  }

  final Set<int> _visitedForms = {};

  Map<String, _Font> _fontsIn(Iterable<String> all, Map<int, String> dicts) {
    final map = <String, _Font>{};
    for (final dict in all) {
      final fonts = _value(dict, '/Font');
      if (fonts == null || !fonts.startsWith('<<')) continue;
      for (final MapEntry(:key, :value) in _fontMap(fonts, dicts).entries) {
        map.putIfAbsent(key, () => value);
      }
    }
    return map;
  }

  final Map<int, _Font> _fontCache = {};

  Map<String, _Font> _fontMap(String fonts, Map<int, String> dicts) {
    final map = <String, _Font>{};
    for (final m in RegExp(
      r'/([^\s/<>\[\]()]+)\s+(\d+)\s+\d+\s+R',
    ).allMatches(fonts)) {
      final number = int.parse(m[2]!);
      map[m[1]!] = _fontCache[number] ??= _font(dicts[number] ?? '');
    }
    return map;
  }

  _Font _font(String dict) {
    final toUnicode = _value(dict, '/ToUnicode');
    final ref = toUnicode == null ? null : _ref.firstMatch(toUnicode);
    if (ref != null) {
      final data = _stream(int.parse(ref[1]!));
      if (data != null) {
        final cmap = _CMap.parse(latin1.decode(data, allowInvalid: true));
        if (cmap.isNotEmpty) return _Font(cmap: cmap);
      }
    }
    final twoBytes = dict.contains('/Type0') || dict.contains('Identity-H');
    return _Font(twoBytes: twoBytes);
  }

  // ---- Chaînes -----------------------------------------------------------

  static String _latin(List<int> codes) =>
      latin1.decode(codes, allowInvalid: true);

  /// Octets d'une chaîne littérale (sans les parenthèses).
  static List<int> _literal(String s) {
    final out = <int>[];
    for (var i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      if (c != 0x5C || i + 1 >= s.length) {
        out.add(c & 0xFF);
        continue;
      }
      final n = s[++i];
      switch (n) {
        case 'n':
          out.add(10);
        case 'r':
          out.add(13);
        case 't':
          out.add(9);
        case 'b':
          out.add(8);
        case 'f':
          out.add(12);
        case '\r':
          if (i + 1 < s.length && s[i + 1] == '\n') i++;
        case '\n':
          break;
        default:
          if (RegExp('[0-7]').hasMatch(n)) {
            var value = int.parse(n);
            for (
              var k = 1;
              k < 3 && i + 1 < s.length && RegExp('[0-7]').hasMatch(s[i + 1]);
              k++
            ) {
              value = value * 8 + int.parse(s[++i]);
            }
            out.add(value & 0xFF);
          } else {
            out.add(n.codeUnitAt(0) & 0xFF);
          }
      }
    }
    return out;
  }

  /// Octets d'une chaîne hexadécimale (sans les chevrons).
  static List<int> _hex(String s) {
    final digits = s.replaceAll(RegExp('[^0-9A-Fa-f]'), '');
    final padded = digits.length.isOdd ? '${digits}0' : digits;
    return [
      for (var i = 0; i < padded.length; i += 2)
        int.parse(padded.substring(i, i + 2), radix: 16),
    ];
  }
}

/// Police : table vers Unicode, ou codage simple.
final class _Font {
  new({this.cmap, this.twoBytes = false});
  final _CMap? cmap;
  final bool twoBytes;

  static const _cp1252 = {
    0x80: 0x20AC,
    0x82: 0x201A,
    0x83: 0x0192,
    0x84: 0x201E,
    0x85: 0x2026,
    0x86: 0x2020,
    0x87: 0x2021,
    0x88: 0x02C6,
    0x89: 0x2030,
    0x8A: 0x0160,
    0x8B: 0x2039,
    0x8C: 0x0152,
    0x8E: 0x017D,
    0x91: 0x2018,
    0x92: 0x2019,
    0x93: 0x201C,
    0x94: 0x201D,
    0x95: 0x2022,
    0x96: 0x2013,
    0x97: 0x2014,
    0x98: 0x02DC,
    0x99: 0x2122,
    0x9A: 0x0161,
    0x9B: 0x203A,
    0x9C: 0x0153,
    0x9E: 0x017E,
    0x9F: 0x0178,
  };

  String decode(List<int> codes) {
    final map = cmap;
    if (map != null) return map.decode(codes);
    // Police composite sans table : les codes sont des numéros de glyphes,
    // illisibles.
    if (twoBytes) return '';
    return String.fromCharCodes([for (final c in codes) _cp1252[c] ?? c]);
  }
}

/// Table `ToUnicode` : codes vers texte.
final class _CMap {
  new(this.map, this.width);

  final Map<int, String> map;
  final int width;

  bool get isNotEmpty => map.isNotEmpty;

  // Analyse d'une table : un constructeur nommé serait moins lisible.
  // ignore: prefer_constructors_over_static_methods
  static _CMap parse(String text) {
    final map = <int, String>{};
    var width = 1;
    String unicode(String hex) {
      final bytes = _PdfParser._hex(hex);
      final units = [
        for (var i = 0; i + 1 < bytes.length; i += 2)
          (bytes[i] << 8) | bytes[i + 1],
      ];
      return String.fromCharCodes(units);
    }

    void note(String hex) {
      if (hex.replaceAll(RegExp(r'\s'), '').length >= 4) width = 2;
    }

    for (final block in RegExp(
      r'beginbfchar([\s\S]*?)endbfchar',
    ).allMatches(text)) {
      for (final m in RegExp(
        r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]*)>',
      ).allMatches(block[1]!)) {
        note(m[1]!);
        map[int.parse(m[1]!, radix: 16)] = unicode(m[2]!);
      }
    }
    for (final block in RegExp(
      r'beginbfrange([\s\S]*?)endbfrange',
    ).allMatches(text)) {
      final body = block[1]!;
      for (final m in RegExp(
        r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*(?:<([0-9A-Fa-f]*)>|\[([^\]]*)\])',
      ).allMatches(body)) {
        note(m[1]!);
        final lo = int.parse(m[1]!, radix: 16);
        final hi = int.parse(m[2]!, radix: 16);
        if (hi < lo || hi - lo > 65535) continue;
        if (m[3] != null) {
          final base = unicode(m[3]!);
          if (base.isEmpty) continue;
          final last = base.codeUnitAt(base.length - 1);
          final prefix = base.substring(0, base.length - 1);
          for (var c = lo; c <= hi; c++) {
            map[c] = '$prefix${String.fromCharCode(last + c - lo)}';
          }
        } else {
          final items = RegExp('<([0-9A-Fa-f]*)>')
              .allMatches(m[4]!)
              .map((x) => unicode(x[1]!))
              .toList();
          for (var c = lo; c <= hi && c - lo < items.length; c++) {
            map[c] = items[c - lo];
          }
        }
      }
    }
    return _CMap(map, width);
  }

  String decode(List<int> codes) {
    final out = StringBuffer();
    for (var i = 0; i < codes.length; i += width) {
      final code = width == 2 && i + 1 < codes.length
          ? (codes[i] << 8) | codes[i + 1]
          : codes[i];
      out.write(map[code] ?? '');
    }
    return out.toString();
  }
}

/// Texte d'un flux de contenu : opérateurs Tj, TJ, ' et ", avec les
/// déplacements pour les espaces et les retours à la ligne.
final class _ContentText {
  new(
    Uint8List data,
    this.fonts,
    this.out, {
    this.forms = const {},
    this.parser,
    this.depth = 0,
  }) : s = latin1.decode(data, allowInvalid: true);

  final Map<String, int> forms;
  final _PdfParser? parser;
  final int depth;

  final String s;
  final Map<String, _Font> fonts;
  final StringBuffer out;
  _Font? font;
  int i = 0;

  void run() {
    final operands = <Object>[];
    while (i < s.length && out.length <= PdfReader.maxText) {
      final c = s[i];
      if (' \r\n\t\f\x00'.contains(c)) {
        i++;
      } else if (c == '%') {
        while (i < s.length && s[i] != '\n' && s[i] != '\r') {
          i++;
        }
      } else if (c == '(') {
        operands.add(_PdfParser._literal(_literal()));
      } else if (c == '<' && i + 1 < s.length && s[i + 1] == '<') {
        _skipDict();
      } else if (c == '<') {
        final end = s.indexOf('>', i);
        if (end < 0) return;
        operands.add(_PdfParser._hex(s.substring(i + 1, end)));
        i = end + 1;
      } else if (c == '[') {
        operands.add(_array());
      } else if (c == '/') {
        final m = RegExp(r'/[^\s/<>\[\]()%{}]*').matchAsPrefix(s, i)!;
        operands.add(_Name(m[0]!.substring(1)));
        i = m.end;
      } else if (RegExp(r'[0-9.+\-]').hasMatch(c)) {
        final m = RegExp(r'[+\-]?[0-9]*\.?[0-9]+').matchAsPrefix(s, i);
        if (m == null) {
          i++;
          continue;
        }
        operands.add(double.tryParse(m[0]!) ?? 0);
        i = m.end;
      } else {
        final m = RegExp(r"[A-Za-z'\x22*]+").matchAsPrefix(s, i);
        if (m == null) {
          i++;
          continue;
        }
        i = m.end;
        _operator(m[0]!, operands);
        operands.clear();
      }
    }
  }

  void _operator(String op, List<Object> operands) {
    switch (op) {
      case 'Tf':
        final name = operands.whereType<_Name>().lastOrNull;
        if (name != null) font = fonts[name.value];
      case 'Tj' || "'" || '"':
        if (op != 'Tj') out.write('\n');
        final string = operands.whereType<List<int>>().lastOrNull;
        if (string != null) out.write(_decode(string));
      case 'TJ':
        final array = operands.whereType<List<Object>>().lastOrNull;
        if (array == null) return;
        for (final item in array) {
          if (item is List<int>) {
            out.write(_decode(item));
          } else if (item is double && item < -180) {
            out.write(' ');
          }
        }
      case 'Td' || 'TD':
        final numbers = operands.whereType<double>().toList();
        final dy = numbers.length >= 2 ? numbers[numbers.length - 1] : 0;
        out.write(dy.abs() > 0.5 ? '\n' : ' ');
      case 'T*':
        out.write('\n');
      case 'Tm':
        out.write(' ');
      case 'ET':
        out.write(' ');
      case 'Do':
        final name = operands.whereType<_Name>().lastOrNull;
        final form = name == null ? null : forms[name.value];
        if (form != null) parser?._formText(form, fonts, out, depth + 1);
      case 'BI':
        // Image dans le flux : sautée jusqu'à « EI ».
        final end = s.indexOf(RegExp(r'\sEI\s'), i);
        i = end < 0 ? s.length : end + 3;
    }
  }

  String _decode(List<int> codes) => (font ?? _Font()).decode(codes);

  String _literal() {
    final start = ++i;
    var depth = 1;
    while (i < s.length) {
      final c = s[i];
      if (c == r'\') {
        i += 2;
        continue;
      }
      if (c == '(') depth++;
      if (c == ')' && --depth == 0) break;
      i++;
    }
    final text = s.substring(start, i.clamp(start, s.length));
    i++;
    return text;
  }

  List<Object> _array() {
    i++;
    final items = <Object>[];
    while (i < s.length && s[i] != ']') {
      final c = s[i];
      if (c == '(') {
        items.add(_PdfParser._literal(_literal()));
      } else if (c == '<') {
        final end = s.indexOf('>', i);
        if (end < 0) break;
        items.add(_PdfParser._hex(s.substring(i + 1, end)));
        i = end + 1;
      } else if (RegExp(r'[0-9.+\-]').hasMatch(c)) {
        final m = RegExp(r'[+\-]?[0-9]*\.?[0-9]+').matchAsPrefix(s, i);
        if (m == null) {
          i++;
          continue;
        }
        items.add(double.tryParse(m[0]!) ?? 0);
        i = m.end;
      } else {
        i++;
      }
    }
    i++;
    return items;
  }

  void _skipDict() {
    var depth = 0;
    while (i < s.length) {
      if (s.startsWith('<<', i)) {
        depth++;
        i += 2;
      } else if (s.startsWith('>>', i)) {
        depth--;
        i += 2;
        if (depth == 0) return;
      } else {
        i++;
      }
    }
  }
}

final class _Name {
  new(this.value);
  final String value;
}
