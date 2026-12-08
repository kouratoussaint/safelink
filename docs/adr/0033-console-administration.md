# ADR 0033 — Console d'administration

Date : 08/12/2026. Statut : acceptée.

## Contexte

Le porteur demande « une vraie console d'administration complète, pas
seulement quelques fonctionnalités, vraiment complète en statistiques et
fonctionnalités », ouverte par la connexion au compte (ADR 0032). Choix du
porteur : statistiques **des signalements et des comptes seulement**, rien
sur l'usage de l'appli (la promesse « sans pistage » reste entière).

## Décision

Console dans SafeLink (`/parametres/compte/administration`), cinq onglets :

- **Tableau de bord** (période 7, 30 ou 90 jours) : à examiner, reçus
  aujourd'hui et sur la période, taux de validation, délai moyen d'examen,
  alertes actives et notifiées, comptes (total, nouveaux sur 7 jours,
  actifs), plus ancien signalement en attente ; graphiques par jour
  (signalements reçus et examinés, nouveaux comptes) ; répartitions par
  type, motif et avis de SafeLink ; éléments les plus signalés.
- **Signalements** : filtres (à examiner, validés, refusés, tous ; type),
  recherche, nombre de fois où le même élément a été signalé, note
  interne, valider (titre, texte, niveau, notification), refuser (avec
  note, aussi en lot), rouvrir. Valider un signalement valide aussi les
  autres signalements en attente du même élément.
- **Alertes** : actives ou retirées ; nouvelle alerte écrite à la main
  (type, élément, titre, texte, niveau, notification) ; modifier ;
  renvoyer la notification ; retirer ; republier.
- **Comptes** : recherche ; nom, adresse, date de création, dernière
  connexion, nombre de signalements, Google, administrateur, non confirmé,
  bloqué ; rendre ou retirer administrateur, bloquer, débloquer,
  supprimer. Aucune de ces actions sur son propre compte.
- **Journal** : qui a fait quoi et quand (`admin_log`).

Serveur : fonctions SQL `admin_stats`, `admin_reports`, `admin_users`
(`security definer`, refusées sans le rôle `admin`) pour les lectures ;
fonction `admin` pour toutes les actions, chacune inscrite au journal. La
fonction `publier` reste en place pour les versions déjà installées.

## Conséquences

- Aucune donnée nouvelle n'est collectée auprès des utilisateurs : les
  statistiques sont calculées sur les signalements et les comptes déjà
  gardés.
- Les comptes bloqués ne peuvent plus se connecter ; leurs signalements
  restent.
- Les graphiques sont dessinés par SafeLink (pas de bibliothèque de
  graphiques ajoutée).
