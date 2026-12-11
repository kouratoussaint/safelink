# Confidentialité de SafeLink

Ce texte reprend l'écran « Confidentialité » de l'application
(Paramètres → Confidentialité). Il décrit la version de développement
actuelle. Les règles de la version du Play Store sont en ligne :
<https://fasosoft.com/projets/safelink/confidentialite.html> (lien dans
l'écran Confidentialité).

## Ce qui reste sur votre téléphone

- **Le texte de vos messages** : jamais envoyé, à personne.
- **L'historique**, s'il est activé : chiffré (AES-256-GCM, clé gardée par
  Android), effaçable à tout moment ([ADR 0006](adr/0006-chiffrement-historique.md)).
  Par défaut, il garde aussi ce qui a été vérifié (le lien ou le texte du
  message), pour le revoir ou le vérifier à nouveau ; réglage « Garder ce
  qui a été vérifié » (Paramètres › Mes données) pour ne garder que le
  résultat.
- **Vos réglages**.
- **Les images de la caméra** et la photo choisie pour lire un QR code :
  le code est lu sur le téléphone (zxing-cpp, sans ML Kit,
  [ADR 0003](adr/0003-scanner-qr.md)) ; rien n'est enregistré ni envoyé.
  Le texte lu est vérifié comme un texte partagé, jamais ouvert.
- **Les photos et captures d'écran** que vous faites vérifier (choisies dans
  « Vérifier une photo » ou partagées vers SafeLink) : copiées
  dans un dossier privé, leur texte est lu sur le téléphone (Tesseract,
  sans ML Kit, [ADR 0017](adr/0017-lecture-captures.md)), avec la place de
  chaque mot, puis la copie est effacée. Le texte lu est vérifié comme un
  message collé et le résultat montre la capture, passages suspects
  marqués ; vous pouvez corriger le texte lu. L'image reste en mémoire le
  temps du résultat : elle n'est ni enregistrée ni envoyée
  ([ADR 0027](adr/0027-capture-annotee-partage-historique-applis.md)).
- **Les documents** que vous faites vérifier (PDF, Word, Excel, page web…,
  choisis dans « Vérifier un document » ou partagés vers SafeLink) : lus en
  mémoire sur le téléphone, jamais ouverts, enregistrés ni envoyés
  ([ADR 0030](adr/0030-verification-des-documents.md)). Leur texte et leurs
  liens sont vérifiés comme un message collé (les liens peuvent être
  vérifiés en ligne, comme ceux d'un message).
- **Les fichiers APK** que vous faites vérifier (choisis dans « Vérifier un
  fichier APK » ou partagés vers SafeLink) : copiés dans un dossier privé
  de SafeLink, lus par Android sans être installés, puis effacés aussitôt.
  Ni le fichier, ni son nom, ni son empreinte ne sont envoyés
  ([ADR 0016](adr/0016-verification-apk.md)).
- **La liste de vos applis**, lue seulement quand vous touchez « Vérifier
  mes applis » : d'où vient chaque appli, quels pouvoirs elle a, sa
  version, sa taille et l'empreinte de son certificat de signature. Rien
  n'est envoyé ([ADR 0024](adr/0024-mes-applis.md)). Si l'historique est
  activé, chaque vérification y est enregistrée, chiffrée sur le
  téléphone : applis signalées et changements depuis la précédente ; seul
  le dernier rapport complet est gardé, pour être rouvert et comparé au
  suivant. « Effacer l'historique » efface tout
  ([ADR 0027](adr/0027-capture-annotee-partage-historique-applis.md)).

## Ce qui est envoyé pour vérifier un lien

La vérification en ligne est activée par défaut et se désactive dans les
paramètres ([ADR 0013](adr/0013-en-ligne-par-defaut.md)). Toujours en
HTTPS.

| Destinataire | Ce qu'il reçoit | Pourquoi |
|---|---|---|
| Quad9 et Cloudflare | Le nom du site (`exemple.com`) | Savoir s'il est signalé ([ADR 0010](adr/0010-verification-en-ligne.md)) |
| Registre du domaine | Le nom du site | Savoir depuis quand il existe |
| Google Safe Browsing | Un préfixe de 4 octets de l'empreinte du lien, jamais le lien | Savoir si la page est signalée ([ADR 0011](adr/0011-services-google.md)) |
| Google (PageSpeed Insights) | Le lien, sauf s'il contient un code personnel | Photographier la page sans que le téléphone l'ouvre |
| Service d'un lien raccourci (bit.ly…) | Ce lien | Connaître sa vraie destination, sans l'ouvrir ([ADR 0012](adr/0012-liens-raccourcis.md)) |
| GitHub | Rien sur vous (seulement la demande de fichiers publics : les listes une fois par jour au plus, aussi en arrière-plan si vous activez « Prévenir des nouvelles arnaques », [ADR 0020](adr/0020-notifications-arnaques.md) ; l'annonce des mises à jour à chaque ouverture de l'appli) | Recevoir les listes de marques et d'arnaques signées par le projet ([ADR 0019](adr/0019-donnees-signees.md)) et l'annonce signée des mises à jour ; télécharger une nouvelle version, seulement quand vous le demandez ([ADR 0023](adr/0023-mises-a-jour.md)) |

## Signalements et alertes de la communauté

Si la version en dispose ([ADR 0031](adr/0031-signalements-communaute.md)) :

- **Signaler aux autres utilisateurs**, seulement quand vous le touchez,
  après un résultat risqué : vous choisissez l'élément à envoyer (le lien
  sans ses paramètres, le numéro trouvé dans le message, le nom du
  document, ou un extrait du message dont les chiffres et e-mails sont
  masqués), avec l'avis de SafeLink, un motif et un commentaire
  facultatif. Rien sur vous : ni votre nom, ni votre numéro, ni vos
  contacts. Un identifiant tiré au hasard à l'installation limite le
  nombre de signalements par jour ; le serveur n'en garde qu'une empreinte.
  Destinataire : le serveur de SafeLink chez Supabase (Union européenne).
  L'équipe SafeLink lit le signalement avant toute alerte.
- **Capture jointe à un signalement** (après « Vérifier une photo ») : les
  numéros, codes et adresses e-mail sont floutés sur le téléphone, et vous
  voyez l'image avant l'envoi. Elle est gardée dans un dossier privé que
  seule l'équipe lit ; effacée si le signalement est refusé ; publiée avec
  l'alerte seulement si l'équipe le choisit
  ([ADR 0034](adr/0034-alertes-photo.md)).
- **Je l'ai reçu aussi**, sur une alerte : envoie seulement l'empreinte de
  l'identifiant d'installation (ou votre compte), pour compter une fois
  chaque personne.
- **Ce résultat est faux ?** : envoie à l'équipe le type de vérification,
  l'avis de SafeLink, le nom des sites et les indices trouvés, votre
  commentaire facultatif et la version de l'appli ; jamais le lien
  complet, le texte du message ni un numéro. Sans réseau, un e-mail à
  contact@fasosoft.com est préparé à la place, que vous relisez et envoyez
  vous-même ([ADR 0038](adr/0038-retours-moderation.md)).
- **Recevoir les alertes** (activé par défaut, interrupteur dans les
  Paramètres) : le téléphone s'abonne aux alertes chez Firebase Cloud
  Messaging (Google), qui attribue un identifiant d'installation pour
  remettre les notifications. Aucun message, lien ou résultat de vos
  vérifications n'y est envoyé.

## Compte (facultatif)

SafeLink s'utilise sans compte ([ADR 0032](adr/0032-comptes.md)). Si vous
en créez un, le serveur de SafeLink chez Supabase (Union européenne) garde
votre adresse e-mail, la façon de vous connecter (e-mail ou Google) et le
lien vers vos signalements, pour que vous voyiez leur suite (« Mes
signalements » : les modifier, les archiver, les supprimer). Avec Google,
Google sait que vous vous connectez à SafeLink.

Le profil est facultatif : nom affiché, bio, ville et photo de profil
(recadrée sur le téléphone), visibles seulement de l'équipe SafeLink, qui
peut retirer une photo inadaptée. Vos points et badges sont comptés à
partir de vos signalements validés ; quand un signalement est validé, une
notification « Bravo » vous est envoyée par Firebase Cloud Messaging
([ADR 0035](adr/0035-points-profil.md)). Aucun classement public.

Votre historique, « Mes applis » et vos réglages restent sur le
téléphone. « Supprimer mon compte » (Paramètres, tout en bas) efface le
compte, l'adresse, le profil et la photo ; vos signalements restent, sans
lien avec vous. Vous pouvez aussi demander la suppression par e-mail à
contact@fasosoft.com, depuis l'adresse du compte
(<https://fasosoft.com/projets/safelink/suppression-compte.html>).

## Jamais

- Ni compte obligatoire, ni publicité, ni pistage.
- SafeLink ne lit ni vos SMS ni ce que vous copiez : vous choisissez ce
  que vous lui donnez (coller, partager, sélectionner, ou toucher la tuile
  « SafeLink » ou la bulle pour vérifier le texte copié, lu à ce moment
  seulement, dans le panneau rapide). Un texte copié marqué secret (mot de
  passe, code) n'est jamais lu. Un fichier partagé n'est jamais ouvert,
  sauf un APK, lu sans être installé ni exécuté, et une image, dont le
  texte est lu sur le téléphone.
- **Avis de l'IA** (si la version en dispose et que la vérification en
  ligne est activée ; activé par défaut, mais rien n'est envoyé avant que
  vous ayez lu l'information et répondu « D'accord ») : le lien ou le
  message vérifié est envoyé au relais de SafeLink chez Cloudflare, où le
  modèle Gemma (Google) donne un deuxième avis. Les numéros de téléphone,
  codes, adresses e-mail et valeurs privées des liens sont masqués avant
  l'envoi ; les indices trouvés par SafeLink sont joints. Cloudflare ne
  garde pas le contenu et ne s'en sert pas pour entraîner une IA ; le
  relais n'écrit rien dans ses journaux. L'avis n'est pas enregistré dans
  l'historique. Réglage « Avis de l'IA » pour l'arrêter
  ([ADR 0028](adr/0028-avis-ia.md)).
- Aucune vente ni aucun partage de vos données. Quand vous partagez
  vous-même l'image d'un résultat, elle montre le verdict, les raisons, les
  gestes et ce qui a été vérifié : le lien (valeurs privées de ses
  paramètres masquées), le message, la capture annotée ou l'identifiant de
  l'appli. L'image n'a aucun lien cliquable, et vous pouvez retirer ce qui
  a été vérifié avant de partager (« Montrer ce qui a été vérifié »).
- Rien n'est signalé à votre place. « Signaler l'arnaque » ouvre, après
  confirmation, la page officielle de Google ou d'Alerte-BCLCC dans votre
  navigateur, avec l'adresse du lien sans ses paramètres : c'est vous qui
  envoyez. « Écrire à la BCLCC » prépare un e-mail à
  cybercrime@securite.gov.bf, avec le lien sans ses paramètres et les
  indices relevés, que vous complétez (message reçu, expéditeur) et
  envoyez vous-même depuis votre appli d'e-mail. « Signaler un
  problème » prépare un e-mail avec seulement les versions de SafeLink et
  d'Android ([ADR 0018](adr/0018-signalement.md)), et la dernière erreur de
  SafeLink si elle date de moins de 7 jours.
- Rapport d'erreur : si SafeLink s'arrête ou rencontre une erreur, le
  détail technique (type de l'erreur, message masqué, noms du code, écran
  ouvert sans identifiant) reste sur le téléphone. Au lancement suivant,
  SafeLink propose de l'envoyer par e-mail : vous voyez le rapport complet,
  et rien ne part si vous touchez « Non merci ». Aucun outil de suivi des
  pannes, jamais vos messages, liens, photos ni votre historique.

## Autorisations Android

- Internet, pour la vérification en ligne.
- La **caméra**, demandée seulement à l'ouverture du scanner de QR code.
  Refusée, vous pouvez choisir une photo à la place : le sélecteur de
  photos d'Android ne donne à SafeLink que la photo choisie, sans
  autorisation de stockage.
- Seulement si vous activez la **bulle flottante** (Paramètres ›
  Raccourcis, désactivée par défaut) : « Afficher par-dessus d'autres
  applis », que vous accordez vous-même dans les réglages d'Android, et un
  service au premier plan qui la garde affichée (notification « Bulle
  SafeLink active »). La bulle ne lit ni votre écran ni ce que vous
  copiez : la toucher ouvre le panneau rapide, qui lit alors le texte
  copié, comme la tuile du volet. Elle disparaît après quelques secondes.
  Jusqu'à Android 9, Android prévient la bulle qu'un texte vient d'être
  copié, pour qu'elle réapparaisse ; elle ne voit que le type du contenu
  (texte ou image), jamais le texte. À partir d'Android 10, Android ne
  prévient plus d'une copie : la notification de la bulle la remplace,
  et sur Android 13 et suivants SafeLink demande l'autorisation des
  notifications pour qu'elle soit visible (refus possible : la tuile du
  volet fait la même chose). Indisponible sur Android Go.
- **Installer des applis inconnues** (`REQUEST_INSTALL_PACKAGES`) :
  seulement pour confier à Android une mise à jour de SafeLink que vous
  avez demandée, téléchargée depuis la publication du projet et vérifiée
  (signature de l'annonce, empreinte, même certificat que votre SafeLink).
  Android vous demande confirmation, et, la première fois, d'autoriser
  SafeLink dans ses réglages ([ADR 0023](adr/0023-mises-a-jour.md)).
  **Absente de la version du Play Store**, qui est mise à jour par le Play
  Store : ni cette autorisation, ni l'annonce des mises à jour
  ([ADR 0025](adr/0025-version-play-store.md)).
- **Recevoir les notifications de Firebase**
  (`com.google.android.c2dm.permission.RECEIVE`, accordée à
  l'installation) : remettre les alertes de la communauté.
- **Voir les applis installées** (`QUERY_ALL_PACKAGES`, accordée à
  l'installation, sans question) : utilisée seulement par « Vérifier mes
  applis », à votre demande ([ADR 0024](adr/0024-mes-applis.md)).
- Recevoir un texte partagé ou sélectionné, la tuile du volet et la
  vérification d'un fichier APK ou d'une capture d'écran ne demandent
  aucune autorisation : les sélecteurs de fichiers et de photos d'Android
  ne donnent à SafeLink que le fichier choisi.

## Code source

Public et libre (GPL-3.0-or-later) : <https://github.com/kouratoussaint/safelink>.
