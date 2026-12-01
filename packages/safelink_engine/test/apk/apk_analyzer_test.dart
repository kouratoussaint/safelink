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
      expect(r.rulesVersion, 'apk-1.0.0');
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
          label: 'Orange Money Bonus',
          targetSdk: 34,
        ),
      );
      expect(r.verdict, ApkVerdict.suspiciousApk);
      expect(r.brand?.id, 'orange');
      final signal = r.signals.firstWhere(
        (s) => s.code == ApkSignalCodes.brandName,
      );
      expect(signal.evidence, 'Orange');
      expect(signal.confidence, Confidence.medium);
      expect(signal.reason, contains('appli Orange'));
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
        packageName: 'com.orange.money.update',
        label: 'Orange Money',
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
    expect(codes(worst).toSet(), ApkSignalCodes.all.toSet());
    expect({
      for (final a in worst.recommendedActions) a.code,
    }, ApkActionCodes.all.toSet());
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
