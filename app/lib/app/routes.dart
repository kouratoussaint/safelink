import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Chemins de navigation de l'application.
abstract final class AppRoutes {
  static const onboarding = '/bienvenue';
  static const home = '/accueil';

  /// Scanner de QR code, en plein écran au-dessus des onglets.
  static const scanner = '/scanner';

  /// Fiche d'une annonce, en plein écran au-dessus des onglets.
  static String announcement(String id) => '/annonce/$id';

  /// Fiche d'un numéro officiel, en plein écran au-dessus des onglets.
  static String officialNumber(String id) => '/numero/$id';
  static const analysis = '/accueil/analyse';
  static const linkResult = '/accueil/analyse/lien';

  /// Vérification d'un fichier APK reçu.
  static const apk = '/accueil/apk';

  /// Vérification d'un document reçu (PDF, Word, Excel…).
  static const document = '/accueil/document';

  /// Alertes de la communauté (signalements validés), onglet de la barre.
  static const communityAlerts = '/alertes';

  /// Fiche d'une alerte de la communauté.
  static String communityAlert(String id) => '$communityAlerts/$id';

  /// « Mon compte » (comptes facultatifs), en tête des Paramètres.
  static const accountSegment = 'compte';
  static const account = '/parametres/compte';

  /// Mes signalements, sous Mon compte.
  static const myReports = '/parametres/compte/signalements';
  static const myReportsSegment = 'signalements';

  /// Console d'administration, ouverte depuis les Paramètres d'un compte
  /// administrateur.
  static const adminSegment = 'administration';
  static const admin = '/parametres/administration';

  /// Vérification des applis installées (« Mes applis »).
  static const apps = '/accueil/applis';

  /// Lecture d'une capture d'écran.
  static const capture = '/accueil/capture';

  /// Partage reçu d'une autre application : choix ou refus expliqué.
  static const share = '/accueil/partage';
  static const history = '/historique';

  /// Fiche d'une vérification enregistrée.
  static String historyEntry(String id) => '$history/$id';
  static const tips = '/conseils';

  /// Fiche de prévention.
  static String tip(String id) => '$tips/$id';

  /// Aide : comment faire, comprendre le résultat, limites. Elle existe
  /// dans l'Accueil et dans les Paramètres, pour que Retour ramène là
  /// d'où l'on vient ; ses liens (conseils, confidentialité) s'ouvrent
  /// dans le même onglet, sous elle.
  static const help = '/accueil/aide';

  /// Aide ouverte depuis les Paramètres (« Aide et informations »).
  static const helpSegment = 'aide';
  static const settingsHelp = '/parametres/infos/aide';

  /// Segments ouverts sous l'écran courant (voir [RelativeNavigation]).
  static const tipsSegment = 'conseils';
  static const privacySegment = 'confidentialite';
  static const aboutSegment = 'a-propos';

  /// Mise à jour de SafeLink, sous l'Accueil et sous les Paramètres.
  static const updateSegment = 'mise-a-jour';

  /// Arnaque du moment, sous l'écran courant (Accueil ou Conseils).
  static String scamAlert(String id) => 'arnaques/$id';

  /// Confidentialité : ce qui reste sur le téléphone, ce qui est envoyé.
  static const privacy = '/parametres/infos/confidentialite';
  static const settings = '/parametres';
  static const about = '/parametres/infos/a-propos';
}

/// Navigation dans l'onglet courant : un écran ouvert depuis un autre
/// s'empile sous lui, sans changer d'onglet, et Retour y ramène.
extension RelativeNavigation on BuildContext {
  /// Ouvre [segment] sous l'écran courant.
  void goBelow(String segment) =>
      go('${GoRouterState.of(this).matchedLocation}/$segment');

  /// Revient à l'écran parent de l'écran courant.
  void goUp() {
    final path = GoRouterState.of(this).matchedLocation;
    go(path.substring(0, path.lastIndexOf('/')));
  }
}
