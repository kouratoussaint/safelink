#!/usr/bin/env python3
"""Tests de bout en bout de SafeLink sur émulateur Android (issue #29).

Le vrai APK (build release, x86_64) est piloté de l'extérieur par adb :
intentions Android (partage à froid et à chaud, sélection de texte, fichier
joint), toucher, touches système, autorisations. L'écran est lu par
`uiautomator dump`, qui voit l'arbre d'accessibilité de Flutter : l'APK des
tests est construit avec `--dart-define=SAFELINK_E2E=true`, qui garde cet
arbre toujours construit.

Ce que les tests d'écran (flutter test) ne voient pas est couvert ici : le
code Kotlin (réception des partages, sélection de texte, tuile, panneau
rapide, bulle), le manifeste, les autorisations Android, le scanner réel et
le démarrage à froid.

Usage :
    run_tests.py --apk app-release.apk --api 36 --out resultats/

Sorties dans --out : résultats (JSON et Markdown), capture d'écran et
contenu de l'écran à la fin de chaque test, journal Android. Le résumé
Markdown est ajouté au résumé de la tâche GitHub ($GITHUB_STEP_SUMMARY).
Code de sortie : 0 si tous les tests passent.

Dépendances : Python 3 et adb (Android SDK), rien d'autre.
"""
from __future__ import annotations

import argparse
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import time
import traceback
import xml.etree.ElementTree as ET

PKG = 'com.fasosoft.safelink'
MAIN = f'{PKG}/.MainActivity'
QUICK = f'{PKG}/.QuickCheckActivity'
TILE = f'{PKG}/.ClipboardTileService'

# Repères des écrans (textes de app/lib/l10n/app_fr.arb ; espaces
# insécables et apostrophes typographiques normalisées par norm()).
# L'Accueil : phrase d'accroche en haut, « Plus rapide » quand il a défilé
# (l'illustration pousse les raccourcis plus bas).
HOME = ('SafeLink cherche les signes', 'Plus rapide')
REAL_SITE = 'Le vrai site'
CONTENTS = 'Dans ce message'


class Failure(Exception):
    """Échec d'un test, avec un message lisible."""


def norm(text: str) -> str:
    return (text.replace(' ', ' ').replace(' ', ' ')
            .replace('’', "'"))


def adb(*args: str, check: bool = True, timeout: float = 90) -> str:
    result = subprocess.run(['adb', *args], capture_output=True, text=True,
                            timeout=timeout)
    if check and result.returncode != 0:
        raise Failure(f"adb {' '.join(args)[:120]} : {result.stderr.strip()[:300]}")
    return result.stdout


def sh(command: str, check: bool = True, timeout: float = 90) -> str:
    return adb('shell', command, check=check, timeout=timeout)


class Screen:
    """Contenu de l'écran lu par uiautomator."""

    def __init__(self, xml: str):
        self.nodes = []
        try:
            root = ET.fromstring(xml)
        except ET.ParseError:
            return
        for node in root.iter('node'):
            bounds = re.findall(r'\d+', node.get('bounds', ''))
            if len(bounds) != 4:
                continue
            x1, y1, x2, y2 = map(int, bounds)
            self.nodes.append({
                'text': norm(node.get('text', '')),
                'desc': norm(node.get('content-desc', '')),
                'center': ((x1 + x2) // 2, (y1 + y2) // 2),
                'area': max(0, x2 - x1) * max(0, y2 - y1),
                'package': node.get('package', ''),
            })

    def find(self, pattern: str):
        """Plus petit élément visible dont le texte contient `pattern`."""
        wanted = norm(pattern)
        found = [n for n in self.nodes
                 if n['area'] > 0 and (wanted in n['text'] or wanted in n['desc'])]
        return min(found, key=lambda n: n['area']) if found else None

    def find_any(self, *patterns: str):
        """Premier élément trouvé parmi plusieurs textes."""
        return next(filter(None, (self.find(p) for p in patterns)), None)

    def texts(self) -> list[str]:
        out = []
        for node in self.nodes:
            for value in (node['text'], node['desc']):
                if value and value not in out:
                    out.append(value)
        return out


class Device:
    """Émulateur piloté par adb."""

    def __init__(self, api: int, out: pathlib.Path):
        self.api = api
        self.out = out
        self.root = False
        size = re.search(r'(\d+)x(\d+)', sh('wm size'))
        self.width, self.height = (int(size[1]), int(size[2])) if size else (1080, 1920)

    def dump(self) -> Screen:
        for _ in range(4):
            output = sh('uiautomator dump /sdcard/safelink-ui.xml', check=False,
                        timeout=60)
            if 'dumped to' in output.lower():
                return Screen(adb('exec-out', 'cat', '/sdcard/safelink-ui.xml',
                                  check=False))
            time.sleep(1)
        return Screen('<hierarchy/>')

    def wait_for(self, *patterns: str, timeout: float = 45):
        """Attend qu'un des textes apparaisse ; renvoie l'élément."""
        deadline = time.monotonic() + timeout
        screen = Screen('<hierarchy/>')
        while time.monotonic() < deadline:
            screen = self.dump()
            for pattern in patterns:
                node = screen.find(pattern)
                if node:
                    return node
            time.sleep(1)
        visible = ' | '.join(t.replace('\n', ' ')[:60] for t in screen.texts()[:25])
        raise Failure(f"introuvable : {' / '.join(patterns)} — à l'écran : {visible or 'rien'}")

    def wait_gone(self, pattern: str, timeout: float = 20) -> None:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if not self.dump().find(pattern):
                return
            time.sleep(1)
        raise Failure(f'toujours à l’écran : {pattern}')

    def tap(self, *patterns: str, timeout: float = 45) -> None:
        x, y = self.wait_for(*patterns, timeout=timeout)['center']
        sh(f'input tap {x} {y}')
        time.sleep(1)

    def scroll_to(self, pattern: str, swipes: int = 10):
        for _ in range(swipes):
            node = self.dump().find(pattern)
            if node and node['center'][1] < self.height * 0.85:
                return node
            x = self.width // 2
            sh(f'input swipe {x} {int(self.height * 0.75)} {x} {int(self.height * 0.35)} 400')
            time.sleep(1)
        raise Failure(f'introuvable en faisant défiler : {pattern}')

    def back(self) -> None:
        sh('input keyevent 4')
        time.sleep(1.5)

    def start(self, args: str) -> None:
        out = sh(f'am start -W {args}', check=False)
        if 'Error' in out or 'Exception' in out:
            raise Failure(f'am start : {out.strip()[:300]}')
        time.sleep(1)

    def share(self, text: str, cold: bool = False) -> None:
        if cold:
            sh(f'am force-stop {PKG}')
            time.sleep(1)
        self.start(f'-a android.intent.action.SEND -t text/plain '
                   f'--es android.intent.extra.TEXT {shlex.quote(text)} -n {MAIN}')

    def select(self, text: str) -> None:
        self.start(f'-a android.intent.action.PROCESS_TEXT -t text/plain '
                   f'--es android.intent.extra.PROCESS_TEXT {shlex.quote(text)} -n {MAIN}')

    def home(self) -> None:
        """Revient à l'accueil de SafeLink, quel que soit l'écran."""
        for _ in range(4):
            if self.dump().find_any(*HOME):
                return
            self.back()
        self.start(f'-n {MAIN}')
        try:
            self.wait_for(*HOME, timeout=10)
        except Failure:
            # Rouverte sur un autre onglet (Paramètres…) : revenir à l'Accueil.
            self.tap('Accueil')
            self.wait_for(*HOME)

    def grant(self, permission: str) -> None:
        sh(f'pm grant {PKG} android.permission.{permission}', check=False)

    def revoke(self, permission: str) -> None:
        sh(f'pm revoke {PKG} android.permission.{permission}', check=False)

    def capture(self, name: str) -> None:
        safe = re.sub(r'[^a-z0-9-]+', '-', name.lower()).strip('-')
        png = subprocess.run(['adb', 'exec-out', 'screencap', '-p'],
                             capture_output=True, timeout=60).stdout
        (self.out / f'{safe}.png').write_bytes(png)
        (self.out / f'{safe}.txt').write_text('\n'.join(self.dump().texts()),
                                             encoding='utf-8')


# ---------------------------------------------------------------- tests


def test_installation(d: Device) -> None:
    """Installation neuve, présentation de première ouverture jusqu'à l'accueil."""
    adb('uninstall', PKG, check=False)
    adb('install', '-r', str(ARGS.apk), timeout=240)
    # Android 13 et plus : les alertes de la communauté demandent
    # l'autorisation des notifications au premier lancement ; accordée
    # d'avance pour que la question ne cache pas l'écran.
    d.grant('POST_NOTIFICATIONS')
    sh('logcat -c', check=False)
    d.start(f'-n {MAIN}')
    d.wait_for('Vérifiez avant de cliquer', timeout=60)
    for _ in range(8):
        screen = d.dump()
        if screen.find_any(*HOME):
            return
        for label in ('Continuer', 'Commencer', 'Suivant', 'Passer'):
            node = screen.find(label)
            if node:
                sh('input tap {} {}'.format(*node['center']))
                time.sleep(1.5)
                break
        else:
            time.sleep(1)
    d.wait_for(*HOME)


def test_partage_a_chaud(d: Device) -> None:
    """Partage d'un lien, SafeLink déjà ouvert : analyse, puis Retour vers l'accueil."""
    d.home()
    d.share('https://lefaso.net/')
    d.wait_for(REAL_SITE, timeout=90)
    d.wait_for('lefaso.net')
    d.back()
    d.wait_for(*HOME)


def test_partage_a_froid(d: Device) -> None:
    """Partage d'un lien, SafeLink fermé : démarrage par le partage, analyse."""
    d.share('https://www.sonabel.bf/', cold=True)
    d.wait_for(REAL_SITE, timeout=90)
    d.wait_for('sonabel.bf')
    d.back()
    d.wait_for(*HOME)


def test_partage_plusieurs_liens(d: Device) -> None:
    """Texte à deux liens : écran de choix, puis analyse du message entier."""
    d.share('Payez ici https://colis-bf.top/payer ou sur www.suivi.exemple.org')
    d.wait_for('Partage reçu')
    d.tap('Tout le message')
    d.wait_for('Niveau de risque', timeout=90)
    d.scroll_to(CONTENTS)
    d.home()


def test_partage_message(d: Device) -> None:
    """Message sans lien, à froid : analysé tout de suite comme un message."""
    d.share('Félicitations ! Vous avez gagné 500 000 F. Envoyez 5 000 F de '
            'frais au 70 12 34 56 pour recevoir votre gain.', cold=True)
    # Le verdict, puis « Phrase par phrase » (PR n° 152) : le contenu du
    # message est plus bas.
    d.wait_for('Niveau de risque', timeout=90)
    d.scroll_to(CONTENTS)
    d.home()


def test_partage_photo(d: Device) -> None:
    """Image partagée inaccessible : « Image illisible », rien d'inventé."""
    d.start(f'-a android.intent.action.SEND -t image/png '
            f'--eu android.intent.extra.STREAM content://media/external/images/media/999999 '
            f'-n {MAIN}')
    d.wait_for('Image illisible')
    d.home()


CAPTURE = pathlib.Path(__file__).with_name('capture-sms.png')
CAPTURE_NAME = 'safelink-capture.png'


def media_uri(name: str) -> str | None:
    out = sh('content query --uri content://media/external/images/media '
             f'--projection _id --where "_display_name=\'{name}\'"', check=False)
    found = re.findall(r'_id=(\d+)', out)
    return f'content://media/external/images/media/{found[-1]}' if found else None


def add_capture(d: Device) -> str:
    """Ajoute la capture d'un faux SMS à la galerie ; renvoie son adresse."""
    if d.api >= 29:
        sh('content insert --uri content://media/external/images/media '
           f'--bind _display_name:s:{CAPTURE_NAME} --bind mime_type:s:image/png '
           '--bind relative_path:s:Pictures/')
        uri = media_uri(CAPTURE_NAME)
        if uri is None:
            raise Failure('capture non ajoutée à la galerie')
        with CAPTURE.open('rb') as image:
            subprocess.run(['adb', 'shell', f'content write --uri {uri}'],
                           stdin=image, check=True, timeout=60)
        return uri
    adb('push', str(CAPTURE), f'/sdcard/Pictures/{CAPTURE_NAME}')
    sh('am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE '
       f'-d file:///sdcard/Pictures/{CAPTURE_NAME}')
    for _ in range(20):
        uri = media_uri(CAPTURE_NAME)
        if uri:
            return uri
        time.sleep(1)
    raise Failure('capture non indexée par la galerie')


def test_capture_ecran(d: Device) -> None:
    """Capture d'écran partagée : texte lu sur le téléphone (Tesseract), montré, puis vérifié."""
    uri = add_capture(d)
    started = time.monotonic()
    # L'autorisation de lecture accordée par le shell porte sur l'adresse
    # des données (-d) : `am start` ne recopie pas EXTRA_STREAM dans le
    # ClipData comme le fait une vraie appli qui partage. Android refuse
    # qu'un processus root accorde une adresse : avec adb root, le partage
    # part de l'utilisateur shell (2000).
    shell = 'su 2000 ' if d.root else ''
    out = sh(f'{shell}am start -W -a android.intent.action.SEND -t image/png '
             f'-d {uri} --eu android.intent.extra.STREAM {uri} '
             f'--grant-read-uri-permission -n {MAIN}', check=False)
    if 'Error' in out or 'Exception' in out:
        raise Failure(f'am start : {out.strip()[:300]}')
    # Depuis la capture annotée (ADR 0027), le résultat s'affiche tout de
    # suite, avec la capture et ses passages marqués.
    d.wait_for('Sur la photo', timeout=120)
    print(f'  lecture de la capture : {time.monotonic() - started:.1f} s')
    d.wait_for('Danger', timeout=10)
    d.home()


CHOOSERS = ('android', 'com.android.intentresolver')


def test_partage_image(d: Device) -> None:
    """Résultat partagé en image : aperçu, puis menu de partage d'Android (FileProvider)."""
    d.share('https://orange-verif.top/login', cold=False)
    d.wait_for(REAL_SITE, timeout=90)
    d.scroll_to('Partager le résultat en image')
    d.tap('Partager le résultat en image')
    d.wait_for('Image à partager')
    # Le bouton « Partager » lui-même, pas un texte qui le contient.
    for _ in range(10):
        node = next((n for n in d.dump().nodes
                     if n['area'] > 0 and 'Partager' in (n['text'], n['desc'])),
                    None)
        if node:
            break
        time.sleep(1)
    else:
        raise Failure('bouton « Partager » introuvable')
    x, y = node['center']
    sh(f'input tap {x} {y}')
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        if any(n['package'] in CHOOSERS for n in d.dump().nodes):
            break
        time.sleep(1)
    else:
        raise Failure("menu de partage d'Android non ouvert")
    d.back()
    d.home()


def test_signalement(d: Device) -> None:
    """« Signaler l'arnaque » : confirmation, puis la page officielle Alerte-BCLCC hors de SafeLink."""
    d.share('https://orange-verif.top/login', cold=False)
    d.wait_for(REAL_SITE, timeout=90)
    d.scroll_to('Signaler à Alerte-BCLCC')
    d.tap('Signaler à Alerte-BCLCC')
    d.wait_for('alerte.bclcc.gov.bf')
    d.tap('Ouvrir la page')
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        # Page demandée au système : ligne « START … dat=https://alerte… ».
        log = adb('logcat', '-d', check=False, timeout=120)
        if any('START' in line and 'alerte.bclcc.gov.bf' in line
               for line in log.splitlines()):
            break
        screen = d.dump()
        if screen.find('La page n’a pas pu s’ouvrir.'):
            # Image sans navigateur : refus expliqué, rien d'autre ouvert.
            print('    (aucun navigateur sur cette image : refus expliqué)')
            break
        time.sleep(1)
    else:
        raise Failure('page officielle non demandée au système')
    d.home()


def test_selection_de_texte(d: Device) -> None:
    """« Vérifier avec SafeLink » sur un texte sélectionné à deux liens."""
    d.select('Votre colis : https://colis-bf.top/suivi ou https://lefaso.net/')
    d.wait_for('Texte sélectionné')
    d.home()
    d.select('https://lefaso.net/')
    d.wait_for(REAL_SITE, timeout=90)
    d.home()


def test_panneau_rapide(d: Device) -> None:
    """Panneau rapide (tuile du volet ; directement avant Android 9) : presse-papiers vide expliqué, « Fermer »."""
    sh(f'am force-stop {PKG}')
    if d.api >= 29:
        sh(f'cmd statusbar add-tile {TILE}', check=False)
        # Comme un vrai toucher : réglages rapides ouverts, la tuile a le
        # temps de se lier (démarrage de SafeLink). Volet fermé, SystemUI
        # retire l'autorisation de lancer le panneau avant que la tuile
        # reçoive le clic (« Launching activity before click », bogue
        # 339290820 corrigé derrière qs_custom_tile_click_guaranteed_bug_fix).
        sh('cmd statusbar expand-settings', check=False)
        time.sleep(5)
        out = sh(f'cmd statusbar click-tile {TILE}', check=False)
        if 'rror' in out or 'xception' in out:
            raise Failure(f'tuile : {out.strip()[:200]}')
    elif d.root:
        d.start(f'-n {QUICK}')
    else:
        raise Failure('accès root indisponible pour ouvrir le panneau')
    d.wait_for('Vérification rapide', timeout=60)
    d.wait_for('Rien n')
    d.tap('Fermer')
    d.wait_gone('Vérification rapide')


def test_widget(d: Device) -> None:
    """Widget « Coller et vérifier » : déclaré ; dès Android 8, ajouté à l'écran d'accueil puis touché : panneau rapide."""
    if 'PasteCheckWidget' not in sh('dumpsys appwidget', check=False):
        raise Failure('widget non déclaré à Android')
    if d.api < 26:
        # Avant Android 8, pas d'ajout proposé par l'appli : déclaré suffit.
        return
    d.home()
    d.tap('Paramètres')
    d.tap('Raccourcis')
    d.scroll_to('Coller et vérifier')
    # La ligne et son bouton « Ajouter » forment un seul élément
    # d'accessibilité : le bouton est à droite de la ligne.
    row = d.dump().find('Coller et vérifier')
    if not row or 'Ajouter' not in row['desc'] + row['text']:
        raise Failure('bouton « Ajouter » du widget introuvable')
    sh(f"input tap {int(d.width * 0.82)} {row['center'][1]}")
    # Confirmation de l'écran d'accueil (Launcher3).
    d.tap('Add to home screen', 'Add automatically', 'ADD AUTOMATICALLY',
          'Ajouter automatiquement', "Ajouter à l'écran d'accueil", timeout=30)
    sh('input keyevent 3')
    time.sleep(2)
    d.tap('Coller et vérifier')
    d.wait_for('Vérification rapide', timeout=60)
    d.wait_for('Rien n')
    d.tap('Fermer')
    d.wait_gone('Vérification rapide')


def test_bulle(d: Device) -> None:
    """Bulle flottante : indisponible avant Android 8 ; sinon activée, service et notification présents, puis désactivée."""
    d.home()
    d.tap('Paramètres')
    d.tap('Raccourcis')
    d.scroll_to('Bulle flottante')
    if d.api < 26:
        d.wait_for('Non disponible sur ce téléphone')
        d.home()
        return
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow', check=False)
    if d.api >= 33:
        d.grant('POST_NOTIFICATIONS')
    d.tap('Bulle flottante')
    d.wait_for('Bulle activée')
    deadline = time.monotonic() + 20
    while 'BubbleService' not in sh(f'dumpsys activity services {PKG}', check=False):
        if time.monotonic() > deadline:
            raise Failure('le service de la bulle ne tourne pas')
        time.sleep(1)
    if PKG not in sh('dumpsys notification', check=False):
        raise Failure('aucune notification de la bulle')
    d.tap('Bulle flottante')
    deadline = time.monotonic() + 20
    while 'BubbleService' in sh(f'dumpsys activity services {PKG}', check=False):
        if time.monotonic() > deadline:
            raise Failure('le service de la bulle tourne encore')
        time.sleep(1)
    d.home()


def test_notifications_arnaques(d: Device) -> None:
    """Arnaques du moment : notifications activées, vérification Android du fichier signé, notification affichée."""
    if d.api >= 33:
        d.grant('POST_NOTIFICATIONS')
    d.home()
    d.tap('Paramètres')
    d.tap('Notifications')
    d.scroll_to('Prévenir des nouvelles arnaques')
    d.tap('Prévenir des nouvelles arnaques')
    # APK des tests : la vérification part tout de suite, sans arnaque
    # déjà vue ; elle télécharge le fichier publié et vérifie sa signature.
    deadline = time.monotonic() + 120
    while True:
        # Notification n° 79 de SafeLink (le texte peut être masqué dans
        # dumpsys selon la version d'Android).
        notes = sh('dumpsys notification', check=False)
        if any(f'pkg={PKG}' in line and 'id=79' in line
               for line in notes.splitlines()):
            break
        if time.monotonic() > deadline:
            log = adb('logcat', '-d', '-s', 'SafeLinkArnaques', check=False,
                      timeout=60)
            raise Failure('aucune notification des arnaques du moment ; '
                          + ' | '.join(log.splitlines()[-3:]))
        time.sleep(2)
    d.tap('Prévenir des nouvelles arnaques')
    d.home()


def test_scanner(d: Device) -> None:
    """Scanner : caméra autorisée (consigne visible), Retour ; refusée (explication de la bibliothèque)."""
    d.grant('CAMERA')
    d.home()
    d.scroll_to('Scanner un QR code')
    d.tap('Scanner un QR code')
    d.wait_for('Visez le QR code', timeout=60)
    d.back()
    d.wait_for(*HOME)
    # Refus : retirer l'autorisation arrête l'application (Android).
    d.revoke('CAMERA')
    d.start(f'-n {MAIN}')
    d.wait_for(*HOME)
    d.scroll_to('Scanner un QR code')
    d.tap('Scanner un QR code')
    d.tap('Deny', 'DENY', "Don't allow", 'Refuser', timeout=30)
    d.wait_for('Accès à la caméra désactivé', 'Choisir une photo', timeout=30)
    d.back()
    d.wait_for(*HOME)


def test_mes_applis(d: Device) -> None:
    """« Mes applis » : liste des applis installées lue sur le téléphone, rapport affiché."""
    d.home()
    d.scroll_to('Vérifier mes applis')
    d.tap('Vérifier mes applis')
    d.wait_for('Vos applis, vérifiées une par une', timeout=30)
    d.tap('Vérifier mes applis')
    node = d.wait_for('installée par vous', 'installées par vous', timeout=60)
    print(f"  rapport : {node['text'] or node['desc']}"[:200])
    d.back()
    d.wait_for(*HOME)


TESTS = [
    test_installation,
    test_partage_a_chaud,
    test_partage_a_froid,
    test_partage_plusieurs_liens,
    test_partage_message,
    test_partage_photo,
    test_capture_ecran,
    test_partage_image,
    test_selection_de_texte,
    test_panneau_rapide,
    test_widget,
    test_bulle,
    test_scanner,
    test_mes_applis,
    test_notifications_arnaques,
    # En dernier : l'adresse signalée reste dans le presse-papiers, que le
    # panneau rapide lirait.
    test_signalement,
]


def crashes() -> list[str]:
    log = adb('logcat', '-d', '-v', 'time', check=False, timeout=120)
    (ARGS.out / 'logcat.txt').write_text(log, encoding='utf-8')
    found = []
    lines = log.splitlines()
    for i, line in enumerate(lines):
        if 'FATAL EXCEPTION' in line or 'ANR in ' + PKG in line:
            block = '\n'.join(lines[i:i + 6])
            if PKG in block:
                found.append(block)
    return found


def main() -> int:
    ARGS.out.mkdir(parents=True, exist_ok=True)
    adb('wait-for-device', timeout=300)
    root = adb('root', check=False, timeout=60)
    adb('wait-for-device', timeout=300)
    device = Device(ARGS.api, ARGS.out)
    device.root = 'cannot' not in root.lower() and 'production' not in root.lower()
    results = []
    stop = False
    for test in TESTS:
        name = test.__name__.removeprefix('test_')
        if stop:
            results.append({'test': name, 'ok': False, 'detail': 'non lancé : installation en échec', 'seconds': 0})
            continue
        start = time.monotonic()
        try:
            test(device)
            ok, detail = True, ''
        except Failure as error:
            ok, detail = False, str(error)
        except Exception as error:  # noqa: BLE001 — tout échec est rapporté
            ok, detail = False, f'{type(error).__name__} : {error}'
            traceback.print_exc()
        seconds = round(time.monotonic() - start, 1)
        try:
            device.capture(f'{len(results) + 1:02d}-{name}')
        except Exception:  # noqa: BLE001
            pass
        print(f"{'OK ' if ok else 'ÉCHEC'} {name} ({seconds} s) {detail}", flush=True)
        results.append({'test': name, 'ok': ok, 'detail': detail, 'seconds': seconds,
                        'doc': (test.__doc__ or '').strip()})
        if name == 'installation' and not ok:
            stop = True
        if not ok and name != 'installation':
            # Repartir d'un état connu pour le test suivant.
            try:
                sh(f'am force-stop {PKG}', check=False)
                device.start(f'-n {MAIN}')
            except Exception:  # noqa: BLE001
                pass
    fatal = crashes()
    results.append({'test': 'aucun plantage', 'ok': not fatal,
                    'detail': '\n---\n'.join(fatal)[:2000], 'seconds': 0,
                    'doc': 'Aucune exception fatale ni ANR de SafeLink dans le journal Android.'})
    (ARGS.out / 'resultats.json').write_text(
        json.dumps({'api': ARGS.api, 'results': results}, ensure_ascii=False, indent=2),
        encoding='utf-8')
    passed = sum(r['ok'] for r in results)
    lines = [f'## Émulateur API {ARGS.api} : {passed}/{len(results)}', '',
             '| Test | Résultat | Durée | Détail |', '| --- | --- | --- | --- |']
    for r in results:
        detail = r['detail'].replace('|', '/').replace('\n', ' ')[:200]
        lines.append(f"| {r['test']} | {'✅' if r['ok'] else '❌'} | {r['seconds']} s | {detail} |")
    summary = '\n'.join(lines) + '\n'
    (ARGS.out / 'resume.md').write_text(summary, encoding='utf-8')
    if os.environ.get('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a', encoding='utf-8') as f:
            f.write(summary)
    print(summary)
    return 0 if passed == len(results) else 1


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--apk', type=pathlib.Path, required=True)
    parser.add_argument('--api', type=int, required=True)
    parser.add_argument('--out', type=pathlib.Path, required=True)
    ARGS = parser.parse_args()
    sys.exit(main())
