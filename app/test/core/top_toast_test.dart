import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/admin/admin_console.dart';
import 'package:safelink/features/history/history_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

void main() {
  testWidgets(
    'les messages s’affichent en haut et laissent passer les doigts',
    (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => TopToastHost(child: child!),
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  const SizedBox(height: 40),
                  SizedBox(
                    height: 160,
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => tapped++,
                      child: const Text('Dessous'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Toaster.of(context)
                        .showSnackBar(const SnackBar(content: Text('Bonjour'))),
                    child: const Text('Montrer'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Montrer'));
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(find.text('Bonjour')).dy;
      expect(top, lessThan(200), reason: 'en haut de l’écran');

      // Le message couvre le bouton : le toucher passe quand même.
      await tester.tapAt(
        Offset(200, tester.getCenter(find.text('Bonjour')).dy),
      );
      expect(tapped, 1);

      // Il disparaît tout seul.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Bonjour'), findsNothing);
    },
  );

  test('délai moyen d’examen en minutes', () {
    final l10n = lookupAppLocalizations(const Locale('fr'));
    expect(reviewDelayText(0.3, l10n), '18 min');
    expect(reviewDelayText(0.001, l10n), '1 min');
    expect(reviewDelayText(2.09, l10n), '2 h 05');
  });

  test('période « Ce mois-ci » : depuis le 1er du mois', () {
    final now = DateTime(2026, 12, 9, 10);
    expect(
      HistoryPeriod.thisMonth.contains(DateTime(2026, 12, 1, 8).toUtc(), now),
      isTrue,
    );
    expect(
      HistoryPeriod.thisMonth.contains(DateTime(2026, 11, 30, 22).toUtc(), now),
      isFalse,
    );
  });
}
