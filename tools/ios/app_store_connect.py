#!/usr/bin/env python3
"""Prépare SafeLink dans App Store Connect avec la clé de l'API (ADR 0041).

Compte individuel : seul le titulaire voit « Certificates, Identifiers &
Profiles » sur developer.apple.com. La clé de l'API App Store Connect (rôle
Admin), créée par un Admin dans App Store Connect, suffit pourtant :
- enregistre l'identifiant `com.fasosoft.safelink` s'il n'existe pas ;
- donne l'identifiant de l'équipe (préfixe de l'identifiant d'appli),
  écrit dans `$GITHUB_OUTPUT` (`team_id`) ;
- dit si l'appli existe déjà dans App Store Connect (`app_exists`).

Avec `--etat`, montre aussi les derniers builds envoyés et leur état de
traitement chez Apple (`PROCESSING`, `VALID`, `INVALID`, `FAILED`).

Variables : ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (contenu du .p8).
Aucun secret n'est affiché.

    python3 tools/ios/app_store_connect.py [--etat]
"""

import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt  # PyJWT, avec cryptography (ES256)

API = "https://api.appstoreconnect.apple.com/v1"
BUNDLE_ID = "com.fasosoft.safelink"


def jeton() -> str:
    maintenant = int(time.time())
    return jwt.encode(
        {
            "iss": os.environ["ASC_ISSUER_ID"],
            "iat": maintenant,
            "exp": maintenant + 15 * 60,
            "aud": "appstoreconnect-v1",
        },
        os.environ["ASC_KEY_P8"],
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


def appel(methode: str, chemin: str, corps: dict | None = None) -> dict:
    requete = urllib.request.Request(
        f"{API}{chemin}",
        method=methode,
        data=json.dumps(corps).encode() if corps is not None else None,
        headers={
            "authorization": f"Bearer {jeton()}",
            "content-type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(requete, timeout=60) as reponse:
            return json.load(reponse)
    except urllib.error.HTTPError as erreur:
        detail = ""
        try:
            erreurs = json.load(erreur).get("errors", [])
            detail = " ; ".join(e.get("detail", e.get("title", "")) for e in erreurs)
        except (ValueError, AttributeError):
            pass
        if erreur.code == 401:
            raise SystemExit(
                "::error::Clé refusée par Apple (401) : vérifier ASC_KEY_ID, "
                "ASC_ISSUER_ID et ASC_KEY_P8."
            ) from None
        if erreur.code == 403:
            raise SystemExit(
                "::error::Clé sans le droit nécessaire (403) : elle doit avoir "
                f"l'accès « Admin ». {detail}"
            ) from None
        raise SystemExit(f"::error::App Store Connect : HTTP {erreur.code}. {detail}") from None


def sortie(nom: str, valeur: str) -> None:
    chemin = os.environ.get("GITHUB_OUTPUT")
    if chemin:
        with open(chemin, "a", encoding="utf-8") as fichier:
            fichier.write(f"{nom}={valeur}\n")


def main() -> int:
    filtre = urllib.parse.urlencode({"filter[identifier]": BUNDLE_ID, "limit": "20"})
    trouves = [
        b for b in appel("GET", f"/bundleIds?{filtre}").get("data", [])
        if b["attributes"].get("identifier") == BUNDLE_ID
    ]
    if trouves:
        bundle = trouves[0]
        print(f"Identifiant {BUNDLE_ID} : déjà enregistré.")
    else:
        bundle = appel(
            "POST",
            "/bundleIds",
            {
                "data": {
                    "type": "bundleIds",
                    "attributes": {
                        "identifier": BUNDLE_ID,
                        "name": "SafeLink",
                        "platform": "IOS",
                    },
                }
            },
        )["data"]
        print(f"Identifiant {BUNDLE_ID} : enregistré.")
    equipe = os.environ.get("APPLE_TEAM_ID") or bundle["attributes"].get("seedId", "")
    if len(equipe) != 10 or not equipe.isalnum():
        raise SystemExit("::error::Identifiant de l'équipe introuvable : créer le secret APPLE_TEAM_ID.")
    sortie("team_id", equipe)
    print(f"Équipe : {equipe}")

    filtre = urllib.parse.urlencode({"filter[bundleId]": BUNDLE_ID})
    applis = appel("GET", f"/apps?{filtre}").get("data", [])
    existe = any(a["attributes"].get("bundleId") == BUNDLE_ID for a in applis)
    sortie("app_exists", "true" if existe else "false")
    if existe:
        appli = next(a for a in applis if a["attributes"].get("bundleId") == BUNDLE_ID)
        print(f"Appli dans App Store Connect : « {appli['attributes'].get('name')} ».")
        if "--etat" in sys.argv:
            etat_des_builds(appli["id"])
    else:
        print(
            "Appli absente d'App Store Connect : la créer (Apps › + › New App, "
            f"Bundle ID {BUNDLE_ID}), puis relancer."
        )
    return 0


def etat_des_builds(appli: str) -> None:
    """Derniers builds de l'appli, du plus récent au plus ancien."""
    filtre = urllib.parse.urlencode(
        {
            "filter[app]": appli,
            "sort": "-uploadedDate",
            "limit": "10",
            "include": "preReleaseVersion,buildBetaDetail",
        }
    )
    reponse = appel("GET", f"/builds?{filtre}")
    versions = {
        i["id"]: i["attributes"].get("version")
        for i in reponse.get("included", [])
        if i["type"] == "preReleaseVersions"
    }
    details = {
        i["id"]: i["attributes"]
        for i in reponse.get("included", [])
        if i["type"] == "buildBetaDetails"
    }
    builds = reponse.get("data", [])
    if not builds:
        print("Aucun build connu d'App Store Connect pour cette appli.")
    lignes = ["### Builds chez Apple", "", "| Version | Build | Envoyé le | Traitement | TestFlight |", "| --- | --- | --- | --- | --- |"]
    for build in builds:
        a = build["attributes"]
        rel = build.get("relationships", {})
        version = versions.get((rel.get("preReleaseVersion", {}).get("data") or {}).get("id"), "?")
        beta = details.get((rel.get("buildBetaDetail", {}).get("data") or {}).get("id"), {})
        ligne = (
            f"{version} ({a.get('version')}) : traitement {a.get('processingState')}, "
            f"envoyé {a.get('uploadedDate')}, expiré {a.get('expired')}, "
            f"chiffrement déclaré {a.get('usesNonExemptEncryption')}, "
            f"test interne {beta.get('internalBuildState')}"
        )
        print(ligne)
        lignes.append(
            f"| {version} | {a.get('version')} | {a.get('uploadedDate')} | {a.get('processingState')} "
            f"| {beta.get('internalBuildState')} |"
        )
    resume = os.environ.get("GITHUB_STEP_SUMMARY")
    if resume:
        with open(resume, "a", encoding="utf-8") as fichier:
            fichier.write("\n".join(lignes) + "\n")


if __name__ == "__main__":
    sys.exit(main())
