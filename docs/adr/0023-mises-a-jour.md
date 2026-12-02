# 0023 — Mises à jour de SafeLink depuis l'appli

- Statut : **accepté** le 02/12/2026 (demande du porteur).

## Contexte

SafeLink est distribué en APK, hors magasin d'applications : rien ne
prévient l'utilisateur qu'une nouvelle version existe, et la télécharger à
la main depuis GitHub est difficile pour le public visé. Le porteur demande
une vérification et un téléchargement des mises à jour dans l'appli.

L'API de GitHub limite les demandes sans compte à 60 par heure et par
adresse IP ; au Burkina, beaucoup de téléphones partagent la même adresse
chez leur opérateur. L'appli ne l'interroge donc pas.

## Décision

- **Annonce signée.** À chaque version de `main` (et à chaque version
  publiée `vX.Y.Z`), la CI publie dans la publication GitHub `maj` une
  annonce `safelink-maj-dev.json` (ou `safelink-maj.json`) :
  enveloppe `{format, payload, signature}` comme les données de référence
  (ADR 0019), signée avec la même clé du porteur
  (`SAFELINK_DATA_SIGNING_KEY`), produite par
  `tools/build_update_manifest.py`. Elle donne le canal, le tag de la
  publication, la révision, la version, la date du commit et, pour chaque
  architecture, le nom, la taille et l'empreinte SHA-256 de l'APK. Sans la
  clé, rien n'est annoncé.
- **Canal de l'APK** fixé à la compilation (`SAFELINK_CHANNEL=dev|release`,
  `SAFELINK_COMMIT_TIME`). Un build local ou de test n'a pas de canal : il
  ne se met pas à jour.
- **Nouvelle version** = même canal, autre révision, commit plus récent
  (et, pour les versions publiées, numéro SemVer plus grand). La dernière
  version de `main` n'est jamais supprimée par le nettoyage des
  pré-versions.
- **Recherche** : automatique à chaque ouverture de SafeLink (demande du
  porteur, 02/12/2026), et au retour dans l'appli si la dernière recherche
  date de plus de 15 minutes, seulement si la vérification en ligne est
  activée ; à la demande dans Paramètres › Mise à jour de SafeLink.
  L'annonce pèse moins de 1 Ko. L'annonce gardée fait afficher un bandeau
  sur l'Accueil, même hors ligne.
- **Téléchargement à la demande** seulement, depuis la publication du
  projet (hôtes GitHub autorisés comme pour les données), dans
  `cache/maj/` ; taille annoncée, progression, annulation ; « de préférence
  en Wi-Fi ».
- **Trois vérifications avant l'installation** : signature de l'annonce
  (clé du porteur), empreinte SHA-256 du fichier, et, par Android
  (`AppUpdates.kt`), identifiant `com.fasosoft.safelink` et **même
  certificat** que l'appli installée. Un échec efface l'essai et n'installe
  rien.
- **Installation par Android** : l'APK vérifié est prêté à l'installateur
  (`ACTION_VIEW`, FileProvider `…partage`, dossier `maj/`), qui demande
  confirmation. Nouvelle permission `REQUEST_INSTALL_PACKAGES` ; Android 8
  et plus demandent en plus d'autoriser SafeLink dans « Installer des
  applis inconnues », une seule fois.

## Conséquences

- Une version de développement s'installe par-dessus la précédente (même
  clé `safelink-dev`, même numéro de version Android, ce qu'Android
  accepte) ; réglages et historique sont gardés.
- Google Play encadre `REQUEST_INSTALL_PACKAGES` : à retirer, ou à
  justifier, si SafeLink y est un jour publié.
- GitHub voit l'adresse IP du téléphone, comme pour les données de
  référence ; rien d'autre n'est envoyé.
- Les versions installées avant cette décision ne savent pas se mettre à
  jour : il faut installer une fois, à la main, une version qui contient
  la fonction.
