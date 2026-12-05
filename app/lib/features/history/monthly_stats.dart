import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Bilan du mois : combien de vérifications, combien d'arnaques repérées.
// Seulement des nombres, gardés sur le téléphone, même historique coupé :
// ni lien, ni message, ni nom d'appli. Chaque vérification est comptée une
// fois (identifiant aléatoire), et son niveau peut s'aggraver (vérification
// en ligne activée ensuite).

/// Bilan d'un mois.
@immutable
final class MonthStats {
  /// Crée le bilan.
  const new({this.checks = 0, this.scams = 0, this.watch = 0});

  /// Vérifications faites.
  final int checks;

  /// Arnaques repérées (niveau « danger »).
  final int scams;

  /// Résultats à surveiller (niveau « attention »).
  final int watch;

  @override
  bool operator ==(Object other) =>
      other is MonthStats &&
      other.checks == checks &&
      other.scams == scams &&
      other.watch == watch;

  @override
  int get hashCode => Object.hash(checks, scams, watch);

  @override
  String toString() => 'MonthStats($checks, $scams, $watch)';
}

/// Mois au format `2026-12`, à l'heure du téléphone.
String monthKey(DateTime time) {
  final local = time.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}';
}

/// Mois précédent [time].
DateTime previousMonth(DateTime time) {
  final local = time.toLocal();
  return DateTime(local.year, local.month - 1);
}

/// Horloge du bilan ; remplacée dans les tests.
final Provider<DateTime Function()> statsClockProvider = Provider(
  (ref) => DateTime.now,
);

/// Vérifications comptées, par mois : identifiant → niveau (`d` danger,
/// `a` attention, `o` autre).
final NotifierProvider<MonthlyStatsController, Map<String, Map<String, String>>>
monthlyStatsProvider = NotifierProvider(MonthlyStatsController.new);

/// Compte les vérifications du mois en cours et du mois précédent.
class MonthlyStatsController
    extends Notifier<Map<String, Map<String, String>>> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'monthly_stats_v1';

  /// Vérifications gardées au plus par mois.
  static const maxPerMonth = 5000;

  @override
  Map<String, Map<String, String>> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(storageKey);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return const {};
      return {
        for (final MapEntry(:key, :value) in decoded.entries)
          if (value is Map<String, Object?>)
            key: {
              for (final MapEntry(key: id, value: level) in value.entries)
                if (level is String) id: level,
            },
      };
    } on FormatException {
      return const {};
    }
  }

  /// Compte la vérification [id] de niveau [level], une seule fois ; une
  /// nouvelle analyse plus grave de la même vérification remplace le niveau.
  Future<void> record(String id, RiskLevel level) async {
    if (level == RiskLevel.notAnalyzable) return;
    final now = ref.read(statsClockProvider)();
    final month = monthKey(now);
    final code = switch (level) {
      RiskLevel.danger => 'd',
      RiskLevel.attention => 'a',
      _ => 'o',
    };
    final current = state[month] ?? const {};
    final before = current[id];
    if (before != null && _rank(before) >= _rank(code)) return;
    if (before == null && current.length >= maxPerMonth) return;
    final keep = {monthKey(now), monthKey(previousMonth(now))};
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (keep.contains(key) && key != month) key: value,
      month: {...current, id: code},
    };
    await _store();
  }

  /// Efface le bilan.
  Future<void> clear() async {
    state = const {};
    await ref.read(sharedPreferencesProvider).remove(storageKey);
  }

  Future<void> _store() => ref
      .read(sharedPreferencesProvider)
      .setString(storageKey, jsonEncode(state));

  static int _rank(String code) => switch (code) {
    'd' => 2,
    'a' => 1,
    _ => 0,
  };
}

/// Bilan d'un mois (`2026-12`).
MonthStats statsOf(Map<String, String>? month) {
  if (month == null) return const MonthStats();
  var scams = 0;
  var watch = 0;
  for (final level in month.values) {
    if (level == 'd') scams++;
    if (level == 'a') watch++;
  }
  return MonthStats(checks: month.length, scams: scams, watch: watch);
}

/// Bilan du mois en cours.
final Provider<MonthStats> thisMonthStatsProvider = Provider((ref) {
  final now = ref.watch(statsClockProvider)();
  return statsOf(ref.watch(monthlyStatsProvider)[monthKey(now)]);
});

/// Bilan du mois précédent.
final Provider<MonthStats> lastMonthStatsProvider = Provider((ref) {
  final now = ref.watch(statsClockProvider)();
  return statsOf(ref.watch(monthlyStatsProvider)[monthKey(previousMonth(now))]);
});

/// Compte une vérification dans le bilan du mois ; une erreur de stockage ne
/// gêne jamais la vérification elle-même.
Future<void> countCheck(Ref ref, String id, RiskLevel level) async {
  try {
    await ref.read(monthlyStatsProvider.notifier).record(id, level);
  } on Object {
    // Bilan incomplet plutôt qu'une vérification en échec.
  }
}
