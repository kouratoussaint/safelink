#!/usr/bin/env python3
"""Met SafeLink Web en ligne par FTP (workflow « Publier le site »).

    SAFELINK_FTP_HOST=… SAFELINK_FTP_USER=… SAFELINK_FTP_PASSWORD=… \\
        python3 tools/web/publier.py dossier/app [--dossier-distant .] [--essai]

Le compte FTP du porteur est limité au dossier du site
(`public_html/projets/safelink/app`) ; `--dossier-distant` est relatif à
sa racine (par défaut, la racine elle-même).

Ordre d'envoi, pour que le site reste utilisable pendant la mise en ligne :
1. les fichiers nouveaux ou changés, sauf les fichiers d'entrée — les
   fichiers à empreinte (`main.dart.0123abcd.js`…) arrivent à côté des
   anciens, que l'ancienne page continue d'utiliser ;
2. les fichiers d'entrée (`.htaccess`, manifeste, `index.html` en dernier),
   chacun envoyé sous un nom provisoire puis renommé : la nouvelle version
   prend la place de l'ancienne d'un coup ;
3. la suppression des fichiers que la nouvelle version n'utilise plus.

La connexion est chiffrée (FTPS) si le serveur le propose, en FTP simple
sinon. Le mot de passe n'est jamais affiché.
"""

import argparse
import ftplib
import os
import posixpath
import ssl
import sys
import time
from pathlib import Path

# Fichiers d'entrée, envoyés en dernier et dans cet ordre.
ENTREES = [
    ".htaccess",
    "manifest.json",
    "version.json",
    "flutter_service_worker.js",
    "flutter_bootstrap.js",
    "index.html",
]

# Fichiers de compilation à ne jamais mettre en ligne.
IGNORES = {".last_build_id"}

# Garde-fou : un site de SafeLink compte des centaines de fichiers.
MINIMUM_FICHIERS = 20


def connecter(adresse: str, utilisateur: str, mot_de_passe: str) -> ftplib.FTP:
    """FTPS explicite si le serveur l'accepte, FTP simple sinon.

    [adresse] : `ftp.exemple.com` ou `ftp.exemple.com:2121`.
    """
    hote, _, port = adresse.partition(":")
    port_ftp = int(port) if port else 21
    try:
        contexte = ssl.create_default_context()
        # Hébergements mutualisés : le certificat est souvent celui du
        # serveur, pas celui du domaine. Le chiffrement protège quand même
        # le mot de passe et les fichiers sur le réseau.
        contexte.check_hostname = False
        contexte.verify_mode = ssl.CERT_NONE
        ftp = ftplib.FTP_TLS(timeout=60, context=contexte)
        ftp.connect(hote, port_ftp)
        ftp.login(utilisateur, mot_de_passe)
        ftp.prot_p()
        print("Connexion chiffrée (FTPS).")
        return ftp
    except (ftplib.error_perm, ssl.SSLError, OSError) as erreur:
        if isinstance(erreur, ftplib.error_perm) and str(erreur).startswith("530"):
            raise SystemExit("::error::Identifiant ou mot de passe FTP refusé.")
        print("FTPS refusé par le serveur : connexion FTP simple.")
    ftp = ftplib.FTP(timeout=60)
    try:
        ftp.connect(hote, port_ftp)
    except OSError as erreur:
        raise SystemExit(f"::error::Serveur FTP injoignable ({type(erreur).__name__}).")
    try:
        ftp.login(utilisateur, mot_de_passe)
    except ftplib.error_perm as erreur:
        raise SystemExit(f"::error::Connexion FTP refusée ({str(erreur)[:3]}).")
    return ftp


def lister(ftp: ftplib.FTP, dossier: str) -> dict[str, int] | None:
    """Fichiers distants (chemin relatif → taille), ou `None` si le serveur
    ne sait pas les décrire (pas de commande MLSD)."""
    fichiers: dict[str, int] = {}
    try:
        list(ftp.mlsd(dossier, facts=["type"]))
    except ftplib.error_perm:
        return None

    def parcourir(relatif: str) -> None:
        chemin = posixpath.join(dossier, relatif) if relatif else dossier
        try:
            entrees = list(ftp.mlsd(chemin, facts=["type", "size"]))
        except ftplib.error_perm:
            return
        for nom, faits in entrees:
            if nom in (".", ".."):
                continue
            sous = posixpath.join(relatif, nom) if relatif else nom
            if faits.get("type") == "dir":
                parcourir(sous)
            elif faits.get("type") == "file":
                fichiers[sous] = int(faits.get("size", -1))

    parcourir("")
    return fichiers


def creer_dossiers(ftp: ftplib.FTP, dossier: str, relatif: str, faits: set[str]) -> None:
    parties = posixpath.dirname(relatif).split("/")
    courant = ""
    for partie in parties:
        if not partie:
            continue
        courant = posixpath.join(courant, partie) if courant else partie
        if courant in faits:
            continue
        try:
            ftp.mkd(posixpath.join(dossier, courant))
        except ftplib.error_perm:
            pass  # existe déjà
        faits.add(courant)


def envoyer(ftp: ftplib.FTP, local: Path, distant: str, provisoire: bool) -> None:
    cible = distant + ".envoi" if provisoire else distant
    for essai in range(3):
        try:
            with local.open("rb") as flux:
                ftp.storbinary(f"STOR {cible}", flux)
            if provisoire:
                ftp.rename(cible, distant)
            return
        except ftplib.error_temp:
            if essai == 2:
                raise
            time.sleep(3)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("site", type=Path, help="dossier « app » décompressé")
    parser.add_argument("--dossier-distant", default=".")
    parser.add_argument("--essai", action="store_true", help="n'envoie rien, affiche le plan")
    args = parser.parse_args()

    hote = os.environ.get("SAFELINK_FTP_HOST", "").strip()
    utilisateur = os.environ.get("SAFELINK_FTP_USER", "").strip()
    mot_de_passe = os.environ.get("SAFELINK_FTP_PASSWORD", "")
    if not (hote and utilisateur and mot_de_passe):
        print("::error::Secrets FTP manquants (SAFELINK_FTP_HOST, _USER, _PASSWORD).")
        return 1

    locaux = {
        p.relative_to(args.site).as_posix(): p
        for p in sorted(args.site.rglob("*"))
        if p.is_file() and not p.name.endswith(".map") and p.name not in IGNORES
    }
    if len(locaux) < MINIMUM_FICHIERS or "index.html" not in locaux:
        print(f"::error::Site incomplet ({len(locaux)} fichiers) : rien n'est envoyé.")
        return 1

    ftp = connecter(hote, utilisateur, mot_de_passe)
    dossier = args.dossier_distant.rstrip("/") or "."
    distants = lister(ftp, dossier)
    supprimer = distants is not None
    if distants is None:
        # Sans MLSD : noms seulement ; tout est envoyé, rien n'est supprimé.
        noms = {posixpath.basename(n) for n in ftp.nlst(dossier)} - {".", ".."}
        distants = {nom: -1 for nom in noms}
        print("Le serveur ne décrit pas ses fichiers : tout est envoyé, rien n'est supprimé.")

    # Garde-fou : le compte FTP doit ouvrir sur le dossier du site. Un
    # dossier qui contient autre chose qu'un site SafeLink (par exemple la
    # racine du site de FasoSoft) n'est jamais touché. Aucun nom de fichier
    # distant n'est affiché : le journal est public.
    racine = {c.split("/")[0] for c in distants}
    if distants and "flutter_bootstrap.js" not in racine:
        print(
            f"::error::Le dossier FTP contient déjà {len(racine)} élément(s) "
            "qui ne forment pas un site SafeLink : rien n'est envoyé. Le "
            "compte FTP doit ouvrir sur public_html/projets/safelink/app "
            "(vide ou avec une version précédente de SafeLink)."
        )
        ftp.quit()
        return 1

    a_envoyer = [
        chemin
        for chemin, fichier in locaux.items()
        if chemin not in ENTREES and distants.get(chemin) != fichier.stat().st_size
    ]
    entrees = [e for e in ENTREES if e in locaux]
    a_supprimer = sorted(set(distants) - set(locaux)) if supprimer else []

    print(
        f"Site : {len(locaux)} fichiers ; en ligne : {len(distants)}. "
        f"À envoyer : {len(a_envoyer)} + {len(entrees)} fichiers d'entrée ; "
        f"à supprimer : {len(a_supprimer)}."
    )
    if args.essai:
        print("Essai : rien n'a été envoyé ni supprimé.")
        ftp.quit()
        return 0

    dossiers_faits: set[str] = set()
    for numero, chemin in enumerate(a_envoyer, 1):
        creer_dossiers(ftp, dossier, chemin, dossiers_faits)
        envoyer(ftp, locaux[chemin], posixpath.join(dossier, chemin), provisoire=False)
        if numero % 50 == 0:
            print(f"  {numero}/{len(a_envoyer)} envoyés")
    for chemin in entrees:
        envoyer(ftp, locaux[chemin], posixpath.join(dossier, chemin), provisoire=True)
        print(f"  {chemin} remplacé")
    for chemin in a_supprimer:
        try:
            ftp.delete(posixpath.join(dossier, chemin))
        except ftplib.error_perm as erreur:
            print(f"  (non supprimé : {chemin} — {erreur})")
    # Dossiers devenus vides : du plus profond au moins profond.
    vides = sorted(
        {posixpath.dirname(c) for c in a_supprimer if posixpath.dirname(c)}
        - {posixpath.dirname(c) for c in locaux},
        key=lambda d: d.count("/"),
        reverse=True,
    )
    for vide in vides:
        try:
            ftp.rmd(posixpath.join(dossier, vide))
        except ftplib.error_perm:
            pass
    ftp.quit()
    print("Site en ligne.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
