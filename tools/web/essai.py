#!/usr/bin/env python3
"""Essai de SafeLink Web dans Chrome sans écran (workflow « Appli web »).

Sert le site compilé à son adresse définitive (`--base`, par défaut
/projets/safelink/app/), l'ouvre dans Chrome comme un téléphone, attend le
premier écran, garde une capture et échoue si une erreur non rattrapée
apparaît dans la page. Avec `--photo` et `--qr` (lot W3), lit aussi le
texte d'une capture (tesseract.js) et un QR code (zxing-wasm) dans la page,
avec les bibliothèques servies par le site.

    python3 tools/web/essai.py app/build/web capture.png [--chrome CHEMIN]
        [--photo IMAGE --texte "attendu"] [--qr IMAGE --lien "attendu"]

Nécessite le paquet Python `playwright` (sans ses navigateurs : Chrome du
système est utilisé).
"""

import argparse
import asyncio
import base64
import functools
import http.server
import shutil
import sys
import tempfile
import threading
from pathlib import Path

from playwright.async_api import async_playwright


def serve(root: Path, port: int) -> http.server.ThreadingHTTPServer:
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(root))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


# Avertissement de Tesseract (résolution de l'image estimée) : sans gravité.
BENIGN = ("Estimating resolution as",)

READ = """async ([name, b64]) => {
    const bytes = Uint8Array.from(atob(b64), c => c.charCodeAt(0));
    return await window[name](bytes);
}"""


async def run(url: str, capture: Path, chrome: str, wait_ms: int, checks: list) -> int:
    errors: list[str] = []
    async with async_playwright() as p:
        browser = await p.chromium.launch(executable_path=chrome, args=["--no-sandbox"])
        page = await browser.new_page(
            viewport={"width": 412, "height": 900},
            device_scale_factor=2,
            is_mobile=True,
            has_touch=True,
        )
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.on(
            "console",
            lambda m: errors.append(m.text)
            if m.type == "error" and not m.text.startswith(BENIGN)
            else None,
        )
        response = await page.goto(url, wait_until="networkidle")
        if response is None or response.status != 200:
            print(f"::error::Page introuvable : {url}")
            return 1
        await page.wait_for_selector("flutter-view", timeout=60_000)
        await page.wait_for_timeout(wait_ms)
        await page.screenshot(path=str(capture))
        title = await page.title()
        for function, image, expected in checks:
            data = base64.b64encode(image.read_bytes()).decode()
            result = await page.evaluate(READ, [function, data])
            text = result.get("text", "") if isinstance(result, dict) else (result or "")
            if expected not in text:
                errors.append(f"{function} : « {expected} » introuvable")
            else:
                print(f"{function} : « {expected} » lu")
        await browser.close()
    print(f"Titre : {title}")
    if errors:
        for e in errors[:20]:
            print(f"::error::{e[:300]}")
        return 1
    print("Aucune erreur dans la page.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("site", type=Path)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--base", default="/projets/safelink/app/")
    parser.add_argument("--chrome", default=shutil.which("google-chrome") or "google-chrome")
    parser.add_argument("--attente", type=int, default=8000, help="ms après le chargement")
    parser.add_argument("--photo", type=Path, help="capture dont le texte est lu")
    parser.add_argument("--texte", default="Orange Money", help="texte attendu sur la capture")
    parser.add_argument("--qr", type=Path, help="image d'un QR code")
    parser.add_argument("--lien", default="https://", help="contenu attendu du QR code")
    args = parser.parse_args()
    checks = []
    if args.photo:
        checks.append(("safelinkReadImage", args.photo, args.texte))
    if args.qr:
        checks.append(("safelinkReadQr", args.qr, args.lien))
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        target = root / args.base.strip("/")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(args.site, target)
        server = serve(root, 8765)
        try:
            return asyncio.run(
                run(
                    f"http://127.0.0.1:8765{args.base}",
                    args.capture,
                    args.chrome,
                    args.attente,
                    checks,
                )
            )
        finally:
            server.shutdown()


if __name__ == "__main__":
    sys.exit(main())
