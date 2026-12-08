# ADR 0036 — Console modernisée, statistiques détaillées, modérateurs

Date : 08/12/2026. Statut : acceptée.

## Contexte

Le porteur veut une console « plus moderne avec des images et des icônes »,
des statistiques plus détaillées (choix B) et un rôle « modérateur »
(choix F).

## Décision

- **Rôles** (`app_metadata.role`) : `admin` (tout) et `moderateur`
  (signalements et alertes : examiner, valider, refuser, noter, créer,
  modifier, retirer, renvoyer la notification). Les comptes, les rôles et
  le journal restent aux administrateurs. Contrôlé trois fois : par la
  base (`is_staff()` pour lire signalements, alertes retirées et captures ;
  `is_admin()` pour les comptes et le journal), par la fonction `admin`
  (`allowedFor`) et par l'appli (onglets cachés). Un administrateur ne
  peut pas se retirer lui-même son rôle.
- **Statistiques** (`admin_stats`) : comparaison avec la période
  précédente de même durée (reçus, validés, alertes, « reçu aussi »,
  nouveaux comptes) affichée en flèches et pourcentages ; opérateur ou
  service visé (Orange, Moov, Wave, Coris, Telecel, LONAB, WhatsApp et
  Facebook, autre), deviné d'après l'élément, l'extrait et le commentaire
  (`report_operator`) ; jours de la semaine ; heures ; alertes les plus
  reçues ; examens par membre de l'équipe (administrateurs seulement).
  Toujours rien sur l'usage de l'appli.
- **Export CSV** (séparateur « ; », UTF-8 avec marque, formules
  neutralisées) des signalements (1 000 au plus) et des statistiques,
  partagé par le menu d'Android (`shareFile`, types texte seulement).
- **Présentation** : en-tête dégradé avec la photo, la salutation, le rôle,
  ce qui attend et une illustration ; onglets à icônes ; tuiles colorées
  avec tendance ; titres de section à icône ; pastilles d'opérateur aux
  couleurs des marques ; colonnes par jour et par heure.
