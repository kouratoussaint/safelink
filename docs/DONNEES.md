# Données de référence : publication et clé de signature

SafeLink peut recevoir de nouvelles données de référence sans nouvelle
version de l'appli : marques et domaines officiels, et plus tard « Arnaques
du moment » ([ADR 0019](adr/0019-donnees-signees.md), issue #78).

## Fonctionnement

1. Les données vivent dans le dépôt :
   - `packages/safelink_engine/data/brands.json` (marques sourcées et datées) ;
   - `packages/safelink_engine/data/scams.json` (arnaques du moment, #79).
2. À chaque modification sur `main`, le workflow « Données de référence »
   (`.github/workflows/data.yml`) :
   - construit `safelink-donnees.json` avec `tools/build_data_bundle.py` ;
   - le signe avec la clé du projet ;
   - le publie dans la publication GitHub `donnees`.
3. L'appli le télécharge **une fois par jour au plus**, seulement si la
   vérification en ligne est activée. Elle vérifie la signature avec la clé
   publique embarquée (`dataPublicKey`,
   `app/lib/features/data/reference_data.dart`), puis le contenu.
   Elle n'utilise le fichier que s'il est plus récent que ses données
   embarquées et que le fichier déjà reçu. Sinon, rien ne change.
4. Android 7.0 ne connaît pas la racine ISRG Root X1 du stockage de
   GitHub : elle est ajoutée pour `*.githubusercontent.com` seulement
   (ADR 0020).
5. La version est la date du dernier commit qui a modifié les données. Les
   APK publiés embarquent la même valeur
   (`--dart-define=SAFELINK_DATA_VERSION`).

La même clé signe aussi l'**annonce des mises à jour de l'appli**
(publication GitHub `maj`, `tools/build_update_manifest.py`,
[ADR 0023](adr/0023-mises-a-jour.md)) : sans elle, aucune mise à jour n'est
proposée dans l'appli.

## Créer la clé (une seule fois, par le mainteneur)

La clé privée ne quitte jamais l'ordinateur du mainteneur et le secret
GitHub. **Ne jamais la coller dans une conversation.**

```sh
# 1. Clé Ed25519 (OpenSSL 3)
openssl genpkey -algorithm ed25519 -out safelink-donnees.pem

# 2. Valeur du secret GitHub SAFELINK_DATA_SIGNING_KEY
base64 -w0 safelink-donnees.pem          # Linux
base64 -i safelink-donnees.pem           # macOS

# 3. Clé publique (32 octets en base64) : à transmettre, elle n'est pas secrète
openssl pkey -in safelink-donnees.pem -pubout -outform DER | tail -c 32 | base64
```

Ensuite :

1. Dépôt → Settings → Secrets and variables → Actions → New repository
   secret : nom `SAFELINK_DATA_SIGNING_KEY`, valeur de l'étape 2.
2. Envoyer la clé publique de l'étape 3 : elle est inscrite dans
   `dataPublicKey`. Les APK suivants acceptent alors les mises à jour.
3. Lancer une fois le workflow « Données de référence » (Actions → Run
   workflow) pour créer la publication `donnees`.
4. Garder `safelink-donnees.pem` hors ligne, en deux copies. Perdue, il
   faut une nouvelle clé et une nouvelle version de l'appli. Volée : idem,
   et supprimer le secret.

## Arnaques du moment (`scams.json`, issue #79)

```json
{
  "scams": [
    {
      "id": "faux-groupe-priere",
      "title": "Faux groupe de prière WhatsApp",
      "summary": "Une ou deux phrases : ce qui se passe.",
      "signs": ["Signe 1", "Signe 2"],
      "since": "2026-01-07",
      "source": "BCLCC, 7 janvier 2026"
    }
  ]
}
```

- 20 alertes au plus ; titre ≤ 80 caractères, résumé ≤ 400, 5 signes au
  plus (≤ 160 caractères chacun), `source` facultative (≤ 80).
- Règle éditoriale : seulement des arnaques **réellement signalées** par une
  source publique (BCLCC, Police nationale, opérateur), datées et
  **validées par le porteur** avant publication. Mots simples, pas de nom de
  victime, pas de lien.
- L'appli les montre dans Conseils (« Arnaques du moment ») et la plus
  récente sur l'Accueil, tant que le fichier publié a moins de 120 jours.

## Publier une mise à jour

1. Modifier `brands.json` (chaque domaine sourcé, `verified_on` à jour) ;
   `python3 tools/generate_brands.py` régénère les données embarquées.
2. Ouvrir une PR. La CI vérifie que le fichier se construit.
3. Après la fusion, le workflow publie le fichier signé. Les téléphones le
   reçoivent dans les 24 heures.

Le fichier n'est jamais lu s'il n'est pas signé par cette clé. Un fichier
invalide est refusé en entier, sans rien changer sur le téléphone.

Un nouveau type de source (comme « fiche Google Play », ajouté le
02/12/2026 avec les applis Android officielles) n'est compris qu'à partir
de la version de SafeLink qui le connaît : les versions plus anciennes
refusent le fichier et gardent leurs données embarquées jusqu'à leur mise
à jour. Les champs inconnus d'une marque (`android_apps` ou
`android_certificates` pour une version ancienne) sont ignorés.
