#!/usr/bin/env python3
"""Bibliothèques JavaScript de SafeLink Web : lecture des photos et QR codes.

Télécharge depuis le registre npm, à une version épinglée et vérifiée par
son empreinte SHA-512 (champ `integrity` du registre), puis range dans
`app/web/` (dossiers ignorés par git, recréés avant chaque compilation) :

- `ocr/` : tesseract.js 7.0.0 et tesseract.js-core 7.0.0 (Apache-2.0),
  moteurs « LSTM » seulement (le navigateur n'en charge qu'un, selon ce
  qu'il sait faire) ; modèle français `fra.traineddata` de
  tessdata_fast, le même que l'appli Android, compressé ;
- `qr/` : zxing-wasm 3.1.9 (MIT), lecteur seulement (zxing-cpp, le même
  lecteur que l'appli Android).

Tout est servi par le site : aucun appel à un CDN.

    python3 tools/web/bibliotheques.py
"""

import base64
import gzip
import hashlib
import io
import pathlib
import shutil
import sys
import tarfile
import urllib.request

RACINE = pathlib.Path(__file__).resolve().parents[2]
WEB = RACINE / "app/web"
TESSDATA = RACINE / "app/android/app/src/main/assets/tessdata/fra.traineddata"

PAQUETS = {
    "tesseract.js": (
        "7.0.0",
        "sha512-exPBkd+z+wM1BuMkx/Bjv43OeLBxhL5kKWsz/9JY+DXcXdiBjiAch0V49QR3oAJqCaL5qURE0vx9Eo+G5YE7mA==",
        {
            "package/dist/tesseract.min.js": "ocr/tesseract.min.js",
            "package/dist/worker.min.js": "ocr/worker.min.js",
            "package/LICENSE.md": "ocr/LICENCE-tesseract.js.txt",
        },
    ),
    "tesseract.js-core": (
        "7.0.0",
        "sha512-WnNH518NzmbSq9zgTPeoF8c+xmilS8rFIl1YKbk/ptuuc7p6cLNELNuPAzcmsYw450ca6bLa8j3t0VAtq435Vw==",
        {
            "package/tesseract-core-relaxedsimd-lstm.wasm.js": "ocr/core/tesseract-core-relaxedsimd-lstm.wasm.js",
            "package/tesseract-core-simd-lstm.wasm.js": "ocr/core/tesseract-core-simd-lstm.wasm.js",
            "package/tesseract-core-lstm.wasm.js": "ocr/core/tesseract-core-lstm.wasm.js",
            "package/LICENSE": "ocr/LICENCE-tesseract.js-core.txt",
        },
    ),
    "zxing-wasm": (
        "3.1.9",
        "sha512-JcAPYEebzxAg739eg3d3x9CQEFFDL/kjeFExjAT976w2ULqdOz5spxSZhi+QC/Ge8vF6Q8jGHhNsjGtoNSeu/Q==",
        {
            "package/dist/iife/reader/index.js": "qr/zxing-reader.js",
            "package/dist/reader/zxing_reader.wasm": "qr/zxing_reader.wasm",
            "package/LICENSE": "qr/LICENCE-zxing-wasm.txt",
        },
    ),
}


def telecharger(nom: str, version: str, empreinte: str) -> bytes:
    url = f"https://registry.npmjs.org/{nom}/-/{nom.split('/')[-1]}-{version}.tgz"
    with urllib.request.urlopen(url, timeout=120) as reponse:
        donnees = reponse.read()
    algo, attendu = empreinte.split("-", 1)
    calcule = base64.b64encode(hashlib.new(algo, donnees).digest()).decode()
    if calcule != attendu:
        raise SystemExit(f"Empreinte inattendue pour {nom} {version} : rien n'est installé.")
    return donnees


def main() -> int:
    for dossier in ("ocr", "qr"):
        shutil.rmtree(WEB / dossier, ignore_errors=True)
    for nom, (version, empreinte, fichiers) in PAQUETS.items():
        archive = tarfile.open(fileobj=io.BytesIO(telecharger(nom, version, empreinte)))
        noms = archive.getnames()
        for source, cible in fichiers.items():
            if source not in noms:
                # Le nom du fichier de licence varie d'un paquet à l'autre.
                licence = next((n for n in noms if n.startswith("package/LICENSE")), None)
                if "LICEN" in cible and licence:
                    source = licence
                else:
                    raise SystemExit(f"{source} absent de {nom} {version}")
            chemin = WEB / cible
            chemin.parent.mkdir(parents=True, exist_ok=True)
            chemin.write_bytes(archive.extractfile(source).read())
        print(f"{nom} {version} : vérifié, {len(fichiers)} fichiers")
    langue = WEB / "ocr/lang/fra.traineddata.gz"
    langue.parent.mkdir(parents=True, exist_ok=True)
    with gzip.GzipFile(langue, "wb", mtime=0) as sortie:
        sortie.write(TESSDATA.read_bytes())
    print(f"modèle français : {langue.stat().st_size // 1024} Ko")
    return 0


if __name__ == "__main__":
    sys.exit(main())
