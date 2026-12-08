import 'dart:convert';
import 'dart:typed_data';

import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/community/community_api.dart';

// Export CSV de la console (étape 3, choix B du porteur) : séparateur
// « ; » et marque UTF-8 en tête, pour qu'Excel et LibreOffice en français
// l'ouvrent tel quel. Les éléments sont déjà masqués par le serveur
// (numéros dans les extraits, e-mails) ; aucun identifiant d'installation.

String _cell(Object? value) {
  final text = switch (value) {
    null => '',
    DateTime d => d.toUtc().toIso8601String(),
    final Object v => v.toString(),
  };
  // Formules neutralisées (« =… », « +… », « -… », « @… ») : un tableur ne
  // doit rien exécuter d'un signalement.
  final safe = RegExp(r'^[=+\-@]').hasMatch(text) ? "'$text" : text;
  return safe.contains(RegExp('[;"\n\r]'))
      ? '"${safe.replaceAll('"', '""')}"'
      : safe;
}

String _csv(List<List<Object?>> rows) =>
    '${rows.map((r) => r.map(_cell).join(';')).join('\r\n')}\r\n';

Uint8List _bytes(String csv) =>
    Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);

/// Signalements en CSV.
Uint8List reportsCsv(List<PendingReport> reports) => _bytes(
  _csv([
    [
      'date',
      'type',
      'element',
      'extrait',
      'avis',
      'motif',
      'statut',
      'examine_le',
      'doublons',
      'avec_compte',
      'capture',
      'indices',
      'commentaire',
      'note',
    ],
    for (final r in reports)
      [
        r.createdAt,
        r.kind.code,
        r.element,
        r.excerpt,
        r.level,
        r.motive.code,
        r.status,
        r.reviewedAt,
        r.duplicates,
        if (r.withAccount) 'oui' else 'non',
        if (r.imagePath != null) 'oui' else 'non',
        r.signals.join(' '),
        r.comment,
        r.adminNote,
      ],
  ]),
);

/// Statistiques de la période en CSV : une ligne par mesure.
Uint8List statsCsv(AdminStats stats) {
  final rows = <List<Object?>>[
    ['rubrique', 'mesure', 'valeur', 'periode_precedente'],
    ['periode', 'jours', stats.days, null],
    for (final MapEntry(:key, :value) in stats.reports.entries)
      [
        'signalements',
        key,
        value,
        if (key == 'period') stats.previous['received'],
      ],
    for (final MapEntry(:key, :value) in stats.current.entries)
      ['periode', key, value, stats.previous[key]],
    for (final MapEntry(:key, :value) in stats.alerts.entries)
      ['alertes', key, value, if (key == 'period') stats.previous['alerts']],
    for (final MapEntry(:key, :value) in stats.accounts.entries)
      ['comptes', key, value, if (key == 'period') stats.previous['accounts']],
    for (final MapEntry(:key, :value) in stats.byOperator.entries)
      ['operateur', key, value, null],
    for (final MapEntry(:key, :value) in stats.byKind.entries)
      ['type', key, value, null],
    for (final MapEntry(:key, :value) in stats.byMotive.entries)
      ['motif', key, value, null],
    for (final MapEntry(:key, :value) in stats.byLevel.entries)
      ['avis', key, value, null],
    for (final MapEntry(:key, :value) in stats.byWeekday.entries)
      ['jour_semaine', key, value, null],
    for (final MapEntry(:key, :value) in stats.byHour.entries)
      ['heure', key, value, null],
    for (final d in stats.perDay) ...[
      [
        'jour_recus',
        d.day.toIso8601String().substring(0, 10),
        d.received,
        null,
      ],
      [
        'jour_examines',
        d.day.toIso8601String().substring(0, 10),
        d.validated + d.rejected,
        null,
      ],
    ],
  ];
  return _bytes(_csv(rows));
}
