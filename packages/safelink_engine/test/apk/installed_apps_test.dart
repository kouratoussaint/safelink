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
