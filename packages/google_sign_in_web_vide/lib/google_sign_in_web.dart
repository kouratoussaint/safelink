import 'package:flutter_web_plugins/flutter_web_plugins.dart';

/// Greffon web vide : la connexion Google n'existe pas dans SafeLink Web
/// (ADR 0042), et aucun script de Google n'est chargé.
class GoogleSignInPlugin {
  /// N'enregistre rien.
  static void registerWith(Registrar registrar) {}
}
