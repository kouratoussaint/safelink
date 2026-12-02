"""Range les enregistrements d'une langue nationale dans l'application.

Usage : python3 tools/voix/importer.py <langue> <dossier> [--verifier]

<langue> : mos (mooré), dyu (dioula) ou ful (fulfuldé).
<dossier> : fichiers nommés par identifiant (`hero_danger.m4a`…), en m4a,
mp3, ogg, opus, wav, webm, aac ou amr.

Chaque fichier est converti avec ffmpeg en WebM Opus mono 24 kbit/s
(lu par Android 7 et plus), silences du début et de la fin coupés, volume
harmonisé, puis écrit dans app/assets/voix/<langue>/. Le dossier est
ajouté aux ressources de pubspec.yaml. Avec --verifier, rien n'est écrit :
le script dit seulement ce qui manque.
"""

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

from catalogue import LANGUES, RACINE, catalogue

FORMATS = {'.m4a', '.mp3', '.ogg', '.opus', '.wav', '.webm', '.aac', '.amr'}
PUBSPEC = RACINE / 'app/pubspec.yaml'
DUREE_MAX = 12.0

FILTRE = (
    # Silences du début, puis de la fin (en retournant le son).
    'silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.15,'
    'areverse,'
    'silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.25,'
    'areverse,'
    'loudnorm=I=-16:TP=-1.5:LRA=11'
)


def duree(fichier):
    sortie = subprocess.run(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
         '-of', 'default=nw=1:nk=1', str(fichier)],
        capture_output=True, text=True, check=True,
    )
    return float(sortie.stdout.strip() or 0)


def convertir(source, cible):
    subprocess.run(
        ['ffmpeg', '-y', '-v', 'error', '-i', str(source), '-vn',
         '-af', FILTRE, '-ac', '1', '-ar', '48000',
         '-c:a', 'libopus', '-b:a', '24k', '-application', 'voip',
         '-map_metadata', '-1', str(cible)],
        check=True,
    )


def ajouter_au_pubspec(langue):
    ligne = f'    - assets/voix/{langue}/\n'
    texte = PUBSPEC.read_text(encoding='utf-8')
    if ligne in texte:
        return False
    ancre = '  assets:\n'
    if ancre not in texte:
        raise SystemExit('Section assets introuvable dans pubspec.yaml')
    PUBSPEC.write_text(texte.replace(ancre, ancre + ligne, 1), encoding='utf-8')
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('langue', choices=sorted(LANGUES))
    parser.add_argument('dossier', type=Path)
    parser.add_argument('--verifier', action='store_true')
    args = parser.parse_args()
    if not args.verifier and not shutil.which('ffmpeg'):
        raise SystemExit('ffmpeg est nécessaire.')

    phrases = catalogue()
    attendus = {ident: texte for ident, _, texte in phrases}
    indispensables = [ident for ident, role, _ in phrases if role == 'verdict']
    sources = {}
    inconnus = []
    for fichier in sorted(args.dossier.iterdir()):
        if fichier.suffix.lower() not in FORMATS:
            continue
        ident = fichier.stem.lower().replace('-', '_')
        if ident in attendus:
            sources[ident] = fichier
        else:
            inconnus.append(fichier.name)

    cible = RACINE / 'app/assets/voix' / args.langue
    if not args.verifier:
        cible.mkdir(parents=True, exist_ok=True)
    trop_longs = []
    for ident, fichier in sources.items():
        if not args.verifier:
            sortie = cible / f'{ident}.webm'
            convertir(fichier, sortie)
            if duree(sortie) > DUREE_MAX:
                trop_longs.append(ident)

    manquants = [i for i in attendus if i not in sources]
    print(f'{LANGUES[args.langue]} : {len(sources)}/{len(attendus)} phrases')
    for nom in inconnus:
        print(f'  ignoré (identifiant inconnu) : {nom}')
    for ident in trop_longs:
        print(f'  à vérifier (plus de {DUREE_MAX:.0f} s) : {ident}')
    absents = [i for i in indispensables if i not in sources]
    if absents:
        print('  phrases du verdict manquantes, langue pas encore proposée :')
        for ident in absents:
            print(f'    {ident} — {attendus[ident]}')
    elif manquants:
        print(f'  {len(manquants)} autres phrases manquantes (sautées à la lecture)')
    if not args.verifier and sources and ajouter_au_pubspec(args.langue):
        print(f'  assets/voix/{args.langue}/ ajouté à pubspec.yaml')
    return 1 if absents else 0


if __name__ == '__main__':
    sys.exit(main())
