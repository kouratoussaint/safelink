import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/admin/admin_export.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/community/community_api.dart';

void main() {
  test('CSV : séparateur « ; », guillemets, formules neutralisées', () {
    final csv = utf8.decode(
      reportsCsv([
        PendingReport(
          id: 'a',
          createdAt: DateTime.utc(2026, 12, 8, 9),
          kind: ReportKind.message,
          element: '=HYPERLINK("http://x")',
          level: 'danger',
          motive: ReportMotive.gain,
          signals: const ['MSG_PRIZE'],
          comment: 'Reçu ; deux fois\nhier',
        ),
      ]).sublist(3),
    );
    final lines = const LineSplitter().convert(csv);
    expect(lines.first, startsWith('date;type;element;extrait;'));
    // « = » en tête : un tableur l'exécuterait ; précédé d'une apostrophe.
    expect(csv, contains('"\'=HYPERLINK(""http://x"")"'));
    expect(csv, contains('"Reçu ; deux fois\nhier"'));
    expect(csv, contains('2026-12-08T09:00:00.000Z;message;'));
  });

  test('évolution par rapport à la période précédente', () {
    expect(trendPercent(12, 8), 50);
    expect(trendPercent(6, 8), -25);
    expect(trendPercent(0, 0), 0);
    expect(trendPercent(3, 0), isNull);
  });
}
