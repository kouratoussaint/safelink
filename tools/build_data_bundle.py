#!/usr/bin/env python3
"""Construit le fichier de données de référence signé (issue #78, ADR 0019).

Le fichier publié, safelink-donnees.json, est une enveloppe :

    {"format": 1, "payload": "<contenu en base64>", "signature": "<base64>"}

La signature Ed25519 porte sur les octets exacts du contenu ; l'application
la vérifie avec la clé publique embarquée avant toute lecture. Le contenu
reprend packages/safelink_engine/data/brands.json (validé comme pour le
code embarqué) et, s'il existe, packages/safelink_engine/data/scams.json.

La version est la date (secondes UTC) du dernier commit qui a modifié ces
données : la même commande, lancée lors de la construction de l'APK
(--print-version), donne la version des données embarquées. Il faut donc
l'historique complet du dépôt (actions/checkout avec fetch-depth: 0).

Usage :
  build_data_bundle.py --print-version
  build_data_bundle.py --out dist/safelink-donnees.json --key cle.pem
  build_data_bundle.py --out ... --unsigned   (essai local, non publiable)

La signature passe par OpenSSL 3 (openssl pkeyutl -rawin), sans dépendance
Python. La clé privée n'est jamais affichée.
"""
import argparse
import base64
import datetime
import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import generate_brands  # noqa: E402

DATA = ROOT / "packages/safelink_engine/data"
BRANDS = DATA / "brands.json"
SCAMS = DATA / "scams.json"
SOURCES = [BRANDS, SCAMS]
FORMAT = 1


def data_version() -> int:
    """Date (secondes UTC) du dernier commit qui a modifié les données."""
    paths = [str(p.relative_to(ROOT)) for p in SOURCES]
    out = subprocess.run(
        ["git", "log", "-1", "--format=%ct", "--", *paths],
        cwd=ROOT, check=True, capture_output=True, text=True,
    ).stdout.strip()
    if not out:
        raise SystemExit("version introuvable : historique git absent ?")
    return int(out)


def payload(version: int) -> bytes:
    brands = generate_brands.validate(json.loads(BRANDS.read_text("utf-8")))
    doc = {
        "format": FORMAT,
        "version": version,
        "published_at": datetime.datetime.fromtimestamp(
            version, datetime.timezone.utc
        ).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "brands": brands,
    }
    if SCAMS.exists():
        doc["scams"] = json.loads(SCAMS.read_text("utf-8"))["scams"]
    return json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode()


def openssl(*args: str) -> None:
    subprocess.run(["openssl", *args], check=True, capture_output=True)


def sign(content: bytes, key: pathlib.Path) -> bytes:
    with tempfile.TemporaryDirectory() as tmp:
        data = pathlib.Path(tmp) / "payload"
        sig = pathlib.Path(tmp) / "sig"
        pub = pathlib.Path(tmp) / "pub.pem"
        data.write_bytes(content)
        openssl("pkeyutl", "-sign", "-inkey", str(key), "-rawin",
                "-in", str(data), "-out", str(sig))
        # Contrôle immédiat avec la clé publique correspondante.
        openssl("pkey", "-in", str(key), "-pubout", "-out", str(pub))
        openssl("pkeyutl", "-verify", "-pubin", "-inkey", str(pub), "-rawin",
                "-in", str(data), "-sigfile", str(sig))
        signature = sig.read_bytes()
    if len(signature) != 64:
        raise SystemExit("signature Ed25519 attendue (64 octets)")
    return signature


def public_key(key: pathlib.Path) -> str:
    """Clé publique brute (32 octets) en base64, à embarquer dans l'appli."""
    der = subprocess.run(
        ["openssl", "pkey", "-in", str(key), "-pubout", "-outform", "DER"],
        check=True, capture_output=True,
    ).stdout
    return base64.b64encode(der[-32:]).decode()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--print-version", action="store_true")
    parser.add_argument("--out", type=pathlib.Path)
    parser.add_argument("--key", type=pathlib.Path, help="clé privée PEM")
    parser.add_argument("--unsigned", action="store_true")
    parser.add_argument("--version", type=int, help="remplace la version git")
    args = parser.parse_args()
    version = args.version or data_version()
    if args.print_version:
        print(version)
        return 0
    if not args.out or bool(args.key) == args.unsigned:
        parser.error("--out et exactement un de --key ou --unsigned")
    content = payload(version)
    signature = b"" if args.unsigned else sign(content, args.key)
    envelope = {
        "format": FORMAT,
        "payload": base64.b64encode(content).decode(),
        "signature": base64.b64encode(signature).decode(),
    }
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(envelope, separators=(",", ":")) + "\n")
    print(f"{args.out} : version {version}, {len(content)} octets de contenu")
    if args.key:
        print(f"Clé publique : {public_key(args.key)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
