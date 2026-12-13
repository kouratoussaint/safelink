import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/admin/admin_catalog.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/console_form.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/tips/quiz.dart';
import 'package:safelink/features/tips/tips_screen.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_community.dart';
import '../helpers/pump_app.dart';
import 'admin_console_test.dart' show adminServer, openConsole, openTab;
import 'analysis_flow_test.dart' as flow;

// Étape 4c (ADR 0039) : marques et applis officielles, fiches de conseils
// et questions du quiz ajoutées depuis la console.

const _sha = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Map<String, Object?> brandRow({
  String id = 'faso-energie',
  String name = 'Faso Énergie',
  List<String> domains = const ['fasoenergie.bf'],
  List<String> tokens = const ['fasoenergie'],
  List<String> apps = const [],
  Map<String, Object?> certificates = const {},
}) => {
  'id': id,
  'name': name,
  'category': 'public_institution',
  'domains': domains,
  'keywords': <String>[],
  'tokens': tokens,
  'android_apps': apps,
  'certificates': certificates,
  'source': 'Site officiel, relevé du 9 décembre 2026',
  'verified_on': '2026-12-09',
  'published': true,
};

Map<String, Object?> tipRow() => {
  'id': 'faux-recrutement',
  'title': 'Faux recrutement',
  'trap': 'On vous demande de payer pour être recruté.',
  'signs': ['Frais de dossier à payer', 'Numéro inconnu'],
  'actions': ['Ne payez rien', 'Appelez le service officiel'],
  'level': 'danger',
  'published': true,
};

Map<String, Object?> quizRow() => {
  'id': 'agent-code',
  'text': 'Un « agent » vous appelle et demande votre code secret.',
  'scam': true,
  'explain': 'Arnaque : aucun agent ne demande votre code secret.',
  'published': true,
};

void main() {
  group('marques de l’équipe', () {
    test('ligne lue : secteur, domaines, source de l’équipe', () {
      final brand = teamBrand(brandRow())!;
      expect(brand.category, BrandCategory.publicInstitution);
      expect(brand.domains, ['fasoenergie.bf']);
      expect(brand.sources.single.kind, BrandSourceKind.team);
    });

    test('marque connue complétée : appli et empreinte en plus', () {
      final wave = BrandRegistry.embedded.byId('wave')!;
      final merged = mergeBrands(BrandRegistry.embedded.brands, [
        teamBrand(
          brandRow(
            id: 'wave',
            name: 'Wave',
            domains: const [],
            tokens: const [],
            apps: const ['com.wave.business'],
            certificates: {
              'com.wave.business': [_sha],
            },
          ),
        )!,
      ]);
      expect(merged, hasLength(BrandRegistry.embedded.brands.length));
      final updated = merged.firstWhere((b) => b.id == 'wave');
      expect(updated.name, wave.name);
      expect(updated.domains, wave.domains);
      expect(updated.androidApps, contains('com.wave.business'));
      expect(
        updated.signatureOf('com.wave.business', [_sha]),
        SignatureCheck.official,
      );
    });

    test('nouvelle marque : ses imitations sont repérées', () {
      const link = 'https://fasoenergie-paiement.top/login';
      final before = DeviceAnalysisService.analyzeNow(AnalysisKind.link, link);
      final after = DeviceAnalysisService.analyzeNow(
        AnalysisKind.link,
        link,
        brands: mergeBrands(BrandRegistry.embedded.brands, [
          teamBrand(brandRow())!,
        ]),
      );
      Set<String> codes(AnalysisOutcome o) => {
        for (final s in (o as LinkOutcome).result.signals) s.code,
      };
      expect(codes(before), isNot(contains('URL_BRAND_IN_DOMAIN')));
      expect(codes(after), contains('URL_BRAND_IN_DOMAIN'));
    });

    test('reçues du serveur, gardées pour hors ligne, utilisées', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final server = FakeCommunityTransport({
        'GET /rest/v1/official_brands': (200, [brandRow()]),
      });
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          communityEnabledProvider.overrideWithValue(true),
          communityTransportProvider.overrideWithValue(server),
        ],
      );
      addTearDown(container.dispose);
      container.read(teamBrandRowsProvider);
      await Future<void>.delayed(Duration.zero);
      final brands = container.read(referenceBrandsProvider)!;
      expect(brands.map((b) => b.id), contains('faso-energie'));
      expect(prefs.getString('team_official_brands'), contains('fasoenergie'));
    });
  });

  test('quiz : les questions de l’équipe entrent dans la rotation', () async {
    SharedPreferences.setMockInitialValues({
      'team_quiz_questions': jsonEncode([quizRow()]),
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final questions = container.read(quizQuestionsProvider);
    expect(questions, hasLength(quizQuestions.length + 1));
    // Semaine où revient la question de l'équipe.
    var day = DateTime(2026, 12, 7, 10);
    while (quizWeek(day) % questions.length != quizQuestions.length) {
      day = day.add(const Duration(days: 7));
    }
    final question = quizQuestionFor(day, questions);
    final l10n = lookupAppLocalizations(const Locale('fr'));
    expect(question.text(l10n), contains('code secret'));
    expect(question.explain(l10n), startsWith('Arnaque'));
  });

  testWidgets('Conseils : fiche de l’équipe après celles de l’appli', (
    tester,
  ) async {
    final server = FakeCommunityTransport({
      'GET /rest/v1/tip_sheets': (200, [tipRow()]),
    });
    await pumpSafeLinkApp(tester, communityTransport: server);
    await tapDestination(tester, 'Conseils');
    final tile = find.text('Faux recrutement');
    await flow.scrollTo(tester, tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Frais de dossier à payer'), findsOneWidget);
    expect(find.text('Ne payez rien'), findsOneWidget);
  });

  group('console', () {
    Future<void> openContents(
      WidgetTester tester, {
      String? role,
      bool quiz = false,
    }) async {
      final server = adminServer({
        if (role != null) 'POST /auth/v1/token': (200, sessionJson(role: role)),
        'GET /rest/v1/tip_sheets': (200, [tipRow()]),
        'GET /rest/v1/quiz_questions': (
          200,
          [
            if (quiz) {...quizRow(), 'published': false},
          ],
        ),
        'GET /rest/v1/official_brands': (200, [brandRow()]),
      });
      await pumpSafeLinkApp(tester, communityTransport: server);
      await openConsole(
        tester,
        title: role == null
            ? 'Console d’administration'
            : 'Console de modération',
      );
      await openTab(tester, 'Contenus');
      lastServer = server;
    }

    /// Ouvre une rubrique des contenus (cartes, 10/12/2026).
    Future<void> openRubric(WidgetTester tester, String title) async {
      await tester.tap(
        find.descendant(
          of: find.byType(AdminContentsTab),
          matching: find.text(title),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('nouvelle question du quiz envoyée', (tester) async {
      await openContents(tester);
      await openRubric(tester, 'Questions du quiz');
      await tester.tap(find.text('Nouvelle question'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(ConsoleFormPage),
        matching: find.byType(TextField),
      );
      await tester.enterText(
        fields.first,
        'Un ami vous envoie un lien pour gagner un téléphone.',
      );
      await tester.enterText(
        fields.last,
        'Arnaque : les faux concours volent vos données.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Publier'));
      await tester.pumpAndSettle();
      expect(lastServer.bodies('/functions/v1/admin').last, {
        'action': 'quiz_enregistrer',
        'text': 'Un ami vous envoie un lien pour gagner un téléphone.',
        'scam': true,
        'explain': 'Arnaque : les faux concours volent vos données.',
        'image_path': null,
        'image_alt': null,
      });
    });

    testWidgets('administrateur : marques visibles, fiche retirée', (
      tester,
    ) async {
      await openContents(tester);
      await openRubric(tester, 'Marques et applis officielles');
      expect(find.text('Faso Énergie (faso-energie)'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await openRubric(tester, 'Fiches de conseils');
      final tip = find.text('Faux recrutement');
      await flow.scrollTo(tester, tip);
      await tester.tap(
        find.descendant(
          of: find.ancestor(of: tip, matching: find.byType(CardRow)),
          matching: find.byTooltip('Actions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retirer').last);
      await tester.pumpAndSettle();
      expect(lastServer.bodies('/functions/v1/admin').last, {
        'action': 'conseil_retirer',
        'id': 'faux-recrutement',
      });
    });

    testWidgets('fiche d’un conseil : aperçu, puis retirer', (tester) async {
      await openContents(tester);
      await openRubric(tester, 'Fiches de conseils');
      final tip = find.text('Faux recrutement');
      await flow.scrollTo(tester, tip);
      await tester.tap(tip);
      await tester.pumpAndSettle();
      expect(find.byType(CatalogFicheScreen), findsOneWidget);
      expect(find.text('En ligne dans les Conseils'), findsOneWidget);
      // L'aperçu reprend la fiche de l'appli, sans « Écouter ».
      expect(find.byType(TipSheetView), findsOneWidget);
      expect(find.text('Frais de dossier à payer'), findsOneWidget);
      expect(find.byType(ListenButton), findsNothing);
      await tester.tap(find.text('Retirer'));
      await tester.pumpAndSettle();
      expect(lastServer.bodies('/functions/v1/admin').last, {
        'action': 'conseil_retirer',
        'id': 'faux-recrutement',
      });
      expect(find.byType(CatalogFicheScreen), findsNothing);
    });

    testWidgets('fiche d’une marque : ce que l’analyse utilise', (
      tester,
    ) async {
      await openContents(tester);
      await openRubric(tester, 'Marques et applis officielles');
      await tester.tap(find.text('Faso Énergie (faso-energie)'));
      await tester.pumpAndSettle();
      expect(find.byType(BrandPreview), findsOneWidget);
      expect(find.textContaining('ses vrais sites sont reconnus'), findsOne);
      expect(find.text('fasoenergie.bf'), findsOneWidget);
      expect(find.text('Aucune empreinte de signature relevée'), findsOne);
      expect(find.text('09/12/2026'), findsOneWidget);
    });

    testWidgets('fiche d’une question retirée : republier', (tester) async {
      await openContents(tester, quiz: true);
      await openRubric(tester, 'Questions du quiz');
      await tester.tap(find.textContaining('vous appelle et demande'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizPreview), findsOneWidget);
      expect(
        find.text('Ce que voient les utilisateurs, après leur réponse'),
        findsOneWidget,
      );
      expect(find.text('Réponse\u00a0: C’est une arnaque'), findsOneWidget);
      expect(
        find.text('Retiré\u00a0: pas visible dans l’appli'),
        findsOneWidget,
      );
      await tester.tap(find.text('Republier'));
      await tester.pumpAndSettle();
      expect(lastServer.bodies('/functions/v1/admin').last, {
        'action': 'quiz_enregistrer',
        'id': 'agent-code',
        'text': 'Un « agent » vous appelle et demande votre code secret.',
        'scam': true,
        'explain': 'Arnaque : aucun agent ne demande votre code secret.',
        'image_path': null,
        'image_alt': null,
      });
    });

    testWidgets('modérateur : conseils et quiz, pas les marques', (
      tester,
    ) async {
      await openContents(tester, role: 'moderateur');
      expect(find.text('Questions du quiz'), findsOneWidget);
      expect(find.text('Marques et applis officielles'), findsNothing);
    });
  });
}

late FakeCommunityTransport lastServer;
