import 'dart:convert';

import 'package:safelink/features/history/history_crypto.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/history_store.dart';
import 'package:safelink_engine/safelink_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Historique de SafeLink Web (ADR 0042) : les vérifications sont gardées
/// dans le stockage du navigateur (`shared_preferences`, soit
/// `localStorage`), avec les mêmes champs chiffrés qu'en SQLite
/// (AES-256-GCM, [HistoryCipher]).
///
/// Comme sur le téléphone, rien n'est créé (ni données, ni clé) avant la
/// première ouverture. Effacer les données du site efface l'historique.
final class PrefsHistoryBackend implements HistoryBackend {
  /// Crée l'accès.
  new(this._prefs, {this.keys = const SecureHistoryKeyStore()});

  /// Clé du stockage.
  static const storageKey = 'historique_web_v1';

  final SharedPreferences _prefs;

  /// Clé de chiffrement.
  final HistoryKeyStore keys;

  Future<HistoryStore>? _store;

  @override
  Future<bool> exists() async =>
      _store != null || _prefs.containsKey(storageKey);

  @override
  Future<HistoryStore> open() async {
    final pending = _store ??= _open();
    try {
      return await pending;
    } on Object {
      _store = null;
      rethrow;
    }
  }

  Future<HistoryStore> _open() async {
    final cipher = await HistoryCipher.open(keys);
    final store = PrefsHistoryStore(_prefs, cipher);
    if (!_prefs.containsKey(storageKey)) await store._save(const []);
    return store;
  }
}

/// Historique dans le stockage du navigateur.
final class PrefsHistoryStore implements HistoryStore {
  /// Crée le stockage.
  new(this._prefs, this._cipher);

  final SharedPreferences _prefs;
  final HistoryCipher _cipher;

  static const _details = 'details';
  static const _content = 'content';

  /// Lignes gardées, de la plus récente à la plus ancienne.
  List<Map<String, Object?>> _rows() {
    final raw = _prefs.getString(PrefsHistoryBackend.storageKey);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final row in decoded)
          if (row is Map<String, Object?>) row,
      ];
    } on FormatException {
      return [];
    }
  }

  Future<void> _save(List<Map<String, Object?>> rows) async {
    final sorted = [...rows]
      ..sort(
        (a, b) =>
            (b['analyzed_at']! as int).compareTo(a['analyzed_at']! as int),
      );
    // Au-delà du plafond, les plus anciennes sont effacées.
    final kept = sorted.take(HistoryStore.maxEntries).toList();
    await _prefs.setString(PrefsHistoryBackend.storageKey, jsonEncode(kept));
  }

  @override
  Future<List<HistoryEntry>> entries() async => [
    for (final row in _rows()) await _entry(row),
  ];

  @override
  Future<String> stamp() async {
    final rows = _rows();
    final last = rows.fold(0, (latest, row) {
      final at = row['analyzed_at']! as int;
      return at > latest ? at : latest;
    });
    return '${rows.length}:$last';
  }

  Future<HistoryEntry> _entry(Map<String, Object?> row) async {
    final id = row['id']! as String;
    HistoryDetails? details;
    String? content;
    try {
      details = HistoryDetails.decode(
        await _cipher.decrypt(
          base64Decode(row[_details]! as String),
          id,
          _details,
        ),
      );
      final encrypted = row[_content] as String?;
      if (encrypted != null) {
        content = await _cipher.decrypt(base64Decode(encrypted), id, _content);
      }
    } on HistoryDecryptionException {
      details = null;
      content = null;
    } on FormatException {
      details = null;
      content = null;
    }
    final codes = row['signal_codes']! as String;
    return HistoryEntry(
      id: id,
      kind: HistoryKind.values.byName(row['content_type']! as String),
      level: RiskLevel.values.byName(row['level']! as String),
      verdictCode: row['verdict']! as String,
      analyzedAt: DateTime.fromMillisecondsSinceEpoch(
        row['analyzed_at']! as int,
        isUtc: true,
      ),
      rulesVersion: row['rules_version']! as String,
      signalCodes: codes.isEmpty ? const [] : codes.split(','),
      details: details,
      content: content,
    );
  }

  Future<String> _seal(String value, String id, String field) async =>
      base64Encode(await _cipher.encrypt(value, id, field));

  @override
  Future<void> add(HistoryEntry entry) async {
    final details = entry.details;
    if (details == null) {
      throw ArgumentError('Une vérification à enregistrer a son détail.');
    }
    final content = entry.content;
    final row = <String, Object?>{
      'id': entry.id,
      'content_type': entry.kind.name,
      'level': entry.level.name,
      'verdict': entry.verdictCode,
      'analyzed_at': entry.analyzedAt.toUtc().millisecondsSinceEpoch,
      'rules_version': entry.rulesVersion,
      'signal_codes': entry.signalCodes.join(','),
      _details: await _seal(details.encode(), entry.id, _details),
      _content: content == null
          ? null
          : await _seal(content, entry.id, _content),
    };
    final rows = _rows()..removeWhere((r) => r['id'] == entry.id);
    await _save(rows..add(row));
  }

  @override
  Future<void> setContent(String id, String? content) async {
    final sealed = content == null ? null : await _seal(content, id, _content);
    final rows = _rows();
    for (final row in rows) {
      if (row['id'] == id) row[_content] = sealed;
    }
    await _save(rows);
  }

  @override
  Future<void> delete(String id) async {
    await _save(_rows()..removeWhere((r) => r['id'] == id));
  }

  @override
  Future<void> clear() => _save([]);
}
