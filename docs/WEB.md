# SafeLink Web (installable sur iPhone)

**État au 11/12/2026 : lot W1 (socle) livré.** SafeLink tourne dans un
navigateur ; pas encore installable proprement (W2) ni en ligne (W5). Décisions et raisons :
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
- **Clé Google API web** : à créer par vous (avant le lot W4) :
  1. Google Cloud › API et services › Identifiants › Créer des
     identifiants › Clé API.
  2. Restrictions d'application : **Sites web (référents HTTP)**, ajouter
     `https://fasosoft.com/projets/safelink/app/*`.
  3. Restrictions d'API : **Safe Browsing API** et **PageSpeed Insights
     API** seulement.
  4. Dans GitHub › Settings › Secrets and variables › Actions : nouveau
     secret `SAFELINK_GOOGLE_API_KEY_WEB` avec la clé. Ne la collez jamais
     dans une conversation.

## Ce qui marche déjà dans le navigateur (lot W1)
- Coller un lien ou un message, verdict, « Écouter » (voix du navigateur).
- Vérification en ligne : Quad9, Cloudflare, âge du site, Safe Browsing et
  photo des pages (avec la clé web).
- Historique (gardé dans le navigateur, chiffré), conseils, quiz, Alertes,
  connexion par e-mail.
- **Pas encore** (lot W4, réglages du serveur) : signaler une arnaque,
  « Je l'ai reçu aussi », « Ce résultat est faux ? », la console, l'Audit
  approfondi, la destination des liens raccourcis.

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

## Mettre en ligne (lot W5)
Copier le dossier `app` du zip dans `projets/safelink/` du site de
FasoSoft (il remplace l'ancien). L'hébergement doit servir les fichiers
compressés (gzip ou brotli) et ne pas garder en cache `index.html`,
`flutter_bootstrap.js` et `flutter_service_worker.js`.
