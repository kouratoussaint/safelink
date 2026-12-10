/// L'appli SafeLink elle-même, éditée par FasoSoft.
///
/// Un fichier ou une appli qui porte l'identifiant de SafeLink n'est
/// reconnu comme officiel que si sa signature est celle de FasoSoft :
/// n'importe qui peut recopier un identifiant ou un nom.
abstract final class SafeLinkApp {
  /// Identifiant Android de SafeLink.
  static const packageName = 'com.fasosoft.safelink';

  /// Identifiant de « SafeLink Dév », l'appli d'essai installée à côté de
  /// la version du Play Store (10/12/2026). Officielle seulement avec la clé
  /// de développement `safelink-dev`.
  static const devPackageName = 'com.fasosoft.safelink.dev';

  /// Empreinte SHA-256 de la clé `safelink-dev` (APK de développement).
  static const devCertificateSha256 =
      '8127fb60c75d11dda39c5b8c10419c3f6e8f34a53d5936f56c6db4fb99c47553';

  /// Éditeur affiché.
  static const publisher = 'FasoSoft';

  /// Empreintes SHA-256 des certificats de FasoSoft pour SafeLink, en
  /// hexadécimal minuscule.
  ///
  /// - clé de développement `safelink-dev`, celle des APK de développement
  ///   (`tools/dev-signing-cert.sha256`, contrôlée par le workflow).
  /// - clé de signature de l'appli sur Google Play, celle de la version du
  ///   Play Store (Play Console, « Signature de l'appli », donnée par le
  ///   porteur le 05/12/2026).
  static const certificatesSha256 = <String>{
    devCertificateSha256,
    '721ca781209f56ee55009d2b4a70fa0163def8e94e823b29ab20e6e17db5b45a',
  };

  /// Ce que l'identifiant, le nom et la signature disent de l'appli.
  static SafeLinkIdentity identify({
    required String packageName,
    required String? label,
    required Iterable<String> certificatesSha256,
  }) {
    final seen = {for (final c in certificatesSha256) c.toLowerCase()};
    if (packageName == SafeLinkApp.packageName) {
      if (seen.isEmpty) return SafeLinkIdentity.unreadableSignature;
      return seen.any(SafeLinkApp.certificatesSha256.contains)
          ? SafeLinkIdentity.official
          : SafeLinkIdentity.copy;
    }
    if (packageName == devPackageName) {
      if (seen.isEmpty) return SafeLinkIdentity.unreadableSignature;
      return seen.contains(devCertificateSha256)
          ? SafeLinkIdentity.official
          : SafeLinkIdentity.copy;
    }
    return namedSafeLink(label)
        ? SafeLinkIdentity.impostor
        : SafeLinkIdentity.other;
  }

  /// Vrai si [label] se présente comme SafeLink (« SafeLink », « Safe
  /// Link », « safe-link »…).
  static bool namedSafeLink(String? label) {
    if (label == null) return false;
    final squeezed = label.toLowerCase().replaceAll(RegExp(r'[\s._\-]'), '');
    return squeezed.contains('safelink');
  }
}

/// Lien entre une appli et SafeLink.
enum SafeLinkIdentity {
  /// Ni l'identifiant ni le nom de SafeLink.
  other,

  /// Identifiant de SafeLink et signature de FasoSoft : la vraie appli.
  official,

  /// Identifiant de SafeLink, mais une autre signature : copie modifiée.
  copy,

  /// Identifiant de SafeLink, signature illisible.
  unreadableSignature,

  /// Se nomme SafeLink sans en avoir l'identifiant : fausse appli.
  impostor,
}
