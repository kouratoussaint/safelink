import 'package:safelink_engine/safelink_engine.dart';
import 'package:test/test.dart';

void main() {
  final analyzer = InstalledAppAnalyzer();
  final now = DateTime.utc(2026, 12, 3, 12);

  InstalledAppResult check(InstalledAppFacts app) =>
      analyzer.analyze(app, now: now);
  List<String> codes(InstalledAppResult r) => [
    for (final s in r.signals) s.code,
  ];

  const play = 'com.android.vending';
  const sms = {'android.permission.READ_SMS', 'android.permission.RECEIVE_SMS'};

  group('origine', () {
    test('Google Play, Palm Store, fichier', () {
      expect(
        const InstalledAppFacts(packageName: 'a', installer: play).source,
        InstallSource.playStore,
      );
      const palm = InstalledAppFacts(
        packageName: 'a',
        installer: 'com.transsnet.store',
      );
      expect(palm.source, InstallSource.otherStore);
      expect(palm.storeName, 'Palm Store');
      expect(
        const InstalledAppFacts(
          packageName: 'a',
          installer: 'com.google.android.packageinstaller',
        ).source,
        InstallSource.outsideStore,
      );
      expect(
        const InstalledAppFacts(packageName: 'a').source,
        InstallSource.outsideStore,
      );
    });
  });

  group('verdicts', () {
    test('appli du Play Store sans pouvoir actif : rien de suspect', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'net.lefaso.app',
          label: 'Lefaso.net',
          installer: play,
          requestedPermissions: {'android.permission.INTERNET'},
        ),
      );
      expect(r.verdict, InstalledAppVerdict.nothingFound);
      expect(r.signals, isEmpty);
    });

    test('appli officielle Wave du Play Store : rien de suspect', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.wave.personal',
          label: 'Wave',
          installer: play,
        ),
      );
      expect(r.verdict, InstalledAppVerdict.nothingFound);
      expect(r.brand?.name, 'Wave');
    });

    test('fichier sans pouvoir : à vérifier, avec l’appli qui l’a '
        'installé', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.example.film',
          label: 'Films gratuits',
          initiator: 'cn.xender',
          initiatorLabel: 'Xender',
        ),
      );
      expect(r.verdict, InstalledAppVerdict.toCheck);
      expect(codes(r), [InstalledAppSignalCodes.outsideStore]);
      expect(r.signals.single.reason, contains('via Xender'));
    });

    test('fausse appli de film qui lit les SMS et contrôle l’écran : '
        'dangereuse', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.movie.box.free',
          label: 'Movie Box',
          grantedPermissions: sms,
          requestedPermissions: {
            ...sms,
            'android.permission.SYSTEM_ALERT_WINDOW',
          },
          accessibilityEnabled: true,
        ),
      );
      expect(r.verdict, InstalledAppVerdict.dangerous);
      expect(codes(r).first, InstalledAppSignalCodes.stealerActive);
      expect(codes(r), contains(InstalledAppSignalCodes.accessibilityOn));
      expect(codes(r).last, InstalledAppSignalCodes.outsideStore);
    });

    test('faux « Google Play Service » installé par fichier : dangereuse', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.update.services.play',
          label: 'Google Play Service',
        ),
      );
      expect(r.verdict, InstalledAppVerdict.dangerous);
      expect(codes(r).first, InstalledAppSignalCodes.fakeBrand);
    });

    test('faux Wave venu d’un magasin : seulement à vérifier', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.wave.astuces',
          label: 'Wave',
          installer: play,
        ),
      );
      expect(codes(r), [InstalledAppSignalCodes.fakeBrand]);
      expect(r.verdict, InstalledAppVerdict.toCheck);
    });

    group('signature comparée à l’appli officielle', () {
      test('relevés du téléphone du porteur : Max it, Moov, MyMOOV, Coris', () {
        for (final (package, sha) in [
          (
            'com.orange.myorange.ocm',
            'b67affcda89e3193b1595036d7c6cdbe22be5ca24c9f6cf93fc6b48f91d7310d',
          ),
          (
            'bf.moovmoney.hwmm',
            '64b32cfb77a81cd70d3b7237d1038899e66f9d7e242ff7f19537595a31a6d320',
          ),
          (
            'com.mobiblanc.myonatel',
            'd6388837e2b0487b2c878946e9ffa275a0fbebf914520b6821515637976891e9',
          ),
          (
            'com.m2i.corismoney',
            'a6a8c183b3f2e46ebf5b1019c25a63dfad9452a463b109fab7df061c7633653a',
          ),
        ]) {
          final r = check(
            InstalledAppFacts(packageName: package, certificateSha256: sha),
          );
          expect(r.signals.map((s) => s.code), [
            InstalledAppSignalCodes.outsideStore,
          ], reason: package);
        }
      });

      const wave =
          'd9657fa65681441c67a97bd5d19b4e91f0ed1e7a80e483f176c1f54d10611339';
      const other =
          '0000000000000000000000000000000000000000000000000000000000000001';

      test('Wave par fichier, signée par quelqu’un d’autre : dangereuse', () {
        final r = check(
          const InstalledAppFacts(
            packageName: 'com.wave.personal',
            label: 'Wave',
            certificateSha256: other,
          ),
        );
        final signal = r.signals.firstWhere(
          (s) => s.code == InstalledAppSignalCodes.fakeBrand,
        );
        expect(signal.severity, Severity.high);
        expect(signal.reason, contains('n’est pas signée par Wave'));
        expect(
          codes(r),
          isNot(contains(InstalledAppSignalCodes.officialOutsideStore)),
        );
        expect(r.verdict, InstalledAppVerdict.dangerous);
      });

      test('Wave par fichier, vraie signature : seulement hors magasin', () {
        final r = check(
          const InstalledAppFacts(
            packageName: 'com.wave.personal',
            label: 'Wave',
            certificateSha256: wave,
          ),
        );
        expect(codes(r), [InstalledAppSignalCodes.outsideStore]);
      });

      test('ancienne clé reconnue après une rotation', () {
        final r = check(
          const InstalledAppFacts(
            packageName: 'com.wave.personal',
            label: 'Wave',
            certificateSha256: other,
            previousCertificatesSha256: {wave},
          ),
        );
        expect(codes(r), [InstalledAppSignalCodes.outsideStore]);
      });

      test('depuis Google Play, une signature inattendue ne donne pas '
          'l’alerte', () {
        final r = check(
          const InstalledAppFacts(
            packageName: 'com.wave.personal',
            label: 'Wave',
            installer: play,
            certificateSha256: other,
          ),
        );
        expect(r.verdict, InstalledAppVerdict.nothingFound);
      });

      test('autre magasin, signature différente : suspecte', () {
        final r = check(
          const InstalledAppFacts(
            packageName: 'com.wave.personal',
            label: 'Wave',
            installer: 'com.transsnet.store',
            certificateSha256: other,
          ),
        );
        final signal = r.signals.firstWhere(
          (s) => s.code == InstalledAppSignalCodes.fakeBrand,
        );
        expect(signal.severity, Severity.medium);
      });

      test('signature inconnue de SafeLink : comme avant', () {
        final r = check(
          const InstalledAppFacts(
            packageName: 'com.wave.business',
            label: 'Wave Business',
            certificateSha256: other,
          ),
        );
        expect(codes(r), [
          InstalledAppSignalCodes.officialOutsideStore,
          InstalledAppSignalCodes.outsideStore,
        ]);
      });
    });

    test('identifiant officiel Orange Max it installé par fichier : '
        'suspecte', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.orange.myorange.ocm',
          label: 'Orange Max it',
        ),
      );
      expect(codes(r), [
        InstalledAppSignalCodes.officialOutsideStore,
        InstalledAppSignalCodes.outsideStore,
      ]);
      expect(r.verdict, InstalledAppVerdict.suspicious);
    });

    test('clavier du Play Store avec accessibilité : à vérifier, pas '
        'dangereux', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.example.keyboard',
          label: 'Clavier',
          installer: play,
          accessibilityEnabled: true,
        ),
      );
      expect(codes(r), [InstalledAppSignalCodes.accessibilityOn]);
      expect(r.verdict, InstalledAppVerdict.toCheck);
    });

    test('appli de SMS du Play Store : lecture des SMS sans alerte', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.example.sms',
          label: 'Messages',
          installer: play,
          grantedPermissions: sms,
        ),
      );
      expect(codes(r), [InstalledAppSignalCodes.smsGranted]);
      expect(r.verdict, InstalledAppVerdict.nothingFound);
    });

    test('administrateur installé par fichier : dangereuse', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.example.lock',
          label: 'Sécurité',
          deviceAdminActive: true,
        ),
      );
      expect(r.verdict, InstalledAppVerdict.dangerous);
      expect(codes(r).first, InstalledAppSignalCodes.deviceAdminOn);
    });

    test('permission demandée mais refusée : rien de compté', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.example.app',
          label: 'Lampe',
          requestedPermissions: sms,
        ),
      );
      expect(codes(r), [InstalledAppSignalCodes.outsideStore]);
    });
  });

  group('SafeLink lui-même', () {
    const devCert =
        '8127fb60c75d11dda39c5b8c10419c3f6e8f34a53d5936f56c6db4fb99c47553';

    test('signature de FasoSoft : appli officielle, rien de suspect', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.fasosoft.safelink',
          label: 'SafeLink',
          certificateSha256: devCert,
          requestedPermissions: {
            'android.permission.REQUEST_INSTALL_PACKAGES',
            'android.permission.SYSTEM_ALERT_WINDOW',
          },
        ),
      );
      expect(r.verdict, InstalledAppVerdict.nothingFound);
      expect(codes(r), [InstalledAppSignalCodes.safeLinkOfficial]);
    });

    test('identifiant de SafeLink, autre signature, hors magasin : copie', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.fasosoft.safelink',
          label: 'SafeLink',
          certificateSha256: 'ab',
        ),
      );
      expect(r.verdict, InstalledAppVerdict.dangerous);
      expect(codes(r).first, InstalledAppSignalCodes.fakeSafeLink);
    });

    test('version du Play Store, signée par Google : pas une copie', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.fasosoft.safelink',
          label: 'SafeLink',
          installer: play,
          certificateSha256: 'cd',
        ),
      );
      expect(codes(r), isNot(contains(InstalledAppSignalCodes.fakeSafeLink)));
      expect(r.verdict, InstalledAppVerdict.nothingFound);
    });

    test('nom de SafeLink, autre identifiant : fausse appli', () {
      final r = check(
        const InstalledAppFacts(
          packageName: 'com.mise.a.jour',
          label: 'SafeLink',
        ),
      );
      expect(r.verdict, InstalledAppVerdict.dangerous);
      expect(codes(r).first, InstalledAppSignalCodes.fakeSafeLink);
    });
  });

  test('rapport : les plus graves d’abord, puis par nom', () {
    final report = analyzer.report(
      const [
        InstalledAppFacts(packageName: 'b', label: 'Banane', installer: play),
        InstalledAppFacts(packageName: 'z', label: 'Zèbre'),
        InstalledAppFacts(packageName: 'a', label: 'Avion', installer: play),
        InstalledAppFacts(
          packageName: 'x',
          label: 'Wave',
          deviceAdminActive: true,
        ),
      ],
      systemAppsSkipped: 80,
      scannedAt: now,
    );
    expect(
      [for (final r in report.results) r.facts.packageName],
      ['x', 'z', 'a', 'b'],
    );
    expect(report.worst, InstalledAppVerdict.dangerous);
    expect(report.withVerdict(InstalledAppVerdict.nothingFound), hasLength(2));
    expect(report.systemAppsSkipped, 80);
  });

  test('chaque indice a un code stable', () {
    for (final code in InstalledAppSignalCodes.all) {
      expect(code, matches(stableCodePattern));
    }
  });
}
