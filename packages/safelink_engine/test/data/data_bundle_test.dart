import 'dart:convert';
import 'dart:io';

import 'package:safelink_engine/safelink_engine.dart';
import 'package:test/test.dart';

/// Contenu d'un fichier de données construit à partir de data/brands.json.
Map<String, Object?> _payload() {
  final brands = jsonDecode(
    File('data/brands.json').readAsStringSync(),
  ) as Map<String, Object?>;
  return {
    'format': 1,
    'version': 1764633600,
    'published_at': '2026-12-02T00:00:00Z',
    'brands': brands['brands'],
    'scams': [
      {
        'id': 'faux-remboursement',
        'title': 'Faux remboursement Orange Money',
        'summary': 'Un SMS dit qu’un transfert a été fait par erreur.',
        'signs': ['On vous presse', 'On demande de renvoyer l’argent'],
        'since': '2026-11-30',
        'source': 'BCLCC, 30 novembre 2026',
      },
    ],
  };
}

DataBundle _parse(Map<String, Object?> payload) =>
    DataBundle.parse(jsonEncode(payload));

void main() {
  test('les marques du dépôt forment un fichier valide', () {
    final bundle = _parse(_payload());
    expect(bundle.version, 1764633600);
    expect(bundle.publishedAt, DateTime.utc(2026, 12, 2));
    expect(bundle.brands.length, BrandRegistry.embedded.brands.length);
    for (final (i, brand) in bundle.brands.indexed) {
      final embedded = BrandRegistry.embedded.brands[i];
      expect(brand.id, embedded.id);
      expect(brand.category, embedded.category);
      expect(brand.domains, embedded.domains);
      expect(brand.keywords, embedded.keywords);
      expect(brand.tokens, embedded.tokens);
      expect(brand.sources.length, embedded.sources.length);
      expect(
        [for (final s in brand.sources) s.kind],
        [for (final s in embedded.sources) s.kind],
      );
      expect(brand.androidApps, embedded.androidApps);
      expect(
        {
          for (final MapEntry(:key, :value)
              in brand.androidCertificates.entries)
            key: value.toSet(),
        },
        {
          for (final MapEntry(:key, :value)
              in embedded.androidCertificates.entries)
            key: value.toSet(),
        },
      );
    }
    expect(
      bundle.brands.firstWhere((b) => b.id == 'wave').androidCertificates,
      contains('com.wave.personal'),
    );
    expect(bundle.scams.single.title, 'Faux remboursement Orange Money');
    expect(bundle.scams.single.since, DateTime(2026, 11, 30));
    expect(bundle.scams.single.source, 'BCLCC, 30 novembre 2026');
  });

  test('une marque ajoutée par le fichier est reconnue', () {
    final payload = _payload();
    (payload['brands']! as List<Object?>).add({
      'id': 'exemple_banque',
      'name': 'Exemple Banque',
      'category': 'bank',
      'domains': ['exemplebanque.bf'],
      'keywords': ['exemplebanque'],
      'tokens': <String>[],
      'sources': [
        {
          'url': 'https://www.wikidata.org/wiki/Q1',
          'kind': 'wikidata',
          'domains': ['exemplebanque.bf'],
        },
      ],
      'verified_on': '2026-12-01',
    });
    final bundle = _parse(payload);
    final analyzer = UrlAnalyzer(
      rules: UrlRules(
        brandMatcher: BrandMatcher(registry: bundle.brandRegistry),
      ),
    );
    final result = analyzer.analyze(
      'https://exemplebanque-securite.top/',
      const AnalysisContext(),
    );
    expect(result.signals.map((s) => s.code), contains('URL_BRAND_IN_DOMAIN'));
    expect(
      UrlAnalyzer()
          .analyze(
            'https://exemplebanque-securite.top/',
            const AnalysisContext(),
          )
          .signals
          .map((s) => s.code),
      isNot(contains('URL_BRAND_IN_DOMAIN')),
    );
  });

  group('refusé en entier', () {
    final cases = <String, void Function(Map<String, Object?>)>{
      'format inconnu': (p) => p['format'] = 2,
      'version nulle': (p) => p['version'] = 0,
      'version texte': (p) => p['version'] = '3',
      'date locale': (p) => p['published_at'] = '2026-12-02T00:00:00',
      'aucune marque': (p) => p['brands'] = <Object?>[],
      'marque en double': (p) {
        final brands = p['brands']! as List<Object?>;
        brands.add(brands.first);
      },
      'domaine en double': (p) {
        final brands = p['brands']! as List<Object?>;
        final copy = Map<String, Object?>.of(
          brands.first! as Map<String, Object?>,
        )..['id'] = 'copie';
        brands.add(copy);
      },
      'domaine invalide': (p) => _first(p)['domains'] = ['Orange.BF'],
      'domaine sans source': (p) => _first(p)['domains'] = [
        'orange.bf',
        'orange.com',
        'orange.fr',
        'x.bf',
      ],
      'source http': (p) => (_first(p)['sources']! as List<Object?>).first = {
        'url': 'http://a.b',
        'kind': 'wikidata',
        'domains': ['orange.bf'],
      },
      'catégorie inconnue': (p) => _first(p)['category'] = 'casino',
      'mot-clé trop court': (p) => _first(p)['keywords'] = ['ora'],
      'appli sans fiche Google Play': (p) =>
          _first(p)['android_apps'] = ['com.orange.max'],
      'identifiant d’appli invalide': (p) =>
          _first(p)['android_apps'] = ['Orange Max'],
      'type de source inconnu': (p) =>
          (_first(p)['sources']! as List<Object?>).first = {
            'url': 'https://exemple.bf/',
            'kind': 'site_officiel',
            'domains': ['orange.bf'],
          },
      'certificat d’une appli inconnue': (p) =>
          _first(p)['android_certificates'] = {
            'com.orange.autre': [
              {'sha256': 'a' * 64},
            ],
          },
      'empreinte de certificat invalide': (p) =>
          _first(p)['android_certificates'] = {
            'com.orange.myorange.ocm': [
              {'sha256': 'AB12'},
            ],
          },
      'certificats illisibles': (p) =>
          _first(p)['android_certificates'] = ['a' * 64],
      'nom vide': (p) => _first(p)['name'] = ' ',
      'arnaque sans titre': (p) => _scam(p)['title'] = '',
      'arnaque trop de signes': (p) =>
          _scam(p)['signs'] = List.filled(6, 'signe'),
      'arnaque date invalide': (p) => _scam(p)['since'] = 'hier',
      'arnaque source vide': (p) => _scam(p)['source'] = '',
      'trop d’arnaques': (p) =>
          p['scams'] = List.filled(21, (p['scams']! as List<Object?>).first),
    };
    for (final MapEntry(key: name, value: change) in cases.entries) {
      test(name, () {
        final payload = _payload();
        change(payload);
        expect(() => _parse(payload), throwsFormatException);
      });
    }

    test('JSON illisible ou trop grand', () {
      expect(() => DataBundle.parse('{'), throwsFormatException);
      expect(() => DataBundle.parse('[]'), throwsFormatException);
      expect(
        () => DataBundle.parse(' ' * (DataBundle.maxPayloadLength + 1)),
        throwsFormatException,
      );
    });
  });

  test('les arnaques du moment du dépôt sont valides', () {
    final scams = jsonDecode(
      File('data/scams.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final bundle = _parse(_payload()..['scams'] = scams['scams']);
    expect(bundle.scams, isNotEmpty);
    for (final scam in bundle.scams) {
      expect(scam.source, startsWith('BCLCC'));
      expect(scam.signs, isNotEmpty);
    }
  });

  test('sans arnaques du moment : liste vide', () {
    final payload = _payload()..remove('scams');
    expect(_parse(payload).scams, isEmpty);
  });
}

Map<String, Object?> _first(Map<String, Object?> payload) =>
    (payload['brands']! as List<Object?>).first! as Map<String, Object?>;

Map<String, Object?> _scam(Map<String, Object?> payload) =>
    (payload['scams']! as List<Object?>).first! as Map<String, Object?>;
