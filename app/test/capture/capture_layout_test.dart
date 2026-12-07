import 'dart:typed_data';
import 'dart:ui' show Locale, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/capture/annotated_capture.dart';
import 'package:safelink/features/capture/capture_layout.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../helpers/fake_capture.dart';
import 'capture_reader_test.dart' show tesseractOutput;

void main() {
  group('mots placés', () {
    test(
      'réponse d’Android : fractions de l’image, mots invalides écartés',
      () {
        final layout = CaptureLayout.fromPlatform(
          [
            {'text': 'Envoyez', 'line': 0, 'l': 0, 't': 0, 'r': 100, 'b': 20},
            {'text': 'le', 'line': 0, 'l': 110, 't': 0, 'r': 130, 'b': 20},
            {'text': ' ', 'line': 0, 'l': 0, 't': 0, 'r': 1, 'b': 1},
            {'text': 'code', 'line': 1, 'l': 0, 't': 30, 'r': 0, 'b': 50},
            {
              'text': 'code',
              'line': 1,
              'l': 0,
              't': 30,
              'r': 60,
              'b': 50,
              'c': 140,
            },
            'pas un mot',
          ],
          width: 200,
          height: 400,
        )!;
        expect(layout.words, hasLength(3));
        expect(layout.text, 'Envoyez le code');
        expect(layout.aspectRatio, 0.5);
        expect(layout.words.first.box, const Rect.fromLTRB(0, 0, 0.5, 0.05));
        expect(layout.words.last.confidence, 100);
        expect(CaptureLayout.fromPlatform(null, width: 1, height: 1), isNull);
        expect(
          CaptureLayout.fromPlatform(const [], width: 1, height: 1),
          isNull,
        );
        expect(
          CaptureLayout.fromPlatform(const [], width: 0, height: 1),
          isNull,
        );
      },
    );

    test('texte rebâti comme le texte remis en forme', () {
      final layout = fakeLayout(tesseractOutput);
      expect(layout.text, contains('https://orange-money-bonus.xyz'));
      expect(layout.text, contains('code reçu. 10:20\nCliquez'));
    });

    test('passage retrouvé : un cadre par ligne', () {
      final layout = fakeLayout('Envoyez le code\nreçu au 76 21 43 65');
      final text = layout.text;
      final start = text.indexOf('code');
      final end = text.indexOf('76');
      final boxes = layout.boxesFor(text, start, end);
      expect(boxes, hasLength(2));
      expect(boxes.first.top, lessThan(boxes.last.top));
    });

    test('texte corrigé : passage cherché sans espaces ni majuscules', () {
      final layout = fakeLayout('Envoyez le c0de\nreçu au 76 21 43 65');
      const corrected = 'ENVOYEZ le code reçu au 76214365';
      final boxes = layout.boxesFor(
        corrected,
        corrected.indexOf('76'),
        corrected.length,
      );
      expect(boxes, hasLength(1));
      // Le mot corrigé n'est plus sur l'image : pas de cadre.
      expect(layout.boxesFor(corrected, 11, 15), isEmpty);
      expect(layout.boxesFor(corrected, 5, 2), isEmpty);
    });

    test('mot mal lu : passage douteux', () {
      final layout = fakeLayout('Envoyez le code', confidence: 30);
      expect(layout.isDoubtful(layout.text, 0, 7), isTrue);
      expect(
        fakeLayout('Envoyez le code').isDoubtful('Envoyez le code', 0, 7),
        isFalse,
      );
    });
  });

  group('capture annotée', () {
    final l10n = lookupAppLocalizations(const Locale('fr'));

    test('lien et demande de code marqués, numérotés dans l’ordre', () {
      final layout = fakeLayout(tesseractOutput);
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        layout.text,
      ) as MessageOutcome;
      final data = annotateCapture(
        CaptureAttachment(image: Uint8List(0), layout: layout),
        layout.text,
        outcome,
        l10n,
      );
      expect(data.aspectRatio, 270 / 600);
      expect(data.marks, isNotEmpty);
      expect(
        [for (final m in data.marks) m.number],
        [for (var i = 1; i <= data.marks.length; i++) i],
      );
      // Le lien piégé est marqué, au moins en « Attention ».
      final link = data.marks.firstWhere(
        (m) => m.labels.contains('Lien suspect'),
      );
      expect(link.level.rank, greaterThanOrEqualTo(RiskLevel.attention.rank));
      expect(data.marks.map((m) => m.level), contains(RiskLevel.danger));
      // Marques dans l'ordre de lecture.
      final tops = [for (final m in data.marks) m.boxes.first.top];
      expect(tops, [...tops]..sort());
    });

    test('phrase par phrase : la phrase entière encadrée, avec son sens', () {
      final layout = fakeLayout(
        'Mon frère c’est moi Ali, j’ai\n'
        'changé de numéro. Je suis à\n'
        'l’hôpital, aide-moi avec 15 000 F,\n'
        'je te rembourse demain.',
      );
      final text = layout.text;
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        text,
      ) as MessageOutcome;
      final data = annotateCapture(
        CaptureAttachment(image: Uint8List(0), layout: layout),
        text,
        outcome,
        l10n,
      );
      expect(data.marks, hasLength(2));
      // Première phrase : deux lignes ; seconde : trois lignes.
      expect(data.marks[0].boxes, hasLength(2));
      expect(data.marks[0].labels, [l10n.sentenceMeaningNewNumber]);
      expect(data.marks[1].boxes, hasLength(3));
      expect(data.marks[1].level, RiskLevel.danger);
      expect(data.marks[1].labels, [l10n.sentenceMeaningFakeRelative]);
    });

    test('fausse alerte lue sans point : cadres précis, pas toute la page', () {
      // Comme sur une capture de navigateur : barre d'adresse, puis texte
      // sans ponctuation.
      final layout = fakeLayout(
        'wxyucheng.com/note\n'
        'Alerte de sécurité votre Android a été piraté\n'
        'Assistance sécurité Google\n'
        'Il y a une heure nous avons détecté que votre appareil\n'
        'Android a été piraté par quelqu’un depuis China',
      );
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        layout.text,
      ) as MessageOutcome;
      final data = annotateCapture(
        CaptureAttachment(image: Uint8List(0), layout: layout),
        layout.text,
        outcome,
        l10n,
      );
      expect(data.marks, isNotEmpty);
      // Chaque marque tient sur une ou deux lignes (le nom « Google », le
      // lien, « Android a été piraté » coupé en fin de ligne), jamais toute
      // la page.
      for (final mark in data.marks) {
        expect(mark.boxes.length, lessThanOrEqualTo(2));
      }
      expect(
        data.marks.expand((m) => m.labels),
        contains(l10n.sentenceMeaningFakeAlert),
      );
      expect(
        data.marks.expand((m) => m.labels),
        contains(l10n.sentenceMeaningClaimsOrganization),
      );
      // Un lien seulement incertain n'est pas marqué pour lui-même.
      expect(
        data.marks.expand((m) => m.labels),
        isNot(contains('Analyse insuffisante')),
      );
    });

    test('sans mots placés : image seule, sans marque', () {
      final outcome = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        'Envoyez le code reçu',
      ) as MessageOutcome;
      final data = annotateCapture(
        CaptureAttachment(image: Uint8List(0)),
        'Envoyez le code reçu',
        outcome,
        l10n,
      );
      expect(data.aspectRatio, isNull);
      expect(data.marks, isEmpty);
    });
  });
}
