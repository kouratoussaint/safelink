import 'package:flutter/foundation.dart' show immutable, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/share/shortcuts.dart';

/// Ce qui vient d'être copié, d'après la seule description du
/// presse-papiers : son texte n'est pas lu.
enum CopiedKind {
  /// Android 12 et plus, iPhone : le système a reconnu un lien.
  link,

  /// Android 11 et moins : du texte, sans savoir lequel.
  text,
}

/// Contenu copié signalé par le bandeau de l'accueil.
@immutable
final class CopiedClip {
  const new({required this.kind, required this.stamp, required this.age});

  /// Lu sur la réponse du canal (`kind`, `stamp`, `age`).
  static CopiedClip? fromPlatform(Object? value) {
    if (value is! Map) return null;
    final kind = switch (value['kind']) {
      'link' => CopiedKind.link,
      'text' => CopiedKind.text,
      _ => null,
    };
    final stamp = value['stamp'];
    final age = value['age'];
    if (kind == null || stamp is! int || stamp <= 0 || age is! int) {
      return null;
    }
    return CopiedClip(
      kind: kind,
      stamp: stamp,
      age: Duration(milliseconds: age),
    );
  }

  final CopiedKind kind;

  /// Heure de la copie (millisecondes depuis 1970) : sert à ne pas
  /// reproposer le même contenu.
  final int stamp;

  /// Temps écoulé depuis la copie.
  final Duration age;

  @override
  bool operator ==(Object other) =>
      other is CopiedClip && other.kind == kind && other.stamp == stamp;

  @override
  int get hashCode => Object.hash(kind, stamp);
}

/// Description du presse-papiers, servie par Android.
abstract interface class CopiedClipSource {
  /// Ce qui vient d'être copié, ou `null` (rien, contenu marqué sensible,
  /// texte qui n'est pas un lien sur Android 12 et plus, Android 7).
  Future<CopiedClip?> peek();
}

/// Source servie par `MainActivity` ou, sur iPhone, `SafeLinkClipboard`
/// (méthode `clipHint` du canal des raccourcis) ; `null` ailleurs.
final class PlatformCopiedClipSource implements CopiedClipSource {
  new({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(PlatformShortcuts.name);

  final MethodChannel _channel;

  @override
  Future<CopiedClip?> peek() async {
    try {
      return CopiedClip.fromPlatform(
        await _channel.invokeMethod<Object?>('clipHint'),
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// Source du presse-papiers ; remplacée dans les tests.
final copiedClipSourceProvider = Provider<CopiedClipSource>(
  (ref) => PlatformCopiedClipSource(),
);

/// Bandeau « Vous venez de copier un lien » de l'accueil.
///
/// Montré pour une copie de moins de 30 minutes que l'utilisateur n'a ni
/// vérifiée ni écartée, et qui ne vient pas de SafeLink lui-même. Le texte
/// copié n'est lu que lorsque l'utilisateur touche « Vérifier ».
final copiedHintProvider = NotifierProvider<CopiedHintController, CopiedClip?>(
  CopiedHintController.new,
);

/// Lit et écarte le contenu copié signalé.
class CopiedHintController extends Notifier<CopiedClip?> {
  /// Clé de la dernière copie écartée ou vérifiée.
  static const storageKey = 'copied_hint_handled';

  /// Au-delà, la copie est trop ancienne pour « vous venez de copier ».
  static const maxAge = Duration(minutes: 30);

  /// Écart toléré entre une copie faite dans SafeLink et l'heure donnée
  /// par Android.
  static const ownCopyWindow = Duration(seconds: 5);

  @override
  CopiedClip? build() => null;

  /// Relit la description du presse-papiers (à l'ouverture de l'accueil
  /// et au retour dans SafeLink).
  Future<void> refresh() async {
    final clip = await ref.read(copiedClipSourceProvider).peek();
    if (!ref.mounted) return;
    state = clip != null && shows(clip) ? clip : null;
  }

  /// Vrai si [clip] mérite le bandeau.
  @visibleForTesting
  bool shows(CopiedClip clip) {
    if (clip.age > maxAge) return false;
    final handled = ref.read(sharedPreferencesProvider).getInt(storageKey);
    if (handled != null && clip.stamp <= handled) return false;
    final own = lastOwnCopy;
    if (own != null &&
        (clip.stamp - own.millisecondsSinceEpoch).abs() <=
            ownCopyWindow.inMilliseconds) {
      return false;
    }
    return true;
  }

  /// Le bandeau ne revient plus pour cette copie (croix ou vérification).
  Future<void> handle() async {
    final clip = state;
    state = null;
    if (clip == null) return;
    await ref.read(sharedPreferencesProvider).setInt(storageKey, clip.stamp);
  }
}
