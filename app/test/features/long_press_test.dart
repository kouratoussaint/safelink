import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/action_sheet.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/history_presentation.dart';
import 'package:safelink/features/tips/tip_share.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/pump_app.dart';
import '../history/history_store_test.dart' show entryOf, secretUrl;
import 'history_flow_test.dart' show enabled, filledBackend;

// Appui long (maquette « Retours du 09/12 », validée le 09/12/2026).

List<String> mockClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<Object?, Object?>;
        copied.add(args['text']! as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

void main() {
  test('texte partagé : liens neutralisés', () {
    expect(
      neutralShareText('Allez sur https://faux-site.top/x vite'),
      'Allez sur faux-site[.]top/x vite',
    );
    expect(neutralShareText('Bonjour, rien ici.'), 'Bonjour, rien ici.');
  });

  testWidgets('Historique : appui long, partager, copier, supprimer', (
    tester,
  ) async {
    final copied = mockClipboard(tester);
    final base = entryOf(AnalysisKind.link, secretUrl, id: 'lien');
    final backend = await filledBackend([
      HistoryEntry(
        id: base.id,
        kind: base.kind,
        level: base.level,
        verdictCode: base.verdictCode,
        analyzedAt: base.analyzedAt,
        rulesVersion: base.rulesVersion,
        signalCodes: base.signalCodes,
        details: base.details,
        content: secretUrl,
      ),
    ]);
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(
      tester,
      preferences: enabled,
      historyBackend: backend,
      outgoingShare: outgoing,
    );
    await tapDestination(tester, 'Historique');
    final row = find.byKey(const ValueKey('history-lien'));

    await tester.longPress(row);
    await tester.pumpAndSettle();
    for (final label in [
      'Ouvrir',
      'Analyser à nouveau',
      'Partager le résultat',
      'Copier le lien',
      'Supprimer',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.text('Partager le résultat'));
    await tester.pumpAndSettle();
    final (text, _) = outgoing.texts.single;
    expect(text, contains('secure-login[.]xyz'));
    expect(text, isNot(contains('https://')));

    await tester.longPress(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copier le lien'));
    await tester.pumpAndSettle();
    expect(copied, [secretUrl]);
    expect(find.text('Copié.'), findsOneWidget);

    await tester.longPress(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
  });

  testWidgets('Conseils : appui long, partager le conseil en image', (
    tester,
  ) async {
    await pumpSafeLinkApp(tester);
    await tapDestination(tester, 'Conseils');
    final tile = find.byType(InkWell).first;
    await tester.longPress(tile);
    await tester.pumpAndSettle();
    expect(find.text('Ouvrir'), findsOneWidget);
    await tester.tap(find.text('Partager ce conseil'));
    await tester.pumpAndSettle();
    expect(find.byType(TipShareSheet), findsOneWidget);
  });

  testWidgets(
    'feuille d’actions : en-tête, action rouge, appel après fermeture',
    (tester) async {
      var deleted = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showActionSheet(
                context,
                title: 'Élément',
                subtitle: 'Précision',
                actions: [
                  SheetAction(
                    icon: Icons.delete,
                    label: 'Supprimer',
                    destructive: true,
                    onSelected: () => deleted++,
                  ),
                ],
              ),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(find.text('Élément'), findsOneWidget);
      expect(find.text('Précision'), findsOneWidget);
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(deleted, 1);
      expect(find.text('Élément'), findsNothing);
    },
  );
}
