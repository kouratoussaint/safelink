import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/tips/quiz.dart';
import 'package:safelink/features/tips/tip_sheets.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Contenus de l'équipe (étape 4c, ADR 0039) : marques et applis officielles,
// fiches de conseils et questions du quiz ajoutées depuis la console. Ils
// complètent ceux de l'appli et du fichier signé, jamais ne les retirent.
// Les derniers reçus restent valables hors ligne.

/// Tables des contenus de l'équipe.
abstract final class TeamTables {
  static const brands = 'official_brands';
  static const tips = 'tip_sheets';
  static const quiz = 'quiz_questions';

  /// Numéros officiels de la fiche « Déjà piégé ? » (10/12/2026).
  static const numbers = 'official_numbers';
}

/// Lignes d'une table, gardées sur le téléphone et relues au lancement.
class TeamRowsController extends Notifier<List<Map<String, Object?>>> {
  new(this.table);

  /// Table lue.
  final String table;

  String get _key => 'team_$table';

  @override
  List<Map<String, Object?>> build() {
    String? stored;
    try {
      stored = ref.watch(sharedPreferencesProvider).getString(_key);
    } on Object {
      // Sans préférences (essais du moteur seul) : rien de l'équipe.
      return const [];
    }
    if (ref.watch(communityEnabledProvider)) unawaited(refresh());
    if (stored == null) return const [];
    try {
      return [
        for (final row in jsonDecode(stored) as List<Object?>)
          if (row is Map<String, Object?>) row,
      ];
    } on Object {
      return const [];
    }
  }

  /// Relit la table ; sans réseau, les dernières lignes reçues restent.
  Future<void> refresh() async {
    try {
      final rows = [
        for (final row
            in await ref.read(communityApiProvider).contentRows(table))
          if (row['published'] != false) row,
      ];
      state = rows;
      await ref
          .read(sharedPreferencesProvider)
          .setString(_key, jsonEncode(rows));
    } on Object {
      // Sans réseau : rien de nouveau.
    }
  }
}

/// Marques et applis officielles ajoutées par l'équipe.
final NotifierProvider<TeamRowsController, List<Map<String, Object?>>>
teamBrandRowsProvider = NotifierProvider(
  () => TeamRowsController(TeamTables.brands),
);

/// Fiches de conseils ajoutées par l'équipe.
final NotifierProvider<TeamRowsController, List<Map<String, Object?>>>
teamTipRowsProvider = NotifierProvider(
  () => TeamRowsController(TeamTables.tips),
);

/// Questions du quiz ajoutées par l'équipe.
final NotifierProvider<TeamRowsController, List<Map<String, Object?>>>
teamQuizRowsProvider = NotifierProvider(
  () => TeamRowsController(TeamTables.quiz),
);

List<String> _strings(Object? value) => [
  if (value is List)
    for (final v in value)
      if (v is String && v.isNotEmpty) v,
];

final _snake = RegExp('_([a-z])');

/// Marque d'une ligne de `official_brands` ; `null` si elle est invalide.
Brand? teamBrand(Map<String, Object?> row) {
  final id = row['id'];
  final name = row['name'];
  final categoryName = (row['category'] as String? ?? '').replaceAllMapped(
    _snake,
    (m) => m[1]!.toUpperCase(),
  );
  final category = BrandCategory.values
      .where((c) => c.name == categoryName)
      .firstOrNull;
  if (id is! String || name is! String || category == null) return null;
  final domains = _strings(row['domains']);
  final apps = _strings(row['android_apps']);
  final certificates = <String, List<String>>{
    if (row['certificates'] case final Map<String, Object?> map)
      for (final MapEntry(:key, :value) in map.entries)
        if (apps.contains(key) && _strings(value).isNotEmpty)
          key: _strings(value),
  };
  return Brand(
    id: id,
    name: name,
    category: category,
    domains: domains,
    keywords: _strings(row['keywords']),
    tokens: _strings(row['tokens']),
    androidApps: apps,
    androidCertificates: certificates,
    sources: [
      BrandSource(
        kind: BrandSourceKind.team,
        url: row['source'] as String? ?? '',
        domains: domains,
      ),
    ],
    verifiedOn: row['verified_on'] as String? ?? '',
  );
}

List<String> _union(List<String> a, List<String> b) => {...a, ...b}.toList();

/// [base] complétée par [extra] : une marque déjà connue reçoit les
/// domaines, mots, applis et empreintes en plus (son nom, son secteur et
/// ses sources restent) ; une nouvelle marque s'ajoute à la fin.
List<Brand> mergeBrands(List<Brand> base, List<Brand> extra) {
  final byId = {for (final b in extra) b.id: b};
  final merged = [
    for (final brand in base)
      if (byId.remove(brand.id) case final add?)
        Brand(
          id: brand.id,
          name: brand.name,
          category: brand.category,
          domains: _union(brand.domains, add.domains),
          keywords: _union(brand.keywords, add.keywords),
          tokens: _union(brand.tokens, add.tokens),
          androidApps: _union(brand.androidApps, add.androidApps),
          androidCertificates: {
            ...brand.androidCertificates,
            for (final MapEntry(:key, :value)
                in add.androidCertificates.entries)
              key: _union(brand.androidCertificates[key] ?? const [], value),
          },
          sources: [...brand.sources, ...add.sources],
          verifiedOn: brand.verifiedOn,
        )
      else
        brand,
  ];
  // Une nouvelle marque doit pouvoir être reconnue : un nom à chercher.
  return [
    ...merged,
    for (final brand in byId.values)
      if (brand.domains.isNotEmpty || brand.androidApps.isNotEmpty) brand,
  ];
}

/// Marques ajoutées par l'équipe, prêtes pour l'analyse.
final Provider<List<Brand>> teamBrandsProvider = Provider(
  (ref) => [
    for (final row in ref.watch(teamBrandRowsProvider)) ?teamBrand(row),
  ],
);

/// Fiche d'une ligne de `tip_sheets` ; `null` si elle est invalide.
TipSheet? teamTip(Map<String, Object?> row) {
  final id = row['id'];
  final title = row['title'];
  final trap = row['trap'];
  if (id is! String || title is! String || trap is! String) return null;
  final signs = _strings(row['signs']);
  final actions = _strings(row['actions']);
  if (signs.isEmpty || actions.isEmpty) return null;
  final danger = row['level'] == 'danger';
  return TipSheet(
    id: id,
    icon: danger ? SafeIcons.shieldWarning : SafeIcons.lightbulb,
    level: danger ? RiskLevel.danger : RiskLevel.attention,
    title: title,
    trap: trap,
    signs: [
      for (final s in signs) (icon: SafeIcons.warning, text: s, forbid: false),
    ],
    actions: [
      for (final a in actions)
        (icon: SafeIcons.checkCircle, text: a, forbid: false),
    ],
    imagePath: contentImageOf(row)?.path,
    imageAlt: contentImageOf(row)?.alt,
  );
}

/// Fiches ajoutées par l'équipe.
final Provider<List<TipSheet>> teamTipsProvider = Provider(
  (ref) => [for (final row in ref.watch(teamTipRowsProvider)) ?teamTip(row)],
);

/// Question d'une ligne de `quiz_questions` ; `null` si elle est invalide.
QuizQuestion? teamQuestion(Map<String, Object?> row) {
  final id = row['id'];
  final text = row['text'];
  final explain = row['explain'];
  final scam = row['scam'];
  if (id is! String || text is! String || explain is! String) return null;
  if (scam is! bool) return null;
  return QuizQuestion(
    'equipe-$id',
    scam: scam,
    customText: text,
    customExplain: explain,
    imagePath: contentImageOf(row)?.path,
    imageAlt: contentImageOf(row)?.alt,
  );
}

/// Questions ajoutées par l'équipe.
final Provider<List<QuizQuestion>> teamQuizProvider = Provider(
  (ref) => [
    for (final row in ref.watch(teamQuizRowsProvider)) ?teamQuestion(row),
  ],
);
