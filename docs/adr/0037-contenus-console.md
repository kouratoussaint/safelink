# ADR 0037 — Contenus gérés depuis la console

Date : 08/12/2026. Statut : acceptée.

## Contexte

Étape 4 du plan validé : l'équipe doit pouvoir « gérer tout depuis la
console ». Choix E1 du porteur : les arnaques du moment sont publiées
directement dans Supabase depuis la console, sans passer par le fichier
signé du dépôt.

## Décision (étape 4a)

- **Arnaques du moment** : table `scam_alerts` (lecture publique de ce qui
  est publié). L'appli fusionne celles du fichier signé (ADR 0019) et
  celles de la console ; à identifiant égal, la console l'emporte. Créées,
  modifiées, retirées ou republiées depuis l'onglet « Contenus »
  (administrateurs et modérateurs). Le fichier signé reste la base hors
  ligne et pour les versions sans serveur.
- **Annonces** : table `announcements` (titre, texte, « importante »,
  date de fin). Bandeau en haut de l'Accueil, que chacun peut fermer
  (retenu sur le téléphone).
- **Réglages à distance** (administrateurs seulement) : table
  `app_settings` — maintenance (bandeau et message), version minimale
  (numéro de version Android ; bandeau « Mise à jour nécessaire » en
  dessous), fonctions activables (signalements, captures jointes, audit
  approfondi). Lus au lancement ; les derniers reçus restent valables
  hors ligne ; tout est permis par défaut.
- **Alertes** : épinglées en tête (`pinned`) et date de fin (`expires_at`,
  1, 7 ou 30 jours) ; après la date de fin, la règle de lecture publique
  ne les montre plus.
- Toutes les écritures passent par la fonction `admin`, journalisées ;
  aucune écriture directe dans les tables.
