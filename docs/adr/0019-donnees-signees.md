# 0019 — Données de référence par fichier signé

- Statut : **accepté** le 02/12/2026 (issue #78, lot K).

## Contexte

Les marques et leurs domaines officiels sont embarqués dans l'appli
(`brands.json`, ADR 0008). Une nouvelle marque imitée, un domaine officiel
ajouté ou une arnaque qui circule demandent aujourd'hui une nouvelle version
de l'APK. Beaucoup d'utilisateurs ne mettent pas à jour, surtout sans magasin
d'applications.

Le fichier reçu change ce que l'appli considère comme « le vrai site ». Un
attaquant capable de le remplacer pourrait déclarer officiel un faux site.
Il doit donc être authentifié, pas seulement transporté en HTTPS.

## Décision

- **Un fichier, une signature.** `safelink-donnees.json` est une enveloppe
  `{"format": 1, "payload": base64, "signature": base64}`. La signature
  Ed25519 porte sur les octets exacts du contenu. La clé privée est créée
  et gardée par le mainteneur ; GitHub Actions ne la lit que depuis le
  secret `SAFELINK_DATA_SIGNING_KEY`. La clé publique (32 octets) est
  inscrite dans le code de l'appli.
- **Hébergement sans serveur** : publication GitHub `donnees` du dépôt,
  mise à jour par `.github/workflows/data.yml` à chaque modification des
  données sur `main`. L'appli suit seulement les redirections vers
  `github.com` et le stockage de GitHub (`*.githubusercontent.com`), en
  HTTPS, 2 Mo au plus.
- **Vérifier avant de lire** : signature (`cryptography`, Ed25519), puis
  contenu (`DataBundle.parse` du moteur : format, version, marques au même
  schéma que `brands.json`, domaines en double refusés, limites de taille).
  À la moindre erreur, tout est refusé et les données embarquées restent
  utilisées. Le fichier gardé est revérifié à chaque lancement.
- **Pas de retour en arrière** : version = date du dernier commit des
  données. Un fichier n'est utilisé que s'il est plus récent que celui déjà
  reçu, et au moins aussi récent que les données embarquées de l'APK
  (`SAFELINK_DATA_VERSION`, même calcul à la compilation). À version
  égale, il est gardé : mêmes marques, plus les arnaques du moment, qui ne
  sont jamais embarquées (correctif du 02/12/2026).
- **Couvert par l'accord de vérification en ligne** : aucun téléchargement
  si elle est désactivée. Au plus une fois par jour, au lancement ou au
  retour au premier plan. Rien n'est envoyé sur l'utilisateur : GitHub voit
  seulement l'adresse IP qui télécharge un fichier public. Mention ajoutée
  à l'écran et au document « Confidentialité ». L'accord n'est pas
  redemandé : aucun contenu de l'utilisateur n'est transmis.
- **Contenu du format 1** : marques (remplacent les marques embarquées),
  arnaques du moment (`scams`, lues par le moteur, affichées au #79). Les
  identifiants d'applis officielles viendront quand une source sera
  approuvée.

## Conséquences

- Clé créée par le porteur le 02/12/2026 ; clé publique
  `0nP+Qk8/X0Cm1H97SbFB3WCSHE0+WPT49ARavDCBN74=` inscrite dans
  `dataPublicKey`. Sans secret, le workflow contrôle le fichier sans le
  publier.
- « À propos » indique d'où viennent les listes : « Celles de cette version
  de l'appli » ou « Mises à jour le … ».
- Procédure : [docs/DONNEES.md](../DONNEES.md). La CI vérifie que le
  fichier se construit à chaque PR.
- La perte de la clé privée impose une nouvelle clé et une nouvelle
  version de l'appli ; son vol aussi (révocation par mise à jour).
