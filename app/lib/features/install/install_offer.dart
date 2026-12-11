import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/web/browser.dart';

/// Fiche Play Store de SafeLink (version du Play Store).
final Uri playStorePage = Uri.parse(
  'https://play.google.com/store/apps/details?id=com.fasosoft.safelink',
);

/// Ce que SafeLink Web propose d'installer (ADR 0042, lot W2).
enum InstallOffer {
  /// Rien : appli native, site déjà installé, ordinateur.
  none,

  /// iPhone ou iPad dans Safari : ajouter à l'écran d'accueil.
  iphoneSafari,

  /// iPhone ou iPad dans un autre navigateur (Chrome, Firefox, navigateur
  /// d'une appli comme Facebook) : ouvrir d'abord la page dans Safari.
  iphoneOtherBrowser,

  /// Téléphone Android : la vraie appli, depuis le Play Store.
  androidApp,
}

/// Ce que le navigateur dit de lui-même.
final class BrowserInfo {
  /// Crée la description.
  const new({
    required this.userAgent,
    this.touchPoints = 0,
    this.standalone = false,
  });

  /// Navigateur en cours (vide hors du web).
  factory current() => BrowserInfo(
    userAgent: browserUserAgent(),
    touchPoints: browserTouchPoints(),
    standalone: browserStandalone(),
  );

  /// Agent utilisateur.
  final String userAgent;

  /// Points de contact simultanés de l'écran.
  final int touchPoints;

  /// Vrai si le site est ouvert depuis son icône.
  final bool standalone;

  /// iPhone, iPod ou iPad (l'iPad se présente comme un Mac tactile).
  bool get apple =>
      RegExp('iPhone|iPad|iPod').hasMatch(userAgent) ||
      (userAgent.contains('Macintosh') && touchPoints > 1);

  /// Safari lui-même : Chrome (CriOS), Firefox (FxiOS), Edge (EdgiOS),
  /// Opera et les navigateurs intégrés aux applis (Facebook, Instagram…)
  /// se présentent aussi avec « Safari ».
  bool get safari =>
      userAgent.contains('Safari') &&
      !RegExp(
        'CriOS|FxiOS|EdgiOS|OPiOS|OPT/|GSA/|FBAN|FBAV|Instagram|Line/|'
        'Snapchat|TikTok|musical_ly|Twitter|LinkedInApp|Pinterest',
      ).hasMatch(userAgent);

  /// Téléphone ou tablette Android.
  bool get android => userAgent.contains('Android');

  /// Offre adaptée à ce navigateur.
  InstallOffer get offer => switch (this) {
    BrowserInfo(standalone: true) => InstallOffer.none,
    BrowserInfo(apple: true, safari: true) => InstallOffer.iphoneSafari,
    BrowserInfo(apple: true) => InstallOffer.iphoneOtherBrowser,
    BrowserInfo(android: true) => InstallOffer.androidApp,
    _ => InstallOffer.none,
  };
}

/// Navigateur en cours ; remplacé dans les tests.
final Provider<BrowserInfo> browserInfoProvider = Provider(
  (ref) => BrowserInfo.current(),
);

/// Offre d'installation de ce lancement (rien hors du web).
final Provider<InstallOffer> installOfferProvider = Provider(
  (ref) => ref.watch(platformFeaturesProvider).web
      ? ref.watch(browserInfoProvider).offer
      : InstallOffer.none,
);
