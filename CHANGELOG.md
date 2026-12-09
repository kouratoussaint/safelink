# Journal des modifications

Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).
Versions : [gestion sémantique](https://semver.org/lang/fr/), tags
`vMAJEUR.MINEUR.CORRECTIF`.

## [Non publié]

### Ajouté — DA « Lumière — Console », lot 4 : photos de profil

- Console : photos de profil des comptes (liste, fiche, journal, examens
  par membre) ; fiche d'un compte avec points, niveau et badges, « Voir la
  photo » et « Retirer la photo ».
- Serveur : fonction `admin_rewards` (points d'un compte, pour l'équipe).

### Modifié — DA « Lumière — Console », lot 3 : écrans de la console

- Console refaite : onglets en cartes, résumé en tuiles « bento »,
  signalements en lignes à vignette avec examen en plein écran, alertes
  avec menu d'actions, comptes en équipe / communauté avec fiche, journal
  filtrable avec l'auteur de chaque action.

### Modifié — DA « Lumière — Console », lot 2 : onglet Alertes

- Onglet Alertes refait (piste C) : mise en garde, recherche, filtres
  Toutes / Messages / Captures avec compteurs, alertes groupées par jour
  avec vignette carrée à gauche entourée de la couleur de la gravité,
  invitation « Vous avez reçu une arnaque ? ».

### Modifié — DA « Lumière — Console », lot 1 : jetons et composants

- Couleurs, ombres et sélecteurs segmentés de la charte validée le
  08/12/2026 appliqués au thème clair de toute l'appli ; composants de la
  charte (tuile, bloc groupé, ligne d'alerte, pastille de gravité, avatar,
  onglets de la console, filtres, boutons, graphiques). ADR 0040.

### Ajouté — Marques, conseils et quiz depuis la console (étape 4c)

- Console, onglet « Contenus » : fiches de conseils et questions du quiz
  (équipe), marques et applis officielles avec empreintes de signature
  (administrateurs, source datée obligatoire). ADR 0039.
- Appli : ces ajouts complètent les marques utilisées par l'analyse et
  « Mes applis », les fiches des Conseils et la question de la semaine ;
  gardés pour le hors ligne.
- Serveur : migration `marques_conseils_quiz`, fonction `admin`.

### Ajouté — Retours, modération, alertes dans l'analyse (étape 4b)

- « Ce résultat est faux ? » : le retour part directement à l'équipe
  (ce qui part est montré, « s'inquiète pour rien » / « n'a pas vu le
  danger », commentaire masqué) ; l'e-mail reste possible. ADR 0038.
- Console, onglet « Modération » : retours à traiter / traités, photos de
  profil à retirer (modérateurs compris).
- Résultats : carte « Signalé par la communauté » quand un lien ou un
  numéro correspond à une alerte publiée ; elle ouvre la fiche de l'alerte.
- Serveur : migration `retours_moderation`, fonctions `retour` et `admin`.

### Ajouté — Contenus gérés depuis la console (étape 4a)

- Onglet « Contenus » : arnaques du moment publiées tout de suite sur tous
  les téléphones (fusionnées avec le fichier signé), annonces avec date de
  fin, réglages à distance (maintenance, version minimale, signalements,
  captures, audit approfondi). ADR 0037.
- Accueil : bandeaux « Maintenance en cours », « Mise à jour nécessaire »
  et annonces (à fermer).
- Alertes : épingler en tête, date de fin (1, 7 ou 30 jours).
- Serveur : migration `gestion_contenus` (`scam_alerts`, `announcements`,
  `app_settings`, `alerts.pinned` / `expires_at`), fonction `admin`.

### Ajouté — Console modernisée et modérateurs

- Console : en-tête illustré (photo, salutation, rôle, signalements en
  attente, « Examiner »), onglets à icônes, tuiles colorées avec
  évolution par rapport à la période précédente.
- Statistiques : par opérateur ou service visé (Orange, Moov, Wave, Coris,
  Telecel, LONAB, WhatsApp et Facebook), par jour de la semaine, par heure,
  alertes les plus reçues, examens par membre de l'équipe.
- Export CSV des signalements et des statistiques.
- Rôle « modérateur » : signalements et alertes, sans les comptes ni le
  journal ; « Console de modération ». ADR 0036.
- Serveur : migration `console_moderateurs` (`is_staff`,
  `report_operator`, `admin_stats` détaillée, `admin_users` avec le rôle),
  fonction `admin` (rôles).

### Ajouté — Profil, photo, points et badges

- Photo de profil (Android) : choisie dans la galerie, recadrée en carré
  et réencodée sur le téléphone (sans lieu ni date de prise de vue),
  visible par la personne et l'équipe SafeLink seulement.
- Points : +10 par signalement confirmé, +5 au premier à signaler, +2 par
  « Je l'ai reçu aussi » ; niveaux Vigilant, Sentinelle, Gardien,
  Protecteur, Bouclier du Faso ; progression et encouragement ; sept
  badges. ADR 0035.
- « Bravo ! » à l'ouverture du profil quand des points sont arrivés, et
  notification « Bravo » quand l'équipe confirme un signalement.
- Paramètres : niveau et points sous le nom du compte.
- Serveur : migration `profils_points` (`profiles`, dossier `avatars`,
  `my_rewards`), `compte` (photo) et `admin` (« Bravo ») mis à jour.

### Ajouté — Alertes « photo » (captures floutées)

- Après la vérification d'une capture d'écran, « Signaler » propose
  d'abord la capture elle-même : numéros, codes et adresses e-mail sont
  recouverts d'un voile flou sur le téléphone, les montants restent
  lisibles ; l'image est montrée avant l'envoi. ADR 0034.
- Console : la capture accompagne le signalement ; « Publier aussi la
  capture » (décochable) à la validation ; capture effacée si le
  signalement est refusé.
- Alertes : type « Photo » avec la capture en vignette et en grand dans la
  fiche ; filtre « Captures ».
- Serveur : migration `alertes_photo` (type `photo`, `image_path`,
  dossiers `signalements` privé et `alertes` public), `signaler` et
  `admin` mis à jour.

### Ajouté — Alertes présentées telles qu'elles ont été analysées

- Onglet « Alertes » en cartes compactes : niveau (Danger, Attention),
  type, ancienneté, titre et l'élément tel qu'il a été reçu — un lien
  neutralisé (site et chemin), un message en bulle de discussion, une
  appli avec ses initiales, un numéro en grand — et « Signalé par
  N personnes ». Filtres par type.
- Toucher une alerte ouvre sa fiche : l'élément en entier (numéros masqués),
  la lecture phrase par phrase et « Pourquoi c'est une arnaque » avec les
  mots des résultats de SafeLink (analyse refaite sur le téléphone), « Ce
  qu'il faut faire », « Je l'ai reçu aussi » (une fois par téléphone) et
  « Prévenir un proche ».
- Serveur : migration `alertes_riches` (extrait, indices, nombre de
  signalements et de confirmations), fonction `confirmer`.

### Modifié — Paramètres et compte

- Ordre : Mon compte, Console d'administration (administrateurs, avec le
  nombre de signalements à examiner), Mes données, Vérifications, Voix et
  affichage, Notifications, Raccourcis ; puis Aide et informations,
  Partager SafeLink ; enfin « Supprimer mon compte » et « Se déconnecter »,
  affichés seulement avec un compte connecté.
- « Faire connaître SafeLink » devient « Partager SafeLink ».
- « Sélection de texte » retirée des Raccourcis.
- Création de compte et nouveau mot de passe : à saisir deux fois.

### Ajouté — Console d'administration

- Tableau de bord (7, 30 ou 90 jours) : chiffres clés, graphiques par jour,
  répartitions par type, motif et avis, éléments les plus signalés.
- Signalements : filtres, recherche, doublons comptés, note interne,
  validation, refus (aussi en lot), réouverture.
- Alertes : nouvelle alerte écrite à la main, modification, renvoi de la
  notification, retrait, republication.
- Comptes : rôle d'administrateur, blocage, suppression.
- Journal des actions des administrateurs. ADR 0033.

### Ajouté — Comptes (facultatifs)

- « Mon compte » en tête des Paramètres : créer un compte (e-mail et mot de
  passe, code de confirmation reçu par e-mail) ou « Continuer avec
  Google » ; mot de passe oublié ; nom modifiable ; « Mes signalements »
  avec leur état ; déconnexion ; suppression du compte. SafeLink reste
  utilisable sans compte. ADR 0032.
- La console d'administration s'ouvre depuis « Mon compte » d'un compte
  administrateur (plus de formulaire de connexion à part).

### Modifié — Navigation et Paramètres

- Nouvel onglet « Alertes » dans la barre du bas (cinq onglets) : les
  alertes de la communauté y sont toujours à portée de main ; Retour revient
  à l'onglet précédent.
- Paramètres réorganisés : un court menu de rubriques (Vérifications, Voix
  et affichage, Notifications, Raccourcis, Mes données, Aide et
  informations), chacune sur son écran. La carte « État de SafeLink » est
  retirée (les mêmes réglages sont dans « Vérifications ») ; une mise à jour
  prête s'affiche en bandeau en tête.

### Ajouté — Signalements et alertes de la communauté

- Après un résultat risqué, « Signaler aux autres utilisateurs » : on
  choisit l'élément (lien, numéro, document ou extrait masqué), un motif et
  un commentaire facultatif. Rien sur l'utilisateur n'est envoyé ; 10
  signalements par jour au plus.
- L'équipe SafeLink valide ou refuse chaque signalement dans l'« Espace
  administrateur » (Paramètres) ; une alerte validée est publiée dans
  « Alertes de la communauté » et peut être envoyée en notification à tous
  (Firebase). Notifications activées par défaut, coupables dans les
  Paramètres. Serveur Supabase (`supabase/`), ADR 0031. Rien n'apparaît
  tant que le serveur n'est pas configuré.

### Modifié — « Faire connaître SafeLink » en image

- L'invitation part maintenant en image (style clair validé par le porteur),
  au choix carrée pour une discussion (1080 × 1080) ou verticale pour un
  Statut WhatsApp (1080 × 1920), avec un court message et le lien du Play
  Store en légende. Aperçu exact avant l'envoi.

### Ajouté — Vérifier un document

- Nouvelle tuile « Vérifier un document » et partage vers SafeLink : PDF,
  Word, Excel, PowerPoint, LibreOffice, RTF, pages web, texte, archives. Le
  document est lu sans être ouvert : vrai type (appli ou programme déguisé
  en PDF, double extension), macros, JavaScript, lancement de programme,
  modèle chargé depuis Internet, fausse page de connexion, liens cachés
  derrière des mots ; son texte est vérifié phrase par phrase. ADR 0030,
  `docs/DOCUMENT_RULES.md`.

### Modifié — Accueil

- « Vérifier mes applis » mis en avant (carte large en tête des
  fonctions) ; « Vérifier sans ouvrir SafeLink » devient une astuce sous les
  tuiles ; « Vérifier une capture d'écran » devient « Vérifier une photo ».

### Ajouté — Lecture phrase par phrase et faux proche

- Le moteur lit chaque phrase qui pose problème et dit ce qu'elle fait, en
  tenant compte de tout le message : « Ici, une personne qui dit être un
  proche, avec un autre numéro, vous demande de l'argent… ». Section
  « Phrase par phrase » sous le verdict ; sur une capture, la phrase entière
  est encadrée, avec son sens en légende.
- Nouvelle famille d'indices « faux proche » : changement de numéro ou
  téléphone emprunté, récit d'une difficulté, demandes d'argent familières
  (« aide-moi avec 15 000 F », « fais un dépôt sur ce numéro ») ; un bien
  « vendu aux enchères » faute de paiement compte comme une menace.
  Règles `message-1.4.0`, dictionnaires `fr-1.2.0` et `en-1.2.0`.

### Modifié — Verdict clair sous le mot d'alerte

- Le résultat montre toujours un verdict clair sous « Attention ! » ou
  « Danger ! » (par exemple « Ce message cache peut-être un piège. »),
  aussi en mode expert ; « Synthèse : … » et « Niveau le plus sévère entre
  le texte et ses liens… » ne s'affichent plus en tête. En mode expert, le
  libellé technique suit en petit.

### Corrigé — « Relancer l'audit » et fenêtre Mac

- « Relancer l'audit » : l'attente se voit (« Nouvel audit en cours… »),
  l'heure de l'avis est affichée (« Nouvel audit fait à 15 h 32 ») et le
  relais refait un examen indépendant (`relance`, température 0,7).
  Avant, l'ancien avis restait affiché pendant la nouvelle demande et la
  réponse était presque identique : rien ne semblait se passer.
- Mac : fenêtre plus grande au premier lancement, plein écran possible,
  textes agrandis de 12 %, contenu jusqu'à 860 points.

### Ajouté — Version Mac (ADR 0029, docs/MACOS.md)

- SafeLink pour Mac (Apple Silicon et Intel, macOS 12+) : vérifier un lien
  ou un message, une capture d'écran ou une image (texte lu par Vision sur
  le Mac, QR codes), historique, conseils, arnaques du moment, quiz, voix.
- Fonctions d'Android cachées sur Mac (caméra, APK, « Mes applis »,
  raccourcis, notifications, mise à jour intégrée).
- Workflow « Appli macOS » : DMG (SafeLink à glisser dans Applications)
  et zip ajoutés à chaque pré-version de développement. Pas encore signé par Apple : première ouverture par
  « Ouvrir quand même ».

### Modifié — Voix (05/12/2026)

- Lecture à voix haute plus naturelle : SafeLink prend la meilleure voix
  française du téléphone (« Services vocaux Google » s'il est installé), un
  peu moins lente ; choix de la voix dans les Paramètres, et invitation à
  installer Services vocaux Google si le téléphone n'a pas de voix
  naturelle.
- Voix naturelle de SafeLink : les phrases habituelles (verdict, indices,
  conseils, quiz) sont lues par une voix enregistrée, même sans Internet ;
  le reste par la voix du téléphone. Réglage pour la couper.

### Ajouté — Quiz (05/12/2026)

- « Question de la semaine » dans les Conseils : une situation à juger
  (arnaque ou pas), la réponse expliquée, le score gardé sur le téléphone.

### Modifié — Paramètres (05/12/2026)

- Paramètres réorganisés : état de SafeLink en tête, puis Vérifications,
  Voix et affichage, Alertes, Raccourcis, Mes données, Aide et
  informations. Les réglages qui dépendent de la vérification en ligne sont
  grisés et expliqués au lieu de disparaître ; « Mode expert » devient
  « Explications détaillées ».
- Durée de conservation de l'historique : 1 mois, 6 mois ou toujours.
- Pastille sur l'onglet Paramètres quand une nouvelle version attend.
- Rappel mensuel « Vérifier mes applis », en option : une notification
  tous les 30 jours ouvre « Mes applis ».

### Ajouté — Proches et bilan (05/12/2026)

- « Faire connaître SafeLink » : envoyer à un proche un court message avec
  le lien du Play Store (Paramètres, Conseils).
- Bilan du mois : vérifications faites et arnaques repérées, en tête de
  l'historique et sur l'accueil ; des nombres seulement, gardés sur le
  téléphone.

### Ajouté — SafeLink reconnu (05/12/2026)

- L'APK de SafeLink signé par FasoSoft affiche « Appli officielle
  SafeLink : signature vérifiée », en vert ; une copie qui porte son
  identifiant ou son nom sans cette signature est signalée comme
  dangereuse, dans les fichiers APK comme dans « Mes applis ».

### Modifié — Audit approfondi

- L'audit approfondi explique aussi les fichiers APK et les applis de
  « Mes applis » (nom, origine et autorisations envoyés, jamais la liste
  des applis).
- L'avis de l'IA s'appelle « Audit approfondi » (« IA SafeLink »), avec un
  bouton « Relancer l'audit ».

### Ajouté — Avis de l'IA (ADR 0028)

- Après la vérification d'un lien ou d'un message (et d'une capture), une
  IA (Gemma de Google, sur Cloudflare Workers AI) donne un deuxième avis :
  résumé, ce qu'elle remarque, ce qu'elle conseille. Activé par défaut,
  mais rien n'est envoyé avant « D'accord » sur l'information ; numéros,
  codes et valeurs privées masqués ; jamais plus doux que l'analyse ;
  réglage « Avis de l'IA ». Relais `services/ia`, déployé par le workflow
  « Relais IA » quand les secrets Cloudflare existent.

### Corrigé — « Vérifier mes applis » qui semblait ne rien faire

- « Vérification des applis… » s'affiche dès l'appui : le dernier rapport
  gardé est relu en même temps que la liste des applis, et non plus avant.
- Un second appui pendant la vérification ne relance rien.
- À l'ouverture de « Mes applis », « Ouverture du dernier rapport… »
  remplace l'écran d'accueil pendant la lecture de l'historique.
- Si Android ne répond pas (90 s) ou rencontre une erreur, un message
  propose « Réessayer » au lieu d'une attente sans fin.

### Modifié — Autorisations en mots simples

- La fiche d'une appli (« Mes applis ») et le résultat d'un fichier APK
  montrent « Ce qu'elle peut faire » : chaque autorisation sensible en
  image et en mots de tous les jours (« Lire vos SMS, donc vos codes »,
  « Savoir où vous êtes »…), les plus graves d'abord ; les autorisations
  ordinaires sont seulement comptées. Les noms Android (`READ_SMS`…) ne
  restent qu'entre parenthèses dans les détails techniques.

### Ajouté — Fausse alerte de virus

- Nouvel indice `MSG_FAKE_ALERT` : le message ou la page affirme que le
  téléphone est piraté ou infecté (moyen) et ordonne de le « nettoyer »
  tout de suite : supprimer les virus, installer un antivirus, appeler un
  « support » (fort, verdict « Danger »). Les mises en garde ne comptent
  pas. Geste conseillé : « N’installez rien, fermez la page ».
- Règles `message-1.3.0`, dictionnaires `fr-1.1.0` et `en-1.1.0`.
- Deux phrases de voix ajoutées en fin de liste (n° 80 et 81).

### Corrigé — Cadres précis sur les captures

- L'indice « Se présente comme une société » marque le nom de la marque,
  et non plus toute la page quand le texte lu n'a pas de point.
- Les passages trop longs et les liens seulement « Incertain » ne sont
  plus encadrés sur la capture.

### Ajouté — Historique de « Mes applis », capture annotée, partage de ce qui a été vérifié (ADR 0027)

- « Mes applis » : chaque vérification est gardée dans l'historique (s'il
  est activé), avec les changements depuis la précédente : nouvelle
  appli, appli désinstallée, signature changée, mises à jour. Le dernier
  rapport se rouvre sans nouvelle vérification. Filtre « Applis » dans
  l'historique.
- Capture d'écran : vérifiée dès la lecture ; le résultat montre la
  capture avec un cadre numéroté autour de chaque passage suspect,
  « Agrandir la capture » et « Corriger le texte lu ».
- Image partagée : montre aussi ce qui a été vérifié (lien masqué,
  message, capture annotée, identifiant de l'appli), à retirer au choix.

### Modifié — Recherche toujours visible dans « Mes applis »

- Le champ « Chercher une appli » reste en haut de l'écran quand on fait
  défiler les applis ; les résultats s'affichent juste dessous.

### Ajouté — Recherche dans « Mes applis », signatures relevées

- Champ « Chercher une appli » dans le rapport : par nom ou identifiant,
  sans majuscules ni accents, y compris les applis repliées.
- Signatures officielles ajoutées : Orange Max it, MOOV MONEY BF, MyMOOV,
  Coris Money, et la nouvelle clé de Wave (l'ancienne reste reconnue).

### Ajouté — Signature comparée aux applis officielles (ADR 0026)

- « Mes applis » et la vérification d'un fichier APK comparent le
  certificat de signature à celui de l'appli officielle (WhatsApp,
  WhatsApp Business, Facebook, Facebook Lite, Wave pour commencer). Une
  copie modifiée qui garde l'identifiant de la vraie appli est signalée
  comme dangereuse ; une vraie appli installée par fichier n'est plus
  soupçonnée d'être une copie.
- La fiche de l'appli indique « Signature : identique (ou différente) de
  celle de l'appli officielle ».

### Ajouté — Fiche détaillée dans « Mes applis »

- Chaque appli montre sa fiche : identifiant, version (nom et numéro),
  taille, dates d'installation et de mise à jour, pouvoirs actifs.
- « Détails techniques » repliés : installeur et appli d'origine,
  versions d'Android visée et minimale, empreinte SHA-256 et signataire
  du certificat, autorisations accordées et déclarées.
- « Copier la fiche » : le tout en texte, pour un signalement ou le
  support. Rien n'est envoyé.

### Ajouté — Règles de confidentialité en ligne, version 0.1.0

- Écran Confidentialité : « Règles de confidentialité complètes » ouvre
  https://fasosoft.com/projets/safelink/confidentialite.html dans le
  navigateur (seule cette adresse est autorisée).
- Version 0.1.0, avant le premier envoi au Play Store.

### Ajouté — Version du Play Store sans mise à jour intégrée (ADR 0025)

- Canal `play` : ni recherche de mise à jour, ni bandeau, ni ligne
  « Mise à jour de SafeLink » dans les Paramètres ; textes de
  Confidentialité sans les mises à jour. C'est le Play Store qui met
  l'appli à jour.
- Permission `REQUEST_INSTALL_PACKAGES` retirée de cette version
  (`SAFELINK_STORE=play`, manifeste `src/play`). Workflow « Paquet Play
  Store » : AAB et contrôle des permissions. Les APK de développement
  gardent la mise à jour depuis GitHub.

### Ajouté — « Mes applis » : vérification des applis installées (ADR 0024)

- Accueil › « Vérifier mes applis » : SafeLink regarde d'où vient chaque
  appli installée (Google Play, magasin du fabricant, ou fichier reçu, et
  par quelle appli) et quels pouvoirs sont actifs (accessibilité,
  administrateur, lecture des SMS et des notifications). Rapport :
  « Dangereuses probables », « Suspectes », « À vérifier », « Sans signe
  d'arnaque » ; fiche de chaque appli avec ses raisons et les réglages
  Android à ouvrir (désinstaller, couper l'accessibilité, retirer
  l'administration).
- Tout reste sur le téléphone ; rien n'est enregistré. Permission ajoutée :
  `QUERY_ALL_PACKAGES`. Moteur : règles `apps-1.0.0`.

### Modifié — Textes plus rassurants, développeur FasoSoft

- Ton des textes : rassurer sans jamais promettre la sécurité. Présentation
  (« Un deuxième avis, pas une garantie », « vérifier, ce n'est pas
  cliquer », « Vos messages restent chez vous »), Accueil, verdicts
  (« Aucun signe d'arnaque trouvé » suivi d'une limite concrète), aide,
  fiche « Déjà piégé ? » (« Ce n'est pas votre faute »).
- Sous un verdict Danger ou Attention : « Vous avez bien fait de vérifier
  avant d'agir. »
- « À propos » : développeur FasoSoft ; l'adresse du dépôt n'est plus
  affichée. Présentation et image partagée : « Une appli de FasoSoft ».
- Corrigé : « À propos » citait encore les polices Poppins et Inter ;
  l'aide parlait d'un bouton « Analyser » (c'est « Vérifier ») ; le
  partage d'un fichier disait que SafeLink ne vérifie aucun fichier.

### Modifié — Nouveau design « Lumière illustrée »

- Illustrations dessinées pour SafeLink : Accueil, verdict (une par
  niveau), Conseils (une par fiche), Présentation, Capture d'écran,
  Fichier APK, Historique, « Arnaque du moment ».
- Icônes bicolores Phosphor Duotone (licence MIT) à la place des icônes
  Material ; seule la police est embarquée.
- Police Plus Jakarta Sans à la place de Poppins et Inter.
- Accueil : « Coller » et « Vérifier » côte à côte, « Plus rapide » en
  tuiles 2 × 2 ; verdict avec le mot d'alerte dans une pastille.
- Les textes ne changent pas.

### Ajouté — Alerte « applis malveillantes » et fausses applis Google

- Arnaque du moment (BCLCC, 2 décembre 2026, validée par le porteur) :
  fausses applis de films ou de « Google Play Service » reçues par Xender,
  Bluetooth ou une publicité, qui lisent les SMS et vident les comptes
  Mobile Money (plus de 100 victimes, plus de 44 millions F CFA).
- Une appli nommée « Google Play Service(s) » ou « Google » sans
  l'identifiant des services Google Play ou de l'appli Google est une
  « Fausse appli de marque ».

### Ajouté — Fausses applis d'Orange, Moov Africa et Coris Bank

- Applis officielles ajoutées, d'après les fiches Google Play données par
  le porteur du projet : Orange Max it, Moov Money BF, MyMOOV, Coris
  Money V2. Une appli nommée « Orange Money », « Moov Money » ou « Coris
  Money » sans leur identifiant est une « Fausse appli de marque ».
- corismoney.com (site de Coris Money, donné par la fiche Google Play de
  Coris Bank International) devient un domaine officiel : il était pris
  pour une imitation de Coris Bank.
- « Bonus », « Gratuit », « Promo », « Cadeau » ne changent plus la
  nature d'un nom d'appli : « Orange Money Bonus » est une fausse appli.

### Ajouté — Fausses applis de marque, Wave et CNSS

- Un APK qui porte le nom de Wave, WhatsApp, Telegram ou Facebook sans en
  avoir l'identifiant officiel est signalé « Fausse appli de marque » et
  jugé dangereux (« WhatsApp Gold », « Wave » qui n'est pas
  `com.wave.personal`…). Avec l'identifiant officiel, SafeLink rappelle
  que n'importe qui peut le recopier (règles `apk-1.1.0`, complément de
  l'ADR 0016).
- Marques de référence : Wave (wave.com, fiche Google Play) et CNSS
  Burkina Faso (cnss.bf, Wikidata) ; 48 marques. Nouveau type de source
  « fiche Google Play » et identifiants des applis Android officielles,
  aussi publiés dans les données signées : la vérification d'un APK les
  prend dans les données reçues. Une version plus ancienne de SafeLink
  refuse ce nouveau fichier de données et garde ses données embarquées
  jusqu'à sa mise à jour.
- Corpus : 4 messages ajoutés en français (192), 1 en anglais (156).

### Ajouté — Adresse de contact du projet

- contact@fasosoft.com (choix du porteur, 02/12/2026) : « Ce résultat est
  faux ? » et « Signaler un problème » apparaissent ; l'adresse est aussi
  dans « À propos », copiable. Les e-mails restent montrés avant d'ouvrir
  l'appli d'e-mail, et c'est l'utilisateur qui les envoie.

### Ajouté — Mises à jour depuis l'appli (ADR 0023)

- Paramètres › Mise à jour de SafeLink : rechercher une nouvelle version,
  la télécharger (taille et progression affichées, annulable), puis
  l'installer avec l'accord d'Android. Recherche automatique à chaque
  ouverture de l'appli (et au retour, 15 minutes au moins après la
  précédente), avec la vérification en ligne ; bandeau sur l'Accueil quand
  une version est disponible.
- Rien n'est installé sans trois vérifications : annonce signée par la
  clé du projet, empreinte SHA-256 du fichier, même certificat que
  l'appli installée.
- Nouvelle permission « Installer des applis inconnues », utilisée
  seulement pour une mise à jour demandée. La CI publie l'annonce signée
  dans la publication GitHub `maj` et garde toujours la dernière version
  de `main`.

### Ajouté — Écrire à la BCLCC

- « Signaler l'arnaque » propose un e-mail à cybercrime@securite.gov.bf
  (adresse donnée par le porteur, seulement pour les arnaques) : lien sans
  ses paramètres et indices relevés, à compléter et envoyer soi-même.

### Ajouté — Voix en langues nationales, en attente des enregistrements (lot H, issue #81)

- Paramètres › Voix de « Écouter » : français (voix du téléphone), mooré,
  dioula, fulfuldé. Une langue nationale est proposée dès que ses dix
  phrases du verdict sont enregistrées ; d'ici là, elle est grisée
  (« Enregistrements à venir »).
- En langue nationale, « Écouter » lit des enregistrements : mot d'alerte,
  phrase du niveau, indices relevés et gestes à faire (ADR 0022). Jamais de
  nom de site ni de numéro ; une phrase manquante est sautée, un
  enregistrement illisible laisse la place à la voix du téléphone.
- `docs/VOIX.md` : les 79 phrases à enregistrer, avec leur fichier et la
  marche à suivre. `tools/voix/importer.py` convertit et range les
  enregistrements reçus.

### Ajouté — Messages en anglais (lot H, issue #82)

- Un message en anglais est analysé avec des règles anglaises au lieu
  d'obtenir « Analyse insuffisante » : demandes de code (y compris phrase
  de récupération d'un portefeuille crypto), faux gains et héritages,
  offres d'emploi payantes, placements « garantis », colis bloqués,
  transferts « par erreur », faux proches (ADR 0021). Les explications
  restent en français.
- Corpus CC0 de 155 messages inventés en anglais
  (`data/corpus/messages_en.tsv`), évalué à chaque pull request avec les
  mêmes seuils que le corpus français : 100 % des arnaques signalées,
  aucun message légitime en « Forts indices ».
- Règles `message-1.2.0`. Les montants « 10,000 F » (milliers séparés par
  une virgule) sont reconnus.

### Modifié — Un seul champ à l'accueil

- Demande du porteur (02/12/2026) : plus de choix « Lien » / « Message ».
  Un seul champ « Lien ou message » et un bouton « Vérifier » : un lien
  seul est analysé comme lien, tout le reste comme message, liens compris.
  Le partage et le panneau rapide gardent leur choix pour un texte avec
  plusieurs liens.

### Ajouté — Widget « Coller et vérifier » (lot L, issue #80)

- Widget d'écran d'accueil : copiez un lien ou un message, touchez
  « Coller et vérifier » ; le panneau rapide s'ouvre, comme avec la tuile
  du volet. Aucune permission ajoutée.
- Paramètres › Raccourcis : « Ajouter » le pose sur l'écran d'accueil
  (Android 8+, selon l'écran d'accueil), sinon la marche à suivre.

### Ajouté — Notifications des arnaques du moment (lot K, issue #79)

- Réglage « Prévenir des nouvelles arnaques », désactivé par défaut, avec
  la vérification en ligne : une vérification Android par jour, appli
  fermée, du fichier signé (signature vérifiée sur le téléphone), et une
  notification seulement pour une arnaque jamais vue (ADR 0020).
- Permissions « normales » ajoutées par WorkManager : état du réseau,
  redémarrage, maintien en éveil.
- Android 7.0 : racine ISRG Root X1 ajoutée pour le stockage de GitHub
  seulement ; sans elle, ni les listes ni les alertes n'arrivaient sur ce
  système.

### Corrigé — Fichier de données de même version que l'APK

- Un fichier publié au même commit que l'APK était ignoré (« pas plus
  récent ») : les arnaques du moment, qui ne viennent que de lui,
  n'apparaissaient pas. Il est désormais utilisé à version égale.

### Ajouté — Arnaques du moment (lot K, issue #79)

- Section « Arnaques du moment » dans Conseils et la plus récente sur
  l'Accueil, avec une fiche (résumé, signes, source, « Écouter »). Les
  alertes arrivent seulement par le fichier de données signé, et
  disparaissent s'il a plus de 120 jours. Aucune alerte n'est encore
  publiée : le contenu attend la validation du porteur.
- 5 alertes validées par le porteur (02/12/2026), d'après les
  communiqués de la BCLCC : fausse vidéo d'une ministre pour un
  investissement, fausses plateformes d'investissement, faux agent Mobile
  Money, chantage après un appel vidéo, faux groupe de prière WhatsApp.
  Publiées avec le fichier signé.
- Clé publique du projet inscrite dans l'appli (02/12/2026) : les mises à
  jour des listes et les arnaques du moment sont désormais reçues.

### Ajouté — Données de référence signées (lot K, issue #78)

- Les marques et domaines officiels (puis les arnaques du moment) peuvent
  arriver sans nouvelle version : fichier `safelink-donnees.json` publié
  sur GitHub, signé Ed25519 par le projet, vérifié par l'appli (signature
  puis contenu) avant usage ; sinon, données embarquées (ADR 0019).
- Téléchargé une fois par jour au plus, seulement si la vérification en
  ligne est activée ; jamais un fichier plus ancien que les données
  présentes. « À propos » indique la date des listes utilisées.
- Workflow « Données de référence », outil `tools/build_data_bundle.py`,
  procédure de la clé dans `docs/DONNEES.md` (clé du porteur inscrite le
  02/12/2026).

### Modifié — APK deux fois plus léger

- Bibliothèques natives compressées dans l'APK (décision du porteur) :
  APK arm64-v8a d'environ 34 à 17 Mo à télécharger ; Android les extrait
  à l'installation (un peu plus de place occupée). Compatibilité 16 Ko
  inchangée.
### Corrigé — Bouton Retour depuis l'aide

- « Vérifier sans ouvrir SafeLink » › Conseils changeait d'onglet : la
  liste des conseils (et la confidentialité) s'ouvre maintenant sous
  l'aide, dans le même onglet ; Retour revient à l'aide, puis à l'écran
  d'où elle a été ouverte. L'aide ouverte depuis les Paramètres reste dans
  les Paramètres et y revient.

### Ajouté — Signaler un problème (lot J, issue #77)

- « Signaler un problème » dans les Paramètres et sous « Réessayer »
  quand une analyse n'a pas abouti : e-mail prêt, montré avant d'ouvrir
  l'appli d'e-mail, avec seulement les versions de SafeLink et d'Android
  et l'endroit d'où il part. Caché tant que l'adresse de contact n'est pas
  choisie, comme « Ce résultat est faux ? » (ADR 0018).

### Ajouté — Signaler l'arnaque (lot J, issue #76)

- « Signaler l'arnaque » sous « Que faire ? », quand SafeLink a relevé des
  indices : « Signaler le lien à Google » (page officielle de Google Safe
  Browsing, adresse sans paramètres ni fragment, aussi copiée) et
  « Signaler à Alerte-BCLCC » (plateforme officielle du Burkina), pour un
  lien, un message ou un fichier APK.
- Une fenêtre de confirmation explique que c'est l'utilisateur qui envoie
  le signalement ; seules ces deux pages peuvent être ouvertes (liste
  vérifiée en Dart et en Kotlin). Le lien suspect n'est jamais ouvert
  (ADR 0018).
- « Ce résultat est faux ? » prépare un e-mail à relire (verdict, noms de
  sites, codes des indices, versions ; ni lien complet, ni texte, ni
  numéro). Caché tant que l'adresse de contact n'est pas choisie.

### Ajouté — Partager le résultat en image (lot J, issue #75)

- « Partager le résultat en image » sous le résultat d'un lien, d'un
  message ou d'un fichier APK : l'image est dessinée sur le téléphone,
  montrée telle quelle, puis envoyée par le menu de partage d'Android
  (WhatsApp…), SafeLink retiré de la liste.
- Contenu : verdict en grand, domaine seul (sans lien cliquable), domaines
  des liens et numéros masqués d'un message, nom de l'appli, trois raisons
  et trois gestes au plus, date. Ni texte du message, ni chemin de lien, ni
  numéro complet. Toujours en thème clair, 1 080 px de large.
- Android : seul `cache/partage/` est prêté à l'appli choisie, par un
  `FileProvider` non exporté ; aucune permission ajoutée.

### Ajouté — Vérifier une capture d'écran (lot I, issue #74)

- « Vérifier une capture d'écran » dans « Plus rapide », ou « Partager →
  Vérifier avec SafeLink » sur une image : le texte de l'image est lu **sur
  le téléphone** par Tesseract 5 (Tesseract4Android, modèle français
  `tessdata_fast`), sans ML Kit et sans rien envoyer (ADR 0017).
- Le texte lu est **montré avant tout verdict**, dans un champ modifiable
  (« Corrigez une lettre mal lue », « Lecture difficile » si besoin), puis
  « Vérifier ce texte » le traite comme un partage. Les lignes coupées sont
  rejointes et un lien coupé en fin de ligne est recollé.
- Un QR code présent dans l'image est lu par zxing-cpp et vérifiable à
  part ; un réseau Wi-Fi est seulement signalé.
- Aucune autorisation ajoutée (sélecteur de photos d'Android). L'image est
  copiée dans un dossier privé puis effacée dès la lecture. Plusieurs
  images partagées : « Une image à la fois ».
- **Poids** : +8,3 Mo (arm64-v8a, 34,0 Mo) et +6,2 Mo (armeabi-v7a,
  30,1 Mo), surtout le code natif de Tesseract et de Leptonica.
- Licences de Tesseract, Tesseract4Android, `tessdata_fast`, Leptonica,
  libjpeg (Independent JPEG Group) et libpng ajoutées.

### Retiré — Exemples inventés

- À la demande du porteur : plus de « Essayer avec un exemple » sur
  l'accueil ni dans l'aide, plus d'écran « Exemples » ni de bandeau
  « Exemple inventé ». Paramètres › Aide : « Comment faire, comprendre le
  résultat, limites ».

### Ajouté — Numéros de téléphone décrits (lot I, issue #73)

- Dans « Dans ce message », chaque numéro est décrit en mots : « Numéro
  mobile Moov », « Numéro mobile Orange », « Numéro fixe du Burkina »,
  « Numéro étranger (Côte d'Ivoire) », « Numéro inconnu au Burkina ».
  L'opérateur vient du plan national de numérotation publié par l'ARCEP à
  l'UIT (mise à jour du 4 mai 2023) ; les noms d'origine (ONATEL, Telemob,
  Airtel) sont traduits en Moov Africa et Orange. Les pays viennent de la
  liste des indicatifs UIT-T E.164.
- Numéros toujours masqués au milieu (`70 •• •• 56`, `+225 •• •• 04`) et
  jamais lus par « Écouter ». Les numéros WhatsApp d'un lien sont masqués
  de la même façon.
- Nouvel indice moyen `MSG_PHONE_BRAND_MISMATCH` (« Pas le numéro de la
  marque ») : un message qui se réclame d'Orange, de Moov Africa ou de
  Telecel et fait appeler ou payer un numéro d'un autre opérateur
  (« numéro Moov ordinaire, pas un service d'Orange ») ou un numéro
  étranger. Un numéro seulement cité (« reçu du … ») ou un opérateur cité
  comme moyen de paiement (« par Orange Money ») ne comptent pas. Règles
  `message-1.1.0` ; 4 messages ajoutés au corpus (188), toujours 100 %
  d'accord avec l'annotation et aucun message légitime en « Forts
  indices ».
- Limite dite à l'écran : l'opérateur indique qui a fourni la puce, pas
  qui s'en sert. Les numéros courts de service ne sont pas décrits.

### Ajouté — Vérifier un fichier APK reçu (lot I, issue #72)

- « Vérifier un fichier APK » dans « Plus rapide » sur l'accueil, ou
  « Partager → Vérifier avec SafeLink » sur un APK reçu par WhatsApp,
  Telegram ou le gestionnaire de fichiers. Android lit la description de
  l'appli **sans l'installer** : nom, icône, version, permissions,
  services d'accessibilité et de notifications, administrateur de
  l'appareil, certificat (ADR 0016).
- Nouveau module du moteur, `ApkAnalyzer` (règles `apk-1.0.0`) :
  « Appli dangereuse probable » pour un pouvoir fort (contrôle de l'écran,
  lecture des SMS, blocage du téléphone, combinaison des voleurs d'argent
  mobile) ou un nom de marque avec un pouvoir moyen ; « Appli suspecte » ;
  sinon « Aucun pouvoir dangereux relevé », jamais « sûr », avec « Passez
  par le Play Store ». Pictogrammes pour chaque pouvoir et chaque geste
  (« N'installez pas », « Supprimez le fichier », « Déjà installée ?
  Désinstallez »…).
- Aucune autorisation ajoutée (sélecteur de fichiers d'Android). Le
  fichier est copié dans un dossier privé, lu puis effacé ; seules les
  adresses `content://` d'autres applis sont lues ; au-delà de 300 Mo,
  « Fichier trop gros ». Rien n'est envoyé, rien n'est enregistré dans
  l'historique. Confidentialité mise à jour.
- Limites dites à l'écran : permissions déclarées seulement ; signature
  pas encore comparée à celle de l'appli officielle.

### Ajouté — Scanner de QR code

- « Scanner un QR code », en tête de « Plus rapide » sur l'accueil :
  caméra demandée seulement à ce moment, lampe, zoom, mise au point au
  toucher, ou une photo de la galerie (sélecteur de photos d'Android,
  sans autorisation de stockage). Lecture sur le téléphone par zxing-cpp
  (`flutter_zxing`), sans ML Kit, après un essai comparatif avec zxing2 :
  29 codes difficiles lus sur 29 contre 21, environ 6 fois plus vite
  (ADR 0003 acceptée).
- Le texte lu n'est jamais ouvert : un lien est analysé tout de suite, un
  texte comme un message, plusieurs liens laissent choisir (« QR code
  lu »). Un numéro à appeler, souvent un code USSD (`tel:*144*…%23`), un
  SMS ou un e-mail sont analysés comme un message, où le code de
  transfert est repéré. Un réseau Wi-Fi est seulement décrit, son mot de
  passe jamais lu ; un code vide est expliqué.
- Caméra refusée : la fiche de SafeLink dans les réglages, ou une photo à
  la place. Seule la permission `CAMERA` est ajoutée : le micro, les
  fichiers et l'état du réseau déclarés par les greffons de la caméra
  sont retirés ; la caméra n'est pas exigée pour installer SafeLink.
- Licences du code natif (zxing-cpp, Zint, stb_image) dans « Licences des
  composants ». Confidentialité : les images de la caméra restent sur le
  téléphone.

### Corrigé — « L'analyse n'a pas abouti » à chaque analyse

- Depuis l'affichage des étapes (`dev-31d27f4`), toute analyse échouait
  sur le téléphone, dans l'application comme dans le panneau rapide : le
  calcul, lancé hors du fil d'affichage, emportait avec lui le suivi des
  étapes de l'écran, qu'Android ne peut pas copier. Le calcul n'emporte
  plus que le texte à analyser et les réponses des services. Deux tests
  lancent désormais l'analyse dans de vrais isolats, comme sur le
  téléphone (les tests d'écran ne le faisaient pas).

### Ajouté — Ce qu'est le lien, ce que contient le message

- Sous « Le vrai site », une carte dit ce qu'ouvrirait le lien : « Fichier
  Google Drive : ce lien ouvre un fichier déposé par une personne »,
  discussion WhatsApp (numéro masqué au milieu), invitation à un groupe,
  formulaire, application sur Google Play ou fichier `.apk` à installer,
  vidéo, publication ou page d'un réseau social, offre d'emploi, lien
  raccourci, site officiel d'une marque (avec sa limite) ou imitation
  (« Ce site n'appartient pas à Orange, mais son nom y ressemble »). Avec
  une mise en garde quand elle aide. Aussi dans le panneau rapide et lue
  par « Écouter ». Reconnaissance dans le moteur (`LinkIdentity`).
- Pour un message : « Dans ce message » (liens, numéros, codes à composer,
  sommes d'argent).
- Pendant l'analyse : « Analyse en cours… » et les étapes réellement
  faites, cochées une à une quand elles sont finies (« Lecture de
  l'adresse », « Recherche d'imitations et de pièges », « Recherche de la
  vraie adresse », « Listes de sites dangereux », « Âge du site ») ; plus
  de « Sur le téléphone » ni d'« En ligne » à l'écran. En mode expert, ce
  qui est envoyé et à qui, étape par étape. Bandeau « Pas de connexion »
  reformulé sans parler du téléphone.

### Modifié — Bulle : panneau rapide, et elle se range

- Toucher la bulle, la tuile du volet ou la notification de la bulle ouvre
  un **panneau rapide** par-dessus l'application en cours, au lieu de tout
  SafeLink : verdict, vrai site, raisons et gestes principaux,
  « Écouter », « Tout voir dans SafeLink » et « Fermer » (ADR 0015).
- Vérification enregistrée dans l'historique selon le même choix que dans
  l'application ; « Tout voir » la remplace, sans doublon ; l'historique
  est relu au retour dans SafeLink.
- La bulle ne reste plus affichée : après 8 secondes, elle disparaît
  complètement. Elle revient quand un lien ou un texte est copié
  (Android 9 et avant). Android 10 et suivants ne préviennent plus les
  applications d'une copie : sa notification la remplace (« Un lien
  copié ? Touchez ici pour le vérifier. »), et SafeLink demande
  l'autorisation des notifications à l'activation de la bulle (Android 13
  et suivants ; refus possible, la tuile du volet fait la même chose).
- Paramètres explique ce comportement selon la version d'Android.

### Ajouté — Bulle flottante (optionnelle)

- Paramètres › Raccourcis › « Bulle flottante », désactivée par défaut :
  une pastille au bord de l'écran ; la toucher vérifie le lien copié sans
  chercher SafeLink ; glisser pour la déplacer, sur la croix pour la fermer.
- Autorisation « Afficher par-dessus d'autres applis » expliquée avant
  d'ouvrir le réglage Android ; indisponible sur Android Go ; notification
  discrète avec « Arrêter » (ADR 0014).

### Ajouté — Raccourcis : sélection de texte et tuile du volet

- « Vérifier avec SafeLink » dans le menu de sélection de texte des autres
  applications (aucune permission).
- Tuile « SafeLink » du volet des réglages rapides : vérifie le lien ou le
  message copié, lu seulement à ce moment ; texte secret jamais lu
  (ADR 0014). « Ajouter » la tuile depuis Paramètres (Android 13+).
- Accueil, aide et Paramètres › Raccourcis expliquent ces façons de vérifier
  sans ouvrir SafeLink.

### Modifié — Accueil : « Coller » sous le champ

- Pour un lien comme pour un message, « Coller » est juste sous le champ,
  avant « Analyser » (demande du porteur).

### Modifié — Refonte « Clarté », étape 3 : paramètres, présentation

- Paramètres en cartes groupées (vérification en ligne, historique,
  apparence, aide), chaque réglage avec sa pastille ; « À propos » en
  cartes.
- Présentation de première ouverture : grande illustration entourée d'un
  halo, texte centré, points dans une carte, « Écouter » sur chaque étape,
  points de progression.
- Textes inutilisés retirés.

### Modifié — Refonte « Clarté », étape 2 : partage, historique, conseils

- Grands titres pour les onglets Historique, Conseils et Paramètres.
- Historique : filtres en segments, une carte par jour, chaque
  vérification avec sa pastille de couleur ; fiche avec le verdict sur
  fond teinté.
- Conseils : vignettes blanches de même hauteur, « Déjà piégé ? » en carte
  rouge pleine.
- Partage reçu : grand pictogramme entouré d'un halo, choix en cartes ;
  champs de saisie sur fond blanc.

### Modifié — Refonte « Clarté », étape 1 : accueil et résultats

- Nouveau style clair et épuré (piste A des maquettes) : fond gris très
  clair, cartes blanches à ombre douce, pastilles arrondies, un seul
  bouton principal par écran ; thème sombre accordé.
- Accueil : titre et accroche, choix Lien / Message en segments, carte de
  saisie, raccourcis « Partager », « Exemples » et QR code (bientôt).
- Résultat : verdict sur carte teintée avec halo animé et barre de niveau
  en quatre couleurs, « Le vrai site » en grand, raisons en grille,
  gestes en liste.

### Ajouté — Partager vers SafeLink (lot E1)

- « Partager → Vérifier avec SafeLink » depuis une autre application
  (texte seulement, aucune permission), application fermée ou ouverte
  ([ADR 0004](docs/adr/0004-partage-android.md), acceptée).
- Un lien seul ou un texte sans lien est analysé tout de suite ; sinon,
  écran « Partage reçu » : « Tout le message » ou « Le lien seulement »,
  puis choix du lien s'il y en a plusieurs ; « Écouter ».
- Photos, vidéos, fichiers et partages vides refusés avec une explication
  en pictogrammes ; fichier joint à un texte jamais ouvert ; texte trop
  long : seul le début est vérifié, avec un avertissement.
- Un partage reçu pendant la présentation de première ouverture attend
  qu'elle soit terminée.
- Accueil et aide : comment partager, en trois pictogrammes.

### Ajouté — Publication des versions publiques (lot D4)

- `release.yml` : sur un tag `v…`, tests, APK signés avec la clé de
  distribution (environnement protégé `release`), vérification du
  certificat épinglé, des permissions et de l'alignement 16 Ko,
  empreintes SHA-256, attestation de provenance, notes tirées du
  CHANGELOG. Essai complet sans publier, avec une clé jetable.
- `docs/RELEASE.md` : créer et garder la clé, préparer l'environnement,
  publier, vérifier une version.

### Ajouté — Conseils, aide, exemples, confidentialité (lot D3)

- Onze fiches de prévention en pictogrammes (codes secrets, faux
  transfert « par erreur », codes à composer, faux agents, applications
  hors Play Store, gains, faux emplois, liens, QR codes, messages qui
  pressent) et « Déjà piégé ? Que faire », avec signalement sur
  Alerte-BCLCC ; « Écouter » sur chaque fiche.
- Aide : les trois gestes, la signification de chaque couleur, les
  limites ; six exemples inventés, jamais envoyés ni enregistrés.
- Écran Confidentialité : ce qui reste sur le téléphone, ce qui est
  envoyé et à qui ; `docs/CONFIDENTIALITE.md`.
- Page « introuvable » en français ; étape en ligne bornée à 45 s.
- Espaces insécables dans la ponctuation française.

### Modifié — Vérification en ligne activée par défaut (ADR 0013)

- Analyse en ligne prioritaire : activée dès l'installation, annoncée à
  la dernière étape de la présentation (« Continuer » ou « Rester hors
  ligne ») et désactivable dans les paramètres ; un refus déjà donné est
  respecté.
- Carte « Vérifier aussi en ligne ? » retirée.
- Sans connexion : bandeau « Pas de connexion » en haut du résultat, avec
  « Réessayer » ; l'analyse sur le téléphone prend le relais.

### Ajouté — Liens d'application (onelink.to…)

- `onelink.to`, `onelink.me`, `app.link` et `urlz.fr` traités comme des
  raccourcisseurs (règles `url-1.2.0`).
- Destination demandée comme le ferait un téléphone Android ; une
  ouverture du Play Store (`market://`, `intent://`) ou de l'App Store
  devient la page web correspondante.
- La photo est prise directement sur la destination quand elle est
  connue : aperçu de la page Play Store au lieu d'une page vide.

### Ajouté — Vraie destination des liens raccourcis (ADR 0012)

- Pour bit.ly, tinyurl.com et les autres raccourcisseurs connus, la vraie
  destination est demandée au service, sans jamais être ouverte, puis
  vérifiée et analysée. Le verdict prend le plus grave des deux ; carte
  « Ce lien raccourci mène à : » avec « Voir ce site en détail ».
- Photo : cadre au nom de la page réellement photographiée ; délai porté
  à 2 minutes.

### Corrigé — Services Google vérifiés en conditions réelles

- Safe Browsing : la requête demandait du JSON, que `hashes:search`
  refuse ; la réponse est désormais lue en protobuf.
- Photo des pages : le filtre de champs visait l'audit
  `final-screenshot`, refusé par Google ; il porte maintenant sur les
  audits, avec réponse compressée.
- Réponses réelles de Google ajoutées aux tests.

### Modifié — Images d'abord, mots simples, voix

- Mode simple par défaut : verdict en grand avec jauge animée du vert au
  rouge, pictogramme et mot d'alerte ; raisons et gestes en pictogrammes
  avec quelques mots, phrase complète au toucher ; explications repliées
  sous « Voir les explications ». Mode expert dans les Paramètres.
- Bouton « Écouter » : lecture à voix haute du verdict et des gestes, avec
  la voix du téléphone (flutter_tts, MIT), sans connexion.
- Animations : blocs qui arrivent l'un après l'autre, radar pendant
  l'analyse, bouclier animé à l'accueil ; vibration en cas de danger ;
  aucune animation si Android demande de les réduire.
- Accueil : grandes vignettes « Lien » / « Message » et grands boutons.
- Aperçu automatique du premier lien d'un message.

### Ajouté — Google Safe Browsing et photo des pages (ADR 0011)

- Google Safe Browsing v5 : canonicalisation et expressions selon les
  règles de Google, seuls des préfixes de 4 octets envoyés, comparaison des
  empreintes sur le téléphone, réponses JSON ou protobuf, attribution
  affichée.
- Photo automatique de la page par les serveurs de Google (PageSpeed
  Insights) : le téléphone ne contacte jamais le site ; capture dans un
  cadre de téléphone avec le vrai domaine en barre d'adresse et un bandeau
  « Faux site probable » si le lien est suspect ; agrandissement ; vraie
  destination après redirection, à vérifier d'un appui. Pas de photo
  automatique pour un lien portant un code personnel.
- Clé injectée à la compilation depuis le secret
  `SAFELINK_GOOGLE_API_KEY` ; sans clé, ces services sont absents.
  L'accord de vérification en ligne nomme Google et est redemandé.

### Ajouté — vérification en ligne (ADR 0010)

- Vérification en ligne du nom des sites, avec l'accord de l'utilisateur
  (dernière étape de la présentation, proposition sous un résultat,
  interrupteur dans les paramètres) : Quad9 et Cloudflare (listes de
  domaines malveillants, par DNS sur HTTPS en HTTP/2), existence du nom,
  date de création du domaine auprès du registre (RDAP, table d'amorçage
  de l'IANA embarquée). Seul le nom du site est envoyé ; jamais le lien
  complet ni le texte d'un message ; aucune clé, aucun serveur du projet.
- Moteur `url-1.1.0` : `OnlineEvidence`, indices `URL_REPORTED`,
  `URL_DOMAIN_NEW` (moins de 7, 30 ou 90 jours), `URL_DOMAIN_NOT_FOUND`,
  `URL_USER_CONTENT` (page publiée sur un service de partage) ;
  « Aucun danger connu détecté » seulement sans indice moyen ni page
  cachée ; limite « la vérification porte sur le nom du site ».
- Résultats : sections « Vérifications en ligne » et « Ce qui a été
  vérifié » (liens et messages), étape « Vérification en ligne… », état
  « Aucun service n'a répondu » avec « Réessayer ».
- Android : permission `INTERNET` (seule permission), trafic en clair
  interdit ; la CI n'autorise que celle-ci.
- Tests : messages DNS (dont une vraie réponse de blocage de Quad9),
  consultations simulées (blocage, nom inexistant, registre, panne, délai),
  analyse en vrais isolats, parcours, consentement, accessibilité et mise
  en page des nouvelles sections.

### Ajouté — lot D2 (historique chiffré)

- Historique facultatif, désactivé tant que l'utilisateur n'a pas choisi :
  proposition sous le premier résultat et dans l'onglet, interrupteur dans
  les paramètres. Rien n'est créé (ni base, ni clé) avant l'activation.
- Enregistrement minimal : type, verdict, date, version des règles, codes
  et explications des indices, domaine ; jamais d'extrait. Le texte d'un
  message ou le lien complet n'est gardé que sur demande, après un
  avertissement, et peut être retiré.
- Base SQLite du système (`sqflite`) ; domaine, raisons et contenu chiffrés
  en AES-256-GCM, clé aléatoire protégée par le Keystore d'Android
  (`flutter_secure_storage`) ; lignes effacées écrasées ; 500 vérifications
  au plus (ADR 0006 acceptée).
- Onglet Historique : liste par jour, filtres Tous / Liens / Messages,
  recherche par domaine, niveau et période ; fiche détaillée,
  « Analyser à nouveau » si le contenu a été gardé, suppression unitaire et
  « Tout effacer » avec confirmation ; vérifications devenues illisibles
  signalées et supprimables.
- Tests : chiffrement (altération, déplacement, clé perdue), contenu du
  fichier sans donnée en clair, consentement, filtres, accessibilité et
  mise en page des nouveaux écrans.

### Modifié — lot D2

- Détails techniques : valeurs copiables par appui long dans une zone de
  sélection, au lieu de champs sélectionnables séparés.

### Ajouté — lot D1 (accueil, analyse et résultats)

- Présentation de première ouverture en trois étapes (mission, limites,
  confidentialité), sans compte ni autorisation ; Retour revient à l'étape
  précédente.
- Accueil à deux modes « Lien » et « Message » : champ de saisie, bouton
  « Coller » (le presse-papiers n'est lu qu'à l'appui), aperçu de l'adresse
  analysée quand `https://` est ajouté d'office, résultat en deux actions.
- Analyse locale hors du fil d'affichage (isolat), indicateur sans fausse
  progression, écran d'erreur avec « Réessayer » qui n'invente aucun
  résultat.
- Écrans de résultat des liens et des messages : verdict (libellé, icône et
  couleur), confiance, « Pourquoi ce résultat ? », « Ce qui n'a pas été
  vérifié », « Que faire ? », détails techniques repliables ; pour un
  message, synthèse au niveau le plus sévère, indices du texte et liens
  repérés avec leur propre résultat. Aucun bouton pour ouvrir un lien.
- « Copier le résumé » : verdicts, raisons, gestes et liens masqués, sans
  le texte du message ni les extraits.
- Tests : parcours complets, états d'attente et d'erreur, résumé expurgé,
  accessibilité et mise en page (320 dp, texte à 200 %) des nouveaux
  écrans.

### Modifié — lot D1

- Moteur : un extrait de message ne coupe plus un mot ni une somme
  (« vous avez gagné 500 000 FCFA » au lieu de « vous avez gagné 5 »).
- Textes de l'application : apostrophe typographique (’), comme dans les
  explications du moteur.

### Ajouté — lot A (fondations)

- Moteur `safelink_engine` en Dart pur : types communs (verdicts normatifs
  des liens et des messages, niveaux de synthèse, indices, limites, gestes
  recommandés, résultats de sources de réputation, contrat
  `ContentAnalyzer`), validés et couverts à 100 % par les tests.
- Application Flutter `com.fasosoft.safelink` : quatre onglets (Accueil,
  Historique, Conseils, Paramètres), thèmes clair et sombre aux contrastes
  WCAG AA vérifiés, polices Poppins et Inter embarquées, interface en
  français, choix du thème, écran « À propos ».
- Icône adaptative vectorielle avec couche monochrome (Android 13+) et logo
  redessiné en vectoriel, générés par `tools/generate_brand_assets.py`.
- Manifeste Android sans aucune permission ; sauvegardes cloud et transferts
  d'appareil désactivés.
- Tests d'accessibilité automatiques (zones tactiles, libellés, contraste)
  sur tous les écrans, en clair et en sombre, et tests de mise en page à
  320 dp avec texte agrandi à 200 %.
- CI GitHub Actions : formatage, analyse, tests, couverture, APK debug,
  contrôle des permissions de l'APK release ; revue des dépendances ;
  Dependabot.
- Documentation : compilation, architecture, décisions (ADR), sources de
  réputation, charte d'interface.
- Publication automatique des APK debug en pré-versions GitHub `dev-*`,
  avec liens de téléchargement directs (`dev-apk.yml`).
- Bouton Retour : retour à l'écran précédent dans l'onglet, puis aux
  onglets visités jusqu'à l'Accueil ; double appui pour quitter.
- Signature de développement stable : tous les APK de développement sont
  signés avec la même clé et s'installent par-dessus la version précédente ;
  taille de chaque APK indiquée dans les notes de pré-version. Sans la clé,
  la publication continue avec une signature temporaire signalée.

### Modifié — APK de développement

- Les pré-versions `dev-*` publient désormais des APK optimisés (build
  release) : environ 19 Mo au lieu de 100 Mo (arm64-v8a) et 17 Mo au lieu
  de 79 Mo (armeabi-v7a), même clé de signature, aucune permission Android ;
  permissions et alignement 16 Ko vérifiés avant publication.

### Ajouté — lot C (analyse locale des messages)

- Moteur : prétraitement des messages sur l'appareil (texte replié avec
  positions d'origine, phrases, citations, négations, langue) et extraction
  des liens (y compris `www.`, domaines nus et formes déguisées `hxxp`,
  `[.]`), numéros, codes USSD et montants en francs CFA.
- Moteur : règles de signaux des messages et dictionnaire français versionné
  (`fr-1.0.0`) — demande de code ou de PIN, saisie d'un secret, paiement
  anticipé, gain, menace de blocage, sortie du canal officiel, lien qui ne
  correspond pas à la marque citée, organisme cité, urgence, et variantes
  locales (transfert « par erreur », code USSD de transfert). Négations et
  citations prises en compte, extraits expurgés. Référence :
  `docs/MESSAGE_RULES.md`.
- Moteur : verdict des messages (cinq verdicts, jamais « authentique »),
  limites et gestes recommandés selon les indices ; résultat combiné texte +
  liens au niveau le plus sévère (ADR 0009).
- Corpus CC0 de 184 messages inventés (`data/corpus/messages.tsv`) et outil
  d'évaluation lancé en CI avec seuils bloquants : aucun message légitime en
  « Forts indices », au moins 90 % des arnaques signalées.

### Ajouté — lot B (analyse locale des liens)

- Moteur : Punycode (RFC 3492) et conversion des noms de domaine
  internationaux, sans dépendance réseau.
- Moteur : Public Suffix List embarquée (sections ICANN et privée), mise à
  jour par `tools/update_psl.py`, validée par les tests officiels ; licence
  MPL-2.0 affichée dans l'application.
- Moteur : lecteur d'URL conforme au standard du WHATWG pour http et https
  (identifiants avant `@`, IPv4 décimales, octales et hexadécimales, IPv6,
  ports, encodage `%XX`, barres inversées, segments `..`, caractères
  invisibles) ; chaque transformation est notée pour être montrée ; schémas
  non web, adresses e-mail et textes ordinaires refusés avec un motif.
- Moteur : caractères trompeurs (squelettes UTS #39, Unicode 18) et mélanges
  d'écritures (`pаypal` avec un « а » cyrillique).
- Moteur : 46 marques de référence (opérateurs et banques du Burkina Faso,
  paiement, transfert d'argent, réseaux sociaux…), chaque domaine officiel
  sourcé (Wikidata, BRVM) et daté ; détection des imitations : caractères
  trompeurs, fautes de frappe, nom de marque dans un domaine tiers ou un
  sous-domaine. La liste ne certifie jamais un lien.
- Moteur : analyseur de liens complet (`UrlAnalyzer`) — 28 indices
  expliqués avec gravité et confiance (identifiants trompeurs, imitations de
  marques, IP, encodage, redirections, fichiers `.apk`, raccourcisseurs…),
  verdict prudent sans réputation (`KNOWN_THREAT` impossible sans source,
  `INCONCLUSIVE` par défaut), limites et gestes recommandés, détails
  techniques, masquage des jetons et données personnelles à l'affichage.
- Corpus CC0 de plus de 200 liens annotés évalué en CI avec seuils
  bloquants, entrées aléatoires, budget de temps et contrôle d'absence
  d'entrée-sortie. Référence publique des règles : `docs/URL_RULES.md`
  (ADR 0008).

### Modifié

- Identifiant Android : `com.fasosoft.safelink`, avant toute publication.
- Revue des dépendances : vulnérabilités contrôlées par GitHub, licences par
  `tools/check_licenses.py` (pub.dev), car GitHub ne sait pas valider les
  licences des paquets Dart.
