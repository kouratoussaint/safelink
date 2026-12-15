import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:safelink/features/account/apple_auth.dart';
import 'package:safelink/features/account/google_auth.dart';
import 'package:safelink/features/community/community_api.dart';

/// Coffre de la session : stockage chiffré du téléphone ; remplacé dans
/// les tests.
abstract interface class SessionVault {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

/// Stockage chiffré (Keystore sur Android, trousseau sur Mac).
final class SecureSessionVault implements SessionVault {
  const new();

  static const _name = 'community_session_v1';
  static const _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  @override
  Future<String?> read() => _storage.read(key: _name);

  @override
  Future<void> write(String value) => _storage.write(key: _name, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _name);
}

/// Coffre en mémoire, pour les tests.
final class MemorySessionVault implements SessionVault {
  new([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;

  @override
  Future<void> delete() async => value = null;
}

/// Coffre de la session.
final Provider<SessionVault> sessionVaultProvider = Provider(
  (ref) => const SecureSessionVault(),
);

/// Horloge des sessions ; remplacée dans les tests.
final Provider<DateTime Function()> sessionClockProvider = Provider(
  (ref) => DateTime.now,
);

/// Compte connecté, ou `null`. Les comptes sont facultatifs : SafeLink
/// s'utilise sans (ADR 0032).
final AsyncNotifierProvider<AccountController, AccountSession?>
accountProvider = AsyncNotifierProvider(AccountController.new);

/// Connexion, renouvellement et déconnexion.
class AccountController extends AsyncNotifier<AccountSession?> {
  @override
  Future<AccountSession?> build() async {
    final stored = await ref.read(sessionVaultProvider).read();
    if (stored == null) return null;
    try {
      return AccountSession.decode(stored);
    } on Object {
      await ref.read(sessionVaultProvider).delete();
      return null;
    }
  }

  CommunityApi get _api => ref.read(communityApiProvider);

  Future<void> _open(AccountSession session) async {
    await ref.read(sessionVaultProvider).write(session.encode());
    state = AsyncData(session);
  }

  /// Se connecte ; lève [CommunityException] si l'e-mail ou le mot de
  /// passe est refusé.
  Future<void> signIn(String email, String password) async {
    await _open(await _api.signIn(email, password));
  }

  /// Crée un compte. Rend vrai si le compte est ouvert tout de suite, faux
  /// si un code de confirmation a été envoyé par e-mail.
  Future<bool> signUp(String email, String password, {String? name}) async {
    final session = await _api.signUp(email, password, name: name);
    if (session == null) return false;
    await _open(session);
    return true;
  }

  /// Confirme le compte avec le code reçu par e-mail.
  Future<void> confirm(String email, String code) async {
    await _open(await _api.verifyCode(email, code, EmailCodeKind.signup));
  }

  /// Renvoie le code de confirmation.
  Future<void> resendCode(String email) async {
    await _api.resendCode(email);
  }

  /// Envoie un code pour choisir un nouveau mot de passe.
  Future<void> recover(String email) async {
    await _api.recover(email);
  }

  /// Nouveau mot de passe, avec le code reçu par e-mail.
  Future<void> resetPassword(String email, String code, String password) async {
    final session = await _api.verifyCode(email, code, EmailCodeKind.recovery);
    await _open(await _api.updateAccount(session, password: password));
  }

  /// Connexion avec un compte Google. Rend faux si la personne annule.
  Future<bool> signInWithGoogle() async {
    final token = await ref.read(googleAuthProvider).idToken();
    if (token == null) return false;
    await _open(await _api.signInWithGoogle(token));
    return true;
  }

  /// Connexion avec un compte Apple (iPhone). Rend faux si la personne
  /// annule. Apple ne donne le nom qu'à la première connexion : il est
  /// alors gardé comme nom affiché si le compte n'en a pas.
  Future<bool> signInWithApple() async {
    final credential = await ref.read(appleAuthProvider).credential();
    if (credential == null) return false;
    var session = await _api.signInWithApple(
      credential.idToken,
      credential.nonce,
    );
    final name = credential.name;
    if (name != null && (session.name ?? '').trim().isEmpty) {
      try {
        session = await _api.updateAccount(session, name: name);
      } on Object {
        // Le nom pourra être choisi dans « Modifier mon profil ».
      }
    }
    await _open(session);
    return true;
  }

  /// Change le nom affiché.
  Future<void> rename(String name) async {
    final session = await fresh();
    if (session == null) throw const CommunityException(401);
    await _open(await _api.updateAccount(session, name: name));
  }

  /// Enregistre le profil : nom affiché (s'il change), bio et ville.
  Future<void> saveProfile({
    required String name,
    required String bio,
    required String city,
  }) async {
    final session = await fresh();
    if (session == null) throw const CommunityException(401);
    if (name.trim() != (session.name ?? '')) {
      await _open(await _api.updateAccount(session, name: name));
    }
    await _api.setProfile(session, bio: bio.trim(), city: city.trim());
  }

  /// Demande à changer d'adresse e-mail (code envoyé à [email]).
  Future<void> requestEmailChange(String email) async {
    final session = await fresh();
    if (session == null) throw const CommunityException(401);
    await _api.requestEmailChange(session, email);
  }

  /// Confirme la nouvelle adresse avec le code reçu.
  Future<void> confirmEmailChange(String email, String code) async {
    await _open(await _api.verifyCode(email, code, EmailCodeKind.emailChange));
  }

  /// Change le mot de passe : l'actuel est d'abord vérifié (sauf compte
  /// Google sans mot de passe, [current] vide).
  Future<void> changePassword(String current, String password) async {
    var session = await fresh();
    if (session == null) throw const CommunityException(401);
    if (current.isNotEmpty) session = await _api.signIn(session.email, current);
    await _open(await _api.updateAccount(session, password: password));
  }

  /// Relit le compte sur le serveur (nom, rôle d'administrateur).
  Future<void> reload() async {
    final session = await fresh();
    if (session == null) return;
    try {
      await _open(await _api.currentUser(session));
    } on CommunityException {
      // Sans réseau : on garde ce qu'on sait.
    }
  }

  /// Supprime le compte, puis ferme la session.
  Future<void> deleteAccount() async {
    final session = await fresh();
    if (session == null) throw const CommunityException(401);
    await _api.deleteAccount(session);
    state = const AsyncData(null);
    await ref.read(sessionVaultProvider).delete();
    await ref.read(googleAuthProvider).signOut();
  }

  /// Session valide (renouvelée si besoin) ; `null` si déconnecté ou si le
  /// renouvellement est refusé.
  Future<AccountSession?> fresh() async {
    final session = await future;
    if (session == null) return null;
    if (!session.expiredAt(ref.read(sessionClockProvider)())) return session;
    try {
      final renewed = await ref.read(communityApiProvider).refresh(session);
      await ref.read(sessionVaultProvider).write(renewed.encode());
      state = AsyncData(renewed);
      return renewed;
    } on CommunityException catch (e) {
      // Refus du serveur : session close. Sans réseau : on garde la session.
      if (e.status >= 400) await signOut();
      return null;
    }
  }

  /// Se déconnecte (sur le téléphone, et sur le serveur si possible).
  Future<void> signOut() async {
    final session = state.value;
    state = const AsyncData(null);
    await ref.read(sessionVaultProvider).delete();
    if (session != null) {
      unawaited(ref.read(communityApiProvider).signOut(session));
    }
    await ref.read(googleAuthProvider).signOut();
  }
}
