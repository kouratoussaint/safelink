#!/usr/bin/env python3
"""Fabrique le corpus d'essai des lecteurs de QR code (issue #27, ADR 0003).

Chaque image imite une prise de vue réelle : code imprimé ou affiché, puis
photographié de loin, de biais, flou, mal éclairé, bruité... Les images de
« trame » (1280 × 720, niveaux de gris) imitent ce que la caméra fournit au
lecteur ; les deux images « galerie » (8 Mpx, couleur) imitent une photo
choisie dans la galerie. Trois images sans code vérifient qu'aucun lecteur
n'invente de résultat.

Le fichier manifest.tsv donne pour chaque image sa catégorie et le texte
attendu (vide : aucun code).

Usage : make_corpus.py <dossier de sortie>
Dépendances : numpy, opencv-python, segno (générateur de QR, BSD-3).
"""
import math
import pathlib
import sys

import cv2
import numpy as np
import segno

W, H = 1280, 720
RNG = np.random.default_rng(20261128)

PAYLOADS = [
    ("court", "https://bit.ly/3xYz12A", "m"),
    ("moyen", "https://wa.me/22670123456?text=Bonjour", "m"),
    ("drive", "https://drive.google.com/file/d/1aBcDeFgHiJkLmNoPqRsTuVwXyZ0123456/view?usp=sharing", "l"),
    ("long", "https://boutique.example/commande?ref=CMD-2026-11-28-0042&montant=15000&devise=XOF&retour=https%3A%2F%2Fboutique.example%2Fmerci", "q"),
    ("wifi", "WIFI:T:WPA;S:Maquis_Wifi;P:motdepasse2026;;", "h"),
]


def qr_matrix(text: str, error: str) -> np.ndarray:
    """Modules du code (1 = noir), avec la marge blanche de 4 modules."""
    code = segno.make_qr(text, error=error, boost_error=False)
    rows = [list(r) for r in code.matrix_iter(scale=1, border=4)]
    return np.array(rows, dtype=np.uint8)


def render(matrix: np.ndarray, size: int, dark=20, light=235) -> np.ndarray:
    """Code carré de `size` pixels, sans lissage (comme une impression)."""
    img = np.where(matrix == 1, dark, light).astype(np.uint8)
    return cv2.resize(img, (size, size), interpolation=cv2.INTER_NEAREST)


def paper_scene(code: np.ndarray, center=None, angle=0.0, tilt=0.0,
                background=110, size=(W, H)) -> np.ndarray:
    """Pose le code sur une feuille dans une scène (1280 × 720 par défaut).

    `angle` : rotation dans le plan (degrés) ; `tilt` : inclinaison de la
    feuille (degrés), rendue par une perspective.
    """
    w, h = size
    scene = np.full((h, w), background, np.float32)
    # Fond légèrement texturé (table, mur).
    scene += cv2.GaussianBlur(RNG.normal(0, 18, (h, w)).astype(np.float32), (0, 0), 6)
    s = code.shape[0]
    pad = s // 6
    sheet = np.full((s + 2 * pad, s + 2 * pad), 240, np.uint8)
    sheet[pad:pad + s, pad:pad + s] = code
    n = sheet.shape[0]
    src = np.float32([[0, 0], [n, 0], [n, n], [0, n]])
    cx, cy = center or (w / 2, h / 2)
    # Inclinaison : le bord du haut recule (plus court), la hauteur s'écrase.
    t = math.radians(tilt)
    top = n * (1 - 0.5 * math.sin(t))
    height = n * math.cos(t)
    dst = np.float32([
        [-top / 2, -height / 2], [top / 2, -height / 2],
        [n / 2, height / 2], [-n / 2, height / 2],
    ])
    a = math.radians(angle)
    rot = np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]], np.float32)
    dst = dst @ rot.T + np.float32([cx, cy])
    m = cv2.getPerspectiveTransform(src, dst)
    warped = cv2.warpPerspective(sheet.astype(np.float32), m, (w, h), flags=cv2.INTER_LINEAR,
                                 borderValue=-1)
    mask = cv2.warpPerspective(np.ones_like(sheet, np.float32), m, (w, h), flags=cv2.INTER_LINEAR)
    scene = scene * (1 - mask) + np.clip(warped, 0, 255) * mask
    return scene


def finish(scene: np.ndarray, blur=0.0, motion=0, noise=4.0, gain=None) -> np.ndarray:
    if gain is not None:
        scene = scene * gain
    if blur:
        scene = cv2.GaussianBlur(scene, (0, 0), blur)
    if motion:
        k = np.zeros((motion, motion), np.float32)
        k[motion // 2, :] = 1.0 / motion
        scene = cv2.filter2D(scene, -1, k)
    scene = scene + RNG.normal(0, noise, scene.shape)
    return np.clip(scene, 0, 255).astype(np.uint8)


def lighting(kind: str) -> np.ndarray:
    x = np.linspace(0, 1, W, dtype=np.float32)[None, :].repeat(H, 0)
    y = np.linspace(0, 1, H, dtype=np.float32)[:, None].repeat(W, 1)
    if kind == "ombre":
        # Ombre portée franche sur la moitié gauche, adoucie.
        return cv2.GaussianBlur(np.where(x < 0.48, 0.38, 1.0).astype(np.float32), (0, 0), 25)
    if kind == "reflet":
        d = np.sqrt((x - 0.58) ** 2 + ((y - 0.42) * H / W) ** 2)
        return 1.0 + 1.6 * np.exp(-(d / 0.07) ** 2)
    raise ValueError(kind)


def jpeg(img: np.ndarray, quality: int) -> bytes:
    ok, data = cv2.imencode(".jpg", img, [cv2.IMWRITE_JPEG_QUALITY, quality])
    assert ok
    return data.tobytes()


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    rows = []

    def save(name, category, text, img, quality=80):
        (out / f"{name}.jpg").write_bytes(jpeg(img, quality))
        rows.append((f"{name}.jpg", category, text))

    mats = {k: (qr_matrix(t, e), t) for k, t, e in PAYLOADS}

    # 1. Net, bien cadré.
    for key in ("court", "drive", "wifi"):
        mat, text = mats[key]
        save(f"net-{key}", "net", text, finish(paper_scene(render(mat, 380))))
    # 2. Loin : petits modules (≈ 2,5 à 3 px).
    for key in ("moyen", "drive", "long"):
        mat, text = mats[key]
        size = int(mat.shape[0] * 2.8)
        save(f"loin-{key}", "loin", text,
             finish(paper_scene(render(mat, size), center=(W * 0.62, H * 0.55)), blur=0.6))
    # 3. De biais.
    for key, tilt in (("moyen", 35), ("drive", 50), ("long", 40)):
        mat, text = mats[key]
        save(f"biais{tilt}-{key}", "biais", text,
             finish(paper_scene(render(mat, 420), tilt=tilt, angle=8), blur=0.5))
    # 4. Tourné.
    for key, angle in (("court", 25), ("drive", 90), ("long", 180)):
        mat, text = mats[key]
        save(f"tourne{angle}-{key}", "tourne", text,
             finish(paper_scene(render(mat, 400), angle=angle)))
    # 5. Flou de mise au point.
    for key, sigma in (("court", 2.2), ("drive", 2.0), ("moyen", 3.4)):
        mat, text = mats[key]
        save(f"flou{int(sigma * 10)}-{key}", "flou", text,
             finish(paper_scene(render(mat, 380)), blur=sigma))
    # 6. Bougé.
    for key, motion in (("court", 9), ("drive", 13)):
        mat, text = mats[key]
        save(f"bouge{motion}-{key}", "bouge", text,
             finish(paper_scene(render(mat, 380)), motion=motion, blur=0.5))
    # 7. Faible contraste (impression pâle, encre usée).
    for key in ("moyen", "drive"):
        mat, text = mats[key]
        save(f"pale-{key}", "pale", text,
             finish(paper_scene(render(mat, 380, dark=150, light=205), background=170), noise=5))
    # 8. Ombre portée sur la moitié du code.
    for key in ("court", "long"):
        mat, text = mats[key]
        save(f"ombre-{key}", "ombre", text,
             finish(paper_scene(render(mat, 400)), gain=lighting("ombre")))
    # 9. Reflet (papier glacé, vitrine).
    for key in ("moyen", "drive"):
        mat, text = mats[key]
        save(f"reflet-{key}", "reflet", text,
             finish(paper_scene(render(mat, 400)), gain=lighting("reflet")))
    # 10. Pénombre : bruit fort et JPEG très compressé.
    for key in ("court", "drive"):
        mat, text = mats[key]
        save(f"nuit-{key}", "nuit", text,
             finish(paper_scene(render(mat, 380), background=60), noise=22, gain=0.45, blur=0.8),
             quality=30)
    # 11. Inversé (clair sur foncé, comme certains écrans et affiches).
    for key in ("court", "moyen"):
        mat, text = mats[key]
        save(f"inverse-{key}", "inverse", text,
             finish(paper_scene(render(mat, 380, dark=235, light=25))))
    # 12. Sans code : aucun lecteur ne doit rien trouver.
    for i in range(3):
        scene = np.full((H, W), 120, np.float32)
        scene += cv2.GaussianBlur(RNG.normal(0, 40, (H, W)).astype(np.float32), (0, 0), 1 + 3 * i)
        # Damier et rayures : motifs qui ressemblent à des modules.
        if i == 1:
            yy, xx = np.mgrid[0:H, 0:W]
            scene += np.where(((xx // 24) + (yy // 24)) % 2 == 0, 60, -60)
        if i == 2:
            xx = np.mgrid[0:H, 0:W][1]
            scene += np.where((xx // 9) % 3 == 0, 70, -20)
        save(f"vide{i + 1}", "vide", "", finish(scene))

    # Photos de galerie : 3264 × 2448, couleur.
    gw, gh = 3264, 2448
    for key, size, tilt in (("drive", 900, 15), ("long", 1100, 30)):
        mat, text = mats[key]
        code = render(mat, size)
        scene = paper_scene(code, tilt=tilt, angle=-6, size=(gw, gh))
        gray = finish(scene, blur=1.2, noise=3)
        color = cv2.merge([np.clip(gray * 0.92, 0, 255).astype(np.uint8), gray,
                           np.clip(gray * 1.04, 0, 255).astype(np.uint8)])
        save(f"galerie-{key}", "galerie", text, color, quality=82)

    with open(out / "manifest.tsv", "w", encoding="utf-8") as f:
        f.write("fichier\tcatégorie\ttexte attendu\n")
        for row in rows:
            f.write("\t".join(row) + "\n")
    total = sum((out / r[0]).stat().st_size for r in rows)
    print(f"{len(rows)} images, {total / 1e6:.1f} Mo")
    return 0


if __name__ == "__main__":
    sys.exit(main())
