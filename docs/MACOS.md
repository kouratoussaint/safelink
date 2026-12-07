# SafeLink sur Mac

Version Mac de SafeLink (ADR 0029), compilée par le workflow « Appli macOS »
(`.github/workflows/macos.yml`) : une seule appli pour les Mac Apple Silicon
et Intel, macOS 12 ou plus récent.

## Ce que fait la version Mac
- Vérifier un lien ou un message collé, avec la vérification en ligne et
  l'avis de l'IA SafeLink, comme sur Android.
- Vérifier une capture d'écran ou une image : le texte est lu sur le Mac
  (Vision, français et anglais), les QR codes de l'image aussi (zxing-cpp) ;
  rien n'est envoyé pour la lecture.
- Historique chiffré (clé dans le trousseau de session du Mac), conseils,
  arnaques du moment, quiz, voix (« Écouter », voix du Mac).

Pas sur Mac : scanner avec la caméra, fichiers APK, « Mes applis »,
raccourcis d'Android (partage, tuile, bulle, widget), notifications des
arnaques, mise à jour intégrée. L'appli ne les propose pas
(`PlatformFeatures`).

## Télécharger
À chaque version de développement, la pré-version GitHub `dev-<révision>`
contient `SafeLink-<version>-dev-<révision>-macos.dmg` (image disque) et le
même contenu en `.zip`, chacun avec son empreinte SHA-256 (fichier
`.sha256`).

## Première ouverture
L'appli n'est pas encore signée par un certificat « Developer ID » d'Apple
ni notarisée (il faut l'adhésion payante au programme développeur d'Apple).
macOS la bloque donc au premier lancement :

1. Ouvrir le DMG téléchargé : une fenêtre montre SafeLink et le dossier
   Applications. Glisser SafeLink sur **Applications**, puis éjecter
   l'image disque. (Avec le zip : l'ouvrir, puis glisser `SafeLink.app`
   dans Applications.)
2. Double-cliquer sur SafeLink : macOS affiche « Impossible de vérifier le
   développeur » (ou « Apple n'a pas pu vérifier… »). Cliquer sur **OK**
   (ou **Terminé**).
3. Ouvrir **Réglages Système › Confidentialité et sécurité**, descendre
   jusqu'à « SafeLink a été bloqué », cliquer sur **Ouvrir quand même**,
   puis confirmer avec le mot de passe du Mac.
4. Les fois suivantes, SafeLink s'ouvre normalement.

Sur macOS 14 et plus ancien, on peut aussi faire **clic droit › Ouvrir**
sur l'appli, puis **Ouvrir**.

## Pour une diffusion au public
- Adhérer au programme développeur d'Apple (compte FasoSoft), créer un
  certificat « Developer ID Application », puis signer et notariser dans
  la CI (secrets à créer par le porteur) : plus aucune alerte à l'ouverture.
- Ou publier sur le Mac App Store (même adhésion).
