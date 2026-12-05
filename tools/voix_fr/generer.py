#!/usr/bin/env python3
"""Fichiers audio français des phrases fixes de « Écouter ».

Lit les textes de l'appli (app/lib/l10n/app_fr.arb), choisit les phrases
fixes lues à voix haute (verdicts, indices, gestes, quiz) et les fait dire
par la voix libre « siwis » de Piper (base SIWIS, licence CC BY 4.0).
Écrit app/assets/voix/fr/<empreinte>.webm (Opus) et index.json (texte →
fichier). Le texte qui change (nom d'un site, contenu d'un message) reste
lu par la voix du téléphone.

Usage :
  python3 tools/voix_fr/generer.py --modele fr_FR-siwis-medium.onnx
  python3 tools/voix_fr/generer.py --check   # index à jour avec l'ARB ?
"""

import argparse
import hashlib
import json
import re
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
ARB = RACINE / "app/lib/l10n/app_fr.arb"
SORTIE = RACINE / "app/assets/voix/fr"

# Clés des phrases fixes lues à voix haute.
PREFIXES = ("hero", "verdict", "subtitle", "simple", "sig", "act", "voiceLevel")
CLES = {"listenWhatToDo"}
QUIZ = re.compile(r"^quiz[A-Z]\w*(Text|Explain)$")


def textes() -> list[str]:
    arb = json.loads(ARB.read_text(encoding="utf-8"))
    choisis = set()
    for cle, valeur in arb.items():
        if cle.startswith("@") or not isinstance(valeur, str):
            continue
        if not (cle.startswith(PREFIXES) or cle in CLES or QUIZ.match(cle)):
            continue
        # Phrases avec une partie variable : voix du téléphone.
        if "{" in valeur or not valeur.strip():
            continue
        choisis.add(valeur.strip())
    return sorted(choisis)


def nom(texte: str) -> str:
    return hashlib.sha1(texte.encode("utf-8")).hexdigest()[:12] + ".webm"


def dicible(texte: str) -> str:
    """Texte donné à la voix : espaces insécables et guillemets simplifiés."""
    t = texte.replace(" ", " ").replace(" ", " ")
    t = t.replace("« ", "").replace(" »", "").replace("«", "").replace("»", "")
    return t


def generer(modele: Path) -> None:
    try:
        from piper_tts import PiperVoice, SynthesisConfig
    except ImportError:
        from piper import PiperVoice, SynthesisConfig

    voix = PiperVoice.load(str(modele))
    # Un peu plus lent que la normale, pour être bien compris.
    reglage = SynthesisConfig(length_scale=1.08)
    SORTIE.mkdir(parents=True, exist_ok=True)
    index = {}
    for texte in textes():
        fichier = SORTIE / nom(texte)
        index[texte] = fichier.name
        if fichier.exists():
            continue
        with tempfile.TemporaryDirectory() as tmp:
            wav = Path(tmp) / "phrase.wav"
            with wave.open(str(wav), "wb") as w:
                voix.synthesize_wav(dicible(texte), w, syn_config=reglage)
            subprocess.run(
                ["ffmpeg", "-loglevel", "error", "-y", "-i", str(wav),
                 "-ac", "1", "-c:a", "libopus", "-b:a", "28k",
                 "-application", "voip", str(fichier)],
                check=True,
            )
    # Fichiers devenus inutiles.
    gardes = set(index.values())
    for ancien in SORTIE.glob("*.webm"):
        if ancien.name not in gardes:
            ancien.unlink()
    (SORTIE / "index.json").write_text(
        json.dumps(index, ensure_ascii=False, indent=1, sort_keys=True) + "\n",
        encoding="utf-8",
    )
    print(f"{len(index)} phrases")


def verifier() -> int:
    index_path = SORTIE / "index.json"
    index = json.loads(index_path.read_text(encoding="utf-8")) if index_path.exists() else {}
    attendus = {t: nom(t) for t in textes()}
    manquants = [t for t in attendus if index.get(t) != attendus[t]]
    absents = [f for f in index.values() if not (SORTIE / f).exists()]
    if manquants or absents:
        print(f"{len(manquants)} phrases sans fichier à jour, {len(absents)} fichiers absents.")
        print("Relancer : python3 tools/voix_fr/generer.py --modele …")
        # Non bloquant pour l'appli : une phrase sans fichier est lue par la
        # voix du téléphone.
        return 1
    print(f"{len(index)} phrases à jour")
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--modele", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.check:
        sys.exit(verifier())
    if not args.modele:
        parser.error("--modele requis")
    generer(args.modele)
