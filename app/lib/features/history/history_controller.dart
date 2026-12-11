import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/history_store.dart';
import 'package:safelink/features/history/monthly_stats.dart';
import 'package:safelink/features/history/prefs_history_store.dart';

/// Choix de l'utilisateur pour l'historique.
enum HistoryChoice {
  /// Pas encore choisi : rien n'est enregistré.
  undecided,

  /// Les vérifications sont enregistrées.
  enabled,

  /// Les vérifications ne sont pas enregistrées.
  disabled,
}

/// Choix pour l'historique, conservé dans les préférences.
final historyChoiceProvider =
    NotifierProvider<HistoryChoiceController, HistoryChoice>(
      HistoryChoiceController.new,
    );

/// Lit et enregistre le choix pour l'historique.
class HistoryChoiceController extends Notifier<HistoryChoice> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'history_choice';

  @override
  HistoryChoice build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(storageKey);
    return HistoryChoice.values.firstWhere(
      (choice) => choice.name == stored && choice != HistoryChoice.undecided,
      orElse: () => HistoryChoice.undecided,
    );
  }

  /// Active ou désactive l'historique.
  Future<void> select({required bool enabled}) async {
    final choice = enabled ? HistoryChoice.enabled : HistoryChoice.disabled;
    state = choice;
    await ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, choice.name);
  }
}

/// Durée de conservation des vérifications.
enum HistoryRetention {
  /// Un mois (31 jours).
  month(Duration(days: 31)),

  /// Six mois (183 jours).
  sixMonths(Duration(days: 183)),

  /// Sans limite (par défaut).
  forever(null);

  new(this.duration);

  /// Durée ; `null` : sans limite.
  final Duration? duration;

  /// Date avant laquelle une vérification est effacée ; `null` : aucune.
  DateTime? cutoff(DateTime now) => switch (duration) {
    final d? => now.subtract(d),
    null => null,
  };
}

/// Durée de conservation choisie.
final historyRetentionProvider =
    NotifierProvider<HistoryRetentionController, HistoryRetention>(
      HistoryRetentionController.new,
    );

/// Lit et enregistre la durée de conservation.
class HistoryRetentionController extends Notifier<HistoryRetention> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'history_retention';

  @override
  HistoryRetention build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(storageKey);
    return HistoryRetention.values.firstWhere(
      (r) => r.name == stored,
      orElse: () => HistoryRetention.forever,
    );
  }

  /// Change la durée ; les vérifications plus anciennes sont effacées.
  Future<void> select(HistoryRetention retention) async {
    state = retention;
    await ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, retention.name);
  }
}

/// Garder le lien ou le texte vérifié avec chaque vérification (activé
/// par défaut depuis le 09/12/2026, à la demande du porteur : sans lui, on
/// ne savait plus ce qui avait été vérifié). Chiffré sur le téléphone,
/// effacé avec la vérification ; « Ne plus garder » le retire au cas par
/// cas.
final historyKeepContentProvider =
    NotifierProvider<HistoryKeepContentController, bool>(
      HistoryKeepContentController.new,
    );

/// Lit et enregistre le choix de garder le contenu vérifié.
class HistoryKeepContentController extends Notifier<bool> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'history_keep_content';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? true;

  /// Active ou non.
  Future<void> select({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }
}

/// Horloge de la durée de conservation ; remplacée dans les tests.
final Provider<DateTime Function()> historyClockProvider = Provider(
  (ref) => DateTime.now,
);

/// Accès au stockage ; remplacé dans les tests.
///
/// Dans un navigateur (SafeLink Web), stockage du navigateur au lieu de
/// SQLite.
final Provider<HistoryBackend> historyBackendProvider = Provider(
  (ref) => kIsWeb
      ? PrefsHistoryBackend(ref.watch(sharedPreferencesProvider))
      : SqfliteHistoryBackend(),
);

/// Vérifications enregistrées, de la plus récente à la plus ancienne.
final historyProvider =
    AsyncNotifierProvider<HistoryController, List<HistoryEntry>>(
      HistoryController.new,
      retry: (_, _) => null,
    );

/// Lit et modifie l'historique.
///
/// Le panneau rapide (bulle, tuile) a son propre moteur Flutter et peut
/// enregistrer une vérification pendant que l'application reste ouverte en
/// arrière-plan : au retour dans SafeLink, l'historique est relu s'il a
/// changé.
class HistoryController extends AsyncNotifier<List<HistoryEntry>> {
  HistoryBackend get _backend => ref.read(historyBackendProvider);

  /// Empreinte de l'historique lu ; `null` : aucun historique.
  String? _stamp;

  @override
  Future<List<HistoryEntry>> build() async {
    final listener = AppLifecycleListener(
      onResume: () => unawaited(_reloadIfChanged()),
    );
    ref.onDispose(listener.dispose);
    final backend = ref.watch(historyBackendProvider);
    _stamp = null;
    // Tant que rien n'a été enregistré, aucun fichier n'est créé.
    if (!await backend.exists()) return const [];
    final store = await backend.open();
    await _prune(store, ref.watch(historyRetentionProvider));
    _stamp = await store.stamp();
    return await store.entries();
  }

  /// Efface les vérifications plus anciennes que la durée choisie.
  Future<void> _prune(HistoryStore store, HistoryRetention retention) async {
    final cutoff = retention.cutoff(ref.read(historyClockProvider)());
    if (cutoff == null) return;
    for (final entry in await store.entries()) {
      if (entry.analyzedAt.isBefore(cutoff)) await store.delete(entry.id);
    }
  }

  Future<void> _reloadIfChanged() async {
    final backend = _backend;
    if (!await backend.exists()) return;
    final stamp = await (await backend.open()).stamp();
    if (ref.mounted && stamp != _stamp) ref.invalidateSelf();
  }

  Future<void> _change(Future<void> Function(HistoryStore store) action) async {
    final store = await _backend.open();
    await action(store);
    await _prune(store, ref.read(historyRetentionProvider));
    _stamp = await store.stamp();
    state = AsyncData(await store.entries());
  }

  /// Enregistre [entry].
  Future<void> add(HistoryEntry entry) => _change((store) => store.add(entry));

  /// Conserve ou efface le contenu complet de [id].
  Future<void> setContent(String id, String? content) =>
      _change((store) => store.setContent(id, content));

  /// Supprime la vérification [id].
  Future<void> delete(String id) => _change((store) => store.delete(id));

  /// Supprime toutes les vérifications.
  Future<void> clear() async {
    // « Effacer tout » efface aussi le bilan du mois.
    await ref.read(monthlyStatsProvider.notifier).clear();
    if (!await _backend.exists()) return;
    await _change((store) => store.clear());
  }
}

/// Enregistrement dans l'historique du résultat d'une demande d'analyse.
///
/// Si l'historique est activé, le résultat est enregistré une fois, sans
/// contenu complet. L'état vaut la vérification enregistrée, ou `null`.
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final historyRecordProvider = AsyncNotifierProvider.autoDispose
    .family<HistoryRecorder, HistoryEntry?, AnalysisRequest>(
      HistoryRecorder.new,
      retry: (_, _) => null,
    );

/// Enregistre, retire ou complète la vérification d'une demande.
class HistoryRecorder extends AsyncNotifier<HistoryEntry?> {
  /// Crée l'enregistreur de [request].
  new(this.request);

  /// Demande analysée.
  final AnalysisRequest request;

  String? _id;

  @override
  Future<HistoryEntry?> build() async {
    final outcome = await ref.watch(analysisProvider(request).future);
    // Bilan du mois : compté même historique coupé (un nombre seulement).
    await countCheck(
      ref,
      _id ??= request.historyId ?? newHistoryId(),
      outcome.level,
    );
    if (ref.read(historyChoiceProvider) != HistoryChoice.enabled) return null;
    final entry = await _save(outcome);
    final text = request.text.trim();
    if (entry.content != null ||
        text.isEmpty ||
        !ref.read(historyKeepContentProvider)) {
      return entry;
    }
    // L'élément vérifié, gardé avec la vérification (réglage « Garder ce
    // qui a été vérifié »).
    await ref.read(historyProvider.notifier).setContent(entry.id, text);
    return entry.withContent(text);
  }

  Future<HistoryEntry> _save(AnalysisOutcome outcome) async {
    // Une nouvelle analyse de la même demande (vérification en ligne
    // activée entre-temps) remplace l'enregistrement, contenu gardé compris.
    final entry = HistoryEntry.fromOutcome(
      _id ??= request.historyId ?? newHistoryId(),
      outcome,
    ).withContent(state.value?.content);
    await ref.read(historyProvider.notifier).add(entry);
    return entry;
  }

  /// Enregistre maintenant (après activation de l'historique).
  Future<void> save() async {
    if (state.value != null) return;
    final outcome = await ref.read(analysisProvider(request).future);
    final entry = await _save(outcome);
    if (ref.mounted) state = AsyncData(entry);
  }

  /// Retire la vérification de l'historique.
  Future<void> remove() async {
    final entry = state.value;
    if (entry == null) return;
    await ref.read(historyProvider.notifier).delete(entry.id);
    if (ref.mounted) state = const AsyncData(null);
  }

  /// Conserve ou non le lien complet ou le texte du message.
  Future<void> keepContent({required bool keep}) async {
    final entry = state.value;
    if (entry == null) return;
    final content = keep ? request.text.trim() : null;
    await ref.read(historyProvider.notifier).setContent(entry.id, content);
    if (ref.mounted) state = AsyncData(entry.withContent(content));
  }
}
