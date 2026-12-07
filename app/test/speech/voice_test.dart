import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/speech/voice.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/features/results/verdict_hero.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_voice.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));

  group('catalogue', () {
    test('identifiants uniques, textes distincts et non vides', () {
      final ids = voiceCatalog.map((c) => c.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids, everyElement(matches(RegExp(r'^[a-z_]+$'))));
      final texts = voiceCatalog.map((c) => c.french(l10n)).toList();
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
      expect(
        voiceCatalog.where((c) => c.kind == VoiceClipKind.verdict),
        hasLength(10),
      );
    });

    test('chaque indice de message et chaque geste a sa phrase', () {
      for (final code in MessageSignalCodes.all) {
        if (code == MessageSignalCodes.defangedLink) continue;
        final label = signalPictogram(code, l10n)!.label;
        expect(voiceClipFor(l10n, label), isNotNull, reason: code);
      }
      for (final code in [
        'DO_NOT_OPEN',
        'DELETE_MESSAGE',
        'IF_ALREADY_OPENED',
        'NEVER_SHARE_CODES',
        'VERIFY_OFFICIAL_CHANNEL',
        'OPEN_ONLY_IF_EXPECTED',
        'CHECK_BALANCE_OFFICIAL',
        'DO_NOT_DIAL',
        'IGNORE_FAKE_ALERT',
        'CALL_USUAL_NUMBER',
        'DO_NOT_PAY',
        'REPORT_AND_BLOCK',
        'STAY_ALERT',
        'STAY_ON_OFFICIAL_CHANNELS',
        'PASTE_MESSAGE',
        'APK_DO_NOT_INSTALL',
        'APK_DELETE_FILE',
        'APK_USE_STORE',
        'APK_IF_INSTALLED',
        'APK_WARN_SENDER',
      ]) {
        final label = actionPictogram(code, l10n)!.label;
        expect(voiceClipFor(l10n, label), isNotNull, reason: code);
      }
      expect(voiceClipFor(l10n, 'texte inconnu'), isNull);
    });

    test('docs/VOIX.md à jour', () {
      final doc = File('../docs/VOIX.md').readAsStringSync();
      final rows = RegExp(
        r'^\| \d+ \| `([a-z_]+)` \| (.+) \|$',
        multiLine: true,
      ).allMatches(doc).map((m) => (m[1]!, m[2]!.replaceAll(r'\|', '|')));
      expect(rows.toList(), [
        for (final clip in voiceCatalog) (clip.id, clip.french(l10n)),
      ], reason: 'Lancer python3 tools/voix/document.py');
    });
  });

  group('inventaire des enregistrements', () {
    test('lecture de la liste des fichiers', () {
      final recordings = VoiceRecordings.fromAssets(const [
        'assets/voix/mos/hero_danger.webm',
        'assets/voix/mos/hero_danger.mp3',
        'assets/voix/mos/level_danger.m4a',
        'assets/voix/mos/inconnu.webm',
        'assets/voix/xx/hero_danger.webm',
        'assets/voix/fr/hero_danger.webm',
        'assets/voix/dyu/hero_danger.wav',
        'assets/brand/logo.png',
      ]);
      expect(recordings.paths.keys, [VoiceLanguage.moore]);
      expect(recordings.paths[VoiceLanguage.moore], {
        'hero_danger': 'assets/voix/mos/hero_danger.webm',
        'level_danger': 'assets/voix/mos/level_danger.m4a',
      });
      expect(recordings.countFor(VoiceLanguage.moore), 2);
      expect(recordings.countFor(VoiceLanguage.dioula), 0);
      // Plusieurs formats pour une phrase : le format préféré est retenu.
      expect(
        VoiceRecordings.fromAssets(const [
          'assets/voix/mos/hero_danger.mp3',
          'assets/voix/mos/hero_danger.ogg',
        ]).paths[VoiceLanguage.moore]!['hero_danger'],
        'assets/voix/mos/hero_danger.ogg',
      );
    });

    test('langue proposée seulement avec les dix phrases du verdict', () {
      final partial = fakeRecordings([
        VoiceLanguage.moore,
      ], where: (c) => c.id != 'level_unreadable');
      expect(partial.isAvailable(VoiceLanguage.moore), isFalse);
      expect(partial.filesFor(VoiceLanguage.moore, ['hero_danger']), isNull);

      final verdictOnly = fakeRecordings([
        VoiceLanguage.dioula,
      ], where: (c) => c.kind == VoiceClipKind.verdict);
      expect(verdictOnly.isAvailable(VoiceLanguage.dioula), isTrue);
      expect(verdictOnly.isAvailable(VoiceLanguage.moore), isFalse);
      expect(verdictOnly.isAvailable(VoiceLanguage.french), isFalse);
      // Phrases manquantes sautées.
      expect(
        verdictOnly.filesFor(VoiceLanguage.dioula, [
          'hero_danger',
          'level_danger',
          'sig_ask_code',
          'what_to_do',
        ]),
        [
          'assets/voix/dyu/hero_danger.webm',
          'assets/voix/dyu/level_danger.webm',
        ],
      );
      expect(verdictOnly.filesFor(VoiceLanguage.dioula, const []), isNull);
      expect(
        verdictOnly.filesFor(VoiceLanguage.french, ['hero_danger']),
        isNull,
      );
      expect(VoiceRecordings.empty.isAvailable(VoiceLanguage.moore), isFalse);
    });
  });

  test('phrases lues pour un verdict', () {
    final result = MessageAnalyzer().analyze(
      'Bonjour, je suis agent Orange Money. Envoyez-moi le code reçu.',
      const AnalysisContext(),
    );
    final speech = verdictSpeech(
      l10n,
      VerdictPresentation.forMessage(result, l10n),
      signals: result.signals,
      actions: result.recommendedActions,
    );
    expect(speech.text, startsWith('Danger\u00a0!'));
    expect(speech.clips.take(2), ['hero_danger', 'level_danger']);
    expect(speech.clips, containsAll(['sig_ask_code', 'what_to_do']));
    expect(speech.clips, contains('act_never_share_codes'));
    expect(
      speech.clips.indexOf('what_to_do'),
      lessThan(speech.clips.indexOf('act_never_share_codes')),
    );
    for (final id in speech.clips) {
      expect(voiceCatalog.map((c) => c.id), contains(id));
    }
  });

  test('langue choisie conservée', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    expect(container.read(voiceLanguageProvider), VoiceLanguage.french);
    await container
        .read(voiceLanguageProvider.notifier)
        .select(VoiceLanguage.fulfulde);
    expect(prefs.getString(VoiceLanguageController.storageKey), 'ful');

    SharedPreferences.setMockInitialValues({
      VoiceLanguageController.storageKey: 'dyu',
    });
    final other = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
    );
    addTearDown(other.dispose);
    expect(other.read(voiceLanguageProvider), VoiceLanguage.dioula);
    expect(VoiceLanguage.french.isRecorded, isFalse);
    expect(VoiceLanguage.moore.isRecorded, isTrue);
  });
}
