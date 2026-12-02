"""Écrit docs/VOIX.md, la liste des phrases à enregistrer.

Usage : python3 tools/voix/document.py
"""

from catalogue import LANGUES, RACINE, ROLES, catalogue

INTRO = """# Voix en langues nationales

Phrases à enregistrer en mooré, dioula et fulfuldé par des locuteurs
natifs (issue #81, ADR 0022). Quand l'utilisateur choisit une langue dans
Paramètres › Voix de « Écouter », SafeLink lit ces enregistrements au lieu
de la voix française du téléphone : le mot d'alerte, la phrase du niveau,
les indices relevés et les gestes à faire. Les noms de sites, les numéros
et les montants ne sont jamais lus en langue nationale.

Une langue est proposée dès que ses **dix phrases du verdict** sont
enregistrées ; les autres phrases s'ajoutent au fur et à mesure (une phrase
manquante est simplement sautée).

## Comment enregistrer

- Une phrase par fichier, nommé par son identifiant : `hero_danger.m4a`,
  `act_do_not_pay.ogg`… Tous les formats courants conviennent (m4a, mp3,
  ogg, opus, wav, note vocale WhatsApp) ; le projet les convertit.
- Dire le **sens** de la phrase française, avec les mots de tous les jours,
  comme on l'expliquerait à un proche ; pas de traduction mot à mot.
- Voix calme et posée, un peu plus lente que dans une conversation ; pièce
  calme, téléphone à 20 cm de la bouche ; une seconde de silence avant et
  après (elle sera coupée).
- Une seule voix par langue, si possible, pour que les phrases
  s'enchaînent naturellement.
- Envoyer un dossier par langue : `mos` (mooré), `dyu` (dioula), `ful`
  (fulfuldé).

Le projet convertit et range les fichiers avec
`python3 tools/voix/importer.py <langue> <dossier>` (WebM Opus mono,
volume harmonisé, silences coupés).

## Accord des voix

Les enregistrements sont distribués avec l'application, sous licence libre.
Avant l'envoi, chaque personne enregistrée donne son accord écrit (un
message suffit) pour une diffusion sous licence
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.fr) et dit si
elle veut être citée dans « À propos », et sous quel nom.

"""


def main():
    lignes = [INTRO]
    role_courant = None
    numero = 0
    for ident, role, texte in catalogue():
        if role != role_courant:
            role_courant = role
            lignes.append(f'\n## {ROLES[role]}\n\n')
            lignes.append('| N° | Fichier | Texte français |\n| --- | --- | --- |\n')
        numero += 1
        texte = texte.replace('|', '\\|')
        lignes.append(f'| {numero} | `{ident}` | {texte} |\n')
    lignes.append(
        '\n## Langues\n\n| Dossier | Langue |\n| --- | --- |\n'
        + ''.join(f'| `{code}` | {nom} |\n' for code, nom in LANGUES.items())
    )
    (RACINE / 'docs/VOIX.md').write_text(''.join(lignes), encoding='utf-8')
    print(f'docs/VOIX.md : {numero} phrases')


if __name__ == '__main__':
    main()
