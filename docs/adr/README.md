# Décisions d'architecture (ADR)

Une ADR est requise pour toute nouveauté qui modifie le périmètre, les
permissions, le coût, la confidentialité ou l'architecture (cahier des
charges, §14). Format : contexte, décision, conséquences.

| N° | Décision | Statut |
| --- | --- | --- |
| [0001](0001-moteur-dart-pur.md) | Moteur de détection en package Dart pur | Accepté |
| [0002](0002-licence-gpl.md) | Licence GPL-3.0-or-later | Accepté |
| [0003](0003-scanner-qr.md) | Scanner QR sans ML Kit | Accepté (zxing-cpp, lot E) |
| [0004](0004-partage-android.md) | Partage Android entrant par canal Kotlin interne | Accepté (lot E1) |
| [0005](0005-sources-reputation.md) | Sources de réputation sous condition d'accord écrit | Remplacée en partie par 0010 |
| [0006](0006-chiffrement-historique.md) | Historique : sqflite et chiffrement AES-GCM | Accepté |
| [0007](0007-material-ui.md) | Interface avec le package `material_ui` | Accepté |
| [0008](0008-regles-liens.md) | Règles heuristiques des liens et verdict sans réputation | Accepté |
| [0009](0009-verdict-messages.md) | Verdict des messages et résultat combiné | Accepté |
| [0010](0010-verification-en-ligne.md) | Vérification en ligne sans clé ni serveur (Quad9, Cloudflare, RDAP) | Accepté |
| [0011](0011-services-google.md) | Google Safe Browsing et photo des pages (clé d'API) | Accepté |
| [0012](0012-liens-raccourcis.md) | Vraie destination des liens raccourcis | Accepté |
| [0013](0013-en-ligne-par-defaut.md) | Vérification en ligne activée par défaut | Accepté |
| [0014](0014-raccourcis-systeme.md) | Raccourcis du système : sélection de texte, tuile, bulle | Accepté, précisé par 0015 |
| [0015](0015-panneau-rapide.md) | Panneau rapide et bulle qui se range | Accepté |
| [0016](0016-verification-apk.md) | Vérification des fichiers APK reçus, sans les installer | Accepté (lot I) |
| [0017](0017-lecture-captures.md) | Lire le texte des captures d'écran sur le téléphone (Tesseract) | Accepté (lot I) |
| [0018](0018-signalement.md) | Signaler une arnaque (Google, Alerte-BCLCC) et un résultat faux | Accepté (lot J) |
| [0019](0019-donnees-signees.md) | Données de référence par fichier signé | Accepté (lot K) |
| [0020](0020-notifications-arnaques.md) | Notifications des arnaques du moment | Accepté (lot K) |
| [0021](0021-messages-anglais.md) | Messages en anglais | Accepté (lot H) |
| [0022](0022-voix-langues-nationales.md) | Voix en langues nationales | Accepté (lot H) |
| [0023](0023-mises-a-jour.md) | Mises à jour de SafeLink depuis l'appli | Accepté |
| [0024](0024-mes-applis.md) | « Mes applis » : vérification des applis installées | Accepté |
| [0025](0025-version-play-store.md) | Version du Play Store sans mise à jour intégrée | Accepté |
| [0026](0026-certificats-officiels.md) | Comparer la signature aux applis officielles | Accepté |
| [0027](0027-capture-annotee-partage-historique-applis.md) | Capture annotée, partage de ce qui a été vérifié, historique de « Mes applis » | Accepté |
| [0028](0028-avis-ia.md) | Avis de l'IA (Gemma sur Cloudflare Workers AI) | Accepté |
| [0029](0029-version-macos.md) | Version Mac de SafeLink | Accepté |
| [0030](0030-verification-des-documents.md) | Vérification des documents | Accepté |
| [0031](0031-signalements-communaute.md) | Signalements et alertes de la communauté (Supabase, Firebase) | Accepté |
| [0032](0032-comptes.md) | Comptes SafeLink facultatifs (e-mail, Google) | Accepté |
| [0033](0033-console-administration.md) | Console d'administration (statistiques, signalements, alertes, comptes, journal) | Accepté |
| [0034](0034-alertes-photo.md) | Alertes « photo » : captures floutées sur le téléphone, revues avant publication | Accepté |
| [0035](0035-points-profil.md) | Profil, photo, points, niveaux et badges | Accepté |
| [0036](0036-console-moderateurs.md) | Console modernisée, statistiques détaillées, rôle modérateur, export CSV | Accepté |
| [0037](0037-contenus-console.md) | Contenus gérés depuis la console : arnaques du moment, annonces, réglages à distance, alertes épinglées et datées | Accepté |
| [0038](0038-retours-moderation.md) | Retours dans la console, modération des photos, alertes dans l'analyse | Accepté |
| [0039](0039-marques-conseils-quiz.md) | Marques, conseils et quiz gérés depuis la console | Accepté |
| [0040](0040-da-lumiere-console.md) | DA « SafeLink Lumière — Console » | Accepté |
| [0041](0041-version-iphone.md) | Version iPhone native (plan) | En attente |
| [0042](0042-safelink-web.md) | SafeLink Web, installable sur iPhone (plan) | Proposé |
