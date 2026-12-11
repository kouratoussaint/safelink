import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/feedback/false_result.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_apk.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'apk_flow_test.dart' show openApkCheck, stealer;

const _nbsp = ' ';
const _contact = 'contact@exemple.bf';

const _scam =
    'Service client Orange : votre compte sera bloqué. Envoyez le code reçu '
    'au 70 21 43 65 et confirmez sur https://orange-verif.top/login?id=123.';

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));

  group('contenu', () {
    test('lien : nom du site et codes, ni chemin ni paramètre', () {
      final report = FalseResultReport.ofOutcome(
        DeviceAnalysisService.analyzeNow(
          AnalysisKind.link,
          'https://orange-verif.top/login?id=123&token=secret',
        ),
      );
      expect(report.kind, 'lien');
      expect(report.sites, ['orange-verif.top']);
      expect(report.codes, contains('URL_BRAND_IN_DOMAIN'));
      final body = report.body(l10n, '0.0.1');
      expect(body, contains('Sites$_nbsp: orange-verif.top'));
      expect(body, contains('Version de SafeLink$_nbsp: 0.0.1'));
      expect(body, isNot(contains('login')));
      expect(body, isNot(contains('token')));
    });

    test('message : ni texte, ni numéro, ni chemin', () {
      final report = FalseResultReport.ofOutcome(
        DeviceAnalysisService.analyzeNow(AnalysisKind.message, _scam),
      );
      expect(report.kind, 'message');
      expect(report.sites, ['orange-verif.top']);
      expect(report.rules, hasLength(2));
      final body = report.body(l10n, '0.0.1');
      for (final secret in ['bloqué', '21 43', '70', 'login', 'id=']) {
        expect(body, isNot(contains(secret)), reason: secret);
      }
    });

    test('corps dans les limites de la fonction « retour »', () {
      // Retours refusés (400) le 10/12/2026 : la version des règles des
      // liens dépassait la limite du serveur. Mêmes contrôles que
      // `validateFeedback` (supabase/functions/_shared/signalements.js).
      final report = FalseResultReport.ofOutcome(
        DeviceAnalysisService.analyzeNow(AnalysisKind.message, _scam),
      );
      final json = report.toJson(
        direction: FalseResultDirection.tooWorried,
        appVersion: '0.2.0+999',
      );
      final site = RegExp(
        r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9_]([a-z0-9_-]*[a-z0-9_])?)+$',
        caseSensitive: false,
      );
      for (final rule in json['rules']! as List<String>) {
        expect(rule.length, lessThanOrEqualTo(120), reason: rule);
        expect(RegExp(r'^[\w.+-]+$').hasMatch(rule), isTrue, reason: rule);
      }
      for (final s in json['sites']! as List<String>) {
        expect(s.length <= 100 && site.hasMatch(s), isTrue, reason: s);
      }
      for (final c in json['codes']! as List<String>) {
        expect(RegExp(r'^[A-Z][A-Z0-9_]{1,59}$').hasMatch(c), isTrue);
      }
      expect(
        RegExp(r'^[a-zA-Z]{2,20}$').hasMatch(json['level']! as String),
        isTrue,
      );
    });

    test('APK : identifiant de l’appli', () {
      final report = FalseResultReport.ofApk(
        ApkAnalyzer().analyze(stealer.facts, const AnalysisContext()),
      );
      expect(report.kind, 'apk');
      expect(report.sites, [stealer.facts.packageName]);
      expect(report.codes, contains(ApkSignalCodes.stealerPattern));
    });

    test('mailto : espaces codés %20, retours à la ligne gardés', () {
      final mail = feedbackMail(
        to: _contact,
        subject: 'SafeLink : à revoir',
        body: 'a b\nc&d',
      );
      expect(
        mail.toString(),
        'mailto:contact@exemple.bf?subject=SafeLink%20%3A%20%C3%A0%20revoir'
        '&body=a%20b%0Ac%26d',
      );
      expect(mail.queryParameters['body'], 'a b\nc&d');
    });
  });

  group('canal Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(PlatformOutgoingShare.name);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('mailto transmis ; autre adresse jamais envoyée', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      final share = PlatformOutgoingShare();
      final mail = feedbackMail(to: _contact, subject: 's', body: 'b');
      expect(await share.openMail(mail), isTrue);
      expect(calls.single.method, 'openMail');
      expect(calls.single.arguments, {'url': mail.toString()});
      expect(await share.openMail(Uri.parse('https://a.top/')), isFalse);
      expect(calls, hasLength(1));
      messenger.setMockMethodCallHandler(channel, null);
      expect(await share.openMail(mail), isFalse);
    });
  });

  group('bouton « Ce résultat est faux ? »', () {
    final button = find.text('Ce résultat est faux$_nbsp?');

    testWidgets('caché tant qu’il n’y a pas d’adresse de contact', (
      tester,
    ) async {
      await pumpSafeLinkApp(tester);
      await flow.enterText(tester, 'https://orange-verif.top/login');
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, find.text('Nouvelle analyse'));
      expect(button, findsNothing);
    });

    testWidgets('contenu montré, puis e-mail prêt à relire', (tester) async {
      final outgoing = FakeOutgoingShare();
      await pumpSafeLinkApp(
        tester,
        outgoingShare: outgoing,
        contactAddress: _contact,
      );
      await flow.enterText(
        tester,
        'https://orange-verif.top/login?id=123&token=secret',
      );
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Sites$_nbsp: orange-verif.top'), findsOne);

      await tester.tap(find.text('Écrire l’e-mail'));
      await tester.pumpAndSettle();
      final mail = outgoing.mails.single;
      expect(mail.path, _contact);
      expect(
        mail.queryParameters['subject'],
        'SafeLink$_nbsp: résultat à revoir',
      );
      expect(mail.queryParameters['body'], contains('orange-verif.top'));
      expect(mail.toString(), isNot(contains('token')));
    });

    testWidgets('pas d’appli d’e-mail : expliqué', (tester) async {
      await pumpSafeLinkApp(
        tester,
        outgoingShare: FakeOutgoingShare(opens: false),
        contactAddress: _contact,
      );
      await flow.enterText(tester, 'https://www.orange.bf/');
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Écrire l’e-mail'));
      await tester.pumpAndSettle();
      expect(find.text('Aucune appli d’e-mail n’a pu s’ouvrir.'), findsOne);
    });

    testWidgets('APK : proposé aussi', (tester) async {
      final outgoing = FakeOutgoingShare();
      await pumpSafeLinkApp(
        tester,
        outgoingShare: outgoing,
        contactAddress: _contact,
        apkPlatform: FakeApkPlatform(
          picked: 'content://a',
          files: {'content://a': stealer},
        ),
      );
      await openApkCheck(tester);
      await tester.tap(find.text('Choisir le fichier APK'));
      await tester.pumpAndSettle();
      await flow.scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Écrire l’e-mail'));
      await tester.pumpAndSettle();
      expect(
        outgoing.mails.single.queryParameters['body'],
        contains(stealer.facts.packageName),
      );
    });
  });
}
