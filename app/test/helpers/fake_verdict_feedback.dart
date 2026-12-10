import 'package:safelink/core/speech/verdict_sound.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Annonce des verdicts sans son ni vibration : garde la trace des appels.
final class FakeVerdictFeedback implements VerdictFeedback {
  /// Verdicts annoncés, avec le son demandé ou non.
  final List<({RiskLevel level, bool sound})> announced = [];

  @override
  Future<void> announce(RiskLevel level, {required bool sound}) async =>
      announced.add((level: level, sound: sound));
}
