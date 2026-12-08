import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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

/// Compte connecté, ou `null`. Pour l'instant, seul l'administrateur se
/// connecte ; les comptes des utilisateurs viendront plus tard (ADR 0031).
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

  /// Se connecte ; lève [CommunityException] si l'e-mail ou le mot de
  /// passe est refusé.
  Future<void> signIn(String email, String password) async {
    final session = await ref
        .read(communityApiProvider)
        .signIn(email, password);
    await ref.read(sessionVaultProvider).write(session.encode());
    state = AsyncData(session);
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
  }
}
