import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/speech/voice.dart';

import '../helpers/fake_speaker.dart';
import '../helpers/fake_voice.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

const _scam =
    'Bonjour, je suis agent Orange Money. Envoyez-moi le code que vous '
    'venez de recevoir.';

Future<void> _openVoiceSettings(WidgetTester tester) async {
  await openSettings(tester, SettingsSection.display);
  await flow.scrollTo(tester, find.text('Fulfuldé'));
}

Future<void> _listen(WidgetTester tester) async {
  await flow.enterText(tester, _scam);
  await flow.analyze(tester, 'Vérifier');
  await tester.tap(find.text('Écouter').first);
  await tester.pumpAndSettle();
}

void main() {
  group('choix de la voix', () {
    testWidgets('sans enregistrement : seul le français est proposé', (
      tester,
    ) async {
      await pumpSafeLinkApp(tester);
      await _openVoiceSettings(tester);
      expect(find.text('Voix du téléphone, lit tout'), findsOneWidget);
      expect(find.text('Enregistrements à venir'), findsNWidgets(3));
      final moore = tester.widget<RadioListTile<VoiceLanguage>>(
        find.widgetWithText(RadioListTile<VoiceLanguage>, 'Mooré'),
      );
      expect(moore.enabled, isFalse);
    });

    testWidgets('langue enregistrée : choisie et conservée', (tester) async {
      final prefs = await pumpSafeLinkApp(
        tester,
        voiceRecordings: fakeRecordings([VoiceLanguage.moore]),
      );
      await _openVoiceSettings(tester);
      expect(find.text('Enregistrements à venir'), findsNWidgets(2));
      await tester.ensureVisible(find.text('Mooré'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mooré'));
      await tester.pumpAndSettle();
      expect(prefs.getString(VoiceLanguageController.storageKey), 'mos');
    });
  });

  group('« Écouter » en langue nationale', () {
    testWidgets('verdict, indices et gestes enregistrés, dans l’ordre', (
      tester,
    ) async {
      final speaker = FakeSpeaker();
      final player = FakeVoicePlayer();
      await pumpSafeLinkApp(
        tester,
        speaker: speaker,
        voicePlayer: player,
        voiceRecordings: fakeRecordings([VoiceLanguage.moore]),
        preferences: {VoiceLanguageController.storageKey: 'mos'},
      );
      await _listen(tester);

      expect(speaker.spoken, isEmpty);
      final files = player.played.single;
      expect(files.take(2), [
        'assets/voix/mos/hero_danger.webm',
        'assets/voix/mos/level_danger.webm',
      ]);
      expect(files, contains('assets/voix/mos/sig_ask_code.webm'));
      expect(files, contains('assets/voix/mos/act_never_share_codes.webm'));
    });

    testWidgets('enregistrement illisible : voix du téléphone', (tester) async {
      final speaker = FakeSpeaker();
      await pumpSafeLinkApp(
        tester,
        speaker: speaker,
        voicePlayer: FakeVoicePlayer(succeeds: false),
        voiceRecordings: fakeRecordings([VoiceLanguage.dioula]),
        preferences: {VoiceLanguageController.storageKey: 'dyu'},
      );
      await _listen(tester);
      expect(speaker.spoken.single, startsWith('Danger\u00a0!'));
    });

    testWidgets('langue plus disponible : voix du téléphone', (tester) async {
      final speaker = FakeSpeaker();
      final player = FakeVoicePlayer();
      await pumpSafeLinkApp(
        tester,
        speaker: speaker,
        voicePlayer: player,
        voiceRecordings: fakeRecordings([
          VoiceLanguage.moore,
        ], where: (c) => c.id != 'hero_danger'),
        preferences: {VoiceLanguageController.storageKey: 'mos'},
      );
      await _listen(tester);
      expect(player.played, isEmpty);
      expect(speaker.spoken, hasLength(1));
    });

    testWidgets('arrêt : rien n’est relu en français', (tester) async {
      final speaker = FakeSpeaker();
      final player = FakeVoicePlayer()..gate = Completer<void>();
      await pumpSafeLinkApp(
        tester,
        speaker: speaker,
        voicePlayer: player,
        voiceRecordings: fakeRecordings([VoiceLanguage.fulfulde]),
        preferences: {VoiceLanguageController.storageKey: 'ful'},
      );
      await flow.enterText(tester, _scam);
      await flow.analyze(tester, 'Vérifier');
      await tester.tap(find.text('Écouter').first);
      await tester.pump();
      expect(player.played, hasLength(1));
      await tester.tap(find.text('Arrêter').first);
      await tester.pumpAndSettle();
      expect(player.stops, greaterThan(0));
      expect(speaker.spoken, isEmpty);
      expect(find.text('Écouter'), findsWidgets);
    });
  });
}
