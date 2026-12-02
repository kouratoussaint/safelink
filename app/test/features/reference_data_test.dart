import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/data/isrg_root_x1.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/online/transports.dart';
import 'package:safelink_engine/safelink_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_google.dart';

/// Marque absente des données embarquées, ajoutée par le fichier reçu.
const Map<String, Object> _newBrand = {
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
};

String _payload(int version) {
  final brands = jsonDecode(
    File('../packages/safelink_engine/data/brands.json').readAsStringSync(),
  ) as Map<String, Object?>;
  return jsonEncode({
    'format': 1,
    'version': version,
    'published_at': '2026-12-02T00:00:00Z',
    'brands': [...brands['brands']! as List<Object?>, _newBrand],
  });
}

late SimpleKeyPair _keys;
late String _publicKey;

Future<Uint8List> _envelope(
  String payload, {
  SimpleKeyPair? signer,
  List<int>? signed,
}) async {
  final bytes = utf8.encode(payload);
  final signature = await Ed25519().sign(
    signed ?? bytes,
    keyPair: signer ?? _keys,
  );
  return utf8.encode(
    jsonEncode({
      'format': 1,
      'payload': base64.encode(bytes),
      'signature': base64.encode(signature.bytes),
    }),
  );
}

HttpReply _ok(Uint8List body) => HttpReply(200, 'application/json', body);

HttpReply _redirect(String to) =>
    HttpReply(302, 'text/html', Uint8List(0), location: to);

Future<ProviderContainer> _container({
  required HttpTransport http,
  Map<String, Object> preferences = const {},
  bool online = true,
  String? publicKey,
  int embedded = 0,
}) async {
  SharedPreferences.setMockInitialValues({
    if (!online) OnlineChoiceController.storageKey: OnlineChoice.disabled.name,
    ...preferences,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      dataTransportProvider.overrideWithValue(http),
      dataPublicKeyProvider.overrideWithValue(publicKey ?? _publicKey),
      embeddedDataVersionProvider.overrideWithValue(embedded),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  setUpAll(() async {
    _keys = await Ed25519().newKeyPair();
    _publicKey = base64.encode((await _keys.extractPublicKey()).bytes);
  });

  group('enveloppe signée', () {
    test('signature valide : contenu lu', () async {
      final bundle = await openDataEnvelope(
        await _envelope(_payload(7)),
        publicKey: _publicKey,
      );
      expect(bundle.version, 7);
      expect(bundle.brands.last.id, 'exemple_banque');
    });

    test(
      'contenu modifié, autre clé, enveloppe ou contenu invalides',
      () async {
        Future<String> code(Future<Object?> Function() open) async {
          try {
            await open();
          } on DataUpdateException catch (e) {
            return e.code;
          }
          return 'accepté';
        }

        final other = await Ed25519().newKeyPair();
        expect(
          await code(
            () async => await openDataEnvelope(
              await _envelope(_payload(7), signed: utf8.encode(_payload(8))),
              publicKey: _publicKey,
            ),
          ),
          'BAD_SIGNATURE',
        );
        expect(
          await code(
            () async => await openDataEnvelope(
              await _envelope(_payload(7), signer: other),
              publicKey: _publicKey,
            ),
          ),
          'BAD_SIGNATURE',
        );
        expect(
          await code(
            () => openDataEnvelope(
              utf8.encode('{"format":2}'),
              publicKey: _publicKey,
            ),
          ),
          'BAD_ENVELOPE',
        );
        expect(
          await code(
            () => openDataEnvelope(
              utf8.encode('pas du json'),
              publicKey: _publicKey,
            ),
          ),
          'BAD_ENVELOPE',
        );
        expect(
          await code(
            () async => await openDataEnvelope(
              await _envelope('{"format":1}'),
              publicKey: _publicKey,
            ),
          ),
          'BAD_CONTENT',
        );
        expect(
          await code(
            () async => await openDataEnvelope(
              await _envelope(_payload(7)),
              publicKey: base64.encode([1, 2, 3]),
            ),
          ),
          'BAD_SIGNATURE',
        );
      },
    );
  });

  group('téléchargement', () {
    test('suit la redirection de GitHub vers son stockage', () async {
      final body = Uint8List.fromList([1, 2, 3]);
      final http = FakeHttpTransport(
        (uri) => uri.host == 'github.com'
            ? _redirect('https://release-assets.githubusercontent.com/x?sig=1')
            : _ok(body),
      );
      expect(await downloadDataBundle(http), body);
      expect(http.requests.first.$1, dataBundleUrl);
      expect(
        http.requests.last.$1.host,
        'release-assets.githubusercontent.com',
      );
    });

    test('refuse une redirection vers un autre site', () async {
      final http = FakeHttpTransport((_) => _redirect('https://exemple.top/x'));
      await expectLater(
        downloadDataBundle(http),
        throwsA(
          isA<DataUpdateException>().having(
            (e) => e.code,
            'code',
            'BAD_REDIRECT',
          ),
        ),
      );
    });

    test('404 : rien de publié ; 500 : erreur', () async {
      expect(
        await downloadDataBundle(
          FakeHttpTransport((_) => HttpReply(404, 'text/html', Uint8List(0))),
        ),
        isNull,
      );
      await expectLater(
        downloadDataBundle(
          FakeHttpTransport((_) => HttpReply(500, 'text/html', Uint8List(0))),
        ),
        throwsA(isA<DataUpdateException>()),
      );
    });
  });

  group('mise à jour', () {
    test('reçue, gardée, puis pas avant un jour', () async {
      final envelope = await _envelope(_payload(10));
      final http = FakeHttpTransport((_) => _ok(envelope));
      final container = await _container(http: http);
      expect(await container.read(referenceDataProvider.future), isNull);

      final now = DateTime.utc(2026, 12, 2, 8);
      await container
          .read(referenceDataProvider.notifier)
          .refreshIfDue(now: now);
      expect(container.read(referenceDataProvider).value?.version, 10);
      expect(
        container.read(referenceBrandsProvider)?.last.id,
        'exemple_banque',
      );
      await container
          .read(referenceDataProvider.notifier)
          .refreshIfDue(now: now.add(const Duration(hours: 23)));
      expect(http.requests, hasLength(1));
      await container
          .read(referenceDataProvider.notifier)
          .refreshIfDue(now: now.add(const Duration(hours: 25)));
      expect(http.requests, hasLength(2));

      // Relu et revérifié au lancement suivant.
      final prefs = container.read(sharedPreferencesProvider);
      final next = await _container(
        http: http,
        preferences: {
          ReferenceDataController.storageKey: prefs.getString(
            ReferenceDataController.storageKey,
          )!,
        },
      );
      expect((await next.read(referenceDataProvider.future))?.version, 10);
    });

    test('plus ancienne que les données présentes : ignorée', () async {
      final http = FakeHttpTransport((_) => _ok(Uint8List(0)));
      final stored = utf8.decode(await _envelope(_payload(10)));
      final older = await _envelope(_payload(9));
      final container = await _container(
        http: FakeHttpTransport((_) => _ok(older)),
        preferences: {ReferenceDataController.storageKey: stored},
      );
      expect((await container.read(referenceDataProvider.future))?.version, 10);
      await container.read(referenceDataProvider.notifier).refreshIfDue();
      expect(container.read(referenceDataProvider).value?.version, 10);
      expect(http.requests, isEmpty);
    });

    test('même version que les données embarquées : utilisée', () async {
      // Cas réel : l'APK et le fichier publié viennent du même commit des
      // données ; seul le fichier apporte les arnaques du moment.
      final envelope = await _envelope(_payload(10));
      final container = await _container(
        http: FakeHttpTransport((_) => _ok(envelope)),
        embedded: 10,
      );
      await container.read(referenceDataProvider.notifier).refreshIfDue();
      expect(container.read(referenceDataProvider).value?.version, 10);
      final next = await _container(
        http: FakeHttpTransport((_) => _ok(envelope)),
        embedded: 10,
        preferences: {
          ReferenceDataController.storageKey: utf8.decode(envelope),
        },
      );
      expect((await next.read(referenceDataProvider.future))?.version, 10);
    });

    test('données embarquées plus récentes : fichier ignoré', () async {
      final stale = await _envelope(_payload(10));
      final stored = await _container(
        http: FakeHttpTransport((_) => _ok(stale)),
        embedded: 20,
        preferences: {ReferenceDataController.storageKey: utf8.decode(stale)},
      );
      expect(await stored.read(referenceDataProvider.future), isNull);

      final downloaded = await _container(
        http: FakeHttpTransport((_) => _ok(stale)),
        embedded: 20,
      );
      await downloaded.read(referenceDataProvider.notifier).refreshIfDue();
      expect(downloaded.read(referenceDataProvider).value, isNull);
    });

    test('rien n’est cherché hors ligne ou sans clé publique', () async {
      final http = FakeHttpTransport((_) => _ok(Uint8List(0)));
      final offline = await _container(http: http, online: false);
      await offline.read(referenceDataProvider.notifier).refreshIfDue();
      final keyless = await _container(http: http, publicKey: '');
      await keyless.read(referenceDataProvider.notifier).refreshIfDue();
      expect(http.requests, isEmpty);
    });

    test('fichier falsifié : ni gardé ni utilisé', () async {
      final other = await Ed25519().newKeyPair();
      final forged = await _envelope(_payload(99), signer: other);
      final container = await _container(
        http: FakeHttpTransport((_) => _ok(forged)),
      );
      await container.read(referenceDataProvider.notifier).refreshIfDue();
      expect(container.read(referenceDataProvider).value, isNull);
      expect(
        container
            .read(sharedPreferencesProvider)
            .getString(ReferenceDataController.storageKey),
        isNull,
      );
    });

    test('pas de connexion : rien ne change, sans erreur', () async {
      final container = await _container(
        http: FakeHttpTransport(
          (_) => throw const OnlineLookupException('UNREACHABLE'),
        ),
      );
      await container.read(referenceDataProvider.notifier).refreshIfDue();
      expect(container.read(referenceDataProvider).value, isNull);
    });
  });

  test(
    'racine ISRG Root X1 : empreinte attendue, acceptée par dart:io',
    () async {
      final body = isrgRootX1Pem
          .split('\n')
          .where((l) => l.isNotEmpty && !l.startsWith('-----'))
          .join();
      final digest = await Sha256().hash(base64.decode(body));
      expect(
        digest.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        '96bcec06264976f37460779acf28c5a7cfe8a3c0aae11a8ffcee05c0bddf08c6',
      );
      expect(dataSecurityContext, returnsNormally);
      expect(
        File('android/app/src/main/res/raw/isrg_root_x1.pem')
            .readAsStringSync()
            .trim(),
        isrgRootX1Pem.trim(),
      );
    },
  );

  test('l’analyse utilise les marques reçues', () async {
    final bundle = await openDataEnvelope(
      await _envelope(_payload(7)),
      publicKey: _publicKey,
    );
    List<String> codes(List<Brand>? brands) =>
        (DeviceAnalysisService.analyzeNow(
          AnalysisKind.link,
          'https://exemplebanque-securite.top/',
          brands: brands,
        ) as LinkOutcome).result.signals.map((s) => s.code).toList();
    expect(codes(bundle.brands), contains('URL_BRAND_IN_DOMAIN'));
    expect(codes(null), isNot(contains('URL_BRAND_IN_DOMAIN')));
  });
}
