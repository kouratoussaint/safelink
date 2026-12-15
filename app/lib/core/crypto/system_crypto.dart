import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Choisit l'implémentation du chiffrement (historique, signatures).
///
/// iPhone : chiffrement du système d'Apple (CryptoKit), pour que SafeLink
/// n'utilise que le chiffrement d'iOS (exemption de la déclaration
/// d'exportation, `ITSAppUsesNonExemptEncryption` à faux, ADR 0041).
/// Ailleurs (Android, Mac, web) : implémentation Dart, inchangée. Le format
/// AES-256-GCM est le même : un historique se lit avec l'une ou l'autre.
void chooseCryptography() {
  // Sur iPhone, le module `cryptography_flutter` s'installe tout seul au
  // lancement (avec repli sur Dart si une fonction manque à iOS).
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
    Cryptography.instance = DartCryptography.defaultInstance;
  }
}
