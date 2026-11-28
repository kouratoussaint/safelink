# 0003 — Scanner QR sans ML Kit

- Statut : **accepté** le 28/11/2026, après l'essai comparatif (issue #27).
  Lecteur retenu : zxing-cpp, par `flutter_zxing` 4.0.0. Choix confirmé par
  le porteur du projet.

## Contexte

`mobile_scanner`, cité par le cahier des charges, s'appuie sur ML Kit. Selon
la page officielle de Google sur les données transmises par ML Kit, les API
envoient des informations d'appareil, d'application et de performance « à
des fins de diagnostic et d'analyse d'usage », sans option de
désactivation. ML Kit est en outre propriétaire, incompatible avec la
GPL-3.0 (ADR 0002).

Deux lecteurs libres ont été comparés : `flutter_zxing` (MIT ; zxing-cpp,
Apache-2.0, compilé depuis les sources) et `zxing2` (Dart pur, port de
ZXing), avec le greffon `camera` de flutter.dev.

## Essai comparatif (issue #27)

Corpus de 32 images fabriqué par le projet (`tools/qr_trial/make_corpus.py`,
branche d'essai `lot-e/essai-qr`) : trames 1280 × 720 (net, loin, de biais,
tourné, flou, bougé, pâle, ombre, reflet, pénombre, inversé), 3 images sans
code, 2 photos de galerie de 8 Mpx. Même code de mesure sur l'ordinateur et
sur le téléphone du porteur (Samsung Galaxy S22 Ultra, Android 16).

| | zxing-cpp | zxing2 |
| --- | --- | --- |
| Codes lus | **29/29** | 21/29 |
| Faux résultats | 0 | 0 |
| Trame, médiane (téléphone) | **3,5 ms** | 22 ms |
| Trame sans code, médiane | **2,9 ms** | 51 ms |
| Photo 8 Mpx | **14–16 ms**, 2/2 lues | 132–371 ms, 1/2 lue |
| Erreurs internes | 0 | 1 (`ArgumentError`, image de pénombre, sur l'ordinateur) |

zxing2 échoue sur les prises de vue difficiles (code loin, bougé, pâle,
pénombre, grande photo). Sur un téléphone d'entrée de gamme, plusieurs fois
plus lent, l'écart de vitesse rendrait zxing2 trop lent pour un scan fluide.

Devant la caméra, un lecteur seul à la fois, les durées de lecture ont varié
avec la prise de vue (distance, mise au point) ; le porteur a arrêté là les
essais et retenu zxing-cpp.

- **Taille** (APK de la CI) : `libfzx.so` +1,72 Mo (arm64-v8a), +1,57 Mo
  (armeabi-v7a) ; code Dart de flutter_zxing 46 Ko (zxing2 : 147 Ko) ;
  caméra (CameraX) et sélecteur de photos, communs aux deux, ≈ +0,85 Mo.
- **Alignement 16 Ko** : vérifié (`libfzx.so` et bibliothèques JNI de
  CameraX, segments LOAD à 0x4000).
- **Maturité** : flutter_zxing 4.0.0 est récente (24/11/2026), mais
  zxing-cpp 3.2.0 est mûr et très répandu ; zxing2 n'a pas évolué depuis
  juin 2025.

## Décision

- Rejeter `mobile_scanner` et ML Kit.
- Lire les QR codes avec zxing-cpp par `flutter_zxing` : son scanner
  (`BarcodeScanner`, `ScannerTemplate.minimal`), QR codes seulement, aux
  couleurs de SafeLink, avec lampe, zoom, mise au point au toucher et
  lecture d'une photo de la galerie. Pas de fiche de résultat de la
  bibliothèque.
- Le texte lu n'est **jamais ouvert**. Il suit le chemin d'un texte
  partagé (ADR 0004) : un lien seul est analysé tout de suite, un texte
  sans lien comme un message, plusieurs liens laissent choisir (titre
  « QR code lu »). Un numéro à appeler (`tel:`, souvent un code USSD), un
  SMS ou un e-mail deviennent un texte lisible analysé comme un message
  (« Appeler le *144*…# ») : un code USSD de transfert y est repéré. Un
  réseau Wi-Fi est seulement décrit (son mot de passe n'est jamais lu) ;
  un code vide est expliqué ; le scan reprend ensuite.
- La caméra n'est demandée qu'à l'ouverture du scanner. Refusée : la
  bibliothèque propose la fiche de SafeLink dans les réglages et le choix
  d'une photo.

## Conséquences

- Décodage 100 % local, sans télémétrie ; la bibliothèque ne contient ni
  code réseau ni ouverture de lien.
- Permission ajoutée : `CAMERA` seulement. Le greffon `camera` déclare aussi
  le micro, l'écriture des fichiers (d'où leur lecture) et, par le module
  vidéo d'`androidx.media3`, l'état du réseau : retirés du manifeste
  (`tools:node="remove"`), refusés sinon par le contrôle de la CI. La caméra
  n'est pas exigée : SafeLink s'installe aussi sans caméra.
- L'import d'une image passe par le sélecteur de photos du système
  (`image_picker`), sans permission de stockage. Sur Android 10 et avant,
  `image_picker` demande aux services Google Play d'installer leur
  sélecteur de photos s'ils sont présents ; sinon le sélecteur de fichiers
  d'Android sert.
- Licences du code natif affichées dans l'application : zxing-cpp
  (Apache-2.0), Zint (BSD-3-Clause), stb_image (MIT ou domaine public).
- APK : +3,6 Mo par architecture, mesurés sur les APK de la CI
  (`dev-8bc5dfa` → `dev-d4cb202` : arm64-v8a 22,2 → 25,7 Mo, armeabi-v7a
  20,3 → 23,9 Mo). Dont `libfzx.so` 1,7 Mo, code Dart 1,2 Mo (le scanner
  prêt à l'emploi de flutter_zxing : modèles, commandes, textes ; le seul
  lecteur de l'essai ne pesait que 46 Ko), CameraX et sélecteur de photos
  0,6 Mo. Un scanner écrit par le projet sur le greffon `camera` gagnerait
  environ 1 Mo, mais devrait refaire la lampe, le zoom, la mise au point
  au toucher, la photo et le cas de la caméra refusée.
