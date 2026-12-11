# SafeLink Web (installable sur iPhone)

**État au 11/12/2026 : plan écrit, aucun code.** Décisions et raisons :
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
4. **W4 — Relais et notifications** (liens raccourcis : votre accord
   d'abord).
5. **W5 — Mise en ligne** et essai sur votre iPhone.

## Décisions à prendre par le porteur
- **Adresse et hébergement** (avant W5), au choix :
  - sur votre hébergement actuel : `fasosoft.com/projets/safelink/app/`
    (vous copiez le dossier du site à chaque version, ou une mise en ligne
    automatique si l'hébergeur le permet) ;
  - **Cloudflare Pages** (gratuit, même compte que le relais IA), adresse
    du type `safelink.fasosoft.com`, mise en ligne automatique depuis
    GitHub (un jeton Cloudflare en secret GitHub) ;
  - GitHub Pages avec l'adresse `safelink.fasosoft.com` (gratuit).
- **Liens raccourcis** (avant W4) : accepter qu'ils passent par le relais
  de FasoSoft, ou ne pas les suivre sur le web.
- **Clé Google API web** (avant W4) : créer une clé restreinte au domaine
  choisi, en secret `SAFELINK_GOOGLE_API_KEY_WEB`.

## Essayer (dès le lot W1)
Le site sera dans l'artefact du workflow « Appli web ». Sur votre Mac :
décompresser, puis dans le Terminal `python3 -m http.server 8080` dans le
dossier, et ouvrir `http://localhost:8080` dans Safari. Pour l'iPhone, il
faudra l'adresse en HTTPS (lot W5).
