#!/usr/bin/env python3
"""Writes pkg/app/font_files.blood from the seven fonts in pkg/app/fonts.
Run from the repository root: python3 scripts/make-font-files.py"""
import base64
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / "pkg" / "app" / "fonts"
OUT = ROOT / "pkg" / "app" / "font_files.blood"

FACES = {
    "HEADING_FONT_BASE64": "hades-headings.ttf",
    "ICON_FONT_BASE64": "hades-icons.ttf",
    "TEXT_REGULAR_FONT_BASE64": "hades-text-regular.ttf",
    "TEXT_MEDIUM_FONT_BASE64": "hades-text-medium.ttf",
    "TEXT_SEMIBOLD_FONT_BASE64": "hades-text-semibold.ttf",
    "TEXT_BOLD_FONT_BASE64": "hades-text-bold.ttf",
    "MONO_FONT_BASE64": "hades-mono.ttf",
}


def coded(name: str) -> str:
    return base64.b64encode((FONTS / name).read_bytes()).decode("ascii")


lines = [
    "/// The seven typefaces Hades brings where Apple's fonts are not: Barlow Condensed Regular",
    "/// in place of Avenir Next Condensed, the four Inter text weights, JetBrains Mono, and 28",
    "/// icons cut from Lucide. All are free to ship. Made by scripts/make-font-files.py.",
    "namespace hades.app",
    "",
]
for constant, file in FACES.items():
    lines.append(f'pub const {constant}: str = "{coded(file)}"')
OUT.write_text("\n".join(lines) + "\n")
