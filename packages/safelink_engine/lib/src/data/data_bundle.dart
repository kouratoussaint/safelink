import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:safelink_engine/src/url/brands.dart';

/// Données de référence publiées par le projet sans nouvelle version de
/// l'application (issue #78) : marques et domaines officiels, et « Arnaques
/// du moment » (#79).
///
/// Ce type ne lit que le contenu : la signature est vérifiée par
/// l'application avant. Toute donnée non conforme rejette le fichier
/// entier ([FormatException]) : l'application garde alors ses données
/// embarquées.
@immutable
final class DataBundle {
  /// Crée un jeu de données.
  const new({
    required this.version,
    required this.publishedAt,
    required this.brands,
    this.scams = const [],
  });

  /// Lit le contenu (JSON UTF-8) d'un fichier de données.
  factory parse(String payload) {
    if (payload.length > maxPayloadLength) {
      throw const FormatException('fichier de données trop grand');
    }
    final Object? doc;
    try {
      doc = jsonDecode(payload);
    } on FormatException {
      throw const FormatException('fichier de données illisible');
    }
    final root = _map(doc, 'racine');
    if (root['format'] != supportedFormat) {
      throw FormatException('format ${root['format']} non pris en charge');
    }
    final version = root['version'];
    if (version is! int || version <= 0) {
      throw const FormatException('version invalide');
    }
    final publishedAt = DateTime.tryParse(_string(root, 'published_at'));
    if (publishedAt == null || !publishedAt.isUtc) {
      throw const FormatException('date de publication invalide');
    }
    final brands = _list(
      root,
      'brands',
      maxBrands,
    ).map((item) => _brand(_map(item, 'marque'))).toList(growable: false);
    if (brands.isEmpty) throw const FormatException('aucune marque');
    _checkUnique(brands);
    final scams = root.containsKey('scams')
        ? _list(root, 'scams', maxScams)
              .map((item) => ScamAlert._parse(_map(item, 'arnaque')))
              .toList(growable: false)
        : const <ScamAlert>[];
    return DataBundle(
      version: version,
      publishedAt: publishedAt,
      brands: brands,
      scams: scams,
    );
  }

  /// Seul format lu par cette version du moteur.
  static const supportedFormat = 1;

  /// Taille maximale du contenu, en caractères.
  static const int maxPayloadLength = 1024 * 1024;

  /// Nombre maximal de marques.
  static const maxBrands = 1000;

  /// Nombre maximal d'arnaques du moment.
  static const maxScams = 20;

  /// Numéro croissant : un fichier n'est utilisé que s'il est plus récent
  /// que les données déjà présentes.
  final int version;

  /// Date de publication (UTC).
  final DateTime publishedAt;

  /// Marques de référence, qui remplacent les marques embarquées.
  final List<Brand> brands;

  /// Arnaques du moment, les plus récentes d'abord.
  final List<ScamAlert> scams;

  /// Registre des marques de ce fichier.
  BrandRegistry get brandRegistry => BrandRegistry(brands);
}

/// Arnaque en cours signalée par le projet (« Arnaques du moment », #79).
@immutable
final class ScamAlert {
  /// Crée une alerte.
  const new({
    required this.id,
    required this.title,
    required this.summary,
    required this.signs,
    required this.since,
    this.source,
  });

  factory _parse(Map<String, Object?> json) {
    final id = _string(json, 'id');
    if (!_id.hasMatch(id)) throw FormatException('identifiant invalide : $id');
    final since = DateTime.tryParse(_string(json, 'since'));
    if (since == null) throw FormatException('$id : date invalide');
    return ScamAlert(
      id: id,
      title: _text(json, 'title', 80),
      summary: _text(json, 'summary', 400),
      signs: [
        for (final sign in _list(json, 'signs', 5))
          _checkedText(sign, 'signe', 160),
      ],
      since: since,
      source: json.containsKey('source') ? _text(json, 'source', 80) : null,
    );
  }

  /// Identifiant stable.
  final String id;

  /// Titre court.
  final String title;

  /// Ce qui se passe, en une ou deux phrases.
  final String summary;

  /// Signes pour la reconnaître (5 au plus).
  final List<String> signs;

  /// Date depuis laquelle elle circule.
  final DateTime since;

  /// Qui l'a signalée (« BCLCC, 7 janvier 2026 »), si connu.
  final String? source;
}

final _id = RegExp(r'^[a-z][a-z0-9_-]{0,63}$');
final _domain = RegExp(
  r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$',
);
final _word = RegExp(r'^[a-z0-9]+$');
final _package = RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$');
final _sha256 = RegExp(r'^[0-9a-f]{64}$');

Brand _brand(Map<String, Object?> json) {
  final id = _string(json, 'id');
  if (!_id.hasMatch(id)) throw FormatException('identifiant invalide : $id');
  final category = _enumByName(
    BrandCategory.values,
    _camel(_string(json, 'category')),
    '$id : catégorie',
  );
  final domains = _words(json, 'domains', _domain, 2, 200, id);
  if (domains.isEmpty) throw FormatException('$id : aucun domaine');
  final keywords = _words(json, 'keywords', _word, 5, 20, id);
  final tokens = _words(json, 'tokens', _word, 3, 20, id);
  if (keywords.isEmpty && tokens.isEmpty) {
    throw FormatException('$id : aucun mot-clé');
  }
  final sources = [
    for (final item in _list(json, 'sources', 10))
      _source(_map(item, 'source'), id),
  ];
  final sourced = {for (final s in sources) ...s.domains};
  if (sources.isEmpty || !sourced.containsAll(domains)) {
    throw FormatException('$id : chaque domaine doit venir d’une source');
  }
  final androidApps = json.containsKey('android_apps')
      ? _words(json, 'android_apps', _package, 3, 20, id)
      : const <String>[];
  final played = {
    for (final s in sources)
      if (s.kind == BrandSourceKind.googlePlay)
        Uri.parse(s.url).queryParameters['id'],
  };
  if (!played.containsAll(androidApps)) {
    throw FormatException('$id : chaque appli doit venir d’une fiche Play');
  }
  final androidCertificates = <String, List<String>>{};
  if (json['android_certificates'] case final Object certificates) {
    if (certificates is! Map) {
      throw FormatException('$id : certificats illisibles');
    }
    for (final MapEntry(:key, :value) in certificates.entries) {
      if (key is! String || !androidApps.contains(key)) {
        throw FormatException('$id : certificat pour une appli inconnue');
      }
      final shas = [
        for (final item in _list({'c': value}, 'c', 5))
          _string(_map(item, 'certificat'), 'sha256'),
      ];
      if (shas.isEmpty || !shas.every(_sha256.hasMatch)) {
        throw FormatException('$id : empreinte de certificat invalide');
      }
      androidCertificates[key] = shas;
    }
  }
  final verifiedOn = _string(json, 'verified_on');
  if (DateTime.tryParse(verifiedOn) == null) {
    throw FormatException('$id : date de vérification invalide');
  }
  return Brand(
    id: id,
    name: _text(json, 'name', 80),
    category: category,
    domains: domains,
    keywords: keywords,
    tokens: tokens,
    sources: sources,
    verifiedOn: verifiedOn,
    androidApps: androidApps,
    androidCertificates: androidCertificates,
  );
}

BrandSource _source(Map<String, Object?> json, String brand) {
  final url = _string(json, 'url');
  if (!url.startsWith('https://') || url.length > 300) {
    throw FormatException('$brand : source invalide');
  }
  return BrandSource(
    kind: _enumByName(
      BrandSourceKind.values,
      _camel(_string(json, 'kind')),
      '$brand : type de source',
    ),
    url: url,
    domains: _words(json, 'domains', _domain, 2, 200, brand),
  );
}

void _checkUnique(List<Brand> brands) {
  final ids = <String>{};
  final owners = <String, String>{};
  for (final brand in brands) {
    if (!ids.add(brand.id)) {
      throw FormatException('marque en double : ${brand.id}');
    }
    for (final domain in brand.domains) {
      final owner = owners[domain];
      if (owner != null) {
        throw FormatException('$domain appartient à $owner et ${brand.id}');
      }
      owners[domain] = brand.id;
    }
  }
}

T _enumByName<T extends Enum>(List<T> values, String name, String what) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  throw FormatException('$what inconnu : $name');
}

/// `money_transfer` → `moneyTransfer`.
String _camel(String name) =>
    name.replaceAllMapped(RegExp('_([a-z])'), (m) => m.group(1)!.toUpperCase());

Map<String, Object?> _map(Object? value, String what) {
  if (value is Map<String, Object?>) return value;
  throw FormatException('$what : objet attendu');
}

List<Object?> _list(Map<String, Object?> json, String key, int max) {
  final value = json[key];
  if (value is! List<Object?>) throw FormatException('$key : liste attendue');
  if (value.length > max) throw FormatException('$key : trop d’éléments');
  return value;
}

String _string(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) throw FormatException('$key : texte attendu');
  return value;
}

String _text(Map<String, Object?> json, String key, int max) =>
    _checkedText(json[key], key, max);

String _checkedText(Object? value, String what, int max) {
  if (value is! String || value.trim().isEmpty || value.length > max) {
    throw FormatException('$what : texte vide ou trop long');
  }
  return value;
}

List<String> _words(
  Map<String, Object?> json,
  String key,
  RegExp pattern,
  int minLength,
  int max,
  String brand,
) => [
  for (final item in _list(json, key, max))
    if (item is String &&
        item.length >= minLength &&
        item.length <= 253 &&
        pattern.hasMatch(item))
      item
    else
      throw FormatException('$brand : $key invalide : $item'),
];
