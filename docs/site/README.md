# Pages web de SafeLink (fasosoft.com)

Pages publiées par le porteur sur le site de FasoSoft. Le texte se modifie
dans les fichiers `.md`, puis les pages se refont avec pandoc :

```sh
for f in index conditions confidentialite suppression-compte; do
  pandoc $f.md -s --embed-resources --css style.css -o $f.html
done
```

- `index.html` → https://fasosoft.com/projets/safelink/ (page d'accueil de l'application, demandée par Google pour l'écran de connexion Google) ;
- `conditions.html` → https://fasosoft.com/projets/safelink/conditions.html (conditions d'utilisation) ;
- `confidentialite.html` → https://fasosoft.com/projets/safelink/confidentialite.html
  (lien dans l'écran Confidentialité de l'appli et dans la fiche Google Play) ;
- `suppression-compte.html` → https://fasosoft.com/projets/safelink/suppression-compte.html
  (lien « suppression du compte » demandé par Google Play dans la
  déclaration des données).
