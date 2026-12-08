# ADR 0032 — Comptes SafeLink facultatifs

Date : 08/12/2026. Statut : acceptée.

## Contexte

Le porteur veut que « toute l'appli intègre la possibilité de création de
compte » et que l'espace d'administration soit ouvert par la connexion au
compte, non par un formulaire à part. Choix du porteur (08/12/2026) :
comptes **au choix** (SafeLink reste utilisable sans), connexion par
**e-mail et mot de passe** et par **Google**.

## Décision

- Comptes gérés par Supabase Auth (projet « SafeLink »). « Mon compte » en
  tête des Paramètres : se connecter, créer un compte (nom facultatif),
  code de confirmation à 6 chiffres reçu par e-mail, mot de passe oublié
  (code, puis nouveau mot de passe), « Continuer avec Google ».
- Google : le téléphone obtient un jeton d'identité (`google_sign_in`,
  Credential Manager d'Android), échangé par Supabase
  (`grant_type=id_token`). Bouton caché tant que l'identifiant du client
  Web Google (`SAFELINK_GOOGLE_CLIENT_ID`) n'est pas renseigné.
- Session gardée chiffrée sur le téléphone (Keystore), renouvelée au
  besoin ; déconnexion révoque le jeton.
- Ce que le compte apporte : « Mes signalements » (état de chacun : en
  attente, publié, non retenu) ; pour un administrateur, la console
  d'administration. Un signalement envoyé connecté garde le lien vers le
  compte (`reports.user_id`, règle « chacun lit ses signalements »).
- Suppression du compte dans l'appli (fonction `compte`, exigence de Google
  Play) : le compte et l'adresse sont effacés, les signalements restent
  sans lien.
- Rien d'autre n'est rattaché au compte : l'historique des vérifications,
  « Mes applis » et les réglages restent sur le téléphone.

## Conséquences

- Confidentialité : sans compte, rien ne change. Avec un compte, Supabase
  (Union européenne) garde l'adresse e-mail, le nom choisi, le fournisseur
  (e-mail ou Google) et le lien vers ses signalements. Phrase des
  Paramètres : « Sans compte, SafeLink ne collecte aucune donnée
  personnelle. »
- Côté porteur : modèles d'e-mail Supabase avec le code (`{{ .Token }}`),
  serveur d'envoi d'e-mails (le service intégré est limité), fournisseur
  Google activé avec l'identifiant et le secret du client Web, clients
  OAuth Android (empreintes SHA-1 des clés `safelink-dev` et Google Play).
- Google Play : déclarer la création de comptes, la suppression dans
  l'appli et une adresse web pour demander la suppression.
