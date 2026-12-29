#!/usr/bin/env python3
"""Legacy 64x64 SVG -> PNG icon generator for the Nightwatch Campaign mod.

All 69 image icons in assets/icons/ are now Baku-rendered 256x256 PNGs
(see tools/baku/render_icons_*.js and docs/BAKU_ART_PIPELINE.md section 3).
This historical SVG generator no longer overwrites them by default.

Usage:
    python3 tools/nightwatch_art/generate_icons.py --force-legacy

With --force-legacy it writes SVG sources to tools/nightwatch_art/svg/<item_id>.svg
and renders legacy 64x64 assets/icons/icon_<item_id>.png files through
librsvg + cairo, then rebuilds preview_sheet.png. Only the six Nightwatch item
IDs listed in ICONS are generated.
"""
from __future__ import annotations

import ctypes
import os
import subprocess
import sys

OUTLINE = "#13111d"
NIGHT = "#1b1b33"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SVG_DIR = os.path.join(ROOT, "tools", "nightwatch_art", "svg")
ICON_DIR = os.path.join(ROOT, "assets", "icons")
SHEET_PATH = os.path.join(ROOT, "tools", "nightwatch_art", "preview_sheet.png")


def svg_doc(body: str, defs: str = "") -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<defs>{defs}</defs>
<g stroke-linejoin="round" stroke-linecap="round">
{body}
</g>
</svg>
"""


def moonlit_bow() -> str:
    return svg_doc(
        f"""
<defs>
  <radialGradient id="moonGlow" cx="0.35" cy="0.35" r="0.75">
    <stop offset="0" stop-color="#f4fbff"/>
    <stop offset="0.55" stop-color="#a8d8f0"/>
    <stop offset="1" stop-color="#4f7fa8"/>
  </radialGradient>
</defs>
<path d="M16,6 Q50,20 40,32 Q50,44 16,58" fill="none" stroke="{OUTLINE}" stroke-width="9"/>
<path d="M16,6 Q50,20 40,32 Q50,44 16,58" fill="none" stroke="#3b4f8a" stroke-width="4.8"/>
<path d="M16,6 Q50,20 40,32 Q50,44 16,58" fill="none" stroke="#9fc7ef" stroke-width="1.5" opacity="0.85"/>
<path d="M16,6 L40,32 L16,58" fill="none" stroke="#d8ecff" stroke-width="1.8"/>
<rect x="35" y="27" width="8" height="10" rx="2.5" fill="#6b4b9a" stroke="{OUTLINE}" stroke-width="2.4"/>
<circle cx="39" cy="32" r="2.2" fill="#bfe9ff"/>
<line x1="6" y1="32" x2="57" y2="32" stroke="{OUTLINE}" stroke-width="4.6"/>
<line x1="6" y1="32" x2="57" y2="32" stroke="#cfe6f7" stroke-width="2"/>
<polygon points="60,32 49,26 51,32 49,38" fill="#e8f7ff" stroke="{OUTLINE}" stroke-width="2.2"/>
<path d="M8,32 L15,26 L13,32 L15,38 Z" fill="#7f6fd4" stroke="{OUTLINE}" stroke-width="2"/>
<path d="M48,12 A9,9 0 1,0 57,25 A7,7 0 1,1 48,12 Z" fill="url(#moonGlow)" stroke="{OUTLINE}" stroke-width="1.8"/>
<circle cx="20" cy="14" r="1.6" fill="#e8f7ff"/>
<circle cx="52" cy="44" r="1.5" fill="#e8f7ff"/>
""",
    )


def lantern_spear() -> str:
    body = f"""
<g transform="rotate(42 32 32)">
  <rect x="29.6" y="15" width="4.8" height="44" rx="2" fill="#7b5b3a" stroke="{OUTLINE}" stroke-width="2.6"/>
  <rect x="29.2" y="20" width="5.6" height="4" rx="1.6" fill="#d9b25c" stroke="{OUTLINE}" stroke-width="1.8"/>
  <rect x="29.2" y="49" width="5.6" height="4" rx="1.6" fill="#d9b25c" stroke="{OUTLINE}" stroke-width="1.8"/>
  <polygon points="32,3 41,16 32,25 23,16" fill="#c6d3e2" stroke="{OUTLINE}" stroke-width="2.8"/>
  <polygon points="32,6 37,15 32,20" fill="#f2f8ff" opacity="0.75"/>
  <rect x="23" y="24" width="18" height="4.4" rx="2" fill="#d9b25c" stroke="{OUTLINE}" stroke-width="2.2"/>
  <path d="M42,34 Q50,38 48,48 Q44,54 34,52 Q28,50 30,42 Q32,36 42,34 Z" fill="#ffd679" stroke="{OUTLINE}" stroke-width="2.4"/>
  <path d="M41,38 Q45,40 44,46 Q41,49 36,48 Q33,45 36,41 Z" fill="#fff3bd"/>
  <path d="M34,27 L34,34 M40,27 L40,35" stroke="#d9b25c" stroke-width="2"/>
  <circle cx="44" cy="31" r="2.2" fill="#fff3bd"/>
  <path d="M21,29 Q15,38 19,47 Q21,40 25,36 Z" fill="#3f7f8f" stroke="{OUTLINE}" stroke-width="2.2"/>
  <line x1="32" y1="7" x2="32" y2="22" stroke="#ffffff" stroke-width="1.4" opacity="0.8"/>
</g>
"""
    return svg_doc(
        body,
        defs="""
<radialGradient id="lanternGlow" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#fff3bd" stop-opacity="0.9"/>
  <stop offset="1" stop-color="#ffb347" stop-opacity="0"/>
</radialGradient>
""",
    )


def dusk_tome() -> str:
    return svg_doc(
        f"""
<defs>
  <linearGradient id="duskCover" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#7b4bb8"/>
    <stop offset="1" stop-color="#2a1548"/>
  </linearGradient>
</defs>
<rect x="12" y="7" width="42" height="50" rx="4" fill="#1c0f30" stroke="{OUTLINE}" stroke-width="3"/>
<rect x="21" y="13" width="32" height="42" rx="2" fill="#efe4cf" stroke="{OUTLINE}" stroke-width="2.4"/>
<line x1="25" y1="47" x2="49" y2="47" stroke="#bfa98c" stroke-width="2"/>
<line x1="25" y1="51" x2="49" y2="51" stroke="#bfa98c" stroke-width="2"/>
<rect x="16" y="7" width="38" height="42" rx="3" fill="url(#duskCover)" stroke="{OUTLINE}" stroke-width="2.5"/>
<rect x="20" y="11" width="30" height="34" rx="2" fill="none" stroke="#f0b45c" stroke-width="1.8"/>
<rect x="12" y="7" width="8" height="50" rx="3" fill="#170d29" stroke="{OUTLINE}" stroke-width="3"/>
<line x1="16" y1="13" x2="16" y2="51" stroke="#f0b45c" stroke-width="1.5" opacity="0.7"/>
<circle cx="35" cy="28" r="10" fill="#ffb85c" stroke="{OUTLINE}" stroke-width="2.2"/>
<path d="M35,18 A10,10 0 0,0 35,38 A7.5,10 0 0,1 35,18 Z" fill="#2a1548"/>
<path d="M35,41 L39,45 L35,49 L31,45 Z" fill="#ffd98c" stroke="{OUTLINE}" stroke-width="1.4"/>
<circle cx="45" cy="19" r="1.5" fill="#ffe2a8"/>
<circle cx="24" cy="20" r="1.3" fill="#ffe2a8"/>
""",
    )


def starlight_tome() -> str:
    return svg_doc(
        f"""
<defs>
  <linearGradient id="starCover" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#3d6cb8"/>
    <stop offset="1" stop-color="#142247"/>
  </linearGradient>
</defs>
<rect x="12" y="7" width="42" height="50" rx="4" fill="#0f1a36" stroke="{OUTLINE}" stroke-width="3"/>
<rect x="21" y="13" width="32" height="42" rx="2" fill="#eef2f8" stroke="{OUTLINE}" stroke-width="2.4"/>
<line x1="25" y1="47" x2="49" y2="47" stroke="#b8c4d8" stroke-width="2"/>
<line x1="25" y1="51" x2="49" y2="51" stroke="#b8c4d8" stroke-width="2"/>
<rect x="16" y="7" width="38" height="42" rx="3" fill="url(#starCover)" stroke="{OUTLINE}" stroke-width="2.5"/>
<rect x="20" y="11" width="30" height="34" rx="2" fill="none" stroke="#cfe6ff" stroke-width="1.8"/>
<rect x="12" y="7" width="8" height="50" rx="3" fill="#0b1430" stroke="{OUTLINE}" stroke-width="3"/>
<line x1="16" y1="13" x2="16" y2="51" stroke="#cfe6ff" stroke-width="1.5" opacity="0.65"/>
<polygon points="35,17 38.5,26 48,28.5 38.5,31 35,40 31.5,31 22,28.5 31.5,26"
         fill="#f6fbff" stroke="{OUTLINE}" stroke-width="2"/>
<polygon points="35,22 37,27 42,28.5 37,30 35,35 33,30 28,28.5 33,27" fill="#8fd0ff"/>
<path d="M23,18 L23,21 M21.5,19.5 L24.5,19.5" stroke="#dff1ff" stroke-width="1.6"/>
<path d="M46,38 L46,41 M44.5,39.5 L47.5,39.5" stroke="#dff1ff" stroke-width="1.6"/>
<circle cx="45" cy="18" r="1.5" fill="#ffffff"/>
<circle cx="25" cy="39" r="1.4" fill="#bfe4ff"/>
""",
    )


def shadow_cloak() -> str:
    return svg_doc(
        f"""
<defs>
  <linearGradient id="cloakFill" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#4a3f78"/>
    <stop offset="1" stop-color="#1c1733"/>
  </linearGradient>
</defs>
<path d="M20,10 Q32,5 44,10 L56,25 Q50,36 55,56 L9,56 Q14,36 8,25 Z"
      fill="url(#cloakFill)" stroke="{OUTLINE}" stroke-width="3"/>
<path d="M22,13 Q32,27 42,13 Q36,21 32,22 Q28,21 22,13 Z" fill="#8f7fd6" opacity="0.55"/>
<path d="M20,14 L13,27 Q16,38 12,52 L19,52 Q20,36 23,19 Z" fill="#6e62b0" opacity="0.55"/>
<path d="M32,17 Q41,25 44,38 Q45,49 32,55 Q19,49 20,38 Q23,25 32,17 Z"
      fill="#151226" stroke="{OUTLINE}" stroke-width="2.4"/>
<path d="M32,23 Q37,28 39,37 Q39,45 32,49 Q25,45 25,37 Q27,28 32,23 Z" fill="#5b4c96" opacity="0.7"/>
<path d="M27,33 L30,35 L27,38 L24,35 Z" fill="#bfe9ff"/>
<path d="M37,33 L40,35 L37,38 L34,35 Z" fill="#bfe9ff"/>
<path d="M32,14 L36,19 L32,23 L28,19 Z" fill="#9fc7ef" stroke="{OUTLINE}" stroke-width="1.8"/>
<path d="M9,43 Q4,48 9,54 M55,43 Q60,48 55,54" fill="none" stroke="#9fd8d0" stroke-width="2.2" opacity="0.8"/>
<circle cx="12" cy="22" r="1.6" fill="#cfe6ff"/>
<circle cx="52" cy="23" r="1.4" fill="#cfe6ff"/>
""",
    )


def moon_herb() -> str:
    return svg_doc(
        f"""
<defs>
  <linearGradient id="leafFill" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#9fe6df"/>
    <stop offset="1" stop-color="#2f7f8a"/>
  </linearGradient>
</defs>
<path d="M31,55 Q16,47 12,32 Q25,34 32,47 Z" fill="#2f7f8a" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M33,55 Q48,47 52,32 Q39,34 32,47 Z" fill="#3f9aa3" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M32,55 Q22,38 24,20 Q35,32 32,55 Z" fill="url(#leafFill)" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M32,55 Q42,37 41,18 Q30,31 32,55 Z" fill="#5bc0bd" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M32,55 L32,25" stroke="#1f5a63" stroke-width="2"/>
<path d="M32,47 Q27,42 25,36 M32,47 Q37,42 39,35" fill="none" stroke="#1f5a63" stroke-width="1.6"/>
<rect x="24" y="50" width="16" height="6" rx="2" fill="#6b4b9a" stroke="{OUTLINE}" stroke-width="2.4"/>
<path d="M46,8 A8,8 0 1,0 54,19 A6,6 0 1,1 46,8 Z" fill="#e8f7ff" stroke="{OUTLINE}" stroke-width="1.8"/>
<path d="M15,14 L16.4,18 L20.4,19.5 L16.4,21 L15,25 L13.6,21 L9.6,19.5 L13.6,18 Z"
      fill="#d6f6ff" stroke="{OUTLINE}" stroke-width="1.2"/>
<circle cx="42" cy="47" r="1.8" fill="#d6f6ff"/>
<circle cx="20" cy="46" r="1.4" fill="#d6f6ff"/>
""",
    )


ICONS: dict[str, str] = {
    "moonlit_bow": moonlit_bow(),
    "lantern_spear": lantern_spear(),
    "dusk_tome": dusk_tome(),
    "starlight_tome": starlight_tome(),
    "shadow_cloak": shadow_cloak(),
    "moon_herb": moon_herb(),
}


def load_renderer():
    """Load librsvg + cairo via ctypes for accurate SVG rasterization at 64x64."""
    rsvg = ctypes.CDLL("librsvg-2.so.2")
    cairo = ctypes.CDLL("libcairo.so.2")
    rsvg.rsvg_handle_new_from_file.argtypes = [ctypes.c_char_p, ctypes.POINTER(ctypes.c_void_p)]
    rsvg.rsvg_handle_new_from_file.restype = ctypes.c_void_p
    rsvg.rsvg_handle_render_cairo.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
    rsvg.rsvg_handle_render_cairo.restype = ctypes.c_int
    cairo.cairo_image_surface_create.argtypes = [ctypes.c_int, ctypes.c_int, ctypes.c_int]
    cairo.cairo_image_surface_create.restype = ctypes.c_void_p
    cairo.cairo_create.argtypes = [ctypes.c_void_p]
    cairo.cairo_create.restype = ctypes.c_void_p
    cairo.cairo_surface_write_to_png.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    cairo.cairo_surface_write_to_png.restype = ctypes.c_int
    cairo.cairo_destroy.argtypes = [ctypes.c_void_p]
    cairo.cairo_surface_destroy.argtypes = [ctypes.c_void_p]
    return rsvg, cairo


def render_svg(rsvg, cairo, svg_path: str, png_path: str, size: int = 64) -> None:
    err = ctypes.c_void_p()
    handle = rsvg.rsvg_handle_new_from_file(svg_path.encode("utf-8"), ctypes.byref(err))
    if not handle:
        raise RuntimeError(f"librsvg failed to load {svg_path}")
    surface = cairo.cairo_image_surface_create(0, size, size)  # CAIRO_FORMAT_ARGB32
    cr = cairo.cairo_create(surface)
    ok = rsvg.rsvg_handle_render_cairo(handle, cr)
    if not ok:
        raise RuntimeError(f"librsvg failed to render {svg_path}")
    tmp_path = png_path + ".tmp.png"
    status = cairo.cairo_surface_write_to_png(surface, tmp_path.encode("utf-8"))
    cairo.cairo_destroy(cr)
    cairo.cairo_surface_destroy(surface)
    if status != 0:
        raise RuntimeError(f"cairo failed to write {tmp_path} (status {status})")
    subprocess.run(["magick", tmp_path, "-depth", "8", f"PNG32:{png_path}"], check=True)
    os.remove(tmp_path)


def main() -> int:
    if "--force-legacy" not in sys.argv:
        print(
            "Nightwatch icons are Baku-rendered (tools/baku/render_icons_*.js); "
            "refusing to overwrite assets/icons/ with legacy 64x64 SVGs. "
            "Pass --force-legacy to regenerate the old SVG versions anyway."
        )
        return 0
    os.makedirs(SVG_DIR, exist_ok=True)
    os.makedirs(ICON_DIR, exist_ok=True)
    rsvg, cairo = load_renderer()
    items = sorted(ICONS.keys())
    for item_id in items:
        svg_path = os.path.join(SVG_DIR, f"{item_id}.svg")
        png_path = os.path.join(ICON_DIR, f"icon_{item_id}.png")
        with open(svg_path, "w", encoding="utf-8") as fh:
            fh.write(ICONS[item_id])
        render_svg(rsvg, cairo, svg_path, png_path, 64)
    print(f"Generated {len(items)} icons in {ICON_DIR}")

    subprocess.run(
        [
            "magick", "montage",
            *[os.path.join(ICON_DIR, f"icon_{i}.png") for i in items],
            "-tile", "6x",
            "-geometry", "64x64+8+8",
            "-background", "#1a1826",
            "-depth", "8",
            SHEET_PATH,
        ],
        check=True,
    )
    print(f"Wrote preview sheet: {SHEET_PATH}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
