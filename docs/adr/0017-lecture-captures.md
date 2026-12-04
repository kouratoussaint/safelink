# 0017 — Lire le texte des captures d'écran sur le téléphone

- Statut : **accepté** le 01/12/2026 (issue #74, lot I).

## Contexte

Beaucoup d'arnaques arrivent comme une image : capture d'un faux SMS
d'Orange Money transférée sur WhatsApp, affiche d'une fausse promotion,
capture d'une discussion. L'utilisateur ne peut pas copier ce texte ; il
devait le recopier à la main.

ML Kit, la reconnaissance de texte de Google, est exclu pour les mêmes
raisons que pour les QR codes (ADR 0003) : code propriétaire, incompatible
avec la GPL-3.0, et données d'usage envoyées à Google sans possibilité de
refus.

## Décision

- **Tesseract 5** (Apache-2.0), par **Tesseract4Android 4.9.0**
  (Apache-2.0, paquet `cz.adaptech.tesseract4android`), avec le modèle
  **français `tessdata_fast`** (Apache-2.0, 1,1 Mo, commit `87416418` du
  dépôt `tesseract-ocr/tessdata_fast`) embarqué dans l'APK. Tout se passe
  sur le téléphone ; aucune donnée n'est envoyée.
- Tesseract4Android n'est publié que sur **JitPack** : ce dépôt est
  réservé à son seul groupe (`exclusiveContent`). Ses classes appelées par
  le code natif sont protégées de R8 (`proguard-rules.pro`).
- **Entrées** : « Vérifier une capture d'écran » dans « Plus rapide »
  (sélecteur de photos du système, sans permission), ou « Partager →
  Vérifier avec SafeLink » sur une image. Plusieurs images partagées à la
  fois : refus expliqué (« Une image à la fois »).
- **Image** : seules les adresses `content://` d'une autre appli sont lues
  (règle partagée avec la vérification des APK, ADR 0016). Copie privée
  dans le cache, réduite au-delà de 3 200 px, effacée dès la lecture faite
  et au lancement suivant après un arrêt brutal ; 30 Mo au plus.
- **Texte montré avant le verdict** : le texte lu est remis en forme
  (lignes rejointes, lien coupé en fin de ligne recollé), affiché dans un
  champ modifiable sous l'image, avec « Corrigez une lettre mal lue avant
  de vérifier » (ou « Lecture difficile » si la confiance de Tesseract est
  sous 60). « Vérifier ce texte » le traite comme un partage : un lien seul
  est analysé comme un lien, un texte comme un message, plusieurs liens
  laissent choisir (« Capture d'écran lue »).
- **QR code** : zxing-cpp (ADR 0003) le cherche dans la même image ; il est
  vérifiable à part (« Vérifier le QR code ») ; un réseau Wi-Fi est
  seulement signalé, son mot de passe jamais lu.

## Essai

Sur une capture de SMS inventée (1080 × 2400, mode clair et mode sombre),
Tesseract 5.3 et le modèle `tessdata_fast` français ont tout lu sans
erreur sur l'ordinateur, en 0,4 à 0,6 s : code USSD, montant, lien et
numéro. Le texte est coupé au milieu d'un lien et d'un numéro ; la remise
en forme les recolle. Cette sortie réelle sert de donnée de test.

Sur les émulateurs de la CI (APK release x86_64, règles R8 comprises), la
même capture, partagée depuis la galerie, est lue en **1,6 s (Android 7)**
et **2,8 s (Android 16)** ; le texte et le lien recollé s'affichent, puis
« Tout le message » est vérifié (test `capture` de
`tools/emulator/run_tests.py`). Le temps sur un téléphone d'entrée de gamme
reste à mesurer.

## Poids (APK de la CI, build release)

| APK | Avant (`dev-1fd5426`) | Après (`dev-74bc549`) | Écart |
| --- | --- | --- | --- |
| arm64-v8a | 25,7 Mo | 34,0 Mo | **+8,3 Mo** |
| armeabi-v7a | 23,9 Mo | 30,1 Mo | **+6,2 Mo** |

Détail arm64 : `libtesseract.so` 4,2 Mo, `libleptonica.so` 2,9 Mo,
`libjpeg.so` et `libpngx.so` 0,5 Mo, modèle 0,6 Mo compressé. Les
bibliothèques natives sont stockées **sans compression** dans l'APK
(réglage par défaut d'Android, recommandé par Google Play) : compressées,
celles de Tesseract ne pèseraient que 3,2 Mo, et l'APK entier passerait
d'environ 34 à 17 Mo, au prix de plus de place une fois installé. Ce
choix concerne toute l'application.

**Décision du porteur (01/12/2026) : compresser.** `useLegacyPackaging =
true` (`app/android/app/build.gradle.kts`) : Android extrait les
bibliothèques à l'installation (`extractNativeLibs=true`). APK arm64-v8a
mesuré : **17,2 Mo** au lieu de 34,0 Mo. Le téléchargement compte plus que
la place occupée pour le public visé (forfaits de données limités).

Alignement 16 Ko : les bibliothèques 64 bits de Tesseract4Android sont
alignées (segments LOAD à 0x4000), contrôle de la CI inchangé.

## Conséquences

- Aucune permission ajoutée ; rien n'est envoyé ; l'image n'est pas
  gardée. Le texte vérifié suit le chemin d'un message collé (historique
  facultatif, vérification en ligne du nom des sites des liens).
- Licences de Tesseract, Tesseract4Android, `tessdata_fast`, Leptonica,
  libjpeg (« ce logiciel repose en partie sur le travail de l'Independent
  JPEG Group ») et libpng dans « Licences des composants ».
- Limites : français seulement (l'anglais attend le lot H) ; écriture
  manuscrite et photos floues mal lues ; texte des interfaces (heure,
  noms) lu avec le message, d'où le champ modifiable.

## Complément du 04/12/2026 (ADR 0027)

Le texte lu n'est plus montré dans une zone à relire avant la
vérification : il est vérifié aussitôt, et le résultat montre la capture
avec les passages suspects marqués (positions des mots données par
Tesseract). « Corriger le texte lu » reste possible depuis le résultat.
Voir [ADR 0027](0027-capture-annotee-partage-historique-applis.md).
