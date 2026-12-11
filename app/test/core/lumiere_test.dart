import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/contrast.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';

// DA « SafeLink Lumière — Console » : jetons et composants.

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: child,
        ),
      ),
    ),
  );
  // Les chiffres montent jusqu'à leur valeur (lot E).
  await tester.pumpAndSettle();
}

void main() {
  group('jetons', () {
    const t = LumiereTokens.light;

    test('textes lisibles (4,5:1) sur la tuile et le fond', () {
      for (final (name, fg) in [
        ('encre', t.ink),
        ('encre-2', t.ink2),
        ('encre-3', t.ink3),
        ('atténué', t.muted),
        ('accent', t.accent),
        ('danger', t.danger),
        ('attention', t.attention),
        ('succès', t.success),
        ('info', t.info),
        ('violet', t.violet),
      ]) {
        for (final bg in [t.tile, t.background]) {
          expect(
            contrastRatio(fg, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$name sur $bg',
          );
        }
      }
    });

    test('chaque famille se lit sur son fond doux', () {
      for (final (name, fg, bg) in [
        ('danger', t.danger, t.dangerSoft),
        ('attention', t.attention, t.attentionSoft),
        ('succès', t.success, t.successSoft),
        ('info', t.info, t.infoSoft),
        ('violet', t.violet, t.violetSoft),
        ('onglet actif', t.accentStrong, t.mint),
        ('filtre inactif', t.ink3, t.hollow),
        ('bouton principal', t.tile, t.accent),
      ]) {
        expect(contrastRatio(fg, bg), greaterThanOrEqualTo(4.5), reason: name);
      }
    });

    test('le thème expose les jetons', () {
      expect(AppTheme.light.extension<LumiereTokens>(), LumiereTokens.light);
      expect(AppTheme.dark.extension<LumiereTokens>(), LumiereTokens.dark);
    });
  });

  testWidgets('tuile : chiffre, libellé, tendance neutre', (tester) async {
    await _pump(
      tester,
      const StatTile(
        value: '128',
        label: 'Signalements reçus',
        icon: SafeIcons.inbox,
        family: IconFamily.amber,
        trend: -12,
      ),
    );
    expect(find.text('128'), findsOneWidget);
    expect(find.text('↘ 12 %'), findsOneWidget);
    expect(find.bySemanticsLabel('Signalements reçus : 128'), findsOneWidget);
  });

  testWidgets('grille bento : deux par rangée, une cellule large', (
    tester,
  ) async {
    await _pump(
      tester,
      const BentoGrid(
        children: [
          StatTile(value: '1', label: 'A'),
          StatTile(value: '2', label: 'B'),
          WideCell(StatTile(value: '3', label: 'C')),
          StatTile(value: '4', label: 'D'),
        ],
      ),
    );
    final a = tester.getRect(find.text('1'));
    final b = tester.getRect(find.text('2'));
    final c = tester.getRect(find.text('3'));
    expect(a.top, b.top);
    expect(b.left, greaterThan(a.left));
    expect(c.top, greaterThan(a.top));
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('ligne d’alerte : gravité écrite, titre, méta, touchable', (
    tester,
  ) async {
    var tapped = false;
    await _pump(
      tester,
      GroupedBlock(
        label: 'Aujourd’hui',
        children: [
          AlertRow(
            thumb: const AlertThumb(
              severity: Severity.danger,
              typeIcon: SafeIcons.sms,
              bubble: 'Félicitations, vous avez gagné 500 000 F',
            ),
            severity: Severity.danger,
            severityWord: 'Danger',
            title: 'Faux gain Orange',
            description: 'Ne composez aucun code.',
            tags: const ['Signalé 3 fois'],
            meta: '10:24 · 3 personnes',
            onTap: () => tapped = true,
          ),
        ],
      ),
    );
    expect(find.text('AUJOURD’HUI'), findsOneWidget);
    expect(find.text('DANGER'), findsOneWidget);
    expect(find.text('Signalé 3 fois'), findsOneWidget);
    await tester.tap(find.text('Faux gain Orange'));
    expect(tapped, isTrue);
  });

  testWidgets('avatar : initiales et badge de rôle', (tester) async {
    expect(AccountAvatar.initialsOf('Awa Ouédraogo'), 'AO');
    expect(AccountAvatar.initialsOf('admin@fasosoft.com'), 'AF');
    await _pump(
      tester,
      const AccountAvatar(
        name: 'Awa Ouédraogo',
        role: AvatarRole.moderator,
        roleLabel: 'Modo',
      ),
    );
    expect(find.text('AO'), findsOneWidget);
    expect(find.text('Modo'), findsOneWidget);
    expect(find.bySemanticsLabel('Awa Ouédraogo, Modo'), findsOneWidget);
  });

  testWidgets('filtres : segmenté avec compteurs, puces', (tester) async {
    var segment = 'all';
    var chip = 1;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Column(
          children: [
            SegmentedFilter<String>(
              choices: const [
                (value: 'all', label: 'Toutes', count: 12),
                (value: 'msg', label: 'Messages', count: 5),
                (value: 'img', label: 'Captures', count: 2),
              ],
              selected: segment,
              onChanged: (v) => setState(() => segment = v),
            ),
            ChipFilters<int>(
              choices: const [
                (value: 1, label: 'À examiner', count: null),
                (value: 2, label: 'Validés', count: null),
              ],
              selected: chip,
              onChanged: (v) => setState(() => chip = v),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Messages'));
    await tester.tap(find.text('Validés'));
    await tester.pump();
    expect(segment, 'msg');
    expect(chip, 2);
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('onglets de la console : l’onglet touché devient actif', (
    tester,
  ) async {
    final controller = TabController(length: 3, vsync: const TestVSync());
    addTearDown(controller.dispose);
    await _pump(
      tester,
      ConsoleTabs(
        controller: controller,
        tabs: const [
          (icon: SafeIcons.tune, label: 'Résumé', badge: null),
          (icon: SafeIcons.inbox, label: 'Signalements', badge: 4),
          (icon: SafeIcons.notificationsActive, label: 'Alertes', badge: null),
        ],
      ),
    );
    expect(find.text('4'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Alertes'));
    await tester.pumpAndSettle();
    expect(controller.index, 2);
  });

  testWidgets('graphiques : pic en valeur, légende avec valeurs', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        children: [
          SeriesBars(values: [1, 7, 3], labels: ['L', 'M', 'M']),
          StackedBar(
            entries: [
              (label: 'Messages', value: 6),
              (label: 'Liens', value: 3),
              (label: 'Applis', value: 0),
            ],
          ),
          RankBars(
            entries: [
              (label: 'Orange Money', value: 9),
              (label: 'Moov Money', value: 4),
            ],
          ),
          RoundIconButton(
            icon: SafeIcons.arrowBack,
            tooltip: 'Retour',
            onPressed: null,
          ),
        ],
      ),
    );
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Liens'), findsOneWidget);
    expect(find.text('Applis'), findsNothing);
    expect(find.bySemanticsLabel('Orange Money : 9'), findsOneWidget);
    expect(find.byTooltip('Retour'), findsOneWidget);
  });
}
