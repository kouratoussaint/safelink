import 'dart:io';

import 'package:safelink_engine/safelink_engine.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 10);
  final context = AnalysisContext(clock: () => now);
  final analyzer = ApkAnalyzer();

  ApkAnalysisResult analyze(ApkFacts? facts) =>
      analyzer.analyze(facts, context);

  List<String> codes(ApkAnalysisResult r) => [
    for (final s in r.signals) s.code,
  ];

  const plain = ApkFacts(
    packageName: 'org.exemple.calculatrice',
    label: 'Calculatrice',
    fileName: 'calculatrice.apk',
    targetSdk: 34,
    permissions: {'android.permission.INTERNET'},
  );

  ApkFacts withPermissions(Set<String> permissions, {String? label}) =>
      ApkFacts(
        packageName: 'org.exemple.appli',
        label: label ?? 'Appli',
        targetSdk: 34,
        permissions: permissions,
      );

  group('verdicts', () {
    test('fichier illisible', () {
      final r = analyze(null);
      expect(r.verdict, ApkVerdict.invalidApk);
      expect(r.level, RiskLevel.notAnalyzable);
      expect(r.signals, isEmpty);
      expect(r.facts, isNull);
      expect(r.limitations.single.code, ApkLimitationCodes.unreadable);
      expect(r.recommendedActions.single.code, ApkActionCodes.deleteFile);
      expect(r.contentType, ContentType.apk);
    });

    test('sans pouvoir dangereux : prudence, jamais « sûr »', () {
      final r = analyze(plain);
      expect(r.verdict, ApkVerdict.cautionApk);
      expect(r.level, RiskLevel.uncertain);
      expect(codes(r), [ApkSignalCodes.notFromStore]);
      expect(r.capabilities, isEmpty);
      expect(r.processing, Processing.localOnly);
      expect(r.privacyImpact, PrivacyImpact.stayedOnDevice);
      expect(r.rulesVersion, 'apk-1.2.0');
      expect(
        [for (final a in r.recommendedActions) a.code],
        [ApkActionCodes.deleteFile, ApkActionCodes.useStore],
      );
      expect(
        [for (final l in r.limitations) l.code],
        [
          ApkLimitationCodes.declaredOnly,
          ApkLimitationCodes.noOfficialSignature,
        ],
      );
    });

    test('pouvoir moyen : suspecte', () {
      final r = analyze(
        withPermissions({'android.permission.SYSTEM_ALERT_WINDOW'}),
      );
      expect(r.verdict, ApkVerdict.suspiciousApk);
      expect(r.capabilities, [ApkSignalCodes.overlay]);
      expect(
        [for (final a in r.recommendedActions) a.code],
        [
          ApkActionCodes.doNotInstall,
          ApkActionCodes.deleteFile,
          ApkActionCodes.useStore,
        ],
      );
    });

    test('pouvoir fort : dangereuse, gestes complets', () {
      final r = analyze(withPermissions({'android.permission.RECEIVE_SMS'}));
      expect(r.verdict, ApkVerdict.highRiskApk);
      expect(r.level, RiskLevel.danger);
      expect(r.confidence, Confidence.high);
      expect(
        [for (final a in r.recommendedActions) a.code],
        [
          ApkActionCodes.doNotInstall,
          ApkActionCodes.deleteFile,
          ApkActionCodes.useStore,
          ApkActionCodes.ifInstalled,
          ApkActionCodes.warnSender,
        ],
      );
    });
  });

  group('pouvoirs', () {
    final cases = <String, (Set<String>, ApkFacts?, String, Severity)>{
      'lecture des SMS': (
        {'android.permission.READ_SMS'},
        null,
        ApkSignalCodes.readsSms,
        Severity.high,
      ),
      'envoi de SMS': (
        {'android.permission.SEND_SMS'},
        null,
        ApkSignalCodes.sendsSms,
        Severity.medium,
      ),
      'appels et codes USSD': (
        {'android.permission.CALL_PHONE'},
        null,
        ApkSignalCodes.calls,
        Severity.medium,
      ),
      'installation d’applis': (
        {'android.permission.REQUEST_INSTALL_PACKAGES'},
        null,
        ApkSignalCodes.installsApps,
        Severity.medium,
      ),
      'contacts': (
        {'android.permission.READ_CONTACTS'},
        null,
        ApkSignalCodes.contacts,
        Severity.low,
      ),
      'accessibilité': (
        {},
        const ApkFacts(
          packageName: 'a.b',
          targetSdk: 34,
          accessibilityService: true,
        ),
        ApkSignalCodes.accessibility,
        Severity.high,
      ),
      'notifications': (
        {},
        const ApkFacts(
          packageName: 'a.b',
          targetSdk: 34,
          notificationListener: true,
        ),
        ApkSignalCodes.notifications,
        Severity.medium,
      ),
      'administrateur': (
        {},
        const ApkFacts(packageName: 'a.b', targetSdk: 34, deviceAdmin: true),
        ApkSignalCodes.deviceAdmin,
        Severity.high,
      ),
      'clé de débogage': (
        {},
        const ApkFacts(
          packageName: 'a.b',
          targetSdk: 34,
          debugCertificate: true,
        ),
        ApkSignalCodes.debugSigned,
        Severity.medium,
      ),
      'Android très ancien': (
        {},
        const ApkFacts(packageName: 'a.b', targetSdk: 22),
        ApkSignalCodes.oldTarget,
        Severity.medium,
      ),
    };
    for (final MapEntry(key: name, value: (perms, facts, code, severity))
        in cases.entries) {
      test(name, () {
        final r = analyze(facts ?? withPermissions(perms));
        final signal = r.signals.firstWhere((s) => s.code == code);
        expect(signal.severity, severity);
        expect(signal.source, SignalSource.apkInspection);
        expect(signal.reason, isNotEmpty);
        expect(signal.detectedAt, now);
        expect(r.signals.last.code, ApkSignalCodes.notFromStore);
      });
    }

    test('version d’Android visée inconnue ou récente : pas d’indice', () {
      for (final target in [null, 23, 36]) {
        final r = analyze(ApkFacts(packageName: 'a.b', targetSdk: target));
        expect(codes(r), isNot(contains(ApkSignalCodes.oldTarget)));
      }
    });

    test('ordre d’affichage des pouvoirs', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'a.b',
          targetSdk: 34,
          accessibilityService: true,
          notificationListener: true,
          deviceAdmin: true,
          permissions: {
            'android.permission.READ_CONTACTS',
            'android.permission.SEND_SMS',
            'android.permission.REQUEST_INSTALL_PACKAGES',
            'android.permission.CALL_PHONE',
            'android.permission.SYSTEM_ALERT_WINDOW',
            'android.permission.RECEIVE_SMS',
          },
        ),
      );
      expect(r.capabilities, ApkSignalCodes.capabilities);
    });
  });

  group('combinaison des voleurs d’argent mobile', () {
    test('SMS + accessibilité', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'a.b',
          targetSdk: 34,
          accessibilityService: true,
          permissions: {'android.permission.RECEIVE_SMS'},
        ),
      );
      expect(r.capabilities.first, ApkSignalCodes.stealerPattern);
      expect(r.verdict, ApkVerdict.highRiskApk);
    });

    test('notifications + fenêtres par-dessus', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'a.b',
          targetSdk: 34,
          notificationListener: true,
          permissions: {'android.permission.SYSTEM_ALERT_WINDOW'},
        ),
      );
      expect(r.capabilities, [
        ApkSignalCodes.stealerPattern,
        ApkSignalCodes.notifications,
        ApkSignalCodes.overlay,
      ]);
      expect(r.verdict, ApkVerdict.highRiskApk);
    });

    test('un seul côté : pas de combinaison', () {
      for (final facts in [
        const ApkFacts(
          packageName: 'a.b',
          targetSdk: 34,
          notificationListener: true,
        ),
        withPermissions({'android.permission.SYSTEM_ALERT_WINDOW'}),
      ]) {
        expect(
          codes(analyze(facts)),
          isNot(contains(ApkSignalCodes.stealerPattern)),
        );
      }
    });
  });

  group('marques', () {
    test('nom d’une marque : suspecte, marque nommée', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'com.bonus.gratuit',
          label: 'Ecobank Bonus',
          targetSdk: 34,
        ),
      );
      expect(r.verdict, ApkVerdict.suspiciousApk);
      expect(r.brand?.id, 'ecobank');
      final signal = r.signals.firstWhere(
        (s) => s.code == ApkSignalCodes.brandName,
      );
      expect(signal.evidence, 'Ecobank');
      expect(signal.confidence, Confidence.medium);
      expect(signal.reason, contains('appli Ecobank'));
      // Une marque n'est pas un pouvoir.
      expect(r.capabilities, isEmpty);
    });

    test('marque + pouvoir moyen : dangereuse', () {
      final r = analyze(
        withPermissions({
          'android.permission.CALL_PHONE',
        }, label: 'WhatsApp Gold'),
      );
      expect(r.brand?.id, 'whatsapp');
      expect(r.verdict, ApkVerdict.highRiskApk);
    });

    test('nom de fichier, à défaut du nom de l’appli', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'x.y',
          label: 'Bonus',
          fileName: 'OrangeMoney_bonus_2026.apk',
          targetSdk: 34,
        ),
      );
      expect(r.brand?.id, 'orange');
    });

    test('nom de l’appli prioritaire sur le fichier', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'x.y',
          label: 'Telegram',
          fileName: 'whatsapp.apk',
          targetSdk: 34,
        ),
      );
      expect(r.brand?.id, 'telegram');
    });

    group('fausse appli d’une marque aux applis connues', () {
      ApkFacts named(String label, String packageName) =>
          ApkFacts(packageName: packageName, label: label, targetSdk: 34);

      test('nom de la marque, autre identifiant : dangereuse', () {
        for (final (label, packageName, brand) in [
          ('WhatsApp Gold', 'com.gold.wa', 'whatsapp'),
          ('GBWhatsApp', 'com.gbwa.app', 'whatsapp'),
          ('Wave', 'com.wave.bonus', 'wave'),
          ('Wave - Transfert d’Argent', 'bf.wave.app', 'wave'),
          ('WAVE Mise à jour 2026', 'com.maj.wave', 'wave'),
          ('Facebook Lite', 'com.fb.lite', 'facebook'),
          ('Telegram Premium', 'org.telegram.premium', 'telegram'),
          ('Orange Money', 'com.orange.money.bonus', 'orange'),
          ('Orange Money Bonus Gratuit', 'com.bonus.gratuit', 'orange'),
          ('Moov Money', 'bf.moov.bonus', 'moov_africa'),
          ('Coris Money V2', 'com.coris.money', 'coris_bank'),
          // Déguisement relevé par la BCLCC le 02/12/2026.
          ('Google Play Service', 'com.android.play.update', 'google'),
          ('Google Play Services', 'com.google.services.sys', 'google'),
          // « ρ » grec à la place du « p ».
          ('WhatsAρp', 'com.wa', 'whatsapp'),
        ]) {
          final r = analyze(named(label, packageName));
          expect(r.verdict, ApkVerdict.highRiskApk, reason: label);
          expect(r.brand?.id, brand, reason: label);
          final signal = r.signals.firstWhere(
            (s) => s.code == ApkSignalCodes.fakeBrandApp,
          );
          expect(signal.severity, Severity.high);
          expect(signal.confidence, Confidence.high);
          expect(signal.evidence, packageName);
          expect(signal.reason, contains(packageName));
          expect(codes(r), isNot(contains(ApkSignalCodes.brandName)));
          // Une fausse appli n'est pas un pouvoir.
          expect(r.capabilities, isEmpty);
        }
      });

      test('identifiant officiel : suspecte, rien n’est prouvé', () {
        for (final (label, packageName) in [
          ('WhatsApp', 'com.whatsapp'),
          ('WhatsApp Business', 'com.whatsapp.w4b'),
          ('Wave', 'com.wave.personal'),
          ('Wave Business', 'com.wave.business'),
          // Version du site de Telegram : variante de l'appli officielle.
          ('Telegram', 'org.telegram.messenger.web'),
          ('Orange Max it', 'com.orange.myorange.ocm'),
          ('MOOV MONEY BF', 'bf.moovmoney.hwmm'),
          ('Coris Money V2', 'com.m2i.corismoney'),
          ('Google Play services', 'com.google.android.gms'),
          ('Google', 'com.google.android.googlequicksearchbox'),
        ]) {
          final r = analyze(named(label, packageName));
          expect(r.verdict, ApkVerdict.suspiciousApk, reason: label);
          expect(codes(r), isNot(contains(ApkSignalCodes.fakeBrandApp)));
          final signal = r.signals.firstWhere(
            (s) => s.code == ApkSignalCodes.brandName,
          );
          expect(signal.reason, contains('n’importe qui peut le recopier'));
          expect(signal.reason, contains(packageName));
        }
      });

      test('identifiant officiel et signature connue', () {
        const whatsapp =
            '3987d043d10aefaf5a8710b3671418fe57e0e19b653c9df82558feb5ffce5d44';
        const other =
            'ab'
            'abababababababababababababababababababababababababab'
            'ababababab';
        final copy = analyze(
          const ApkFacts(
            packageName: 'com.whatsapp',
            label: 'WhatsApp',
            certificateSha256: other,
          ),
        );
        final fake = copy.signals.firstWhere(
          (s) => s.code == ApkSignalCodes.fakeBrandApp,
        );
        expect(fake.severity, Severity.high);
        expect(fake.reason, contains('n’est pas signé par WhatsApp'));
        expect(copy.verdict, ApkVerdict.highRiskApk);

        final genuine = analyze(
          const ApkFacts(
            packageName: 'com.whatsapp',
            label: 'WhatsApp',
            certificateSha256: whatsapp,
          ),
        );
        final brand = genuine.signals.firstWhere(
          (s) => s.code == ApkSignalCodes.brandName,
        );
        expect(brand.severity, Severity.low);
        expect(brand.reason, contains('Signé comme l’appli officielle'));
        expect(
          genuine.signals.map((s) => s.code),
          isNot(contains(ApkSignalCodes.fakeBrandApp)),
        );
      });

      test('Wave a changé de clé : l’ancienne et la nouvelle sont '
          'reconnues', () {
        for (final sha in [
          'd85ddd0752685c4205b6bedf035f62f8cc93025a44d1af982cfd6da85fd3ce26',
          'd9657fa65681441c67a97bd5d19b4e91f0ed1e7a80e483f176c1f54d10611339',
        ]) {
          final r = analyze(
            ApkFacts(
              packageName: 'com.wave.personal',
              label: 'Wave',
              certificateSha256: sha,
            ),
          );
          expect(
            r.signals.map((s) => s.code),
            isNot(contains(ApkSignalCodes.fakeBrandApp)),
            reason: sha,
          );
        }
      });

      test('appli pour la marque, ou marque sans applis connues', () {
        for (final facts in [
          named('Statuts pour WhatsApp', 'com.status.saver'),
          named('Wave Agent', 'com.agent.inconnu'),
          named('Telegram X', 'org.thunderdog.challegram'),
          // Applis d'un autre pays ou d'un autre usage : un mot de plus.
          named('Orange Max it', 'com.orange.faux'),
          named('Moov Money TG', 'com.tlc.moovmoney.tg'),
          named('Moov Money Agent', 'bf.moov.agent'),
          named('Google Play Store', 'com.android.vending'),
          named('Google Maps', 'com.google.android.apps.maps'),
          // Marque sans applis connues.
          named('Ecobank Mobile', 'com.ecobank.faux'),
          // Marque citée par le seul nom du fichier, souvent changé.
          const ApkFacts(
            packageName: 'x.y',
            label: 'Bonus',
            fileName: 'WhatsApp.apk',
            targetSdk: 34,
          ),
        ]) {
          final r = analyze(facts);
          expect(r.verdict, ApkVerdict.suspiciousApk, reason: facts.label);
          expect(codes(r), contains(ApkSignalCodes.brandName));
          expect(codes(r), isNot(contains(ApkSignalCodes.fakeBrandApp)));
        }
      });
    });

    test('noms vides ou sans marque', () {
      for (final facts in [
        const ApkFacts(packageName: 'x.y', label: '  ', fileName: ''),
        plain,
      ]) {
        expect(analyze(facts).brand, isNull);
      }
    });
  });

  test('codes : uniques, tous listés, tous émis par l’analyseur', () {
    expect(ApkSignalCodes.all.toSet(), hasLength(ApkSignalCodes.all.length));
    expect(ApkActionCodes.all.toSet(), hasLength(ApkActionCodes.all.length));
    // Le pire des cas émet chaque indice et chaque geste.
    final worst = analyze(
      const ApkFacts(
        packageName: 'com.ecobank.update',
        label: 'Ecobank Mobile',
        targetSdk: 22,
        debugCertificate: true,
        accessibilityService: true,
        notificationListener: true,
        deviceAdmin: true,
        permissions: {
          'android.permission.READ_SMS',
          'android.permission.SEND_SMS',
          'android.permission.SYSTEM_ALERT_WINDOW',
          'android.permission.REQUEST_INSTALL_PACKAGES',
          'android.permission.CALL_PHONE',
          'android.permission.READ_CONTACTS',
        },
      ),
    );
    // Une seule des deux remarques sur le nom : la fausse appli est
    // vérifiée plus haut.
    expect(
      codes(worst).toSet(),
      ApkSignalCodes.all.toSet().difference({
        ApkSignalCodes.fakeBrandApp,
        ApkSignalCodes.fakeSafeLink,
        ApkSignalCodes.safeLinkOfficial,
      }),
    );
    expect({
      for (final a in worst.recommendedActions) a.code,
    }, ApkActionCodes.all.toSet().difference({ApkActionCodes.keepSafeLink}));
  });

  group('SafeLink lui-même', () {
    const devCert =
        '8127fb60c75d11dda39c5b8c10419c3f6e8f34a53d5936f56c6db4fb99c47553';
    const permissions = {
      'android.permission.INTERNET',
      'android.permission.SYSTEM_ALERT_WINDOW',
      'android.permission.REQUEST_INSTALL_PACKAGES',
      'android.permission.QUERY_ALL_PACKAGES',
    };

    test('signature de FasoSoft : appli officielle, en vert', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'com.fasosoft.safelink',
          label: 'SafeLink',
          fileName: 'SafeLink-0.1.0-dev-2cce5fb-arm64-v8a.apk',
          targetSdk: 36,
          permissions: permissions,
          certificateSha256: devCert,
        ),
      );
      expect(r.verdict, ApkVerdict.officialSafeLinkApk);
      expect(r.level, RiskLevel.nothingObvious);
      expect(codes(r), [ApkSignalCodes.safeLinkOfficial]);
      expect(r.signals.single.severity, Severity.info);
      expect(
        [for (final a in r.recommendedActions) a.code],
        [ApkActionCodes.keepSafeLink],
      );
      expect(r.facts?.packageName, 'com.fasosoft.safelink');
    });

    test('la clé de développement contrôlée par la CI est reconnue', () {
      final file = File('../../tools/dev-signing-cert.sha256');
      expect(
        SafeLinkApp.certificatesSha256,
        contains(file.readAsStringSync().trim().toLowerCase()),
      );
    });

    test('version du Play Store (signée par Google Play) reconnue', () {
      expect(
        SafeLinkApp.certificatesSha256,
        contains(
          '72:1C:A7:81:20:9F:56:EE:55:00:9D:2B:4A:70:FA:01:63:DE:F8:E9:4E:82:'
                  '3B:29:AB:20:E6:E1:7D:B5:B4:5A'
              .replaceAll(':', '')
              .toLowerCase(),
        ),
      );
      final r = analyze(
        ApkFacts(
          packageName: 'com.fasosoft.safelink',
          label: 'SafeLink',
          certificateSha256: SafeLinkApp.certificatesSha256.last,
        ),
      );
      expect(r.verdict, ApkVerdict.officialSafeLinkApk);
    });

    test(
      "SafeLink Dév (appli d'essai) reconnue avec la clé de développement",
      () {
        final r = analyze(
          const ApkFacts(
            packageName: SafeLinkApp.devPackageName,
            label: 'SafeLink Dév',
            certificateSha256: SafeLinkApp.devCertificateSha256,
          ),
        );
        expect(r.verdict, ApkVerdict.officialSafeLinkApk);
        expect(codes(r), isNot(contains(ApkSignalCodes.fakeSafeLink)));
      },
    );

    test('SafeLink Dév signée par une autre clé : copie', () {
      final other = analyze(
        ApkFacts(
          packageName: SafeLinkApp.devPackageName,
          label: 'SafeLink Dév',
          // La clé du Play Store ne vaut pas pour l'appli d'essai.
          certificateSha256: SafeLinkApp.certificatesSha256.last,
        ),
      );
      expect(other.verdict, isNot(ApkVerdict.officialSafeLinkApk));
      expect(codes(other), contains(ApkSignalCodes.fakeSafeLink));
    });

    test('empreinte en majuscules reconnue', () {
      final r = analyze(
        ApkFacts(
          packageName: 'com.fasosoft.safelink',
          certificateSha256: devCert.toUpperCase(),
        ),
      );
      expect(r.verdict, ApkVerdict.officialSafeLinkApk);
    });

    test('identifiant de SafeLink, autre signature : fausse copie', () {
      final r = analyze(
        const ApkFacts(
          packageName: 'com.fasosoft.safelink',
          label: 'SafeLink',
          permissions: permissions,
          certificateSha256: 'ab',
        ),
      );
      expect(r.verdict, ApkVerdict.highRiskApk);
      expect(codes(r).first, ApkSignalCodes.fakeSafeLink);
      expect(r.signals.first.reason, contains('fausse copie de SafeLink'));
    });

    test('signature illisible : à vérifier, jamais en vert', () {
      final r = analyze(
        const ApkFacts(packageName: 'com.fasosoft.safelink', targetSdk: 36),
      );
      expect(r.verdict, ApkVerdict.suspiciousApk);
      expect(codes(r), contains(ApkSignalCodes.fakeSafeLink));
    });

    test('nom de SafeLink, autre identifiant : fausse appli', () {
      for (final label in ['SafeLink', 'Safe Link Pro', 'safe-link']) {
        final r = analyze(
          ApkFacts(
            packageName: 'com.mise.a.jour',
            label: label,
            targetSdk: 34,
            certificateSha256: devCert,
          ),
        );
        expect(r.verdict, ApkVerdict.highRiskApk, reason: label);
        expect(codes(r).first, ApkSignalCodes.fakeSafeLink, reason: label);
      }
    });
  });

  test('analyseur pur : même résultat pour la même entrée', () {
    final a = analyze(plain);
    final b = analyze(plain);
    expect(codes(a), codes(b));
    expect(a.verdict, b.verdict);
    expect(analyzer.contentType, ContentType.apk);
  });

  test('ApkFacts garde ce qui a été lu', () {
    const facts = ApkFacts(
      packageName: 'a.b',
      label: 'A',
      fileName: 'a.apk',
      versionName: '1.2',
      targetSdk: 30,
      certificateSha256: 'ab',
      sizeBytes: 1024,
    );
    final r = analyze(facts);
    expect(r.facts, same(facts));
    expect(r.facts?.versionName, '1.2');
    expect(r.facts?.certificateSha256, 'ab');
    expect(r.facts?.sizeBytes, 1024);
  });
}
