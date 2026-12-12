# SafeLink Web (installable sur iPhone)

> **Développement arrêté le 12/12/2026** : l'iPhone passe par l'appli
> native (ADR 0041, `docs/IOS.md`). Le site en ligne (`d02d250`) reste tel
> quel. Ce document décrit ce qui a été fait.

**État au 11/12/2026 : lots W1 (socle), W2 (installable) et W3 (photo, QR
code, documents) livrés.** En ligne à
https://fasosoft.com/projets/safelink/app/ : révision `d02d250` (W1 à W3,
avec la clé Google web), publiée le 11/12/2026 avec l'accord du porteur ;
photo et QR code lus depuis le site en ligne (vérifié). Pas encore de fonctions du serveur (W4). Décisions et raisons :
ADR 0042 (`docs/adr/0042-safelink-web.md`). L'appli iPhone native
(ADR 0041, `docs/IOS.md`) attend une éventuelle adhésion à Apple.

## L'idée en une phrase
SafeLink ouvert dans Safari, puis ajouté à l'écran d'accueil : une icône,
le plein écran, sans App Store ni compte Apple.

## Ce que l'utilisateur d'iPhone pourra faire
- Coller un lien ou un message et voir le verdict, l'écouter.
- Scanner un QR code, vérifier une photo ou un document.
- Lire les Alertes, les conseils, faire le quiz, avoir un compte (e-mail).
- Recevoir les alertes en notification (iOS 16.4 et plus, SafeLink ajouté
  à l'écran d'accueil).

Il ne pourra pas : partager vers SafeLink depuis une autre appli (il faut
copier-coller), vérifier des APK ou ses applis, utiliser la bulle, la tuile
ou un widget, se connecter avec Google.

## Les lots
1. **W1 — Socle** : SafeLink tourne dans le navigateur ; workflow « Appli
   web » qui produit le site en zip à chaque PR.
2. **W2 — Installable** : icône, plein écran, ouverture sans connexion,
   écran « Installer sur l'iPhone », voix.
3. **W3 — Photo, QR, documents.**
4. **W4 — Relais et notifications** (liens raccourcis vérifiés par
   FasoSoft).
5. **W5 — Mise en ligne** et essai sur votre iPhone.

## Décisions du porteur (11/12/2026)
- **Adresse** : `https://fasosoft.com/projets/safelink/app/`, sur
  l'hébergement de FasoSoft. À chaque version, le site arrive en zip
  (workflow « Appli web ») : le copier dans le dossier
  `projets/safelink/app/` du site. Si l'hébergeur accepte FTP ou SFTP, la
  copie pourra devenir automatique (identifiants en secrets GitHub, à
  créer par vous).
- **Liens raccourcis** : vérifiés par le relais de FasoSoft. Le relais
  demande au raccourcisseur où mène le lien, sans jamais ouvrir la
  destination, et ne garde rien. La page de confidentialité le dira.
- **Clé Google API web** : **créée par le porteur le 11/12/2026** (secret
  `SAFELINK_GOOGLE_API_KEY_WEB`), Safe Browsing et photo des pages vérifiés
  sur le site en ligne. Pour la refaire :
  1. Google Cloud (même projet que la clé Android) › API et services ›
     Identifiants › Créer des identifiants › Clé API, nommée « SafeLink
     Web ».
  2. Restrictions d'application : **Sites web**, ajouter
     `https://fasosoft.com/*` et `https://www.fasosoft.com/*`. Pas le
     chemin du site : le navigateur n'envoie à Google que l'origine
     (`https://fasosoft.com/`), une restriction sur le chemin ferait tout
     refuser.
  3. Restrictions d'API : **Safe Browsing API** et **PageSpeed Insights
     API** seulement.
  4. Dans GitHub › Settings › Secrets and variables › Actions : nouveau
     secret `SAFELINK_GOOGLE_API_KEY_WEB` avec la clé. Ne la collez jamais
     dans une conversation.

## Lot W2 (11/12/2026)
- À chaque ouverture, tant que SafeLink n'est pas installé :
  - **iPhone, Safari** : guide « Mettez SafeLink sur votre écran
    d'accueil » (Partager › « Sur l'écran d'accueil » › « Ajouter ») ;
  - **iPhone, autre navigateur** (Chrome, Facebook…) : « Ouvrez SafeLink
    dans Safari » et « Copier l'adresse » ;
  - **Android** : « SafeLink existe en appli Android » › Play Store.
  Le guide se rouvre depuis les Paramètres.
- Voix enregistrées et sons des résultats lus dans le navigateur (copies
  `.m4a` : après tout changement des voix ou des sons, relancer
  `python3 tools/web/sons_web.py`).
- Partage du résultat en image (menu de partage du téléphone).

## Lot W3 (11/12/2026)
- **Vérifier une photo** : la photo choisie est lue dans la page par
  tesseract.js, avec le même modèle français que l'appli Android ; même
  résultat, passages suspects marqués sur l'image. Rien n'est envoyé.
- **Scanner un QR code** : « Prendre une photo » (appareil photo du
  téléphone) ou « Choisir une photo » ; le QR code est lu dans la page par
  zxing-cpp, le même lecteur que l'appli Android. Le lien est vérifié,
  jamais ouvert.
- **Vérifier un document** : PDF, Word, Excel, PowerPoint, LibreOffice,
  RTF, page web, texte, zip ; lu sans être ouvert, comme sur Android.
- Poids : les bibliothèques ne sont chargées qu'à la première photo
  (environ 2 Mo pour le texte, 0,4 Mo pour le QR code, compressés), puis
  gardées par le navigateur.

## Ce qui marche déjà dans le navigateur (lot W1)
- Coller un lien ou un message, verdict, « Écouter » (voix du navigateur).
- Vérification en ligne : Quad9, Cloudflare, âge du site, Safe Browsing et
  photo des pages (avec la clé web).
- Historique (gardé dans le navigateur, chiffré), conseils, quiz, Alertes,
  connexion par e-mail.
- **Lot W4a déployé sur le serveur le 11/12/2026** (visible sur le site à sa prochaine publication) : signaler une
  arnaque, « Je l'ai reçu aussi », « Ce résultat est faux ? », Mon compte,
  la console, l'Audit approfondi, la destination des liens raccourcis
  (demandée par le relais de FasoSoft, qui ne l'ouvre pas et ne garde
  rien), photo de profil. Ensuite W4b : notifications.

## Essayer sur votre Mac
À chaque version, la pré-version GitHub `dev-<révision>` contient
`SafeLink-<version>-dev-<révision>-web.zip`. Dans le Terminal du Mac :
```
mkdir -p essai/projets/safelink && cd essai/projets/safelink
unzip ~/Downloads/SafeLink-*-web.zip
cd ../.. && python3 -m http.server 8080
```
puis ouvrir `http://localhost:8080/projets/safelink/app/` dans Safari.
Pour l'iPhone, il faudra l'adresse en HTTPS (lot W5).

## Mettre en ligne
**Toujours avec l'accord du porteur, demandé à chaque fois** (consigne du
11/12/2026) : quand une version est prête, Claude demande « Voulez-vous
que je publie la révision … ? » et n'agit qu'après un « oui ».

- Workflow **« Publier le site »** (`web-publish.yml`), lancé à la main
  (GitHub › Actions › Publier le site › Run workflow, ou par Claude après
  accord). Il prend le zip déjà compilé et essayé de la révision choisie
  (par défaut la dernière de `main`), vérifie son empreinte, l'envoie par
  FTP (`tools/web/publier.py` : chiffré si le serveur le propose, fichiers
  d'entrée remplacés en dernier, anciens fichiers supprimés ensuite), puis
  vérifie que la page en ligne est bien la nouvelle.
- Compte FTP du porteur limité au dossier `public_html/projets/safelink/app`
  (secrets `SAFELINK_FTP_HOST`, `SAFELINK_FTP_USER`,
  `SAFELINK_FTP_PASSWORD`, en place depuis le 11/12/2026).
- Le `.htaccess` (compression, type `wasm`, cache) fait partie du site
  (`app/web/.htaccess`) et part avec chaque version.
- À la main, sans GitHub : copier le dossier `app` du zip dans
  `projets/safelink/` (voir la conversation du 11/12/2026).
