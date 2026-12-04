# SafeLink — Mémoire pour Claude (à lire en premier)

Ce fichier est lu automatiquement par Claude au début d'une session sur ce dépôt.
Aucun secret ici : les clés restent dans les secrets GitHub du porteur.

## 1. Qui, quoi
- Porteur : **Toussaint KOURA** (Ouagadougou, UTC+0). Développeur affiché : **FasoSoft** (contact@fasosoft.com).
- **SafeLink** : appli Android Flutter, en français, pour le Burkina Faso. Elle vérifie liens, messages (FR et EN), captures d'écran, QR codes, fichiers APK et **applis installées** (« Mes applis »).
- Principes : gratuite, sans publicité ni pistage ; détection réelle, jamais simulée ; **jamais de promesse de sécurité totale** (« un deuxième avis, pas une garantie ») ; confidentialité par conception ; public peu alphabétisé (images d'abord, voix) ; SafeLink n'ouvre jamais un lien analysé.
- Dépôt GitHub : **kouratoussaint/safelink** (GPL-3.0-or-later, identifiant `com.fasosoft.safelink`).
- Mémo complet (historique, décisions, état) : **`docs/ETAT_ET_DECISIONS.md`** — à lire ensuite. ADR dans `docs/adr/`, règles d'interface dans `docs/UI_UX.md`.

## 2. Se connecter et préparer l'environnement
1. Attacher le dépôt : outil `add_repo` (owner `kouratoussaint`, repo `safelink`, accès **push**), cloner, puis `register_repo_root`.
2. Installer Flutter **3.50.1** (Dart 3.14) et le SDK Android si une compilation locale est nécessaire. Sinon, la CI compile les APK.
3. Contrôles locaux avant chaque PR :
   - `cd app && flutter gen-l10n && flutter analyze --fatal-infos && dart format --set-exit-if-changed lib test && flutter test` ;
   - `cd packages/safelink_engine && dart analyze --fatal-infos && dart test` ;
   - `python3 tools/generate_brands.py --check`.
4. Le code utilise la syntaxe Dart récente : constructeurs `const new(...)`, éléments null-aware `?x`, raccourcis par point. Riverpod 3.5, go_router 18, material_ui.

## 3. Façon de travailler (consignes du porteur, toujours valables)
- **Toujours répondre en français.**
- Travailler sur une branche `lot-x/...`, ouvrir une PR (API REST : `gh api repos/kouratoussaint/safelink/pulls`), puis **fusionner en squash sans attendre d'accord** dès que les contrôles requis sont verts : `gh api -X PUT .../pulls/N/merge -f merge_method=squash`.
  - Si les workflows ne démarrent pas, fermer puis rouvrir la PR.
  - Pour relancer un job : `gh api -X POST .../actions/jobs/<id>/rerun`.
- **À chaque mise à jour, donner les liens GitHub directs des APK avec la taille de chacun** :
  - `https://github.com/kouratoussaint/safelink/releases/download/dev-<sha7>/SafeLink-0.0.1-dev-<sha7>-arm64-v8a.apk`
  - `https://github.com/kouratoussaint/safelink/releases/download/dev-<sha7>/SafeLink-0.0.1-dev-<sha7>-armeabi-v7a.apk`
- Garder la signature **`safelink-dev`**. Ne jamais bloquer la génération des APK.
- Vérification en ligne activée par défaut. Ne pas afficher « Sur le téléphone / En ligne » à l'écran. Pas d'adresse du dépôt GitHub dans l'appli.
- Les alertes « Arnaques du moment » sont rédigées par Claude puis **validées par le porteur** avant publication (`packages/safelink_engine/data/scams.json`).
- Publication en production (Play Store, v0.1.0-alpha) : **reportée**.
- Après chaque PR : mettre à jour `docs/ETAT_ET_DECISIONS.md` et la section 5 de ce fichier (et le doc du projet claude.ai « SAFELINK » s'il est accessible).

## 4. Sécurité (à respecter strictement)
- Claude ne peut ni créer ni lister les secrets GitHub, ni créer, modifier ou supprimer les publications GitHub (HTTP 403) : ne pas chercher à contourner.
- Ne jamais commiter de secrets (`*.p12`, `*.jks`, `key.properties`, clés PEM…). Pas d'URL ni de jeton dans les journaux.
- La clé Google API reste uniquement dans le secret `SAFELINK_GOOGLE_API_KEY` ; le porteur ne doit jamais la coller dans la conversation.
- Les clés privées (distribution, signature des données `SAFELINK_DATA_SIGNING_KEY`) sont gardées par le porteur. Seule une clé publique peut passer par la conversation.

## 5. État au 03/12/2026
- `main` : `066c42a`. Dernières PR :
  - n° 110 « Mes applis » (ADR 0024, permission `QUERY_ALL_PACKAGES`) ;
  - n° 109 textes rassurants et FasoSoft ;
  - n° 108 design « Lumière illustrée » (illustrations SVG, icônes Phosphor bicolores, police Plus Jakarta Sans).
- APK `dev-066c42a` : arm64-v8a 16,5 Mo, armeabi-v7a 16,0 Mo.
- Tests : appli 639, moteur 1062. Émulateurs API 24 et 36 : tous les scénarios verts (repère de l'Accueil : « SafeLink cherche les signes » ou « Plus rapide »).
- Règle de ton, contrôlée par `result_summary_test` : jamais « sûr / sans danger / sans risque / fiable / protégé / 100 % ». Quand rien n'est trouvé, la phrase dit aussi sa limite.

## 6. En cours / à faire
1. **Tableau de bord administrateur, option A (gérer le contenu)** : arnaques du moment, marques et applis officielles. Rien de collecté auprès des utilisateurs ; les retours « Ce résultat est faux ? » restent par e-mail.
   - **Question posée au porteur, sans réponse :** pour lui seul (page web privée qui propose les changements sur GitHub, accès GitHub limité gardé dans son navigateur, la CI vérifie et signe) ou pour plusieurs personnes (Supabase avec connexion par e-mail, puis publication vers GitHub) ?
2. Mettre à jour la liste des phrases à enregistrer pour les voix (doc Claude https://claude.ai/artifact/RQPHX6txMGSxvfGNe65Vei). Trois phrases ont changé le 03/12/2026 : `level_uncertain`, `level_nothing`, `act_stay_alert`.
3. Côté porteur :
   - envoyer la demande PhishTank (rédigée) ;
   - enregistrements des voix en mooré, dioula et fulfuldé (accord CC BY 4.0) ;
   - essai de la mise à jour sur téléphone ;
   - trouver une source officielle pour la LONAB ;
   - ménage : fichiers de clé, branches fusionnées, logo SVG ;
   - confirmer s'il faut écrire « conçue au Burkina Faso » à côté de FasoSoft ;
   - dire s'il veut rendre le dépôt privé (impact : mention « logiciel libre », écran Confidentialité, mises à jour téléchargées depuis GitHub).
4. Avant une publication Play Store :
   - une version sans la mise à jour intégrée (règle Google Play) ;
   - déclarer `QUERY_ALL_PACKAGES` (appli de sécurité) dans la Play Console ;
   - test fermé de 12 testeurs pendant 14 jours si le compte est personnel ;
   - page de confidentialité en ligne ;
   - restreindre la clé Google API ;
   - Safe Browsing est réservé à un usage non commercial.
