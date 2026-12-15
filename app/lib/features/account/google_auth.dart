import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

// Connexion avec un compte Google (choix du porteur, 08/12/2026) :
// le téléphone demande à Google un jeton d'identité pour SafeLink, puis
// Supabase l'échange contre une session. Identifiant du client « Web » du
// projet Google, public (il figure dans chaque APK) ; vide : bouton caché.
const googleServerClientId = String.fromEnvironment(
  'SAFELINK_GOOGLE_CLIENT_ID',
  defaultValue: _defaultClientId,
);
const _defaultClientId =
    '259529535055-32fcauk9vu1uov7l0cisooqa0n7qfgd5.apps.googleusercontent.com';

// Client « iOS » du même projet Google (identifiant public). Vide : pas de
// Google sur iPhone. À renseigner avec le schéma d'URL inversé dans
// ios/Runner/Info.plist (CFBundleURLTypes), sans quoi Google refuse.
const googleIosClientId = String.fromEnvironment(
  'SAFELINK_GOOGLE_IOS_CLIENT_ID',
);

/// Connexion Google ; remplacée dans les tests.
abstract interface class GoogleAuth {
  /// Vrai si le bouton « Continuer avec Google » peut être proposé.
  bool get available;

  /// Jeton d'identité du compte choisi, ou `null` si la personne annule.
  Future<String?> idToken();

  /// Oublie le compte choisi (déconnexion).
  Future<void> signOut();
}

/// Sans Google (version non configurée, Mac, tests).
final class NoGoogleAuth implements GoogleAuth {
  const new();

  @override
  bool get available => false;

  @override
  Future<String?> idToken() async => null;

  @override
  Future<void> signOut() async {}
}

/// Google Sign-In d'Android et de l'iPhone.
final class PluginGoogleAuth implements GoogleAuth {
  new();

  bool _ready = false;

  @override
  bool get available => true;

  Future<void> _init() async {
    if (_ready) return;
    await GoogleSignIn.instance.initialize(
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? googleIosClientId
          : null,
      serverClientId: googleServerClientId,
    );
    _ready = true;
  }

  @override
  Future<String?> idToken() async {
    await _init();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    if (!_ready) return;
    try {
      await GoogleSignIn.instance.signOut();
    } on Object {
      // Rien à faire : la session SafeLink est déjà fermée.
    }
  }
}

/// Connexion Google de cette version.
final Provider<GoogleAuth> googleAuthProvider = Provider(
  (ref) =>
      !kIsWeb &&
          googleServerClientId.isNotEmpty &&
          (defaultTargetPlatform == TargetPlatform.android ||
              (defaultTargetPlatform == TargetPlatform.iOS &&
                  googleIosClientId.isNotEmpty))
      ? PluginGoogleAuth()
      : const NoGoogleAuth(),
);
