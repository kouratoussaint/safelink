import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:safelink_engine/safelink_engine.dart';
import 'package:test/test.dart';

// Documents d'essai fabriqués par tool/document_fixtures.py.
DocumentFacts read(String name, {String? as}) => DocumentReader.read(
  File('test/document/fixtures/$name').readAsBytesSync(),
  fileName: as ?? name,
);

void main() {
  final context = AnalysisContext(clock: () => DateTime.utc(2026, 12, 8));
  DocumentAnalysisResult analyze(DocumentFacts facts) =>
      const DocumentAnalyzer().analyze(facts, context);
  List<String> codes(DocumentAnalysisResult r) => [
    for (final s in r.signals) s.code,
  ];
  const scam = 'Vous avez gagné 500 000 FCFA';

  group('PDF', () {
    test('polices simples : texte, lien caché, pages', () {
      final facts = read('gain.pdf');
      expect(facts.kind, DocumentKind.pdf);
      expect(facts.pageCount, 1);
      expect(facts.text, contains(scam));
      expect(facts.text, contains('code secret Orange Money'));
      expect(facts.links, ['http://orange-bonus-retrait.xyz/gain']);
      final r = analyze(facts);
      expect(r.verdict, DocumentVerdict.noObviousFileSignals);
      // Le lien caché est jugé avec le texte.
      expect(r.textToCheck, contains('http://orange-bonus-retrait.xyz/gain'));
    });

    test('export de Word : polices composites et flux d’objets', () {
      final facts = read('parents.pdf');
      expect(facts.text, contains('Réunion des parents d’élèves'));
      expect(facts.text, contains('Le bureau de l’APE.'));
    });

    test('texte d’un formulaire réutilisable', () {
      expect(
        read('entete.pdf').text,
        contains('Banque de Faso : votre compte est suspendu.'),
      );
    });

    test('JavaScript à l’ouverture, même déguisé (#xx)', () {
      for (final name in ['javascript.pdf', 'obfuscated.pdf']) {
        final r = analyze(read(name));
        expect(r.verdict, DocumentVerdict.dangerousDocument, reason: name);
        expect(
          codes(r),
          containsAll([
            DocumentSignalCodes.pdfAutoAction,
            DocumentSignalCodes.pdfJavaScript,
          ]),
          reason: name,
        );
      }
    });

    test('lancement d’un programme et fichier joint', () {
      final r = analyze(read('launch.pdf'));
      expect(r.verdict, DocumentVerdict.dangerousDocument);
      expect(
        codes(r),
        containsAll([
          DocumentSignalCodes.pdfLaunch,
          DocumentSignalCodes.embeddedFile,
        ]),
      );
    });

    test('chiffré : ni texte ni liens, limite expliquée', () {
      final facts = read('encrypted.pdf');
      expect(facts.encrypted, isTrue);
      expect(facts.text, isEmpty);
      expect(facts.links, isEmpty);
      expect(
        analyze(facts).limitations.map((l) => l.code),
        contains(DocumentLimitationCodes.encrypted),
      );
    });

    test('sans texte : PDF scanné, conseil de la photo', () {
      final facts = DocumentFacts(kind: DocumentKind.pdf, sizeBytes: 10);
      final limits = analyze(facts).limitations;
      expect(
        limits.map((l) => l.code),
        contains(DocumentLimitationCodes.noText),
      );
    });
  });

  group('Office et OpenDocument', () {
    test('Word : texte et lien caché derrière « Retirer mon gain »', () {
      final facts = read('gain.docx');
      expect(facts.kind, DocumentKind.word);
      expect(facts.text, contains(scam));
      expect(facts.text, contains('Retirer mon gain'));
      expect(facts.links, ['http://orange-bonus-retrait.xyz/gain']);
      expect(analyze(facts).verdict, DocumentVerdict.noObviousFileSignals);
    });

    test('macros : fichier suspect', () {
      final r = analyze(read('macros.docm'));
      expect(r.verdict, DocumentVerdict.suspiciousDocument);
      expect(codes(r), [DocumentSignalCodes.macros]);
    });

    test('modèle chargé depuis Internet : dangereux', () {
      final r = analyze(read('template.docx'));
      expect(r.verdict, DocumentVerdict.dangerousDocument);
      expect(codes(r), [DocumentSignalCodes.remoteTemplate]);
    });

    test('champ DDE : dangereux, sa commande n’est pas lue comme texte', () {
      final facts = read('dde.docx');
      expect(facts.text, isNot(contains('cmd.exe')));
      expect(codes(analyze(facts)), [DocumentSignalCodes.ddeField]);
    });

    test('Excel, PowerPoint, OpenDocument : texte', () {
      expect(read('gagnants.xlsx').kind, DocumentKind.excel);
      expect(read('gagnants.xlsx').text, contains(scam));
      expect(read('offre.pptx').kind, DocumentKind.powerPoint);
      expect(read('offre.pptx').text, contains('Offre spéciale'));
      expect(read('offre.pptx').text, contains(scam));
      expect(read('parents.odt').kind, DocumentKind.openDocument);
      expect(read('parents.odt').text, contains('Réunion des parents'));
    });
  });

  group('autres documents', () {
    test('RTF : objet incorporé, texte sans mise en forme', () {
      final facts = read('objet.rtf');
      expect(
        facts.text,
        'Bonjour, veuillez trouver la facture ci-jointe.\n'
        'Merci à vous.',
      );
      expect(codes(analyze(facts)), [DocumentSignalCodes.rtfObject]);
    });

    test('page web qui demande un code : dangereuse', () {
      final facts = read('facture.html');
      expect(facts.kind, DocumentKind.html);
      expect(facts.text, contains('Votre facture Orange Money'));
      expect(facts.links, ['https://orange-money-facture.top/connexion']);
      final r = analyze(facts);
      expect(r.verdict, DocumentVerdict.dangerousDocument);
      expect(
        codes(r),
        containsAll([
          DocumentSignalCodes.htmlPassword,
          DocumentSignalCodes.htmlActive,
        ]),
      );
    });

    test('page web nommée « .pdf » : nom trompeur', () {
      final r = analyze(read('facture.html', as: 'facture.pdf'));
      expect(codes(r), contains(DocumentSignalCodes.extensionMismatch));
    });

    test('texte simple', () {
      final facts = read('message.txt');
      expect(facts.kind, DocumentKind.text);
      expect(facts.text, contains(scam));
      expect(analyze(facts).verdict, DocumentVerdict.noObviousFileSignals);
    });
  });

  group('programmes déguisés', () {
    test('appli Android nommée « recu.pdf »', () {
      final r = analyze(read('recu.pdf'));
      expect(r.facts.kind, DocumentKind.androidApp);
      expect(r.verdict, DocumentVerdict.dangerousDocument);
      expect(codes(r), [DocumentSignalCodes.programDisguised]);
      expect(
        r.recommendedActions.map((a) => a.code),
        contains('APK_USE_STORE'),
      );
    });

    test('double extension', () {
      for (final name in ['facture.pdf.apk', 'photo.jpg.exe']) {
        final r = analyze(read(name));
        expect(r.verdict, DocumentVerdict.dangerousDocument, reason: name);
        expect(codes(r).first, DocumentSignalCodes.doubleExtension);
      }
    });

    test('caractère qui retourne le nom', () {
      final r = analyze(read('photo.jpg.exe', as: 'facture\u202Efdp.exe'));
      expect(codes(r), contains(DocumentSignalCodes.doubleExtension));
    });

    test('programme sous son vrai nom : suspect', () {
      final r = analyze(read('photo.jpg.exe', as: 'installeur.exe'));
      expect(r.verdict, DocumentVerdict.suspiciousDocument);
      expect(codes(r), [DocumentSignalCodes.program]);
    });

    test('archive qui contient un programme', () {
      final facts = read('documents.zip');
      expect(facts.archivePrograms, ['facture.pdf.exe']);
      expect(codes(analyze(facts)), [DocumentSignalCodes.archiveProgram]);
    });
  });

  group('robustesse', () {
    test('image et fichier inconnu : non pris en charge', () {
      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0]);
      final image = analyze(DocumentReader.read(png, fileName: 'a.png'));
      expect(image.verdict, DocumentVerdict.unsupportedDocument);
      expect(image.level, RiskLevel.notAnalyzable);
      final unknown = analyze(
        DocumentReader.read(Uint8List.fromList([1, 2, 3, 0, 5])),
      );
      expect(unknown.verdict, DocumentVerdict.unsupportedDocument);
    });

    test('fichiers abîmés ou tronqués : jamais d’erreur', () {
      final random = Random(7);
      final fixtures = Directory('test/document/fixtures').listSync();
      for (final file in fixtures.whereType<File>()) {
        final bytes = file.readAsBytesSync();
        for (final cut in [bytes.length ~/ 3, bytes.length * 2 ~/ 3]) {
          final part = Uint8List.sublistView(bytes, 0, cut);
          expect(() => analyze(DocumentReader.read(part)), returnsNormally);
          final noisy = Uint8List.fromList(bytes);
          for (var k = 0; k < 20 && noisy.isNotEmpty; k++) {
            noisy[random.nextInt(noisy.length)] = random.nextInt(256);
          }
          expect(() => analyze(DocumentReader.read(noisy)), returnsNormally);
        }
      }
    });

    test('texte très long : coupé, limite expliquée', () {
      final long = Uint8List.fromList(
        List.filled(DocumentReader.maxText + 100, 0x61),
      );
      final facts = DocumentReader.read(long, fileName: 'long.txt');
      expect(facts.text, hasLength(DocumentReader.maxText));
      expect(facts.textTruncated, isTrue);
      expect(
        analyze(facts).limitations.map((l) => l.code),
        contains(DocumentLimitationCodes.truncated),
      );
    });

    test('codes stables', () {
      expect(DocumentSignalCodes.all.toSet(), hasLength(16));
      for (final kind in DocumentKind.values) {
        expect(kind.code, matches(RegExp(r'^[a-z_]+$')));
      }
      expect(ContentType.document.code, 'document');
    });
  });
}
