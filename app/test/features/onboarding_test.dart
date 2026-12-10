import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/onboarding/onboarding_controller.dart';
import 'package:safelink/features/online/online_controller.dart';

import '../helpers/pump_app.dart';

Future<void> tapButton(WidgetTester tester, String label) async {
  await tester.tap(
    find.ancestor(
      of: find.text(label),
      matching: find.bySubtype<ButtonStyleButton>(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await tester.pumpAndSettle();
}

Future<void> toLastStep(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tapButton(tester, 'Suivant');
  }
}

void main() {
  testWidgets('mission, limites, confidentialité, puis vérification en ligne', (
    tester,
  ) async {
    final prefs = await pumpSafeLinkApp(tester, onboarded: false, online: null);
    expect(find.text('Vérifiez avant de cliquer'), findsOneWidget);
    expect(find.text('Étape 1 sur 5'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      find.text('Gratuit et sans publicité · Une appli de FasoSoft'),
      findsOneWidget,
    );

    await tapButton(tester, 'Suivant');
    expect(find.text('Un deuxième avis, pas une garantie'), findsOneWidget);
    expect(
      find.textContaining('Une arnaque toute nouvelle peut passer inaperçue'),
      findsOneWidget,
    );
    expect(
      find.textContaining('vérifier, ce n’est pas cliquer'),
      findsOneWidget,
    );

    await tapButton(tester, 'Suivant');
    expect(find.text('Vos messages restent chez vous'), findsOneWidget);
    expect(
      find.textContaining('seul le strict nécessaire est envoyé'),
      findsOneWidget,
    );

    await tapButton(tester, 'Suivant');
    expect(find.text('Vérification en ligne activée'), findsOneWidget);
    expect(
      find.textContaining('Seul le nom du site est envoyé'),
      findsOneWidget,
    );
    expect(find.textContaining('Quad9 et Cloudflare'), findsOneWidget);
    expect(prefs.getBool(OnboardingController.storageKey), isNull);

    await tapButton(tester, 'Continuer');
    expect(prefs.getString(OnlineChoiceController.storageKey), 'enabled');
    expect(find.text('Étape 5 sur 5'), findsOneWidget);
    expect(find.text('Essayez une fois'), findsOneWidget);
    expect(find.textContaining('tombola Orange Money'), findsOneWidget);
    expect(prefs.getBool(OnboardingController.storageKey), isNull);

    // Premier essai : le vrai moteur trouve l'arnaque.
    await tapButton(tester, 'Vérifier ce message');
    expect(find.text('Danger\u00a0!'), findsOneWidget);
    expect(find.text('Bravo, vous savez vérifier\u00a0!'), findsOneWidget);
    expect(find.textContaining('personne de sérieux'), findsOneWidget);
    expect(find.text('Passer'), findsNothing);

    await tapButton(tester, 'Commencer');
    expect(find.text('Lien ou message'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(prefs.getBool(OnboardingController.storageKey), isTrue);
  });

  testWidgets('le premier essai peut être passé', (tester) async {
    final prefs = await pumpSafeLinkApp(tester, onboarded: false, online: null);
    await toLastStep(tester);
    await tapButton(tester, 'Continuer');
    await tapButton(tester, 'Passer');
    expect(find.text('Lien ou message'), findsOneWidget);
    expect(prefs.getBool(OnboardingController.storageKey), isTrue);
  });

  testWidgets('« Rester hors ligne » est retenu', (tester) async {
    final prefs = await pumpSafeLinkApp(tester, onboarded: false, online: null);
    await toLastStep(tester);
    await tapButton(tester, 'Rester hors ligne');
    expect(prefs.getString(OnlineChoiceController.storageKey), 'disabled');
    expect(find.text('Essayez une fois'), findsOneWidget);
  });

  testWidgets('Retour revient à l’étape précédente', (tester) async {
    await pumpSafeLinkApp(tester, onboarded: false);
    await tapButton(tester, 'Suivant');
    expect(find.text('Étape 2 sur 5'), findsOneWidget);
    await pressBack(tester);
    expect(find.text('Étape 1 sur 5'), findsOneWidget);
  });

  testWidgets('les étapes se parcourent aussi d’un glissement', (tester) async {
    await pumpSafeLinkApp(tester, onboarded: false);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Étape 2 sur 5'), findsOneWidget);
  });

  testWidgets('une fois vue, la présentation n’est plus montrée', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    expect(find.text('Étape 1 sur 5'), findsNothing);
    expect(find.text('Lien ou message'), findsOneWidget);
  });
}
