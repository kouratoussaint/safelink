# SafeLink sur iPhone

**En attente.** Le porteur ne prend pas l'adhésion Apple (11/12/2026) :
l'iPhone passe par **SafeLink Web**, installable depuis Safari
(`docs/WEB.md`, ADR 0042). Ce plan d'appli native reste valable si
l'adhésion est prise un jour.

État au 11/12/2026 : plan écrit, aucun code. Les décisions et leurs
raisons sont dans l'ADR 0041 (`docs/adr/0041-version-iphone.md`). Ce
document dit ce que fera la version iPhone, dans quel ordre, et ce que le
porteur aura à faire.

## Ce que fera SafeLink sur iPhone

| Fonction | iPhone | Comment |
| --- | --- | --- |
| Vérifier un lien ou un message | Oui | Même moteur, même vérification en ligne |
| Audit approfondi (IA SafeLink) | Oui | Même relais |
| Vérifier une photo | Oui | Texte lu par Vision d'Apple, sur le téléphone |
| Scanner un QR code | Oui | Caméra, zxing-cpp |
| Vérifier un document | Oui | Sélecteur de fichiers d'Apple |
| Historique chiffré | Oui | Clé dans le trousseau d'Apple |
| Conseils, quiz, Alertes, console | Oui | Inchangés |
| Comptes | E-mail et mot de passe | **Pas de Google** sur iPhone (choix du 11/12/2026) |
| Écouter, sons des résultats | Oui | Enregistrements convertis en `.m4a` |
| Partager vers SafeLink | Oui | Extension de partage (aussi pour un texte sélectionné) |
| Widget « Coller et vérifier » | Oui | WidgetKit |
| Bandeau « lien copié » | Oui | Sans lire le presse-papiers avant le toucher |
| Notifications des alertes | Après l'adhésion Apple | Firebase par APNs |
| Rapport d'erreur | Oui | Erreurs de l'interface + MetricKit |
| Fichiers APK, Mes applis | **Non** | Sans objet ou interdit par iOS |
| Bulle, tuile, panneau rapide | **Non** | N'existent pas sur iOS |
| Mise à jour intégrée | **Non** | L'App Store s'en charge |

iOS 15 minimum, iPhone seulement au départ.

## Les lots

1. **Socle** : dossier `app/ios`, fonctions cachées, canaux Swift (photo,
   partage, pages officielles, e-mail, documents), caméra. Workflow « Appli
   iOS » : compile pour le simulateur à chaque PR et fait une capture d'écran.
   *Sans compte Apple.*
2. **Voix, sons, vibrations, rapport d'erreur.** *Sans compte Apple.*
3. **Extension de partage, widget, bandeau « lien copié ».** *Sans compte
   Apple ; essai sur l'iPhone du porteur depuis son Mac.*
4. **Distribution** : TestFlight, notifications, dossier App Store.
   *Avec l'adhésion au programme développeur d'Apple.*

## Essayer sur votre iPhone avec votre Mac (après le lot 1)

Gratuit, avec votre identifiant Apple. L'appli s'arrête au bout de 7 jours :
il suffit de recommencer l'étape 6. Pas de notifications dans ce mode.

1. Sur le Mac, installer **Xcode** depuis le Mac App Store, l'ouvrir une
   fois et accepter l'installation des composants.
2. Installer **Flutter 3.50.1** (guide officiel de Flutter pour macOS).
3. Dans Xcode : **Réglages › Comptes › +** › Identifiant Apple.
4. Dans le Terminal :
   ```
   git clone https://github.com/kouratoussaint/safelink.git
   cd safelink/app
   flutter pub get
   open ios/Runner.xcworkspace
   ```
5. Dans Xcode, cible **Runner › Signing & Capabilities** : Team =
   « (Personal Team) » ; identifiant **`com.fasosoft.safelink.essai`**. Ne
   prenez pas `com.fasosoft.safelink`, qu'il faut garder libre pour le compte
   FasoSoft. Faire de même pour l'extension et le widget (lot 3).
6. Brancher l'iPhone, activer **Réglages › Confidentialité et sécurité ›
   Mode développeur** (redémarrage), puis dans le Terminal :
   ```
   flutter run --release
   ```
   Pour avoir Safe Browsing et la photo des pages, ajouter
   `--dart-define=SAFELINK_GOOGLE_API_KEY=…` avec votre clé, dans le
   Terminal du Mac seulement. Ne la collez jamais dans une conversation.
7. Sur l'iPhone, la première fois : **Réglages › Général › VPN et gestion de
   l'appareil** › votre identifiant › **Faire confiance**.

## À faire par le porteur (au fil des lots)

- **Lot 1** : rien.
- **Lot 3** : essayer l'extension de partage et le widget sur l'iPhone
  (procédure ci-dessus).
- **Avant le lot 4** :
  - adhérer au programme développeur d'Apple au nom de FasoSoft
    (organisation : numéro D-U-N-S demandé) ;
  - dans Google Cloud, ajouter l'identifiant iOS `com.fasosoft.safelink` aux
    restrictions de la clé Google API (ou créer une clé iOS) ;
  - dans Firebase (`safelink-50267`), ajouter une appli iOS et y déposer la
    clé APNs (`.p8`) créée dans le compte Apple ;
  - créer une clé de l'API App Store Connect et la déposer en secrets GitHub
    (noms donnés au lot 4) ;
  - confirmer que FasoSoft publie seul son code sous GPL sur l'App Store
    (voir l'ADR 0041, « Licence »).
