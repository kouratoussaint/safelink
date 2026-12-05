import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/share/invite.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

void main() {
  testWidgets('Paramètres : « Faire connaître SafeLink » partage le lien', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(tester, outgoingShare: outgoing);
    await tapDestination(tester, 'Paramètres');
    final row = find.text('Faire connaître SafeLink');
    await flow.scrollTo(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    final (text, title) = outgoing.texts.single;
    expect(title, 'Faire connaître SafeLink');
    expect(text, contains(safeLinkStoreUrl));
    expect(text, contains('gratuit'));
    // Jamais de promesse : la règle de ton vaut aussi pour l'invitation.
    for (final word in ['sûr', 'sans danger', 'protég', '100']) {
      expect(text.toLowerCase(), isNot(contains(word)), reason: word);
    }
  });

  testWidgets('Conseils : « Envoyer SafeLink » ; menu fermé : message', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare(opens: false);
    await pumpSafeLinkApp(tester, outgoingShare: outgoing);
    await tapDestination(tester, 'Conseils');
    final button = find.text('Envoyer SafeLink');
    await flow.scrollTo(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(outgoing.texts, hasLength(1));
    expect(find.text('Le partage n’a pas pu s’ouvrir.'), findsOneWidget);
  });

  test('lien du Play Store de SafeLink', () {
    final uri = Uri.parse(safeLinkStoreUrl);
    expect(uri.host, 'play.google.com');
    expect(uri.queryParameters['id'], 'com.fasosoft.safelink');
  });
}
