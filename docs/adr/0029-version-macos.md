# 0029 — Version Mac de SafeLink

- Statut : **accepté** le 07/12/2026 (demande du porteur : « commence plutôt
  la version macos »).

## Contexte

SafeLink est une appli Flutter. Le moteur (liens, messages, marques,
arnaques, données signées) est en Dart pur et marche partout. Ce qui passe
par Android (canaux de `MainActivity` en Kotlin : partage, tuile, bulle,
widget, APK, applis installées, Tesseract, notifications, mise à jour)
n'existe pas sur Mac.

## Décision

- **Dossier `app/macos`** (Flutter), identifiant `com.fasosoft.safelink`,
  nom « SafeLink », macOS 12 minimum. Fenêtre grande au premier lancement
  (jusqu'à 1 024 × 1 000 points, 80 % de la largeur et 92 % de la hauteur
  de l'écran au plus), plein écran possible, textes agrandis de 12 %,
  contenu limité à 860 points (07/12/2026, retour du porteur : « la
  taille de l'écran de la version macOS est petite » ; avant :
  440 × 860 et 720 points). Icône
  générée par `tools/generate_brand_assets.py`.
- **Bac à sable** d'Apple : réseau sortant et fichiers choisis par
  l'utilisateur (lecture) seulement.
- **`PlatformFeatures`** dit ce qui existe sur chaque système ; l'Accueil
  et les Paramètres cachent le reste. Sur Mac, « Reconnaître les arnaques »
  prend la place des raccourcis d'Android.
- **Canaux Swift** (`MainFlutterWindow.swift`), mêmes noms et réponses que
  sur Android :
  - `com.fasosoft.safelink/capture` : choix d'une image (`NSOpenPanel`),
    lecture du texte par **Vision** (français et anglais, mots et cadres),
    copie privée effacée après ;
  - `com.fasosoft.safelink/outgoing` : partage (`NSSharingServicePicker`),
    pages officielles (même liste qu'Android), e-mail, version du système.
- **Historique** : trousseau de session, sans « Keychain Sharing » (qui
  exigerait un profil de provisionnement Apple).
- **Voix** : les enregistrements WebM (Opus) ne sont pas lus par macOS ;
  « Écouter » passe par la voix du Mac.
- **CI** : workflow « Appli macOS » sur un Mac GitHub (`macos-15`) ; sur
  une PR, compile seulement ; sur `main` et les branches de lot, ajoute le
  zip à la pré-version `dev-<révision>`.
- **Signature** : ad hoc pour l'instant ; ni Developer ID ni notarisation
  (adhésion payante). L'utilisateur ouvre l'appli une première fois par
  « Ouvrir quand même » (`docs/MACOS.md`).

## Conséquences

- Pas de mise à jour intégrée sur Mac : il faut télécharger la nouvelle
  version.
- Diffusion au grand public : à faire avec un certificat Developer ID et la
  notarisation, ou par le Mac App Store.
- Les écrans propres à Android restent dans le code ; leurs routes ne sont
  pas proposées sur Mac.
