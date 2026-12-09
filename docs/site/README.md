# Pages web de SafeLink (fasosoft.com)

Pages publiées par le porteur sur le site de FasoSoft. Le texte se modifie
dans les fichiers `.md`, puis les pages se refont avec pandoc :

```sh
for f in conditions confidentialite suppression-compte; do
  pandoc $f.md -s --embed-resources --css style.css -o $f.html
done
```

La page d'accueil (`index.html`) est une vraie page de présentation, avec
captures de l'appli : son texte se modifie dans `accueil/index.template.html`,
puis `python3 accueil/build.py` refait `index.html` (qui renvoie aux dossiers
`img/` et `fonts/`, **à copier avec elle sur le site**). `python3
accueil/build.py --apercu` produit `accueil/apercu.html`, un seul fichier avec
tout dedans, pratique pour relire la page (non suivi par git). Les captures
(`img/*.webp`, 560 px de large) viennent d'un test Flutter jetable rendu en
393 × 852 points ; la police Plus Jakarta Sans (OFL, `fonts/`) est réduite aux
caractères utiles.

- `index.html` → https://fasosoft.com/projets/safelink/ (page de présentation de l'application, avec `img/` et `fonts/` ; demandée par Google pour l'écran de connexion Google) ;
- `conditions.html` → https://fasosoft.com/projets/safelink/conditions.html (conditions d'utilisation) ;
- `confidentialite.html` → https://fasosoft.com/projets/safelink/confidentialite.html
  (lien dans l'écran Confidentialité de l'appli et dans la fiche Google Play) ;
- `suppression-compte.html` → https://fasosoft.com/projets/safelink/suppression-compte.html
  (lien « suppression du compte » demandé par Google Play dans la
  déclaration des données).
