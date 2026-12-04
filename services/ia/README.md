# Relais « Avis de l'IA »

Cloudflare Worker qui donne un deuxième avis sur un lien ou un message,
avec le modèle ouvert Gemma 4 de Google sur Cloudflare Workers AI
(ADR 0028). Aucun contenu n'est conservé ni écrit dans les journaux.

## Mise en service (porteur, une seule fois)

Les menus de Cloudflare changent souvent : la loupe de recherche (Ctrl+K)
mène à chaque page.

1. Créer un compte gratuit sur https://dash.cloudflare.com/sign-up (adresse
   de FasoSoft).
2. **Identifiant du compte** : depuis l'accueil du compte, recherche
   (loupe ou Ctrl+K) → commande de copie de l'identifiant du compte ; ou
   page « Workers & Pages » (sous Compute / Build), section « Account
   Details », « Account ID ».
3. **Jeton d'API** : https://dash.cloudflare.com/profile/api-tokens →
   *Create Token* → modèle **« Edit Cloudflare Workers »** (*Use
   template*), compte FasoSoft seulement → *Continue to summary* → *Create
   Token* ; copier le jeton (affiché une seule fois). **Ne pas le coller
   dans une conversation.**
4. Sur GitHub, dépôt `kouratoussaint/safelink` → *Settings → Secrets and
   variables → Actions* → onglet **Secrets** : `CLOUDFLARE_API_TOKEN` (le
   jeton) et `CLOUDFLARE_ACCOUNT_ID` (l'identifiant).
5. *Actions → Relais IA → Run workflow* (sous-domaine proposé :
   `fasosoft`). S'il n'y en a pas encore, le sous-domaine `workers.dev` du
   compte est enregistré, puis le relais est déployé ; le journal affiche
   son adresse (`https://safelink-ia.<sous-domaine>.workers.dev/v1/avis`).
6. Onglet **Variables** : `SAFELINK_AI_URL` = cette adresse. Les APK
   suivants (développement et Play Store) affichent l'avis de l'IA.

## Couper l'IA pour tout le monde

- Tout de suite : désactiver le Worker `safelink-ia` dans Cloudflare
  (l'appli affiche « Avis de l'IA indisponible pour le moment »).
- Pour les versions suivantes : supprimer la variable `SAFELINK_AI_URL`.

## Tests

```
node --test
```
