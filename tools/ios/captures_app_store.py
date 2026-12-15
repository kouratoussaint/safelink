#!/usr/bin/env python3
"""Captures de la fiche App Store (lot i4) : met en page les écrans rendus
par `app/tool/captures/app_store_test.dart` (fond aux couleurs de SafeLink,
phrase en haut, écran dans un iPhone avec sa barre d'état).

    cd app && flutter test tool/captures/app_store_test.dart --update-goldens
    python3 tools/ios/captures_app_store.py

Sortie : `app/tool/captures/app-store/` en 1320 × 2868 (iPhone à grand écran,
« 6,9 pouces ») et 1206 × 2622 (iPhone à écran moyen), sans transparence.
"""
import pathlib

from PIL import Image, ImageDraw, ImageFilter, ImageFont

RACINE = pathlib.Path(__file__).resolve().parents[2]
ENTREE = RACINE / "app/tool/captures/sortie"
SORTIE = RACINE / "app/tool/captures/app-store"
POLICES = RACINE / "app/assets/fonts"

# Phrase de chaque écran : courte, sans promesse de sécurité totale.
ECRANS = [
    ("1-accueil", "Un lien ou un message reçu ?\nVérifiez avant de cliquer."),
    ("2-message", "SafeLink repère les signes\nd’arnaque et dit quoi faire."),
    ("3-phrases", "Chaque phrase suspecte,\nexpliquée simplement."),
    ("4-lien", "Les faux sites qui imitent\nles vrais sont signalés."),
    ("5-alertes", "Les arnaques du moment,\nvérifiées par l’équipe."),
    ("6-conseils", "Déjà piégé ? SafeLink dit\nquoi faire, pas à pas."),
]

L, H = 1320, 2868
VERT = (15, 122, 108)
ENCRE = (14, 26, 43)


def degrade(taille):
    """Fond vertical : vert de SafeLink vers l'encre."""
    w, h = taille
    fond = Image.new("RGB", taille)
    trace = ImageDraw.Draw(fond)
    for y in range(h):
        t = y / (h - 1)
        trace.line([(0, y), (w, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(VERT, ENCRE)))
    return fond


def barre_etat(ecran):
    """Barre d'état d'iPhone (9:41, île dynamique, réseau, batterie)."""
    trace = ImageDraw.Draw(ecran)
    police = ImageFont.truetype(str(POLICES / "PlusJakartaSans-Bold.ttf"), 50)
    milieu = 93  # 62 points × 3 / 2 : milieu de la zone de la barre d'état
    trace.text((150, milieu), "9:41", font=police, fill=ENCRE, anchor="mm")
    w = ecran.width
    trace.rounded_rectangle([w / 2 - 190, milieu - 55, w / 2 + 190, milieu + 55], radius=55, fill=(0, 0, 0))
    x = w - 300
    for i, haut in enumerate([14, 22, 30, 38]):
        trace.rounded_rectangle([x + i * 18, milieu + 19 - haut, x + i * 18 + 12, milieu + 19], radius=3, fill=ENCRE)
    x = w - 200
    trace.rounded_rectangle([x, milieu - 18, x + 70, milieu + 18], radius=10, outline=ENCRE, width=4)
    trace.rounded_rectangle([x + 7, milieu - 11, x + 58, milieu + 11], radius=5, fill=ENCRE)
    trace.rounded_rectangle([x + 74, milieu - 7, x + 80, milieu + 7], radius=3, fill=ENCRE)


def page(nom, phrase):
    ecran = Image.open(ENTREE / f"{nom}.png").convert("RGB")
    barre_etat(ecran)
    toile = degrade((L, H))
    taille = 92
    while True:
        police = ImageFont.truetype(str(POLICES / "PlusJakartaSans-ExtraBold.ttf"), taille)
        if max(police.getlength(ligne) for ligne in phrase.split("\n")) <= L - 160:
            break
        taille -= 2
    ImageDraw.Draw(toile).multiline_text(
        (L / 2, 300), phrase, font=police, fill="white", anchor="mm", align="center", spacing=26
    )
    # iPhone : écran réduit, coins arrondis, cadre sombre et ombre.
    largeur = 1040
    hauteur = round(ecran.height * largeur / ecran.width)
    ecran = ecran.resize((largeur, hauteur), Image.LANCZOS)
    rayon, cadre = 120, 26
    x, y = (L - largeur) // 2, 560
    ombre = Image.new("L", (L, H), 0)
    ImageDraw.Draw(ombre).rounded_rectangle(
        [x - cadre, y - cadre + 30, x + largeur + cadre, y + hauteur + cadre + 30], radius=rayon + cadre, fill=150
    )
    toile.paste((0, 0, 0), mask=ombre.filter(ImageFilter.GaussianBlur(45)))
    ImageDraw.Draw(toile).rounded_rectangle(
        [x - cadre, y - cadre, x + largeur + cadre, y + hauteur + cadre], radius=rayon + cadre, fill=(20, 22, 26)
    )
    masque = Image.new("L", ecran.size, 0)
    ImageDraw.Draw(masque).rounded_rectangle([0, 0, largeur - 1, hauteur - 1], radius=rayon, fill=255)
    toile.paste(ecran, (x, y), masque)
    return toile


def main():
    for dossier in ("6,9 pouces - 1320x2868", "6,3 pouces - 1206x2622"):
        (SORTIE / dossier).mkdir(parents=True, exist_ok=True)
    for nom, phrase in ECRANS:
        grande = page(nom, phrase)
        grande.save(SORTIE / "6,9 pouces - 1320x2868" / f"{nom}.png")
        grande.resize((1206, 2622), Image.LANCZOS).save(SORTIE / "6,3 pouces - 1206x2622" / f"{nom}.png")
        print(nom)


if __name__ == "__main__":
    main()
