import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:safelink/features/apk/apk_check.dart';
import 'package:safelink/features/apk/apk_screen.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_apk.dart';

/// Réponse d'Android pour un APK lu.
Map<String, Object?> readApk({
  String packageName = 'com.exemple.appli',
  String label = 'Mon appli',
  Object? permissions = const <String>[],
  Map<String, Object?> extra = const {},
}) => {
  'status': 'ok',
  'packageName': packageName,
  'label': label,
  'fileName': 'mon-appli.apk',
  'versionName': '2.1',
  'targetSdk': 34,
  'permissions': permissions,
  'accessibility': false,
  'notifications': false,
  'deviceAdmin': false,
  'certificateSha256': 'AB:CD',
  'debugCertificate': false,
  'sizeBytes': 12897485,
  ...extra,
};

void main() {
  group('lecture de la réponse d’Android', () {
    test('appli lue : toute la description', () {
      final inspection = ApkInspection.fromPlatform(
        readApk(
          permissions: ['android.permission.READ_SMS', 42, null],
          extra: {
            'accessibility': true,
            'notifications': true,
            'deviceAdmin': true,
            'debugCertificate': true,
            'icon': Uint8List.fromList([1, 2, 3]),
          },
        ),
      );
      expect(inspection, isA<ApkInspected>());
      final ApkInspected(:facts, :icon) = inspection as ApkInspected;
      expect(facts.packageName, 'com.exemple.appli');
      expect(facts.label, 'Mon appli');
      expect(facts.fileName, 'mon-appli.apk');
      expect(inspection.fileName, 'mon-appli.apk');
      expect(facts.versionName, '2.1');
      expect(facts.targetSdk, 34);
      // Seules les chaînes sont des permissions.
      expect(facts.permissions, {'android.permission.READ_SMS'});
      expect(facts.accessibilityService, isTrue);
      expect(facts.notificationListener, isTrue);
      expect(facts.deviceAdmin, isTrue);
      expect(facts.debugCertificate, isTrue);
      expect(facts.certificateSha256, 'AB:CD');
      expect(facts.sizeBytes, 12897485);
      expect(icon, [1, 2, 3]);
    });

    test('champs absents, vides ou d’un autre type : ignorés', () {
      final inspection = ApkInspection.fromPlatform({
        'status': 'ok',
        'packageName': 'com.exemple.appli',
        'label': '   ',
        'versionName': 3,
        'targetSdk': '34',
        'permissions': 'READ_SMS',
        'accessibility': 'true',
        'icon': Uint8List(0),
      });
      final ApkInspected(:facts, :icon) = inspection as ApkInspected;
      expect(facts.label, isNull);
      expect(facts.fileName, isNull);
      expect(facts.versionName, isNull);
      expect(facts.targetSdk, isNull);
      expect(facts.permissions, isEmpty);
      expect(facts.accessibilityService, isFalse);
      expect(facts.sizeBytes, isNull);
      expect(icon, isNull);
    });

    test('sans identifiant : illisible', () {
      for (final package in [null, '', 7]) {
        final inspection = ApkInspection.fromPlatform({
          'status': 'ok',
          'packageName': package,
          'fileName': 'photo.apk',
        });
        expect(inspection, isA<ApkUnreadable>(), reason: '$package');
        expect(inspection.fileName, 'photo.apk');
      }
    });

    test('trop gros, illisible, réponse inattendue', () {
      expect(
        ApkInspection.fromPlatform({'status': 'tooLarge', 'fileName': 'a'}),
        isA<ApkTooLarge>().having((i) => i.fileName, 'fileName', 'a'),
      );
      for (final raw in [
        {'status': 'unreadable'},
        {'status': 'autre'},
        <String, Object?>{},
        null,
        'ok',
      ]) {
        expect(
          ApkInspection.fromPlatform(raw),
          isA<ApkUnreadable>(),
          reason: '$raw',
        );
      }
    });
  });

  group('canal Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(PlatformApk.name);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('sélecteur, puis lecture du fichier choisi', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'pick' => 'content://fichiers/1',
          'inspect' => readApk(),
          _ => null,
        };
      });
      final platform = PlatformApk();
      expect(await platform.pick(), 'content://fichiers/1');
      expect(
        await platform.inspect('content://fichiers/1'),
        isA<ApkInspected>(),
      );
      expect(calls.map((c) => c.method), ['pick', 'inspect']);
      expect(calls.last.arguments, {'uri': 'content://fichiers/1'});
    });

    test('erreur d’Android : rien de choisi, fichier illisible', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'boom'),
      );
      final platform = PlatformApk();
      expect(await platform.pick(), isNull);
      expect(await platform.inspect('content://x'), isA<ApkUnreadable>());
    });

    test('sans activité Android : rien de choisi, aucune erreur', () async {
      final platform = PlatformApk();
      expect(await platform.pick(), isNull);
      expect(await platform.inspect('content://x'), isA<ApkUnreadable>());
    });
  });

  group('vérification', () {
    ProviderContainer containerWith(FakeApkPlatform platform) {
      final container = ProviderContainer(
        overrides: [apkPlatformProvider.overrideWithValue(platform)],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('appli lue : jugée par le moteur, sur le téléphone', () async {
      const request = ApkCheckRequest('content://a');
      final platform = FakeApkPlatform(
        files: {
          'content://a': ApkInspection.fromPlatform(
            readApk(
              permissions: ['android.permission.READ_SMS'],
              extra: {'accessibility': true},
            ),
          ),
        },
      );
      final container = containerWith(platform);
      final outcome = await container.read(apkCheckProvider(request).future);
      expect(outcome.result?.verdict, ApkVerdict.highRiskApk);
      expect(outcome.result?.privacyImpact, PrivacyImpact.stayedOnDevice);
      expect(platform.inspected, ['content://a']);
    });

    test('fausse appli de marque, avec les marques reçues', () async {
      ApkCheckRequest request(String uri) => ApkCheckRequest(uri);
      final platform = FakeApkPlatform(
        files: {
          'content://faux': ApkInspection.fromPlatform(
            readApk(packageName: 'com.wave.bonus', label: 'Wave'),
          ),
          'content://nouveau': ApkInspection.fromPlatform(
            readApk(packageName: 'com.wave.agent', label: 'Wave'),
          ),
        },
      );
      // Marques embarquées : l'identifiant inconnu trahit la fausse appli.
      var container = containerWith(platform);
      var outcome = await container.read(
        apkCheckProvider(request('content://faux')).future,
      );
      expect(outcome.result?.verdict, ApkVerdict.highRiskApk);
      expect(
        outcome.result?.signals.map((s) => s.code),
        contains(ApkSignalCodes.fakeBrandApp),
      );
      // Marques reçues : une appli officielle publiée depuis est connue.
      final wave = BrandRegistry.embedded.byId('wave')!;
      final updated = Brand(
        id: wave.id,
        name: wave.name,
        category: wave.category,
        domains: wave.domains,
        keywords: wave.keywords,
        tokens: wave.tokens,
        sources: wave.sources,
        verifiedOn: wave.verifiedOn,
        androidApps: [...wave.androidApps, 'com.wave.agent'],
      );
      container = ProviderContainer(
        overrides: [
          apkPlatformProvider.overrideWithValue(platform),
          referenceBrandsProvider.overrideWithValue([
            for (final b in BrandRegistry.embedded.brands)
              if (b.id == 'wave') updated else b,
          ]),
        ],
      );
      addTearDown(container.dispose);
      outcome = await container.read(
        apkCheckProvider(request('content://nouveau')).future,
      );
      expect(outcome.result?.verdict, ApkVerdict.suspiciousApk);
      expect(
        outcome.result?.signals.map((s) => s.code),
        isNot(contains(ApkSignalCodes.fakeBrandApp)),
      );
    });

    test('illisible : verdict « non analysable »', () async {
      final container = containerWith(FakeApkPlatform());
      final outcome = await container.read(
        apkCheckProvider(const ApkCheckRequest('content://b')).future,
      );
      expect(outcome.inspection, isA<ApkUnreadable>());
      expect(outcome.result?.verdict, ApkVerdict.invalidApk);
    });

    test('trop gros : aucun verdict inventé', () async {
      final container = containerWith(
        FakeApkPlatform(files: {'content://c': const ApkTooLarge()}),
      );
      final outcome = await container.read(
        apkCheckProvider(const ApkCheckRequest('content://c')).future,
      );
      expect(outcome.result, isNull);
    });

    test('l’adresse n’apparaît jamais dans les journaux', () {
      const request = ApkCheckRequest('content://secret/photo.apk');
      expect(request.toString(), isNot(contains('secret')));
      expect(request, const ApkCheckRequest('content://secret/photo.apk'));
      expect(request.hashCode, 'content://secret/photo.apk'.hashCode);
      expect(request, isNot(const ApkCheckRequest('content://autre')));
    });
  });

  group('présentation', () {
    final l10n = lookupAppLocalizations(const Locale('fr'));

    test('chaque indice et chaque geste a son pictogramme', () {
      for (final code in ApkSignalCodes.all) {
        expect(signalPictogram(code, l10n), isNotNull, reason: code);
      }
      for (final code in ApkActionCodes.all) {
        expect(actionPictogram(code, l10n), isNotNull, reason: code);
      }
      expect(
        actionPictogram(ApkActionCodes.doNotInstall, l10n)?.forbid,
        isTrue,
      );
    });

    test('taille en mégaoctets, à la française', () {
      expect(apkMegabytes(12897485), '12,3');
      expect(apkMegabytes(0), '0,0');
    });

    test('détails techniques : permissions courtes, champs illisibles', () {
      final rows = apkDetailRows(
        const ApkFacts(
          packageName: 'com.exemple.appli',
          permissions: {
            'android.permission.READ_SMS',
            'com.exemple.android.permission.C2D',
          },
        ),
        l10n,
      );
      final values = {for (final r in rows) r.label: r.value};
      expect(values[l10n.apkDetailPackage], 'com.exemple.appli');
      expect(values[l10n.apkDetailVersion], l10n.apkDetailUnknown);
      expect(values[l10n.apkDetailTarget], l10n.apkDetailUnknown);
      expect(values[l10n.apkDetailSize], l10n.apkDetailUnknown);
      expect(values[l10n.apkDetailCertificate], l10n.apkDetailUnknown);
      // Phrase simple et nom Android ; une autorisation inconnue reste
      // entière.
      expect(
        values[l10n.apkDetailPermissions],
        'Lire vos SMS, donc vos codes (READ_SMS)\n'
        'com.exemple.android.permission.C2D',
      );
      final none = apkDetailRows(
        const ApkFacts(packageName: 'a', sizeBytes: 1048576, targetSdk: 22),
        l10n,
      );
      final noneValues = {for (final r in none) r.label: r.value};
      expect(noneValues[l10n.apkDetailPermissions], l10n.apkDetailNone);
      expect(noneValues[l10n.apkDetailSize], '1,0\u00a0Mo');
      expect(noneValues[l10n.apkDetailTarget], '22');
    });
  });
}
