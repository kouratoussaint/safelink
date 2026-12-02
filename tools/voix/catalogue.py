"""Catalogue des phrases enregistrées en langues nationales (issue #81).

La source est `app/lib/core/speech/voice.dart` (identifiants, rôles, clés
des textes) et `app/lib/l10n/app_fr.arb` (textes français).
"""

import json
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
VOICE = RACINE / 'app/lib/core/speech/voice.dart'
ARB = RACINE / 'app/lib/l10n/app_fr.arb'

LANGUES = {'mos': 'Mooré', 'dyu': 'Dioula', 'ful': 'Fulfuldé'}

ROLES = {
    'verdict': 'Verdict (indispensable)',
    'advice': 'Que faire',
    'messageSignal': 'Indices des messages',
    'linkSignal': 'Indices des liens',
    'appSignal': 'Indices des applications',
}


def catalogue():
    """Liste de (identifiant, rôle, texte français), dans l'ordre."""
    source = VOICE.read_text(encoding='utf-8')
    textes = json.loads(ARB.read_text(encoding='utf-8'))
    motif = re.compile(
        r"VoiceClip\(\s*'([a-z_]+)',\s*\.(\w+),\s*\(l\) => l\.(\w+),?\s*\)"
    )
    phrases = [
        (ident, role, textes[cle]) for ident, role, cle in motif.findall(source)
    ]
    if not phrases:
        raise SystemExit('Catalogue introuvable dans voice.dart')
    return phrases
