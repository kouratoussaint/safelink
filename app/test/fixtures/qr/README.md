# Images de QR code pour les tests

Extraites du corpus de l'essai comparatif des lecteurs (issue #27, ADR 0003),
généré par `tools/qr_trial/make_corpus.py` sur la branche `lot-e/essai-qr` :
trames 1280 × 720 en niveaux de gris, prises de vue simulées. Images
fabriquées par le projet, sans donnée réelle (CC0).

| Fichier | Difficulté | Contenu |
| --- | --- | --- |
| `loin-drive.jpg` | code loin, modules de 2,8 px | lien Google Drive |
| `nuit-drive.jpg` | pénombre, bruit, JPEG très compressé | lien Google Drive |
| `pale-moyen.jpg` | impression pâle | lien WhatsApp |
| `biais50-drive.jpg` | feuille inclinée de 50° | lien Google Drive |
| `net-wifi.jpg` | net | réseau Wi-Fi `Maquis_Wifi` |
| `vide2.jpg` | damier, aucun code | — |

zxing2 (Dart pur) échouait sur les trois premières ; zxing-cpp les lit.
