import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/features/data/isrg_root_x1.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/online/portable_transports.dart';
import 'package:safelink/features/online/transports.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Données de référence mises à jour sans nouvelle version de l'appli
// (issue #78, ADR 0019) : un fichier signé publié sur GitHub par le
// projet. Il n'est lu qu'après vérification de sa signature avec la clé
// publique ci-dessous ; sinon l'appli garde ses données embarquées.

/// Clé publique Ed25519 du projet (32 octets en base64), créée par le
/// porteur le 02/12/2026 (docs/DONNEES.md). La clé privée correspondante
/// n'est que dans le secret GitHub SAFELINK_DATA_SIGNING_KEY et chez le
/// porteur. Vide : aucune mise à jour n'est cherchée.
const dataPublicKey = '0nP+Qk8/X0Cm1H97SbFB3WCSHE0+WPT49ARavDCBN74=';

/// Version des données embarquées dans cette version de l'appli, donnée à
/// la compilation (`--dart-define=SAFELINK_DATA_VERSION`, calculée par
/// `tools/build_data_bundle.py --print-version`) ; 0 si inconnue.
const embeddedDataVersion = int.fromEnvironment('SAFELINK_DATA_VERSION');

/// Adresse du fichier publié par `.github/workflows/data.yml`.
final Uri dataBundleUrl = Uri.parse(
  'https://github.com/kouratoussaint/safelink/releases/download/donnees/'
  'safelink-donnees.json',
);

/// Sites que le téléchargement peut suivre (GitHub redirige vers son
/// stockage de fichiers).
const dataBundleHosts = {
  'github.com',
  'release-assets.githubusercontent.com',
  'objects.githubusercontent.com',
};

/// Erreur de mise à jour, avec un code stable et sans détail personnel.
final class DataUpdateException implements Exception {
  const new(this.code);

  final String code;

  @override
  String toString() => 'DataUpdateException($code)';
}

/// Vérifie une enveloppe `{"format", "payload", "signature"}` : signature
/// Ed25519 de [publicKey] sur les octets du contenu, rendus seulement si
/// elle est valide. Sert aussi aux annonces de mise à jour (ADR 0023).
Future<List<int>> openSignedEnvelope(
  List<int> envelope, {
  required String publicKey,
}) async {
  final List<int> key;
  final List<int> payload;
  final List<int> signature;
  try {
    key = base64.decode(publicKey);
    final doc = jsonDecode(utf8.decode(envelope));
    if (doc is! Map<String, Object?> || doc['format'] != 1) {
      throw const DataUpdateException('BAD_ENVELOPE');
    }
    payload = base64.decode(doc['payload']! as String);
    signature = base64.decode(doc['signature']! as String);
  } on DataUpdateException {
    rethrow;
  } on Object {
    throw const DataUpdateException('BAD_ENVELOPE');
  }
  if (key.length != 32 || signature.length != 64) {
    throw const DataUpdateException('BAD_SIGNATURE');
  }
  final valid = await Ed25519().verify(
    payload,
    signature: Signature(
      signature,
      publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
    ),
  );
  if (!valid) throw const DataUpdateException('BAD_SIGNATURE');
  return payload;
}

/// Ouvre une enveloppe `{"format", "payload", "signature"}` : vérifie la
/// signature Ed25519 de [publicKey] sur les octets du contenu, puis le lit.
Future<DataBundle> openDataEnvelope(
  List<int> envelope, {
  required String publicKey,
}) async {
  final payload = await openSignedEnvelope(envelope, publicKey: publicKey);
  try {
    return DataBundle.parse(utf8.decode(payload));
  } on FormatException {
    throw const DataUpdateException('BAD_CONTENT');
  }
}

/// Télécharge le fichier publié ; `null` s'il n'existe pas encore (404).
Future<Uint8List?> downloadDataBundle(HttpTransport http) =>
    downloadFromGitHub(http, dataBundleUrl);

/// Télécharge [url], publication GitHub du projet, en suivant au plus trois
/// redirections vers les seuls hôtes de [dataBundleHosts] ; `null` si le
/// fichier n'existe pas (404).
Future<Uint8List?> downloadFromGitHub(HttpTransport http, Uri url) async {
  var uri = url;
  for (var hop = 0; hop < 4; hop++) {
    if (uri.scheme != 'https' || !dataBundleHosts.contains(uri.host)) {
      throw const DataUpdateException('BAD_REDIRECT');
    }
    final reply = await http.get(uri);
    switch (reply.statusCode) {
      case 200:
        return reply.body;
      case 404:
        return null;
      case 301 || 302 || 303 || 307 || 308 when reply.location != null:
        uri = uri.resolve(reply.location!);
      default:
        throw DataUpdateException('HTTP_${reply.statusCode}');
    }
  }
  throw const DataUpdateException('TOO_MANY_REDIRECTS');
}

/// Certificats du téléchargement : ceux du système, plus ISRG Root X1 que
/// n'a pas Android 7.0, pour le stockage de GitHub (Let's Encrypt).
SecurityContext dataSecurityContext() =>
    SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificatesBytes(utf8.encode(isrgRootX1Pem));

/// Transport du téléchargement ; remplacé dans les tests.
///
/// Dans un navigateur, sans `dart:io` (aucun téléchargement n'y est fait,
/// voir [ReferenceDataController.refreshIfDue]).
final Provider<HttpTransport> dataTransportProvider = Provider(
  (ref) => kIsWeb
      ? const FetchHttpTransport(
          timeout: Duration(seconds: 20),
          maxBytes: 2 * 1024 * 1024,
        )
      : IoHttpTransport(
          timeout: const Duration(seconds: 20),
          maxBytes: 2 * 1024 * 1024,
          securityContext: dataSecurityContext(),
        ),
);

/// Clé publique utilisée ; remplacée dans les tests.
final Provider<String> dataPublicKeyProvider = Provider((ref) => dataPublicKey);

/// Version des données embarquées ; remplacée dans les tests.
final Provider<int> embeddedDataVersionProvider = Provider(
  (ref) => embeddedDataVersion,
);

/// Données de référence reçues et vérifiées, ou `null` : données
/// embarquées.
final AsyncNotifierProvider<ReferenceDataController, DataBundle?>
referenceDataProvider = AsyncNotifierProvider(ReferenceDataController.new);

/// Charge les données reçues et cherche une mise à jour une fois par jour.
class ReferenceDataController extends AsyncNotifier<DataBundle?> {
  /// Fichier reçu (enveloppe signée, revérifiée à chaque lancement).
  static const storageKey = 'reference_data';

  /// Date de la dernière recherche de mise à jour.
  static const checkedKey = 'reference_data_checked_at';

  /// Intervalle entre deux recherches.
  static const interval = Duration(days: 1);

  @override
  Future<DataBundle?> build() async {
    final stored = ref.read(sharedPreferencesProvider).getString(storageKey);
    final key = ref.read(dataPublicKeyProvider);
    if (stored == null || key.isEmpty) return null;
    try {
      final bundle = await openDataEnvelope(
        utf8.encode(stored),
        publicKey: key,
      );
      // Une version de l'appli plus récente embarque déjà mieux. À version
      // égale, le fichier est gardé : mêmes marques, et les arnaques du
      // moment, qui ne sont jamais embarquées.
      if (bundle.version < ref.read(embeddedDataVersionProvider)) return null;
      return bundle;
    } on DataUpdateException {
      return null;
    }
  }

  /// Cherche une mise à jour si la vérification en ligne est acceptée et
  /// si la dernière recherche date de plus d'un jour ; ne lève jamais.
  ///
  /// Pas dans un navigateur : GitHub n'y autorise pas le téléchargement
  /// (en-têtes CORS absents) ; SafeLink Web garde les données embarquées,
  /// complétées par celles de l'équipe (lot W5 : fichier servi avec le
  /// site).
  Future<void> refreshIfDue({DateTime? now}) async {
    if (kIsWeb) return;
    final key = ref.read(dataPublicKeyProvider);
    if (key.isEmpty) return;
    if (ref.read(onlineChoiceProvider) != OnlineChoice.enabled) return;
    final preferences = ref.read(sharedPreferencesProvider);
    final at = now ?? DateTime.now().toUtc();
    final last = DateTime.tryParse(preferences.getString(checkedKey) ?? '');
    if (last != null && at.difference(last) < interval && !at.isBefore(last)) {
      return;
    }
    try {
      final bytes = await downloadDataBundle(ref.read(dataTransportProvider));
      await preferences.setString(checkedKey, at.toIso8601String());
      if (bytes == null) return;
      final bundle = await openDataEnvelope(bytes, publicKey: key);
      final current = await future;
      // Plus récent que le fichier gardé ; sans fichier, au moins aussi
      // récent que les données embarquées (voir build).
      final usable = current == null
          ? bundle.version >= ref.read(embeddedDataVersionProvider)
          : bundle.version > current.version;
      if (!usable) return;
      await preferences.setString(storageKey, utf8.decode(bytes));
      state = AsyncData(bundle);
    } on DataUpdateException {
      return;
    } on OnlineLookupException {
      return;
    }
  }
}

/// Marques utilisées par l'analyse : celles du fichier reçu, sinon
/// celles embarquées (`null`), complétées par celles de l'équipe
/// (console, étape 4c).
final Provider<List<Brand>?> referenceBrandsProvider = Provider((ref) {
  final base = ref.watch(referenceDataProvider).value?.brands;
  final team = ref.watch(teamBrandsProvider);
  if (team.isEmpty) return base;
  return mergeBrands(base ?? BrandRegistry.embedded.brands, team);
});
