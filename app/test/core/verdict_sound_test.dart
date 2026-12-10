import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/speech/verdict_sound.dart';
import 'package:safelink_engine/safelink_engine.dart';

import '../features/analysis_flow_test.dart'
    show analyze, enterText, scamMessage;
import '../helpers/fake_verdict_feedback.dart';
import '../helpers/pump_app.dart';

final class _RecordingPlayer implements EarconPlayer {
  final played = <String>[];

  @override
  Future<bool> play(String asset) async {
    played.add(asset);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.fasosoft.safelink/voix');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('un son par verdict tranché, présent dans l’appli', () {
    for (final level in RiskLevel.values) {
      final asset = verdictSoundAsset(level);
      final expected = switch (level) {
        RiskLevel.danger ||
        RiskLevel.attention ||
        RiskLevel.nothingObvious => true,
        _ => false,
      };
      expect(asset != null, expected, reason: level.name);
      if (asset != null) {
        final file = File(asset);
        expect(file.existsSync(), isTrue, reason: asset);
        // Son court : quelques kilo-octets.
        expect(file.lengthSync(), lessThan(20000), reason: asset);
      }
    }
    expect(
      File('android/app/src/main/res/raw/alerte_urgente.ogg').readAsBytesSync(),
      File('assets/sons/verdict_danger.ogg').readAsBytesSync(),
    );
  });

  test('le son passe par le canal de la voix (méthode earcon)', () async {
    MethodCall? call;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (c) async {
          call = c;
          return true;
        });
    final played = await PlatformEarconPlayer().play(
      'assets/sons/verdict_danger.ogg',
    );
    expect(played, isTrue);
    expect(call!.method, 'earcon');
    final sound = (call!.arguments as Map)['sound'] as Uint8List;
    expect(String.fromCharCodes(sound.take(4)), 'OggS');
  });

  test('sans Android ni fichier : pas de son, pas d’erreur', () async {
    expect(
      await PlatformEarconPlayer().play('assets/sons/verdict_danger.ogg'),
      isFalse,
    );
    expect(
      await PlatformEarconPlayer().play('assets/sons/absent.ogg'),
      isFalse,
    );
  });

  test('le son suit le réglage, la vibration toujours', () async {
    final player = _RecordingPlayer();
    final feedback = PlatformVerdictFeedback(player);
    await feedback.announce(RiskLevel.danger, sound: false);
    expect(player.played, isEmpty);
    await feedback.announce(RiskLevel.attention, sound: true);
    await feedback.announce(RiskLevel.uncertain, sound: true);
    expect(player.played, ['assets/sons/verdict_attention.ogg']);
  });

  test('interrupteur : petite vibration puis l’action', () {
    final haptics = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (c) async {
          if (c.method == 'HapticFeedback.vibrate') {
            haptics.add(c.arguments as String);
          }
          return null;
        });
    bool? value;
    withTap((v) => value = v)!(true);
    expect(value, isTrue);
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    expect(withTap(null), isNull);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('un message dangereux s’annonce avec le son Danger', (
    tester,
  ) async {
    final feedback = FakeVerdictFeedback();
    await pumpSafeLinkApp(tester, verdictFeedback: feedback);
    await enterText(tester, scamMessage);
    await analyze(tester, 'Vérifier');
    expect(feedback.announced, [(level: RiskLevel.danger, sound: true)]);
  });

  testWidgets('« Sons des résultats » coupé : vibration seule', (tester) async {
    final feedback = FakeVerdictFeedback();
    await pumpSafeLinkApp(
      tester,
      verdictFeedback: feedback,
      preferences: {ResultSoundsController.storageKey: false},
    );
    await enterText(tester, scamMessage);
    await analyze(tester, 'Vérifier');
    expect(feedback.announced, [(level: RiskLevel.danger, sound: false)]);
  });
}
