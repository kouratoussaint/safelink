import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/speech/voice.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

import '../helpers/fake_speaker.dart';
import '../helpers/fake_voice.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

void main() {
  test('étapes : phrases enregistrées groupées, le reste au téléphone', () {
    const clips = {'Danger !': 'a.webm', 'Supprimez le message': 'b.webm'};
    expect(
      frenchSteps([
        'Danger !',
        'Le message parle de exemple.bf',
        'Supprimez le message',
        ' ',
      ], clips),
      const [
        SpeechStep(files: ['a.webm']),
        SpeechStep(text: 'Le message parle de exemple.bf'),
        SpeechStep(files: ['b.webm']),
      ],
    );
  });

  test('index des phrases : fichiers présents, phrases clés couvertes', () {
    final dir = Directory('assets/voix/fr');
    final index = jsonDecode(
      File('${dir.path}/index.json').readAsStringSync(),
    ) as Map<String, Object?>;
    for (final file in index.values) {
      expect(File('${dir.path}/$file').existsSync(), isTrue, reason: '$file');
    }
    final l10n = lookupAppLocalizations(const Locale('fr'));
    for (final text in [
      l10n.heroDanger,
      l10n.heroAttention,
      l10n.heroNothingObvious,
      l10n.listenWhatToDo,
      l10n.actNeverShareCodes,
      l10n.sigAskCode,
    ]) {
      expect(index.containsKey(text.trim()), isTrue, reason: text);
    }
  });

  testWidgets('Écouter : voix enregistrée, texte variable au téléphone', (
    tester,
  ) async {
    final speaker = FakeSpeaker();
    final player = FakeVoicePlayer();
    final l10n = lookupAppLocalizations(const Locale('fr'));
    await pumpSafeLinkApp(
      tester,
      speaker: speaker,
      voicePlayer: player,
      frenchClips: {
        l10n.heroDanger.trim(): 'assets/voix/fr/danger.webm',
        l10n.listenWhatToDo.trim(): 'assets/voix/fr/que_faire.webm',
      },
    );
    await flow.enterText(
      tester,
      'Orange Money : votre compte sera bloqué. Envoyez le code secret au '
      '70 12 34 56 avant 18h.',
    );
    await flow.analyze(tester, 'Vérifier');
    await tester.tap(find.text('Écouter').first);
    await tester.pumpAndSettle();
    expect(player.played, [
      ['assets/voix/fr/danger.webm'],
      ['assets/voix/fr/que_faire.webm'],
    ]);
    expect(speaker.spoken, isNotEmpty);
    expect(
      speaker.spoken.join(' '),
      isNot(contains(l10n.listenWhatToDo.trim())),
    );
  });

  testWidgets('voix enregistrée coupée : tout par la voix du téléphone', (
    tester,
  ) async {
    final speaker = FakeSpeaker();
    final player = FakeVoicePlayer();
    final l10n = lookupAppLocalizations(const Locale('fr'));
    await pumpSafeLinkApp(
      tester,
      speaker: speaker,
      voicePlayer: player,
      frenchClips: {l10n.heroDanger.trim(): 'assets/voix/fr/danger.webm'},
      preferences: {NaturalVoiceController.storageKey: false},
    );
    await flow.enterText(
      tester,
      'Orange Money : votre compte sera bloqué. Envoyez le code secret au '
      '70 12 34 56 avant 18h.',
    );
    await flow.analyze(tester, 'Vérifier');
    await tester.tap(find.text('Écouter').first);
    await tester.pumpAndSettle();
    expect(player.played, isEmpty);
    expect(speaker.spoken, hasLength(1));
  });
}
