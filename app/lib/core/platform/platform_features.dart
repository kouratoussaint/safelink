import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ce que SafeLink sait faire sur le système où il tourne.
///
/// Le moteur, la vérification des liens et des messages, la vérification
/// en ligne, l'historique, les conseils et les arnaques du moment marchent
/// partout. Ce qui passe par Android (`MainActivity` et ses canaux) n'existe
/// que sur Android ; sur Mac, la lecture des captures passe par Vision
/// (`MainFlutterWindow.swift`), et sur iPhone aussi (`AppDelegate.swift`,
/// ADR 0041), avec le choix d'une photo ou d'un document et la caméra. Dans
/// un navigateur (SafeLink Web, ADR 0042), aucun canal natif n'existe, quel
/// que soit le système de l'appareil.
@immutable
final class PlatformFeatures {
  /// Crée la description pour [platform] ; [web] : dans un navigateur.
  const new(this.platform, {this.web = false});

  /// Description du système en cours (remplaçable dans les tests par
  /// `debugDefaultTargetPlatformOverride`).
  factory current() => PlatformFeatures(defaultTargetPlatform, web: kIsWeb);

  /// Système décrit (dans un navigateur : celui de l'appareil).
  final TargetPlatform platform;

  /// Vrai dans un navigateur (SafeLink Web) : aucun canal natif.
  final bool web;

  bool get _android => !web && platform == TargetPlatform.android;

  /// Vrai dans l'appli iPhone (pas dans Safari).
  bool get iphone => !web && platform == TargetPlatform.iOS;

  /// Vrai sur ordinateur (appli Mac ; pas le navigateur d'un ordinateur).
  bool get desktop => !web && platform == TargetPlatform.macOS;

  /// Scanner de QR code avec la caméra (sur le web : QR code pris en
  /// photo, lu dans la page).
  bool get cameraScanner => _android || iphone || web;

  /// Photo de profil choisie dans la galerie (étape 2 ; pas sur Mac) ;
  /// aussi les images des contenus de la console.
  bool get profilePhoto => _android || iphone || web;

  /// Lecture du texte d'une capture d'écran (Tesseract sur Android,
  /// Vision sur Mac et sur iPhone, tesseract.js sur le web).
  bool get captureReading => _android || desktop || iphone || web;

  /// Vérification d'un fichier APK.
  bool get apkCheck => _android;

  /// Vérification d'un document (PDF, Word, Excel, page web…).
  bool get documentCheck => _android || desktop || iphone || web;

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
