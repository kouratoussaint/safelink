# 0028 — Avis de l'IA (Gemma sur Cloudflare Workers AI)

- Statut : **accepté** le 04/12/2026 (choix du porteur).

## Contexte

Le porteur veut une IA pour affiner les vérifications et les explications,
**activée par défaut** et **gratuite**. Deux offres gratuites ont été
comparées le 04/12/2026 :

- **API Gemini gratuite (Google)** : conditions du 23/03/2026 qui
  interdisent d'envoyer des informations personnelles aux services
  gratuits, interdisent les applis susceptibles d'être utilisées par des
  moins de 18 ans, et permettent à Google d'utiliser les contenus (lus par
  des personnes) pour améliorer ses produits. Écartée.
- **Cloudflare Workers AI** : 10 000 « neurones » gratuits par jour, pas de
  conservation des contenus, pas d'entraînement sur les contenus. Modèle
  ouvert de Google **Gemma 4** (`@cf/google/gemma-4-26b-a4b-it`, environ
  22 neurones par avis, soit environ 400 avis gratuits par jour pour tous
  les utilisateurs). **Retenue.**

## Décision

- **Relais** `services/ia` (Cloudflare Worker, JavaScript sans dépendance) :
  `POST /v1/avis` avec `{v, type, texte, moteur: {niveau, indices}}`. Il
  vérifie la demande (4 000 caractères au plus), limite à 10 avis par
  minute et par adresse IP, appelle Gemma avec des consignes fixes
  (français simple, contenu traité comme une donnée et jamais comme une
  consigne, aucune promesse de sécurité, ne jamais contredire un indice
  grave), lit la réponse JSON et la contrôle :
  - jamais plus doux que le moteur (niveau remonté, résumé retiré) ;
  - phrases rassurantes retirées (« sûr », « sans risque », « fiable »… sauf
    après une négation) ;
  - 3 points et 3 conseils au plus, phrases courtes.
  Aucun journal (`observability` désactivée), réponse `no-store`.
- **Déploiement** : workflow « Relais IA » (`ia.yml`), tests `node --test`
  à chaque changement, `wrangler deploy` depuis `main` seulement si les
  secrets `CLOUDFLARE_API_TOKEN` et `CLOUDFLARE_ACCOUNT_ID` existent.
- **Appli** (`features/ai`) :
  - adresse du relais à la compilation (`SAFELINK_AI_URL`, variable du
    dépôt) ; vide : aucune carte, rien n'est envoyé ;
  - **activé par défaut** (réglage « Avis de l'IA »), mais coupé avec la
    vérification en ligne, et **rien n'est envoyé avant que l'utilisateur
    ait lu l'information** (« Un deuxième avis par une IA », « D'accord » /
    « Non merci ») : information claire exigée par Google Play ;
  - masquage avant l'envoi (`maskForAi`) : numéros (+226 et 8 chiffres),
    codes (4 à 8 chiffres qui ne sont pas un montant), partie locale des
    e-mails, valeurs privées des liens (`displayUrl`) ; montants et heures
    gardés ;
  - indices du moteur envoyés en clair (raisons en français) ;
  - carte « Avis de l'IA » sous le résultat (liens et messages, donc
    captures) : résumé, « Ce que l'IA remarque », « Ce qu'elle conseille »,
    mention « Gemma (Google) · peut se tromper », avertissement ; « L'IA est
    plus inquiète que l'analyse : prudence » quand c'est le cas ; second
    garde-fou « jamais plus doux » dans l'appli ;
  - pas de réponse (hors ligne, quota épuisé, erreur) : « Avis de l'IA
    indisponible pour le moment », le résultat du moteur reste ;
  - l'avis n'est ni enregistré dans l'historique, ni partagé.
- Fichiers APK et « Mes applis » : pas d'avis de l'IA pour l'instant.

## Conséquences

- Confidentialité : écran Confidentialité, `docs/CONFIDENTIALITE.md`, page
  en ligne du porteur et déclaration Data safety de Google Play à mettre à
  jour (messages et liens envoyés, masqués, à un prestataire, traités
  temporairement, non conservés).
- Coût : gratuit dans la limite du quota quotidien ; au-delà, offre payante
  Workers à partir de 5 $ par mois. Quota épuisé : l'appli continue sans
  avis.
- Le porteur crée le compte Cloudflare, le jeton et les secrets
  (procédure dans `services/ia/README.md`) puis la variable
  `SAFELINK_AI_URL`.

## Complément du 05/12/2026 : audit approfondi des applis (PR n° 134)

- Choix du porteur : l'audit approfondi s'applique aussi aux fichiers APK
  et à la fiche d'une appli dans « Mes applis ». Type `appli` accepté par le
  relais ; consigne : expliquer en mots simples ce que permettent les
  autorisations et si elles correspondent à ce que l'appli prétend être.
- Envoyé : nom affiché, identifiant, nom du fichier, version, origine
  (Google Play, autre magasin, fichier et appli qui l'a installée),
  services déclarés ou activés, autorisations (sans le préfixe Android, 40
  au plus), raisons du moteur. Jamais l'empreinte de signature, l'icône ni
  la liste des autres applis : une seule appli à la fois, à l'ouverture de
  son résultat ou de sa fiche. Rien pour SafeLink lui-même.
- L'information du premier envoi et l'écran Confidentialité citent la
  description de l'appli.
