import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/results/report.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_apk.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'apk_flow_test.dart' show openApkCheck, stealer;

const _nbsp = ' ';

UrlAnalysisResult _link(String address) => (DeviceAnalysisService.analyzeNow(
  AnalysisKind.link,
  address,
) as LinkOutcome).result;

/// Touche une ligne de la section « Signaler l'arnaque ».
Future<void> _tapRow(WidgetTester tester, String title) async {
  await flow.scrollTo(tester, find.text(title));
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

void main() {
  group('règles de confidentialité en ligne', () {
    test('seule l’adresse exacte est autorisée', () {
      expect(OfficialPages.allows(OfficialPages.privacyPolicy), isTrue);
      for (final other in [
        'http://fasosoft.com/projets/safelink/confidentialite.html',
        'https://fasosoft.com/projets/safelink/confidentialite.html?x=1',
        'https://fasosoft.com/',
        'https://fasosoft.com.example/projets/safelink/confidentialite.html',
        // Ancienne adresse, corrigée par le porteur le 04/12/2026.
        'https://fasosoft.com/projet/safelink/confidentialite.html',
      ]) {
        expect(OfficialPages.allows(Uri.parse(other)), isFalse, reason: other);
      }
    });

    testWidgets('Confidentialité → la page s’ouvre dans le navigateur', (
      tester,
    ) async {
      final share = FakeOutgoingShare();
      await pumpSafeLinkApp(tester, outgoingShare: share);
      await openSettings(tester, SettingsSection.info);
      await flow.scrollTo(tester, find.text('Confidentialité'));
      await tester.tap(find.text('Confidentialité'));
      await tester.pumpAndSettle();
      await flow.scrollTo(
        tester,
        find.text('Règles de confidentialité complètes'),
      );
      expect(find.text('fasosoft.com'), findsOneWidget);
      await tester.tap(find.text('Règles de confidentialité complètes'));
      await tester.pumpAndSettle();
      expect(share.opened, [OfficialPages.privacyPolicy]);
    });
  });

  group('pages officielles', () {
    test('seulement Google Safe Browsing et Alerte-BCLCC, en https', () {
      expect(OfficialPages.allows(OfficialPages.alerteBclcc), isTrue);
      expect(
        OfficialPages.allows(OfficialPages.googleReport('https://a.top/')),
        isTrue,
      );
      for (final refused in [
        'http://alerte.bclcc.gov.bf/',
        'https://alerte.bclcc.gov.bf/autre',
        'https://alerte.bclcc.gov.bf.evil.top/',
        'https://x@alerte.bclcc.gov.bf/',
        'https://alerte.bclcc.gov.bf:8443/',
        'https://alerte.bclcc.gov.bf/#x',
        'https://www.google.com/search?q=x',
        'https://google.com/safebrowsing/report_phish/',
        'https://orange-verif.top/login',
        'intent://alerte.bclcc.gov.bf/',
      ]) {
        expect(
          OfficialPages.allows(Uri.parse(refused)),
          isFalse,
          reason: refused,
        );
      }
    });

    test('adresse signalée : ni paramètres ni fragment', () {
      expect(
        OfficialPages.reportedAddress(
          _link('https://orange-verif.top/login?id=123&token=secret#moi'),
        ),
        'https://orange-verif.top/login',
      );
      expect(
        OfficialPages.reportedAddress(_link('http://orange-verif.top')),
        'http://orange-verif.top/',
      );
      expect(OfficialPages.reportedAddress(null), isNull);
      final page = OfficialPages.googleReport('https://orange-verif.top/login');
      expect(page.queryParameters, {
        'hl': 'fr',
        'url': 'https://orange-verif.top/login',
      });
    });

    test('lien le plus grave : niveau, puis indice le plus grave', () {
      final plain = _link('https://www.orange.bf/');
      final brand = _link('https://orange-verif.top/login');
      final lookalike = _link('https://0range-money.top/');
      expect(mostSevereLink([plain, brand]), same(brand));
      expect(mostSevereLink([brand, lookalike, plain]), same(lookalike));
      final other = _link('https://orange-verif.top/autre');
      expect(mostSevereLink([brand, other]), same(brand));
      expect(mostSevereLink([plain]), isNull);
      expect(mostSevereLink([]), isNull);
    });

    test('proposé seulement quand des indices ont été relevés', () {
      RiskSignal signal(Severity severity) => RiskSignal(
        code: 'CODE_A',
        severity: severity,
        confidence: Confidence.medium,
        reason: 'raison',
        source: SignalSource.urlHeuristic,
        detectedAt: DateTime.utc(2026, 12),
      );
      expect(worthReporting(RiskLevel.danger, []), isTrue);
      expect(worthReporting(RiskLevel.attention, []), isTrue);
      expect(worthReporting(RiskLevel.uncertain, []), isFalse);
      expect(
        worthReporting(RiskLevel.uncertain, [signal(Severity.info)]),
        isFalse,
      );
      expect(
        worthReporting(RiskLevel.uncertain, [signal(Severity.low)]),
        isTrue,
      );
      expect(
        worthReporting(RiskLevel.nothingObvious, [signal(Severity.low)]),
        isFalse,
      );
      expect(worthReporting(RiskLevel.notAnalyzable, []), isFalse);
    });
  });

  group('canal Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(PlatformOutgoingShare.name);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('page officielle transmise ; autre page jamais envoyée', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      final share = PlatformOutgoingShare();
      expect(await share.openOfficial(OfficialPages.alerteBclcc), isTrue);
      expect(calls.single.method, 'openOfficial');
      expect(calls.single.arguments, {'url': 'https://alerte.bclcc.gov.bf/'});
      expect(
        await share.openOfficial(Uri.parse('https://orange-verif.top/')),
        isFalse,
      );
      expect(calls, hasLength(1));
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'boom'),
      );
      expect(await share.openOfficial(OfficialPages.alerteBclcc), isFalse);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await share.openOfficial(OfficialPages.alerteBclcc), isFalse);
    });
  });

  group('depuis un résultat', () {
    testWidgets('lien dangereux : confirmation, adresse copiée, page Google', (
      tester,
    ) async {
      final outgoing = FakeOutgoingShare();
      final clipboard = flow.FakeClipboard(null)..install(tester);
      await pumpSafeLinkApp(tester, outgoingShare: outgoing);
      await flow.enterText(
        tester,
        'https://orange-verif.top/login?id=123&token=secret',
      );
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, find.text('Signaler l’arnaque'));

      // Annuler : rien n'est copié ni ouvert.
      await _tapRow(tester, 'Signaler le lien à Google');
      expect(find.text('Signaler à Google$_nbsp?'), findsOneWidget);
      expect(
        find.textContaining('https://orange-verif.top/login'),
        findsOneWidget,
      );
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(outgoing.opened, isEmpty);
      expect(clipboard.writes, isEmpty);

      await _tapRow(tester, 'Signaler le lien à Google');
      await tester.tap(find.text('Ouvrir la page'));
      await tester.pumpAndSettle();
      expect(clipboard.writes, ['https://orange-verif.top/login']);
      final page = outgoing.opened.single;
      expect(page.host, 'www.google.com');
      expect(page.path, '/safebrowsing/report_phish/');
      expect(page.queryParameters['url'], 'https://orange-verif.top/login');
      expect(page.toString(), isNot(contains('token')));
    });

    testWidgets('Alerte-BCLCC ; page qui ne s’ouvre pas : expliqué', (
      tester,
    ) async {
      final outgoing = FakeOutgoingShare(opens: false);
      flow.FakeClipboard(null).install(tester);
      await pumpSafeLinkApp(tester, outgoingShare: outgoing);
      await flow.enterText(tester, 'https://orange-verif.top/login');
      await flow.analyze(tester, 'Vérifier');
      await _tapRow(tester, 'Signaler à Alerte-BCLCC');
      expect(find.textContaining('alerte.bclcc.gov.bf'), findsOneWidget);
      await tester.tap(find.text('Ouvrir la page'));
      await tester.pumpAndSettle();
      expect(outgoing.opened, [OfficialPages.alerteBclcc]);
      expect(find.text('La page n’a pas pu s’ouvrir.'), findsOneWidget);
    });

    testWidgets('lien sans indice : rien à signaler', (tester) async {
      await pumpSafeLinkApp(tester);
      await flow.enterText(tester, 'https://www.orange.bf/');
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, find.text('Partager le résultat en image'));
      expect(find.text('Signaler l’arnaque'), findsNothing);
    });

    testWidgets('message : le lien le plus grave est proposé à Google', (
      tester,
    ) async {
      final outgoing = FakeOutgoingShare();
      flow.FakeClipboard(null).install(tester);
      await pumpSafeLinkApp(tester, outgoingShare: outgoing);
      await flow.enterText(
        tester,
        'Service client Orange : votre compte sera bloqué. Confirmez sur '
        'https://orange-verif.top/login?id=123 ou sur https://www.orange.bf/',
      );
      await flow.analyze(tester, 'Vérifier');
      await _tapRow(tester, 'Signaler le lien à Google');
      await tester.tap(find.text('Ouvrir la page'));
      await tester.pumpAndSettle();
      expect(
        outgoing.opened.single.queryParameters['url'],
        'https://orange-verif.top/login',
      );
    });

    testWidgets('e-mail à la BCLCC : relu, puis l’appli d’e-mail', (
      tester,
    ) async {
      final outgoing = FakeOutgoingShare();
      await pumpSafeLinkApp(tester, outgoingShare: outgoing);
      await flow.enterText(
        tester,
        'Service client Orange : envoyez-moi le code reçu sur '
        'https://orange-verif.top/login?token=secret',
      );
      await flow.analyze(tester, 'Vérifier');
      await _tapRow(tester, 'Écrire à la BCLCC');
      expect(find.textContaining('cybercrime@securite.gov.bf'), findsOneWidget);
      expect(
        find.textContaining('Lien reçu$_nbsp: https://orange-verif.top/login'),
        findsOneWidget,
      );
      expect(find.textContaining('Demande votre code'), findsOneWidget);
      // Ni le texte du message ni les paramètres du lien.
      expect(find.textContaining('envoyez-moi'), findsNothing);
      expect(find.textContaining('token'), findsNothing);
      await tester.tap(find.text('Écrire l’e-mail'));
      await tester.pumpAndSettle();
      final mail = outgoing.mails.single;
      expect(mail.scheme, 'mailto');
      expect(mail.path, OfficialPages.bclccMail);
      expect(Uri.decodeComponent(mail.query), contains('Message reçu'));
      expect(outgoing.opened, isEmpty);
    });

    test('texte de l’e-mail sans lien ni indice', () {
      final l10n = lookupAppLocalizations(const Locale('fr'));
      final body = reportMailBody(l10n);
      expect(body, startsWith('Bonjour,'));
      expect(body, isNot(contains('Lien reçu')));
      expect(body, contains('Numéro ou compte de l’expéditeur'));
    });

    testWidgets('APK dangereux : Alerte-BCLCC seulement', (tester) async {
      await pumpSafeLinkApp(
        tester,
        apkPlatform: FakeApkPlatform(
          picked: 'content://a',
          files: {'content://a': stealer},
        ),
      );
      await openApkCheck(tester);
      await tester.tap(find.text('Choisir le fichier APK'));
      await tester.pumpAndSettle();
      await flow.scrollTo(tester, find.text('Signaler à Alerte-BCLCC'));
      expect(find.text('Signaler le lien à Google'), findsNothing);
    });
  });
}
