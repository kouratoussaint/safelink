import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/ai/ai_app_subject.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_ai.dart';
import '../helpers/fake_apk.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'apk_flow_test.dart' show openApkCheck, stealer;

const _relay = 'https://ia.exemple/v1/avis';

void main() {
  final now = DateTime.utc(2026, 12, 5, 10);
  final context = AnalysisContext(clock: () => now);

  group('description d’une appli pour l’IA', () {
    test('fichier APK : nom, identifiant, autorisations, raisons', () {
      final result = ApkAnalyzer().analyze(stealer.facts, context);
      final subject = aiSubjectForApk(result)!;
      expect(subject.type, 'appli');
      expect(subject.level, RiskLevel.danger);
      expect(subject.text, contains('Fichier APK reçu'));
      expect(subject.text, contains('Nom affiché : Orange Money Mise à jour'));
      expect(subject.text, contains('Identifiant : com.om.update.service'));
      expect(subject.text, contains('READ_SMS'));
      expect(subject.text, isNot(contains('android.permission.')));
      expect(subject.text, contains('service d’accessibilité'));
      // Jamais l'empreinte de la signature ni l'icône.
      expect(subject.text, isNot(contains('AA:BB:CC')));
      expect(subject.reasons, isNotEmpty);
      final body = subject.body;
      expect(body['type'], 'appli');
      expect((body['moteur']! as Map)['niveau'], 'danger');
    });

    test('SafeLink lui-même et fichier illisible : pas d’audit', () {
      final official = ApkAnalyzer().analyze(
        ApkFacts(
          packageName: 'com.fasosoft.safelink',
          certificateSha256: SafeLinkApp.certificatesSha256.first,
        ),
        context,
      );
      expect(aiSubjectForApk(official), isNull);
      expect(aiSubjectForApk(ApkAnalyzer().analyze(null, context)), isNull);
    });

    test('appli installée : origine et autorisations accordées', () {
      final result = InstalledAppAnalyzer().analyze(
        const InstalledAppFacts(
          packageName: 'com.lampe.torche',
          label: 'Lampe',
          initiatorLabel: 'WhatsApp',
          grantedPermissions: {'android.permission.READ_SMS'},
          requestedPermissions: {
            'android.permission.READ_SMS',
            'android.permission.CAMERA',
          },
          accessibilityEnabled: true,
        ),
        now: now,
      );
      final subject = aiSubjectForInstalledApp(result)!;
      expect(
        subject.text,
        contains('installée depuis un fichier, via WhatsApp'),
      );
      expect(subject.text, contains('Autorisations accordées : READ_SMS'));
      expect(subject.text, contains('Autres autorisations demandées : CAMERA'));
      expect(subject.text, contains('accessibilité est activée'));
      expect(subject.level, result.verdict.level);
    });

    test('même description : même sujet (un seul envoi)', () {
      final a = aiSubjectForApk(ApkAnalyzer().analyze(stealer.facts, context));
      final b = aiSubjectForApk(ApkAnalyzer().analyze(stealer.facts, context));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  testWidgets('fichier APK : audit approfondi sous le résultat', (
    tester,
  ) async {
    final relay = FakeAiTransport(
      reply: (
        200,
        {
          'v': 1,
          'niveau': 'danger',
          'resume': 'Cette fausse mise à jour veut lire vos codes.',
          'points': ['Elle lit les SMS.'],
          'conseils': ['Ne l’installez pas.'],
        },
      ),
    );
    final apk = FakeApkPlatform(
      picked: 'content://a',
      files: {'content://a': stealer},
    );
    await pumpSafeLinkApp(
      tester,
      apkPlatform: apk,
      aiRelayUrl: _relay,
      online: OnlineChoice.enabled,
      aiTransport: relay,
      preferences: {AiNoticeController.storageKey: true},
    );
    await openApkCheck(tester);
    await tester.tap(find.text('Choisir le fichier APK'));
    await tester.pumpAndSettle();
    await flow.scrollTo(
      tester,
      find.text('Cette fausse mise à jour veut lire vos codes.'),
    );
    expect(relay.requests, hasLength(1));
    expect(relay.requests.single['type'], 'appli');
    expect(
      relay.requests.single['texte'],
      contains('Identifiant : com.om.update.service'),
    );
  });
}
