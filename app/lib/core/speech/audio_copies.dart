import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Copie `.m4a` (AAC) d'un enregistrement ou d'un son de l'appli :
/// `assets/voix/fr/x.webm` → `voix/fr/x.m4a`. Safari et l'iPhone ne lisent ni
/// le WebM ni l'Ogg d'Android ; les copies sont faites par
/// `tools/web/sons_web.py`, rangées dans `app/web/` et reprises telles
/// quelles dans l'appli iPhone (dossiers `voix` et `sons`), sans alourdir
/// l'APK.
String m4aCopy(String asset) {
  final path = asset.startsWith('assets/') ? asset.substring(7) : asset;
  final dot = path.lastIndexOf('.');
  return '${dot < 0 ? path : path.substring(0, dot)}.m4a';
}

/// Vrai sur l'appli iPhone : voix et sons lus depuis les copies `.m4a`.
bool get readsM4aCopies =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
