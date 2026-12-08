# ADR 0035 — Profil, photo, points et badges

Date : 08/12/2026. Statut : acceptée.

## Contexte

Le porteur veut une photo de profil et « un système de récompense par
points » avec niveaux, félicitations, badges et encouragements. Barème et
niveaux validés (choix C) : +10 par signalement validé, +5 au premier qui
signale l'élément (« éclaireur »), +2 par « Je l'ai reçu aussi », aucune
pénalité ; niveaux Vigilant 0, Sentinelle 50, Gardien 150, Protecteur 400,
Bouclier du Faso 1000. Pas de classement pour l'instant (choix D).

## Décision

- **Points recalculés à chaque lecture** (`my_rewards`, fonction SQL
  `security definer` limitée au compte connecté) à partir des
  signalements validés, des éclaireurs (aucun signalement plus ancien du
  même élément) et des confirmations sur des alertes non retirées. Rien à
  tenir à jour, rien à corriger si un signalement est rouvert : les points
  suivent.
- **Niveaux et badges calculés par l'appli** (`rewards.dart`) : Premier
  pas, Éclaireur, Œil de lynx (5 validés), Solidaire (5 « reçu aussi »),
  Reporter (une capture validée), Touche-à-tout (3 types), Pilier (20
  validés).
- **Félicitations** : à l'ouverture du profil, l'appli compare aux
  compteurs déjà vus sur ce téléphone et montre « Bravo ! » (points
  gagnés, nouveau niveau, nouveaux badges). Quand l'administrateur valide,
  la fonction `admin` envoie une notification « Bravo » au sujet FCM
  `compte-<identifiant>` de chaque compte concerné (l'appli s'y abonne
  quand un compte est connecté, et s'en désabonne à la déconnexion).
- **Photo de profil** : choisie dans la galerie (Android), recadrée au
  centre en 512 × 512 et réencodée en PNG sur le téléphone (ce qui retire
  les données EXIF : lieu et date de prise de vue), envoyée à la fonction
  `compte` (« photo », « retirer_photo »), rangée dans le dossier privé
  `avatars`, lisible par son propriétaire et les administrateurs (pour la
  modération prévue à l'étape 4). Effacée avec le compte.
- Encouragements : selon l'état (aucun signalement, signalements en
  attente, ou merci), et « Encore N points pour devenir … ».

## Conséquences

- Les notifications « Bravo » passent par un sujet FCM dont le nom contient
  l'identifiant du compte ; elles ne contiennent que des points.
- Page de confidentialité et Data safety : ajouter la photo de profil
  (facultative).
