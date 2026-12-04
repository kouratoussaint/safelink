# 0027 — Capture annotée, partage de ce qui a été vérifié, historique de « Mes applis »

- Statut : **accepté** le 04/12/2026 (demandes du porteur).

## Contexte

Trois remarques du porteur après essai de la version 0.1.0 :

1. Le rapport de « Mes applis » était oublié à la fermeture de l'écran
   (ADR 0024 : « rien n'est enregistré »). Il veut le garder.
2. Une capture d'écran passait par une zone de texte à relire avant la
   vérification. Il demande de vérifier directement et de marquer la
   capture elle-même (option 2A, choisie parmi trois).
3. L'image partagée d'un résultat ne disait pas ce qui avait été vérifié
   (ADR 0018, issue #75 : ni texte, ni chemin, ni numéro). « Il le faut
   pour qu'on sache ce qui est audité. »

Pour l'historique, il a choisi l'option 1C : dernier rapport, une ligne
par vérification et les changements depuis la précédente.

## Décision

### Historique de « Mes applis »

- Si l'historique est activé, chaque vérification devient une entrée
  `apps` de l'historique (nouveau type `HistoryKind`, même base SQLite,
  aucune migration : `content_type` vaut `apps`). En clair : niveau, verdict
  le plus grave, date, version des règles, codes des indices. Chiffré
  (`details`) : nombre d'applis, applis signalées (identifiant, nom,
  verdict, codes) et changements depuis la vérification précédente.
- Le rapport complet (faits de chaque appli, icônes en PNG) est gardé,
  chiffré, dans le champ `content` de la **dernière** vérification
  seulement ; il est retiré de la précédente à chaque nouvelle
  vérification. À l'ouverture de « Mes applis », ce rapport est relu,
  rejugé avec les règles du jour, et montré avec « Rapport enregistré.
  Vérifiez à nouveau… ».
- Changements (`AppsChanges.between`) : appli installée, désinstallée,
  **signature changée** (certificat différent qu'Android ne présente pas
  comme une rotation de clé : la copie a été remplacée), et nombre de mises
  à jour.
- Historique non activé : le rapport propose « Garder ce rapport ? »
  (activer l'historique, puis enregistrer). Rien n'est écrit avant.
- Historique : filtre « Applis », recherche dans les noms et identifiants,
  fiche avec applis signalées, changements et « Ouvrir le rapport
  complet ».

### Capture annotée

- `CaptureReader.kt` renvoie aussi chaque mot lu par Tesseract (ligne,
  cadre, confiance ; 3 000 mots au plus).
- Le texte vérifié est rebâti à partir de ces mots (mêmes règles que
  `tidyRecognizedText`), ce qui relie chaque caractère à un mot.
- La vérification démarre dès la lecture. Le résultat montre, sous le
  verdict, la carte « Sur la capture » : l'image, un cadre coloré (niveau)
  et numéroté autour de chaque passage relevé (indices du texte avec leur
  position, liens au moins « Incertain »), la légende, « Agrandir la
  capture » (zoom) et « Corriger le texte lu » (le texte corrigé est
  revérifié, la capture et l'entrée d'historique sont reprises ; les
  passages sont cherchés dans le texte lu sans tenir compte des espaces
  ni des majuscules). Lecture peu sûre (confiance < 60) : avertissement.
- Sans texte lu mais avec un QR code, l'écran du QR code reste comme
  avant. Une capture avec plusieurs liens est vérifiée comme un message
  (plus de choix d'un lien).
- L'image reste en mémoire (pièce jointe de la demande) ; elle n'est ni
  enregistrée ni envoyée. L'historique garde le résultat, jamais l'image.

### Image partagée

- Elle montre désormais « ce qui a été vérifié » : lien
  (`displayUrl`, valeurs privées des paramètres masquées), message (liens
  masqués de même, 600 caractères au plus), capture annotée, ou nom de
  fichier, identifiant et version d'un APK.
- Une image n'a pas de lien cliquable. La feuille de partage propose
  « Montrer ce qui a été vérifié » (activé par défaut, avec l'avertissement
  qu'un message peut contenir des informations personnelles), pour le
  retirer avant de partager.
- « Copier le résumé » et les e-mails de signalement ne changent pas.

## Conséquences

- Remplace les passages de l'ADR 0024 (« rien n'est enregistré ») et de
  l'ADR 0018 / issue #75 (contenu de l'image) sur ces points.
- La page de confidentialité en ligne (fasosoft.com) doit être mise à jour
  par le porteur ; la déclaration Data safety ne change pas (rien ne quitte
  le téléphone).
- Taille : un rapport complet pèse quelques centaines de Ko (icônes de
  72 px), une seule fois.

## Complément du 04/12/2026 (après essai sur une vraie capture)

Sur une fausse alerte de virus lue dans un navigateur, l'indice « Se
présente comme une société » couvrait toute la page : le texte lu n'avait
pas de point, et la règle prenait la « phrase » entière où la marque est
citée. Désormais :

- moteur : quand aucune expression d'usurpation n'est trouvée, le passage
  relevé est le **mot** qui nomme la marque (« Google »), plus la phrase ;
- capture : un passage de plus de 140 caractères n'est pas marqué (il
  reste expliqué sous le résultat) ; un lien seulement « Incertain » n'est
  pas marqué pour lui-même (ses indices précis le sont).
