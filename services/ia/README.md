# Relais « Avis de l'IA »

Cloudflare Worker qui donne un deuxième avis sur un lien ou un message,
avec le modèle ouvert Gemma 4 de Google sur Cloudflare Workers AI
(ADR 0028). Aucun contenu n'est conservé ni écrit dans les journaux.

## Mise en service (porteur, une seule fois)

1. Créer un compte gratuit sur https://dash.cloudflare.com/sign-up (adresse
   de FasoSoft).
2. Dans **Workers & Pages**, ouvrir l'onglet une première fois et choisir le
   sous-domaine `workers.dev` (par exemple `fasosoft`). L'adresse du relais
   sera `https://safelink-ia.<sous-domaine>.workers.dev/v1/avis`.
3. **Identifiant du compte** : page d'accueil du compte, colonne de droite
   « Account ID » (ou dans l'adresse du tableau de bord).
4. **Jeton d'API** : *My Profile → API Tokens → Create Token →* modèle
   « Edit Cloudflare Workers ». Garder seulement ce compte. Ajouter la
   permission *Account → Workers AI → Read*. Créer, copier le jeton
   (affiché une seule fois). **Ne pas le coller dans une conversation.**
5. Sur GitHub, dépôt `kouratoussaint/safelink` → *Settings → Secrets and
   variables → Actions* :
   - onglet **Secrets** : `CLOUDFLARE_API_TOKEN` (le jeton) et
     `CLOUDFLARE_ACCOUNT_ID` (l'identifiant) ;
   - onglet **Variables** : `SAFELINK_AI_URL` = l'adresse du point 2.
6. *Actions → Relais IA → Run workflow* : le relais est déployé. Les APK
   suivants (développement et Play Store) affichent l'avis de l'IA.

Pour couper l'IA pour tout le monde : supprimer la variable
`SAFELINK_AI_URL` (prochaine version) ou désactiver le Worker dans
Cloudflare (immédiat : l'appli affiche « indisponible »).

## Tests

```
node --test
```
