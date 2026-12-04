# 0024 — « Mes applis » : vérification des applis installées

- Statut : **accepté** le 03/12/2026 (demande du porteur : « intégrer le
  scan des applications installées du téléphone et faire un rapport »).

## Contexte

Les arnaques signalées par la BCLCC passent de plus en plus par des
applis installées à la main (Xender, Bluetooth, WhatsApp, publicités) :
fausses applis de films ou de « Google Play Service », fausses mises à
jour de mobile money. Elles lisent les SMS (codes de confirmation),
prennent le contrôle de l'écran par l'accessibilité ou deviennent
administrateur du téléphone. SafeLink vérifiait déjà un fichier APK reçu
(ADR 0016) ; une fois l'appli installée, il ne pouvait plus rien dire.

Une appli installée en dit plus qu'un fichier : Android sait **qui l'a
installée** (Google Play, magasin du fabricant, ou installeur de fichiers,
et depuis Android 11 l'appli qui a lancé l'installation) et quels
pouvoirs sont **réellement actifs** (permissions accordées, accessibilité
activée, lecture des notifications activée, administrateur actif).

## Décision

- **À la demande seulement** : écran « Mes applis » (Accueil), bouton
  « Vérifier mes applis ». Pas de vérification en arrière-plan.
- **Sur le téléphone seulement** : `AppScanner.kt` (canal
  `com.fasosoft.safelink/applis`) lit, pour chaque appli installée par
  l'utilisateur : nom, identifiant, version, installeur et initiateur,
  permissions accordées et déclarées, pouvoirs actifs
  (`AccessibilityManager`, `NotificationManagerCompat`,
  `DevicePolicyManager`), clé de débogage, dates, icône. Les applis du
  système sont seulement comptées. **Rien n'est envoyé ni enregistré** ;
  le rapport reste en mémoire jusqu'à la fermeture de l'appli.
- **Moteur** : `InstalledAppAnalyzer` (règles `apps-1.0.0`). Hors magasin,
  un pouvoir fort (accessibilité, administrateur, lecture des codes +
  contrôle de l'écran) est un indice fort ; depuis un magasin, il est
  seulement « à vérifier » (claviers, gestionnaires de mots de passe…).
  Le nom d'une marque sur une appli qui n'en est pas une (marques dont
  les applis officielles sont connues, ADR 0016) est fort hors magasin,
  moyen depuis un magasin. L'identifiant d'une appli officielle installé
  hors magasin est moyen (copie modifiée possible). Verdicts :
  « Dangereuse probable », « Suspecte », « À vérifier », « Rien de
  suspect ».
- **Magasins reconnus** : Google Play, Galaxy Store, AppGallery, GetApps,
  App Market (Oppo), V-Appstore, Palm Store (Tecno, Infinix, itel),
  Amazon Appstore.
- **Gestes** : SafeLink ne désinstalle rien lui-même. Il ouvre la fiche
  Android de l'appli, les réglages d'accessibilité ou de sécurité
  (administrateurs). Aucune permission de suppression demandée.
- **Fiche de l'appli** (ajout du 04/12/2026, demande du porteur :
  « afficher plus de détails sur les applis (package, version, etc.) ») :
  en bas de la fiche, toujours visibles, l'identifiant, la version (nom et
  numéro), la taille (APK et morceaux), les dates d'installation et de
  mise à jour, les pouvoirs actifs ; repliés dans « Détails techniques »,
  l'installeur et l'appli qui a lancé l'installation (identifiants), les
  versions d'Android visée et minimale (API et nom), l'empreinte SHA-256
  du certificat de signature et son signataire, les autorisations
  accordées (liste) et déclarées (nombre). Bouton « Copier la fiche »
  (texte sans donnée personnelle, pour un signalement ou le support).
  Tout est lu sur le téléphone, comme le reste du rapport.
- **Recherche** (ajout du 04/12/2026, demande du porteur : « Ajoute une
  barre de recherche au niveau des scans des applis ») : champ « Chercher
  une appli » sous le résumé du rapport ; cherche dans le nom et
  l'identifiant, sans tenir compte des majuscules ni des accents, parmi
  toutes les applis (y compris celles repliées dans « Sans signe
  d'arnaque »), les plus graves d'abord ; « Aucune appli ne correspond » ;
  bouton pour effacer, qui rend les sections.
  Le champ reste épinglé en haut de l'écran quand on fait défiler la
  liste (demande du porteur : « elle doit rester disponible et visible
  même quand on défile les applis ») ; à chaque nouvelle recherche faite
  plus bas, la liste remonte pour que les résultats commencent sous le
  champ.
- **Permission** `QUERY_ALL_PACKAGES` (Android 11+), sans demande à
  l'utilisateur. Google Play la réserve aux applis dont c'est la fonction
  principale (antivirus, sécurité) : à déclarer dans la Play Console et à
  annoncer dans la fiche du Play Store.

## Conséquences

- SafeLink voit la façon dont une appli est installée et réglée, pas ce
  qu'elle fait : ce n'est pas un antivirus. Play Protect reste
  complémentaire ; l'écran le dit.
- Une appli de la liste blanche d'un fabricant installée hors de ces
  magasins (rare) est « à vérifier ».
- Un fabricant peut préinstaller des applis hors partition système (elles
  apparaissent comme installées par fichier) : « à vérifier » au pire.
- Aucune taille ajoutée notable : le code d'analyse existait.

## Complément du 04/12/2026 (ADR 0027)

À la demande du porteur, le rapport est désormais gardé dans l'historique
s'il est activé (chiffré, dernier rapport complet seulement), avec les
changements depuis la vérification précédente. Voir
[ADR 0027](0027-capture-annotee-partage-historique-applis.md).
