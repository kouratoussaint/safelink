import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_apk.dart';
import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
import 'apk_flow_test.dart' show openApkCheck, stealer;

const _nbsp = ' ';

/// Message d'arnaque avec un lien, un numéro et un code.
const _scam =
    'Service client Orange : votre compte sera bloqué. Envoyez le code reçu '
    'au 70 21 43 65 et confirmez sur https://orange-verif.top/login?id=123.';

/// Tous les textes de l'écran, y compris hors champ.
List<String> _texts() => [
  for (final e in find.byType(Text, skipOffstage: false).evaluate())
    ?(e.widget as Text).data,
];

/// Ouvre la feuille « Image à partager » d'un résultat.
Future<void> openSheet(WidgetTester tester) async {
  // Le résultat d'un message en grands caractères est très long.
  final button = find.text('Partager le résultat en image');
  await tester.scrollUntilVisible(
    button,
    500,
    maxScrolls: 200,
    scrollable: find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Partager le résultat en image'));
  await tester.pumpAndSettle();
  expect(find.text('Image à partager'), findsOneWidget);
}

/// Touche « Partager » : l'image est dessinée pour de vrai.
Future<void> shareNow(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Partager'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Partager'));
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
  await tester.pumpAndSettle();
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));

  group('contenu de l’image', () {
    test('lien : domaine seul, ni chemin ni paramètre', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.link,
        'https://orange-verif.top/login?id=123&token=secret',
      );
      final card = ShareCardData.ofOutcome(outcome, l10n);
      expect(card.subjectTitle, 'Le vrai site');
      expect(card.subject, 'orange-verif.top');
      expect(card.reasons, isNotEmpty);
      expect(card.reasons.length, lessThanOrEqualTo(ShareCardData.maxReasons));
      final ranks = [for (final r in card.reasons) r.severity.rank];
      expect(ranks, [...ranks]..sort((a, b) => b.compareTo(a)));
      expect(card.actions.length, lessThanOrEqualTo(ShareCardData.maxActions));
      // Ce qui a été vérifié : le lien, valeurs des paramètres masquées.
      expect(card.checkedTitle, 'Lien vérifié');
      expect(card.checkedText, contains('orange-verif.top/login?id='));
      expect(card.checkedText, isNot(contains('secret')));
      expect(card.withoutChecked().hasChecked, isFalse);
    });

    test('message : texte vérifié montré, valeurs des liens masquées', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        _scam,
      );
      final card = ShareCardData.ofOutcome(outcome, l10n, text: _scam);
      expect(card.checkedTitle, 'Message vérifié');
      expect(card.checkedText, contains('Envoyez le code reçu'));
      expect(card.checkedText, contains('https://orange-verif.top/login'));
      const link = 'https://orange-verif.top/login?token=abcdef123456';
      const withToken = 'Confirmez votre compte sur $link avant ce soir.';
      final masked = ShareCardData.ofOutcome(
        DeviceAnalysisService.analyzeNow(AnalysisKind.message, withToken),
        l10n,
        text: withToken,
      ).checkedText!;
      expect(masked, startsWith('Confirmez votre compte sur'));
      expect(masked, isNot(contains('abcdef123456')));
      final long = ShareCardData.ofOutcome(
        outcome,
        l10n,
        text: 'a' * 2000,
      ).checkedText!;
      expect(long.length, ShareCardData.maxCheckedLength + 1);
      expect(long, endsWith('…'));
    });

    test('message : domaines et numéro masqué dans les détails', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        _scam,
      );
      final card = ShareCardData.ofOutcome(outcome, l10n);
      expect(card.subjectTitle, 'Message reçu');
      expect(card.subject, isNull);
      expect(card.details, [
        'Lien vers orange-verif.top',
        'Numéro mobile Moov · 70 •• •• 65',
      ]);
      final everything = [
        ?card.subject,
        ...card.details,
        for (final r in card.reasons) r.code,
      ].join(' ');
      expect(everything, isNot(contains('21 43')));
      expect(everything, isNot(contains('login')));
      expect(everything, isNot(contains('bloqué')));
    });

    test('APK : nom de l’appli', () {
      final result = ApkAnalyzer().analyze(
        stealer.facts,
        const AnalysisContext(),
      );
      final card = ShareCardData.ofApk(result, l10n);
      expect(card.checkedTitle, 'Fichier vérifié');
      expect(card.checkedText, contains(stealer.facts.packageName));
      expect(card.subjectTitle, 'L’appli');
      expect(card.subject, 'Orange Money Mise à jour');
      expect(card.presentation.label, 'Appli dangereuse probable');
      expect(card.reasons.first.code, ApkSignalCodes.stealerPattern);
    });

    test('raisons : sans doublon ni simple information', () {
      RiskSignal signal(String code, Severity severity) => RiskSignal(
        code: code,
        severity: severity,
        confidence: Confidence.medium,
        reason: code,
        source: SignalSource.messageRule,
        detectedAt: DateTime.utc(2026, 12),
      );
      final reasons = ShareCardData.topReasons([
        signal('CODE_A', Severity.low),
        signal('CODE_B', Severity.info),
        signal('CODE_C', Severity.high),
        signal('CODE_A', Severity.low),
        signal('CODE_D', Severity.medium),
        signal('CODE_E', Severity.low),
      ]);
      expect([for (final r in reasons) r.code], ['CODE_C', 'CODE_D', 'CODE_A']);
    });
  });

  group('canal Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(PlatformOutgoingShare.name);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('image et titre transmis ; refus ou absence : false', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      final png = Uint8List.fromList([1, 2, 3]);
      expect(await PlatformOutgoingShare().shareImage(png, 'Titre'), isTrue);
      expect(calls.single.method, 'shareImage');
      expect(calls.single.arguments, {'png': png, 'title': 'Titre'});
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'boom'),
      );
      expect(await PlatformOutgoingShare().shareImage(png, 'T'), isFalse);
      messenger.setMockMethodCallHandler(channel, null);
      expect(await PlatformOutgoingShare().shareImage(png, 'T'), isFalse);
    });
  });

  group('partage depuis un résultat', () {
    testWidgets('lien : aperçu exact, puis image PNG de 1 080 px partagée', (
      tester,
    ) async {
      final outgoing = FakeOutgoingShare();
      await pumpSafeLinkApp(tester, outgoingShare: outgoing);
      await flow.enterText(
        tester,
        'https://orange-verif.top/login?id=123&token=secret',
      );
      await flow.analyze(tester, 'Vérifier');
      await openSheet(tester);
      final texts = _texts();
      expect(texts, contains('orange-verif.top'));
      expect(texts, contains('Lien vérifié'));
      expect(texts.join(' '), contains('orange-verif.top/login?id='));
      expect(texts.join(' '), isNot(contains('secret')));
      expect(find.byType(VerdictShareCard), findsOneWidget);

      await shareNow(tester);
      final (png, title) = outgoing.shared.single;
      expect(title, 'Partager le résultat');
      // Signature PNG, puis largeur de l'en-tête IHDR : 360 × 3.
      expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(ByteData.sublistView(png, 16, 20).getUint32(0), 1080);
      // Feuille refermée après le partage.
      expect(find.text('Image à partager'), findsNothing);
    });

    testWidgets('message : texte vérifié montré, puis retiré au choix', (
      tester,
    ) async {
      await pumpSafeLinkApp(tester);
      await flow.enterText(tester, _scam);
      await flow.analyze(tester, 'Vérifier');
      await openSheet(tester);
      final card = find.byType(VerdictShareCard);
      final inCard = [
        for (final e
            in find
                .descendant(of: card, matching: find.byType(Text))
                .evaluate())
          ?(e.widget as Text).data,
      ].join(' | ');
      expect(inCard, contains('Message reçu'));
      expect(inCard, contains('70 •• •• 65'));
      expect(inCard, contains('Message vérifié'));
      expect(inCard, contains('Envoyez le code'));
      // L'utilisateur peut retirer le message de l'image.
      await tester.tap(find.text('Montrer ce qui a été vérifié'));
      await tester.pumpAndSettle();
      final without = [
        for (final e
            in find
                .descendant(of: card, matching: find.byType(Text))
                .evaluate())
          ?(e.widget as Text).data,
      ].join(' | ');
      expect(without, isNot(contains('Envoyez le code')));
      expect(without, isNot(contains('21 43')));
      expect(without, contains('70 •• •• 65'));
      expect(
        inCard,
        contains('SafeLink par FasoSoft, gratuit et sans publicité.'),
      );
    });

    testWidgets('menu de partage indisponible : expliqué', (tester) async {
      final outgoing = FakeOutgoingShare(opens: false);
      await pumpSafeLinkApp(tester, outgoingShare: outgoing);
      await flow.enterText(tester, 'https://orange-verif.top/');
      await flow.analyze(tester, 'Vérifier');
      await openSheet(tester);
      await shareNow(tester);
      expect(outgoing.shared, hasLength(1));
      expect(find.text('Le partage n’a pas pu s’ouvrir.'), findsOneWidget);
      expect(find.text('Image à partager'), findsOneWidget);
    });

    testWidgets('APK : image de l’appli examinée', (tester) async {
      final outgoing = FakeOutgoingShare();
      await pumpSafeLinkApp(
        tester,
        outgoingShare: outgoing,
        apkPlatform: FakeApkPlatform(
          picked: 'content://a',
          files: {'content://a': stealer},
        ),
      );
      await openApkCheck(tester);
      await tester.tap(find.text('Choisir le fichier APK'));
      await tester.pumpAndSettle();
      await openSheet(tester);
      expect(
        find.descendant(
          of: find.byType(VerdictShareCard),
          matching: find.text('Orange Money Mise à jour'),
        ),
        findsOneWidget,
      );
      await shareNow(tester);
      expect(outgoing.shared, hasLength(1));
    });

    for (final (size, scale) in [
      (const Size(320, 640), 2.0),
      (referenceSize, 1.0),
    ]) {
      testWidgets('feuille : ${size.width} dp, texte × $scale', (tester) async {
        await pumpSafeLinkApp(tester, size: size, textScale: scale);
        await flow.enterText(tester, _scam);
        await flow.analyze(tester, 'Vérifier');
        await openSheet(tester);
        await tester.ensureVisible(find.text('Partager'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Danger$_nbsp!'), findsWidgets);
      });
    }
  });
}
