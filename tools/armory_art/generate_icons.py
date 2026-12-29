#!/usr/bin/env python3
"""Legacy 64x64 SVG -> PNG icon generator for the Grand Armory mod.

All 69 image icons in assets/icons/ are now Baku-rendered 256x256 PNGs
(see tools/baku/render_icons_*.js and docs/BAKU_ART_PIPELINE.md section 3).
This historical SVG generator no longer overwrites them by default.

Usage:
    python3 tools/armory_art/generate_icons.py --force-legacy

With --force-legacy it writes SVG sources to tools/armory_art/svg/<item_id>.svg
and renders legacy 64x64 assets/icons/icon_<item_id>.png files through
librsvg + cairo, then rebuilds preview_sheet.png. Only the Grand Armory item
IDs listed in ICONS are generated.
"""
from __future__ import annotations

import ctypes
import os
import subprocess
import sys

OUTLINE = "#1c1724"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SVG_DIR = os.path.join(ROOT, "tools", "armory_art", "svg")
ICON_DIR = os.path.join(ROOT, "assets", "icons")


def svg_doc(body: str, defs: str = "") -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<defs>{defs}</defs>
<g stroke-linejoin="round" stroke-linecap="round">
{body}
</g>
</svg>
"""


def tome(cover: str, cover_light: str, cover_dark: str, spine: str, trim: str, emblem: str) -> str:
    return svg_doc(
        f"""
<rect x="12" y="7" width="42" height="50" rx="4" fill="{cover_dark}" stroke="{OUTLINE}" stroke-width="3"/>
<rect x="20" y="12" width="34" height="43" rx="2" fill="#f6edd6" stroke="{OUTLINE}" stroke-width="2.5"/>
<line x1="24" y1="47" x2="50" y2="47" stroke="#c9b48b" stroke-width="2"/>
<line x1="24" y1="51" x2="50" y2="51" stroke="#c9b48b" stroke-width="2"/>
<rect x="16" y="7" width="38" height="42" rx="3" fill="{cover}" stroke="{OUTLINE}" stroke-width="2.5"/>
<rect x="20" y="11" width="30" height="34" rx="2" fill="none" stroke="{trim}" stroke-width="1.8"/>
<rect x="12" y="7" width="8" height="50" rx="3" fill="{spine}" stroke="{OUTLINE}" stroke-width="3"/>
<line x1="16" y1="13" x2="16" y2="51" stroke="{trim}" stroke-width="1.5" opacity="0.65"/>
<rect x="19" y="9" width="4" height="38" rx="2" fill="{cover_light}" opacity="0.5"/>
{emblem}
""",
        defs=f"""
<linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="{cover_light}"/>
  <stop offset="1" stop-color="{cover_dark}"/>
</linearGradient>
""",
    )


def sword(blade_fill: str, blade_edge: str, guard_fill: str, grip_fill: str, pommel_fill: str,
          blade_w: float = 8.0, blade_top: float = 6.0, guard_w: float = 24.0, guard_y: float = 38.0,
          extra: str = "") -> str:
    half = blade_w / 2.0
    x1 = 32.0 - half
    x2 = 32.0 + half
    tip_y = blade_top
    shoulder_y = guard_y - 7.0
    body = f"""
<g transform="rotate(45 32 32)">
  <polygon points="{x1},{shoulder_y} {x1},{tip_y + 5} 32,{tip_y} {x2},{tip_y + 5} {x2},{shoulder_y}"
           fill="{blade_fill}" stroke="{OUTLINE}" stroke-width="2.8"/>
  <polygon points="{x1 + 1.6},{shoulder_y - 1} {x1 + 1.6},{tip_y + 7} 32,{tip_y + 3} 32,{shoulder_y - 1}"
           fill="{blade_edge}" opacity="0.65"/>
  <line x1="32" y1="{tip_y + 8}" x2="32" y2="{guard_y - 2}" stroke="{OUTLINE}" stroke-width="1.2" opacity="0.35"/>
  {extra}
  <rect x="{32 - guard_w / 2:.1f}" y="{guard_y}" width="{guard_w}" height="6" rx="2.5" fill="{guard_fill}" stroke="{OUTLINE}" stroke-width="2.6"/>
  <rect x="28.8" y="{guard_y + 5}" width="6.4" height="12" rx="2" fill="{grip_fill}" stroke="{OUTLINE}" stroke-width="2.6"/>
  <circle cx="32" cy="{guard_y + 19}" r="4" fill="{pommel_fill}" stroke="{OUTLINE}" stroke-width="2.6"/>
</g>
"""
    return svg_doc(body)


def lance(shaft_fill: str, head_fill: str, guard_fill: str, tassel: str, length_top: float = 5.0,
          head_w: float = 12.0, extra: str = "") -> str:
    hw = head_w / 2.0
    body = f"""
<g transform="rotate(45 32 32)">
  <rect x="29.8" y="16" width="4.4" height="43" rx="2" fill="{shaft_fill}" stroke="{OUTLINE}" stroke-width="2.6"/>
  <polygon points="32,{length_top} {32 + hw:.1f},{length_top + 11} 32,{length_top + 19} {32 - hw:.1f},{length_top + 11}"
           fill="{head_fill}" stroke="{OUTLINE}" stroke-width="2.8"/>
  <polygon points="32,{length_top + 3} {32 + hw - 4:.1f},{length_top + 11} 32,{length_top + 16}" fill="#eef6fc" opacity="0.6"/>
  <line x1="32" y1="{length_top + 3}" x2="32" y2="{length_top + 17}" stroke="#ffffff" stroke-width="1.4" opacity="0.75"/>
  <rect x="25.5" y="{length_top + 19}" width="13" height="4.5" rx="2" fill="{guard_fill}" stroke="{OUTLINE}" stroke-width="2.4"/>
  <path d="M34,{length_top + 23} q8,4 5,13 q-4,-5 -8,-7 Z" fill="{tassel}" stroke="{OUTLINE}" stroke-width="2.2"/>
  {extra}
</g>
"""
    return svg_doc(body)


def axe(head_fill: str, head_edge: str, handle_fill: str, wrap: str, double: bool = False,
        curved: str = "axe") -> str:
    if curved == "reaper":
        head = f"""
  <path d="M34,12 Q56,14 58,36 Q47,27 34,30 Z" fill="{head_fill}" stroke="{OUTLINE}" stroke-width="2.8"/>
  <path d="M36,15 Q51,18 54,32" fill="none" stroke="{head_edge}" stroke-width="2" opacity="0.9"/>
"""
    elif double:
        head = f"""
  <path d="M29,12 Q12,14 8,28 Q15,27 20,31 Q12,32 8,37 Q12,43 29,44 Z" fill="{head_fill}" stroke="{OUTLINE}" stroke-width="2.8"/>
  <path d="M35,12 Q52,14 56,28 Q49,27 44,31 Q52,32 56,37 Q52,43 35,44 Z" fill="{head_fill}" stroke="{OUTLINE}" stroke-width="2.8"/>
  <path d="M27,16 Q16,19 12,27" fill="none" stroke="{head_edge}" stroke-width="1.8"/>
"""
    else:
        head = f"""
  <path d="M34,11 Q58,15 55,31 Q45,28 34,31 Z" fill="{head_fill}" stroke="{OUTLINE}" stroke-width="2.8"/>
  <path d="M37,15 Q51,18 52,28" fill="none" stroke="{head_edge}" stroke-width="2" opacity="0.9"/>
  <path d="M34,41 Q47,43 52,38 Q46,47 34,46 Z" fill="{head_fill}" stroke="{OUTLINE}" stroke-width="2.4"/>
"""
    body = f"""
<g transform="rotate(45 32 32)">
  <rect x="29.5" y="10" width="5.5" height="50" rx="2.5" fill="{handle_fill}" stroke="{OUTLINE}" stroke-width="2.6"/>
  <rect x="28.5" y="45" width="7.5" height="4" rx="2" fill="{wrap}" stroke="{OUTLINE}" stroke-width="2"/>
  <rect x="28.5" y="51" width="7.5" height="4" rx="2" fill="{wrap}" stroke="{OUTLINE}" stroke-width="2"/>
  {head}
</g>
"""
    return svg_doc(body)


def bow(wood: str, wood_light: str, string: str, grip: str, arrow_fletch: str, style: str = "standard") -> str:
    if style == "long":
        limb = "M22,5 Q46,32 22,59"
        string_path = "M22,5 L22,59"
    elif style == "recurve":
        limb = "M20,7 Q40,16 36,32 Q40,48 20,57"
        string_path = "M20,7 Q33,32 20,57"
    elif style == "stalker":
        limb = "M18,6 Q48,18 38,32 Q48,46 18,58"
        string_path = "M18,6 L38,32 L18,58"
    else:
        limb = "M20,7 Q46,32 20,57"
        string_path = "M20,7 L20,57"
    body = f"""
<path d="{limb}" fill="none" stroke="{OUTLINE}" stroke-width="8.5"/>
<path d="{limb}" fill="none" stroke="{wood}" stroke-width="4.6"/>
<path d="{limb}" fill="none" stroke="{wood_light}" stroke-width="1.4" opacity="0.7"/>
<path d="{string_path}" fill="none" stroke="{string}" stroke-width="1.8"/>
<rect x="34" y="28" width="7" height="8" rx="2.5" fill="{grip}" stroke="{OUTLINE}" stroke-width="2.2"/>
<line x1="7" y1="32" x2="55" y2="32" stroke="{OUTLINE}" stroke-width="4.2"/>
<line x1="7" y1="32" x2="55" y2="32" stroke="#d9b27a" stroke-width="2"/>
<polygon points="58,32 48,26 50,32 48,38" fill="#e8edf3" stroke="{OUTLINE}" stroke-width="2.2"/>
<polygon points="8,32 16,26 14,32 16,38" fill="{arrow_fletch}" stroke="{OUTLINE}" stroke-width="2"/>
"""
    return svg_doc(body)


ICONS: dict[str, str] = {}

# ---------------- Tomes ----------------
ICONS["gale_tome"] = tome(
    "#35a7b8", "#9be8ef", "#1f6d7a", "#15505c", "#e8d48a",
    f"""
<path d="M23,28 Q29,20 37,24 Q43,27 45,21" fill="none" stroke="#e9fbff" stroke-width="3"/>
<path d="M23,34 Q31,27 39,31 Q44,34 45,29" fill="none" stroke="#c4f3f7" stroke-width="2.6"/>
<path d="M25,39 Q32,34 42,37" fill="none" stroke="#e9fbff" stroke-width="2.2"/>
<circle cx="27" cy="23" r="2.6" fill="#ffffff" stroke="{OUTLINE}" stroke-width="1.4"/>
""")

ICONS["thunder_tome"] = tome(
    "#4b3fa8", "#8f7cf2", "#2a2168", "#1b154a", "#f2d45c",
    f"""
<polygon points="37,16 26,31 34,31 29,43 44,26 36,26" fill="#ffe45c" stroke="{OUTLINE}" stroke-width="2.4"/>
<polygon points="37,18 30,29 36,29 33,38 41,27 35,27" fill="#fff6b8"/>
<circle cx="24" cy="20" r="1.8" fill="#fff6b8"/>
<circle cx="45" cy="39" r="1.8" fill="#fff6b8"/>
""")

ICONS["miasma_tome"] = tome(
    "#5a2a78", "#a564c9", "#341546", "#241030", "#8fe36a",
    f"""
<circle cx="34" cy="28" r="10" fill="#2c1238" stroke="{OUTLINE}" stroke-width="2.4"/>
<circle cx="34" cy="28" r="6" fill="#7de05b"/>
<circle cx="31" cy="25" r="2" fill="#d8ffba"/>
<path d="M24,39 Q29,43 34,39 Q39,35 44,39" fill="none" stroke="#9df07f" stroke-width="2.6"/>
<circle cx="23" cy="22" r="1.8" fill="#9df07f"/>
<circle cx="45" cy="20" r="1.6" fill="#9df07f"/>
""")

ICONS["radiant_tome"] = tome(
    "#e0b04a", "#fff0b0", "#9c6c22", "#6d4618", "#fff4c9",
    f"""
<circle cx="34" cy="28" r="6" fill="#fff7d6" stroke="{OUTLINE}" stroke-width="2.2"/>
<g stroke="#fff1a8" stroke-width="2.4">
  <line x1="34" y1="15" x2="34" y2="19"/>
  <line x1="34" y1="37" x2="34" y2="41"/>
  <line x1="21" y1="28" x2="25" y2="28"/>
  <line x1="43" y1="28" x2="47" y2="28"/>
  <line x1="24" y1="18" x2="27" y2="21"/>
  <line x1="41" y1="35" x2="44" y2="38"/>
  <line x1="44" y1="18" x2="41" y2="21"/>
  <line x1="27" y1="35" x2="24" y2="38"/>
</g>
<circle cx="34" cy="28" r="2.4" fill="#ffffff"/>
""")

ICONS["firestorm_tome"] = tome(
    "#b8382a", "#f58a4b", "#6d1b19", "#481210", "#f4c552",
    f"""
<path d="M34,15 Q42,24 39,32 Q37,38 34,41 Q29,38 28,31 Q26,26 30,22 Q30,27 33,28 Q32,21 34,15 Z"
      fill="#ffcf4d" stroke="{OUTLINE}" stroke-width="2.2"/>
<path d="M34,27 Q37,32 36,37 Q34,40 32,37 Q31,32 34,27 Z" fill="#fff3b0"/>
<path d="M23,39 Q27,36 30,39" fill="none" stroke="#ffb24d" stroke-width="2"/>
<path d="M40,21 Q44,24 42,28" fill="none" stroke="#ffb24d" stroke-width="2"/>
""")

ICONS["tempest_tome"] = tome(
    "#2b4f8a", "#6e9fe0", "#152b52", "#0e1d38", "#a8d4ff",
    f"""
<path d="M23,25 Q23,19 30,19 Q32,15 38,17 Q44,17 44,23 Q47,24 46,28 L23,28 Z"
      fill="#bcd6f2" stroke="{OUTLINE}" stroke-width="2.2"/>
<path d="M30,28 Q33,22 38,25 Q42,28 45,22" fill="none" stroke="#dff0ff" stroke-width="2.2"/>
<polygon points="37,30 30,38 35,38 32,43 41,34 36,34" fill="#ffe45c" stroke="{OUTLINE}" stroke-width="2.2"/>
""")

ICONS["meteor_tome"] = tome(
    "#7c3a2a", "#c9774a", "#431d16", "#2c120e", "#f0a04b",
    f"""
<circle cx="37" cy="33" r="6" fill="#ffb347" stroke="{OUTLINE}" stroke-width="2.2"/>
<circle cx="39" cy="35" r="2.4" fill="#fff0b0"/>
<path d="M33,29 L24,20 L29,23 L26,17" fill="none" stroke="#ffd36b" stroke-width="2.8"/>
<path d="M31,35 L23,34" fill="none" stroke="#ff8b3d" stroke-width="2.4"/>
<circle cx="26" cy="27" r="1.6" fill="#ffe08a"/>
<circle cx="44" cy="22" r="1.5" fill="#ffe08a"/>
""")

ICONS["aether_tome"] = tome(
    "#5c4bb0", "#a99af0", "#322866", "#211a47", "#d9d0ff",
    f"""
<polygon points="34,16 37.5,26.5 48,30 37.5,33.5 34,44 30.5,33.5 20,30 30.5,26.5"
         fill="#e9e4ff" stroke="{OUTLINE}" stroke-width="2.2"/>
<polygon points="34,21 36,27.5 42,30 36,32 34,39 32,32 26,30 32,27.5" fill="#8f7ef2"/>
<circle cx="44" cy="20" r="1.6" fill="#ffffff"/>
<circle cx="24" cy="39" r="1.6" fill="#ffffff"/>
""")

# ---------------- Swords ----------------
ICONS["fencing_sword"] = sword(
    blade_fill="#c7d4e2", blade_edge="#f5f9ff", guard_fill="#e6bd52", grip_fill="#3d6fb3",
    pommel_fill="#e6bd52", blade_w=5.5, blade_top=5.0, guard_w=17.0, guard_y=37.0,
    extra='<path d="M24,40 Q32,45 40,40" fill="none" stroke="#e6bd52" stroke-width="3.2"/>')

ICONS["titan_greatsword"] = sword(
    blade_fill="#7f8ea3", blade_edge="#dfe8f2", guard_fill="#a86a35", grip_fill="#5a3620",
    pommel_fill="#a86a35", blade_w=17.0, blade_top=3.5, guard_w=30.0, guard_y=39.0,
    extra='<line x1="26" y1="15" x2="26" y2="34" stroke="#5d6b7d" stroke-width="2"/>'
          '<line x1="38" y1="15" x2="38" y2="34" stroke="#5d6b7d" stroke-width="2"/>')

ICONS["piercing_rapier"] = sword(
    blade_fill="#dbe6f2", blade_edge="#ffffff", guard_fill="#f0c96a", grip_fill="#7b2f45",
    pommel_fill="#f0c96a", blade_w=3.8, blade_top=4.0, guard_w=14.0, guard_y=37.0,
    extra='<path d="M22,38 Q32,51 42,38" fill="none" stroke="#f0c96a" stroke-width="3.2"/>'
          '<circle cx="32" cy="43" r="2.2" fill="#e05a7a"/>')

ICONS["oathkeeper_blade"] = sword(
    blade_fill="#9fb9c9", blade_edge="#e8ffff", guard_fill="#2f9c8a", grip_fill="#3a2b25",
    pommel_fill="#e6bd52", blade_w=10.0, blade_top=4.5, guard_w=25.0, guard_y=38.0,
    extra='<polygon points="32,19 36,25 32,31 28,25" fill="#5ff0c8" stroke="#1c1724" stroke-width="1.6"/>'
          '<circle cx="32" cy="25" r="1.8" fill="#e8ffff"/>')

# ---------------- Lances ----------------
ICONS["short_spear"] = lance(
    shaft_fill="#b88755", head_fill="#b9c6d4", guard_fill="#d9a441", tassel="#d9544d",
    length_top=7.0, head_w=11.0)

ICONS["guardian_lance"] = lance(
    shaft_fill="#7f8ea3", head_fill="#7fb0d9", guard_fill="#e6bd52", tassel="#3d6fb3",
    length_top=4.0, head_w=16.0,
    extra='<path d="M32,10 L38,18 L32,28 L26,18 Z" fill="none" stroke="#eaf7ff" stroke-width="1.8"/>'
          '<circle cx="32" cy="18" r="2.4" fill="#ffe58a"/>')

ICONS["halberd_lance"] = lance(
    shaft_fill="#8a5f3a", head_fill="#c2cedb", guard_fill="#8f98a6", tassel="#7c3a2a",
    length_top=5.0, head_w=10.0,
    extra='<polygon points="34,15 48,11 44,21 48,29 34,25" fill="#b9c6d4" stroke="#1c1724" stroke-width="2.6"/>'
          '<line x1="36" y1="20" x2="45" y2="20" stroke="#f2f7fc" stroke-width="1.6"/>')

# ---------------- Axes ----------------
ICONS["executioner_axe"] = axe(
    head_fill="#8f9cad", head_edge="#f0f6fc", handle_fill="#5e4632", wrap="#b83a35",
    double=True)

ICONS["berserker_axe"] = axe(
    head_fill="#a15a3c", head_edge="#ffd08a", handle_fill="#4f3a2c", wrap="#d98c2b")

ICONS["reaper_axe"] = axe(
    head_fill="#5d6f66", head_edge="#8ff0b0", handle_fill="#2f3a3a", wrap="#5fe08a",
    curved="reaper")

# ---------------- Bows ----------------
ICONS["recurve_bow"] = bow(
    wood="#3f9c6e", wood_light="#8fe0b2", string="#f1e6c8", grip="#c98a3d", arrow_fletch="#4f8fd9",
    style="recurve")

ICONS["longbow"] = bow(
    wood="#b98a4d", wood_light="#e8c88f", string="#f5f0e0", grip="#d9b441", arrow_fletch="#6fbf6a",
    style="long")

ICONS["stalker_bow"] = bow(
    wood="#4a3f6e", wood_light="#9b86d9", string="#d98cff", grip="#b83a5a", arrow_fletch="#e85a5a",
    style="stalker")

# ---------------- Accessories ----------------
ICONS["sage_circlet"] = svg_doc(
    f"""
<ellipse cx="32" cy="40" rx="21" ry="12" fill="none" stroke="{OUTLINE}" stroke-width="9"/>
<ellipse cx="32" cy="40" rx="21" ry="12" fill="none" stroke="#e6bd52" stroke-width="5"/>
<path d="M14,39 Q20,32 32,31 Q44,32 50,39" fill="none" stroke="#fff0a8" stroke-width="1.8" opacity="0.8"/>
<polygon points="32,10 40,23 32,31 24,23" fill="#5aa9e6" stroke="{OUTLINE}" stroke-width="2.8"/>
<polygon points="32,14 36,23 32,27 28,23" fill="#bfe4ff"/>
<circle cx="16" cy="43" r="3.2" fill="#5aa9e6" stroke="{OUTLINE}" stroke-width="2"/>
<circle cx="48" cy="43" r="3.2" fill="#5aa9e6" stroke="{OUTLINE}" stroke-width="2"/>
""")

ICONS["phoenix_feather"] = svg_doc(
    f"""
<path d="M14,54 Q10,30 30,12 Q44,4 54,8 Q52,26 40,40 Q30,51 20,54 Z"
      fill="#ff7f2f" stroke="{OUTLINE}" stroke-width="3"/>
<path d="M19,49 Q18,31 32,17 Q42,10 50,11 Q47,25 37,36 Q29,44 19,49 Z" fill="#ffc44d"/>
<path d="M14,54 Q30,32 50,10" fill="none" stroke="{OUTLINE}" stroke-width="2.6"/>
<path d="M14,54 Q30,32 50,10" fill="none" stroke="#ffe9a8" stroke-width="1.2"/>
<path d="M26,38 L20,32 M33,30 L28,22 M40,23 L36,15" fill="none" stroke="#ffd166" stroke-width="1.8"/>
<path d="M8,22 L9.5,26 L13.5,27.5 L9.5,29 L8,33 L6.5,29 L2.5,27.5 L6.5,26 Z" fill="#ffe58a" stroke="{OUTLINE}" stroke-width="1.2"/>
<circle cx="54" cy="40" r="2.4" fill="#ffe58a"/>
""")

ICONS["hunter_talisman"] = svg_doc(
    f"""
<path d="M10,12 Q26,20 32,30 Q38,20 54,12" fill="none" stroke="{OUTLINE}" stroke-width="4.6"/>
<path d="M10,12 Q26,20 32,30 Q38,20 54,12" fill="none" stroke="#b88755" stroke-width="2.2"/>
<circle cx="32" cy="31" r="5" fill="#2fa198" stroke="{OUTLINE}" stroke-width="2.4"/>
<path d="M25,36 Q22,46 27,56 Q31,48 31,36 Z" fill="#f4ead2" stroke="{OUTLINE}" stroke-width="2.4"/>
<path d="M39,36 Q42,46 37,56 Q33,48 33,36 Z" fill="#e4d4b0" stroke="{OUTLINE}" stroke-width="2.4"/>
<circle cx="28" cy="45" r="1.4" fill="#b8a37f"/>
<circle cx="36" cy="45" r="1.4" fill="#b8a37f"/>
<path d="M18,18 L16,24 M46,18 L48,24" stroke="#e6bd52" stroke-width="2.4"/>
""")

ICONS["windstep_boots"] = svg_doc(
    f"""
<path d="M22,20 L36,20 L37,37 Q46,40 50,47 Q51,53 45,54 L22,54 Q17,53 18,47 L20,37 Z"
      fill="#8a5a3a" stroke="{OUTLINE}" stroke-width="3"/>
<path d="M22,20 L36,20 L36,28 L21,28 Z" fill="#b57a4f" stroke="{OUTLINE}" stroke-width="2.2"/>
<path d="M19,47 L50,47" stroke="#e6bd52" stroke-width="2.4"/>
<path d="M39,34 Q52,22 58,14 Q50,28 42,34 Q52,32 57,28 Q50,38 39,39 Z"
      fill="#eaf6ff" stroke="{OUTLINE}" stroke-width="2.4"/>
<path d="M8,30 L17,28 M6,38 L15,36 M9,46 L17,44" stroke="#8fd3ff" stroke-width="2.4"/>
""")

ICONS["bulwark_cloak"] = svg_doc(
    f"""
<path d="M22,12 Q32,8 42,12 L54,24 Q50,34 54,54 L10,54 Q14,34 10,24 Z"
      fill="#3a6fa8" stroke="{OUTLINE}" stroke-width="3"/>
<path d="M22,15 L15,26 Q18,36 15,50 L20,50 Q21,34 24,18 Z" fill="#639bd4" opacity="0.7"/>
<path d="M22,14 Q32,28 42,14" fill="none" stroke="#e6bd52" stroke-width="2.6"/>
<circle cx="32" cy="19" r="5" fill="#e6bd52" stroke="{OUTLINE}" stroke-width="2.4"/>
<circle cx="32" cy="19" r="1.8" fill="#fff0a8"/>
<path d="M32,27 L42,33 L42,43 Q41,49 32,52 Q23,49 22,43 L22,33 Z"
      fill="#dfeaf5" stroke="{OUTLINE}" stroke-width="2.4"/>
<line x1="32" y1="28" x2="32" y2="51" stroke="#9db3c7" stroke-width="1.8"/>
<line x1="23" y1="39" x2="41" y2="39" stroke="#9db3c7" stroke-width="1.8"/>
""")

# ---------------- Consumables ----------------
ICONS["herb_salve"] = svg_doc(
    f"""
<path d="M30,54 Q16,46 13,32 Q25,34 32,46 Z" fill="#4fa85a" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M34,54 Q48,46 51,32 Q39,34 32,46 Z" fill="#6dcf72" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M32,54 Q22,38 24,20 Q34,32 32,54 Z" fill="#7ad67e" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M32,54 Q42,38 40,20 Q30,32 32,54 Z" fill="#58b85f" stroke="{OUTLINE}" stroke-width="2.8"/>
<path d="M32,54 L32,26" stroke="#2f6e3a" stroke-width="2"/>
<rect x="24" y="49" width="16" height="6" rx="2" fill="#c99a5b" stroke="{OUTLINE}" stroke-width="2.4"/>
<path d="M40,12 L41.5,16 L45.5,17.5 L41.5,19 L40,23 L38.5,19 L34.5,17.5 L38.5,16 Z" fill="#d8f5a8" stroke="{OUTLINE}" stroke-width="1.2"/>
""")

ICONS["field_tonic"] = svg_doc(
    f"""
<rect x="27" y="7" width="10" height="8" rx="2" fill="#b88755" stroke="{OUTLINE}" stroke-width="2.6"/>
<rect x="28" y="14" width="8" height="9" fill="#d9edf7" stroke="{OUTLINE}" stroke-width="2.6"/>
<circle cx="32" cy="39" r="17" fill="#bfe4f5" stroke="{OUTLINE}" stroke-width="3"/>
<path d="M19,42 Q20,52 32,54 Q44,52 45,42 Q38,47 32,43 Q26,47 19,42 Z" fill="#f2a93b"/>
<path d="M22,33 Q25,25 33,24" fill="none" stroke="#ffffff" stroke-width="2.6" opacity="0.8"/>
<circle cx="39" cy="46" r="2" fill="#ffe08a"/>
<circle cx="28" cy="44" r="1.6" fill="#ffe08a"/>
""")

ICONS["royal_elixir"] = svg_doc(
    f"""
<path d="M26,10 L38,10 L40,18 L36,24 L36,32 Q48,38 47,48 Q46,56 32,56 Q18,56 17,48 Q16,38 28,32 L28,24 L24,18 Z"
      fill="#f0b8cf" stroke="{OUTLINE}" stroke-width="3"/>
<path d="M21,44 Q22,52 32,53 Q42,52 43,44 Q38,48 32,45 Q26,48 21,44 Z" fill="#c92f6a"/>
<rect x="24" y="6" width="16" height="6" rx="2.5" fill="#e6bd52" stroke="{OUTLINE}" stroke-width="2.4"/>
<circle cx="32" cy="6" r="3.4" fill="#e05a7a" stroke="{OUTLINE}" stroke-width="2"/>
<path d="M23,36 Q25,30 31,28" fill="none" stroke="#ffffff" stroke-width="2.4" opacity="0.8"/>
<path d="M49,14 L50.4,18 L54.4,19.5 L50.4,21 L49,25 L47.6,21 L43.6,19.5 L47.6,18 Z" fill="#ffe58a" stroke="{OUTLINE}" stroke-width="1.2"/>
<circle cx="12" cy="30" r="2" fill="#ffe58a"/>
""")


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
            "Grand Armory icons are Baku-rendered (tools/baku/render_icons_*.js); "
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

    sheet_path = os.path.join(ROOT, "tools", "armory_art", "preview_sheet.png")
    subprocess.run(
        [
            "magick", "montage",
            *[os.path.join(ICON_DIR, f"icon_{i}.png") for i in items],
            "-tile", "6x",
            "-geometry", "64x64+8+8",
            "-background", "#2b2d36",
            "-depth", "8",
            sheet_path,
        ],
        check=True,
    )
    print(f"Wrote preview sheet: {sheet_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
