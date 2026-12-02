# 0020 — Notifications des arnaques du moment

- Statut : **accepté** le 02/12/2026 (issue #79, lot K).

## Contexte

Les « Arnaques du moment » (ADR 0019) n'étaient visibles qu'en ouvrant
SafeLink. L'issue #79 demande des notifications **au choix** et
**désactivées par défaut**. Une notification utile doit arriver appli
fermée, donc depuis une tâche Android en arrière-plan.

## Décision

- **Réglage** « Prévenir des nouvelles arnaques » (Paramètres, sous la
  vérification en ligne). Il est désactivé par défaut et montré seulement si
  la vérification en ligne est activée. L'activer demande l'autorisation des
  notifications (Android 13+). Désactiver l'un ou l'autre arrête la tâche.
- **Tâche quotidienne** WorkManager (`ScamAlerts.kt`), avec une connexion.
  Elle télécharge le même fichier public que l'appli (publication GitHub
  `donnees`, redirections limitées à GitHub, 2 Mo au plus) et vérifie sa
  **signature Ed25519 sur le téléphone** avec la clé publique transmise par
  l'appli (Tink, déjà présent). Elle prévient seulement pour une arnaque
  jamais vue : celles montrées dans l'appli sont marquées vues. Fichier de
  plus de 120 jours : rien.
- Une notification par vérification : titre « Nouvelle arnaque signalée »
  (ou « N nouvelles arnaques signalées »), le ou les titres en texte. La
  toucher ouvre SafeLink.
- **Rien n'est envoyé** : la tâche ne fait que télécharger un fichier public.

## Conséquences

- Permissions ajoutées par WorkManager, toutes « normales » (accordées à
  l'installation, sans question) : `ACCESS_NETWORK_STATE` (attendre une
  connexion ; retirée jusqu'ici), `RECEIVE_BOOT_COMPLETED` (reprendre après
  un redémarrage), `WAKE_LOCK`. Listes autorisées de la CI mises à jour.
- Dépendances : `androidx.work:work-runtime` 2.10.1 ;
  `com.google.crypto.tink:tink-android` 1.23.0, même version que celle déjà
  apportée par flutter_secure_storage.
- APK des tests (`SAFELINK_E2E`) : la vérification part aussi tout de
  suite, sans arnaque déjà vue. Le test émulateur `notifications_arnaques`
  attend la notification.
- **Android 7.0** : le stockage de GitHub (`*.githubusercontent.com`)
  présente une chaîne Let's Encrypt qui remonte à ISRG Root X1, racine
  absente d'Android 7.0. Le test émulateur échouait avec « Trust anchor for
  certification path not found ». Cette racine (empreinte SHA-256
  96:BC:EC:…:08:C6) est donc ajoutée **pour ces sites seulement** :
  `network_security_config.xml` côté Android, `SecurityContext` du
  téléchargement côté Dart. La signature Ed25519 reste vérifiée en plus.
- Le travail Android note son résultat dans le journal (étiquette
  `SafeLinkArnaques`), jamais d'adresse.
