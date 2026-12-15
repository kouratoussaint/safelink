import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

// Textes et liens propres à l'appli iPhone (lot i4b) : l'App Store refuse
// qu'une appli parle d'une autre plateforme ou en montre les icônes
// (règle 2.3.10). Sur iPhone, SafeLink parle de l'App Store, ou d'un
// « magasin officiel », jamais de Google Play ni d'Android.

/// Vrai dans l'appli iPhone.
bool get iphoneApp => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Fiche de SafeLink sur l'App Store (identifiant d'Apple 6847007902).
const appStoreUrl = 'https://apps.apple.com/app/id6847007902';
