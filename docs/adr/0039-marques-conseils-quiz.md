# ADR 0039 — Marques, conseils et quiz gérés depuis la console

Date : 09/12/2026. Statut : acceptée.

## Contexte

Dernière partie (4c) de l'étape 4 du plan validé le 08/12/2026 : gérer
depuis la console les marques et applis officielles, les fiches de
conseils et les questions du quiz, sans nouvelle version de l'appli.
Jusqu'ici, les marques venaient de `data/brands.json` (embarquées) ou du
fichier signé (ADR 0019), et les conseils et le quiz étaient écrits dans
l'appli.

## Décision

- **Tables** `official_brands`, `tip_sheets`, `quiz_questions` : lecture
  publique de ce qui est publié, l'équipe lit tout ; écriture seulement par
  la fonction `admin` (journalisée).
- **Marques et applis officielles : administrateurs seulement** (pas les
  modérateurs), car un domaine ou une empreinte « officiels » changent ce
  que SafeLink repère. Une source datée est obligatoire ; domaines,
  identifiants d'applis et empreintes SHA-256 sont vérifiés comme dans le
  fichier signé.
- **Ajout, jamais retrait** : l'appli complète la liste en vigueur
  (fichier signé, sinon embarquée). Même identifiant qu'une marque connue :
  domaines, mots, applis et empreintes en plus, nom, secteur et sources
  d'origine gardés (cas de Wave Business, dont l'empreinte manquait).
  Nouvel identifiant : nouvelle marque. Source de type `team` dans le
  moteur. Un domaine officiel n'est jamais déclaré sûr pour autant.
- **Conseils** : fiches ajoutées après celles de l'appli (même
  présentation, pictogrammes génériques, « Écouter » avec la voix du
  téléphone). **Quiz** : questions ajoutées à la rotation hebdomadaire.
  Conseils et quiz : administrateurs et modérateurs.
- **Hors ligne** : les dernières lignes reçues sont gardées sur le
  téléphone (`team_<table>` dans les préférences).

## Conséquences

- Serveur : migration `marques_conseils_quiz`, fonction `admin` (actions
  `marque_*`, `conseil_*`, `quiz_*`) — déployées le 09/12/2026.
- Le fichier signé et `brands.json` restent la référence relue en revue de
  code ; les ajouts de la console sont à reporter dans `brands.json` lors
  d'une prochaine mise à jour si on veut les garder dans l'appli elle-même.
