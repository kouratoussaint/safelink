import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/share/invite.dart';
import 'package:safelink/features/share/invite_visual.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

/// Largeur et hauteur de l'image PNG [png].
Future<(int, int)> pngSize(WidgetTester tester, List<int> png) async {
  final size = await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
    final frame = await codec.getNextFrame();
    return (frame.image.width, frame.image.height);
  });
  return size!;
}

/// Touche « Envoyer » : l'image est dessinée pour de vrai.
Future<void> sendNow(WidgetTester tester) async {
  await tester.tap(find.text('Envoyer'));
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
  await tester.pumpAndSettle();
}

void main() {
  Future<void> openSheet(
    WidgetTester tester,
    FakeOutgoingShare outgoing,
  ) async {
    await pumpSafeLinkApp(tester, outgoingShare: outgoing);
    await tapDestination(tester, 'Paramètres');
    final row = find.text('Faire connaître SafeLink');
    await flow.scrollTo(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(InviteSheet), findsOneWidget);
  }

  testWidgets('Paramètres : image carrée et message, envoyés ensemble', (
    tester,
  ) async {
    final outgoing = FakeOutgoingShare();
    await openSheet(tester, outgoing);
    // Aperçu exact de l'image, et du message qui l'accompagne.
    expect(find.text('Vérifiez avant de cliquer.'), findsOneWidget);
    expect(find.textContaining('Salut 👋'), findsOneWidget);

    await sendNow(tester);
    final (png, title) = outgoing.shared.single;
    expect(title, 'Faire connaître SafeLink');
    expect(await pngSize(tester, png), (1080, 1080));
    final text = outgoing.captions.single!;
    expect(text, contains(safeLinkStoreUrl));
    expect(text, contains('gratuit'));
    expect(text, startsWith('Salut 👋'));
    // Jamais de promesse : la règle de ton vaut aussi pour l'invitation.
    for (final word in ['sûr', 'sans danger', 'protég', '100']) {
      expect(text.toLowerCase(), isNot(contains(word)), reason: word);
    }
    // Feuille refermée après l'envoi.
    expect(find.byType(InviteSheet), findsNothing);
  });

  testWidgets('format Statut : image verticale 1080 × 1920', (tester) async {
    final outgoing = FakeOutgoingShare();
    await openSheet(tester, outgoing);
    await tester.tap(find.text('Statut'));
    await tester.pumpAndSettle();
    expect(find.text('Les applis cachées de votre téléphone'), findsOneWidget);
    await sendNow(tester);
    expect(await pngSize(tester, outgoing.shared.single.$1), (1080, 1920));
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
    await sendNow(tester);
    expect(outgoing.shared, hasLength(1));
    expect(find.text('Le partage n’a pas pu s’ouvrir.'), findsOneWidget);
    // La feuille reste ouverte pour réessayer.
    expect(find.byType(InviteSheet), findsOneWidget);
  });

  for (final format in InviteFormat.values) {
    testWidgets('image ${format.name} : rien ne déborde', (tester) async {
      tester.view.physicalSize = format.size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Center(child: InviteVisual(format: format)),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('lien du Play Store de SafeLink', () {
    final uri = Uri.parse(safeLinkStoreUrl);
    expect(uri.host, 'play.google.com');
    expect(uri.queryParameters['id'], 'com.fasosoft.safelink');
  });
}
