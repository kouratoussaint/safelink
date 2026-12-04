# 0025 — Version du Play Store sans mise à jour intégrée

- Statut : **accepté** le 04/12/2026 (demande du porteur : « N'oublie pas
  d'enlever la fonctionnalité de maj interne qui ne passera pas sur
  Play Store »).
- Complète l'ADR 0023 (mises à jour depuis l'appli), qui reste valable pour
  les APK distribués par GitHub.

## Contexte

Les APK de développement se mettent à jour depuis l'appli : annonce signée
dans la publication GitHub `maj`, téléchargement vérifié, installation
confiée à Android avec la permission `REQUEST_INSTALL_PACKAGES`
(ADR 0023). Google Play interdit d'utiliser cette permission pour qu'une
appli se mette à jour elle-même ; sur le Play Store, c'est le magasin qui
fait les mises à jour. Une version Play qui garde cette fonction serait
refusée.

## Décision

- Nouveau canal `play` (`--dart-define=SAFELINK_CHANNEL=play`) :
  `InstalledBuild.canUpdate` est faux, `fromPlayStore` est vrai.
  - Aucune recherche de mise à jour (ni à l'ouverture, ni au retour), aucun
    bandeau sur l'Accueil.
  - Paramètres : la ligne « Mise à jour de SafeLink » est retirée.
  - Confidentialité : les textes ne parlent ni de l'annonce des mises à
    jour, ni de « Installer des applis inconnues » (`privacySentDataStore`,
    `privacyPermissionStore`).
  - Les listes de marques et d'arnaques signées (ADR 0019) restent
    téléchargées : ce sont des données, pas du code.
- Android : avec la variable d'environnement `SAFELINK_STORE=play`,
  `build.gradle.kts` ajoute le manifeste `src/play/AndroidManifest.xml` à la
  version release ; il retire `REQUEST_INSTALL_PACKAGES`
  (`tools:node="remove"`). Le code Kotlin des mises à jour reste dans le
  paquet mais n'est jamais appelé.
- CI : workflow « Paquet Play Store » (`.github/workflows/play.yml`),
  lancé à la main, sur les PR et sur `main` quand le code Android ou les
  mises à jour changent. Il construit un AAB, vérifie que le manifeste
  fusionné ne contient que les permissions autorisées (sans
  `REQUEST_INSTALL_PACKAGES`) et garde le paquet 14 jours en artefact.
  - Numéro de build : numéro d'exécution du workflow, toujours croissant.
  - Signature : clé d'envoi du Play Store si les secrets
    `SAFELINK_UPLOAD_KEYSTORE_BASE64`, `SAFELINK_UPLOAD_KEYSTORE_PASSWORD`
    et `SAFELINK_UPLOAD_KEY_ALIAS` existent ; sinon clé de débogage et
    paquet marqué « essai », à ne pas envoyer. Google signe ensuite l'appli
    avec sa propre clé (Play App Signing).
- Les APK de développement (`dev-apk.yml`) et les versions GitHub
  (`release.yml`) ne changent pas.

## Conséquences

- La version Play n'a pas la même signature que les APK `safelink-dev` :
  un testeur doit désinstaller l'APK de développement avant d'installer la
  version du Play Store, et inversement.
- Une personne qui installe SafeLink depuis le Play Store reçoit les
  mises à jour par le Play Store seulement.
- Le dossier de publication (doc Claude « SafeLink — Dossier de
  publication Google Play ») liste les autres conditions : déclarations de
  `QUERY_ALL_PACKAGES` et du service au premier plan de la bulle,
  formulaire « Sécurité des données », page de confidentialité en ligne,
  test fermé.
