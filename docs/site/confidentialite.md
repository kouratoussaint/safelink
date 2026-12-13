---
pagetitle: SafeLink — Règles de confidentialité
lang: fr
---

# Règles de confidentialité de SafeLink

*Version de l'application : 0.3.0 (Google Play). Mise à jour : 13 décembre 2026.*

SafeLink est une application gratuite de FasoSoft (contact :
[contact@fasosoft.com](mailto:contact@fasosoft.com)) qui aide à vérifier
les liens, messages, captures d'écran, documents, QR codes, fichiers APK et
applications installées. **Pas de compte obligatoire, pas de publicité,
pas de pistage.** SafeLink donne un deuxième avis, pas une garantie.

## Ce qui reste sur votre téléphone

- **Le texte de vos messages**, sauf pour l'audit approfondi par l'IA (voir
  plus bas).
- **L'historique**, si vous l'activez : chiffré sur le téléphone,
  effaçable à tout moment. Par défaut, il garde aussi ce qui a été vérifié
  (le lien ou le texte du message), pour le revoir ; réglage « Garder ce
  qui a été vérifié » pour ne garder que le résultat.
- **Vos réglages.**
- **Les images de la caméra** et la photo choisie pour lire un QR code :
  le code est lu sur le téléphone ; rien n'est enregistré ni envoyé.
- **Les photos et captures d'écran** que vous faites vérifier : leur texte
  est lu sur le téléphone, puis la copie est effacée.
- **Les documents** que vous faites vérifier (PDF, Word, Excel, page
  web…) : lus en mémoire sur le téléphone, jamais ouverts ni gardés.
- **Les fichiers APK** que vous faites vérifier : lus par Android sans
  être installés, puis effacés. Ni le fichier, ni son nom, ni son
  empreinte ne sont envoyés.
- **La liste de vos applications**, lue seulement quand vous touchez
  « Vérifier mes applis » : jamais envoyée.

## Ce qui est envoyé pour vérifier un lien

La vérification en ligne est activée par défaut et se désactive dans les
paramètres. Toujours de façon chiffrée (HTTPS).

| Destinataire | Ce qu'il reçoit | Pourquoi |
|---|---|---|
| Quad9 et Cloudflare | Le nom du site (`exemple.com`) | Savoir s'il est signalé |
| Registre du domaine | Le nom du site | Savoir depuis quand il existe |
| Google Safe Browsing | Un morceau de l'empreinte du lien, jamais le lien | Savoir si la page est signalée |
| Google (PageSpeed Insights) | Le lien, sauf s'il contient un code personnel | Photographier la page sans que le téléphone l'ouvre |
| Service d'un lien raccourci (bit.ly…) | Ce lien | Connaître sa vraie destination, sans l'ouvrir |
| GitHub | Rien sur vous | Télécharger les listes de marques et d'arnaques, signées par le projet |

## Audit approfondi par l'IA

Activé par défaut avec la vérification en ligne, mais rien n'est envoyé
avant que vous ayez lu l'information et répondu « D'accord ». Le lien ou
le message vérifié est envoyé au relais de SafeLink chez Cloudflare, qui
donne un deuxième avis. Les numéros de téléphone, codes, adresses e-mail
et valeurs privées des liens sont masqués avant l'envoi. Cloudflare ne
garde pas le contenu et ne s'en sert pas pour entraîner une IA. L'avis
n'est pas enregistré dans l'historique. Un réglage permet de l'arrêter.

## Signalements et alertes de la communauté

Serveur de SafeLink chez Supabase (Union européenne).

- **Signaler aux autres utilisateurs**, seulement quand vous le touchez :
  vous choisissez l'élément à envoyer (le lien sans ses paramètres, le
  numéro trouvé, le nom du document ou un extrait du message aux chiffres
  et e-mails masqués), avec l'avis de SafeLink, un motif et un commentaire
  facultatif. Ni votre nom, ni votre numéro, ni vos contacts. Un
  identifiant tiré au hasard à l'installation limite le nombre de
  signalements par jour ; le serveur n'en garde qu'une empreinte. L'équipe
  SafeLink lit chaque signalement avant toute alerte.
- **Capture jointe à un signalement** : numéros, codes et adresses e-mail
  floutés sur le téléphone, image montrée avant l'envoi. Gardée dans un
  dossier privé que seule l'équipe lit ; effacée si le signalement est
  refusé ; publiée avec l'alerte seulement si l'équipe le choisit.
- **« Je l'ai reçu aussi »**, sur une alerte : seulement l'empreinte de
  l'identifiant d'installation (ou votre compte), pour compter chaque
  personne une fois.
- **« Ce résultat est faux ? »** : le type de vérification, l'avis de
  SafeLink, le nom des sites et les indices trouvés, votre commentaire
  facultatif et la version de l'application ; jamais le lien complet, le
  texte du message ni un numéro.
- **Recevoir les alertes** (désactivable dans les paramètres) : le
  téléphone s'abonne aux alertes chez Firebase Cloud Messaging (Google),
  qui attribue un identifiant d'installation pour remettre les
  notifications. Aucun message, lien ou résultat de vos vérifications n'y
  est envoyé.

## Compte (facultatif)

SafeLink s'utilise sans compte. Si vous en créez un (adresse e-mail ou
compte Google), le serveur de SafeLink chez Supabase (Union européenne)
garde votre adresse e-mail, la façon de vous connecter et le lien vers vos
signalements, pour que vous voyiez leur suite et puissiez les modifier,
les archiver ou les supprimer. Avec Google, Google sait que vous vous
connectez à SafeLink.

Le profil est facultatif : nom affiché, bio, ville et photo de profil,
visibles seulement de l'équipe SafeLink, qui peut retirer une photo
inadaptée. Vos points et badges sont comptés à partir de vos signalements
validés ; une notification « Bravo » vous est alors envoyée. Aucun
classement public.

**Supprimer votre compte** : dans l'application (Paramètres, tout en bas :
« Supprimer mon compte »), ou par e-mail
([page dédiée](https://fasosoft.com/projets/safelink/suppression-compte.html)).
Le compte, l'adresse, le profil et la photo sont effacés ; vos
signalements restent, sans lien avec vous.

## Jamais

- Ni compte obligatoire, ni publicité, ni pistage.
- SafeLink ne lit ni vos SMS ni ce que vous copiez : seulement ce que vous
  lui donnez (coller, partager, sélectionner, ou toucher la tuile, la
  bulle ou « Vérifier le lien copié » pour vérifier le texte copié, lu à
  ce moment seulement). À l'ouverture, SafeLink regarde seulement si ce
  qui est copié est un lien, sans le lire, pour proposer de le vérifier.
- Aucune vente ni aucun partage de vos données.
- Rien n'est signalé à votre place aux autorités : « Signaler l'arnaque »
  ouvre la page officielle dans votre navigateur, et « Écrire à la
  BCLCC » prépare un e-mail que vous envoyez vous-même.
- **Rapport d'erreur** : si SafeLink s'arrête ou rencontre une erreur, le
  détail technique (type de l'erreur, message masqué, écran ouvert) reste
  sur le téléphone. Au lancement suivant, SafeLink propose de vous
  l'envoyer par e-mail : vous voyez le rapport entier, et rien ne part si
  vous touchez « Non merci ». Jamais vos messages, liens, photos ni votre
  historique, et aucun outil de suivi des pannes.

## Autorisations Android

- **Internet**, pour la vérification en ligne.
- **Caméra**, demandée seulement à l'ouverture du scanner de QR code.
- **Notifications**, pour les alertes de la communauté et la bulle.
- **Afficher par-dessus d'autres applis** et **service au premier plan**,
  seulement si vous activez la bulle flottante (désactivée par défaut).
  La bulle ne lit ni votre écran ni ce que vous copiez.
- **Voir les applications installées**, utilisée seulement par « Vérifier
  mes applis », à votre demande.

## Conservation

Les signalements et alertes sont gardés tant qu'ils sont utiles à la
protection des utilisateurs ; les captures des signalements refusés sont
effacées. Un compte est gardé jusqu'à sa suppression.

## Code source

Public et libre (GPL-3.0-or-later) :
<https://github.com/kouratoussaint/safelink>.

## Contact

FasoSoft — [contact@fasosoft.com](mailto:contact@fasosoft.com)

[Accueil](index.html) · [Conditions d'utilisation](conditions.html) · [Supprimer votre compte](suppression-compte.html)
