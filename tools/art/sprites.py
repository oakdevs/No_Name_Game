#!/usr/bin/env python3
"""sprites.py - generates 256x256 RGBA transparent unit sprites into assets/sprites/.

Usage: python3 tools/art/sprites.py [unit_eira unit_ice_king]
Full-body cel-shaded chibi-proportioned fantasy units matching the existing
sprite convention (256x256, transparent background, feet near y~240, ~200px tall).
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
from scenery import snow_flake, Scene
from portraits import draw_eye, draw_brow

W = H = 256
OUT_DIR = os.path.join(ROOT, "assets", "sprites")
OUTLINE = "#141c2e"


def out(name):
    return os.path.join(OUT_DIR, f"{name}.png")


class SpriteCanvas:
    def __init__(self, name):
        self.name = name
        self.d = mk.workdir(name)
        self.base = os.path.join(self.d, "base.png")
        mk.run(["-size", f"{W}x{H}", "xc:none", "PNG32:" + self.base])
        self._n = 0

    def tmp(self, label):
        self._n += 1
        return os.path.join(self.d, f"s{self._n:02d}_{label}.png")

    def under(self, fn, label, blur=None):
        """Render layer and composite it under the existing canvas content."""
        L = mk.Layer(W, H)
        fn(L)
        p = L.render(self.tmp(label), blur=blur)
        new = self.tmp(label + "_merged")
        mk.run([p, self.base, "-compose", "over", "-composite", "PNG32:" + new])
        os.replace(new, self.base)

    def over(self, fn, label, blur=None, opacity=None):
        L = mk.Layer(W, H)
        fn(L)
        p = L.render(self.tmp(label), blur=blur)
        if opacity is not None:
            p = mk.layer_with_opacity(p, opacity, p.replace(".png", "_o.png"))
        mk.composite(self.base, p, mode="over")
        return p

    def glow_under(self, fn, label, blur, opacity=1.0):
        L = mk.Layer(W, H)
        fn(L)
        p = L.render(self.tmp(label), blur=blur)
        if opacity is not None:
            p = mk.layer_with_opacity(p, opacity, p.replace(".png", "_o.png"))
        new = self.tmp(label + "_merged")
        mk.run([p, self.base, "-compose", "over", "-composite", "PNG32:" + new])
        os.replace(new, self.base)

    def save(self, scale=1.0, bottom=248):
        os.makedirs(OUT_DIR, exist_ok=True)
        if scale != 1.0:
            # scale the whole sprite uniformly and seat its bottom at `bottom`
            tmp = os.path.join(self.d, "scaled.png")
            mk.run([self.base, "-filter", "Lanczos", "-resize", f"{int(round(scale * 100))}%", "PNG32:" + tmp])
            hh = int(round(H * scale))
            top_pad = max(0, bottom - hh)
            mk.run([tmp, "-background", "none", "-gravity", "north", "-splice", f"0x{top_pad}", "-extent", f"{W}x{H}", "PNG32:" + self.base])
        mk.save_rgba(self.base, out(self.name))
        return out(self.name)


def opoly(L, pts, fill, stroke=OUTLINE, sw=2.4, opacity=None, join="round"):
    L.poly(pts, fill=fill, stroke=stroke, sw=sw, opacity=opacity, join=join)
    return L


def opath(L, d, fill, stroke=OUTLINE, sw=2.4, opacity=None):
    L.path(d, fill=fill, stroke=stroke, sw=sw, opacity=opacity)
    return L


def oell(L, cx, cy, rx, ry, fill, stroke=OUTLINE, sw=2.2, rot=0.0, opacity=None):
    L.ellipse(cx, cy, rx, ry, fill=fill, stroke=stroke, sw=sw, rot=rot, opacity=opacity)
    return L


def ice_shard_s(L, x, base_y, w, h, color="#9fd6f6", light="#f0fbff", dark="#3f7ab0", lean=0.0, sw=2.0, stroke=OUTLINE, facet=True):
    tip = (x + lean, base_y - h)
    pts = [(x - w * 0.5, base_y), (x - w * 0.34 + lean * 0.3, base_y - h * 0.5), (x - w * 0.14 + lean * 0.22, base_y - h * 0.62),
           tip, (x + w * 0.2 + lean * 0.26, base_y - h * 0.54), (x + w * 0.38 + lean * 0.34, base_y - h * 0.46), (x + w * 0.5, base_y)]
    L.poly(pts, fill=color, stroke=stroke, sw=sw)
    if facet:
        L.poly([(x - w * 0.42, base_y - 1), (x - w * 0.3 + lean * 0.3, base_y - h * 0.5), (x - w * 0.14 + lean * 0.22, base_y - h * 0.62), tip,
                (x - w * 0.05 + lean * 0.26, base_y - h * 0.3), (x - w * 0.12, base_y - 1)], fill=light, opacity=0.85)
        L.poly([tip, (x + w * 0.2 + lean * 0.26, base_y - h * 0.54), (x + w * 0.38 + lean * 0.34, base_y - h * 0.46), (x + w * 0.42, base_y - 1),
                (x + w * 0.1, base_y - h * 0.2)], fill=dark, opacity=0.6)


# ============================================================================
# unit_eira - frost warden heroine with glowing ice spear
# ============================================================================
def unit_eira():
    S = SpriteCanvas("unit_eira")
    OL = "#162640"
    silver, silver_l, silver_h, silver_d = "#b6c8de", "#dfeaf8", "#f6fbff", "#748cb0"
    blue, blue_l, blue_d = "#3569ac", "#5c94d4", "#1c3e70"
    hair_b, hair_l, hair_h, hair_d = "#cfdcf0", "#eef6ff", "#ffffff", "#8ea6ca"
    skin, skin_sh, skin_hi = "#f6e8e8", "#c8c6de", "#ffffff"

    # ---- soft glow under (spearhead + body aura) ------------------------------
    def glow(L):
        L.ellipse(206, 50, 30, 40, fill="#7fdcff", opacity=0.75, rot=24)
        L.ellipse(128, 140, 84, 100, fill="#5aa8e8", opacity=0.22)
    S.glow_under(glow, "glow_back", 12)

    # ---- cape (behind body, flowing to screen-left) ---------------------------
    def cape(L):
        d = "M 102 108 C 78 118 56 150 42 196 C 52 190 58 198 62 206 C 70 194 78 196 86 204 C 90 186 100 176 112 168 Z"
        opath(L, d, blue, OL, 2.6)
        L.path("M 100 112 C 80 124 62 152 50 190 C 60 166 78 140 102 124 Z", fill=blue_l, opacity=0.85)
        L.path("M 84 156 C 76 172 70 186 66 200", fill=None, stroke=blue_d, sw=2.4, opacity=0.7)
        L.path("M 96 166 C 90 174 86 184 84 198", fill=None, stroke=blue_d, sw=2.0, opacity=0.6)
    S.over(cape, "cape")

    # ---- back hair (long platinum hair flowing behind) ------------------------
    def back_hair(L):
        d = ("M 94 82 C 82 104 78 140 84 176 C 90 168 94 174 100 182 C 104 166 108 152 112 140 L 144 140 "
             "C 148 152 152 166 156 182 C 162 174 166 168 172 176 C 178 140 174 104 162 82 Z")
        opath(L, d, hair_b, OL, 2.6)
        L.path("M 92 96 C 86 122 84 148 88 168 C 92 148 94 122 102 100 Z", fill=hair_l, opacity=0.9)
        L.path("M 164 96 C 170 122 172 148 168 168 C 164 148 162 122 154 100 Z", fill=hair_d, opacity=0.75)
        L.path("M 100 110 C 96 130 96 150 100 168", fill=None, stroke=hair_d, sw=1.8, opacity=0.6)
        L.path("M 158 112 C 162 132 162 150 158 166", fill=None, stroke=hair_d, sw=1.8, opacity=0.6)
    S.over(back_hair, "back_hair")

    # ---- legs & boots ----------------------------------------------------------
    def legs(L):
        # left leg (screen-left)
        opoly(L, [(108, 160), (126, 160), (122, 192), (101, 192)], silver, OL, 2.4)
        L.poly([(108, 162), (114, 162), (109, 190), (102, 190)], fill=silver_l, opacity=0.9)
        L.poly([(120, 162), (125, 162), (121, 190), (116, 190)], fill=silver_d, opacity=0.75)
        opoly(L, [(100, 194), (123, 194), (116, 227), (97, 227)], silver, OL, 2.4)
        L.poly([(101, 196), (108, 196), (104, 225), (98, 225)], fill=silver_l, opacity=0.95)
        L.poly([(116, 196), (122, 196), (115, 225), (110, 225)], fill=silver_d, opacity=0.8)
        L.line(101, 208, 119, 208, silver_d, sw=1.8, opacity=0.75)
        L.line(99, 219, 117, 219, blue, sw=2.4, opacity=0.9)
        oell(L, 112, 193, 11, 8, silver_l, OL, 2.2)
        L.poly([(107, 191), (116, 189), (112, 196)], fill="#8fdcff")
        # left boot
        opath(L, "M 97 226 L 117 226 L 121 236 C 122 240 118 242 112 242 L 88 242 C 80 242 80 236 86 232 Z", "#2a446e", OL, 2.4)
        L.path("M 98 228 L 114 228 L 112 234 L 94 234 Z", fill=silver, opacity=0.9)
        L.path("M 86 236 C 90 234 98 234 104 236", fill=None, stroke=blue_l, sw=2.0, opacity=0.8)

        # right leg (screen-right)
        opoly(L, [(130, 160), (148, 160), (155, 192), (134, 192)], silver, OL, 2.4)
        L.poly([(130, 162), (137, 162), (140, 190), (134, 190)], fill=silver_l, opacity=0.85)
        L.poly([(142, 162), (148, 162), (154, 190), (147, 190)], fill=silver_d, opacity=0.8)
        opoly(L, [(133, 194), (156, 194), (160, 227), (141, 227)], silver, OL, 2.4)
        L.poly([(134, 196), (141, 196), (146, 225), (140, 225)], fill=silver_l, opacity=0.9)
        L.poly([(149, 196), (155, 196), (159, 225), (153, 225)], fill=silver_d, opacity=0.85)
        L.line(138, 208, 157, 208, silver_d, sw=1.8, opacity=0.75)
        L.line(140, 219, 159, 219, blue, sw=2.4, opacity=0.9)
        oell(L, 144, 193, 11, 8, silver_l, OL, 2.2)
        L.poly([(139, 189), (148, 191), (144, 196)], fill="#8fdcff")
        # right boot
        opath(L, "M 139 226 L 159 226 L 170 232 C 176 236 176 242 168 242 L 144 242 C 138 242 134 240 135 236 Z", "#2a446e", OL, 2.4)
        L.path("M 142 228 L 158 228 L 162 234 L 144 234 Z", fill=silver, opacity=0.9)
        L.path("M 152 236 C 158 234 166 234 170 236", fill=None, stroke=blue_l, sw=2.0, opacity=0.8)
    S.over(legs, "legs")

    # ---- armored skirt / tabard -------------------------------------------------
    def skirt(L):
        # blue cloth under-skirt
        opath(L, "M 100 152 L 156 152 L 164 186 L 144 194 L 128 184 L 112 194 L 92 186 Z", blue, OL, 2.4)
        L.path("M 100 154 L 114 154 L 106 188 L 94 184 Z", fill=blue_l, opacity=0.8)
        L.path("M 142 154 L 156 154 L 162 184 L 150 190 Z", fill=blue_d, opacity=0.7)
        # center tabard panel
        opath(L, "M 114 152 L 142 152 L 145 188 L 128 200 L 111 188 Z", "#3f78be", OL, 2.4)
        L.poly([(114, 154), (123, 154), (121, 190), (112, 187)], fill="#6aa2e0", opacity=0.8)
        L.polyline([(113, 154), (111, 188), (128, 199)], stroke="#e8f2fc", sw=2.2, opacity=0.9)
        # snowflake emblem
        snow_flake(L, 128, 172, 7.5, color="#eaf6ff", opacity=0.95, sw=1.8, rot=0.2)
        L.circle(128, 172, 2.2, fill="#7fdcff")
        # armor faulds (side plates)
        opoly(L, [(100, 150), (125, 154), (122, 176), (94, 170)], silver, OL, 2.4)
        L.poly([(100, 152), (112, 154), (108, 172), (96, 168)], fill=silver_l, opacity=0.95)
        L.line(96, 162, 123, 166, silver_d, sw=1.8, opacity=0.8)
        opoly(L, [(156, 150), (131, 154), (134, 176), (162, 170)], silver, OL, 2.4)
        L.poly([(150, 152), (155, 151), (160, 168), (152, 172)], fill=silver_d, opacity=0.85)
        L.poly([(135, 155), (146, 153), (148, 166), (137, 172)], fill=silver_l, opacity=0.75)
        L.line(133, 166, 160, 162, silver_d, sw=1.8, opacity=0.8)
        for (rx, ry) in [(104, 158), (152, 158)]:
            L.circle(rx, ry, 2.4, fill="#e8f2fc")
    S.over(skirt, "skirt")

    # ---- torso armor -------------------------------------------------------------
    def torso(L):
        # dark blue under-armor at sides
        opath(L, "M 102 106 C 96 120 100 140 108 152 L 148 152 C 156 140 160 120 154 106 Z", "#24467a", OL, 2.4)
        # breastplate
        opath(L, "M 106 108 C 114 100 142 100 150 108 C 156 122 154 140 146 150 L 110 150 C 102 140 100 122 106 108 Z", silver, OL, 2.6)
        # lit left plane
        L.path("M 108 110 C 114 103 124 102 128 102 L 128 148 L 111 148 C 104 138 103 122 108 110 Z", fill=silver_l, opacity=0.95)
        # shadow right plane
        L.path("M 142 106 C 150 112 154 126 150 138 L 146 148 L 132 148 L 136 108 Z", fill=silver_d, opacity=0.8)
        # chest highlight & blue enamel chevron
        L.path("M 112 110 C 120 104 136 104 144 110", fill=None, stroke=silver_h, sw=2.6, opacity=0.95)
        L.path("M 112 122 L 128 130 L 144 122 L 144 130 L 128 138 L 112 130 Z", fill=blue, stroke=OL, sw=1.6)
        L.path("M 114 123 L 128 130 L 128 135 L 114 128 Z", fill=blue_l, opacity=0.85)
        L.circle(128, 130, 5.2, fill="#e8f2fc", stroke=OL, sw=1.6)
        L.circle(128, 130, 2.8, fill="#7fdcff")
        L.line(128, 140, 128, 150, silver_d, sw=2.0, opacity=0.8)
        # belt
        opath(L, "M 107 146 L 149 146 L 150 155 L 106 155 Z", "#2a4a7c", OL, 2.2)
        L.rect(104, 145, 48, 3.5, fill="#5c94d4", opacity=0.0)
        opoly(L, [(121, 144.5), (135, 144.5), (137, 151), (128, 156), (119, 151)], silver_l, OL, 2.0)
        L.poly([(125, 146.5), (131, 146.5), (132, 150.5), (128, 153.5), (124, 150.5)], fill="#5aa8e8")
    S.over(torso, "torso")

    # ---- left arm (screen-left, lowered) -------------------------------------------
    def arm_left(L):
        # sleeve upper arm
        opath(L, "M 98 118 C 90 128 84 142 82 154 L 94 156 C 98 144 102 132 104 122 Z", "#2a5088", OL, 2.2)
        # gauntlet forearm
        opath(L, "M 82 152 L 96 156 C 92 168 86 178 80 184 L 68 178 C 74 170 78 160 82 152 Z", silver, OL, 2.4)
        L.poly([(82, 154), (88, 156), (80, 180), (71, 177)], fill=silver_l, opacity=0.9)
        L.poly([(91, 157), (95, 158), (84, 182), (80, 182)], fill=silver_d, opacity=0.8)
        L.line(74, 168, 88, 174, blue, sw=2.2, opacity=0.95)
        # hand / fist
        oell(L, 72, 184, 8.5, 8, "#2e4c7c", OL, 2.2)
        L.path("M 67 182 C 70 180 75 180 78 183", fill=None, stroke="#5c8cc4", sw=1.8, opacity=0.8)
        # pauldron
        opath(L, "M 92 110 C 98 100 112 100 118 108 C 114 118 104 124 94 122 C 90 118 90 114 92 110 Z", silver, OL, 2.5)
        L.path("M 93 110 C 98 102 108 101 114 106 C 108 110 100 114 94 120 Z", fill=silver_l, opacity=0.95)
        L.path("M 94 118 C 102 120 110 116 115 110", fill=None, stroke=blue, sw=2.4, opacity=0.95)
        L.path("M 100 110 C 104 107 109 107 112 110", fill=None, stroke=silver_h, sw=2.0, opacity=0.9)
    S.over(arm_left, "arm_left")

    # ---- spear + right arm (screen-right, raised gripping spear) --------------------
    def spear(L):
        # shaft
        p0, p1 = (154, 230), (204, 44)
        L.line(p0[0], p0[1], p1[0], p1[1], OL, sw=8.0)
        L.line(p0[0], p0[1], p1[0], p1[1], "#3e5e92", sw=5.0)
        L.line(p0[0] - 1.2, p0[1], p1[0] - 1.2, p1[1], "#8fb8e4", sw=1.8, opacity=0.9)
        # butt cap
        oell(L, 153, 232, 5.5, 5.0, silver_l, OL, 2.0)
        # ice spearhead: long crystal blade aligned with shaft direction
        # direction unit vector along shaft up: (0.263, -0.965); perpendicular (0.965, 0.263)
        ux, uy = 0.263, -0.965
        px, py = 0.965, 0.263
        bx, by = 200, 58  # blade base center
        def P(a, b):
            return (bx + px * a + ux * b, by + py * a + uy * b)
        blade = [P(-12, -8), P(12, -8), P(13, 4), P(0, 46), P(-13, 4)]
        opoly(L, blade, "#8fdcff", OL, 2.4)
        # facet light / dark
        L.poly([P(-10, -6), P(-1, -6), P(0, 42), P(-11, 4)], fill="#eafaff", opacity=0.92)
        L.poly([P(2, -6), P(11, -6), P(12, 4), P(0, 42)], fill="#3f8cc8", opacity=0.75)
        L.line(*P(0, -4), *P(0, 40), "#ffffff", sw=1.8, opacity=0.9)
        # side crystal barbs
        opoly(L, [P(-12, -6), P(-24, -14), P(-12, -18), P(-8, -6)], "#9fe2ff", OL, 2.0)
        opoly(L, [P(12, -6), P(24, -14), P(12, -18), P(8, -6)], "#6fb8e8", OL, 2.0)
        # collar ring under the blade
        opoly(L, [P(-8, -14), P(8, -14), P(8, -6), P(-8, -6)], silver_l, OL, 2.0)
        # ribbon streamers fluttering from below the blade
        opath(L, "M 190 66 C 176 70 164 64 152 74 C 160 76 158 84 168 86 C 178 86 186 80 192 76 Z", "#4a8ad4", OL, 2.0)
        L.path("M 190 68 C 178 72 168 68 158 74 C 170 76 180 80 190 76 Z", fill="#8fc4f4", opacity=0.85)
        opath(L, "M 194 74 C 184 84 172 88 162 98 C 172 98 174 106 184 102 C 192 96 196 86 196 80 Z", "#3569ac", OL, 2.0)

        # right upper arm sleeve (from shoulder to elbow)
        opath(L, "M 152 118 C 164 118 174 124 182 134 L 172 144 C 164 136 154 130 148 126 Z", "#2a5088", OL, 2.2)
        # forearm gauntlet to the grip
        opath(L, "M 170 140 L 182 132 L 190 124 L 196 132 C 190 142 182 148 174 150 Z", silver, OL, 2.4)
        L.poly([(172, 142), (182, 134), (188, 126), (191, 128), (180, 140), (175, 147)], fill=silver_l, opacity=0.9)
        L.line(176, 142, 188, 132, blue, sw=2.2, opacity=0.9)
        # right pauldron
        opath(L, "M 144 108 C 150 100 164 100 170 110 C 170 118 164 124 154 124 C 148 122 144 116 144 108 Z", silver, OL, 2.5)
        L.path("M 146 108 C 152 101 162 101 168 108 C 162 106 152 106 146 112 Z", fill=silver_l, opacity=0.95)
        L.path("M 148 118 C 156 122 164 118 168 112", fill=None, stroke=blue, sw=2.4, opacity=0.95)
        L.circle(158, 110, 2.6, fill="#e8f2fc")
        # hand over the shaft
        oell(L, 185, 128, 8.5, 8, "#2e4c7c", OL, 2.2)
        L.path("M 180 125 C 184 122 189 123 192 126", fill=None, stroke="#6c9cd4", sw=2.0, opacity=0.85)
        L.path("M 180 130 C 184 128 188 128 191 131", fill=None, stroke="#6c9cd4", sw=1.6, opacity=0.7)
    S.over(spear, "spear")

    # ---- head, face, hair ------------------------------------------------------------
    def head(L):
        # neck
        L.rect(121, 98, 14, 12, fill=skin_sh, stroke=OL, sw=2.0)
        L.rect(121, 98, 14, 5, fill="#a8a8cc", opacity=0.0)
        # face
        opath(L, "M 128 50 C 103 50 92 68 92 86 C 92 100 104 113 128 117 C 152 113 164 100 164 86 C 164 68 153 50 128 50 Z", skin, OL, 2.6)
        # soft shading on right / under fringe
        L.path("M 156 72 C 162 82 162 96 152 106 C 146 112 138 115 128 116 C 142 108 152 98 154 82 Z", fill=skin_sh, opacity=0.8)
        L.path("M 96 82 C 104 76 114 74 128 74 C 142 74 152 76 160 82 L 160 70 L 96 70 Z", fill=skin_sh, opacity=0.55)
        # blush
        L.ellipse(103, 97, 7, 3.6, fill="#f294a8", opacity=0.5)
        L.ellipse(153, 97, 7, 3.6, fill="#f294a8", opacity=0.5)
        # eyes (ice-blue)
        draw_eye(L, 113, 87, -1, "#3aa8e0", "#c4f2ff", "#145080", lash="#1e2a48", ew=11.5, eh=9.2, tilt=1.6, sharp=1.0, pupil="#0e3050", iris_r=7.6)
        draw_eye(L, 143, 87, 1, "#3aa8e0", "#c4f2ff", "#145080", lash="#1e2a48", ew=11.5, eh=9.2, tilt=1.6, sharp=1.0, pupil="#0e3050", iris_r=7.6)
        # brows
        L.path("M 103 75 Q 112 71 122 75", fill=None, stroke="#8ea6c8", sw=2.2, opacity=0.9)
        L.path("M 134 75 Q 144 71 153 75", fill=None, stroke="#8ea6c8", sw=2.2, opacity=0.9)
        # nose & mouth
        L.line(128, 95, 127, 97.5, "#b48698", sw=1.4, opacity=0.8)
        L.path("M 122 104 Q 128 107 134 103.5", fill=None, stroke="#9a5468", sw=2.0)
    S.over(head, "head")

    def hair(L):
        # hair cap / crown
        opath(L, "M 88 88 C 84 62 100 42 128 42 C 156 42 172 62 168 88 C 162 76 152 68 140 66 C 130 72 114 74 104 68 C 98 72 92 80 88 88 Z", hair_b, OL, 2.6)
        # highlights on crown
        L.path("M 100 58 C 112 48 130 45 146 50", fill=None, stroke=hair_h, sw=4.6, opacity=0.95)
        L.path("M 108 64 C 118 58 130 56 140 58", fill=None, stroke=hair_l, sw=2.6, opacity=0.9)
        # bangs sweeping across forehead
        opath(L, "M 96 70 C 104 62 116 58 128 58 C 118 68 110 80 108 92 C 104 82 100 76 96 70 Z", hair_b, OL, 2.2)
        L.poly([(100, 70), (108, 64), (112, 70), (106, 84)], fill=hair_l, opacity=0.9)
        opath(L, "M 128 56 C 140 58 152 64 160 72 C 154 78 150 86 148 94 C 144 80 136 68 124 62 Z", hair_b, OL, 2.2)
        L.poly([(134, 62), (146, 68), (150, 74), (144, 82), (138, 70)], fill=hair_l, opacity=0.85)
        opath(L, "M 114 58 C 124 60 134 68 136 82 C 128 74 120 68 112 66 Z", hair_b, OL, 2.0)
        # side locks framing the face
        opath(L, "M 92 76 C 84 92 82 110 88 130 C 92 116 94 104 98 94 C 98 86 96 80 92 76 Z", hair_b, OL, 2.2)
        L.poly([(90, 82), (92, 100), (88, 124), (86, 100)], fill=hair_l, opacity=0.9)
        opath(L, "M 164 76 C 172 92 174 110 168 130 C 164 116 162 104 158 94 C 158 86 160 80 164 76 Z", hair_b, OL, 2.2)
        L.poly([(162, 88), (162, 118), (166, 100)], fill=hair_d, opacity=0.8)
        # snowflake hairpin on the left side
        snow_flake(L, 98, 64, 6.5, color="#eafaff", opacity=0.95, sw=1.7, rot=0.2)
        L.circle(98, 64, 2.0, fill="#5ac0f4")
        # ahoge wisp
        L.path("M 128 42 C 126 32 134 28 142 32 C 136 32 132 36 132 42 Z", fill=hair_b, stroke=OL, sw=2.0)
    S.over(hair, "hair")

    # ---- foreground snowflakes & sparkles ----------------------------------------------
    def sparkle(L):
        for (x, y, r, op) in [(48, 52, 6.5, 0.85), (228, 104, 5.5, 0.8), (36, 122, 5.0, 0.7), (222, 196, 5.5, 0.8), (62, 222, 4.5, 0.65), (176, 30, 4.5, 0.7)]:
            snow_flake(L, x, y, r, color="#e8f8ff", opacity=op, sw=1.6, rot=0.3)
        for (x, y) in [(204, 24), (216, 62), (38, 84), (236, 150), (56, 160)]:
            L.line(x - 4, y, x + 4, y, "#ffffff", sw=1.6, opacity=0.9)
            L.line(x, y - 4, x, y + 4, "#ffffff", sw=1.6, opacity=0.9)
            L.circle(x, y, 1.6, fill="#bfeeff")
    S.over(sparkle, "sparkles")
    S.glow_under(lambda L: L.ellipse(205, 48, 20, 28, fill="#bfefff", opacity=0.5, rot=24), "spear_core_glow", 6)
    return S.save()


# ============================================================================
# unit_ice_king - undead frost monarch with icicle crown and frozen greatsword
# ============================================================================
def unit_ice_king():
    S = SpriteCanvas("unit_ice_king")
    OL = "#0a1222"
    arm, arm_l, arm_h, arm_d = "#22324f", "#3a547e", "#7aa6d2", "#101a2e"
    ice, ice_l, ice_d = "#9bd4f4", "#eefaff", "#3f78ae"
    skin, skin_sh, skin_dp, skin_h = "#b0c6e0", "#6884ac", "#3e5882", "#e4f2ff"
    hair_b, hair_l, hair_d = "#c4d8ec", "#e8f4ff", "#6a88aa"
    glow = "#7fe4ff"

    # ---- frost aura under --------------------------------------------------------
    def glow_back(L):
        L.ellipse(132, 132, 100, 112, fill="#3f90c8", opacity=0.28)
        L.ellipse(60, 176, 34, 60, fill="#6fd4f8", opacity=0.5, rot=-30)
        L.ellipse(128, 46, 52, 36, fill="#8fe0ff", opacity=0.5)
    S.glow_under(glow_back, "glow_back", 12)

    # ---- tattered cape behind ------------------------------------------------------
    def cape(L):
        d = ("M 88 104 C 62 122 40 170 32 224 L 48 212 C 54 210 58 218 64 228 C 72 202 82 184 94 172 L 162 172 "
             "C 174 184 184 202 192 228 C 198 218 202 210 208 212 L 224 224 C 216 170 194 122 168 104 Z")
        opath(L, d, "#141f38", OL, 2.6)
        L.path("M 88 108 C 68 128 50 168 42 208 C 58 166 76 136 96 118 Z", fill="#2a3f66", opacity=0.85)
        L.path("M 168 108 C 188 128 206 168 214 208 C 198 166 180 136 160 118 Z", fill="#0c1528", opacity=0.7)
        L.path("M 74 142 C 66 160 58 182 54 204", fill=None, stroke="#3c5a88", sw=2.2, opacity=0.6)
        L.path("M 182 142 C 190 160 198 182 202 204", fill=None, stroke="#2c456c", sw=2.2, opacity=0.6)
    S.over(cape, "cape")

    # ---- long ragged mane behind head/shoulders -------------------------------------
    def mane(L):
        for (d, col, sw) in [("M 92 78 C 72 100 64 136 66 172 C 72 160 78 164 82 170 C 86 150 92 126 100 108 Z", hair_b, 2.4),
                             ("M 164 78 C 184 100 192 136 190 172 C 184 160 178 164 174 170 C 170 150 164 126 156 108 Z", hair_b, 2.4)]:
            opath(L, d, col, OL, sw)
        L.path("M 84 92 C 74 112 70 138 70 160 C 76 140 82 116 92 100 Z", fill=hair_l, opacity=0.9)
        L.path("M 172 92 C 182 112 186 138 186 160 C 180 140 174 116 164 100 Z", fill=hair_d, opacity=0.8)
        L.path("M 78 118 C 74 134 72 148 72 162", fill=None, stroke=OL, sw=1.6, opacity=0.5)
        L.path("M 178 118 C 182 134 184 148 184 162", fill=None, stroke=OL, sw=1.6, opacity=0.5)
    S.over(mane, "mane")

    # ---- legs, tassets, boots ---------------------------------------------------------
    def legs(L):
        # left leg (screen-left)
        opath(L, "M 100 176 L 122 176 L 120 208 L 98 208 Z", arm_l, OL, 2.4)
        L.poly([(101, 178), (108, 178), (106, 206), (99, 206)], fill="#4a6c9c", opacity=0.9)
        opoly(L, [(96, 204), (122, 204), (118, 234), (94, 234)], arm, OL, 2.4)
        L.poly([(97, 206), (105, 206), (102, 232), (95, 232)], fill="#3a5684", opacity=0.9)
        # knee ice spike
        opoly(L, [(102, 208), (110, 194), (116, 208)], ice, OL, 2.0)
        L.poly([(105, 206), (110, 196), (112, 206)], fill=ice_l, opacity=0.9)
        opath(L, "M 93 232 L 119 232 L 123 240 C 124 244 120 246 112 246 L 80 246 C 72 246 73 240 80 236 Z", "#182640", OL, 2.4)
        L.path("M 94 234 L 115 234 L 112 239 L 88 239 Z", fill="#3a5684", opacity=0.9)
        opoly(L, [(84, 238), (90, 238), (86, 232), (80, 236)], ice, OL, 1.8)  # ice toe spike
        # right leg (screen-right)
        opath(L, "M 134 176 L 156 176 L 158 208 L 136 208 Z", arm_l, OL, 2.4)
        L.poly([(135, 178), (142, 178), (144, 206), (137, 206)], fill="#4a6c9c", opacity=0.85)
        opath(L, "M 134 204 L 160 204 L 162 234 L 138 234 Z", arm, OL, 2.4)
        L.poly([(137, 206), (144, 206), (146, 232), (140, 232)], fill="#3a5684", opacity=0.9)
        opoly(L, [(140, 208), (146, 194), (154, 208)], ice, OL, 2.0)
        L.poly([(143, 206), (146, 196), (150, 206)], fill=ice_l, opacity=0.9)
        opath(L, "M 137 232 L 163 232 L 172 236 C 179 240 178 246 170 246 L 138 246 C 130 246 126 244 127 240 Z", "#182640", OL, 2.4)
        L.path("M 141 234 L 162 234 L 166 239 L 142 239 Z", fill="#3a5684", opacity=0.9)
        opoly(L, [(166, 238), (172, 238), (176, 232), (170, 236)], ice, OL, 1.8)
    S.over(legs, "legs")

    # ---- armored skirt / tassets ------------------------------------------------------
    def skirt(L):
        # dark cloth under-skirt with jagged hem
        opath(L, "M 98 156 L 158 156 L 166 194 L 148 188 L 136 200 L 128 188 L 118 200 L 106 188 L 90 194 Z", "#1b2a48", OL, 2.4)
        L.path("M 100 158 L 112 158 L 104 190 L 93 192 Z", fill="#2c446c", opacity=0.85)
        # center tabard
        opath(L, "M 114 156 L 142 156 L 144 196 L 128 208 L 112 196 Z", "#24365c", OL, 2.4)
        L.poly([(115, 158), (123, 158), (122, 194), (113, 196)], fill="#3a5684", opacity=0.85)
        L.polyline([(114, 158), (112, 196), (128, 207), (144, 196), (142, 158)], stroke="#8ac8f0", sw=1.8, opacity=0.85)
        # frost emblem (diamond crystal)
        L.poly([(128, 170), (136, 180), (128, 192), (120, 180)], fill=ice, stroke=OL, sw=1.8)
        L.poly([(128, 170), (132, 180), (128, 192)], fill=ice_l, opacity=0.9)
        # tassets (left & right plates)
        opoly(L, [(94, 154), (124, 158), (120, 184), (88, 178)], arm, OL, 2.4)
        L.poly([(95, 156), (108, 158), (104, 180), (90, 176)], fill="#36527e", opacity=0.9)
        L.line(90, 168, 122, 172, OL, sw=1.8, opacity=0.7)
        L.polyline([(94, 155), (88, 177), (119, 183)], stroke="#7fb6e0", sw=1.8, opacity=0.8)
        opoly(L, [(162, 154), (132, 158), (136, 184), (168, 178)], arm, OL, 2.4)
        L.poly([(150, 157), (161, 155), (166, 176), (154, 180)], fill="#2c446c", opacity=0.9)
        L.line(134, 172, 166, 168, OL, sw=1.8, opacity=0.7)
        L.polyline([(162, 155), (168, 177), (137, 183)], stroke="#5a8cbe", sw=1.8, opacity=0.75)
        for (rx, ry) in [(99, 162), (157, 162)]:
            L.circle(rx, ry, 2.6, fill=ice_l)
    S.over(skirt, "skirt")

    # ---- torso armor -------------------------------------------------------------------
    def torso(L):
        opath(L, "M 96 108 C 104 100 152 100 160 108 C 166 124 162 146 152 158 L 104 158 C 94 146 90 124 96 108 Z", arm, OL, 2.6)
        # lit left plate
        L.path("M 98 110 C 104 103 118 102 128 102 L 128 156 L 106 156 C 97 146 93 124 98 110 Z", fill="#2c4268", opacity=0.95)
        L.path("M 100 112 C 108 105 118 104 126 104 L 126 122 C 116 120 106 120 99 124 Z", fill="#43648f", opacity=0.9)
        # shadowed right
        L.path("M 152 110 C 160 118 162 138 154 152 L 142 156 L 136 110 Z", fill="#0e182c", opacity=0.65)
        # chest plate ridges
        L.path("M 108 112 C 116 106 140 106 148 112", fill=None, stroke="#7fb6e0", sw=2.4, opacity=0.85)
        L.path("M 104 138 C 112 132 122 132 128 136 C 134 132 144 132 152 138", fill=None, stroke=OL, sw=2.0, opacity=0.75)
        L.path("M 104 141 C 112 135 122 135 128 139 C 134 135 144 135 152 141", fill=None, stroke="#4a6c9c", sw=1.8, opacity=0.8)
        # glowing frozen heart / crack
        L.ellipse(128, 126, 10, 12, fill="#10223c", stroke=OL, sw=1.8)
        L.poly([(128, 117), (134, 124), (131, 134), (128, 137), (125, 134), (122, 124)], fill="#5ac8f4", stroke=OL, sw=1.4)
        L.poly([(128, 117), (126, 126), (128, 137)], fill="#d8f8ff", opacity=0.9)
        for (x0, y0, x1, y1) in [(122, 130, 112, 138), (116, 134, 110, 132), (134, 130, 144, 138), (140, 134, 147, 131)]:
            L.line(x0, y0, x1, y1, glow, sw=1.6, opacity=0.85)
        # belt with skull/ice buckle
        opoly(L, [(101, 152), (155, 152), (156, 162), (100, 162)], "#16233c", OL, 2.2)
        L.rect(102, 154, 52, 2.4, fill="#3a5684", opacity=0.0)
        opoly(L, [(120, 150), (136, 150), (139, 158), (128, 164), (117, 158)], ice, OL, 2.0)
        L.poly([(120, 151), (128, 151), (128, 162), (118, 158)], fill=ice_l, opacity=0.9)
        L.circle(128, 157, 2.6, fill="#3f8cc8")
        # gorget spikes at collar
        opoly(L, [(108, 106), (98, 92), (116, 100)], arm_l, OL, 2.0)
        opoly(L, [(148, 106), (158, 92), (140, 100)], arm_l, OL, 2.0)
        L.polyline([(98, 92), (114, 100)], stroke="#8ac8f0", sw=1.8, opacity=0.9)
        L.polyline([(158, 92), (142, 100)], stroke="#6ba2d2", sw=1.8, opacity=0.85)
    S.over(torso, "torso")

    # ---- greatsword (screen-left, held point-down) --------------------------------------
    def sword(L):
        # blade from crossguard (60,150) to tip (28,238), width 22 at guard tapering
        gx, gy = 60, 150
        tx, ty = 26, 236
        dx, dy = tx - gx, ty - gy
        ln = math.hypot(dx, dy)
        ux, uy = dx / ln, dy / ln
        px, py = -uy, ux  # perpendicular

        def P(a, b):
            return (gx + ux * b + px * a, gy + uy * b + py * a)
        # blade polygon: broad near guard, slight flare then taper to point
        blade = [P(-12, 2), P(12, 2), P(13, 22), P(8, 60), P(0, ln), P(-8, 60), P(-13, 22)]
        opoly(L, blade, "#8ac4e8", OL, 2.6)
        # facets: lit left edge, dark right edge, bright central ridge
        L.poly([P(-10, 4), P(0, 4), P(0, ln - 4), P(-7, 58), P(-11, 22)], fill=ice_l, opacity=0.85)
        L.poly([P(2, 4), P(10, 4), P(11, 22), P(7, 58), P(0, ln - 4)], fill=ice_d, opacity=0.65)
        L.line(*P(0, 6), *P(0, ln - 6), "#ffffff", sw=1.8, opacity=0.9)
        # jagged ice barbs along the blade
        opoly(L, [P(-11, 20), P(-22, 28), P(-11, 36), P(-9, 30)], ice, OL, 2.0)
        opoly(L, [P(11, 24), P(21, 34), P(11, 44), P(9, 36)], "#6fa8d4", OL, 2.0)
        opoly(L, [P(-9, 48), P(-17, 56), P(-7, 62)], ice, OL, 1.8)
        # runes glowing along the blade
        for k in range(3):
            b = 14 + k * 17
            L.line(*P(-3, b), *P(3, b + 5), glow, sw=2.0, opacity=0.9)
            L.line(*P(3, b), *P(-3, b + 5), glow, sw=2.0, opacity=0.9)
        # crossguard: dark metal with ice crystal ends, perpendicular across guard
        guard = [P(-26, -4), P(-20, -10), P(20, -10), P(26, -4), P(20, 4), P(-20, 4)]
        opath(L, f"M {guard[0][0]:.1f} {guard[0][1]:.1f} L {guard[1][0]:.1f} {guard[1][1]:.1f} L {guard[2][0]:.1f} {guard[2][1]:.1f} L {guard[3][0]:.1f} {guard[3][1]:.1f} L {guard[4][0]:.1f} {guard[4][1]:.1f} L {guard[5][0]:.1f} {guard[5][1]:.1f} Z", "#2a3f66", OL, 2.4)
        L.line(*P(-18, -6), *P(18, -6), "#7ab0dc", sw=2.0, opacity=0.85)
        # icy crystal tips on the guard ends
        opoly(L, [P(-26, -5), P(-36, -14), P(-22, -11)], ice, OL, 2.0)
        opoly(L, [P(26, -5), P(36, -14), P(22, -11)], ice, OL, 2.0)
        L.poly([P(-26, -6), P(-33, -12), P(-24, -9)], fill=ice_l, opacity=0.9)
        # grip & pommel (toward upper-right of guard: opposite blade direction)
        grip = [P(-6, -10), P(6, -10), P(5, -30), P(-5, -30)]
        L.poly(grip, fill="#1c2c48", stroke=OL, sw=2.2)
        for k in range(3):
            L.line(*P(-6, -14 - k * 5), *P(6, -16 - k * 5), "#3e5a88", sw=1.8, opacity=0.8)
        pommel_c = P(0, -36)
        oell(L, pommel_c[0], pommel_c[1], 8.0, 8.0, ice, OL, 2.2)
        L.circle(pommel_c[0] - 2, pommel_c[1] - 2, 3.0, fill=ice_l, opacity=0.95)
        # crystal shards jutting from pommel
        L.poly([(pommel_c[0] - 4, pommel_c[1] - 5), (pommel_c[0] - 10, pommel_c[1] - 14), (pommel_c[0] + 1, pommel_c[1] - 7)], fill=ice_l, stroke=OL, sw=1.6)
    S.over(sword, "sword")

    # ---- arms: right (screen-left) holds grip, left (screen-right) clawed gauntlet -------
    def arm_sword(L):
        # upper arm from shoulder toward grip
        opath(L, "M 88 116 C 78 122 70 132 66 142 L 80 148 C 84 140 92 130 100 124 Z", arm_l, OL, 2.4)
        L.poly([(88, 118), (94, 122), (82, 146), (74, 144)], fill="#4a6c9c", opacity=0.85)
        # armored forearm / gauntlet with icy cuff
        opath(L, "M 60 142 L 82 140 L 86 158 L 70 168 L 58 158 Z", arm, OL, 2.4)
        L.poly([(61, 144), (72, 143), (76, 148), (62, 152)], fill=ice, opacity=0.9)
        L.poly([(64, 152), (72, 150), (78, 156), (68, 162)], fill="#3e5e8e", opacity=0.9)
        # clawed fingers gripping the hilt
        for k in range(3):
            fx = 66 + k * 5.5
            fy = 153 - k * 2.0
            oell(L, fx, fy, 4.2, 5.4, "#2e486e", OL, 1.8, rot=20)
            L.circle(fx - 0.5, fy + 4.0, 2.0, fill=ice_l)
        # spiked pauldron (screen-left)
        opath(L, "M 80 106 C 88 96 106 96 114 104 C 114 114 106 124 92 126 C 84 122 80 114 80 106 Z", arm_l, OL, 2.6)
        L.path("M 82 106 C 90 98 104 98 112 105 C 104 104 94 106 86 116 Z", fill="#5a84b8", opacity=0.95)
        L.path("M 84 116 C 94 122 106 118 112 108", fill=None, stroke=OL, sw=2.0, opacity=0.75)
        ice_shard_s(L, 84, 106, 14, 34, ice, ice_l, ice_d, lean=-8, sw=2.0)
        ice_shard_s(L, 98, 100, 11, 24, ice, ice_l, ice_d, lean=2, sw=1.8)
    S.over(arm_sword, "arm_sword")

    def arm_free(L):
        # right (screen-right) arm bent outward with clawed gauntlet
        opath(L, "M 166 116 C 176 122 184 134 188 146 L 174 152 C 170 142 164 132 156 126 Z", arm_l, OL, 2.4)
        L.poly([(166, 118), (172, 122), (186, 146), (180, 148)], fill="#4a6c9c", opacity=0.8)
        # forearm gauntlet down-out with ice blade bracer
        opath(L, "M 172 148 L 192 140 L 204 160 L 196 180 L 178 174 Z", arm, OL, 2.4)
        L.poly([(174, 150), (186, 145), (190, 152), (178, 160)], fill=ice, opacity=0.9)
        L.poly([(180, 166), (192, 160), (197, 172), (184, 176)], fill="#3a5684", opacity=0.9)
        ice_shard_s(L, 198, 148, 12, 28, ice, ice_l, ice_d, lean=8, sw=1.8)
        # claw hand
        oell(L, 194, 180, 8.5, 8.0, "#2a446c", OL, 2.2)
        for k in range(3):
            fx = 188 + k * 6
            fy = 188 + (0 if k == 1 else -1.5)
            opoly(L, [(fx - 2.6, fy - 4), (fx + 1.2, fy + 8), (fx + 3.4, fy - 3)], ice, OL, 1.6)
        # spiked pauldron (screen-right)
        opath(L, "M 142 106 C 150 96 168 96 176 106 C 176 116 170 124 158 126 C 148 122 142 114 142 106 Z", arm_l, OL, 2.6)
        L.path("M 144 106 C 152 98 166 98 174 106 C 166 104 154 106 146 116 Z", fill="#5078ac", opacity=0.9)
        L.path("M 146 116 C 156 122 168 118 174 108", fill=None, stroke=OL, sw=2.0, opacity=0.75)
        ice_shard_s(L, 172, 106, 14, 36, ice, ice_l, ice_d, lean=8, sw=2.0)
        ice_shard_s(L, 158, 100, 11, 26, ice, ice_l, ice_d, lean=-2, sw=1.8)
    S.over(arm_free, "arm_free")

    # ---- head, face, hair, crown ---------------------------------------------------------
    def head(L):
        # neck shadow
        L.rect(120, 98, 16, 12, fill=skin_dp, stroke=OL, sw=2.0)
        # face (gaunt)
        opath(L, "M 128 50 C 104 50 93 68 93 86 C 93 100 104 114 128 120 C 152 114 163 100 163 86 C 163 68 152 50 128 50 Z", skin, OL, 2.6)
        # shading: temple & cheek hollows (right side darker)
        L.path("M 156 72 C 162 82 162 98 150 108 C 144 114 136 117 128 119 C 142 110 152 100 154 82 Z", fill=skin_sh, opacity=0.85)
        L.path("M 97 90 C 102 98 108 102 112 104 C 106 106 100 102 96 96 Z", fill=skin_sh, opacity=0.7)
        L.path("M 159 90 C 154 98 148 102 144 104 C 150 106 156 102 160 96 Z", fill=skin_sh, opacity=0.75)
        L.path("M 96 82 C 104 76 114 74 128 74 C 142 74 152 76 160 82 L 160 70 L 96 70 Z", fill=skin_sh, opacity=0.6)
        # eye socket darkness
        L.ellipse(113, 88, 13, 7, fill=skin_dp, opacity=0.55, rot=-4)
        L.ellipse(143, 88, 13, 7, fill=skin_dp, opacity=0.55, rot=4)
        # cracks
        L.path("M 120 66 L 116 72 L 122 76 L 118 82", fill=None, stroke=skin_dp, sw=1.8, opacity=0.75)
        L.path("M 146 68 L 151 74 L 146 78", fill=None, stroke=skin_dp, sw=1.8, opacity=0.7)
        L.path("M 100 92 L 104 98 L 100 104", fill=None, stroke=skin_dp, sw=1.6, opacity=0.65)
        L.line(128, 74, 128, 80, skin_dp, sw=1.6, opacity=0.6)
        L.line(124, 78, 124, 84, skin_dp, sw=1.4, opacity=0.55)
        L.line(132, 78, 132, 84, skin_dp, sw=1.4, opacity=0.55)
    S.over(head, "head")

    def eyes(L):
        # glowing hollow eyes (custom: bright slit-like orbs)
        for (ex, s) in [(113, -1), (143, 1)]:
            L.path(f"M {ex - 10:.1f} 88 Q {ex:.1f} 80 {ex + 10:.1f} 86.5 Q {ex + 2:.1f} 94 {ex - 9:.1f} 91 Z", fill="#122844")
            L.ellipse(ex, 87.5, 6.4, 4.8, fill="#3ab8f0")
            L.ellipse(ex, 87.5, 4.4, 3.4, fill="#bff4ff")
            L.circle(ex - 1.5, 86.5, 1.9, fill="#ffffff")
            # dark angular upper lid
            L.path(f"M {ex - 11:.1f} 87.5 Q {ex - 1:.1f} 79 {ex + 11:.1f} 86.5 L {ex + 10:.1f} 89.5 Q {ex:.1f} 83.5 {ex - 9:.1f} 90 Z", fill="#0a1628")
            # fierce brow
            L.path(f"M {ex - s * 11:.1f} 79.5 L {ex + s * 12:.1f} 73.5 L {ex + s * 12:.1f} 77.5 L {ex - s * 9:.1f} 83 Z", fill="#7f9cc2", stroke=OL, sw=1.4)
        # nose (gaunt) & grim mouth
        L.path("M 127 96 L 130 100 L 125 101", fill=None, stroke=skin_dp, sw=1.8, opacity=0.8)
        L.path("M 119 107 Q 128 103 137 107", fill=None, stroke="#16243c", sw=2.4)
        L.path("M 122 111 Q 128 113 134 111", fill=None, stroke=skin_dp, sw=1.6, opacity=0.7)
        # jaw crack
        L.path("M 132 112 L 130 118", fill=None, stroke=skin_dp, sw=1.4, opacity=0.6)
    S.over(eyes, "eyes")

    def hair_front(L):
        # grey-white mane strands framing the face
        opath(L, "M 93 78 C 84 94 82 112 86 134 C 90 118 92 106 98 94 Z", hair_b, OL, 2.2)
        L.poly([(90, 86), (92, 100), (88, 126), (86, 102)], fill=hair_l, opacity=0.9)
        opath(L, "M 163 78 C 172 94 174 112 170 134 C 166 118 164 106 158 94 Z", hair_b, OL, 2.2)
        L.poly([(162, 90), (164, 118), (168, 100)], fill=hair_d, opacity=0.85)
        # thin strands falling over forehead
        for (d, sw) in [("M 104 62 C 100 68 100 76 104 82", 2.2), ("M 152 62 C 156 68 156 76 152 82", 2.2), ("M 128 56 C 126 62 126 68 128 72", 1.8)]:
            L.path(d, fill=None, stroke=hair_b, sw=sw + 1.2)
            L.path(d, fill=None, stroke=hair_l, sw=sw * 0.45, opacity=0.85)
        # hair base above brow
        opath(L, "M 90 86 C 88 62 104 44 128 44 C 152 44 168 62 166 86 C 158 74 146 66 134 64 C 124 64 108 70 90 86 Z", hair_b, OL, 2.4)
        L.path("M 100 60 C 110 50 122 47 134 48", fill=None, stroke=hair_l, sw=2.8, opacity=0.85)
    S.over(hair_front, "hair_front")

    def crown(L):
        # dark frost band across the brow
        band = "M 90 72 C 102 62 116 58 128 58 C 140 58 154 62 166 72 L 164 80 C 152 72 140 68 128 68 C 116 68 104 72 92 80 Z"
        opath(L, band, "#1c2e4e", OL, 2.4)
        L.path("M 92 76 C 104 67 116 63 128 63", fill=None, stroke="#8ac8f0", sw=1.8, opacity=0.9)
        # jagged icicle crown spikes: tallest at center
        spikes = [(128, 62, 13, 44, 2), (116, 63, 11, 31, -5), (140, 63, 11, 33, 5), (104, 67, 10, 24, -7), (152, 67, 10, 25, 7),
                  (94, 72, 8, 17, -5), (162, 72, 8, 18, 5)]
        for (x, by, wd, hh, ln) in spikes:
            ice_shard_s(L, x, by, wd, hh, ice, ice_l, ice_d, lean=ln, sw=2.0)
        # central gem
        opoly(L, [(128, 66), (133, 72), (128, 80), (123, 72)], "#4ac0f0", OL, 1.6)
        L.circle(126.5, 70.5, 1.6, fill="#ffffff", opacity=0.9)
    S.over(crown, "crown")

    # ---- foreground frost sparkles & ice motes --------------------------------------------
    def sparkle(L):
        rnd = random.Random(9001)
        for (x, y, r, op) in [(46, 64, 6.0, 0.85), (214, 78, 5.5, 0.8), (30, 144, 5.0, 0.7), (230, 170, 5.0, 0.75), (70, 246 - 60, 4.5, 0.7),
                              (196, 44, 4.5, 0.75), (40, 200, 4.0, 0.6), (232, 118, 4.0, 0.65)]:
            snow_flake(L, x, y, r, color="#dff4ff", opacity=op, sw=1.5, rot=0.3)
        for _ in range(26):
            x = rnd.uniform(18, 238)
            y = rnd.uniform(22, 236)
            L.circle(x, y, rnd.uniform(0.8, 1.9), fill=rnd.choice(["#ffffff", "#bfeeff", "#8fdcff"]), opacity=rnd.uniform(0.45, 0.9))
        for (x, y) in [(128, 16), (66, 170), (206, 140)]:
            L.line(x - 4, y, x + 4, y, "#ffffff", sw=1.5, opacity=0.85)
            L.line(x, y - 4, x, y + 4, "#ffffff", sw=1.5, opacity=0.85)
    S.over(sparkle, "sparkles")

    # eye + crown + chest glows on top (subtle additive)
    def hot(L):
        L.circle(113, 87.5, 5.0, fill="#bff4ff", opacity=0.55)
        L.circle(143, 87.5, 5.0, fill="#bff4ff", opacity=0.55)
        L.circle(128, 128, 5.5, fill="#bff4ff", opacity=0.6)
    S.glow_under(hot, "hot_glow", 4.5, opacity=0.9)
    # scale 0.9 so the full figure including icicle crown lands near 205px tall (feet at y~247)
    return S.save(scale=0.9, bottom=248)


def moon_crescent(L, cx, cy, r, rot=0.0, fill="#e8eefc", stroke=OUTLINE, sw=2.0, inner_shift=0.45, inner_r=0.84, points=22, tip_span=0.62):
    """Crescent moon polygon; the opening faces the `rot` direction (degrees, screen coords)."""
    rot_r = math.radians(rot)
    # outer arc spans the opposite side of the opening
    a_mid = rot_r + math.pi
    span = math.pi * tip_span
    outer = []
    for i in range(points + 1):
        a = a_mid - span + 2 * span * i / points
        outer.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    icx = cx + math.cos(rot_r) * r * inner_shift
    icy = cy + math.sin(rot_r) * r * inner_shift
    inner = []
    for i in range(points + 1):
        a = a_mid + span - 2 * span * i / points
        inner.append((icx + math.cos(a) * r * inner_r, icy + math.sin(a) * r * inner_r))
    L.poly(outer + inner, fill=fill, stroke=stroke, sw=sw)
    return outer, inner


def star4(L, x, y, r, fill="#ffffff", opacity=0.95, stroke=None, sw=0.0):
    L.poly([(x, y - r), (x + r * 0.28, y - r * 0.28), (x + r, y), (x + r * 0.28, y + r * 0.28),
            (x, y + r), (x - r * 0.28, y + r * 0.28), (x - r, y), (x - r * 0.28, y - r * 0.28)], fill=fill, opacity=opacity, stroke=stroke, sw=sw)


def sparkle_field(L, specs, color="#e8f0ff", glow_color=None):
    for (x, y, r, op) in specs:
        if glow_color:
            L.circle(x, y, r * 2.4, fill=glow_color, opacity=op * 0.25)
        star4(L, x, y, r, fill=color, opacity=op)
        L.line(x - r * 1.6, y, x + r * 1.6, y, color, sw=max(1.0, r * 0.22), opacity=op * 0.6)
        L.line(x, y - r * 1.6, x, y + r * 1.6, color, sw=max(1.0, r * 0.22), opacity=op * 0.6)


# ============================================================================
# unit_seren - night ranger heroine with moonlit bow and hooded navy cloak
# ============================================================================
def unit_seren():
    S = SpriteCanvas("unit_seren")
    OL = "#101a30"
    cloak, cloak_l, cloak_d = "#1b3352", "#2f5884", "#0c1a2e"
    hair_b, hair_l, hair_h, hair_d = "#d2deee", "#eef5ff", "#ffffff", "#8ea4c8"
    leather, leather_l, leather_d = "#5c3e2c", "#8c6446", "#3a2418"
    steel, steel_l, steel_d = "#aebfd6", "#e8f0fa", "#62789a"
    skin, skin_sh = "#f3e6e8", "#c4c4dc"

    def glow_back(L):
        L.ellipse(186, 132, 34, 66, fill="#6aa8f0", opacity=0.55, rot=8)
        L.ellipse(128, 76, 52, 52, fill="#9fc8ff", opacity=0.42)
        L.ellipse(128, 140, 84, 102, fill="#3f78d0", opacity=0.22)
    S.glow_under(glow_back, "glow_back", 12)

    # ---- cloak flowing to screen-left -----------------------------------------
    def cape(L):
        d = "M 104 108 C 78 118 54 150 40 198 C 54 190 62 200 70 210 C 82 192 94 180 110 170 Z"
        opath(L, d, cloak, OL, 2.6)
        L.path("M 102 112 C 82 126 62 154 50 192 C 60 166 80 140 104 124 Z", fill=cloak_l, opacity=0.9)
        L.path("M 88 158 C 80 174 74 188 68 202", fill=None, stroke=cloak_d, sw=2.2, opacity=0.7)
        L.polyline([(40, 198), (54, 190), (62, 200), (70, 210)], stroke="#9fd0ff", sw=1.8, opacity=0.6)
    S.over(cape, "cape")

    # ---- quiver + arrows over screen-left shoulder -----------------------------
    def quiver(L):
        # arrow shafts & fletchings behind the shoulder
        for (x0, y0, x1, y1) in [(78, 112, 58, 68), (86, 106, 76, 58), (94, 104, 98, 60)]:
            L.line(x0, y0, x1, y1, OL, sw=4.4)
            L.line(x0, y0, x1, y1, "#c9b58c", sw=2.2)
            # fletching: two feather vanes near the top
            dx, dy = x1 - x0, y1 - y0
            ln = math.hypot(dx, dy)
            ux, uy = dx / ln, dy / ln
            px, py = -uy, ux
            for s in (-1, 1):
                ax, ay = x1 - ux * 22, y1 - uy * 22
                bx, by = x1 - ux * 2, y1 - uy * 2
                L.poly([(ax, ay), (bx + s * px * 8, by + s * py * 8), (ax + s * px * 9, ay + s * py * 9 + 3), (ax - ux * 4, ay - uy * 4)],
                       fill="#8fc0f0" if s > 0 else "#3f6aa8", stroke=OL, sw=1.8)
                L.line(ax, ay, bx, by, OL, sw=1.4, opacity=0.6)
        # quiver body on her back
        q = [(70, 116), (92, 106), (106, 156), (84, 166)]
        opoly(L, q, leather, OL, 2.4)
        L.poly([(72, 118), (82, 114), (94, 160), (86, 163)], fill=leather_l, opacity=0.85)
        L.poly([(86, 109), (92, 107), (105, 156), (98, 158)], fill=leather_d, opacity=0.7)
        L.line(70, 122, 94, 111, "#c8d6ea", sw=2.6, opacity=0.9)
        L.line(80, 138, 100, 130, leather_d, sw=2.0, opacity=0.7)
        L.circle(84, 128, 2.8, fill="#dfe8f5")
    S.over(quiver, "quiver")

    # ---- back hair under hood ---------------------------------------------------
    def back_hair(L):
        d = ("M 94 84 C 82 104 76 136 80 170 C 88 162 94 168 100 178 C 104 160 108 146 112 134 L 144 134 "
             "C 148 146 152 160 156 178 C 162 168 168 162 176 170 C 180 136 174 104 162 84 Z")
        opath(L, d, hair_b, OL, 2.6)
        L.path("M 92 98 C 86 122 84 146 88 164 C 92 146 94 122 100 100 Z", fill=hair_l, opacity=0.9)
        L.path("M 164 98 C 170 122 172 146 168 164 C 164 146 162 122 156 100 Z", fill=hair_d, opacity=0.75)
        L.path("M 100 112 C 96 130 96 150 100 166", fill=None, stroke=hair_d, sw=1.8, opacity=0.6)
    S.over(back_hair, "back_hair")

    # ---- legs, tall leather boots ------------------------------------------------
    def legs(L):
        legc, leg_l = "#23385c", "#365582"
        # left leg
        opoly(L, [(108, 160), (126, 160), (122, 192), (101, 192)], legc, OL, 2.4)
        L.poly([(108, 162), (114, 162), (109, 190), (102, 190)], fill=leg_l, opacity=0.9)
        opoly(L, [(99, 190), (123, 190), (117, 228), (96, 228)], leather, OL, 2.4)
        L.poly([(100, 192), (108, 192), (104, 226), (97, 226)], fill=leather_l, opacity=0.9)
        L.poly([(116, 192), (122, 192), (116, 226), (110, 226)], fill=leather_d, opacity=0.7)
        L.line(98, 204, 120, 204, "#d2dcee", sw=2.0, opacity=0.85)
        L.line(97, 216, 118, 216, "#d2dcee", sw=1.8, opacity=0.75)
        oell(L, 112, 191, 11, 8, "#2f5584" if False else leather_l, OL, 2.2)
        L.poly([(112, 186), (117, 192), (112, 196), (107, 192)], fill="#8fc4f4")
        opath(L, "M 97 226 L 117 226 L 121 236 C 122 240 118 242 112 242 L 88 242 C 80 242 80 236 86 232 Z", leather_d, OL, 2.4)
        L.path("M 98 228 L 114 228 L 112 234 L 94 234 Z", fill=leather, opacity=0.95)
        # right leg
        opoly(L, [(130, 160), (148, 160), (155, 192), (134, 192)], legc, OL, 2.4)
        L.poly([(130, 162), (137, 162), (140, 190), (134, 190)], fill=leg_l, opacity=0.85)
        opoly(L, [(133, 190), (157, 190), (160, 228), (139, 228)], leather, OL, 2.4)
        L.poly([(134, 192), (142, 192), (146, 226), (140, 226)], fill=leather_l, opacity=0.88)
        L.poly([(150, 192), (156, 192), (160, 226), (154, 226)], fill=leather_d, opacity=0.75)
        L.line(136, 204, 158, 204, "#d2dcee", sw=2.0, opacity=0.85)
        L.line(138, 216, 159, 216, "#d2dcee", sw=1.8, opacity=0.75)
        oell(L, 145, 191, 11, 8, leather_l, OL, 2.2)
        L.poly([(145, 186), (150, 192), (145, 196), (140, 192)], fill="#8fc4f4")
        opath(L, "M 139 226 L 159 226 L 170 232 C 176 236 176 242 168 242 L 144 242 C 138 242 134 240 135 236 Z", leather_d, OL, 2.4)
        L.path("M 142 228 L 158 228 L 162 234 L 144 234 Z", fill=leather, opacity=0.95)
    S.over(legs, "legs")

    # ---- tunic skirt & belt --------------------------------------------------------
    def skirt(L):
        opath(L, "M 100 150 L 156 150 L 163 182 L 142 194 L 128 182 L 114 194 L 93 182 Z", cloak, OL, 2.4)
        L.path("M 100 152 L 114 152 L 106 188 L 95 182 Z", fill=cloak_l, opacity=0.85)
        L.path("M 142 152 L 156 152 L 162 180 L 150 190 Z", fill=cloak_d, opacity=0.7)
        # front tail panel with silver trim + crescent
        opath(L, "M 115 152 L 141 152 L 144 188 L 128 200 L 112 188 Z", "#2a4a70", OL, 2.4)
        L.poly([(115, 154), (124, 154), (122, 190), (113, 187)], fill="#4a7aa8", opacity=0.8)
        L.polyline([(114, 154), (112, 188), (128, 199), (144, 188), (142, 154)], stroke="#d4e2f4", sw=2.0, opacity=0.9)
        moon_crescent(L, 128, 174, 8, rot=-35, fill="#e2ecfa", stroke=OL, sw=1.6)
        # hip pouch (screen-right)
        opath(L, "M 148 160 C 156 158 162 164 162 176 C 158 182 150 182 146 176 Z", leather_l, OL, 2.2)
        L.line(148, 166, 160, 166, leather_d, sw=2.0, opacity=0.8)
        L.circle(154, 166, 2.4, fill="#dfe8f5")
    S.over(skirt, "skirt")

    # ---- torso: leather jerkin + cross strap + crescent clasp -----------------------
    def torso(L):
        opath(L, "M 104 108 C 113 100 143 100 152 108 C 157 122 154 140 146 150 L 110 150 C 102 140 99 122 104 108 Z", "#2a4a70", OL, 2.6)
        L.path("M 106 110 C 113 103 124 102 128 102 L 128 148 L 111 148 C 104 138 102 122 106 110 Z", fill="#4a7aa8", opacity=0.75)
        # leather chest panel
        opath(L, "M 114 112 L 142 112 L 144 148 L 112 148 Z", leather, OL, 2.0)
        L.poly([(115, 114), (124, 114), (122, 146), (113, 146)], fill=leather_l, opacity=0.85)
        L.poly([(134, 114), (141, 114), (143, 146), (136, 146)], fill=leather_d, opacity=0.6)
        # silver lacing
        for k in range(4):
            yy = 116 + k * 8
            L.line(128, yy, 128, yy + 5, "#d4e0f0", sw=1.6, opacity=0.9)
        # cross strap
        L.poly([(108, 110), (118, 108), (150, 142), (146, 150), (140, 144)], fill=leather_d, stroke=OL, sw=1.8)
        L.poly([(111, 110), (116, 109), (148, 143), (145, 146)], fill=leather_l, opacity=0.7)
        L.circle(124, 128, 3.2, fill="#dfe8f5", stroke=OL, sw=1.4)
        # crescent clasp at collar
        moon_crescent(L, 128, 110, 9, rot=-90, fill="#e6eefb", stroke=OL, sw=1.8)
        # belt
        opoly(L, [(104, 146), (152, 146), (153, 156), (103, 156)], leather_d, OL, 2.2)
        L.line(106, 149, 150, 149, "#a87c56", sw=1.6, opacity=0.6)
        oell(L, 128, 151, 8, 6, "#e4ecf8", OL, 2.0)
        moon_crescent(L, 128, 151, 5, rot=-60, fill="#3f78c0", stroke=None, sw=0)
    S.over(torso, "torso")

    # ---- left arm (screen-left, lowered, gloved) -------------------------------------
    def arm_left(L):
        opath(L, "M 98 116 C 90 126 84 142 82 154 L 95 158 C 98 146 102 132 105 122 Z", "#233c62", OL, 2.2)
        L.poly([(96, 118), (101, 121), (96, 155), (90, 154)], fill="#3a6296", opacity=0.8)
        opath(L, "M 82 152 L 96 156 C 92 168 86 178 80 184 L 68 178 C 74 170 78 160 82 152 Z", leather, OL, 2.4)
        L.poly([(82, 154), (88, 156), (80, 180), (71, 177)], fill=leather_l, opacity=0.9)
        L.line(74, 166, 88, 172, "#d4e0f0", sw=2.0, opacity=0.9)
        oell(L, 72, 184, 8.5, 8, "#22385c", OL, 2.2)
        L.path("M 67 182 C 70 180 75 180 78 183", fill=None, stroke="#5c84b4", sw=1.8, opacity=0.8)
    S.over(arm_left, "arm_left")

    # ---- bow + right arm ------------------------------------------------------------
    def bow(L):
        # recurve bow on screen-right, grip at (188, 132)
        top_tip, bot_tip = (168, 48), (170, 216)
        d_bow = "M 162 46 C 168 48 170 54 172 62 C 192 82 202 108 196 134 C 202 160 192 190 176 208 C 174 212 172 216 170 220"
        L.path(d_bow, fill=None, stroke=OL, sw=9.0)
        L.path(d_bow, fill=None, stroke="#3e6c9a", sw=5.2)
        L.path("M 163 48 C 194 74 203 108 196 134 C 203 160 194 188 176 206", fill=None, stroke="#9fd8ff", sw=1.8, opacity=0.9)
        # recurved tip curls
        L.path("M 162 46 C 156 42 150 44 148 50", fill=None, stroke=OL, sw=4.4)
        L.path("M 162 46 C 156 42 150 44 148 50", fill=None, stroke="#5c94c8", sw=2.0)
        L.path("M 170 220 C 176 224 182 222 184 216", fill=None, stroke=OL, sw=4.4)
        L.path("M 170 220 C 176 224 182 222 184 216", fill=None, stroke="#5c94c8", sw=2.0)
        # bowstring
        L.line(150, 50, 182, 218, "#dfe8f8", sw=1.5, opacity=0.9)
        # grip wrap
        for k in range(4):
            L.line(190 - k * 0.4, 124 + k * 5.5, 198, 122 + k * 5.5, OL, sw=2.2, opacity=0.85)
        L.line(193, 124, 193, 142, "#e0b050", sw=2.4)
        # right upper arm (navy sleeve)
        opath(L, "M 152 118 C 162 118 172 124 180 134 L 172 146 C 164 138 156 132 150 126 Z", "#233c62", OL, 2.2)
        L.poly([(154, 120), (160, 122), (174, 140), (169, 144)], fill="#3a6296", opacity=0.8)
        # leather bracer forearm
        opath(L, "M 170 140 L 184 130 L 194 126 L 198 136 C 192 146 184 150 176 150 Z", leather, OL, 2.4)
        L.poly([(172, 141), (184, 132), (192, 128), (194, 130), (182, 140), (175, 147)], fill=leather_l, opacity=0.9)
        L.line(176, 142, 190, 132, "#d4e0f0", sw=2.0, opacity=0.9)
        # gloved hand gripping bow
        oell(L, 187, 132, 8.5, 8.0, "#22385c", OL, 2.2)
        L.path("M 181 128 C 185 125 191 126 194 130", fill=None, stroke="#6c94c4", sw=2.0, opacity=0.85)
        L.path("M 181 133 C 185 131 190 131 193 134", fill=None, stroke="#6c94c4", sw=1.6, opacity=0.7)
        # moon charm dangling from top limb
        L.line(178, 68, 178, 78, "#dfe8f8", sw=1.4)
        moon_crescent(L, 178, 83, 5.5, rot=-100, fill="#eaf2ff", stroke=OL, sw=1.6)
    S.over(bow, "bow")

    # ---- hood (outer shape + dark lining drawn behind the head) ----------------------------
    def hood_back(L):
        d = ("M 84 106 C 80 78 94 44 128 34 C 162 44 176 78 172 106 C 168 130 158 148 142 156 L 114 156 "
             "C 98 148 88 130 84 106 Z")
        opath(L, d, cloak, OL, 2.6)
        # lit left side & top of hood
        L.path("M 86 104 C 84 78 96 48 126 36 C 106 50 96 78 98 106 C 100 126 108 142 122 152 L 114 154 C 98 146 88 128 86 104 Z", fill=cloak_l, opacity=0.9)
        # inner hood shadow ring around the face
        opath(L, "M 96 100 C 94 74 106 51 128 43 C 150 51 162 74 160 100 C 158 120 147 134 128 138 C 109 134 98 120 96 100 Z", cloak_d, OL, 2.4)
        # hood crease lines
        L.path("M 104 50 C 98 66 94 84 96 104", fill=None, stroke=cloak_d, sw=2.0, opacity=0.55)
        L.path("M 152 50 C 158 66 162 84 160 104", fill=None, stroke=cloak_d, sw=2.0, opacity=0.6)
    S.over(hood_back, "hood_back")

    # ---- head, face, hair, hood ---------------------------------------------------------
    def head(L):
        L.rect(121, 98, 14, 12, fill=skin_sh, stroke=OL, sw=2.0)
        opath(L, "M 128 50 C 103 50 92 68 92 86 C 92 100 104 113 128 117 C 152 113 164 100 164 86 C 164 68 153 50 128 50 Z", skin, OL, 2.6)
        L.path("M 156 72 C 162 82 162 96 152 106 C 146 112 138 115 128 116 C 142 108 152 98 154 82 Z", fill=skin_sh, opacity=0.8)
        L.path("M 96 82 C 104 76 114 74 128 74 C 142 74 152 76 160 82 L 160 70 L 96 70 Z", fill=skin_sh, opacity=0.55)
        L.ellipse(103, 97, 7, 3.6, fill="#f09aa8", opacity=0.45)
        L.ellipse(153, 97, 7, 3.6, fill="#f09aa8", opacity=0.45)
        # cool moonlit eyes
        draw_eye(L, 113, 87, -1, "#5a7ad8", "#c8dcff", "#25357a", lash="#141c36", ew=11.5, eh=9.0, tilt=1.8, sharp=1.0, pupil="#101840", iris_r=7.6, white="#f4f6fc")
        draw_eye(L, 143, 87, 1, "#5a7ad8", "#c8dcff", "#25357a", lash="#141c36", ew=11.5, eh=9.0, tilt=1.8, sharp=1.0, pupil="#101840", iris_r=7.6, white="#f4f6fc")
        L.path("M 103 75 Q 112 71 122 75", fill=None, stroke="#8298bc", sw=2.0, opacity=0.9)
        L.path("M 134 75 Q 144 71 153 75", fill=None, stroke="#8298bc", sw=2.0, opacity=0.9)
        L.line(128, 95, 127, 97.5, "#b48a9c", sw=1.4, opacity=0.8)
        L.path("M 122 104 Q 128 107.5 135 104", fill=None, stroke="#9a5a70", sw=2.0)
    S.over(head, "head")

    def hood(L):
        # hood rim trim & moonlit edging drawn over the face/hair boundary (no fill over the face)
        L.path("M 86 96 C 84 76 96 48 126 36 C 108 48 98 74 98 96", fill=None, stroke="#7fb4e0", sw=2.6, opacity=0.85)
        L.path("M 98 102 C 96 112 100 126 108 138", fill=None, stroke="#c8d8ee", sw=2.2, opacity=0.8)
        L.path("M 160 100 C 161 112 156 126 148 138", fill=None, stroke="#c8d8ee", sw=2.2, opacity=0.8)
        L.path("M 98 96 C 97 74 108 54 128 46 C 148 54 159 74 158 96", fill=None, stroke="#c8d8ee", sw=2.0, opacity=0.85)
        # crescent pin on hood
        moon_crescent(L, 102, 62, 6.5, rot=-140, fill="#e8f0fc", stroke=OL, sw=1.8)
        L.circle(102, 62, 6, fill="#8fc4ff", opacity=0.25)
    S.over(hood, "hood")

    def hair_front(L):
        # silver-white bangs spilling from the hood across the forehead
        opath(L, "M 97 82 C 102 66 114 56 128 54 C 142 56 154 66 159 82 C 152 76 144 72 136 72 C 140 78 142 84 142 90 C 136 80 128 74 120 72 C 122 80 122 86 120 92 C 114 82 108 76 102 74 C 100 78 98 80 97 82 Z", hair_b, OL, 2.2)
        L.poly([(104, 72), (114, 62), (126, 58), (118, 68), (110, 78)], fill=hair_l, opacity=0.95)
        L.poly([(128, 58), (140, 64), (150, 76), (140, 72), (130, 70)], fill=hair_l, opacity=0.9)
        L.poly([(118, 72), (130, 68), (140, 76), (132, 80), (122, 84)], fill=hair_b, opacity=1.0)
        # long side locks framing cheeks and falling over the cloak
        opath(L, "M 95 86 C 88 100 86 118 90 140 C 94 150 98 152 102 146 C 98 128 98 108 102 92 Z", hair_b, OL, 2.2)
        L.poly([(94, 92), (96, 110), (94, 132), (90, 140), (90, 110)], fill=hair_l, opacity=0.95)
        opath(L, "M 161 86 C 168 100 170 118 166 140 C 162 150 158 152 154 146 C 158 128 158 108 154 92 Z", hair_b, OL, 2.2)
        L.poly([(161, 96), (162, 120), (160, 142), (166, 132), (168, 108)], fill=hair_d, opacity=0.85)
        L.path("M 104 80 C 110 72 120 66 128 64", fill=None, stroke=hair_h, sw=2.6, opacity=0.9)
    S.over(hair_front, "hair_front")

    # ---- moon sparkles & motes ------------------------------------------------------------
    def sparkles(L):
        sparkle_field(L, [(46, 56, 6.5, 0.9), (232, 104, 5.5, 0.85), (34, 128, 4.5, 0.75), (224, 188, 5.0, 0.8), (58, 222, 4.5, 0.7), (150, 26, 4.0, 0.75), (206, 36, 3.6, 0.7)],
                      color="#eaf2ff", glow_color="#8fc4ff")
        rnd = random.Random(9002)
        for _ in range(22):
            x = rnd.uniform(20, 238)
            y = rnd.uniform(22, 236)
            L.circle(x, y, rnd.uniform(0.8, 1.8), fill=rnd.choice(["#ffffff", "#cfe4ff", "#9fc8ff"]), opacity=rnd.uniform(0.4, 0.9))
    S.over(sparkles, "sparkles")
    S.glow_under(lambda L: L.circle(178, 82, 10, fill="#dff0ff", opacity=0.5) and L.circle(186, 132, 16, fill="#bfe4ff", opacity=0.5), "front_glow", 5)
    return S.save()


# ============================================================================
# unit_draven - lantern warden with glowing lantern-spear, blue/gold cloak
# ============================================================================
def unit_draven():
    S = SpriteCanvas("unit_draven")
    OL = "#101a2c"
    steel, steel_l, steel_h, steel_d = "#8aa4c6", "#c6d8ee", "#f0f6fd", "#455f8a"
    blue, blue_l, blue_d = "#2a4e90", "#4c7cc4", "#152f5c"
    gold, gold_l, gold_d = "#d8a848", "#f6d987", "#8a6424"
    skin, skin_sh, skin_dp, skin_hi = "#efc39c", "#c08c6c", "#96624c", "#ffe0c2"
    hair_b, hair_l, hair_d, hair_g = "#4a3a30", "#6e5644", "#2c211b", "#9a989e"
    lash = "#241a16"

    # ---- glow behind: lantern halo + warm/cool aura ---------------------------------
    def glow_back(L):
        L.ellipse(170, 96, 46, 46, fill="#ffb44a", opacity=0.85)
        L.ellipse(170, 96, 22, 22, fill="#ffe6a0", opacity=0.9)
        L.ellipse(128, 140, 88, 104, fill="#3a66b0", opacity=0.24)
        L.ellipse(200, 190, 30, 62, fill="#ffb44a", opacity=0.25)
    S.glow_under(glow_back, "glow_back", 12)

    # ---- cloak flowing left -------------------------------------------------------------
    def cape(L):
        d = "M 104 106 C 76 116 50 150 36 200 C 52 192 62 202 72 214 C 86 194 98 180 112 170 Z"
        opath(L, d, blue, OL, 2.6)
        L.path("M 102 110 C 80 124 60 154 46 194 C 58 166 80 138 104 122 Z", fill=blue_l, opacity=0.9)
        L.path("M 88 158 C 80 174 74 190 66 206", fill=None, stroke=blue_d, sw=2.2, opacity=0.7)
        # gold hem trim
        L.path("M 36 200 C 52 192 62 202 72 214", fill=None, stroke=gold, sw=3.0, opacity=0.95)
        L.path("M 40 196 C 54 189 62 197 70 206", fill=None, stroke=gold_l, sw=1.2, opacity=0.8)
    S.over(cape, "cape")

    # ---- legs: greaves & steel boots ------------------------------------------------------
    def legs(L):
        # left leg
        opoly(L, [(107, 160), (126, 160), (122, 190), (100, 190)], "#2c406a", OL, 2.4)
        opoly(L, [(99, 190), (123, 190), (117, 228), (96, 228)], steel, OL, 2.4)
        L.poly([(100, 192), (108, 192), (104, 226), (97, 226)], fill=steel_l, opacity=0.95)
        L.poly([(116, 192), (122, 192), (116, 226), (110, 226)], fill=steel_d, opacity=0.8)
        L.line(98, 206, 120, 206, gold, sw=2.4, opacity=0.95)
        oell(L, 112, 190, 12, 9, steel_l, OL, 2.2)
        L.poly([(105, 189), (114, 184), (120, 190), (112, 196)], fill=gold)
        L.poly([(108, 189), (113, 186), (116, 190), (112, 193)], fill=gold_l, opacity=0.9)
        opath(L, "M 97 226 L 117 226 L 121 236 C 122 240 118 242 112 242 L 88 242 C 80 242 80 236 86 232 Z", steel_d, OL, 2.4)
        L.path("M 98 228 L 114 228 L 112 234 L 94 234 Z", fill=steel, opacity=0.95)
        L.path("M 86 236 C 90 234 98 234 104 236", fill=None, stroke=gold, sw=2.2, opacity=0.9)
        # right leg
        opoly(L, [(130, 160), (149, 160), (156, 190), (134, 190)], "#2c406a", OL, 2.4)
        opoly(L, [(133, 190), (157, 190), (160, 228), (139, 228)], steel, OL, 2.4)
        L.poly([(134, 192), (142, 192), (146, 226), (140, 226)], fill=steel_l, opacity=0.9)
        L.poly([(150, 192), (156, 192), (160, 226), (154, 226)], fill=steel_d, opacity=0.82)
        L.line(136, 206, 158, 206, gold, sw=2.4, opacity=0.95)
        oell(L, 145, 190, 12, 9, steel_l, OL, 2.2)
        L.poly([(138, 189), (147, 184), (153, 190), (145, 196)], fill=gold)
        L.poly([(141, 189), (146, 186), (149, 190), (145, 193)], fill=gold_l, opacity=0.9)
        opath(L, "M 139 226 L 159 226 L 170 232 C 176 236 176 242 168 242 L 144 242 C 138 242 134 240 135 236 Z", steel_d, OL, 2.4)
        L.path("M 142 228 L 158 228 L 162 234 L 144 234 Z", fill=steel, opacity=0.95)
        L.path("M 152 236 C 158 234 166 234 170 236", fill=None, stroke=gold, sw=2.2, opacity=0.9)
    S.over(legs, "legs")

    # ---- faulds & tabard -------------------------------------------------------------------
    def skirt(L):
        # blue tabard cloth
        opath(L, "M 100 150 L 156 150 L 162 184 L 144 196 L 128 186 L 112 196 L 94 184 Z", blue, OL, 2.4)
        L.path("M 100 152 L 114 152 L 106 188 L 95 184 Z", fill=blue_l, opacity=0.85)
        L.path("M 142 152 L 156 152 L 162 182 L 150 190 Z", fill=blue_d, opacity=0.7)
        # center tabard panel with gold border + lantern emblem
        opath(L, "M 114 152 L 142 152 L 145 190 L 128 202 L 111 190 Z", "#3a62a2", OL, 2.4)
        L.poly([(114, 154), (123, 154), (121, 192), (112, 189)], fill="#6a94d0", opacity=0.8)
        L.polyline([(113, 154), (111, 190), (128, 201), (145, 190), (143, 154)], stroke=gold, sw=2.4, opacity=0.95)
        # tiny lantern emblem
        L.path("M 128 168 L 136 172 L 136 180 L 128 186 L 120 180 L 120 172 Z", fill=gold, stroke=OL, sw=1.6)
        L.poly([(128, 171), (133, 174), (133, 179), (128, 183), (123, 179), (123, 174)], fill="#ffe49a")
        L.circle(128, 177, 2.2, fill="#ffffff", opacity=0.95)
        # steel faulds with gold edging
        opoly(L, [(100, 150), (125, 154), (122, 176), (93, 170)], steel, OL, 2.4)
        L.poly([(100, 152), (112, 154), (108, 172), (95, 168)], fill=steel_l, opacity=0.95)
        L.polyline([(94, 169), (122, 175)], stroke=gold, sw=2.4, opacity=0.95)
        L.line(96, 160, 123, 165, steel_d, sw=1.8, opacity=0.8)
        opoly(L, [(156, 150), (131, 154), (134, 176), (163, 170)], steel, OL, 2.4)
        L.poly([(150, 152), (155, 151), (161, 168), (152, 172)], fill=steel_d, opacity=0.85)
        L.poly([(135, 155), (146, 153), (148, 166), (137, 172)], fill=steel_l, opacity=0.75)
        L.polyline([(134, 175), (162, 169)], stroke=gold, sw=2.4, opacity=0.95)
        L.line(133, 165, 160, 160, steel_d, sw=1.8, opacity=0.8)
        for (rx, ry) in [(102, 158), (154, 158)]:
            L.circle(rx, ry, 2.6, fill=gold_l)
    S.over(skirt, "skirt")

    # ---- torso: steel-blue breastplate with gold trim --------------------------------------
    def torso(L):
        opath(L, "M 103 108 C 112 100 144 100 153 108 C 158 124 155 142 147 152 L 109 152 C 101 142 98 124 103 108 Z", steel, OL, 2.6)
        L.path("M 105 110 C 112 103 123 102 128 102 L 128 150 L 110 150 C 103 140 101 124 105 110 Z", fill=steel_l, opacity=0.95)
        L.path("M 142 106 C 150 112 155 126 152 140 L 146 150 L 132 150 L 136 108 Z", fill=steel_d, opacity=0.8)
        L.path("M 110 110 C 118 104 138 104 146 110", fill=None, stroke=steel_h, sw=2.6, opacity=0.95)
        # gold band & chest lantern crest
        L.path("M 108 118 C 116 114 140 114 148 118", fill=None, stroke=gold, sw=2.8, opacity=0.95)
        L.path("M 110 144 C 118 148 138 148 146 144", fill=None, stroke=gold, sw=2.6, opacity=0.95)
        L.line(128, 118, 128, 146, steel_d, sw=2.0, opacity=0.7)
        # chest lantern gem
        opoly(L, [(128, 122), (136, 127), (136, 136), (128, 142), (120, 136), (120, 127)], gold, OL, 1.8)
        L.poly([(128, 125), (133, 128.5), (133, 134.5), (128, 138.5), (123, 134.5), (123, 128.5)], fill="#ffe6a0")
        L.circle(128, 132, 2.6, fill="#ffffff", opacity=0.95)
        # belt with gold buckle
        opoly(L, [(104, 146), (152, 146), (153, 157), (103, 157)], "#1f3a68", OL, 2.2)
        L.line(106, 149, 150, 149, "#5c84c0", sw=1.6, opacity=0.6)
        opoly(L, [(121, 145), (135, 145), (137, 152), (128, 158), (119, 152)], gold_l, OL, 2.0)
        L.poly([(125, 147.5), (131, 147.5), (132, 152), (128, 155), (124, 152)], fill=blue)
    S.over(torso, "torso")

    # ---- polearm + lantern + blade (screen-right) ------------------------------------------
    def polearm(L):
        sx = 202
        # shaft
        L.line(sx, 242, sx, 56, OL, sw=8.0)
        L.line(sx, 242, sx, 56, "#4a3a5c" if False else "#5a4636", sw=5.0)
        L.line(sx - 1.3, 242, sx - 1.3, 56, "#a88864", sw=1.8, opacity=0.9)
        # gold bands
        for yy in (206, 158, 112):
            L.rect(sx - 4.6, yy - 3, 9.2, 6, fill=gold, stroke=OL, sw=1.6)
            L.rect(sx - 3.6, yy - 2.2, 3.4, 2.2, fill=gold_l, opacity=0.9)
        # butt cap
        oell(L, sx, 243, 5.2, 5.0, gold, OL, 2.0)
        # spear blade above the lantern bracket
        blade = [(sx - 9, 58), (sx + 9, 58), (sx + 6, 44), (sx, 16), (sx - 6, 44)]
        opoly(L, blade, steel_l, OL, 2.4)
        L.poly([(sx - 7, 56), (sx - 1, 56), (sx, 20), (sx - 4.5, 44)], fill=steel_h, opacity=0.95)
        L.poly([(sx + 2, 56), (sx + 7, 56), (sx + 4.5, 44), (sx, 20)], fill=steel_d, opacity=0.7)
        L.line(sx, 24, sx, 56, "#ffffff", sw=1.6, opacity=0.85)
        # gold collar under blade
        opoly(L, [(sx - 11, 56), (sx + 11, 56), (sx + 8, 64), (sx - 8, 64)], gold, OL, 2.0)
        L.rect(sx - 9, 57, 10, 2.6, fill=gold_l, opacity=0.9)
        # bracket arm extending left for the lantern
        L.path(f"M {sx} 72 C {sx - 10} 68 {sx - 20} 68 {sx - 30} 70", fill=None, stroke=OL, sw=6.0)
        L.path(f"M {sx} 72 C {sx - 10} 68 {sx - 20} 68 {sx - 30} 70", fill=None, stroke=gold, sw=3.2)
        L.path(f"M {sx - 2} 80 C {sx - 12} 88 {sx - 22} 84 {sx - 28} 76", fill=None, stroke=gold, sw=2.2, opacity=0.9)
        # lantern hanging at (lx, ly)
        lx, ly = sx - 30, 96
        L.line(lx, 70, lx, 82, OL, sw=3.2)
        L.line(lx, 70, lx, 82, gold, sw=1.6)
        # lantern top cap & ring
        opoly(L, [(lx - 9, 84), (lx, 78), (lx + 9, 84), (lx + 6, 88), (lx - 6, 88)], gold, OL, 2.0)
        L.circle(lx, 76, 3.2, fill=gold, stroke=OL, sw=1.6)
        # glass body
        opath(L, f"M {lx - 6} 88 L {lx - 10} 96 L {lx - 9} 108 L {lx} 114 L {lx + 9} 108 L {lx + 10} 96 L {lx + 6} 88 Z", "#ffe49a", OL, 2.2)
        L.path(f"M {lx - 6} 89 L {lx - 8.5} 96 L {lx - 7.5} 107 L {lx - 1} 112 L {lx - 2} 90 Z", fill="#fff6d0", opacity=0.95)
        # inner flame
        L.path(f"M {lx} 93 C {lx - 4} 98 {lx - 3.5} 104 {lx} 108 C {lx + 3.5} 104 {lx + 4} 98 {lx} 93 Z", fill="#ffb03a")
        L.path(f"M {lx} 97 C {lx - 2.2} 100 {lx - 2} 104 {lx} 106.5 C {lx + 2} 104 {lx + 2.2} 100 {lx} 97 Z", fill="#ffffff", opacity=0.95)
        # frame bars
        for dx in (-10, 10):
            L.line(lx + dx * 0.94, 90, lx + dx, 107, OL, sw=2.4)
            L.line(lx + dx * 0.94, 90, lx + dx, 107, gold, sw=1.2)
        # bottom finial
        opoly(L, [(lx - 7, 109), (lx + 7, 109), (lx + 4, 115), (lx - 4, 115)], gold, OL, 2.0)
        L.poly([(lx, 115), (lx + 2.5, 121), (lx - 2.5, 121)], fill=gold, stroke=OL, sw=1.6)
        # lantern glow cross (subtle)
        L.circle(lx, 99, 5.5, fill="#fff8dc", opacity=0.85)
    S.over(polearm, "polearm")

    # ---- left arm (screen-left) bent with gauntlet on hip --------------------------------
    def arm_left(L):
        # upper arm sleeve
        opath(L, "M 98 116 C 88 124 82 138 82 150 L 96 154 C 98 142 102 130 106 122 Z", "#2c4c84", OL, 2.2)
        L.poly([(96, 118), (102, 121), (96, 151), (89, 150)], fill="#4c78b8", opacity=0.85)
        # forearm gauntlet bending inward to hip
        opath(L, "M 80 148 L 96 152 L 100 172 L 86 184 L 72 172 Z", steel, OL, 2.4)
        L.poly([(82, 150), (90, 152), (94, 172), (86, 180), (76, 170)], fill=steel_l, opacity=0.92)
        L.line(82, 162, 98, 166, gold, sw=2.2, opacity=0.95)
        L.poly([(72, 172), (86, 184), (100, 172), (98, 180), (84, 190), (68, 178)], fill=gold, stroke=OL, sw=1.8)
        # gloved fist at hip
        oell(L, 88, 188, 9.5, 8.5, "#2c446e", OL, 2.2)
        L.path("M 82 186 C 86 183 92 183 96 187", fill=None, stroke="#6c94c8", sw=1.8, opacity=0.8)
    S.over(arm_left, "arm_left")

    # ---- right arm raised to the polearm + pauldrons ---------------------------------------
    def arm_right(L):
        # upper arm sleeve (screen-right)
        opath(L, "M 154 116 C 166 116 178 124 190 134 L 186 148 C 174 140 162 132 150 126 Z", "#2c4c84", OL, 2.2)
        L.poly([(158, 118), (166, 122), (188, 138), (185, 143)], fill="#4c78b8", opacity=0.85)
        # forearm gauntlet to the shaft
        opath(L, "M 184 136 L 196 126 L 204 132 L 200 148 L 188 150 Z", steel, OL, 2.4)
        L.poly([(186, 137), (196, 128), (200, 131), (192, 140), (188, 148)], fill=steel_l, opacity=0.92)
        L.line(188, 144, 202, 138, gold, sw=2.2, opacity=0.95)
        # hand gripping the polearm at (202, 138)
        oell(L, 200, 138, 8.5, 8.0, "#2c446e", OL, 2.2)
        L.path("M 194 134 C 198 131 203 132 207 136", fill=None, stroke="#6c94c8", sw=2.0, opacity=0.85)
        L.path("M 194 140 C 198 137 203 138 206 141", fill=None, stroke="#6c94c8", sw=1.6, opacity=0.7)
    S.over(arm_right, "arm_right")

    def pauldrons(L):
        # left pauldron (screen-left, lit)
        opath(L, "M 86 106 C 94 96 112 96 120 104 C 120 116 112 126 96 128 C 88 124 84 114 86 106 Z", steel, OL, 2.6)
        L.path("M 88 106 C 96 98 110 98 118 105 C 108 104 98 108 90 118 Z", fill=steel_l, opacity=0.95)
        L.path("M 90 118 C 100 124 112 120 118 110", fill=None, stroke=gold, sw=3.0, opacity=0.95)
        L.path("M 86 110 C 92 102 104 99 114 100", fill=None, stroke=steel_h, sw=2.0, opacity=0.85)
        L.circle(103, 110, 3.4, fill=gold)
        L.circle(102, 109, 1.3, fill=gold_l, opacity=0.9)
        # right pauldron (screen-right, warm-lit from lantern)
        opath(L, "M 138 104 C 146 96 164 96 172 106 C 172 116 166 126 152 128 C 144 124 138 114 138 104 Z", steel, OL, 2.6)
        L.path("M 140 105 C 148 98 162 98 170 105 C 160 104 150 108 142 118 Z", fill=steel_l, opacity=0.9)
        L.path("M 142 118 C 152 124 164 120 170 110", fill=None, stroke=gold, sw=3.0, opacity=0.95)
        L.path("M 166 100 C 170 104 172 112 168 120", fill=None, stroke="#ffd28a", sw=2.4, opacity=0.85)
        L.circle(157, 110, 3.4, fill=gold)
        L.circle(156, 109, 1.3, fill=gold_l, opacity=0.9)
    S.over(pauldrons, "pauldrons")

    # ---- head, face, hair, stubble/beard ----------------------------------------------------
    def head(L):
        L.rect(120, 98, 16, 12, fill=skin_sh, stroke=OL, sw=2.0)
        # squarer jaw for a stalwart man
        opath(L, "M 128 48 C 102 48 91 68 91 86 C 91 102 104 115 128 117 C 152 115 165 102 165 86 C 165 68 154 48 128 48 Z", skin, OL, 2.6)
        L.path("M 157 70 C 163 82 163 98 151 108 C 145 114 137 116 128 117 C 143 109 153 98 155 80 Z", fill=skin_sh, opacity=0.85)
        L.path("M 95 82 C 104 76 114 74 128 74 C 142 74 152 76 161 82 L 161 70 L 95 70 Z", fill=skin_sh, opacity=0.55)
        # warm lantern light on right side of face
        L.path("M 158 80 C 163 90 162 102 152 110 C 158 102 158 90 154 82 Z", fill="#ffcf8a", opacity=0.55)
        # stubble / short beard shading along jaw, chin & upper lip
        L.path("M 96 96 C 100 108 112 117 128 118 C 144 117 156 108 160 96 C 154 104 144 110 128 111 C 112 110 102 104 96 96 Z", fill="#4a3c3c", opacity=0.42)
        L.path("M 112 108 C 118 104 138 104 144 108 C 140 112 134 114 128 114 C 122 114 116 112 112 108 Z", fill="#4a3c3c", opacity=0.5)
        L.path("M 118 100 C 122 97 134 97 138 100 C 132 101 124 101 118 100 Z", fill="#4a3c3c", opacity=0.42)
        rnd = random.Random(9101)
        for _ in range(26):
            x = rnd.uniform(100, 156)
            y = rnd.uniform(96, 115)
            if abs(x - 128) < 16 and y < 103:
                continue
            L.circle(x, y, rnd.uniform(0.6, 1.1), fill="#3a2e2e", opacity=0.35)
        # cheek warmth & scar on left brow
        L.ellipse(102, 97, 6, 3.4, fill="#e08474", opacity=0.4)
        L.ellipse(154, 97, 6, 3.4, fill="#e08474", opacity=0.35)
        L.line(104, 68, 110, 78, "#a8604c", sw=2.0, opacity=0.8)
        # eyes (steel blue)
        draw_eye(L, 113, 87, -1, "#4a7ab0", "#b4e0f4", "#1c3e66", lash=lash, ew=11.2, eh=8.0, tilt=1.2, sharp=1.4, pupil="#101f34", iris_r=7.0, white="#f6f2ee")
        draw_eye(L, 143, 87, 1, "#4a7ab0", "#b4e0f4", "#1c3e66", lash=lash, ew=11.2, eh=8.0, tilt=1.2, sharp=1.4, pupil="#101f34", iris_r=7.0, white="#f6f2ee")
        # thick brows
        L.path("M 100 75 Q 110 69 123 73 L 123 77 Q 111 74 101 79 Z", fill=hair_d)
        L.path("M 133 73 Q 146 69 156 75 L 155 79 Q 145 74 133 77 Z", fill=hair_d)
        # nose & firm mouth
        L.line(128, 94, 127, 99, "#b08266", sw=1.8, opacity=0.85)
        L.path("M 120 105 Q 128 108 136 104.5", fill=None, stroke="#6e4038", sw=2.2)
        L.path("M 123 110 Q 128 112 133 110", fill=None, stroke=skin_sh, sw=1.6, opacity=0.75)
    S.over(head, "head")

    def hair(L):
        # short brown hair with grey temples, side-swept
        opath(L, "M 88 88 C 84 62 100 42 128 42 C 156 42 172 62 168 88 C 162 76 154 68 144 66 C 136 62 122 62 112 66 C 100 70 92 78 88 88 Z", hair_b, OL, 2.6)
        L.path("M 98 66 C 108 52 124 46 144 50 C 128 50 112 58 102 70 Z", fill=hair_l, opacity=0.9)
        # swept fringe locks
        opath(L, "M 98 72 C 108 62 122 56 138 58 C 128 64 118 74 112 86 C 108 78 104 74 98 72 Z", hair_b, OL, 2.2)
        L.poly([(102, 72), (116, 64), (128, 62), (118, 72), (110, 82)], fill=hair_l, opacity=0.85)
        opath(L, "M 140 58 C 150 62 158 70 162 80 C 156 76 150 74 144 74 C 142 68 140 62 140 58 Z", hair_b, OL, 2.0)
        # grey temples
        L.path("M 88 86 C 86 76 90 66 98 60 C 96 70 96 80 98 88 Z", fill=hair_g, opacity=0.85)
        L.path("M 168 86 C 170 76 166 66 158 60 C 160 70 160 80 158 88 Z", fill=hair_g, opacity=0.85)
        # hair strand lines
        L.path("M 106 62 C 118 56 132 56 146 60", fill=None, stroke=hair_d, sw=2.0, opacity=0.55)
        # sideburns
        L.poly([(90, 84), (96, 86), (98, 100), (92, 100)], fill="#4a3c3c")
        L.poly([(166, 84), (160, 86), (158, 100), (164, 100)], fill="#4a3c3c")
    S.over(hair, "hair")

    # ---- warm rim light + lantern sparkles ---------------------------------------------------
    def rim(L):
        # warm light catching the right side of hair, pauldron, arm and boots
        L.path("M 160 58 C 166 66 170 76 168 88", fill=None, stroke="#ffd28a", sw=3.0, opacity=0.8)
        L.path("M 164 100 C 170 106 172 114 168 122", fill=None, stroke="#ffe2a8", sw=2.6, opacity=0.85)
        L.polyline([(48, 192), (58, 160), (78, 128)], stroke="#7fb0f0", sw=2.4, opacity=0.5)
        L.path("M 102 224 C 104 214 106 206 108 200", fill=None, stroke="#bfe0ff", sw=2.0, opacity=0.5)
        # golden dust motes around lantern
        rnd = random.Random(9102)
        for _ in range(22):
            x = 170 + rnd.gauss(0, 22)
            y = 96 + rnd.gauss(0, 26)
            L.circle(x, y, rnd.uniform(0.8, 2.2), fill=rnd.choice(["#ffe6a0", "#ffc868", "#fff2c8"]), opacity=rnd.uniform(0.4, 0.9))
    S.over(rim, "rim", blur=0.5)
    S.glow_under(lambda L: L.circle(172, 98, 12, fill="#fff6d8", opacity=0.55), "lantern_core", 6)
    return S.save()


# ============================================================================
# unit_veil_queen - dusk sorceress monarch with crescent crown, tome & staff
# ============================================================================
def unit_veil_queen():
    S = SpriteCanvas("unit_veil_queen")
    OL = "#0e0822"
    robe, robe_l, robe_h, robe_d = "#241744", "#3e2c78", "#5e4cb0", "#0e0820"
    lining, lining_l = "#5a2c8c", "#8a48c0"
    hair_b, hair_l, hair_h, hair_d = "#221646", "#4a38a0", "#7a62d8", "#110a28"
    silver, silver_l, silver_d = "#a8a4d8", "#e8e4ff", "#5e5a94"
    skin, skin_sh, skin_dp = "#ddd4ee", "#a092c8", "#6e5ea4"

    # ---- glow behind: violet/dusk aura, tome & staff orb glow -------------------------------
    def glow_back(L):
        L.ellipse(128, 132, 96, 108, fill="#6a2ecc", opacity=0.32)
        L.ellipse(70, 140, 44, 48, fill="#c06cff", opacity=0.55)
        L.ellipse(204, 54, 36, 36, fill="#d07cff", opacity=0.7)
        L.ellipse(204, 54, 18, 18, fill="#ffd0a0", opacity=0.6)
        L.ellipse(128, 58, 44, 40, fill="#9a6cff", opacity=0.32)
    S.glow_under(glow_back, "glow_back", 12)

    # ---- tattered mantle/cape behind --------------------------------------------------------
    def cape(L):
        d = ("M 88 104 C 62 120 42 162 28 214 L 46 204 L 56 222 L 72 206 L 86 224 L 100 204 L 110 172 L 146 172 "
             "L 156 204 L 170 224 L 184 206 L 200 222 L 210 204 L 228 214 C 214 162 194 120 168 104 Z")
        opath(L, d, robe, OL, 2.6)
        # lighter lining visible along left sweep & tattered edges
        L.path("M 88 108 C 66 126 48 164 34 206 C 52 164 74 132 98 116 Z", fill=robe_l, opacity=0.9)
        L.path("M 60 156 C 52 174 44 194 36 210 L 46 204 L 54 218 C 60 196 68 174 78 158 Z", fill=lining, opacity=0.55)
        L.path("M 200 156 C 208 174 216 194 224 210 L 210 204 L 202 218 C 196 196 188 174 178 158 Z", fill=lining, opacity=0.45)
        # gold-ish silver hem accents
        L.polyline([(28, 214), (46, 204), (56, 222), (72, 206), (86, 224)], stroke=lining_l, sw=2.0, opacity=0.7)
        L.polyline([(228, 214), (210, 204), (200, 222), (184, 206), (170, 224)], stroke=lining_l, sw=2.0, opacity=0.7)
        # starry specks on the mantle
        rnd = random.Random(9200)
        for _ in range(12):
            x = rnd.choice([rnd.uniform(44, 100), rnd.uniform(156, 212)])
            y = rnd.uniform(130, 210)
            L.circle(x, y, rnd.uniform(0.9, 1.8), fill=lighten("#c8b0ff", 0.2), opacity=rnd.uniform(0.4, 0.85))
    S.over(cape, "cape")

    # ---- long back hair ------------------------------------------------------------------------
    def back_hair(L):
        d = ("M 94 84 C 80 104 72 138 76 172 C 84 164 90 170 96 180 C 102 160 106 146 110 134 L 146 134 "
             "C 150 146 154 160 160 180 C 166 170 172 164 180 172 C 184 138 176 104 162 84 Z")
        opath(L, d, hair_b, OL, 2.6)
        L.path("M 92 98 C 84 122 80 148 84 166 C 90 146 94 122 100 100 Z", fill=hair_l, opacity=0.9)
        L.path("M 164 98 C 172 122 176 148 172 166 C 166 146 162 122 156 100 Z", fill="#3a2a84", opacity=0.8)
        L.path("M 100 112 C 94 132 94 152 98 170", fill=None, stroke=hair_h, sw=1.8, opacity=0.6)
        L.path("M 156 112 C 162 132 162 152 158 170", fill=None, stroke=hair_l, sw=1.8, opacity=0.6)
    S.over(back_hair, "back_hair")

    # ---- long tattered dusk gown ----------------------------------------------------------------
    def gown(L):
        d = ("M 100 150 L 156 150 C 166 174 178 204 190 230 L 174 220 L 164 238 L 150 224 L 138 242 L 128 228 "
             "L 118 242 L 106 224 L 92 238 L 80 220 L 64 230 C 76 204 90 174 100 150 Z")
        opath(L, d, robe, OL, 2.6)
        # lit left panels & shadow right
        L.path("M 102 152 L 118 152 C 110 178 98 206 86 228 L 80 220 L 66 228 C 78 202 92 176 102 152 Z", fill=robe_l, opacity=0.9)
        L.path("M 110 154 C 104 178 94 204 84 224 C 96 198 110 174 120 154 Z", fill=robe_h, opacity=0.55)
        L.path("M 142 152 L 156 152 C 166 176 176 202 186 226 L 174 220 L 166 234 C 156 206 148 178 142 152 Z", fill=robe_d, opacity=0.7)
        # tattered hem highlights with lining color
        L.polyline([(64, 230), (80, 220), (92, 238), (106, 224), (118, 242), (128, 228)], stroke=lining_l, sw=2.2, opacity=0.75)
        L.polyline([(128, 228), (138, 242), (150, 224), (164, 238), (174, 220), (190, 230)], stroke=lining, sw=2.2, opacity=0.75)
        # center front panel with silver trim and dusk star motifs
        opath(L, "M 114 152 L 142 152 L 146 194 L 128 206 L 110 194 Z", "#2e2060", OL, 2.4)
        L.poly([(114, 154), (123, 154), (121, 196), (112, 193)], fill="#4a3890", opacity=0.85)
        L.polyline([(113, 154), (110, 194), (128, 205), (146, 194), (143, 154)], stroke=silver, sw=2.0, opacity=0.9)
        # star/diamond embroidery
        L.poly([(128, 168), (133, 178), (128, 190), (123, 178)], fill=lining_l, stroke=silver_l, sw=1.4)
        circle_pts = []
        star4(L, 128, 178, 5.5, fill=silver_l, opacity=0.95)
        for (sx, sy, r) in [(121, 190, 2.0), (136, 188, 2.2), (128, 160, 2.0)]:
            L.circle(sx, sy, r, fill=silver_l, opacity=0.85)
        # side hip drapery (overskirt) with gold-silver edge
        L.path("M 100 152 C 90 172 82 194 74 216 C 86 198 98 178 112 160 Z", fill=lining, stroke=OL, sw=2.0, opacity=0.95)
        L.path("M 102 156 C 96 172 88 192 80 210", fill=None, stroke=lining_l, sw=2.4, opacity=0.85)
        L.path("M 156 152 C 166 172 174 194 182 216 C 170 198 158 178 144 160 Z", fill="#3e2270", stroke=OL, sw=2.0, opacity=0.95)
        L.path("M 154 156 C 160 172 168 192 176 210", fill=None, stroke=lining, sw=2.2, opacity=0.8)
    S.over(gown, "gown")

    # ---- bodice ---------------------------------------------------------------------------------
    def torso(L):
        # high collar behind neck (wing-like points)
        opath(L, "M 100 110 C 96 96 102 82 116 74 C 116 88 118 98 122 106 Z", robe, OL, 2.2)
        L.poly([(104, 100), (110, 86), (116, 78), (114, 96)], fill=robe_l, opacity=0.85)
        opath(L, "M 156 110 C 160 96 154 82 140 74 C 140 88 138 98 134 106 Z", robe, OL, 2.2)
        L.poly([(152, 100), (146, 86), (140, 78), (142, 96)], fill=robe_l, opacity=0.8)
        # bodice
        opath(L, "M 105 108 C 113 100 143 100 151 108 C 157 122 155 142 147 152 L 109 152 C 101 142 99 122 105 108 Z", robe, OL, 2.6)
        L.path("M 107 110 C 113 103 124 102 128 102 L 128 150 L 111 150 C 103 140 101 124 107 110 Z", fill=robe_l, opacity=0.9)
        L.path("M 142 106 C 150 112 155 126 151 140 L 147 150 L 134 150 L 136 108 Z", fill=robe_d, opacity=0.7)
        # corset lacing (silver)
        for k in range(4):
            yy = 112 + k * 6
            L.line(120, yy, 128, yy + 4, silver_l, sw=1.8, opacity=0.9)
            L.line(136, yy, 128, yy + 4, silver_l, sw=1.8, opacity=0.9)
        # waist sash with silver-purple gem
        opoly(L, [(104, 144), (152, 144), (153, 157), (103, 157)], lining, OL, 2.2)
        L.line(106, 148, 150, 148, lining_l, sw=1.8, opacity=0.8)
        # chest dusk gem (4-point star)
        circle_pts = []
        L.circle(128, 128, 9.5, fill="#3a1e70", stroke=silver, sw=2.0)
        star4(L, 128, 128, 7.5, fill="#ffc890", stroke=OL, sw=1.2)
        L.circle(128, 128, 2.6, fill="#fff4e0", opacity=0.95)
        # necklace chain
        L.path("M 114 106 Q 128 114 142 106", fill=None, stroke=silver_l, sw=1.8, opacity=0.85)
        L.circle(128, 113, 2.8, fill=lining_l, opacity=0.95)
    S.over(torso, "torso")

    # ---- staff with crescent finial & orb (screen-right) ----------------------------------------
    def staff(L):
        sx = 204
        L.line(sx, 242, sx, 62, OL, sw=8.0)
        L.line(sx, 242, sx, 62, "#3a2a6a", sw=5.0)
        L.line(sx - 1.3, 242, sx - 1.3, 62, "#9a80e8", sw=1.8, opacity=0.9)
        # spiral silver ribbons around the shaft
        for yy in range(90, 230, 26):
            L.path(f"M {sx - 4} {yy} Q {sx} {yy + 7} {sx + 4} {yy + 14}", fill=None, stroke=silver_l, sw=2.0, opacity=0.85)
        # butt spike
        opoly(L, [(sx - 5, 240), (sx + 5, 240), (sx, 250)], silver, OL, 2.0)
        # crescent cradle at top
        moon_crescent(L, sx, 56, 21, rot=-90, fill=silver_l, stroke=OL, sw=2.4, inner_shift=0.5, inner_r=0.82, tip_span=0.64)
        moon_crescent(L, sx - 1, 55, 14, rot=-90, fill="#ffffff", stroke=None, sw=0, inner_shift=0.5, inner_r=0.82, tip_span=0.64)
        # orb nestled in the crescent
        oell(L, sx, 54, 8.5, 8.5, "#c87cff", OL, 2.0)
        L.circle(sx - 2, 52, 4.6, fill="#f0d8ff")
        L.circle(sx - 3.2, 50.8, 2.0, fill="#ffffff")
        # small star at the top point of the crescent
        star4(L, sx, 31, 5.0, fill="#fff2ff", stroke=OL, sw=1.2)
        # dangling charm
        L.line(sx - 16, 70, sx - 22, 82, silver_l, sw=1.5)
        star4(L, sx - 23, 86, 4.2, fill="#ffc890", stroke=OL, sw=1.2)
        # ribbon tied below the crescent
        opath(L, f"M {sx - 4} 78 C {sx - 16} 82 {sx - 26} 78 {sx - 34} 90 C {sx - 24} 90 {sx - 20} 96 {sx - 12} 94 C {sx - 6} 92 {sx - 2} 86 {sx - 4} 78 Z", lining, OL, 2.0)
        L.path(f"M {sx - 4} 78 C {sx - 14} 82 {sx - 22} 82 {sx - 30} 88", fill=None, stroke=lining_l, sw=1.8, opacity=0.85)
        # left (screen-right) arm & sleeve holding the staff
        opath(L, "M 154 116 C 166 114 180 122 192 128 L 190 142 C 176 138 162 134 150 130 Z", robe_l, OL, 2.2)
        L.poly([(158, 118), (168, 120), (190, 130), (188, 136)], fill=robe_h, opacity=0.8)
        # bell sleeve with tattered cuff
        opath(L, "M 184 122 C 194 120 202 126 206 136 L 210 152 L 200 146 L 196 156 L 188 148 L 184 154 L 180 138 Z", robe, OL, 2.4)
        L.path("M 186 124 C 194 124 200 130 204 138", fill=None, stroke=lining_l, sw=2.4, opacity=0.9)
        L.polyline([(184, 154), (188, 148), (196, 156), (200, 146), (210, 152)], stroke=silver, sw=1.8, opacity=0.8)
        # hand (pale) gripping the staff
        oell(L, 201, 132, 7.6, 7.4, skin, OL, 2.2)
        L.path("M 196 129 C 200 126 205 127 208 130", fill=None, stroke=skin_dp, sw=1.6, opacity=0.75)
        # silver bracelet
        L.line(192, 134, 197, 142, silver_l, sw=2.6)
    S.over(staff, "staff")

    # ---- open dusk tome & right arm (screen-left) -------------------------------------------------
    def tome(L):
        # right arm (screen-left) with wide sleeve
        opath(L, "M 102 114 C 92 120 82 130 76 140 L 90 148 C 96 138 104 130 110 124 Z", robe_l, OL, 2.2)
        L.poly([(100, 116), (106, 120), (88, 144), (82, 140)], fill=robe_h, opacity=0.8)
        # wide bell sleeve
        opath(L, "M 76 134 C 66 136 56 144 50 154 L 62 152 L 58 164 L 72 158 L 80 166 L 92 150 Z", robe, OL, 2.4)
        L.polyline([(50, 154), (62, 152), (58, 164)], stroke=lining_l, sw=2.0, opacity=0.85)
        L.path("M 74 136 C 66 140 60 146 56 152", fill=None, stroke=lining_l, sw=2.2, opacity=0.8)
        # open tome (two pages + cover)
        # cover
        opath(L, "M 40 130 L 72 122 L 104 128 L 102 164 L 72 156 L 44 164 Z", "#2c1650", OL, 2.4)
        # left page
        opath(L, "M 45 130 C 54 126 64 124 72 124 L 72 154 C 64 154 54 156 48 160 Z", "#b494f0", OL, 2.0)
        L.poly([(47, 132), (60, 127), (60, 154), (50, 158)], fill="#e4d4ff", opacity=0.9)
        # right page
        opath(L, "M 72 124 C 82 124 94 126 101 130 L 99 160 C 92 156 82 154 72 154 Z", "#c0a0f8", OL, 2.0)
        L.poly([(74, 127), (88, 129), (87, 153), (74, 152)], fill="#f0e4ff", opacity=0.92)
        # spine
        L.line(72, 124, 72, 155, OL, sw=2.6)
        L.line(72, 124, 72, 155, silver_l, sw=1.2, opacity=0.9)
        # glowing runes on pages
        for (rx, ry, rw) in [(54, 138, 5), (55, 146, 4), (58, 151, 3), (80, 136, 6), (82, 143, 4.5), (80, 149, 4)]:
            L.line(rx - rw, ry, rx + rw, ry + 1.5, "#6a3cd0", sw=1.6, opacity=0.8)
        # page magic glow lines
        L.line(72, 122, 72, 112, "#e0c8ff", sw=2.2, opacity=0.65)
        L.circle(72, 136, 28, fill="#d8b8ff", opacity=0.0)
        # pale hand beneath the book
        oell(L, 72, 160, 8.5, 6.5, skin, OL, 2.2)
        L.path("M 64 158 C 68 156 76 156 80 159", fill=None, stroke=skin_dp, sw=1.6, opacity=0.7)
        # floating glyphs / sparks rising from the tome
        for (gx, gy, gr, col, op) in [(58, 108, 4.5, "#ffc890", 0.95), (78, 98, 5.5, "#e0c0ff", 0.9), (92, 108, 3.6, "#c88cff", 0.9),
                                      (46, 116, 3.2, "#ffd8a8", 0.85), (66, 86, 3.8, "#f0d8ff", 0.8), (100, 92, 3.0, "#ffb878", 0.8)]:
            star4(L, gx, gy, gr, fill=col, opacity=op)
            L.circle(gx, gy, gr * 2.2, fill=col, opacity=op * 0.22)
        # small rune diamonds floating
        for (gx, gy, s) in [(40, 100, 3.2), (84, 76, 2.8), (108, 112, 2.6)]:
            L.poly([(gx, gy - s * 1.4), (gx + s, gy), (gx, gy + s * 1.4), (gx - s, gy)], fill="#e8d4ff", opacity=0.8)
    S.over(tome, "tome")

    # ---- head, face, glowing violet eyes, hair, crescent crown -------------------------------------
    def head(L):
        L.rect(121, 98, 14, 12, fill=skin_sh, stroke=OL, sw=2.0)
        opath(L, "M 128 50 C 103 50 92 68 92 86 C 92 100 104 113 128 116 C 152 113 164 100 164 86 C 164 68 153 50 128 50 Z", skin, OL, 2.6)
        L.path("M 156 72 C 162 82 162 96 152 106 C 146 112 138 114 128 115 C 142 108 152 98 154 82 Z", fill=skin_sh, opacity=0.85)
        L.path("M 96 82 C 104 76 114 74 128 74 C 142 74 152 76 160 82 L 160 70 L 96 70 Z", fill=skin_sh, opacity=0.6)
        L.ellipse(103, 97, 7, 3.6, fill="#c87cd8", opacity=0.38)
        L.ellipse(153, 97, 7, 3.6, fill="#c87cd8", opacity=0.38)
        # glowing violet eyes
        draw_eye(L, 113, 87, -1, "#7a4cd8", "#e4d0ff", "#2a1458", lash="#140c2c", ew=11.5, eh=8.8, tilt=2.2, sharp=1.2, pupil="#1a0c3a", iris_r=7.6, white="#f2ecfa", glow_eye="#d08cff")
        draw_eye(L, 143, 87, 1, "#7a4cd8", "#e4d0ff", "#2a1458", lash="#140c2c", ew=11.5, eh=8.8, tilt=2.2, sharp=1.2, pupil="#1a0c3a", iris_r=7.6, white="#f2ecfa", glow_eye="#d08cff")
        # thin arched brows
        L.path("M 102 75 Q 112 70 122 74 L 122 77 Q 112 74 103 78 Z", fill="#2c1e54")
        L.path("M 134 74 Q 144 70 154 75 L 153 78 Q 144 74 134 77 Z", fill="#2c1e54")
        L.line(128, 95, 127, 97.5, "#7a6aa8", sw=1.4, opacity=0.85)
        # regal smirk with dark-violet lip
        L.path("M 121 104 Q 128 107.5 136 103.5", fill=None, stroke="#5a2a68", sw=2.2)
        L.ellipse(129, 106, 5.5, 2.2, fill="#8a3c8c", opacity=0.6)
        L.circle(128, 92, 1.2, fill="#f0e4ff", opacity=0.85)  # beauty mark
    S.over(head, "head")

    def hair_front(L):
        # center-parted black-violet hair with long side locks
        opath(L, "M 94 82 C 98 62 112 46 128 44 C 144 46 158 62 162 82 C 154 70 142 62 128 60 C 114 62 102 70 94 82 Z", hair_b, OL, 2.4)
        # left sweep bang
        opath(L, "M 128 58 C 116 58 102 68 94 84 C 90 98 88 116 92 136 C 96 148 100 150 104 144 C 100 126 100 106 106 92 C 112 78 122 70 132 66 Z", hair_b, OL, 2.2)
        L.poly([(102, 76), (114, 64), (126, 60), (116, 70), (108, 86), (98, 100), (96, 88)], fill=hair_l, opacity=0.9)
        L.path("M 98 92 C 94 108 94 126 98 142", fill=None, stroke=hair_h, sw=2.2, opacity=0.8)
        # right sweep bang
        opath(L, "M 128 58 C 140 58 154 68 162 84 C 166 98 168 116 164 136 C 160 148 156 150 152 144 C 156 126 156 106 150 92 C 144 78 134 70 124 66 Z", hair_b, OL, 2.2)
        L.poly([(136, 62), (148, 70), (158, 84), (160, 100), (150, 82), (138, 70)], fill=hair_l, opacity=0.75)
        L.path("M 158 92 C 162 108 162 126 158 142", fill=None, stroke=hair_h, sw=2.0, opacity=0.65)
        # center part line
        L.path("M 128 46 C 127 52 127 58 128 64", fill=None, stroke=hair_d, sw=2.0, opacity=0.6)
        # thin strands falling across forehead
        L.path("M 120 62 C 112 70 106 82 104 94", fill=None, stroke=hair_l, sw=2.0, opacity=0.8)
        L.path("M 138 62 C 146 70 150 80 152 92", fill=None, stroke=hair_l, sw=1.8, opacity=0.7)
        # hair shine
        L.path("M 104 66 C 112 54 122 48 132 48", fill=None, stroke=hair_h, sw=3.0, opacity=0.85)
        L.path("M 140 54 C 148 62 154 72 158 82", fill=None, stroke=hair_l, sw=2.6, opacity=0.8)
    S.over(hair_front, "hair_front")

    def crown(L):
        # dark silver tiara band
        band = "M 96 66 C 106 56 118 52 128 52 C 138 52 150 56 160 66 L 158 72 C 148 64 138 60 128 60 C 118 60 108 64 98 72 Z"
        opath(L, band, silver, OL, 2.2)
        L.path("M 98 68 C 108 60 118 56 128 56", fill=None, stroke=silver_l, sw=1.8, opacity=0.95)
        # central rising crescent crown (opening up) with gem
        moon_crescent(L, 128, 40, 16, rot=-90, fill=silver_l, stroke=OL, sw=2.4, inner_shift=0.42, inner_r=0.84, tip_span=0.62)
        moon_crescent(L, 127, 39, 10, rot=-90, fill="#ffffff", stroke=None, sw=0, inner_shift=0.42, inner_r=0.84, tip_span=0.62)
        # center gem beneath crescent
        opoly(L, [(128, 54), (134, 62), (128, 72), (122, 62)], "#b45cf0", OL, 1.8)
        L.poly([(128, 56), (131, 62), (128, 69)], fill="#f0d0ff", opacity=0.9)
        L.circle(126, 60, 1.6, fill="#ffffff", opacity=0.95)
        # side crescent wings / spikes
        for (sx, sy, s, rot) in [(104, 56, 1, -150), (152, 56, -1, -30)]:
            moon_crescent(L, sx, sy, 8.0, rot=rot, fill=silver_l, stroke=OL, sw=2.0, inner_shift=0.4, inner_r=0.84, tip_span=0.62)
        # small hanging gems on the band
        for (gx, gy) in [(108, 62), (148, 62)]:
            L.circle(gx, gy, 2.6, fill="#d08cff", stroke=OL, sw=1.4)
        # tiny finial star on top
        star4(L, 128, 20, 4.6, fill="#fff2ff", stroke=OL, sw=1.2)
    S.over(crown, "crown")

    # ---- dusk arcane motes & star sparkles ----------------------------------------------------------
    def sparkles(L):
        sparkle_field(L, [(40, 56, 5.5, 0.9), (226, 96, 5.0, 0.85), (30, 122, 4.0, 0.75), (228, 172, 4.5, 0.8), (64, 36, 4.0, 0.75), (176, 28, 3.6, 0.7)],
                      color="#f0dcff", glow_color="#c07cff")
        # warm dusk flecks
        sparkle_field(L, [(52, 196, 3.8, 0.8), (118, 34, 3.2, 0.75), (222, 210, 3.4, 0.75)], color="#ffd0a0", glow_color="#ff9a5c")
        rnd = random.Random(9201)
        for _ in range(26):
            x = rnd.uniform(20, 238)
            y = rnd.uniform(24, 234)
            L.circle(x, y, rnd.uniform(0.8, 1.9), fill=rnd.choice(["#f4e8ff", "#d0b0ff", "#ffc890", "#b88cff"]), opacity=rnd.uniform(0.4, 0.9))
    S.over(sparkles, "sparkles")
    def hot(L):
        L.circle(113, 87, 5.0, fill="#e8ccff", opacity=0.55)
        L.circle(143, 87, 5.0, fill="#e8ccff", opacity=0.55)
        L.circle(204, 54, 8.0, fill="#f0d8ff", opacity=0.6)
        L.circle(70, 138, 14.0, fill="#e8d0ff", opacity=0.35)
    S.glow_under(hot, "hot_glow", 5, opacity=0.9)
    # scale 0.9 so crown + gown + feet land near 205px tall (feet at y~246)
    return S.save(scale=0.9, bottom=246)


REGISTRY = {
    "unit_eira": unit_eira,
    "unit_ice_king": unit_ice_king,
    "unit_seren": unit_seren,
    "unit_draven": unit_draven,
    "unit_veil_queen": unit_veil_queen,
}


def main(argv):
    names = argv[1:] or list(REGISTRY.keys())
    for n in names:
        if n not in REGISTRY:
            print("unknown sprite:", n)
            continue
        p = REGISTRY[n]()
        print("wrote", os.path.relpath(p, ROOT))


if __name__ == "__main__":
    main(sys.argv)
