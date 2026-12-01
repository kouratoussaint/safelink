# 0016 — Vérification des fichiers APK reçus

- Statut : **accepté** le 01/12/2026 (issue #72, lot I). Ordre des lots
  décidé par le porteur du projet : I, J, K, L, puis H.

## Contexte

Au Burkina Faso comme ailleurs, une arnaque courante passe par un fichier
APK envoyé sur WhatsApp ou Telegram : « mise à jour Orange Money »,
« appli de la banque », « bonus Moov ». Une fois installée, l'appli lit
les SMS (codes de confirmation), prend le contrôle de l'écran par
l'accessibilité et vide le compte d'argent mobile.

SafeLink vérifiait les liens qui mènent à un APK (`URL_APK_DOWNLOAD`), pas
le fichier lui-même.

## Décision

- **Lire sans installer.** Android décrit un APK par
  `PackageManager.getPackageArchiveInfo` : nom, identifiant, version,
  version d'Android visée, permissions, services d'accessibilité et de
  lecture des notifications, récepteur d'administrateur de l'appareil,
  certificat de signature. Rien n'est exécuté ; le code de l'appli n'est
  jamais chargé.
- **Deux façons d'arriver :** « Vérifier un fichier APK » dans « Plus
  rapide » (sélecteur de fichiers du système, `ACTION_OPEN_DOCUMENT`
  limité aux APK), ou « Partager → Vérifier avec SafeLink » sur un APK
  (filtre de partage du type `application/vnd.android.package-archive`).
  **Aucune autorisation ajoutée** : ni stockage, ni installation d'applis.
- **Copie privée et éphémère.** Le fichier est copié dans le cache privé de
  SafeLink (`apk-inspection/`), lu, puis effacé aussitôt, même en cas
  d'erreur ; les copies restées après un arrêt brutal sont effacées au
  lancement suivant. Au-delà de 300 Mo, rien n'est copié : « Fichier trop
  gros », sans verdict inventé.
- **Seulement les fichiers des autres applis.** Seules les adresses
  `content://` d'un fournisseur étranger sont lues : une adresse `file://`
  ou un fournisseur de SafeLink permettrait à une appli malveillante de
  faire lire les fichiers privés de SafeLink.
- **Jugement par le moteur** (`ApkAnalyzer`, règles `apk-1.0.0`, Dart
  pur, testé) :
  - pouvoirs forts (danger) : accessibilité, lecture des SMS,
    administrateur de l'appareil, et la combinaison des voleurs d'argent
    mobile (SMS ou notifications, avec accessibilité ou fenêtres
    par-dessus les autres applis) ;
  - pouvoirs moyens : notifications, fenêtres par-dessus, appels (codes
    USSD), installation d'autres applis, envoi de SMS ; faible : contacts ;
  - nom de marque connue (Orange, Moov Africa, banques…) dans le nom
    de l'appli ou du fichier, certificat de débogage, version d'Android
    visée avant 6.0 (permissions accordées sans demande) ;
  - toujours : « Hors du Play Store ».
  - Verdicts : `HIGH_RISK_APK` (un pouvoir fort, ou une marque avec un
    pouvoir moyen), `SUSPICIOUS_APK`, `CAUTION_APK`, `INVALID_APK`.
    Jamais « sûr » : sans pouvoir dangereux, le verdict reste « Aucun
    pouvoir dangereux relevé », avec « Passez par le Play Store ».
- **Rien ne quitte le téléphone** : ni le fichier, ni son empreinte, ni son
  nom. Pas de vérification en ligne de l'APK dans cette version.
- **Pas d'historique** dans cette version : un APK n'est pas un texte
  rejouable, et son adresse ne reste pas lisible après la fermeture de
  l'écran.

## Conséquences

- Taille : aucune dépendance ajoutée (code Kotlin et Dart du projet).
- Limites dites à l'écran (« Ce qui n'a pas été vérifié ») : seules les
  permissions **déclarées** sont lues, pas ce que le code fait vraiment ;
  la signature n'est pas comparée à celle de l'appli officielle.
- À venir : comparer l'identifiant et le certificat aux applis officielles
  (Orange Money, Moov Money, banques). Il faut une source approuvée de ces
  identifiants (pages du Play Store avec l'accord du porteur, ou les
  données du lot K) ; tant qu'elle manque, aucune appli n'est dite
  « officielle ».
- Le test de bout en bout sur émulateur ne couvre pas encore ce parcours :
  le sélecteur de fichiers d'Android change d'une version à l'autre, et un
  raccourci réservé aux tests affaiblirait la règle des adresses
  `content://`. Parcours couvert par les tests d'écran (Android simulé) ;
  la lecture réelle est à vérifier à la main sur un téléphone.
