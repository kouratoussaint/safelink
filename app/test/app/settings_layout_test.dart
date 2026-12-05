import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/history_store.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../features/analysis_flow_test.dart' as flow;
import '../helpers/pump_app.dart';

const _relay = 'https://ia.exemple/v1/avis';

HistoryEntry _entry(String id, DateTime at) => HistoryEntry(
  id: id,
  kind: HistoryKind.link,
  level: RiskLevel.uncertain,
  verdictCode: 'INCONCLUSIVE',
  analyzedAt: at,
  rulesVersion: 'test',
  signalCodes: const [],
  details: const HistoryDetails(domain: 'exemple.bf', links: [], signals: []),
);

void main() {
  testWidgets('groupes dans l’ordre, état de SafeLink en tête', (tester) async {
    await pumpSafeLinkApp(
      tester,
      aiRelayUrl: _relay,
      online: OnlineChoice.enabled,
    );
    await tapDestination(tester, 'Paramètres');
    expect(find.text('État de SafeLink'), findsOneWidget);
    expect(find.text('Vérification en ligne'), findsOneWidget);
    expect(find.text('Activée'), findsOneWidget);
    expect(find.text('Audit approfondi (IA)'), findsOneWidget);
    final labels = [
      'Vérifications',
      'Voix et affichage',
      'Raccourcis',
      'Mes données',
      'Aide et informations',
    ];
    double top(String label) =>
        tester.getTopLeft(find.text(label, skipOffstage: false)).dy;
    for (final label in labels) {
      await flow.scrollTo(tester, find.text(label));
    }
    // Dans l'ordre du haut vers le bas.
    await tester.dragUntilVisible(
      find.text('État de SafeLink'),
      find.byType(ListView).first,
      const Offset(0, 300),
    );
    await tester.pumpAndSettle();
    expect(top('État de SafeLink'), lessThan(top('Vérifications')));
  });

  testWidgets('sans vérification en ligne : audit grisé, expliqué', (
    tester,
  ) async {
    final prefs = await pumpSafeLinkApp(tester, aiRelayUrl: _relay);
    await tapDestination(tester, 'Paramètres');
    expect(find.text('Désactivée'), findsOneWidget);
    final audit = find.widgetWithText(SwitchListTile, 'Audit approfondi');
    await flow.scrollTo(tester, audit);
    expect(tester.widget<SwitchListTile>(audit).onChanged, isNull);
    expect(
      find.descendant(
        of: audit,
        matching: find.text('Activez d’abord la vérification en ligne.'),
      ),
      findsOneWidget,
    );
    // Le choix de l'utilisateur n'est pas changé pour autant.
    expect(prefs.getBool(AiChoiceController.storageKey), isNull);
  });

  testWidgets('garder les vérifications 1 mois : les anciennes s’effacent', (
    tester,
  ) async {
    final backend = MemoryHistoryBackend();
    final store = await backend.open();
    final now = DateTime.now().toUtc();
    await store.add(_entry('recent', now.subtract(const Duration(days: 3))));
    await store.add(_entry('ancien', now.subtract(const Duration(days: 60))));
    final prefs = await pumpSafeLinkApp(
      tester,
      historyBackend: backend,
      preferences: {HistoryChoiceController.storageKey: 'enabled'},
    );
    await tapDestination(tester, 'Paramètres');
    final dropdown = find.byType(DropdownButton<HistoryRetention>);
    await flow.scrollTo(tester, dropdown);
    expect(find.text('Toujours'), findsOneWidget);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 mois').last);
    await tester.pumpAndSettle();
    expect(prefs.getString(HistoryRetentionController.storageKey), 'month');
    expect([for (final e in await store.entries()) e.id], ['recent']);
  });
}
