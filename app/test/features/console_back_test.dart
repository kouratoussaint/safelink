// Retour (bouton du téléphone ou geste) dans la console d'administration :
// un écran ouvert par-dessus se ferme, le mode « Sélectionner » se quitte,
// une partie ramène à l'accueil de la console, et seulement ensuite on
// revient aux Paramètres. Une alerte en cours de rédaction n'est pas
// perdue sans confirmation.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/features/admin/admin_console.dart';

import '../helpers/pump_app.dart';
import 'admin_console_test.dart';
import 'analysis_flow_test.dart' as flow;

/// Retour du système (bouton ou geste d'Android).
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Nom de l'onglet affiché en titre de la console.
Finder consoleScreen(String name) =>
    find.descendant(of: find.byType(Semantics), matching: find.text(name));

/// Accueil de la console (cartes), aucune partie ouverte.
bool onConsoleHome() =>
    find.text('Gérer').evaluate().isNotEmpty &&
    find.byType(ConsoleSectionScreen).evaluate().isEmpty;

bool inSection() => find.byType(ConsoleSectionScreen).evaluate().isNotEmpty;

/// Geste Retour d'Android (glisser depuis le bord), avec les transitions
/// « Retour prédictif ».
Future<void> backGesture(WidgetTester tester) async {
  const codec = StandardMethodCodec();
  Future<void> send(String method, [Object? args]) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.backGesture.name,
        codec.encodeMethodCall(MethodCall(method, args)),
        (_) {},
      );
  final event = <String, Object?>{
    'touchOffset': <double>[5, 400],
    'progress': 0.0,
    'swipeEdge': 0,
  };
  await send('startBackGesture', event);
  await tester.pump();
  await send('updateBackGestureProgress', {...event, 'progress': 0.5});
  await tester.pump();
  await send('commitBackGesture');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('geste Retour depuis une partie : accueil de la console', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Alertes');
    expect(find.byType(ConsoleSectionScreen), findsOneWidget);
    await backGesture(tester);
    expect(find.byType(ConsoleSectionScreen), findsNothing);
    expect(find.text('Gérer'), findsOneWidget);
  });

  testWidgets('geste Retour : examen d’un signalement puis partie', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    await tester.tap(find.byType(AlertRow).first);
    await tester.pumpAndSettle();
    expect(find.byType(ReportReviewScreen), findsOneWidget);
    await backGesture(tester);
    expect(find.byType(ReportReviewScreen), findsNothing);
    expect(find.byType(ConsoleSectionScreen), findsOneWidget);
    await backGesture(tester);
    expect(find.text('Gérer'), findsOneWidget);
  });

  testWidgets('tirer pour actualiser : la liste reste affichée', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    expect(find.byType(AlertRow), findsWidgets);
    await tester.fling(find.byType(AlertRow).first, const Offset(0, 400), 1200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(AlertRow), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.byType(AlertRow), findsWidgets);
  });

  testWidgets('une partie ramène à l’accueil, puis on quitte la console', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Alertes');
    expect(inSection(), isTrue);

    await systemBack(tester);
    expect(onConsoleHome(), isTrue);
    // La liste est restée là où était la carte : on remonte en haut.
    await tester.fling(find.text('Gérer'), const Offset(0, 800), 2000);
    await tester.pumpAndSettle();
    expect(find.text('Bonjour, admin'), findsOneWidget);

    await systemBack(tester);
    expect(find.text('Gérer'), findsNothing);
    // Retour aux Paramètres, où la carte de la console attend.
    expect(find.text('Console d’administration'), findsOneWidget);
  });

  testWidgets('Retour quitte d’abord le mode « Sélectionner »', (tester) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    await tester.tap(find.text('Sélectionner'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('1 sélectionné'), findsOneWidget);

    await systemBack(tester);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('Sélectionner'), findsOneWidget);
    expect(inSection(), isTrue);

    // Le Retour suivant ramène à l'accueil, comme depuis toute partie.
    await systemBack(tester);
    expect(onConsoleHome(), isTrue);
  });

  testWidgets('examen : Retour garde l’onglet Signalements', (tester) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    await tester.tap(find.byType(AlertRow).first);
    await tester.pumpAndSettle();
    expect(find.byType(ReportReviewScreen), findsOneWidget);

    // Rien de modifié : on revient sans question.
    await systemBack(tester);
    expect(find.byType(ReportReviewScreen), findsNothing);
    expect(find.text('Sélectionner'), findsOneWidget);
  });

  testWidgets('examen : une alerte modifiée n’est pas perdue sans accord', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Signalements');
    await tester.tap(find.byType(AlertRow).first);
    await tester.pumpAndSettle();
    final title = find.descendant(
      of: find.byType(ReportReviewScreen),
      matching: find.byType(TextField),
    );
    // Le titre proposé, sous l'analyse jointe et l'enquête.
    await scrollIn<ReportReviewScreen>(
      tester,
      find.text('Arnaque à l’argent mobile signalée'),
    );
    await tester.enterText(title.first, 'Faux agent qui demande le code');
    await tester.pumpAndSettle();

    await systemBack(tester);
    expect(find.text('Abandonner cette alerte\u00a0?'), findsOneWidget);
    await tester.tap(find.text('Continuer l’examen'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportReviewScreen), findsOneWidget);
    expect(find.text('Faux agent qui demande le code'), findsOneWidget);

    // La flèche en haut pose la même question.
    final arrow = find.descendant(
      of: find.byType(ReportReviewScreen),
      matching: find.byTooltip('Retour'),
    );
    await tester.ensureVisible(arrow);
    await tester.pumpAndSettle();
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportReviewScreen), findsNothing);
    expect(find.text('Sélectionner'), findsOneWidget);
  });

  testWidgets('fiche d’un compte : Retour revient aux Comptes', (tester) async {
    await pumpSafeLinkApp(tester, communityTransport: adminServer());
    await openConsole(tester);
    await openTab(tester, 'Comptes');
    await flow.scrollTo(tester, find.text('Awa'));
    await tester.tap(find.text('Awa'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountDetailScreen), findsOneWidget);

    await systemBack(tester);
    expect(find.byType(AccountDetailScreen), findsNothing);
    expect(inSection(), isTrue);
    expect(find.text('Awa'), findsOneWidget);
    // Toujours dans Comptes : le Retour suivant mène à l'accueil.
    await systemBack(tester);
    expect(onConsoleHome(), isTrue);
  });
}
