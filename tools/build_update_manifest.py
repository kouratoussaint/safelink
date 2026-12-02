#!/usr/bin/env python3
"""Construit l'annonce signée d'une nouvelle version de SafeLink (ADR 0023).

L'annonce, publiée dans la publication GitHub « maj », dit à l'appli quelle
version existe et quels fichiers télécharger :

    {"format": 1, "payload": "<contenu en base64>", "signature": "<base64>"}

Le contenu (JSON) donne le canal (dev ou release), le tag de la
publication, la révision, la version, la date du commit et, pour chaque
architecture, le nom, la taille et l'empreinte SHA-256 de l'APK. Il est
signé avec la clé des données (secret SAFELINK_DATA_SIGNING_KEY, ADR 0019) :
l'appli vérifie la signature avec la clé publique embarquée, puis
l'empreinte du fichier téléchargé, puis son certificat, avant d'installer.

Usage :
  build_update_manifest.py --channel dev --tag dev-abc1234 --revision abc1234 \\
      --version 0.0.1 --dist dist --out dist/safelink-maj-dev.json --key cle.pem
  build_update_manifest.py ... --unsigned   (essai local, non publiable)
"""

import argparse
import base64
import datetime
import hashlib
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

from build_data_bundle import sign  # noqa: E402

FORMAT = 1
ABIS = ("arm64-v8a", "armeabi-v7a", "x86_64")


def commit_time() -> int:
    out = subprocess.run(
        ["git", "log", "-1", "--format=%ct"],
        cwd=ROOT, check=True, capture_output=True, text=True,
    ).stdout.strip()
    return int(out)


def apks(dist: pathlib.Path) -> list:
    found = []
    for apk in sorted(dist.glob("*.apk")):
        abi = next((a for a in ABIS if apk.name.endswith(f"-{a}.apk")), None)
        if abi is None:
            continue
        found.append({
            "abi": abi,
            "name": apk.name,
            "size": apk.stat().st_size,
            "sha256": hashlib.sha256(apk.read_bytes()).hexdigest(),
        })
    if not found:
        raise SystemExit(f"aucun APK par architecture dans {dist}")
    return found


def payload(args) -> bytes:
    if not re.fullmatch(r"[A-Za-z0-9._-]+", args.tag):
        raise SystemExit("tag invalide")
    when = args.commit_time or commit_time()
    doc = {
        "format": FORMAT,
        "channel": args.channel,
        "tag": args.tag,
        "revision": args.revision,
        "version": args.version,
        "commit_time": when,
        "published_at": datetime.datetime.now(datetime.timezone.utc)
        .strftime("%Y-%m-%dT%H:%M:%SZ"),
        "apks": apks(args.dist),
    }
    return json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--channel", choices=["dev", "release"], required=True)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--commit-time", type=int)
    parser.add_argument("--dist", type=pathlib.Path, required=True)
    parser.add_argument("--out", type=pathlib.Path, required=True)
    parser.add_argument("--key", type=pathlib.Path, help="clé privée PEM")
    parser.add_argument("--unsigned", action="store_true")
    args = parser.parse_args()
    if bool(args.key) == args.unsigned:
        parser.error("exactement un de --key ou --unsigned")
    content = payload(args)
    signature = b"" if args.unsigned else sign(content, args.key)
    envelope = {
        "format": FORMAT,
        "payload": base64.b64encode(content).decode(),
        "signature": base64.b64encode(signature).decode(),
    }
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(envelope, separators=(",", ":")) + "\n")
    print(f"{args.out} : {args.channel} {args.tag}, {len(content)} octets")
    return 0


if __name__ == "__main__":
    sys.exit(main())
