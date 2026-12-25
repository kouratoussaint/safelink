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

> **25/12/2026 : Apple a validé l'appli** (examen passé après la réponse 2.1 du 15/12). Suite : publication, mises à jour, lot i2 à finir.

## Les lots (ordre du 12/12/2026 : TestFlight au plus vite)

1. **i1 — Socle et TestFlight** : dossier `app/ios`, canaux Swift
   (`AppDelegate.swift` : photo par Vision, partage, pages officielles,
   e-mail, appel, documents, réglages de l'appli), fonctions cachées
   (`PlatformFeatures.iphone`), icône. Workflows **« Appli iOS »** (simulateur
   à chaque PR, capture d'écran en artefact) et **« iOS TestFlight »** (à la
   demande : signe et envoie à TestFlight).
2. **i2 — Notifications et comptes** (code livré le 15/12/2026, PR n° 228) :
   « Se connecter avec Apple » (`apple_auth.dart`, nonce SHA-256, nom gardé
   à la première connexion), bouton affiché seulement si le fournisseur
   `apple` est activé dans Supabase (lu dans `auth/v1/settings`) ; Google sur
   iPhone seulement avec Apple à côté (règle 4.8) et un client iOS
   (`SAFELINK_GOOGLE_IOS_CLIENT_ID`) ; notifications par Firebase dès que
   l'appli iOS de Firebase est connue (`SAFELINK_FIREBASE_IOS_APP_ID`,
   `SAFELINK_FIREBASE_IOS_API_KEY`) ; droits `Runner.entitlements`
   (notifications, Apple) et capacités de l'identifiant activées par la clé
   (`preparer` et chaque envoi) ; chiffrement de l'historique par CryptoKit
   sur iPhone (`system_crypto.dart`, même format AES-256-GCM, Android et Mac
   inchangés), d'où `ITSAppUsesNonExemptEncryption` à faux (plus de question
   sur le chiffrement à chaque build). Voir « Réglages du lot i2 ».
3. **i3 — Voix, sons, vibrations, MetricKit, extension de partage, widget,
   bandeau « lien copié »** (15/12/2026) :
   - **i3a** (PR n° 229) : phrases enregistrées et sons des résultats lus
     depuis les copies `.m4a` d'`app/web` (`tools/web/sons_web.py`),
     rangées dans l'appli par des références de dossier Xcode (`voix`,
     `sons`) et jouées par `SafeLinkVoice` (`SafeLinkMedia.swift` ; sons
     coupés par le bouton silencieux) ; bandeau « lien copié » (`clipHint`
     par `UIPasteboard`, sans demande de collage) ; rapport d'arrêt par
     MetricKit (`takeCrash`, format d'Android) ; vibrations déjà par
     `HapticFeedback`.
   - **i3b** (PR n° 230) : extension **« Vérifier avec SafeLink »**
     (`ios/Partage`, `com.fasosoft.safelink.partage` : lien ou texte partagé
     → `safelink://partage?texte=…`, ouvert par la chaîne des répondeurs ;
     à défaut, texte copié et message) et widget **« Coller et vérifier »**
     (`ios/Widget`, `com.fasosoft.safelink.widget` → `safelink://coller`) ;
     `SceneDelegate` remet les liens au canal `share` (`SafeLinkShares`) ;
     `FlutterDeepLinkingEnabled` faux. Cibles ajoutées par
     `tools/ios/extensions.rb` (gemme `xcodeproj`, à relancer depuis
     `app/ios` si le projet est refait) ; identifiants des extensions
     enregistrés par la clé (`app_store_connect.py`). Images partagées :
     plus tard (groupe d'applis nécessaire).
4. **i4 — Dossier App Store** (15/12/2026) : dossier remis au porteur (doc
   Claude https://claude.ai/artifact/4feZd5sWkrWDecprStpkTJ : fiche,
   mots-clés, catégories Utilitaires et Éducation, âge 4+, confidentialité
   de l'app, notes pour Apple, page de confidentialité « Sur iPhone »,
   liste de contrôle). Captures : `app/tool/captures/app_store_test.dart`
   (écrans rendus en 1320 × 2868 avec les vraies polices, `--update-goldens`)
   puis `tools/ios/captures_app_store.py` (phrase, iPhone, 1320 × 2868 et
   1206 × 2622).
   - **i4b** (PR n° 233, après la demande d'Apple « 2.1 Information Needed »
     du 15/12/2026) : « Signaler un problème avec cette alerte » (choix du
     problème, e-mail à l'équipe montré puis ouvert) et « Masquer cette
     alerte » (avec « Annuler » ; `hiddenAlertsProvider`, sur le téléphone)
     dans la fiche et l'appui long d'une alerte (règle 1.2) ; sur iPhone
     (`core/platform/iphone_store.dart`, `iphoneApp`), ni Google Play ni
     Android ni leurs icônes (règle 2.3.10) : fiche « Applications hors Play
     Store » cachée, textes `…Iphone` (pied des conseils partagés, prêt,
     alerte d'appli, téléchargement, fichier d'application, image
     « Partager SafeLink »), lien App Store (`appStoreUrl`, id 6847007902)
     dans les partages. Reste au porteur : Apple dans Supabase (règle 4.8).

## TestFlight : ce que le porteur fait une fois (lot i1)

Compte **individuel** : seul son titulaire voit « Certificates, Identifiers &
Profiles » sur developer.apple.com ; un Admin ne voit qu'**App Store
Connect**, et cela suffit. La clé de l'API enregistre elle-même l'identifiant
de l'appli et donne l'identifiant de l'équipe
(`tools/ios/app_store_connect.py`). Rien de secret ne passe par la
conversation.

1. **Clé de l'API App Store Connect** : https://appstoreconnect.apple.com ›
   **Users and Access** (Utilisateurs et accès) › **Integrations** ›
   **App Store Connect API** › **Team Keys**.
   - Si un bouton **Request Access** apparaît : seul le **titulaire du
     compte** peut le toucher (une fois), puis accepter les conditions.
   - Ensuite **+** (Generate API Key) : nom « SafeLink CI », accès
     **Admin** › **Generate**.
   - Notez le **Key ID** et l'**Issuer ID** (en haut de la page), puis
     **Download API Key** : le fichier `AuthKey_XXXXXXXXXX.p8` ne se
     télécharge **qu'une fois**. Gardez-le en lieu sûr.
2. **Secrets GitHub** : https://github.com/kouratoussaint/safelink ›
   **Settings** › **Secrets and variables** › **Actions** › **New repository
   secret**, trois fois :
   - `ASC_KEY_ID` : le Key ID ;
   - `ASC_ISSUER_ID` : l'Issuer ID ;
   - `ASC_KEY_P8` : ouvrir le fichier `.p8` avec TextEdit (ou le Bloc-notes)
     et coller **tout** son contenu, lignes `-----BEGIN PRIVATE KEY-----` et
     `-----END PRIVATE KEY-----` comprises.
3. Me dire « c'est fait » : je lance « iOS TestFlight » avec l'option
   **préparer**, qui enregistre l'identifiant `com.fasosoft.safelink`.
4. **L'appli dans App Store Connect** : **Apps** › **+** › **New App** :
   plateforme **iOS**, nom **SafeLink** (s'il est déjà pris sur l'App Store :
   « SafeLink BF : liens, arnaques »), langue principale **French**, Bundle
   ID `com.fasosoft.safelink` (proposé dans la liste après l'étape 3), SKU
   `safelink-ios`, accès **Full Access**.
5. Me dire « appli créée » : je lance l'envoi. Apple traite le build en 10 à
   30 minutes.
6. **Recevoir l'appli** : App Store Connect › l'appli › **TestFlight** ›
   **Internal Testing** › **+** (groupe « FasoSoft ») › ajouter votre
   identifiant Apple (membre de l'équipe dans **Users and Access**). Sur
   l'iPhone : installer **TestFlight** depuis l'App Store, ouvrir
   l'invitation, **Installer**. Les mises à jour arrivent dans TestFlight.
7. **Chiffrement** : au premier build, App Store Connect demande si l'appli
   utilise du chiffrement (« Missing Compliance »). SafeLink utilise HTTPS et
   chiffre son historique sur le téléphone avec le paquet `cryptography`
   (AES-GCM, pas la bibliothèque d'Apple) : répondre **« Algorithmes de
   chiffrement standard en plus de ceux du système d'Apple »**, puis
   **« Non »** pour la distribution en France. Après le lot i2 (CryptoKit),
   la réponse deviendra « aucun en dehors de ceux d'Apple ».

**Build qui n'apparaît pas** : lancer « iOS TestFlight » avec l'option
**etat**, qui liste les builds connus d'App Store Connect. Aucun build après
un envoi réussi = refus au traitement (courriel d'Apple au titulaire, code
ITMS). Cas du 14/12/2026 : build 2 refusé faute de textes d'autorisation
(`NSMicrophoneUsageDescription`, `NSPhotoLibraryUsageDescription`,
`NSFaceIDUsageDescription`, exigés par les modules même s'ils ne servent
pas) ; build 4 accepté (`VALID`). Tout nouveau module iOS : vérifier les
textes d'autorisation qu'il exige.

**Tests externes et lien public** : option **externe** du workflow (avec
`contact_tel`, lu dans les entrées du lancement et jamais affiché) : textes de
test en français, contact pour l'examen, groupe « Proches » avec lien public,
dernier build accepté ajouté, envoi à l'examen bêta. Le 14/12/2026 : tout est
en place, mais l'envoi à l'examen renvoie **422 « Please try again later »**
et les invitations internes restent « Invité » sans e-mail. Panne connue
d'Apple sur des comptes récents depuis fin octobre 2026 (forum Apple, fil
857429) : réglée seulement par un ticket du **titulaire** au support
développeur (Contact › Distribution › TestFlight), en 6 à 13 jours ; retirer
puis rajouter un testeur a parfois suffi. Relancer ensuite l'option externe.

**Version de test sans TestFlight (lot i5, 15/12/2026)** : entrée **appareil**
du workflow = UDID de l'iPhone (Finder › iPhone › cliquer sur la ligne sous
le nom jusqu'à « UDID », clic droit › Copier). La clé enregistre l'iPhone
chez Apple (`--appareil`), le workflow signe une version « release-testing »
(ad hoc, valable un an) et la garde en artefact « SafeLink-iPhone-essai ».
Installation : télécharger le `.ipa` sur un Mac, brancher l'iPhone, l'ouvrir
dans le Finder (onglet Général) et y faire glisser le `.ipa`. Utile pour la
vidéo demandée par Apple (2.1) tant que TestFlight est bloqué. iPhone du
porteur enregistré le 15/12/2026.

## Réglages du lot i2 (porteur et titulaire)

1. **« Se connecter avec Apple »** (porteur, Supabase) : Authentication ›
   Sign In / Providers › **Apple** › activer ; **Client IDs** :
   `com.fasosoft.safelink` ; pas de clé secrète (connexion native).
   Le bouton apparaît alors tout seul sur iPhone.
2. **Google sur iPhone** (porteur) : Google Cloud (projet de Firebase
   `safelink-50267`) › API et services › Identifiants › Créer un ID client
   OAuth › **iOS**, ID du bundle `com.fasosoft.safelink`, ID d'équipe
   `NQZHK2MFKU` ; me donner l'**ID client** (public). Puis Supabase ›
   Providers › **Google** : ajouter cet ID dans « Client IDs » (séparés par
   des virgules) et activer **« Skip nonce checks »** (exigé par Google sur
   iPhone). Je l'ajoute ensuite à l'appli (`google_auth.dart`, schéma d'URL
   inversé dans `Info.plist`).
3. **Notifications** :
   - porteur, Firebase › Paramètres du projet › **Ajouter une appli › iOS**,
     ID du bundle `com.fasosoft.safelink` ; me donner l'**ID d'appli**
     (`1:259529535055:ios:…`) et la valeur **API_KEY** de
     `GoogleService-Info.plist` (publiques) ;
   - **titulaire du compte**, developer.apple.com › Certificates, Identifiers
     & Profiles › **Keys › +** › « Apple Push Notifications service (APNs) »
     › télécharger le `.p8` (une seule fois) et noter le **Key ID** ;
   - Firebase › Paramètres du projet › **Cloud Messaging** › appli iOS ›
     **Clé d'authentification APNs** : déposer le `.p8`, le Key ID et
     l'ID d'équipe `NQZHK2MFKU`. Le `.p8` ne passe jamais par la
     conversation.
   - Ensuite : `apns` (son) ajouté aux messages du serveur, à déployer avec
     l'accord du porteur.

## Facultatif pour i1, demandé pour i2

- **Clé Google API pour iPhone** (Safe Browsing, photo des pages) : Google
  Cloud › API et services › Identifiants › créer une clé, restriction
  **Applications iOS** › `com.fasosoft.safelink`, API Safe Browsing et
  PageSpeed seulement ; secret GitHub `SAFELINK_GOOGLE_API_KEY_IOS`. Sans
  elle, le reste de la vérification en ligne marche.
- **Firebase** (`safelink-50267`) : ajouter une appli iOS
  `com.fasosoft.safelink` ; clé APNs (`.p8`) à déposer dans Firebase ›
  Paramètres du projet › Cloud Messaging. Compte individuel : la clé APNs se
  crée sur developer.apple.com (Keys), donc **par le titulaire du compte**.
- **Google** : identifiant client OAuth **iOS** pour `com.fasosoft.safelink`
  (Google Cloud › Identifiants), pour la connexion Google.

## Essayer depuis le Mac (facultatif)

Avec Xcode et Flutter 3.50.1 sur le Mac : `git clone`, `cd safelink/app`,
`flutter pub get`, `open ios/Runner.xcworkspace`, choisir l'équipe dans
**Runner › Signing & Capabilities**, brancher l'iPhone (Mode développeur
activé), `flutter run --release`. Un Admin d'App Store Connect sans accès à
developer.apple.com n'a dans Xcode qu'une équipe personnelle (ni « Se
connecter avec Apple » ni notifications, 7 jours) : utiliser plutôt la
version de test (entrée **appareil** du workflow) ou TestFlight.

## Licence

La GPL-3.0 et les conditions de l'App Store sont réputées incompatibles
quand un tiers publie le code d'autrui. FasoSoft détient les droits de son
code et en autorise la publication par le compte qui publie SafeLink ; toute
contribution extérieure devra être accordée en conséquence (à confirmer par
le porteur avant l'envoi en examen, lot i4).
