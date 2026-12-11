#!/usr/bin/env python3
"""Génère app/lib/core/icons/safe_icons.dart (icônes bicolores de SafeLink).

Les icônes viennent de Phosphor Icons, style « duotone » (licence MIT), tel
que publié dans le package phosphor_flutter 2.1.0 :
https://pub.dev/api/archives/phosphor_flutter-2.1.0.tar.gz
Seule la police Phosphor-Duotone.ttf est copiée dans l'appli
(app/assets/fonts/), avec la liste des icônes utilisées ci-dessous : la
compilation ne garde que ces glyphes.

Usage : python3 tools/icons/generate_icons.py <dossier phosphor_flutter>
         [--check]
Chaque icône a deux glyphes : le trait (principal) et l'aplat (second),
dessiné pâli ou dans une autre couleur par DuoIcon.
"""

import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "app/lib/core/icons/safe_icons.dart"

# Nom dans l'appli -> nom Phosphor. Le nom dans l'appli dit à quoi sert
# l'icône ; ajoutez-en ici, puis relancez l'outil.
ICONS = {
    "accessibility": "person",
    "wallet": "wallet",
    "account": "userCircle",
    "adminPanel": "userGear",
    "route": "arrowsSplit",
    "email": "at",
    "android": "androidLogo",
    "buildings": "buildings",
    "apps": "squaresFour",
    "article": "article",
    "assignment": "clipboardText",
    "attachment": "paperclip",
    "magic": "magicWand",
    "mic": "microphone",
    "moreHoriz": "dotsThree",
    "badge": "identificationBadge",
    "block": "prohibit",
    "brokenImage": "imageBroken",
    "bubbles": "circlesThree",
    "bug": "bug",
    "callEnd": "phoneDisconnect",
    "call": "phone",
    "campaign": "megaphone",
    "chat": "chatCircle",
    "checkCircle": "checkCircle",
    "check": "check",
    "chevronRight": "caretRight",
    "circle": "circle",
    "close": "x",
    "cloudOff": "cloudSlash",
    "code": "code",
    "contacts": "addressBook",
    "copy": "copy",
    "cut": "scissors",
    "paste": "clipboard",
    "pasteEmpty": "clipboardText",
    "exchange": "swap",
    "delete": "trash",
    "deleteSweep": "broom",
    "description": "fileText",
    "dialpad": "dotsNine",
    "dns": "hardDrives",
    "doNotDisturb": "minusCircle",
    "doNotTouch": "handPalm",
    "download": "downloadSimple",
    "emergency": "firstAid",
    "trophy": "trophy",
    "error": "warningCircle",
    "event": "calendarBlank",
    "expandMore": "caretDown",
    "exploreOff": "compass",
    "factCheck": "listChecks",
    "feedback": "chatCenteredText",
    "newItem": "sparkle",
    "fingerprint": "fingerprint",
    "flag": "flag",
    "folderOpen": "folderOpen",
    "folderShared": "folderUser",
    "quote": "quotes",
    "forum": "chats",
    "shieldWarning": "shieldWarning",
    "groupAdd": "userPlus",
    "groups": "users",
    "help": "question",
    "history": "clockCounterClockwise",
    "historyOff": "clockCountdown",
    "home": "house",
    "hourglass": "hourglass",
    "inbox": "tray",
    "info": "info",
    "file": "file",
    "installMobile": "deviceMobile",
    "key": "key",
    "language": "globe",
    "layers": "stack",
    "lightbulb": "lightbulb",
    "link": "link",
    "linkOff": "linkBreak",
    "list": "list",
    "dragHandle": "dotsSixVertical",
    "edit": "pencilSimple",
    "police": "policeCar",
    "lockClock": "lockKey",
    "lockOpen": "lockOpen",
    "lock": "lock",
    "lockReset": "password",
    "mail": "envelope",
    "mailRead": "envelopeOpen",
    "mask": "detective",
    "moneyOff": "moneyWavy",
    "notificationsActive": "bellRinging",
    "notifications": "bell",
    "openInFull": "arrowsOut",
    "outgoingMail": "paperPlaneTilt",
    "password": "password",
    "payments": "money",
    "personOff": "userMinus",
    "personSearch": "userFocus",
    "phishing": "fishSimple",
    "phone": "deviceMobile",
    "phoneDisabled": "phoneSlash",
    "phoneForwarded": "phoneOutgoing",
    "phoneInTalk": "phoneCall",
    "phoneLock": "deviceMobileSpeaker",
    "camera": "camera",
    "photoLibrary": "images",
    "photoSize": "frameCorners",
    "pin": "numpad",
    "pushPin": "pushPin",
    "archive": "archive",
    "medal": "medal",
    "heart": "heart",
    "graduationCap": "graduationCap",
    "images": "images",
    "calendarCheck": "calendarCheck",
    "notePencil": "notePencil",
    "place": "mapPin",
    "play": "playCircle",
    "public": "globe",
    "qrCode": "qrCode",
    "radioUnchecked": "circle",
    "gift": "gift",
    "refresh": "arrowClockwise",
    "rule": "listChecks",
    "save": "floppyDisk",
    "screenshot": "image",
    "sdCardAlert": "warningOctagon",
    "search": "magnifyingGlass",
    "searchOff": "magnifyingGlassMinus",
    "tag": "tag",
    "settings": "gear",
    "share": "shareNetwork",
    "iosShare": "export",
    "addToHome": "plusSquare",
    "safari": "compass",
    "shield": "shield",
    "playStore": "googlePlayLogo",
    "smartphone": "deviceMobile",
    "sms": "chatText",
    "spellcheck": "textAa",
    "storefront": "storefront",
    "ruler": "ruler",
    "supportAgent": "headset",
    "swipeDown": "arrowDown",
    "systemUpdate": "arrowCircleDown",
    "textFields": "textT",
    "comedy": "maskHappy",
    "timer": "timer",
    "toggleOn": "toggleRight",
    "touch": "handPointing",
    "translate": "translate",
    "travelExplore": "globeHemisphereWest",
    "tune": "slidersHorizontal",
    "verified": "sealCheck",
    "verifiedUser": "shieldCheck",
    "videocam": "videoCamera",
    "visibilityOff": "eyeSlash",
    "visibility": "eye",
    "volumeUp": "speakerHigh",
    "warning": "warning",
    "web": "browser",
    "widgets": "squaresFour",
    "wifi": "wifiHigh",
    "work": "briefcase",
    "arrowBack": "arrowLeft",
    "caretLeft": "caretLeft",
    "film": "filmSlate",
}


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 1:
        sys.exit(__doc__)
    source = pathlib.Path(args[0]) / "lib/src/phosphor_icons_duotone.dart"
    text = source.read_text(encoding="utf-8")
    glyphs = {
        name: (int(primary, 16), int(secondary, 16))
        for name, primary, secondary in re.findall(
            r"static const (\w+) = PhosphorDuotoneIconData\(\s*(0x[0-9a-f]+),"
            r"\s*PhosphorIconData\((0x[0-9a-f]+), 'Duotone'\)",
            text,
        )
    }
    missing = sorted(p for p in ICONS.values() if p not in glyphs)
    if missing:
        sys.exit(f"icônes Phosphor inconnues : {missing}")
    lines = [
        "// Fichier généré par tools/icons/generate_icons.py : ne pas modifier.",
        "// Icônes Phosphor (style duotone), licence MIT.",
        "",
        "import 'package:flutter/widgets.dart';",
        "",
        "/// Icônes de SafeLink, en deux couches : le trait ([Icon] seul) et",
        "/// l'aplat ([secondaryOf]), que DuoIcon dessine pâli ou coloré.",
        "abstract final class SafeIcons {",
        "  /// Famille de la police des icônes.",
        "  static const fontFamily = 'PhosphorDuotone';",
        "",
    ]
    for name in sorted(ICONS):
        primary, _ = glyphs[ICONS[name]]
        lines += [
            f"  /// Phosphor « {ICONS[name]} ».",
            f"  static const {name} = IconData(0x{primary:x}, fontFamily: fontFamily);",
            "",
        ]
    lines += [
        "  /// Aplat de chaque icône, par point de code du trait.",
        "  static const Map<int, IconData> secondaryOf = {",
    ]
    seen = set()
    for name in sorted(ICONS):
        primary, secondary = glyphs[ICONS[name]]
        if primary in seen:
            continue
        seen.add(primary)
        lines.append(
            f"    0x{primary:x}: IconData(0x{secondary:x}, fontFamily: fontFamily),"
        )
    lines += ["  };", "}", ""]
    content = "\n".join(lines)
    if "--check" in sys.argv:
        if OUT.read_text(encoding="utf-8") != content:
            sys.exit(f"{OUT} n'est pas à jour")
        print("icônes à jour")
        return
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(content, encoding="utf-8")
    print(f"{OUT.relative_to(ROOT)} : {len(ICONS)} icônes")


if __name__ == "__main__":
    main()
