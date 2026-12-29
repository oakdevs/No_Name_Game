#!/usr/bin/env python3
"""class_sprites.py - optional class fallback sprites (256x256 RGBA, transparent).

Generates the 18 class_* sprites referenced by class definitions when no unit_*
sprite is available:
  class_vanguard, class_cavalier, class_archer, class_mage, class_brigand,
  class_knight, class_paladin, class_berserker, class_dark_mage,
  class_skeleton_warrior, class_goblin_shaman, class_wyvern_rider,
  class_ironbreaker, class_frost_warden, class_frost_monarch,
  class_night_ranger, class_lantern_warden, class_veil_queen

Usage: python3 tools/art/class_sprites.py [name ...]
Deterministic; outputs stripped of timestamps like the other generators.
"""
from __future__ import annotations

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import mk
from mk import mix, lighten, darken, lerp
from scenery import snow_flake
from portraits import draw_eye
from sprites import SpriteCanvas, opoly, opath, oell, ice_shard_s, moon_crescent, star4, sparkle_field, OUT_DIR

OL = "#141c2e"


def save_canvas(S, scale=1.0, bottom=248):
    return S.save(scale=scale, bottom=bottom)


def glow_aura(S, color, rx=68, ry=82, opacity=0.09, extra=None):
    def g(L):
        L.ellipse(128, 140, rx, ry, fill=color, opacity=opacity)
        if extra:
            extra(L)
    S.glow_under(g, "aura", 14)


def cape_trail(S, c, side=-1):
    col, coll, cold = c
    if side < 0:
        d = "M 104 108 C 78 118 54 150 40 198 C 54 190 62 200 70 210 C 82 192 94 180 110 170 Z"
    else:
        d = "M 152 108 C 178 118 202 150 216 198 C 202 190 194 200 186 210 C 174 192 162 180 146 170 Z"
    def body(L):
        opath(L, d, col, OL, 2.6)
        if side < 0:
            L.path("M 102 112 C 82 126 62 154 50 192 C 60 166 80 140 104 124 Z", fill=coll, opacity=0.9)
            L.path("M 88 158 C 80 174 74 188 68 202", fill=None, stroke=cold, sw=2.2, opacity=0.7)
        else:
            L.path("M 154 112 C 174 126 194 154 206 192 C 196 166 176 140 152 124 Z", fill=coll, opacity=0.9)
            L.path("M 168 158 C 176 174 182 188 188 202", fill=None, stroke=cold, sw=2.2, opacity=0.7)
    S.over(body, "cape")


def legs_boots(S, c):
    greave, greave_l, greave_d = c["armor"], c["armor_l"], c["armor_d"]
    boot, boot_l = c.get("boot", "#2a446e"), c.get("boot_l", "#4a6ca0")
    gold = c.get("gold", "#d8b050")
    tab = c.get("cloth", greave_d)
    def body(L):
        # thighs in cloth
        opoly(L, [(108, 160), (126, 160), (122, 190), (101, 190)], tab, OL, 2.4)
        L.poly([(108, 162), (114, 162), (109, 188), (102, 188)], fill=c.get("cloth_l", tab), opacity=0.85)
        opoly(L, [(130, 160), (148, 160), (155, 190), (134, 190)], tab, OL, 2.4)
        L.poly([(130, 162), (137, 162), (140, 188), (134, 188)], fill=c.get("cloth_l", tab), opacity=0.8)
        # greaves
        for pts, hl, hd, bx0, by0, bx1, by1 in [([(99, 190), (123, 190), (117, 228), (96, 228)], [(100, 192), (108, 192), (104, 226), (97, 226)], [(116, 192), (122, 192), (116, 226), (110, 226)], 97, 226, 117, 226),
                                                ([(133, 190), (157, 190), (160, 228), (139, 228)], [(134, 192), (142, 192), (146, 226), (140, 226)], [(150, 192), (156, 192), (160, 226), (154, 226)], 139, 226, 159, 226)]:
            opoly(L, pts, greave, OL, 2.4)
            L.poly(hl, fill=greave_l, opacity=0.92)
            L.poly(hd, fill=greave_d, opacity=0.8)
        # knee guards
        oell(L, 112, 191, 11, 8, greave_l, OL, 2.2)
        L.poly([(105, 189), (114, 184), (120, 190), (112, 196)], fill=gold)
        oell(L, 145, 191, 11, 8, greave_l, OL, 2.2)
        L.poly([(138, 189), (147, 184), (153, 190), (145, 196)], fill=gold)
        # boots
        opath(L, "M 97 226 L 117 226 L 121 236 C 122 240 118 242 112 242 L 88 242 C 80 242 80 236 86 232 Z", boot, OL, 2.4)
        L.path("M 98 228 L 114 228 L 112 234 L 94 234 Z", fill=boot_l, opacity=0.9)
        opath(L, "M 139 226 L 159 226 L 170 232 C 176 236 176 242 168 242 L 144 242 C 138 242 134 240 135 236 Z", boot, OL, 2.4)
        L.path("M 142 228 L 158 228 L 162 234 L 144 234 Z", fill=boot_l, opacity=0.9)
        L.path("M 98 208 L 119 208 M 138 208 L 158 208", fill=None, stroke=gold, sw=2.2, opacity=0.9)
    S.over(body, "legs")


def torso_tabard(S, c, emblem="star", trim=None, collar=True, fur=False):
    ar, al, ah, ad = c["armor"], c["armor_l"], c.get("armor_h", "#f0f6fd"), c["armor_d"]
    cl, cll, cld = c["cloth"], c["cloth_l"], c["cloth_d"]
    gold, gold_l = c.get("gold", "#d8b050"), c.get("gold_l", "#f6e090")
    trim = trim or gold
    def body(L):
        opath(L, "M 102 108 C 111 100 145 100 154 108 C 159 122 156 140 148 150 L 108 150 C 100 140 97 122 102 108 Z", ar, OL, 2.6)
        L.path("M 104 110 C 111 103 123 102 128 102 L 128 148 L 110 148 C 102 138 100 122 104 110 Z", fill=al, opacity=0.7)
        L.path("M 144 106 C 152 112 158 126 154 140 L 147 150 L 132 148 L 136 108 Z", fill=ad, opacity=0.6)
        L.path("M 109 110 C 118 104 138 104 147 110", fill=None, stroke=ah, sw=2.6, opacity=0.9)
        # cloth tabard strip over chest
        opath(L, "M 116 110 L 140 110 L 144 150 L 128 160 L 112 150 Z", cl, OL, 2.3)
        L.poly([(116, 112), (124, 112), (122, 148), (113, 148)], fill=cll, opacity=0.8)
        L.polyline([(116, 110), (112, 150), (128, 159), (144, 150), (140, 110)], stroke=trim, sw=2.2, opacity=0.95)
        L.circle(128, 132, 8.0, fill=cld, stroke=trim, sw=1.8)
        _emblem_small(L, emblem, 128, 132, 5.6, gold_l, trim)
        # skirt / tassets
        opath(L, "M 100 150 L 156 150 L 163 180 L 142 192 L 128 180 L 114 192 L 93 180 Z", cld, OL, 2.4)
        L.poly([(100, 152), (113, 152), (106, 186), (95, 180)], fill=cl, opacity=0.9)
        opath(L, "M 115 152 L 141 152 L 144 186 L 128 197 L 112 186 Z", cl, OL, 2.3)
        L.poly([(115, 154), (124, 154), (122, 188), (113, 186)], fill=cll, opacity=0.82)
        L.polyline([(114, 152), (112, 186), (128, 196), (144, 186), (142, 152)], stroke=trim, sw=2.0, opacity=0.9)
        # hip plates
        opoly(L, [(100, 150), (116, 153), (113, 172), (92, 168)], ar, OL, 2.3)
        L.poly([(100, 152), (108, 153), (105, 170), (94, 166)], fill=al, opacity=0.9)
        opoly(L, [(156, 150), (140, 153), (143, 172), (164, 168)], ar, OL, 2.3)
        L.poly([(152, 152), (140, 154), (144, 170), (160, 167)], fill=al, opacity=0.7)
        # belt
        opoly(L, [(102, 145), (154, 145), (155, 155), (101, 155)], cld, OL, 2.2)
        oell(L, 128, 150, 8, 5.6, trim, OL, 2.0)
        if collar:
            L.path("M 108 104 C 120 112 136 112 148 104 L 148 114 C 136 122 120 122 108 114 Z", fill=trim, stroke=OL, sw=2.0)
        # pauldrons
        for s in (-1, 1):
            if s < 0:
                opath(L, "M 86 106 C 94 96 112 96 120 104 C 120 116 112 126 96 128 C 88 124 84 114 86 106 Z", ar, OL, 2.6)
                L.path("M 88 106 C 96 98 110 98 118 105 C 108 104 98 108 90 118 Z", fill=al, opacity=0.95)
                L.path("M 90 118 C 100 124 112 120 118 110", fill=None, stroke=trim, sw=3.0, opacity=0.95)
            else:
                opath(L, "M 138 104 C 146 96 164 96 172 106 C 172 116 166 126 152 128 C 144 124 138 114 138 104 Z", ar, OL, 2.6)
                L.path("M 140 105 C 148 98 162 98 170 105 C 160 104 150 108 142 118 Z", fill=al, opacity=0.85)
                L.path("M 142 118 C 152 124 164 120 170 110", fill=None, stroke=trim, sw=3.0, opacity=0.95)
            L.circle(128 + s * 26, 110, 3.0, fill=gold)
        if fur:
            _fur_collar(L, c.get("fur", ("#cfd8e6", "#eef4fc", "#98a8b0")), wide=False)
    S.over(body, "torso")


def _emblem_small(L, kind, cx, cy, r, col, col2):
    if kind == "star":
        star4(L, cx, cy, r, fill=col)
    elif kind == "sun":
        L.circle(cx, cy, r * 0.55, fill=col)
        for k in range(6):
            a = k * math.pi / 3
            L.line(cx + math.cos(a) * r * 0.7, cy + math.sin(a) * r * 0.7, cx + math.cos(a) * r * 1.05, cy + math.sin(a) * r * 1.05, col, sw=1.8)
    elif kind == "wing":
        for s in (-1, 1):
            L.path(f"M {cx} {cy} Q {cx + s * r * 0.6} {cy - r * 0.8} {cx + s * r * 1.1} {cy - r * 0.5} Q {cx + s * r * 0.6} {cy - r * 0.1} {cx} {cy + r * 0.3} Z", fill=col)
    elif kind == "bow":
        L.path(f"M {cx - r * 0.4} {cy - r} Q {cx + r * 0.8} {cy} {cx - r * 0.4} {cy + r}", fill=None, stroke=col, sw=2.4)
        L.line(cx - r * 0.4, cy - r, cx - r * 0.4, cy + r, col2, sw=1.4)
    elif kind == "flame":
        L.path(f"M {cx} {cy - r} C {cx - r * 0.7} {cy - r * 0.2} {cx - r * 0.6} {cy + r * 0.6} {cx} {cy + r} C {cx + r * 0.6} {cy + r * 0.6} {cx + r * 0.7} {cy - r * 0.2} {cx} {cy - r} Z", fill=col)
        L.path(f"M {cx} {cy - r * 0.2} C {cx - r * 0.3} {cy + r * 0.2} {cx - r * 0.2} {cy + r * 0.5} {cx} {cy + r * 0.7} C {cx + r * 0.2} {cy + r * 0.5} {cx + r * 0.3} {cy + r * 0.2} {cx} {cy - r * 0.2} Z", fill=col2)
    elif kind == "moon":
        moon_crescent(L, cx, cy, r, rot=-40, fill=col, stroke=None, sw=0)


def _fur_collar(L, fur, wide=True):
    fur_b, fur_l, fur_s = fur
    rnd = random.Random(11)
    pts = [(-1, 60), (1, 60)]
    for s in (-1, 1):
        for i in range(5):
            t = i / 4.0
            px = 128 + s * (18 + t * (58 if wide else 48))
            py = 108 - math.sin(t * math.pi) * 14 + t * 14 + rnd.uniform(-2, 2)
            r = rnd.uniform(12, 17)
            L.circle(px + 2, py + 3, r, fill=fur_s)
            L.circle(px, py, r, fill=fur_b)
            L.circle(px - 3, py - 3, r * 0.62, fill=fur_l, opacity=0.9)


def arm_left(S, c, mode="down"):
    ar, al, ad = c["armor"], c["armor_l"], c["armor_d"]
    gold = c.get("gold", "#d8b050")
    cl, cll = c["cloth"], c["cloth_l"]
    def body(L):
        opath(L, "M 98 116 C 90 126 84 142 82 154 L 95 158 C 98 146 102 132 105 122 Z", cl, OL, 2.2)
        L.poly([(98, 116), (104, 120), (97, 156), (90, 154)], fill=cll, opacity=0.85)
        opath(L, "M 82 152 L 96 156 C 92 168 86 178 80 184 L 68 178 C 74 170 78 160 82 152 Z", ar, OL, 2.4)
        L.poly([(82, 154), (88, 156), (80, 180), (71, 177)], fill=al, opacity=0.9)
        L.line(74, 167, 88, 173, gold, sw=2.2, opacity=0.95)
        oell(L, 72, 184, 8.5, 8, c.get("glove", c["cloth_d"]), OL, 2.2)
        L.path("M 67 182 C 70 180 75 180 78 183", fill=None, stroke=lighten(c["cloth_d"], 0.3), sw=1.8, opacity=0.8)
    S.over(body, "arm_l")


def arm_right(S, c, hand=(186, 132)):
    ar, al, ad = c["armor"], c["armor_l"], c["armor_d"]
    gold = c.get("gold", "#d8b050")
    cl, cll = c["cloth"], c["cloth_l"]
    hx, hy = hand
    def body(L):
        opath(L, "M 152 118 C 162 118 172 124 180 134 L 172 146 C 164 138 156 132 150 126 Z", cl, OL, 2.2)
        L.poly([(154, 120), (160, 122), (174, 140), (169, 144)], fill=cll, opacity=0.85)
        opath(L, f"M 170 140 L 184 130 L {hx + 8:.0f} {hy - 8:.0f} L {hx + 12:.0f} {hy + 2:.0f} C {hx + 6:.0f} {hy + 12:.0f} {hx - 2:.0f} {hy + 16:.0f} {hx - 10:.0f} {hy + 16:.0f} Z", ar, OL, 2.4)
        L.poly([(172, 141), (184, 132), (hx + 6, hy - 6), (hx + 8, hy - 4), (hx - 4, hy + 6), (hx - 10, hy + 13)], fill=al, opacity=0.9)
        L.line(hx - 11, hy + 8, hx + 5, hy - 2, gold, sw=2.2, opacity=0.95)
        oell(L, hx + 1, hy, 8.5, 8.0, c.get("glove", c["cloth_d"]), OL, 2.2)
        L.path(f"M {hx - 5:.0f} {hy - 4:.0f} C {hx - 1:.0f} {hy - 7:.0f} {hx + 5:.0f} {hy - 6:.0f} {hx + 8:.0f} {hy - 2:.0f}", fill=None, stroke=lighten(c["cloth_d"], 0.3), sw=2.0, opacity=0.85)
    S.over(body, "arm_r")


def draw_weapon(S, kind, c):
    """Draw the right-hand weapon (already positioned on screen-right)."""
    ar, al, ad = c["armor"], c["armor_l"], c["armor_d"]
    gold, gold_l = c.get("gold", "#d8b050"), c.get("gold_l", "#f6e090")
    glow = c.get("glow", c.get("aura", "#8fd0ff"))

    if kind == "sword":
        def w(L):
            L.path("M 178 132 L 190 124 L 206 54 L 196 44 L 184 110 Z", fill="#dbe6f4", stroke=OL, sw=2.4)
            L.path("M 180 130 L 188 124 L 202 56 L 196 50 Z", fill="#ffffff", opacity=0.85)
            L.path("M 188 124 L 206 54 L 196 44 L 190 70 Z", fill="#8ea2bc", opacity=0.75)
            L.path("M 162 122 L 196 112 L 200 124 L 166 134 Z", fill=gold, stroke=OL, sw=2.2)
            L.path("M 162 122 L 196 112 L 197 115 L 163 125 Z", fill=gold_l, opacity=0.9)
            L.circle(172, 128, 5.2, fill=gold, stroke=OL, sw=2.0)
        S.over(w, "weapon")
    elif kind == "armorslayer":
        def w(L):
            # broad heavy anti-armour blade with teal sheen
            L.path("M 174 134 L 192 126 L 206 40 L 192 28 L 180 118 Z", fill="#cfe2f0", stroke=OL, sw=2.6)
            L.path("M 177 132 L 189 126 L 201 44 L 194 32 Z", fill="#f8fdff", opacity=0.92)
            L.path("M 190 126 L 206 40 L 192 28 L 190 56 Z", fill="#7c94b0", opacity=0.78)
            L.line(190, 120, 199, 46, "#bff2ff", sw=2.6, opacity=0.9)
            for k in range(3):
                yy = 108 - k * 22
                L.line(186 + k * 2, yy, 194 + k * 2, yy - 4, "#3f9ab0", sw=1.8, opacity=0.8)
            # winged crossguard + teal-blue gem
            L.path("M 154 124 L 176 128 L 190 118 L 206 124 L 216 114 L 212 134 L 190 138 L 168 142 Z", fill=gold, stroke=OL, sw=2.4)
            L.path("M 158 125 L 178 128 L 190 120 L 204 125", fill=None, stroke=gold_l, sw=2.2, opacity=0.9)
            L.circle(190, 133, 6.4, fill="#2a8a9c", stroke=OL, sw=2.0)
            L.circle(188, 131, 2.4, fill="#d8fbff", opacity=0.9)
        S.over(w, "weapon")
    elif kind == "cleaver":
        def w(L):
            # massive orc cleaver: long haft, back spike + wide notched blade on the upper right
            L.line(158, 240, 200, 56, OL, sw=9.0)
            L.line(158, 240, 200, 56, "#4a3a30", sw=5.6)
            L.line(155.8, 240, 197.8, 56, "#9a8262", sw=1.8, opacity=0.9)
            # back spike (left of the shaft top)
            L.poly([(194, 58), (176, 44), (194, 36)], fill="#b6c2d2", stroke=OL, sw=2.4)
            L.line(192, 56, 180, 45, "#eef4fb", sw=1.8, opacity=0.8)
            # wide cleaver blade (kept clear of the head so the silhouette reads)
            blade = [(198, 64), (204, 22), (226, 12), (246, 24), (244, 48), (234, 54), (246, 62), (238, 86), (218, 98), (196, 88), (190, 76)]
            L.poly(blade, fill="#b6c2d2", stroke=OL, sw=2.8)
            L.path("M 202 60 L 208 26 C 218 18 232 18 242 26 C 230 28 220 36 216 50 C 212 66 206 80 196 86 Z", fill="#eef4fb", opacity=0.9)
            L.path("M 240 62 L 234 86 C 226 94 214 98 204 94 L 212 84 C 222 84 232 76 236 62 Z", fill="#7e8ea6", opacity=0.8)
            L.poly([(242, 44), (232, 50), (242, 56)], fill="#3a4250")
            L.path("M 204 26 L 226 16 L 242 26", fill=None, stroke="#ffffff", sw=2.4, opacity=0.8)
            # crimson wrap & gold stud at the socket
            L.rect(194, 58, 14, 22, fill=c.get("cloth", "#7a1f1c"), stroke=OL, sw=2.2, rx=2, ry=2)
            L.circle(201, 69, 4.4, fill=gold, stroke=OL, sw=1.8)
            for k in range(4):
                t = (k + 1) / 5.0
                x, y = lerp(158, 200, t), lerp(240, 56, t)
                L.line(x - 6, y + 2, x + 7, y - 2, "#7a1f1c", sw=2.8, opacity=0.85)
        S.over(w, "weapon")
    elif kind == "notched_axe":
        def w(L):
            # angular veteran axe with chipped edge and red-wrapped haft
            L.line(160, 240, 197, 60, OL, sw=8.4)
            L.line(160, 240, 197, 60, "#4a3a30", sw=5.4)
            L.line(157.8, 240, 194.8, 60, "#98805c", sw=1.8, opacity=0.9)
            L.poly([(190, 44), (150, 14), (140, 44), (148, 62), (138, 70), (150, 80), (146, 98), (168, 104), (190, 92)], fill="#aab6c6", stroke=OL, sw=2.8)
            L.poly([(184, 46), (154, 24), (150, 44), (160, 58), (178, 60)], fill="#e4ecf5", opacity=0.9)
            L.poly([(140, 44), (148, 62), (138, 70), (150, 80), (146, 98), (160, 96), (154, 66)], fill="#7e8ba0", opacity=0.8)
            L.path("M 150 14 L 190 44 L 190 92 L 168 104", fill=None, stroke="#f0f5fb", sw=2.6, opacity=0.85)
            L.rect(189, 62, 14, 20, fill="#6a1f1c", stroke=OL, sw=2.2, rx=2, ry=2)
            L.circle(196, 72, 4.4, fill=gold, stroke=OL, sw=1.8)
            for k in range(4):
                L.line(178 + k * 4, 194 + k * 10, 192 + k * 4, 190 + k * 10, "#8a2a22", sw=2.8, opacity=0.85)
        S.over(w, "weapon")
    elif kind == "greatsword":
        def w(L):
            L.path("M 178 134 L 194 126 L 204 34 L 192 22 L 184 118 Z", fill="#c8d4e4", stroke=OL, sw=2.6)
            L.path("M 180 132 L 190 126 L 198 40 L 192 28 Z", fill="#f4f8fd", opacity=0.9)
            L.path("M 190 126 L 204 34 L 192 22 L 192 52 Z", fill="#7c8ca6", opacity=0.8)
            L.line(188, 118, 196, 42, "#ffe8b0", sw=2.2, opacity=0.9)
            L.path("M 158 130 L 206 118 L 208 132 L 162 144 Z", fill=gold, stroke=OL, sw=2.4)
            L.path("M 160 131 L 204 120 L 205 123 L 161 134 Z", fill=gold_l, opacity=0.9)
            L.circle(184, 134, 5.6, fill=gold, stroke=OL, sw=2.0)
        S.over(w, "weapon")
    elif kind == "lance":
        def w(L):
            L.line(156, 240, 202, 52, OL, sw=8.0)
            L.line(156, 240, 202, 52, "#5a4636", sw=5.0)
            L.line(154.7, 240, 200.7, 52, "#a88864", sw=1.8, opacity=0.9)
            L.poly([(192, 58), (210, 54), (206, 40), (198, 16), (194, 40)], fill="#dee9f6", stroke=OL, sw=2.4)
            L.poly([(194, 56), (200, 54), (199, 22), (196, 40)], fill="#ffffff", opacity=0.85)
            L.poly([(204, 52), (210, 54), (206, 40), (198, 16)], fill="#8ea2bc", opacity=0.7)
            L.rect(187, 54, 22, 7, fill=gold, stroke=OL, sw=2.0, rx=2, ry=2)
            L.path("M 200 58 C 216 58 228 66 240 60 L 232 72 L 242 82 C 226 82 212 74 202 70 Z", fill=c["cloth"], stroke=OL, sw=2.2)
            L.path("M 202 61 C 214 61 224 66 234 63 L 228 70 C 218 70 210 66 203 65 Z", fill=c["cloth_l"], opacity=0.85)
        S.over(w, "weapon")
    elif kind == "bow":
        def w(L):
            d_bow = "M 162 46 C 168 48 170 54 172 62 C 192 82 202 108 196 134 C 202 160 192 190 176 208 C 174 212 172 216 170 220"
            L.path(d_bow, fill=None, stroke=OL, sw=9.0)
            L.path(d_bow, fill=None, stroke=c.get("wood", "#3e6c9a"), sw=5.2)
            L.path("M 163 48 C 194 74 203 108 196 134 C 203 160 194 188 176 206", fill=None, stroke=glow, sw=1.8, opacity=0.9)
            L.line(150, 50, 182, 218, "#dfe8f8", sw=1.5, opacity=0.9)
            for k in range(4):
                L.line(190 - k * 0.4, 124 + k * 5.5, 198, 122 + k * 5.5, OL, sw=2.2, opacity=0.85)
            L.line(193, 124, 193, 142, gold, sw=2.4)
            L.poly([(150, 50), (166, 60), (156, 66)], fill=c["cloth"], stroke=OL, sw=2.0, opacity=0.0)
        S.over(w, "weapon")
    elif kind == "longbow":
        def w(L):
            # tall yew longbow with horn nocks, leather grip and a nocked arrow
            d = "M 156 30 C 166 34 172 44 176 58 C 200 84 214 116 206 142 C 214 170 200 202 180 224 C 176 230 172 234 168 236"
            L.path(d, fill=None, stroke=OL, sw=9.4)
            L.path(d, fill=None, stroke=c.get("wood", "#6a5230"), sw=5.6)
            L.path("M 158 34 C 204 74 214 114 206 142 C 214 170 202 200 180 222", fill=None, stroke="#e0c078", sw=2.0, opacity=0.88)
            L.poly([(150, 24), (164, 28), (158, 40), (146, 34)], fill="#e8dcc0", stroke=OL, sw=2.2)
            L.poly([(162, 224), (176, 230), (170, 242), (158, 236)], fill="#e8dcc0", stroke=OL, sw=2.2)
            L.line(150, 32, 166, 236, "#eef0e8", sw=1.6, opacity=0.9)
            for k in range(5):
                L.line(195 - k * 0.6, 128 + k * 6, 209, 126 + k * 6, "#3a2a1c", sw=2.6, opacity=0.85)
            # nocked arrow pointing left
            L.line(204, 144, 120, 150, OL, sw=4.6)
            L.line(204, 144, 120, 150, "#e0cc9c", sw=2.4)
            L.poly([(114, 150), (134, 140), (130, 151), (136, 160)], fill="#c8d4e4", stroke=OL, sw=2.0)
            L.poly([(204, 142), (216, 136), (212, 144), (218, 152), (204, 148)], fill=c.get("cloth_l", "#c86a3a"), stroke=OL, sw=1.8)
        S.over(w, "weapon")
    elif kind == "frost_staff":
        def w(L):
            sx = 198
            L.line(sx, 242, sx, 66, OL, sw=8.0)
            L.line(sx, 242, sx, 66, c.get("wood", "#7a9cbc"), sw=5.0)
            L.line(sx - 1.3, 242, sx - 1.3, 66, "#e0f4ff", sw=1.8, opacity=0.9)
            for yy in (100, 132, 164, 196):
                L.line(sx - 5, yy, sx + 5, yy - 3, c.get("gold", "#c8d8ec"), sw=4.0)
            # crystal cluster head
            ice_shard_s(L, sx, 70, 16, 46, glow, lighten(glow, 0.7), c.get("armor_d", "#3e6e9c"), lean=2, sw=2.0)
            ice_shard_s(L, sx - 12, 72, 12, 32, glow, lighten(glow, 0.7), c.get("armor_d", "#3e6e9c"), lean=-8, sw=2.0)
            ice_shard_s(L, sx + 12, 72, 12, 34, glow, lighten(glow, 0.7), c.get("armor_d", "#3e6e9c"), lean=9, sw=2.0)
            L.path(f"M {sx - 16} 72 C {sx - 8} 80 {sx - 4} 80 {sx} 74 C {sx + 4} 80 {sx + 8} 80 {sx + 16} 72 L {sx + 12} 84 C {sx + 4} 88 {sx - 4} 88 {sx - 12} 84 Z", fill=c.get("gold", "#c8d8ec"), stroke=OL, sw=2.2)
            snow_flake(L, sx, 50, 7.0, color="#f0fbff", opacity=0.95, sw=1.8)
        S.over(w, "weapon")
        S.glow_under(lambda L: L.ellipse(198, 44, 18, 24, fill=glow, opacity=0.55), "frost_glow", 7)
    elif kind in ("staff_orb", "staff_flame", "staff_moon"):
        def w(L):
            sx = 198
            L.line(sx, 242, sx, 62, OL, sw=8.0)
            L.line(sx, 242, sx, 62, c.get("wood", "#4a3a6a"), sw=5.0)
            L.line(sx - 1.3, 242, sx - 1.3, 62, lighten(c.get("wood", "#4a3a6a"), 0.35), sw=1.8, opacity=0.9)
            for yy in (96, 128, 160):
                L.line(sx - 5, yy, sx + 5, yy - 3, gold, sw=4.0)
            if kind == "staff_orb":
                oell(L, sx, 48, 14, 14, glow, OL, 2.4)
                L.circle(sx - 4, 44, 5.5, fill="#ffffff", opacity=0.85)
                L.circle(sx + 4, 52, 3.2, fill=lighten(glow, 0.4), opacity=0.8)
                for k in range(3):
                    a = k * math.tau / 3 + 0.4
                    L.poly([(sx + math.cos(a) * 16, 48 + math.sin(a) * 16), (sx + math.cos(a + 2.0) * 24, 48 + math.sin(a + 2.0) * 24), (sx + math.cos(a + 0.8) * 18, 48 + math.sin(a + 0.8) * 18)], fill=gold, stroke=OL, sw=1.8)
            elif kind == "staff_flame":
                L.path(f"M {sx} 20 C {sx - 14} 38 {sx - 16} 56 {sx} 68 C {sx + 16} 56 {sx + 14} 38 {sx} 20 Z", fill=glow, stroke=OL, sw=2.2)
                L.path(f"M {sx + 1} 34 C {sx - 7} 44 {sx - 7} 54 {sx + 1} 62 C {sx + 9} 54 {sx + 9} 44 {sx + 1} 34 Z", fill=lighten(glow, 0.45))
                L.path(f"M {sx + 1} 46 C {sx - 3} 51 {sx - 3} 56 {sx + 1} 60 C {sx + 5} 56 {sx + 5} 51 {sx + 1} 46 Z", fill="#ffffff")
                L.path(f"M {sx} 68 C {sx - 12} 68 {sx - 16} 78 {sx - 8} 82 C {sx - 10} 74 {sx - 4} 70 {sx} 68 Z", fill=c.get("wood", "#6a5a3a"), stroke=OL, sw=2.0)
            else:
                moon_crescent(L, sx, 50, 20, rot=-90, fill=gold_l, stroke=OL, sw=2.4)
                oell(L, sx, 52, 8.0, 8.0, glow, OL, 2.0)
                L.circle(sx - 2, 50, 3.6, fill="#ffffff", opacity=0.85)
        S.over(w, "weapon")
        if kind == "staff_orb":
            S.glow_under(lambda L: L.circle(198, 48, 14, fill=glow, opacity=0.5), "orb_glow", 7)
        elif kind == "staff_flame":
            S.glow_under(lambda L: L.ellipse(198, 46, 14, 22, fill=glow, opacity=0.55), "flame_glow", 7)
        elif kind == "staff_moon":
            S.glow_under(lambda L: L.circle(198, 50, 15, fill=glow, opacity=0.5), "moon_glow", 7)
    elif kind == "lantern_spear":
        def w(L):
            sx = 200
            # wooden shaft
            L.line(sx, 242, sx, 64, OL, sw=8.4)
            L.line(sx, 242, sx, 64, "#5a4636", sw=5.4)
            L.line(sx - 1.4, 242, sx - 1.4, 64, "#c0a074", sw=1.8, opacity=0.9)
            # steel spear blade
            L.poly([(sx - 10, 66), (sx + 10, 66), (sx + 7, 48), (sx, 18), (sx - 7, 48)], fill="#dee9f6", stroke=OL, sw=2.6)
            L.poly([(sx - 8, 64), (sx - 1, 64), (sx, 22), (sx - 5, 48)], fill="#ffffff", opacity=0.88)
            L.poly([(sx + 2, 64), (sx + 8, 64), (sx + 5, 48), (sx, 22)], fill="#8ea2bc", opacity=0.72)
            L.line(sx, 26, sx, 62, "#ffffff", sw=1.6, opacity=0.85)
            # gold collar & shaft bands
            L.rect(sx - 12, 64, 24, 8, fill=gold, stroke=OL, sw=2.2, rx=2, ry=2)
            L.rect(sx - 10, 65.5, 12, 2.6, fill=gold_l, opacity=0.9)
            for yy in (150, 196):
                L.line(sx - 5.6, yy, sx + 5.6, yy - 3, gold, sw=4.4)
            # bracket arm arching left from the shaft
            L.path(f"M {sx} 82 C {sx - 8} 74 {sx - 18} 74 {sx - 30} 78", fill=None, stroke=OL, sw=6.0)
            L.path(f"M {sx} 82 C {sx - 8} 74 {sx - 18} 74 {sx - 30} 78", fill=None, stroke=gold, sw=3.2)
            L.path(f"M {sx - 2} 92 C {sx - 10} 98 {sx - 20} 94 {sx - 28} 84", fill=None, stroke=gold, sw=2.2, opacity=0.9)
            # hanging lantern
            lx = sx - 34
            L.line(lx, 78, lx, 88, OL, sw=3.4)
            L.line(lx, 78, lx, 88, gold, sw=1.6)
            L.poly([(lx - 10, 90), (lx, 84), (lx + 10, 90), (lx + 7, 95), (lx - 7, 95)], fill=gold, stroke=OL, sw=2.2)
            L.circle(lx, 82, 3.4, fill=gold, stroke=OL, sw=1.8)
            opath(L, f"M {lx - 7} 95 L {lx - 11} 104 L {lx - 10} 116 L {lx} 123 L {lx + 10} 116 L {lx + 11} 104 L {lx + 7} 95 Z", "#ffe49a", OL, 2.2)
            L.path(f"M {lx - 6} 96 L {lx - 9.4} 104 L {lx - 8.4} 115 L {lx - 1} 121 L {lx - 2} 97 Z", fill="#fff6d0", opacity=0.95)
            L.path(f"M {lx} 101 C {lx - 4.4} 106 {lx - 4} 112 {lx} 117 C {lx + 4} 112 {lx + 4.4} 106 {lx} 101 Z", fill="#ffb03a")
            L.path(f"M {lx} 106 C {lx - 2.2} 109 {lx - 2} 113 {lx} 115.5 C {lx + 2} 113 {lx + 2.2} 109 {lx} 106 Z", fill="#ffffff", opacity=0.95)
            for dx in (-10.6, 10.6):
                L.line(lx + dx * 0.66, 96, lx + dx, 115, OL, sw=2.4)
                L.line(lx + dx * 0.66, 96, lx + dx, 115, gold, sw=1.2)
            L.poly([(lx - 8, 117), (lx + 8, 117), (lx + 4, 124), (lx - 4, 124)], fill=gold, stroke=OL, sw=2.0)
            L.poly([(lx, 124), (lx + 2.8, 131), (lx - 2.8, 131)], fill=gold, stroke=OL, sw=1.8)
            L.circle(lx, 108, 6.0, fill="#fff8dc", opacity=0.85)
        S.over(w, "weapon")
        S.glow_under(lambda L: L.ellipse(168, 110, 26, 28, fill=glow, opacity=0.55), "lantern_glow", 8)
    elif kind == "axe":
        def w(L):
            L.line(160, 240, 198, 58, OL, sw=8.4)
            L.line(160, 240, 198, 58, "#5a4636", sw=5.4)
            L.line(157.8, 240, 195.8, 58, "#a88864", sw=1.8, opacity=0.9)
            # single big crescent axe head near the top-left of the shaft
            L.path("M 190 74 C 170 52 168 30 186 14 C 190 32 198 48 204 62 C 204 74 198 86 190 94 Z", fill="#b6c2d2", stroke=OL, sw=2.6)
            L.path("M 190 72 C 176 54 176 36 186 22 C 190 40 196 54 200 64 Z", fill="#eef4fb", opacity=0.9)
            L.path("M 186 14 C 190 32 198 48 204 62 C 206 50 210 36 214 28 C 206 44 198 48 186 14 Z", fill="#7e8ea6", opacity=0.0)
            L.path("M 186 14 C 194 22 202 24 212 20 C 208 34 202 42 204 62", fill=None, stroke="#eef4fb", sw=2.6, opacity=0.85)
            L.rect(193, 56, 12, 26, fill=c.get("cloth", "#7a3a24"), stroke=OL, sw=2.0, rx=2, ry=2)
            L.circle(199, 60, 4.4, fill=gold, stroke=OL, sw=1.8)
        S.over(w, "weapon")
    elif kind == "hammer":
        def w(L):
            L.line(160, 240, 196, 70, OL, sw=8.4)
            L.line(160, 240, 196, 70, "#5a4636", sw=5.4)
            L.line(157.8, 240, 193.8, 70, "#a88864", sw=1.8, opacity=0.9)
            head = [(168, 48), (222, 40), (228, 66), (174, 74)]
            L.poly(head, fill="#c6d2e0", stroke=OL, sw=2.8)
            L.poly([(170, 50), (220, 43), (222, 52), (172, 59)], fill="#f4f8fc", opacity=0.9)
            L.poly([(174, 64), (224, 57), (228, 66), (174, 74)], fill="#7e8ea6", opacity=0.8)
            L.poly([(190, 45), (200, 43), (204, 72), (194, 73)], fill=gold, stroke=OL, sw=1.8)
            L.circle(197, 58, 4.4, fill=c.get("glow", "#ffd27a"), stroke=OL, sw=1.6)
        S.over(w, "weapon")
    elif kind == "spear":
        def w(L):
            p0, p1 = (154, 230), (204, 44)
            L.line(p0[0], p0[1], p1[0], p1[1], OL, sw=8.0)
            L.line(p0[0], p0[1], p1[0], p1[1], "#3e5e92", sw=5.0)
            L.line(p0[0] - 1.2, p0[1], p1[0] - 1.2, p1[1], "#8fb8e4", sw=1.8, opacity=0.9)
            ux, uy, px, py = 0.263, -0.965, 0.965, 0.263
            bx, by = 200, 58
            P = lambda a, b: (bx + px * a + ux * b, by + py * a + uy * b)
            blade = [P(-12, -8), P(12, -8), P(13, 4), P(0, 46), P(-13, 4)]
            opoly(L, blade, glow, OL, 2.4)
            L.poly([P(-10, -6), P(-1, -6), P(0, 42), P(-11, 4)], fill=lighten(glow, 0.6), opacity=0.9)
            L.poly([P(2, -6), P(11, -6), P(12, 4), P(0, 42)], fill=c.get("armor_d", "#3f7aac"), opacity=0.7)
            L.line(*P(0, -4), *P(0, 40), "#ffffff", sw=1.8, opacity=0.9)
            opoly(L, [P(-12, -6), P(-24, -14), P(-12, -18), P(-8, -6)], lighten(glow, 0.2), OL, 2.0)
            opoly(L, [P(12, -6), P(24, -14), P(12, -18), P(8, -6)], glow, OL, 2.0)
            opoly(L, [P(-8, -14), P(8, -14), P(8, -6), P(-8, -6)], gold_l, OL, 2.0)
        S.over(w, "weapon")
    elif kind == "tome":
        def w(L):
            tx, ty = 196, 148
            L.path(f"M {tx - 34} {ty - 10} L {tx - 2} {ty - 18} L {tx + 30} {ty - 8} L {tx + 24} {ty + 26} L {tx - 4} {ty + 16} L {tx - 28} {ty + 28} Z", fill=c["cloth_d"], stroke=OL, sw=2.4)
            L.path(f"M {tx - 31} {ty - 10} C {tx - 20} {ty - 16} {tx - 10} {ty - 18} {tx - 2} {ty - 18} L {tx - 4} {ty + 14} C {tx - 12} {ty + 14} {tx - 22} {ty + 18} {tx - 28} {ty + 26} Z", fill=lighten(glow, 0.45), stroke=OL, sw=2.0)
            L.path(f"M {tx - 2} {ty - 18} C {tx + 10} {ty - 16} {tx + 20} {ty - 14} {tx + 28} {ty - 8} L {tx + 24} {ty + 24} C {tx + 14} {ty + 18} {tx + 4} {ty + 16} {tx - 4} {ty + 14} Z", fill=lighten(glow, 0.65), stroke=OL, sw=2.0)
            L.line(tx - 2, ty - 18, tx - 4, ty + 14, OL, sw=2.6)
            for k in range(3):
                L.line(tx - 22 + k * 2, ty - 4 + k * 6, tx - 10, ty - 6 + k * 6, c["cloth_d"] if False else "#4a3a7a", sw=1.8, opacity=0.75)
                L.line(tx + 6, ty - 8 + k * 6, tx + 18 - k * 2, ty - 4 + k * 6, "#4a3a7a", sw=1.8, opacity=0.75)
            star4(L, tx + 2, ty - 30, 4.4, fill=lighten(glow, 0.5))
            star4(L, tx - 16, ty - 26, 3.2, fill=lighten(glow, 0.5))
        S.over(w, "weapon")
        S.glow_under(lambda L: L.ellipse(196, 146, 34, 34, fill=glow, opacity=0.45), "tome_glow", 8)


def draw_offhand(S, kind, c, emblem="star"):
    """Offhand item (drawn before the torso so it sits behind the left arm/pauldron)."""
    gold, gold_l = c.get("gold", "#d8b050"), c.get("gold_l", "#f6e090")
    if kind == "shield":
        def sh(L):
            oell(L, 76, 160, 30, 32, c["armor"], OL, 2.8)
            L.ellipse(72, 156, 22, 24, fill=c["armor_l"], opacity=0.85)
            L.ellipse(76, 160, 18, 20, fill=c["cloth"], stroke=gold, sw=2.6)
            _emblem_small(L, emblem, 76, 160, 11, gold_l, gold)
            L.path("M 50 152 C 54 140 64 132 76 130", fill=None, stroke="#ffffff", sw=2.4, opacity=0.75)
        S.over(sh, "shield")
    elif kind == "quiver":
        def q(L):
            for (x0, y0, x1, y1) in [(82, 114, 62, 70), (90, 108, 82, 62), (98, 108, 104, 66)]:
                L.line(x0, y0, x1, y1, OL, sw=4.2)
                L.line(x0, y0, x1, y1, "#c9b58c", sw=2.2)
                L.poly([(x1 - 7, y1 + 8), (x1, y1 - 4), (x1 + 7, y1 + 8), (x1, y1 + 14)], fill=c["cloth_l"] if (x0 % 2) else c["cloth"], stroke=OL, sw=1.8)
            opoly(L, [(74, 116), (94, 108), (106, 152), (86, 160)], c.get("leather", "#5a3e2c"), OL, 2.4)
            L.line(74, 122, 94, 113, gold, sw=2.6, opacity=0.9)
        S.over(q, "quiver")
    elif kind == "tower_shield":
        def sh(L):
            pts = [(36, 150), (44, 126), (70, 116), (96, 116), (114, 128), (116, 168), (100, 202), (68, 222), (40, 196)]
            L.poly(pts, fill=c["armor"], stroke=OL, sw=2.8)
            L.poly([(44, 150), (50, 130), (70, 121), (88, 121), (76, 140), (62, 170), (56, 196), (44, 184)], fill=c["armor_l"], opacity=0.85)
            L.path("M 40 152 C 44 132 56 122 70 119 L 94 119 C 106 128 112 142 112 158", fill=None, stroke=gold, sw=3.6, opacity=0.95)
            L.ellipse(76, 160, 22, 30, fill=c["cloth"], stroke=gold, sw=2.6)
            _emblem_small(L, emblem, 76, 160, 12, gold_l, gold)
            L.line(76, 120, 76, 216, OL, sw=2.0, opacity=0.35)
            L.line(40, 172, 114, 172, OL, sw=2.0, opacity=0.3)
            for (rx, ry) in [(48, 136), (104, 136), (52, 190), (98, 192)]:
                L.circle(rx, ry, 3.2, fill=gold_l, stroke=OL, sw=1.4)
        S.over(sh, "shield")
    elif kind == "hatchet":
        def h(L):
            # offhand hatchet held low on the left
            L.line(50, 214, 66, 150, OL, sw=6.6)
            L.line(50, 214, 66, 150, "#5a4636", sw=3.8)
            L.line(48.4, 214, 64.4, 150, "#a88864", sw=1.4, opacity=0.85)
            L.poly([(62, 148), (40, 138), (34, 158), (48, 176), (64, 170)], fill="#aab6c6", stroke=OL, sw=2.6)
            L.poly([(60, 150), (42, 142), (38, 156), (50, 168), (60, 164)], fill="#e4ecf5", opacity=0.88)
            L.poly([(34, 158), (42, 162), (38, 168)], fill="#3a4250")
            L.rect(60, 152, 10, 14, fill="#6a1f1c", stroke=OL, sw=2.0, rx=2, ry=2)
        S.over(h, "hatchet")


def chibi_face(S, c, eye_y=87, eye_r=7.6, mouth="#9a5468", kind="smile", blush="#f09aa8", nose=True, tilt=None, sharp=None):
    skin, sh, hi = c["skin"], c["skin_sh"], c["skin_hi"]
    ol = c.get("lash", "#1e2a48")
    iris = c.get("eyes", ("#3f7fb0", "#a8dcff", "#1e3e62"))
    tilt = c.get("tilt", 1.6) if tilt is None else tilt
    sharp = c.get("sharp", 1.0) if sharp is None else sharp
    def body(L):
        L.rect(121, 98, 14, 12, fill=sh, stroke=OL, sw=2.0)
        opath(L, "M 128 50 C 103 50 92 68 92 86 C 92 100 104 113 128 117 C 152 113 164 100 164 86 C 164 68 153 50 128 50 Z", skin, OL, 2.6)
        L.path("M 156 72 C 162 82 162 96 152 106 C 146 112 138 115 128 116 C 142 108 152 98 154 82 Z", fill=sh, opacity=0.8)
        L.path("M 96 82 C 104 76 114 74 128 74 C 142 74 152 76 160 82 L 160 70 L 96 70 Z", fill=sh, opacity=0.55)
        L.ellipse(103, 97, 7, 3.6, fill=blush, opacity=0.5)
        L.ellipse(153, 97, 7, 3.6, fill=blush, opacity=0.5)
        draw_eye(L, 113, eye_y, -1, iris[0], iris[1], iris[2], lash=ol, ew=11.5, eh=9.0 if c.get("big_eyes", True) else 8.0, tilt=tilt, sharp=sharp, pupil=c.get("pupil", "#152030"), iris_r=eye_r)
        draw_eye(L, 143, eye_y, 1, iris[0], iris[1], iris[2], lash=ol, ew=11.5, eh=9.0 if c.get("big_eyes", True) else 8.0, tilt=tilt, sharp=sharp, pupil=c.get("pupil", "#152030"), iris_r=eye_r)
        bc = c.get("brow", c.get("hair", ("#000",) * 3)[2])
        L.path(f"M 103 {75 if c.get('big_eyes', True) else 77} Q 112 71 122 75", fill=None, stroke=bc, sw=2.2, opacity=0.9)
        L.path(f"M 134 75 Q 144 71 153 75", fill=None, stroke=bc, sw=2.2, opacity=0.9)
        if nose and c.get("nose", True):
            L.line(128, 95, 127, 97.5, "#b48698", sw=1.4, opacity=0.8)
        if kind == "smile":
            L.path(f"M 122 104 Q 128 107.5 135 104", fill=None, stroke=mouth, sw=2.0)
        elif kind == "grin":
            L.path(f"M 119 102 Q 128 109 139 102", fill=None, stroke=mouth, sw=2.2)
            L.path(f"M 122 103 Q 128 107 134 103", fill=None, stroke="#ffffff", sw=1.8, opacity=0.9)
        elif kind == "stern":
            L.path(f"M 121 105 Q 128 103 135 105", fill=None, stroke=mouth, sw=2.2)
        elif kind == "frown":
            L.path(f"M 120 106 Q 128 101 136 106", fill=None, stroke=mouth, sw=2.2)
    S.over(body, "face")


def hair_cap(S, c, style="short", fringe=True):
    hb, hl, hh, hd = c["hair"]
    def body(L):
        opath(L, "M 88 88 C 84 62 100 42 128 42 C 156 42 172 62 168 88 C 162 76 152 68 140 66 C 130 72 114 74 104 68 C 98 72 92 80 88 88 Z", hb, OL, 2.6)
        L.path("M 100 58 C 112 48 130 45 146 50", fill=None, stroke=hh, sw=4.6, opacity=0.95)
        L.path("M 108 64 C 118 58 130 56 140 58", fill=None, stroke=hl, sw=2.6, opacity=0.9)
        if fringe:
            opath(L, "M 96 70 C 104 62 116 58 128 58 C 118 68 110 80 108 92 C 104 82 100 76 96 70 Z", hb, OL, 2.2)
            L.poly([(100, 70), (108, 64), (112, 70), (106, 84)], fill=hl, opacity=0.9)
            opath(L, "M 128 56 C 140 58 152 64 160 72 C 154 78 150 86 148 94 C 144 80 136 68 124 62 Z", hb, OL, 2.2)
            L.poly([(134, 62), (146, 68), (150, 74), (144, 82), (138, 70)], fill=hl, opacity=0.85)
            opath(L, "M 114 58 C 124 60 134 68 136 82 C 128 74 120 68 112 66 Z", hb, OL, 2.0)
        # side locks
        opath(L, "M 92 76 C 84 92 82 110 88 130 C 92 116 94 104 98 94 C 98 86 96 80 92 76 Z", hb, OL, 2.2)
        L.poly([(90, 82), (92, 100), (88, 124), (86, 100)], fill=hl, opacity=0.9)
        opath(L, "M 164 76 C 172 92 174 110 168 130 C 164 116 162 104 158 94 C 158 86 160 80 164 76 Z", hb, OL, 2.2)
    S.over(body, "hair")


def hair_long_back(S, c, style="long"):
    """Long hair mass drawn BEHIND the face (before the hood/head)."""
    hb, hl, hh, hd = c["hair"]
    def body(L):
        opath(L, "M 94 82 C 82 104 78 140 84 176 C 90 168 94 174 100 182 C 104 166 108 152 112 140 L 144 140 C 148 152 152 166 156 182 C 162 174 166 168 172 176 C 178 140 174 104 162 82 Z", hb, OL, 2.6)
        L.path("M 92 96 C 86 122 84 148 88 168 C 92 148 94 122 102 100 Z", fill=hl, opacity=0.9)
        L.path("M 164 96 C 170 122 172 148 168 168 C 164 148 162 122 154 100 Z", fill=hd, opacity=0.75)
    S.over(body, "hair_long_back")


def helm_plume(S, c, plume_cols, crest_side=-1, face_open=True, eyes_glow=None):
    pc, pl, pd = plume_cols
    st, stl, std = c["armor"], c["armor_l"], c["armor_d"]
    gold = c.get("gold", "#d8b050")
    def body(L):
        if face_open:
            # open-face helm: dome + cheek guards + crest + plume
            if crest_side < 0:
                L.path("M 118 56 C 104 34 78 26 52 34 C 38 38 28 48 22 62 C 40 50 60 46 78 50 C 64 58 54 70 48 84 C 68 68 92 58 116 58 Z", fill=pc, stroke=OL, sw=2.4)
                L.path("M 112 52 C 98 36 76 30 54 36 C 42 40 34 48 28 58 C 44 48 62 44 80 48 Z", fill=pl, opacity=0.9)
            else:
                L.path("M 138 56 C 152 34 178 26 204 34 C 218 38 228 48 234 62 C 216 50 196 46 178 50 C 192 58 202 70 208 84 C 188 68 164 58 140 58 Z", fill=pc, stroke=OL, sw=2.4)
                L.path("M 144 52 C 158 36 180 30 202 36 C 214 40 222 48 228 58 C 212 48 194 44 176 48 Z", fill=pl, opacity=0.9)
            L.path("M 88 84 C 86 60 102 44 128 44 C 154 44 170 60 168 84 C 160 74 148 68 134 66 C 120 68 104 74 96 86 Z", fill=st, stroke=OL, sw=2.6)
            L.path("M 90 82 C 90 62 104 48 126 46 C 108 54 98 66 96 86 Z", fill=stl, opacity=0.95)
            L.path("M 94 80 C 104 68 114 64 128 62 C 142 64 152 68 162 80", fill=None, stroke=gold, sw=4.2, opacity=0.95)
            L.poly([(128, 58), (137, 72), (128, 84), (119, 72)], fill=stl, stroke=OL, sw=2.0)
            L.circle(128, 72, 3.6, fill=plume_cols[0])
            L.path("M 96 82 C 88 92 86 104 90 112 L 99 108 C 96 100 96 90 100 84 Z", fill=st, stroke=OL, sw=2.2)
            L.path("M 160 82 C 168 92 170 104 166 112 L 157 108 C 160 100 160 90 156 84 Z", fill=std, stroke=OL, sw=2.2)
        else:
            # closed helm covering face
            L.path("M 92 90 C 88 60 104 42 128 42 C 152 42 168 60 164 90 C 164 106 152 116 128 118 C 104 116 92 106 92 90 Z", fill=st, stroke=OL, sw=2.6)
            L.path("M 94 88 C 94 62 106 46 126 44 C 110 54 100 68 98 90 Z", fill=stl, opacity=0.92)
            L.path("M 96 78 C 110 68 146 68 160 78 L 158 90 C 144 82 112 82 98 90 Z", fill="#101826")
            L.path("M 122 84 L 134 84 L 138 104 L 128 112 L 118 104 Z", fill=std, stroke=OL, sw=2.0)
            L.path("M 100 106 C 112 116 144 116 156 106", fill=None, stroke=gold, sw=3.2, opacity=0.9)
    S.over(body, "helm")


def crown_band(S, c, col, col_l, points=5, gem=None):
    gold, gold_l = c.get("gold", "#d8b050"), c.get("gold_l", "#f6e090")
    def body(L):
        L.path("M 90 76 L 98 44 L 110 64 L 128 34 L 146 64 L 158 44 L 166 76 Z", fill=col, stroke=OL, sw=2.4)
        L.path("M 92 72 L 99 48 L 110 66 L 128 40", fill=None, stroke=col_l, sw=2.6, opacity=0.9)
        L.rect(88, 70, 80, 10, fill=col, stroke=OL, sw=2.4, rx=3, ry=3)
        L.rect(90, 72, 76, 2.6, fill=col_l, opacity=0.85)
        for (gx, gy, rr, gc) in [(128, 75, 4.6, gem or gold_l), (104, 75, 3.2, gem or "#3a78d0"), (152, 75, 3.2, gem or "#3a78d0")]:
            L.poly([(gx, gy - rr * 1.3), (gx + rr, gy), (gx, gy + rr * 1.3), (gx - rr, gy)], fill=gc, stroke=OL, sw=1.6)
    S.over(body, "crown")


def helm_horned(S, c, horn_cols=("#e8dcc0", "#fff6e0", "#a89070")):
    st, stl, std = c["armor"], c["armor_l"], c["armor_d"]
    hc, hl, hd = horn_cols
    gold = c.get("gold", "#d8b050")
    def body(L):
        for s in (-1, 1):
            bx, by = 128 + s * 34, 62
            L.path(f"M {bx:.0f} {by - 6} C {bx + s * 12:.0f} {by - 20} {bx + s * 24:.0f} {by - 34} {bx + s * 20:.0f} {by - 54} "
                   f"C {bx + s * 34:.0f} {by - 36} {bx + s * 32:.0f} {by - 12} {bx + s * 12:.0f} {by + 12} Z", fill=hc, stroke=OL, sw=2.4)
            L.path(f"M {bx + s * 4:.0f} {by - 6} C {bx + s * 14:.0f} {by - 20} {bx + s * 22:.0f} {by - 34} {bx + s * 20:.0f} {by - 48}", fill=None, stroke=hl, sw=2.4, opacity=0.85)
        L.path("M 88 84 C 86 58 104 42 128 42 C 152 42 170 58 168 84 C 160 74 146 66 128 64 C 110 66 96 74 88 84 Z", fill=st, stroke=OL, sw=2.6)
        L.path("M 90 80 C 90 58 106 46 128 44 C 110 52 98 64 96 84 Z", fill=stl, opacity=0.95)
        L.path("M 90 82 C 104 70 116 66 128 66 C 140 66 152 70 166 82", fill=None, stroke=gold, sw=4.2, opacity=0.95)
        L.poly([(128, 62), (138, 78), (128, 92), (118, 78)], fill=stl, stroke=OL, sw=2.0)
        L.path("M 96 84 C 90 96 90 108 94 116 L 102 112 C 100 102 100 92 104 86 Z", fill=st, stroke=OL, sw=2.2)
        L.path("M 160 84 C 166 96 166 108 162 116 L 154 112 C 156 102 156 92 152 86 Z", fill=std, stroke=OL, sw=2.2)
    S.over(body, "helm")


def hood_outer(S, hood_cols, peak=True, trim=None):
    """Hood silhouette drawn BEFORE the face/hair so the face window stays uncovered."""
    hd, hdl, hdh = hood_cols
    def body(L):
        if peak:
            d = ("M 78 134 C 72 94 82 50 116 28 C 130 18 148 22 160 36 C 180 58 184 96 178 134 "
                 "C 166 120 154 110 142 106 L 114 106 C 102 110 90 120 78 134 Z")
            hl = "M 82 124 C 77 92 86 52 118 32 C 104 58 94 90 94 114 C 89 117 85 120 82 124 Z"
        else:
            d = ("M 80 132 C 74 96 82 52 104 36 C 118 26 138 26 152 36 C 174 52 182 96 176 132 "
                 "C 166 118 154 110 142 106 L 114 106 C 102 110 90 118 80 132 Z")
            hl = "M 84 122 C 79 92 86 54 108 38 C 98 62 92 90 94 113 C 90 116 86 119 84 122 Z"
        opath(L, d, hd, OL, 2.6)
        L.path(hl, fill=hdl, opacity=0.88)
    S.over(body, "hood")


def hood_rim(S, hood_cols, peak=True, trim=None):
    """Upper hood cowl fold & trimmed face-opening arch drawn cleanly over scalp/hair top."""
    hd, hdl, hdh = hood_cols
    def body(L):
        # Solid upper hood cowl bridging from outer hood arch down to the forehead opening
        # so the scalp dome sits cleanly inside the hood and bangs/face peek out underneath.
        if peak:
            cowl = ("M 78 126 C 72 90 82 48 116 28 C 130 18 148 22 160 36 C 180 58 184 92 178 126 "
                    "L 170 122 C 173 88 160 58 128 50 C 96 58 83 88 86 122 Z")
            cowl_hl = "M 82 118 C 78 88 87 52 118 32 C 106 48 96 72 90 104 Z"
            pin_y = 30
        else:
            cowl = ("M 80 124 C 74 92 82 52 104 36 C 118 26 138 26 152 36 C 174 52 182 92 176 124 "
                    "L 168 120 C 171 88 158 58 128 50 C 98 58 85 88 88 120 Z")
            cowl_hl = "M 84 116 C 80 88 87 54 108 38 C 99 54 92 76 90 104 Z"
            pin_y = 33
        opath(L, cowl, hd, OL, 2.4)
        L.path(cowl_hl, fill=hdl, opacity=0.82)
        # Clean trimmed opening rim framing the face/bangs without slicing across the hair
        L.path("M 86 122 C 83 88 96 58 128 50 C 160 58 173 88 170 122", fill=None, stroke=trim or hdh, sw=3.0, opacity=0.92)
        L.path("M 88 120 C 85 89 98 60 128 52", fill=None, stroke=lighten(trim or hdh, 0.3), sw=1.4, opacity=0.75)
        L.circle(128, pin_y, 4.6, fill=trim or hdh, stroke=OL, sw=1.8)
    S.over(body, "hood_rim")


def add_aura_particles(S, colors, glow=None, n=16, seed=1):
    rnd = random.Random(seed)
    def body(L):
        for _ in range(n):
            x = rnd.choice([rnd.uniform(22, 86), rnd.uniform(170, 234)])
            y = rnd.uniform(26, 232)
            r = rnd.uniform(1.0, 2.6)
            c = rnd.choice(colors)
            L.circle(x, y, r * 2.4, fill=c, opacity=0.18)
            L.circle(x, y, r, fill=c, opacity=rnd.uniform(0.45, 0.9))
        for (x, y, r) in [(40, 44, 5), (218, 70, 4.5), (222, 186, 4), (34, 190, 4)]:
            star4(L, x, y, r, fill=colors[0], opacity=0.8)
    S.over(body, "sparkles", blur=0.4)


# ============================================================================
# individual class sprites
# ============================================================================
def _norm_cfg(c):
    """Expand tuple palettes (armor=(b,l,h,d), cloth=(b,l,d)) into the keys used by the drawing helpers."""
    c = dict(c)
    a = c.get("armor")
    if isinstance(a, (tuple, list)):
        c["armor"], c["armor_l"], c["armor_h"], c["armor_d"] = a[0], a[1], a[2], a[3]
    cl = c.get("cloth")
    if isinstance(cl, (tuple, list)):
        c["cloth"], c["cloth_l"], c["cloth_d"] = cl[0], cl[1], cl[2]
    return c


def humanoid_unit(name, c, weapon="sword", offhand=None, emblem="star", helm="hair", face_kind="smile", cape_side=-1, short=False,
                  particles=None, extra_back=None, extra_front=None, eye_kw=None, hood=None, hood_peak=True, hood_trim=None,
                  hood_hair=True, hood_style="long", post=None, pre_head=None):
    c = _norm_cfg(c)
    S = SpriteCanvas(name)
    def _aura_extra(L):
        if "staff" in weapon or weapon in ("spear", "greatsword"):
            L.circle(198, 50, 14, fill=c.get("glow", "#9fd8ff"), opacity=0.45)
        elif weapon == "lantern_spear":
            L.ellipse(170, 110, 28, 30, fill=c.get("glow", "#ffb44a"), opacity=0.5)
    glow_aura(S, c.get("aura", "#5a8ad0"), opacity=c.get("aura_op", 0.09), extra=_aura_extra)
    if extra_back:
        extra_back(S)
    elif c.get("cape"):
        cape_trail(S, c["cape"], side=-1)
    if offhand:
        draw_offhand(S, offhand, c, emblem=emblem)
    if (hood and hood_hair and hood_style == "long") or (helm == "hair" and c.get("hair_style") == "long"):
        hair_long_back(S, c, style=hood_style)
    legs_boots(S, c)
    torso_tabard(S, c, emblem=emblem, fur=c.get("fur_bool", False))
    arm_left(S, c)
    draw_weapon(S, weapon, c)
    arm_right(S, c)
    if pre_head:
        pre_head(S)
    if hood:
        hood_outer(S, hood, peak=hood_peak, trim=hood_trim)
    chibi_face(S, c, **(eye_kw or {}))
    if c.get("face_extra"):
        c["face_extra"](S)
    if hood:
        if hood_hair:
            hair_cap(S, c, style=hood_style, fringe=True)
        hood_rim(S, hood, peak=hood_peak, trim=hood_trim)
    elif helm == "hair":
        hair_cap(S, c, style=c.get("hair_style", "short"), fringe=True)
    elif helm == "plume_blue":
        helm_plume(S, c, ("#3e7ed0", "#8fc0f8", "#1a4688"), crest_side=-1)
    elif helm == "plume_red":
        helm_plume(S, c, ("#c8302c", "#f0684a", "#6e141c"), crest_side=1)
    elif helm == "horned":
        helm_horned(S, c)
    elif helm == "crown_gold":
        hair_cap(S, c, style="wavy" if False else "short")
        crown_band(S, c, c["gold"], c["gold_l"], gem="#3a78c8")
    if extra_front:
        extra_front(S)
    if post:
        post(S)
    if particles:
        add_aura_particles(S, particles[0], n=particles[1] if len(particles) > 1 else 16, seed=len(name))
    return S.save()


def armor_princess(S):
    """Frost warden fur collar overlay."""
    def body(L):
        _fur_collar(L, ("#dbe6f4", "#f6fbff", "#9fb4d0"), wide=False)
    S.over(body, "fur")


def skull_face(S, c):
    """Replace the chibi face with a skull (drawn over face layer)."""
    def body(L):
        L.path("M 128 50 C 103 50 92 68 92 86 C 92 100 104 113 128 117 C 152 113 164 100 164 86 C 164 68 153 50 128 50 Z", fill=c["skin"], stroke=OL, sw=2.6)
        L.path("M 156 72 C 162 82 162 96 152 106 C 146 112 138 115 128 116 C 142 108 152 98 154 82 Z", fill=c["skin_sh"], opacity=0.8)
        for s in (-1, 1):
            L.ellipse(128 + s * 12, 88, 9.5, 9.0, fill="#1e1618")
            L.ellipse(128 + s * 12, 88, 7.5, 7.0, fill="#0e0a0c")
            L.circle(128 + s * 12, 88, 3.0, fill=c.get("eyes", ("#ff8a3a",))[0])
            L.circle(128 + s * 12, 88, 1.5, fill="#ffe6b0")
        L.poly([(128, 94), (133, 102), (123, 102)], fill="#1e1618")
        L.rect(112, 106, 32, 9, fill=c["skin"], stroke=OL, sw=2.0, rx=2, ry=2)
        for k in range(1, 6):
            L.line(112 + k * 5.2, 106, 112 + k * 5.2, 115, OL, sw=1.6, opacity=0.8)
        L.path("M 120 56 L 124 64 L 119 70", fill=None, stroke=c["skin_sh"], sw=2.2, opacity=0.8)
    S.over(body, "skull_face")


# --- presets ---------------------------------------------------------------
def class_vanguard():
    c = dict(skin="#f2c49e", skin_sh="#cf9372", skin_hi="#ffe6c8", hair=("#6a4528", "#9a6c44", "#c88a50", "#3a2414"),
             armor=("#8ea2bc", "#c8d8ec", "#eef6fd", "#4e6488"), cloth=("#2c4e8c", "#4e7cc4", "#162c54"), gold="#d8b050", gold_l="#f6e090",
             cape=("#2c4e8c", "#4e7cc4", "#162c54"), boot="#2a446e", boot_l="#4c70a4", eyes=("#3f7fb0", "#a8dcff", "#1e3e62"), aura="#5a94e0")
    return humanoid_unit("class_vanguard", c, weapon="sword", offhand="shield", emblem="sun")


def class_cavalier():
    c = dict(skin="#f2c49e", skin_sh="#d09472", skin_hi="#ffe4c6", hair=("#6a4528", "#9a6c44", "#c88a50", "#3a2414"),
             armor=("#aebcd0", "#dee9f6", "#f8fbff", "#62728c"), cloth=("#2f5aa4", "#5a8ad4", "#173766"), gold="#d8b050", gold_l="#f6e090",
             cape=("#2f5aa4", "#5a8ad4", "#173766"), boot="#2a446e", boot_l="#4c70a4", eyes=("#4a9ae0", "#b8ecff", "#1c4e8e"), aura="#7fbcff")
    return humanoid_unit("class_cavalier", c, weapon="lance", offhand="shield", emblem="wing", helm="plume_blue")


def class_archer():
    c = dict(skin="#f0c8a2", skin_sh="#cc9474", skin_hi="#ffe2c4", hair=("#7a4a2a", "#b06c3a", "#d89458", "#42240f"),
             armor=("#5c7c58", "#84a87a", "#e4f0e0", "#324c3a"), cloth=("#3a5a3a", "#5c8a56", "#1c3422"), gold="#d0a850", gold_l="#f2d98a",
             cape=("#3a5a3a", "#5c8a56", "#1c3422"), boot="#4a3524", boot_l="#7c5a3c", eyes=("#4f9a52", "#b4e070", "#1e4a2e"), aura="#6fc070",
             wood="#3e6c4a", leather="#5a3e2c")
    return humanoid_unit("class_archer", c, weapon="bow", offhand="quiver", emblem="bow", helm="none",
                         hood=("#2f5238", "#4a7a50", "#84b07c"), hood_peak=False, hood_trim="#d8c070", hood_style="long",
                         particles=(("#bff0a8", "#8fd88a", "#e8ffd8"), 12))


def class_mage():
    c = dict(skin="#f2d8cc", skin_sh="#c8a4b0", skin_hi="#fff2ea", hair=("#5a4a8c", "#8a76c4", "#b8a4ec", "#2e2454"),
             armor=("#3a3478", "#5a54a8", "#8a84d8", "#221c4c"), cloth=("#3a3478", "#5a54a8", "#221c4c"), gold="#d8c070", gold_l="#f6e498",
             cape=("#2e2a68", "#4e48a0", "#1a1640"), boot="#2a2658", boot_l="#4a4490", eyes=("#7a5ad8", "#c8b0ff", "#2e1c6a"), aura="#8a6cff",
             wood="#5a4a8c", hair_style="long")
    return humanoid_unit("class_mage", c, weapon="staff_orb", emblem="star", helm="none",
                         hood=("#3a3478", "#5a54a8", "#9a90e8"), hood_peak=True, hood_trim="#d8c070", hood_style="long",
                         particles=(("#d8c8ff", "#b09cff", "#ffffff"), 18))


def class_brigand():
    c = dict(skin="#7c9c4c", skin_sh="#587638", skin_hi="#aac672", lash="#141a0c", brow="#243416",
             hair=("#2a2420", "#4c3e34", "#120e0c", "#120e0c"), armor=("#6e4a34", "#9a6c48", "#c89868", "#3e2618"),
             cloth=("#5a3e2c", "#8a6446", "#33200f"), gold="#9a9aa0", gold_l="#d8d8e0", cape=None, boot="#3a2a1c", boot_l="#6a4a30",
             eyes=("#d8a838", "#ffe88c", "#6a4414"), aura="#e07a40", fur_bool=True, fur=("#8a7a66", "#b4a288", "#5e5244"), leather="#5a3e2c")
    c = _norm_cfg(c)
    # topknot + tusks (drawn after hair)
    def ex(S):
        def body(L):
            L.path("M 118 44 C 112 28 118 14 132 8 C 142 4 152 8 156 18 C 146 16 138 22 136 32 C 134 38 136 44 140 50 C 132 46 124 44 118 44 Z", fill="#2a2420", stroke=OL, sw=2.2)
            L.circle(130, 46, 3.4, fill="#9aa4b0")
            L.poly([(106, 100), (114, 100), (114, 90)], fill="#efe6cc", stroke=OL, sw=1.8)
            L.poly([(150, 100), (142, 100), (142, 90)], fill="#efe6cc", stroke=OL, sw=1.8)
        S.over(body, "extras")
    return humanoid_unit("class_brigand", c, weapon="axe", emblem="flame", helm="hair", face_kind="grin", extra_front=ex,
                         eye_kw=dict(blush="#6a8a3c", mouth="#2a3414"), particles=(("#ffd0a0", "#ff9a5a"), 12))


def class_knight():
    c = dict(skin="#efc09a", skin_sh="#c48c6c", skin_hi="#ffe2c2", hair=("#6a4528", "#9a6c3c", "#c08a50", "#3a2414"),
             armor=("#a4b2c6", "#dae6f4", "#f8fbff", "#586680"), cloth=("#a8282a", "#dc4a3c", "#5e1418"), gold="#d8a848", gold_l="#f8dc88",
             cape=("#463a44", "#68566a", "#221a26"), boot="#3a4252", boot_l="#66748a", eyes=("#8a5a2c", "#e8b060", "#42240e"), aura="#f07a4a")
    return humanoid_unit("class_knight", c, weapon="lance", offhand="shield", emblem="flame", helm="plume_red")


def class_paladin():
    c = dict(skin="#f4cba6", skin_sh="#d49a7a", skin_hi="#ffe8cc", hair=("#cf9f42", "#efd074", "#fff0b4", "#7e5a20"),
             armor=("#b6c4d8", "#e6effa", "#ffffff", "#66769a"), cloth=("#2c58a4", "#5488d0", "#142c5c"), gold="#d8a848", gold_l="#f8dc88",
             cape=("#e8eef8", "#ffffff", "#b8c8e0"), boot="#31466e", boot_l="#5a78a8", eyes=("#3a78c8", "#a8dcff", "#16386e"), aura="#ffe08a",
             fur_bool=True, fur=("#e8eef8", "#ffffff", "#b4c4dc"))
    return humanoid_unit("class_paladin", c, weapon="sword", offhand="shield", emblem="sun", helm="crown_gold", cape_side=1, particles=(("#fff2cc", "#ffe0a0", "#ffffff"), 18))


def class_berserker():
    c = dict(skin="#7c9846", skin_sh="#566e34", skin_hi="#a8c46e", lash="#10160a", brow="#1c1a1e",
             hair=("#201c20", "#40383e", "#0c0a0c", "#0c0a0c"), armor=("#4c5464", "#7c88a0", "#b4c0d4", "#222834"),
             cloth=("#5a2a22", "#8a4434", "#32140e"), gold="#c8a050", gold_l="#f0d088", cape=None, boot="#2e2a2c", boot_l="#585254",
             eyes=("#e09028", "#ffd870", "#6a340c"), aura="#e85a2a", fur_bool=True, fur=("#6e5e4c", "#98866c", "#463c30"))
    c = _norm_cfg(c)
    def post(S):
        helm_horned(S, c, horn_cols=("#2a282c", "#5a565c", "#121014"))
        def ex(L):
            L.poly([(94, 88), (112, 82), (112, 92), (96, 100)], fill="#b83a2a", opacity=0.85)
            L.poly([(162, 88), (144, 82), (144, 92), (160, 100)], fill="#b83a2a", opacity=0.85)
            L.poly([(106, 101), (116, 101), (115, 88)], fill="#f0e6cc", stroke=OL, sw=1.8)
            L.poly([(150, 101), (140, 101), (141, 88)], fill="#f0e6cc", stroke=OL, sw=1.8)
        S.over(ex, "war_paint")
    return humanoid_unit("class_berserker", c, weapon="axe", emblem="flame", helm="none", face_kind="grin",
                         eye_kw=dict(blush="#5a7a30", mouth="#1c240e"), particles=(("#ffd0a8", "#ff8a4a"), 14), post=post)


def class_dark_mage():
    c = dict(skin="#c8b8dc", skin_sh="#9484b8", skin_hi="#eee4fa", lash="#140c2c", brow="#3a2c64",
             hair=("#221646", "#4a38a0", "#7a62d8", "#0e0822"), armor=("#241a4e", "#3e2e84", "#5c4ab0", "#100a26"),
             cloth=("#241a4e", "#3e2e84", "#100a26"), gold="#a8a4d4", gold_l="#e4e0ff", cape=("#1a123c", "#30246c", "#0a061c"),
             boot="#1a1438", boot_l="#3a2e70", eyes=("#7a4cd8", "#e4d0ff", "#2a1458"), glow="#b478ff", aura="#7a3cd0", wood="#2a1c4a")
    c = _norm_cfg(c)
    return humanoid_unit("class_dark_mage", c, weapon="staff_orb", emblem="moon", helm="none", face_kind="smile",
                         eye_kw=dict(eye_r=6.6, tilt=2.4, sharp=1.4, mouth="#3a2456", blush="#8a6ab0"),
                         hood=("#1c1240", "#3a2a7c", "#6a54c0"), hood_peak=True, hood_trim="#a85ce0", hood_style="long",
                         particles=(("#e4c8ff", "#c07cff", "#ffffff"), 18))


def class_skeleton_warrior():
    c = dict(skin="#e0d6ba", skin_sh="#a89c80", skin_hi="#fbf5e4", lash="#181210", brow="#6a6050",
             hair=("#2a2420", "#4a3e36", "#6a5a50", "#140e0c"), armor=("#6a5c54", "#9a8a7e", "#c8b8a8", "#362e2a"),
             cloth=("#8a2a2c", "#bc4038", "#4a1418"), gold="#9a8a7e", gold_l="#d8c8b0", cape=("#8a2a2c", "#b8403a", "#4a1418"),
             boot="#3a302c", boot_l="#66564a", eyes=("#ff8a3a", "#ffe6b0", "#7a3a10"), aura="#8fe0c8", leather="#5a4a3c")
    def post(S):
        skull_face(S, c)
    return humanoid_unit("class_skeleton_warrior", c, weapon="sword", offhand="shield", emblem="flame", helm="none", face_kind="smile",
                         particles=(("#d8fff4", "#8fe8d4"), 14), post=post)


def class_goblin_shaman():
    c = dict(skin="#7ea64e", skin_sh="#56783a", skin_hi="#acd07c", lash="#10180a", brow="#2e4420",
             hair=("#6c2c30", "#9e4640", "#c86858", "#38141a"), armor=("#5a4a6a", "#8a76a0", "#b8a8cc", "#2e2440"),
             cloth=("#4a3858", "#6c5480", "#241a30"), gold="#d8c070", gold_l="#f6e498", cape=("#3a2c48", "#5a446a", "#1e1428"),
             boot="#3a2a1c", boot_l="#6a4a30", eyes=("#c8e050", "#f4ffb0", "#5c7a1c"), glow="#5cff8a", aura="#4fe87a", wood="#5a4430")
    c = _norm_cfg(c)
    def ex(S):
        def body(L):
            for s in (-1, 1):
                bx = 128 + s * 36
                L.path(f"M {bx} 80 C {bx + s * 26} 70 {bx + s * 46} 72 {bx + s * 56} 82 C {bx + s * 42} 90 {bx + s * 26} 100 {bx} 104 Z", fill="#7ea64e", stroke=OL, sw=2.4)
                L.path(f"M {bx + s * 6} 86 C {bx + s * 24} 80 {bx + s * 38} 80 {bx + s * 48} 82 C {bx + s * 34} 88 {bx + s * 20} 94 {bx + s * 6} 98 Z", fill="#c48874", opacity=0.8)
            for (x, y, r) in [(104, 78, 3.0), (150, 74, 2.6), (112, 96, 2.2)]:
                L.circle(x, y, r, fill="#56783a")
            L.poly([(116, 102), (122, 102), (120, 94)], fill="#f4eed8", stroke=OL, sw=1.6)
            L.poly([(140, 102), (134, 102), (136, 94)], fill="#f4eed8", stroke=OL, sw=1.6)
        S.over(body, "goblin_ears")
    return humanoid_unit("class_goblin_shaman", c, weapon="staff_flame", emblem="flame", helm="none", face_kind="grin",
                         eye_kw=dict(eye_r=6.6, tilt=2.6, mouth="#1c2410", blush="#6a8a3c", nose=False),
                         hood=("#6c2c30", "#9e4640", "#d07a64"), hood_peak=True, hood_trim="#d8c070", hood_hair=False,
                         particles=(("#d8ffe0", "#7fe87a", "#b8ffcc"), 16), post=ex)


def class_ironbreaker():
    c = dict(skin="#e8a67e", skin_sh="#ba7456", skin_hi="#ffd2ac", lash="#2a160e", brow="#b84a24",
             hair=("#b84a24", "#e2783a", "#f6a45c", "#6a2610"), armor=("#8a96a8", "#c4d0de", "#eef4fa", "#4c586c"),
             cloth=("#7a3a24", "#a85a34", "#40200e"), gold="#d8a848", gold_l="#f8dc88", cape=("#4a2e24", "#6e4a38", "#241410"),
             boot="#3a3a44", boot_l="#666674", eyes=("#8a5a2c", "#e2b060", "#4a2a10"), aura="#f09a40")
    def post(S):
        def beard(L):
            L.path("M 98 100 C 100 118 112 130 128 136 C 144 130 156 118 158 100 C 152 110 142 116 128 118 C 114 116 104 110 98 100 Z", fill="#b84a24", stroke=OL, sw=2.4)
            L.path("M 106 106 C 108 118 116 126 128 131 C 140 126 148 118 150 106 C 144 114 136 118 128 120 C 120 118 112 114 106 106 Z", fill="#e2783a", opacity=0.85)
            L.path("M 120 120 L 122 134 L 118 146 L 128 152 L 138 146 L 134 134 L 136 120 Z", fill="#b84a24", stroke=OL, sw=2.2)
            L.rect(118, 142, 20, 4, fill="#d8a848", stroke=OL, sw=1.6, rx=1.5, ry=1.5)
        S.over(beard, "beard")
    return humanoid_unit("class_ironbreaker", c, weapon="hammer", offhand="shield", emblem="hammer", helm="horned", face_kind="grin",
                         eye_kw=dict(eye_r=6.4, blush="#d6745a", mouth="#3a281c"), particles=(("#ffe0b0", "#ffb060"), 12), post=post)


def class_frost_warden():
    c = dict(skin="#f4e8ec", skin_sh="#c4c6e0", skin_hi="#ffffff", lash="#1e2a48",
             hair=("#cfdcf0", "#eef6ff", "#ffffff", "#8ea6ca"), armor=("#b6c8de", "#dfeaf8", "#f6fbff", "#748cb0"),
             cloth=("#3569ac", "#5c94d4", "#1c3e70"), gold="#c8d4e4", gold_l="#f4f9ff", cape=("#2f5a9c", "#5c8cd0", "#1c3a6e"),
             boot="#2a446e", boot_l="#4c70a4", eyes=("#3aa8e0", "#c4f2ff", "#145080"), glow="#9fe8ff", aura="#5aa8e8", fur_bool=True,
             fur=("#dbe6f4", "#f6fbff", "#9fb4d0"), hair_style="long")
    c = _norm_cfg(c)
    def back(S):
        cape_trail(S, c["cape"], side=-1)
        armor_princess(S)
        S.glow_under(lambda L: L.ellipse(204, 48, 20, 28, fill="#bfefff", opacity=0.5, rot=24), "spear_glow", 6)
    def front(S):
        def pin(L):
            snow_flake(L, 98, 62, 6.5, color="#eafaff", opacity=0.95, sw=1.7, rot=0.2)
            L.circle(98, 62, 2.0, fill="#5ac0f4")
        S.over(pin, "pin")
    return humanoid_unit("class_frost_warden", c, weapon="spear", emblem="moon", helm="hair", extra_back=back, extra_front=front,
                         particles=(("#e8f8ff", "#bfe8ff", "#ffffff"), 16))


def class_frost_monarch():
    c = dict(skin="#b0c6e0", skin_sh="#6884ac", skin_hi="#e4f2ff", lash="#0c1830", brow="#8fa8c8",
             hair=("#b8cde4", "#dcebf8", "#f4fbff", "#6a86a8"), armor=("#1c2a46", "#32486c", "#6a8cb4", "#0a1222"),
             cloth=("#18263e", "#2c4266", "#0a1222"), gold="#9ac8e8", gold_l="#e8f8ff", cape=("#141f38", "#2a3f66", "#0c1528"),
             boot="#182640", boot_l="#3a5684", eyes=("#3ab8f0", "#d4f8ff", "#0c3a68"), glow="#8feaff", aura="#3f90c8", wood="#1e2c48", big_eyes=False, sharp=2.0)
    c = _norm_cfg(c)
    def back(S):
        cape_trail(S, c["cape"], side=-1)
        def g(L):
            L.ellipse(128, 46, 44, 30, fill="#8fe0ff", opacity=0.5)
        S.glow_under(g, "crown_glow", 10)
    def post(S):
        def crown(L):
            for (x, by, w, h, ln) in [(128, 58, 13, 40, 2), (116, 60, 11, 28, -5), (140, 60, 11, 30, 5), (104, 64, 10, 22, -7), (152, 64, 10, 23, 7),
                                      (94, 70, 8, 15, -5), (162, 70, 8, 16, 5)]:
                ice_shard_s(L, x, by, w, h, "#8cc4e8", "#e8f8ff", "#3a70a4", lean=ln, sw=2.0)
            L.path("M 88 70 C 104 60 116 56 128 56 C 140 56 152 60 168 70 L 166 78 C 152 70 140 66 128 66 C 116 66 104 70 90 78 Z", fill="#1c2e4e", stroke=OL, sw=2.2)
            L.path("M 92 72 C 106 63 116 60 128 60", fill=None, stroke="#c8ecff", sw=2.0, opacity=0.9)
        S.over(crown, "crown")
        def ex(L):
            L.circle(113, 87, 3.2, fill="#c8f4ff", opacity=0.7)
            L.circle(143, 87, 3.2, fill="#c8f4ff", opacity=0.7)
            L.path("M 120 58 L 116 66 L 122 70 L 118 78", fill=None, stroke=c["skin_sh"], sw=1.8, opacity=0.8)
        S.over(ex, "eyes_glow")
    return humanoid_unit("class_frost_monarch", c, weapon="greatsword", emblem="star", helm="none", face_kind="stern",
                         extra_back=back, eye_kw=dict(eye_r=6.4, blush="#5a86b8", mouth="#16304c"),
                         particles=(("#dff4ff", "#8fdcff", "#ffffff"), 18), post=post)


def class_wyvern_rider():
    """Chibi green wyvern mount with a small crimson-armoured rider."""
    S = SpriteCanvas("class_wyvern_rider")
    OLw = "#0e1e16"
    sc, scl, scd, sch = "#4f9c56", "#2f7042", "#1c462e", "#8fd47c"
    belly, belly_l = "#b8d070", "#d8e898"
    red, red_l, red_d = "#b02a2c", "#e24c3c", "#5c1418"
    steel, steel_l = "#b0bccc", "#e4ecf6"
    gold, gold_l = "#d8a848", "#f8dc88"
    def glow(L):
        L.ellipse(128, 140, 104, 96, fill="#e85a3a", opacity=0.2)
        L.ellipse(128, 192, 80, 30, fill="#7fd070", opacity=0.26)
    S.glow_under(glow, "aura", 12)

    def body(L):
        # tail curling to the right
        opath(L, "M 176 196 C 202 206 224 198 232 178 C 240 190 236 214 210 224 C 192 230 172 224 160 214 Z", sc, OL, 2.6)
        L.path("M 196 204 C 214 204 226 196 230 184", fill=None, stroke=sch, sw=2.6, opacity=0.7)
        # wing behind (left)
        opath(L, "M 92 138 C 56 108 24 104 8 122 C 26 134 40 152 48 176 C 62 164 78 158 96 160 Z", scl, OL, 2.6)
        L.path("M 86 142 C 58 118 32 114 18 124", fill=None, stroke=sch, sw=2.4, opacity=0.6)
        L.path("M 60 152 C 48 140 34 132 22 128", fill=None, stroke=scd, sw=2.2, opacity=0.7)
        # wing behind (right)
        opath(L, "M 164 134 C 196 104 228 100 246 118 C 228 130 214 148 206 172 C 192 160 178 154 162 156 Z", scl, OL, 2.6)
        L.path("M 170 138 C 196 114 222 110 236 120", fill=None, stroke=sch, sw=2.4, opacity=0.6)
        # body haunches
        opath(L, "M 84 164 C 86 134 112 116 142 120 C 174 124 196 148 198 180 C 198 208 176 224 148 226 C 112 228 86 206 84 164 Z", sc, OL, 2.8)
        L.path("M 88 164 C 90 136 114 120 140 122 C 116 132 100 152 98 182 C 98 200 108 214 124 222 C 102 216 86 196 86 170 Z", fill=sch, opacity=0.6)
        # belly plates
        L.path("M 96 180 C 110 168 142 168 158 182 C 166 198 158 214 140 220 C 118 224 100 210 96 180 Z", fill=belly, stroke=OLw, sw=2.2)
        for k in range(3):
            L.path(f"M {102 + k * 2} {188 + k * 10} Q 128 {194 + k * 10} {154 - k * 2} {186 + k * 10}", fill=None, stroke="#7c9c48", sw=2.4, opacity=0.75)
        # legs & claws
        opath(L, "M 100 208 L 124 212 L 122 236 L 128 244 L 96 244 L 100 234 Z", scl, OL, 2.6)
        L.poly([(96, 244), (104, 244), (98, 250)], fill="#f4e8c8", stroke=OL, sw=1.6)
        L.poly([(110, 244), (118, 244), (112, 250)], fill="#f4e8c8", stroke=OL, sw=1.6)
        opath(L, "M 150 208 L 174 210 L 176 234 L 184 244 L 152 244 L 152 234 Z", scl, OL, 2.6)
        L.poly([(152, 244), (160, 244), (154, 250)], fill="#f4e8c8", stroke=OL, sw=1.6)
        L.poly([(166, 244), (174, 244), (168, 250)], fill="#f4e8c8", stroke=OL, sw=1.6)
        # saddle cloth crimson with gold trim
        opath(L, "M 108 126 C 132 116 162 120 180 136 C 166 152 150 162 132 164 C 118 156 110 144 108 126 Z", red, OL, 2.4)
        L.path("M 112 128 C 134 120 160 124 176 136", fill=None, stroke=gold, sw=3.2, opacity=0.95)
        L.circle(142, 142, 9.0, fill=red_d, stroke=gold, sw=2.0)
        star4(L, 142, 142, 5.0, fill=gold_l)
        # neck & head (facing left)
        opath(L, "M 86 164 C 70 150 58 132 58 112 C 58 96 68 84 86 78 C 96 76 106 80 112 88 L 124 96 C 128 104 124 114 114 118 C 104 122 96 132 96 146 C 98 156 104 166 108 174 Z", sc, OL, 2.8)
        L.path("M 62 106 C 64 92 72 84 86 80 C 76 90 70 104 72 120 C 74 140 86 154 96 164", fill=None, stroke=sch, sw=2.6, opacity=0.75)
        # lighter jaw
        L.path("M 62 108 C 72 116 88 120 112 114 L 108 124 C 92 126 74 122 62 114 Z", fill=belly, stroke=OLw, sw=2.0)
        # snout horn & crest spikes
        opath(L, "M 96 80 C 108 66 128 58 148 62 C 134 68 122 78 116 90 Z", red, OL, 2.2)
        opath(L, "M 86 78 C 96 62 112 52 130 52 C 122 62 116 72 116 84 Z", scl, OL, 2.2)
        L.poly([(62, 96), (50, 90), (58, 104)], fill=sch, stroke=OL, sw=2.0)
        # eye
        L.ellipse(86, 96, 8.4, 6.6, fill="#f0d040", stroke=OL, sw=2.2, rot=-10)
        L.ellipse(86, 96, 2.2, 5.6, fill="#1a1204", rot=-10)
        L.circle(83, 93, 1.8, fill="#ffffff")
        L.path("M 74 90 Q 86 82 100 88", fill=None, stroke=scd, sw=2.8, opacity=0.9)
        # teeth
        for k in range(4):
            tx = 62 + k * 11
            ty = 113 + (1 if k in (0, 3) else 0)
            L.poly([(tx, ty), (tx + 6, ty + 1), (tx + 2.6, ty + 8)], fill="#f6efd8", stroke=OLw, sw=1.4)
        # nostril
        L.ellipse(58, 104, 2.6, 1.8, fill=scd)
        # spine spikes along the back
        for (sx, sy, tx, ty) in [(176, 130, 194, 112), (192, 146, 212, 134), (198, 168, 220, 162), (196, 190, 216, 190)]:
            L.poly([(sx - 6, sy), (tx, ty), (sx, sy + 12)], fill=red, stroke=OL, sw=2.0)
    S.over(body, "wyvern", blur=0.35)

    def rider(L):
        # small crimson-armoured rider on the wyvern's back, lance raised to the right
        L.line(124, 132, 196, 22, OL, sw=6.0)
        L.line(124, 132, 196, 22, "#6a4a34", sw=3.6)
        L.poly([(188, 30), (200, 20), (208, 6), (194, 12)], fill=steel_l, stroke=OL, sw=2.2)
        # rider torso
        opath(L, "M 108 100 C 110 84 120 74 134 72 C 148 74 156 86 158 102 C 158 112 156 122 152 130 L 112 130 C 108 120 108 110 108 100 Z", red, OL, 2.6)
        L.path("M 110 100 C 112 86 122 76 134 74 C 126 84 120 98 118 114 C 118 120 118 126 120 130 L 112 130 C 108 120 108 110 110 100 Z", fill=red_l, opacity=0.9)
        L.circle(134, 102, 8.0, fill=red_d, stroke=gold, sw=2.2)
        star4(L, 134, 102, 4.2, fill=gold_l)
        # pauldrons
        oell(L, 108, 94, 10, 8, steel, OL, 2.2, rot=-20)
        oell(L, 160, 98, 10, 8, steel, OL, 2.2, rot=20)
        L.path("M 102 92 Q 108 86 116 90", fill=None, stroke=steel_l, sw=2.0, opacity=0.85)
        # plumed helm
        L.path("M 132 58 C 124 46 126 34 136 24 C 136 36 140 46 148 54 C 162 48 178 50 190 60 C 176 58 164 62 156 70 C 148 62 140 58 132 58 Z", fill=red_l, stroke=OL, sw=2.4)
        oell(L, 134, 66, 17, 16, steel, OL, 2.6)
        L.ellipse(130, 62, 10, 7, fill=steel_l, opacity=0.85, rot=-20)
        L.path("M 122 68 L 146 68 L 142 78 L 126 78 Z", fill="#141820")
        L.ellipse(134, 72, 7.5, 3.2, fill="#ffb45c", opacity=0.9)
        # rein / arm to the lance
        L.path("M 154 104 C 164 104 170 100 172 92", fill=None, stroke=red_d, sw=5.0)
        L.circle(172, 90, 5.0, fill=steel, stroke=OL, sw=2.0)
    S.over(rider, "rider", blur=0.3)

    def details(L):
        L.path("M 86 142 C 70 130 60 116 62 100", fill=None, stroke=sch, sw=3.0, opacity=0.7)
        L.polyline([(60, 104), (70, 86), (88, 78)], stroke="#d8f8c8", sw=2.6, opacity=0.7)
        star4(L, 40, 54, 5.0, fill="#ffe0c0", opacity=0.85)
        star4(L, 220, 66, 4.4, fill="#ffe0c0", opacity=0.8)
        rnd = random.Random(77)
        for _ in range(14):
            x = rnd.uniform(16, 240); y = rnd.uniform(18, 232)
            L.circle(x, y, rnd.uniform(0.9, 2.2), fill=rnd.choice(["#ffe0c0", "#ffb070", "#d8f8c8"]), opacity=rnd.uniform(0.4, 0.85))
    S.over(details, "details", blur=0.4)
    return S.save()


def _dark_crescent_crown(S, c):
    """Silver crescent-moon crown with violet gem (for the Veil Queen class sprite)."""
    silver, silver_l = c["gold"], c["gold_l"]
    def body(L):
        # side crescent wings
        moon_crescent(L, 96, 62, 13, rot=-155, fill=silver_l, stroke=OL, sw=2.2)
        moon_crescent(L, 160, 62, 13, rot=-25, fill=silver_l, stroke=OL, sw=2.2)
        # central rising crescent (opening upward)
        moon_crescent(L, 128, 46, 21, rot=-90, fill=silver_l, stroke=OL, sw=2.4, inner_shift=0.42, inner_r=0.84, tip_span=0.62)
        moon_crescent(L, 127, 45, 13, rot=-90, fill="#ffffff", stroke=None, sw=0, inner_shift=0.42, inner_r=0.84, tip_span=0.62)
        # tiara band
        L.path("M 92 76 C 104 66 116 62 128 62 C 140 62 152 66 164 76 L 162 84 C 150 74 138 70 128 70 C 118 70 106 74 94 84 Z", fill=silver, stroke=OL, sw=2.2)
        L.path("M 94 76 C 106 67 116 64 128 64", fill=None, stroke=silver_l, sw=2.0, opacity=0.9)
        # centre gem
        L.poly([(128, 68), (135, 78), (128, 90), (121, 78)], fill="#7a3cd8", stroke=OL, sw=2.0)
        L.poly([(128, 71), (132, 78), (128, 86)], fill="#d8b0ff", opacity=0.9)
        L.circle(125.5, 75, 1.8, fill="#ffffff", opacity=0.95)
        # finial star
        star4(L, 128, 22, 4.6, fill="#fff2ff", stroke=OL, sw=1.2)
        # dangling gem drops
        for dx in (98, 158):
            L.line(dx, 86, dx, 96, silver, sw=2.0)
            L.poly([(dx, 96), (dx + 3.6, 102), (dx, 110), (dx - 3.6, 102)], fill="#b45cf0", stroke=OL, sw=1.6)
    S.over(body, "crescent_crown")
    S.glow_under(lambda L: L.ellipse(128, 52, 34, 26, fill="#b478ff", opacity=0.45), "crown_glow", 8)


def _floating_dusk_tome(S, c):
    """Open glowing dusk tome with violet/orange pages floating on the left (Veil Queen)."""
    def body(L):
        tx, ty = 52, 152
        L.path(f"M {tx - 26} {ty - 8} L {tx - 2} {ty - 14} L {tx + 22} {ty - 6} L {tx + 18} {ty + 20} L {tx - 3} {ty + 13} L {tx - 22} {ty + 22} Z", fill=c["cloth_d"], stroke=OL, sw=2.4)
        L.path(f"M {tx - 23} {ty - 8} C {tx - 15} {ty - 12} {tx - 8} {ty - 14} {tx - 2} {ty - 14} L {tx - 3} {ty + 11} C {tx - 9} {ty + 11} {tx - 16} {ty + 14} {tx - 21} {ty + 20} Z", fill="#d8c0ff", stroke=OL, sw=2.0)
        L.path(f"M {tx - 2} {ty - 14} C {tx + 7} {ty - 13} {tx + 15} {ty - 10} {tx + 21} {ty - 6} L {tx + 18} {ty + 18} C {tx + 10} {ty + 14} {tx + 3} {ty + 12} {tx - 3} {ty + 11} Z", fill="#ecdcff", stroke=OL, sw=2.0)
        L.line(tx - 2, ty - 14, tx - 3, ty + 11, OL, sw=2.6)
        for k in range(3):
            L.line(tx - 16 + k, ty - 2 + k * 4.5, tx - 7, ty - 3 + k * 4.5, "#6a3cd0", sw=1.8, opacity=0.8)
            L.line(tx + 4, ty - 4 + k * 4.5, tx + 14 - k, ty - 1 + k * 4.5, "#6a3cd0", sw=1.8, opacity=0.8)
        # rising dusk glyphs
        for (gx, gy, gr, col) in [(tx - 12, ty - 26, 3.6, "#ffc890"), (tx + 6, ty - 34, 4.4, "#e4c8ff"), (tx + 20, ty - 22, 3.0, "#c88cff"), (tx - 24, ty - 18, 3.0, "#ffd8a8")]:
            star4(L, gx, gy, gr, fill=col, opacity=0.92)
            L.circle(gx, gy, gr * 2.2, fill=col, opacity=0.22)
    S.over(body, "dusk_tome")


def class_night_ranger():
    """Nightwatch campaign: hooded bow/sword ranger in dark green/navy with moonlit accent."""
    c = dict(skin="#f4e8ec", skin_sh="#c6c8e2", skin_hi="#ffffff", lash="#18203c", brow="#8298bc",
             hair=("#c8d8ec", "#eef5ff", "#ffffff", "#8298bc"), armor=("#2c5560", "#4a8290", "#dff2fa", "#16323c"),
             cloth=("#223c64", "#3c6296", "#11223e"), gold="#b8cce0", gold_l="#f0f6ff", cape=("#1b3352", "#2f5884", "#0c1a2e"),
             boot="#2a3e58", boot_l="#4c6e98", eyes=("#5a7ad8", "#c8dcff", "#25357a"), pupil="#121a46", glow="#9fd8ff", aura="#5a9ae0",
             wood="#2f5a8c", leather="#3a2c22", hair_style="long", tilt=2.0, sharp=1.2)
    def post(S):
        def body(L):
            # sheathed sword hanging at the left hip
            L.line(46, 198, 84, 150, OL, sw=6.6)
            L.line(46, 198, 84, 150, "#2f4a74", sw=3.8)
            L.line(43.8, 196, 81.8, 148, "#8fb8e4", sw=1.4, opacity=0.8)
            L.line(82, 152, 92, 140, OL, sw=5.2)
            L.line(82, 152, 92, 140, "#d8b050", sw=2.8)
            L.circle(94, 138, 4.4, fill="#d8b050", stroke=OL, sw=1.8)
            L.line(46, 198, 52, 198, "#d8b050", sw=3.4)
            # moon crescent pin on the hood + cool glint
            moon_crescent(L, 103, 52, 8.0, rot=-140, fill="#e8f0fc", stroke=OL, sw=1.8)
            L.circle(103, 52, 10, fill="#8fc4ff", opacity=0.3)
        S.over(body, "ranger_extras", blur=0.25)
        S.glow_under(lambda L: L.circle(103, 52, 12, fill="#8fc4ff", opacity=0.45), "pin_glow", 6)
    return humanoid_unit("class_night_ranger", c, weapon="bow", offhand="quiver", emblem="moon", helm="none", face_kind="smile",
                         hood=("#1d3a44", "#35606e", "#7fb8d8"), hood_peak=False, hood_trim="#cfe4ff", hood_style="long",
                         eye_kw=dict(eye_r=6.8, blush="#eeb0c0", mouth="#6e3a56"),
                         particles=(("#eaf4ff", "#bfe0ff", "#ffffff"), 18), post=post)


def class_lantern_warden():
    """Nightwatch campaign: armoured lancer/mage with glowing lantern-spear and blue/gold cloak."""
    c = dict(skin="#efc39c", skin_sh="#c08c6c", skin_hi="#ffe0c2", lash="#241a16", brow="#3a2c22",
             hair=("#4a3a30", "#6e5644", "#8a6c52", "#2a1f19"), armor=("#8aa4c6", "#c6d8ee", "#f0f6fd", "#455f8a"),
             cloth=("#2a4e90", "#4c7cc4", "#152f5c"), gold="#d8a848", gold_l="#f6d987", cape=("#2a4e90", "#4c7cc4", "#152f5c"),
             boot="#1f3a68", boot_l="#3c5e98", eyes=("#4a7ab0", "#b4e0f4", "#1c3e66"), glow="#ffb44a", aura="#e0a050",
             wood="#5a4636", leather="#5a3e2c", tilt=1.4, sharp=1.3)
    def post(S):
        fx, fy = 166, 110
        # soft warm halo around the lantern
        def halo(L):
            for (r, op) in [(50, 0.10), (36, 0.14), (24, 0.20), (14, 0.30)]:
                L.circle(fx, fy, r, fill="#ffb84a", opacity=op)
        S.over(halo, "lantern_halo", blur=4.0)
        def body(L):
            # small blue spell tome clipped at the left hip (lance/tome class)
            L.path("M 76 158 L 100 152 L 104 176 L 80 184 Z", fill="#223c68", stroke=OL, sw=2.4)
            L.path("M 81 160 L 98 156 L 101 173 L 84 178 Z", fill="#e8f0fa", stroke=OL, sw=1.8)
            L.line(86, 158, 87, 180, OL, sw=2.6)
            L.line(90, 161, 97, 159, "#d8a848", sw=2.0, opacity=0.9)
            L.line(91, 167, 98, 165, "#d8a848", sw=2.0, opacity=0.9)
            L.circle(103, 154, 3.6, fill="#d8a848", stroke=OL, sw=1.6)
            # lantern core glint + warm motes
            L.circle(fx, fy, 7.0, fill="#fff2c8", opacity=0.7)
            rnd = random.Random(415)
            for _ in range(16):
                x = fx + rnd.gauss(0, 24)
                y = fy + rnd.gauss(0, 26)
                r = rnd.uniform(0.9, 2.3)
                c_ = rnd.choice(["#ffe6a0", "#ffc060", "#fff2c8"])
                L.circle(x, y, r * 2.2, fill=c_, opacity=0.2)
                L.circle(x, y, r, fill=c_, opacity=rnd.uniform(0.45, 0.9))
        S.over(body, "lantern_extras", blur=0.45)
    return humanoid_unit("class_lantern_warden", c, weapon="lantern_spear", emblem="sun", helm="hair", face_kind="smile",
                         eye_kw=dict(eye_r=6.6, blush="#e09a80", mouth="#7a4a3a"),
                         particles=(("#ffe6a0", "#ffb44a", "#fff2c8"), 16), post=post)


def class_veil_queen():
    """Nightwatch campaign boss: dark sorceress monarch with crescent crown, moon staff and dusk tome."""
    c = dict(skin="#ded6f0", skin_sh="#a294cc", skin_hi="#fbf6ff", lash="#140c2c", brow="#2c1e54", big_eyes=True, tilt=2.2, sharp=1.4,
             hair=("#221646", "#4a38a0", "#7a62d8", "#0e0822"), armor=("#241744", "#3e2c78", "#5e4cb0", "#0e0820"),
             cloth=("#3a2a70", "#5c48a8", "#1a1238"), gold="#b0aadc", gold_l="#ece8ff", cape=("#1e1238", "#3e2c78", "#0c061c"),
             boot="#1a1438", boot_l="#3a2e70", eyes=("#7a4cd8", "#e4d0ff", "#2a1458"), pupil="#1a0c3a", glow="#c87cff", aura="#7a3cd0",
             wood="#3a2a6a", hair_style="long")
    c = _norm_cfg(c)
    def back(S):
        cape_trail(S, c["cape"], side=-1)
    def post(S):
        _dark_crescent_crown(S, c)
        _floating_dusk_tome(S, c)
    return humanoid_unit("class_veil_queen", c, weapon="staff_moon", emblem="moon", helm="none", face_kind="smile",
                         eye_kw=dict(eye_r=6.8, blush="#a07ad0", mouth="#3a1c50"),
                         extra_back=back, particles=(("#f0dcff", "#c89cff", "#ffc890", "#ffffff"), 22), post=post)


REGISTRY = {
    "class_vanguard": class_vanguard,
    "class_cavalier": class_cavalier,
    "class_archer": class_archer,
    "class_mage": class_mage,
    "class_brigand": class_brigand,
    "class_knight": class_knight,
    "class_paladin": class_paladin,
    "class_berserker": class_berserker,
    "class_dark_mage": class_dark_mage,
    "class_skeleton_warrior": class_skeleton_warrior,
    "class_goblin_shaman": class_goblin_shaman,
    "class_wyvern_rider": class_wyvern_rider,
    "class_ironbreaker": class_ironbreaker,
    "class_frost_warden": class_frost_warden,
    "class_frost_monarch": class_frost_monarch,
    "class_night_ranger": class_night_ranger,
    "class_lantern_warden": class_lantern_warden,
    "class_veil_queen": class_veil_queen,
}


def main(argv):
    names = argv[1:] or list(REGISTRY.keys())
    for n in names:
        if n not in REGISTRY:
            print("unknown class sprite:", n)
            continue
        p = REGISTRY[n]()
        print("wrote", os.path.relpath(p, ROOT), flush=True)


if __name__ == "__main__":
    main(sys.argv)
