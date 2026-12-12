# SafeLink sur iPhone

**Relancée le 12/12/2026** : le porteur a accès à un compte développeur
Apple (compte individuel, au nom d'une autre personne, relevant de
FasoSoft). SafeLink Web est arrêtée (ADR 0042) ; le site en ligne reste tel
quel. Décisions et raisons : ADR 0041 (`docs/adr/0041-version-iphone.md`).

## Ce que fera SafeLink sur iPhone

| Fonction | iPhone | Comment | Lot |
| --- | --- | --- | --- |
| Vérifier un lien ou un message | Oui | Même moteur, même vérification en ligne | i1 |
| Audit approfondi (IA SafeLink) | Oui | Même relais | i1 |
| Vérifier une photo | Oui | Texte lu par Vision d'Apple, sur le téléphone | i1 |
| Scanner un QR code | Oui | Caméra, zxing-cpp | i1 |
| Vérifier un document | Oui | Sélecteur de fichiers d'Apple (copie) | i1 |
| Historique chiffré | Oui | Clé dans le trousseau d'Apple | i1 |
| Conseils, quiz, Alertes, console | Oui | Inchangés | i1 |
| Comptes | E-mail et mot de passe | Google et « Se connecter avec Apple » au lot i2 | i1, i2 |
| Notifications des alertes | Oui | Firebase par APNs | i2 |
| Écouter, sons des résultats | Oui | Enregistrements en `.m4a` | i3 |
| Partager vers SafeLink, widget, « lien copié » | Oui | Extension de partage, WidgetKit | i3 |
| Rapport d'erreur | Oui | Erreurs de l'interface (i1) + MetricKit (i3) | i1, i3 |
| Fichiers APK, Mes applis | **Non** | Sans objet ou interdit par iOS | — |
| Bulle, tuile, panneau rapide | **Non** | N'existent pas sur iOS | — |
| Mise à jour intégrée | **Non** | TestFlight puis l'App Store s'en chargent | — |

iOS 15 minimum, iPhone seulement (portrait).

## Les lots (ordre du 12/12/2026 : TestFlight au plus vite)

1. **i1 — Socle et TestFlight** : dossier `app/ios`, canaux Swift
   (`AppDelegate.swift` : photo par Vision, partage, pages officielles,
   e-mail, appel, documents, réglages de l'appli), fonctions cachées
   (`PlatformFeatures.iphone`), icône. Workflows **« Appli iOS »** (simulateur
   à chaque PR, capture d'écran en artefact) et **« iOS TestFlight »** (à la
   demande : signe et envoie à TestFlight).
2. **i2 — Notifications et comptes** : clé APNs dans Firebase, appli iOS
   dans Firebase, connexion Google et « Se connecter avec Apple ».
3. **i3 — Voix, sons, vibrations, MetricKit, extension de partage, widget,
   bandeau « lien copié »**.
4. **i4 — Dossier App Store** : fiche, captures, étiquettes de
   confidentialité, déclaration de chiffrement, envoi en examen.

## TestFlight : ce que le porteur fait une fois (lot i1)

Le titulaire du compte (ou un membre de l'équipe avec le rôle **Admin**)
fait ces étapes. Rien de secret ne passe par la conversation.

1. **Identifiant de l'équipe** : https://developer.apple.com/account ›
   **Membership details** › **Team ID** (10 caractères). Il n'est pas
   secret : vous pouvez me le donner.
2. **Identifiant de l'appli** : developer.apple.com › **Certificates,
   Identifiers & Profiles** › **Identifiers** › **+** › **App IDs** ›
   **App** › Description « SafeLink », **Bundle ID : Explicit**,
   `com.fasosoft.safelink` › **Continue** › **Register**.
3. **L'appli dans App Store Connect** : https://appstoreconnect.apple.com ›
   **Apps** › **+** › **New App** : plateforme **iOS**, nom **SafeLink**
   (s'il est déjà pris sur l'App Store : « SafeLink BF : liens, arnaques »),
   langue principale **French**, Bundle ID `com.fasosoft.safelink`, SKU
   `safelink-ios`, accès **Full Access**.
4. **Clé de l'API App Store Connect** : App Store Connect › **Users and
   Access** › **Integrations** › **App Store Connect API** › **Team Keys**
   (la première fois : **Request Access**, accepter) › **+** : nom
   « SafeLink CI », accès **Admin** › **Generate**. Notez le **Key ID** et
   l'**Issuer ID** (en haut de la page), puis **Download API Key** : le
   fichier `AuthKey_XXXXXXXXXX.p8` ne se télécharge **qu'une fois**.
   Gardez-le en lieu sûr.
5. **Secrets GitHub** : https://github.com/kouratoussaint/safelink ›
   **Settings** › **Secrets and variables** › **Actions** › **New repository
   secret**, quatre fois :
   - `APPLE_TEAM_ID` : le Team ID ;
   - `ASC_KEY_ID` : le Key ID ;
   - `ASC_ISSUER_ID` : l'Issuer ID ;
   - `ASC_KEY_P8` : ouvrir le fichier `.p8` avec TextEdit (ou le Bloc-notes)
     et coller **tout** son contenu, lignes `-----BEGIN PRIVATE KEY-----` et
     `-----END PRIVATE KEY-----` comprises.
6. Me dire « c'est fait » : je lance **« iOS TestFlight »**. Apple traite le
   build en 10 à 30 minutes.
7. **Recevoir l'appli** : App Store Connect › l'appli › **TestFlight** ›
   **Internal Testing** › **+** (groupe « FasoSoft ») › ajouter votre
   identifiant Apple (il doit être membre de l'équipe dans **Users and
   Access**). Sur l'iPhone : installer **TestFlight** depuis l'App Store,
   ouvrir l'invitation, **Installer**. Les mises à jour arrivent dans
   TestFlight.
8. **Chiffrement** : au premier build, App Store Connect demande si l'appli
   utilise du chiffrement (« Missing Compliance »). SafeLink utilise HTTPS et
   chiffre son historique sur le téléphone ; je vous aiderai à répondre à ce
   moment-là.

## Facultatif pour i1, demandé pour i2

- **Clé Google API pour iPhone** (Safe Browsing, photo des pages) : Google
  Cloud › API et services › Identifiants › créer une clé, restriction
  **Applications iOS** › `com.fasosoft.safelink`, API Safe Browsing et
  PageSpeed seulement ; secret GitHub `SAFELINK_GOOGLE_API_KEY_IOS`. Sans
  elle, le reste de la vérification en ligne marche.
- **Firebase** (`safelink-50267`) : ajouter une appli iOS
  `com.fasosoft.safelink` ; clé APNs (`.p8`, Apple › Keys › **+** › Apple
  Push Notifications service) à déposer dans Firebase › Paramètres du
  projet › Cloud Messaging.
- **Google** : identifiant client OAuth **iOS** pour `com.fasosoft.safelink`
  (Google Cloud › Identifiants), pour la connexion Google.

## Essayer depuis le Mac (facultatif)

Avec Xcode et Flutter 3.50.1 sur le Mac : `git clone`, `cd safelink/app`,
`flutter pub get`, `open ios/Runner.xcworkspace`, choisir l'équipe dans
**Runner › Signing & Capabilities**, brancher l'iPhone (Mode développeur
activé), `flutter run --release`. TestFlight reste le moyen simple.

## Licence

La GPL-3.0 et les conditions de l'App Store sont réputées incompatibles
quand un tiers publie le code d'autrui. FasoSoft détient les droits de son
code et en autorise la publication par le compte qui publie SafeLink ; toute
contribution extérieure devra être accordée en conséquence (à confirmer par
le porteur avant l'envoi en examen, lot i4).
