# ADR 0031 — Signalements et alertes de la communauté

Date : 08/12/2026. Statut : acceptée.

## Contexte

Le porteur veut qu'un utilisateur puisse, après un résultat « danger » ou
« attention », signaler l'élément ; l'équipe SafeLink vérifie le
signalement, puis tous les utilisateurs reçoivent une notification. Il
veut aussi, à terme, administrer depuis SafeLink et ouvrir des comptes.
Choix du porteur (08/12/2026) : serveur **Supabase**, envoi **instantané
par Firebase**, **l'élément seul** est envoyé, notifications **activées
par défaut et coupables**, projet Supabase dans une **nouvelle
organisation**.

## Décision

- **Ce qui part** : l'élément choisi par l'utilisateur parmi ceux que
  SafeLink a jugés risqués (lien réduit à `schéma://site/chemin`, numéro
  du message, nom du document, ou extrait du message avec chiffres et
  e-mails masqués), le niveau, les codes d'indices, un motif, un
  commentaire facultatif (chiffres et e-mails masqués côté serveur aussi)
  et la version de l'appli. Ni nom, ni numéro de l'utilisateur, ni
  contacts, ni message entier.
- **Limite d'abus** : l'appli envoie un identifiant d'installation
  aléatoire ; le serveur n'en garde qu'une empreinte salée (SHA-256), qui
  limite à 10 signalements par jour et par installation.
- **Base** (`supabase/migrations/…_signalements.sql`) : tables `reports`
  (en attente / validé / refusé) et `alerts` (publiées, retirables).
  Sécurité au niveau des lignes : le public ne lit que les alertes non
  retirées ; seuls les comptes au rôle `admin` (`app_metadata`) lisent les
  signalements et gèrent les alertes. Les signalements n'entrent que par
  la fonction `signaler` (clé de service, jamais dans l'appli).
- **Validation** par la fonction `publier` (rôle `admin` vérifié) :
  refuser, valider (titre et texte relus, prudents, modifiables),
  retirer. Valider crée l'alerte et, si demandé, l'envoie par **Firebase
  Cloud Messaging** (API HTTP v1, sujet `alertes`, jeton signé RS256 avec
  le compte de service gardé dans le secret Supabase
  `SAFELINK_FCM_SERVICE_ACCOUNT`, déposé par le porteur).
- **Appli** : bouton « Signaler aux autres utilisateurs » sous les
  résultats risqués ; écran « Alertes de la communauté » (liens
  neutralisés, jamais cliquables) ; « Espace administrateur » dans les
  Paramètres (connexion par e-mail et mot de passe, session gardée
  chiffrée). Notifications : canal Android `safelink_alertes`, abonnement
  au sujet `alertes` à l'ouverture, interrupteur dans les Paramètres.
- **Sans configuration** (adresse et clé publique Supabase, valeurs
  publiques Firebase passées en `--dart-define` ou écrites dans le code),
  rien n'apparaît et rien n'est envoyé : les APK restent générés.
- Firebase n'est initialisé que sur Android et seulement s'il est
  configuré ; pas de `google-services.json`, pas d'Analytics.

## Conséquences

- Nouvelle permission Android `com.google.android.c2dm.permission.RECEIVE`
  (ajoutée par Firebase) : ajoutée aux listes autorisées des workflows.
- Confidentialité et Data safety : déclarer l'élément signalé (envoyé à
  Supabase, Union européenne : Stockholm) et l'identifiant d'installation Firebase
  (Google) pour recevoir les alertes. Page de confidentialité en ligne à
  compléter par le porteur avant la prochaine version Play.
- Plus tard : signaler qu'un élément analysé figure déjà dans les alertes
  (« Signalé par la communauté »), comptes utilisateurs.
