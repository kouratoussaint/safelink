import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/speech/audio_copies.dart';
import 'package:safelink/core/web/web_media.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Sons et vibrations du verdict (jeu B choisi par le porteur le
// 10/12/2026) : un son court quand le verdict s'affiche, montant et léger
// quand rien n'est trouvé, double pour Attention, descendant pour Danger ;
// muet en silencieux ou en vibreur (Android), avec le bouton silencieux
// (iPhone). Chaque son va avec une
// vibration : légère, double ou forte. Sons faits par tools/sons/generer.py.

/// Son du verdict [level] ; `null` : pas de son (verdict incertain ou
/// impossible).
String? verdictSoundAsset(RiskLevel level) => switch (level) {
  RiskLevel.danger => 'assets/sons/verdict_danger.ogg',
  RiskLevel.attention => 'assets/sons/verdict_attention.ogg',
  RiskLevel.nothingObvious => 'assets/sons/verdict_rien.ogg',
  RiskLevel.uncertain || RiskLevel.notAnalyzable => null,
};

/// Lecture d'un son court.
abstract interface class EarconPlayer {
  /// Joue [asset] ; faux s'il n'a pas été joué (téléphone en silencieux,
  /// fichier absent, pas d'Android).
  Future<bool> play(String asset);
}

/// Lecture par Android (`VoicePlayer.kt`, méthode `earcon`) ou par
/// l'iPhone (`SafeLinkVoice`, méthode `earconFile`, copie `.m4a`).
final class PlatformEarconPlayer implements EarconPlayer {
  /// Crée le lecteur ; [bundle] fournit les fichiers ; [iphone] : copie
  /// `.m4a` rangée dans l'appli (par défaut : sur iPhone).
  new({AssetBundle? bundle, MethodChannel? channel, bool? iphone})
    : _bundle = bundle ?? rootBundle,
      _channel = channel ?? const MethodChannel('com.fasosoft.safelink/voix'),
      _iphone = iphone ?? readsM4aCopies;

  final AssetBundle _bundle;
  final MethodChannel _channel;
  final bool _iphone;

  @override
  Future<bool> play(String asset) async {
    try {
      if (_iphone) {
        return await _channel.invokeMethod<bool>('earconFile', {
              'file': m4aCopy(asset),
            }) ??
            false;
      }
      final sound = (await _bundle.load(asset)).buffer.asUint8List();
      return await _channel.invokeMethod<bool>('earcon', {'sound': sound}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
      // Fichier absent de l'APK : rootBundle lève une FlutterError.
      // ignore: avoid_catching_errors
    } on FlutterError {
      return false;
    }
  }
}

/// Vrai si les sons des résultats sont joués (par défaut).
final NotifierProvider<ResultSoundsController, bool> resultSoundsProvider =
    NotifierProvider(ResultSoundsController.new);

/// Lit et enregistre le réglage « Sons des résultats ».
class ResultSoundsController extends Notifier<bool> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'result_sounds_v1';

  @override
  bool build() {
    try {
      return ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? true;
    } on Object {
      return true;
    }
  }

  /// Active ou coupe les sons des résultats.
  Future<void> select({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }
}

/// Vibration du verdict [level] : légère, double ou forte.
Future<void> verdictHaptics(RiskLevel level) async {
  switch (level) {
    case RiskLevel.danger:
      await HapticFeedback.heavyImpact();
    case RiskLevel.attention:
      await HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 140));
      await HapticFeedback.mediumImpact();
    case RiskLevel.nothingObvious:
      await HapticFeedback.lightImpact();
    case RiskLevel.uncertain || RiskLevel.notAnalyzable:
      break;
  }
}

/// Son et vibration du verdict.
abstract interface class VerdictFeedback {
  /// Annonce le verdict [level] : vibration, et son si [sound].
  Future<void> announce(RiskLevel level, {required bool sound});
}

/// Son par Android, vibration par le retour tactile du système.
final class PlatformVerdictFeedback implements VerdictFeedback {
  /// Crée l'annonce ; [player] joue les sons.
  const new(this.player);

  /// Lecteur des sons.
  final EarconPlayer player;

  @override
  Future<void> announce(RiskLevel level, {required bool sound}) async {
    final haptics = verdictHaptics(level);
    final asset = verdictSoundAsset(level);
    if (sound && asset != null) await player.play(asset);
    await haptics;
  }
}

/// Annonce des verdicts (remplacée dans les tests).
final Provider<VerdictFeedback> verdictFeedbackProvider = Provider(
  (ref) => PlatformVerdictFeedback(
    kIsWeb ? const WebEarconPlayer() : PlatformEarconPlayer(),
  ),
);

/// Annonce le verdict [level] selon le réglage « Sons des résultats ».
Future<void> announceVerdict(WidgetRef ref, RiskLevel level) => ref
    .read(verdictFeedbackProvider)
    .announce(level, sound: ref.read(resultSoundsProvider));
