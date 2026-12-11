import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/app.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/features/history/history_crypto.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/prefs_history_store.dart';
import 'package:safelink/features/online/portable_transports.dart';
import 'package:safelink/features/online/transports.dart';
import 'package:safelink_engine/safelink_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/analysis_flow_test.dart' as flow;
import '../helpers/pump_app.dart';

// SafeLink Web (ADR 0042) : dans un navigateur, aucune fonction native,
// quel que soit l'appareil.
void main() {
  const iphone = PlatformFeatures(TargetPlatform.iOS, web: true);
  const androidChrome = PlatformFeatures(TargetPlatform.android, web: true);
  const macSafari = PlatformFeatures(TargetPlatform.macOS, web: true);

  test('dans un navigateur : photo, QR code, documents, photo de profil', () {
    for (final web in [iphone, androidChrome, macSafari]) {
      expect(web.desktop, isFalse);
      // Lus dans la page (lot W3).
      expect([
        web.cameraScanner,
        web.captureReading,
        web.documentCheck,
        web.profilePhoto,
      ], everyElement(isTrue));
      expect([
        web.apkCheck,
        web.installedApps,
        web.systemShortcuts,
        web.scamNotifications,
        web.inAppUpdates,
      ], everyElement(isFalse));
    }
    // L'appli Android, elle, garde tout.
    const android = PlatformFeatures(TargetPlatform.android);
    expect(android.web, isFalse);
    expect(android.apkCheck && android.installedApps, isTrue);
  });

  testWidgets('Accueil sur le web : lien ou message, sans fonctions natives', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, platformFeatures: iphone);
    expect(find.text('Vérifier'), findsWidgets);
    for (final hidden in ['Vérifier un fichier APK', 'Vérifier mes applis']) {
      expect(find.text(hidden), findsNothing, reason: hidden);
    }
    await flow.enterText(tester, 'https://orange-verif.top/login');
    await flow.analyze(tester, 'Vérifier');
    await flow.scrollTo(tester, find.text('Le vrai site'));
    expect(find.text('Le vrai site'), findsOneWidget);
  });

  testWidgets('Paramètres sur le web : ni raccourcis, ni mise à jour', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, platformFeatures: androidChrome);
    await openSettings(tester);
    expect(find.text('Raccourcis'), findsNothing);
    await openSettings(tester, SettingsSection.info);
    await flow.scrollTo(tester, find.text('À propos de SafeLink'));
    expect(find.text('Mise à jour de SafeLink'), findsNothing);
  });

  testWidgets('grand écran : une colonne de téléphone, textes inchangés', (
    tester,
  ) async {
    await pumpSafeLinkApp(
      tester,
      platformFeatures: macSafari,
      size: const Size(1400, 900),
    );
    final scaffold = tester.getSize(find.byType(Scaffold).first);
    expect(scaffold.width, webMaxWidth);
    final context = tester.element(find.byType(Scaffold).first);
    expect(MediaQuery.textScalerOf(context).scale(10), 10);
  });

  group('historique dans le stockage du navigateur', () {
    late SharedPreferences prefs;
    late MemoryHistoryKeyStore keys;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      keys = MemoryHistoryKeyStore();
    });

    HistoryEntry entry(String id, int minute, {String? content}) =>
        HistoryEntry(
          id: id,
          kind: HistoryKind.link,
          level: RiskLevel.danger,
          verdictCode: 'SUSPICIOUS',
          analyzedAt: DateTime.utc(2026, 12, 11, 10, minute),
          rulesVersion: 'url-test',
          signalCodes: const ['URL_BRAND_LOOKALIKE'],
          details: const HistoryDetails(
            domain: 'paypa1-secure.com',
            links: [],
            signals: [],
          ),
          content: content,
        );

    test('rien n’est créé avant l’ouverture', () async {
      final backend = PrefsHistoryBackend(prefs, keys: keys);
      expect(await backend.exists(), isFalse);
      expect(keys.key, isNull);
      await backend.open();
      expect(await backend.exists(), isTrue);
      expect(keys.key, isNotNull);
    });

    test('champs sensibles chiffrés, relus après réouverture', () async {
      final store = await PrefsHistoryBackend(prefs, keys: keys).open();
      await store.add(entry('a', 1, content: 'https://paypa1-secure.com/x'));
      await store.add(entry('b', 2));
      final raw = prefs.getString(PrefsHistoryBackend.storageKey)!;
      expect(raw, isNot(contains('paypa1')));

      final again = await PrefsHistoryBackend(prefs, keys: keys).open();
      final entries = await again.entries();
      expect(entries.map((e) => e.id), ['b', 'a']);
      expect(entries.last.details?.domain, 'paypa1-secure.com');
      expect(entries.last.content, 'https://paypa1-secure.com/x');
      expect(await again.stamp(), startsWith('2:'));

      await again.setContent('a', null);
      expect((await again.entries()).last.content, isNull);
      await again.delete('b');
      expect((await again.entries()).map((e) => e.id), ['a']);
      await again.clear();
      expect(await again.entries(), isEmpty);
    });

    test('autre clé : entrée illisible, jamais d’erreur', () async {
      final store = await PrefsHistoryBackend(prefs, keys: keys).open();
      await store.add(entry('a', 1));
      final other = await PrefsHistoryBackend(
        prefs,
        keys: MemoryHistoryKeyStore(),
      ).open();
      final entries = await other.entries();
      expect(entries.single.details, isNull);
    });
  });

  group('transports du navigateur', () {
    test('DNS sur HTTPS en GET, identifiant remis', () async {
      late Uri seen;
      final client = MockClient((request) async {
        seen = request.url;
        expect(request.method, 'GET');
        expect(request.headers['accept'], 'application/dns-message');
        return http.Response.bytes([0, 0, 0x81, 0x80], 200);
      });
      final doh = FetchDohTransport(newClient: () => client);
      final reply = await doh.send(
        Uri.parse('https://dns.quad9.net/dns-query'),
        Uint8List.fromList([0x12, 0x34, 1, 0]),
      );
      final sent = base64Url.decode(
        base64Url.normalize(seen.queryParameters['dns']!),
      );
      expect(sent.take(2), [0, 0]);
      expect(reply.take(2), [0x12, 0x34]);
    });

    test('redirection jamais suivie, erreur réseau sans détail', () async {
      final client = MockClient((request) async {
        expect(request.followRedirects, isFalse);
        throw http.ClientException('redirect');
      });
      final get = FetchHttpTransport(newClient: () => client);
      await expectLater(
        get.get(Uri.parse('https://bit.ly/abc')),
        throwsA(
          isA<OnlineLookupException>().having(
            (e) => e.code,
            'code',
            'UNREACHABLE',
          ),
        ),
      );
    });

    test('RDAP : 404 → null, JSON lu', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        return calls == 1
            ? http.Response('', 404)
            : http.Response('{"events":[]}', 200);
      });
      final json = FetchJsonTransport(newClient: () => client);
      final uri = Uri.parse('https://rdap.verisign.com/com/v1/domain/x.com');
      expect(await json.get(uri), isNull);
      expect(await json.get(uri), {'events': <Object?>[]});
    });
  });
}
