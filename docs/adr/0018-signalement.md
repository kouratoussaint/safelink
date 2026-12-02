# 0018 — Signaler une arnaque et un résultat faux

- Statut : **accepté** le 01/12/2026 (issue #76, lot J).

## Contexte

Après un verdict inquiétant, l'utilisateur ne sait pas à qui le dire. Le
signaler aide les autres : une page signalée à Google est ensuite bloquée
par Chrome et Android ; au Burkina, la plateforme officielle Alerte-BCLCC
reçoit les plaintes pour cybercriminalité. Les conseils « Déjà piégé ? »
la citaient déjà, sans moyen de s'y rendre.

Deux principes de SafeLink pèsent ici : SafeLink **n'ouvre jamais un lien
analysé**, et **n'envoie rien** sans geste de l'utilisateur.

Un résultat peut aussi être faux (arnaque non vue, site honnête jugé
inquiétant). Les règles ne s'améliorent que si ces erreurs remontent.

## Décision

- **« Signaler l'arnaque »**, sous « Que faire ? », seulement quand
  SafeLink a relevé des indices (niveau « Danger » ou « Attention », ou
  « Incertain » avec au moins un indice autre qu'une simple information) :
  pas d'invitation à signaler un site honnête.
  - **« Signaler le lien à Google »** (lien, ou lien le plus grave d'un
    message) : page officielle de Google Safe Browsing,
    `https://www.google.com/safebrowsing/report_phish/`, avec l'adresse à
    signaler **sans paramètres ni fragment** (ils peuvent identifier la
    personne visée). L'adresse est aussi copiée, pour la coller si la page
    ne la reprend pas.
  - **« Signaler à Alerte-BCLCC »** (lien, message, APK) :
    `https://alerte.bclcc.gov.bf/`.
- **Confirmation d'abord** : une fenêtre dit ce qui va se passer (« C'est
  vous qui envoyez le signalement ; SafeLink n'envoie rien lui-même et
  n'ouvre pas le lien suspect »), avec « Annuler » et « Ouvrir la page ».
- **Deux pages seulement** : la liste est vérifiée deux fois, en Dart
  (`OfficialPages.allows`) puis en Kotlin (`OutgoingShare.isOfficial`) :
  `https`, nom de site et chemin exacts, sans identifiant ni port. Toute
  autre adresse est refusée sans rien ouvrir. Le lien analysé ne passe
  jamais par là.
- **« Ce résultat est faux ? »** sous chaque résultat (lien, message, APK)
  prépare un **e-mail** que l'utilisateur relit et envoie lui-même depuis
  son appli d'e-mail (`mailto:`). Il contient seulement : le type
  d'analyse, le verdict, les noms de sites (ou l'identifiant de l'appli),
  les codes des indices, les versions des règles et de SafeLink. Jamais
  l'adresse complète d'un lien, le texte d'un message ni un numéro. Ce
  contenu est montré avant d'ouvrir l'appli d'e-mail.
- **« Signaler un problème »** (issue #77), dans les Paramètres et sous
  « Réessayer » quand une analyse n'a pas abouti, prépare de même un
  e-mail avec seulement la version de SafeLink, celle d'Android et
  l'endroit d'où il part ; l'utilisateur décrit le problème. Jamais un
  lien, un message ni l'historique.
- Ces deux e-mails vont à l'adresse de contact du projet,
  **contact@fasosoft.com** (choisie par le porteur le 02/12/2026,
  `contactAddress`), aussi affichée dans « À propos ». Sans adresse, les
  boutons seraient cachés (`contactAddressProvider` à `null`).

## Conséquences

- Aucune permission ajoutée, aucun serveur : le signalement part du
  navigateur ou de l'appli d'e-mail de l'utilisateur, sous son contrôle.
- Le message Android `openOfficial` ne peut ouvrir que les deux pages
  ci-dessus ; `openMail` n'accepte que `mailto:`.
- Si le téléphone n'a pas de navigateur ou d'appli d'e-mail : « La page
  n'a pas pu s'ouvrir » ou « Aucune appli d'e-mail n'a pu s'ouvrir ».

## Complément du 02/12/2026

Le porteur a donné l'adresse publique de la Brigade centrale de lutte
contre la cybercriminalité, cybercrime@securite.gov.bf, **seulement pour
signaler une arnaque**. « Signaler l'arnaque » propose donc aussi « Écrire à
la BCLCC » : un e-mail montré avant d'ouvrir l'appli d'e-mail, avec le lien
sans ses paramètres et les indices relevés, et des lignes à compléter
(message reçu, expéditeur, date). SafeLink n'y ajoute ni le texte du
message ni un numéro. « Ce résultat est faux ? » et « Signaler un
problème » écrivent, eux, à l'adresse du projet, contact@fasosoft.com,
donnée par le porteur le même jour.
