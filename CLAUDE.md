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
   - `python3 tools/generate_brands.py --check` ;
   - `cd services/ia && node --test` (relais « Avis de l'IA ») ;
   - `cd supabase && node --test` (signalements) ;
   - `python3 tools/voix_fr/generer.py --check` (phrases françaises enregistrées à jour ; sinon relancer le générateur).
4. Le code utilise la syntaxe Dart récente : constructeurs `const new(...)`, éléments null-aware `?x`, raccourcis par point. Riverpod 3.5, go_router 18, material_ui.

## 3. Façon de travailler (consignes du porteur, toujours valables)
- **Toujours répondre en français.**
- Travailler sur une branche `lot-x/...`, ouvrir une PR (API REST : `gh api repos/kouratoussaint/safelink/pulls`), puis **fusionner en squash sans attendre d'accord** dès que les contrôles requis sont verts : `gh api -X PUT .../pulls/N/merge -f merge_method=squash`.
  - Si les workflows ne démarrent pas, fermer puis rouvrir la PR.
  - Pour relancer un job : `gh api -X POST .../actions/jobs/<id>/rerun`.
- **À chaque mise à jour, donner les liens GitHub directs des APK avec la taille de chacun** :
  - `https://github.com/kouratoussaint/safelink/releases/download/dev-<sha7>/SafeLink-0.1.0-dev-<sha7>-arm64-v8a.apk`
  - `https://github.com/kouratoussaint/safelink/releases/download/dev-<sha7>/SafeLink-0.1.0-dev-<sha7>-armeabi-v7a.apk`
  - Mac (workflow « Appli macOS », ajouté à la même pré-version quelques minutes après) : `https://github.com/kouratoussaint/safelink/releases/download/dev-<sha7>/SafeLink-0.1.0-dev-<sha7>-macos.dmg` (et `…-macos.zip`)
- **Version Mac : plus de développement sans demande du porteur** (consigne du 08/12/2026). Le workflow « Appli macOS » continue de compiler ; seules des corrections pour qu'il reste vert sont permises.
- Garder la signature **`safelink-dev`**. Ne jamais bloquer la génération des APK.
- Vérification en ligne activée par défaut. Ne pas afficher « Sur le téléphone / En ligne » à l'écran. Pas d'adresse du dépôt GitHub dans l'appli.
- Les alertes « Arnaques du moment » sont rédigées par Claude puis **validées par le porteur** avant publication (`packages/safelink_engine/data/scams.json`).
- Publication Google Play : **en préparation** (compte FasoSoft, organisation déjà vérifiée : pas de test fermé). Paquet de publication (textes, images, déclarations, page de confidentialité) remis au porteur le 04/12/2026.
- Après chaque PR : mettre à jour `docs/ETAT_ET_DECISIONS.md` et la section 5 de ce fichier (et le doc du projet claude.ai « SAFELINK » s'il est accessible).

## 4. Sécurité (à respecter strictement)
- Claude ne peut ni créer ni lister les secrets GitHub, ni créer, modifier ou supprimer les publications GitHub (HTTP 403) : ne pas chercher à contourner.
- Ne jamais commiter de secrets (`*.p12`, `*.jks`, `key.properties`, clés PEM…). Pas d'URL ni de jeton dans les journaux.
- La clé Google API reste uniquement dans le secret `SAFELINK_GOOGLE_API_KEY` ; le porteur ne doit jamais la coller dans la conversation.
- Les clés privées (distribution, signature des données `SAFELINK_DATA_SIGNING_KEY`) sont gardées par le porteur. Seule une clé publique peut passer par la conversation.

## 5. État au 08/12/2026
- **Signalements et alertes de la communauté** (PR n° 155, ADR 0031) : bouton « Signaler aux autres utilisateurs » sous les résultats risqués, « Alertes de la communauté », « Espace administrateur » (Paramètres), notifications Firebase (sujet `alertes`, canal `safelink_alertes`). Serveur `supabase/` (migration, fonctions `signaler` / `publier`, `cd supabase && node --test`). Firebase renseigné (projet `safelink-50267`, PR n° 156). **Supabase pas encore déployé** : le porteur a créé le projet dans un autre compte et doit inviter le compte FASOSOFT (connecteur de Claude) dans cette organisation ; e-mail administrateur : kouratoussaint@ymail.com ; le compte de service Firebase va dans le secret Supabase `SAFELINK_FCM_SERVICE_ACCOUNT`, déposé par le porteur. Sans configuration, rien n'apparaît.
- **« Faire connaître SafeLink » en image** (PR n° 154) : feuille avec image claire au choix carrée (discussion) ou verticale (Statut WhatsApp), message « Salut 👋 … 👉 lien » joint en légende (`shareImage(…, text:)`). Vérification de documents confirmée sur Android par le porteur.
- **Vérifier un document** (PR n° 153, ADR 0030, `docs/DOCUMENT_RULES.md`) : PDF, Office, LibreOffice, RTF, HTML, texte, zip lus sans être ouverts (`DocumentReader`, `PdfReader`, `DocumentAnalyzer`), texte vérifié comme un message avec la carte du fichier ; partage des documents vers SafeLink. **Accueil** : « Vérifier mes applis » en carte phare, « Vérifier une photo » (ex-capture), astuce « vérifiez sans ouvrir SafeLink ». Les documents d'essai se refont avec `packages/safelink_engine/tool/document_fixtures.py`.
- **Lecture phrase par phrase** (PR n° 152, `docs/MESSAGE_RULES.md`) : `MessageAnalysisResult.readings` (phrase entière, sens `SentenceMeaning`, gravité) ; indices « faux proche » (`MSG_FAKE_RELATIVE`, `MSG_MONEY_ASK`, `MSG_NEW_NUMBER`, `MSG_DISTRESS`) ; section « Phrase par phrase » et phrases entières encadrées sur les captures. Tout nouveau code d'indice doit avoir un `SentenceMeaning` (test).
- **Verdict clair en tête** (PR n° 148, `docs/UI_UX.md`) : sous le mot d'alerte, toujours la phrase simple du verdict (aussi en mode expert) ; libellé technique en petit en mode expert ; rien sur la méthode pour la synthèse d'un message (`technicalInHero`).
- **« Relancer l'audit »** (PR n° 147) : chargement visible pendant la relance, heure de l'avis, `relance: true` envoyé au relais (examen indépendant, température 0,7 ; ancien relais compatible). **Mac** : fenêtre grande au premier lancement, plein écran, textes × 1,12, contenu 860 points.
- **Version Mac** (PR n° 144, ADR 0029, `docs/MACOS.md`) : `app/macos`, canaux Swift dans `MainFlutterWindow.swift` (captures lues par Vision, partage, pages officielles, e-mail), `PlatformFeatures` cache les fonctions d'Android, workflow « Appli macOS » (`macos-15`, essai de lancement + capture d'écran en artefact). Non signée Developer ID ni notarisée (adhésion Apple payante, décision du porteur à venir) : première ouverture par « Ouvrir quand même ». Icône Mac générée par `tools/generate_brand_assets.py`. Tout nouvel écran ou canal propre à Android doit être caché sur Mac via `PlatformFeatures`.
- Version `0.1.0` (pubspec) ; règles de confidentialité en ligne : https://fasosoft.com/projets/safelink/confidentialite.html (lien dans l'écran Confidentialité, page autorisée dans `OfficialPages` et `OutgoingShare.kt`).
- `main` : PR n° 143 « Clé Google Play de SafeLink reconnue » ; avant : n° 142 « Phrases fixes en voix naturelle » ; avant : n° 141 « Voix française plus naturelle » ; avant : n° 138 « Quiz Repérer l'arnaque » ; avant : n° 137 « Rappel mensuel Vérifier mes applis » ; avant : n° 136 « Paramètres réorganisés » ; avant : n° 135 « Faire connaître SafeLink, bilan du mois » ; avant : n° 134 « Audit approfondi des applis » ; avant : n° 133 « APK de SafeLink reconnu » ; avant : n° 132 « Relancer l'audit, IA SafeLink » ; avant : n° 131 « Adresse du relais par défaut » ; avant : n° 130 « Audit approfondi » ; avant : n° 126 à 128 « Relais IA en ligne » ; avant : n° 125 « Avis de l'IA » (ADR 0028, Gemma sur Cloudflare) ; avant : n° 124 « Vérifier mes applis réactif » ; avant : n° 123 « Autorisations en mots simples » ; avant : n° 122 « Fausse alerte de virus » (`MSG_FAKE_ALERT`) ; avant : n° 121 « Cadres précis sur les captures » ; avant : n° 120 « Historique de Mes applis, capture annotée, partage » (ADR 0027) ; avant : n° 119 « Recherche épinglée dans Mes applis » ; avant : n° 118 « Signature de Coris Money » ; avant : n° 117 « Recherche dans Mes applis, signatures relevées » ; avant : n° 116 « Signature comparée aux applis officielles » (ADR 0026) ; avant : n° 115 « Fiche détaillée dans Mes applis » ; avant : n° 114 « Adresse de confidentialité corrigée (projets) » ; avant : n° 113 « Confidentialité en ligne et version 0.1.0 » ; avant : n° 112 « Version du Play Store » (ADR 0025). Avant : n° 111 mémoire de reprise ; n° 110 « Mes applis » (ADR 0024, `QUERY_ALL_PACKAGES`) ; n° 109 textes rassurants et FasoSoft ; n° 108 design « Lumière illustrée ».
- Version Play : canal `play` + `SAFELINK_STORE=play` → ni mise à jour intégrée ni `REQUEST_INSTALL_PACKAGES` ; workflow « Paquet Play Store » (`play.yml`) produit l'AAB en artefact. Les APK de développement gardent la mise à jour.
- Dossier de publication Google Play : doc Claude https://claude.ai/artifact/3Pue9dV958qvGsmLXiHWhG. Liste des phrases des voix (à jour) : https://claude.ai/artifact/3Xj9GXx3HRxrcomeDckrJc.
- Google Play : version 0.1.0 (build 8) **envoyée en examen le 04/12/2026** ; secrets de la clé d'envoi en place, le workflow « Paquet Play Store » produit un AAB `-envoi`. Les changements suivants iront dans la prochaine version Play (numéro de version à augmenter avant l'envoi : 0.1.1 ou 0.2.0).
- Certificats officiels (ADR 0026) : WhatsApp, WhatsApp Business, Facebook, Facebook Lite (APKMirror) ; Orange Max it, MOOV MONEY BF, MyMOOV, Coris Money, Wave (ancienne clé APKMirror + nouvelle relevée) relevés sur le téléphone du porteur le 04/12/2026. Manque : Wave Business (« Copier la fiche », appli installée depuis Google Play). SafeLink lui-même : clés `safelink-dev` (PR n° 133) et de signature Google Play (`72:1C:A7:…:B4:5A`, donnée par le porteur le 05/12/2026, PR n° 143) reconnues (`SafeLinkApp`).
- Tests : appli 743, moteur 1145, relais IA 14 (`cd services/ia && node --test`), signalements 7 (`cd supabase && node --test`). Émulateurs API 24 et 36 : tous les scénarios verts (repère de l'Accueil : « SafeLink cherche les signes » ou « Plus rapide »).
- Règle de ton, contrôlée par `result_summary_test` : jamais « sûr / sans danger / sans risque / fiable / protégé / 100 % ». Quand rien n'est trouvé, la phrase dit aussi sa limite.

## 6. En cours / à faire
0. **Signalements (PR n° 155)** : déployer dès que le porteur a créé l'organisation Supabase (projet SAFELINK, eu-west-3, migration, fonctions, valeurs par défaut dans `community_api.dart`), puis Firebase (`push_alerts.dart`), compte administrateur (`raw_app_meta_data` role admin). Plus tard : « Signalé par la communauté » dans les résultats, comptes utilisateurs.
1. **Tableau de bord administrateur, option A (gérer le contenu)** : arnaques du moment, marques et applis officielles. Rien de collecté auprès des utilisateurs ; les retours « Ce résultat est faux ? » restent par e-mail.
   - **Choix du porteur (04/12/2026) : pour lui seul** — page web privée qui propose les changements sur GitHub, accès GitHub limité gardé dans son navigateur, la CI vérifie et signe. À construire.
2. **Publication Google Play** — 0.1.0 en examen depuis le 04/12/2026 (dossier ci-dessus ; compte **FasoSoft**, organisation déjà vérifiée, donc ni test fermé ni vérification d'appareil). Paquet remis au porteur : `SafeLink-PlayStore-2026-12-04.zip` (fiche, icône 512, image 1024×500, 5 captures 1080×1920 rendues par un test Flutter jetable, déclarations, page `confidentialite.html`, procédure de la clé d'envoi, PDF du dossier). Côté porteur : mettre la page en ligne à https://fasosoft.com/projets/safelink/confidentialite.html, créer la clé d'envoi + secrets `SAFELINK_UPLOAD_KEYSTORE_BASE64` / `SAFELINK_UPLOAD_KEYSTORE_PASSWORD` / `SAFELINK_UPLOAD_KEY_ALIAS`, filmer les 2 vidéos (« Mes applis », bulle), créer l'appli dans la Play Console, test interne, production (Burkina Faso), puis restreindre la clé Google API. Nom de repli si « SafeLink » est refusé (proche de « My SafeLink ») : « SafeLink BF : liens, arnaques ».
3. Côté porteur :
   - envoyer la demande PhishTank (rédigée) ;
   - enregistrements des voix en mooré, dioula et fulfuldé (accord CC BY 4.0) ;
   - essai de la mise à jour sur téléphone ;
   - trouver une source officielle pour la LONAB ;
   - ménage : fichiers de clé, branches fusionnées, logo SVG ;
   - confirmer s'il faut écrire « conçue au Burkina Faso » à côté de FasoSoft ;
   - dire s'il veut rendre le dépôt privé (impact : mention « logiciel libre », écran Confidentialité, mises à jour téléchargées depuis GitHub).
4. **Recommandations validées par le porteur (05/12/2026)**, dans cet ordre : (lot 1, prioritaire) audit approfondi des applis ✔ PR n° 134, « Faire connaître SafeLink à un proche » ✔ et bilan du mois ✔ PR n° 135 ; (lot 2) Paramètres réorganisés et durée de conservation ✔ PR n° 136, rappel mensuel « Vérifier mes applis » ✔ PR n° 137 ; (lot 3) page « J'ai été arnaqué, que faire ? » : **mise de côté par le porteur le 05/12/2026 (« laisse d'abord les contacts »)** — PR n° 139 ouverte, non fusionnée (numéros officiels Orange 127/121, Moov 25 33 40 01, Wave 80 00 12 57, Coris 25 49 10 00 ; bouton « Appeler » ; lien depuis les résultats « danger ») ; ne pas fusionner sans son accord ; (lot 4) quiz « Repérer l'arnaque » ✔ PR n° 138. Refusés : lecture automatique, « Qui m'appelle ? ». Plus tard : interface en langues nationales.
5. **Idées encore ouvertes** : surveillance des messages reçus (en option), notes vocales. (« Qui m'appelle ? » refusé le 05/12/2026 ; rappel mensuel, bilan et quiz faits.)
5. Alerte « Arnaques du moment » `fausse-alerte-virus` rédigée le 04/12/2026 (règle `MSG_FAKE_ALERT` livrée, PR n° 122) : en attente de la validation du porteur avant publication dans `scams.json`.
6. Autres pistes : signature de Wave Business (voir section 5) ; documentation et Data safety (#32) ; audit et accessibilité (#33) ; contrôle « Licences (pub.dev) » en échec (non requis).
7. Page de confidentialité en ligne à mettre à jour par le porteur (historique de Mes applis, image partagée, avis de l'IA) avant la prochaine version Play (ADR 0027, 0028) ; Data safety : déclarer messages et liens envoyés (masqués) au prestataire, traités temporairement.
10. **Voix naturelle (choix du porteur 05/12/2026 : A puis B)** : A ✔ PR n° 141 (meilleure voix du téléphone, Services vocaux Google, choix de la voix). B ✔ PR n° 142 : 157 phrases fixes en voix Piper « siwis » (CC BY 4.0) dans `app/assets/voix/fr/`, produites par `tools/voix_fr/generer.py` ; **après tout changement d'un texte lu à voix haute dans l'ARB, relancer le générateur** (voir `tools/voix_fr/README.md`), sinon la phrase est lue par la voix du téléphone.
9. **Avis de l'IA (ADR 0028)** : relais en ligne depuis le 05/12/2026 (`https://safelink-ia.fasosoft.workers.dev/v1/avis`, essai réel vert dans « Relais IA »). Adresse prise dans la variable `SAFELINK_AI_URL`, sinon le secret du même nom, sinon l'adresse ci-dessus, écrite dans dev-apk.yml et play.yml (PR n° 131). Nom affiché : **« Audit approfondi »**, par l'**« IA SafeLink »** (jamais « Gemma / Google » à l'écran ; Cloudflare reste nommé comme prestataire dans l'information et la Confidentialité) ; bouton « Relancer l'audit » (choix du porteur).
8. Rappels Play Store : déclarer `QUERY_ALL_PACKAGES` (appli de sécurité) et le service au premier plan de la bulle ; Safe Browsing réservé à un usage non commercial.
