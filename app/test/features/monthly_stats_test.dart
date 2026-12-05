import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/history/monthly_stats.dart';
import 'package:safelink_engine/safelink_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _nbsp = ' ';

void main() {
  group('compteurs', () {
    late SharedPreferences prefs;
    late DateTime now;
    late ProviderContainer container;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      now = DateTime(2026, 12, 5, 10);
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          statsClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
    });

    MonthlyStatsController stats() =>
        container.read(monthlyStatsProvider.notifier);

    test('une fois par vérification ; niveau aggravé, jamais adouci', () async {
      await stats().record('a', RiskLevel.uncertain);
      await stats().record('a', RiskLevel.uncertain);
      await stats().record('b', RiskLevel.danger);
      expect(
        container.read(thisMonthStatsProvider),
        const MonthStats(checks: 2, scams: 1),
      );
      await stats().record('a', RiskLevel.attention);
      await stats().record('b', RiskLevel.nothingObvious);
      expect(
        container.read(thisMonthStatsProvider),
        const MonthStats(checks: 2, scams: 1, watch: 1),
      );
      // Entrée illisible : pas une vérification.
      await stats().record('c', RiskLevel.notAnalyzable);
      expect(container.read(thisMonthStatsProvider).checks, 2);
    });

    test('nouveau mois : le précédent devient « mois dernier »', () async {
      await stats().record('a', RiskLevel.danger);
      now = DateTime(2027, 1, 2);
      container.invalidate(statsClockProvider);
      expect(container.read(thisMonthStatsProvider), const MonthStats());
      expect(
        container.read(lastMonthStatsProvider),
        const MonthStats(checks: 1, scams: 1),
      );
      await stats().record('b', RiskLevel.attention);
      // Deux mois gardés au plus.
      now = DateTime(2027, 3, 2);
      container.invalidate(statsClockProvider);
      await stats().record('c', RiskLevel.nothingObvious);
      expect(container.read(monthlyStatsProvider).keys, ['2027-03']);
    });

    test('gardé entre deux lancements ; effacé sur demande', () async {
      await stats().record('a', RiskLevel.danger);
      final again = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          statsClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(again.dispose);
      expect(again.read(thisMonthStatsProvider).scams, 1);
      await stats().clear();
      expect(container.read(thisMonthStatsProvider), const MonthStats());
      expect(prefs.getString(MonthlyStatsController.storageKey), isNull);
    });

    test('seulement des niveaux, jamais de contenu', () async {
      await stats().record('id-1', RiskLevel.danger);
      final stored = prefs.getString(MonthlyStatsController.storageKey)!;
      expect(stored, '{"2026-12":{"id-1":"d"}}');
    });
  });

  testWidgets('vérification faite : bilan sur l’accueil et dans l’historique', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    expect(find.textContaining('Ce mois-ci'), findsNothing);
    await flow.enterText(
      tester,
      'Orange Money : votre compte sera bloqué. Envoyez le code secret au '
      '70 12 34 56 avant 18h.',
    );
    await flow.analyze(tester, 'Vérifier');
    expect(find.textContaining('Ce mois-ci'), findsNothing);
    await tapDestination(tester, 'Accueil');
    final line = find.text(
      'Ce mois-ci$_nbsp: 1 vérification, 1 arnaque repérée',
      skipOffstage: false,
    );
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    await tester.tap(line);
    await tester.pumpAndSettle();
    // Historique coupé : le bilan est là quand même.
    expect(find.textContaining('Votre bilan de'), findsOneWidget);
    expect(find.text('arnaque repérée'), findsOneWidget);
  });
}
