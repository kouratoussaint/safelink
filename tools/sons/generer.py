#!/usr/bin/env python3
"""Génère les sons des verdicts (jeu B « plus marqué », choisi par le porteur
le 10/12/2026) : app/assets/sons/verdict_{rien,attention,danger}.ogg, et
le son du canal « Alertes urgentes » (res/raw/alerte_urgente.ogg).

Sons de synthèse faits ici (notes de cloche : partiels 1 ; 2,76 ; 5,4 ; 8,9,
décroissance exponentielle), sans échantillon extérieur : aucune licence
tierce. Nécessite numpy et ffmpeg (libvorbis).

Usage : python3 tools/sons/generer.py [--check]
"""

import hashlib
import pathlib
import subprocess
import sys
import tempfile
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "app/assets/sons"
# Son du canal « Alertes urgentes » (Android) : celui du verdict Danger.
RAW = ROOT / "app/android/app/src/main/res/raw/alerte_urgente.ogg"
SR = 44100
BELL = ((1, 1.0), (2.76, 0.5), (5.4, 0.25), (8.9, 0.1))


def note(freq, dur, decay, harm=BELL, attack=0.006):
    t = np.arange(int(SR * dur)) / SR
    env = np.exp(-decay * t) * np.minimum(1, t / attack)
    sig = sum(a * np.sin(2 * np.pi * freq * h * t) * np.exp(-decay * (h - 1) * 0.6 * t) for h, a in harm)
    return 0.5 * env * sig


def seq(parts, total):
    out = np.zeros(int(SR * total))
    for start, sig in parts:
        i = int(SR * start)
        out[i:i + len(sig)] += sig[:len(out) - i]
    n = int(SR * 0.03)
    out[-n:] *= np.linspace(1, 0, n)
    return out / max(1e-9, np.abs(out).max()) * 0.7


G5, C6, E5, EB5, F4 = 783.99, 1046.5, 659.25, 622.25, 349.23
SOUNDS = {
    # Montant et léger : rien de suspect trouvé.
    "verdict_rien": seq([(0, note(G5, 0.6, 5)), (0.12, note(C6, 0.7, 4.5))], 0.8),
    # Double : attention.
    "verdict_attention": seq([(0, note(E5, 0.4, 7)), (0.18, note(E5, 0.5, 6))], 0.7),
    # Descendant et plus grave : danger.
    "verdict_danger": seq([(0, note(EB5, 0.5, 5)), (0.17, note(EB5, 0.5, 5)), (0.34, note(F4, 0.7, 3.5))], 0.95),
}


def render(name, sig, folder):
    pcm = (sig * 32767).astype(np.int16)
    wav = folder / f"{name}.wav"
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    ogg = folder / f"{name}.ogg"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis",
                    "-q:a", "4", "-map_metadata", "-1", "-fflags", "+bitexact", str(ogg)], check=True)
    return pcm.tobytes()


def main():
    check = "--check" in sys.argv
    with tempfile.TemporaryDirectory() as tmp:
        folder = pathlib.Path(tmp)
        for name, sig in SOUNDS.items():
            pcm = render(name, sig, folder)
            target = OUT / f"{name}.ogg"
            if check:
                if not target.exists():
                    sys.exit(f"{target} manquant : relancez tools/sons/generer.py")
                continue
            OUT.mkdir(parents=True, exist_ok=True)
            target.write_bytes((folder / f"{name}.ogg").read_bytes())
            print(target.relative_to(ROOT), target.stat().st_size, "octets",
                  hashlib.sha256(pcm).hexdigest()[:12])
            if name == "verdict_danger":
                RAW.write_bytes(target.read_bytes())
        if check and RAW.read_bytes() != (OUT / "verdict_danger.ogg").read_bytes():
            sys.exit(f"{RAW} différent du son Danger : relancez tools/sons/generer.py")


if __name__ == "__main__":
    main()
