# ADR 0041 — Version iPhone de SafeLink

Date : 11/12/2026. Statut : **acceptée le 12/12/2026** (le porteur a accès à
un compte développeur Apple). Remplace, pour l'iPhone, SafeLink Web
(ADR 0042, arrêtée).

## Décisions du 12/12/2026
- **Compte développeur Apple individuel**, au nom d'une autre personne,
  relevant de FasoSoft : c'est ce nom qui apparaîtra comme vendeur sur
  l'App Store (un passage au compte d'organisation FasoSoft reste possible
  plus tard par transfert de l'appli).
- **On arrête le développement de SafeLink Web** ; le site en ligne
  (`d02d250`) est **laissé tel quel**.
- **Connexion Google sur iPhone, comme sur Android** : elle demande un
  identifiant iOS dans Google Cloud et, par la règle 4.8 de l'App Store,
  **« Se connecter avec Apple »** en plus (Supabase le permet).
- **TestFlight au plus vite** : socle, puis tout de suite la chaîne de
  signature et d'envoi à TestFlight ; voix, partage, widget et
  notifications ensuite. Les lots ci-dessous sont réordonnés en
  conséquence.

## Contexte

SafeLink est une appli Flutter. Le moteur (`packages/safelink_engine`) est en
Dart pur et marche partout. La version Mac (ADR 0029) a déjà séparé ce qui
dépend d'Android : `PlatformFeatures` cache les fonctions absentes, et des
canaux Swift (`app/macos/Runner/MainFlutterWindow.swift`) répondent sous les
mêmes noms que les canaux Kotlin (lecture des photos par Vision, partage
sortant, pages officielles, e-mail).

Réponses du porteur du 11/12/2026 :
- **pas d'adhésion au programme développeur d'Apple pour l'instant**
  (99 $ par an) ;
- matériel disponible pour les essais : **un iPhone et un Mac** ;
- **pas de connexion Google sur iPhone** : seulement e-mail et mot de passe
  (choix revu le 12/12/2026 : Google remis, avec « Se connecter avec
  Apple ») ;
- cette session produit **seulement le plan écrit** (cet ADR et
  `docs/IOS.md`).

## Décision proposée

### Identité
- Dossier `app/ios` (Flutter), nom « SafeLink », identifiant
  `com.fasosoft.safelink`. Pas d'appli d'essai à part : TestFlight joue ce
  rôle sur iPhone.
- **iOS 15 minimum** (Firebase 12 l'exige ; à confirmer au lot 1).
- iPhone seulement au départ (pas d'iPad), portrait.

### Ce qui marche sur iPhone avec peu de changements
Liens, messages, vérification en ligne (DNS sur HTTPS, Safe Browsing, photo
des pages, liens raccourcis), Audit approfondi, historique chiffré (clé dans
le trousseau d'Apple par `flutter_secure_storage`, base `sqflite`), conseils,
quiz, Alertes, comptes par e-mail, console, documents (sélecteur de fichiers
d'Apple), scanner de QR code avec la caméra (zxing-cpp tourne sur iOS), photo
de profil (sélecteur de photos d'Apple, sans autorisation de la galerie).

### Ce qui change de technique
- **Lecture des photos** : **Vision** d'Apple, sur le téléphone, comme sur Mac,
  à la place de Tesseract. Rien n'est envoyé. Le code Swift du Mac est repris.
- **Voix et sons** : iOS ne lit ni le WebM (Opus) ni l'Ogg. Les générateurs
  (`tools/voix_fr/generer.py`, `tools/sons/generer.py`) produiront aussi des
  **`.m4a` (AAC)**, rangés dans `app/ios/Runner/Voix/` (ressources de l'appli
  iOS, pas assets Flutter : l'APK ne grossit pas). Lecture par `AVAudioPlayer`
  dans le canal `com.fasosoft.safelink/voix`. Le son « Alertes urgentes » en
  `.caf` (seuls formats admis pour un son de notification).
- **Partage vers SafeLink** : **extension de partage** (cible à part). Elle
  remplace aussi « Vérifier avec SafeLink » sur un texte sélectionné
  (sélectionner › Partager › SafeLink). Elle reçoit texte, lien, image ou
  document, les dépose dans un **groupe d'applis** (App Group, possible sans
  adhésion payante) et invite à ouvrir SafeLink, qui reprend le contenu au
  lancement. Pas d'astuce non officielle pour ouvrir l'appli depuis
  l'extension (refus possible par Apple). Un verdict directement dans
  l'extension (équivalent du panneau rapide) n'est pas prévu : la mémoire
  d'une extension est trop limitée pour Flutter.
- **Widget « Coller et vérifier »** : WidgetKit, qui ouvre SafeLink sur
  `safelink://coller`. iOS demande « Autoriser le collage » à chaque lecture
  du presse-papiers, sauf si l'utilisateur l'autorise dans Réglages ›
  SafeLink.
- **Bandeau « Vous venez de copier un lien »** : `UIPasteboard` sait dire
  qu'un lien a probablement été copié (`detectPatterns`, `hasURLs`) **sans le
  lire**, donc sans la demande d'iOS. Le texte n'est lu qu'au toucher de
  « Vérifier le lien copié », comme sur Android.
- **Notifications** (alertes de la communauté, examens, « Bravo », équipe) :
  Firebase sur iOS passe par APNs. **Il faut l'adhésion payante** (les
  équipes personnelles n'ont pas les notifications push). En attendant :
  rien n'est demandé, les alertes sont vues à l'ouverture de l'appli.
- **Arnaques du moment** : pas de WorkManager sur iOS. Elles arriveront par
  la notification Firebase du sujet `alertes` (après l'adhésion) ; sinon à
  l'ouverture.
- **Rapport d'erreur** : la partie Dart (`CrashRecorder.install`) marche
  telle quelle. Pour les arrêts du code natif, **MetricKit**
  (`MXCrashDiagnostic`, remis par iOS au lancement suivant, sur le
  téléphone) remplace `CrashRecorder.kt` ; même feuille, même e-mail, jamais
  sans accord.
- **Clés** : la clé Google API (Safe Browsing, PageSpeed) est sans doute
  restreinte à l'appli Android : le porteur devra ajouter l'identifiant iOS
  dans ses restrictions (ou créer une clé iOS, secret à part). Firebase : une
  appli iOS à créer dans le projet `safelink-50267` (ID passé à la
  compilation, comme pour Android).

### Ce qui n'existe pas sur iPhone (fonctions cachées par `PlatformFeatures`)
Vérification des fichiers APK, « Mes applis » et son rappel (iOS interdit de
lister les applis installées), bulle, tuile, panneau rapide, sélection de
texte au sens d'Android, mise à jour intégrée (seul l'App Store ou TestFlight
met à jour), connexion Google.

### Lots (ordre du 12/12/2026)
1. **Socle et TestFlight** (lot i1) : socle ci-dessous, plus le workflow
   **« iOS TestFlight »** (signature gérée par Apple avec une clé de l'API
   App Store Connect de rôle Admin : ni certificat ni profil gardés
   ailleurs que chez Apple ; numéro de build = numéro d'exécution).
2. **Notifications** (clé APNs dans Firebase), **connexion Google et
   « Se connecter avec Apple »**.
3. **Voix, sons, vibrations, rapport d'erreur**, puis **raccourcis
   d'iPhone** (extension de partage, widget, bandeau « lien copié »).
4. **Dossier App Store** (fiche, captures, étiquettes de confidentialité,
   déclaration de chiffrement).

Plan d'origine, gardé pour le détail :
1. **Socle** (sans compte Apple) : `app/ios`, `PlatformFeatures` pour iOS
   (test `test/platform/iphone_test.dart`), canaux Swift repris du Mac
   (capture, partage sortant, pages officielles, e-mail, documents), caméra
   (`NSCameraUsageDescription`), connexion Google cachée, icônes iOS par
   `tools/generate_brand_assets.py`. Workflow **« Appli iOS »**
   (`macos-15`, non requis) : compile pour le simulateur et sans signature
   (`flutter build ios --no-codesign`), lance l'appli dans le simulateur,
   capture l'écran en artefact.
2. **Voix, sons, vibrations, rapport d'erreur** : `.m4a` / `.caf`,
   `VoicePlayer` en Swift, retours haptiques, MetricKit.
3. **Raccourcis d'iPhone** : extension de partage, widget, bandeau « lien
   copié ».
4. **Distribution** (après l'adhésion) : signature dans la CI (clé de l'API
   App Store Connect, certificat et profils en secrets du porteur),
   TestFlight, notifications (clé APNs dans Firebase), puis dossier App
   Store (fiche, captures, étiquettes de confidentialité, déclaration de
   chiffrement), comme pour Google Play.

### Essais avant l'adhésion
Le porteur a un Mac et un iPhone : il peut installer SafeLink sur son iPhone
depuis Xcode avec un identifiant Apple gratuit (procédure dans
`docs/IOS.md`). L'appli expire au bout de **7 jours**, sans notifications ;
le groupe d'applis (extension de partage) et le widget fonctionnent.

## Conséquences
- Règle à ajouter à `CLAUDE.md` : tout nouvel écran ou canal propre à
  Android est caché sur iOS **et** sur Mac via `PlatformFeatures`.
- Le travail iOS ne touche pas `app/macos` (consigne « aucun travail sur la
  version Mac »). Les morceaux Swift communs sont recopiés ; une mise en
  commun pourra venir quand le porteur relancera le Mac.
- **Licence** : la GPL-3.0 et les conditions de l'App Store sont réputées
  incompatibles quand un tiers publie le code d'autrui. FasoSoft détient les
  droits de son propre code et peut le publier ; toute contribution
  extérieure devra être accordée en conséquence (à confirmer par le porteur
  avant le lot 4).
- Pas de mise à jour intégrée sur iPhone ; « Nouvelle version » renverra à
  l'App Store.
