#!/usr/bin/env python3
"""Prépare SafeLink dans App Store Connect avec la clé de l'API (ADR 0041).

Compte individuel : seul le titulaire voit « Certificates, Identifiers &
Profiles » sur developer.apple.com. La clé de l'API App Store Connect (rôle
Admin), créée par un Admin dans App Store Connect, suffit pourtant :
- enregistre l'identifiant `com.fasosoft.safelink` s'il n'existe pas, et
  active ses capacités (notifications, « Se connecter avec Apple »), ainsi
  que ceux des extensions (partage, widget) ;
- donne l'identifiant de l'équipe (préfixe de l'identifiant d'appli),
  écrit dans `$GITHUB_OUTPUT` (`team_id`) ;
- dit si l'appli existe déjà dans App Store Connect (`app_exists`).

Avec `--etat`, montre aussi les derniers builds envoyés et leur état de
traitement chez Apple (`PROCESSING`, `VALID`, `INVALID`, `FAILED`).

Avec `--externe`, ouvre le dernier build accepté aux tests externes : textes
de test en français, contact pour l'examen d'Apple (téléphone lu dans les
entrées du lancement, `contact_tel`, jamais affiché), groupe « Proches »
avec lien public, envoi à l'examen bêta d'Apple.

Avec `--appareil`, enregistre chez Apple l'iPhone dont l'identifiant (UDID)
est donné dans les entrées du lancement (`appareil`) : la version de test
(« release-testing », ad hoc) n'installe l'appli que sur les iPhone
enregistrés.

Variables : ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (contenu du .p8).
Aucun secret n'est affiché.

    python3 tools/ios/app_store_connect.py [--etat] [--externe] [--appareil]
"""

import json
import os
import re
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
            contenu = reponse.read()
            return json.loads(contenu) if contenu else {}
    except urllib.error.HTTPError as erreur:
        detail = ""
        try:
            erreurs = json.load(erreur).get("errors", [])
            detail = " ; ".join(
                f"{e.get('code', '')} {e.get('title', '')} {e.get('detail', '')} {json.dumps(e.get('source') or e.get('meta') or {}, ensure_ascii=False)}"
                for e in erreurs
            )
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


# Capacités de l'identifiant, à l'image de ios/Runner/Runner.entitlements
# (lot i2) : notifications et « Se connecter avec Apple ».
CAPACITES = {
    "PUSH_NOTIFICATIONS": None,
    "APPLE_ID_AUTH": [
        {"key": "APPLE_ID_AUTH_APP_CONSENT", "options": [{"key": "PRIMARY_APP_CONSENT"}]}
    ],
}


def capacites(bundle: str) -> None:
    """Active les capacités manquantes de l'identifiant de l'appli."""
    actuelles = {
        c["attributes"].get("capabilityType")
        for c in appel("GET", f"/bundleIds/{bundle}/bundleIdCapabilities").get("data", [])
    }
    for nom, reglages in CAPACITES.items():
        if nom in actuelles:
            continue
        attributs = {"capabilityType": nom}
        if reglages:
            attributs["settings"] = reglages
        appel("POST", "/bundleIdCapabilities", {"data": {
            "type": "bundleIdCapabilities", "attributes": attributs,
            "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bundle}}}}})
        print(f"Capacité {nom} : activée.")
    print("Capacités de l'identifiant : à jour.")


def sortie(nom: str, valeur: str) -> None:
    chemin = os.environ.get("GITHUB_OUTPUT")
    if chemin:
        with open(chemin, "a", encoding="utf-8") as fichier:
            fichier.write(f"{nom}={valeur}\n")


# Extensions de l'appli (lot i3) : identifiant → nom affiché chez Apple.
EXTENSIONS = {
    f"{BUNDLE_ID}.partage": "SafeLink Partage",
    f"{BUNDLE_ID}.widget": "SafeLink Widget",
}


def identifiant(code: str, nom: str) -> dict:
    """Identifiant d'appli chez Apple, enregistré s'il manque."""
    filtre = urllib.parse.urlencode({"filter[identifier]": code, "limit": "20"})
    trouves = [
        b for b in appel("GET", f"/bundleIds?{filtre}").get("data", [])
        if b["attributes"].get("identifier") == code
    ]
    if trouves:
        print(f"Identifiant {code} : déjà enregistré.")
        return trouves[0]
    bundle = appel("POST", "/bundleIds", {"data": {
        "type": "bundleIds",
        "attributes": {"identifier": code, "name": nom, "platform": "IOS"}}})["data"]
    print(f"Identifiant {code} : enregistré.")
    return bundle


def main() -> int:
    bundle = identifiant(BUNDLE_ID, "SafeLink")
    capacites(bundle["id"])
    for code, nom in EXTENSIONS.items():
        identifiant(code, nom)
    equipe = os.environ.get("APPLE_TEAM_ID") or bundle["attributes"].get("seedId", "")
    if len(equipe) != 10 or not equipe.isalnum():
        raise SystemExit("::error::Identifiant de l'équipe introuvable : créer le secret APPLE_TEAM_ID.")
    sortie("team_id", equipe)
    print(f"Équipe : {equipe}")
    if "--appareil" in sys.argv:
        appareil()

    filtre = urllib.parse.urlencode({"filter[bundleId]": BUNDLE_ID})
    applis = appel("GET", f"/apps?{filtre}").get("data", [])
    existe = any(a["attributes"].get("bundleId") == BUNDLE_ID for a in applis)
    sortie("app_exists", "true" if existe else "false")
    if existe:
        appli = next(a for a in applis if a["attributes"].get("bundleId") == BUNDLE_ID)
        print(f"Appli dans App Store Connect : « {appli['attributes'].get('name')} ».")
        if "--etat" in sys.argv:
            etat_des_builds(appli["id"])
        if "--externe" in sys.argv:
            tests_externes(appli["id"])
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


# Textes montrés aux testeurs externes et à l'examen bêta d'Apple.
CONTACT = {"prenom": "Toussaint", "nom": "KOURA", "email": "contact@fasosoft.com"}
GROUPE_EXTERNE = "Proches"
DESCRIPTION = (
    "SafeLink vérifie les liens, les messages, les photos d'écran, les QR codes "
    "et les documents pour repérer les signes d'arnaque, en français, pour le "
    "Burkina Faso. Gratuite, sans publicité ni pistage. Un deuxième avis, pas "
    "une garantie."
)
A_TESTER = (
    "Version d'essai pour iPhone. À essayer : vérifier un lien, un message, une "
    "photo d'écran, un QR code et un document ; Historique ; Alertes ; Conseils. "
    "Pas encore actifs sur iPhone : notifications et connexion au compte."
)
NOTES_EXAMEN = (
    "Aucun compte n'est nécessaire : le compte est facultatif et sa connexion "
    "n'est pas encore active dans cette version. Pour essayer : Accueil › "
    "Vérifier un lien, puis coller par exemple http://orange-money-bonus.xyz/gagner "
    "ou un message comme « Votre compte Orange Money est bloqué, envoyez votre "
    "code secret au 70000000 »."
)
CONFIDENTIALITE = "https://fasosoft.com/projets/safelink/confidentialite.html"


def entree(nom: str) -> str:
    """Entrée du lancement du workflow (fichier de l'évènement)."""
    chemin = os.environ.get("GITHUB_EVENT_PATH")
    if chemin and os.path.exists(chemin):
        with open(chemin, encoding="utf-8") as fichier:
            return str((json.load(fichier).get("inputs") or {}).get(nom, "") or "").strip()
    return ""


def appareil() -> None:
    """Enregistre l'iPhone de test (UDID) chez Apple, ou le réactive."""
    udid = entree("appareil") or os.environ.get("ASC_APPAREIL", "").strip()
    if not re.fullmatch(r"[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40}", udid):
        raise SystemExit(
            "::error::Identifiant de l'iPhone (UDID) absent ou invalide : "
            "Finder › iPhone › cliquer sur la ligne sous le nom jusqu'à « UDID »."
        )
    filtre = urllib.parse.urlencode({"filter[udid]": udid, "limit": "10"})
    trouves = appel("GET", f"/devices?{filtre}").get("data", [])
    if trouves:
        trouve = trouves[0]
        if trouve["attributes"].get("status") != "ENABLED":
            appel("PATCH", f"/devices/{trouve['id']}", {"data": {
                "type": "devices", "id": trouve["id"],
                "attributes": {"status": "ENABLED"}}})
            print("iPhone de test : réactivé.")
        else:
            print(f"iPhone de test : déjà enregistré (« {trouve['attributes'].get('name')} »).")
        return
    appel("POST", "/devices", {"data": {
        "type": "devices",
        "attributes": {"name": f"iPhone de test {udid[-4:]}", "platform": "IOS", "udid": udid}}})
    print("iPhone de test : enregistré.")


def telephone_du_contact() -> str:
    """Lu dans les entrées du lancement (fichier de l'évènement), jamais affiché."""
    chemin = os.environ.get("GITHUB_EVENT_PATH")
    valeur = ""
    if chemin and os.path.exists(chemin):
        with open(chemin, encoding="utf-8") as fichier:
            valeur = (json.load(fichier).get("inputs") or {}).get("contact_tel", "")
    valeur = (valeur or os.environ.get("ASC_CONTACT_TEL", "")).strip()
    if not re.fullmatch(r"\+?[0-9 ]{8,20}", valeur):
        raise SystemExit("::error::Téléphone du contact absent ou invalide (entrée contact_tel, ex. +226…).")
    return valeur


def tests_externes(appli: str) -> None:
    telephone = telephone_du_contact()

    filtre = urllib.parse.urlencode(
        {"filter[app]": appli, "filter[processingState]": "VALID", "filter[expired]": "false",
         "sort": "-uploadedDate", "limit": "1"}
    )
    builds = appel("GET", f"/builds?{filtre}").get("data", [])
    if not builds:
        raise SystemExit("::error::Aucun build accepté (VALID) à ouvrir aux tests externes.")
    build = builds[0]
    print(f"Build choisi : {build['attributes'].get('version')}.")

    # Textes de l'appli pour les testeurs (français).
    attributs = {"description": DESCRIPTION, "feedbackEmail": CONTACT["email"], "privacyPolicyUrl": CONFIDENTIALITE}
    locales = appel("GET", f"/apps/{appli}/betaAppLocalizations").get("data", [])
    print("Langues des informations de test : " + ", ".join(l["attributes"].get("locale", "?") for l in locales))
    francais = next((l for l in locales if l["attributes"].get("locale", "").startswith("fr")), None)
    for autre in locales:
        if autre is not francais and not autre["attributes"].get("description"):
            appel("PATCH", f"/betaAppLocalizations/{autre['id']}",
                  {"data": {"type": "betaAppLocalizations", "id": autre["id"], "attributes": attributs}})
    if francais:
        appel("PATCH", f"/betaAppLocalizations/{francais['id']}",
              {"data": {"type": "betaAppLocalizations", "id": francais["id"], "attributes": attributs}})
    else:
        appel("POST", "/betaAppLocalizations",
              {"data": {"type": "betaAppLocalizations", "attributes": {"locale": "fr-FR", **attributs},
                        "relationships": {"app": {"data": {"type": "apps", "id": appli}}}}})
    print("Informations de test : à jour.")

    # Contact et notes pour l'examen bêta.
    detail = appel("GET", f"/apps/{appli}/betaAppReviewDetail")["data"]
    appel("PATCH", f"/betaAppReviewDetails/{detail['id']}", {"data": {
        "type": "betaAppReviewDetails", "id": detail["id"], "attributes": {
            "contactFirstName": CONTACT["prenom"], "contactLastName": CONTACT["nom"],
            "contactPhone": telephone, "contactEmail": CONTACT["email"],
            "demoAccountRequired": False, "notes": NOTES_EXAMEN}}})
    print("Contact pour l'examen : enregistré.")

    # « À tester » pour ce build.
    locales = appel("GET", f"/builds/{build['id']}/betaBuildLocalizations").get("data", [])
    francais = next((l for l in locales if l["attributes"].get("locale", "").startswith("fr")), None)
    if francais:
        appel("PATCH", f"/betaBuildLocalizations/{francais['id']}",
              {"data": {"type": "betaBuildLocalizations", "id": francais["id"], "attributes": {"whatsNew": A_TESTER}}})
    else:
        appel("POST", "/betaBuildLocalizations",
              {"data": {"type": "betaBuildLocalizations", "attributes": {"locale": "fr-FR", "whatsNew": A_TESTER},
                        "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})
    print("« À tester » : à jour.")

    # Groupe externe avec lien public.
    groupes = appel("GET", f"/apps/{appli}/betaGroups?limit=50").get("data", [])
    groupe = next((g for g in groupes if g["attributes"].get("name") == GROUPE_EXTERNE), None)
    if groupe is None:
        groupe = appel("POST", "/betaGroups", {"data": {
            "type": "betaGroups",
            "attributes": {"name": GROUPE_EXTERNE, "publicLinkEnabled": True,
                           "publicLinkLimitEnabled": False, "feedbackEnabled": True},
            "relationships": {"app": {"data": {"type": "apps", "id": appli}}}}})["data"]
        print(f"Groupe externe « {GROUPE_EXTERNE} » : créé.")
    elif not groupe["attributes"].get("publicLinkEnabled"):
        groupe = appel("PATCH", f"/betaGroups/{groupe['id']}", {"data": {
            "type": "betaGroups", "id": groupe["id"], "attributes": {"publicLinkEnabled": True}}})["data"]
    appel("POST", f"/betaGroups/{groupe['id']}/relationships/builds",
          {"data": [{"type": "builds", "id": build["id"]}]})
    print(f"Build ajouté au groupe « {GROUPE_EXTERNE} ».")

    # Envoi à l'examen bêta (une seule fois par build).
    soumission = appel("GET", f"/builds/{build['id']}/betaAppReviewSubmission").get("data")
    if soumission is None:
        soumission = appel("POST", "/betaAppReviewSubmissions", {"data": {
            "type": "betaAppReviewSubmissions",
            "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})["data"]
        print("Envoyé à l'examen bêta d'Apple.")
    etat = soumission["attributes"].get("betaReviewState")
    lien = appel("GET", f"/betaGroups/{groupe['id']}")["data"]["attributes"].get("publicLink")
    print(f"État de l'examen : {etat}.")
    print(f"Lien public : {lien or 'pas encore donné par Apple'}.")
    resume = os.environ.get("GITHUB_STEP_SUMMARY")
    if resume:
        with open(resume, "a", encoding="utf-8") as fichier:
            fichier.write(f"### Tests externes\n\n- Examen : {etat}\n- Lien public : {lien or '—'}\n")


if __name__ == "__main__":
    sys.exit(main())
