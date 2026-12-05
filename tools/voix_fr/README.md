# Voix française des phrases fixes

`generer.py` produit `app/assets/voix/fr/*.webm` et `index.json` : les phrases
fixes de « Écouter » (verdicts, indices, gestes, quiz) dites par la voix libre
« siwis » de Piper (base SIWIS, CC BY 4.0 ; voir
`app/assets/licenses/voix-siwis.txt`).

Après un changement d'un texte lu à voix haute dans `app_fr.arb` :

```
pip install --break-system-packages piper-tts
curl -sSLO https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/siwis/medium/fr_FR-siwis-medium.onnx
curl -sSLO https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/siwis/medium/fr_FR-siwis-medium.onnx.json
python3 tools/voix_fr/generer.py --modele fr_FR-siwis-medium.onnx
python3 tools/voix_fr/generer.py --check
```

Une phrase sans fichier à jour est lue par la voix du téléphone : rien ne
casse. Pour une voix humaine plus tard, remplacer les fichiers en gardant les
noms de `index.json`.
