#!/usr/bin/env python3
"""Copies `.m4a` (AAC) des voix et des sons de SafeLink pour SafeLink Web.

Safari (iPhone) ne lit ni le WebM (Opus) des phrases enregistrées ni l'Ogg
des sons des résultats. Cet outil en fait des copies AAC, rangées dans
`app/web/` : elles partent avec le site, pas dans l'APK.

    app/assets/voix/<langue>/<nom>.webm → app/web/voix/<langue>/<nom>.m4a
    app/assets/sons/<nom>.ogg           → app/web/sons/<nom>.m4a

    python3 tools/web/sons_web.py           # crée ou met à jour (ffmpeg)
    python3 tools/web/sons_web.py --check   # vérifie que tout est copié

À relancer après `tools/voix_fr/generer.py` ou `tools/sons/generer.py`.
"""

import pathlib
import subprocess
import sys

RACINE = pathlib.Path(__file__).resolve().parents[2]
ASSETS = RACINE / "app/assets"
WEB = RACINE / "app/web"


def attendus() -> dict[pathlib.Path, pathlib.Path]:
    """Copie à produire → fichier d'origine."""
    plan: dict[pathlib.Path, pathlib.Path] = {}
    for source in sorted((ASSETS / "voix").glob("*/*.webm")):
        langue = source.parent.name
        plan[WEB / "voix" / langue / f"{source.stem}.m4a"] = source
    for source in sorted((ASSETS / "sons").glob("*.ogg")):
        plan[WEB / "sons" / f"{source.stem}.m4a"] = source
    return plan


def existants() -> set[pathlib.Path]:
    return {
        *WEB.glob("voix/*/*.m4a"),
        *WEB.glob("sons/*.m4a"),
    }


def convertir(source: pathlib.Path, cible: pathlib.Path) -> None:
    cible.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            "ffmpeg", "-y", "-loglevel", "error", "-i", str(source),
            "-vn", "-ac", "1", "-c:a", "aac", "-b:a", "40k",
            "-map_metadata", "-1", "-movflags", "+faststart",
            "-fflags", "+bitexact", str(cible),
        ],
        check=True,
    )


def main() -> int:
    plan = attendus()
    presents = existants()
    manquants = [c for c, s in plan.items() if not c.exists() or c.stat().st_mtime < s.stat().st_mtime]
    en_trop = sorted(presents - set(plan))
    if "--check" in sys.argv:
        absents = [c for c in plan if not c.exists()]
        if absents or en_trop:
            for c in absents:
                print(f"manquant : {c.relative_to(RACINE)}")
            for c in en_trop:
                print(f"en trop : {c.relative_to(RACINE)}")
            print("Relancer : python3 tools/web/sons_web.py")
            return 1
        print(f"{len(plan)} sons web à jour")
        return 0
    for cible in manquants:
        convertir(plan[cible], cible)
    for cible in en_trop:
        cible.unlink()
    print(f"{len(manquants)} copiés, {len(en_trop)} retirés, {len(plan)} en tout")
    return 0


if __name__ == "__main__":
    sys.exit(main())
