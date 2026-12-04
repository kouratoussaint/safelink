import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/build_info.dart';

// Mises à jour de SafeLink (ADR 0023) : la CI publie, pour chaque nouvelle
// version, une annonce signée avec la clé des données (ADR 0019) dans la
// publication GitHub « maj ». L'appli la lit, vérifie sa signature, puis
// propose la version si elle est plus récente que celle installée.

/// Canal de mise à jour de l'APK, choisi à la compilation
/// (`--dart-define=SAFELINK_CHANNEL=dev|release|play`) ; absent pour un
/// build local ou de test : pas de mise à jour.
enum UpdateChannel {
  /// Pas de mise à jour.
  none,

  /// Versions de développement de `main`.
  dev,

  /// Versions publiées (`v1.2.3`).
  release,

  /// Version du Play Store : c'est le Play Store qui la met à jour. Google
  /// Play interdit à une appli de se mettre à jour elle-même ; ce build n'a
  /// ni recherche de mise à jour, ni permission d'installer (ADR 0025).
  play;

  /// Canal nommé [name] ; [none] par défaut.
  static UpdateChannel parse(String name) => switch (name) {
    'dev' => dev,
    'release' => release,
    'play' => play,
    _ => none,
  };
}

const _channelName = String.fromEnvironment('SAFELINK_CHANNEL');

/// Date (secondes UTC) du commit de cette version, injectée par la CI.
const embeddedCommitTime = int.fromEnvironment('SAFELINK_COMMIT_TIME');

/// Version installée, telle que la CI l'a construite.
@immutable
final class InstalledBuild {
  /// Décrit une version.
  const new({
    required this.channel,
    required this.revision,
    required this.commitTime,
  });

  /// Canal de l'APK.
  final UpdateChannel channel;

  /// Révision Git courte (`5c0bb60`).
  final String revision;

  /// Date (secondes UTC) de son commit ; 0 si inconnue.
  final int commitTime;

  /// Vrai si cette version peut se mettre à jour toute seule.
  bool get canUpdate =>
      (channel == UpdateChannel.dev || channel == UpdateChannel.release) &&
      revision.isNotEmpty &&
      commitTime > 0;

  /// Vrai pour la version du Play Store : aucune mise à jour dans l'appli,
  /// ni rien qui en parle.
  bool get fromPlayStore => channel == UpdateChannel.play;

  /// Date de son commit.
  DateTime? get builtAt => commitTime > 0
      ? DateTime.fromMillisecondsSinceEpoch(commitTime * 1000, isUtc: true)
      : null;
}

/// Version installée.
final installedBuildProvider = Provider<InstalledBuild>(
  (ref) => InstalledBuild(
    channel: UpdateChannel.parse(_channelName),
    revision: gitRevision,
    commitTime: embeddedCommitTime,
  ),
);

/// Adresse de l'annonce signée de [channel].
Uri updateManifestUrl(UpdateChannel channel) {
  final file = channel == UpdateChannel.release
      ? 'safelink-maj.json'
      : 'safelink-maj-dev.json';
  return Uri.parse('$sourceRepositoryUrl/releases/download/maj/$file');
}

/// APK d'une architecture dans l'annonce.
@immutable
final class UpdateApk {
  /// Décrit un APK.
  const new({
    required this.abi,
    required this.name,
    required this.size,
    required this.sha256,
  });

  /// Architecture (`arm64-v8a`).
  final String abi;

  /// Nom du fichier dans la publication.
  final String name;

  /// Taille, en octets.
  final int size;

  /// Empreinte SHA-256, en hexadécimal minuscule.
  final String sha256;

  Map<String, Object> toJson() => {
    'abi': abi,
    'name': name,
    'size': size,
    'sha256': sha256,
  };
}

/// Contenu d'une annonce, déjà vérifiée.
@immutable
final class UpdateManifest {
  /// Crée une annonce.
  const new({
    required this.channel,
    required this.tag,
    required this.revision,
    required this.version,
    required this.commitTime,
    required this.apks,
  });

  /// Lit le contenu JSON d'une annonce ; [FormatException] au moindre
  /// défaut.
  factory parse(String source) {
    final doc = jsonDecode(source);
    if (doc is! Map<String, Object?> || doc['format'] != 1) {
      throw const FormatException('annonce : format');
    }
    String text(Object? value, RegExp pattern, String field) {
      if (value is String && pattern.hasMatch(value)) return value;
      throw FormatException('annonce : $field');
    }

    final safe = RegExp(r'^[A-Za-z0-9._-]{1,100}$');
    final apks = doc['apks'];
    if (apks is! List || apks.isEmpty) {
      throw const FormatException('annonce : apks');
    }
    final commitTime = doc['commit_time'];
    if (commitTime is! int || commitTime <= 0) {
      throw const FormatException('annonce : commit_time');
    }
    return UpdateManifest(
      channel: UpdateChannel.parse(
        text(doc['channel'], RegExp(r'^(dev|release)$'), 'channel'),
      ),
      tag: text(doc['tag'], safe, 'tag'),
      revision: text(doc['revision'], RegExp(r'^[0-9a-f]{7,40}$'), 'revision'),
      version: text(doc['version'], safe, 'version'),
      commitTime: commitTime,
      apks: [
        for (final apk in apks)
          if (apk is Map<String, Object?>)
            UpdateApk(
              abi: text(apk['abi'], safe, 'abi'),
              name: text(
                apk['name'],
                RegExp(r'^[A-Za-z0-9._-]{1,100}\.apk$'),
                'name',
              ),
              size: switch (apk['size']) {
                final int size when size > 0 && size <= maxApkBytes => size,
                _ => throw const FormatException('annonce : size'),
              },
              sha256: text(apk['sha256'], RegExp(r'^[0-9a-f]{64}$'), 'sha256'),
            )
          else
            throw const FormatException('annonce : apk'),
      ],
    );
  }

  /// Taille maximale acceptée pour un APK.
  static const int maxApkBytes = 200 * 1000 * 1000;

  /// Canal annoncé.
  final UpdateChannel channel;

  /// Tag de la publication qui contient les APK.
  final String tag;

  /// Révision Git courte.
  final String revision;

  /// Version (`0.0.1`).
  final String version;

  /// Date (secondes UTC) du commit.
  final int commitTime;

  /// APK par architecture.
  final List<UpdateApk> apks;

  /// Date du commit.
  DateTime get builtAt =>
      DateTime.fromMillisecondsSinceEpoch(commitTime * 1000, isUtc: true);

  /// Contenu JSON, pour le garder entre deux lancements.
  String toJson() => jsonEncode({
    'format': 1,
    'channel': channel.name,
    'tag': tag,
    'revision': revision,
    'version': version,
    'commit_time': commitTime,
    'apks': [for (final apk in apks) apk.toJson()],
  });
}

/// Nouvelle version proposée à ce téléphone.
@immutable
final class UpdateOffer {
  /// Crée une proposition.
  const new(this.manifest, this.apk);

  /// Annonce vérifiée.
  final UpdateManifest manifest;

  /// APK pour ce téléphone ; `null` si aucun ne lui convient.
  final UpdateApk? apk;

  /// Adresse de l'APK, dans la publication du projet.
  Uri? get apkUrl => switch (apk) {
    final apk? => Uri.parse(
      '$sourceRepositoryUrl/releases/download/${manifest.tag}/${apk.name}',
    ),
    null => null,
  };
}

/// Proposition pour [build] si [manifest] annonce une version plus récente
/// du même canal : autre révision, commit plus récent (et, pour les
/// versions publiées, numéro plus grand que [installedVersion] s'il est
/// connu). L'APK retenu est celui de la première architecture de [abis]
/// présente dans l'annonce.
UpdateOffer? offerFor(
  UpdateManifest manifest,
  InstalledBuild build,
  List<String> abis, {
  String? installedVersion,
}) {
  if (!build.canUpdate || manifest.channel != build.channel) return null;
  if (manifest.revision == build.revision ||
      manifest.commitTime <= build.commitTime) {
    return null;
  }
  if (build.channel == UpdateChannel.release &&
      installedVersion != null &&
      compareVersions(manifest.version, installedVersion) <= 0) {
    return null;
  }
  UpdateApk? apk;
  for (final abi in abis) {
    apk = manifest.apks.where((a) => a.abi == abi).firstOrNull;
    if (apk != null) break;
  }
  return UpdateOffer(manifest, apk);
}

/// Compare deux numéros de version `1.2.3[-pré.version]` selon SemVer :
/// négatif si [a] est plus ancien, positif s'il est plus récent.
int compareVersions(String a, String b) {
  (List<int>, List<String>) split(String v) {
    final core = v.split('+').first;
    final dash = core.indexOf('-');
    final numbers = (dash < 0 ? core : core.substring(0, dash))
        .split('.')
        .map((n) => int.tryParse(n) ?? 0)
        .toList();
    while (numbers.length < 3) {
      numbers.add(0);
    }
    final pre = dash < 0 ? <String>[] : core.substring(dash + 1).split('.');
    return (numbers, pre);
  }

  final (na, pa) = split(a);
  final (nb, pb) = split(b);
  for (var i = 0; i < 3; i++) {
    if (na[i] != nb[i]) return na[i].compareTo(nb[i]);
  }
  // Une version sans pré-version est plus récente que ses pré-versions.
  if (pa.isEmpty || pb.isEmpty) {
    return (pa.isEmpty ? 1 : 0) - (pb.isEmpty ? 1 : 0);
  }
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final x = int.tryParse(pa[i]);
    final y = int.tryParse(pb[i]);
    final c = switch ((x, y)) {
      (final x?, final y?) => x.compareTo(y),
      (_?, null) => -1,
      (null, _?) => 1,
      _ => pa[i].compareTo(pb[i]),
    };
    if (c != 0) return c;
  }
  return pa.length.compareTo(pb.length);
}
