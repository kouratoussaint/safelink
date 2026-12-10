import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/features/account/rewards.dart';
import 'package:safelink/features/account/rewards_views.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Badges sur tuiles blanches, comme sur la maquette « Badges ».
void main() {
  testWidgets('tuiles blanches, « Obtenu » ou la progression', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('fr'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(20),
            child: BadgesGrid(stats: RewardStats(validated: 2)),
          ),
        ),
      ),
    );
    // Premier pas obtenu ; Œil de lynx à 2 sur 5 ; quiz bientôt.
    expect(find.text('Obtenu'), findsWidgets);
    expect(find.text('2/5'), findsOneWidget);
    expect(find.text('Bientôt'), findsOneWidget);
    final tiles = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox));
    final white = tiles.where(
      (box) =>
          box.decoration is BoxDecoration &&
          (box.decoration as BoxDecoration).color == LumiereTokens.light.tile,
    );
    expect(white.length, RewardBadge.values.length);
  });
}
