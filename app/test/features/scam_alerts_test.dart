import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/tips/scam_alerts.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../app/back_navigation_test.dart' show pressBack;
import '../helpers/pump_app.dart';

final _now = DateTime.utc(2026, 12, 2, 9);

DataBundle _bundle({DateTime? publishedAt}) => DataBundle(
  version: 1,
  publishedAt: publishedAt ?? DateTime.utc(2026, 12),
  brands: BrandRegistry.embedded.brands,
  scams: [
    ScamAlert(
      id: 'groupe-priere',
      title: 'Faux groupe de prière WhatsApp',
      summary: 'On vous invite dans un groupe, puis on demande le code reçu.',
      signs: const [
        'On demande le code à 6 chiffres',
        'Le message vient d’un proche',
      ],
      since: DateTime(2026, 1, 7),
      source: 'BCLCC, 7 janvier 2026',
    ),
    ScamAlert(
      id: 'investissement',
      title: 'Fausses plateformes d’investissement',
      summary: 'Des gains garantis, puis les retraits sont bloqués.',
      signs: const ['Gains garantis'],
      since: DateTime(2026, 7, 9),
    ),
  ],
);

String _location(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(NavigationBar))).state.uri.path;

void main() {
  test('trop ancien : rien du moment', () {
    expect(scamAlertsMaxAge, const Duration(days: 120));
  });

  testWidgets('sans fichier reçu : ni section ni carte', (tester) async {
    await pumpSafeLinkApp(tester, now: _now);
    expect(
      find.textContaining('Arnaque du moment', skipOffstage: false),
      findsNothing,
    );
    await tapDestination(tester, 'Alertes');
    expect(find.text('Arnaques du moment'), findsNothing);
  });

  testWidgets('Alertes : carrousel, les plus récentes d’abord, fiche, Retour', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, referenceData: _bundle(), now: _now);
    // Plus dans les Conseils (09/12/2026).
    await tapDestination(tester, 'Conseils');
    expect(find.text('Arnaques du moment'), findsNothing);
    await tapDestination(tester, 'Alertes');
    expect(find.text('Arnaques du moment'), findsOneWidget);
    final first = tester.getTopLeft(
      find.text('Fausses plateformes d’investissement'),
    );
    final second = tester.getTopLeft(
      find.text('Faux groupe de prière WhatsApp'),
    );
    expect(first.dx, lessThan(second.dx));

    await tester.ensureVisible(find.text('Faux groupe de prière WhatsApp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Faux groupe de prière WhatsApp'));
    await tester.pumpAndSettle();
    expect(_location(tester), '/alertes/arnaques/groupe-priere');
    expect(
      find.text('Signalée le 07/01/2026 · BCLCC, 7 janvier 2026'),
      findsOneWidget,
    );
    expect(find.text('On demande le code à 6 chiffres'), findsOneWidget);
    expect(find.text('Comment la reconnaître'), findsOneWidget);

    await pressBack(tester);
    expect(_location(tester), '/alertes');
  });

  testWidgets('Accueil : la plus récente, ouverte dans l’Accueil', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester, referenceData: _bundle(), now: _now);
    final row = find.text('Fausses plateformes d’investissement');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    expect(find.text('Arnaque du moment'), findsOneWidget);
    expect(find.text('Signalée le 09/07/2026'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(_location(tester), '/accueil/arnaques/investissement');
    await pressBack(tester);
    expect(_location(tester), '/accueil');
  });

  testWidgets('fichier publié il y a plus de 120 jours : rien', (tester) async {
    await pumpSafeLinkApp(
      tester,
      referenceData: _bundle(publishedAt: DateTime.utc(2026, 7)),
      now: _now,
    );
    await tapDestination(tester, 'Alertes');
    expect(find.text('Arnaques du moment'), findsNothing);
  });

  testWidgets('alerte retirée : expliqué', (tester) async {
    await pumpSafeLinkApp(tester, referenceData: _bundle(), now: _now);
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .go('/conseils/arnaques/disparue');
    await tester.pumpAndSettle();
    expect(find.text('Cette alerte n’est plus publiée.'), findsOneWidget);
  });

  testWidgets('écran lisible en 320 dp à 200 %', (tester) async {
    await pumpSafeLinkApp(
      tester,
      referenceData: _bundle(),
      now: _now,
      size: const Size(320, 640),
      textScale: 2,
    );
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .go('/conseils/arnaques/groupe-priere');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Faux groupe de prière WhatsApp'), findsOneWidget);
  });
}
