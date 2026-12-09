// Partager un conseil en image (choix du porteur du 09/12/2026) : bouton
// en haut de la fiche, image carrée avec la situation puis les conseils,
// message joint avec le lien de SafeLink.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/share/invite.dart';
import 'package:safelink/features/tips/tip_share.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'invite_test.dart' show pngSize, sendNow;

void main() {
  testWidgets('fiche « Codes secrets » : Partager en haut, image et message', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(tester, outgoingShare: outgoing);
    await tapDestination(tester, 'Conseils');
    await tester.tap(find.text('Codes secrets'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Partager'));
    await tester.pumpAndSettle();
    expect(find.byType(TipShareSheet), findsOneWidget);
    // La situation, puis les conseils, chacun avec son icône.
    expect(find.text('Ce qu’il faut faire\u00a0:'), findsOneWidget);
    expect(find.text('Ne donnez jamais votre code, à personne'), findsWidgets);

    await sendNow(tester);
    final (png, title) = outgoing.shared.single;
    expect(title, 'Partager ce conseil');
    expect(await pngSize(tester, png), (1080, 1080));
    final caption = outgoing.captions.single!;
    expect(caption, startsWith('Codes secrets'));
    expect(caption, contains(safeLinkStoreUrl));
  });
}
