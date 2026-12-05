import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/tips/quiz.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

void main() {
  group('question de la semaine', () {
    test('change le lundi, reste la même toute la semaine', () {
      final monday = DateTime(2026, 12, 7, 8);
      final sunday = DateTime(2026, 12, 13, 22);
      expect(quizWeek(monday), quizWeek(sunday));
      expect(quizWeek(DateTime(2026, 12, 14)), quizWeek(monday) + 1);
      expect(quizQuestionFor(monday), same(quizQuestionFor(sunday)));
    });

    test('toutes les questions passent, puis on recommence', () {
      final start = DateTime(2026, 12, 7);
      final seen = {
        for (var i = 0; i < quizQuestions.length; i++)
          quizQuestionFor(start.add(Duration(days: 7 * i))).id,
      };
      expect(seen, hasLength(quizQuestions.length));
    });

    test('textes présents et jamais de promesse', () {
      final l10n = lookupAppLocalizations(const Locale('fr'));
      for (final q in quizQuestions) {
        final all = '${q.text(l10n)} ${q.explain(l10n)}'.toLowerCase();
        expect(q.text(l10n), isNotEmpty);
        for (final word in ['sans danger', 'sans risque', 'fiable', '100 %']) {
          expect(all, isNot(contains(word)), reason: '${q.id} : $word');
        }
        // La réponse annoncée correspond à l'explication.
        expect(q.explain(l10n).startsWith('Arnaque'), q.scam, reason: q.id);
      }
    });

    test('une seule réponse par semaine, gardée sur le téléphone', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final week = DateTime(2026, 12, 7, 10);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          quizClockProvider.overrideWithValue(() => week),
        ],
      );
      addTearDown(container.dispose);
      final question = quizQuestionFor(week);
      await container.read(quizProvider.notifier).answer(scam: question.scam);
      await container.read(quizProvider.notifier).answer(scam: !question.scam);
      expect(container.read(quizProvider), {quizWeek(week): true});
      expect(prefs.getString(QuizController.storageKey), isNotNull);
    });
  });

  testWidgets('Conseils : répondre, voir l’explication et le score', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    await tapDestination(tester, 'Conseils');
    expect(find.text('Question de la semaine'), findsOneWidget);
    final scam = find.text('C’est une arnaque');
    await flow.scrollTo(tester, scam);
    await tester.tap(scam);
    await tester.pumpAndSettle();
    expect(scam, findsNothing);
    expect(find.textContaining('Prochaine question lundi.'), findsOneWidget);
  });
}
