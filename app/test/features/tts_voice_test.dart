import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/speech/speaker.dart';
import 'package:safelink/features/results/report.dart';

import '../helpers/fake_outgoing.dart';
import '../helpers/fake_speaker.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

Map<String, String> _raw(
  String name,
  String locale,
  String quality, {
  bool network = false,
  String features = '',
}) => {
  'name': name,
  'locale': locale,
  'quality': quality,
  'latency': 'normal',
  'network_required': network ? '1' : '0',
  'features': features,
};

void main() {
  test('voix françaises : la plus naturelle d’abord, sans Internet', () {
    final voices = frenchVoices([
      _raw('en-us-x-sfg-local', 'en-US', 'very high'),
      _raw('fr-fr-pico', 'fr-FR', 'normal'),
      _raw('fr-fr-x-frc-network', 'fr-FR', 'very high', network: true),
      _raw('fr-fr-x-frc-local', 'fr-FR', 'very high'),
      _raw('fr-ca-x-caa-local', 'fr-CA', 'very high'),
      _raw(
        'fr-fr-x-frd-local',
        'fr-FR',
        'very high',
        features: 'networkTimeoutMs\tnotInstalled',
      ),
    ]);
    expect(
      [for (final v in voices) v.name],
      [
        'fr-fr-x-frc-local',
        'fr-ca-x-caa-local',
        'fr-fr-x-frc-network',
        'fr-fr-pico',
      ],
    );
    expect(voices.first.natural, isTrue);
    expect(voices.last.natural, isFalse);
    expect(frenchVoices(null), isEmpty);
  });

  test('seule la fiche de « Services vocaux Google » peut s’ouvrir', () {
    expect(OfficialPages.allows(OfficialPages.googleTtsStore), isTrue);
    expect(
      OfficialPages.allows(
        Uri.parse(
          'https://play.google.com/store/apps/details?id=com.arnaque.app',
        ),
      ),
      isFalse,
    );
  });

  testWidgets('Paramètres : choisir une voix après l’avoir écoutée', (
    tester,
  ) async {
    final speaker = FakeSpeaker()
      ..setup = const VoiceSetup(
        voices: [
          TtsVoice(name: 'fr-a', locale: 'fr-FR', quality: 5),
          TtsVoice(name: 'fr-b', locale: 'fr-FR', quality: 4),
        ],
        usesGoogle: true,
        googleInstalled: true,
      );
    final prefs = await pumpSafeLinkApp(tester, speaker: speaker);
    await openSettings(tester, SettingsSection.display);
    final row = find.text('Voix française');
    await flow.scrollTo(tester, row);
    expect(find.text('Automatique (la plus naturelle)'), findsOneWidget);
    expect(find.text('Une voix plus naturelle'), findsNothing);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Écouter cette voix').last);
    await tester.pumpAndSettle();
    expect(speaker.previews.single.$2, 'fr-b');
    await tester.tap(find.text('Voix 2'));
    await tester.pumpAndSettle();
    expect(prefs.getString(TtsVoiceController.storageKey), 'fr-b');
    expect(find.text('Voix 2'), findsOneWidget);
  });

  testWidgets('pas de voix naturelle : proposer « Services vocaux Google »', (
    tester,
  ) async {
    final speaker = FakeSpeaker()
      ..setup = const VoiceSetup(
        voices: [TtsVoice(name: 'fr-pico', locale: 'fr-FR', quality: 3)],
      );
    final outgoing = FakeOutgoingShare();
    await pumpSafeLinkApp(tester, speaker: speaker, outgoingShare: outgoing);
    await openSettings(tester, SettingsSection.display);
    final row = find.text('Une voix plus naturelle');
    await flow.scrollTo(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(outgoing.opened, [OfficialPages.googleTtsStore]);
  });
}
