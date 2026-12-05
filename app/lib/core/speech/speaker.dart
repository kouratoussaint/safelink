import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/speech/tts_voices.dart';

export 'package:safelink/core/speech/tts_voices.dart';

/// Lecture à voix haute, pour qui lit difficilement.
abstract interface class Speaker {
  /// Lit [text] et se termine à la fin de la lecture. Faux si le téléphone
  /// ne sait pas lire le français à voix haute.
  Future<bool> speak(String text);

  /// Interrompt la lecture en cours.
  Future<void> stop();

  /// Voix françaises du téléphone et moteur utilisé.
  Future<VoiceSetup> describe();

  /// Lit [text] avec la voix [voice] (essai dans les Paramètres).
  Future<bool> preview(String text, TtsVoice voice);
}

/// Voix françaises du téléphone.
@immutable
final class VoiceSetup {
  /// Crée la description.
  const new({
    this.voices = const [],
    this.usesGoogle = false,
    this.googleInstalled = false,
  });

  /// Voix françaises installées, la meilleure d'abord.
  final List<TtsVoice> voices;

  /// Vrai si la lecture passe par « Services vocaux Google ».
  final bool usesGoogle;

  /// Vrai si « Services vocaux Google » est installé.
  final bool googleInstalled;

  /// Vrai si une voix naturelle est disponible.
  bool get hasNatural => voices.any((v) => v.natural);
}

/// Synthèse vocale du téléphone (Android), en français, sans connexion
/// quand la voix est installée. Rien n'est envoyé par SafeLink.
///
/// SafeLink prend « Services vocaux Google » s'il est installé, puis la
/// voix française la plus naturelle, ou celle choisie dans les Paramètres.
final class DeviceSpeaker implements Speaker {
  /// Crée le lecteur ; [preferredVoice] donne le nom de la voix choisie
  /// (`null` : la meilleure).
  new({String? Function()? preferredVoice})
    : _preferredVoice = preferredVoice ?? (() => null);

  final String? Function() _preferredVoice;
  FlutterTts? _tts;
  bool _ready = false;
  String? _applied;
  VoiceSetup _setup = const VoiceSetup();

  /// Débit un peu plus lent que la normale (0,5), pour être bien compris
  /// sans paraître mécanique.
  static const rate = 0.46;

  /// À rappeler quand la voix choisie change.
  void reset() => _ready = false;

  Future<bool> _prepare() async {
    final preferred = _preferredVoice();
    if (_ready && preferred == _applied) return true;
    final tts = _tts ??= FlutterTts();
    await tts.awaitSpeakCompletion(true);
    final engines = [for (final e in await tts.getEngines as List? ?? []) '$e'];
    final googleInstalled = engines.contains(googleTtsEngine);
    final defaultEngine = '${await tts.getDefaultEngine}';
    var usesGoogle = defaultEngine == googleTtsEngine;
    if (!usesGoogle && googleInstalled) {
      usesGoogle = _ok(await tts.setEngine(googleTtsEngine));
      // Moteur de Google indisponible (désactivé…) : retour au moteur du
      // téléphone.
      if (!usesGoogle) await tts.setEngine(defaultEngine);
    }
    var language = false;
    for (final tag in const ['fr-FR', 'fr']) {
      if (await tts.isLanguageAvailable(tag) == true &&
          _ok(await tts.setLanguage(tag))) {
        language = true;
        break;
      }
    }
    if (!language) return false;
    final voices = frenchVoices(await tts.getVoices);
    _setup = VoiceSetup(
      voices: voices,
      usesGoogle: usesGoogle,
      googleInstalled: googleInstalled,
    );
    final chosen =
        voices.where((v) => v.name == preferred).firstOrNull ??
        voices.firstOrNull;
    if (chosen != null) await tts.setVoice(chosen.platform);
    await tts.setSpeechRate(rate);
    _applied = preferred;
    return _ready = true;
  }

  static bool _ok(Object? result) => result == 1 || result == true;

  @override
  Future<bool> speak(String text) async {
    try {
      if (!await _prepare()) return false;
      return _ok(await _tts!.speak(text));
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<VoiceSetup> describe() async {
    try {
      await _prepare();
    } on PlatformException {
      return _setup;
    } on MissingPluginException {
      return _setup;
    }
    return _setup;
  }

  @override
  Future<bool> preview(String text, TtsVoice voice) async {
    try {
      if (!await _prepare()) return false;
      final tts = _tts!;
      await tts.stop();
      await tts.setVoice(voice.platform);
      final spoken = _ok(await tts.speak(text));
      // La voix choisie reprend sa place à la lecture suivante.
      _ready = false;
      return spoken;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts?.stop();
    } on PlatformException {
      // Rien à interrompre.
    } on MissingPluginException {
      // Rien à interrompre.
    }
  }
}

/// Voix française choisie dans les Paramètres ; `null` : la meilleure du
/// téléphone.
final ttsVoiceProvider = NotifierProvider<TtsVoiceController, String?>(
  TtsVoiceController.new,
);

/// Lit et enregistre la voix choisie.
class TtsVoiceController extends Notifier<String?> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'tts_voice_v1';

  @override
  String? build() => ref.watch(sharedPreferencesProvider).getString(storageKey);

  /// Choisit [voice] ; `null` : la meilleure du téléphone.
  Future<void> select(String? voice) async {
    state = voice;
    final prefs = ref.read(sharedPreferencesProvider);
    if (voice == null) {
      await prefs.remove(storageKey);
    } else {
      await prefs.setString(storageKey, voice);
    }
  }
}

/// Lecteur à voix haute de l'application.
final speakerProvider = Provider<Speaker>((ref) {
  final speaker = DeviceSpeaker(
    preferredVoice: () => ref.read(ttsVoiceProvider),
  );
  ref.onDispose(speaker.stop);
  return speaker;
});

/// Voix françaises du téléphone (Paramètres).
final FutureProvider<VoiceSetup> voiceSetupProvider =
    FutureProvider.autoDispose<VoiceSetup>(
      (ref) => ref.watch(speakerProvider).describe(),
    );

/// Termine [text] par un point s'il n'a pas déjà une ponctuation finale,
/// pour que la voix marque une pause entre les phrases.
String spokenSentence(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return trimmed;
  return RegExp(r'[.!?…:]$').hasMatch(trimmed) ? trimmed : '$trimmed.';
}
