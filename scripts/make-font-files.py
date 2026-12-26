#!/usr/bin/env python3
"""Writes pkg/app/font_files.blood from the two fonts in pkg/app/fonts.
Run from the repository root: python3 scripts/make-font-files.py"""
import base64
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / "pkg" / "app" / "fonts"
OUT = ROOT / "pkg" / "app" / "font_files.blood"


def coded(name: str) -> str:
    return base64.b64encode((FONTS / name).read_bytes()).decode("ascii")


text = (
    "/// The heading and icon fonts Hades brings where Apple's fonts are not: Barlow Condensed Medium\n"
    "/// in place of Avenir Next Condensed, and 28 icons cut from Lucide. Both are free to ship.\n"
    "/// Made by scripts/make-font-files.py from pkg/app/fonts/hades-headings.ttf and hades-icons.ttf.\n"
    "namespace hades.app\n"
    "\n"
    f'pub const HEADING_FONT_BASE64: str = "{coded("hades-headings.ttf")}"\n'
    f'pub const ICON_FONT_BASE64: str = "{coded("hades-icons.ttf")}"\n'
)
OUT.write_text(text)
