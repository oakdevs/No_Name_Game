#!/usr/bin/env python3
"""sprites_wave3.py - 14 unique character sprites (256x256 RGBA, transparent).

Gives characters that previously shared sprites their own visually distinct
chibi unit sprites, consistent with their portraits/flavor:
  unit_orc_warlord, unit_crag, unit_trial_reaver, unit_thrain,
  unit_goblin_raider, unit_frost_caster, unit_trial_commander,
  unit_wall_archer, unit_faye, unit_wren, unit_garrison_captain,
  unit_cedric, unit_trial_sentinel, unit_boneguard

Usage: python3 tools/art/sprites_wave3.py [name ...]
Deterministic; outputs are written into assets/sprites/ with timestamps stripped.
"""
from __future__ import annotations

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

from mk import lighten, darken
from scenery import snow_flake
from sprites import SpriteCanvas, opoly, opath, oell, ice_shard_s, moon_crescent, star4, OUT_DIR
from class_sprites import (humanoid_unit, cape_trail, draw_offhand, legs_boots, torso_tabard, arm_left, arm_right, chibi_face,
                           hair_cap, hair_long_back, helm_horned, helm_plume, crown_band, hood_outer, hood_rim, glow_aura,
                           _norm_cfg, _emblem_small, _fur_collar, skull_face, OL)


# ----------------------------------------------------------------------------
# shared extras
# ----------------------------------------------------------------------------
def neck_scarf(S, col, col_l, trim, brooch=None, brooch_l=None, label="scarf"):
    """Compact neck scarf with centre brooch; drawn BEFORE the face (pre_head) so the chin overlaps its top."""
    def body(L):
        L.path("M 100 104 C 108 116 122 124 128 126 C 134 124 148 116 156 104 C 164 112 162 126 148 136 C 140 141 132 144 128 146 "
               "C 124 144 116 141 108 136 C 94 126 92 112 100 104 Z", fill=col, stroke=OL, sw=2.4)
        L.path("M 100 104 C 108 116 122 124 128 126 C 134 124 148 116 156 104 C 160 110 162 116 160 122 C 148 132 136 136 128 138 "
               "C 120 136 108 132 96 122 C 94 116 96 110 100 104 Z", fill=col_l)
        L.path("M 102 107 C 110 118 122 125 128 127 C 134 125 146 118 154 107", fill=None, stroke=trim, sw=2.6, opacity=0.95)
        L.circle(128, 139, 8.0, fill=brooch or trim, stroke=OL, sw=2.2)
        L.circle(128, 139, 4.6, fill=brooch_l or lighten(trim, 0.3))
        L.circle(126, 137, 1.8, fill="#ffffff", opacity=0.85)
    S.over(body, label)


def fur_mantle(cols, wide=True):
    def pre(S):
        def body(L):
            _fur_collar(L, cols, wide=wide)
        S.over(body, "fur_mantle")
    return pre


def puff_bun_chibi(L, bx, by, r, hb, hl, hd, seed=1):
    rnd = random.Random(seed)
    L.circle(bx + 2, by + 2, r + 2, fill=hd)
    L.circle(bx, by, r, fill=hb)
    for k in range(9):
        a = k * math.tau / 9 + rnd.uniform(-0.1, 0.1)
        L.circle(bx + math.cos(a) * r * 0.86, by + math.sin(a) * r * 0.86, r * 0.3, fill=hb)
    for _ in range(7):
        a = rnd.uniform(math.pi, math.tau * 1.02)
        rad = rnd.uniform(0.15, 0.72) * r
        px, py = bx + math.cos(a) * rad, by + math.sin(a) * rad
        L.path(f"M {px - 5:.1f} {py:.1f} q 5 -6 10 0", fill=None, stroke=hl, sw=2.0, opacity=0.85)


def small_floating_tome(S, tx, ty, cover, page_l, page_r, ink="#4a3a7a", glyphs=None, seed_glow=None, label="tome"):
    def body(L):
        L.path(f"M {tx - 24} {ty - 8} L {tx - 2} {ty - 14} L {tx + 20} {ty - 6} L {tx + 16} {ty + 18} L {tx - 3} {ty + 12} L {tx - 21} {ty + 20} Z", fill=cover, stroke=OL, sw=2.4)
        L.path(f"M {tx - 21} {ty - 8} C {tx - 14} {ty - 12} {tx - 8} {ty - 13} {tx - 2} {ty - 13} L {tx - 3} {ty + 10} C {tx - 9} {ty + 10} {tx - 15} {ty + 13} {tx - 20} {ty + 18} Z", fill=page_l, stroke=OL, sw=2.0)
        L.path(f"M {tx - 2} {ty - 13} C {tx + 6} {ty - 12} {tx + 14} {ty - 10} {tx + 19} {ty - 6} L {tx + 16} {ty + 16} C {tx + 9} {ty + 13} {tx + 3} {ty + 11} {tx - 3} {ty + 10} Z", fill=page_r, stroke=OL, sw=2.0)
        L.line(tx - 2, ty - 13, tx - 3, ty + 10, OL, sw=2.4)
        for k in range(3):
            L.line(tx - 16 + k, ty - 2 + k * 4.5, tx - 7, ty - 3 + k * 4.5, ink, sw=1.8, opacity=0.8)
            L.line(tx + 4, ty - 4 + k * 4.5, tx + 14 - k, ty - 1 + k * 4.5, ink, sw=1.8, opacity=0.8)
        for (gx, gy, gr, col) in glyphs or []:
            star4(L, gx, gy, gr, fill=col, opacity=0.92)
            L.circle(gx, gy, gr * 2.2, fill=col, opacity=0.22)
    S.over(body, label, blur=0.35)


# ============================================================================
# 1. unit_orc_warlord - Grommash, hulking orc warlord with horned helm & cleaver
# ============================================================================
def unit_orc_warlord():
    c = dict(skin="#7c9846", skin_sh="#566e34", skin_hi="#a8c46e", lash="#10160a", brow="#1c1a1e", big_eyes=False, sharp=2.0,
             hair=("#201c20", "#40383e", "#0c0a0c", "#0c0a0c"), armor=("#3a4050", "#64708a", "#9aa8c0", "#1e222e"),
             cloth=("#7a1f1c", "#b0342a", "#3e0e0c"), gold="#c8a050", gold_l="#f0d088", cape=("#5a1a18", "#8a2a22", "#2e0a0a"),
             boot="#2e2a2c", boot_l="#585254", eyes=("#e09028", "#ffd870", "#6a340c"), aura="#e85a2a", fur_bool=True,
             fur=("#5a4a3a", "#86705a", "#3a3026"), big=True)
    c = _norm_cfg(c)
    def pre(S):
        def shoulders(L):
            # riveted iron pauldron caps + shoulder spikes bolted directly into the fur mantle
            L.path("M 56 122 C 58 104 72 98 88 104 C 84 114 70 122 56 122 Z", fill="#4c5468", stroke=OL, sw=2.2)
            L.path("M 200 122 C 198 104 184 98 168 104 C 172 114 186 122 200 122 Z", fill="#3a4050", stroke=OL, sw=2.2)
            for (x0, y0, x1, y1, tx, ty) in [
                (60, 110, 74, 102, 48, 86),
                (196, 110, 182, 102, 210, 92),
            ]:
                L.poly([(x0, y0), (x1, y1), (tx, ty)], fill="#7c88a0", stroke=OL, sw=2.2)
                L.line((x0 + x1) * 0.5, (y0 + y1) * 0.5, tx, ty, "#c8d4e4", sw=1.6, opacity=0.75)
            L.circle(68, 112, 2.6, fill="#c8a050")
            L.circle(188, 112, 2.6, fill="#c8a050")
        S.over(shoulders, "warlord_shoulders", blur=0.25)

    def post(S):
        helm_horned(S, c, horn_cols=("#26242a", "#56525c", "#100e12"))
        def body(L):
            # black topknot plume anchored directly into a gold/iron socket on the helmet crown (y=42)
            L.path("M 120 44 C 110 28 114 12 130 8 C 144 4 156 12 156 22 C 146 20 138 26 136 36 C 135 41 132 44 120 44 Z",
                   fill="#201c20", stroke=OL, sw=2.2)
            L.path("M 124 38 C 118 26 122 16 134 12 C 142 10 148 14 150 18", fill=None, stroke="#4c444c", sw=2.2, opacity=0.8)
            L.ellipse(128, 43, 10.5, 4.4, fill="#c8a050", stroke=OL, sw=2.0)
            L.ellipse(126, 42, 6.0, 1.8, fill="#f0d088", opacity=0.8)
            # red war paint cheeks + big lower tusks
            L.poly([(94, 90), (112, 84), (112, 94), (96, 102)], fill="#b83a2a", opacity=0.85)
            L.poly([(162, 90), (144, 84), (144, 94), (160, 102)], fill="#b83a2a", opacity=0.85)
            L.poly([(105, 106), (117, 106), (118, 92)], fill="#efe6cc", stroke=OL, sw=1.8)
            L.poly([(151, 106), (139, 106), (138, 92)], fill="#efe6cc", stroke=OL, sw=1.8)
            # bone fang necklace flanking the emblem
            for (tx, ty, s) in [(100, 110, 1.0), (112, 117, 0.8), (156, 110, 1.0), (144, 117, 0.8)]:
                L.poly([(tx - 3.6 * s, ty), (tx + 3.6 * s, ty), (tx + 1.2 * s, ty + 12 * s), (tx - 1.2 * s, ty + 12 * s)], fill="#efe6cc", stroke=OL, sw=1.8)
        S.over(body, "warlord_extras", blur=0.3)
    return humanoid_unit("unit_orc_warlord", c, weapon="cleaver", emblem="flame", helm="none", face_kind="grin",
                         eye_kw=dict(eye_r=6.2, blush="#5a7a30", mouth="#1c240e"), particles=(("#ffd0a8", "#ff8a4a"), 16), pre_head=pre, post=post)


# ============================================================================
# 2. unit_crag - scarred brigand marauder with axe & grey fur mantle
# ============================================================================
def unit_crag():
    c = dict(skin="#86a052", skin_sh="#5e7838", skin_hi="#b6cc80", lash="#141a0c", brow="#243416", big_eyes=False, sharp=1.8,
             hair=("#3a2a1e", "#5c4430", "#7c6044", "#1c140c"), armor=("#5c422e", "#8e6848", "#c09868", "#33220f"),
             cloth=("#6a4a2a", "#9a7040", "#3a2412"), gold="#c0a060", gold_l="#ecd08a", cape=("#4a3a2a", "#6e5a42", "#241a10"),
             boot="#4a3524", boot_l="#7c5a3c", eyes=("#e0a030", "#ffe08c", "#6a4210"), aura="#e07a40", fur_bool=True,
             fur=("#a8a294", "#d2ccbc", "#6e6a5e"))
    pre = fur_mantle(("#a8a294", "#d2ccbc", "#6e6a5e"), wide=True)
    def post(S):
        def body(L):
            # iron riveted brow strap across the bald scalp
            L.path("M 88 62 C 104 48 152 48 168 62 L 168 70 C 152 58 104 58 88 70 Z", fill="#6e7682", stroke=OL, sw=2.2)
            L.path("M 90 62 C 106 51 150 51 166 62", fill=None, stroke="#aab4c0", sw=1.8, opacity=0.85)
            for rx in (102, 128, 154):
                L.circle(rx, 61, 3.4, fill="#c8d0dc", stroke=OL, sw=1.4)
            # red scar across the left eye & cheek
            L.path("M 96 74 L 108 90 L 104 106", fill=None, stroke="#d09a80", sw=3.2, opacity=0.92)
            L.path("M 98 74 L 110 90 L 106 106", fill=None, stroke="#5a3a2c", sw=1.4, opacity=0.7)
            # grey-white jaw stubble
            L.path("M 104 104 C 114 112 122 114 128 114 C 134 114 142 112 152 104 C 144 100 136 99 128 101 C 120 99 112 100 104 104 Z", fill="#b8b2a2", opacity=0.9)
            # two small lower tusks + bone ear ring
            L.poly([(108, 106), (116, 106), (117, 95)], fill="#efe6cc", stroke=OL, sw=1.8)
            L.poly([(148, 106), (140, 106), (139, 95)], fill="#efe6cc", stroke=OL, sw=1.8)
            L.circle(164, 92, 6.0, fill=None, stroke="#d0d0d8", sw=2.8)
        S.over(body, "crag_extras", blur=0.3)
    return humanoid_unit("unit_crag", c, weapon="axe", emblem="star", helm="hair", face_kind="grin",
                         eye_kw=dict(eye_r=6.2, blush="#6a8a3c", mouth="#1c240e"), pre_head=pre,
                         particles=(("#ffe0c0", "#ffb070"), 14), post=post)


# ============================================================================
# 3. unit_trial_reaver - Pit Reaver veteran brigand with twin notched axes & dark leather
# ============================================================================
def unit_trial_reaver():
    c = dict(skin="#6a8a58", skin_sh="#4a6640", skin_hi="#98b680", lash="#10160c", brow="#1a2018", big_eyes=False, sharp=2.0,
             hair=("#26242c", "#44424e", "#5c5a68", "#121016"), armor=("#34343e", "#565664", "#8a8a9a", "#1a1a22"),
             cloth=("#7a221c", "#aa3428", "#3e0e0c"), gold="#9a9aa4", gold_l="#dcdce4", cape=("#26262e", "#3e3e4a", "#121218"),
             boot="#26262e", boot_l="#4a4a58", eyes=("#e0a030", "#ffe08c", "#6a4210"), aura="#c84a3a", wood="#4a3a30")
    def pre(S):
        neck_scarf(S, "#6a1f1c", "#96302a", "#c8a050", brooch="#c8a050", brooch_l="#6a1f1c")
    def post(S):
        def body(L):
            # dark iron skullcap with crimson bandana rim + rivets
            L.path("M 86 76 C 84 50 102 34 128 34 C 154 34 172 50 170 76 C 160 64 146 58 128 56 C 110 58 96 64 86 76 Z", fill="#44444e", stroke=OL, sw=2.6)
            L.path("M 90 70 C 94 50 108 38 126 36 C 110 46 98 58 94 74 Z", fill="#7a7a8c", opacity=0.9)
            L.path("M 84 74 C 104 60 152 60 172 74 L 172 84 C 152 70 104 70 84 84 Z", fill="#962a24", stroke=OL, sw=2.4)
            L.path("M 86 75 C 106 62 150 62 170 75", fill=None, stroke="#e07060", sw=1.8, opacity=0.75)
            L.circle(128, 70, 4.2, fill="#d0d0d8", stroke=OL, sw=1.6)
            L.circle(104, 74, 2.8, fill="#d0d0d8", stroke=OL, sw=1.4)
            L.circle(152, 74, 2.8, fill="#d0d0d8", stroke=OL, sw=1.4)
            # notch scar across the right brow & tusks
            L.path("M 150 78 L 158 90 L 154 102", fill=None, stroke="#c8a090", sw=2.6, opacity=0.9)
            L.poly([(108, 103), (118, 103), (119, 90)], fill="#efe6cc", stroke=OL, sw=1.8)
            L.poly([(148, 103), (138, 103), (137, 90)], fill="#efe6cc", stroke=OL, sw=1.8)
        S.over(body, "reaver_extras", blur=0.3)
    return humanoid_unit("unit_trial_reaver", c, weapon="notched_axe", offhand="hatchet", emblem="flame", helm="hair", face_kind="grin",
                         eye_kw=dict(eye_r=6.0, blush="#4c6a44", mouth="#141c10"), particles=(("#ffd0b0", "#e86a4a"), 12), pre_head=pre, post=post)


# ============================================================================
# 4. unit_thrain - dwarf juggernaut with heavy armour, tower shield & hammer
# ============================================================================
def unit_thrain():
    c = dict(skin="#e8a67e", skin_sh="#ba7456", skin_hi="#ffd2ac", lash="#2a160e", brow="#b84a24", big_eyes=False, sharp=1.2,
             hair=("#b84a24", "#e2783a", "#f6a45c", "#6a2610"), armor=("#8a96a8", "#c4d0de", "#eef4fa", "#4c586c"),
             cloth=("#8a3a22", "#b85a30", "#4a1c0e"), gold="#d8a848", gold_l="#f8dc88", cape=("#7a1f1c", "#a8342c", "#3e0e0c"),
             boot="#3a3a44", boot_l="#666674", eyes=("#8a5a2c", "#e2b060", "#4a2a10"), aura="#f09a40", fur_bool=True,
             fur=("#8a7a66", "#b4a288", "#5e5244"))
    c = _norm_cfg(c)
    def post(S):
        def beard(L):
            # huge braided red beard with gold rings
            L.path("M 96 98 C 98 120 110 134 128 142 C 146 134 158 120 160 98 C 152 110 142 118 128 120 C 114 118 104 110 96 98 Z", fill="#b84a24", stroke=OL, sw=2.4)
            L.path("M 106 106 C 108 120 116 130 128 136 C 140 130 148 120 150 106 C 144 114 136 120 128 122 C 120 120 112 114 106 106 Z", fill="#e2783a", opacity=0.85)
            for (bx, side) in [(116, -1), (140, 1)]:
                for k in range(3):
                    yy = 124 + k * 12
                    L.ellipse(bx + side * (k % 2) * 2, yy, 10, 8.5, fill="#6a2610")
                    L.ellipse(bx + side * (k % 2) * 2 + side * 1.5, yy, 8.4, 7.0, fill="#b84a24")
                    L.ellipse(bx + side * (k % 2) * 2 - 1.5, yy - 1.5, 4.6, 3.4, fill="#e2783a", opacity=0.9)
                L.ellipse(bx + side * 2, 162, 9, 3.6, fill="#d8a848", stroke=OL, sw=1.8)
                L.poly([(bx + side * 2, 165), (bx + side * 2 + 7, 174), (bx + side * 2, 186), (bx + side * 2 - 7, 174)], fill="#b84a24", stroke=OL, sw=2.0)
            L.path("M 110 104 C 118 98 124 98 128 101 C 132 98 138 98 146 104 C 140 108 134 108 128 106 C 122 108 116 108 110 104 Z", fill="#e2783a", stroke=OL, sw=2.0)
        S.over(beard, "beard", blur=0.3)
    return humanoid_unit("unit_thrain", c, weapon="hammer", offhand="tower_shield", emblem="hammer", helm="horned", face_kind="grin",
                         eye_kw=dict(eye_r=6.2, blush="#d6745a", mouth="#3a281c"), particles=(("#ffe0b0", "#ffb060"), 14), post=post)


# ============================================================================
# 5. unit_goblin_raider - Snaggletooth, lean goblin raider with crude longbow
# ============================================================================
def unit_goblin_raider():
    c = dict(skin="#86a852", skin_sh="#5c7c3a", skin_hi="#b4d27c", lash="#141c0e", brow="#2e4420", big_eyes=True, tilt=2.6, sharp=1.4,
             hair=("#5c412e", "#8e6848", "#b89468", "#33221a"), armor=("#5c412e", "#8e6848", "#c09868", "#33221a"),
             cloth=("#a04a2a", "#cc6c3c", "#5a2414"), gold="#d0a850", gold_l="#f2d98a", cape=("#4a3222", "#74523a", "#261810"),
             boot="#4a3524", boot_l="#7c5a3c", eyes=("#e0b030", "#fff0a0", "#7a4a10"), aura="#c8a050", wood="#6a5232", leather="#5c412e")
    c = _norm_cfg(c)
    def pre(S):
        neck_scarf(S, "#8a3c22", "#b85a32", "#e0b050", brooch="#e0b050", brooch_l="#8a3c22")
    def ex(S):
        def body(L):
            # big pointed goblin ears with pink inner
            for s in (-1, 1):
                bx = 128 + s * 34
                L.path(f"M {bx} 78 C {bx + s * 28} 68 {bx + s * 50} 68 {bx + s * 62} 78 C {bx + s * 46} 88 {bx + s * 28} 98 {bx} 102 Z", fill="#86a852", stroke=OL, sw=2.4)
                L.path(f"M {bx + s * 6} 84 C {bx + s * 26} 78 {bx + s * 40} 78 {bx + s * 52} 79 C {bx + s * 36} 86 {bx + s * 22} 92 {bx + s * 6} 96 Z", fill="#c48874", opacity=0.82)
            # warts, fangs, hooked nose
            for (x, y, r) in [(104, 76, 3.0), (152, 72, 2.6), (112, 96, 2.2)]:
                L.circle(x, y, r, fill="#5c7c3a")
            L.path("M 126 90 L 142 95 L 130 100 Z", fill="#5c7c3a", stroke=OL, sw=1.8)
            L.poly([(115, 102), (121, 102), (119, 93)], fill="#f4eed8", stroke=OL, sw=1.6)
            L.poly([(141, 102), (135, 102), (137, 93)], fill="#f4eed8", stroke=OL, sw=1.6)
        S.over(body, "goblin_face", blur=0.3)
    def post(S):
        def body(L):
            # stitched leather skullcap with patch, tooth charm & rust feather
            L.path("M 88 76 C 84 50 102 32 128 32 C 154 32 172 50 168 76 C 158 64 146 58 128 56 C 110 58 96 64 88 76 Z", fill="#5c412e", stroke=OL, sw=2.6)
            L.path("M 92 68 C 94 48 108 36 126 34 C 110 44 100 56 96 72 Z", fill="#8e6848", opacity=0.92)
            L.path("M 120 44 L 142 40 L 146 58 L 124 62 Z", fill="#a04a2a", stroke=OL, sw=2.0)
            for k in range(3):
                L.line(124 + k * 6, 43 - k * 0.8, 125 + k * 6, 39, "#f0d0a0", sw=1.8, opacity=0.85)
                L.line(126 + k * 6, 61 - k * 0.8, 127 + k * 6, 65, "#f0d0a0", sw=1.8, opacity=0.85)
            # rust feather tucked into the cap
            L.path("M 160 60 C 172 44 184 32 200 28 C 194 42 184 56 170 68 Z", fill="#a04a2a", stroke=OL, sw=2.2)
            L.path("M 164 60 C 176 46 186 36 196 31", fill=None, stroke="#e89060", sw=2.2, opacity=0.85)
            for k in range(3):
                L.line(166 + k * 6, 58 - k * 6, 172 + k * 6, 62 - k * 6, "#5a2414", sw=1.6, opacity=0.65)
            # dangling bone teeth on the right side
            L.path("M 162 68 C 168 74 170 82 168 92", fill=None, stroke="#2a1c12", sw=2.2)
            L.poly([(164, 70), (171, 70), (168, 84), (165, 82)], fill="#efe4c4", stroke=OL, sw=1.8)
            # crude bow wraps & feather charm
            L.line(193, 130, 207, 128, "#a04a2a", sw=2.8, opacity=0.9)
            L.line(193, 138, 207, 136, "#a04a2a", sw=2.8, opacity=0.9)
            L.path("M 200 52 C 190 44 184 34 186 24 C 196 30 204 40 204 52 Z", fill="#3f8a6a", stroke=OL, sw=1.8)
        S.over(body, "goblin_cap", blur=0.3)
    return humanoid_unit("unit_goblin_raider", c, weapon="longbow", offhand="quiver", emblem="bow", helm="hair", face_kind="grin",
                         eye_kw=dict(eye_r=6.4, blush="#6a8a3c", mouth="#1c2410", nose=False), particles=(("#ffe0b0", "#c8d060"), 12),
                         pre_head=pre, post=post)


# ============================================================================
# 6. unit_frost_caster - Rime Acolyte, icy hooded oracle with shard staff & frost tome
# ============================================================================
def unit_frost_caster():
    c = dict(skin="#e8eef8", skin_sh="#a8bcdc", skin_hi="#ffffff", lash="#1c2a4c", brow="#8fa6cc", tilt=1.8, sharp=1.0,
             hair=("#d4e2f4", "#f2f8ff", "#ffffff", "#90a8cc"), armor=("#7fb2da", "#b8dcf4", "#e8f6ff", "#3e6e9c"),
             cloth=("#3a72a8", "#68a4d8", "#1e446e"), gold="#c8d8ec", gold_l="#f4faff", cape=("#2c5f94", "#4a86c0", "#16365c"),
             boot="#2a4a70", boot_l="#527ca8", eyes=("#3ab8f0", "#d4f8ff", "#0c3a68"), pupil="#0a2a4a", glow="#9fe8ff", aura="#6ab8f0",
             wood="#7a9cbc", hair_style="short")
    def pre(S):
        neck_scarf(S, "#3a72a8", "#68a4d8", "#eaf6ff", brooch="#bfe8ff", brooch_l="#3a72a8")
    def post(S):
        small_floating_tome(S, 52, 152, "#2c5f94", "#bfe6fb", "#e4f6ff", ink="#2c6a9c",
                            glyphs=[(40, 126, 3.4, "#d8f8ff"), (58, 118, 4.0, "#ffffff"), (72, 132, 2.8, "#9fe0ff"), (28, 136, 2.8, "#eaf8ff")])
        def body(L):
            snow_flake(L, 52, 124, 5.4, color="#f0fbff", opacity=0.92, sw=1.6)
            snow_flake(L, 222, 196, 6.0, color="#eaf8ff", opacity=0.85, sw=1.6)
            snow_flake(L, 30, 84, 5.0, color="#eaf8ff", opacity=0.8, sw=1.5)
        S.over(body, "frost_flakes", blur=0.35)
        S.glow_under(lambda L: L.ellipse(52, 150, 26, 26, fill="#8fe0ff", opacity=0.42), "tome_glow", 8)
    return humanoid_unit("unit_frost_caster", c, weapon="frost_staff", emblem="moon", helm="none", face_kind="smile",
                         hood=("#3a6a9e", "#5c94c8", "#a8d8f4"), hood_peak=True, hood_trim="#eaf6ff", hood_hair=True, hood_style="short",
                         eye_kw=dict(eye_r=6.8, blush="#b8d0ec", mouth="#4a6a98"), particles=(("#e8f8ff", "#bfe8ff", "#ffffff"), 18),
                         pre_head=pre, post=post)


# ============================================================================
# 7. unit_trial_commander - Commander Thorne, dark plate knight with crimson cape & lance
# ============================================================================
def unit_trial_commander():
    c = dict(skin="#efc09a", skin_sh="#c48c6c", skin_hi="#ffe2c2", lash="#2a1a12", brow="#3a2414", big_eyes=False, sharp=1.4,
             hair=("#4a3020", "#6e4a30", "#8a6240", "#2a1a10"), armor=("#6e7c92", "#a8b8cc", "#e0eaf6", "#3a465c"),
             cloth=("#8a1f22", "#c0342c", "#4a0e10"), gold="#e0b050", gold_l="#fbe08a", cape=("#7a1a1e", "#b8302a", "#3e0c10"),
             boot="#3a4252", boot_l="#66748a", eyes=("#8a5a2c", "#e8b060", "#42240e"), aura="#f07a4a", wood="#4a4a54")
    def post(S):
        def body(L):
            # gold brow band with crimson gem & crest spike over the helm
            L.path("M 92 82 C 104 72 116 68 128 68 C 140 68 152 72 164 82 L 162 90 C 150 80 138 76 128 76 C 118 76 106 80 94 90 Z", fill="#e0b050", stroke=OL, sw=2.2)
            L.path("M 94 82 C 106 73 116 70 128 70", fill=None, stroke="#fbe08a", sw=2.0, opacity=0.9)
            L.poly([(128, 60), (137, 76), (128, 92), (119, 76)], fill="#f0c868", stroke=OL, sw=2.0)
            L.circle(128, 76, 3.8, fill="#b02a2c", stroke=OL, sw=1.4)
            # gold trim lines on the crimson cape
            L.path("M 104 108 C 78 118 54 150 40 198", fill=None, stroke="#e0b050", sw=3.0, opacity=0.9)
            L.path("M 92 152 C 84 170 76 188 70 208", fill=None, stroke="#f6dc8a", sw=2.2, opacity=0.7)
            # shoulder gold trim highlights
            L.path("M 86 106 C 94 96 112 96 120 104", fill=None, stroke="#fbe08a", sw=2.2, opacity=0.85)
            L.path("M 138 104 C 146 96 164 96 172 106", fill=None, stroke="#fbe08a", sw=2.2, opacity=0.8)
        S.over(body, "commander_extras", blur=0.3)
    return humanoid_unit("unit_trial_commander", c, weapon="lance", offhand="shield", emblem="flame", helm="plume_red", face_kind="stern",
                         eye_kw=dict(eye_r=6.4, blush="#d89078", mouth="#5a3428"), particles=(("#ffe0b0", "#ff9a6a"), 14), post=post)


# ============================================================================
# 8. unit_wall_archer - Watchman Fenn, kettle-helm archer with longbow
# ============================================================================
def unit_wall_archer():
    c = dict(skin="#eab894", skin_sh="#bf8a6a", skin_hi="#ffdcbc", lash="#2a1c14", brow="#3a2c22", big_eyes=True, tilt=1.6, sharp=1.1,
             hair=("#5a4232", "#846448", "#a89070", "#32241a"), armor=("#2a6078", "#4c90aa", "#8fd0e4", "#123646"),
             cloth=("#3e5062", "#60768c", "#22303e"), gold="#d8b050", gold_l="#f6dc8a", cape=("#2c4458", "#486882", "#162634"),
             boot="#3a342c", boot_l="#6a5c4a", eyes=("#6a8a54", "#c8e098", "#34482a"), aura="#c8c060", wood="#6a5230", leather="#5a3e2c")
    def pre(S):
        neck_scarf(S, "#2a6078", "#4c90aa", "#d8b050", brooch="#d8b050", brooch_l="#2a6078")
    def post(S):
        def body(L):
            # short boxed beard & moustache (brown with grey flecks)
            L.path("M 96 98 C 100 114 112 124 128 128 C 144 124 156 114 160 98 C 154 108 142 114 128 116 C 114 114 102 108 96 98 Z", fill="#5a4232", stroke=OL, sw=2.2)
            L.path("M 106 102 C 114 96 122 98 128 100 C 134 98 142 96 150 102 C 144 106 136 106 128 104 C 120 106 112 106 106 102 Z", fill="#5a4232", stroke=OL, sw=2.0)
            L.path("M 110 104 C 118 100 124 100 128 102", fill=None, stroke="#846448", sw=2.0, opacity=0.85)
            for (x, y) in [(112, 114), (124, 120), (136, 118), (146, 112)]:
                L.line(x, y, x + 1, y + 5, "#a8a4a0", sw=1.4, opacity=0.65)
            # steel kettle helmet: dome + wide brim + nasal guard + gold band
            L.path("M 92 58 C 90 38 106 24 128 24 C 150 24 166 38 164 58 Z", fill="#8e9cb0", stroke=OL, sw=2.6)
            L.path("M 94 56 C 94 38 108 26 126 26 C 112 34 102 44 100 58 Z", fill="#c8d6e6", opacity=0.95)
            L.path("M 164 58 C 164 40 150 26 128 24 C 148 32 158 44 160 58 Z", fill="#4e5e76", opacity=0.7)
            L.path("M 62 58 C 78 48 102 44 128 44 C 154 44 178 48 194 58 C 178 66 154 70 128 70 C 102 70 78 66 62 58 Z", fill="#8e9cb0", stroke=OL, sw=2.6)
            L.path("M 64 58 C 80 50 102 46 128 46 C 104 50 84 54 70 60 Z", fill="#c8d6e6", opacity=0.92)
            L.path("M 192 58 C 178 66 154 70 128 70 C 150 66 172 62 184 57 Z", fill="#4e5e76", opacity=0.75)
            L.path("M 92 56 C 104 50 116 46 128 46 C 140 46 152 50 164 56", fill=None, stroke="#d8b050", sw=3.8, opacity=0.95)
            L.circle(128, 51, 3.6, fill="#f6dc8a", stroke=OL, sw=1.6)
            L.poly([(124, 66), (132, 66), (134, 92), (128, 98), (122, 92)], fill="#c8d6e6", stroke=OL, sw=2.2)
            L.line(126.4, 68, 126.4, 92, "#ffffff", sw=1.6, opacity=0.8)
        S.over(body, "wall_helm", blur=0.3)
        S.glow_under(lambda L: L.circle(128, 51, 10, fill="#d8e8f0", opacity=0.35), "helm_glint", 6)
    return humanoid_unit("unit_wall_archer", c, weapon="longbow", offhand="quiver", emblem="bow", helm="hair", face_kind="smile",
                         eye_kw=dict(eye_r=6.6, blush="#e09a80", mouth="#6a3e34"), particles=(("#eaf4f8", "#d8e8f0", "#e8e0b0"), 14),
                         pre_head=pre, post=post)


# ============================================================================
# 9. unit_faye - archer woman with puff buns, headband feather & recurve bow
# ============================================================================
def unit_faye():
    c = dict(skin="#b87a52", skin_sh="#8c5638", skin_hi="#e6aa7c", lash="#1c1014", brow="#2a1c20", big_eyes=True, tilt=2.4, sharp=0.9,
             hair=("#2a1c20", "#5a3a40", "#9a6444", "#120c10"), armor=("#2f6f70", "#4fa6a0", "#8fe0d4", "#174246"),
             cloth=("#c8883c", "#ecb264", "#7c4e1e"), gold="#e0b050", gold_l="#ffe08a", cape=("#4a5a34", "#6c8048", "#2a3420"),
             boot="#5a3e2c", boot_l="#8a6444", eyes=("#d89a34", "#ffe6a0", "#6a4214"), aura="#f0a848", wood="#6a4a30", leather="#5a3e2c")
    def pre(S):
        neck_scarf(S, "#b06a2e", "#dc9a4c", "#f4c878", brooch="#3fa8a0", brooch_l="#9fe8dc")
    def post(S):
        def body(L):
            # curly puff buns on top
            puff_bun_chibi(L, 94, 38, 19, "#2a1c20", "#5a3a40", "#120c10", seed=11)
            puff_bun_chibi(L, 162, 38, 19, "#2a1c20", "#5a3a40", "#120c10", seed=12)
            # orange headband across the forehead
            L.path("M 88 62 C 104 52 152 52 168 62 L 168 72 C 152 62 104 62 88 72 Z", fill="#e07a30", stroke=OL, sw=2.4)
            L.path("M 90 63 C 106 54 150 54 166 63", fill=None, stroke="#ffb060", sw=2.2, opacity=0.9)
            for k in range(5):
                t = (k + 0.5) / 5.0
                px = 96 + t * 64
                py = 64 - math.sin(t * math.pi) * 8
                L.poly([(px, py - 3.4), (px + 3, py), (px, py + 3.4), (px - 3, py)], fill="#ecb264", stroke=OL, sw=1.2)
            # teal feather tucked into the headband (left)
            L.path("M 96 62 C 82 46 74 22 82 2 C 96 18 106 38 108 56 C 108 64 102 68 96 62 Z", fill="#3fa8a0", stroke=OL, sw=2.2)
            L.path("M 96 60 C 86 44 80 24 84 8 C 94 24 100 42 100 56 Z", fill="#9fe8dc", opacity=0.85)
            L.path("M 96 60 C 90 42 85 25 84 9", fill=None, stroke="#1c6468", sw=1.8, opacity=0.8)
            L.ellipse(99, 60, 6.5, 4.0, fill="#e0b050", stroke=OL, sw=1.8, rot=-50)
            # teal wraps & gold charm on the recurve bow
            for k in range(4):
                L.line(191 - k * 0.3, 122 + k * 5.6, 199, 120 + k * 5.6, "#8fe0d4", sw=2.6, opacity=0.92)
            L.line(180, 66, 180, 80, "#e0b050", sw=1.8)
            L.path("M 180 84 C 172 78 168 70 172 62 C 180 66 186 74 184 84 Z", fill="#3fa8a0", stroke=OL, sw=1.8)
            # gold feather earring on the right
            L.circle(165, 92, 5.2, fill=None, stroke="#e0b050", sw=2.6)
            L.path("M 168 96 C 174 102 176 110 172 116 C 168 108 166 102 166 98 Z", fill="#e0b050", stroke=OL, sw=1.6)
        S.over(body, "faye_extras", blur=0.3)
        S.glow_under(lambda L: L.circle(164, 92, 9, fill="#ffd27a", opacity=0.3), "ear_glint", 6)
    return humanoid_unit("unit_faye", c, weapon="bow", offhand="quiver", emblem="bow", helm="hair", face_kind="grin",
                         eye_kw=dict(eye_r=6.8, blush="#d6705a", mouth="#5a2c24"), particles=(("#ffe8b8", "#ffd27a", "#bff0e0"), 16),
                         pre_head=pre, post=post)


# ============================================================================
# 10. unit_wren - wind mage woman with aqua hair, leaf circlet, gale tome & wind swirls
# ============================================================================
def unit_wren():
    c = dict(skin="#f3ddd2", skin_sh="#c8a6b0", skin_hi="#fff4ec", lash="#1c2a30", brow="#468e9c", tilt=2.0, sharp=0.8,
             hair=("#86ccd0", "#c2f0ee", "#f0ffff", "#468e9c"), armor=("#e6eef4", "#ffffff", "#f8fcff", "#a8c0d0"),
             cloth=("#2a8a94", "#58c2c6", "#125058"), gold="#e0c060", gold_l="#f8e498", cape=("#2a8a94", "#58c2c6", "#125058"),
             boot="#2c6a74", boot_l="#58a6ae", eyes=("#2fa89a", "#a8f2e2", "#0e5650"), pupil="#062a28", glow="#8fe8e8", aura="#6fe0e0",
             wood="#e0c060", hair_style="short")
    def pre(S):
        neck_scarf(S, "#2a8a94", "#58c2c6", "#e8fbf8", brooch="#e0c060", brooch_l="#2a8a94")
    def post(S):
        def body(L):
            # side ponytail streaming right from a gold tie
            L.path("M 160 52 C 184 36 212 40 228 60 C 242 78 250 98 250 120 C 238 100 222 88 206 84 C 222 98 232 116 234 138 "
                   "C 218 116 196 104 174 102 C 164 100 156 90 154 78 Z", fill="#86ccd0", stroke=OL, sw=2.6)
            L.path("M 164 54 C 186 42 210 46 224 62 C 204 52 184 54 168 64 Z", fill="#c2f0ee", opacity=0.9)
            L.path("M 206 86 C 222 102 232 118 234 134 C 222 116 206 102 188 94 Z", fill="#468e9c", opacity=0.65)
            L.path("M 170 74 C 190 70 212 80 230 104", fill=None, stroke="#f0ffff", sw=2.4, opacity=0.8)
            L.ellipse(162, 66, 8, 12, fill="#e0c060", stroke=OL, sw=2.2, rot=-24)
            # gold sage circlet with leaf/feather points
            L.path("M 90 66 C 104 56 116 52 128 52 C 140 52 152 56 166 66 L 164 74 C 152 64 140 60 128 60 C 116 60 104 64 92 74 Z", fill="#e0c060", stroke=OL, sw=2.2)
            L.path("M 92 66 C 106 57 116 54 128 54", fill=None, stroke="#f8e498", sw=2.0, opacity=0.95)
            for (lx, ly, ang, sc, col) in [(108, 58, -28, 1.0, "#58c2c6"), (148, 58, 28, 1.0, "#58c2c6"), (120, 54, -10, 0.8, "#f8e498"), (136, 54, 10, 0.8, "#f8e498")]:
                a = math.radians(ang - 90)
                tipx, tipy = lx + math.cos(a) * 22 * sc, ly + math.sin(a) * 22 * sc
                nx, ny = -math.sin(a), math.cos(a)
                L.path(f"M {lx:.1f} {ly:.1f} Q {lx + math.cos(a) * 10 * sc + nx * 7 * sc:.1f} {ly + math.sin(a) * 10 * sc + ny * 7 * sc:.1f} {tipx:.1f} {tipy:.1f} "
                       f"Q {lx + math.cos(a) * 10 * sc - nx * 7 * sc:.1f} {ly + math.sin(a) * 10 * sc - ny * 7 * sc:.1f} {lx:.1f} {ly:.1f} Z", fill=col, stroke=OL, sw=1.8)
            L.poly([(128, 50), (135, 62), (128, 74), (121, 62)], fill="#e0c060", stroke=OL, sw=2.0)
            L.poly([(128, 54), (132, 62), (128, 70), (124, 62)], fill="#2aa8a4")
            L.circle(125.6, 59, 1.6, fill="#ffffff", opacity=0.9)
        S.over(body, "wren_head", blur=0.3)
        def wind(L):
            for (d, col, sw, op) in [("M 28 196 C 60 176 90 190 104 164 C 114 146 100 132 86 140", "#8fe8e8", 7.0, 0.30),
                                     ("M 28 196 C 60 176 90 190 104 164 C 114 146 100 132 86 140", "#f0ffff", 2.4, 0.8),
                                     ("M 92 238 C 62 228 52 208 66 194 C 76 184 90 190 88 200", "#8fe8e8", 6.0, 0.26),
                                     ("M 92 238 C 62 228 52 208 66 194 C 76 184 90 190 88 200", "#f0ffff", 2.0, 0.75)]:
                L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
            # floating feathers
            for (x, y, ln, ang, c1, c2) in [(34, 96, 24, -22, "#58c2c6", "#a8f2ee"), (228, 186, 22, 30, "#ffffff", "#c8ecec"), (54, 268, 20, 16, "#58c2c6", "#a8f2ee")]:
                a = math.radians(ang)
                dx, dy = math.cos(a) * ln, math.sin(a) * ln
                nx, ny = -math.sin(a) * ln * 0.3, math.cos(a) * ln * 0.3
                L.path(f"M {x - dx:.1f} {y - dy:.1f} Q {x + nx:.1f} {y + ny:.1f} {x + dx:.1f} {y + dy:.1f} Q {x - nx:.1f} {y - ny:.1f} {x - dx:.1f} {y - dy:.1f} Z", fill=c1, stroke=OL, sw=1.6)
                L.line(x - dx * 0.9, y - dy * 0.9, x + dx * 0.95, y + dy * 0.95, c2, sw=1.8, opacity=0.9)
        S.over(wind, "wind_fx", blur=1.2)
    return humanoid_unit("unit_wren", c, weapon="tome", emblem="wing", helm="hair", face_kind="smile",
                         eye_kw=dict(eye_r=6.8, blush="#ee9aa8", mouth="#7a3e56"), particles=(("#e8ffff", "#bff4f0", "#8fe8e8"), 18),
                         pre_head=pre, post=post)


# ============================================================================
# 11. unit_garrison_captain - Captain Halen, plate armour, crimson cape, blade & shield
# ============================================================================
def unit_garrison_captain():
    c = dict(skin="#eab48e", skin_sh="#c08868", skin_hi="#ffdcba", lash="#2a1c14", brow="#4a403a", big_eyes=False, sharp=1.4, tilt=1.2,
             hair=("#6a5e54", "#928476", "#b8b4b0", "#3a322c"), armor=("#98a6ba", "#d4e0ee", "#f6f9fd", "#56637e"),
             cloth=("#a02830", "#d44c48", "#5c141c"), gold="#d8a848", gold_l="#f8dc88", cape=("#a02830", "#d44c48", "#5c141c"),
             boot="#3a4254", boot_l="#66768e", eyes=("#4f7ea8", "#b8dcf0", "#1e3c5c"), aura="#f0a050", glow="#ff6a5a", wood="#4a4a54",
             hair_style="short")
    def pre(S):
        neck_scarf(S, "#a02830", "#d44c48", "#d8a848", brooch="#d8a848", brooch_l="#a02830")
    def post(S):
        def body(L):
            # gold circlet with crimson gem over the hair
            L.path("M 88 68 C 104 56 152 56 168 68 L 166 76 C 152 64 104 64 90 76 Z", fill="#d8a848", stroke=OL, sw=2.4)
            L.path("M 90 68 C 106 58 150 58 166 68", fill=None, stroke="#f8dc88", sw=2.0, opacity=0.9)
            L.poly([(128, 60), (136, 72), (128, 84), (120, 72)], fill="#d8a848", stroke=OL, sw=2.0)
            L.poly([(128, 64), (132, 72), (128, 80), (124, 72)], fill="#b02a2c")
            # thick grey-brown moustache & chinstrap beard
            L.path("M 104 98 C 112 92 122 92 128 96 C 134 92 144 92 152 98 C 156 102 156 108 152 112 C 146 106 138 104 128 106 "
                   "C 118 104 110 106 104 112 C 100 108 100 102 104 98 Z", fill="#5e544c", stroke=OL, sw=2.2)
            L.path("M 108 98 C 116 94 124 94 128 97 C 120 97 112 99 106 104 Z", fill="#928476", opacity=0.85)
            L.path("M 96 100 C 98 114 112 124 128 128 C 144 124 158 114 160 100 C 152 110 142 116 128 116 C 114 116 104 110 96 100 Z", fill="#5e544c", stroke=OL, sw=2.2)
            # crimson blade sparks
            L.circle(198, 72, 5.0, fill="#ff8a6a", opacity=0.75)
            L.circle(203, 54, 3.4, fill="#ffd0a8", opacity=0.8)
            # gold trim on the shield rim
            L.path("M 50 150 C 54 140 64 132 76 130", fill=None, stroke="#f8dc88", sw=2.2, opacity=0.9)
        S.over(body, "captain_extras", blur=0.3)
        S.glow_under(lambda L: L.ellipse(190, 84, 16, 44, fill="#ff5a4a", opacity=0.4, rot=14), "blade_glow", 8)
    return humanoid_unit("unit_garrison_captain", c, weapon="sword", offhand="shield", emblem="sun", helm="hair", face_kind="stern",
                         eye_kw=dict(eye_r=6.4, blush="#d88870", mouth="#5e3a30"), particles=(("#fff0cc", "#ffb860", "#ff8a6a"), 16),
                         pre_head=pre, post=post)


# ============================================================================
# 12. unit_cedric - vanguard swordsman with Oathkeeper greatsword & grey-green cloak
# ============================================================================
def unit_cedric():
    c = dict(skin="#d8a078", skin_sh="#aa7354", skin_hi="#f6c8a0", lash="#1a1410", brow="#141828", big_eyes=False, sharp=1.6, tilt=1.8,
             hair=("#2f3550", "#525c84", "#7c88b0", "#141828"), armor=("#7e8ca0", "#bcc8d8", "#e8f0f8", "#434f64"),
             cloth=("#243a66", "#3e5c94", "#12203e"), gold="#d8a848", gold_l="#f8dc88", cape=("#44584a", "#6a8468", "#24322a"),
             boot="#2a3448", boot_l="#52617e", eyes=("#d89a34", "#ffe4a0", "#6e4214"), pupil="#241408", glow="#ffc860", aura="#e0b050",
             wood="#3a2c24", hair_style="short")
    def pre(S):
        neck_scarf(S, "#243a66", "#3e5c94", "#d8a848", brooch="#d8a848", brooch_l="#243a66")
    def post(S):
        def body(L):
            # charcoal topknot with gold tie at the crown
            L.path("M 118 40 C 112 22 122 8 138 4 C 150 2 158 8 160 18 C 150 16 142 22 140 34 C 138 42 130 46 122 46 Z", fill="#2f3550", stroke=OL, sw=2.4)
            L.path("M 124 36 C 122 24 128 14 138 8 C 132 16 128 26 130 38 Z", fill="#525c84", opacity=0.9)
            L.ellipse(132, 44, 9, 4.6, fill="#d8a848", stroke=OL, sw=1.8, rot=10)
            # grey streak at the right temple
            L.path("M 160 66 C 168 76 172 90 168 102 C 166 90 162 78 154 70 Z", fill="#9aa4bc", opacity=0.9)
            # golden Oathkeeper runes along the blade
            for (rx, ry, r) in [(190, 108, 4.6), (192, 92, 4.4), (194, 76, 4.2), (197, 60, 4.0), (199, 46, 3.6)]:
                L.poly([(rx, ry - r), (rx + r * 0.7, ry), (rx, ry + r), (rx - r * 0.7, ry)], fill="#ffe08a", opacity=0.95)
                L.circle(rx, ry, r * 1.5, fill="#ffc860", opacity=0.25)
            L.circle(190, 118, 5.0, fill="#fff2d0", opacity=0.85)
        S.over(body, "cedric_extras", blur=0.3)
        S.glow_under(lambda L: L.ellipse(192, 84, 16, 52, fill="#ffb848", opacity=0.42, rot=14), "oath_glow", 8)
    return humanoid_unit("unit_cedric", c, weapon="greatsword", emblem="star", helm="hair", face_kind="smile",
                         eye_kw=dict(eye_r=6.4, blush="#b87a5c", mouth="#5a3028"), particles=(("#ffe8b0", "#ffc860", "#ffffff"), 16),
                         pre_head=pre, post=post)


# ============================================================================
# 13. unit_trial_sentinel - Sentinel Kael, silver vanguard with armorslayer & ward charm
# ============================================================================
def unit_trial_sentinel():
    c = dict(skin="#f2c8a2", skin_sh="#cc9474", skin_hi="#ffe6c8", lash="#2a1c14", brow="#5a3a22", big_eyes=True, tilt=1.8, sharp=1.0,
             hair=("#7a4a28", "#a86a3a", "#d09050", "#44260f"), armor=("#c2cedc", "#eef4fa", "#ffffff", "#7a8ca6"),
             cloth=("#2f7a88", "#58b0b8", "#164650"), gold="#d8b050", gold_l="#f6e090", cape=("#266a78", "#4a9aa8", "#123a44"),
             boot="#3a4a5a", boot_l="#68809a", eyes=("#3f7fb0", "#a8dcff", "#1e3e62"), glow="#8fe8f0", aura="#5ec8d0",
             leather="#5a4030", hair_style="short")
    def pre(S):
        neck_scarf(S, "#2f7a88", "#58b0b8", "#e8f4f8", brooch="#d8b050", brooch_l="#2f7a88")
    def post(S):
        def body(L):
            # silver-white headband with a teal gem across the brow
            L.path("M 88 64 C 104 54 152 54 168 64 L 168 73 C 152 62 104 62 88 73 Z", fill="#dfe8f4", stroke=OL, sw=2.4)
            L.path("M 90 65 C 106 56 150 56 166 65", fill=None, stroke="#ffffff", sw=2.0, opacity=0.95)
            L.poly([(128, 56), (136, 66), (128, 78), (120, 66)], fill="#58b8c0", stroke=OL, sw=2.0)
            L.poly([(128, 60), (132, 66), (128, 74), (124, 66)], fill="#bff4f4")
            L.circle(125.6, 63, 1.6, fill="#ffffff", opacity=0.95)
            # ward charm: glowing teal crystal on a gold chain at the right hip
            L.path("M 148 148 C 154 152 160 156 164 162", fill=None, stroke="#d8b050", sw=2.2)
            L.poly([(164, 158), (172, 168), (166, 182), (156, 174)], fill="#58c8d0", stroke=OL, sw=2.2)
            L.poly([(164, 161), (169, 168), (166, 178)], fill="#c8fbfb", opacity=0.9)
            L.circle(164, 170, 13, fill="#6fe0e8", opacity=0.3)
            # armour highlights
            L.path("M 86 106 C 94 96 112 96 120 104", fill=None, stroke="#ffffff", sw=2.2, opacity=0.85)
            L.path("M 138 104 C 146 96 164 96 172 106", fill=None, stroke="#ffffff", sw=2.2, opacity=0.75)
            L.path("M 60 148 C 68 138 86 132 102 134", fill=None, stroke="#e8f8fc", sw=2.2, opacity=0.85)
        S.over(body, "sentinel_extras", blur=0.3)
        S.glow_under(lambda L: L.circle(164, 170, 14, fill="#7fe8f0", opacity=0.5), "ward_glow", 6)
    return humanoid_unit("unit_trial_sentinel", c, weapon="armorslayer", offhand="shield", emblem="star", helm="hair", face_kind="smile",
                         eye_kw=dict(eye_r=6.8, blush="#ee9a88", mouth="#7a4038"), particles=(("#e8fbff", "#9fe8f0", "#ffffff"), 16),
                         pre_head=pre, post=post)


# ============================================================================
# 14. unit_boneguard - undead boneguard soldier (teal/rust tattered cloak, battered shield, chipped spear, pale-blue eyes)
# ============================================================================
def unit_boneguard():
    c = dict(skin="#dcd2b4", skin_sh="#a29678", skin_hi="#f8f2e0", lash="#1c1a18", brow="#6a6252", big_eyes=True,
             hair=("#3a3028", "#5a4c3e", "#6e5e4e", "#1e1612"), armor=("#4a5a64", "#748a94", "#a8bcc0", "#26343c"),
             cloth=("#1f4a52", "#2f6e78", "#0e2a30"), gold="#9a8a7a", gold_l="#d8c8b0", cape=None,
             boot="#33302c", boot_l="#5c544a", eyes=("#8fe8ff", "#e8fbff", "#2a5a80"), pupil="#143248", aura="#4f9ab8", aura_op=0.24,
             leather="#5a4030", wood="#5a4636", glow="#8fe8ff")
    c = _norm_cfg(c)
    def back(S):
        def body(L):
            # tattered dark-teal cloak with rust lining & ragged hem
            d = "M 104 108 C 76 116 50 150 36 200 L 52 190 L 58 208 L 72 194 L 80 214 L 94 190 L 104 170 Z"
            opath(L, d, "#1f4a52", OL, 2.6)
            L.path("M 102 112 C 80 124 60 152 48 190 C 60 166 80 138 104 124 Z", fill="#2f6e78", opacity=0.9)
            L.path("M 56 168 C 50 180 46 190 44 198 L 54 190 L 60 202 C 64 188 70 174 78 162 Z", fill="#8a4f2e", opacity=0.85)
            L.path("M 88 158 C 80 174 74 188 68 202", fill=None, stroke="#0e2a30", sw=2.2, opacity=0.7)
            L.polyline([(36, 200), (52, 190), (58, 208), (72, 194), (80, 214)], stroke="#b06a3c", sw=2.0, opacity=0.7)
            # small rust patch stitched on the cloak
            L.path("M 74 140 L 92 136 L 96 154 L 78 160 Z", fill="#8a4f2e", stroke=OL, sw=2.0, opacity=0.9)
            for k in range(2):
                L.line(78 + k * 8, 140 - k * 1.6, 79 + k * 8, 136 - k * 1.6, "#d8a070", sw=1.8, opacity=0.8)
        S.over(body, "boneguard_cloak")
    def post(S):
        # skull replaces the chibi face (ice-blue eye lights come from c["eyes"])
        skull_face(S, c)
        def body(L):
            # faint cold-blue glow halos + bright pupils in the sockets
            for ex in (116, 140):
                L.circle(ex, 88, 9.0, fill="#7fe0f4", opacity=0.22)
                L.circle(ex, 88, 5.0, fill="#9fe8ff", opacity=0.35)
                L.circle(ex, 88, 2.6, fill="#d8f8ff", opacity=0.85)
                L.circle(ex, 88, 1.4, fill="#ffffff", opacity=0.95)
            # rust waist sash & torn teal tabard flaps
            L.path("M 100 146 C 116 154 140 154 156 146 L 154 158 C 140 164 116 164 102 158 Z", fill="#8a4f2e", stroke=OL, sw=2.2)
            L.path("M 104 150 C 118 156 138 156 152 150", fill=None, stroke="#c07848", sw=2.0, opacity=0.8)
            L.path("M 108 160 L 98 186 L 106 180 L 108 196 L 118 172 L 116 160 Z", fill="#1f4a52", stroke=OL, sw=2.2)
            L.path("M 148 160 L 158 186 L 150 180 L 148 196 L 138 172 L 140 160 Z", fill="#174048", stroke=OL, sw=2.2)
            # chipped spear blade notch + rust specks
            L.poly([(202, 34), (209, 39), (203, 45)], fill="#3a4a54")
            L.circle(206, 28, 1.8, fill="#8a5a3a", opacity=0.7)
            L.circle(199, 52, 2.0, fill="#8a5a3a", opacity=0.6)
            # battered round shield: rim notch, dent scratch & rust specks
            L.poly([(47, 141), (55, 147), (47, 154)], fill="#14242a")
            L.path("M 66 168 L 80 172 L 74 180", fill=None, stroke="#26343c", sw=2.4, opacity=0.75)
            L.circle(98, 140, 3.2, fill="#8a5a3a", opacity=0.65)
            L.circle(58, 180, 2.6, fill="#8a5a3a", opacity=0.6)
            L.circle(92, 182, 2.2, fill="#b06a3c", opacity=0.55)
            # old skull crack & patina flecks on armour
            L.path("M 121 58 L 125 64 L 121 69", fill=None, stroke="#a29678", sw=2.0, opacity=0.8)
            for (x, y) in [(84, 132), (170, 136), (60, 196)]:
                L.circle(x, y, 2.2, fill="#6a8a84", opacity=0.5)
        S.over(body, "boneguard_extras", blur=0.3)
        S.glow_under(lambda L: L.circle(128, 88, 22, fill="#7fe0f4", opacity=0.35), "eye_glow", 9)
    return humanoid_unit("unit_boneguard", c, weapon="spear", offhand="shield", emblem="flame", helm="none", face_kind="smile",
                         extra_back=back, particles=(("#d8f8ff", "#8fe8ff", "#ffffff"), 14), post=post)


REGISTRY = {
    "unit_orc_warlord": unit_orc_warlord,
    "unit_crag": unit_crag,
    "unit_trial_reaver": unit_trial_reaver,
    "unit_thrain": unit_thrain,
    "unit_goblin_raider": unit_goblin_raider,
    "unit_frost_caster": unit_frost_caster,
    "unit_trial_commander": unit_trial_commander,
    "unit_wall_archer": unit_wall_archer,
    "unit_faye": unit_faye,
    "unit_wren": unit_wren,
    "unit_garrison_captain": unit_garrison_captain,
    "unit_cedric": unit_cedric,
    "unit_trial_sentinel": unit_trial_sentinel,
    "unit_boneguard": unit_boneguard,
}


def main(argv):
    names = argv[1:] or list(REGISTRY.keys())
    for n in names:
        if n not in REGISTRY:
            print("unknown sprite:", n)
            continue
        p = REGISTRY[n]()
        print("wrote", os.path.relpath(p, ROOT), flush=True)


if __name__ == "__main__":
    main(sys.argv)
