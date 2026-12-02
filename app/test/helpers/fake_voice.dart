import 'dart:async';

import 'package:safelink/core/speech/voice.dart';

/// Lecteur d'enregistrements simulé : garde les fichiers lus. [succeeds]
/// faux simule un enregistrement illisible ; [gate] fait durer la lecture.
final class FakeVoicePlayer implements VoicePlayer {
  new({this.succeeds = true});

  final bool succeeds;
  final List<List<String>> played = [];
  int stops = 0;
  Completer<void>? gate;

  @override
  Future<bool> play(List<String> assets) async {
    played.add(assets);
    final pending = gate;
    if (pending != null) {
      await pending.future;
      return false;
    }
    return succeeds;
  }

  @override
  Future<void> stop() async {
    stops++;
    final pending = gate;
    if (pending != null && !pending.isCompleted) pending.complete();
  }
}

/// Enregistrements de toutes les phrases du catalogue en [languages].
VoiceRecordings fakeRecordings(
  List<VoiceLanguage> languages, {
  bool Function(VoiceClip clip)? where,
}) => VoiceRecordings.fromAssets([
  for (final language in languages)
    for (final clip in voiceCatalog)
      if (where == null || where(clip))
        '$voiceAssetDir/${language.code}/${clip.id}.webm',
]);
