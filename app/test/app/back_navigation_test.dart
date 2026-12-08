import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/shell.dart';
import 'package:safelink/features/help/help_screen.dart';

import '../helpers/pump_app.dart';

const exitMessage = 'Appuyez de nouveau sur Retour pour quitter SafeLink';

/// Simule le bouton Retour d'Android : même message que celui envoyé par le
/// système à Flutter.
Future<void> pressBack(WidgetTester tester) async {
  final message = const JSONMethodCodec().encodeMethodCall(
    const MethodCall('popRoute'),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    message,
    (_) {},
  );
  await tester.pumpAndSettle();
}

/// Écran affiché : titre de la barre d'application visible.
String currentTitle(WidgetTester tester) {
  final titles = find.descendant(
    of: find.byType(AppBar),
    matching: find.byType(Text),
  );
  return tester.widgetList<Text>(titles.hitTestable()).first.data ?? '';
}

/// Adresse de l'écran affiché.
String location(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(NavigationBar))).state.uri.path;

/// Onglet sélectionné dans la barre de navigation.
int selectedTab(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

/// Touche un lien de l'aide, en faisant défiler l'aide.
Future<void> tapHelpLink(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(
    find.text(label),
    200,
    scrollable: find
        .descendant(
          of: find.byType(HelpScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  late List<String> exits;

  setUp(() => exits = []);

  Future<void> pump(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exits.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpSafeLinkApp(tester);
  }

  testWidgets('Retour ferme d’abord l’écran ouvert dans l’onglet', (
    tester,
  ) async {
    await pump(tester);
    await openAbout(tester);
    expect(currentTitle(tester), 'À propos');

    await pressBack(tester);
    expect(currentTitle(tester), 'Aide et informations');
    await pressBack(tester);
    expect(currentTitle(tester), 'Paramètres');
    expect(exits, isEmpty);
  });

  testWidgets('Retour remonte les onglets visités jusqu’à l’Accueil', (
    tester,
  ) async {
    await pump(tester);
    await tapDestination(tester, 'Historique');
    await tapDestination(tester, 'Conseils');
    await tapDestination(tester, 'Paramètres');

    await pressBack(tester);
    expect(currentTitle(tester), 'Conseils');
    await pressBack(tester);
    expect(currentTitle(tester), 'Historique');
    await pressBack(tester);
    expect(find.text('Vérifiez avant de cliquer.'), findsOneWidget);
    expect(exits, isEmpty);
  });

  testWidgets('l’aide ouverte depuis l’Accueil revient à l’Accueil', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Aide'));
    await tester.pumpAndSettle();
    expect(currentTitle(tester), 'Aide');

    await pressBack(tester);
    expect(find.text('Vérifiez avant de cliquer.'), findsOneWidget);
  });

  testWidgets('Astuce « vérifiez sans ouvrir SafeLink » › Conseils : Retour '
      'revient à l’aide, puis à l’Accueil', (tester) async {
    await pump(tester);
    final tip = find.textContaining('vérifiez sans ouvrir SafeLink');
    await tester.ensureVisible(tip);
    await tester.pumpAndSettle();
    await tester.tap(tip);
    await tester.pumpAndSettle();
    expect(location(tester), '/accueil/aide');

    await tapHelpLink(tester, 'Conseils contre les arnaques');
    expect(location(tester), '/accueil/aide/conseils');
    expect(selectedTab(tester), 0, reason: 'on reste dans l’Accueil');
    await tester.tap(find.text('Déjà piégé\u00a0? Que faire'));
    await tester.pumpAndSettle();
    expect(location(tester), '/accueil/aide/conseils/victime');

    await pressBack(tester);
    expect(location(tester), '/accueil/aide/conseils');
    await pressBack(tester);
    expect(location(tester), '/accueil/aide');
    expect(currentTitle(tester), 'Aide');
    await pressBack(tester);
    expect(location(tester), '/accueil');
    expect(find.text(exitMessage), findsNothing);
    await pressBack(tester);
    expect(find.text(exitMessage), findsOneWidget);
    expect(exits, isEmpty);
    await tester.pump(AppShell.exitConfirmationDelay);
    await tester.pumpAndSettle();
  });

  testWidgets('l’aide ouverte depuis les Paramètres y revient', (tester) async {
    await pump(tester);
    await openSettings(tester, SettingsSection.info);
    await tester.scrollUntilVisible(find.text('Aide'), 200);
    await tester.tap(find.text('Aide'));
    await tester.pumpAndSettle();
    expect(location(tester), '/parametres/infos/aide');
    expect(selectedTab(tester), 4, reason: 'on reste dans les Paramètres');

    await tapHelpLink(tester, 'Confidentialité\u00a0: ce qui est envoyé');
    expect(location(tester), '/parametres/infos/aide/confidentialite');
    await pressBack(tester);
    expect(currentTitle(tester), 'Aide');
    await pressBack(tester);
    expect(currentTitle(tester), 'Aide et informations');
    await pressBack(tester);
    expect(currentTitle(tester), 'Paramètres');
    await pressBack(tester);
    expect(find.text('Vérifiez avant de cliquer.'), findsOneWidget);
    expect(exits, isEmpty);
  });

  testWidgets('un écran ouvert puis un autre onglet : retours successifs', (
    tester,
  ) async {
    await pump(tester);
    await openAbout(tester);
    await tapDestination(tester, 'Conseils');

    await pressBack(tester);
    expect(currentTitle(tester), 'À propos');
    await pressBack(tester);
    expect(currentTitle(tester), 'Aide et informations');
    await pressBack(tester);
    expect(currentTitle(tester), 'Paramètres');
    await pressBack(tester);
    expect(find.text('Vérifiez avant de cliquer.'), findsOneWidget);
    expect(exits, isEmpty);
  });

  testWidgets('onglet Alertes : Retour revient à l’onglet précédent', (
    tester,
  ) async {
    await pump(tester);
    await tapDestination(tester, 'Paramètres');
    await tapDestination(tester, 'Alertes');
    expect(currentTitle(tester), 'Alertes');
    await pressBack(tester);
    expect(currentTitle(tester), 'Paramètres');
    await pressBack(tester);
    expect(find.text('Vérifiez avant de cliquer.'), findsOneWidget);
    expect(exits, isEmpty);
  });

  testWidgets('sur l’Accueil, deux appuis rapprochés ferment l’application', (
    tester,
  ) async {
    await pump(tester);

    await pressBack(tester);
    expect(find.text(exitMessage), findsOneWidget);
    expect(exits, isEmpty, reason: 'le premier appui ne ferme pas');

    await tester.pump(const Duration(milliseconds: 800));
    await pressBack(tester);
    expect(exits, hasLength(1), reason: 'le second appui ferme');

    await tester.pump(AppShell.exitConfirmationDelay);
  });

  testWidgets('un second appui trop tardif ne ferme pas l’application', (
    tester,
  ) async {
    await pump(tester);

    await pressBack(tester);
    await tester.pump(
      AppShell.exitConfirmationDelay + const Duration(milliseconds: 100),
    );
    await tester.pumpAndSettle();

    await pressBack(tester);
    expect(exits, isEmpty);
    expect(find.text(exitMessage), findsOneWidget, reason: 'message réaffiché');

    await tester.pump(AppShell.exitConfirmationDelay);
    await tester.pumpAndSettle();
  });

  testWidgets('changer d’onglet annule la demande de fermeture', (
    tester,
  ) async {
    await pump(tester);

    await pressBack(tester);
    await tapDestination(tester, 'Conseils');
    await pressBack(tester);
    expect(find.text('Vérifiez avant de cliquer.'), findsOneWidget);
    await pressBack(tester);
    expect(exits, isEmpty, reason: 'il faut de nouveau deux appuis');

    await tester.pump(AppShell.exitConfirmationDelay);
    await tester.pumpAndSettle();
  });
}
