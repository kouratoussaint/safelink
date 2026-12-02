import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/tips/scam_alerts.dart';
import 'package:safelink/features/update/update_offer.dart';
import 'package:safelink/features/update/update_platform.dart';

/// État de la mise à jour.
@immutable
sealed class UpdateState {
  const new();
}

/// Pas de nouvelle version connue ; [checkedAt] : dernière recherche.
final class UpdateIdle extends UpdateState {
  /// Crée l'état.
  const new({this.checkedAt});

  /// Date de la dernière recherche réussie, `null` si jamais.
  final DateTime? checkedAt;
}

/// Recherche en cours.
final class UpdateChecking extends UpdateState {
  /// Crée l'état.
  const new();
}

/// Nouvelle version proposée.
final class UpdateAvailable extends UpdateState {
  /// Crée l'état.
  const new(this.offer);

  /// Version proposée.
  final UpdateOffer offer;
}

/// Téléchargement en cours.
final class UpdateDownloading extends UpdateState {
  /// Crée l'état.
  const new(this.offer, this.received);

  /// Version téléchargée.
  final UpdateOffer offer;

  /// Octets reçus.
  final int received;
}

/// Vérification du fichier téléchargé.
final class UpdateVerifying extends UpdateState {
  /// Crée l'état.
  const new(this.offer);

  /// Version vérifiée.
  final UpdateOffer offer;
}

/// Fichier vérifié, prêt à installer.
final class UpdateReady extends UpdateState {
  /// Crée l'état.
  const new(this.offer, this.path, {this.needsPermission = false});

  /// Version prête.
  final UpdateOffer offer;

  /// Fichier vérifié.
  final String path;

  /// Vrai si Android doit d'abord autoriser SafeLink à installer.
  final bool needsPermission;
}

/// Échec ; [code] dit pourquoi (voir [UpdateException.code]).
final class UpdateFailed extends UpdateState {
  /// Crée l'état.
  const new(this.code, {this.offer});

  /// Raison.
  final String code;

  /// Version concernée, pour réessayer.
  final UpdateOffer? offer;
}

/// Mise à jour de SafeLink (ADR 0023).
final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);

/// Cherche, télécharge, vérifie et confie à Android une nouvelle version.
class UpdateController extends Notifier<UpdateState> {
  /// Date (ms) de la dernière recherche.
  static const checkedKey = 'update_checked_at';

  /// Dernière annonce vérifiée et l'architecture retenue.
  static const offerKey = 'update_offer';

  /// Écart minimal entre deux recherches au retour dans l'appli : passer
  /// d'une appli à l'autre ne relance pas une recherche à chaque fois.
  static const resumeInterval = Duration(minutes: 15);

  bool _cancelled = false;

  @override
  UpdateState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final build = ref.watch(installedBuildProvider);
    final stored = prefs.getString(offerKey);
    if (stored != null && build.canUpdate) {
      try {
        final doc = jsonDecode(stored) as Map<String, Object?>;
        final manifest = UpdateManifest.parse(doc['manifest']! as String);
        final abi = doc['abi'] as String?;
        final offer = offerFor(manifest, build, [?abi]);
        if (offer != null) return UpdateAvailable(offer);
      } on Object {
        // Annonce gardée illisible : oubliée.
      }
    }
    final checked = prefs.getInt(checkedKey);
    return UpdateIdle(
      checkedAt: checked == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(checked, isUtc: true),
    );
  }

  bool get _busy => switch (state) {
    UpdateChecking() || UpdateDownloading() || UpdateVerifying() => true,
    _ => false,
  };

  /// Recherche automatique à chaque ouverture de SafeLink ([launch]), et
  /// au retour dans l'appli si la dernière date de plus de
  /// [resumeInterval] ; seulement avec la vérification en ligne et pour une
  /// version qui sait se mettre à jour (demande du porteur, 02/12/2026).
  Future<void> checkOnOpen({required bool launch}) async {
    if (!ref.read(installedBuildProvider).canUpdate ||
        ref.read(onlineChoiceProvider) != OnlineChoice.enabled ||
        _busy ||
        state is UpdateReady) {
      return;
    }
    if (!launch) {
      final checked = ref.read(sharedPreferencesProvider).getInt(checkedKey);
      final now = ref.read(nowProvider)().toUtc();
      if (checked != null &&
          now.difference(DateTime.fromMillisecondsSinceEpoch(checked)) <
              resumeInterval) {
        return;
      }
    }
    await check(automatic: true);
  }

  /// Cherche une nouvelle version. Automatique : un échec ne change rien
  /// à l'écran.
  Future<void> check({bool automatic = false}) async {
    final build = ref.read(installedBuildProvider);
    if (!build.canUpdate || _busy) return;
    final previous = state;
    if (!automatic) state = const UpdateChecking();
    final prefs = ref.read(sharedPreferencesProvider);
    try {
      final envelope = await downloadFromGitHub(
        ref.read(dataTransportProvider),
        updateManifestUrl(build.channel),
      );
      final now = ref.read(nowProvider)().toUtc();
      UpdateOffer? offer;
      UpdateManifest? manifest;
      if (envelope != null) {
        final payload = await openSignedEnvelope(
          envelope,
          publicKey: ref.read(dataPublicKeyProvider),
        );
        manifest = UpdateManifest.parse(utf8.decode(payload));
        final installed = await ref.read(packageInfoProvider.future);
        offer = offerFor(
          manifest,
          build,
          await ref.read(updatePlatformProvider).abis(),
          installedVersion: installed.version,
        );
      }
      await prefs.setInt(checkedKey, now.millisecondsSinceEpoch);
      if (offer == null || manifest == null) {
        await prefs.remove(offerKey);
        state = UpdateIdle(checkedAt: now);
        return;
      }
      await prefs.setString(
        offerKey,
        jsonEncode({'manifest': manifest.toJson(), 'abi': offer.apk?.abi}),
      );
      state = UpdateAvailable(offer);
    } on Object catch (error) {
      if (automatic) {
        state = previous;
        return;
      }
      state = UpdateFailed(switch (error) {
        DataUpdateException(code: 'BAD_SIGNATURE' || 'BAD_ENVELOPE') =>
          'BAD_ANNOUNCEMENT',
        FormatException() => 'BAD_ANNOUNCEMENT',
        DataUpdateException(:final code) when code.startsWith('HTTP_') => code,
        _ => 'OFFLINE',
      });
    }
  }

  /// Télécharge la version proposée, puis la vérifie : taille, empreinte
  /// annoncée, identifiant et certificat de SafeLink.
  Future<void> download() async {
    final offer = switch (state) {
      UpdateAvailable(:final offer) => offer,
      UpdateFailed(:final offer?) => offer,
      _ => null,
    };
    final apk = offer?.apk;
    final url = offer?.apkUrl;
    if (offer == null || apk == null || url == null) return;
    final platform = ref.read(updatePlatformProvider);
    _cancelled = false;
    state = UpdateDownloading(offer, 0);
    try {
      final dir = await platform.prepare();
      if (dir == null) throw const UpdateException('NO_SPACE');
      final path = '$dir/${apk.name}';
      var shown = 0;
      await ref
          .read(updateDownloaderProvider)
          .download(
            url,
            path,
            size: apk.size,
            cancelled: () => _cancelled,
            onProgress: (received) {
              // Au plus une mise à jour de l'écran par pour cent.
              if (received - shown >= apk.size ~/ 100 || received == apk.size) {
                shown = received;
                state = UpdateDownloading(offer, received);
              }
            },
          );
      state = UpdateVerifying(offer);
      final digest = await ref.read(updateHasherProvider)(path);
      if (digest != apk.sha256) throw const UpdateException('BAD_CHECKSUM');
      final identity = await platform.inspect(path);
      final info = await ref.read(packageInfoProvider.future);
      if (identity == null || identity.packageName != info.packageName) {
        throw const UpdateException('BAD_APK');
      }
      if (!identity.sameSigner) throw const UpdateException('OTHER_SIGNER');
      state = UpdateReady(
        offer,
        path,
        needsPermission: !await platform.canInstall(),
      );
    } on UpdateException catch (error) {
      state = error.code == 'CANCELLED'
          ? UpdateAvailable(offer)
          : UpdateFailed(error.code, offer: offer);
    } on IOException {
      state = UpdateFailed('OFFLINE', offer: offer);
    }
  }

  /// Interrompt le téléchargement.
  void cancel() => _cancelled = true;

  /// Confie la version vérifiée à Android ; demande d'abord l'autorisation
  /// d'installer si elle manque.
  Future<void> install() async {
    if (state case UpdateReady(:final offer, :final path)) {
      final platform = ref.read(updatePlatformProvider);
      if (!await platform.canInstall()) {
        state = UpdateReady(offer, path, needsPermission: true);
        await platform.openInstallSettings();
        return;
      }
      state = UpdateReady(offer, path);
      if (!await platform.install(path)) {
        state = UpdateFailed('INSTALL_FAILED', offer: offer);
      }
    }
  }

  /// Retour dans SafeLink : l'autorisation d'installer a peut-être été
  /// donnée.
  Future<void> resumed() async {
    if (state case UpdateReady(
      :final offer,
      :final path,
      needsPermission: true,
    )) {
      if (await ref.read(updatePlatformProvider).canInstall()) {
        state = UpdateReady(offer, path);
      }
    }
  }
}
