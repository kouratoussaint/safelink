import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/update/update_offer.dart';

import '../helpers/fake_updates.dart';

Future<UpdateManifest> _fixture() async => UpdateManifest.parse(
  utf8.decode(
    await openSignedEnvelope(testManifestEnvelope(), publicKey: testUpdateKey),
  ),
);

void main() {
  group('annonce signée', () {
    test('lue après vérification de la signature', () async {
      final manifest = await _fixture();
      expect(manifest.channel, UpdateChannel.dev);
      expect(manifest.tag, 'dev-abc1234');
      expect(manifest.revision, 'abc1234');
      expect(manifest.commitTime, testManifestCommitTime);
      expect(manifest.apks.map((a) => a.abi), ['arm64-v8a', 'armeabi-v7a']);
      expect(manifest.apks.first.sha256, testArm64Sha256);
      expect(UpdateManifest.parse(manifest.toJson()).apks.last.size, 900);
    });

    test('refusée avec une autre clé', () async {
      await expectLater(
        openSignedEnvelope(testManifestEnvelope(), publicKey: dataPublicKey),
        throwsA(
          isA<DataUpdateException>().having(
            (e) => e.code,
            'code',
            'BAD_SIGNATURE',
          ),
        ),
      );
    });

    test('contenu incomplet ou douteux refusé', () {
      Map<String, Object?> base() => {
        'format': 1,
        'channel': 'dev',
        'tag': 'dev-abc1234',
        'revision': 'abc1234',
        'version': '0.0.1',
        'commit_time': 10,
        'apks': <Object>[
          <String, Object>{
            'abi': 'arm64-v8a',
            'name': 'SafeLink.apk',
            'size': 10,
            'sha256': 'a' * 64,
          },
        ],
      };
      expect(UpdateManifest.parse(jsonEncode(base())).tag, 'dev-abc1234');
      for (final change in <void Function(Map<String, Object?>)>[
        (d) => d['format'] = 2,
        (d) => d['channel'] = 'beta',
        (d) => d['tag'] = '../autre',
        (d) => d['revision'] = 'ABC',
        (d) => d['commit_time'] = 0,
        (d) => d['apks'] = <Object>[],
        (d) => (d['apks']! as List)[0] = {
          ...((d['apks']! as List)[0] as Map),
          'name': 'https://ailleurs.example/x.apk',
        },
        (d) => (d['apks']! as List)[0] = {
          ...((d['apks']! as List)[0] as Map),
          'sha256': 'zz',
        },
        (d) => (d['apks']! as List)[0] = {
          ...((d['apks']! as List)[0] as Map),
          'size': 0,
        },
      ]) {
        final doc = base();
        change(doc);
        expect(
          () => UpdateManifest.parse(jsonEncode(doc)),
          throwsFormatException,
          reason: jsonEncode(doc),
        );
      }
      expect(() => UpdateManifest.parse('[]'), throwsFormatException);
    });
  });

  group('version proposée', () {
    test(
      'plus récente, du même canal, pour l’architecture du téléphone',
      () async {
        final manifest = await _fixture();
        final offer = offerFor(manifest, olderDevBuild, ['arm64-v8a']);
        expect(offer?.apk?.abi, 'arm64-v8a');
        expect(
          offer?.apkUrl.toString(),
          'https://github.com/kouratoussaint/safelink/releases/download/'
          'dev-abc1234/SafeLink-0.0.1-dev-abc1234-arm64-v8a.apk',
        );
        // Téléphone 32 bits ; architecture inconnue : rien à télécharger.
        expect(
          offerFor(manifest, olderDevBuild, ['armeabi-v7a'])?.apk?.abi,
          'armeabi-v7a',
        );
        expect(offerFor(manifest, olderDevBuild, ['x86_64'])?.apk, isNull);
      },
    );

    test(
      'rien pour la même version, une plus récente ou un autre canal',
      () async {
        final manifest = await _fixture();
        const same = InstalledBuild(
          channel: UpdateChannel.dev,
          revision: 'abc1234',
          commitTime: testManifestCommitTime,
        );
        const newer = InstalledBuild(
          channel: UpdateChannel.dev,
          revision: '2222222',
          commitTime: testManifestCommitTime + 1,
        );
        const release = InstalledBuild(
          channel: UpdateChannel.release,
          revision: '1111111',
          commitTime: 1,
        );
        const local = InstalledBuild(
          channel: UpdateChannel.none,
          revision: '',
          commitTime: 0,
        );
        for (final build in [same, newer, release, local]) {
          expect(offerFor(manifest, build, ['arm64-v8a']), isNull);
        }
        expect(local.canUpdate, isFalse);
        expect(olderDevBuild.builtAt, isNotNull);
        expect(local.builtAt, isNull);
      },
    );

    test('versions publiées : numéro plus grand exigé', () {
      final manifest = UpdateManifest.parse(
        jsonEncode({
          'format': 1,
          'channel': 'release',
          'tag': 'v0.2.0',
          'revision': 'abcdef1',
          'version': '0.2.0',
          'commit_time': 200,
          'apks': [
            {
              'abi': 'arm64-v8a',
              'name': 'SafeLink-0.2.0-arm64-v8a.apk',
              'size': 10,
              'sha256': 'b' * 64,
            },
          ],
        }),
      );
      const build = InstalledBuild(
        channel: UpdateChannel.release,
        revision: '1234567',
        commitTime: 100,
      );
      expect(
        offerFor(manifest, build, ['arm64-v8a'], installedVersion: '0.1.0'),
        isNotNull,
      );
      expect(
        offerFor(manifest, build, ['arm64-v8a'], installedVersion: '0.2.0'),
        isNull,
      );
      expect(
        updateManifestUrl(UpdateChannel.release).path,
        endsWith('/releases/download/maj/safelink-maj.json'),
      );
      expect(
        updateManifestUrl(UpdateChannel.dev).path,
        endsWith('/releases/download/maj/safelink-maj-dev.json'),
      );
      expect(UpdateChannel.parse('dev'), UpdateChannel.dev);
      expect(UpdateChannel.parse(''), UpdateChannel.none);
      // Version du Play Store : jamais de mise à jour depuis l'appli
      // (ADR 0025).
      expect(UpdateChannel.parse('play'), UpdateChannel.play);
      const play = InstalledBuild(
        channel: UpdateChannel.play,
        revision: '1234567',
        commitTime: 100,
      );
      expect(play.canUpdate, isFalse);
      expect(play.fromPlayStore, isTrue);
      expect(build.fromPlayStore, isFalse);
    });

    test('comparaison des numéros de version', () {
      expect(compareVersions('0.2.0', '0.1.9'), greaterThan(0));
      expect(compareVersions('1.0.0', '1.0.0'), 0);
      expect(compareVersions('1.0.0+5', '1.0.0+2'), 0);
      expect(compareVersions('1.0.0', '1.0.0-beta'), greaterThan(0));
      expect(compareVersions('1.0.0-alpha', '1.0.0-beta'), lessThan(0));
      expect(compareVersions('1.0.0-beta.2', '1.0.0-beta.11'), lessThan(0));
      expect(compareVersions('1.0.0-beta', '1.0.0-beta.1'), lessThan(0));
      expect(compareVersions('1.0.0-1', '1.0.0-alpha'), lessThan(0));
      expect(compareVersions('1.2', '1.2.0'), 0);
    });
  });
}
