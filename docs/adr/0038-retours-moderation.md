# ADR 0038 — Retours dans la console, modération des photos, alertes dans l'analyse

Date : 08/12/2026. Statut : acceptée.

## Contexte

Étape 4b du plan validé par le porteur (« gérer tout depuis la console ») :
les retours « Ce résultat est faux ? » arrivaient par e-mail (ADR de
l'issue #76), les photos de profil (ADR 0035) n'avaient pas de modération,
et les alertes publiées par l'équipe n'étaient pas utilisées pendant
l'analyse.

## Décision

- **Retours « Ce résultat est faux ? »** : quand le serveur est configuré,
  le bouton ouvre une feuille qui montre ce qui part (type, verdict, noms
  de sites, codes des indices), propose « SafeLink s'inquiète pour rien »,
  « SafeLink n'a pas vu le danger » ou « Autre chose » et un commentaire
  facultatif, puis l'envoie à la fonction `retour`. Jamais un lien entier,
  un texte de message ni un numéro ; le serveur masque les numéros et
  e-mails du commentaire. 10 retours par installation et par jour
  (empreinte salée, comme les signalements). L'e-mail reste possible en
  cas d'échec, et seul chemin sans serveur.
- **Console, onglet « Modération »** (administrateurs et modérateurs) :
  retours « à traiter » / « traités » (note de l'équipe facultative,
  action `retour_traiter` / `retour_rouvrir`) ; photos de profil récentes
  (`admin_avatars`) avec « Retirer la photo » (`photo_retirer` : fichier
  effacé, profil remis sans photo ; les points ne changent pas). Toutes
  les actions vont au journal.
- **« Signalé par la communauté »** : pendant l'analyse d'un lien ou d'un
  message, les liens (même site, chemin compris, paramètres ignorés) et
  les numéros (8 derniers chiffres) sont comparés aux alertes publiées,
  déjà chargées sur le téléphone. Une correspondance ajoute une carte sous
  le verdict, qui ouvre la fiche de l'alerte. Rien ne part au serveur pour
  cette comparaison, et le verdict du moteur ne change pas : la détection
  reste réelle, la carte est une information en plus.

## Conséquences

- Serveur : migration `retours_moderation` (table `feedback` lisible par
  l'équipe seulement, `feedback_last_day`, `admin_avatars`, photos de
  profil lisibles par les modérateurs, cible `feedback` au journal),
  fonctions `retour` (nouvelle) et `admin` — déployées le 08/12/2026.
- Page de confidentialité : mentionner que les retours « résultat faux »
  sont reçus par l'équipe (mêmes données que l'ancien e-mail, plus un
  commentaire masqué).
