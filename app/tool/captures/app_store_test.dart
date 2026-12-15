// Captures de la fiche App Store (lot i4), rendues par l'appli elle-même
// avec ses vraies polices, comme sur iPhone : 440 × 956 points × 3 =
// 1320 × 2868 pixels (iPhone à grand écran). Lancer depuis app/ :
//   flutter test tool/captures/app_store_test.dart --update-goldens
// Images : tool/captures/sortie/*.png ; mise en page par
// tools/ios/captures_app_store.py.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/platform/platform_features.dart';

import '../../test/features/analysis_flow_test.dart' as flow;
import '../../test/helpers/fake_community.dart';
import '../../test/helpers/pump_app.dart';

const _size = Size(440, 956);

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final file in files) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(file).readAsBytesSync())),
    );
  }
  await loader.load();
}

Future<void> _fonts() async {
  const jakarta = 'assets/fonts/PlusJakartaSans';
  await _font('PlusJakartaSans', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      '$jakarta-$w.ttf',
  ]);
  await _font('PhosphorDuotone', ['assets/fonts/Phosphor-Duotone.ttf']);
  final sdk =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/flutter';
  final material = '$sdk/bin/cache/artifacts/material_fonts';
  await _font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
  for (final family in [
    'Roboto',
    '.SF UI Text',
    '.SF UI Display',
    'CupertinoSystemText',
    'CupertinoSystemDisplay',
  ]) {
    await _font(family, [
      '$material/Roboto-Regular.ttf',
      '$material/Roboto-Medium.ttf',
      '$material/Roboto-Bold.ttf',
    ]);
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp).first,
    matchesGoldenFile('sortie/$name.png'),
  );
}

Future<void> _start(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  await pumpSafeLinkApp(
    tester,
    size: _size,
    expert: false,
    preferences: prefs,
    platformFeatures: const PlatformFeatures(TargetPlatform.iOS),
    communityTransport: FakeCommunityTransport({
      'GET /rest/v1/alerts': (
        200,
        [
          alertJson(
            title: 'Faux bonus Orange Money',
            reportsCount: 12,
            confirmations: 37,
            publishedAt: '2026-12-15T08:10:00Z',
          ),
          {
            ...alertJson(
              id: '22222222-2222-2222-2222-222222222222',
              title: 'Faux recrutement par WhatsApp',
              kind: 'message',
              element: 'Bonjour, vous êtes retenu pour un emploi…',
              excerpt:
                  'Payez 10 000 FCFA de frais de dossier pour confirmer '
                  'votre poste.',
              reportsCount: 5,
              confirmations: 14,
              publishedAt: '2026-12-14T17:40:00Z',
            ),
            'body':
                'On vous demande de payer des « frais » pour un emploi : '
                'c\u2019est une arnaque.',
          },
          {
            ...alertJson(
              id: '33333333-3333-3333-3333-333333333333',
              title: 'Faux colis à récupérer',
              element: 'https://colis-livraison-bf.info/suivi',
              reportsCount: 3,
              confirmations: 6,
              publishedAt: '2026-12-13T12:00:00Z',
            ),
            'body':
                'Un faux service de livraison demande de payer pour '
                'recevoir un colis.',
          },
        ],
      ),
    }),
  );
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = _size * 3;
  // Barre d'état (île dynamique) et barre d'accueil de l'iPhone.
  const insets = FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  addTearDown(tester.view.reset);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_fonts);

  testWidgets('1 accueil', (tester) async {
    await _start(tester);
    await _shot(tester, '1-accueil');
  });

  testWidgets('2 message', (tester) async {
    await _start(tester);
    await flow.enterText(tester, flow.scamMessage);
    await flow.analyze(tester, 'Vérifier');
    await _shot(tester, '2-message');
    await flow.scrollToAny(tester, find.text('Phrase par phrase'));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await _shot(tester, '3-phrases');
  });

  testWidgets('4 lien', (tester) async {
    await _start(tester);
    await flow.enterText(tester, 'http://orange-money-bonus.top/retrait?code=');
    await flow.analyze(tester, 'Vérifier');
    await _shot(tester, '4-lien');
  });

  testWidgets('5 alertes', (tester) async {
    await _start(tester);
    await tester.tap(find.text('Alertes').last);
    await _shot(tester, '5-alertes');
  });

  testWidgets('6 conseils', (tester) async {
    await _start(tester);
    await tester.tap(find.text('Conseils').last);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Déjà piégé').first);
    await _shot(tester, '6-conseils');
  });
}
