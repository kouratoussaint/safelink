import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:safelink/features/feedback/problem_report.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _nbsp = ' ';
const _contact = 'contact@exemple.bf';

/// Ouvre les Paramètres et fait défiler jusqu'à « À propos de SafeLink ».
Future<void> _openSettings(WidgetTester tester) async {
  await tapDestination(tester, 'Paramètres');
  await tester.scrollUntilVisible(find.text('À propos de SafeLink'), 200);
  await tester.ensureVisible(find.text('À propos de SafeLink'));
  await tester.pumpAndSettle();
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));

  test('contenu : versions et endroit seulement', () {
    final body = problemReportBody(
      l10n,
      appVersion: '0.0.1 (1)',
      android: '16 (API 36)',
      place: ProblemPlace.analysisError,
    );
    expect(body, contains('Version de SafeLink$_nbsp: 0.0.1 (1)'));
    expect(body, contains('Android$_nbsp: 16 (API 36)'));
    expect(body, contains('Depuis$_nbsp: analyse qui n’a pas abouti'));
    expect(
      problemReportBody(
        l10n,
        appVersion: '0.0.1 (1)',
        android: null,
        place: ProblemPlace.settings,
      ),
      contains('Android$_nbsp: ?'),
    );
  });

  test('canal Android : version du système', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(PlatformOutgoingShare.name);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'systemVersion' ? '7.0 (API 24)' : null,
    );
    expect(await PlatformOutgoingShare().systemVersion(), '7.0 (API 24)');
    messenger.setMockMethodCallHandler(channel, null);
    expect(await PlatformOutgoingShare().systemVersion(), isNull);
  });

  testWidgets('Paramètres : caché sans adresse de contact', (tester) async {
    await pumpSafeLinkApp(tester);
    await _openSettings(tester);
    expect(find.text('Signaler un problème'), findsNothing);
  });

  testWidgets('Paramètres : e-mail montré, puis prêt à envoyer', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(
      tester,
      outgoingShare: outgoing,
      contactAddress: _contact,
    );
    await _openSettings(tester);
    await flow.scrollTo(tester, find.text('Signaler un problème'));
    await tester.tap(find.text('Signaler un problème'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Android$_nbsp: 16 (API 36)'), findsOne);
    expect(
      find.textContaining('Version de SafeLink$_nbsp: 0.0.1 (1)'),
      findsOne,
    );
    await tester.tap(find.text('Écrire l’e-mail'));
    await tester.pumpAndSettle();
    final mail = outgoing.mails.single;
    expect(mail.path, _contact);
    expect(mail.queryParameters['subject'], 'SafeLink$_nbsp: problème');
    expect(mail.queryParameters['body'], contains('Depuis$_nbsp: Paramètres'));
  });

  testWidgets('analyse qui n’a pas abouti : bouton sous « Réessayer »', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(
      tester,
      outgoingShare: outgoing,
      contactAddress: _contact,
      analysisService: flow.ControlledService(failFirst: true),
    );
    await flow.enterText(tester, 'https://lefaso.net/');
    await flow.analyze(tester, 'Analyser le lien');
    expect(find.text('L’analyse n’a pas abouti'), findsOneWidget);
    await tester.tap(find.text('Signaler un problème'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Écrire l’e-mail'));
    await tester.pumpAndSettle();
    final body = outgoing.mails.single.queryParameters['body']!;
    expect(body, contains('analyse qui n’a pas abouti'));
    expect(body, isNot(contains('lefaso')));
  });
}
