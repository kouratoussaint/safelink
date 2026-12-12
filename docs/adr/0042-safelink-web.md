# ADR 0042 — SafeLink Web, installable sur iPhone (plan)

Date : 11/12/2026. Statut : **arrêtée le 12/12/2026** : le porteur a accès
à un compte développeur Apple, l'iPhone passe par l'appli native
(ADR 0041). Lots W1 à W3 livrés, W4a déployé côté serveur ; le site en
ligne (révision `d02d250`) est **laissé tel quel**, sans nouvelles
publications. La révision `f1c831e` (W4a côté site) n'a pas été publiée
(serveur FTP injoignable le 12/12/2026). Le CORS des fonctions et du relais
reste en place (sans effet sur Android ni sur iPhone).

## Contexte

Une appli iPhone ne peut être installée par le public que par l'App Store
(ou TestFlight), ce qui exige l'adhésion payante au programme développeur
d'Apple. Le porteur ne compte pas la prendre (11/12/2026). Il a choisi :
« D'accord on fait ainsi » pour une **version web installable** (appli web
progressive), en gardant l'appli native pour le jour d'une adhésion.

Atouts du dépôt :
- le moteur `packages/safelink_engine` n'importe ni `dart:io`, ni
  `dart:ffi`, ni `dart:isolate` : il se compile pour le navigateur tel quel ;
- côté appli, **7 fichiers** importent `dart:io` (`community_api.dart`,
  `ai_advice.dart`, `transports.dart`, `reference_data.dart`,
  `capture_reader.dart`, `update_controller.dart`, `update_platform.dart`) ;
- `PlatformFeatures` sait déjà cacher ce qui manque (version Mac).

## Décisions du porteur (11/12/2026)
- **Hébergement chez FasoSoft** : `https://fasosoft.com/projets/safelink/app/`
  (site compilé avec `--base-href /projets/safelink/app/`).
- **Liens raccourcis vérifiés par FasoSoft** : le relais demande la
  destination au raccourcisseur à la place du navigateur (règles
  ci-dessous) ; la page de confidentialité le dira.
- **Publication** : par FTP (compte limité au dossier du site, secrets
  `SAFELINK_FTP_*`), workflow « Publier le site » lancé à la main,
  **jamais sans l'accord du porteur, demandé à chaque fois**.
- **Clé Google API web** : accordée, le porteur la crée (secret
  `SAFELINK_GOOGLE_API_KEY_WEB`, restreinte au site et aux deux API).

## Décision proposée

### Ce que c'est
- L'appli Flutter compilée pour le web (`flutter build web`), servie en
  HTTPS sur une adresse de FasoSoft, par exemple
  `https://fasosoft.com/projets/safelink/app/`.
- Sur iPhone : Safari › Partager › « Sur l'écran d'accueil » → icône
  SafeLink, ouverture en plein écran, mise à jour à chaque ouverture.
  Un écran illustré « Installer SafeLink sur l'iPhone » montre ces gestes
  (public peu alphabétisé).
- La même adresse marche sur Android (Chrome propose « Installer ») et sur
  ordinateur. **L'appli Android reste la version complète** ; le site ne la
  remplace pas.
- Nom affiché : « SafeLink » ; développeur FasoSoft ; pas d'adresse du dépôt
  GitHub dans l'appli (même règle).

### Fonctions sur le web

| Fonction | Web | Comment |
| --- | --- | --- |
| Lien ou message collé, verdict, « Écouter » | Oui | Même moteur ; voix du navigateur et phrases enregistrées |
| Vérification en ligne | Oui, à éprouver | DNS sur HTTPS en JSON (Cloudflare), Safe Browsing, PageSpeed, RDAP par `fetch` ; ce qui refuse le navigateur (CORS) passe par le relais |
| Liens raccourcis | Par le relais | Un navigateur ne peut pas lire une redirection sans la suivre |
| Audit approfondi (IA SafeLink) | Oui | Le relais doit accepter l'origine du site (en-têtes CORS) |
| Scanner un QR code | Oui | Caméra du navigateur ; zxing-cpp compilé en WebAssembly (même lecteur que sur Android) |
| Vérifier une photo | Oui, plus lent | Tesseract en WebAssembly (tesseract.js, même modèle français), chargé seulement à la demande |
| Vérifier un document | Oui | Sélecteur de fichiers ; lecture par le moteur (Dart pur) |
| Historique chiffré | Oui | Clé dans le navigateur (WebCrypto), base dans IndexedDB ; effacée si l'utilisateur efface les données du site |
| Conseils, quiz, Alertes, console, comptes par e-mail | Oui | Supabase par `fetch` |
| Partager un résultat (image, texte) | Oui | Feuille de partage du système |
| Notifications des alertes | iPhone : iOS 16.4 et plus, appli ajoutée à l'écran d'accueil | Firebase Web Push ; abonnement aux sujets fait par le serveur |
| Partager **vers** SafeLink | Android seulement | Safari sur iOS ne permet pas à une appli web d'apparaître dans le menu Partager |
| Connexion Google | Non (comme sur iPhone) | E-mail et mot de passe |
| APK, Mes applis, bulle, tuile, widget, panneau rapide, bandeau « lien copié », mise à jour intégrée | Non | Cachés par `PlatformFeatures` |

### Choix techniques
- `PlatformFeatures` : nouveau cas `web` (`kIsWeb`).
- Réseau : `dart:io` remplacé par `package:http` (ou imports conditionnels)
  dans les 7 fichiers ; `http2` (DNS sur HTTPS en binaire) remplacé sur le
  web par l'API JSON `application/dns-json`.
- Calculs : pas d'`Isolate.run` sur le web ; l'analyse tourne sur le fil
  principal (`compute`), avec le même budget de temps.
- Voix et sons : Safari ne lit pas l'Ogg Vorbis, et le WebM Opus n'est pas
  sûr sur les anciens iPhone : les générateurs produiront aussi des
  `.m4a` pour le web, et le lecteur choisira selon `canPlayType`.
- Poids : environ 3 à 5 Mo au premier chargement (moteur d'affichage
  CanvasKit compris), puis gardés par le *service worker* ; l'appli
  s'ouvre ensuite sans connexion (vérification sur l'appareil seulement).
- Clé Google API : une clé web à part, restreinte au domaine du site
  (référents HTTP) et aux deux API, en secret GitHub
  `SAFELINK_GOOGLE_API_KEY_WEB` (créée par le porteur). Comme dans l'APK,
  elle est lisible par qui la cherche : la restriction par domaine la
  protège.

### Relais (Cloudflare, `services/ia`)
- **CORS** : n'accepter que l'origine du site de SafeLink.
- **Liens raccourcis** : nouvelle route qui demande au raccourcisseur sa
  destination sans la suivre (mêmes règles que `ShortLinkResolver` :
  raccourcisseurs connus seulement, 5 sauts, la destination n'est jamais
  contactée) et ne garde rien. **Accordé par le porteur le 11/12/2026** :
  le lien raccourci passe par le relais de FasoSoft (à écrire dans la
  Confidentialité).
- Services en ligne qui refuseraient le navigateur (à mesurer au lot W1) :
  même relais, nom du site seulement.

### Lots
- **W1 — Socle** : compilation web, `PlatformFeatures.web`, remplacement de
  `dart:io`, historique web, vérification en ligne mesurée service par
  service, test `test/platform/web_test.dart`, workflow « Appli web »
  (compile, essai dans Chrome sans écran, capture d'écran, site en
  artefact zip).
- **W2 — Installable** : manifeste, icônes (dont `apple-touch-icon`),
  *service worker*, écran « Installer sur l'iPhone », voix et sons `.m4a`.
- **W3 — Photo, QR, documents** : tesseract.js, zxing-cpp en WebAssembly,
  sélecteur de fichiers.
- **W4 — Relais et notifications** : CORS, liens raccourcis par le relais
  (après accord), Web Push (clé VAPID, abonnement aux sujets par une
  fonction Supabase).
- **W5 — Mise en ligne** : hébergement, pages de confidentialité et de
  présentation (« Installer sur iPhone »), essai sur l'iPhone du porteur.

## Lot W1 livré (11/12/2026)
- `PlatformFeatures(…, web: true)` : aucune fonction native dans un
  navigateur, quel que soit l'appareil ; colonne de 560 points centrée sur
  un grand écran (`webMaxWidth`), textes inchangés.
- Réseau sans `dart:io` sur le web : `portable_transports.dart`
  (`FetchDohTransport` en GET `?dns=`, `FetchJsonTransport`,
  `FetchHttpTransport`, redirections jamais suivies),
  `HttpCommunityTransport`, `HttpAiTransport`. L'appli Android garde ses
  transports `dart:io`.
- Analyse sans isolat dans le navigateur (`Future(computation)`).
- Historique : `PrefsHistoryBackend` (stockage du navigateur, mêmes champs
  chiffrés AES-256-GCM, rien créé avant l'activation).
- Données de référence : pas de téléchargement sur le web (GitHub refuse
  le navigateur) ; données embarquées + celles de l'équipe.
- `google_sign_in_web` remplacé par un paquet vide
  (`packages/google_sign_in_web_vide`) : le paquet d'origine chargeait le
  script de Google à chaque ouverture.
- Workflow « Appli web » : compilation (`--no-web-resources-cdn`,
  `--web-content-hash`), essai dans Chrome sans écran
  (`tools/web/essai.py`, aucune erreur tolérée), zip
  `SafeLink-<version>-dev-<révision>-web.zip` ajouté à la pré-version.
- Icônes du site produites par `tools/generate_brand_assets.py`.

## Lot W2 livré (11/12/2026)
- **Guide d'installation** (`lib/features/install/`) : `BrowserInfo` lit
  l'agent utilisateur, le nombre de points de contact (iPad présenté comme
  un Mac) et le mode « installé » (`navigator.standalone`, `display-mode:
  standalone`). Offres : iPhone dans Safari → guide en trois étapes
  (Partager, « Sur l'écran d'accueil », « Ajouter ») ; iPhone dans un autre
  navigateur ou une appli (Chrome, Facebook…) → « Ouvrez SafeLink dans
  Safari » avec « Copier l'adresse » ; Android → « SafeLink existe en appli
  Android » et « Installer depuis le Play Store » ; ordinateur ou site déjà
  installé → rien. **Proposé à chaque ouverture tant que le site n'est pas
  installé** (choix du porteur), « Plus tard » pour fermer ; ligne dans les
  Paramètres pour le rouvrir. « Écouter » dans la feuille.
- **Voix et sons** : copies AAC (`.m4a`) des phrases enregistrées et des
  sons des résultats dans `app/web/voix/` et `app/web/sons/`
  (`tools/web/sons_web.py`, contrôle `--check` dans « Appli web ») : servies
  avec le site, absentes de l'APK. Lecture par un lecteur unique du
  navigateur, débloqué au premier toucher (exigence de Safari).
- **Partage** (`WebOutgoingShare`) : image du résultat, texte et export CSV
  par le menu de partage du système (Web Share), téléchargement sinon ;
  pages officielles dans un nouvel onglet ; e-mail et numéros officiels par
  `mailto:` et `tel:`.
- Icônes `iosShare`, `addToHome`, `safari` (Phosphor) ajoutées.
- Reste pour plus tard : police des émojis servie par le site (une annonce
  de la console en contient), ouverture sans connexion.

### Mesures (11/12/2026, depuis un navigateur)
- Acceptent le navigateur : Quad9, Cloudflare et Cloudflare Familles (DoH
  GET), RDAP de Verisign (`.com`), de `.top` et de `.ly`, Safe Browsing et
  PageSpeed, Supabase (REST, Auth, Storage).
- **Refusent** (pas de réponse à la demande préalable, HTTP 405) : les
  fonctions Supabase (`signaler`, `confirmer`, `retour`, `compte`, `admin`)
  et le relais IA. Sur le web, signaler, confirmer « Je l'ai reçu aussi »,
  « Ce résultat est faux ? », la console et l'Audit approfondi ne marchent
  donc qu'après le lot W4 (en-têtes CORS côté serveur).
- Liens raccourcis : le raccourcisseur reçoit la demande, mais le
  navigateur n'en lit pas la réponse : destination inconnue jusqu'au relais
  (W4). La destination n'est jamais contactée.
- Reste à servir par le site (W2) : la police des émojis, que Flutter va
  chercher chez Google (`fonts.gstatic.com`) quand un texte en contient.
- Poids : site de 50 Mo sur le disque (CanvasKit en trois variantes, voix),
  mais environ 15 Mo chargés au premier lancement avant compression
  (`main.dart.js` 6,3 Mo, CanvasKit 6 à 7 Mo) : l'hébergement doit
  compresser (gzip ou brotli).

## Lot W3 livré (11/12/2026)
- **Bibliothèques** (`tools/web/bibliotheques.py`, lancé par « Appli web »
  avant la compilation) : téléchargées depuis le registre npm à une version
  épinglée, vérifiées par leur empreinte SHA-512, rangées dans `app/web/ocr/`
  et `app/web/qr/` (ignorés par git) et servies par le site, jamais par un
  CDN : tesseract.js 7.0.0 et tesseract.js-core 7.0.0 (Apache-2.0, moteurs
  LSTM en trois variantes : le navigateur n'en charge qu'une) ; zxing-wasm
  3.1.9 (MIT, lecteur seulement). Modèle français : le `fra.traineddata`
  (tessdata_fast) de l'appli Android, compressé (592 Ko). Licences copiées
  à côté.
- **Colle JavaScript** `app/web/safelink_web.js` : `safelinkPickFile`
  (sélecteur de fichiers, `capture=environment` pour l'appareil photo),
  `safelinkReadImage` (mêmes champs que le canal Android : texte, confiance,
  mots placés ; découpage automatique PSM 3 comme sur Android ; grandes
  images réduites à 3 200 px, petites agrandies jusqu'à 1 600 px, ce qui
  fait passer la capture d'essai de 72 à 93 de confiance),
  `safelinkReadQr`. Bibliothèques chargées à la première photo seulement.
- **Dart** : `lib/core/web/browser.dart` (`browserPickFile`,
  `browserReadImage`, `browserReadQr`) ; `WebCapture` et `WebDocuments`
  (`lib/features/capture/web_files.dart` : octets gardés en mémoire sous
  une adresse `web:<n>`, jamais le nom, oubliés après la lecture, limite de
  30 Mo comme sur Android) ; `CaptureRead.bytes` (pas de copie sur disque) ;
  `documentIsolateProvider` faux sur le web ; `WebScannerView` (QR code pris
  en photo : la caméra en continu n'est pas fiable dans tous les
  navigateurs de l'iPhone). `PlatformFeatures` : `cameraScanner`,
  `captureReading` et `documentCheck` vrais sur le web ; photo de profil,
  APK, Mes applis restent propres à Android.
- **Essai** : `tools/web/essai.py --photo … --qr …` lit dans Chrome la
  capture d'essai (« Orange Money ») et un QR code
  (`app/test/fixtures/capture/qr.png`) avec les fichiers du site ; contrôle
  ajouté au workflow. Parcours complets vérifiés à la main dans Chrome :
  photo → « Danger ! » avec capture annotée ; QR code → lien vérifié ;
  `recu.pdf` (APK déguisé) → « Danger ! ». Aucune requête vers un autre
  site pour la lecture.

## Lot W4a déployé (PR n° 210, 11/12/2026)
- **CORS des fonctions Supabase** (`supabase/functions/_shared/cors.js`,
  `withCors`) : `signaler`, `confirmer`, `retour`, `compte`, `admin`
  répondent aux demandes préalables du navigateur et ajoutent l'origine aux
  réponses, **seulement pour `https://fasosoft.com` et
  `https://www.fasosoft.com`** ; jamais de cookie
  (`allow-credentials` absent). L'appli Android n'envoie pas d'origine :
  rien ne change pour elle. Déploiement : un fichier par fonction assemblé
  par `tools/supabase/assembler.sh` (esbuild épinglé), après accord du
  porteur.
- **Relais de FasoSoft** (`services/ia`) : CORS pour les mêmes origines
  (`src/cors.js`) ; nouvelle adresse `POST /v1/redirection {v, url}` →
  `{v, statut, location}` (`src/redirection.js`) : une seule demande au
  raccourcisseur, `redirect: manual`, corps jamais lu, destination jamais
  contactée ; seulement les raccourcisseurs de `UrlRules.shorteners` (test
  de concordance), en HTTPS, sans identifiants ni port ; limite à part
  `LIMITE_LIENS` (30 par minute et par adresse IP). Déployé par « Relais
  IA » à la fusion.
- **Appli** : `RelayRedirectTransport` (même relais que l'avis de l'IA,
  `…/v1/redirection`) remplace, sur le web, le transport qui ne pouvait pas
  lire les redirections ; `ShortLinkResolver` garde toute sa logique.
  Confidentialité : ligne propre au web (`privacySentShortWeb`). Photo de
  profil et images de la console permises sur le web (`profilePhoto`).
- **W4b** (plus tard) : notifications Web Push (paire de clés VAPID,
  abonnements, envoi).

## Conséquences
- Gratuit, sans Apple, mises à jour immédiates ; utilisable aussi par ceux
  qui ne veulent pas installer d'APK.
- Moins complet que l'appli Android (pas de partage vers SafeLink sur
  iPhone, pas de raccourcis) : l'écran d'accueil web le dit simplement.
- Tout nouvel écran ou canal propre à Android doit aussi être caché sur le
  web via `PlatformFeatures`.
- Mise en ligne sur l'hébergement de FasoSoft : le workflow « Appli web »
  fournit le site en zip ; le porteur le copie dans
  `projets/safelink/app/` (ou mise en ligne automatique si l'hébergeur
  accepte un envoi par FTP/SFTP, avec des secrets du porteur).
