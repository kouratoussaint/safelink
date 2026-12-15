import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, immutable, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/account/google_auth.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

// « Se connecter avec Apple » sur iPhone (lot i2, ADR 0041) : l'App Store
// l'exige dès qu'une connexion par un autre service (Google) est proposée
// (règle 4.8). L'iPhone demande à Apple un jeton d'identité lié à un nombre
// aléatoire (« nonce »), puis Supabase l'échange contre une session.

/// Identité donnée par Apple.
@immutable
final class AppleCredential {
  /// Crée l'identité.
  const new({required this.idToken, required this.nonce, this.name});

  /// Jeton d'identité signé par Apple.
  final String idToken;

  /// Nombre aléatoire d'origine (Apple n'en a reçu que l'empreinte).
  final String nonce;

  /// Nom choisi par la personne : Apple ne le donne qu'à la première
  /// connexion, et jamais dans le jeton.
  final String? name;
}

/// Connexion Apple ; remplacée dans les tests.
abstract interface class AppleAuth {
  /// Vrai si l'appareil sait faire « Se connecter avec Apple ».
  bool get supported;

  /// Identité du compte Apple, ou `null` si la personne annule.
  Future<AppleCredential?> credential();
}

/// Sans Apple (Android, Mac, web, tests).
final class NoAppleAuth implements AppleAuth {
  const new();

  @override
  bool get supported => false;

  @override
  Future<AppleCredential?> credential() async => null;
}

/// « Se connecter avec Apple » de l'iPhone.
final class PluginAppleAuth implements AppleAuth {
  const new();

  @override
  bool get supported => true;

  @override
  Future<AppleCredential?> credential() async {
    final nonce = randomNonce();
    try {
      final result = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
      );
      final token = result.identityToken;
      if (token == null) return null;
      final name = [
        result.givenName,
        result.familyName,
      ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' ');
      return AppleCredential(
        idToken: token,
        nonce: nonce,
        name: name.isEmpty ? null : name,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }
}

/// Nombre aléatoire de 32 octets, en base64 sans remplissage.
String randomNonce() {
  final random = Random.secure();
  final bytes = List<int>.generate(32, (_) => random.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// Connexion Apple de cet appareil.
final Provider<AppleAuth> appleAuthProvider = Provider(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? const PluginAppleAuth()
      : const NoAppleAuth(),
);

/// Fournisseurs de connexion activés sur le serveur ; ensemble vide sans
/// réseau (les boutons concernés restent alors cachés).
final FutureProvider<Set<String>> serverAuthProvidersProvider = FutureProvider((
  ref,
) async {
  if (!communityConfigured) return const {};
  try {
    return await ref.read(communityApiProvider).authProviders();
  } on Object {
    return const {};
  }
});

/// Boutons de connexion par un autre service proposés sur cet appareil.
@immutable
final class SocialSignIn {
  /// Crée le choix.
  const new({required this.apple, required this.google});

  /// « Continuer avec Apple ».
  final bool apple;

  /// « Continuer avec Google ».
  final bool google;

  /// Vrai s'il y a au moins un bouton.
  bool get any => apple || google;
}

/// Boutons proposés. Apple : iPhone et fournisseur activé sur le serveur.
/// Google sur iPhone seulement avec Apple à côté (règle 4.8 de l'App Store).
final Provider<SocialSignIn> socialSignInProvider = Provider((ref) {
  final googleReady = ref.watch(googleAuthProvider).available;
  if (!ref.watch(appleAuthProvider).supported) {
    return SocialSignIn(apple: false, google: googleReady);
  }
  final providers =
      ref.watch(serverAuthProvidersProvider).value ?? const <String>{};
  final apple = providers.contains('apple');
  return SocialSignIn(apple: apple, google: googleReady && apple);
});
