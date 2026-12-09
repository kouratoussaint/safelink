# Charte d'interface

## Couleurs

La palette d'origine (cahier des charges, §4) est lisible sur le fond bleu
nuit, mais cinq couleurs sur six descendent sous le seuil WCAG AA de 4,5:1
en texte sur fond blanc. Le thème clair utilise donc des variantes plus
foncées. Les valeurs ci-dessous sont vérifiées par
`app/test/theme/contrast_test.dart`.

| Rôle | Origine | Thème clair | Thème sombre |
| --- | --- | --- | --- |
| Primaire (accent) | `#00C2A8` | `#0F7A6C` (5,22:1 sur blanc) | `#2EC4AE` (7,46:1 sur tuile `#152035`) |
| Accent / information | `#3BA9FF` | `#1D5FA8` | `#7DB8FF` (7,89:1) |
| Succès | `#22C55E` | `#17663D` | `#4ADE80` (9,34:1) |
| Attention | `#F59E0B` | `#9A4A07` | `#FDB45C` (9,19:1) |
| Danger | `#EF4444` | `#B42318` | `#FF8A80` (7,13:1) |
| Texte principal / secondaire | — | `#0E1A2B` / `#5B6576` | `#F1F5FA` / `#97A6BA` |

Depuis le 09/12/2026, le thème clair suit la DA « Lumière — Console »
(section suivante).

Règles :

- Une couleur sémantique n'est jamais le seul porteur du sens : texte et
  icône disent la même chose.
- Bouton principal : texte blanc sur `#0F7A6C` en clair, texte `#0B1220` sur
  `#2EC4AE` en sombre. Jamais de texte blanc sur la turquoise d'origine
  (2,26:1).
- Toute nouvelle couleur passe par `AppTheme` ou `SafeLinkColors` et par le
  test de contraste.

## DA « SafeLink Lumière — Console » (validée le 08/12/2026, ADR 0040)

Charte : https://claude.ai/artifact/1JqUPBSqK3kgdYcANgwFcE (jetons, composants),
maquettes : https://claude.ai/artifact/6Zs1Rq3K6AEDtEB1cJ3PWL.

- **Jetons** : `LumiereTokens` (`lib/core/theme/lumiere_tokens.dart`, extension
  du thème) — fond `#F6F8FB`, tuile blanche, creux `#EAEEF4`, encres
  `#0E1A2B` / `#33405A` / `#4A5568`, atténué `#5B6576`, accent `#0F7A6C`,
  menthe `#D5F3EC`, gravité (texte, point, fond, anneau), familles d'icônes,
  six séries de graphiques, ombres de tuile, de contrôle et de bouton rond.
  `LumiereSpace` (marges 20, écarts 12, rayons 6 / 8 / 12 / 16 depuis le 09/12/2026, cible 44)
  et `LumiereType` (écran 32, console 30, section 18, carte 15, chiffres 36
  et 28, texte 14, petit 13, méta 12, surtitre 11 ; jamais en Regular).
  `SafeLinkColors.light` et le schéma clair reprennent ces valeurs.
- **Thème sombre « Lumière — Nuit »** (proposé au Laboratoire, validé par le
  porteur le 09/12/2026) : fond `#0B1220`, tuile `#152035`, creux `#050A13`
  (le choix actif d'un sélecteur ressort), pastilles `#1F2B42`, encres
  `#F1F5FA` / `#D5DEEA` / `#B4C0D0`, atténué `#97A6BA`, accent `#2EC4AE`
  (texte `#0B1220` dessus), menthe `#123F3A`, danger `#FF8A80`, attention
  `#FDB45C`, succès `#4ADE80`, information `#7DB8FF`, violet `#B9A4FF`,
  fonds de sens assombris (contraste ≥ 6,7:1). Pas d'ombre : un liseré clair
  d'un point (blanc à 8 % pour les tuiles, 16 % pour le choix actif, 12 %
  pour les boutons ronds) détache les éléments. Tout texte ≥ 4,5:1 sur tuile.
- **Composants** (`lib/core/widgets/lumiere.dart`) : `LumiereTile`,
  `IconBadge`, `TrendBadge` (neutre), `StatTile`, `BentoGrid` / `WideCell`,
  `Overline`, `GroupedBlock` (filet retiré de 16 px), `SeverityBadge` (point
  + mot, ou pastille pleine), `AccountAvatar` (photo ou initiales, badge
  Admin / Modo), `AlertThumb` (88 px, anneau de gravité, bulle du message
  ou icône du type) et `AlertRow`, `TagChip`, `SegmentedFilter` (creux,
  choix actif blanc, compteurs), `ChipFilters`, `ConsoleTabs` (cartes de
  84 px), `RoundIconButton`, `LumiereButtons.danger`, `SeriesBars`,
  `StackedBar`, `RankBars`, `InviteBox` (pointillés).
- **Règles** : tout contenu sur une tuile blanche ; plus de barre de couleur
  sur le bord gauche des cartes ; rouge, ambre et gris disent seulement le
  risque, le mot est toujours écrit ; flèches de tendance neutres ;
  sélecteurs segmentés de l'appli au style « creux » de la charte.
- **Onglet Alertes (piste C, lot 2)** : phrase d'en-tête, mise en garde
  « Ne cliquez pas, ne payez rien. » sur fond « attention doux », recherche
  (titre, texte, élément), segmenté Toutes / Messages / Captures avec
  compteurs, blocs par groupe (Épinglées, Aujourd'hui, Hier, Cette semaine,
  Plus anciennes) de lignes `AlertListRow` (vignette : capture floutée,
  bulle du message ou de la capture lue, ou icône du type ; niveau écrit ;
  description ; « il y a … · Signalé par … »), encadré en pointillés
  « Vous avez reçu une arnaque ? » avec « Signaler une arnaque » (vers
  l'Accueil, où l'on vérifie puis signale). Plus de barre de couleur à
  gauche ; le lien n'est montré (neutralisé) que dans la fiche.
- **Console (lot 3)** : en-tête à boutons ronds (Retour, Exporter),
  rappel « Console d'administration », nom de l'onglet en grand, onglets en
  cartes `ConsoleTabs` (Résumé, Signalements, Alertes, Comptes, Journal,
  Contenus, Modération ; compteur rouge sur Signalements). **Résumé** :
  tuile « À examiner » (salutation, plus ancien, « Examiner »), période
  7 / 30 / 90 j, tuiles bento (reçus avec courbes reçus / examinés, à
  examiner, taux de validation, validés, délai, alertes actives, « reçu
  aussi »), communauté, répartitions (barre empilée par type, avis en
  pastilles, motifs et opérateurs en classement), jours et heures, blocs
  « les plus signalés », « alertes les plus reçues », examens par membre.
  **Signalements** : bandeau ambre, puces de statut et de type, recherche,
  « Sélectionner » (refus en lot), lignes par jour à vignette ; toucher
  ouvre `ReportReviewScreen` (plein écran : capture, avis, étiquettes,
  extrait, indices ; formulaire « Publier l'alerte » ; Refuser ; Note).
  **Alertes** : segmenté Actives / Retirées, « Nouvelle alerte », blocs
  Épinglées puis Actives, menu « ⋯ » (Modifier, Épingler, Date de fin,
  Renvoyer, Retirer / Republier). **Comptes** : quatre tuiles, recherche,
  blocs « Équipe SafeLink » et « Communauté » (avatar à initiales, badge
  Admin / Modo) ; toucher ouvre `AccountDetailScreen` (rôle, bloquer,
  supprimer). **Journal** : puces Tout / Signalements / Alertes / Comptes,
  lignes par jour avec l'avatar de l'auteur.
- **Photos de profil dans la console (lot 4)** : partout où un compte est
  nommé (liste des comptes, fiche, journal, examens par membre), la photo
  lue dans le dossier privé `avatars` avec la session de l'équipe (pas
  d'adresse publique ni signée), sinon les initiales. Fiche d'un compte :
  photo 96 px, « Voir la photo », « Retirer la photo » (confirmée, au
  journal : « a retiré une photo de profil »), tuiles signalements,
  validés, « reçu aussi », points avec niveau et « Encore N points pour
  devenir … », badges. Visible aussi par les modérateurs (choix du
  porteur du 09/12/2026).

## Raccourcis du système (ADR 0014 et 0015)

- « Vérifier avec SafeLink » dans le menu de sélection de texte : même
  écran que le partage, titre « Texte sélectionné ».
- Tuile « SafeLink — Vérifier le lien copié » dans le volet du haut, widget
  d'écran d'accueil « Coller et vérifier » (pastille bouclier turquoise,
  carte claire ou sombre, issue #80), bulle flottante et notification de la
  bulle : ouvrent le **panneau rapide**.
- Panneau rapide : carte qui monte du bas (82 % de la hauteur au plus),
  fond « canevas », coins de 18 dp, application du dessous assombrie et
  visible en haut. En-tête : symbole SafeLink, « Vérification rapide »,
  croix. Contenu : verdict resserré (halo de 88 dp, mot d'alerte en
  `headlineMedium`), vrai site, destination d'un lien raccourci, quatre
  raisons au plus, trois gestes au plus, puis « Tout voir dans SafeLink »
  (tonal) et « Fermer ». Texte avec liens : même choix que le partage, sans
  grand pictogramme. Rien de copié ou texte secret : refus expliqué,
  « Fermer ». Toucher à côté, la croix ou Retour ferment.
- Bulle : entière 8 s, puis cachée complètement. Android 9 et avant :
  revient à la copie d'un lien ou d'un texte. Android 10+ : la
  notification de la bulle (« Un lien copié ? Touchez ici pour le
  vérifier. ») ouvre le panneau ; notifications demandées à l'activation
  sur Android 13+.
- Paramètres › Raccourcis : « Ajouter » la tuile (Android 13+) ou la marche
  à suivre ; rappel de l'action de sélection.
- Accueil : « Vérifier sans ouvrir SafeLink » mène à l'aide, qui montre
  les quatre façons (partager, sélectionner, tuile, copier-coller).

## Style « Lumière illustrée » (choisi le 03/12/2026)

Piste 1 du canevas « SafeLink — Design waouh », choisie par le porteur
du projet pour un design « très propre, avec des images et des icônes ».
Elle reprend la mise en page « Clarté » ci-dessous et lui ajoute :

- **Illustrations** (`Illustration`, `assets/illustrations/`, SVG dessinés
  pour SafeLink, sans texte) : téléphone protégé sur l'Accueil et la
  première étape de la Présentation ; une par niveau de verdict (hameçon
  pour Danger, triangle pour Attention, loupe pour Prudence et Non
  analysable, bouclier vert pour Rien d'évident) ; cadenas pour la
  confidentialité et l'Historique ; globe pour la vérification en ligne ;
  une par fiche de Conseils (cadenas, pièces, clavier, casque, cadeau,
  mallette, maillons, QR code, réveil, bouée, appli masquée) ; mégaphone
  pour « Arnaque du moment ». Elles sont décoratives : TalkBack ne les
  lit pas, le texte dit tout.
- **Icônes bicolores** : Phosphor Duotone (licence MIT), trait foncé et
  aplat teinté. Seule la police est embarquée (`PhosphorDuotone`) ; la
  classe `SafeIcons` est générée par `tools/icons/generate_icons.py`
  (correspondance des 152 noms de l'appli avec ceux de Phosphor). Les
  pastilles (`PictoBadge`) et l'onglet actif dessinent les deux couches
  (`DuoIcon`).
- **Police** : Plus Jakarta Sans (voir Typographie).
- **Accueil** : illustration, titre et phrase centrés ; « Coller » (bordé)
  et « Vérifier » (bleu nuit, turquoise en sombre) côte à côte, l'un sous
  l'autre si la place manque ; « Plus rapide » en tuiles 2 × 2 à pastilles
  de couleur (bleu, violet, ambre, turquoise) ; « Arnaque du moment » en
  carte rosée avec le mégaphone ; aide en bouton carré bordé.
- **Verdict** : illustration du niveau (elle grandit en apparaissant et
  tremble en cas de danger), mot d'alerte dans une pastille pleine,
  phrase simple en gras, barre de niveau sur toute la largeur.
- **Conseils** : « Déjà piégé ? » en rouge avec la bouée dans un disque
  blanc ; fiches en tuiles illustrées ; illustration en tête de chaque
  fiche.
- **Présentation**, **Capture d'écran**, **Fichier APK**,
  **Historique** vide : illustration au lieu du pictogramme.
- Fond de page `#F6F8FB` ; onglet actif sur une pastille menthe.

## Style « Clarté » (refonte, choisi le 27/11/2026)

Piste A des maquettes (canevas « SafeLink — Refonte de l'interface ») :
clair, aéré, épuré.

- **Fond et cartes** : fond de page `#F5F7FA` (`SafeLinkColors.canvas`),
  cartes blanches sans contour, ombre très douce (`SoftCard`), coins de 14
  dp (12 à 18 ; arrondis réduits le 09/12/2026 à la demande du porteur) ; en sombre, fond `#0B1220` et cartes `#152035` détachées par un liseré clair.
- **Un seul bouton principal par écran**, turquoise foncé `#00796B`, 56 dp
  de haut ; boutons secondaires en teinte menthe ; contours `#D5DDE5`.
- **Pastilles** : pictogramme sur un carré aux coins arrondis, teinté de
  sa couleur (`PictoBadge`) ; rondes et pleines pour les gestes.
- **Verdict** : carte teintée de la couleur du niveau (fonds `…Soft`),
  pictogramme dans un disque plein entouré de deux halos qui s'ouvrent,
  mot d'alerte en Poppins 32, phrase simple, barre de niveau en quatre
  cases (vert, bleu, orange, rouge), « Écouter » en pastille blanche. Le
  libellé technique (« Lien suspect ») n'apparaît qu'en mode expert ;
  TalkBack le lit toujours.
- **Adresse** : « Le vrai site » et le domaine enregistré en grand, puis
  le lien complet avec ce domaine surligné.
- **« Pourquoi ? »** en grille de deux vignettes (une seule colonne si le
  texte est grossi) ; **« Que faire ? »** en lignes d'une même carte.
- **Accueil** : titre, phrase d'accroche, carte de saisie avec un **seul
  champ** « Lien ou message » (02/12/2026, demande du porteur : plus de
  choix Lien / Message), puis « Coller » dessous, puis « Vérifier » ; puis « Plus rapide » :
  scanner un QR code (en tête), vérifier une capture d'écran, vérifier un
  fichier APK, partager. Plus d'exemples inventés (retirés à la demande du
  porteur, 01/12/2026).
- **Vérifier une capture d'écran** (ADR 0017) : écran « Capture d'écran »
  dans l'onglet Accueil. Sans image : pictogramme, phrase, bouton
  « Choisir une capture » (sélecteur de photos d'Android), rappel du
  partage depuis la galerie ou WhatsApp. Pendant la lecture, le radar et
  « Lecture de l'image… ». Ensuite, **avant tout verdict** : l'image en
  petit, « QR code dans l'image » et « Vérifier le QR code » s'il y en a
  un, puis « Texte lu dans l'image » dans un champ modifiable, « Corrigez
  une lettre mal lue avant de vérifier » (en orange « Lecture difficile »
  si la lecture est peu sûre) et le grand bouton « Vérifier ce texte »,
  fixé en bas de l'écran (le champ capte les gestes de défilement).
  Aucun texte, image trop lourde ou illisible : message plein écran et
  « Choisir une autre image ».
- **Scanner de QR code** (ADR 0003) : plein écran au-dessus des onglets,
  scanner de `flutter_zxing` à l'accent turquoise, titre « Scanner un QR
  code », consigne « Visez le QR code. Le lien sera vérifié, jamais
  ouvert. », lampe, zoom, mise au point au toucher, « photo » de la
  galerie, croix. Pas de fiche de résultat : le texte lu part vers
  l'analyse (ou l'écran « QR code lu » s'il y a plusieurs liens). Réseau
  Wi-Fi ou code vide : fiche d'explication (pictogramme, titre, phrase,
  « Scanner un autre code », « Fermer »), qui défile si le texte est
  grossi.
- **Vérifier un fichier APK** (ADR 0016) : écran « Fichier APK » dans
  l'onglet Accueil. Sans fichier : pictogramme Android, phrase « lue sans
  l'installer », bouton « Choisir le fichier APK » (sélecteur de fichiers
  d'Android), rappel du partage depuis WhatsApp. Pendant l'examen, le
  radar de l'analyse. Résultat comme celui d'un lien : verdict en grand,
  carte de l'appli (icône lue dans le fichier, nom, version, taille,
  « Examinée sans être installée »), « Pourquoi ? » avec les pouvoirs
  d'abord (« Vole l'argent mobile », « Contrôle l'écran », « Lit vos
  SMS »…), puis l'origine (« Hors du Play Store »), « Que faire ? »
  (« N'installez pas », interdit en rouge), limites repliées ; en mode
  expert, détails techniques (identifiant, version d'Android visée,
  certificat, permissions). « Choisir un autre fichier » en bas. Fichier
  trop gros ou erreur : message plein écran, sans verdict.
- Barre de navigation blanche, filet en haut, onglet actif en turquoise.
- **Onglets** Historique, Conseils, Paramètres : grand titre à gauche
  (`TabAppBar`) ; contenus en cartes groupées (`GroupedCard`, `CardRow`),
  petits titres gris au-dessus (`GroupLabel`).
- **Historique** : une carte par jour, pastille ronde pleine du niveau.
- **Conseils** : vignettes blanches de même hauteur (`TileGrid`) ; « Déjà
  piégé ? » en rouge plein.
- **Partage** et **refus** : pictogramme dans un disque plein entouré d'un
  halo (`HaloIcon`), barré pour un refus.
- **Présentation** : illustration à halos, titre et texte centrés,
  « Écouter » à chaque étape, points dans une carte, points de
  progression ; fond blanc.

## Typographie

Plus Jakarta Sans (03/12/2026, à la place de Poppins et Inter), embarquée
sous SIL Open Font License 1.1 : titres en ExtraBold (800), boutons et
titres de cartes en Bold (700), texte courant en Medium (500) — le
Regular est trop fin en petite taille et ne passait plus les mesures de
contraste. Aucune police n'est téléchargée au lancement.

## Logo

Bouclier turquoise et maillon de chaîne. Sur fond clair, le maillon passe en
bleu nuit et le bouclier en turquoise foncée (`safelink_mark_on_light.svg`),
sinon il disparaît sur le blanc. Toutes les variantes sont générées par
`tools/generate_brand_assets.py`.

## Navigation

Quatre onglets : Accueil, Historique, Conseils, Paramètres. Pas d'onglet
« Alertes » (aucune alerte temps réel sans serveur) ni « Profil » (aucun
compte).

## Bouton Retour

1. Il ferme d'abord l'écran ouvert dans l'onglet courant (par exemple
   « À propos » revient à « Paramètres »).
2. À la racine d'un onglet, il revient aux onglets visités précédemment, du
   plus récent au plus ancien, puis à l'Accueil. Chaque onglet n'apparaît
   qu'une fois dans cet historique, pour éviter les allers-retours.
3. Sur l'Accueil, un premier appui affiche « Appuyez de nouveau sur Retour
   pour quitter SafeLink » ; un second appui dans les 2 secondes ferme
   l'application. Changer d'onglet entre-temps annule la demande.

Un écran ouvert depuis un autre s'ouvre **dans le même onglet**, sous lui
(`context.goBelow`, `app/lib/app/routes.dart`) : on ne change d'onglet
qu'en touchant la barre de navigation. L'aide existe donc sous l'Accueil
(`/accueil/aide`, ouverte par « ? » et « Vérifier sans ouvrir SafeLink »)
et sous les Paramètres (`/parametres/aide`) ; ses liens « Conseils » et
« Confidentialité » s'ouvrent sous elle. Exemple : Accueil › « Vérifier
sans ouvrir SafeLink » › Conseils › une fiche, puis Retour : la liste des
conseils, l'aide, l'Accueil.

Logique : `app/lib/app/tab_history.dart` et `app/lib/app/shell.dart` ;
tests : `app/test/app/back_navigation_test.dart`, qui simulent le bouton
Retour exactement comme Android l'envoie à Flutter.

## Images d'abord, mots simples

Le public visé lit peu. L'application parle donc d'abord par images, par
couleurs et par la voix ; les phrases et le vocabulaire technique ne sont
montrés qu'à qui le demande.

- **Mode simple (par défaut)** : verdict en grand, raisons et gestes en
  pictogrammes avec deux à cinq mots ; un appui sur une vignette montre la
  phrase complète. Sources, vérifications et limites sont repliées sous
  « Voir les explications » ; les détails techniques sont absents.
- **Mode expert** (Paramètres) : tout est déplié, avec la gravité de
  chaque indice, la confiance et les détails techniques.
- **Verdict** : jauge en demi-cercle du vert au rouge dont l'aiguille
  rejoint le niveau, pictogramme dans un disque de couleur qui rebondit,
  mot d'alerte (« Danger ! », « Attention ! », « Prudence », « Rien de
  suspect », « Illisible »), libellé précis et phrase simple. Le téléphone
  vibre en cas de danger ou d'alerte.
- **« Écouter »** : la voix du téléphone lit le verdict, les raisons et
  les gestes en mots courts, sans connexion ; un second appui arrête.
- **Aperçu du lien** : photo de la page dans un cadre de téléphone
  (ADR 0011), aussi pour le premier lien d'un message. Pour un lien
  raccourci, carte « Ce lien raccourci mène à : » avec la vraie
  destination, son verdict en image et « Voir ce site en détail »
  (ADR 0012) ; le verdict en grand prend le plus grave des deux.
- **Mouvement** : les blocs du résultat arrivent l'un après l'autre ;
  l'analyse montre un radar qui tourne et les étapes « Sur le téléphone »
  puis « En ligne ». Si Android demande de réduire les animations, tout
  est affiché d'emblée.
- **Accueil** : bouclier animé, un seul champ « Lien ou message », grands
  boutons « Coller » et « Vérifier » (les vignettes « Lien » et « Message »
  ont été remplacées par ce champ unique le 02/12/2026).

## Comptes et console d'administration (08/12/2026)

- « Mon compte » en tête des Paramètres : avatar à l'initiale, nom et
  adresse, ou « Se connecter ou créer un compte » avec « Facultatif ».
- Connexion et création sur le même écran (choix en haut), code à 6
  chiffres dans un champ numérique, « Mot de passe oublié ? »,
  « Continuer avec Google » sous un séparateur « ou ». Retour remonte
  d'une étape avant de quitter l'écran.
- Console : cinq onglets défilants ; pastille rouge du nombre à examiner
  sur « Signalements » ; indicateurs en tuiles (le « À examiner » en
  couleur s'il en reste) ; graphiques à barres dessinés par l'appli, avec
  légende et total lus par TalkBack ; éléments toujours neutralisés
  (`site[.]com`, numéros groupés par deux). Les actions graves (refus,
  retrait, suppression d'un compte, nouvelle notification) demandent une
  confirmation.

## Contenus gérés depuis la console (08/12/2026, ADR 0037)

- Accueil : bandeaux en tête, pastille ronde colorée + titre + texte ;
  maintenance (orange) et mise à jour nécessaire (rouge) restent tant que
  le réglage est actif ; annonces (bleu, ou rouge si « importante ») avec
  une croix « Fermer l'annonce ».
- Alertes : punaise devant le niveau d'une alerte épinglée ; dans la
  fiche, puces « Épinglée » et « Jusqu'au … ».
- Console, onglet « Contenus » : trois sections à icône (Arnaques du
  moment, Annonces, Réglages à distance) avec une phrase qui dit où et
  quand le contenu apparaît ; listes avec menu Modifier, Retirer ou
  Republier.

## Console modernisée (08/12/2026, ADR 0036)

- En-tête en dégradé de la couleur principale : photo du membre, « Bonjour,
  … », rôle, « N signalement(s) attendent votre examen » et bouton
  « Examiner » (onglet Signalements), illustration « alerte » ou
  « bouclier » quand rien n'attend.
- Onglets avec icône ; pastille rouge sur Signalements.
- Tuiles : pastille ronde colorée de l'icône, valeur en gras, libellé, et
  flèche d'évolution (▲ vert, ▼ rouge, = gris) ; TalkBack lit « …, 20 % par
  rapport à la période précédente ».
- Sections à icône ; opérateurs avec pastille à l'initiale aux couleurs de
  la marque ; colonnes « jour de la semaine » et « heure » (la plus haute
  en couleur pleine).
- Bouton « Exporter » (barre du haut) : signalements ou statistiques en
  CSV.
- Modérateur : « Console de modération », trois onglets.

## Profil, points et badges (08/12/2026, ADR 0035)

- En-tête du profil : photo (ou initiale) cerclée de la couleur du niveau,
  bouton appareil photo pour la changer ou la retirer (« Visible par vous
  et par l'équipe SafeLink seulement »).
- Carte du niveau : dégradé de la couleur du niveau (gris ardoise,
  sarcelle, bleu, violet, or), icône, nom du niveau, points en grand,
  barre de progression, « Encore N points pour devenir … », encouragement
  (premier signalement, signalements en attente, ou merci) et le barème en
  petit. TalkBack lit « Niveau …, N points ».
- « Mes badges » : grille de trois colonnes ; obtenus en couleur, à venir
  en gris avec un cadenas ; toucher dit comment l'obtenir.
- « Bravo ! » : fenêtre avec l'icône du niveau, « +N points », ce qui les a
  rapportés, le nouveau niveau et les nouveaux badges, puis « Grâce à vous,
  d'autres personnes éviteront cette arnaque ». Jamais au premier passage.
- Paramètres : sous le nom du compte, « Sentinelle · 69 points ».

## Alertes « photo » (08/12/2026, ADR 0034)

- Feuille « Signaler » après une capture vérifiée : « La capture d'écran
  (numéros floutés) » en premier, avec la phrase « Les autres verront
  l'arnaque telle que vous l'avez reçue ». Choisie, l'image floutée est
  montrée (240 dp de haut, entière) avec le conseil de choisir un autre
  élément si un détail privé reste visible.
- Voile : flou large puis gris clair presque opaque, coins arrondis, un
  quart de hauteur de marge autour des chiffres.
- Alertes : vignette du haut de la capture (160 dp dans la liste, 420 dp
  dans la fiche), pictogramme « agrandir » en bas à droite ; toucher
  ouvre la capture en plein écran, à agrandir avec les doigts. TalkBack
  lit « Capture de l'arnaque, numéros floutés ». Capture publiée sans
  image : le texte lu en bulle, comme un message.
- Console : capture sous l'élément du signalement ; « Publier aussi la
  capture » dans la fenêtre de validation, avec ce qui justifie de la
  décocher.

## Alertes compactes et leur fiche ; Paramètres réordonnés (08/12/2026)

Demandes du porteur : alertes « présentées tel que ça a été analysé »,
compactes mais comprises dès la première vue, fiche complète au toucher ;
console, déconnexion et suppression du compte dans les Paramètres.

- Carte compacte : bande de couleur du niveau, étiquette « Danger » ou
  « Attention », type et ancienneté (« il y a 2 h »), titre, puis
  l'élément dans sa forme d'origine : lien neutralisé en monospace (site,
  puis chemin en plus petit), message en bulle de discussion (3 lignes),
  appli en tuile d'initiales avec son nom entre guillemets, numéro en
  grand groupé par deux, document en carte de fichier. En bas : « Signalé
  par N personnes » (signalements + « Je l'ai reçu aussi »). Filtres par
  type seulement s'il y en a au moins deux.
- Fiche (`/alertes/:id`) : en-tête teinté par le niveau ; « Tel qu'il a
  été reçu » (message) ou « Ce qui a été signalé » ; phrase par phrase,
  « Pourquoi c'est une arnaque » et « Ce qu'il faut faire » refaits sur le
  téléphone par le moteur de SafeLink, avec les mots des résultats ;
  conseils fixes pour un numéro ou une appli. Boutons « Je l'ai reçu
  aussi » (une fois, retenu sur le téléphone) et « Prévenir un proche »
  (texte d'alerte neutralisé et lien du Play Store).
- Paramètres : Mon compte, Console d'administration (pastille du nombre à
  examiner), Mes données, Vérifications, Voix et affichage, Notifications,
  Raccourcis ; Aide et informations, Partager SafeLink ; « Supprimer mon
  compte » (contour rouge) puis « Se déconnecter », seulement avec un
  compte connecté. La console est à `/parametres/administration`.
- Mot de passe à saisir deux fois (création et nouveau mot de passe) :
  message sous le second champ, bouton grisé tant qu'ils diffèrent.

## Onglet Alertes et Paramètres en rubriques (08/12/2026)

Demandes du porteur : alertes de la communauté dans la barre du bas, bouton
Retour correct sur leur écran, menu Paramètres moins touffu.

- Barre du bas : Accueil, Alertes, Historique, Conseils, Paramètres. Les
  libellés peuvent être réduits jusqu'à 75 % pour tenir sur une ligne sur un
  écran de 320 dp (`AppShell.minNavigationTextScale`).
- L'ancien lien « Voir les alertes » ouvrait l'écran dans l'onglet Accueil
  depuis les Paramètres : Retour ramenait à l'Accueil. L'onglet supprime ce
  saut.
- Paramètres : menu de six rubriques avec une ligne de résumé chacune, plus
  « Faire connaître SafeLink » ; chaque rubrique est un écran
  (`/parametres/verifications`, `voix-affichage`, `notifications`,
  `raccourcis`, `donnees`, `infos`). Aide, Confidentialité, À propos et
  l'espace administrateur sont sous `/parametres/infos/…`, pour que Retour
  remonte d'un écran à la fois.

## Signalements et alertes de la communauté (08/12/2026)

- Le bouton « Signaler aux autres utilisateurs » n'apparaît que sous un
  résultat « danger » ou « attention » qui contient un élément à signaler,
  et seulement si le serveur est configuré.
- La feuille dit d'abord que l'équipe vérifie avant d'alerter, puis
  propose l'élément (choix par boutons radio, le plus utile en premier :
  lien, numéro, document, extrait masqué), le motif deviné et modifiable,
  un commentaire facultatif (« N'écrivez ni votre nom ni votre numéro »)
  et ce qui part, en une phrase.
- Dans les alertes, les liens sont neutralisés (`site[.]com`) et ne sont
  jamais cliquables ; les numéros sont groupés par deux.
- Texte d'alerte proposé à l'administrateur : prudent (« signalé comme
  suspect », « ne payez rien, ne donnez aucun code »), jamais de
  promesse ; il le relit et peut le modifier. La notification est
  proposée, mais décochée si une alerte est déjà partie dans les dernières
  24 heures, pour ne pas lasser.

## « Faire connaître SafeLink » en image (08/12/2026)

Demande du porteur : un visuel au format WhatsApp avec un message, et non
plus du texte seul. Trois propositions rendues avec la charte (nuit carré,
clair carré, nuit Statut) ; choix du porteur : **style clair**, **carré et
Statut au choix**, message validé tel quel (avec 👋 et 👉). Feuille
« Faire connaître SafeLink » : choix Discussion / Statut, aperçu exact,
message affiché, « Envoyer » ouvre le partage du système avec l'image et le
message en légende (`EXTRA_TEXT`, lu par WhatsApp). L'image reste claire
quel que soit le thème de l'appli. Rien de promis : « Un deuxième avis
avant d'agir ».

## Accueil et documents (08/12/2026)

Demande du porteur : « Vérifier sans ouvrir » n'est pas une fonction mais
une façon de s'en servir ; « Vérifier mes applis » est une fonction phare ;
« capture » devient « photo » ; ajouter les documents. Accueil : sous
« Plus rapide », « Vérifier mes applis » en carte large teintée (Android),
puis les tuiles QR code, photo, APK, document (Mac : photo, document) ;
l'astuce « vérifiez sans ouvrir SafeLink » en ligne discrète, vers l'aide.
Résultat d'un document : verdict du document (« Ce document est dangereux.
Ne l'ouvrez pas… »), carte « Le fichier » (nom, vrai type, pages, taille,
« Lu sans être ouvert », éléments relevés), puis phrase par phrase et
liens. Sans texte : verdict du fichier seul sur l'écran Document.

## Phrase par phrase (07/12/2026)

Demande du porteur : analyser et comprendre les phrases entières, puis
souligner et interpréter, au lieu de mots isolés. Section « Phrase par
phrase » juste sous le verdict : chaque phrase en cause, entre guillemets
(codes et numéros masqués, sommes visibles et jamais coupées), avec une
barre de couleur selon sa gravité, son sens en gras (« Ici, on vous
demande… ») et « Aussi : … » pour ses autres signes. Phrases citées
écartées ; phrases d'indice faible montrées seulement si le message est
jugé suspect ou dangereux. Sur une capture annotée, la phrase entière est
encadrée (sens en légende) et la section n'est pas répétée ; un texte lu
sans ponctuation sur plusieurs lignes garde des cadres précis.

## Verdict clair en tête (07/12/2026)

Demande du porteur : après le mot d'alerte, « un verdict ou avis clair »,
et non un texte sur la méthode (« Niveau le plus sévère entre le texte et
ses liens… »). Sous la pastille, toujours la phrase simple du verdict
(« Ce message cache peut-être un piège. »), en gras, **dans les deux
modes** ; puis « Vous avez bien fait de vérifier avant d'agir » (Danger,
Attention). En mode expert seulement, le libellé technique (« Lien
suspect ») et sa précision suivent en petit, en gris — sauf pour la
synthèse d'un message et de ses liens, dont le libellé et la précision
décrivent la méthode (`VerdictPresentation.technicalInHero = false`).

## Ton des textes : rassurer sans promettre (03/12/2026)

Demande du porteur du projet : des textes « plus rassurants, sans
affirmation de sécurité à 100 % », et une présentation où cela se sent.

- **SafeLink est un deuxième avis** : il aide à décider, la personne garde
  la main. Jamais « sûr », « sans danger », « sans risque », « fiable »,
  « protégé » ni « 100 % » pour qualifier un lien, un message ou une appli.
- **Rien trouvé = une phrase calme, puis une limite concrète** : « Aucun
  signe d'arnaque trouvé. Si on vous demande un code ou de l'argent,
  vérifiez d'abord. » plutôt qu'un vague « Restez prudent quand même ».
- **Danger ou Attention : féliciter le bon réflexe** (« Vous avez bien
  fait de vérifier avant d'agir. ») et donner un geste simple, sans
  affoler.
- **« SafeLink ne peut pas conclure »** plutôt que « Impossible de
  savoir ».
- **Victime** : « Ce n'est pas votre faute » avant « Agissez vite ».
- **Présentation** : « Un deuxième avis, pas une garantie » (au lieu de
  « Ce que SafeLink ne peut pas promettre »), « vérifier, ce n'est pas
  cliquer », « Vos messages restent chez vous », et « Gratuit et sans
  publicité · Une appli de FasoSoft ».
- Contrôle automatique : `result_summary_test.dart` (« aucun libellé ne
  promet la sécurité ») refuse ces mots dans les verdicts, phrases simples,
  voix, aide, présentation et « À propos », et exige une limite dans chaque
  phrase « rien trouvé ».

## Analyse et résultats

- Première ouverture : trois étapes (mission, limites, confidentialité),
  puis l'Accueil. Rien n'est demandé : ni compte, ni autorisation.
- Accueil : un seul champ « Lien ou message », « Coller », « Vérifier ».
  SafeLink décide seul (`requestForInput`) : un lien seul, avec ou sans
  `https://`, ponctuation autour permise, ou une autre adresse
  (`mailto:`, `tel:`…) est analysé comme lien ; tout le reste comme
  message, liens compris (un message avec plusieurs liens est analysé en
  entier, sans demander lequel). Le presse-papiers n'est lu qu'à l'appui
  sur « Coller ». Quand `https://` est ajouté d'office, l'adresse
  réellement analysée est affichée sous le champ.
- Pendant l'analyse : radar animé, sans pourcentage inventé, « Analyse en
  cours… » et la liste des étapes réellement faites, chacune à venir
  (cercle vide), en cours (petit indicateur) ou faite (coche verte) :
  « Lecture de l'adresse » (ou « du message »), « Recherche d'imitations
  et de pièges » (« des pièges dans le texte »), puis, si internet est
  consulté, « Recherche de la vraie adresse » (lien raccourci), « Listes
  de sites dangereux », « Âge du site ». Une étape n'est cochée que
  lorsqu'elle est finie. Pas de « Sur le téléphone » ni d'« En ligne » à
  l'écran (demande du porteur, 28/11/2026) ; en mode expert, une ligne dit
  ce qui est envoyé et à qui. En cas d'erreur : aucun résultat affiché,
  bouton « Réessayer ».
- Verdict : libellé, icône et couleur disent la même chose ; un libellé
  rassurant est toujours accompagné de sa limite (« Cela ne garantit pas
  que le lien soit sûr. »). La confiance est lue par TalkBack et affichée
  en mode expert.
- Ordre des sections : verdict, adresse avec
  le domaine enregistré en gras, **nature du lien** (pictogramme, titre
  court « Fichier Google Drive », phrase, mise en garde ; orange pour une
  imitation, une application à installer ou une adresse IP), aperçu de la
  page, « Pourquoi ce résultat ? », « Que faire ? », puis les explications
  (repliées en mode simple) et, en mode expert, les « Détails
  techniques ». « Écouter » lit aussi la nature du lien.
- Message : carte « Dans ce message » (liens, numéros, codes à composer,
  sommes d'argent, chacun avec son pictogramme), sous le verdict. Chaque
  numéro (trois au plus, puis « Et 2 autres numéros ») a sa ligne : sa
  nature en mots (« Numéro mobile Moov », « Numéro fixe du Burkina »,
  « Numéro étranger (Côte d'Ivoire) », « Numéro inconnu au Burkina ») et,
  dessous, le numéro masqué au milieu (`70 •• •• 56`), jamais lu par
  « Écouter ». Avec un mobile, une ligne grise rappelle que l'opérateur
  indique qui a fourni la puce, pas qui s'en sert.
- Message : bandeau « Synthèse : <niveau> » au niveau le plus sévère entre
  le texte et ses liens, puis le verdict du texte, ses indices et chaque
  lien repéré avec son propre résultat, ouvrable en détail.
- Jamais de bouton « Ouvrir le lien ». « Copier le résumé » ne recopie ni
  le texte du message ni les extraits ; les liens y sont masqués.
- **« Partager le résultat en image »** (lien, message, fichier APK ;
  issue #75) : feuille « Image à partager » avec l'aperçu exact de l'image,
  qui défile, puis « Partager » toujours visible en bas (menu de partage
  d'Android, SafeLink retiré de la liste). L'image, 1 080 px de large, toujours en thème clair et à taille
  de texte fixe : logo et date, verdict en grand sur fond teinté, « Le vrai
  site » en gras (domaine seul, sans lien cliquable), ou « Message reçu »
  avec les domaines des liens et les numéros masqués, ou « L'appli » et son
  nom ; trois raisons et trois gestes au plus en pictogrammes ; « SafeLink,
  gratuit et sans publicité. Vérifiez avant de cliquer. » Ni texte du
  message, ni chemin de lien, ni numéro complet.
- **« Signaler l'arnaque »** (issue #76, ADR 0018), sous « Que faire ? »,
  seulement si des indices ont été relevés : « Signaler le lien à Google »
  (lien le plus grave, sans paramètres) et « Signaler à Alerte-BCLCC »
  (lien, message, APK ; plateforme officielle du Burkina). Une fenêtre
  explique d'abord que c'est l'utilisateur qui envoie le signalement et que
  l'adresse est copiée ; « Ouvrir la page » ouvre la page officielle dans
  le navigateur, jamais le lien suspect.
- **« Ce résultat est faux ? »** (bouton texte, en bas) : montre le
  contenu exact d'un e-mail (type d'analyse, verdict, noms de sites, codes
  des indices, versions), puis « Écrire l'e-mail » ouvre l'appli d'e-mail.
  Écrit à contact@fasosoft.com, l'adresse de contact du projet, aussi
  affichée dans « À propos ».
- **« Arnaques du moment »** (issue #79) : section en tête de l'onglet
  Conseils et ligne « Arnaque du moment » sous « Plus rapide » à l'Accueil
  (la plus récente), seulement avec un fichier de données reçu de moins de
  120 jours (ADR 0019). Fiche : pictogramme orange, titre, « Signalée le … ·
  source », « Écouter », résumé, « Comment la reconnaître », conseil, puis
  « Vérifier maintenant ». Ouverte dans l'onglet courant. Paramètres :
  « Prévenir des nouvelles arnaques » (désactivé par défaut, visible avec
  la vérification en ligne) ; notification « Nouvelle arnaque signalée »
  appli fermée (ADR 0020).
- **« Signaler un problème »** (issue #77) : ligne des Paramètres
  (« Informations ») et bouton texte sous « Réessayer » quand l'analyse
  n'a pas abouti ; même fenêtre, e-mail avec seulement les versions de
  SafeLink et d'Android et l'endroit. Caché comme le précédent.
- Textes : apostrophe typographique (’) et espaces avant « : ; ? ! ».

## Vérification en ligne

- Activée par défaut (ADR 0013) : la dernière étape de la présentation
  l'annonce (« Vérification en ligne activée ») avec « Continuer » ou
  « Rester hors ligne » ; interrupteur dans les paramètres. La réactiver
  depuis un résultat (« Activer ») relance l'analyse affichée.
- Sans connexion : bandeau « Pas de connexion — Vérifié seulement sur le
  téléphone » en haut du résultat, avec « Réessayer ».
- Pendant la consultation : « Vérification en ligne… » et « Seul le nom du
  site est envoyé, de façon chiffrée. »
- Section « Vérifications en ligne » : Quad9 et Cloudflare (« Non
  signalé », « Signalé comme malveillant », « Pas de réponse »), date de
  création du domaine avec son âge, existence du nom, et le nom
  effectivement envoyé.
- Sans réponse : « Aucun service n'a répondu : vérifiez votre connexion »
  et « Réessayer » ; le résultat local reste affiché.
- Section « Ce qui a été vérifié » : chaque contrôle avec son issue (coche
  verte ou indice), pour qu'un résultat sans alerte montre ce qui a été
  examiné.

## Historique

- Désactivé tant que l'utilisateur n'a pas choisi. Le choix est proposé
  sous le résultat (« Garder vos vérifications ? ») et dans l'onglet
  Historique ; « Activer » enregistre aussi la vérification affichée.
- Sous chaque résultat enregistré : « Enregistrée dans l'historique, sans
  le texte du message », « Retirer », et « Garder aussi le texte du
  message » (ou « le lien complet ») après un avertissement.
- Liste groupée par jour ; filtres « Tous / Liens / Messages », recherche
  par domaine, et volet « Niveau et période » replié par défaut pour que
  les vérifications restent visibles sur petit écran.
- Fiche : verdict, date, type, domaine, raisons enregistrées, liens d'un
  message ; « Analyser à nouveau » seulement si le contenu a été conservé ;
  suppression après confirmation.
- « Tout effacer » dans l'onglet et dans les paramètres, toujours après
  confirmation.

## Partager vers SafeLink

Depuis une autre application : appui long sur le message ou le lien,
« Partager », puis « Vérifier avec SafeLink » ([ADR 0004](adr/0004-partage-android.md)).
L'accueil et l'aide l'expliquent en trois pictogrammes ; sans « Partager »,
on copie puis on colle.

- **Rien à choisir** : un lien seul est analysé comme un lien, un texte
  sans lien comme un message, sans écran intermédiaire.
- **Écran « Partage reçu »** sinon : grand pictogramme, « Que voulez-vous
  vérifier ? », le texte reçu en citation (six lignes), puis deux grandes
  vignettes : « Tout le message » (« Le texte et ses 2 liens ») et « Le
  lien seulement » (le domaine, ou « 2 liens : choisissez-en un »). Avec
  plusieurs liens, chacun est numéroté, masqué, domaine enregistré en
  gras. « Écouter » lit la question et les choix.
- **Avertissements** en carte : message trop long (seul le début est
  vérifié), fichier joint (pas ouvert).
- **Fichier APK** partagé : examiné tout de suite sur l'écran « Fichier
  APK », sans écran intermédiaire.
- **Image** partagée (une seule) : lue tout de suite sur l'écran
  « Capture d'écran » ; plusieurs images : « Une image à la fois ».
- **Refus** : pictogramme barré (photo, vidéo, fichier, boîte vide),
  « Pas encore possible » ou « Rien à vérifier », ce que SafeLink sait
  faire, que faire à la place, « Aller à l'accueil ».
- Le partage s'ouvre dans l'onglet Accueil, même reçu depuis un autre
  onglet ; l'écran de partage est remplacé par l'analyse, Retour ramène
  donc à l'accueil.

## Conseils, aide et confidentialité

- **Conseils** : onze fiches de prévention en vignettes, la fiche
  « Déjà piégé ? Que faire » en tête et en rouge. Chaque fiche : le piège,
  les signes, que faire, en pictogrammes, avec « Écouter » et « Vérifier
  un lien ou un message ». Signalement : plateforme officielle
  Alerte-BCLCC (`alerte.bclcc.gov.bf`).
- **Aide** (bouton « ? » de l'accueil, Paramètres) : les trois gestes, ce
  que veut dire chaque couleur, ce que SafeLink ne peut pas faire.
- **Confidentialité** (Paramètres) : ce qui reste sur le téléphone, ce qui
  est envoyé et à qui (texte dans `docs/CONFIDENTIALITE.md`), ce qui
  n'arrive jamais, interrupteur de la vérification en ligne.
- **Adresse inconnue** : « Page introuvable » et retour à l'accueil.
- **Aucune attente sans fin** : chaque service en ligne a son délai, et
  toute l'étape en ligne est bornée à 45 s ; au-delà, le résultat du
  téléphone s'affiche avec « Pas de connexion ».

## Typographie

Espace insécable avant « : ; ? ! » et à l'intérieur des guillemets
(« … »), pour qu'aucun signe ne se retrouve seul en début de ligne. Les
textes de l'application (`app_fr.arb`) en contiennent ; les tests qui
cherchent un texte doivent l'écrire de la même façon (copier depuis le
fichier ARB).

## Accessibilité

- Zones tactiles d'au moins 48 × 48 dp, libellés pour TalkBack, contraste :
  vérifiés automatiquement sur chaque écran, en clair et en sombre.
- Le contenu suit librement le grossissement du texte d'Android. Seule la
  barre de navigation plafonne ce grossissement, au plus 130 %, et moins sur
  les écrans étroits, pour que « Historique » ou « Paramètres » ne se coupent
  pas au milieu du mot. Les libellés restent lus en entier par TalkBack.
- Les mises en page sont testées à 320 dp de large avec un texte à 200 %,
  en mode simple tout déplié comme en mode expert ; les règles
  d'accessibilité sont vérifiées dans les deux modes.
- Les pictogrammes sont toujours accompagnés de mots ; la jauge a un
  libellé TalkBack (« Niveau de risque : Danger »).
- Les valeurs à copier (détails techniques, contenu conservé) sont du
  texte ordinaire dans une zone de sélection (`SelectionArea`) : copiables
  par appui long, sans devenir autant de champs de saisie pour TalkBack.
- Les tests chargent les vraies polices de l'application, pour que les
  mesures de contraste et de débordement correspondent au rendu réel.
- La mesure automatique du contraste se fait à la résolution logique : un
  texte informatif de 12 px y paraît plus pâle qu'à l'écran. Les textes à
  lire (notes, points de la présentation) sont donc en 14 px au moins.

## Écarts assumés avec les maquettes initiales

| Maquette | Décision |
| --- | --- |
| Onglets « Alertes » et « Profil », cloche | Remplacés par Conseils et Paramètres ; raccourci Paramètres en haut à droite |
| Anneau de progression partiellement rempli | Interdit : aucune progression fictive ; indicateur indéterminé pendant l'analyse seulement |
| Signaux de message dans un résultat de lien | Gabarits distincts pour lien et message, avec synthèse combinée |
| Icône de partage sur le résultat | « Copier le résumé », expurgé, et « Partager le résultat en image » (issue #75), sans contenu personnel |
| Bouton « Ouvrir » sur le résultat | Absent : SafeLink n'ouvre jamais un lien analysé |

## Messages brefs en haut (09/12/2026)

- Tous les messages brefs (« toasts ») s'affichent **en haut**, sous la barre
  du haut, au-dessus des pages et des boîtes de dialogue (`TopToastHost`,
  `Toaster.of(context)` à la place de `ScaffoldMessenger.of(context)`).
- Ils laissent passer les doigts : seule leur action (« Voir ») se touche.
- Durée du `SnackBar` reprise ; pas de disparition automatique d'un message
  à action pour qui navigue au lecteur d'écran.
