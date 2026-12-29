#!/usr/bin/env python3
"""portraits.py - generates the 512x512 character bust portraits into assets/portraits/.

Usage: python3 tools/art/portraits.py [name ...]   (no args = all)
Deterministic: all randomness is seeded.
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
import scenery as sc
from mk import mix, lighten, darken, shade, lerp
from scenery import Scene, particles, snow_flake

OUT_DIR = os.path.join(ROOT, "assets", "portraits")
W = H = 512
CX = 256


def out(name):
    return os.path.join(OUT_DIR, f"{name}.png")


def arc_pts(cx, cy, r, a0, a1, n=28):
    """Points along circle arc; angles in degrees (0 = +x, clockwise on screen)."""
    pts = []
    for i in range(n + 1):
        a = math.radians(lerp(a0, a1, i / n))
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


# ----------------------------------------------------------------------------
# portrait background: slate/indigo vignette, painterly swirls, gold rim accent
# ----------------------------------------------------------------------------
def portrait_bg(S, accent="#e8b050", deep="#070b16", mid="#141d33", glow="#2c3c5e", seed=1, rim_r=236, cx=256, cy=256, glow_y=210):
    S.start([(0.0, darken(mid, 0.25)), (0.35, mid), (0.7, darken(mid, 0.2)), (1.0, deep)])
    # large soft slate glow behind the character
    S.glow(cx, glow_y, 340, 330, glow, inner=0.95, power=1.3, opacity=0.95, mode="over")
    S.glow(cx, glow_y + 10, 250, 250, accent, inner=0.75, power=2.0, opacity=0.30, mode="screen")
    # painterly soft brush blobs in the background
    rnd = random.Random(seed)

    def blobs(L):
        for _ in range(26):
            ang = rnd.uniform(0, math.tau)
            rad = rnd.uniform(60, 300)
            x = cx + math.cos(ang) * rad
            y = 240 + math.sin(ang) * rad * 0.9
            rx = rnd.uniform(30, 110)
            ry = rnd.uniform(10, 32)
            col = rnd.choice([lighten(glow, 0.15), darken(mid, 0.25), "#3a4c74", "#0c1322", mix(accent, "#3a4c74", 0.6)])
            L.ellipse(x, y, rx, ry, fill=col, opacity=rnd.uniform(0.08, 0.20), rot=rnd.uniform(-60, 60))
    S.draw(blobs, "bg_blobs", blur=14)
    # fine gold rim accent arcs
    def rim_arcs(L):
        gold = "#e2b45e"
        gold_l = "#ffe2a0"
        # main broken ring
        for (a0, a1, r, sw, op) in [(-150, -30, rim_r, 3.0, 0.0), (-148, -98, rim_r, 3.4, 0.75), (-86, -34, rim_r, 3.4, 0.8),
                                    (28, 74, rim_r, 3.4, 0.72), (86, 150, rim_r, 3.4, 0.78)]:
            if op == 0:
                continue
            L.polyline(arc_pts(cx, cy, r, a0, a1), stroke=gold, sw=sw, opacity=op)
        # thinner inner ring arcs for elegance
        for (a0, a1) in [(-140, -104), (-78, -42), (36, 70), (96, 144)]:
            L.polyline(arc_pts(cx, cy, rim_r - 12, a0, a1), stroke=gold_l, sw=1.4, opacity=0.45)
        # diamond accents at arc breaks
        for ang in (-152, -32, 26, 76, 88, 150, -92, -84):
            a = math.radians(ang)
            px, py = cx + math.cos(a) * (rim_r), cy + math.sin(a) * (rim_r)
            if ang in (-92, -84, 150, -152):
                r = 5
                L.poly([(px, py - r), (px + r, py), (px, py + r), (px - r, py)], fill=gold_l, opacity=0.85)
        # small corner flourishes
        for (sx, sy) in [(36, 36), (W - 36, 36), (36, H - 36), (W - 36, H - 36)]:
            dx = 1 if sx < 256 else -1
            dy = 1 if sy < 256 else -1
            L.polyline([(sx, sy + dy * 26), (sx, sy), (sx + dx * 26, sy)], stroke=gold, sw=2.2, opacity=0.5)
            L.circle(sx + dx * 8, sy + dy * 8, 2.0, fill=gold_l, opacity=0.7)
        # tiny gold dust motes
        rnd2 = random.Random(seed + 3)
        for _ in range(34):
            ang = rnd2.uniform(0, math.tau)
            rad = rnd2.uniform(160, 320)
            x = cx + math.cos(ang) * rad * 0.95
            y = 250 + math.sin(ang) * rad * 0.9
            if 0 < x < W and 0 < y < H:
                L.circle(x, y, rnd2.uniform(0.7, 2.0), fill=gold_l, opacity=rnd2.uniform(0.18, 0.55))
    S.draw(rim_arcs, "rim_arcs", blur=0.3)


def portrait_finish(S, name, accent="#e8b050", vg=0.62, seed=11):
    # soft accent glow in front for cohesion, then vignette + texture
    mk.noise_overlay(S.base, W, H, 0.24, seed, 1.1, d=S.d)
    mk.vignette(S.base, W, H, vg, 1.9, "#05070f")
    os.makedirs(OUT_DIR, exist_ok=True)
    mk.save_rgb(S.base, out(name))
    return out(name)


# ----------------------------------------------------------------------------
# shared face & feature helpers
# ----------------------------------------------------------------------------
def face_path(cx=256, top=104, jaw=1.0, chin=322, temple=70, cheek=66, jaw_w=44, chin_w=0.0):
    """Symmetric anime-style face outline. jaw scales lower-face width, chin is chin y."""
    return (f"M {cx:.1f} {top:.1f} "
            f"C {cx - temple * 0.48:.1f} {top:.1f} {cx - temple:.1f} {top + 22:.1f} {cx - temple:.1f} {top + 72:.1f} "
            f"C {cx - temple - 2:.1f} {top + 98:.1f} {cx - cheek - 4:.1f} {top + 118:.1f} {cx - cheek:.1f} {top + 136:.1f} "
            f"C {cx - (cheek - 6) * jaw:.1f} {top + 166:.1f} {cx - jaw_w * jaw:.1f} {top + 196:.1f} {cx - jaw_w * 0.42 * jaw:.1f} {chin - 16:.1f} "
            f"Q {cx - 10 * jaw:.1f} {chin:.1f} {cx:.1f} {chin:.1f} "
            f"Q {cx + 10 * jaw:.1f} {chin:.1f} {cx + jaw_w * 0.42 * jaw:.1f} {chin - 16:.1f} "
            f"C {cx + jaw_w * jaw:.1f} {top + 196:.1f} {cx + (cheek - 6) * jaw:.1f} {top + 166:.1f} {cx + cheek:.1f} {top + 136:.1f} "
            f"C {cx + cheek + 4:.1f} {top + 118:.1f} {cx + temple + 2:.1f} {top + 98:.1f} {cx + temple:.1f} {top + 72:.1f} "
            f"C {cx + temple:.1f} {top + 22:.1f} {cx + temple * 0.48:.1f} {top:.1f} {cx:.1f} {top:.1f} Z")


def draw_eye(L, ex, ey, side, iris_base, iris_light, iris_dark, lash="#2a1a20", ew=25, eh=14.5, tilt=0.0, sharp=0.0,
             pupil="#1a1220", brow=None, glow_eye=None, white="#f7f2ee", iris_r=None, top_shadow=1.0):
    """Anime-style eye. side=-1 left eye (screen), +1 right eye. tilt positive lifts outer corner (fierce)."""
    s = side
    # sclera lens shape
    inner = (ex - s * ew, ey + 3 + tilt * 0.6)
    outer = (ex + s * ew, ey + 1 - tilt)
    top_mid = (ex - s * 2, ey - eh - sharp * 1.5)
    bot_mid = (ex + s * 2, ey + eh * 0.82)
    d_white = (f"M {inner[0]:.1f} {inner[1]:.1f} Q {top_mid[0]:.1f} {top_mid[1]:.1f} {outer[0]:.1f} {outer[1]:.1f} "
               f"Q {bot_mid[0]:.1f} {bot_mid[1]:.1f} {inner[0]:.1f} {inner[1]:.1f} Z")
    L.path(d_white, fill=white)
    # upper sclera shadow
    d_sh = (f"M {inner[0]:.1f} {inner[1]:.1f} Q {top_mid[0]:.1f} {top_mid[1]:.1f} {outer[0]:.1f} {outer[1]:.1f} "
            f"L {outer[0] - s * 4:.1f} {outer[1] + eh * 0.55:.1f} Q {ex:.1f} {ey - eh * 0.25:.1f} {inner[0] + s * 5:.1f} {inner[1] + eh * 0.4:.1f} Z")
    L.path(d_sh, fill="#8a90b0" if not glow_eye else "#3a6a98", opacity=0.30 * top_shadow)
    # iris
    ir = iris_r or eh * 0.94
    ix = ex - s * 1.0
    iy = ey + 1.0
    L.ellipse(ix, iy, ir * 0.86, ir, fill=iris_dark)
    L.ellipse(ix, iy + ir * 0.06, ir * 0.74, ir * 0.86, fill=iris_base)
    # lower bright crescent
    L.ellipse(ix, iy + ir * 0.38, ir * 0.52, ir * 0.38, fill=iris_light, opacity=0.95)
    # upper dark pupil zone
    L.ellipse(ix, iy - ir * 0.26, ir * 0.56, ir * 0.5, fill=iris_dark, opacity=0.72)
    # pupil
    if glow_eye:
        L.ellipse(ix, iy, ir * 0.3, ir * 0.42, fill=pupil, opacity=0.55)
        L.circle(ix, iy + 0.5, ir * 0.34, fill=lighten(glow_eye, 0.5), opacity=0.95)
        L.circle(ix, iy + 0.5, ir * 0.7, fill=glow_eye, opacity=0.35)
    else:
        L.ellipse(ix, iy, ir * 0.34, ir * 0.46, fill=pupil)
    # catchlights
    L.circle(ix - s * ir * 0.34, iy - ir * 0.42, ir * 0.25, fill="#ffffff", opacity=0.95)
    L.circle(ix + s * ir * 0.32, iy + ir * 0.34, ir * 0.11, fill="#ffffff", opacity=0.85)
    # upper lash line (thick, tapered fill)
    lash_th = 4.6 + sharp * 0.8
    p0 = (inner[0] - s * 2.0, inner[1] + 1.2)
    p1 = (ex - s * ew * 0.42, ey - eh - 1.2 - sharp * 1.4)
    p2 = (ex + s * ew * 0.3, ey - eh - 0.4 - sharp * 0.6)
    p3 = (outer[0] + s * 3.5, outer[1] - 1.2 - tilt * 0.5)
    d_lash = (f"M {p0[0]:.1f} {p0[1]:.1f} Q {p1[0]:.1f} {p1[1] - 2:.1f} {p2[0]:.1f} {p2[1] - 2.4:.1f} L {p3[0]:.1f} {p3[1] - 1.0:.1f} "
              f"Q {p2[0] + s * 2:.1f} {p2[1] + lash_th * 0.7:.1f} {p1[0] + s * 4:.1f} {p1[1] + lash_th * 1.2 + 1.5:.1f} "
              f"Q {ex:.1f} {ey - eh + lash_th * 0.75:.1f} {p0[0]:.1f} {p0[1] + 1.2:.1f} Z")
    L.path(d_lash, fill=lash)
    # outer lash wing
    L.path(f"M {outer[0] - s * 3:.1f} {outer[1] - 1.5 - tilt * 0.5:.1f} Q {outer[0] + s * 6:.1f} {outer[1] - 3 - tilt:.1f} {outer[0] + s * 8:.1f} {outer[1] - 6.5 - tilt:.1f} "
           f"Q {outer[0] + s * 4:.1f} {outer[1] + 0.5:.1f} {outer[0]:.1f} {outer[1] + 1.5:.1f} Z", fill=lash)
    # lower lash line
    L.path(f"M {inner[0] + s * 6:.1f} {inner[1] + eh * 0.62:.1f} Q {bot_mid[0]:.1f} {bot_mid[1] + 0.6:.1f} {outer[0] - s * 3:.1f} {outer[1] + eh * 0.38:.1f}",
           fill=None, stroke=lash, sw=1.6, opacity=0.7)
    # eyelid crease
    L.path(f"M {p0[0] + s * 5:.1f} {p0[1] - eh * 0.70:.1f} Q {p1[0]:.1f} {p1[1] - 1.0:.1f} {p2[0] + s * 2:.1f} {p2[1] - 1.5:.1f}",
           fill=None, stroke=darken(lash, 0.1), sw=1.3, opacity=0.45)


def draw_brow(L, ex, ey, side, color, style="straight", thick=4.2, lift=0.0, length=30, slope=0.0, opacity=1.0):
    """Eyebrow above eye. style: straight/arch/fierce. side -1 left +1 right."""
    s = side
    y = ey - 28 + lift
    x_in = ex - s * (length * 0.48)
    x_out = ex + s * (length * 0.56)
    if style == "arch":
        d = (f"M {x_in:.1f} {y + 3.0 - slope:.1f} Q {ex - s * 2:.1f} {y - 7.0 - slope:.1f} {x_out:.1f} {y - 1.5 - slope * 0.4:.1f} "
             f"Q {ex:.1f} {y - 7.0 + thick - slope:.1f} {x_in:.1f} {y + 3.0 + thick - slope:.1f} Z")
    elif style == "fierce":
        # angled down toward the nose
        d = (f"M {x_in:.1f} {y + 5.0 - slope:.1f} Q {ex:.1f} {y - 1.0 - slope:.1f} {x_out:.1f} {y - 5.0:.1f} "
             f"L {x_out:.1f} {y - 5.0 + thick * 0.7:.1f} Q {ex:.1f} {y + 3.2 - slope:.1f} {x_in:.1f} {y + 5.0 + thick:.1f} Z")
    else:
        d = (f"M {x_in:.1f} {y + 2.0 - slope:.1f} Q {ex:.1f} {y - 3.0 - slope:.1f} {x_out:.1f} {y + 1.0:.1f} "
             f"L {x_out:.1f} {y + 1.0 + thick * 0.8:.1f} Q {ex:.1f} {y + thick * 0.7 - slope:.1f} {x_in:.1f} {y + 2.0 + thick:.1f} Z")
    L.path(d, fill=color, opacity=opacity)


def draw_mouth(L, cx=256, y=278, w=13, style="smile", lip="#a8565a", dark="#5a2e36", skin_shadow="#b47a70", lw=2.6, lip_fill=None, opacity=1.0):
    if style == "smile":
        d = f"M {cx - w:.1f} {y:.1f} Q {cx:.1f} {y + 5.5:.1f} {cx + w:.1f} {y - 0.8:.1f}"
        L.path(d, fill=None, stroke=dark, sw=lw, opacity=opacity)
        L.path(f"M {cx - w * 0.45:.1f} {y + 6.5:.1f} Q {cx:.1f} {y + 8.5:.1f} {cx + w * 0.5:.1f} {y + 5.6:.1f}", fill=None, stroke=skin_shadow, sw=lw * 0.8, opacity=0.65 * opacity)
    elif style == "soft":
        d = f"M {cx - w:.1f} {y:.1f} Q {cx:.1f} {y + 3.6:.1f} {cx + w:.1f} {y - 0.4:.1f}"
        L.path(d, fill=None, stroke=dark, sw=lw, opacity=opacity)
        if lip_fill:
            L.ellipse(cx, y + 2.6, w * 0.6, 3.2, fill=lip_fill, opacity=0.6 * opacity)
        L.path(f"M {cx - w * 0.35:.1f} {y + 6.2:.1f} Q {cx:.1f} {y + 8.0:.1f} {cx + w * 0.45:.1f} {y + 5.4:.1f}", fill=None, stroke=skin_shadow, sw=lw * 0.8, opacity=0.6 * opacity)
    elif style == "confident":
        d = f"M {cx - w:.1f} {y + 0.5:.1f} Q {cx:.1f} {y + 5.0:.1f} {cx + w * 0.95:.1f} {y - 2.6:.1f}"
        L.path(d, fill=None, stroke=dark, sw=lw, opacity=opacity)
        L.path(f"M {cx + w * 0.2:.1f} {y + 5.8:.1f} Q {cx + w * 0.7:.1f} {y + 5.2:.1f} {cx + w * 0.5:.1f} {y + 8.2:.1f}", fill=None, stroke=skin_shadow, sw=lw * 0.8, opacity=0.55 * opacity)
    elif style == "stern":
        d = f"M {cx - w:.1f} {y + 2.2:.1f} Q {cx:.1f} {y - 1.2:.1f} {cx + w:.1f} {y + 2.2:.1f}"
        L.path(d, fill=None, stroke=dark, sw=lw, opacity=opacity)
        L.path(f"M {cx - w * 0.4:.1f} {y + 6.8:.1f} Q {cx:.1f} {y + 8.4:.1f} {cx + w * 0.4:.1f} {y + 6.8:.1f}", fill=None, stroke=skin_shadow, sw=lw * 0.8, opacity=0.6 * opacity)
    elif style == "smirk":
        d = f"M {cx - w:.1f} {y + 0.5:.1f} Q {cx:.1f} {y + 2.0:.1f} {cx + w * 1.05:.1f} {y - 3.0:.1f}"
        L.path(d, fill=None, stroke=dark, sw=lw, opacity=opacity)
        L.path(f"M {cx + w * 0.78:.1f} {y - 3.4:.1f} Q {cx + w * 1.08:.1f} {y - 5.4:.1f} {cx + w * 1.12:.1f} {y - 1.8:.1f}", fill=None, stroke=dark, sw=lw * 0.8, opacity=opacity)
        L.path(f"M {cx - w * 0.3:.1f} {y + 5.6:.1f} Q {cx + w * 0.2:.1f} {y + 6.2:.1f} {cx + w * 0.6:.1f} {y + 3.8:.1f}", fill=None, stroke=skin_shadow, sw=lw * 0.8, opacity=0.5 * opacity)


def draw_nose(L, cx=256, y=250, shadow="#b47a70", highlight="#fff2e2", len=9, style="soft", side=1, opacity=0.8):
    if style == "soft":
        L.path(f"M {cx + 1:.1f} {y - len:.1f} Q {cx + 3.5:.1f} {y:.1f} {cx + 2:.1f} {y + 4:.1f} Q {cx:.1f} {y + 7:.1f} {cx - 4:.1f} {y + 5:.1f}",
               fill=None, stroke=shadow, sw=2.0, opacity=opacity)
        L.line(cx + 1.5, y - len * 0.6, cx + 2.5, y, highlight, sw=1.6, opacity=0.55)
    elif style == "gaunt":
        L.path(f"M {cx - 2:.1f} {y - len - 4:.1f} Q {cx + 5:.1f} {y - 2:.1f} {cx + 4:.1f} {y + 5:.1f} L {cx - 5:.1f} {y + 7:.1f}",
               fill=None, stroke=shadow, sw=2.4, opacity=opacity)
        L.ellipse(cx - 1, y + 8, 7, 2.2, fill=darken(shadow, 0.3), opacity=0.5)
        L.line(cx - 2, y - len, cx + 1, y, highlight, sw=1.6, opacity=0.4)


def rim_light(L, pts, color, sw=4.0, opacity=0.8, blur=None):
    L.polyline(pts, stroke=color, sw=sw, opacity=opacity)


# ============================================================================
# 1. ROWAN - young brave swordsman
# ============================================================================
def portrait_rowan():
    S = Scene("portrait_rowan", W, H)
    portrait_bg(S, accent="#f0a848", seed=101, glow_y=205)
    # palette
    hair_b, hair_l, hair_h, hair_d = "#6e3f24", "#a35c2e", "#d88a44", "#3a1e12"
    skin, skin_sh, skin_dp, skin_hi = "#f4c9a2", "#d39674", "#a56652", "#ffe6c8"
    cloak_b, cloak_l, cloak_d = "#2f5a94", "#4f86c4", "#1a3560"
    steel, steel_l, steel_h, steel_d = "#8d99aa", "#c4cfda", "#eef4fa", "#465264"
    lash = "#2c1a18"

    # ---- cloak / back cape and hood behind shoulders -------------------------
    def back_cloak(L):
        L.path("M 168 352 C 120 360 76 400 48 470 C 40 492 34 504 28 524 L 484 524 C 478 504 470 486 462 466 C 434 398 392 360 344 352 Z", fill=cloak_b)
        L.path("M 168 352 C 120 360 76 400 48 470 L 30 524 L 90 524 C 104 458 140 396 190 362 Z", fill=cloak_l, opacity=0.85)
        L.path("M 344 352 C 392 360 436 400 464 470 L 484 524 L 420 524 C 404 456 372 398 326 360 Z", fill=cloak_d, opacity=0.8)
        # high folded collar behind the neck
        L.path("M 176 366 C 176 336 200 320 236 318 L 256 342 L 276 318 C 312 320 336 336 336 366 C 322 386 292 400 256 404 C 220 400 190 386 176 366 Z", fill=cloak_d)
        L.path("M 186 362 C 196 336 222 326 244 330 L 256 356 L 268 330 C 290 326 316 336 326 362 C 310 378 284 388 256 390 C 228 388 202 378 186 362 Z", fill=cloak_b)
    S.draw(back_cloak, "back_cloak", blur=0.5)

    # ---- neck ---------------------------------------------------------------
    def neck(L):
        L.path("M 222 292 L 222 350 C 226 384 240 398 256 402 C 272 398 286 384 290 350 L 290 292 Z", fill=skin)
        # shadow under jaw
        L.path("M 222 292 L 222 334 C 232 352 244 358 256 358 C 270 358 282 350 290 334 L 290 292 Z", fill=skin_sh, opacity=0.9)
        L.path("M 236 352 C 244 372 250 384 256 400 L 256 358 Z", fill=skin_dp, opacity=0.35)
        # collar line
        L.path("M 214 360 C 226 390 244 404 256 408 C 268 404 286 390 298 360", fill=None, stroke=cloak_d, sw=5.0, opacity=0.9)
    S.draw(neck, "neck", blur=0.4)

    # ---- torso: tunic + steel breastplate + pauldrons -----------------------
    def torso(L):
        # under-tunic dark
        L.path("M 150 408 C 190 380 226 396 256 412 C 286 396 322 380 362 408 C 410 428 440 470 452 524 L 60 524 C 72 470 102 428 150 408 Z", fill="#3a2c30")
        # steel breastplate
        L.path("M 168 440 C 196 420 226 420 256 436 C 286 420 316 420 344 440 C 372 458 388 490 392 524 L 120 524 C 124 490 140 458 168 440 Z", fill=steel)
        # breastplate light / shadow
        L.path("M 168 440 C 196 420 226 420 256 436 L 256 524 L 120 524 C 124 490 140 458 168 440 Z", fill=steel_l, opacity=0.55)
        L.path("M 300 430 C 328 436 350 456 366 486 L 340 524 L 256 524 L 256 436 C 270 428 286 426 300 430 Z", fill=steel_d, opacity=0.5)
        # center ridge and edge highlights
        L.line(256, 438, 256, 524, steel_d, sw=3.0, opacity=0.7)
        L.path("M 170 442 C 196 424 224 424 252 438", fill=None, stroke=steel_h, sw=3.2, opacity=0.85)
        L.path("M 132 516 C 140 486 152 464 172 448", fill=None, stroke=steel_h, sw=2.4, opacity=0.6)
        L.path("M 148 456 C 168 444 190 438 212 438", fill=None, stroke=steel_h, sw=2.2, opacity=0.4)
        # gold trim collar plate
        L.path("M 196 414 C 220 402 240 412 256 424 C 272 412 292 402 316 414 C 330 424 336 436 336 444 C 312 430 286 426 256 440 C 226 426 200 430 176 444 C 176 436 182 422 196 414 Z", fill="#c9963e")
        L.path("M 196 414 C 220 402 240 412 256 424 L 256 440 C 226 426 200 430 176 444 C 176 436 182 422 196 414 Z", fill="#f0c46a", opacity=0.75)
        # leather strap diagonal
        L.path("M 300 444 L 322 450 L 190 524 L 166 524 Z", fill="#5a3a26", opacity=0.9)
        L.path("M 300 444 L 307 446 L 178 524 L 166 524 Z", fill="#8a5c3a", opacity=0.8)
        # belt buckle
        L.circle(246, 486, 11, fill="#c9963e")
        L.circle(246, 486, 6.5, fill="#7a5424")
        L.circle(244, 484, 3.5, fill="#f4d07a", opacity=0.8)

        # ---- shoulder pauldrons (steel plates) ----
        # left pauldron (screen-left, lit)
        L.path("M 52 476 C 60 424 98 392 150 388 C 166 388 178 398 180 414 C 150 420 128 444 118 478 C 112 494 84 498 52 476 Z", fill=steel)
        L.path("M 52 476 C 60 424 98 392 150 388 C 162 388 172 394 178 404 C 140 406 104 428 88 470 C 80 482 68 486 52 476 Z", fill=steel_l, opacity=0.9)
        L.path("M 62 474 C 74 440 100 414 140 404", fill=None, stroke=steel_h, sw=3.4, opacity=0.9)
        L.path("M 86 486 C 96 456 118 434 152 422", fill=None, stroke=steel_d, sw=2.6, opacity=0.6)
        L.ellipse(126, 420, 12, 5, fill=steel_h, opacity=0.55, rot=-24)
        # layered lower lame
        L.path("M 74 500 C 90 478 120 468 152 470 C 156 486 140 504 112 510 C 96 512 82 508 74 500 Z", fill="#6c7a8e")
        L.path("M 74 500 C 90 478 120 468 152 470 L 150 480 C 122 478 96 488 82 506 Z", fill=steel_l, opacity=0.6)
        # right pauldron (shadow side)
        L.path("M 460 476 C 452 424 414 392 362 388 C 346 388 334 398 332 414 C 362 420 384 444 394 478 C 400 494 428 498 460 476 Z", fill=steel)
        L.path("M 460 476 C 452 424 414 392 362 388 C 350 388 340 394 334 404 C 372 406 408 428 424 470 C 432 482 444 486 460 476 Z", fill=steel_d, opacity=0.85)
        L.path("M 440 466 C 428 436 402 414 364 404", fill=None, stroke=steel_l, sw=3.0, opacity=0.6)
        L.path("M 424 492 C 410 464 386 444 352 432", fill=None, stroke=steel_h, sw=2.2, opacity=0.35)
        L.path("M 438 500 C 422 478 392 468 360 470 C 356 486 372 504 400 510 C 416 512 430 508 438 500 Z", fill="#54627a")
        # gold rivets
        for (rx, ry) in [(104, 424), (150, 402), (398, 404), (444, 430), (146, 480), (372, 480)]:
            L.circle(rx, ry, 4.2, fill="#e0b056")
            L.circle(rx - 1.2, ry - 1.2, 1.8, fill="#fff0b8", opacity=0.85)
        # blue scarf wrapped at the neck with a gold clasp
        L.path("M 192 346 C 210 374 234 386 256 390 C 278 386 302 374 320 346 C 336 362 334 392 310 412 C 290 428 270 436 256 442 C 242 436 222 428 202 412 C 178 392 176 362 192 346 Z", fill=cloak_b)
        L.path("M 192 346 C 210 374 234 386 256 390 C 278 386 302 374 320 346 C 328 356 330 368 324 380 C 302 398 280 404 256 408 C 232 404 210 398 188 380 C 182 368 184 356 192 346 Z", fill=cloak_l)
        L.path("M 196 350 C 214 376 236 388 256 392 C 276 388 298 376 316 350", fill=None, stroke="#ffd27a", sw=2.8, opacity=0.85)
        L.path("M 184 386 C 208 406 232 418 256 424 C 280 418 304 406 328 386", fill=None, stroke=cloak_d, sw=2.6, opacity=0.6)
        # gold brooch clasp at throat
        L.circle(256, 412, 12, fill="#c9963e")
        L.circle(256, 412, 8.5, fill="#f0c46a")
        L.poly([(256, 405), (262, 412), (256, 419), (250, 412)], fill="#3f7fb0")
        L.circle(253, 409, 2.2, fill="#fff0c0", opacity=0.85)
    S.draw(torso, "torso", blur=0.4)

    # ---- hair back ----------------------------------------------------------
    def hair_back(L):
        # tousled back hair mass with soft spiky ends at the nape
        L.path("M 174 232 C 156 196 164 142 196 110 C 214 92 238 88 256 92 C 274 88 298 92 316 110 C 348 142 356 196 338 232 L 346 254 L 332 250 L 338 280 L 316 266 L 308 292 L 288 274 L 256 298 L 224 274 L 204 292 L 196 266 L 174 280 L 180 250 L 166 254 Z", fill=hair_b)
        # side tufts flicking out near the temples
        for pts in [[(176, 168), (152, 176), (166, 190), (148, 208), (180, 206)],
                    [(336, 168), (360, 176), (346, 190), (364, 208), (332, 206)],
                    [(192, 118), (170, 102), (186, 136)], [(320, 118), (342, 102), (326, 136)]]:
            L.poly(pts, fill=hair_b)
        # darker lower hair
        L.path("M 166 254 L 180 250 L 174 280 L 196 266 L 204 292 L 224 274 L 256 298 L 288 274 L 308 292 L 316 266 L 338 280 L 332 250 L 346 254 C 352 264 356 270 350 284 C 330 298 296 304 256 304 C 216 304 182 298 162 284 C 156 270 160 264 166 254 Z", fill=hair_d, opacity=0.7)
    S.draw(hair_back, "hair_back", blur=0.4)

    # ---- face ---------------------------------------------------------------
    def face(L):
        L.path(face_path(cx=256, top=108, jaw=1.06, chin=328, temple=69, cheek=66, jaw_w=45), fill=skin)
        # hair shadow across upper forehead
        L.path("M 190 150 C 214 170 238 162 256 172 C 276 162 298 168 322 150 L 322 122 L 190 122 Z", fill=skin_sh, opacity=0.75)
        # side shading (light from left)
        L.path("M 322 156 C 326 196 322 232 304 262 C 296 284 278 306 258 324 C 286 316 306 292 318 262 C 330 232 332 192 322 156 Z", fill=skin_sh, opacity=0.72)
        # under-jaw/chin plane
        L.path("M 232 296 Q 256 316 280 296 Q 268 314 256 318 Q 244 314 232 296 Z", fill=skin_sh, opacity=0.45)
    S.draw(face, "face_base", blur=0.6)
    # soft shading pass
    def face_soft(L):
        L.ellipse(300, 256, 14, 34, fill=skin_sh, opacity=0.35, rot=-14)
        L.ellipse(212, 256, 12, 30, fill=skin_hi, opacity=0.30, rot=14)
        # cheek warmth
        L.ellipse(214, 252, 17, 8, fill="#f09080", opacity=0.30)
        L.ellipse(298, 252, 17, 8, fill="#f09080", opacity=0.26)
        # eye socket shading
        L.ellipse(222, 210, 26, 9, fill=skin_sh, opacity=0.45, rot=-4)
        L.ellipse(290, 210, 26, 9, fill=skin_sh, opacity=0.45, rot=4)
        # forehead & nose bridge highlight
        L.ellipse(242, 170, 30, 16, fill=skin_hi, opacity=0.35, rot=-8)
        L.ellipse(254, 236, 5, 18, fill=skin_hi, opacity=0.40)
        L.ellipse(234, 288, 15, 7, fill=skin_hi, opacity=0.28)
    S.draw(face_soft, "face_soft", blur=4.5)

    # ears (mostly under hair)
    def ears(L):
        for s in (-1, 1):
            ex = 256 + s * 70
            L.path(f"M {ex - s * 4} 214 C {ex + s * 8} 200 {ex + s * 14} 222 {ex + s * 8} 246 C {ex + s * 4} 260 {ex - s * 2} 262 {ex - s * 5} 254 Z", fill=skin_sh)
            L.path(f"M {ex - s * 1} 218 C {ex + s * 6} 210 {ex + s * 9} 226 {ex + s * 5} 242", fill=None, stroke=skin_dp, sw=2.0, opacity=0.6)
    S.draw(ears, "ears", blur=0.3)

    # ---- facial features (crisp) -------------------------------------------
    def features(L):
        draw_eye(L, 222, 222, -1, "#3f7fb0", "#8fd0e8", "#1e3e62", lash=lash, ew=25, eh=14, tilt=2.0, sharp=1.0, pupil="#152436")
        draw_eye(L, 290, 222, 1, "#3f7fb0", "#8fd0e8", "#1e3e62", lash=lash, ew=25, eh=14, tilt=2.0, sharp=1.0, pupil="#152436")
        draw_brow(L, 222, 222, -1, hair_d, style="straight", thick=5.0, slope=-1.5, length=34)
        draw_brow(L, 290, 222, 1, hair_d, style="straight", thick=5.0, slope=-1.5, length=34)
        draw_nose(L, 256, 254, shadow=skin_dp, highlight=skin_hi, len=10)
        draw_mouth(L, 256, 286, w=13, style="smile", dark="#7a3e3a", skin_shadow=skin_sh, lw=2.8)
    S.draw(features, "features", blur=0.15)

    # ---- hair front: bangs, side locks, highlights --------------------------
    def hair_front(L):
        # main crown mass
        L.path("M 178 232 C 160 196 168 140 198 110 C 216 92 240 86 256 90 C 276 84 300 92 318 112 C 346 142 352 196 334 232 C 328 208 322 190 308 172 C 294 158 276 150 256 148 C 236 150 216 158 204 174 C 190 190 184 210 178 232 Z", fill=hair_b)
        # bang locks sweeping across forehead
        bangs = [
            [(206, 150), (188, 176), (190, 206), (200, 188), (214, 164), (230, 150)],
            [(228, 140), (212, 164), (214, 192), (228, 170), (246, 146), (256, 138)],
            [(250, 136), (240, 160), (246, 184), (258, 164), (268, 142), (276, 134)],
            [(274, 138), (270, 162), (284, 190), (290, 166), (292, 146), (300, 136)],
            [(300, 142), (296, 164), (312, 196), (316, 172), (314, 150), (318, 144)],
        ]
        for pts in bangs:
            L.poly(pts, fill=hair_b)
        # side locks framing face
        L.path("M 190 152 C 172 182 168 224 176 262 C 182 240 188 214 204 182 Z", fill=hair_b)
        L.path("M 322 152 C 340 182 344 224 336 262 C 330 240 324 214 308 182 Z", fill=hair_b)
        # soft tousled crown tufts (varied, leaning right)
        for pts in [[(198, 116), (184, 92), (210, 102)], [(218, 98), (228, 72), (242, 90)], [(250, 94), (268, 68), (276, 92)],
                    [(282, 94), (304, 78), (302, 104)], [(310, 112), (332, 100), (326, 124)]]:
            L.path(f"M {pts[0][0]} {pts[0][1]} Q {pts[1][0]} {pts[1][1]} {pts[2][0]} {pts[2][1]} Q {pts[1][0] + 8} {pts[1][1] + 10} {(pts[0][0] + pts[2][0]) / 2 + 8:.1f} {pts[2][1] + 8} Z", fill=hair_b)
        # darker root lines
        L.path("M 256 92 C 248 112 244 128 246 142", fill=None, stroke=hair_d, sw=3.0, opacity=0.55)
        L.path("M 228 98 C 214 118 204 134 200 150", fill=None, stroke=hair_d, sw=2.6, opacity=0.45)
        L.path("M 286 96 C 298 116 306 132 310 148", fill=None, stroke=hair_d, sw=2.6, opacity=0.45)
        L.path("M 206 152 L 216 160 L 196 198 L 188 202 Z", fill=hair_d, opacity=0.4)
        L.path("M 306 152 L 296 160 L 314 198 L 322 202 Z", fill=hair_d, opacity=0.45)
    S.draw(hair_front, "hair_front", blur=0.3)

    def hair_shine(L):
        # warm highlights following the crown & locks
        L.path("M 200 138 C 222 112 258 104 292 116", fill=None, stroke=hair_h, sw=8.5, opacity=0.75)
        L.path("M 206 146 C 228 124 258 118 280 124", fill=None, stroke=hair_l, sw=4.0, opacity=0.8)
        L.path("M 214 150 C 220 160 224 170 226 178", fill=None, stroke=hair_l, sw=3.2, opacity=0.75)
        L.path("M 260 138 C 264 148 268 158 272 166", fill=None, stroke=hair_l, sw=3.0, opacity=0.7)
        L.path("M 292 136 C 296 146 298 156 298 164", fill=None, stroke=hair_l, sw=3.0, opacity=0.65)
        L.path("M 180 120 C 190 102 208 90 228 84", fill=None, stroke=hair_h, sw=4.0, opacity=0.6)
        L.path("M 286 88 C 304 92 320 104 330 120", fill=None, stroke=hair_l, sw=4.0, opacity=0.55)
        # soft outline
        L.path("M 178 232 C 160 196 168 140 198 110 C 216 92 240 86 256 90 C 276 84 300 92 318 112 C 346 142 352 196 334 232", fill=None, stroke=hair_d, sw=2.6, opacity=0.7)
    S.draw(hair_shine, "hair_shine", blur=0.7)

    # ---- warm rim light from the left + sword hilt hint ---------------------
    def rim(L):
        # warm rim light along left hair, cloak, pauldron
        rim_light(L, [(182, 150), (172, 180), (172, 214), (178, 240)], "#ffb45e", sw=4.5, opacity=0.8)
        rim_light(L, [(196, 114), (208, 100), (226, 92)], "#ffc470", sw=4.0, opacity=0.7)
        rim_light(L, [(172, 356), (120, 372), (84, 404), (60, 448)], "#ffb860", sw=4.2, opacity=0.65)
        rim_light(L, [(56, 470), (66, 432), (98, 400), (142, 390)], "#fff0c8", sw=3.2, opacity=0.9)
        rim_light(L, [(86, 486), (98, 462), (122, 448)], "#ffd68a", sw=2.6, opacity=0.75)
    S.draw(rim, "rim", blur=0.5)

    # clean dark outlines for cel-shaded armor/cloak readability
    def outlines(L):
        col = "#111a2c"
        L.path("M 52 476 C 60 424 98 392 150 388 C 166 388 178 398 180 414", fill=None, stroke=col, sw=2.6, opacity=0.65)
        L.path("M 460 476 C 452 424 414 392 362 388 C 346 388 334 398 332 414", fill=None, stroke=col, sw=2.6, opacity=0.7)
        L.path("M 74 500 C 90 478 120 468 152 470 C 156 486 140 504 112 510 C 96 512 82 508 74 500 Z", fill=None, stroke=col, sw=2.2, opacity=0.55)
        L.path("M 438 500 C 422 478 392 468 360 470 C 356 486 372 504 400 510 C 416 512 430 508 438 500 Z", fill=None, stroke=col, sw=2.2, opacity=0.6)
        L.path("M 174 232 C 156 196 164 142 196 110 C 214 92 238 88 256 92 C 274 88 298 92 316 110 C 348 142 356 196 338 232", fill=None, stroke="#2e180e", sw=2.8, opacity=0.75)
        L.path("M 168 352 C 120 360 76 400 48 470", fill=None, stroke=col, sw=2.6, opacity=0.55)
    S.draw(outlines, "outlines", blur=0.25)

    # floating warm motes & sparkles
    def motes(L):
        rnd2 = random.Random(131)
        for _ in range(26):
            x = rnd2.choice([rnd2.uniform(20, 150), rnd2.uniform(370, 500)])
            y = rnd2.uniform(60, 470)
            L.circle(x, y, rnd2.uniform(1.0, 3.2), fill=rnd2.choice(["#ffd88a", "#ffe8b8", "#ffb860"]), opacity=rnd2.uniform(0.3, 0.8))
        for (x, y, r) in [(108, 132, 5), (398, 122, 4), (436, 300, 3.5), (74, 336, 3.5)]:
            L.line(x - r, y, x + r, y, "#ffe8b8", sw=1.6, opacity=0.8)
            L.line(x, y - r, x, y + r, "#ffe8b8", sw=1.6, opacity=0.8)
    S.draw(motes, "motes", blur=0.4, mode="screen")

    S.glow(70, 300, 200, 260, "#ffb050", inner=0.4, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_rowan", accent="#f0a848", vg=0.6, seed=111)


# ============================================================================
# 2. LYRA - sharp-eyed archer woman, auburn braid, forest-green hooded cloak
# ============================================================================
def portrait_lyra():
    S = Scene("portrait_lyra", W, H)
    portrait_bg(S, accent="#d8b050", seed=201, glow="#27384e", glow_y=205)
    # palette
    hair_b, hair_l, hair_h, hair_d = "#9a4026", "#cc6432", "#e88a48", "#54200f"
    skin, skin_sh, skin_dp, skin_hi = "#eab890", "#c68a62", "#985f48", "#ffe0c0"
    hood_b, hood_l, hood_h, hood_d = "#2c4c36", "#436c4a", "#6a9660", "#13261a"
    leather, leather_l, leather_d = "#7a4a2c", "#a86a40", "#3e2314"
    lash = "#2a1614"

    # ---- hood (back) and cloak -------------------------------------------------
    def hood_back(L):
        # outer hood mass framing head
        L.path("M 120 512 C 104 430 116 330 152 256 C 176 196 214 152 256 140 C 298 152 336 196 360 256 C 396 330 408 430 392 512 Z", fill=hood_b)
        # hood highlight on left side (light from left)
        L.path("M 120 512 C 104 430 116 330 152 256 C 172 206 200 168 232 150 C 196 190 168 248 154 320 C 142 388 140 456 148 512 Z", fill=hood_l, opacity=0.85)
        # inner hood shadow around the head
        L.path("M 164 380 C 150 316 164 232 196 186 C 214 162 236 152 256 152 C 276 152 298 162 316 186 C 348 232 362 316 348 380 C 330 340 310 290 256 286 C 202 290 182 340 164 380 Z", fill=hood_d)
        # hood rim highlight
        L.path("M 158 252 C 182 194 218 154 256 142 C 294 154 330 194 354 252", fill=None, stroke=hood_h, sw=5.0, opacity=0.6)
    S.draw(hood_back, "hood_back", blur=0.6)

    # ---- cloak over shoulders ---------------------------------------------------
    def cloak(L):
        L.path("M 36 524 C 48 452 86 402 150 376 C 190 360 226 372 256 392 C 286 372 322 360 362 376 C 426 402 464 452 476 524 Z", fill=hood_b)
        # left lit folds
        L.path("M 36 524 C 48 452 86 402 150 376 C 176 366 202 368 226 378 C 180 400 132 446 108 524 Z", fill=hood_l, opacity=0.9)
        L.path("M 60 524 C 76 466 110 420 160 394 C 128 430 108 474 100 524 Z", fill=hood_h, opacity=0.35)
        # right shadow folds
        L.path("M 476 524 C 464 452 426 402 362 376 C 336 366 310 368 286 378 C 332 400 380 446 404 524 Z", fill=hood_d, opacity=0.8)
        # fold lines
        for d in ["M 150 380 C 128 420 114 470 110 524", "M 190 382 C 176 420 170 470 172 524", "M 362 380 C 384 420 398 470 402 524", "M 322 382 C 336 420 342 470 340 524"]:
            L.path(d, fill=None, stroke=hood_d, sw=3.2, opacity=0.5)
        # gold clasp at collar
        L.path("M 206 400 C 230 386 244 398 256 412 C 268 398 282 386 306 400", fill=None, stroke="#d8b050", sw=4.0, opacity=0.9)
        L.circle(256, 416, 11, fill="#c99a3c")
        L.circle(256, 416, 7.5, fill="#efc86a")
        L.poly([(256, 409), (262, 416), (256, 423), (250, 416)], fill="#2c5a3c")
        L.circle(253, 413, 2.0, fill="#fff0c0", opacity=0.85)
        # leather quiver strap across chest
        L.path("M 336 392 L 360 404 L 196 524 L 166 524 Z", fill=leather)
        L.path("M 336 392 L 346 397 L 178 524 L 166 524 Z", fill=leather_l, opacity=0.75)
        for k in range(5):
            t = (k + 0.7) / 6.0
            x0 = lerp(338, 188, t)
            y0 = lerp(396, 520, t)
            L.line(x0, y0, x0 + 22, y0 + 10, leather_d, sw=1.6, opacity=0.55)
    S.draw(cloak, "cloak", blur=0.5)

    # ---- braid (back part) + quiver arrows behind left shoulder ----------------
    def arrows(L):
        for (x0, y0, x1, y1) in [(86, 392, 62, 300), (100, 388, 92, 284), (114, 390, 122, 296), (74, 398, 40, 322)]:
            L.line(x0, y0, x1, y1, "#caa878", sw=3.0)
        # fletchings
        for (x, y, ang, col) in [(64, 312, -0.25, "#e8e0c8"), (94, 296, 0.05, "#f0e8d0"), (121, 306, 0.2, "#d8d0b8"), (44, 330, -0.55, "#e0d8c0")]:
            for k in (-1, 1):
                fx = x + k * 7
                L.poly([(x, y - 16), (fx + k * 3, y - 4), (fx, y + 18), (x, y + 12)], fill=col)
                L.line(fx, y - 2, fx - k * 1.2, y + 14, "#8a8068", sw=1.2, opacity=0.6)
            L.rect(x - 2.5, y + 8, 5, 10, fill="#b8402a")
    S.draw(arrows, "arrows", blur=0.3)

    # ---- neck --------------------------------------------------------------------
    def neck(L):
        L.path("M 228 290 L 228 352 C 232 384 244 396 256 400 C 268 396 280 384 284 352 L 284 290 Z", fill=skin)
        L.path("M 228 290 L 228 330 C 236 350 246 356 256 356 C 266 356 276 350 284 330 L 284 290 Z", fill=skin_sh, opacity=0.9)
        L.path("M 238 352 C 244 372 250 384 256 396 L 256 356 Z", fill=skin_dp, opacity=0.35)
    S.draw(neck, "neck", blur=0.4)

    # ---- hair back ---------------------------------------------------------------
    def hair_back(L):
        L.path("M 178 236 C 166 190 174 140 204 112 C 222 96 244 90 256 92 C 272 90 292 96 310 112 C 340 140 346 190 334 236 L 342 268 L 324 262 L 328 294 L 304 280 L 292 304 L 256 286 L 220 304 L 208 280 L 184 294 L 188 262 L 170 268 Z", fill=hair_b)
        # darker underside
        L.path("M 170 268 L 188 262 L 184 294 L 208 280 L 220 304 L 256 286 L 292 304 L 304 280 L 328 294 L 324 262 L 342 268 C 348 280 348 288 338 298 C 310 308 286 308 256 308 C 226 308 202 308 174 298 C 164 288 164 280 170 268 Z", fill=hair_d, opacity=0.7)
    S.draw(hair_back, "hair_back", blur=0.4)

    # ---- face --------------------------------------------------------------------
    def face(L):
        L.path(face_path(cx=256, top=112, jaw=0.95, chin=320, temple=66, cheek=62, jaw_w=40), fill=skin)
        # hair shadow on forehead
        L.path("M 196 152 C 218 170 240 162 256 170 C 274 160 296 168 316 150 L 316 126 L 196 126 Z", fill=skin_sh, opacity=0.72)
        # side shading (right)
        L.path("M 318 158 C 322 196 316 232 298 262 C 290 282 274 302 256 318 C 282 310 300 290 312 262 C 324 232 326 194 318 158 Z", fill=skin_sh, opacity=0.7)
    S.draw(face, "face_base", blur=0.6)
    def face_soft(L):
        L.ellipse(296, 254, 13, 32, fill=skin_sh, opacity=0.35, rot=-14)
        L.ellipse(214, 254, 12, 30, fill=skin_hi, opacity=0.30, rot=14)
        L.ellipse(216, 250, 16, 7, fill="#ee8a78", opacity=0.30)
        L.ellipse(294, 250, 16, 7, fill="#ee8a78", opacity=0.26)
        L.ellipse(222, 212, 25, 8, fill=skin_sh, opacity=0.42, rot=-4)
        L.ellipse(288, 212, 25, 8, fill=skin_sh, opacity=0.42, rot=4)
        L.ellipse(244, 174, 28, 15, fill=skin_hi, opacity=0.32, rot=-8)
        L.ellipse(254, 236, 4.5, 17, fill=skin_hi, opacity=0.38)
    S.draw(face_soft, "face_soft", blur=4.5)

    # ear + earring (visible on screen-right)
    def ear(L):
        L.path("M 320 212 C 336 200 346 220 342 244 C 338 260 328 266 320 256 Z", fill=skin_sh)
        L.path("M 326 218 C 334 212 338 226 334 242", fill=None, stroke=skin_dp, sw=2.0, opacity=0.6)
        L.circle(327, 264, 5.5, fill=None, stroke="#e8b850", sw=2.6)
        L.circle(327, 272, 2.6, fill="#ffe08a")
    S.draw(ear, "ear", blur=0.3)

    # ---- features ----------------------------------------------------------------
    def features(L):
        draw_eye(L, 222, 222, -1, "#4f9a52", "#b4e070", "#1e4a2e", lash=lash, ew=25, eh=12.0, tilt=3.6, sharp=1.6, pupil="#14281a")
        draw_eye(L, 290, 222, 1, "#4f9a52", "#b4e070", "#1e4a2e", lash=lash, ew=25, eh=12.0, tilt=3.6, sharp=1.6, pupil="#14281a")
        draw_brow(L, 222, 222, -1, hair_d, style="arch", thick=3.8, slope=-2.0, length=34, lift=1.5)
        draw_brow(L, 290, 222, 1, hair_d, style="arch", thick=3.8, slope=-2.0, length=34, lift=1.5)
        draw_nose(L, 256, 252, shadow=skin_dp, highlight=skin_hi, len=9)
        draw_mouth(L, 256, 284, w=12.5, style="confident", dark="#7a3a3c", lip_fill="#cc6a6a", skin_shadow=skin_sh, lw=2.8)
    S.draw(features, "features", blur=0.15)

    # ---- hair front: side-swept bangs ---------------------------------------------
    def hair_front(L):
        # crown mass
        L.path("M 180 236 C 164 194 172 140 202 110 C 220 92 242 88 256 92 C 276 86 300 94 316 114 C 342 144 350 194 334 236 C 330 210 318 186 300 168 C 282 154 262 148 256 148 C 238 152 216 162 202 178 C 190 196 184 216 180 236 Z", fill=hair_b)
        # side-swept bangs (parted near screen-left, sweeping right across brow)
        L.path("M 208 150 C 232 140 262 138 288 146 C 314 154 326 172 328 196 C 318 180 304 168 284 162 C 262 156 234 158 212 168 C 204 176 198 190 194 206 C 192 186 198 166 208 150 Z", fill=hair_b)
        L.path("M 216 152 C 228 172 246 190 270 200 C 262 184 258 168 262 152 C 248 144 232 144 216 152 Z", fill=hair_b)
        L.path("M 272 150 C 276 170 288 190 306 204 C 302 184 304 168 316 158 C 302 150 286 146 272 150 Z", fill=hair_b)
        # lock near right temple sweeping out
        L.path("M 316 160 C 338 186 346 224 338 268 C 330 246 322 222 308 194 Z", fill=hair_b)
        # left side lock framing cheek
        L.path("M 196 160 C 176 190 168 230 176 270 C 180 246 186 220 202 190 Z", fill=hair_b)
        # darker strand definitions
        L.path("M 224 146 C 252 142 286 148 312 166", fill=None, stroke=hair_d, sw=2.8, opacity=0.5)
        L.path("M 258 132 C 252 150 252 172 262 192", fill=None, stroke=hair_d, sw=2.4, opacity=0.45)
        L.path("M 282 138 C 282 156 288 176 302 194", fill=None, stroke=hair_d, sw=2.4, opacity=0.45)
        # loose flyaway strands (wind)
        L.path("M 190 118 C 168 106 146 106 128 118", fill=None, stroke=hair_b, sw=3.4, opacity=0.9)
        L.path("M 182 136 C 160 130 140 136 124 148", fill=None, stroke=hair_l, sw=2.4, opacity=0.8)
        L.path("M 330 122 C 350 112 368 114 384 124", fill=None, stroke=hair_b, sw=3.0, opacity=0.85)
    S.draw(hair_front, "hair_front", blur=0.3)

    def hair_shine(L):
        L.path("M 204 132 C 232 108 272 104 304 122", fill=None, stroke=hair_h, sw=8.0, opacity=0.72)
        L.path("M 214 138 C 240 120 270 116 292 124", fill=None, stroke=hair_l, sw=3.8, opacity=0.8)
        L.path("M 236 148 C 254 146 274 148 292 156", fill=None, stroke=hair_l, sw=3.2, opacity=0.75)
        L.path("M 186 186 C 178 212 176 236 176 258", fill=None, stroke=hair_l, sw=3.0, opacity=0.7)
        L.path("M 328 186 C 336 212 340 238 338 258", fill=None, stroke=hair_l, sw=3.0, opacity=0.6)
        L.path("M 180 236 C 164 194 172 140 202 110 C 220 92 242 88 256 92 C 276 86 300 94 316 114 C 342 144 350 194 334 236", fill=None, stroke=hair_d, sw=2.6, opacity=0.65)
    S.draw(hair_shine, "hair_shine", blur=0.7)

    # ---- auburn braid over screen-left shoulder ------------------------------------
    def braid(L):
        # braid links from behind ear/neck down across left shoulder to chest bottom
        pts = [(196, 302), (188, 326), (176, 350), (166, 376), (158, 402), (152, 428), (150, 456), (152, 484), (156, 512)]
        for i in range(len(pts) - 1):
            x0, y0 = pts[i]
            x1, y1 = pts[i + 1]
            cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
            ang = math.degrees(math.atan2(y1 - y0, x1 - x0)) - 90
            # alternating plait lobes
            side = -1 if i % 2 == 0 else 1
            rx, ry = 17.0 - i * 0.4, 14.0
            # dark base lobe
            L.ellipse(cx, cy, rx + 2, ry + 2, fill=hair_d, rot=ang)
            # main lobe
            L.ellipse(cx + side * 2.5, cy, rx, ry, fill=hair_b, rot=ang)
            # lit halves (light from upper-left)
            L.ellipse(cx - 4 + side * 2.5, cy - 2.5, rx * 0.62, ry * 0.55, fill=hair_l, rot=ang, opacity=0.9)
            L.ellipse(cx - 7 + side * 2.5, cy - 5, rx * 0.28, ry * 0.25, fill=hair_h, rot=ang, opacity=0.85)
            # plait groove
            L.path(f"M {cx - side * 10:.1f} {cy - 4:.1f} Q {cx + side * 2:.1f} {cy:.1f} {cx + side * 10:.1f} {cy + 6:.1f}", fill=None, stroke=hair_d, sw=2.0, opacity=0.55)
        # tie at the end with gold band
        L.ellipse(154, 500, 15, 5, fill="#d8a848", rot=80)
        L.ellipse(153, 500, 15, 2.2, fill="#ffe08a", rot=80, opacity=0.8)
        # tail tuft below tie
        L.path("M 146 504 C 142 520 142 530 146 540 L 158 540 C 166 526 170 512 168 500 Z", fill=hair_b)
        L.path("M 148 506 C 145 520 145 530 148 540", fill=None, stroke=hair_h, sw=2.4, opacity=0.7)
    S.draw(braid, "braid", blur=0.3)

    # ---- bow limb at screen-right edge ---------------------------------------------
    def bow(L):
        # recurved wooden bow behind shoulder, right edge
        d = "M 500 140 C 440 176 420 250 438 330 C 452 392 470 452 452 524"
        L.path(d, fill=None, stroke="#4a2c18", sw=11.0)
        L.path(d, fill=None, stroke="#8a5a32", sw=6.0)
        L.path("M 498 142 C 442 180 424 250 442 328 C 456 390 472 450 456 520", fill=None, stroke="#c08a52", sw=1.8, opacity=0.7)
        # bowstring
        L.line(497, 144, 454, 522, "#e8e0cc", sw=1.6, opacity=0.8)
        # leather grip wrap
        for k in range(5):
            t = k / 4.0
            L.line(431 + t * 14, 360 + t * 26, 449 + t * 12, 356 + t * 26, "#2e1a0e", sw=2.2, opacity=0.7)
    S.draw(bow, "bow", blur=0.3)

    # ---- raised forearm with leather bracer gripping the bow (bottom right) --------
    def bracer(L):
        # dark green sleeve from the bottom edge up to the elbow/forearm
        L.path("M 344 524 C 352 494 372 468 404 444 L 446 478 C 420 496 402 512 392 524 Z", fill=hood_b)
        L.path("M 344 524 C 352 494 372 468 404 444 L 418 456 C 390 478 372 502 364 524 Z", fill=hood_l, opacity=0.85)
        # leather bracer wrapped around the forearm
        L.path("M 398 448 L 444 420 L 482 434 L 462 478 L 436 482 Z", fill=leather)
        L.path("M 398 448 L 444 420 L 452 424 L 408 454 Z", fill=leather_l, opacity=0.85)
        L.path("M 436 482 L 462 478 L 482 434 L 474 432 L 456 470 L 440 472 Z", fill=leather_d, opacity=0.85)
        # stitched seams and straps
        for (ax, ay, bx, by) in [(414, 442, 450, 478), (428, 432, 464, 466), (408, 452, 440, 480)]:
            L.line(ax, ay, bx, by, leather_d, sw=3.0, opacity=0.7)
            L.line(ax + 1.5, ay - 1.5, bx + 1.5, by - 1.5, "#d09a62", sw=1.0, opacity=0.6)
        # brass buckles
        for (bx, by) in [(438, 452), (454, 442), (424, 466)]:
            L.rect(bx - 4, by - 4, 8, 8, fill="#e0b056", rx=1.5, ry=1.5)
            L.rect(bx - 2, by - 2, 4, 4, fill="#7a5424")
        # gloved hand / knuckles wrapping the bow grip
        L.ellipse(468, 408, 20, 17, fill=skin_sh, rot=-35)
        L.ellipse(466, 404, 19, 15, fill="#e4b48c", rot=-35)
        for k in range(4):
            fx = 456 + k * 8
            fy = 394 - k * 5
            L.ellipse(fx, fy + k * 1.2, 6.5, 5.0, fill="#f0c49c", rot=-35)
            L.path(f"M {fx - 2:.1f} {fy + 4:.1f} Q {fx + 2:.1f} {fy + 2:.1f} {fx + 4:.1f} {fy - 3:.1f}", fill=None, stroke="#a86e50", sw=1.6, opacity=0.6)
        # thumb
        L.ellipse(452, 410, 10, 6, fill="#eab88e", rot=-20)
        # fingerless glove back strap
        L.path("M 446 420 L 474 430 L 478 418 L 452 406 Z", fill=leather, opacity=0.92)
        L.circle(462, 420, 3.0, fill="#e8b85a")
    S.draw(bracer, "bracer", blur=0.25)

    # ---- rim light & floating leaves / motes ---------------------------------------
    def rim(L):
        rim_light(L, [(190, 120), (168, 158), (150, 214), (140, 268)], "#ffd27a", sw=4.2, opacity=0.78)
        rim_light(L, [(134, 292), (122, 350), (118, 412)], "#ffc870", sw=4.0, opacity=0.62)
        rim_light(L, [(44, 512), (60, 452), (94, 408), (140, 382)], "#ffd688", sw=3.6, opacity=0.6)
        rim_light(L, [(122, 500), (134, 440), (158, 396), (186, 372)], "#a8d888", sw=2.6, opacity=0.55)
    S.draw(rim, "rim", blur=0.5)

    def leaves(L):
        rnd2 = random.Random(231)
        for _ in range(22):
            x = rnd2.choice([rnd2.uniform(30, 140), rnd2.uniform(380, 490)])
            y = rnd2.uniform(60, 460)
            r = rnd2.uniform(3.5, 8.0)
            col = rnd2.choice(["#7ab068", "#a8d278", "#e0c060", "#ffd88a", "#5a9658"])
            ang = rnd2.uniform(0, 180)
            L.ellipse(x, y, r, r * 0.44, fill=col, opacity=rnd2.uniform(0.35, 0.8), rot=ang)
        for (x, y, r) in [(116, 122, 5), (398, 150, 4), (430, 290, 3.5), (66, 330, 3.5), (372, 250, 3.0)]:
            L.line(x - r, y, x + r, y, "#ffe8b0", sw=1.6, opacity=0.8)
            L.line(x, y - r, x, y + r, "#ffe8b0", sw=1.6, opacity=0.8)
    S.draw(leaves, "leaves", blur=0.4, mode="screen")

    S.glow(80, 290, 190, 250, "#ffc060", inner=0.35, power=2.2, opacity=0.18, mode="screen")
    return portrait_finish(S, "portrait_lyra", accent="#d8b050", vg=0.6, seed=211)


# ============================================================================
# 3. MAREN - serene mage woman, dark violet hair, silver circlet, arcane glow
# ============================================================================
def portrait_maren():
    S = Scene("portrait_maren", W, H)
    portrait_bg(S, accent="#9a7cff", seed=301, mid="#151a38", glow="#2a3058", glow_y=205)

    # faint arcane sigil rings behind the character
    def sigil(L):
        cx, cy = 256, 232
        for (r, sw, op) in [(206, 2.0, 0.22), (190, 1.2, 0.20), (150, 1.6, 0.16)]:
            L.circle(cx, cy, r, fill=None, stroke="#9ab0ff", sw=sw, opacity=op)
        for k in range(24):
            a = k * math.tau / 24 + 0.13
            r0, r1 = (168, 182) if k % 3 else (162, 186)
            L.line(cx + math.cos(a) * r0, cy + math.sin(a) * r0, cx + math.cos(a) * r1, cy + math.sin(a) * r1, "#b4c4ff", sw=1.8, opacity=0.32)
        # hexagram-like inscribed triangles
        for off in (0, 60):
            pts = [(cx + math.cos(math.radians(k * 120 + off - 90)) * 150, cy + math.sin(math.radians(k * 120 + off - 90)) * 150) for k in range(3)]
            L.polyline(pts + [pts[0]], stroke="#a8b8ff", sw=1.4, opacity=0.18)
        # small four-point stars at ring
        for k in range(6):
            a = k * math.tau / 6 + 0.5
            px, py = cx + math.cos(a) * 198, cy + math.sin(a) * 198
            L.poly([(px, py - 6), (px + 2.2, py - 2.2), (px + 6, py), (px + 2.2, py + 2.2), (px, py + 6), (px - 2.2, py + 2.2), (px - 6, py), (px - 2.2, py - 2.2)], fill="#c8d4ff", opacity=0.55)
    S.draw(sigil, "sigil", blur=0.5, mode="screen")

    # palette
    hair_b, hair_l, hair_h, hair_d = "#3e2c74", "#6a50b8", "#a48cf0", "#1c1244"
    skin, skin_sh, skin_dp, skin_hi = "#f3d6cc", "#caa2b0", "#987292", "#fff4ee"
    robe_b, robe_l, robe_h, robe_d = "#252a70", "#3e48aa", "#7078e0", "#111340"
    silver, silver_l, silver_d = "#b8c2d8", "#f0f4fc", "#6a7494"
    lash = "#1e1634"

    # ---- back hair: long flowing violet mass ---------------------------------
    def hair_back(L):
        L.path("M 172 236 C 150 190 164 132 200 106 C 222 90 244 86 256 90 C 270 86 292 90 314 106 C 350 132 364 190 342 236 C 366 300 384 390 372 460 C 362 494 344 516 330 524 L 182 524 C 168 516 150 494 140 460 C 128 390 146 300 172 236 Z", fill=hair_b)
        # deeper inner tone
        L.path("M 200 300 C 170 360 156 440 164 524 L 348 524 C 356 440 342 360 312 300 Z", fill=hair_d, opacity=0.7)
        # flowing strands
        for (d, col, sw, op) in [("M 168 262 C 140 340 130 430 146 508", hair_l, 3.4, 0.55), ("M 156 300 C 132 370 126 446 138 512", hair_h, 1.8, 0.45),
                                 ("M 346 262 C 374 340 384 430 368 508", hair_l, 3.4, 0.5), ("M 358 300 C 382 370 388 446 376 512", hair_h, 1.8, 0.35),
                                 ("M 182 330 C 166 392 162 462 172 520", hair_d, 3.0, 0.5), ("M 332 330 C 348 392 352 462 342 520", hair_d, 3.0, 0.55)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(hair_back, "hair_back", blur=0.5)

    # ---- neck ------------------------------------------------------------------
    def neck(L):
        L.path("M 230 290 L 230 352 C 234 382 246 394 256 398 C 266 394 278 382 282 352 L 282 290 Z", fill=skin)
        L.path("M 230 290 L 230 330 C 238 348 248 354 256 354 C 264 354 274 348 282 330 L 282 290 Z", fill=skin_sh, opacity=0.9)
    S.draw(neck, "neck", blur=0.4)

    # ---- robe, high collar, mantle with gold trim ------------------------------
    def robe(L):
        # shoulders / main robe
        L.path("M 30 524 C 44 456 84 406 152 378 C 190 362 228 374 256 394 C 284 374 322 362 360 378 C 428 406 468 456 482 524 Z", fill=robe_b)
        # lit left folds
        L.path("M 30 524 C 44 456 84 406 152 378 C 178 368 204 370 226 380 C 178 404 130 450 104 524 Z", fill=robe_l, opacity=0.9)
        L.path("M 58 524 C 76 466 112 420 164 392 C 130 432 108 476 98 524 Z", fill=robe_h, opacity=0.35)
        # shadow right
        L.path("M 482 524 C 468 456 428 406 360 378 C 334 368 310 370 288 380 C 336 404 384 450 410 524 Z", fill=robe_d, opacity=0.75)
        # central stole / front panel
        L.path("M 228 400 L 284 400 L 300 524 L 212 524 Z", fill="#1a1e56")
        L.path("M 244 404 L 268 404 L 276 524 L 236 524 Z", fill="#343c94", opacity=0.9)
        # gold embroidery down the stole
        L.line(256, 434, 256, 524, "#e0c060", sw=2.6, opacity=0.85)
        for k in range(4):
            yy = 452 + k * 18
            L.poly([(256, yy - 6), (262, yy), (256, yy + 6), (250, yy)], fill=None, stroke="#f0d478", sw=1.8, opacity=0.85)
        # mantle / shawl collar with gold edging
        L.path("M 150 378 C 186 360 226 372 256 396 C 286 372 326 360 362 378 C 376 398 372 430 346 448 C 312 428 282 420 256 430 C 230 420 200 428 166 448 C 140 430 136 398 150 378 Z", fill=robe_l)
        L.path("M 150 378 C 186 360 226 372 256 396 C 272 384 290 374 310 372 C 280 384 262 402 256 412 C 228 396 196 388 164 398 C 152 396 148 386 150 378 Z", fill=robe_h, opacity=0.6)
        L.path("M 166 448 C 200 428 230 420 256 430 C 282 420 312 428 346 448", fill=None, stroke="#e0c060", sw=3.6, opacity=0.9)
        L.path("M 154 384 C 188 368 224 378 256 400 C 288 378 324 368 358 384", fill=None, stroke="#f0d478", sw=2.2, opacity=0.7)
        # standing collar behind neck
        L.path("M 196 384 C 194 352 214 330 256 322 C 298 330 318 352 316 384 C 296 402 276 406 256 404 C 236 406 216 402 196 384 Z", fill=robe_b)
        L.path("M 196 384 C 194 352 214 330 256 322 C 250 344 244 368 236 396 C 220 394 206 390 196 384 Z", fill=robe_l, opacity=0.9)
        L.path("M 198 382 C 198 354 216 334 256 325", fill=None, stroke="#f0d478", sw=2.4, opacity=0.8)
        L.path("M 314 382 C 314 354 296 334 256 325", fill=None, stroke="#d0ae58", sw=2.0, opacity=0.6)
        # silver star clasp at chest
        L.circle(256, 436, 13, fill=silver)
        L.circle(256, 436, 9.5, fill=silver_l)
        star = []
        for k in range(8):
            a = k * math.pi / 4 - math.pi / 2
            rr = 7.5 if k % 2 == 0 else 3.2
            star.append((256 + math.cos(a) * rr, 436 + math.sin(a) * rr))
        L.poly(star, fill="#6a5ad8")
        L.circle(253, 433, 2.4, fill="#e8ecff", opacity=0.9)
    S.draw(robe, "robe", blur=0.45)

    # ---- hair front locks falling over shoulders -------------------------------
    def front_locks(L):
        # long lock over screen-left shoulder
        L.path("M 180 230 C 160 286 152 360 158 440 C 162 486 170 512 182 524 L 214 524 C 198 480 192 420 196 360 C 198 314 206 270 214 240 Z", fill=hair_b)
        L.path("M 180 242 C 166 300 160 372 166 446 C 170 482 176 506 182 520 C 184 476 178 410 184 348 C 188 306 198 266 208 240 Z", fill=hair_l, opacity=0.85)
        L.path("M 184 270 C 176 330 174 400 180 466", fill=None, stroke=hair_h, sw=2.6, opacity=0.6)
        # long lock over screen-right shoulder (shadow side)
        L.path("M 332 230 C 352 286 360 360 354 440 C 350 486 342 512 330 524 L 298 524 C 314 480 320 420 316 360 C 314 314 306 270 298 240 Z", fill=hair_b)
        L.path("M 332 242 C 346 300 352 372 346 446 C 342 482 336 506 330 520 C 328 476 334 410 328 348 C 324 306 314 266 304 240 Z", fill=hair_l, opacity=0.6)
        L.path("M 328 270 C 336 330 338 400 332 466", fill=None, stroke=hair_h, sw=2.4, opacity=0.45)
        L.path("M 180 230 C 160 286 152 360 158 440 C 162 486 170 512 182 524", fill=None, stroke=hair_d, sw=2.4, opacity=0.6)
        L.path("M 332 230 C 352 286 360 360 354 440 C 350 486 342 512 330 524", fill=None, stroke=hair_d, sw=2.4, opacity=0.65)
    S.draw(front_locks, "front_locks", blur=0.35)

    # ---- face ------------------------------------------------------------------
    def face(L):
        L.path(face_path(cx=256, top=108, jaw=0.93, chin=320, temple=66, cheek=62, jaw_w=39), fill=skin)
        L.path("M 196 150 C 218 166 240 160 256 168 C 274 158 296 164 316 148 L 316 124 L 196 124 Z", fill=skin_sh, opacity=0.65)
        L.path("M 318 156 C 322 194 316 232 298 262 C 290 282 274 302 256 318 C 282 310 300 290 312 262 C 324 232 326 192 318 156 Z", fill=skin_sh, opacity=0.66)
    S.draw(face, "face_base", blur=0.6)
    def face_soft(L):
        L.ellipse(296, 254, 13, 32, fill=skin_sh, opacity=0.32, rot=-14)
        L.ellipse(214, 254, 12, 30, fill=skin_hi, opacity=0.32, rot=14)
        L.ellipse(216, 250, 16, 7, fill="#ee9aa0", opacity=0.32)
        L.ellipse(294, 250, 16, 7, fill="#ee9aa0", opacity=0.28)
        L.ellipse(222, 214, 25, 8, fill=skin_sh, opacity=0.38, rot=-4)
        L.ellipse(288, 214, 25, 8, fill=skin_sh, opacity=0.38, rot=4)
        L.ellipse(244, 174, 28, 15, fill=skin_hi, opacity=0.34, rot=-8)
        L.ellipse(254, 238, 4.5, 17, fill=skin_hi, opacity=0.38)
    S.draw(face_soft, "face_soft", blur=4.5)

    # ---- features ----------------------------------------------------------------
    def features(L):
        draw_eye(L, 222, 224, -1, "#6a5cd8", "#b8b0ff", "#2a2268", lash=lash, ew=25, eh=13.6, tilt=1.0, sharp=0.4, pupil="#161040")
        draw_eye(L, 290, 224, 1, "#6a5cd8", "#b8b0ff", "#2a2268", lash=lash, ew=25, eh=13.6, tilt=1.0, sharp=0.4, pupil="#161040")
        draw_brow(L, 222, 224, -1, hair_d, style="arch", thick=3.5, slope=-1.4, length=33, lift=0.5)
        draw_brow(L, 290, 224, 1, hair_d, style="arch", thick=3.5, slope=-1.4, length=33, lift=0.5)
        draw_nose(L, 256, 252, shadow=skin_dp, highlight=skin_hi, len=9)
        draw_mouth(L, 256, 284, w=11.5, style="soft", dark="#7a3a5a", lip_fill="#c26484", skin_shadow=skin_sh, lw=2.6)
    S.draw(features, "features", blur=0.15)

    # ---- hair front: center-parted curtain bangs -------------------------------
    def hair_front(L):
        # crown mass
        L.path("M 180 236 C 162 194 170 136 200 108 C 220 90 242 86 256 90 C 274 84 298 92 314 110 C 344 140 350 194 334 236 C 324 208 308 186 286 170 C 274 162 264 156 256 150 C 246 158 234 166 220 176 C 200 192 186 212 180 236 Z", fill=hair_b)
        # left curtain bang sweeping down along the left cheek
        L.path("M 256 148 C 238 136 210 138 190 160 C 174 180 166 214 170 262 C 176 234 188 204 210 184 C 228 168 246 160 258 158 Z", fill=hair_b)
        L.path("M 240 140 C 216 146 196 168 184 200 C 180 216 176 236 176 254 C 184 222 198 194 220 176 C 232 164 246 154 256 150 Z", fill=hair_l, opacity=0.85)
        # right curtain bang sweeping down along the right cheek
        L.path("M 256 148 C 274 136 302 138 322 160 C 338 180 346 214 342 262 C 336 234 324 204 302 184 C 284 168 266 160 254 158 Z", fill=hair_b)
        L.path("M 272 140 C 296 146 316 168 328 200 C 332 216 336 236 336 254 C 328 222 314 194 292 176 C 280 164 266 154 256 150 Z", fill=hair_l, opacity=0.7)
        # center strand highlight & part
        L.path("M 256 124 C 250 144 248 160 256 178", fill=None, stroke=hair_d, sw=2.6, opacity=0.55)
        L.path("M 256 100 C 248 112 242 122 236 132", fill=None, stroke=hair_d, sw=2.4, opacity=0.45)
        # small top strands
        L.path("M 256 150 C 258 160 260 170 258 180", fill=None, stroke=hair_b, sw=3.0, opacity=0.9)
        # outline
        L.path("M 180 236 C 162 194 170 136 200 108 C 220 90 242 86 256 90 C 274 84 298 92 314 110 C 344 140 350 194 334 236", fill=None, stroke=hair_d, sw=2.6, opacity=0.65)
    S.draw(hair_front, "hair_front", blur=0.3)

    def hair_shine(L):
        L.path("M 196 140 C 216 114 238 104 256 102", fill=None, stroke=hair_h, sw=7.0, opacity=0.65)
        L.path("M 262 100 C 286 102 308 116 324 140", fill=None, stroke=hair_l, sw=6.0, opacity=0.65)
        L.path("M 192 170 C 182 196 176 222 174 246", fill=None, stroke=hair_h, sw=3.6, opacity=0.7)
        L.path("M 204 158 C 194 178 186 204 182 230", fill=None, stroke=hair_l, sw=2.6, opacity=0.7)
        L.path("M 320 170 C 330 196 336 222 338 246", fill=None, stroke=hair_l, sw=3.4, opacity=0.6)
        L.path("M 308 158 C 318 178 326 204 330 230", fill=None, stroke=hair_h, sw=2.4, opacity=0.55)
    S.draw(hair_shine, "hair_shine", blur=0.7)

    # ---- silver circlet with violet gem -----------------------------------------
    def circlet(L):
        # band arcs across the forehead / hairline
        band = "M 190 176 C 206 158 232 150 256 150 C 280 150 306 158 322 176"
        L.path(band, fill=None, stroke=silver_d, sw=8.0)
        L.path(band, fill=None, stroke=silver, sw=5.2)
        L.path("M 192 172 C 208 156 232 148 256 148", fill=None, stroke=silver_l, sw=2.0, opacity=0.95)
        # center setting: crescent cradle + gem
        L.path("M 232 156 C 240 168 272 168 280 156 C 274 176 264 186 256 190 C 248 186 238 176 232 156 Z", fill=silver)
        L.path("M 238 162 C 244 170 250 174 256 178", fill=None, stroke=silver_l, sw=1.8, opacity=0.9)
        gem = [(256, 148), (268, 166), (256, 190), (244, 166)]
        L.poly(gem, fill="#4a3cc0")
        L.poly([(256, 148), (268, 166), (256, 190)], fill="#7a6cf0")
        L.poly([(256, 154), (262, 166), (256, 180), (250, 166)], fill="#b8b0ff", opacity=0.9)
        L.circle(252, 162, 2.8, fill="#ffffff", opacity=0.95)
        # side small moon ornaments
        for (mx, my, s) in [(210, 164, 1), (302, 164, -1)]:
            L.path(f"M {mx + s * 7:.1f} {my - 7:.1f} C {mx - s * 6:.1f} {my - 5:.1f} {mx - s * 6:.1f} {my + 8:.1f} {mx + s * 7:.1f} {my + 7:.1f} C {mx + s * 1:.1f} {my + 3:.1f} {mx + s * 1:.1f} {my - 3:.1f} {mx + s * 7:.1f} {my - 7:.1f} Z", fill=silver_l)
        # hanging tiny gem drops at the sides of the circlet
        for (dx, dy) in [(200, 172), (312, 172)]:
            L.line(dx, dy, dx, dy + 14, silver, sw=1.8)
            L.circle(dx, dy + 17, 4.2, fill="#8a7cf0")
            L.circle(dx - 1.2, dy + 15.8, 1.5, fill="#ffffff", opacity=0.9)
    S.draw(circlet, "circlet", blur=0.25)
    S.glow(256, 166, 44, 34, "#9a8cff", inner=0.55, power=2.0, opacity=0.65)

    # ---- arcane orb & spell wisps (screen right) ----------------------------------
    def magic(L):
        # swirling ribbon of magic rising on the right
        for (d, col, sw, op) in [("M 470 520 C 420 470 450 420 432 380 C 416 344 440 320 452 300", "#7a8cff", 9.0, 0.35),
                                 ("M 470 520 C 430 462 458 424 438 384 C 422 350 446 324 454 304", "#c0b0ff", 2.6, 0.8),
                                 ("M 84 520 C 120 470 92 430 110 392 C 124 360 100 334 92 314", "#7a8cff", 8.0, 0.30),
                                 ("M 84 520 C 116 464 90 426 108 390 C 122 360 102 336 94 318", "#c0b0ff", 2.2, 0.7)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # orb
        L.circle(444, 286, 26, fill="#5a4ed8", opacity=0.55)
        L.circle(444, 286, 21, fill="#8a80ff")
        L.circle(440, 280, 12, fill="#c8c0ff", opacity=0.9)
        L.circle(435, 274, 5.5, fill="#ffffff", opacity=0.95)
        # orbit ring
        L.ellipse(444, 288, 38, 11, fill=None, stroke="#cfd6ff", sw=2.2, opacity=0.75, rot=-22)
        L.ellipse(444, 288, 38, 11, fill=None, stroke="#9aa8ff", sw=3.6, opacity=0.3, rot=-22)
        # small arcane diamonds & runes floating
        for (x, y, r, c, op) in [(410, 236, 6, "#d4e0ff", 0.85), (470, 330, 5, "#b4a8ff", 0.8), (390, 322, 4, "#e0e8ff", 0.7),
                                 (100, 290, 5, "#d4e0ff", 0.8), (70, 344, 4, "#b4a8ff", 0.7), (130, 240, 4, "#e0e8ff", 0.7)]:
            L.poly([(x, y - r * 1.3), (x + r, y), (x, y + r * 1.3), (x - r, y)], fill=c, opacity=op)
            L.circle(x, y, r * 2.6, fill=c, opacity=op * 0.22)
    S.draw(magic, "magic", blur=0.6, mode="screen")
    S.glow(444, 286, 86, 86, "#9a8cff", inner=0.6, power=2.0, opacity=0.7)
    S.glow(444, 286, 30, 30, "#e4e0ff", inner=0.9, power=2.2, opacity=0.8)

    # ---- cool rim light & star particles -------------------------------------------
    def rim(L):
        rim_light(L, [(196, 116), (172, 152), (158, 206), (152, 262)], "#c4b4ff", sw=4.0, opacity=0.75)
        rim_light(L, [(338, 160), (350, 214), (360, 274)], "#8a94ff", sw=3.2, opacity=0.55)
        rim_light(L, [(156, 384), (112, 412), (76, 456), (56, 510)], "#a8b4ff", sw=3.4, opacity=0.5)
    S.draw(rim, "rim", blur=0.5)

    def sparkles(L):
        rnd2 = random.Random(331)
        for _ in range(34):
            x = rnd2.uniform(30, 482)
            y = rnd2.uniform(50, 490)
            if 170 < x < 342 and 110 < y < 400:
                continue
            r = rnd2.uniform(0.9, 2.6)
            c = rnd2.choice(["#cfd8ff", "#a8b4ff", "#ffffff", "#d8b8ff"])
            L.circle(x, y, r, fill=c, opacity=rnd2.uniform(0.35, 0.85))
        for (x, y, r) in [(122, 118, 5.5), (402, 126, 4.5), (392, 398, 4.0), (74, 250, 4.0), (462, 196, 3.5)]:
            L.line(x - r, y, x + r, y, "#e4e8ff", sw=1.6, opacity=0.85)
            L.line(x, y - r, x, y + r, "#e4e8ff", sw=1.6, opacity=0.85)
            L.circle(x, y, 1.8, fill="#ffffff", opacity=0.9)
    S.draw(sparkles, "sparkles", blur=0.35, mode="screen")

    S.glow(90, 280, 190, 250, "#8a7cff", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    S.glow(440, 290, 150, 190, "#8a7cff", inner=0.4, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_maren", accent="#9a7cff", vg=0.62, seed=311)


# ============================================================================
# 4. EIRA - valiant frost warden, platinum hair, ice-blue eyes, fur-trimmed armor
# ============================================================================
def portrait_eira():
    S = Scene("portrait_eira", W, H)
    portrait_bg(S, accent="#8ad8ff", seed=401, mid="#131c36", glow="#283c5c", glow_y=205)

    # palette
    hair_b, hair_l, hair_h, hair_d, hair_dp = "#c8d8ee", "#eef6ff", "#ffffff", "#8fa6ca", "#5f7aa4"
    skin, skin_sh, skin_dp, skin_hi = "#f4eaea", "#c4c6de", "#9296ba", "#ffffff"
    arm, arm_l, arm_h, arm_d = "#a8bcd4", "#e2ecf8", "#ffffff", "#566f92"
    fur, fur_l, fur_sh, fur_dp = "#e8f0fa", "#ffffff", "#b0c4e0", "#88a2c6"
    blue, blue_l, blue_d = "#2f68a6", "#5a9ad6", "#163b66"
    lash = "#1e2644"

    # ---- long flowing back hair ---------------------------------------------
    def hair_back(L):
        L.path("M 170 236 C 148 190 162 130 200 104 C 222 88 244 84 256 88 C 268 84 290 88 312 104 C 350 130 364 190 342 236 C 372 296 392 380 384 452 C 378 492 356 516 336 524 L 176 524 C 156 516 134 492 128 452 C 120 380 140 296 170 236 Z", fill=hair_b)
        L.path("M 200 300 C 170 364 156 440 164 524 L 348 524 C 356 440 342 364 312 300 Z", fill=hair_d, opacity=0.7)
        for (d, col, sw, op) in [("M 164 270 C 136 344 122 430 138 506", hair_l, 3.6, 0.8), ("M 150 310 C 124 372 114 452 126 516", hair_h, 2.0, 0.8),
                                 ("M 348 270 C 376 344 390 430 374 506", hair_l, 3.2, 0.7), ("M 362 310 C 388 372 398 452 386 516", hair_h, 1.8, 0.65),
                                 ("M 182 330 C 166 392 160 462 170 518", hair_dp, 2.8, 0.45), ("M 330 330 C 346 392 352 462 342 518", hair_dp, 2.8, 0.45)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(hair_back, "hair_back", blur=0.5)

    # ---- fur mantle behind shoulders (cloudy fluffy ruff) --------------------------
    def fur_back(L):
        rnd2 = random.Random(411)
        # soft base body of the ruff
        L.path("M 84 452 C 88 396 130 344 194 326 C 216 320 236 332 256 344 C 276 332 296 320 318 326 C 382 344 424 396 428 452 C 424 470 412 482 396 482 L 116 482 C 100 482 88 470 84 452 Z", fill=fur_sh)
        # irregular cloud puffs along the arc (bulk shadow layer)
        puffs = []
        for i in range(30):
            t = (i + 0.5) / 30.0
            ang = lerp(math.radians(188), math.radians(352), t)
            rad = 132 + rnd2.uniform(-14, 12) - 12 * math.sin(t * math.pi)
            cx = 256 + math.cos(ang) * (rad + 16) * 0.9
            cy = 392 + math.sin(ang) * rad * 0.62
            r = rnd2.uniform(17, 28) + 5 * math.sin(t * math.pi)
            puffs.append((cx, cy, r))
        for (cx, cy, r) in puffs:
            L.circle(cx + 3, cy + 5, r, fill=fur_dp, opacity=0.85)
        for (cx, cy, r) in puffs:
            L.circle(cx, cy, r, fill=fur_sh)
    S.draw(fur_back, "fur_back_sh", blur=0.8)
    def fur_back_lit(L):
        rnd2 = random.Random(411)
        puffs = []
        for i in range(30):
            t = (i + 0.5) / 30.0
            ang = lerp(math.radians(188), math.radians(352), t)
            rad = 132 + rnd2.uniform(-14, 12) - 12 * math.sin(t * math.pi)
            cx = 256 + math.cos(ang) * (rad + 16) * 0.9
            cy = 392 + math.sin(ang) * rad * 0.62
            r = rnd2.uniform(17, 28) + 5 * math.sin(t * math.pi)
            puffs.append((cx, cy, r, t))
        for (cx, cy, r, t) in puffs:
            # lit puffs: more on the lit (left) side
            k = (1.0 - t) * 0.7 + 0.3
            L.circle(cx - 3, cy - 4, r * (0.78 + 0.08 * k), fill=fur, opacity=0.55 + 0.4 * k)
            if (t < 0.55 or rnd2.random() < 0.35):
                L.circle(cx - 6, cy - 8, r * 0.42, fill=fur_l, opacity=0.65 + 0.3 * k)
        # wispy fur strands
        for _ in range(16):
            t = rnd2.random()
            ang = lerp(math.radians(190), math.radians(350), t)
            cx = 256 + math.cos(ang) * 136 * 0.96
            cy = 392 + math.sin(ang) * 132 * 0.64
            L.path(f"M {cx:.1f} {cy:.1f} Q {cx + rnd2.uniform(-10, 10):.1f} {cy + 12:.1f} {cx + rnd2.uniform(-16, 16):.1f} {cy + 22:.1f}",
                   fill=None, stroke=fur_l, sw=2.0, opacity=0.55)
    S.draw(fur_back_lit, "fur_back_lit", blur=1.6)

    # ---- neck --------------------------------------------------------------------
    def neck(L):
        L.path("M 230 292 L 230 354 C 234 384 246 396 256 400 C 266 396 278 384 282 354 L 282 292 Z", fill=skin)
        L.path("M 230 292 L 230 332 C 238 350 248 356 256 356 C 264 356 274 350 282 332 L 282 292 Z", fill=skin_sh, opacity=0.9)
    S.draw(neck, "neck", blur=0.4)

    # ---- silver-blue armor torso --------------------------------------------------
    def torso(L):
        # blue under-cloak / side cloth
        L.path("M 34 524 C 44 462 78 414 138 384 C 112 430 96 476 92 524 Z", fill=blue)
        L.path("M 34 524 C 44 462 78 414 138 384 C 122 420 108 462 102 524 Z", fill=blue_l, opacity=0.6)
        L.path("M 478 524 C 468 462 434 414 374 384 C 400 430 416 476 420 524 Z", fill=blue_d)
        # breastplate
        L.path("M 140 404 C 180 384 222 398 256 416 C 290 398 332 384 372 404 C 422 426 452 470 462 524 L 50 524 C 60 470 90 426 140 404 Z", fill=arm)
        # lit left plane
        L.path("M 140 404 C 180 384 222 398 256 416 L 256 524 L 50 524 C 60 470 90 426 140 404 Z", fill=arm_l, opacity=0.7)
        # shadow right plane
        L.path("M 300 398 C 330 402 354 418 374 444 L 356 524 L 256 524 L 256 416 C 270 406 284 400 300 398 Z", fill=arm_d, opacity=0.5)
        # center ridge & trim
        L.line(256, 418, 256, 524, arm_d, sw=3.0, opacity=0.65)
        L.path("M 256 420 C 256 452 256 490 256 524", fill=None, stroke=arm_h, sw=1.8, opacity=0.55)
        L.path("M 146 408 C 182 390 220 402 252 420", fill=None, stroke=arm_h, sw=3.2, opacity=0.9)
        # gold-ish silver trim lines
        L.path("M 130 440 C 160 430 200 438 248 452", fill=None, stroke="#d8c48c", sw=3.0, opacity=0.8)
        L.path("M 382 440 C 352 430 312 438 264 452", fill=None, stroke="#b89c68", sw=2.6, opacity=0.65)
        # gorget under the neck
        L.path("M 204 386 C 226 398 242 412 256 424 C 270 412 286 398 308 386 C 318 398 322 412 318 424 C 296 416 276 418 256 434 C 236 418 216 416 194 424 C 190 412 194 398 204 386 Z", fill=arm)
        L.path("M 204 386 C 226 398 242 412 256 424 L 256 434 C 236 418 216 416 194 424 C 190 412 194 398 204 386 Z", fill=arm_l, opacity=0.9)
        L.path("M 198 420 C 220 414 240 418 256 432 C 272 418 292 414 314 420", fill=None, stroke="#d8c48c", sw=2.8, opacity=0.85)

        # ---- big fur-trimmed pauldrons (left then right) ----
        # left pauldron plate
        L.path("M 42 486 C 52 430 94 394 152 390 C 172 390 188 402 190 422 C 154 426 128 450 116 488 C 108 508 74 510 42 486 Z", fill=arm)
        L.path("M 42 486 C 52 430 94 394 152 390 C 166 390 178 396 186 408 C 144 410 104 434 84 480 C 74 494 58 494 42 486 Z", fill=arm_l)
        L.path("M 56 486 C 70 448 100 420 146 408", fill=None, stroke=arm_h, sw=3.6, opacity=0.95)
        L.path("M 84 500 C 96 468 120 446 158 434", fill=None, stroke=arm_d, sw=2.6, opacity=0.6)
        # blue enamel band + star
        L.path("M 64 486 C 82 458 112 444 158 438 L 162 452 C 122 458 94 474 78 500 Z", fill=blue)
        L.path("M 64 486 C 82 458 112 444 158 438 L 160 444 C 118 450 88 466 70 492 Z", fill=blue_l, opacity=0.85)
        L.circle(120, 456, 5.0, fill="#e8f4ff")
        L.circle(120, 456, 2.4, fill="#7ad0ff")
        # lower lame
        L.path("M 70 508 C 92 486 124 478 154 482 C 154 500 136 516 108 520 C 92 522 78 516 70 508 Z", fill="#7f96b6")
        L.path("M 70 508 C 92 486 124 478 154 482 L 150 490 C 124 488 96 496 80 514 Z", fill=arm_l, opacity=0.65)

        # right pauldron (shadow)
        L.path("M 470 486 C 460 430 418 394 360 390 C 340 390 324 402 322 422 C 358 426 384 450 396 488 C 404 508 438 510 470 486 Z", fill=arm)
        L.path("M 470 486 C 460 430 418 394 360 390 C 346 390 334 396 326 408 C 368 410 408 434 428 480 C 438 494 454 494 470 486 Z", fill=arm_d, opacity=0.7)
        L.path("M 456 486 C 442 448 412 420 366 408", fill=None, stroke=arm_l, sw=3.2, opacity=0.75)
        L.path("M 448 486 C 430 458 400 444 354 438 L 350 452 C 390 458 418 474 434 500 Z", fill=blue_d)
        L.path("M 448 486 C 430 458 400 444 354 438 L 352 444 C 394 450 424 466 442 492 Z", fill=blue, opacity=0.9)
        L.circle(390, 456, 5.0, fill="#cfe4f8")
        L.circle(390, 456, 2.4, fill="#5ab8f0")
        L.path("M 442 508 C 420 486 388 478 358 482 C 358 500 376 516 404 520 C 420 522 434 516 442 508 Z", fill="#607a9c")
        L.path("M 442 508 C 420 486 388 478 358 482 L 362 490 C 388 488 416 496 432 514 Z", fill=arm_l, opacity=0.4)
        # rivets
        for (rx, ry) in [(150, 402), (106, 430), (362, 402), (406, 430)]:
            L.circle(rx, ry, 3.8, fill="#dfe8f4")
            L.circle(rx - 1, ry - 1, 1.6, fill="#ffffff", opacity=0.9)
        # dark outlines
        col = "#16243a"
        L.path("M 42 486 C 52 430 94 394 152 390 C 172 390 188 402 190 422", fill=None, stroke=col, sw=2.6, opacity=0.6)
        L.path("M 470 486 C 460 430 418 394 360 390 C 340 390 324 402 322 422", fill=None, stroke=col, sw=2.6, opacity=0.65)
    S.draw(torso, "torso", blur=0.4)

    # ---- fluffy fur trim draped over the top of each pauldron ---------------------
    def fur_front_sh(L):
        rnd2 = random.Random(412)
        for base in [(50, 462, 1, 1.0), (462, 462, -1, 1.0)]:
            bx, by, s, sc = base
            # soft base band
            L.path(f"M {bx - s * 2:.1f} {by + 6:.1f} C {bx + s * 6:.1f} {by - 34:.1f} {bx + s * 44:.1f} {by - 60:.1f} {bx + s * 94:.1f} {by - 54:.1f} "
                   f"C {bx + s * 104:.1f} {by - 36:.1f} {bx + s * 96:.1f} {by - 16:.1f} {bx + s * 76:.1f} {by - 8:.1f} "
                   f"C {bx + s * 50:.1f} {by - 4:.1f} {bx + s * 20:.1f} {by + 4:.1f} {bx - s * 2:.1f} {by + 6:.1f} Z", fill=fur_sh)
            for i in range(11):
                t = (i + 0.5) / 11.0
                px = bx + s * (t * 88) + rnd2.uniform(-4, 4)
                py = by - math.sin(t * math.pi) * 30 - 16 + t * 12 + rnd2.uniform(-5, 5)
                r = rnd2.uniform(13, 20) * (0.75 + 0.5 * math.sin(t * math.pi)) * sc
                L.circle(px + 2, py + 4, r, fill=fur_dp, opacity=0.8)
                L.circle(px, py, r, fill=fur_sh)
            # tufts drooping down over the plate
            for _ in range(6):
                t = rnd2.uniform(0.1, 0.92)
                px = bx + s * (t * 88)
                py = by - math.sin(t * math.pi) * 28 - 8 + t * 12
                L.path(f"M {px - 7:.1f} {py:.1f} Q {px + rnd2.uniform(-4, 4):.1f} {py + 16:.1f} {px + rnd2.uniform(-3, 3):.1f} {py + rnd2.uniform(20, 28):.1f} "
                       f"Q {px + 9:.1f} {py + 14:.1f} {px + 8:.1f} {py:.1f} Z", fill=fur_sh, opacity=0.95)
    S.draw(fur_front_sh, "fur_front_sh", blur=0.6)
    def fur_front_lit(L):
        rnd2 = random.Random(413)
        for base in [(50, 462, 1, 1.0), (462, 462, -1, 0.9)]:
            bx, by, s, sc = base
            for i in range(11):
                t = (i + 0.5) / 11.0
                px = bx + s * (t * 88) + rnd2.uniform(-4, 4)
                py = by - math.sin(t * math.pi) * 30 - 16 + t * 12 + rnd2.uniform(-5, 5)
                r = rnd2.uniform(13, 20) * (0.75 + 0.5 * math.sin(t * math.pi)) * sc
                lit = (1.0 - t) * 0.8 + 0.2 if s > 0 else t * 0.8 + 0.2
                L.circle(px - 3, py - 4, r * 0.78, fill=fur, opacity=(0.5 + 0.45 * lit) * sc)
                if rnd2.random() < 0.75:
                    L.circle(px - 5, py - 7, r * 0.42, fill=fur_l, opacity=(0.55 + 0.4 * lit) * sc)
            # fine strand strokes
            for _ in range(12):
                t = rnd2.random()
                px = bx + s * (t * 86 + rnd2.uniform(-3, 3))
                py = by - math.sin(t * math.pi) * 30 - 14 + t * 12 + rnd2.uniform(-6, 8)
                ln = rnd2.uniform(8, 16)
                L.path(f"M {px:.1f} {py:.1f} Q {px + s * 3:.1f} {py + ln * 0.6:.1f} {px + s * 1.5:.1f} {py + ln:.1f}", fill=None, stroke=fur_l, sw=1.5, opacity=0.6)
    S.draw(fur_front_lit, "fur_front_lit", blur=0.8)

    # ---- hair back/side locks in front of fur --------------------------------------
    def front_locks(L):
        # left side lock sweeping down over the fur (lit)
        L.path("M 180 232 C 160 286 150 360 156 432 C 160 466 168 486 178 498 C 190 466 192 410 194 356 C 196 310 204 268 212 240 Z", fill=hair_b)
        L.path("M 180 244 C 166 298 158 364 162 430 C 165 460 170 478 176 492 C 178 458 176 404 182 348 C 186 308 196 268 206 240 Z", fill=hair_l, opacity=0.95)
        L.path("M 184 272 C 176 330 172 390 176 450", fill=None, stroke=hair_h, sw=2.8, opacity=0.9)
        # right side lock (shadow side)
        L.path("M 332 232 C 352 286 362 360 356 432 C 352 466 344 486 334 498 C 322 466 320 410 318 356 C 316 310 308 268 300 240 Z", fill=hair_b)
        L.path("M 332 244 C 346 298 354 364 350 430 C 347 460 342 478 336 492 C 334 458 336 404 330 348 C 326 308 316 268 306 240 Z", fill=hair_d, opacity=0.6)
        L.path("M 328 272 C 336 330 340 390 336 450", fill=None, stroke=hair_l, sw=2.6, opacity=0.8)
        L.path("M 180 232 C 160 286 150 360 156 432 C 160 466 168 486 178 498", fill=None, stroke=hair_dp, sw=2.2, opacity=0.55)
        L.path("M 332 232 C 352 286 362 360 356 432 C 352 466 344 486 334 498", fill=None, stroke=hair_dp, sw=2.2, opacity=0.6)
    S.draw(front_locks, "front_locks", blur=0.35)

    # ---- face -----------------------------------------------------------------------
    def face(L):
        L.path(face_path(cx=256, top=108, jaw=0.92, chin=320, temple=66, cheek=62, jaw_w=39), fill=skin)
        L.path("M 196 150 C 218 166 240 160 256 168 C 274 158 296 164 316 148 L 316 124 L 196 124 Z", fill=skin_sh, opacity=0.65)
        L.path("M 318 156 C 322 194 316 232 298 262 C 290 282 274 302 256 318 C 282 310 300 290 312 262 C 324 232 326 192 318 156 Z", fill=skin_sh, opacity=0.62)
    S.draw(face, "face_base", blur=0.6)
    def face_soft(L):
        L.ellipse(296, 254, 13, 32, fill=skin_sh, opacity=0.3, rot=-14)
        L.ellipse(214, 254, 12, 30, fill=skin_hi, opacity=0.34, rot=14)
        L.ellipse(216, 250, 16, 7, fill="#eea0b0", opacity=0.32)
        L.ellipse(294, 250, 16, 7, fill="#eea0b0", opacity=0.30)
        L.ellipse(222, 214, 25, 8, fill=skin_sh, opacity=0.38, rot=-4)
        L.ellipse(288, 214, 25, 8, fill=skin_sh, opacity=0.38, rot=4)
        L.ellipse(244, 174, 28, 15, fill=skin_hi, opacity=0.36, rot=-8)
        L.ellipse(254, 238, 4.5, 17, fill=skin_hi, opacity=0.4)
    S.draw(face_soft, "face_soft", blur=4.5)

    # ---- features -------------------------------------------------------------------
    def features(L):
        draw_eye(L, 222, 224, -1, "#3aa8e0", "#b4f0ff", "#145080", lash=lash, ew=25, eh=13.8, tilt=2.4, sharp=1.0, pupil="#0e3050")
        draw_eye(L, 290, 224, 1, "#3aa8e0", "#b4f0ff", "#145080", lash=lash, ew=25, eh=13.8, tilt=2.4, sharp=1.0, pupil="#0e3050")
        draw_brow(L, 222, 224, -1, "#8ea4c8", style="straight", thick=3.8, slope=-1.2, length=33, lift=0.2)
        draw_brow(L, 290, 224, 1, "#8ea4c8", style="straight", thick=3.8, slope=-1.2, length=33, lift=0.2)
        draw_nose(L, 256, 252, shadow=skin_dp, highlight=skin_hi, len=9)
        draw_mouth(L, 256, 284, w=11.5, style="soft", dark="#6a4660", lip_fill="#c87888", skin_shadow=skin_sh, lw=2.6)
    S.draw(features, "features", blur=0.15)

    # ---- hair front: swept fringe with side part (left side bared, right swept) ------
    def hair_front(L):
        # crown mass
        L.path("M 180 236 C 162 194 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 194 334 236 C 326 210 312 188 290 170 C 274 160 262 152 248 146 C 228 156 206 172 194 198 C 186 214 182 226 180 236 Z", fill=hair_b)
        # main fringe swept from part (near 238,132) across to the right temple
        L.path("M 236 134 C 262 130 292 142 316 164 C 336 184 344 214 340 262 C 334 232 322 204 300 186 C 278 168 254 158 228 158 C 208 166 192 186 184 214 C 180 188 196 156 236 134 Z", fill=hair_b)
        # layered lock detail sweeping right
        L.path("M 246 142 C 272 142 300 158 320 184 C 330 198 336 216 338 238 C 328 212 312 190 288 174 C 270 162 252 154 236 152 Z", fill=hair_l, opacity=0.9)
        L.path("M 212 156 C 232 150 256 154 278 166", fill=None, stroke=hair_d, sw=2.4, opacity=0.5)
        L.path("M 256 138 C 280 146 306 166 322 194", fill=None, stroke=hair_d, sw=2.2, opacity=0.42)
        # left side short sweep from part back toward left temple
        L.path("M 236 134 C 214 134 190 150 174 180 C 166 198 164 218 166 240 C 172 212 184 190 204 174 C 218 162 232 154 244 150 Z", fill=hair_b)
        L.path("M 226 138 C 204 142 184 162 172 190", fill=None, stroke=hair_l, sw=5.0, opacity=0.8)
        # windblown flyaway strands
        L.path("M 190 116 C 168 102 144 100 124 110", fill=None, stroke=hair_b, sw=3.2, opacity=0.9)
        L.path("M 326 120 C 350 108 372 110 390 122", fill=None, stroke=hair_b, sw=3.0, opacity=0.85)
        L.path("M 176 140 C 158 134 140 138 124 150", fill=None, stroke=hair_l, sw=2.2, opacity=0.8)
        # outline
        L.path("M 180 236 C 162 194 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 194 334 236", fill=None, stroke=hair_dp, sw=2.4, opacity=0.6)
    S.draw(hair_front, "hair_front", blur=0.3)

    def hair_shine(L):
        L.path("M 204 130 C 224 104 246 96 262 96", fill=None, stroke=hair_h, sw=7.5, opacity=0.9)
        L.path("M 272 98 C 294 104 312 120 324 142", fill=None, stroke=hair_h, sw=6.0, opacity=0.8)
        L.path("M 250 140 C 276 142 302 158 320 184", fill=None, stroke=hair_h, sw=4.0, opacity=0.85)
        L.path("M 182 190 C 176 206 172 222 170 236", fill=None, stroke=hair_l, sw=3.4, opacity=0.85)
        L.path("M 176 176 C 198 156 220 144 240 138", fill=None, stroke=hair_h, sw=3.2, opacity=0.75)
    S.draw(hair_shine, "hair_shine", blur=0.7)

    # ---- snowflake hairpin above left ear (screen-left) ----------------------------
    def hairpin(L):
        snow_flake(L, 190, 196, 15, color="#dff4ff", opacity=0.95, sw=2.4, rot=0.2)
        L.circle(190, 196, 5.0, fill="#6ac4f4")
        L.circle(188, 194, 2.2, fill="#ffffff", opacity=0.95)
        L.circle(190, 196, 12, fill="#8ad8ff", opacity=0.25)
    S.draw(hairpin, "hairpin", blur=0.3)
    S.glow(190, 196, 34, 34, "#8ad8ff", inner=0.5, power=2.0, opacity=0.5)

    # ---- cool blue rim light + snowflakes + sparkles ---------------------------------
    def rim(L):
        rim_light(L, [(196, 114), (172, 150), (158, 204), (152, 262)], "#c4ecff", sw=4.4, opacity=0.85)
        rim_light(L, [(162, 292), (152, 350), (152, 410)], "#9ad8ff", sw=3.8, opacity=0.65)
        rim_light(L, [(150, 392), (104, 412), (68, 450), (48, 500)], "#c8ecff", sw=3.4, opacity=0.55)
        rim_light(L, [(338, 160), (350, 214), (356, 270)], "#8fc8f4", sw=3.0, opacity=0.5)
        # small snow accents resting on fur
        for (x, y, r) in [(78, 430, 5)]:
            snow_flake(L, x, y, r, color="#ffffff", opacity=0.9, sw=1.6)
    S.draw(rim, "rim", blur=0.5)

    def weather(L):
        rnd2 = random.Random(431)
        # floating snowflakes of various sizes
        for (x, y, r, op, rot) in [(92, 118, 11, 0.7, 0.1), (410, 132, 9, 0.65, 0.5), (446, 250, 7, 0.55, 0.2), (66, 300, 8, 0.6, 0.7),
                                   (392, 368, 6, 0.55, 0.3), (118, 384, 5.5, 0.5, 0.9), (456, 396, 5, 0.45, 0.4), (58, 190, 5, 0.5, 0.0),
                                   (360, 66, 6, 0.5, 0.2), (150, 66, 5, 0.45, 0.6)]:
            snow_flake(L, x, y, r, color="#e8f6ff", opacity=op, sw=max(1.3, r * 0.2), rot=rot)
        # tiny snow dust & ice sparkles
        for _ in range(60):
            x = rnd2.uniform(20, 492)
            y = rnd2.uniform(30, 490)
            if 180 < x < 334 and 110 < y < 400:
                continue
            c = rnd2.choice(["#ffffff", "#cfeeff", "#a8dcff", "#e8f8ff"])
            L.circle(x, y, rnd2.uniform(0.8, 2.6), fill=c, opacity=rnd2.uniform(0.3, 0.85))
        for (x, y, r) in [(136, 84, 5), (424, 300, 4), (74, 242, 4), (398, 190, 3.5)]:
            L.line(x - r, y, x + r, y, "#e8f8ff", sw=1.6, opacity=0.85)
            L.line(x, y - r, x, y + r, "#e8f8ff", sw=1.6, opacity=0.85)
    S.draw(weather, "weather", blur=0.4, mode="screen")

    S.glow(90, 270, 200, 260, "#8ad4ff", inner=0.38, power=2.2, opacity=0.24, mode="screen")
    S.glow(256, 440, 190, 90, "#bfe8ff", inner=0.4, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_eira", accent="#8ad8ff", vg=0.6, seed=411)


# ============================================================================
# 5. ICE KING - towering undead frost monarch, icicle crown, glowing blue eyes
# ============================================================================
def ice_shard(L, x, base_y, w, h, color="#96c8ea", light="#ecf9ff", dark="#3f74a8", rim="#ffffff", lean=0.0):
    tip = (x + lean, base_y - h)
    L.poly([(x - w * 0.5, base_y), (x - w * 0.36 + lean * 0.3, base_y - h * 0.5), (x - w * 0.16 + lean * 0.22, base_y - h * 0.62),
            tip, (x + w * 0.2 + lean * 0.26, base_y - h * 0.56), (x + w * 0.38 + lean * 0.34, base_y - h * 0.46), (x + w * 0.5, base_y)], fill=color)
    L.poly([(x - w * 0.5, base_y), (x - w * 0.36 + lean * 0.3, base_y - h * 0.5), (x - w * 0.16 + lean * 0.22, base_y - h * 0.62), tip,
            (x - w * 0.06 + lean * 0.26, base_y - h * 0.3), (x - w * 0.14, base_y)], fill=light, opacity=0.9)
    L.poly([tip, (x + w * 0.2 + lean * 0.26, base_y - h * 0.56), (x + w * 0.38 + lean * 0.34, base_y - h * 0.46), (x + w * 0.5, base_y),
            (x + w * 0.1, base_y - h * 0.2)], fill=dark, opacity=0.72)
    L.polyline([(x - w * 0.36 + lean * 0.3, base_y - h * 0.5), (x - w * 0.16 + lean * 0.22, base_y - h * 0.62), tip], stroke=rim, sw=max(1.4, w * 0.06), opacity=0.9)


def portrait_ice_king():
    S = Scene("portrait_ice_king", W, H)
    portrait_bg(S, accent="#6ad0ff", seed=501, deep="#03060e", mid="#0e1730", glow="#20365a", glow_y=210)
    # cold mist swirling behind the figure
    def mist(L):
        rnd2 = random.Random(502)
        for _ in range(18):
            ang = rnd2.uniform(0, math.tau)
            rad = rnd2.uniform(90, 250)
            x = 256 + math.cos(ang) * rad
            y = 250 + math.sin(ang) * rad * 0.8
            L.ellipse(x, y, rnd2.uniform(50, 130), rnd2.uniform(12, 28), fill=rnd2.choice(["#6ac4f0", "#4a8ac8", "#9adcf8"]), opacity=rnd2.uniform(0.05, 0.13), rot=rnd2.uniform(-50, 50))
    S.draw(mist, "mist", blur=16, mode="screen")

    # palette
    skin, skin_sh, skin_dp, skin_hi = "#a8bcd8", "#6a84ac", "#3c567e", "#e0eefc"
    hair_b, hair_l, hair_h, hair_d = "#b8cde4", "#dcebf8", "#f4fbff", "#6a86a8"
    arm, arm_l, arm_h, arm_d = "#1c2a46", "#32486c", "#6a8cb4", "#0a1222"
    ice, ice_l, ice_d = "#8cc4e8", "#e8f8ff", "#3a70a4"
    lash = "#0c1830"

    # ---- ragged mane behind shoulders -----------------------------------------
    def hair_back(L):
        L.path("M 156 250 C 138 200 156 140 196 112 C 220 94 244 88 256 90 C 270 88 294 94 316 112 C 356 140 374 200 356 250 C 388 300 412 380 406 452 C 400 492 382 512 366 524 L 146 524 C 130 512 112 492 106 452 C 100 380 124 300 156 250 Z", fill=hair_d)
        # jagged ragged hair strands falling over shoulders
        rnd2 = random.Random(511)
        for (x0, y0, x1, y1, wd, col) in [(140, 280, 96, 500, 34, hair_b), (156, 300, 132, 512, 30, hair_l), (176, 320, 166, 520, 24, hair_b),
                                          (372, 280, 416, 500, 34, hair_b), (356, 300, 380, 512, 30, hair_l), (336, 320, 346, 520, 24, hair_b),
                                          (120, 330, 78, 470, 22, hair_d), (392, 330, 434, 470, 22, hair_d)]:
            mx = (x0 + x1) * 0.5 + rnd2.uniform(-16, 16)
            my = (y0 + y1) * 0.5
            L.path(f"M {x0 - wd * 0.5:.1f} {y0:.1f} Q {mx - wd * 0.4:.1f} {my:.1f} {x1 - wd * 0.3:.1f} {y1:.1f} L {x1 + wd * 0.35:.1f} {y1 - 12:.1f} Q {mx + wd * 0.5:.1f} {my:.1f} {x0 + wd * 0.5:.1f} {y0:.1f} Z", fill=col)
            L.path(f"M {x0 - wd * 0.1:.1f} {y0 + 20:.1f} Q {mx - wd * 0.05:.1f} {my:.1f} {x1:.1f} {y1 - 10:.1f}", fill=None, stroke=hair_h, sw=2.2, opacity=0.5)
        # wispy strand lines across the upper mane (breaks up the flat silhouette)
        for (d, col, sw, op) in [("M 172 250 C 150 206 166 152 200 126 C 222 110 242 102 256 102", "#9ab6d8", 3.0, 0.7),
                                 ("M 340 250 C 362 206 346 152 312 126 C 290 110 270 102 256 102", "#7f9cc4", 2.8, 0.65),
                                 ("M 160 240 C 146 200 160 156 190 130", "#cfe2f4", 2.6, 0.75),
                                 ("M 352 240 C 366 200 352 156 322 130", "#a8c2e0", 2.4, 0.65),
                                 ("M 178 268 C 166 300 158 350 152 410", "#cfe2f4", 2.2, 0.5),
                                 ("M 334 268 C 346 300 354 350 360 410", "#a8c2e0", 2.2, 0.5)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(hair_back, "hair_back", blur=0.5)

    # ---- high spiked collar blades behind the head --------------------------------
    def collar_back(L):
        # left blades
        L.path("M 122 462 C 112 400 104 336 92 268 C 118 300 146 344 168 386 C 180 408 190 432 196 456 Z", fill=arm)
        L.path("M 122 462 C 112 400 104 336 92 268 C 108 306 128 350 144 396 C 150 418 152 440 150 460 Z", fill=arm_l, opacity=0.85)
        L.path("M 92 268 C 118 300 146 344 168 386 C 180 408 190 432 196 456", fill=None, stroke="#8cc4e8", sw=3.2, opacity=0.85)
        L.path("M 74 470 C 64 420 52 370 34 322 C 62 350 92 390 114 430 C 120 446 124 460 126 474 Z", fill="#16223c")
        L.path("M 34 322 C 62 350 92 390 114 430 C 120 446 124 460 126 474", fill=None, stroke="#5a92c4", sw=2.6, opacity=0.75)
        # right blades
        L.path("M 390 462 C 400 400 408 336 420 268 C 394 300 366 344 344 386 C 332 408 322 432 316 456 Z", fill=arm)
        L.path("M 390 462 C 400 400 408 336 420 268 C 404 306 384 350 368 396 C 362 418 360 440 362 460 Z", fill=arm_l, opacity=0.6)
        L.path("M 420 268 C 394 300 366 344 344 386 C 332 408 322 432 316 456", fill=None, stroke="#8cc4e8", sw=3.2, opacity=0.8)
        L.path("M 438 470 C 448 420 460 370 478 322 C 450 350 420 390 398 430 C 392 446 388 460 386 474 Z", fill="#16223c")
        L.path("M 478 322 C 450 350 420 390 398 430 C 392 446 388 460 386 474", fill=None, stroke="#5a92c4", sw=2.6, opacity=0.7)
    S.draw(collar_back, "collar_back", blur=0.4)

    # ---- massive rimed pauldrons + breastplate ------------------------------------
    def torso(L):
        # chest base
        L.path("M 20 524 C 30 462 66 414 128 392 C 172 378 224 392 256 412 C 288 392 340 378 384 392 C 446 414 482 462 492 524 Z", fill=arm)
        # lit left chest plate
        L.path("M 128 392 C 172 378 224 392 256 412 L 256 524 L 60 524 C 70 466 96 416 128 392 Z", fill=arm_l, opacity=0.75)
        # shadowed right
        L.path("M 320 396 C 360 398 392 420 414 458 L 400 524 L 256 524 L 256 412 C 276 400 298 394 320 396 Z", fill=arm_d, opacity=0.6)
        # central gorget & rib plates
        L.path("M 196 404 C 222 414 242 430 256 440 C 270 430 290 414 316 404 C 330 418 334 436 328 450 C 300 440 278 446 256 462 C 234 446 212 440 184 450 C 178 436 182 418 196 404 Z", fill="#24365a")
        L.path("M 196 404 C 222 414 242 430 256 440 L 256 462 C 234 446 212 440 184 450 C 178 436 182 418 196 404 Z", fill="#3a5480", opacity=0.9)
        L.path("M 188 446 C 214 436 236 442 256 458 C 276 442 298 436 324 446", fill=None, stroke="#7ab4e0", sw=3.0, opacity=0.85)
        # chest plate lines
        for (x0, y0, x1, y1) in [(150, 420, 128, 524), (200, 470, 190, 524), (226, 480, 222, 524), (362, 420, 384, 524), (312, 470, 322, 524), (286, 480, 290, 524)]:
            L.line(x0, y0, x1, y1, arm_d, sw=3.0, opacity=0.65)
            L.line(x0 + 2, y0, x1 + 2, y1, arm_h, sw=1.2, opacity=0.35)
        # broad rim highlights on the breastplate & pauldron crests
        L.path("M 132 398 C 172 384 218 394 250 412", fill=None, stroke="#7fb4e0", sw=4.2, opacity=0.8)
        L.path("M 96 478 C 112 452 140 434 172 424", fill=None, stroke="#9ad0f4", sw=3.2, opacity=0.7)
        L.path("M 416 478 C 400 452 372 434 340 424", fill=None, stroke="#5a8cc0", sw=3.0, opacity=0.65)
        for (x, y, r) in [(120, 430, 4.5), (86, 462, 4.0), (392, 430, 4.5), (426, 462, 4.0), (164, 410, 4.0), (348, 410, 4.0)]:
            L.circle(x, y, r, fill="#bfe6ff")
            L.circle(x - 1, y - 1, r * 0.45, fill="#ffffff", opacity=0.9)
        # glowing frozen heart gem in chest
        L.ellipse(256, 492, 26, 30, fill="#10203c")
        L.ellipse(256, 492, 20, 24, fill="#2c6a9c")
        gem = [(256, 468), (272, 486), (264, 512), (256, 520), (248, 512), (240, 486)]
        L.poly(gem, fill="#6ad0ff")
        L.poly([(256, 468), (250, 490), (256, 520)], fill="#d4f6ff", opacity=0.9)
        L.polyline([(256, 468), (272, 486), (264, 512), (256, 520), (248, 512), (240, 486), (256, 468)], stroke="#0c2440", sw=2.4, opacity=0.85)

        # ---- left pauldron (lit, massive, layered) ----
        L.path("M 4 512 C 12 448 44 400 100 374 C 132 360 168 370 184 396 C 182 416 172 438 160 456 C 132 446 104 462 88 496 C 76 522 36 528 4 512 Z", fill=arm)
        L.path("M 4 512 C 12 448 44 400 100 374 C 124 364 148 366 166 378 C 122 386 78 416 56 470 C 46 494 28 504 4 512 Z", fill=arm_l, opacity=0.95)
        L.path("M 22 500 C 40 448 76 410 132 392", fill=None, stroke=arm_h, sw=4.0, opacity=0.9)
        L.path("M 58 490 C 74 456 102 430 148 414", fill=None, stroke="#5e86b4", sw=3.0, opacity=0.8)
        L.path("M 84 470 C 104 448 130 436 164 430", fill=None, stroke="#0e182c", sw=3.2, opacity=0.7)
        # spiked knuckle on pauldron ridge
        L.path("M 96 378 C 88 350 92 326 104 306 C 112 330 122 348 132 366 Z", fill=arm_l)
        L.path("M 104 306 C 112 330 122 348 132 366", fill=None, stroke="#9ad4f6", sw=2.8, opacity=0.9)
        # lower lames left
        L.path("M 34 520 C 58 494 96 480 134 484 C 134 504 112 522 80 528 C 58 530 42 526 34 520 Z", fill="#263a5c")
        L.path("M 34 520 C 58 494 96 480 134 484 L 130 494 C 98 490 64 502 46 526 Z", fill="#4a6c9a", opacity=0.8)

        # ---- right pauldron (shadow, massive) ----
        L.path("M 508 512 C 500 448 468 400 412 374 C 380 360 344 370 328 396 C 330 416 340 438 352 456 C 380 446 408 462 424 496 C 436 522 476 528 508 512 Z", fill=arm)
        L.path("M 508 512 C 500 448 468 400 412 374 C 388 364 364 366 346 378 C 390 386 434 416 456 470 C 466 494 484 504 508 512 Z", fill=arm_d, opacity=0.75)
        L.path("M 490 500 C 472 448 436 410 380 392", fill=None, stroke="#4a6c9a", sw=3.6, opacity=0.75)
        L.path("M 454 490 C 438 456 410 430 364 414", fill=None, stroke="#34507c", sw=3.0, opacity=0.7)
        L.path("M 428 470 C 408 448 382 436 348 430", fill=None, stroke="#0a1222", sw=3.2, opacity=0.75)
        L.path("M 416 378 C 424 350 420 326 408 306 C 400 330 390 348 380 366 Z", fill="#24385a")
        L.path("M 408 306 C 400 330 390 348 380 366", fill=None, stroke="#7ab8e4", sw=2.8, opacity=0.85)
        L.path("M 478 520 C 454 494 416 480 378 484 C 378 504 400 522 432 528 C 454 530 470 526 478 520 Z", fill="#182844")
        L.path("M 478 520 C 454 494 416 480 378 484 L 382 494 C 414 490 448 502 466 526 Z", fill="#3a5a86", opacity=0.6)
        # frost crystals growing on the shoulders
        for (x, by, wd, hh, ln) in [(48, 442, 26, 62, -8), (80, 410, 20, 48, -4), (458, 444, 26, 64, 8), (430, 406, 20, 46, 4), (128, 386, 16, 34, 4), (386, 386, 16, 36, -4)]:
            ice_shard(L, x, by, wd, hh, ice, ice_l, ice_d, rim="#ffffff", lean=ln)
    S.draw(torso, "torso", blur=0.35)

    # ---- neck & collar wrap ---------------------------------------------------------
    def neck(L):
        L.path("M 224 292 L 224 352 C 228 386 242 400 256 404 C 270 400 284 386 288 352 L 288 292 Z", fill=skin_sh)
        L.path("M 224 292 L 224 336 C 234 354 246 362 256 362 C 266 362 278 354 288 336 L 288 292 Z", fill=skin_dp, opacity=0.85)
        L.path("M 238 356 C 244 378 250 392 256 402 L 256 362 Z", fill=skin_dp, opacity=0.5)
        # dark rimed collar guard around neck base
        L.path("M 198 398 C 220 384 240 392 256 406 C 272 392 292 384 314 398 C 304 420 282 432 256 436 C 230 432 208 420 198 398 Z", fill="#18263e")
        L.path("M 198 398 C 220 384 240 392 256 406 L 256 436 C 230 432 208 420 198 398 Z", fill="#2c4266", opacity=0.9)
        L.path("M 202 400 C 222 388 242 396 256 410 C 270 396 290 388 310 400", fill=None, stroke="#8ac8f0", sw=2.8, opacity=0.85)
    S.draw(neck, "neck", blur=0.35)

    # ---- face ------------------------------------------------------------------------
    def face(L):
        L.path(face_path(cx=256, top=106, jaw=1.06, chin=330, temple=70, cheek=66, jaw_w=46), fill=skin)
        # gaunt shading: temples, hollow cheeks, eye sockets
        L.path("M 188 140 C 200 160 214 164 226 158 L 220 132 Z", fill=skin_sh, opacity=0.7)
        L.path("M 324 140 C 312 160 298 164 286 158 L 292 132 Z", fill=skin_sh, opacity=0.75)
        # hollow cheek shadows
        L.path("M 200 244 C 208 274 226 300 246 322 C 228 314 208 290 198 262 Z", fill=skin_sh, opacity=0.7)
        L.path("M 312 244 C 304 274 286 300 266 322 C 284 314 304 290 314 262 Z", fill=skin_sh, opacity=0.8)
        # right side plane shadow
        L.path("M 322 156 C 328 196 322 238 302 272 C 292 292 276 312 258 328 C 288 320 310 296 322 264 C 334 232 334 192 322 156 Z", fill=skin_sh, opacity=0.75)
    S.draw(face, "face_base", blur=0.6)
    def face_soft(L):
        # deep sockets
        L.ellipse(222, 216, 30, 16, fill="#4a6894", opacity=0.55, rot=-6)
        L.ellipse(290, 216, 30, 16, fill="#4a6894", opacity=0.55, rot=6)
        # cheekbone highlights
        L.ellipse(212, 252, 18, 8, fill=skin_hi, opacity=0.4, rot=-18)
        L.ellipse(300, 252, 18, 8, fill=skin_hi, opacity=0.36, rot=18)
        # brow ridge highlight
        L.ellipse(256, 190, 44, 12, fill=skin_hi, opacity=0.35)
        # hollow cheeks darkening
        L.ellipse(204, 282, 12, 26, fill=skin_dp, opacity=0.45, rot=18)
        L.ellipse(308, 282, 12, 26, fill=skin_dp, opacity=0.45, rot=-18)
    S.draw(face_soft, "face_soft", blur=5.0)

    # cracks and undead veins
    def cracks(L):
        c_dp = "#2c446c"
        c_hi = "#d4e8fa"
        jag = [
            [("M 236 144 L 230 160 L 240 170 L 232 184"), 2.2],
            [("M 284 146 L 292 162 L 282 172 L 290 186"), 2.0],
            [("M 198 234 L 208 244 L 204 258 L 216 268"), 2.0],
            [("M 316 256 L 306 266 L 310 280 L 298 292"), 2.2],
            [("M 250 300 L 256 308 L 250 318"), 1.8],
            [("M 270 298 L 266 310 L 274 318"), 1.8],
        ]
        for d, sw in jag:
            L.path(d, fill=None, stroke=c_dp, sw=sw + 1.4, opacity=0.55)
            L.path(d, fill=None, stroke=c_hi, sw=sw * 0.55, opacity=0.5)
            # small branch
        L.path("M 240 170 L 248 174 L 246 182", fill=None, stroke=c_dp, sw=1.8, opacity=0.5)
        L.path("M 306 266 L 298 268 L 300 276", fill=None, stroke=c_dp, sw=1.8, opacity=0.5)
        # forehead furrow lines between brows
        L.line(246, 194, 248, 208, c_dp, sw=2.2, opacity=0.55)
        L.line(266, 194, 264, 208, c_dp, sw=2.2, opacity=0.55)
    S.draw(cracks, "cracks", blur=0.3)

    # ---- features: glowing eyes, fierce brows, gaunt nose, stern mouth ---------------
    def features(L):
        draw_eye(L, 222, 226, -1, "#3ab8f0", "#d4f8ff", "#0c3a68", lash=lash, ew=25, eh=12.4, tilt=2.6, sharp=2.0, pupil="#0a2a4a",
                 glow_eye="#8feaff", white="#d8ecfa", iris_r=13.4)
        draw_eye(L, 290, 226, 1, "#3ab8f0", "#d4f8ff", "#0c3a68", lash=lash, ew=25, eh=12.4, tilt=2.6, sharp=2.0, pupil="#0a2a4a",
                 glow_eye="#8feaff", white="#d8ecfa", iris_r=13.4)
        draw_brow(L, 222, 226, -1, "#7c98bc", style="fierce", thick=6.0, slope=-3.0, length=38, lift=-2.0)
        draw_brow(L, 290, 226, 1, "#7c98bc", style="fierce", thick=6.0, slope=-3.0, length=38, lift=-2.0)
        draw_nose(L, 256, 254, shadow="#4a668e", highlight=skin_hi, len=13, style="gaunt")
        # grim mouth: downturned line with dark cavity & lower lip
        L.path("M 236 292 Q 256 282 276 292 Q 256 288 236 292 Z", fill="#1e2c4a", opacity=0.9)
        L.path("M 234 290 Q 256 280 278 290", fill=None, stroke="#2a3a5c", sw=3.4)
        L.path("M 238 297 Q 256 301 274 297", fill=None, stroke=skin_sh, sw=2.2, opacity=0.8)
        L.line(232, 282, 226, 294, "#4a668e", sw=2.0, opacity=0.6)
        L.line(280, 282, 286, 294, "#4a668e", sw=2.0, opacity=0.6)
    S.draw(features, "features", blur=0.2)
    # eerie eye glow
    S.glow(222, 226, 30, 22, "#7fe4ff", inner=0.8, power=2.0, opacity=0.75, mode="screen")
    S.glow(290, 226, 30, 22, "#7fe4ff", inner=0.8, power=2.0, opacity=0.75, mode="screen")

    # ---- ragged hair strands framing the face (front) --------------------------------
    def hair_front(L):
        # temples / thin strands hanging over the face edges
        for (d, col, sw, op) in [("M 188 176 C 172 220 170 280 182 340 C 186 300 184 240 200 192", hair_b, 0, 1.0),
                                 ("M 324 176 C 340 220 342 280 330 340 C 326 300 328 240 312 192", hair_b, 0, 1.0)]:
            L.path(d, fill=col, opacity=op)
            L.closed = None
        # fill the side locks as shapes (paths above are closed implicitly by fill)
        L.path("M 184 170 C 166 214 164 284 178 350 C 186 304 182 242 200 192 Z", fill=hair_b)
        L.path("M 328 170 C 346 214 348 284 334 350 C 326 304 330 242 312 192 Z", fill=hair_b)
        L.path("M 180 190 C 170 232 170 286 178 334", fill=None, stroke=hair_h, sw=2.6, opacity=0.6)
        L.path("M 332 190 C 342 232 342 286 334 334", fill=None, stroke=hair_l, sw=2.4, opacity=0.5)
        # thin starved strands falling across the forehead
        for (d, sw, op) in [("M 214 148 C 204 176 200 204 204 232", 3.2, 0.9), ("M 298 148 C 310 172 314 198 310 226", 3.2, 0.85),
                            ("M 236 142 C 230 160 230 178 236 194", 2.4, 0.8), ("M 278 142 C 284 160 286 176 280 190", 2.4, 0.8)]:
            L.path(d, fill=None, stroke=hair_b, sw=sw + 1.6, opacity=op)
            L.path(d, fill=None, stroke=hair_h, sw=sw * 0.42, opacity=op * 0.7)
        # crown hair base mass behind the circlet
        L.path("M 180 190 C 176 152 196 118 228 104 C 242 98 250 96 256 98 C 264 96 272 98 286 104 C 318 118 338 152 332 190 C 318 164 294 148 256 146 C 220 148 194 164 180 190 Z", fill=hair_b)
        L.path("M 196 160 C 216 130 240 118 258 116 C 278 118 298 130 316 158", fill=None, stroke=hair_h, sw=5.0, opacity=0.75)
        L.path("M 208 150 C 228 128 244 122 256 122", fill=None, stroke=hair_l, sw=2.8, opacity=0.8)
        L.path("M 180 190 C 176 152 196 118 228 104 C 242 98 250 96 256 98 C 264 96 272 98 286 104 C 318 118 338 152 332 190", fill=None, stroke="#4a668e", sw=2.4, opacity=0.6)
    S.draw(hair_front, "hair_front", blur=0.3)

    # ---- jagged icicle crown ----------------------------------------------------------
    def crown(L):
        # dark rimed circlet band
        band = "M 184 196 C 200 178 226 168 256 166 C 286 168 312 178 328 196"
        L.path(band, fill=None, stroke="#16243c", sw=13.0)
        L.path(band, fill=None, stroke="#3a5680", sw=8.5)
        L.path("M 188 192 C 204 176 228 168 256 166", fill=None, stroke="#9ad4f6", sw=2.2, opacity=0.9)
        # ring of icicle spikes, tallest at center
        spikes = [(256, 172, 40, 128, 6), (222, 172, 28, 92, -12), (292, 172, 28, 96, 14), (196, 182, 24, 74, -18),
                  (316, 182, 24, 76, 20), (176, 194, 18, 50, -12), (336, 194, 18, 52, 12),
                  (238, 170, 18, 60, -4), (276, 170, 18, 64, 6), (210, 178, 14, 46, -6), (302, 178, 14, 48, 8)]
        for (x, by, wd, hh, ln) in spikes:
            ice_shard(L, x, by, wd, hh, ice, ice_l, ice_d, rim="#ffffff", lean=ln)
        # frost gems in the band
        for (gx, gy, r) in [(256, 180, 8), (222, 184, 5), (290, 184, 5), (196, 192, 4), (316, 192, 4)]:
            L.poly([(gx, gy - r * 1.3), (gx + r, gy), (gx, gy + r * 1.3), (gx - r, gy)], fill="#bfeeff")
            L.poly([(gx, gy - r * 1.3), (gx + r * 0.4, gy), (gx, gy + r * 1.3)], fill="#ffffff", opacity=0.8)
            L.circle(gx, gy, r * 1.8, fill="#7fdcff", opacity=0.3)
    S.draw(crown, "crown", blur=0.25)
    S.glow(256, 100, 170, 110, "#8fdcff", inner=0.5, power=2.0, opacity=0.5, mode="screen")
    S.glow(256, 156, 60, 34, "#bff0ff", inner=0.6, power=2.0, opacity=0.55, mode="screen")

    # ---- cold rim light, frost aura, drifting ice crystals -----------------------------
    def rim(L):
        rim_light(L, [(420, 272), (410, 330), (400, 392)], "#aee4ff", sw=4.2, opacity=0.8)
        rim_light(L, [(94, 266), (108, 330), (122, 390)], "#8ad0f8", sw=3.6, opacity=0.6)
        rim_light(L, [(10, 508), (20, 448), (52, 402), (98, 376)], "#bfeaff", sw=4.0, opacity=0.75)
        rim_light(L, [(504, 506), (494, 448), (462, 402), (418, 376)], "#7fc0ec", sw=3.4, opacity=0.6)
        rim_light(L, [(124, 392), (140, 370), (152, 342)], "#e4f8ff", sw=3.0, opacity=0.75)
        # frost dusting on shoulders
        rnd2 = random.Random(521)
        for _ in range(40):
            side = rnd2.choice((-1, 1))
            x = 256 + side * rnd2.uniform(120, 240)
            y = rnd2.uniform(384, 500)
            L.circle(x, y, rnd2.uniform(0.9, 2.6), fill="#d4f2ff", opacity=rnd2.uniform(0.25, 0.7))
    S.draw(rim, "rim", blur=0.5)

    def frost(L):
        rnd2 = random.Random(522)
        # ice shards floating in the air
        for (x, y, r, op) in [(74, 226, 8, 0.6), (438, 188, 9, 0.65), (414, 340, 6, 0.5), (88, 352, 6, 0.5), (150, 88, 7, 0.55), (372, 74, 6, 0.5)]:
            L.poly([(x, y - r * 1.5), (x + r * 0.55, y), (x, y + r * 1.2), (x - r * 0.55, y)], fill="#cfeeff", opacity=op)
            L.poly([(x, y - r * 1.5), (x + r * 0.55, y), (x, y + r * 1.2)], fill="#ffffff", opacity=op * 0.5)
        for _ in range(80):
            x = rnd2.uniform(14, 498)
            y = rnd2.uniform(24, 500)
            if 190 < x < 324 and 100 < y < 330:
                continue
            c = rnd2.choice(["#ffffff", "#cfeeff", "#9fdcff", "#e8f8ff", "#7fc8f0"])
            L.circle(x, y, rnd2.uniform(0.8, 2.8), fill=c, opacity=rnd2.uniform(0.3, 0.85))
        for (x, y, r) in [(120, 132, 5.5), (398, 128, 5), (456, 288, 4), (60, 300, 4), (368, 430, 3.5)]:
            L.line(x - r, y, x + r, y, "#e8f8ff", sw=1.6, opacity=0.85)
            L.line(x, y - r, x, y + r, "#e8f8ff", sw=1.6, opacity=0.85)
            L.circle(x, y, 1.8, fill="#ffffff", opacity=0.9)
    S.draw(frost, "frost", blur=0.4, mode="screen")

    # cold aura
    S.glow(256, 492, 90, 70, "#6ad0ff", inner=0.65, power=2.0, opacity=0.6, mode="screen")
    S.glow(256, 230, 300, 280, "#3a8cc8", inner=0.35, power=2.2, opacity=0.25, mode="screen")
    S.glow(80, 260, 180, 260, "#6ac8ff", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_ice_king", accent="#6ad0ff", vg=0.68, seed=511)


REGISTRY = {
    "portrait_rowan": portrait_rowan,
    "portrait_lyra": portrait_lyra,
    "portrait_maren": portrait_maren,
    "portrait_eira": portrait_eira,
    "portrait_ice_king": portrait_ice_king,
}


def main(argv):
    names = argv[1:] or list(REGISTRY.keys())
    for n in names:
        if n not in REGISTRY:
            print("unknown portrait:", n)
            continue
        p = REGISTRY[n]()
        print("wrote", os.path.relpath(p, ROOT))


if __name__ == "__main__":
    main(sys.argv)
