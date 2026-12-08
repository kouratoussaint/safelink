import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ce que SafeLink sait faire sur le système où il tourne.
///
/// Le moteur, la vérification des liens et des messages, la vérification
/// en ligne, l'historique, les conseils et les arnaques du moment marchent
/// partout. Ce qui passe par Android (`MainActivity` et ses canaux) n'existe
/// que sur Android ; sur Mac, la lecture des captures passe par Vision
/// (`MainFlutterWindow.swift`).
@immutable
final class PlatformFeatures {
  /// Crée la description pour [platform].
  const new(this.platform);

  /// Description du système en cours (remplaçable dans les tests par
  /// `debugDefaultTargetPlatformOverride`).
  factory current() => PlatformFeatures(defaultTargetPlatform);

  /// Système décrit.
  final TargetPlatform platform;

  bool get _android => platform == TargetPlatform.android;

  /// Vrai sur ordinateur (Mac pour l'instant).
  bool get desktop => platform == TargetPlatform.macOS;

  /// Scanner de QR code avec la caméra.
  bool get cameraScanner => _android;

  /// Photo de profil choisie dans la galerie (étape 2 ; pas sur Mac).
  bool get profilePhoto => _android;

  /// Lecture du texte d'une capture d'écran (Tesseract sur Android,
  /// Vision sur Mac).
  bool get captureReading => _android || desktop;

  /// Vérification d'un fichier APK.
  bool get apkCheck => _android;

  /// Vérification d'un document (PDF, Word, Excel, page web…).
  bool get documentCheck => _android || desktop;

  /// « Mes applis » et son rappel mensuel.
  bool get installedApps => _android;

  /// Partage vers SafeLink, sélection de texte, tuile, bulle, widget.
  bool get systemShortcuts => _android;

  /// Notifications des nouvelles arnaques (WorkManager).
  bool get scamNotifications => _android;

  /// Mise à jour installée depuis l'appli.
  bool get inAppUpdates => _android;
}

/// Fonctions disponibles sur ce système.
final platformFeaturesProvider = Provider<PlatformFeatures>(
  (ref) => PlatformFeatures.current(),
);
