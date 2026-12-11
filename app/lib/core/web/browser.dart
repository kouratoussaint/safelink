/// Accès au navigateur pour SafeLink Web (ADR 0042) : agent utilisateur,
/// mode « installé », ouverture d'adresses, sons, partage.
///
/// Dans l'appli (Android, Mac) et dans les tests, une version vide répond
/// « rien » : ces fonctions ne servent que lorsque `kIsWeb` est vrai.
library;

export 'browser_stub.dart' if (dart.library.js_interop) 'browser_web.dart';
