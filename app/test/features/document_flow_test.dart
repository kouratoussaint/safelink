import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/document/document_check.dart';
import 'package:safelink/features/document/document_screen.dart';
import 'package:safelink/features/results/result_views.dart';
import 'package:safelink/features/results/sentence_readings.dart';
import 'package:safelink/features/share/shared_content.dart';

import '../helpers/fake_document.dart';
import '../helpers/fake_share.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

Future<void> openDocument(WidgetTester tester) async {
  final tile = find.text('Vérifier un document');
  await flow.scrollTo(tester, tile);
  await tester.tap(tile);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('accueil → document Word : texte, lien caché et fichier '
      'vérifiés ensemble', (tester) async {
    final platform = FakeDocumentPlatform(
      picked: 'content://gain',
      files: {'content://gain': fixtureDocument('gain.docx')},
    );
    await pumpSafeLinkApp(tester, documentPlatform: platform);
    await openDocument(tester);
    expect(find.text('Choisir un document'), findsOneWidget);
    await tester.tap(find.text('Choisir un document'));
    await tester.pumpAndSettle();

    // Le texte est vérifié comme un message, avec la carte du fichier.
    expect(find.byType(MessageResultView), findsOneWidget);
    expect(find.text('Danger !'), findsOneWidget);
    expect(
      find.text(
        'Ce document est dangereux. Ne l’ouvrez pas et ne répondez pas.',
      ),
      findsOneWidget,
    );
    await flow.scrollTo(tester, find.byType(DocumentFileCard));
    expect(find.text('gain.docx'), findsOneWidget);
    expect(find.textContaining('Document Word'), findsOneWidget);
    expect(find.text('Lu sans être ouvert'), findsOneWidget);
    expect(
      find.text('Aucun élément dangereux repéré dans le fichier'),
      findsOneWidget,
    );
    // Les phrases du document sont lues une à une, et le lien caché
    // derrière « Retirer mon gain » est vérifié.
    await flow.scrollTo(tester, find.byType(SentenceReadingCard).first);
    await flow.scrollTo(
      tester,
      find.textContaining('orange-bonus-retrait').last,
    );
  });

  testWidgets('document LibreOffice ordinaire : sa carte', (tester) async {
    await pumpSafeLinkApp(
      tester,
      documentPlatform: FakeDocumentPlatform(
        picked: 'content://m',
        files: {
          'content://m': fixtureDocument('parents.odt', as: 'convocation.odt'),
        },
      ),
    );
    await openDocument(tester);
    await tester.tap(find.text('Choisir un document'));
    await tester.pumpAndSettle();
    expect(find.byType(MessageResultView), findsOneWidget);
    expect(find.text('Rien d’évident !'), findsNothing);
    await flow.scrollTo(tester, find.byType(DocumentFileCard));
    expect(find.text('convocation.odt'), findsOneWidget);
  });

  testWidgets('appli déguisée en PDF : jugée sans texte', (tester) async {
    await pumpSafeLinkApp(
      tester,
      documentPlatform: FakeDocumentPlatform(
        picked: 'content://recu',
        files: {'content://recu': fixtureDocument('recu.pdf')},
      ),
    );
    await openDocument(tester);
    await tester.tap(find.text('Choisir un document'));
    await tester.pumpAndSettle();
    expect(find.byType(DocumentFileResultView), findsOneWidget);
    expect(find.text('Danger !'), findsOneWidget);
    expect(find.text('N’ouvrez surtout pas ce fichier.'), findsOneWidget);
    expect(find.textContaining('Appli Android (APK)'), findsOneWidget);
    await flow.scrollTo(tester, find.text('Programme déguisé en document'));
    await flow.scrollTo(tester, find.text('Choisir un autre document'));
  });

  testWidgets('trop lourd, illisible : expliqué', (tester) async {
    final platform = FakeDocumentPlatform(
      picked: 'content://gros',
      files: {
        'content://gros': const DocumentFile(
          status: DocumentFileStatus.tooLarge,
        ),
      },
    );
    await pumpSafeLinkApp(tester, documentPlatform: platform);
    await openDocument(tester);
    await tester.tap(find.text('Choisir un document'));
    await tester.pumpAndSettle();
    expect(find.text('Document trop lourd'), findsOneWidget);
    platform.picked = 'content://abime';
    await tester.tap(find.text('Choisir un autre document'));
    await tester.pumpAndSettle();
    expect(find.text('Document illisible'), findsOneWidget);
  });

  testWidgets('document partagé depuis une autre appli', (tester) async {
    await pumpSafeLinkApp(
      tester,
      documentPlatform: FakeDocumentPlatform(
        files: {'content://html': fixtureDocument('facture.html')},
      ),
      shareSource: FakeShareSource([const SharedDocument('content://html')]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MessageResultView), findsOneWidget);
    expect(find.text('Danger !'), findsOneWidget);
    await flow.scrollTo(tester, find.text('Fausse page de connexion'));
  });

  test('lecture du canal', () {
    expect(
      DocumentFile.fromPlatform(const {'status': 'tooLarge', 'name': 'a.pdf'})
          .status,
      DocumentFileStatus.tooLarge,
    );
    expect(
      DocumentFile.fromPlatform(const {'status': 'ok'}).status,
      DocumentFileStatus.unreadable,
      reason: 'sans octets',
    );
    expect(
      DocumentFile.fromPlatform(null).status,
      DocumentFileStatus.unreadable,
    );
    expect(
      SharedContent.fromPlatform({
        'source': 'share',
        'document': 'content://x',
        'text': 'bonjour',
      }),
      const SharedDocument('content://x'),
    );
  });
}
