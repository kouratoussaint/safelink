# 0026 — Comparer la signature aux applis officielles

- Statut : **accepté** le 04/12/2026 (proposé par Claude après la fiche
  détaillée de « Mes applis », accepté par le porteur : « oui »).
- Complète l'ADR 0016 (vérification d'un fichier APK) et l'ADR 0024
  (« Mes applis »).

## Contexte

Une copie modifiée d'une appli de mobile money peut garder l'identifiant
de la vraie (`com.wave.personal`) : SafeLink la jugeait seulement
« peut-être une copie » (installée hors magasin) et ne pouvait pas
trancher. Or Android impose une signature : une copie modifiée ne peut pas
être signée avec le certificat de la marque. Comparer l'empreinte du
certificat à celle de l'appli officielle tranche dans les deux sens.

## Décision

- **Données** : `android_certificates` dans `data/brands.json`, par
  identifiant exact d'une appli officielle, empreintes SHA-256 du
  certificat de signature avec leur source et leur date
  (`docs/DATA_SOURCES.md`, règle 5). Généré dans `brands_data.g.dart`
  (`Brand.androidCertificates`) et accepté dans le fichier de données
  signé ; les versions plus anciennes ignorent ce champ.
- **Premières données** (04/12/2026, pages de téléchargement
  d'APKMirror) : WhatsApp et WhatsApp Business (`3987d043…5d44`),
  Facebook et Facebook Lite (`e3f9e1e0…fdc1`), Wave (`d9657fa6…1339`).
  Relevés le même jour par le porteur sur son téléphone (applis
  installées depuis Google Play, « Copier la fiche ») : Orange Max it
  (`b67affcd…310d`), MOOV MONEY BF (`64b32cfb…d320`), MyMOOV
  (`d6388837…91e9`), et la clé actuelle de Wave (`d85ddd07…ce26`) : Wave a
  changé de clé, l'ancienne (APKMirror) est dans l'historique de
  signature ; les deux sont gardées, car un fichier APK récent ne montre
  que la nouvelle. Coris Money (`a6a8c183…653a`) relevé de la même façon
  plus tard le même jour. Sans données pour l'instant : Wave Business,
  Telegram (plusieurs signatures officielles), Google
  (applis du système).
- **Comparaison** : `Brand.signatureOf` → `unknown`, `official` ou
  `different`. Une appli installée compare son certificat actuel et ses
  certificats précédents (rotation de clé, Android 9+ :
  `previousCertificatesSha256`).
- **« Mes applis »** :
  - signature différente, installée hors magasin : `fakeBrand`, grave
    (« n'est pas signée par Wave : c'est une copie modifiée ») →
    « Dangereuse probable » ;
  - depuis un autre magasin (Palm Store…) : `fakeBrand`, moyen ;
  - depuis Google Play : rien. Le Play Store vérifie lui-même la
    signature ; un écart viendrait de nos données (changement de clé),
    pas d'une copie ;
  - même signature : plus de « peut-être une copie modifiée », il reste
    seulement « installée hors magasin » ;
  - signature inconnue de SafeLink : comme avant.
  - La fiche de l'appli affiche « Signature : identique (ou différente)
    de celle de l'appli officielle Wave ».
- **Fichier APK** : signature différente → `fakeBrandApp`, grave
  (« n'est pas signé par WhatsApp : c'est une copie modifiée ») ; même
  signature → `brandName` faible (« Signé comme l'appli officielle.
  Installez-la plutôt depuis le Play Store ») ; inconnue → comme avant.

## Conséquences

- Un « Identique » ne garantit pas tout : l'appli peut être une ancienne
  version, et le reste du rapport (pouvoirs actifs) s'applique toujours.
  SafeLink reste un deuxième avis.
- Si une marque change de clé sans rotation (nouvelle appli), les copies
  hors magasin de la nouvelle version seraient signalées à tort : les
  empreintes ont une date et se mettent à jour par le fichier de données
  signé, sans nouvelle version de l'appli.
- Rien n'est envoyé : la comparaison se fait sur le téléphone.

## Complément du 05/12/2026 : SafeLink lui-même (PR n° 133)

- Demande du porteur : l'APK de SafeLink ne doit plus apparaître comme
  « à vérifier ». Nouveau verdict `OFFICIAL_SAFELINK_APK` (niveau « rien
  d'évident », en vert) : identifiant `com.fasosoft.safelink` **et**
  certificat de FasoSoft (`SafeLinkApp.certificatesSha256`, dans le code du
  moteur et non dans les données téléchargées, pour qu'un fichier de données
  ne puisse pas l'élargir). Libellé : « Appli officielle SafeLink :
  signature vérifiée » (la règle de ton interdit « sans danger »).
- Identifiant de SafeLink avec une autre signature, ou nom « SafeLink »
  avec un autre identifiant : fausse copie (`APK_FAKE_SAFELINK`,
  `APP_FAKE_SAFELINK`, indice fort). Signature illisible : à vérifier.
- Clés connues : `safelink-dev` (test qui la compare à
  `tools/dev-signing-cert.sha256`). La clé de signature de Google Play est
  à ajouter dès que le porteur la donne ; d'ici là, un APK extrait de la
  version du Play Store et partagé comme fichier serait signalé comme
  copie. Installée depuis Google Play, elle n'est jamais signalée.

- 05/12/2026 (PR n° 143) : clé de signature Google Play de SafeLink ajoutée (empreinte donnée par le porteur depuis la Play Console).
