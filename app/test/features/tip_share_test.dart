// Partager un conseil en image (choix du porteur du 09/12/2026) : bouton
// en haut de la fiche, image carrée avec la situation puis les conseils,
// message joint avec le lien de SafeLink.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/share/invite.dart';
import 'package:safelink/features/tips/tip_share.dart';
import 'package:safelink/features/tips/tip_sheets.dart';
import 'package:safelink/l10n/generated/app_localizations_fr.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;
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

  test(
    'textes validés le 09/12/2026 : 19 fiches, situation, étapes, exemple',
    () {
      final sheets = tipSheets(AppLocalizationsFr());
      expect(sheets, hasLength(19));
      expect({for (final s in sheets) s.id}, hasLength(19));
      for (final sheet in sheets) {
        expect(sheet.situation, startsWith('Si '), reason: sheet.id);
        expect(sheet.situation, endsWith('…'), reason: sheet.id);
        if (sheet.id == 'victime') continue;
        expect(sheet.steps, hasLength(3), reason: sheet.id);
        expect(sheet.example, isNotEmpty, reason: sheet.id);
        expect(sheet.signs, hasLength(3), reason: sheet.id);
        expect(sheet.actions, hasLength(3), reason: sheet.id);
        // Jamais de numéro de téléphone dans les exemples.
        expect(
          sheet.example,
          isNot(matches(RegExp(r'\d{2} ?\d{2} ?\d{2} ?\d{2}'))),
        );
      }
    },
  );

  testWidgets('nouvelle fiche « faux proche » : étapes, exemple, partage', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    await tapDestination(tester, 'Conseils');
    final title = find.textContaining('Maman c’est moi');
    await flow.scrollTo(tester, title);
    await tester.tap(title);
    await tester.pumpAndSettle();
    await flow.scrollTo(tester, find.text('Comment ça se passe'));
    expect(find.text('Comment ça se passe'), findsOneWidget);
    await flow.scrollTo(tester, find.text('Exemple de message'));
    expect(find.textContaining('mon téléphone est gâté'), findsOneWidget);
    await tester.tap(find.text('Partager').first);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('vous écrit depuis un nouveau numéro'),
      findsWidgets,
    );
  });
}
