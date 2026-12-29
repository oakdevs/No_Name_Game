#!/usr/bin/env python3
"""portraits_wave2.py - nightwatch campaign + missing roster portraits (512x512 RGB).

Generates:
  New:      portrait_seren, portrait_draven, portrait_veil_queen
  Roster:   portrait_aldric, portrait_brigand, portrait_cavalier, portrait_cedric,
            portrait_citadel_warden, portrait_dark_mage, portrait_enemy_archer, portrait_faye,
            portrait_garrison_captain, portrait_goblin_shaman, portrait_knight_boss, portrait_krex,
            portrait_orc_chieftain, portrait_skeleton, portrait_thrain, portrait_wall_archer,
            portrait_wren, portrait_wyvern

Usage: python3 tools/art/portraits_wave2.py [name ...]   (no args = all; also `--list`)
All randomness is seeded; output is byte-deterministic (timestamps stripped).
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
from portraits import (W, H, CX, out, arc_pts, portrait_bg, portrait_finish, face_path, draw_eye, draw_brow, draw_mouth,
                       draw_nose, rim_light)

OUT_DIR = os.path.join(ROOT, "assets", "portraits")


# ============================================================================
# shared helpers
# ============================================================================
def crescent_pts(cx, cy, r, rot=0.0, inner_shift=0.45, inner_r=0.84, points=22, tip_span=0.62):
    rot_r = math.radians(rot)
    a_mid = rot_r + math.pi
    span = math.pi * tip_span
    outer = [(cx + math.cos(a_mid - span + 2 * span * i / points) * r, cy + math.sin(a_mid - span + 2 * span * i / points) * r) for i in range(points + 1)]
    icx = cx + math.cos(rot_r) * r * inner_shift
    icy = cy + math.sin(rot_r) * r * inner_shift
    inner = [(icx + math.cos(a_mid + span - 2 * span * i / points) * r * inner_r, icy + math.sin(a_mid + span - 2 * span * i / points) * r * inner_r) for i in range(points + 1)]
    return outer + inner


def crescent(L, cx, cy, r, rot=0.0, fill="#e8eefc", stroke=None, sw=2.0, opacity=None, **kw):
    L.poly(crescent_pts(cx, cy, r, rot=rot, **kw), fill=fill, stroke=stroke, sw=sw, opacity=opacity)


def star4(L, x, y, r, fill="#ffffff", opacity=0.95, stroke=None, sw=0.0):
    L.poly([(x, y - r), (x + r * 0.28, y - r * 0.28), (x + r, y), (x + r * 0.28, y + r * 0.28),
            (x, y + r), (x - r * 0.28, y + r * 0.28), (x - r, y), (x - r * 0.28, y - r * 0.28)], fill=fill, opacity=opacity, stroke=stroke, sw=sw)


def sparkles(S, specs, color="#ffffff", glow_color=None, label="sparkles", dots=None, dot_colors=None, seed=1, avoid=None):
    def body(L):
        for (x, y, r, op) in specs:
            if glow_color:
                L.circle(x, y, r * 2.6, fill=glow_color, opacity=op * 0.25)
            star4(L, x, y, r, fill=color, opacity=op)
            L.line(x - r * 1.7, y, x + r * 1.7, y, color, sw=max(1.2, r * 0.22), opacity=op * 0.6)
            L.line(x, y - r * 1.7, x, y + r * 1.7, color, sw=max(1.2, r * 0.22), opacity=op * 0.6)
        if dots:
            rnd = random.Random(seed)
            cols = dot_colors or [color]
            for _ in range(dots):
                x = rnd.uniform(20, W - 20)
                y = rnd.uniform(24, H - 24)
                if avoid and avoid(x, y):
                    continue
                r = rnd.uniform(0.8, 2.2)
                c = rnd.choice(cols)
                L.circle(x, y, r * 2.6, fill=c, opacity=rnd.uniform(0.08, 0.2))
                L.circle(x, y, r, fill=c, opacity=rnd.uniform(0.35, 0.9))
    S.draw(body, label, blur=0.4, mode="screen")


def glow_motes(S, cx, cy, spread_x, spread_y, count, colors, seed, label="motes", rmin=0.9, rmax=2.6, glow=True):
    rnd = random.Random(seed)

    def body(L):
        for _ in range(count):
            x = cx + rnd.gauss(0, spread_x)
            y = cy + rnd.gauss(0, spread_y)
            r = rnd.uniform(rmin, rmax)
            c = rnd.choice(colors)
            op = rnd.uniform(0.35, 0.9)
            if glow:
                L.circle(x, y, r * 2.8, fill=c, opacity=op * 0.18)
            L.circle(x, y, r, fill=c, opacity=op)
    S.draw(body, label, blur=0.45, mode="screen")


def face_base(S, p, top=108, jaw=1.0, chin=322, temple=68, cheek=64, jaw_w=42, blush="#ee8a80", blush_op=0.30,
              eye_y=222, eye_d=33, side_shade=0.66, hair_shadow=True, base_blur=0.6, soft_blur=4.5):
    """Face skin base + soft shading (drawn under features). p: dict with skin/skin_sh/skin_dp/skin_hi."""
    skin, skin_sh, skin_hi = p["skin"], p["skin_sh"], p["skin_hi"]

    def base(L):
        L.path(face_path(cx=CX, top=top, jaw=jaw, chin=chin, temple=temple, cheek=cheek, jaw_w=jaw_w), fill=skin)
        if hair_shadow:
            hy = top + 34
            L.path(f"M {CX - 58} {hy + 4} C {CX - 36} {hy + 20} {CX - 14} {hy + 12} {CX} {hy + 20} C {CX + 18} {hy + 10} {CX + 40} {hy + 18} {CX + 58} {hy + 2} "
                   f"L {CX + 58} {top} L {CX - 58} {top} Z", fill=skin_sh, opacity=0.66)
        L.path(f"M {CX + 64} {top + 48} C {CX + 68} {top + 86} {CX + 62} {top + 124} {CX + 44} {top + 154} C {CX + 36} {top + 174} {CX + 20} {top + 194} {CX} {chin - 4} "
               f"C {CX + 26} {chin - 12} {CX + 46} {top + 180} {CX + 58} {top + 152} C {CX + 70} {top + 122} {CX + 72} {top + 84} {CX + 64} {top + 48} Z", fill=skin_sh, opacity=side_shade)
    S.draw(base, "face_base", blur=base_blur)

    def soft(L):
        L.ellipse(CX + 42, 254, 13, 32, fill=skin_sh, opacity=0.32, rot=-14)
        L.ellipse(CX - 42, 254, 12, 30, fill=skin_hi, opacity=0.30, rot=14)
        L.ellipse(CX - 40, 250, 16, 7, fill=blush, opacity=blush_op)
        L.ellipse(CX + 38, 250, 16, 7, fill=blush, opacity=blush_op * 0.85)
        L.ellipse(CX - eye_d, eye_y - 10, 25, 8, fill=skin_sh, opacity=0.40, rot=-4)
        L.ellipse(CX + eye_d, eye_y - 10, 25, 8, fill=skin_sh, opacity=0.40, rot=4)
        L.ellipse(CX - 12, min(top + 64, eye_y - 36), 28, 15, fill=skin_hi, opacity=0.32, rot=-8)
        L.ellipse(CX - 2, eye_y + 14, 4.5, 17, fill=skin_hi, opacity=0.36)
    S.draw(soft, "face_soft", blur=soft_blur)


def face_features(S, f, label="features"):
    """Eyes, brows, nose, mouth from config dict f."""
    ey = f.get("eye_y", 222)
    ed = f.get("eye_d", 33)
    iris = f.get("iris", ("#3f7fb0", "#8fd0e8", "#1e3e62"))
    lash = f.get("lash", "#2a1a20")
    ew, eh = f.get("ew", 25), f.get("eh", 13.8)
    tilt, sharp = f.get("tilt", 1.6), f.get("sharp", 1.0)
    pupil = f.get("pupil", "#152030")
    white = f.get("white", "#f7f2ee")
    glow_eye = f.get("glow_eye")
    iris_r = f.get("iris_r")

    def body(L):
        draw_eye(L, CX - ed, ey, -1, iris[0], iris[1], iris[2], lash=lash, ew=ew, eh=eh, tilt=tilt, sharp=sharp, pupil=pupil, white=white, glow_eye=glow_eye, iris_r=iris_r)
        draw_eye(L, CX + ed, ey, 1, iris[0], iris[1], iris[2], lash=lash, ew=ew, eh=eh, tilt=tilt, sharp=sharp, pupil=pupil, white=white, glow_eye=glow_eye, iris_r=iris_r)
        bcol = f.get("brow_color", lash)
        bstyle = f.get("brow_style", "straight")
        bthick = f.get("brow_thick", 4.4)
        bslope = f.get("brow_slope", 0.0)
        blift = f.get("brow_lift", 0.0)
        blen = f.get("brow_len", 34)
        bop = f.get("brow_op", 1.0)
        draw_brow(L, CX - ed, ey, -1, bcol, style=bstyle, thick=bthick, slope=bslope, lift=blift, length=blen, opacity=bop)
        draw_brow(L, CX + ed, ey, 1, bcol, style=bstyle, thick=bthick, slope=bslope, lift=blift, length=blen, opacity=bop)
        nstyle = f.get("nose_style", "soft")
        ny = f.get("nose_y", 254)
        nlen = f.get("nose_len", 10)
        nsh = f.get("nose_shadow")
        nhi = f.get("nose_hi")
        draw_nose(L, CX, ny, shadow=nsh or darken(iris[2], 0.1), highlight=nhi or "#fff2e2", len=nlen, style=nstyle)
        mstyle = f.get("mouth_style", "smile")
        my = f.get("mouth_y", 284)
        mw = f.get("mouth_w", 13)
        draw_mouth(L, CX, my, w=mw, style=mstyle, lip=lipc(f), dark=f.get("mouth_dark", "#7a3e3a"), skin_shadow=f.get("mouth_shadow", "#b47a70"),
                   lw=f.get("mouth_lw", 2.8), lip_fill=f.get("lip_fill"), opacity=f.get("mouth_op", 1.0))
    S.draw(body, label, blur=0.15)


def lipc(f):
    return f.get("lip", "#a8565a")


def hair_shine(S, specs, outline=None, label="hair_shine", blur=0.7):
    """specs: list of (d, color, sw, opacity)."""
    def body(L):
        for (d, col, sw, op) in specs:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        if outline:
            d, col, sw, op = outline
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(body, label, blur=blur)


def rims(S, specs, label="rim", blur=0.5):
    def body(L):
        for (pts, col, sw, op) in specs:
            L.polyline(pts, stroke=col, sw=sw, opacity=op)
    S.draw(body, label, blur=blur, mode="screen")


def stubble(L, color="#4a3c3c", opacity=0.42, seed=1, amount=26):
    """Beard-shadow overlay along jaw, chin and upper lip (draw between face_base and face_features)."""
    L.path("M 96 96 C 100 108 112 117 128 118 C 144 117 156 108 160 96 C 154 104 144 110 128 111 C 112 110 102 104 96 96 Z", fill=color, opacity=opacity)
    L.path("M 112 108 C 118 104 138 104 144 108 C 140 112 134 114 128 114 C 122 114 116 112 112 108 Z", fill=color, opacity=opacity * 1.15)
    L.path("M 118 100 C 122 97 134 97 138 100 C 132 101 124 101 118 100 Z", fill=color, opacity=opacity)
    rnd = random.Random(seed)
    for _ in range(amount):
        x = rnd.uniform(98, 158)
        y = rnd.uniform(97, 116)
        if abs(x - 128) < 15 and y < 102:
            continue
        L.circle(x, y, rnd.uniform(0.6, 1.1), fill=darken(color, 0.15), opacity=opacity * 0.8)


def hood_back(S, col, col_l, col_d, col_rim=None, cx=CX, top=138, width=104, bottom=512, seed_glow=None, accent="#e8b050"):
    """Large hood silhouette framing the head (drawn behind hair/face layers)."""
    def body(L):
        L.path(f"M {cx - width} {bottom} C {cx - width - 20} {bottom - 90} {cx - width - 6} {top + 100} {cx - width + 32} {top + 96} "
               f"C {cx - width + 58} {top + 40} {cx - 44} {top} {cx} {top - 4} C {cx + 44} {top} {cx + width - 58} {top + 40} {cx + width - 32} {top + 96} "
               f"C {cx + width + 6} {top + 100} {cx + width + 20} {bottom - 90} {cx + width} {bottom} Z", fill=col)
        # lit left side
        L.path(f"M {cx - width} {bottom} C {cx - width - 20} {bottom - 90} {cx - width - 6} {top + 100} {cx - width + 32} {top + 96} "
               f"C {cx - width + 58} {top + 40} {cx - 44} {top} {cx} {top - 4} C {cx - 62} {top + 22} {cx - width + 12} {top + 82} {cx - width + 36} {top + 136} "
               f"C {cx - width + 18} {top + 220} {cx - width + 12} {bottom - 110} {cx - width + 20} {bottom} Z", fill=col_l, opacity=0.82)
        # inner shadow lining
        L.path(f"M {cx - 76} {top + 226} C {cx - 88} {top + 150} {cx - 82} {top + 84} {cx - 48} {top + 50} C {cx - 26} {top + 28} {cx - 8} {top + 18} {cx} {top + 16} "
               f"C {cx + 8} {top + 18} {cx + 26} {top + 28} {cx + 48} {top + 50} C {cx + 82} {top + 84} {cx + 88} {top + 150} {cx + 76} {top + 226} "
               f"C {cx + 56} {top + 186} {cx + 32} {top + 140} {cx} {top + 134} C {cx - 32} {top + 140} {cx - 56} {top + 186} {cx - 76} {top + 226} Z", fill=col_d)
    S.draw(body, "hood_back", blur=0.6)


def tree_or_cloak_folds(L, col, sw=3.0, op=0.5, fold_lines=None):
    for d in fold_lines or []:
        L.path(d, fill=None, stroke=col, sw=sw, opacity=op)


# ============================================================================
# 1. SEREN - night ranger, silver-white hair, navy hooded cloak, moonlit bow
# ============================================================================
def portrait_seren():
    S = Scene("portrait_seren", W, H)
    portrait_bg(S, accent="#8fc4ff", seed=1101, mid="#101a32", glow="#263e62", glow_y=205)
    # faint crescent-moon sigil arcs behind
    def moon_sigil(L):
        for (r, a0, a1, op) in [(206, -70, -18, 0.28), (206, 8, 52, 0.22), (196, 118, 168, 0.24)]:
            L.polyline(arc_pts(256, 232, r, a0, a1), stroke="#bfe0ff", sw=1.8, opacity=op)
        for (x, y, r, op) in [(82, 96, 4, 0.5), (430, 92, 4, 0.5), (446, 358, 3, 0.45), (66, 350, 3, 0.45)]:
            star4(L, x, y, r, fill="#dff0ff", opacity=op)
    S.draw(moon_sigil, "sigil", blur=0.4, mode="screen")

    hair_b, hair_l, hair_h, hair_d = "#c8d8ec", "#eef5ff", "#ffffff", "#8298bc"
    skin, skin_sh, skin_dp, skin_hi = "#f4e8ec", "#c6c8e2", "#9498be", "#ffffff"
    hood, hood_l, hood_h, hood_d = "#1b3352", "#2f5884", "#6394c2", "#0b1729"
    leather, leather_l, leather_d = "#4e382c", "#836044", "#2c1d14"
    silver, silver_l, silver_d = "#b8c8dc", "#f0f6ff", "#6a7c9c"
    lash = "#18203c"

    def hood_mass(L):
        L.path("M 118 512 C 100 430 112 330 148 256 C 174 196 214 150 256 138 C 298 150 338 196 364 256 C 400 330 412 430 396 512 Z", fill=hood)
        L.path("M 118 512 C 100 430 112 330 148 256 C 168 206 196 168 228 150 C 192 190 164 248 150 320 C 138 388 136 456 144 512 Z", fill=hood_l, opacity=0.9)
        L.path("M 162 384 C 148 316 162 232 194 186 C 212 162 234 152 256 152 C 278 152 300 162 318 186 C 350 232 364 316 350 384 C 330 340 310 290 256 286 C 202 290 182 340 162 384 Z", fill=hood_d)
        L.path("M 158 252 C 182 194 218 154 256 142 C 294 154 330 194 354 252", fill=None, stroke=hood_h, sw=4.6, opacity=0.7)
        L.path("M 128 470 C 122 400 130 320 156 262", fill=None, stroke=hood_h, sw=3.0, opacity=0.45)
    S.draw(hood_mass, "hood_mass", blur=0.6)

    # arrows + quiver behind screen-left shoulder
    def quiver(L):
        for (x0, y0, x1, y1) in [(96, 388, 70, 288), (108, 382, 100, 272), (120, 384, 132, 286)]:
            L.line(x0, y0, x1, y1, "#c9b58c", sw=4.0)
            dx, dy = x1 - x0, y1 - y0
            ln = math.hypot(dx, dy)
            ux, uy = dx / ln, dy / ln
            px, py = -uy, ux
            for s in (-1, 1):
                ax, ay = x1 - ux * 26, y1 - uy * 26
                bx, by = x1 - ux * 2, y1 - uy * 2
                L.poly([(ax, ay), (bx + s * px * 9, by + s * py * 9), (ax + s * px * 10, ay + s * py * 10 + 4), (ax - ux * 5, ay - uy * 5)],
                       fill="#8fc0f0" if s > 0 else "#345a96", stroke="#101a30", sw=1.8)
                L.line(ax, ay, bx, by, "#101a30", sw=1.4, opacity=0.6)
            L.rect(x1 - 4, y1, 8, 12, fill="#2f5a94")
        L.poly([(80, 376), (118, 360), (142, 400), (104, 424)], fill=leather, stroke="#0e1628", sw=2.2)
        L.poly([(84, 378), (98, 372), (116, 402), (108, 412)], fill=leather_l, opacity=0.85)
        L.line(82, 390, 128, 372, silver, sw=3.0, opacity=0.9)
    S.draw(quiver, "quiver", blur=0.35)

    # cloak over shoulders (navy, silver-blue folds)
    def cloak(L):
        L.path("M 34 524 C 46 452 84 402 150 376 C 190 360 226 372 256 392 C 286 372 322 360 362 376 C 428 402 466 452 478 524 Z", fill=hood)
        L.path("M 34 524 C 46 452 84 402 150 376 C 176 366 202 368 226 378 C 180 400 132 446 106 524 Z", fill=hood_l, opacity=0.9)
        L.path("M 58 524 C 76 466 110 420 160 394 C 128 430 106 474 98 524 Z", fill=hood_h, opacity=0.32)
        L.path("M 478 524 C 466 452 428 402 362 376 C 336 366 310 368 286 378 C 332 400 382 446 408 524 Z", fill=hood_d, opacity=0.85)
        tree_or_cloak_folds(L, hood_d, 3.2, 0.5, ["M 150 380 C 128 420 114 470 110 524", "M 190 382 C 176 420 170 470 172 524",
                                                  "M 362 380 C 386 420 398 470 402 524", "M 322 382 C 336 420 342 470 340 524"])
        L.path("M 100 524 C 116 450 146 404 190 384", fill=None, stroke=silver, sw=2.2, opacity=0.45)
        L.path("M 412 524 C 396 450 366 404 322 384", fill=None, stroke="#5a8ab8", sw=2.0, opacity=0.4)
        # silver clasp: crescent moon + star
        L.path("M 206 400 C 228 386 244 398 256 412 C 268 398 284 386 306 400", fill=None, stroke=silver, sw=4.0, opacity=0.95)
        L.circle(256, 416, 12, fill=silver_d)
        L.circle(256, 416, 10, fill=silver)
        crescent(L, 254, 416, 7.2, rot=20, fill="#1b3352")
        star4(L, 260, 413, 2.6, fill=silver_l)
        # leather quiver strap across chest
        L.path("M 334 402 L 356 412 L 192 524 L 164 524 Z", fill=leather)
        L.path("M 334 402 L 344 406 L 178 524 L 164 524 Z", fill=leather_l, opacity=0.8)
        for k in range(5):
            t = (k + 0.7) / 6.0
            x0 = lerp(336, 186, t)
            y0 = lerp(406, 520, t)
            L.line(x0, y0, x0 + 22, y0 + 10, leather_d, sw=1.6, opacity=0.55)
        L.circle(250, 462, 6.0, fill=silver)
        L.circle(248, 460, 2.4, fill=silver_l, opacity=0.9)
    S.draw(cloak, "cloak", blur=0.5)

    # neck
    def neck(L):
        L.path("M 228 290 L 228 352 C 232 384 244 396 256 400 C 268 396 280 384 284 352 L 284 290 Z", fill=skin)
        L.path("M 228 290 L 228 330 C 236 350 246 356 256 356 C 266 356 276 350 284 330 L 284 290 Z", fill=skin_sh, opacity=0.9)
        L.path("M 238 352 C 244 372 250 384 256 396 L 256 356 Z", fill=skin_dp, opacity=0.32)
    S.draw(neck, "neck", blur=0.4)

    # long silver hair spilling from under the hood over both shoulders
    def hair_back(L):
        L.path("M 172 250 C 144 300 128 388 142 470 C 148 494 164 510 180 520 L 196 520 C 184 480 180 420 190 360 C 196 320 206 282 220 258 Z", fill=hair_b)
        L.path("M 170 262 C 150 316 138 392 148 462 C 156 478 164 492 174 504 C 168 460 168 396 178 338 C 184 304 196 274 210 256 Z", fill=hair_l, opacity=0.95)
        L.path("M 160 330 C 152 384 152 436 162 482", fill=None, stroke=hair_h, sw=2.8, opacity=0.9)
        L.path("M 176 300 C 170 348 168 402 172 448", fill=None, stroke=hair_d, sw=2.0, opacity=0.55)
        L.path("M 340 250 C 368 300 384 388 370 470 C 364 494 348 510 332 520 L 316 520 C 328 480 332 420 322 360 C 316 320 306 282 292 258 Z", fill=hair_b)
        L.path("M 342 262 C 362 316 374 392 364 462 C 356 478 348 492 338 504 C 344 460 344 396 334 338 C 328 304 316 274 302 256 Z", fill=hair_d, opacity=0.7)
        L.path("M 352 330 C 360 384 360 436 350 482", fill=None, stroke=hair_l, sw=2.6, opacity=0.8)
    S.draw(hair_back, "hair_back", blur=0.45)

    # face
    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=110, jaw=0.93, chin=318, temple=65, cheek=61, jaw_w=38,
              blush="#ee96a8", blush_op=0.30, eye_y=223, eye_d=33, side_shade=0.62)
    face_features(S, {"eye_y": 223, "eye_d": 33, "ew": 25, "eh": 13.4, "tilt": 2.4, "sharp": 1.15,
                      "iris": ("#5a7ad8", "#c8dcff", "#25357a"), "pupil": "#121a46", "lash": lash, "white": "#f6f7fc",
                      "brow_color": hair_d, "brow_style": "arch", "brow_thick": 3.6, "brow_slope": -1.6, "brow_lift": 1.0, "brow_len": 34,
                      "nose_style": "soft", "nose_y": 253, "nose_len": 9, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "soft", "mouth_y": 283, "mouth_w": 11.5, "mouth_dark": "#6e3a56", "lip_fill": "#c47a94", "mouth_shadow": skin_sh, "mouth_lw": 2.6})

    # hood rim over hair + hair front
    def hood_rim(L):
        L.path("M 168 250 C 182 204 212 164 246 148", fill=None, stroke=hood_h, sw=4.4, opacity=0.75)
        L.path("M 344 250 C 330 204 300 164 266 148", fill=None, stroke="#3e6a9c", sw=3.6, opacity=0.6)
        L.path("M 178 190 C 200 160 224 148 248 143", fill=None, stroke="#a8c8ec", sw=2.2, opacity=0.8)
        # subtle hood folds
        L.path("M 150 300 C 146 340 148 386 156 420", fill=None, stroke=hood_d, sw=2.4, opacity=0.5)
        L.path("M 362 300 C 366 340 364 386 356 420", fill=None, stroke=hood_d, sw=2.4, opacity=0.6)
    S.draw(hood_rim, "hood_rim", blur=0.6)

    def hair_front(L):
        L.path("M 180 236 C 166 196 174 142 204 112 C 222 94 244 90 256 94 C 274 88 298 96 314 114 C 340 144 348 196 334 236 C 328 212 316 188 296 170 C 280 158 266 152 256 150 C 240 154 220 164 204 180 C 192 196 184 216 180 236 Z", fill=hair_b)
        # side-swept fringe from a left part across the brow
        L.path("M 236 146 C 262 142 292 152 314 172 C 332 190 340 216 338 256 C 334 230 324 206 304 188 C 282 170 258 162 232 164 C 212 172 198 190 190 214 C 188 190 202 162 236 146 Z", fill=hair_b)
        L.path("M 244 152 C 270 152 298 166 318 190 C 328 204 334 220 336 240 C 328 216 314 196 290 180 C 272 168 252 160 236 158 Z", fill=hair_l, opacity=0.92)
        L.path("M 224 160 C 248 156 276 164 298 180", fill=None, stroke=hair_d, sw=2.4, opacity=0.5)
        L.path("M 262 144 C 286 152 310 172 324 198", fill=None, stroke=hair_d, sw=2.2, opacity=0.42)
        # left sweep from the part toward the left temple
        L.path("M 236 146 C 214 144 190 160 176 188 C 168 204 166 222 170 242 C 176 214 188 194 206 178 C 220 166 232 158 246 154 Z", fill=hair_b)
        L.path("M 226 150 C 204 156 184 174 172 200", fill=None, stroke=hair_l, sw=4.6, opacity=0.85)
        # locks framing cheeks
        L.path("M 190 168 C 172 198 166 236 174 278 C 180 254 186 226 200 196 Z", fill=hair_b)
        L.path("M 322 168 C 340 198 346 236 338 278 C 332 254 326 226 312 196 Z", fill=hair_b)
        L.path("M 184 186 C 174 216 172 244 176 266", fill=None, stroke=hair_l, sw=3.0, opacity=0.85)
        L.path("M 328 186 C 338 216 340 244 336 266", fill=None, stroke=hair_l, sw=2.8, opacity=0.7)
        L.path("M 180 236 C 166 196 174 142 204 112 C 222 94 244 90 256 94 C 274 88 298 96 314 114 C 340 144 348 196 334 236", fill=None, stroke=hair_d, sw=2.4, opacity=0.6)
    S.draw(hair_front, "hair_front", blur=0.3)

    hair_shine(S, [("M 204 134 C 226 108 250 100 268 100", hair_h, 7.0, 0.9),
                   ("M 276 102 C 296 110 312 126 324 148", hair_h, 5.6, 0.8),
                   ("M 150 330 C 144 380 144 426 154 470", hair_h, 4.0, 0.85),
                   ("M 356 330 C 362 380 362 426 352 466", hair_l, 3.6, 0.8),
                   ("M 186 200 C 178 226 176 250 178 270", hair_h, 3.0, 0.8),
                   ("M 330 196 C 338 222 340 246 338 264", hair_l, 2.8, 0.7)])

    # moonlit recurve bow on screen-right edge
    def bow(L):
        d = "M 484 214 C 446 240 430 300 442 368 C 452 424 468 478 450 540"
        L.path(d, fill=None, stroke="#0c1626", sw=12.0)
        L.path(d, fill=None, stroke="#2f5a8c", sw=7.4)
        L.path("M 482 216 C 448 242 432 300 444 368 C 454 422 470 476 452 536", fill=None, stroke="#9fd0ff", sw=2.2, opacity=0.85)
        L.line(482, 216, 452, 536, "#e4eefc", sw=1.6, opacity=0.85)
        # leather grip wraps
        for k in range(5):
            t = k / 4.0
            L.line(438 + t * 6, 380 + t * 14, 456 + t * 6, 374 + t * 14, "#0e1828", sw=2.4, opacity=0.75)
        # silver crescent at top limb
        crescent(L, 470, 232, 9, rot=-70, fill=silver_l, stroke="#0e1828", sw=1.8)
        L.circle(470, 232, 9, fill="#8fc4ff", opacity=0.22)
    S.draw(bow, "bow", blur=0.35)

    # cool moonlit rim light + sparkles
    rims(S, [([(190, 116), (166, 152), (150, 206), (140, 262)], "#c8e4ff", 4.2, 0.85),
             ([(136, 290), (124, 348), (120, 412)], "#9fd0ff", 4.0, 0.65),
             ([(44, 512), (60, 452), (94, 408), (140, 382)], "#bfe0ff", 3.6, 0.6),
             ([(340, 164), (352, 216), (358, 272)], "#7fb0e8", 3.2, 0.5)], label="rim", blur=0.5)
    sparkles(S, [(92, 116, 6, 0.9), (404, 124, 5, 0.85), (428, 308, 4, 0.75), (60, 300, 4, 0.75), (360, 74, 4, 0.75), (38, 200, 3.4, 0.7)],
             color="#eaf4ff", glow_color="#8fc4ff", dots=28, dot_colors=["#ffffff", "#cfe4ff", "#9fc8ff"], seed=1113,
             avoid=lambda x, y: 170 < x < 340 and 120 < y < 400)
    S.glow(90, 280, 190, 250, "#7fb4ff", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_seren", accent="#8fc4ff", vg=0.6, seed=1111)


# ============================================================================
# 2. DRAVEN - lantern warden, weathered face, blue/gold cloak, glowing lantern
# ============================================================================
def portrait_draven():
    S = Scene("portrait_draven", W, H)
    portrait_bg(S, accent="#ffb04a", seed=1201, mid="#121c30", glow="#2a3858", glow_y=205)

    hair_b, hair_l, hair_g, hair_d = "#4a3a30", "#6e5644", "#9c9aa0", "#2a1f19"
    skin, skin_sh, skin_dp, skin_hi = "#efc39c", "#c08c6c", "#96624c", "#ffe0c2"
    steel, steel_l, steel_h, steel_d = "#8aa4c6", "#c6d8ee", "#f0f6fd", "#455f8a"
    blue, blue_l, blue_d = "#2a4e90", "#4c7cc4", "#152f5c"
    gold, gold_l, gold_d = "#d8a848", "#f6d987", "#8a6424"
    lash = "#241a16"

    # cloak behind
    def back_cloak(L):
        L.path("M 168 352 C 120 360 76 400 48 470 C 40 492 34 504 28 524 L 484 524 C 478 504 470 486 462 466 C 434 398 392 360 344 352 Z", fill=blue)
        L.path("M 168 352 C 120 360 76 400 48 470 L 30 524 L 90 524 C 104 458 140 396 190 362 Z", fill=blue_l, opacity=0.9)
        L.path("M 344 352 C 392 360 436 400 464 470 L 484 524 L 420 524 C 404 456 372 398 326 360 Z", fill=blue_d, opacity=0.85)
        L.path("M 176 366 C 176 336 200 320 236 318 L 256 342 L 276 318 C 312 320 336 336 336 366 C 322 386 292 400 256 404 C 220 400 190 386 176 366 Z", fill=blue_d)
        L.path("M 186 362 C 196 336 222 326 244 330 L 256 356 L 268 330 C 290 326 316 336 326 362 C 310 378 284 388 256 390 C 228 388 202 378 186 362 Z", fill=blue)
    S.draw(back_cloak, "back_cloak", blur=0.5)

    # neck
    def neck(L):
        L.path("M 222 292 L 222 350 C 226 384 240 398 256 402 C 272 398 286 384 290 350 L 290 292 Z", fill=skin)
        L.path("M 222 292 L 222 334 C 232 352 244 358 256 358 C 270 358 282 350 290 334 L 290 292 Z", fill=skin_sh, opacity=0.9)
        L.path("M 238 354 C 244 374 250 386 256 400 L 256 358 Z", fill=skin_dp, opacity=0.35)
    S.draw(neck, "neck", blur=0.4)

    # torso armor
    def torso(L):
        L.path("M 150 408 C 190 380 226 396 256 412 C 286 396 322 380 362 408 C 410 428 440 470 452 524 L 60 524 C 72 470 102 428 150 408 Z", fill="#1c2a46")
        # steel-blue breastplate
        L.path("M 168 440 C 196 420 226 420 256 436 C 286 420 316 420 344 440 C 372 458 388 490 392 524 L 120 524 C 124 490 140 458 168 440 Z", fill=steel)
        L.path("M 168 440 C 196 420 226 420 256 436 L 256 524 L 120 524 C 124 490 140 458 168 440 Z", fill=steel_l, opacity=0.62)
        L.path("M 300 430 C 328 436 350 456 366 486 L 340 524 L 256 524 L 256 436 C 270 428 286 426 300 430 Z", fill=steel_d, opacity=0.5)
        L.line(256, 438, 256, 524, steel_d, sw=3.0, opacity=0.7)
        L.path("M 170 442 C 196 424 224 424 252 438", fill=None, stroke=steel_h, sw=3.2, opacity=0.9)
        L.path("M 132 516 C 140 486 152 464 172 448", fill=None, stroke=steel_h, sw=2.4, opacity=0.6)
        # gold trim bands
        L.path("M 162 458 C 190 446 226 448 250 462", fill=None, stroke=gold, sw=3.6, opacity=0.95)
        L.path("M 350 458 C 322 446 286 448 262 462", fill=None, stroke=gold_d, sw=3.4, opacity=0.85)
        L.path("M 130 508 C 140 482 156 462 180 448", fill=None, stroke=gold, sw=2.6, opacity=0.8)
        # chest lantern crest (gold hexagon with amber core)
        hexp = [(256, 462), (280, 476), (280, 506), (256, 522), (232, 506), (232, 476)]
        L.poly(hexp, fill=gold_d, stroke=gold_l, sw=3.0)
        L.poly([(256, 468), (274, 479), (274, 503), (256, 516), (238, 503), (238, 479)], fill="#8a6424")
        L.poly([(256, 473), (270, 482), (270, 500), (256, 511), (242, 500), (242, 482)], fill="#ffb84a")
        L.poly([(256, 479), (264, 485), (264, 497), (256, 504), (248, 497), (248, 485)], fill="#ffe49a")
        L.circle(256, 491, 4.0, fill="#ffffff", opacity=0.9)
        # leather cross strap + buckle
        L.path("M 318 444 L 342 452 L 206 524 L 180 524 Z", fill="#4e3322")
        L.path("M 318 444 L 326 448 L 192 524 L 180 524 Z", fill="#86603e", opacity=0.85)
        L.circle(282, 478, 6.0, fill=gold)
        L.circle(280, 476, 2.4, fill=gold_l, opacity=0.9)

        # ---- pauldrons: steel-blue plates with gold rims & blue enamel ----
        # left (lit)
        L.path("M 52 476 C 60 424 98 392 150 388 C 166 388 178 398 180 414 C 150 420 128 444 118 478 C 112 494 84 498 52 476 Z", fill=steel)
        L.path("M 52 476 C 60 424 98 392 150 388 C 162 388 172 394 178 404 C 140 406 104 428 88 470 C 80 482 68 486 52 476 Z", fill=steel_l, opacity=0.92)
        L.path("M 62 474 C 74 440 100 414 140 404", fill=None, stroke=steel_h, sw=3.2, opacity=0.9)
        L.path("M 74 490 C 88 458 114 436 152 424", fill=None, stroke=gold, sw=4.0, opacity=0.95)
        L.path("M 66 470 C 80 436 108 412 148 398", fill=None, stroke=gold_d, sw=3.0, opacity=0.8)
        L.ellipse(116, 428, 15, 6, fill=blue, opacity=0.95, rot=-28)
        L.ellipse(112, 426, 8, 2.4, fill=blue_l, opacity=0.8, rot=-28)
        L.path("M 74 500 C 90 478 120 468 152 470 C 156 486 140 504 112 510 C 96 512 82 508 74 500 Z", fill="#6c7a8e")
        L.path("M 74 500 C 90 478 120 468 152 470 L 150 480 C 122 478 96 488 82 506 Z", fill=steel_l, opacity=0.6)
        # right (shadowed, warm lantern rim)
        L.path("M 460 476 C 452 424 414 392 362 388 C 346 388 334 398 332 414 C 362 420 384 444 394 478 C 400 494 428 498 460 476 Z", fill=steel)
        L.path("M 460 476 C 452 424 414 392 362 388 C 350 388 340 394 334 404 C 372 406 408 428 424 470 C 432 482 444 486 460 476 Z", fill=steel_d, opacity=0.85)
        L.path("M 440 466 C 428 436 402 414 364 404", fill=None, stroke=steel_l, sw=3.0, opacity=0.65)
        L.path("M 446 490 C 432 458 406 436 368 424", fill=None, stroke=gold, sw=4.0, opacity=0.95)
        L.path("M 454 470 C 440 436 412 412 372 398", fill=None, stroke=gold_l, sw=2.6, opacity=0.7)
        L.ellipse(396, 428, 15, 6, fill=blue, opacity=0.95, rot=28)
        L.ellipse(400, 426, 8, 2.4, fill=blue_l, opacity=0.75, rot=28)
        L.path("M 438 500 C 422 478 392 468 360 470 C 356 486 372 504 400 510 C 416 512 430 508 438 500 Z", fill="#54627a")
        L.path("M 438 500 C 422 478 392 468 360 470 L 362 480 C 390 478 416 488 430 506 Z", fill=steel_l, opacity=0.4)
        for (rx, ry) in [(104, 428), (150, 404), (398, 404), (444, 432), (146, 482), (372, 482)]:
            L.circle(rx, ry, 4.2, fill=gold)
            L.circle(rx - 1.2, ry - 1.2, 1.8, fill=gold_l, opacity=0.9)
    S.draw(torso, "torso", blur=0.4)

    # ---- raised arm & glowing lantern (screen-right, in front of torso) --------------------
    LX, LY = 432, 352  # lantern glass center

    def lantern_arm(L):
        # sleeve / steel forearm rising from bottom-right corner up to the hand
        L.path("M 470 524 C 474 486 462 448 448 414 L 474 398 C 496 436 510 478 512 524 Z", fill=steel)
        L.path("M 470 524 C 474 486 462 448 448 414 L 462 406 C 478 442 490 482 492 524 Z", fill=steel_l, opacity=0.9)
        L.path("M 486 470 C 498 490 504 506 506 524 L 512 524 C 510 498 500 468 486 442 Z", fill=steel_d, opacity=0.75)
        # gold cuff bands
        L.path("M 452 424 L 478 408 L 484 420 L 458 436 Z", fill=gold)
        L.path("M 452 424 L 478 408 L 480 412 L 454 428 Z", fill=gold_l, opacity=0.9)
        L.path("M 472 470 L 500 458 L 504 470 L 476 482 Z", fill=gold_d, opacity=0.9)
        # upper gauntlet to hand
        L.path("M 438 396 L 462 380 L 478 400 L 460 418 Z", fill=steel_l)
        L.path("M 438 396 L 462 380 L 466 386 L 442 402 Z", fill=steel_h, opacity=0.9)
        # leather-gloved hand gripping the lantern ring
        L.ellipse(440, 366, 21, 17, fill="#3a2c30", rot=-28)
        L.ellipse(438, 363, 19, 14, fill="#5a4038", rot=-28)
        for k in range(4):
            fx = 424 + k * 8.5
            fy = 352 + k * 5.0
            L.ellipse(fx, fy, 6.8, 5.4, fill="#6e5044", rot=-24)
            L.path(f"M {fx - 2:.1f} {fy + 4:.1f} Q {fx + 2:.1f} {fy + 2.5:.1f} {fx + 4:.1f} {fy - 2.5:.1f}", fill=None, stroke="#33221c", sw=1.6, opacity=0.65)
        L.ellipse(452, 372, 10, 6.2, fill="#6a4c40", rot=-10)
        # steel back-of-hand plate
        L.path("M 446 378 L 470 388 L 464 402 L 442 392 Z", fill=steel)
        L.circle(455, 390, 3.0, fill=gold)
    S.draw(lantern_arm, "lantern_arm", blur=0.3)

    def lantern(L):
        cx = LX
        # ring handle (hooked over fingers)
        L.circle(cx, 318, 11, fill=None, stroke="#1a1410", sw=5.2)
        L.circle(cx, 318, 11, fill=None, stroke=gold, sw=2.6)
        # top cap
        L.poly([(cx - 8, 330), (cx, 324), (cx + 8, 330), (cx + 26, 342), (cx - 26, 342), (cx - 20, 334)], fill=gold_d, stroke="#1a1410", sw=2.6)
        L.poly([(cx - 14, 332), (cx, 326), (cx + 14, 332), (cx + 22, 339), (cx - 22, 339)], fill=gold)
        L.poly([(cx - 10, 330), (cx, 326), (cx + 8, 331), (cx - 2, 334)], fill=gold_l, opacity=0.9)
        # glass body (trapezoid hexagon)
        body = [(cx - 20, 342), (cx + 20, 342), (cx + 26, 360), (cx + 22, 388), (cx, 398), (cx - 22, 388), (cx - 26, 360)]
        L.poly(body, fill="#ffb84a", stroke="#1a1410", sw=2.8)
        # glass highlight & inner glow
        L.poly([(cx - 17, 345), (cx - 4, 345), (cx - 8, 392), (cx - 18, 385), (cx - 22, 360)], fill="#ffe49a", opacity=0.92)
        L.poly([(cx - 2, 345), (cx + 16, 345), (cx + 21, 360), (cx + 18, 386), (cx - 2, 394)], fill="#ff9a3a", opacity=0.75)
        # flame
        L.path(f"M {cx} 352 C {cx - 9} 364 {cx - 8} 380 {cx} 390 C {cx + 8} 380 {cx + 9} 364 {cx} 352 Z", fill="#ff7a1a")
        L.path(f"M {cx} 360 C {cx - 5.5} 368 {cx - 5} 378 {cx} 386 C {cx + 5} 378 {cx + 5.5} 368 {cx} 360 Z", fill="#ffe49a")
        L.path(f"M {cx} 368 C {cx - 2.6} 373 {cx - 2.4} 379 {cx} 383 C {cx + 2.4} 379 {cx + 2.6} 373 {cx} 368 Z", fill="#ffffff")
        # frame bars
        for (x0, y0, x1, y1) in [(cx - 20, 342, cx - 26, 360), (cx - 26, 360, cx - 22, 388), (cx + 20, 342, cx + 26, 360), (cx + 26, 360, cx + 22, 388)]:
            L.line(x0, y0, x1, y1, "#1a1410", sw=4.0)
            L.line(x0, y0, x1, y1, gold, sw=1.8)
        # base + finial
        L.poly([(cx - 24, 388), (cx + 24, 388), (cx + 18, 400), (cx - 18, 400)], fill=gold_d, stroke="#1a1410", sw=2.6)
        L.rect(cx - 17, 389, 34, 3.6, fill=gold)
        L.poly([(cx - 7, 400), (cx + 7, 400), (cx, 412)], fill=gold, stroke="#1a1410", sw=2.4)
        L.circle(cx, 414, 3.2, fill=gold_l, stroke="#1a1410", sw=1.6)
        # side scroll ornaments
        L.path(f"M {cx - 24} 344 C {cx - 36} 340 {cx - 38} 352 {cx - 30} 356", fill=None, stroke=gold, sw=2.6)
        L.path(f"M {cx + 24} 344 C {cx + 36} 340 {cx + 38} 352 {cx + 30} 356", fill=None, stroke=gold, sw=2.6)
    S.draw(lantern, "lantern", blur=0.3)
    # lantern glow (drawn over character for a lit halo, screen blend)
    S.glow(LX, LY, 190, 180, "#ff9a3a", inner=0.80, power=1.8, opacity=0.62, mode="screen")
    S.glow(LX, LY, 86, 86, "#ffe0a0", inner=0.95, power=2.1, opacity=0.82, mode="screen")
    S.glow(LX, LY, 30, 30, "#fff6e0", inner=1.0, power=2.2, opacity=0.8, mode="screen")

    # blue scarf/collar with gold edge + brooch
    def collar(L):
        L.path("M 192 346 C 210 374 234 386 256 390 C 278 386 302 374 320 346 C 336 362 334 392 310 412 C 290 428 270 436 256 442 C 242 436 222 428 202 412 C 178 392 176 362 192 346 Z", fill=blue)
        L.path("M 192 346 C 210 374 234 386 256 390 C 278 386 302 374 320 346 C 328 356 330 368 324 380 C 302 398 280 404 256 408 C 232 404 210 398 188 380 C 182 368 184 356 192 346 Z", fill=blue_l)
        L.path("M 196 350 C 214 376 236 388 256 392 C 276 388 298 376 316 350", fill=None, stroke=gold, sw=3.0, opacity=0.95)
        L.path("M 184 386 C 208 406 232 418 256 424 C 280 418 304 406 328 386", fill=None, stroke=blue_d, sw=2.6, opacity=0.65)
        # gold brooch with amber stone
        L.circle(256, 412, 13, fill=gold_d)
        L.circle(256, 412, 11.5, fill=gold)
        L.circle(256, 412, 8.0, fill="#c8781c")
        L.circle(256, 412, 5.6, fill="#ffb44a")
        L.circle(254, 410, 2.2, fill="#fff0c0", opacity=0.9)
    S.draw(collar, "collar", blur=0.4)

    # face
    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=108, jaw=1.05, chin=328, temple=69, cheek=66, jaw_w=45,
              blush="#e08474", blush_op=0.26, eye_y=222, eye_d=34, side_shade=0.72, hair_shadow=True)
    def face_extras(L):
        # warm lantern light on right cheek, stubble, scar on left brow
        L.ellipse(312, 246, 26, 44, fill="#ffb45c", opacity=0.18, rot=-12)
        L.path("M 322 204 C 332 224 330 258 310 286 C 322 254 320 224 312 206 Z", fill="#ffcf8a", opacity=0.35)
        stubble(L, color="#4a3b3a", opacity=0.42, seed=1202, amount=34)
        L.line(205, 186, 214, 204, "#a65e4a", sw=2.4, opacity=0.8)
        L.line(209, 185, 218, 203, "#e4a58a", sw=1.2, opacity=0.5)
    S.draw(face_extras, "face_extras", blur=0.25)
    face_features(S, {"eye_y": 222, "eye_d": 34, "ew": 25, "eh": 12.8, "tilt": 1.4, "sharp": 1.4,
                      "iris": ("#4a7ab0", "#b4e0f4", "#1c3e66"), "pupil": "#101f34", "lash": lash, "white": "#f6f2ee",
                      "brow_color": hair_d, "brow_style": "straight", "brow_thick": 5.4, "brow_slope": -1.0, "brow_lift": -1.0, "brow_len": 36,
                      "nose_style": "soft", "nose_y": 254, "nose_len": 12, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "confident", "mouth_y": 286, "mouth_w": 12.5, "mouth_dark": "#6e4038", "mouth_shadow": skin_sh, "mouth_lw": 2.9})

    # hair + short beard
    def hair(L):
        # short brown hair, side-swept, grey temples
        L.path("M 182 234 C 164 196 172 138 202 108 C 222 88 246 84 256 90 C 276 84 300 92 316 112 C 344 142 350 196 334 234 C 328 212 318 190 304 172 C 288 156 270 148 256 146 C 238 150 218 160 202 178 C 190 196 184 214 182 234 Z", fill=hair_b)
        # swept fringe locks (toward screen-right)
        L.path("M 206 150 C 232 136 266 136 294 150 C 316 162 328 180 332 204 C 322 184 306 168 284 160 C 260 152 232 154 210 166 C 202 176 196 190 194 206 C 190 186 196 164 206 150 Z", fill=hair_b)
        L.path("M 214 152 C 230 170 250 186 274 196 C 262 180 258 164 262 150 C 246 144 228 146 214 152 Z", fill=hair_b)
        L.path("M 270 148 C 278 166 292 184 310 196 C 304 178 306 162 316 152 C 302 146 286 144 270 148 Z", fill=hair_b)
        # side locks & grey temples
        L.path("M 190 158 C 172 190 166 232 176 276 C 182 248 188 218 202 192 Z", fill=hair_b)
        L.path("M 322 158 C 340 190 346 232 336 276 C 330 248 324 218 310 192 Z", fill=hair_b)
        L.path("M 188 172 C 172 186 166 214 174 252 C 176 220 184 196 200 176 Z", fill=hair_g, opacity=0.9)
        L.path("M 324 172 C 340 186 346 214 338 252 C 336 220 328 196 312 176 Z", fill=hair_g, opacity=0.9)
        # darker strand lines
        L.path("M 222 146 C 250 140 282 144 308 160", fill=None, stroke=hair_d, sw=2.8, opacity=0.5)
        L.path("M 258 132 C 252 150 252 172 262 192", fill=None, stroke=hair_d, sw=2.4, opacity=0.45)
        L.path("M 284 138 C 284 156 290 176 304 194", fill=None, stroke=hair_d, sw=2.4, opacity=0.45)
        # short beard along jaw, chin and moustache (solid locks + grey flecks)
        L.path("M 190 258 C 194 290 216 314 246 326 C 252 322 260 322 266 326 C 296 314 318 290 322 258 C 314 286 296 304 270 312 C 264 306 260 304 256 304 C 252 304 248 306 242 312 C 216 304 198 286 190 258 Z", fill="#4a3a30")
        L.path("M 222 298 C 232 292 244 288 256 288 C 268 288 280 292 290 298 C 282 304 272 308 264 310 C 260 304 252 304 248 310 C 240 308 230 304 222 298 Z", fill="#5c4838")
        L.path("M 232 283 C 240 278 250 276 256 276 C 262 276 272 278 280 283 C 272 286 264 286 256 286 C 248 286 240 286 232 283 Z", fill="#4a3a30")
        L.path("M 196 266 C 200 286 214 302 234 312", fill=None, stroke="#7a6450", sw=2.2, opacity=0.6)
        L.path("M 316 266 C 312 286 298 302 278 312", fill=None, stroke="#6a5644", sw=2.2, opacity=0.6)
        rndm = random.Random(1203)
        for _ in range(16):
            x = rndm.uniform(200, 312)
            y = rndm.uniform(282, 318)
            L.line(x, y, x + rndm.uniform(-2, 2), y + rndm.uniform(5, 9), "#9a989e", sw=1.4, opacity=0.45)
        # hair outline
        L.path("M 182 234 C 164 196 172 138 202 108 C 222 88 246 84 256 90 C 276 84 300 92 316 112 C 344 142 350 196 334 234", fill=None, stroke=hair_d, sw=2.6, opacity=0.7)
    S.draw(hair, "hair", blur=0.3)
    hair_shine(S, [("M 202 132 C 230 108 270 104 302 122", hair_l, 7.2, 0.75),
                   ("M 214 138 C 240 120 270 116 292 124", hair_l, 3.6, 0.8),
                   ("M 236 148 C 254 146 274 148 292 156", "#8a6a50", 3.2, 0.75),
                   ("M 186 186 C 178 212 176 236 176 258", hair_l, 3.0, 0.7),
                   ("M 196 176 C 180 192 172 216 174 246", hair_g, 3.6, 0.8),
                   ("M 318 178 C 334 194 342 218 338 250", hair_g, 3.6, 0.8)])

    # outlines & warm rims
    def outlines(L):
        col = "#0e1628"
        L.path("M 52 476 C 60 424 98 392 150 388 C 166 388 178 398 180 414", fill=None, stroke=col, sw=2.6, opacity=0.65)
        L.path("M 460 476 C 452 424 414 392 362 388 C 346 388 334 398 332 414", fill=None, stroke=col, sw=2.6, opacity=0.7)
        L.path("M 74 500 C 90 478 120 468 152 470 C 156 486 140 504 112 510 C 96 512 82 508 74 500 Z", fill=None, stroke=col, sw=2.2, opacity=0.55)
        L.path("M 438 500 C 422 478 392 468 360 470 C 356 486 372 504 400 510 C 416 512 430 508 438 500 Z", fill=None, stroke=col, sw=2.2, opacity=0.6)
        L.path("M 170 356 C 122 364 78 404 50 472", fill=None, stroke=col, sw=2.6, opacity=0.55)
    S.draw(outlines, "outlines", blur=0.25)
    rims(S, [([(48, 470), (62, 434), (96, 402), (140, 390)], "#bfe0ff", 3.4, 0.7),
             ([(182, 150), (172, 180), (172, 214), (178, 240)], "#ffd28a", 3.8, 0.8),
             ([(338, 160), (350, 214), (352, 262)], "#ffbe6c", 3.4, 0.75),
             ([(426, 402), (452, 380), (476, 400), (500, 450)], "#ffd890", 3.2, 0.75),
             ([(316, 180), (334, 208), (340, 240)], "#ffb45c", 2.6, 0.6)])
    glow_motes(S, LX, LY, 46, 48, 34, ["#ffe6a0", "#ffc060", "#fff2c8", "#ffb04a"], seed=1204, label="lantern_motes")
    glow_motes(S, 110, 300, 70, 150, 16, ["#cfe4ff", "#9fc8ff"], seed=1205, label="cool_motes")
    S.glow(80, 280, 190, 250, "#5c94e0", inner=0.35, power=2.2, opacity=0.16, mode="screen")
    return portrait_finish(S, "portrait_draven", accent="#ffb04a", vg=0.62, seed=1211)


# ============================================================================
# 3. VEIL QUEEN - pale dusk sorceress monarch, crescent crown, violet eyes
# ============================================================================
def portrait_veil_queen():
    S = Scene("portrait_veil_queen", W, H)
    portrait_bg(S, accent="#c87cff", seed=1301, mid="#160e30", deep="#06040f", glow="#35245e", glow_y=205)

    hair_b, hair_l, hair_h, hair_d = "#221646", "#4a38a0", "#7a62d8", "#0e0822"
    skin, skin_sh, skin_dp, skin_hi = "#ded6f0", "#a294cc", "#6e5ea8", "#fbf6ff"
    mantle, mantle_l, mantle_h, mantle_d = "#1e1238", "#3e2c78", "#5c48a8", "#0c061c"
    lining, lining_l = "#6a2c9c", "#b26ce0"
    silver, silver_l, silver_d = "#b0aadc", "#ece8ff", "#615c9a"
    dusk = "#ff9a5c"
    lash = "#140c2c"

    # faint dusk sigil & floating shards in the background
    def sigil(L):
        cx, cy = 256, 236
        for (r, sw, op) in [(212, 1.8, 0.20), (168, 1.4, 0.18)]:
            L.circle(cx, cy, r, fill=None, stroke="#b48cff", sw=sw, opacity=op)
        for k in range(18):
            a = k * math.tau / 18 + 0.1
            r0, r1 = (180, 190) if k % 3 else (175, 194)
            L.line(cx + math.cos(a) * r0, cy + math.sin(a) * r0, cx + math.cos(a) * r1, cy + math.sin(a) * r1, "#c8a8ff", sw=1.8, opacity=0.3)
        crescent(L, 84, 108, 24, rot=-30, fill="#c8a8ff", opacity=0.22)
        crescent(L, 432, 122, 18, rot=200, fill="#ffb27a", opacity=0.24)
        for (x, y, s, col, op) in [(96, 300, 6, "#c89cff", 0.7), (420, 240, 5, "#ffb27a", 0.65), (440, 380, 4, "#b48cff", 0.6), (72, 200, 4, "#ffb27a", 0.55)]:
            L.poly([(x, y - s * 1.5), (x + s * 0.7, y), (x, y + s * 1.5), (x - s * 0.7, y)], fill=col, opacity=op)
    S.draw(sigil, "sigil", blur=0.5, mode="screen")

    # tattered high-collared mantle behind
    def back_mantle(L):
        # tall jagged collar wings rising behind the head on both sides
        L.path("M 96 512 C 74 420 62 300 58 176 C 76 206 86 190 92 150 C 108 196 124 244 142 300 C 152 340 160 390 166 440 L 180 512 Z", fill=mantle)
        L.path("M 66 200 C 80 240 96 300 112 360 C 126 410 138 464 148 512 L 128 512 C 112 440 94 350 78 262 Z", fill=mantle_l, opacity=0.85)
        L.path("M 58 176 C 76 206 86 190 92 150 C 108 196 124 244 142 300", fill=None, stroke=lining_l, sw=3.2, opacity=0.8)
        L.path("M 416 512 C 438 420 450 300 454 176 C 436 206 426 190 420 150 C 404 196 388 244 370 300 C 360 340 352 390 346 440 L 332 512 Z", fill=mantle)
        L.path("M 446 200 C 432 240 416 300 400 360 C 386 410 374 464 364 512 L 384 512 C 400 440 418 350 434 262 Z", fill=mantle_d, opacity=0.8)
        L.path("M 454 176 C 436 206 426 190 420 150 C 404 196 388 244 370 300", fill=None, stroke=lining_l, sw=3.0, opacity=0.75)
        # main cloak mass over shoulders with tattered bottom
        L.path("M 126 512 C 110 452 118 398 150 370 C 190 350 226 366 256 388 C 286 366 322 350 362 370 C 394 398 402 452 386 512 Z", fill=mantle)
        L.path("M 126 512 C 112 452 122 398 150 372 C 174 358 200 360 222 372 C 180 394 144 438 128 512 Z", fill=mantle_l, opacity=0.9)
        L.path("M 386 512 C 400 452 390 398 362 372 C 338 358 312 360 290 372 C 332 394 368 438 384 512 Z", fill=mantle_d, opacity=0.85)
        L.path("M 140 512 C 148 470 166 428 196 396", fill=None, stroke=lining_l, sw=2.6, opacity=0.65)
        L.path("M 372 512 C 364 470 346 428 316 396", fill=None, stroke=lining, sw=2.4, opacity=0.6)
    S.draw(back_mantle, "back_mantle", blur=0.5)

    # long black-violet hair behind shoulders
    def hair_back(L):
        L.path("M 170 236 C 150 190 164 130 202 104 C 222 88 244 84 256 88 C 268 84 290 88 310 104 C 348 130 362 190 342 236 C 366 292 384 372 378 436 C 372 472 352 496 336 510 L 176 510 C 160 496 140 472 134 436 C 128 372 146 292 170 236 Z", fill=hair_b)
        L.path("M 200 300 C 170 360 156 430 164 500 L 348 500 C 356 430 342 360 312 300 Z", fill=hair_d, opacity=0.7)
        for (d, col, sw, op) in [("M 166 270 C 140 340 126 420 142 492", hair_l, 3.4, 0.65), ("M 152 310 C 128 370 118 440 130 500", hair_h, 1.8, 0.55),
                                 ("M 346 270 C 372 340 386 420 370 492", hair_l, 3.2, 0.55), ("M 360 310 C 384 370 394 440 382 500", hair_h, 1.8, 0.45),
                                 ("M 182 330 C 166 390 160 450 170 500", hair_d, 2.8, 0.5), ("M 330 330 C 346 390 352 450 342 500", hair_d, 2.8, 0.55)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(hair_back, "hair_back", blur=0.5)

    # neck
    def neck(L):
        L.path("M 230 290 L 230 350 C 234 382 246 394 256 398 C 266 394 278 382 282 350 L 282 290 Z", fill=skin)
        L.path("M 230 290 L 230 330 C 238 348 248 354 256 354 C 264 354 274 348 282 330 L 282 290 Z", fill=skin_sh, opacity=0.9)
        L.path("M 240 352 C 246 372 250 382 256 394 L 256 354 Z", fill=skin_dp, opacity=0.3)
    S.draw(neck, "neck", blur=0.4)

    # bodice & collar ornament
    def bodice(L):
        # inner high-collar choker
        L.path("M 214 372 C 210 350 230 334 256 332 C 282 334 302 350 298 372 C 288 386 272 392 256 392 C 240 392 224 386 214 372 Z", fill=mantle)
        L.path("M 214 372 C 212 352 230 336 256 334 C 250 350 248 370 252 388 C 238 388 224 382 214 372 Z", fill=mantle_l, opacity=0.9)
        L.path("M 216 368 C 228 358 242 352 256 350 C 270 352 284 358 296 368", fill=None, stroke=silver, sw=2.4, opacity=0.85)
        # choker gem
        L.poly([(256, 356), (263, 364), (256, 376), (249, 364)], fill="#b45cf0", stroke="#0c061c", sw=1.8)
        L.circle(254, 362, 2.0, fill="#ffffff", opacity=0.9)
        # bodice
        L.path("M 192 400 C 210 386 232 392 256 408 C 280 392 302 386 320 400 C 340 420 352 462 358 524 L 154 524 C 160 462 172 420 192 400 Z", fill=mantle_l)
        L.path("M 192 400 C 210 386 232 392 256 408 L 256 524 L 154 524 C 160 462 172 420 192 400 Z", fill="#4c3a94", opacity=0.75)
        L.path("M 300 396 C 318 400 336 420 348 452 L 342 524 L 256 524 L 256 408 C 270 398 284 394 300 396 Z", fill=mantle_d, opacity=0.55)
        # silver V neckline trim
        L.path("M 204 396 C 224 408 242 420 256 438 C 270 420 288 408 308 396", fill=None, stroke=silver_l, sw=3.6, opacity=0.95)
        L.path("M 210 404 C 228 420 244 438 256 458 C 268 438 284 420 302 404", fill=None, stroke=lining_l, sw=2.4, opacity=0.8)
        # corset lacing (silver) down the center
        for k in range(5):
            yy = 446 + k * 15
            L.line(244, yy, 256, yy + 7, silver_l, sw=2.2, opacity=0.9)
            L.line(268, yy, 256, yy + 7, silver_l, sw=2.2, opacity=0.9)
        L.line(256, 438, 256, 516, silver, sw=2.0, opacity=0.7)
        # chest dusk star gem
        L.circle(256, 424, 14, fill="#2c1658", stroke=silver, sw=2.6)
        star4(L, 256, 424, 10.5, fill=dusk, opacity=0.95)
        star4(L, 256, 424, 5.0, fill="#fff2e0", opacity=0.95)
        L.circle(256, 424, 20, fill="#ff9a5c", opacity=0.22)
        # mantle drape edges with silver lining trim
        L.path("M 154 524 C 164 460 178 420 196 400 C 212 410 226 442 232 524 Z", fill="#3a2a78", opacity=0.0)
        L.path("M 160 416 C 176 440 190 476 196 524", fill=None, stroke=silver, sw=2.2, opacity=0.7)
        L.path("M 352 416 C 336 440 322 476 316 524", fill=None, stroke=silver_d, sw=2.0, opacity=0.6)
        # tiny evening stars on the bodice
        for (sx, sy, r) in [(214, 452, 2.4), (296, 456, 2.2), (204, 486, 2.0), (310, 488, 2.0), (224, 504, 1.8), (290, 506, 1.8)]:
            L.circle(sx, sy, r, fill=silver_l, opacity=0.8)
    S.draw(bodice, "bodice", blur=0.45)

    # face
    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=108, jaw=0.92, chin=318, temple=65, cheek=61, jaw_w=38,
              blush="#b07ad8", blush_op=0.26, eye_y=223, eye_d=33, side_shade=0.62)
    def face_extras(L):
        L.circle(296, 262, 2.4, fill="#4a2c70", opacity=0.85)
        L.ellipse(298, 258, 16, 16, fill="#b48cff", opacity=0.10)
    S.draw(face_extras, "face_extras", blur=0.3)
    face_features(S, {"eye_y": 223, "eye_d": 33, "ew": 25, "eh": 13.4, "tilt": 2.2, "sharp": 1.4,
                      "iris": ("#7a4cd8", "#e4d0ff", "#2a1458"), "pupil": "#1a0c3a", "lash": lash, "white": "#f2ecfa",
                      "glow_eye": "#d08cff", "iris_r": 12.6,
                      "brow_color": hair_d, "brow_style": "arch", "brow_thick": 3.6, "brow_slope": -1.2, "brow_lift": 0.5, "brow_len": 34,
                      "nose_style": "soft", "nose_y": 253, "nose_len": 9, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "smirk", "mouth_y": 283, "mouth_w": 12, "mouth_dark": "#4a2458", "lip_fill": "#8a3c8c", "mouth_shadow": skin_sh, "mouth_lw": 2.7})
    S.glow(223, 223, 30, 22, "#c07cff", inner=0.75, power=2.0, opacity=0.7, mode="screen")
    S.glow(289, 223, 30, 22, "#c07cff", inner=0.75, power=2.0, opacity=0.7, mode="screen")

    # hair front: center-parted, long side locks
    def hair_front(L):
        L.path("M 180 236 C 162 194 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 194 334 236 C 326 210 314 188 292 170 C 278 160 266 154 256 148 C 244 156 230 164 216 176 C 198 194 186 214 180 236 Z", fill=hair_b)
        L.path("M 256 146 C 238 134 210 136 190 158 C 174 178 166 214 170 262 C 176 234 188 204 210 184 C 228 168 244 158 258 156 Z", fill=hair_b)
        L.path("M 240 138 C 216 144 196 166 184 198 C 180 214 176 236 176 254 C 184 222 198 194 220 176 C 232 164 246 152 256 148 Z", fill=hair_l, opacity=0.9)
        L.path("M 256 146 C 274 134 302 136 322 158 C 338 178 346 214 342 262 C 336 234 324 204 302 184 C 284 168 266 158 254 156 Z", fill=hair_b)
        L.path("M 272 138 C 296 144 316 166 328 198 C 332 214 336 236 336 254 C 328 222 314 194 292 176 C 280 164 266 152 256 148 Z", fill=hair_l, opacity=0.7)
        # long side locks falling over the mantle
        L.path("M 180 232 C 158 288 148 360 152 426 C 154 452 158 470 166 484 C 176 460 184 420 188 372 C 192 326 200 276 212 242 Z", fill=hair_b)
        L.path("M 180 244 C 164 296 156 358 158 416 C 160 442 164 460 170 476 C 174 446 176 396 184 340 C 190 300 200 264 210 242 Z", fill=hair_l, opacity=0.85)
        L.path("M 182 280 C 172 334 168 388 172 438", fill=None, stroke=hair_h, sw=2.8, opacity=0.8)
        L.path("M 332 232 C 354 288 364 360 360 426 C 358 452 354 470 346 484 C 336 460 328 420 324 372 C 320 326 312 276 300 242 Z", fill=hair_b)
        L.path("M 332 244 C 348 296 356 358 354 416 C 352 442 348 460 342 476 C 338 446 336 396 328 340 C 322 300 312 264 302 242 Z", fill=hair_d, opacity=0.65)
        L.path("M 330 280 C 340 334 344 388 340 438", fill=None, stroke=hair_l, sw=2.6, opacity=0.75)
        L.path("M 256 122 C 250 136 246 150 256 168", fill=None, stroke=hair_d, sw=2.6, opacity=0.55)
        L.path("M 180 236 C 162 194 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 194 334 236", fill=None, stroke=hair_d, sw=2.6, opacity=0.65)
    S.draw(hair_front, "hair_front", blur=0.3)
    hair_shine(S, [("M 196 140 C 216 114 238 104 256 102", hair_h, 7.0, 0.72),
                   ("M 262 100 C 286 102 308 116 324 140", hair_h, 6.2, 0.62),
                   ("M 192 172 C 182 198 176 224 174 248", hair_h, 3.6, 0.75),
                   ("M 320 172 C 330 198 336 224 338 248", hair_l, 3.2, 0.65),
                   ("M 164 330 C 158 366 158 400 164 430", hair_l, 3.0, 0.7),
                   ("M 348 330 C 354 366 354 400 348 430", hair_l, 2.8, 0.6)])

    # silver crescent crown
    def crown(L):
        band = "M 192 180 C 208 160 232 152 256 152 C 280 152 304 160 320 180"
        L.path(band, fill=None, stroke="#1a1234", sw=9.0)
        L.path(band, fill=None, stroke=silver, sw=6.0)
        L.path("M 194 176 C 210 158 232 150 256 150", fill=None, stroke=silver_l, sw=2.2, opacity=0.95)
        # central rising crescent (opening up)
        crescent(L, 256, 132, 28, rot=-90, fill=silver_l, stroke="#120a28", sw=2.8, inner_shift=0.42, inner_r=0.84, tip_span=0.62)
        crescent(L, 255, 131, 19, rot=-90, fill="#ffffff", stroke=None, sw=0, inner_shift=0.42, inner_r=0.84, tip_span=0.62)
        # dark cradle & glowing gem at the crescent base
        L.circle(256, 163, 15, fill="#2a1a54", stroke=silver, sw=2.6)
        crescent(L, 256, 163, 11, rot=-90, fill=silver, stroke=None, sw=0, inner_shift=0.4, inner_r=0.84)
        gem = [(256, 153), (265, 164), (256, 177), (247, 164)]
        L.poly(gem, fill="#6a30c0", stroke="#120a28", sw=2.2)
        L.poly([(256, 155), (261, 164), (256, 174)], fill="#c88cff")
        L.circle(252, 160, 2.8, fill="#ffffff", opacity=0.95)
        # side crescent wings
        crescent(L, 208, 170, 13, rot=-160, fill=silver_l, stroke="#120a28", sw=2.2, inner_shift=0.4, inner_r=0.84, tip_span=0.62)
        crescent(L, 304, 170, 13, rot=-20, fill=silver_l, stroke="#120a28", sw=2.2, inner_shift=0.4, inner_r=0.84, tip_span=0.62)
        # dangling gems
        for (dx, dy) in [(198, 180), (314, 180)]:
            L.line(dx, dy, dx, dy + 16, silver, sw=2.0)
            L.poly([(dx, dy + 16), (dx + 5, dy + 23), (dx, dy + 31), (dx - 5, dy + 23)], fill="#b45cf0", stroke="#120a28", sw=1.8)
            L.circle(dx - 1.4, dy + 21, 1.6, fill="#ffffff", opacity=0.9)
        # small points along the band
        for (px, py) in [(222, 166), (240, 158), (272, 158), (290, 166)]:
            L.poly([(px, py - 6), (px + 3.4, py), (px, py + 4), (px - 3.4, py)], fill=silver_l, opacity=0.9)
    S.draw(crown, "crown", blur=0.25)
    S.glow(256, 140, 70, 56, "#b478ff", inner=0.6, power=2.0, opacity=0.62, mode="screen")
    S.glow(256, 164, 30, 28, "#d88cff", inner=0.75, power=2.0, opacity=0.7, mode="screen")

    # dusk arcane magic: floating orb + shards on the right, wisp magic on the left
    def magic(L):
        # rising ribbons of dusk magic on both sides
        for (d, col, sw, op) in [("M 472 520 C 436 470 458 424 438 388 C 422 358 446 330 454 306", "#b47cff", 8.0, 0.34),
                                 ("M 472 520 C 442 462 462 426 442 390 C 426 360 448 334 456 310", "#ffc890", 2.4, 0.8),
                                 ("M 72 520 C 100 470 76 432 94 396 C 108 366 86 338 78 316", "#b47cff", 8.0, 0.32),
                                 ("M 72 520 C 96 464 78 430 96 394 C 110 366 90 340 82 320", "#ffc890", 2.2, 0.75)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # dusk orb: dark sun with bright crescent rim
        ox, oy = 432, 300
        L.circle(ox, oy, 30, fill="#3a1a70", opacity=0.75)
        L.circle(ox, oy, 24, fill="#1c0e40")
        crescent(L, ox, oy, 25, rot=-40, fill="#d08cff", stroke=None, sw=0, inner_shift=0.35, inner_r=0.9, tip_span=0.56)
        crescent(L, ox, oy, 23, rot=-40, fill="#ffb27a", stroke=None, sw=0, inner_shift=0.5, inner_r=0.86, tip_span=0.5)
        L.circle(ox + 8, oy + 6, 5.5, fill="#ffe0c0", opacity=0.9)
        # orbit ring
        L.ellipse(ox, oy, 40, 12, fill=None, stroke="#e4d0ff", sw=2.2, opacity=0.75, rot=-24)
        L.ellipse(ox, oy, 40, 12, fill=None, stroke="#b47cff", sw=3.6, opacity=0.3, rot=-24)
        # floating arcane shards / runes
        for (x, y, r, c, op) in [(398, 250, 6, "#f0dcff", 0.85), (462, 344, 5, "#ffc890", 0.85), (384, 334, 4, "#e4d0ff", 0.75),
                                 (96, 290, 5, "#e4d0ff", 0.8), (64, 350, 4, "#ffc890", 0.75), (122, 238, 4, "#f0dcff", 0.75)]:
            L.poly([(x, y - r * 1.35), (x + r, y), (x, y + r * 1.35), (x - r, y)], fill=c, opacity=op)
            L.circle(x, y, r * 2.8, fill=c, opacity=op * 0.22)
    S.draw(magic, "magic", blur=0.6, mode="screen")
    S.glow(432, 300, 96, 96, "#b47cff", inner=0.6, power=2.0, opacity=0.7, mode="screen")
    S.glow(432, 300, 44, 44, "#ffd8a8", inner=0.85, power=2.2, opacity=0.75, mode="screen")

    # purple rim light & star dust
    rims(S, [([(196, 114), (172, 150), (158, 204), (152, 262)], "#d0b8ff", 4.2, 0.8),
             ([(338, 160), (350, 214), (360, 274)], "#9a7cff", 3.2, 0.6),
             ([(150, 380), (108, 410), (74, 452), (56, 506)], "#b89cff", 3.4, 0.55),
             ([(366, 380), (408, 410), (442, 452), (462, 506)], "#a484ff", 3.0, 0.5)], label="rim", blur=0.5)
    sparkles(S, [(112, 116, 6, 0.9), (400, 132, 5.5, 0.85), (396, 402, 4.5, 0.75), (70, 248, 4, 0.75), (466, 186, 4, 0.75), (150, 70, 3.6, 0.7)],
             color="#f4e4ff", glow_color="#c07cff", dots=30, dot_colors=["#f0dcff", "#c89cff", "#ffc890", "#b48cff"], seed=1313,
             avoid=lambda x, y: 170 < x < 344 and 110 < y < 400)
    S.glow(432, 300, 170, 190, "#a06cff", inner=0.4, power=2.2, opacity=0.22, mode="screen")
    S.glow(80, 280, 190, 250, "#8a5cff", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_veil_queen", accent="#c87cff", vg=0.64, seed=1311)


# ============================================================================
# shared bust / armour helpers
# ============================================================================
def draw_emblem(L, kind, cx, cy, r, col, col2=None, dark="#1a2238"):
    col2 = col2 or col
    if kind == "sun":
        L.circle(cx, cy, r * 0.46, fill=col)
        for k in range(8):
            a = k * math.pi / 4
            L.line(cx + math.cos(a) * r * 0.58, cy + math.sin(a) * r * 0.58, cx + math.cos(a) * r * 0.95, cy + math.sin(a) * r * 0.95, col, sw=max(2.0, r * 0.15))
    elif kind == "star":
        star4(L, cx, cy, r, fill=col)
        star4(L, cx, cy, r * 0.5, fill="#ffffff", opacity=0.75)
    elif kind == "cross":
        L.rect(cx - r * 0.18, cy - r * 0.9, r * 0.36, r * 1.8, fill=col)
        L.rect(cx - r * 0.75, cy - r * 0.3, r * 1.5, r * 0.36, fill=col)
    elif kind == "wing":
        for s in (-1, 1):
            for k in range(3):
                y0 = cy - r * 0.42 + k * r * 0.26
                L.path(f"M {cx + s * r * 0.08:.1f} {cy + k * r * 0.2:.1f} Q {cx + s * r * 0.55:.1f} {y0 + r * 0.1:.1f} {cx + s * r * 0.96 * (1 - k * 0.1):.1f} {y0 - r * 0.22:.1f} "
                       f"Q {cx + s * r * 0.48:.1f} {y0 + r * 0.42:.1f} {cx + s * r * 0.08:.1f} {cy + r * 0.32 + k * r * 0.2:.1f} Z",
                       fill=col if k % 2 == 0 else col2, opacity=0.96)
        L.circle(cx, cy + r * 0.06, r * 0.22, fill=col2)
    elif kind == "lion":
        for k in range(10):
            a = k * math.tau / 10
            L.circle(cx + math.cos(a) * r * 0.6, cy + math.sin(a) * r * 0.6, r * 0.3, fill=col2 if k % 2 else col)
        L.circle(cx, cy, r * 0.54, fill=col)
        L.poly([(cx - r * 0.3, cy - r * 0.42), (cx - r * 0.42, cy - r * 0.84), (cx - r * 0.06, cy - r * 0.58)], fill=col)
        L.poly([(cx + r * 0.3, cy - r * 0.42), (cx + r * 0.42, cy - r * 0.84), (cx + r * 0.06, cy - r * 0.58)], fill=col)
        L.ellipse(cx, cy + r * 0.16, r * 0.3, r * 0.24, fill=dark, opacity=0.75)
        L.circle(cx - r * 0.2, cy - r * 0.12, r * 0.07, fill=dark)
        L.circle(cx + r * 0.2, cy - r * 0.12, r * 0.07, fill=dark)
    elif kind == "flame":
        L.path(f"M {cx} {cy - r} C {cx - r * 0.6} {cy - r * 0.3} {cx - r * 0.55} {cy + r * 0.5} {cx} {cy + r * 0.9} C {cx + r * 0.55} {cy + r * 0.5} {cx + r * 0.6} {cy - r * 0.3} {cx} {cy - r} Z", fill=col)
        L.path(f"M {cx} {cy - r * 0.3} C {cx - r * 0.3} {cy} {cx - r * 0.25} {cy + r * 0.4} {cx} {cy + r * 0.65} C {cx + r * 0.25} {cy + r * 0.4} {cx + r * 0.3} {cy} {cx} {cy - r * 0.3} Z", fill=col2)
    elif kind == "eye":
        L.path(f"M {cx - r} {cy} Q {cx} {cy - r * 0.85} {cx + r} {cy} Q {cx} {cy + r * 0.85} {cx - r} {cy} Z", fill=col)
        L.circle(cx, cy, r * 0.36, fill=dark)
        L.circle(cx, cy, r * 0.2, fill=col2)
    elif kind == "feather":
        L.path(f"M {cx - r * 0.7} {cy + r * 0.7} C {cx - r * 0.5} {cy - r * 0.4} {cx + r * 0.2} {cy - r * 0.9} {cx + r * 0.8} {cy - r * 0.8} C {cx + r * 0.7} {cy - r * 0.1} {cx + r * 0.2} {cy + r * 0.5} {cx - r * 0.7} {cy + r * 0.7} Z", fill=col)
        L.line(cx - r * 0.8, cy + r * 0.8, cx + r * 0.6, cy - r * 0.6, dark, sw=max(1.6, r * 0.1), opacity=0.7)
        for k in range(3):
            L.line(cx - r * 0.3 + k * r * 0.25, cy + r * 0.1 - k * r * 0.22, cx + k * r * 0.2, cy - r * 0.3 + k * r * 0.05, dark, sw=max(1.2, r * 0.06), opacity=0.55)
    elif kind == "bow":
        L.path(f"M {cx - r * 0.4} {cy - r} Q {cx + r * 0.72} {cy} {cx - r * 0.4} {cy + r}", fill=None, stroke=col, sw=max(2.6, r * 0.17))
        L.line(cx - r * 0.4, cy - r, cx - r * 0.4, cy + r, col2, sw=max(1.4, r * 0.07))
        L.line(cx - r * 0.8, cy, cx + r * 0.5, cy, col2, sw=max(2.0, r * 0.12))
        L.poly([(cx + r * 0.5, cy - r * 0.2), (cx + r * 0.98, cy), (cx + r * 0.5, cy + r * 0.2)], fill=col)
    elif kind == "hammer":
        L.rect(cx - r * 0.72, cy - r * 0.62, r * 1.44, r * 0.56, fill=col, rx=3, ry=3)
        L.rect(cx - r * 0.14, cy - r * 0.06, r * 0.28, r * 1.05, fill=col2)
    elif kind == "coin":
        L.circle(cx, cy, r * 0.8, fill=col)
        L.circle(cx, cy, r * 0.58, fill=None, stroke=dark, sw=2.2, opacity=0.6)
        L.poly([(cx, cy - r * 0.45), (cx + r * 0.3, cy), (cx, cy + r * 0.45), (cx - r * 0.3, cy)], fill=col2)
    elif kind == "fist":
        L.rect(cx - r * 0.62, cy - r * 0.5, r * 1.24, r * 1.0, fill=col, rx=r * 0.3, ry=r * 0.3)
        for k in range(3):
            L.line(cx - r * 0.3 + k * r * 0.3, cy - r * 0.42, cx - r * 0.3 + k * r * 0.3, cy + r * 0.05, dark, sw=max(1.6, r * 0.08), opacity=0.6)
    elif kind == "moon":
        crescent(L, cx, cy, r, rot=-40, fill=col)
        star4(L, cx + r * 0.34, cy - r * 0.2, r * 0.28, fill=col2)


def generic_bust(S, P, emblem="sun", emblem_r=25, emblem_y=490, sash=True, sash_side=1, cape=True, gorget=True,
                 pauldron_style="lobed", emblem_bg="#20304e", emblem_bg2="#2e4268", back_collar=False, rivets=True,
                 outline=True, blur=0.4):
    """Standard fantasy armoured bust: cloak, breastplate with emblem, pauldrons, gorget and optional sash."""
    ac, al, ah, ad = P["armor"], P["armor_l"], P["armor_h"], P["armor_d"]
    gold, gold_l, gold_d = P["gold"], P["gold_l"], P["gold_d"]
    cl, cll, cld = P.get("cloth", ac), P.get("cloth_l", al), P.get("cloth_d", ad)
    OL = P.get("ol", "#0e1628")

    if cape and P.get("cape"):
        ccl, ccll, ccld = P["cape"], P["cape_l"], P["cape_d"]
        def back(L):
            L.path("M 164 356 C 116 364 72 402 44 472 C 36 494 30 506 24 524 L 488 524 C 482 506 474 488 466 468 C 438 400 396 362 348 356 Z", fill=ccl)
            L.path("M 164 356 C 116 364 72 402 44 472 L 26 524 L 86 524 C 102 456 138 396 188 366 Z", fill=ccll, opacity=0.86)
            L.path("M 348 356 C 396 362 440 402 468 472 L 488 524 L 426 524 C 410 456 378 398 332 362 Z", fill=ccld, opacity=0.82)
            if P.get("cape_trim"):
                tr = P["cape_trim"]
                L.path("M 44 472 C 36 494 30 506 24 524", fill=None, stroke=tr, sw=4.2, opacity=0.92)
                L.path("M 468 472 C 476 494 482 506 488 524", fill=None, stroke=tr, sw=4.2, opacity=0.92)
                L.path("M 168 358 C 122 368 84 402 58 458", fill=None, stroke=tr, sw=2.6, opacity=0.6)
                L.path("M 344 358 C 390 368 430 402 456 458", fill=None, stroke=tr, sw=2.6, opacity=0.5)
            # high folded collar behind the neck
            L.path("M 172 368 C 172 336 198 320 236 318 L 256 342 L 276 318 C 314 320 340 336 340 368 C 324 388 292 402 256 406 C 220 402 188 388 172 368 Z", fill=ccld)
            L.path("M 182 364 C 194 336 222 326 244 330 L 256 356 L 268 330 C 290 326 318 336 330 364 C 312 380 284 390 256 392 C 228 390 200 380 182 364 Z", fill=ccl)
        S.draw(back, "back_cloak", blur=0.5)
    if back_collar:
        def bc(L):
            L.path("M 140 380 C 138 350 160 330 256 326 C 352 330 374 350 372 380 C 350 400 300 408 256 408 C 212 408 162 400 140 380 Z", fill=ad)
            L.path("M 140 380 C 138 350 160 330 256 326 C 230 344 210 368 198 398 C 174 394 154 388 140 380 Z", fill=ac, opacity=0.9)
            L.path("M 142 374 C 142 348 164 332 256 328", fill=None, stroke=gold, sw=3.2, opacity=0.9)
        S.draw(bc, "back_collar", blur=0.5)

    def torso(L):
        # under-suit
        L.path("M 148 406 C 188 380 226 394 256 410 C 286 394 324 380 364 406 C 412 426 442 468 454 524 L 58 524 C 70 468 100 426 148 406 Z", fill=ad)
        # breastplate
        L.path("M 164 438 C 194 418 226 418 256 434 C 286 418 318 418 348 438 C 378 456 394 490 398 524 L 114 524 C 118 490 134 456 164 438 Z", fill=ac)
        L.path("M 164 438 C 194 418 226 418 256 434 L 256 524 L 114 524 C 118 490 134 456 164 438 Z", fill=al, opacity=0.66)
        L.path("M 304 428 C 332 434 356 454 372 486 L 346 524 L 256 524 L 256 434 C 272 426 288 424 304 428 Z", fill=ad, opacity=0.5)
        L.line(256, 436, 256, 524, ad, sw=3.0, opacity=0.65)
        L.path("M 166 440 C 194 422 224 422 252 436", fill=None, stroke=ah, sw=3.2, opacity=0.9)
        L.path("M 128 516 C 136 486 150 462 174 446", fill=None, stroke=ah, sw=2.2, opacity=0.6)
        # gold trim arcs
        L.path("M 162 456 C 190 445 225 447 249 460", fill=None, stroke=gold, sw=3.4, opacity=0.95)
        L.path("M 350 456 C 322 445 287 447 263 460", fill=None, stroke=gold_d, sw=3.2, opacity=0.9)
        # chest emblem medallion
        L.circle(256, emblem_y, emblem_r, fill=emblem_bg, stroke=gold, sw=3.6)
        L.circle(256, emblem_y, emblem_r - 5.5, fill=emblem_bg2)
        draw_emblem(L, emblem, 256, emblem_y, emblem_r - 8.5, P.get("emblem_col", gold_l), P.get("emblem_col2", gold), dark=OL)
        if sash:
            s = sash_side
            # diagonal sash in cloth colour with gold edges
            if s > 0:
                pts = [(318, 440), (344, 448), (200, 524), (170, 524)]
                trim = [(314, 436), (320, 442), (174, 520), (168, 518)]
            else:
                pts = [(194, 440), (168, 448), (312, 524), (342, 524)]
                trim = [(198, 436), (192, 442), (338, 520), (344, 518)]
            L.poly(pts, fill=cl, opacity=0.95)
            L.polyline(trim, stroke=gold, sw=3.0, opacity=0.9)
            L.poly([(pts[0][0], pts[0][1]), (pts[0][0] + 8, pts[0][1] + 3), (pts[2][0] + 6, pts[2][1]), (pts[2][0], pts[2][1])], fill=cll, opacity=0.75)
            L.circle(282 if s > 0 else 230, 480, 6.0, fill=gold)
            L.circle(280 if s > 0 else 228, 478, 2.4, fill=gold_l, opacity=0.9)
        # collar / gorget
        if gorget:
            L.path("M 194 388 C 218 400 240 412 256 426 C 272 412 294 400 318 388 C 326 400 326 416 318 428 C 296 418 276 422 256 438 C 236 422 216 418 194 428 C 186 416 186 400 194 388 Z", fill=ac)
            L.path("M 194 388 C 218 400 240 412 256 426 L 256 438 C 236 422 216 418 194 428 C 186 416 186 400 194 388 Z", fill=al, opacity=0.9)
            L.path("M 196 424 C 218 414 240 418 256 434 C 272 418 294 414 316 424", fill=None, stroke=gold, sw=3.0, opacity=0.92)

        # ---- pauldrons ----
        if pauldron_style == "lobed":
            # left (lit)
            L.path("M 50 478 C 58 424 98 392 152 388 C 170 388 182 398 184 416 C 152 422 130 446 120 480 C 112 498 82 500 50 478 Z", fill=ac)
            L.path("M 50 478 C 58 424 98 392 152 388 C 164 388 176 394 182 406 C 142 408 104 430 88 472 C 80 484 66 488 50 478 Z", fill=al, opacity=0.94)
            L.path("M 62 476 C 74 440 102 414 142 402", fill=None, stroke=ah, sw=3.2, opacity=0.9)
            L.path("M 76 490 C 90 458 118 434 156 422", fill=None, stroke=gold, sw=4.0, opacity=0.95)
            L.path("M 62 470 C 78 434 108 408 150 396", fill=None, stroke=gold_d, sw=2.8, opacity=0.85)
            L.ellipse(114, 430, 16, 6.2, fill=cl, opacity=0.95, rot=-28)
            L.ellipse(110, 428, 8.5, 2.6, fill=cll, opacity=0.85, rot=-28)
            L.path("M 74 502 C 90 480 122 470 154 472 C 158 488 140 506 112 512 C 94 514 82 510 74 502 Z", fill=ad)
            L.path("M 74 502 C 90 480 122 470 154 472 L 152 482 C 122 480 96 490 82 508 Z", fill=al, opacity=0.6)
            # right (shadow/warm)
            L.path("M 462 478 C 454 424 414 392 360 388 C 342 388 330 398 328 416 C 360 422 382 446 392 480 C 400 498 430 500 462 478 Z", fill=ac)
            L.path("M 462 478 C 454 424 414 392 360 388 C 348 388 336 394 330 406 C 370 408 408 430 424 472 C 432 484 446 488 462 478 Z", fill=ad, opacity=0.82)
            L.path("M 444 466 C 432 436 404 414 364 402", fill=None, stroke=al, sw=3.0, opacity=0.65)
            L.path("M 446 490 C 432 458 404 434 366 422", fill=None, stroke=gold_d, sw=4.0, opacity=0.92)
            L.path("M 454 472 C 440 436 412 410 370 396", fill=None, stroke=gold, sw=2.6, opacity=0.8)
            L.ellipse(398, 430, 16, 6.2, fill=cl, opacity=0.95, rot=28)
            L.ellipse(402, 428, 8.5, 2.6, fill=cll, opacity=0.8, rot=28)
            L.path("M 440 502 C 424 480 392 470 360 472 C 356 488 374 506 402 512 C 420 514 432 510 440 502 Z", fill=ad)
            L.path("M 440 502 C 424 480 392 470 360 472 L 362 482 C 392 480 418 490 432 508 Z", fill=al, opacity=0.45)
        else:
            # rounded layered pauldrons
            for s in (-1, 1):
                cx = 256 + s * 148
                cy = 430
                L.ellipse(cx, cy, 70, 44, fill=ac, rot=s * 14)
                L.ellipse(cx - s * 8, cy - 10, 56, 28, fill=al if s < 0 else ad, opacity=0.75, rot=s * 14)
                L.path(f"M {cx - s * 56:.1f} {cy + 16:.1f} Q {cx:.1f} {cy + 40:.1f} {cx + s * 56:.1f} {cy + 10:.1f}", fill=None, stroke=gold, sw=4.0, opacity=0.95)
                L.path(f"M {cx - 30:.1f} {cy - 30:.1f} Q {cx:.1f} {cy - 40:.1f} {cx + 30:.1f} {cy - 28:.1f}", fill=None, stroke=ah, sw=3.0, opacity=0.7)
        if rivets:
            for (rx, ry) in [(104, 430), (150, 404), (398, 404), (444, 432), (146, 482), (372, 482)]:
                L.circle(rx, ry, 4.2, fill=gold)
                L.circle(rx - 1.2, ry - 1.2, 1.8, fill=gold_l, opacity=0.9)
        if outline:
            L.path("M 50 478 C 58 424 98 392 152 388 C 170 388 182 398 184 416", fill=None, stroke=OL, sw=2.6, opacity=0.65)
            L.path("M 462 478 C 454 424 414 392 360 388 C 342 388 330 398 328 416", fill=None, stroke=OL, sw=2.6, opacity=0.7)
            L.path("M 74 502 C 90 480 122 470 154 472 C 158 488 140 506 112 512 C 94 514 82 510 74 502 Z", fill=None, stroke=OL, sw=2.2, opacity=0.5)
            L.path("M 440 502 C 424 480 392 470 360 472 C 356 488 374 506 402 512 C 420 514 432 510 440 502 Z", fill=None, stroke=OL, sw=2.2, opacity=0.55)
    S.draw(torso, "bust", blur=blur)


def plain_neck(S, skin, skin_sh, skin_dp, width=34, top=290, bottom=404, shadow=True):
    hw = width / 2.0
    def body(L):
        L.path(f"M {CX - hw} {top} L {CX - hw} {bottom - 50} C {CX - hw + 4} {bottom - 18} {CX - 10} {bottom - 6} {CX} {bottom - 2} "
               f"C {CX + 10} {bottom - 6} {CX + hw - 4} {bottom - 18} {CX + hw} {bottom - 50} L {CX + hw} {top} Z", fill=skin)
        if shadow:
            L.path(f"M {CX - hw} {top} L {CX - hw} {top + 40} C {CX - hw + 8} {top + 60} {CX - 10} {top + 66} {CX} {top + 66} "
                   f"C {CX + 10} {top + 66} {CX + hw - 8} {top + 60} {CX + hw} {top + 40} L {CX + hw} {top} Z", fill=skin_sh, opacity=0.9)
            L.path(f"M {CX - 16} {top + 62} C {CX - 10} {top + 82} {CX - 6} {bottom - 18} {CX} {bottom - 4} L {CX} {top + 64} Z", fill=skin_dp, opacity=0.32)
    S.draw(body, "neck", blur=0.4)


def simple_hair(S, hair_b, hair_l, hair_h, hair_d, style="short", part="left", seed=1, label="hair"):
    """Common non-armoured hair shapes for heads without helmets. style: short / wavy / bob."""
    def body(L):
        if style in ("short", "wavy"):
            L.path("M 180 236 C 162 194 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 194 334 236 C 326 212 314 188 294 170 C 278 158 266 152 256 148 C 242 154 226 164 212 176 C 196 192 184 214 180 236 Z", fill=hair_b)
            if style == "wavy":
                # wavy side locks to the jaw
                L.path("M 186 162 C 168 192 160 232 168 274 C 176 284 184 278 184 264 C 180 240 184 214 200 190 Z", fill=hair_b)
                L.path("M 326 162 C 344 192 352 232 344 274 C 336 284 328 278 328 264 C 332 240 328 214 312 190 Z", fill=hair_b)
                L.path("M 172 200 C 162 224 162 248 168 266", fill=None, stroke=hair_l, sw=3.0, opacity=0.85)
                L.path("M 340 200 C 350 224 350 248 344 266", fill=None, stroke=hair_l, sw=2.8, opacity=0.75)
            # swept fringe
            L.path("M 206 148 C 232 134 266 134 294 148 C 316 160 328 180 332 204 C 322 184 306 168 284 160 C 260 152 232 154 210 166 C 202 176 196 190 194 206 C 190 186 196 162 206 148 Z", fill=hair_b)
            L.path("M 214 152 C 230 170 250 186 274 196 C 262 180 258 164 262 150 C 246 144 228 146 214 152 Z", fill=hair_b)
            L.path("M 270 148 C 278 166 292 184 310 196 C 304 178 306 162 316 152 C 302 146 286 144 270 148 Z", fill=hair_b)
            if part == "right":
                L.path("M 306 152 C 330 170 342 204 336 250 C 330 232 322 212 306 190 Z", fill=hair_b)
                L.path("M 206 152 C 182 170 170 204 176 250 C 182 232 190 212 206 190 Z", fill=hair_b)
            else:
                L.path("M 190 158 C 172 190 166 232 176 276 C 182 248 188 218 202 192 Z", fill=hair_b)
                L.path("M 322 158 C 340 190 346 232 336 276 C 330 248 324 218 310 192 Z", fill=hair_b)
        L.path("M 180 236 C 162 194 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 194 334 236", fill=None, stroke=hair_d, sw=2.6, opacity=0.65)
    S.draw(body, label, blur=0.3)


# ============================================================================
# 4. ALDRIC - paladin hero, golden hair, winged circlet, white/blue cloak, sun crest
# ============================================================================
def portrait_aldric():
    S = Scene("portrait_aldric", W, H)
    portrait_bg(S, accent="#f0c860", seed=1401, mid="#141d38", glow="#2e4268", glow_y=205)
    hair_b, hair_l, hair_h, hair_d = "#cf9f42", "#efd074", "#fff0b4", "#7e5a20"
    skin, skin_sh, skin_dp, skin_hi = "#f4cba6", "#d49a7a", "#a86a58", "#ffe8cc"
    steel, steel_l, steel_h, steel_d = "#b2c0d4", "#e2ecf8", "#ffffff", "#64748e"
    gold, gold_l, gold_d = "#d8a848", "#f8dc88", "#8a6424"
    blue, blue_l, blue_d = "#2c58a4", "#5488d0", "#142c5c"
    lash = "#3a2414"
    P = dict(armor=steel, armor_l=steel_l, armor_h=steel_h, armor_d=steel_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=blue, cloth_l=blue_l, cloth_d=blue_d, cape=blue, cape_l=blue_l, cape_d=blue_d, cape_trim="#e8eef8",
             emblem_col=gold_l, emblem_col2=gold, emblem_bg="#1c3568", emblem_bg2="#284a8c")
    generic_bust(S, P, emblem="sun", sash_side=-1)

    # white mantle over shoulders with blue trim
    def mantle(L):
        L.path("M 96 420 C 132 388 184 372 226 390 C 196 398 166 416 142 444 C 126 434 110 426 96 420 Z", fill="#e8eef8")
        L.path("M 96 420 C 132 388 184 372 226 390 C 210 394 184 400 156 414 C 132 408 112 414 96 420 Z", fill="#ffffff", opacity=0.9)
        L.path("M 416 420 C 380 388 328 372 286 390 C 316 398 346 416 370 444 C 386 434 402 426 416 420 Z", fill="#d0dcf0")
        L.path("M 100 422 C 136 394 178 380 214 390", fill=None, stroke=gold, sw=3.0, opacity=0.9)
        L.path("M 412 422 C 376 394 334 380 298 390", fill=None, stroke=gold_d, sw=2.8, opacity=0.85)
    S.draw(mantle, "mantle", blur=0.4)

    plain_neck(S, skin, skin_sh, skin_dp)
    # blue-white scarf at neck
    def scarf(L):
        L.path("M 194 350 C 212 378 236 390 256 394 C 276 390 300 378 318 350 C 332 366 330 396 304 416 C 286 430 268 438 256 444 C 244 438 226 430 208 416 C 182 396 180 366 194 350 Z", fill="#e8eef8")
        L.path("M 194 350 C 212 378 236 390 256 394 C 276 390 300 378 318 350 C 326 360 328 374 322 386 C 300 400 278 406 256 410 C 234 406 212 400 190 386 C 184 374 186 360 194 350 Z", fill="#ffffff")
        L.path("M 198 354 C 216 380 238 392 256 396 C 274 392 296 380 314 354", fill=None, stroke=gold, sw=3.0, opacity=0.95)
        L.circle(256, 414, 12, fill=gold_d)
        L.circle(256, 414, 10, fill=gold)
        draw_emblem(L, "sun", 256, 414, 8.5, "#2c58a4", "#e8f0fc", dark="#142c5c")
    S.draw(scarf, "scarf", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=108, jaw=1.02, chin=324, temple=68, cheek=65, jaw_w=43,
              blush="#ee9884", blush_op=0.26, eye_y=222, eye_d=33, side_shade=0.66)
    face_features(S, {"eye_y": 222, "eye_d": 33, "ew": 25, "eh": 13.4, "tilt": 1.8, "sharp": 1.0,
                      "iris": ("#3a78c8", "#a8dcff", "#16386e"), "pupil": "#0e2044", "lash": lash, "white": "#faf6f0",
                      "brow_color": hair_d, "brow_style": "straight", "brow_thick": 4.6, "brow_slope": -1.0, "brow_lift": -0.5, "brow_len": 35,
                      "nose_style": "soft", "nose_y": 254, "nose_len": 10, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "confident", "mouth_y": 285, "mouth_w": 13, "mouth_dark": "#7a4238", "mouth_shadow": skin_sh, "mouth_lw": 2.8})

    # wavy golden hair
    def hair(L):
        L.path("M 176 238 C 158 194 166 132 198 104 C 218 86 242 82 256 86 C 276 80 300 88 316 108 C 346 140 354 196 338 238 C 328 212 316 190 296 172 C 280 160 266 154 256 150 C 240 156 222 166 208 180 C 192 198 182 216 176 238 Z", fill=hair_b)
        # center-parted wavy bangs
        L.path("M 242 138 C 226 146 208 164 196 188 C 184 210 176 240 178 282 C 190 262 198 234 212 212 C 224 192 240 170 256 154 Z", fill=hair_b)
        L.path("M 270 138 C 286 146 304 164 316 188 C 328 210 336 240 334 282 C 322 262 314 234 300 212 C 288 192 272 170 256 154 Z", fill=hair_b)
        L.path("M 224 128 C 204 142 184 168 170 200 C 160 224 156 252 160 282 C 170 250 184 220 204 194 C 218 176 236 158 252 148 Z", fill=hair_b)
        L.path("M 288 128 C 308 142 328 168 342 200 C 352 224 356 252 352 282 C 342 250 328 220 308 194 C 294 176 276 158 260 148 Z", fill=hair_b)
        # inner fringe locks
        L.path("M 256 150 C 240 158 226 172 218 192 C 230 180 244 168 256 160 C 268 168 282 180 294 192 C 286 172 272 158 256 150 Z", fill=hair_b)
        # strand lines
        L.path("M 256 96 C 252 112 252 130 256 148", fill=None, stroke=hair_d, sw=2.6, opacity=0.5)
        L.path("M 214 124 C 194 148 178 182 170 226", fill=None, stroke=hair_d, sw=2.4, opacity=0.45)
        L.path("M 298 124 C 318 148 334 182 342 226", fill=None, stroke=hair_d, sw=2.4, opacity=0.45)
    S.draw(hair, "hair", blur=0.3)
    hair_shine(S, [("M 190 140 C 210 112 236 100 254 98", hair_h, 7.6, 0.9), ("M 188 176 C 176 204 170 234 170 262", hair_l, 4.0, 0.85),
                   ("M 268 98 C 292 102 316 120 330 148", hair_h, 7.0, 0.82), ("M 326 176 C 338 204 344 234 344 262", hair_l, 4.0, 0.8),
                   ("M 214 168 C 200 192 190 222 186 252", hair_l, 3.4, 0.8), ("M 298 168 C 312 192 322 222 326 252", hair_l, 3.2, 0.8)])

    # winged silver-gold circlet
    def circlet(L):
        band = "M 190 176 C 206 158 232 150 256 150 C 280 150 306 158 322 176"
        L.path(band, fill=None, stroke="#5e4a24", sw=9.0)
        L.path(band, fill=None, stroke=gold_l, sw=5.6)
        L.path("M 192 172 C 208 156 232 148 256 148", fill=None, stroke="#ffffff", sw=2.0, opacity=0.9)
        # center gem setting
        L.poly([(256, 142), (268, 158), (256, 178), (244, 158)], fill=gold, stroke="#4a3618", sw=2.2)
        L.poly([(256, 146), (263, 158), (256, 172), (249, 158)], fill="#3a78d0")
        L.poly([(256, 146), (261, 158), (256, 172)], fill="#a8dcff", opacity=0.9)
        L.circle(253, 154, 2.2, fill="#ffffff", opacity=0.95)
        # wings at temples
        for s in (-1, 1):
            bx, by = 256 + s * 44, 166
            for k in range(3):
                tx = bx + s * (26 + k * 8)
                ty = by - 26 + k * 10
                L.path(f"M {bx:.1f} {by + k * 3:.1f} Q {bx + s * 18:.1f} {by - 10 + k * 5:.1f} {tx:.1f} {ty:.1f} "
                       f"Q {bx + s * 14:.1f} {by - 2 + k * 7:.1f} {bx:.1f} {by + 9 + k * 3:.1f} Z", fill="#eef4fc" if k % 2 == 0 else gold_l, stroke="#4a3618", sw=1.8)
            L.circle(bx, by + 2, 3.2, fill="#3a78d0")
    S.draw(circlet, "circlet", blur=0.25)
    S.glow(256, 160, 44, 34, "#ffe08a", inner=0.5, power=2.0, opacity=0.55)

    # shield rim (left) with sun crest + sword blade behind right shoulder
    def armaments(L):
        # shield at screen-left
        L.path("M 30 458 C 44 420 82 402 118 412 C 140 446 140 492 116 524 L 40 524 C 26 502 24 480 30 458 Z", fill=blue, stroke="#0e1628", sw=2.6)
        L.path("M 30 458 C 44 420 82 402 118 412 C 104 420 70 424 50 452 C 40 468 34 496 40 524 L 34 524 C 24 502 24 480 30 458 Z", fill=blue_l, opacity=0.85)
        L.path("M 38 464 C 52 430 82 416 112 420", fill=None, stroke=gold_l, sw=4.0, opacity=0.95)
        draw_emblem(L, "sun", 76, 470, 24, gold_l, gold, dark="#142c5c")
        # sword blade rising behind right shoulder
        L.poly([(424, 460), (452, 452), (486, 200), (470, 178), (448, 206)], fill="#dbe6f4", stroke="#0e1628", sw=2.4)
        L.poly([(428, 456), (442, 452), (472, 200), (464, 190)], fill="#ffffff", opacity=0.85)
        L.poly([(452, 452), (486, 200), (470, 178), (462, 208)], fill="#8ea2bc", opacity=0.8)
        L.path("M 414 452 L 466 440 L 470 456 L 418 468 Z", fill=gold, stroke="#4a3618", sw=2.4)
        L.path("M 414 452 L 466 440 L 467 445 L 415 457 Z", fill=gold_l, opacity=0.9)
    S.draw(armaments, "armaments", blur=0.35)

    rims(S, [([(190, 118), (166, 152), (150, 204), (142, 258)], "#ffe0a0", 4.4, 0.85),
             ([(52, 470), (64, 434), (98, 402), (142, 390)], "#fff2cc", 3.6, 0.9),
             ([(338, 160), (350, 212), (356, 270)], "#ffd27a", 3.2, 0.6),
             ([(416, 448), (444, 320), (466, 208)], "#fff2d0", 3.0, 0.75)])
    sparkles(S, [(112, 112, 6, 0.9), (404, 108, 5, 0.85), (446, 322, 4, 0.75), (62, 300, 4, 0.75), (362, 70, 4, 0.75)],
             color="#fff2cc", glow_color="#ffd27a", dots=28, dot_colors=["#fff2cc", "#ffe0a0", "#ffffff"], seed=1413,
             avoid=lambda x, y: 175 < x < 340 and 120 < y < 400)
    S.glow(80, 280, 190, 250, "#ffc860", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_aldric", accent="#f0c860", vg=0.6, seed=1411)


# ============================================================================
# 5. CAVALIER - young outrider, plumed open helmet, blue sash, lance
# ============================================================================
def portrait_cavalier():
    S = Scene("portrait_cavalier", W, H)
    portrait_bg(S, accent="#7fbcff", seed=1501, mid="#121c34", glow="#2a4266", glow_y=205)
    hair_b, hair_l, hair_d = "#6a4528", "#9a6c44", "#3a2414"
    skin, skin_sh, skin_dp, skin_hi = "#f2c49e", "#d09472", "#a46652", "#ffe4c6"
    steel, steel_l, steel_h, steel_d = "#aebcd0", "#dee9f6", "#f8fbff", "#62728c"
    blue, blue_l, blue_d = "#2f5aa4", "#5a8ad4", "#173766"
    plume, plume_l, plume_d = "#3e7ed0", "#8fc0f8", "#1a4688"
    gold, gold_l, gold_d = "#d8b050", "#f6dc8a", "#8a6828"
    lash = "#2a1a12"
    P = dict(armor=steel, armor_l=steel_l, armor_h=steel_h, armor_d=steel_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=blue, cloth_l=blue_l, cloth_d=blue_d, cape=blue, cape_l=blue_l, cape_d=blue_d, cape_trim="#dce8f8",
             emblem_col="#eef6ff", emblem_col2=gold, emblem_bg="#24488a", emblem_bg2="#3364b0")
    generic_bust(S, P, emblem="wing", sash_side=1)

    plain_neck(S, skin, skin_sh, skin_dp, width=32)
    # blue neck scarf
    def scarf(L):
        L.path("M 196 352 C 212 378 236 390 256 394 C 276 390 300 378 316 352 C 330 366 328 394 304 414 C 286 428 268 436 256 442 C 244 436 226 428 208 414 C 184 394 182 366 196 352 Z", fill=blue)
        L.path("M 196 352 C 212 378 236 390 256 394 C 276 390 300 378 316 352 C 324 362 326 374 320 386 C 298 400 276 406 256 410 C 236 406 214 400 192 386 C 186 374 188 362 196 352 Z", fill=blue_l)
        L.path("M 200 356 C 216 380 238 392 256 396 C 274 392 296 380 312 356", fill=None, stroke="#e8f0fc", sw=3.0, opacity=0.9)
        L.circle(256, 414, 11, fill=gold)
        L.circle(256, 414, 7.5, fill="#2f5aa4")
    S.draw(scarf, "scarf", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=110, jaw=1.0, chin=322, temple=67, cheek=64, jaw_w=42,
              blush="#ee9484", blush_op=0.3, eye_y=224, eye_d=33, side_shade=0.64)
    face_features(S, {"eye_y": 224, "eye_d": 33, "ew": 25, "eh": 13.6, "tilt": 2.2, "sharp": 0.8,
                      "iris": ("#4a9ae0", "#b8ecff", "#1c4e8e"), "pupil": "#102a50", "lash": lash, "white": "#fbf7f2",
                      "brow_color": hair_d, "brow_style": "arch", "brow_thick": 4.4, "brow_slope": -1.4, "brow_lift": 0.5, "brow_len": 34,
                      "nose_style": "soft", "nose_y": 254, "nose_len": 9, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "smile", "mouth_y": 285, "mouth_w": 14, "mouth_dark": "#7a4038", "mouth_shadow": skin_sh, "mouth_lw": 2.8})

    # brown hair fringe under helmet
    def hair_fringe(L):
        L.path("M 196 168 C 206 150 230 142 256 142 C 282 142 304 150 314 168 C 304 168 294 172 286 180 C 280 170 270 164 258 162 C 250 172 238 180 224 182 C 220 172 212 168 204 172 Z", fill=hair_b)
        L.path("M 212 162 C 232 150 262 146 288 154", fill=None, stroke=hair_l, sw=5.0, opacity=0.85)
        L.poly([(204, 170), (216, 176), (222, 190), (210, 184)], fill=hair_b)
        L.poly([(308, 170), (296, 176), (290, 190), (302, 184)], fill=hair_b)
    S.draw(hair_fringe, "hair_fringe", blur=0.3)

    # steel open-face helmet with cheek guards, brow ridge & blue horsehair plume
    def helmet(L):
        # plume sweeping up and to the right (drawn first, behind the dome)
        L.path("M 250 92 C 268 62 310 46 356 58 C 388 66 410 88 424 116 C 396 96 364 86 332 90 C 356 100 372 118 382 142 C 352 118 318 102 284 100 C 270 100 258 98 250 92 Z", fill=plume)
        L.path("M 258 86 C 278 62 314 50 352 58 C 384 66 404 84 418 106 C 388 84 352 72 316 76 C 296 78 276 82 258 86 Z", fill=plume_l, opacity=0.9)
        for (d, col, sw, op) in [("M 262 82 C 292 62 336 56 376 74", plume_l, 3.2, 0.8), ("M 282 94 C 316 86 350 92 380 114", plume_d, 3.0, 0.7),
                                 ("M 300 92 C 330 92 358 102 378 126", plume_l, 2.2, 0.65), ("M 340 62 C 372 64 402 82 422 108", plume_d, 2.6, 0.6)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # helmet dome
        L.path("M 172 196 C 166 140 204 100 256 100 C 308 100 346 140 340 196 C 336 176 326 162 312 156 C 290 148 222 148 200 156 C 186 162 176 176 172 196 Z", fill=steel)
        L.path("M 172 196 C 166 140 204 100 256 100 C 232 108 204 130 190 164 C 182 178 176 188 172 196 Z", fill=steel_l, opacity=0.95)
        L.path("M 256 100 C 286 100 314 116 328 142 C 310 126 288 116 256 112 Z", fill=steel_h, opacity=0.75)
        L.path("M 340 196 C 346 140 308 100 256 100 C 280 108 300 126 312 152 Z", fill=steel_d, opacity=0.6)
        # brow band & ridge
        L.path("M 174 186 C 196 168 226 160 256 160 C 286 160 316 168 338 186", fill=None, stroke=gold, sw=5.0, opacity=0.95)
        L.path("M 176 183 C 198 165 226 157 256 157", fill=None, stroke=gold_l, sw=2.0, opacity=0.9)
        # cheek guards
        L.path("M 174 190 C 166 218 166 252 178 280 L 198 272 C 186 246 184 216 188 192 Z", fill=steel)
        L.path("M 174 190 C 166 218 166 252 178 280 L 186 277 C 176 250 174 218 182 192 Z", fill=steel_l, opacity=0.85)
        L.path("M 338 190 C 346 218 346 252 334 280 L 314 272 C 326 246 328 216 324 192 Z", fill=steel)
        L.path("M 338 190 C 346 218 346 252 334 280 L 326 277 C 336 250 338 218 330 192 Z", fill=steel_d, opacity=0.7)
        L.circle(182, 232, 4.0, fill=gold)
        L.circle(330, 232, 4.0, fill=gold)
        # crest holder on top
        L.path("M 240 102 C 246 92 266 92 272 102 Z", fill=gold)
        L.circle(256, 96, 5.0, fill=gold_l)
        # steel reflection stroke
        L.path("M 196 152 C 214 128 236 114 260 110", fill=None, stroke="#ffffff", sw=3.4, opacity=0.85)
    S.draw(helmet, "helmet", blur=0.3)

    # lance diagonal behind the right shoulder
    def lance(L):
        L.line(500, 520, 420, 140, "#0e1628", sw=12.0)
        L.line(500, 520, 420, 140, "#6e4a2e", sw=7.4)
        L.line(497, 520, 417, 140, "#a87a4c", sw=2.0, opacity=0.85)
        # steel spearhead
        L.poly([(408, 150), (432, 132), (440, 70), (416, 92)], fill=steel_l, stroke="#0e1628", sw=2.4)
        L.poly([(412, 142), (424, 132), (432, 80), (422, 92)], fill="#ffffff", opacity=0.9)
        L.poly([(408, 150), (416, 92), (440, 70), (436, 100)], fill=steel_d, opacity=0.6)
        # blue pennant
        L.path("M 423 142 C 444 142 462 152 478 144 L 468 158 L 480 170 C 460 170 442 160 426 156 Z", fill=plume, stroke="#0e1628", sw=2.2)
        L.path("M 425 145 C 442 146 458 152 470 148 L 464 156 C 450 156 438 152 426 150 Z", fill=plume_l, opacity=0.85)
        L.circle(423, 146, 6.0, fill=gold)
    S.draw(lance, "lance", blur=0.35)

    rims(S, [([(176, 150), (166, 186), (166, 222)], "#cfe6ff", 4.0, 0.85),
             ([(52, 478), (60, 426), (100, 394), (152, 390)], "#dff0ff", 3.6, 0.85),
             ([(252, 94), (286, 62), (330, 50), (368, 60)], "#bfe0ff", 4.0, 0.75),
             ([(338, 162), (350, 212), (354, 262)], "#9fc8f4", 3.0, 0.55)])
    sparkles(S, [(100, 108, 6, 0.9), (398, 62, 5, 0.85), (66, 312, 4, 0.75), (416, 300, 4, 0.75), (352, 44, 3.6, 0.75)],
             color="#eaf6ff", glow_color="#8fc4ff", dots=26, dot_colors=["#ffffff", "#cfe8ff", "#9fc8ff"], seed=1513,
             avoid=lambda x, y: 170 < x < 345 and 110 < y < 400)
    S.glow(90, 270, 200, 250, "#6fb0f0", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_cavalier", accent="#7fbcff", vg=0.6, seed=1511)


# ============================================================================
# 6. CEDRIC - vanguard with Oathkeeper blade, charcoal hair, grey-green cloak
# ============================================================================
def portrait_cedric():
    S = Scene("portrait_cedric", W, H)
    portrait_bg(S, accent="#e0b050", seed=1601, mid="#141a30", glow="#26304a", glow_y=205)
    hair_b, hair_l, hair_d, hair_g = "#2f3550", "#525c84", "#141828", "#9aa4bc"
    skin, skin_sh, skin_dp, skin_hi = "#d8a078", "#aa7354", "#7c4e3c", "#f6c8a0"
    steel, steel_l, steel_h, steel_d = "#7e8ca0", "#bcc8d8", "#e8f0f8", "#434f64"
    gold, gold_l, gold_d = "#d8a848", "#f8dc88", "#8a6424"
    navy, navy_l, navy_d = "#243a66", "#3e5c94", "#12203e"
    green, green_l, green_d = "#44584a", "#6a8468", "#24322a"
    lash = "#1a1410"
    P = dict(armor=steel, armor_l=steel_l, armor_h=steel_h, armor_d=steel_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=navy, cloth_l=navy_l, cloth_d=navy_d, cape=green, cape_l=green_l, cape_d=green_d, cape_trim="#c8b070",
             emblem_col="#ffe0a0", emblem_col2=gold, emblem_bg="#1c2c4c", emblem_bg2="#2a4066")
    generic_bust(S, P, emblem="star", sash_side=1)

    plain_neck(S, skin, skin_sh, skin_dp, width=34)
    # high collar in grey-green with gold clasp
    def collar(L):
        L.path("M 186 360 C 190 336 214 322 256 320 C 298 322 322 336 326 360 C 318 390 292 408 256 414 C 220 408 194 390 186 360 Z", fill=green)
        L.path("M 186 360 C 190 336 214 322 256 320 C 232 334 212 356 202 390 C 192 382 186 372 186 360 Z", fill=green_l, opacity=0.85)
        L.path("M 190 360 C 196 340 216 326 256 324 C 296 326 316 340 322 360", fill=None, stroke="#c8b070", sw=3.2, opacity=0.9)
    S.draw(collar, "collar", blur=0.45)
    def scarf(L):
        L.path("M 204 360 C 220 382 240 392 256 396 C 272 392 292 382 308 360 C 318 372 318 394 298 410 C 282 422 268 430 256 436 C 244 430 230 422 214 410 C 194 394 194 372 204 360 Z", fill=navy)
        L.path("M 204 360 C 220 382 240 392 256 396 C 272 392 292 382 308 360 C 314 368 316 380 310 390 C 292 402 274 408 256 412 C 238 408 220 402 202 390 C 196 380 198 368 204 360 Z", fill=navy_l)
        L.path("M 208 364 C 222 384 242 394 256 398 C 270 394 290 384 304 364", fill=None, stroke=gold, sw=3.0, opacity=0.95)
        L.circle(256, 414, 11, fill=gold)
        draw_emblem(L, "star", 256, 414, 7.5, navy_d, navy_l, dark=navy_d)
    S.draw(scarf, "scarf", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=108, jaw=1.05, chin=327, temple=69, cheek=66, jaw_w=45,
              blush="#c07858", blush_op=0.22, eye_y=222, eye_d=34, side_shade=0.75)
    def extras(L):
        stubble(L, color="#3a3038", opacity=0.34, seed=1602, amount=22)
        # scar across the right cheek (screen-left) + gold ear cuff hint
        L.line(200, 246, 216, 272, "#a05a48", sw=2.4, opacity=0.85)
        L.line(204, 246, 220, 271, "#e8b090", sw=1.2, opacity=0.5)
        L.ellipse(306, 248, 22, 40, fill="#ffcf80", opacity=0.12, rot=-12)
    S.draw(extras, "extras", blur=0.25)
    face_features(S, {"eye_y": 222, "eye_d": 34, "ew": 25, "eh": 12.4, "tilt": 1.8, "sharp": 1.6,
                      "iris": ("#d89a34", "#ffe4a0", "#6e4214"), "pupil": "#241408", "lash": lash, "white": "#f8f2ea",
                      "brow_color": hair_d, "brow_style": "straight", "brow_thick": 5.2, "brow_slope": -1.6, "brow_lift": -1.5, "brow_len": 37,
                      "nose_style": "soft", "nose_y": 255, "nose_len": 12, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "confident", "mouth_y": 287, "mouth_w": 12.5, "mouth_dark": "#6a3c30", "mouth_shadow": skin_sh, "mouth_lw": 2.9})

    # charcoal hair: swept back, short sides, top knot/tail
    def hair(L):
        L.path("M 180 236 C 164 194 172 136 202 108 C 222 90 244 86 256 90 C 276 84 300 92 316 112 C 342 144 350 196 334 236 C 328 210 316 186 298 170 C 280 156 266 150 256 148 C 240 152 220 164 204 182 C 190 198 184 218 180 236 Z", fill=hair_b)
        # swept back locks (slicked from forehead up/back)
        L.path("M 196 172 C 214 146 242 128 268 124 C 292 122 316 132 330 156 C 336 172 336 194 330 216 C 322 190 310 170 290 158 C 266 144 232 152 208 176 Z", fill=hair_b)
        L.path("M 206 154 C 228 132 258 120 288 124 C 268 130 242 142 222 162 Z", fill=hair_l, opacity=0.9)
        L.path("M 240 108 C 262 98 290 102 312 118", fill=None, stroke=hair_l, sw=5.0, opacity=0.85)
        L.path("M 180 236 C 164 194 172 136 202 108 C 222 90 244 86 256 90 C 276 84 300 92 316 112 C 342 144 350 196 334 236", fill=None, stroke=hair_d, sw=2.6, opacity=0.7)
        # grey streak at the right temple
        L.path("M 322 160 C 334 176 342 202 340 236 C 334 208 326 184 314 166 Z", fill=hair_g, opacity=0.85)
        # short topknot at the crown
        L.path("M 250 90 C 252 68 270 58 290 64 C 276 68 268 80 270 94 C 264 90 258 88 250 90 Z", fill=hair_b, stroke=hair_d, sw=2.2)
        L.path("M 262 72 C 272 66 282 64 290 66", fill=None, stroke=hair_l, sw=2.6, opacity=0.85)
        L.circle(264, 88, 5.0, fill=gold)
    S.draw(hair, "hair", blur=0.3)

    # Oathkeeper greatsword upright at screen-right with soft gold glow
    def oathkeeper(L):
        bcx = 448
        # blade: wide, tapering to tip at top
        L.poly([(bcx - 24, 440), (bcx + 24, 440), (bcx + 19, 250), (bcx, 118), (bcx - 19, 250)], fill="#c8d4e4", stroke="#0e1628", sw=2.8)
        L.poly([(bcx - 20, 436), (bcx - 2, 436), (bcx - 1, 132), (bcx - 15, 250)], fill="#f4f8fd", opacity=0.95)
        L.poly([(bcx + 4, 436), (bcx + 20, 436), (bcx + 15, 250), (bcx, 132)], fill="#7c8ca6", opacity=0.8)
        L.line(bcx, 140, bcx, 436, "#fff2c8", sw=3.0, opacity=0.9)
        # golden glowing fuller runes
        for k in range(4):
            yy = 250 + k * 42
            L.poly([(bcx, yy - 12), (bcx + 6, yy), (bcx, yy + 12), (bcx - 6, yy)], fill="#ffd070", opacity=0.9)
        # crossguard (gold, swept wings)
        L.path(f"M {bcx - 58} 446 C {bcx - 42} 428 {bcx - 24} 430 {bcx} 438 C {bcx + 24} 430 {bcx + 42} 428 {bcx + 58} 446 "
               f"C {bcx + 42} 448 {bcx + 24} 452 {bcx} 460 C {bcx - 24} 452 {bcx - 42} 448 {bcx - 58} 446 Z", fill=gold, stroke="#4a3618", sw=2.6)
        L.path(f"M {bcx - 46} 444 C {bcx - 28} 434 {bcx - 12} 436 {bcx} 442", fill=None, stroke=gold_l, sw=2.4, opacity=0.9)
        L.circle(bcx, 446, 9, fill=gold_l, stroke="#4a3618", sw=2.2)
        L.circle(bcx, 446, 4.6, fill="#3e78c8")
        # grip & pommel
        L.rect(bcx - 8, 458, 16, 52, fill="#3a2c24", stroke="#0e1628", sw=2.2)
        for k in range(4):
            L.line(bcx - 8, 466 + k * 11, bcx + 8, 462 + k * 11, gold, sw=2.2, opacity=0.85)
        L.circle(bcx, 518, 11, fill=gold, stroke="#4a3618", sw=2.4)
        L.circle(bcx, 518, 5.2, fill="#3e78c8")
    S.draw(oathkeeper, "oathkeeper", blur=0.3)
    S.glow(448, 420, 64, 170, "#ffc860", inner=0.55, power=2.0, opacity=0.5, mode="screen")
    S.glow(448, 300, 34, 80, "#ffe0a0", inner=0.6, power=2.0, opacity=0.4, mode="screen")

    rims(S, [([(190, 118), (166, 152), (150, 204), (144, 258)], "#ffd890", 3.8, 0.75),
             ([(50, 478), (58, 424), (98, 392), (152, 390)], "#ffcf88", 3.2, 0.7),
             ([(424, 430), (426, 300), (438, 170)], "#ffe8b0", 3.4, 0.85),
             ([(468, 432), (464, 300), (454, 190)], "#ffd27a", 2.8, 0.7)])
    sparkles(S, [(106, 120, 5.5, 0.85), (396, 120, 5, 0.85), (60, 310, 4, 0.7), (486, 300, 4, 0.75), (384, 62, 4, 0.7)],
             color="#ffe8b0", glow_color="#ffc860", dots=26, dot_colors=["#ffe8b0", "#ffd27a", "#ffffff"], seed=1613,
             avoid=lambda x, y: 175 < x < 345 and 120 < y < 400)
    S.glow(440, 380, 170, 210, "#ffb450", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_cedric", accent="#e0b050", vg=0.62, seed=1611)


# ============================================================================
# 7. GARRISON CAPTAIN - Captain Halen, stern officer, crimson cape, lion crest
# ============================================================================
def portrait_garrison_captain():
    S = Scene("portrait_garrison_captain", W, H)
    portrait_bg(S, accent="#f0a050", seed=1701, mid="#161a30", glow="#2e3a5c", glow_y=205)
    hair_b, hair_l, hair_d, hair_g = "#6a5e54", "#928476", "#3a322c", "#b8b4b0"
    skin, skin_sh, skin_dp, skin_hi = "#eab48e", "#c08868", "#96604e", "#ffdcba"
    steel, steel_l, steel_h, steel_d = "#98a6ba", "#d4e0ee", "#f6f9fd", "#56637e"
    gold, gold_l, gold_d = "#d8a848", "#f8dc88", "#8a6424"
    crim, crim_l, crim_d = "#a02830", "#d44c48", "#5c141c"
    lash = "#2a1c14"
    P = dict(armor=steel, armor_l=steel_l, armor_h=steel_h, armor_d=steel_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=crim, cloth_l=crim_l, cloth_d=crim_d, cape=crim, cape_l=crim_l, cape_d=crim_d, cape_trim=gold,
             emblem_col=gold_l, emblem_col2=gold, emblem_bg="#3e161c", emblem_bg2="#5e2228")
    generic_bust(S, P, emblem="lion", sash_side=-1, back_collar=True)

    plain_neck(S, skin, skin_sh, skin_dp, width=37)
    # gold-trimmed gorget/collar cloth
    def collar(L):
        L.path("M 198 356 C 214 384 238 396 256 400 C 274 396 298 384 314 356 C 328 370 326 398 302 418 C 284 432 268 440 256 446 C 244 440 228 432 210 418 C 186 398 184 370 198 356 Z", fill=crim)
        L.path("M 198 356 C 214 384 238 396 256 400 C 274 396 298 384 314 356 C 322 366 324 378 318 390 C 296 404 276 410 256 414 C 236 410 216 404 194 390 C 188 378 190 366 198 356 Z", fill=crim_l)
        L.path("M 202 360 C 218 386 240 398 256 402 C 272 398 294 386 310 360", fill=None, stroke=gold, sw=3.4, opacity=0.95)
        L.circle(256, 420, 13, fill=gold_d)
        L.circle(256, 420, 10.5, fill=gold)
        draw_emblem(L, "lion", 256, 420, 8.2, "#ffe0a0", gold, dark="#3a2008")
    S.draw(collar, "collar", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=110, jaw=1.08, chin=328, temple=69, cheek=66, jaw_w=46,
              blush="#d88870", blush_op=0.22, eye_y=222, eye_d=34, side_shade=0.72)
    def extras(L):
        # age lines & weather: forehead lines, crow's feet, stubble shade, cheek scar
        for (x0, y0, x1, y1) in [(226, 176, 250, 172), (236, 184, 262, 181), (262, 172, 286, 176), (252, 181, 278, 184)]:
            L.line(x0, y0, x1, y1, skin_sh, sw=2.0, opacity=0.55)
        L.line(200, 240, 190, 236, skin_dp, sw=1.8, opacity=0.5)
        L.line(200, 244, 190, 246, skin_dp, sw=1.8, opacity=0.5)
        L.line(312, 240, 322, 236, skin_dp, sw=1.8, opacity=0.5)
        L.line(312, 244, 322, 246, skin_dp, sw=1.8, opacity=0.5)
        stubble(L, color="#5a5048", opacity=0.30, seed=1702, amount=18)
        L.line(298, 232, 314, 258, "#9e5a48", sw=2.4, opacity=0.8)
        L.line(302, 232, 318, 257, "#e8b090", sw=1.2, opacity=0.5)
    S.draw(extras, "extras", blur=0.25)
    face_features(S, {"eye_y": 222, "eye_d": 34, "ew": 25, "eh": 12.2, "tilt": 1.2, "sharp": 1.6,
                      "iris": ("#4f7ea8", "#b8dcf0", "#1e3c5c"), "pupil": "#0f2034", "lash": lash, "white": "#f6f2ec",
                      "brow_color": "#4a403a", "brow_style": "straight", "brow_thick": 5.6, "brow_slope": -1.8, "brow_lift": -1.8, "brow_len": 37,
                      "nose_style": "soft", "nose_y": 255, "nose_len": 12, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "stern", "mouth_y": 289, "mouth_w": 13, "mouth_dark": "#5e3a30", "mouth_shadow": skin_sh, "mouth_lw": 3.0})

    # swept-back grey-brown hair
    def hair(L):
        L.path("M 180 232 C 164 194 170 138 200 110 C 220 90 244 86 256 90 C 276 84 300 92 316 112 C 340 142 346 194 332 232 C 326 206 314 182 296 168 C 280 156 266 150 256 148 C 240 152 220 162 204 178 C 190 194 184 214 180 232 Z", fill=hair_b)
        L.path("M 196 170 C 214 142 242 124 270 122 C 296 122 318 136 330 160 C 336 176 336 196 330 216 C 322 190 308 170 288 158 C 264 144 230 152 206 176 Z", fill=hair_b)
        L.path("M 208 152 C 230 130 260 118 290 124 C 268 130 242 142 222 162 Z", fill=hair_l, opacity=0.9)
        L.path("M 244 108 C 266 98 294 102 314 118", fill=None, stroke=hair_l, sw=4.6, opacity=0.85)
        # grey temples
        L.path("M 180 232 C 172 204 174 172 188 148 C 182 176 184 204 192 228 Z", fill=hair_g, opacity=0.85)
        L.path("M 332 232 C 340 204 338 172 324 148 C 330 176 328 204 320 228 Z", fill=hair_g, opacity=0.85)
        L.path("M 180 232 C 164 194 170 138 200 110 C 220 90 244 86 256 90 C 276 84 300 92 316 112 C 340 142 346 194 332 232", fill=None, stroke=hair_d, sw=2.6, opacity=0.7)
        # sideburns
        L.poly([(184, 196), (194, 198), (194, 246), (184, 250)], fill="#5a5048")
        L.poly([(328, 196), (318, 198), (318, 246), (328, 250)], fill="#5a5048")
    S.draw(hair, "hair", blur=0.3)
    # thick moustache + chinstrap beard
    def facial_hair(L):
        L.path("M 222 272 C 236 262 248 264 256 268 C 264 264 276 262 290 272 C 296 280 296 288 292 294 C 284 286 272 282 256 284 C 240 282 228 286 220 294 C 216 288 216 280 222 272 Z", fill="#5e544c")
        L.path("M 228 270 C 238 264 248 264 256 268 C 244 268 234 270 226 276 Z", fill="#928476", opacity=0.8)
        L.path("M 190 250 C 194 286 220 314 256 330 C 292 314 318 286 322 250 C 314 280 296 300 272 310 C 266 304 260 300 256 300 C 252 300 246 304 240 310 C 216 300 198 280 190 250 Z", fill="#5e544c", opacity=0.95)
        for (d, col, sw, op) in [("M 214 290 C 230 306 244 314 256 318", "#8a7c70", 2.2, 0.7), ("M 298 290 C 282 306 268 314 256 318", "#8a7c70", 2.2, 0.7)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(facial_hair, "facial_hair", blur=0.3)

    # gilded halberd/lance with crimson pennant behind right shoulder
    def lance(L):
        L.line(506, 524, 430, 126, "#0e1628", sw=13.0)
        L.line(506, 524, 430, 126, "#4e4c54", sw=8.2)
        L.line(503, 524, 427, 126, "#aab4c2", sw=2.0, opacity=0.85)
        # gold bands
        for t in (0.22, 0.5, 0.78):
            x = lerp(506, 430, t)
            y = lerp(524, 126, t)
            L.line(x - 7, y + 4, x + 7, y - 3, gold, sw=5.0)
        # ornate blade head (halberd-like spear)
        L.poly([(414, 130), (438, 122), (456, 52), (430, 80)], fill=steel_l, stroke="#0e1628", sw=2.4)
        L.poly([(418, 124), (432, 119), (448, 66), (434, 84)], fill="#ffffff", opacity=0.9)
        L.poly([(414, 130), (430, 80), (456, 52), (448, 84)], fill=steel_d, opacity=0.6)
        L.path("M 400 136 C 420 128 446 128 466 140 L 456 142 L 430 138 L 412 146 Z", fill=gold, stroke="#4a3618", sw=2.0)
        # crimson pennant
        L.path("M 432 134 C 456 134 474 144 492 136 L 482 152 L 496 166 C 474 164 452 154 434 150 Z", fill=crim, stroke="#0e1628", sw=2.2)
        L.path("M 434 138 C 454 138 472 146 486 140 L 478 150 C 462 150 448 146 436 144 Z", fill=crim_l, opacity=0.85)
    S.draw(lance, "lance", blur=0.35)

    rims(S, [([(190, 118), (166, 152), (150, 204), (142, 260)], "#ffe0a0", 4.2, 0.85),
             ([(50, 478), (58, 424), (98, 392), (152, 390)], "#fff0c8", 3.8, 0.9),
             ([(338, 160), (350, 212), (356, 270)], "#ffd27a", 3.2, 0.6),
             ([(444, 458), (452, 380), (466, 300)], "#ffcf88", 3.0, 0.6)])
    sparkles(S, [(108, 112, 6, 0.9), (404, 84, 5, 0.85), (446, 322, 4, 0.75), (62, 304, 4, 0.75), (368, 62, 4, 0.75)],
             color="#fff0cc", glow_color="#ffb860", dots=26, dot_colors=["#fff0cc", "#ffd890", "#ffffff"], seed=1713,
             avoid=lambda x, y: 175 < x < 340 and 120 < y < 420)
    S.glow(80, 280, 190, 250, "#ffa850", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_garrison_captain", accent="#f0a050", vg=0.62, seed=1711)


# ============================================================================
# 8. KNIGHT BOSS - Captain Vael / Commander Thorne, crested helm, red tabard
# ============================================================================
def portrait_knight_boss():
    S = Scene("portrait_knight_boss", W, H)
    portrait_bg(S, accent="#f07a4a", seed=1801, mid="#181826", glow="#3a2a40", glow_y=205)
    hair_b, hair_l, hair_d = "#6a4528", "#9a6a3c", "#3a2414"
    skin, skin_sh, skin_dp, skin_hi = "#efc09a", "#c48c6c", "#965e4c", "#ffe2c2"
    steel, steel_l, steel_h, steel_d = "#a4b2c6", "#dae6f4", "#f8fbff", "#586680"
    red, red_l, red_d = "#a8282a", "#dc4a3c", "#5e1418"
    plume, plume_l, plume_d = "#c8302c", "#f0684a", "#6e141c"
    gold, gold_l, gold_d = "#d8a848", "#f8dc88", "#8a6424"
    lash = "#2a1a12"
    P = dict(armor=steel, armor_l=steel_l, armor_h=steel_h, armor_d=steel_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=red, cloth_l=red_l, cloth_d=red_d, cape="#463a44", cape_l="#68566a", cape_d="#221a26", cape_trim=gold,
             emblem_col=gold_l, emblem_col2=gold, emblem_bg="#4a161c", emblem_bg2="#6a2028")
    generic_bust(S, P, emblem="flame", sash_side=1)

    # red tabard hanging panel over the chest behind the emblem? keep emblem visible; add red neck scarf/collar
    plain_neck(S, skin, skin_sh, skin_dp, width=34)
    def collar(L):
        L.path("M 198 356 C 214 384 238 396 256 400 C 274 396 298 384 314 356 C 328 370 326 398 302 418 C 284 432 268 440 256 446 C 244 440 228 432 210 418 C 186 398 184 370 198 356 Z", fill=red)
        L.path("M 198 356 C 214 384 238 396 256 400 C 274 396 298 384 314 356 C 322 366 324 378 318 390 C 296 404 276 410 256 414 C 236 410 216 404 194 390 C 188 378 190 366 198 356 Z", fill=red_l)
        L.path("M 202 360 C 218 386 240 398 256 402 C 272 398 294 386 310 360", fill=None, stroke=gold, sw=3.4, opacity=0.95)
    S.draw(collar, "collar", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=110, jaw=1.02, chin=322, temple=67, cheek=64, jaw_w=42,
              blush="#e08a78", blush_op=0.24, eye_y=224, eye_d=33, side_shade=0.68)
    face_features(S, {"eye_y": 224, "eye_d": 33, "ew": 25, "eh": 13.2, "tilt": 2.0, "sharp": 1.2,
                      "iris": ("#8a5a2c", "#e8b060", "#42240e"), "pupil": "#1e0e06", "lash": lash, "white": "#faf5ee",
                      "brow_color": hair_d, "brow_style": "straight", "brow_thick": 5.0, "brow_slope": -1.6, "brow_lift": -1.2, "brow_len": 35,
                      "nose_style": "soft", "nose_y": 254, "nose_len": 10, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "smirk", "mouth_y": 285, "mouth_w": 13.5, "mouth_dark": "#6a3a30", "mouth_shadow": skin_sh, "mouth_lw": 2.9})

    # brown hair fringe under the helmet
    def hair_fringe(L):
        L.path("M 196 170 C 206 152 230 144 256 144 C 282 144 304 152 314 170 C 304 170 294 174 286 182 C 280 172 270 166 258 164 C 250 174 238 182 224 184 C 220 174 212 170 204 174 Z", fill=hair_b)
        L.path("M 212 164 C 232 152 262 148 288 156", fill=None, stroke=hair_l, sw=5.0, opacity=0.85)
        L.poly([(204, 172), (216, 178), (222, 192), (210, 186)], fill=hair_b)
        L.poly([(308, 172), (296, 178), (290, 192), (302, 186)], fill=hair_b)
    S.draw(hair_fringe, "hair_fringe", blur=0.3)

    # crested steel helmet with red horsehair plume + cheek guards
    def helmet(L):
        # red horsehair plume sweeping back to the left
        L.path("M 262 92 C 244 62 202 46 156 58 C 124 66 102 88 88 116 C 116 96 148 86 180 90 C 156 100 140 118 130 142 C 160 118 194 102 228 100 C 242 100 254 98 262 92 Z", fill=plume)
        L.path("M 254 86 C 234 62 198 50 160 58 C 128 66 108 84 94 106 C 124 84 160 72 196 76 C 216 78 236 82 254 86 Z", fill=plume_l, opacity=0.9)
        for (d, col, sw, op) in [("M 250 82 C 220 62 176 56 136 74", plume_l, 3.2, 0.8), ("M 230 94 C 196 86 162 92 132 114", plume_d, 3.0, 0.7),
                                 ("M 212 92 C 182 92 154 102 134 126", plume_l, 2.2, 0.65), ("M 172 62 C 140 64 110 82 90 108", plume_d, 2.6, 0.6)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # steel dome
        L.path("M 172 198 C 166 142 204 102 256 102 C 308 102 346 142 340 198 C 336 178 326 164 312 158 C 290 150 222 150 200 158 C 186 164 176 178 172 198 Z", fill=steel)
        L.path("M 172 198 C 166 142 204 102 256 102 C 232 110 204 132 190 166 C 182 180 176 190 172 198 Z", fill=steel_l, opacity=0.95)
        L.path("M 256 102 C 286 102 314 118 328 144 C 310 128 288 118 256 114 Z", fill=steel_h, opacity=0.75)
        L.path("M 340 198 C 346 142 308 102 256 102 C 280 110 300 128 312 154 Z", fill=steel_d, opacity=0.6)
        # gold brow ridge band with center point
        L.path("M 172 190 C 194 170 226 162 256 162 C 286 162 318 170 340 190 L 336 198 C 316 180 288 172 256 172 C 224 172 196 180 176 198 Z", fill=gold)
        L.path("M 176 188 C 196 170 226 162 256 162", fill=None, stroke=gold_l, sw=2.0, opacity=0.9)
        L.poly([(256, 156), (264, 170), (256, 186), (248, 170)], fill=gold, stroke="#4a3618", sw=1.8)
        L.circle(256, 170, 3.6, fill="#c8302c")
        # nasal guard
        L.path("M 250 186 L 262 186 L 264 224 L 256 232 L 248 224 Z", fill=steel_l, stroke="#0e1628", sw=2.2)
        L.line(254, 190, 254, 222, "#ffffff", sw=1.8, opacity=0.85)
        # cheek guards
        L.path("M 174 194 C 166 222 168 254 180 282 L 200 274 C 188 248 186 218 190 196 Z", fill=steel)
        L.path("M 174 194 C 166 222 168 254 180 282 L 188 279 C 178 252 176 220 184 196 Z", fill=steel_l, opacity=0.85)
        L.path("M 338 194 C 346 222 344 254 332 282 L 312 274 C 324 248 326 218 322 196 Z", fill=steel)
        L.path("M 338 194 C 346 222 344 254 332 282 L 324 279 C 334 252 336 220 328 196 Z", fill=steel_d, opacity=0.7)
        L.circle(182, 234, 4.0, fill=gold)
        L.circle(330, 234, 4.0, fill=gold)
        # crest holder
        L.path("M 238 104 C 244 92 268 92 274 104 Z", fill=gold)
        L.circle(256, 96, 5.0, fill=gold_l)
        L.path("M 194 156 C 212 130 236 116 260 112", fill=None, stroke="#ffffff", sw=3.4, opacity=0.85)
    S.draw(helmet, "helmet", blur=0.3)

    # round shield rim behind left shoulder + lance at right
    def gear(L):
        L.path("M 30 472 C 34 412 78 376 126 388 C 158 414 162 476 132 524 L 46 524 C 32 508 28 490 30 472 Z", fill="#3e3a4a", stroke="#0e1628", sw=2.6)
        L.path("M 34 470 C 38 416 78 382 122 392 C 100 394 66 412 52 446 C 42 472 42 500 52 524 L 46 524 C 32 508 28 490 30 472 Z", fill="#6a5e6a", opacity=0.8)
        L.path("M 38 468 C 44 416 80 384 122 392", fill=None, stroke=gold, sw=4.6, opacity=0.95)
        L.path("M 46 460 C 54 424 80 402 112 402 C 134 428 136 478 112 524 L 56 524 C 46 500 44 478 46 460 Z", fill=red, opacity=0.9)
        draw_emblem(L, "flame", 82, 462, 22, gold_l, gold, dark="#3a0c10")
        # lance shaft rising to the right
        L.line(510, 524, 436, 128, "#0e1628", sw=12.0)
        L.line(510, 524, 436, 128, "#5e4a3c", sw=7.4)
        L.line(507, 524, 433, 128, "#a88864", sw=2.0, opacity=0.85)
        L.poly([(420, 132), (444, 124), (464, 54), (438, 82)], fill=steel_l, stroke="#0e1628", sw=2.4)
        L.poly([(424, 126), (438, 121), (456, 68), (440, 86)], fill="#ffffff", opacity=0.9)
        L.poly([(420, 132), (438, 82), (464, 54), (456, 86)], fill=steel_d, opacity=0.6)
        L.path("M 406 138 C 426 130 452 130 472 142 L 462 144 L 436 140 L 418 148 Z", fill=gold, stroke="#4a3618", sw=2.0)
    S.draw(gear, "gear", blur=0.35)

    rims(S, [([(176, 152), (166, 188), (166, 224)], "#ffd0a8", 3.8, 0.8),
             ([(40, 470), (46, 420), (80, 388), (122, 388)], "#ffc890", 3.6, 0.85),
             ([(256, 94), (220, 62), (168, 52), (124, 68)], "#ff9a70", 4.0, 0.75),
             ([(338, 164), (350, 212), (354, 262)], "#ffb080", 3.0, 0.6),
             ([(452, 458), (460, 380), (472, 302)], "#ffc080", 3.0, 0.6)])
    sparkles(S, [(104, 110, 6, 0.9), (404, 92, 5, 0.85), (446, 322, 4, 0.75), (60, 300, 4, 0.75), (340, 50, 4, 0.75)],
             color="#ffe8cc", glow_color="#ff8a50", dots=28, dot_colors=["#ffe8cc", "#ffc090", "#ffffff"], seed=1813,
             avoid=lambda x, y: 175 < x < 340 and 110 < y < 420)
    S.glow(80, 280, 190, 250, "#e8603c", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_knight_boss", accent="#f07a4a", vg=0.62, seed=1811)


# ============================================================================
# 9. WALL ARCHER - Watchman Fenn, kettle helm, teal tabard, yew bow
# ============================================================================
def portrait_wall_archer():
    S = Scene("portrait_wall_archer", W, H)
    portrait_bg(S, accent="#c8c060", seed=1901, mid="#162030", glow="#2c4050", glow_y=205)
    hair_b, hair_l, hair_g, hair_d = "#5a4232", "#846448", "#a8a4a0", "#32241a"
    skin, skin_sh, skin_dp, skin_hi = "#eab894", "#bf8a6a", "#965f4e", "#ffdcbc"
    steel, steel_l, steel_h, steel_d = "#8e9cb0", "#c8d6e6", "#eef4fb", "#4e5e76"
    teal, teal_l, teal_d = "#2a6078", "#4c90aa", "#123646"
    cloth, cloth_l, cloth_d = "#3e5062", "#60768c", "#22303e"
    gold, gold_l, gold_d = "#d8b050", "#f6dc8a", "#8a6828"
    lash = "#2a1c14"
    P = dict(armor=steel, armor_l=steel_l, armor_h=steel_h, armor_d=steel_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=teal, cloth_l=teal_l, cloth_d=teal_d, cape=cloth, cape_l=cloth_l, cape_d=cloth_d, cape_trim=gold,
             emblem_col="#eef6ff", emblem_col2=gold, emblem_bg="#1c4054", emblem_bg2="#28607a")
    generic_bust(S, P, emblem="bow", sash_side=-1)

    plain_neck(S, skin, skin_sh, skin_dp, width=34)
    # padded teal coif framing the face, with lacing + mail collar
    def coif(L):
        L.path("M 176 372 C 168 306 176 222 206 178 C 224 154 240 146 256 146 C 272 146 288 154 306 178 C 336 222 344 306 336 372 C 320 344 304 306 296 270 L 216 270 C 208 306 192 344 176 372 Z", fill=teal)
        L.path("M 176 372 C 168 306 176 222 206 178 C 220 158 234 150 248 148 C 222 172 206 228 204 296 C 202 326 190 352 176 372 Z", fill=teal_l, opacity=0.9)
        L.path("M 336 372 C 344 306 336 222 306 178 C 292 158 278 150 264 148 C 290 172 306 228 308 296 C 310 326 322 352 336 372 Z", fill=teal_d, opacity=0.75)
        # quilted stitch lines on the coif
        for k in range(4):
            L.path(f"M {188 + k * 8} {352 - k * 4} C {182 + k * 8} {300 - k * 6} {188 + k * 8} {248 - k * 8} {208 + k * 6} {200 - k * 6}", fill=None, stroke=teal_d, sw=2.0, opacity=0.45)
            L.path(f"M {324 - k * 8} {352 - k * 4} C {330 - k * 8} {300 - k * 6} {324 - k * 8} {248 - k * 8} {304 - k * 6} {200 - k * 6}", fill=None, stroke=teal_d, sw=2.0, opacity=0.5)
        # lacing at the throat
        for k in range(3):
            L.line(244, 356 + k * 12, 256, 362 + k * 12, "#e8f0f8", sw=2.2, opacity=0.85)
            L.line(268, 356 + k * 12, 256, 362 + k * 12, "#e8f0f8", sw=2.2, opacity=0.85)
        # chainmail collar rows
        for row in range(3):
            yy = 384 + row * 10
            for k in range(21):
                xx = 166 + k * 9 + (row % 2) * 4.5
                if (xx - 256) ** 2 / (94 - row * 4) ** 2 + (yy - 392) ** 2 / 30 ** 2 > 1:
                    continue
                L.circle(xx, yy, 4.2, fill=None, stroke=steel_d, sw=2.0, opacity=0.75)
    S.draw(coif, "coif", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=112, jaw=1.04, chin=325, temple=67, cheek=64, jaw_w=43,
              blush="#e08a70", blush_op=0.24, eye_y=224, eye_d=33, side_shade=0.68)
    def extras(L):
        stubble(L, color="#4a3c32", opacity=0.40, seed=1902, amount=32)
        L.line(296, 188, 304, 200, "#a5604c", sw=2.2, opacity=0.75)
        for (x0, y0, x1, y1) in [(222, 178, 246, 175), (264, 175, 288, 178)]:
            L.line(x0, y0, x1, y1, skin_sh, sw=1.8, opacity=0.5)
    S.draw(extras, "extras", blur=0.25)
    face_features(S, {"eye_y": 224, "eye_d": 33, "ew": 24.5, "eh": 12.8, "tilt": 1.6, "sharp": 1.1,
                      "iris": ("#6a8a54", "#c8e098", "#34482a"), "pupil": "#18220f", "lash": lash, "white": "#f8f4ee",
                      "brow_color": hair_d, "brow_style": "straight", "brow_thick": 4.8, "brow_slope": -0.6, "brow_lift": -1.2, "brow_len": 34,
                      "nose_style": "soft", "nose_y": 256, "nose_len": 11, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "smile", "mouth_y": 287, "mouth_w": 12.5, "mouth_dark": "#6a3e34", "mouth_shadow": skin_sh, "mouth_lw": 2.8})

    # short brown hair fringe + beard
    def hair_beard(L):
        # fringe peeking from under helm
        L.path("M 200 184 C 208 170 228 162 256 162 C 284 162 304 170 312 184 C 302 182 292 184 284 190 C 276 182 266 178 256 178 C 244 180 230 186 220 192 C 216 184 208 182 200 184 Z", fill=hair_b)
        L.path("M 218 174 C 238 166 270 164 294 172", fill=None, stroke=hair_l, sw=4.4, opacity=0.85)
        # short boxed beard & moustache
        L.path("M 186 250 C 190 288 218 316 256 330 C 294 316 322 288 326 250 C 316 282 296 302 270 312 C 264 306 260 302 256 302 C 252 302 248 306 242 312 C 216 302 196 282 186 250 Z", fill=hair_b)
        L.path("M 220 274 C 236 264 248 266 256 270 C 264 266 276 264 292 274 C 298 282 298 290 294 296 C 286 288 272 284 256 286 C 240 284 226 288 218 296 C 214 290 214 282 220 274 Z", fill=hair_b)
        L.path("M 226 272 C 238 266 248 266 256 270 C 244 270 232 272 224 278 Z", fill=hair_l, opacity=0.8)
        L.path("M 202 290 C 214 304 232 314 250 320", fill=None, stroke="#8a6a4c", sw=2.2, opacity=0.65)
        L.path("M 310 290 C 298 304 280 314 262 320", fill=None, stroke="#8a6a4c", sw=2.2, opacity=0.65)
        # grey flecks
        rndm = random.Random(1903)
        for _ in range(14):
            x = rndm.uniform(210, 302)
            y = rndm.uniform(284, 318)
            L.line(x, y, x + rndm.uniform(-2, 2), y + rndm.uniform(4, 8), hair_g, sw=1.3, opacity=0.5)
    S.draw(hair_beard, "hair_beard", blur=0.3)

    # steel kettle helmet with wide brim + nasal guard
    def helm(L):
        # dome
        L.path("M 184 176 C 184 130 214 102 256 102 C 298 102 328 130 328 176 Z", fill=steel)
        L.path("M 184 176 C 184 130 214 102 256 102 C 228 112 204 138 196 176 Z", fill=steel_l, opacity=0.95)
        L.path("M 256 102 C 280 102 302 114 314 136 C 298 122 278 112 256 110 Z", fill=steel_h, opacity=0.75)
        L.path("M 326 176 C 328 132 298 102 256 102 C 280 110 300 130 310 160 Z", fill=steel_d, opacity=0.6)
        # brim (wide ellipse-ish)
        L.path("M 146 180 C 168 160 208 150 256 150 C 304 150 344 160 366 180 C 344 196 304 202 256 202 C 208 202 168 196 146 180 Z", fill=steel)
        L.path("M 146 180 C 168 160 208 150 256 150 C 228 156 192 164 162 180 C 190 190 222 194 256 194 C 220 198 176 192 146 180 Z", fill=steel_l, opacity=0.92)
        L.path("M 366 180 C 344 196 304 202 256 202 C 300 194 336 188 350 180 Z", fill=steel_d, opacity=0.75)
        L.path("M 150 180 C 172 162 210 152 256 152 C 302 152 340 162 362 180", fill=None, stroke=steel_h, sw=2.6, opacity=0.85)
        # gold band + rivets around dome base
        L.path("M 184 174 C 204 164 230 158 256 158 C 282 158 308 164 328 174", fill=None, stroke=gold, sw=4.0, opacity=0.95)
        for k in range(5):
            L.circle(198 + k * 29, 171 - [0, 4, 6, 4, 0][k], 3.0, fill=gold_l, opacity=0.9)
        # nasal guard
        L.path("M 250 184 L 262 184 L 264 226 L 256 236 L 248 226 Z", fill=steel_l, stroke="#0e1628", sw=2.2)
        L.line(254, 188, 254, 224, "#ffffff", sw=1.8, opacity=0.85)
        # crest ridge & top knob
        L.path("M 244 104 C 250 96 262 96 268 104 Z", fill=steel_d)
        L.circle(256, 100, 4.6, fill=gold)
        L.path("M 200 146 C 216 124 236 112 258 108", fill=None, stroke="#ffffff", sw=3.2, opacity=0.85)
    S.draw(helm, "helm", blur=0.3)

    # yew bow & nocked arrow at screen-right
    def bow(L):
        d = "M 486 226 C 448 252 432 312 444 378 C 454 430 470 480 452 540"
        L.path(d, fill=None, stroke="#0c1620", sw=11.0)
        L.path(d, fill=None, stroke="#6a5230", sw=6.6)
        L.path("M 484 228 C 450 254 434 312 446 378 C 456 428 472 478 454 536", fill=None, stroke="#c8a468", sw=2.0, opacity=0.85)
        L.line(484, 228, 454, 536, "#e8e2d0", sw=1.6, opacity=0.85)
        # leather grip wrap
        for k in range(5):
            t = k / 4.0
            L.line(440 + t * 6, 390 + t * 14, 458 + t * 6, 384 + t * 14, "#2e2014", sw=2.4, opacity=0.8)
        # nocked arrow pointing left
        L.line(444, 380, 368, 388, "#2e2014", sw=5.0)
        L.line(444, 380, 368, 388, "#d8c090", sw=2.6)
        L.poly([(368, 388), (386, 378), (382, 390), (386, 400)], fill="#c8d6e6", stroke="#0e1628", sw=2.0)
        for k in range(2):
            L.poly([(444 - k * 12, 380 + k * 1.2), (430 - k * 12, 368 + k * 1.2), (420 - k * 12, 370 + k * 1.2), (432 - k * 12, 382 + k * 1.2)], fill=teal_l)
            L.poly([(444 - k * 12, 380 + k * 1.2), (430 - k * 12, 392 + k * 1.2), (420 - k * 12, 390 + k * 1.2), (432 - k * 12, 378 + k * 1.2)], fill=teal)
    S.draw(bow, "bow", blur=0.35)

    rims(S, [([(150, 182), (170, 164), (206, 152), (248, 150)], "#d8f0ff", 3.8, 0.85),
             ([(50, 478), (58, 424), (98, 392), (152, 390)], "#cfe8ff", 3.4, 0.75),
             ([(186, 240), (178, 290), (176, 340)], "#9fd0f0", 3.2, 0.6),
             ([(338, 164), (350, 212), (354, 262)], "#ffe0a0", 2.8, 0.55)])
    sparkles(S, [(102, 104, 5.5, 0.85), (398, 78, 5, 0.85), (444, 322, 4, 0.75), (62, 304, 4, 0.75), (352, 44, 3.6, 0.75)],
             color="#eaf4f8", glow_color="#c8d4a0", dots=26, dot_colors=["#ffffff", "#d8e8f0", "#e8e0b0"], seed=1913,
             avoid=lambda x, y: 170 < x < 345 and 120 < y < 420)
    S.glow(90, 280, 190, 250, "#7fb4c8", inner=0.35, power=2.2, opacity=0.18, mode="screen")
    return portrait_finish(S, "portrait_wall_archer", accent="#c8c060", vg=0.6, seed=1911)


# ============================================================================
# 10. FAYE - archer woman, curly puff buns, amber eyes, teal/ochre leathers
# ============================================================================
def puff_bun(L, cx, cy, r, hair_b, hair_l, hair_d, seed=1):
    rnd = random.Random(seed)
    L.circle(cx + 2, cy + 3, r + 3, fill=hair_d)
    L.circle(cx, cy, r, fill=hair_b)
    # curly lobes around the rim
    for k in range(11):
        a = k * math.tau / 11 + rnd.uniform(-0.12, 0.12)
        rr = r * rnd.uniform(0.82, 0.95)
        L.circle(cx + math.cos(a) * rr, cy + math.sin(a) * rr, r * rnd.uniform(0.26, 0.34), fill=hair_b)
    # highlight curls
    for _ in range(14):
        a = rnd.uniform(math.pi, math.tau * 1.02)
        rad = rnd.uniform(0.15, 0.78) * r
        px = cx + math.cos(a) * rad
        py = cy + math.sin(a) * rad
        rad2 = rnd.uniform(5, 10)
        a0 = rnd.uniform(0, math.tau)
        pts = [(px + math.cos(a0 + t * 1.8) * rad2, py + math.sin(a0 + t * 1.8) * rad2) for t in (0, 1, 2, 3)]
        L.path(f"M {pts[0][0]:.1f} {pts[0][1]:.1f} Q {pts[1][0] + 3:.1f} {pts[1][1] - 3:.1f} {pts[2][0]:.1f} {pts[2][1]:.1f} Q {pts[3][0] - 2:.1f} {pts[3][1] + 2:.1f} {pts[0][0]:.1f} {pts[0][1]:.1f}", fill=None, stroke=hair_l, sw=2.2, opacity=0.8)
    for _ in range(7):
        a = rnd.uniform(0.1 * math.pi, 0.95 * math.pi)
        rad = rnd.uniform(0.2, 0.8) * r
        px = cx + math.cos(a) * rad
        py = cy + math.sin(a) * rad
        L.circle(px, py, rnd.uniform(5, 9), fill=hair_d, opacity=0.45)


def portrait_faye():
    S = Scene("portrait_faye", W, H)
    portrait_bg(S, accent="#f0a848", seed=2001, mid="#1c1630", glow="#3c2c50", glow_y=205)
    hair_b, hair_l, hair_h, hair_d = "#2a1c20", "#5a3a40", "#9a6444", "#120c10"
    skin, skin_sh, skin_dp, skin_hi = "#b87a52", "#8c5638", "#5e3624", "#e6aa7c"
    teal, teal_l, teal_h, teal_d = "#2f6f70", "#4fa6a0", "#8fe0d4", "#174246"
    ochre, ochre_l, ochre_d = "#c8883c", "#ecb264", "#7c4e1e"
    gold, gold_l = "#e0b050", "#ffe08a"
    band, band_l = "#e07a30", "#ffb060"
    feather, feather_l, feather_d = "#3fa8a0", "#9fe8dc", "#1c6468"
    lash = "#1c1014"

    # back curls / puff buns + nape volume
    def back_hair(L):
        L.circle(256, 150, 76, fill=hair_d)
        L.path("M 176 230 C 164 260 168 300 188 322 L 324 322 C 344 300 348 260 336 230 Z", fill=hair_d)
        puff_bun(L, 196, 98, 44, hair_b, hair_l, hair_d, seed=2011)
        puff_bun(L, 316, 98, 44, hair_b, hair_l, hair_d, seed=2012)
    S.draw(back_hair, "back_hair", blur=0.35)

    # ochre/teal shoulder mantle behind the bust
    def mantle_back(L):
        L.path("M 44 524 C 56 456 92 410 152 384 C 192 368 228 380 256 396 C 284 380 320 368 360 384 C 420 410 456 456 468 524 Z", fill=teal_d)
        L.path("M 44 524 C 56 456 92 410 152 384 C 182 372 210 374 232 384 C 184 404 132 450 104 524 Z", fill=teal, opacity=0.95)
        L.path("M 468 524 C 456 456 420 410 360 384 C 330 372 302 374 280 384 C 328 404 380 450 408 524 Z", fill="#12343c", opacity=0.85)
    S.draw(mantle_back, "mantle_back", blur=0.5)

    plain_neck(S, skin, skin_sh, skin_dp, width=32)

    # bust: teal leather vest, ochre scarf & lacing, beads
    def bust(L):
        # vest body
        L.path("M 96 420 C 132 394 190 384 256 402 C 322 384 380 394 416 420 C 444 446 462 484 470 524 L 42 524 C 50 484 68 446 96 420 Z", fill=teal)
        L.path("M 96 420 C 132 394 190 384 226 394 C 186 414 146 452 116 524 L 42 524 C 50 484 68 446 96 420 Z", fill=teal_l, opacity=0.72)
        L.path("M 330 394 C 360 400 388 418 408 446 L 392 524 L 256 524 L 256 402 C 282 392 308 390 330 394 Z", fill=teal_d, opacity=0.6)
        # leather shoulder caps with ochre trim
        for s in (-1, 1):
            cx = 256 + s * 150
            L.path(f"M {cx - s * 54:.1f} 420 C {cx - s * 40:.1f} 398 {cx + s * 6:.1f} 388 {cx + s * 46:.1f} 394 C {cx + s * 52:.1f} 414 {cx + s * 46:.1f} 444 {cx + s * 30:.1f} 462 "
                   f"C {cx + s * 4:.1f} 446 {cx - s * 26:.1f} 436 {cx - s * 54:.1f} 420 Z", fill=ochre if s < 0 else ochre_d)
            L.path(f"M {cx - s * 50:.1f} 420 C {cx - s * 36:.1f} 402 {cx + s * 4:.1f} 392 {cx + s * 40:.1f} 396", fill=None, stroke=gold_l if s < 0 else gold, sw=3.6, opacity=0.9)
            L.path(f"M {cx - s * 34:.1f} 436 C {cx - s * 8:.1f} 428 {cx + s * 18:.1f} 430 {cx + s * 38:.1f} 446", fill=None, stroke=teal_h, sw=2.6, opacity=0.7)
            L.circle(cx + s * 2, 414, 4.2, fill=gold)
        # teal chest panel + ochre lacing / V neckline
        L.path("M 214 398 L 256 448 L 298 398 C 284 392 270 390 256 392 C 242 390 228 392 214 398 Z", fill=skin_sh, opacity=0.85)
        L.path("M 200 400 C 214 394 230 392 244 396 L 256 436 L 268 396 C 282 392 298 394 312 400 C 300 420 278 444 256 466 C 234 444 212 420 200 400 Z", fill=teal_d)
        L.path("M 204 402 C 222 426 240 446 256 462 C 272 446 290 426 308 402", fill=None, stroke=ochre_l, sw=3.6, opacity=0.95)
        # center seam + lacing
        L.line(256, 462, 256, 524, teal_d, sw=3.0, opacity=0.7)
        for k in range(4):
            yy = 472 + k * 13
            L.line(240, yy, 256, yy + 7, ochre_l, sw=2.4, opacity=0.9)
            L.line(272, yy, 256, yy + 7, ochre_l, sw=2.4, opacity=0.9)
        # bead necklace
        L.path("M 222 404 C 236 424 248 432 256 434 C 264 432 276 424 290 404", fill=None, stroke="#5e3a22", sw=2.0, opacity=0.8)
        for (bx, by, col) in [(226, 408, teal_h), (236, 420, gold), (246, 428, "#c8503c"), (256, 432, teal_h), (266, 428, gold), (276, 420, "#c8503c"), (286, 408, teal_h)]:
            L.circle(bx, by, 4.6, fill=col, stroke="#2a1a10", sw=1.4)
            L.circle(bx - 1.2, by - 1.4, 1.6, fill="#ffffff", opacity=0.75)
    S.draw(bust, "bust", blur=0.4)

    # ochre scarf wrapped around the neck
    def scarf(L):
        L.path("M 186 364 C 200 390 226 402 256 406 C 286 402 312 390 326 364 C 334 380 330 404 306 420 C 288 432 270 438 256 442 C 242 438 224 432 206 420 C 182 404 178 380 186 364 Z", fill=ochre)
        L.path("M 186 364 C 200 390 226 402 256 406 C 286 402 312 390 326 364 C 330 374 330 386 324 396 C 302 412 278 418 256 422 C 234 418 210 412 188 396 C 182 386 182 374 186 364 Z", fill=ochre_l)
        L.path("M 190 368 C 204 392 228 404 256 408 C 284 404 308 392 322 368", fill=None, stroke="#8a5a24", sw=2.6, opacity=0.7)
        L.path("M 196 404 C 214 420 234 428 256 432 C 278 428 298 420 316 404", fill=None, stroke=teal, sw=2.6, opacity=0.85)
        L.circle(256, 428, 9, fill=teal_h, stroke="#123438", sw=2.0)
        L.circle(253, 425, 3.0, fill="#ffffff", opacity=0.85)
    S.draw(scarf, "scarf", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=112, jaw=0.95, chin=319, temple=65, cheek=62, jaw_w=39,
              blush="#d0684c", blush_op=0.30, eye_y=224, eye_d=33, side_shade=0.72)
    face_features(S, {"eye_y": 224, "eye_d": 33, "ew": 25, "eh": 13.8, "tilt": 2.6, "sharp": 1.0,
                      "iris": ("#d89a34", "#ffe6a0", "#6e4214"), "pupil": "#241408", "lash": lash, "white": "#fbf4ea",
                      "brow_color": hair_d, "brow_style": "arch", "brow_thick": 4.0, "brow_slope": -1.8, "brow_lift": 1.2, "brow_len": 34,
                      "nose_style": "soft", "nose_y": 253, "nose_len": 9, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "confident", "mouth_y": 284, "mouth_w": 13.5, "mouth_dark": "#5a2c24", "lip_fill": "#a4483c", "mouth_shadow": skin_sh, "mouth_lw": 2.8})

    # front hair: curly hairline + headband + feather
    def hair_front(L):
        L.path("M 190 196 C 196 170 218 150 256 146 C 294 150 316 170 322 196 C 310 180 294 170 276 168 C 264 174 248 174 236 168 C 218 170 202 180 190 196 Z", fill=hair_b)
        # small curls along hairline
        rnd = random.Random(2020)
        for i in range(9):
            t = i / 8.0
            ang = math.pi + t * math.pi
            cx = 256 + math.cos(ang) * 64
            cy = 176 + math.sin(ang) * 30
            L.circle(cx, cy, rnd.uniform(10, 14), fill=hair_b)
            L.circle(cx - 2, cy - 3, rnd.uniform(4, 6), fill=hair_l, opacity=0.7)
        # curly baby-hair wisps at temples & nape
        for (x, y, r) in [(188, 222, 12), (192, 244, 10), (184, 266, 11), (324, 222, 12), (320, 244, 10), (328, 266, 11)]:
            L.circle(x, y, r, fill=hair_b)
            L.circle(x - 3, y - 3, r * 0.5, fill=hair_l, opacity=0.65)
            L.path(f"M {x - r * 0.5:.1f} {y:.1f} q {r * 0.35:.1f} {-r * 0.5:.1f} {r:.1f} 0", fill=None, stroke=hair_d, sw=2.0, opacity=0.55)
        # headband across the forehead
        L.path("M 188 176 C 210 158 232 152 256 152 C 280 152 302 158 324 176 L 322 188 C 302 172 280 166 256 166 C 232 166 210 172 190 188 Z", fill=band)
        L.path("M 190 176 C 212 160 232 154 256 154", fill=None, stroke=band_l, sw=2.6, opacity=0.9)
        for k in range(7):
            t = (k + 0.5) / 7.0
            px = 196 + t * 120
            py = 176 - math.sin(t * math.pi) * 16
            L.poly([(px, py - 4), (px + 3.4, py), (px, py + 4), (px - 3.4, py)], fill=ochre_l, opacity=0.9)
        # teal feather tucked at the left side of the headband
        L.path("M 200 176 C 186 150 180 112 192 76 C 204 96 214 124 216 152 C 218 164 212 174 200 176 Z", fill=feather, stroke="#0e1c1c", sw=2.2)
        L.path("M 200 174 C 190 148 186 116 192 84 C 202 106 208 132 208 156 Z", fill=feather_l, opacity=0.85)
        L.path("M 201 172 C 194 144 190 114 193 84", fill=None, stroke=feather_d, sw=2.0, opacity=0.8)
        for k in range(4):
            L.line(196 + k * 2.4, 160 - k * 18, 206 + k * 2.0, 154 - k * 18, feather_d, sw=1.6, opacity=0.65)
        # gold ring binding feather base
        L.ellipse(203, 172, 8, 4.6, fill=gold, rot=-50)
        # earring (screen-right ear, hidden partly by curls): gold hoop + bead
        L.circle(334, 262, 7.5, fill=None, stroke=gold, sw=3.0)
        L.circle(334, 272, 3.4, fill=feather, stroke="#0e1c1c", sw=1.4)
    S.draw(hair_front, "hair_front", blur=0.3)

    # ornate recurve bow at screen-right + arrows at left
    def gear(L):
        # recurve bow limb (teal-wrapped with gold tips)
        d = "M 474 212 C 444 232 424 290 436 360 C 448 424 470 480 452 540"
        L.path(d, fill=None, stroke="#120c10", sw=12.0)
        L.path(d, fill=None, stroke="#6a4a30", sw=7.4)
        L.path("M 472 214 C 446 234 428 290 440 360 C 452 422 472 478 454 536", fill=None, stroke="#e0b050", sw=2.2, opacity=0.9)
        # teal wraps
        for k in range(5):
            t = k / 4.0
            L.line(434 + t * 8, 374 + t * 14, 454 + t * 8, 366 + t * 14, teal_h, sw=3.0, opacity=0.9)
        L.line(474, 214, 452, 538, "#f0ead8", sw=1.6, opacity=0.85)
        # gold tip curls with feather charm
        L.circle(474, 212, 6.5, fill=gold, stroke="#3a2a10", sw=2.0)
        L.path("M 464 222 C 452 240 442 252 448 266 C 456 258 466 244 472 230 Z", fill=feather, stroke="#0e1c1c", sw=1.8)
        # arrow fletchings behind left shoulder
        for (x0, y0, x1, y1, c1, c2) in [(104, 392, 84, 300, band, ochre_l), (114, 386, 112, 288, teal_l, teal), (124, 390, 138, 302, gold_l, ochre)]:
            L.line(x0, y0, x1, y1, "#d8c090", sw=4.0)
            dx, dy = x1 - x0, y1 - y0
            ln = math.hypot(dx, dy)
            ux, uy = dx / ln, dy / ln
            px, py = -uy, ux
            for s in (-1, 1):
                ax, ay = x1 - ux * 24, y1 - uy * 24
                bx, by = x1 - ux * 2, y1 - uy * 2
                L.poly([(ax, ay), (bx + s * px * 9, by + s * py * 9), (ax + s * px * 10, ay + s * py * 10 + 4), (ax - ux * 5, ay - uy * 5)],
                       fill=c1 if s > 0 else c2, stroke="#10141c", sw=1.8)
            L.rect(x1 - 4, y1, 8, 11, fill="#b8402a")
    S.draw(gear, "gear", blur=0.35)

    rims(S, [([(186, 122), (160, 164), (146, 220), (146, 270)], "#ffd27a", 4.2, 0.85),
             ([(52, 478), (60, 430), (100, 402), (150, 388)], "#ffcf80", 3.6, 0.8),
             ([(338, 136), (350, 178), (356, 230)], "#ffbe6c", 3.2, 0.65),
             ([(196, 82), (186, 114), (186, 150)], "#bff0e0", 3.0, 0.8)])
    sparkles(S, [(104, 108, 5.5, 0.85), (400, 98, 5, 0.85), (444, 300, 4, 0.75), (62, 300, 4, 0.75), (352, 58, 4, 0.75)],
             color="#ffe8b8", glow_color="#ffb860", dots=28, dot_colors=["#ffe8b8", "#ffd27a", "#bff0e0", "#ffffff"], seed=2013,
             avoid=lambda x, y: 175 < x < 340 and 140 < y < 400)
    S.glow(80, 280, 190, 250, "#ffa850", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_faye", accent="#f0a848", vg=0.6, seed=2011 - 10)


# ============================================================================
# 11. WREN - wind mage woman, aqua-blonde windswept hair, sage circlet, gale tome
# ============================================================================
def portrait_wren():
    S = Scene("portrait_wren", W, H)
    portrait_bg(S, accent="#6fe0e0", seed=2101, mid="#101e2e", glow="#1e4a54", glow_y=205)
    hair_b, hair_l, hair_h, hair_d = "#86ccd0", "#c2f0ee", "#f0ffff", "#468e9c"
    skin, skin_sh, skin_dp, skin_hi = "#f3ddd2", "#c8a6b0", "#96768c", "#fff4ec"
    white, white_l, white_d = "#e6eef4", "#ffffff", "#a8c0d0"
    teal, teal_l, teal_h, teal_d = "#2a8a94", "#58c2c6", "#a8f0ee", "#125058"
    gold, gold_l, gold_d = "#e0c060", "#f8e498", "#8c7028"
    lash = "#1c2a30"

    # wind swirls in the background
    def swirls(L):
        for (d, col, sw, op) in [("M 40 420 C 110 360 180 400 210 330 C 232 280 200 240 170 256", "#8fe8e8", 12.0, 0.22),
                                 ("M 40 420 C 110 360 180 400 210 330 C 232 280 200 240 170 256", "#d8fbf8", 3.0, 0.55),
                                 ("M 500 470 C 440 420 380 450 356 392 C 338 350 366 318 396 334", "#8fe8e8", 10.0, 0.2),
                                 ("M 500 470 C 440 420 380 450 356 392 C 338 350 366 318 396 334", "#d8fbf8", 2.6, 0.5),
                                 ("M 60 120 C 130 84 200 110 250 70", "#bff4f0", 3.0, 0.35),
                                 ("M 330 140 C 390 96 440 110 480 70", "#bff4f0", 3.0, 0.35)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(swirls, "swirls", blur=2.0, mode="screen")

    # side ponytail streaming to the right
    def ponytail(L):
        L.path("M 318 132 C 356 112 404 118 436 148 C 460 170 476 204 482 244 C 462 216 436 196 408 190 C 436 210 458 240 466 276 C 440 244 404 222 368 216 C 350 212 334 200 326 184 Z", fill=hair_b)
        L.path("M 326 136 C 360 120 402 126 432 152 C 400 136 364 136 334 150 Z", fill=hair_l, opacity=0.9)
        L.path("M 404 190 C 436 210 458 240 466 276 C 444 246 416 222 388 208 Z", fill=hair_d, opacity=0.6)
        for (d, col, sw, op) in [("M 334 142 C 370 126 412 134 444 164", hair_h, 3.2, 0.85), ("M 342 160 C 376 150 418 164 450 200", hair_h, 2.8, 0.8),
                                 ("M 350 186 C 384 186 424 212 452 254", hair_l, 2.6, 0.8), ("M 336 174 C 372 170 410 190 440 224", hair_d, 2.2, 0.5)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # gold hair tie
        L.ellipse(332, 156, 10, 20, fill=gold, stroke=gold_d, sw=2.2, rot=-18)
        L.ellipse(330, 154, 4, 15, fill=gold_l, opacity=0.85, rot=-18)
    S.draw(ponytail, "ponytail", blur=0.4)

    # robe / teal feather mantle
    def robe_back(L):
        L.path("M 52 524 C 62 456 96 408 154 382 C 194 366 228 378 256 394 C 284 378 318 366 358 382 C 416 408 450 456 460 524 Z", fill=white)
        L.path("M 52 524 C 62 456 96 408 154 382 C 182 370 210 372 232 382 C 184 404 132 450 108 524 Z", fill=white_l, opacity=0.95)
        L.path("M 460 524 C 450 456 416 408 358 382 C 330 370 302 372 280 382 C 328 404 380 450 406 524 Z", fill=white_d, opacity=0.75)
        L.path("M 176 372 C 176 342 200 326 236 322 L 256 344 L 276 322 C 312 326 336 342 336 372 C 320 392 290 406 256 410 C 222 406 192 392 176 372 Z", fill=teal_d)
        L.path("M 186 368 C 196 342 222 332 246 334 L 256 358 L 266 334 C 290 332 316 342 326 368 C 308 384 284 394 256 396 C 228 394 204 384 186 368 Z", fill=teal)
    S.draw(robe_back, "robe_back", blur=0.5)

    plain_neck(S, skin, skin_sh, skin_dp, width=32)

    # bust: white robe with teal mantle lapels, feather-shaped trim, gold lines
    def bust(L):
        L.path("M 96 420 C 132 396 190 388 256 404 C 322 388 380 396 416 420 C 444 446 460 484 466 524 L 46 524 C 52 484 68 446 96 420 Z", fill=white)
        L.path("M 96 420 C 132 396 190 388 226 396 C 186 416 146 454 118 524 L 46 524 C 52 484 68 446 96 420 Z", fill=white_l, opacity=0.9)
        L.path("M 330 396 C 360 402 388 420 408 448 L 392 524 L 256 524 L 256 404 C 282 394 308 392 330 396 Z", fill=white_d, opacity=0.55)
        L.line(256, 470, 256, 524, white_d, sw=3.0, opacity=0.7)
        # teal lapels shaped like sweeping feathers/wings on the chest
        for s in (-1, 1):
            L.path(f"M 256 {468} C {256 + s * 18} 442 {256 + s * 40} 412 {256 + s * 66} 394 C {256 + s * 74} 422 {256 + s * 62} 464 {256 + s * 34} 494 "
                   f"C {256 + s * 24} 486 {256 + s * 12} 476 256 468 Z", fill=teal if s < 0 else teal_d)
            L.path(f"M 256 466 C {256 + s * 18} 440 {256 + s * 38} 414 {256 + s * 60} 398", fill=None, stroke=teal_h, sw=3.0, opacity=0.85 if s < 0 else 0.6)
            for k in range(3):
                L.path(f"M {256 + s * (16 + k * 12):.1f} {466 - k * 10:.1f} Q {256 + s * (34 + k * 10):.1f} {452 - k * 12:.1f} {256 + s * (50 + k * 6):.1f} {430 - k * 12:.1f}", fill=None, stroke=teal_d, sw=1.8, opacity=0.55)
            L.path(f"M {256 + s * 64} 398 C {256 + s * 70} 418 {256 + s * 62} 444 {256 + s * 48} 464", fill=None, stroke=gold, sw=2.8, opacity=0.9)
        # gold clasp with wind gem
        L.circle(256, 470, 15, fill=gold_d)
        L.circle(256, 470, 12, fill=gold)
        L.circle(256, 470, 8.4, fill=teal_d)
        L.circle(256, 470, 5.4, fill=teal_h)
        L.circle(254, 468, 2.0, fill="#ffffff", opacity=0.9)
        # flared white sleeve shoulders with teal cuffs
        for s in (-1, 1):
            cx = 256 + s * 152
            L.ellipse(cx, 442, 58, 36, fill=white_l, rot=s * 16)
            L.path(f"M {cx - s * 50:.1f} 432 Q {cx - s * 10:.1f} 408 {cx + s * 32:.1f} 414", fill=None, stroke=white_d, sw=2.8, opacity=0.8)
            L.path(f"M {cx - s * 46:.1f} 462 Q {cx:.1f} 482 {cx + s * 44:.1f} 454", fill=None, stroke=teal, sw=7.0, opacity=0.92)
            L.path(f"M {cx - s * 46:.1f} 459 Q {cx:.1f} 479 {cx + s * 44:.1f} 451", fill=None, stroke=gold, sw=2.2, opacity=0.85)
        # thin gold mantle trim across chest
        L.path("M 168 412 C 196 430 228 448 256 468 C 284 448 316 430 344 412", fill=None, stroke=gold, sw=2.4, opacity=0.8)
    S.draw(bust, "bust", blur=0.4)

    # white/teal scarf at the throat
    def scarf(L):
        L.path("M 192 358 C 208 384 234 396 256 400 C 278 396 304 384 320 358 C 330 372 326 398 302 414 C 284 426 268 432 256 436 C 244 432 228 426 210 414 C 186 398 182 372 192 358 Z", fill=teal)
        L.path("M 192 358 C 208 384 234 396 256 400 C 278 396 304 384 320 358 C 326 368 326 380 320 390 C 298 404 276 410 256 414 C 236 410 214 404 192 390 C 186 380 186 368 192 358 Z", fill=teal_l, opacity=0.9)
        L.path("M 196 362 C 212 386 236 398 256 402 C 276 398 300 386 316 362", fill=None, stroke="#e8fbf8", sw=2.8, opacity=0.9)
    S.draw(scarf, "scarf", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=112, jaw=0.92, chin=318, temple=65, cheek=61, jaw_w=38,
              blush="#ee9aa8", blush_op=0.30, eye_y=224, eye_d=33, side_shade=0.62)
    face_features(S, {"eye_y": 224, "eye_d": 33, "ew": 25, "eh": 14.0, "tilt": 2.0, "sharp": 0.8,
                      "iris": ("#2fa89a", "#a8f2e2", "#0e5650"), "pupil": "#062a28", "lash": lash, "white": "#fafaf6",
                      "brow_color": hair_d, "brow_style": "arch", "brow_thick": 3.6, "brow_slope": -1.4, "brow_lift": 1.0, "brow_len": 33,
                      "nose_style": "soft", "nose_y": 253, "nose_len": 9, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "smile", "mouth_y": 283, "mouth_w": 12.5, "mouth_dark": "#7a3e56", "lip_fill": "#cc7a90", "mouth_shadow": skin_sh, "mouth_lw": 2.6})

    # aqua-blonde bob hair with side-swept fringe
    def hair_front(L):
        L.path("M 178 238 C 162 196 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 196 336 238 C 328 210 316 184 294 166 C 278 156 266 150 256 148 C 240 154 220 166 204 184 C 192 200 182 218 178 238 Z", fill=hair_b)
        # side-swept fringe from left part toward the right temple
        L.path("M 238 148 C 264 142 294 152 316 172 C 334 190 342 216 340 258 C 336 232 324 208 304 190 C 282 172 258 162 234 164 C 214 172 200 190 192 214 C 190 190 204 162 238 148 Z", fill=hair_b)
        L.path("M 246 154 C 272 152 300 166 320 190 C 330 204 336 222 338 244 C 330 218 314 198 290 182 C 272 170 252 162 236 160 Z", fill=hair_l, opacity=0.92)
        L.path("M 226 160 C 248 156 276 164 298 180", fill=None, stroke=hair_d, sw=2.4, opacity=0.5)
        L.path("M 240 150 C 216 148 192 164 178 192 C 170 208 168 226 172 244 C 178 216 190 196 208 180 C 222 168 234 160 246 156 Z", fill=hair_b)
        # short windswept side locks flicking outward
        L.path("M 188 170 C 166 196 158 228 164 262 C 172 244 180 222 198 196 Z", fill=hair_b)
        L.path("M 324 170 C 348 194 358 226 352 262 C 342 242 332 222 312 198 Z", fill=hair_b)
        L.path("M 172 186 C 160 206 156 228 160 248", fill=None, stroke=hair_l, sw=4.0, opacity=0.85)
        L.path("M 338 184 C 352 204 356 226 352 246", fill=None, stroke=hair_l, sw=4.0, opacity=0.85)
        # wind-blown flyaway strands
        L.path("M 186 118 C 162 104 138 102 116 112", fill=None, stroke=hair_b, sw=3.4, opacity=0.9)
        L.path("M 172 142 C 152 134 134 138 118 150", fill=None, stroke=hair_l, sw=2.4, opacity=0.85)
        L.path("M 178 238 C 162 196 170 134 200 106 C 220 88 242 84 256 88 C 274 82 298 90 314 108 C 344 138 350 196 336 238", fill=None, stroke=hair_d, sw=2.6, opacity=0.62)
    S.draw(hair_front, "hair_front", blur=0.3)
    hair_shine(S, [("M 202 134 C 224 108 248 100 266 100", hair_h, 7.0, 0.9), ("M 274 102 C 296 110 312 126 324 148", hair_h, 5.6, 0.8),
                   ("M 332 180 C 346 200 352 224 350 246", hair_l, 3.6, 0.8), ("M 170 190 C 160 208 158 226 162 242", hair_l, 3.2, 0.8)])

    # gold sage circlet with feather/leaf motif + aqua gem
    def circlet(L):
        band = "M 190 178 C 206 160 232 152 256 152 C 280 152 306 160 322 178"
        L.path(band, fill=None, stroke="#4a3c14", sw=9.0)
        L.path(band, fill=None, stroke=gold, sw=5.6)
        L.path("M 192 174 C 208 158 232 150 256 150", fill=None, stroke=gold_l, sw=2.0, opacity=0.95)
        # leaves/feathers rising from the circlet
        for (lx, ly, ang, sc) in [(220, 162, -28, 1.0), (292, 162, 28, 1.0), (238, 154, -12, 0.8), (274, 154, 12, 0.8)]:
            a = math.radians(ang - 90)
            tipx, tipy = lx + math.cos(a) * 30 * sc, ly + math.sin(a) * 30 * sc
            nx, ny = -math.sin(a), math.cos(a)
            L.path(f"M {lx:.1f} {ly:.1f} Q {lx + math.cos(a) * 14 * sc + nx * 10 * sc:.1f} {ly + math.sin(a) * 14 * sc + ny * 10 * sc:.1f} {tipx:.1f} {tipy:.1f} "
                   f"Q {lx + math.cos(a) * 14 * sc - nx * 10 * sc:.1f} {ly + math.sin(a) * 14 * sc - ny * 10 * sc:.1f} {lx:.1f} {ly:.1f} Z", fill=teal_l if sc > 0.9 else gold_l, stroke="#2a3418", sw=1.8)
        # center setting with aqua gem
        L.poly([(256, 142), (270, 160), (256, 184), (242, 160)], fill=gold, stroke="#4a3c14", sw=2.2)
        L.poly([(256, 147), (264, 160), (256, 177), (248, 160)], fill="#2aa8a4")
        L.poly([(256, 147), (261, 160), (256, 177)], fill="#a8f2e8", opacity=0.9)
        L.circle(252, 156, 2.2, fill="#ffffff", opacity=0.95)
    S.draw(circlet, "circlet", blur=0.25)
    S.glow(256, 162, 48, 36, "#8fe8e0", inner=0.5, power=2.0, opacity=0.55)

    # floating gale tome + wind ribbons + feathers (lower right)
    def tome(L):
        tx, ty = 430, 400
        # wind ribbons rising from the book
        for (d, col, sw, op) in [("M 420 386 C 392 356 446 334 416 296 C 396 272 424 250 444 264", teal_h, 9.0, 0.32),
                                 ("M 420 386 C 396 356 444 336 418 298 C 400 274 426 254 444 266", "#ffffff", 2.8, 0.85),
                                 ("M 446 396 C 472 372 456 344 478 322 C 492 308 480 288 466 292", teal_h, 7.0, 0.28),
                                 ("M 446 396 C 470 372 458 346 478 324 C 490 310 482 294 468 296", "#e8fbf8", 2.2, 0.8)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # open book (tilted)
        L.path(f"M {tx - 58} {ty - 12} L {tx - 2} {ty - 24} L {tx + 50} {ty - 10} L {tx + 42} {ty + 42} L {tx - 4} {ty + 30} L {tx - 52} {ty + 46} Z", fill=teal_d, stroke="#0a1c22", sw=2.6)
        L.path(f"M {tx - 54} {ty - 12} C {tx - 36} {ty - 20} {tx - 18} {ty - 22} {tx - 2} {ty - 22} L {tx - 4} {ty + 26} C {tx - 18} {ty + 26} {tx - 34} {ty + 30} {tx - 48} {ty + 42} Z", fill="#bff2ee", stroke="#0a1c22", sw=2.2)
        L.path(f"M {tx - 2} {ty - 22} C {tx + 14} {ty - 20} {tx + 32} {ty - 16} {tx + 46} {ty - 10} L {tx + 40} {ty + 38} C {tx + 26} {ty + 32} {tx + 10} {ty + 28} {tx - 4} {ty + 26} Z", fill="#e4fbf8", stroke="#0a1c22", sw=2.2)
        L.line(tx - 2, ty - 22, tx - 4, ty + 26, "#0a1c22", sw=2.8)
        # runes & wind glyphs on pages
        for (rx, ry, rw) in [(tx - 42, ty - 4, 10), (tx - 40, ty + 8, 8), (tx - 36, ty + 20, 6), (tx + 14, ty - 8, 12), (tx + 18, ty + 4, 10), (tx + 14, ty + 16, 8), (tx + 12, ty + 26, 6)]:
            L.line(rx - rw, ry, rx + rw, ry + 2, teal, sw=2.0, opacity=0.8)
        # rising cyan glow from the pages
        for (gx, gy, gr, col, op) in [(tx - 14, ty - 38, 4.5, "#d8fbf8", 0.9), (tx + 10, ty - 52, 5.5, "#a8f2ee", 0.9), (tx + 28, ty - 34, 3.6, "#ffffff", 0.85),
                                      (tx - 34, ty - 28, 3.2, "#a8f2ee", 0.8), (tx + 2, ty - 74, 3.8, "#d8fbf8", 0.8), (tx + 44, ty - 20, 3.0, "#a8f2ee", 0.75)]:
            star4(L, gx, gy, gr, fill=col, opacity=op)
            L.circle(gx, gy, gr * 2.2, fill=col, opacity=op * 0.22)
    S.draw(tome, "tome", blur=0.35)

    # drifting feathers
    def feathers(L):
        for (x, y, ln, ang, c1, c2) in [(118, 372, 34, -28, teal_l, teal_h), (398, 232, 28, 24, "#ffffff", "#c8ecec"), (92, 250, 26, 20, teal_l, teal_h),
                                         (372, 132, 24, -18, "#ffffff", "#c8ecec"), (472, 340, 22, 40, teal_h, "#ffffff")]:
            a = math.radians(ang)
            dx, dy = math.cos(a) * ln, math.sin(a) * ln
            nx, ny = -math.sin(a) * ln * 0.3, math.cos(a) * ln * 0.3
            L.path(f"M {x - dx:.1f} {y - dy:.1f} Q {x + nx:.1f} {y + ny:.1f} {x + dx:.1f} {y + dy:.1f} Q {x - nx:.1f} {y - ny:.1f} {x - dx:.1f} {y - dy:.1f} Z", fill=c1, stroke="#1c3c40", sw=1.6)
            L.line(x - dx * 0.9, y - dy * 0.9, x + dx * 0.95, y + dy * 0.95, c2, sw=1.8, opacity=0.9)
    S.draw(feathers, "feathers", blur=0.35)

    rims(S, [([(46, 478), (56, 426), (94, 402), (148, 390)], "#d8fbf8", 3.6, 0.8),
             ([(194, 116), (172, 152), (158, 206), (152, 260)], "#e8ffff", 4.0, 0.8),
             ([(338, 160), (350, 212), (356, 268)], "#a8e8e4", 3.2, 0.65)])
    sparkles(S, [(112, 108, 6, 0.9), (404, 86, 5, 0.85), (446, 300, 4.5, 0.8), (64, 300, 4, 0.75), (360, 58, 4, 0.75)],
             color="#e8ffff", glow_color="#6fe0e0", dots=30, dot_colors=["#ffffff", "#bff4f0", "#8fe8e8"], seed=2113,
             avoid=lambda x, y: 175 < x < 340 and 120 < y < 400)
    S.glow(430, 380, 110, 110, "#6fe0e0", inner=0.45, power=2.2, opacity=0.32, mode="screen")
    S.glow(80, 280, 190, 250, "#58c8d0", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_wren", accent="#6fe0e0", vg=0.6, seed=2111)


# ============================================================================
# 12. CITADEL WARDEN - Warden Dori, dwarf matron in iron plate, fur ruff, braids
# ============================================================================
def portrait_citadel_warden():
    S = Scene("portrait_citadel_warden", W, H)
    portrait_bg(S, accent="#f0b050", seed=2201, mid="#181c2e", glow="#34405a", glow_y=205)
    hair_b, hair_l, hair_h, hair_d = "#8a94a6", "#c2ccd8", "#eef2f8", "#545e72"
    skin, skin_sh, skin_dp, skin_hi = "#eab08a", "#bf7e62", "#925848", "#ffd8b8"
    iron, iron_l, iron_h, iron_d = "#748296", "#a8b6c8", "#d8e2ee", "#3e4a5e"
    gold, gold_l, gold_d = "#d8a848", "#f8dc88", "#8a6424"
    slate, slate_l, slate_d = "#3a5068", "#5c7a98", "#1c2c40"
    fur, fur_l, fur_sh, fur_dp = "#ccd6e4", "#eef4fc", "#98aac2", "#7086a2"
    lash = "#2a1c12"
    P = dict(armor=iron, armor_l=iron_l, armor_h=iron_h, armor_d=iron_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=slate, cloth_l=slate_l, cloth_d=slate_d, cape="#2e3e54", cape_l="#4a607c", cape_d="#16202e", cape_trim=gold,
             emblem_col=gold_l, emblem_col2=gold, emblem_bg="#2a3648", emblem_bg2="#3c4c62")
    generic_bust(S, P, emblem="hammer", sash_side=-1, back_collar=True)

    # thick fur ruff over shoulders/upper chest
    def fur_ruff(L):
        rnd = random.Random(2211)
        puffs = []
        for i in range(30):
            t = (i + 0.5) / 30.0
            if 0.36 < t < 0.64:
                continue
            ang = lerp(math.radians(196), math.radians(344), t)
            cx = 256 + math.cos(ang) * 176
            cy = 392 + math.sin(ang) * 58
            r = rnd.uniform(22, 32)
            puffs.append((cx, cy, r, t))
        for (cx, cy, r, t) in puffs:
            L.circle(cx + 3, cy + 5, r, fill=fur_dp, opacity=0.85)
        for (cx, cy, r, t) in puffs:
            L.circle(cx, cy, r, fill=fur_sh)
    S.draw(fur_ruff, "fur_ruff_sh", blur=0.8)
    def fur_ruff_lit(L):
        rnd = random.Random(2211)
        for i in range(30):
            t = (i + 0.5) / 30.0
            if 0.36 < t < 0.64:
                continue
            ang = lerp(math.radians(196), math.radians(344), t)
            cx = 256 + math.cos(ang) * 176
            cy = 392 + math.sin(ang) * 58
            r = rnd.uniform(22, 32)
            lit = (1.0 - t) * 0.8 + 0.2
            L.circle(cx - 4, cy - 5, r * 0.8, fill=fur, opacity=0.6 + 0.35 * lit)
            if rnd.random() < 0.8:
                L.circle(cx - 7, cy - 9, r * 0.42, fill=fur_l, opacity=0.65 + 0.3 * lit)
        for _ in range(18):
            t = rnd.choice([rnd.uniform(0.02, 0.34), rnd.uniform(0.66, 0.98)])
            ang = lerp(math.radians(196), math.radians(344), t)
            cx = 256 + math.cos(ang) * 182
            cy = 396 + math.sin(ang) * 62
            ln = rnd.uniform(10, 18)
            L.path(f"M {cx:.1f} {cy:.1f} Q {cx + 3:.1f} {cy + ln * 0.6:.1f} {cx + rnd.uniform(-4, 6):.1f} {cy + ln:.1f}", fill=None, stroke=fur_l, sw=2.0, opacity=0.6)
    S.draw(fur_ruff_lit, "fur_ruff_lit", blur=1.2)

    # neck (short & sturdy for a dwarf)
    plain_neck(S, skin, skin_sh, skin_dp, width=40, top=296, bottom=400)

    # braided silver crown of hair behind the face
    def hair_back(L):
        L.path("M 178 232 C 164 194 170 140 198 112 C 218 94 242 90 256 94 C 270 90 294 94 314 112 C 342 140 348 194 334 232 Z", fill=hair_b)
        L.path("M 182 176 C 200 140 228 120 256 116 C 284 120 312 140 330 176 C 310 150 284 134 256 130 C 228 134 202 150 182 176 Z", fill=hair_l, opacity=0.9)
        # side hair covering ears down to jaw tufts
        L.path("M 182 196 C 170 218 166 246 172 272 C 178 288 190 296 198 292 C 190 268 190 240 198 216 Z", fill=hair_b)
        L.path("M 330 196 C 342 218 346 246 340 272 C 334 288 322 296 314 292 C 322 268 322 240 314 216 Z", fill=hair_b)
        L.path("M 184 206 C 174 226 172 248 176 266", fill=None, stroke=hair_l, sw=3.2, opacity=0.85)
        L.path("M 328 206 C 338 226 340 248 336 266", fill=None, stroke=hair_l, sw=3.0, opacity=0.75)
    S.draw(hair_back, "hair_back", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=114, jaw=1.02, chin=322, temple=73, cheek=70, jaw_w=46,
              blush="#d67a62", blush_op=0.30, eye_y=226, eye_d=34, side_shade=0.68)
    def extras(L):
        # laugh lines and forehead creases
        L.path("M 208 268 C 202 276 200 286 204 294", fill=None, stroke=skin_sh, sw=2.2, opacity=0.6)
        L.path("M 304 268 C 310 276 312 286 308 294", fill=None, stroke=skin_sh, sw=2.2, opacity=0.6)
        for (x0, y0, x1, y1) in [(224, 180, 248, 178), (264, 178, 288, 180), (232, 190, 252, 189), (260, 189, 280, 190)]:
            L.line(x0, y0, x1, y1, skin_sh, sw=2.0, opacity=0.55)
        # rosy nose & cheek glow
        L.ellipse(256, 250, 14, 9, fill="#e88a70", opacity=0.25)
    S.draw(extras, "extras", blur=0.4)
    face_features(S, {"eye_y": 226, "eye_d": 34, "ew": 24, "eh": 11.4, "tilt": 1.0, "sharp": 0.6,
                      "iris": ("#8a5a30", "#e0b068", "#4a2c14"), "pupil": "#1e120a", "lash": lash, "white": "#f8f2ea",
                      "brow_color": "#7e8898", "brow_style": "arch", "brow_thick": 6.4, "brow_slope": -0.8, "brow_lift": -0.5, "brow_len": 34, "brow_op": 0.95,
                      "nose_style": "soft", "nose_y": 256, "nose_len": 11, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "confident", "mouth_y": 287, "mouth_w": 13, "mouth_dark": "#6e3a30", "mouth_shadow": skin_sh, "mouth_lw": 2.9})
    # ear ring (screen-right)
    def earring(L):
        L.circle(332, 262, 8.0, fill=None, stroke=gold, sw=3.2)
        L.circle(332, 273, 3.6, fill=iron_h, stroke=gold_d, sw=1.6)
    S.draw(earring, "earring", blur=0.25)

    # front hair: braided crown across the hairline
    def hair_crown(L):
        pts = []
        for i in range(9):
            t = i / 8.0
            ang = math.pi + t * math.pi
            pts.append((256 + math.cos(ang) * 70, 180 + math.sin(ang) * 44 - 8))
        for i, (px, py) in enumerate(pts):
            L.ellipse(px + 2, py + 3, 16, 11, fill=hair_d, rot=(i - 4) * 16)
            L.ellipse(px, py, 14.5, 9.5, fill=hair_b, rot=(i - 4) * 16)
            L.ellipse(px - 2, py - 2.5, 8.5, 4.6, fill=hair_l, rot=(i - 4) * 16, opacity=0.9)
            L.path(f"M {px - 8:.1f} {py + 2:.1f} Q {px:.1f} {py + 7:.1f} {px + 8:.1f} {py + 3:.1f}", fill=None, stroke=hair_d, sw=1.8, opacity=0.55)
        # centre braid knot
        L.ellipse(256, 126, 20, 15, fill=hair_b, stroke=hair_d, sw=2.2)
        L.ellipse(252, 122, 10, 6, fill=hair_h, opacity=0.8)
    S.draw(hair_crown, "hair_crown", blur=0.3)
    hair_shine(S, [("M 198 150 C 222 128 246 118 256 116", hair_h, 4.0, 0.8), ("M 256 116 C 270 118 292 128 312 148", hair_l, 4.0, 0.75)])

    # two thick silver braids falling over the front of the shoulders
    def braids(L):
        for side, pts in [(-1, [(186, 300), (176, 332), (168, 364), (164, 398), (166, 432), (172, 466), (182, 496)]),
                          (1, [(326, 300), (336, 332), (344, 364), (348, 398), (346, 432), (340, 466), (330, 496)])]:
            for i in range(len(pts) - 1):
                x0, y0 = pts[i]
                x1, y1 = pts[i + 1]
                cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
                ang = math.degrees(math.atan2(y1 - y0, x1 - x0)) - 90
                lobe = -1 if i % 2 == 0 else 1
                rx, ry = 20.0 - i * 0.9, 16.5 - i * 0.4
                L.ellipse(cx, cy, rx + 2.5, ry + 2.5, fill=hair_d, rot=ang)
                L.ellipse(cx + lobe * 3, cy, rx, ry, fill=hair_b, rot=ang)
                L.ellipse(cx - 4 + lobe * 3, cy - 3, rx * 0.62, ry * 0.55, fill=hair_l, rot=ang, opacity=0.92)
                L.ellipse(cx - 7 + lobe * 3, cy - 6, rx * 0.28, ry * 0.25, fill=hair_h, rot=ang, opacity=0.85)
                L.path(f"M {cx - lobe * 11:.1f} {cy - 4:.1f} Q {cx + lobe * 2:.1f} {cy:.1f} {cx + lobe * 11:.1f} {cy + 6:.1f}", fill=None, stroke=hair_d, sw=2.2, opacity=0.55)
            # gold ring near the end + tuft
            ex, ey = pts[-1]
            L.ellipse(ex, ey - 4, 17, 6, fill=gold, stroke=gold_d, sw=2.2, rot=90)
            L.ellipse(ex, ey - 4, 17, 2.4, fill=gold_l, rot=90, opacity=0.85)
            L.path(f"M {ex - 12} {ey + 2} C {ex - 14} {ey + 20} {ex - 8} {ey + 30} {ex} {ey + 36} C {ex + 8} {ey + 30} {ex + 14} {ey + 20} {ex + 12} {ey + 2} Z", fill=hair_b, stroke=hair_d, sw=2.2)
            L.path(f"M {ex - 4} {ey + 6} C {ex - 5} {ey + 18} {ex - 2} {ey + 26} {ex} {ey + 32}", fill=None, stroke=hair_l, sw=2.4, opacity=0.85)
    S.draw(braids, "braids", blur=0.3)

    rims(S, [([(190, 118), (168, 150), (152, 204), (144, 258)], "#ffe0a0", 4.2, 0.8),
             ([(50, 478), (58, 424), (98, 392), (152, 390)], "#ffe8b8", 3.6, 0.85),
             ([(174, 380), (168, 420), (170, 456)], "#fff0d0", 3.0, 0.7),
             ([(334, 372), (342, 412), (338, 452)], "#ffcf80", 3.0, 0.7)])
    sparkles(S, [(108, 110, 6, 0.9), (404, 100, 5, 0.85), (446, 330, 4, 0.75), (62, 300, 4, 0.75), (352, 58, 4, 0.75)],
             color="#fff0cc", glow_color="#ffb860", dots=28, dot_colors=["#fff0cc", "#ffd890", "#ffffff"], seed=2213,
             avoid=lambda x, y: 175 < x < 340 and 130 < y < 400)
    S.glow(80, 280, 190, 250, "#ffb050", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_citadel_warden", accent="#f0b050", vg=0.62, seed=2211 - 10)


# ============================================================================
# 13. DARK MAGE - hooded caster, shadowed face, glowing violet eyes, violet flame
# ============================================================================
def portrait_dark_mage():
    S = Scene("portrait_dark_mage", W, H)
    portrait_bg(S, accent="#a06cff", seed=2301, mid="#120e26", deep="#06040f", glow="#2c2048", glow_y=205)
    hood, hood_l, hood_h, hood_d = "#1c1240", "#3a2a7c", "#5c48b0", "#0a061c"
    lining, lining_l = "#6a2c9c", "#a85ce0"
    skin, skin_sh, skin_dp, skin_hi = "#c8b8dc", "#9484b8", "#62548e", "#eee4fa"
    beard, beard_l, beard_d = "#c4c0dc", "#eeeaff", "#7c7898"
    silver, silver_l, silver_d = "#a8a4d4", "#e4e0ff", "#5e5a92"
    lash = "#0e0824"

    # background sigil arcs & floating runes
    def sigil(L):
        for (r, a0, a1, op) in [(214, -128, -84, 0.24), (214, -70, -24, 0.26), (214, 28, 84, 0.24), (214, 96, 148, 0.22)]:
            L.polyline(arc_pts(256, 236, r, a0, a1), stroke="#b48cff", sw=2.0, opacity=op)
        for k in range(16):
            a = k * math.tau / 16 + 0.2
            L.line(256 + math.cos(a) * 190, 236 + math.sin(a) * 190, 256 + math.cos(a) * 200, 236 + math.sin(a) * 200, "#c8a8ff", sw=1.8, opacity=0.3)
    S.draw(sigil, "sigil", blur=0.45, mode="screen")

    # deep hood (outer silhouette + inner void)
    def hood_back(L):
        # pointed cowl peak
        L.path("M 60 512 C 56 430 70 340 98 264 C 132 176 196 92 250 44 C 262 78 272 104 284 130 C 330 186 386 268 408 350 C 420 404 428 462 430 512 Z", fill=hood)
        # lit left plane
        L.path("M 60 512 C 56 430 70 340 98 264 C 132 176 196 92 250 44 C 230 104 196 176 172 254 C 146 330 128 420 122 512 Z", fill=hood_l, opacity=0.9)
        L.path("M 104 300 C 130 220 182 140 244 70 C 206 130 164 214 142 300 C 128 360 120 430 116 512 L 92 512 C 94 436 96 364 104 300 Z", fill=hood_h, opacity=0.45)
        # right shadow side
        L.path("M 430 512 C 428 462 420 404 408 350 C 386 268 330 186 284 130 C 316 200 350 286 370 364 C 384 418 394 468 396 512 Z", fill=hood_d, opacity=0.8)
        # inner hood void around the face
        L.path("M 154 404 C 140 330 162 236 202 174 C 222 142 242 122 256 114 C 270 122 290 142 310 174 C 350 236 372 330 358 404 C 330 452 294 470 256 472 C 218 470 182 452 154 404 Z", fill=hood_d)
        L.path("M 158 398 C 146 328 166 238 204 178 C 222 150 240 132 254 124 C 226 170 196 244 184 320 C 176 360 172 392 172 420 Z", fill=lining, opacity=0.35)
        # hood rim highlight
        L.path("M 98 264 C 132 176 196 92 250 44", fill=None, stroke=hood_h, sw=4.0, opacity=0.7)
        # embroidery runes along hood rim
        for (rx, ry, r) in [(128, 250, 5), (150, 200, 4.5), (182, 148, 4.5), (218, 100, 4), (352, 196, 4.5), (384, 254, 5), (400, 318, 4)]:
            L.poly([(rx, ry - r), (rx + r * 0.8, ry), (rx, ry + r), (rx - r * 0.8, ry)], fill=None, stroke=lining_l, sw=2.0, opacity=0.75)
    S.draw(hood_back, "hood_back", blur=0.5)

    # robe shoulders & mantle
    def robe(L):
        L.path("M 40 524 C 50 456 88 408 152 382 C 192 366 230 380 256 398 C 282 380 320 366 360 382 C 424 408 462 456 472 524 Z", fill=hood)
        L.path("M 40 524 C 50 456 88 408 152 382 C 180 370 208 372 230 384 C 182 406 130 452 104 524 Z", fill=hood_l, opacity=0.9)
        L.path("M 472 524 C 462 456 424 408 360 382 C 332 370 304 372 282 384 C 330 406 382 452 408 524 Z", fill=hood_d, opacity=0.82)
        # inner robe panel
        L.path("M 196 406 C 220 394 236 404 256 424 C 276 404 292 394 316 406 C 336 430 348 470 352 524 L 160 524 C 164 470 176 430 196 406 Z", fill="#2a1c5a")
        L.path("M 196 406 C 220 394 236 404 256 424 L 256 524 L 160 524 C 164 470 176 430 196 406 Z", fill="#3a2a7c", opacity=0.75)
        L.path("M 194 408 C 220 414 240 428 256 448 C 272 428 292 414 318 408", fill=None, stroke=lining_l, sw=3.4, opacity=0.9)
        L.path("M 190 426 C 216 436 238 448 256 468 C 274 448 296 436 322 426", fill=None, stroke=silver, sw=2.2, opacity=0.75)
        for k in range(4):
            yy = 474 + k * 12
            L.line(242, yy, 256, yy + 7, silver_l, sw=2.0, opacity=0.85)
            L.line(270, yy, 256, yy + 7, silver_l, sw=2.0, opacity=0.85)
        # hood drape / pointed cowl lapels over the chest
        L.path("M 152 382 C 182 370 214 376 238 398 C 222 424 214 458 212 524 L 160 524 C 150 472 144 424 152 382 Z", fill=hood_l, opacity=0.55)
        L.path("M 360 382 C 330 370 298 376 274 398 C 290 424 298 458 300 524 L 352 524 C 362 472 368 424 360 382 Z", fill=hood_d, opacity=0.6)
        L.path("M 238 398 C 222 424 214 458 212 524", fill=None, stroke=lining_l, sw=3.0, opacity=0.8)
        L.path("M 274 398 C 290 424 298 458 300 524", fill=None, stroke=lining, sw=2.8, opacity=0.75)
        # glowing eye amulet at the throat
        L.path("M 256 424 L 286 452 L 256 480 L 226 452 Z", fill=silver_d, stroke=silver_l, sw=3.0)
        L.path("M 232 452 Q 256 434 280 452 Q 256 470 232 452 Z", fill="#2a1458")
        L.circle(256, 452, 7.6, fill="#b478ff")
        L.circle(256, 452, 4.4, fill="#f0dcff")
        L.circle(254, 450, 1.8, fill="#ffffff", opacity=0.95)
    S.draw(robe, "robe", blur=0.45)

    # face in the hood shadow: lower face, glowing eyes, gaunt nose, smirk, goatee
    def face(L):
        # lower face in shadow
        L.path("M 196 236 C 204 280 226 314 256 328 C 286 314 308 280 316 236 C 310 268 288 292 256 296 C 224 292 202 268 196 236 Z", fill=skin_sh, opacity=0.95)
        L.path("M 214 250 C 214 288 232 314 256 326 C 280 314 298 288 298 250 C 290 278 276 296 256 300 C 236 296 222 278 214 250 Z", fill=skin, opacity=0.92)
        L.path("M 288 262 C 292 284 280 306 258 324 C 276 308 292 288 296 264 Z", fill=skin_sh, opacity=0.8)
        # deep shadow over brow & upper face
        L.path("M 190 200 C 210 186 302 186 322 200 L 322 244 C 302 232 286 228 256 234 C 226 228 210 232 190 244 Z", fill="#48386c", opacity=0.55)
        # forehead highlight under the hood
        L.ellipse(250, 190, 30, 14, fill=skin_hi, opacity=0.28, rot=-6)
    S.draw(face, "face_lower", blur=1.6)

    def features(L):
        # glowing violet eyes set in the shadow
        for (ex, s) in [(223, -1), (289, 1)]:
            L.ellipse(ex, 226, 25, 12, fill="#1c1238", opacity=0.55, rot=s * 5)
            draw_eye(L, ex, 226, s, "#7a4cd8", "#e4d0ff", "#2a1458", lash="#0c0820", ew=24, eh=11.6, tilt=2.8, sharp=1.8, pupil="#1a0c3a", white="#e4dcf4", glow_eye="#d08cff", iris_r=11.6)
            draw_brow(L, ex, 226, s, "#7e769c", style="fierce", thick=5.0, slope=-3.0, length=38, lift=-4.0)
        # gaunt nose & thin smirk
        draw_nose(L, 256, 254, shadow="#4e3e7c", highlight=skin_hi, len=12, style="gaunt")
        L.path("M 234 288 Q 256 282 280 286", fill=None, stroke="#3a2456", sw=3.0)
        L.path("M 280 286 Q 286 288 286 293", fill=None, stroke="#3a2456", sw=2.2)
        L.path("M 240 294 Q 256 298 272 293", fill=None, stroke=skin_dp, sw=2.0, opacity=0.7)
        L.line(230, 278, 224, 290, "#5c4a8c", sw=2.0, opacity=0.55)
        L.line(282, 278, 288, 288, "#5c4a8c", sw=2.0, opacity=0.55)
    S.draw(features, "features", blur=0.2)
    S.glow(223, 226, 32, 24, "#a86cff", inner=0.8, power=2.0, opacity=0.75, mode="screen")
    S.glow(289, 226, 32, 24, "#a86cff", inner=0.8, power=2.0, opacity=0.75, mode="screen")

    # long silver goatee & thin moustache
    def goatee(L):
        L.path("M 232 296 C 244 302 250 310 250 322 C 246 344 244 366 252 392 C 260 370 264 350 264 330 C 270 334 276 340 280 348 C 278 322 270 304 256 298 C 248 298 240 298 232 296 Z", fill=beard)
        L.path("M 240 300 C 252 306 258 320 256 344 C 254 360 254 372 252 384 C 250 360 250 332 244 310 Z", fill=beard_l, opacity=0.9)
        L.path("M 262 304 C 270 314 274 326 276 340", fill=None, stroke=beard_d, sw=2.4, opacity=0.7)
        L.path("M 250 318 C 248 342 248 364 252 386", fill=None, stroke=beard_d, sw=2.0, opacity=0.6)
        # thin moustache
        L.path("M 222 280 C 234 272 246 274 256 280 C 266 274 278 272 290 280 C 280 280 268 280 256 286 C 244 280 232 280 222 280 Z", fill=beard, opacity=0.95)
        # side wisps
        L.path("M 202 286 C 198 310 202 332 212 350", fill=None, stroke=beard, sw=5.0, opacity=0.85)
        L.path("M 310 286 C 314 310 310 332 300 350", fill=None, stroke=beard, sw=5.0, opacity=0.85)
    S.draw(goatee, "goatee", blur=0.35)

    # hood rim over brow
    def hood_rim(L):
        L.path("M 160 330 C 154 276 174 214 208 168 C 224 146 242 128 256 118 C 270 128 288 146 304 168 C 338 214 358 276 352 330", fill=None, stroke=lining_l, sw=3.6, opacity=0.8)
        L.path("M 166 300 C 170 250 190 194 224 152", fill=None, stroke=hood_h, sw=3.0, opacity=0.65)
        # small rune gems on the hood rim
        for (rx, ry, r) in [(186, 196, 5), (326, 196, 5), (256, 118, 6)]:
            L.poly([(rx, ry - r), (rx + r * 0.8, ry), (rx, ry + r), (rx - r * 0.8, ry)], fill=lining_l, opacity=0.9)
    S.draw(hood_rim, "hood_rim", blur=0.5, mode="screen")

    # raised skeletal hand + violet flame (lower right, in front)
    def hand_flame(L):
        # bell sleeve with ragged cuff
        L.path("M 512 524 C 488 484 462 462 430 456 L 398 470 L 410 486 L 392 498 L 412 508 L 398 524 Z", fill=hood)
        L.path("M 512 524 C 488 484 462 462 430 456 L 416 462 C 446 470 470 492 492 524 Z", fill=hood_l, opacity=0.85)
        L.polyline([(398, 470), (410, 486), (392, 498), (412, 508), (398, 524)], stroke=lining_l, sw=3.0, opacity=0.85)
        # bony pale hand rising from the cuff, fingers spread
        hx, hy = 402, 438
        L.path("M 382 462 C 388 446 398 436 408 432 L 424 446 C 418 458 408 466 396 472 Z", fill=skin_sh)
        L.path("M 386 458 C 392 444 400 436 408 434 L 420 446 C 414 456 406 462 396 466 Z", fill=skin)
        # fingers
        for (fx, fy, ang, ln) in [(398, 436, -108, 34), (406, 430, -92, 40), (414, 432, -76, 38), (421, 438, -58, 30), (386, 446, -140, 24)]:
            a = math.radians(ang)
            ex, ey = fx + math.cos(a) * ln, fy + math.sin(a) * ln
            L.line(fx, fy, ex, ey, "#2a1c50", sw=10.0)
            L.line(fx, fy, ex, ey, skin_sh, sw=7.0)
            L.line(fx - 1.4, fy - 1.0, ex - 1.4, ey, skin_hi, sw=1.8, opacity=0.6)
            L.circle(ex, ey, 4.6, fill=skin_sh, stroke="#2a1c50", sw=2.0)
        # palm highlight
        L.ellipse(405, 442, 9, 11, fill=skin, opacity=0.85)
        # violet flame hovering above the palm
        fx, fy = 414, 368
        L.path(f"M {fx} {fy - 46} C {fx - 24} {fy - 14} {fx - 22} {fy + 20} {fx} {fy + 36} C {fx + 22} {fy + 20} {fx + 24} {fy - 14} {fx} {fy - 46} Z", fill="#7a3ce0", opacity=0.85)
        L.path(f"M {fx + 2} {fy - 30} C {fx - 14} {fy - 6} {fx - 12} {fy + 16} {fx + 2} {fy + 28} C {fx + 14} {fy + 14} {fx + 14} {fy - 8} {fx + 2} {fy - 30} Z", fill="#c07cff")
        L.path(f"M {fx + 3} {fy - 12} C {fx - 5} {fy + 2} {fx - 4} {fy + 14} {fx + 3} {fy + 22} C {fx + 9} {fy + 12} {fx + 9} {fy} {fx + 3} {fy - 12} Z", fill="#f0dcff")
        L.path(f"M {fx - 18} {fy - 22} C {fx - 30} {fy - 30} {fx - 36} {fy - 18} {fx - 28} {fy - 8} C {fx - 30} {fy - 20} {fx - 24} {fy - 24} {fx - 18} {fy - 22} Z", fill="#c07cff", opacity=0.85)
        # rising sparks
        rnd = random.Random(2303)
        for _ in range(14):
            px = fx + rnd.gauss(0, 20)
            py = fy - rnd.uniform(10, 76)
            L.circle(px, py, rnd.uniform(1.2, 3.0), fill=rnd.choice(["#e4c8ff", "#c07cff", "#fff0ff"]), opacity=rnd.uniform(0.45, 0.9))
    S.draw(hand_flame, "hand_flame", blur=0.4)
    S.glow(414, 372, 70, 78, "#a45cff", inner=0.7, power=1.9, opacity=0.75, mode="screen")
    S.glow(414, 376, 28, 34, "#f0dcff", inner=0.9, power=2.2, opacity=0.75, mode="screen")
    S.glow(256, 452, 44, 36, "#b478ff", inner=0.6, power=2.0, opacity=0.65, mode="screen")

    rims(S, [([(104, 280), (128, 196), (186, 108), (240, 54)], "#b48cff", 4.2, 0.8),
             ([(64, 500), (68, 430), (84, 350), (110, 280)], "#9a78ff", 3.6, 0.6),
             ([(250, 46), (262, 80), (272, 104)], "#e0c8ff", 3.2, 0.75)])
    sparkles(S, [(100, 122, 5.5, 0.85), (398, 120, 5, 0.85), (80, 360, 4, 0.75), (458, 248, 4, 0.75), (340, 70, 4, 0.75)],
             color="#f0dcff", glow_color="#a86cff", dots=28, dot_colors=["#f0dcff", "#c89cff", "#ffffff", "#a86cff"], seed=2313,
             avoid=lambda x, y: 185 < x < 330 and 130 < y < 420)
    S.glow(414, 372, 170, 180, "#9a5cff", inner=0.38, power=2.2, opacity=0.26, mode="screen")
    return portrait_finish(S, "portrait_dark_mage", accent="#a06cff", vg=0.66, seed=2311)


def tusk(L, x, y, w, h, lean=0.0, fill="#efe6cc", shade="#b8a888", stroke="#2a1c10", sw=2.4, flip=1):
    """Upward ivory tusk rooted at (x, y); tip at (x + lean, y - h)."""
    L.path(f"M {x - w * 0.5:.1f} {y:.1f} C {x - w * 0.6 + lean * 0.3:.1f} {y - h * 0.45:.1f} {x + lean * 0.7 - w * 0.2:.1f} {y - h * 0.8:.1f} {x + lean:.1f} {y - h:.1f} "
           f"C {x + lean * 0.7 + w * 0.3:.1f} {y - h * 0.7:.1f} {x + w * 0.65 + lean * 0.3:.1f} {y - h * 0.4:.1f} {x + w * 0.5:.1f} {y:.1f} Z", fill=fill, stroke=stroke, sw=sw)
    L.path(f"M {x - w * 0.3:.1f} {y - 2:.1f} C {x - w * 0.3 + lean * 0.3:.1f} {y - h * 0.45:.1f} {x + lean * 0.7 - w * 0.1:.1f} {y - h * 0.75:.1f} {x + lean:.1f} {y - h:.1f}", fill=None, stroke=shade, sw=max(1.4, w * 0.16), opacity=0.8)


# ============================================================================
# 14. BRIGAND - green-skinned raider, topknot, scar, leather & iron, axe
# ============================================================================
def portrait_brigand():
    S = Scene("portrait_brigand", W, H)
    portrait_bg(S, accent="#e07a40", seed=2401, mid="#161a24", glow="#3a2e3a", glow_y=205)
    skin, skin_sh, skin_dp, skin_hi = "#7c9c4c", "#587638", "#3a5028", "#aac672"
    hair_b, hair_l, hair_d = "#2a2420", "#4c3e34", "#120e0c"
    leather, leather_l, leather_d = "#5c3e28", "#8c6646", "#33200f"
    iron, iron_l, iron_h, iron_d = "#6e7682", "#9ea8b4", "#d0d8e2", "#3a404a"
    fur, fur_l, fur_sh = "#8a7a66", "#b4a288", "#5e5244"
    bone, bone_l = "#efe6cc", "#fff8e4"
    lash = "#141a0c"

    # ragged fur/leather back
    def back(L):
        L.path("M 40 524 C 50 456 88 406 152 380 C 192 364 228 376 256 396 C 284 376 320 364 360 380 C 424 406 462 456 472 524 Z", fill=leather_d)
        rnd = random.Random(2402)
        for i in range(18):
            t = (i + 0.5) / 18.0
            ang = lerp(math.radians(190), math.radians(350), t)
            cx = 256 + math.cos(ang) * 186
            cy = 398 + math.sin(ang) * 62
            r = rnd.uniform(20, 30)
            L.circle(cx + 3, cy + 5, r, fill=fur_sh)
            L.circle(cx, cy, r, fill=fur)
            if rnd.random() < 0.7:
                L.circle(cx - 5, cy - 6, r * 0.5, fill=fur_l, opacity=0.8)
    S.draw(back, "fur_back", blur=0.6)

    # big notched axe behind right shoulder
    def axe(L):
        # wooden haft
        L.line(300, 524, 462, 96, "#150e0a", sw=13.0)
        L.line(300, 524, 462, 96, "#6e4a2c", sw=8.4)
        L.line(297, 524, 459, 96, "#a87a4e", sw=2.0, opacity=0.85)
        for t in (0.3, 0.62):
            x, y = lerp(300, 462, t), lerp(524, 96, t)
            L.rect(x - 5, y - 5, 15, 9, fill=leather_d, stroke="#150e0a", sw=1.8)
        # huge notched iron axe head
        L.path("M 446 112 C 486 112 512 142 506 196 C 502 226 482 246 452 248 C 470 222 474 190 462 164 C 454 146 444 134 432 128 Z", fill=iron, stroke="#10141c", sw=2.8)
        L.path("M 448 118 C 482 120 504 146 500 192 C 497 218 480 238 456 242 C 470 216 472 184 460 158 Z", fill=iron_l, opacity=0.85)
        L.path("M 500 150 C 510 172 510 206 492 232", fill=None, stroke=iron_h, sw=3.4, opacity=0.85)
        # notch in the blade edge
        L.poly([(504, 186), (488, 196), (504, 206)], fill="#2a2e38")
        L.path("M 438 126 C 448 140 460 160 466 186", fill=None, stroke=iron_d, sw=3.2, opacity=0.7)
        L.circle(460, 140, 5.0, fill=iron_d)
        L.circle(470, 164, 5.0, fill=iron_d)
    S.draw(axe, "axe", blur=0.35)

    # bare green shoulders + leather harness
    def bust(L):
        L.path("M 60 524 C 70 456 104 410 158 386 C 194 372 228 382 256 400 C 284 382 318 372 354 386 C 408 410 442 456 452 524 Z", fill=skin)
        L.path("M 60 524 C 70 456 104 410 158 386 C 182 376 206 376 226 384 C 180 406 134 452 110 524 Z", fill=skin_hi, opacity=0.55)
        L.path("M 452 524 C 442 456 408 410 354 386 C 330 376 306 376 286 384 C 332 406 378 452 402 524 Z", fill=skin_sh, opacity=0.8)
        # muscle shading lines
        for d in ["M 150 430 C 140 456 134 486 132 524", "M 362 430 C 372 456 378 486 380 524", "M 206 398 C 222 420 232 450 236 480", "M 306 398 C 290 420 280 450 276 480"]:
            L.path(d, fill=None, stroke=skin_dp, sw=2.6, opacity=0.55)
        # leather harness: diagonal chest strap & belt
        L.path("M 160 392 L 190 384 L 360 524 L 326 524 Z", fill=leather, stroke="#150e0a", sw=2.4)
        L.path("M 160 392 L 172 389 L 340 524 L 326 524 Z", fill=leather_l, opacity=0.85)
        for k in range(5):
            t = (k + 0.6) / 6.0
            x, y = lerp(172, 336, t), lerp(392, 516, t)
            L.circle(x, y, 4.0, fill=iron_l, opacity=0.9)
        L.path("M 110 470 C 170 452 340 452 402 470 L 396 500 C 336 484 176 484 116 500 Z", fill=leather, stroke="#150e0a", sw=2.4)
        L.path("M 112 472 C 172 456 338 456 400 472", fill=None, stroke=leather_l, sw=2.4, opacity=0.85)
        L.poly([(226, 462), (286, 462), (282, 492), (256, 504), (230, 492)], fill=iron, stroke="#10141c", sw=2.6)
        L.poly([(236, 468), (276, 468), (272, 486), (256, 494), (240, 486)], fill=iron_l)
        # iron shoulder pad on screen-left with spikes + straps
        L.path("M 40 470 C 48 414 92 382 152 378 C 174 378 190 390 194 410 C 156 416 128 440 116 478 C 106 500 72 498 40 470 Z", fill=iron, stroke="#10141c", sw=2.8)
        L.path("M 40 470 C 48 414 92 382 152 378 C 166 378 178 384 186 396 C 142 398 100 424 82 470 C 72 486 58 486 40 470 Z", fill=iron_l, opacity=0.9)
        L.path("M 54 470 C 68 432 98 406 144 394", fill=None, stroke=iron_h, sw=3.2, opacity=0.85)
        L.poly([(76, 396), (62, 344), (94, 376)], fill=iron_l, stroke="#10141c", sw=2.6)
        L.poly([(108, 380), (110, 330), (126, 376)], fill=iron, stroke="#10141c", sw=2.6)
        L.poly([(140, 374), (158, 334), (160, 380)], fill=iron, stroke="#10141c", sw=2.6)
        for (rx, ry) in [(100, 410), (146, 392), (78, 452), (128, 442)]:
            L.circle(rx, ry, 4.6, fill=iron_d)
            L.circle(rx - 1.2, ry - 1.2, 1.8, fill=iron_h, opacity=0.85)
        # raw leather shoulder pad on screen-right
        L.path("M 470 470 C 462 418 424 386 366 380 C 346 380 330 390 326 408 C 362 414 388 438 398 474 C 406 496 440 498 470 470 Z", fill=leather, stroke="#150e0a", sw=2.8)
        L.path("M 470 470 C 462 418 424 386 366 380 C 352 380 340 386 332 396 C 372 400 410 424 428 466 C 436 482 452 486 470 470 Z", fill=leather_l, opacity=0.75)
        L.path("M 454 462 C 440 432 412 408 370 396", fill=None, stroke="#c89868", sw=2.8, opacity=0.75)
        for k in range(3):
            L.line(372 + k * 16, 398 + k * 4, 364 + k * 16, 420 + k * 8, leather_d, sw=2.4, opacity=0.8)
        # tooth necklace
        L.path("M 204 386 C 220 414 240 426 256 430 C 272 426 292 414 308 386", fill=None, stroke=leather_d, sw=2.8)
        for (tx, ty, s, l) in [(222, 404, 8, 20), (238, 416, 9, 24), (256, 422, 10, 26), (274, 416, 9, 24), (290, 404, 8, 20)]:
            L.poly([(tx - s * 0.5, ty), (tx + s * 0.5, ty), (tx + l * 0.12, ty + l), (tx - l * 0.12, ty + l)], fill=bone, stroke="#3a3020", sw=1.8)
            L.line(tx - 1.4, ty + 4, tx - 0.6, ty + l - 4, bone_l, sw=1.4, opacity=0.8)
    S.draw(bust, "bust", blur=0.4)

    # thick green neck
    def neck(L):
        L.path("M 216 296 L 216 356 C 222 388 238 402 256 406 C 274 402 290 388 296 356 L 296 296 Z", fill=skin)
        L.path("M 216 296 L 216 336 C 226 356 240 362 256 362 C 272 362 286 356 296 336 L 296 296 Z", fill=skin_sh, opacity=0.9)
    S.draw(neck, "neck", blur=0.4)

    # brutish face
    def face(L):
        L.path(face_path(cx=CX, top=104, jaw=1.16, chin=332, temple=74, cheek=71, jaw_w=53), fill=skin)
        # heavy brow shadow
        L.path("M 186 204 C 210 190 302 190 326 204 L 326 228 C 300 214 282 212 256 214 C 230 212 212 214 186 228 Z", fill=skin_sh, opacity=0.75)
        L.path("M 188 160 C 206 216 214 270 246 324 C 222 314 200 286 190 250 C 182 216 182 186 188 160 Z", fill=skin_hi, opacity=0.4)
        L.path("M 322 158 C 330 202 328 254 302 298 C 292 316 276 328 260 334 C 290 326 310 300 320 264 C 328 228 330 192 322 158 Z", fill=skin_sh, opacity=0.8)
        # cheek hollows & forehead ridges
        L.line(198, 260, 216, 274, skin_dp, sw=3.0, opacity=0.6)
        L.line(314, 260, 296, 274, skin_dp, sw=3.0, opacity=0.6)
        for (x0, y0, x1, y1) in [(226, 180, 250, 176), (262, 176, 286, 180), (232, 188, 280, 186)]:
            L.line(x0, y0, x1, y1, skin_dp, sw=2.4, opacity=0.6)
        # scar across the left brow & cheek (screen-left)
        L.path("M 192 196 L 206 222 L 198 240 L 214 268", fill=None, stroke="#c08878", sw=3.0, opacity=0.85)
        L.path("M 194 196 L 208 222 L 200 240 L 216 268", fill=None, stroke="#5a3a2c", sw=1.4, opacity=0.7)
        # lower jaw stubble spots
        rnd = random.Random(2403)
        for _ in range(22):
            x = rnd.uniform(196, 316)
            y = rnd.uniform(280, 326)
            L.circle(x, y, rnd.uniform(0.8, 1.6), fill=skin_dp, opacity=0.5)
    S.draw(face, "face", blur=0.45)
    def features(L):
        # small fierce eyes under heavy brow
        draw_eye(L, 219, 226, -1, "#d8a838", "#ffe88c", "#6a4414", lash="#10160a", ew=22, eh=9.0, tilt=1.4, sharp=2.0, pupil="#1c1004", iris_r=7.6, white="#f0ead8")
        draw_eye(L, 293, 226, 1, "#d8a838", "#ffe88c", "#6a4414", lash="#10160a", ew=22, eh=9.0, tilt=1.4, sharp=2.0, pupil="#1c1004", iris_r=7.6, white="#f0ead8")
        # heavy dark-green brows
        L.path("M 192 205 Q 210 192 238 202 L 238 214 Q 212 206 194 216 Z", fill="#243416", stroke="#141a0c", sw=2.0)
        L.path("M 320 205 Q 302 192 274 202 L 274 214 Q 300 206 318 216 Z", fill="#243416", stroke="#141a0c", sw=2.0)
        # broad flat nose
        L.path("M 240 236 C 244 226 268 226 272 236 C 280 248 286 258 278 266 C 268 272 262 266 256 266 C 250 266 244 272 234 266 C 226 258 232 248 240 236 Z", fill=skin_sh)
        L.path("M 244 236 C 248 230 264 230 268 236 C 272 242 268 250 256 250 C 244 250 240 242 244 236 Z", fill=skin_hi, opacity=0.55)
        L.ellipse(244, 263, 5.2, 3.2, fill=skin_dp, opacity=0.85)
        L.ellipse(268, 263, 5.2, 3.2, fill=skin_dp, opacity=0.85)
        # wide scowling mouth with lower tusks
        L.path("M 222 296 C 236 286 248 288 256 290 C 264 288 276 286 290 296 C 280 302 268 302 256 300 C 244 302 232 302 222 296 Z", fill="#1e2a12")
        L.path("M 224 295 C 238 300 246 300 256 299 C 266 300 274 300 288 295", fill=None, stroke="#10160a", sw=2.6)
        tusk(L, 234, 300, 13, 22, lean=-4, fill=bone, shade="#b8a888")
        tusk(L, 278, 300, 13, 22, lean=4, fill=bone, shade="#b8a888")
        L.path("M 232 308 Q 256 314 280 308", fill=None, stroke=skin_dp, sw=2.6, opacity=0.7)
        # ear with iron ring (screen-right)
        L.path("M 328 228 C 344 218 352 238 346 262 C 342 274 334 278 328 270 Z", fill=skin_sh, stroke="#141a0c", sw=2.2)
        L.circle(342, 276, 6.5, fill=None, stroke=iron_l, sw=3.0)
    S.draw(features, "features", blur=0.2)

    # dark topknot + stubble crown
    def hair(L):
        L.path("M 188 196 C 180 170 190 140 206 124 C 222 110 240 104 256 104 C 274 104 294 112 308 128 C 322 144 330 172 322 198 C 316 174 302 156 284 146 C 268 138 246 138 228 148 C 210 158 196 176 188 196 Z", fill="#3a4e26", opacity=0.55)
        # topknot
        L.path("M 244 110 C 232 82 240 52 262 38 C 280 28 300 34 308 50 C 292 48 278 56 272 72 C 268 86 270 100 276 114 C 262 108 252 108 244 110 Z", fill=hair_b, stroke="#0c0a08", sw=2.6)
        L.path("M 252 96 C 246 76 254 52 272 42 C 286 36 298 40 302 48 C 286 48 274 58 268 76 C 266 86 268 96 270 104 Z", fill=hair_l, opacity=0.85)
        L.path("M 270 96 C 278 86 290 80 302 82", fill=None, stroke=hair_l, sw=2.2, opacity=0.7)
        L.ellipse(264, 108, 15, 7, fill=leather_d, stroke="#0c0a08", sw=2.2, rot=-12)
        L.circle(264, 108, 4.0, fill=iron_l)
    S.draw(hair, "hair", blur=0.35)

    rims(S, [([(60, 508), (70, 444), (104, 400), (156, 382)], "#ffb060", 4.0, 0.8),
             ([(188, 150), (176, 190), (180, 230)], "#ffc070", 3.8, 0.75),
             ([(506, 150), (508, 196), (490, 232)], "#ffd890", 3.6, 0.8),
             ([(456, 462), (440, 430), (408, 406)], "#ffb060", 3.0, 0.6)])
    sparkles(S, [(100, 110, 5.5, 0.85), (398, 76, 5, 0.85), (444, 300, 4, 0.75), (64, 300, 4, 0.75), (356, 58, 4, 0.75)],
             color="#ffe0b0", glow_color="#ff8a4a", dots=28, dot_colors=["#ffe0b0", "#ffb070", "#ff7a4a", "#ffffff"], seed=2413,
             avoid=lambda x, y: 170 < x < 340 and 90 < y < 420)
    S.glow(76, 270, 200, 260, "#ff8a40", inner=0.38, power=2.2, opacity=0.26, mode="screen")
    return portrait_finish(S, "portrait_brigand", accent="#e07a40", vg=0.64, seed=2411)


# ============================================================================
# 15. ORC CHIEFTAIN - hulking orc boss, huge tusks, war paint, bone necklace
# ============================================================================
def portrait_orc_chieftain():
    S = Scene("portrait_orc_chieftain", W, H)
    portrait_bg(S, accent="#e85a2a", seed=2501, mid="#181420", glow="#3c2424", glow_y=205)
    skin, skin_sh, skin_dp, skin_hi = "#7c9846", "#566e34", "#344a24", "#a8c46e"
    hair_b, hair_l, hair_d = "#201c20", "#40383e", "#0c0a0c"
    iron, iron_l, iron_h, iron_d = "#4c5464", "#7c88a0", "#b4c0d4", "#222834"
    fur, fur_l, fur_sh = "#6e5e4c", "#98866c", "#463c30"
    bone, bone_l = "#e6d8b4", "#fbf2d8"
    red = "#b83a2a"
    lash = "#10160a"

    def back(L):
        # huge fur mantle
        L.path("M 12 524 C 22 446 64 392 140 366 C 186 350 228 370 256 394 C 284 370 326 350 372 366 C 448 392 490 446 500 524 Z", fill="#1e1a22")
        rnd = random.Random(2502)
        for i in range(26):
            t = (i + 0.5) / 26.0
            ang = lerp(math.radians(186), math.radians(354), t)
            cx = 256 + math.cos(ang) * 222
            cy = 392 + math.sin(ang) * 66
            r = rnd.uniform(24, 36)
            L.circle(cx + 3, cy + 5, r, fill=fur_sh)
            L.circle(cx, cy, r, fill=fur)
            if rnd.random() < 0.75:
                L.circle(cx - 6, cy - 7, r * 0.5, fill=fur_l, opacity=0.8)
    S.draw(back, "fur_back", blur=0.6)

    # giant double-bitted war-axe slung behind left shoulder (screen-left)
    def axe(L):
        # shaft running diagonally from behind pauldron (198, 524) into the axe socket center (94, 200)
        L.line(198, 524, 86, 174, "#120c0c", sw=14.0)
        L.line(198, 524, 86, 174, "#5a4636", sw=9.0)
        L.line(195, 524, 83, 174, "#9a8262", sw=2.2, opacity=0.85)
        # local frame anchored on shaft at (94, 200): u along shaft upward, n perpendicular right
        cx, cy = 94.0, 200.0
        ux, uy = -0.301, -0.954
        nx, ny = 0.954, -0.301
        def P(a, p):
            return (cx + ux * a + nx * p, cy + uy * a + ny * p)
        def pstr(a, p):
            x, y = P(a, p)
            return f"{x:.1f} {y:.1f}"
        # left broad axe blade radiating solidly from the central socket
        d_left = (f"M {pstr(24, -10)} C {pstr(42, -34)} {pstr(54, -56)} {pstr(58, -72)} "
                  f"C {pstr(26, -86)} {pstr(-24, -86)} {pstr(-62, -68)} "
                  f"C {pstr(-54, -50)} {pstr(-40, -32)} {pstr(-24, -10)} Z")
        L.path(d_left, fill=iron, stroke="#0c1018", sw=2.8)
        d_left_hi = (f"M {pstr(48, -62)} C {pstr(22, -76)} {pstr(-20, -76)} {pstr(-52, -60)} "
                     f"C {pstr(-34, -46)} {pstr(-22, -36)} {pstr(-16, -24)} "
                     f"L {pstr(16, -24)} C {pstr(24, -38)} {pstr(36, -50)} {pstr(48, -62)} Z")
        L.path(d_left_hi, fill=iron_l, opacity=0.85)
        L.path(f"M {pstr(52, -70)} C {pstr(22, -83)} {pstr(-22, -83)} {pstr(-56, -66)}", fill=None, stroke=iron_h, sw=3.2, opacity=0.88)
        # right axe blade radiating solidly from the central socket (clear of left ear)
        d_right = (f"M {pstr(24, 10)} C {pstr(36, 28)} {pstr(44, 44)} {pstr(46, 54)} "
                   f"C {pstr(18, 64)} {pstr(-18, 64)} {pstr(-48, 52)} "
                   f"C {pstr(-42, 38)} {pstr(-34, 24)} {pstr(-24, 10)} Z")
        L.path(d_right, fill=iron, stroke="#0c1018", sw=2.8)
        d_right_hi = (f"M {pstr(38, 46)} C {pstr(14, 56)} {pstr(-16, 56)} {pstr(-40, 46)} "
                      f"C {pstr(-28, 34)} {pstr(-20, 26)} {pstr(-16, 18)} "
                      f"L {pstr(16, 18)} C {pstr(22, 28)} {pstr(30, 38)} {pstr(38, 46)} Z")
        L.path(d_right_hi, fill=iron_l, opacity=0.78)
        L.path(f"M {pstr(42, 52)} C {pstr(16, 61)} {pstr(-16, 61)} {pstr(-44, 50)}", fill=None, stroke=iron_h, sw=2.8, opacity=0.82)
        # solid central iron socket/eye wrapping the shaft + top spear finial
        L.poly([P(28, -14), P(28, 14), P(-28, 14), P(-28, -14)], fill=iron_d, stroke="#0c1018", sw=2.6)
        L.poly([P(24, -10), P(24, 2), P(-24, 2), P(-24, -10)], fill=iron, opacity=0.85)
        L.poly([P(28, -10), P(66, 0), P(28, 10)], fill=iron, stroke="#0c1018", sw=2.4)
        L.poly([P(28, -8), P(62, 0), P(28, 0)], fill=iron_l, opacity=0.85)
        for a_riv in (14, 0, -14):
            rx, ry = P(a_riv, 0)
            L.circle(rx, ry, 4.2, fill=iron_l, stroke="#0c1018", sw=1.4)
    S.draw(axe, "axe", blur=0.35)

    # massive bare shoulders + harness + huge dark plate pauldrons
    def bust(L):
        L.path("M 20 524 C 30 448 72 396 144 374 C 190 360 228 378 256 400 C 284 378 322 360 368 374 C 440 396 482 448 492 524 Z", fill=skin)
        L.path("M 20 524 C 30 448 72 396 144 374 C 172 366 196 368 216 378 C 162 404 112 456 86 524 Z", fill=skin_hi, opacity=0.5)
        L.path("M 492 524 C 482 448 440 396 368 374 C 340 366 316 368 296 378 C 350 404 400 456 426 524 Z", fill=skin_sh, opacity=0.82)
        # red war-paint stripes on the right shoulder (screen-right)
        L.path("M 380 400 C 400 420 414 446 422 478 L 406 482 C 398 450 384 424 366 406 Z", fill=red, opacity=0.85)
        L.path("M 350 396 C 372 420 388 450 396 488 L 382 492 C 374 456 358 426 338 402 Z", fill=red, opacity=0.75)
        for d in ["M 120 420 C 106 450 98 486 96 524", "M 392 420 C 406 450 414 486 416 524", "M 190 386 C 208 414 220 448 224 480", "M 322 386 C 304 414 292 448 288 480"]:
            L.path(d, fill=None, stroke=skin_dp, sw=3.0, opacity=0.5)
        # chest harness straps
        L.path("M 140 384 L 176 376 L 392 524 L 352 524 Z", fill="#3a2a1e", stroke="#140e0c", sw=2.6)
        L.path("M 140 384 L 154 381 L 366 524 L 352 524 Z", fill="#6a523c", opacity=0.85)
        L.path("M 372 384 L 336 376 L 120 524 L 160 524 Z", fill="#3a2a1e", stroke="#140e0c", sw=2.6)
        for k in range(5):
            t = (k + 0.6) / 6.0
            x, y = lerp(156, 340, t), lerp(392, 496, t)
            L.circle(x, y, 4.6, fill=iron_l, opacity=0.9)
        L.circle(256, 470, 16, fill=iron, stroke="#0c1018", sw=2.8)
        L.circle(256, 470, 9.5, fill=iron_l)
        L.circle(253, 467, 3.4, fill=iron_h, opacity=0.9)
        # bone necklace with big fangs
        L.path("M 186 382 C 206 424 234 440 256 446 C 278 440 306 424 326 382", fill=None, stroke="#2a1c14", sw=3.4)
        for (tx, ty, w, h, ln) in [(204, 404, 12, 34, -4), (224, 420, 14, 42, -2), (256, 432, 16, 48, 0), (288, 420, 14, 42, 2), (308, 404, 12, 34, 4)]:
            tusk(L, tx, ty + h, w + 8, h, lean=ln, fill=bone, shade="#b0a078", sw=2.2)
            L.circle(tx, ty, 5.0, fill="#7a2c22", stroke="#2a1c14", sw=1.6)
        # huge dark spiked pauldrons
        # left
        L.path("M -6 500 C 2 430 44 380 112 364 C 146 356 174 370 184 398 C 176 422 162 446 146 464 C 114 448 80 462 60 494 C 46 520 18 524 -6 500 Z", fill=iron, stroke="#0c1018", sw=3.0)
        L.path("M -6 500 C 2 430 44 380 112 364 C 134 358 154 362 168 374 C 112 384 56 420 28 482 C 18 506 4 510 -6 500 Z", fill=iron_l, opacity=0.9)
        L.path("M 10 494 C 28 436 64 396 118 376", fill=None, stroke=iron_h, sw=4.0, opacity=0.9)
        L.path("M 46 470 C 66 436 98 414 140 404", fill=None, stroke=iron_d, sw=3.2, opacity=0.8)
        for (sx, sy, tx, ty, w) in [(50, 396, 22, 320, 26), (96, 372, 86, 292, 28), (142, 362, 166, 300, 24)]:
            L.poly([(sx - w * 0.5, sy), (tx, ty), (sx + w * 0.5, sy)], fill=iron_l, stroke="#0c1018", sw=2.8)
            L.poly([(sx - w * 0.5, sy), (tx, ty), (sx, sy - 2)], fill=iron_h, opacity=0.45)
        for (rx, ry) in [(64, 410), (118, 388), (44, 456), (96, 444)]:
            L.circle(rx, ry, 5.2, fill=iron_d)
            L.circle(rx - 1.4, ry - 1.4, 2.0, fill=iron_h, opacity=0.85)
        # right
        L.path("M 518 500 C 510 430 468 380 400 364 C 366 356 338 370 328 398 C 336 422 350 446 366 464 C 398 448 432 462 452 494 C 466 520 494 524 518 500 Z", fill=iron, stroke="#0c1018", sw=3.0)
        L.path("M 518 500 C 510 430 468 380 400 364 C 378 358 358 362 344 374 C 400 384 456 420 484 482 C 494 506 508 510 518 500 Z", fill=iron_d, opacity=0.75)
        L.path("M 502 494 C 484 436 448 396 394 376", fill=None, stroke=iron_l, sw=3.6, opacity=0.75)
        for (sx, sy, tx, ty, w) in [(462, 396, 490, 320, 26), (416, 372, 426, 292, 28), (370, 362, 346, 300, 24)]:
            L.poly([(sx - w * 0.5, sy), (tx, ty), (sx + w * 0.5, sy)], fill=iron, stroke="#0c1018", sw=2.8)
            L.poly([(sx - w * 0.5, sy), (tx, ty), (sx, sy - 2)], fill=iron_l, opacity=0.55)
        for (rx, ry) in [(448, 410), (394, 388), (468, 456), (416, 444)]:
            L.circle(rx, ry, 5.2, fill=iron_d)
            L.circle(rx - 1.4, ry - 1.4, 2.0, fill=iron_h, opacity=0.8)
    S.draw(bust, "bust", blur=0.4)

    # thick neck
    def neck(L):
        L.path("M 204 292 L 204 360 C 212 394 232 410 256 414 C 280 410 300 394 308 360 L 308 292 Z", fill=skin_sh)
        L.path("M 204 292 L 204 340 C 216 362 234 370 256 370 C 278 370 296 362 308 340 L 308 292 Z", fill=skin_dp, opacity=0.8)
    S.draw(neck, "neck", blur=0.4)

    # huge orc face
    def face(L):
        L.path(face_path(cx=CX, top=100, jaw=1.2, chin=336, temple=76, cheek=73, jaw_w=56), fill=skin)
        L.path("M 182 200 C 208 184 304 184 330 200 L 330 228 C 302 212 282 210 256 212 C 230 210 210 212 182 228 Z", fill=skin_sh, opacity=0.8)
        L.path("M 184 156 C 202 214 210 270 244 328 C 218 316 196 286 186 248 C 178 214 178 182 184 156 Z", fill=skin_hi, opacity=0.42)
        L.path("M 326 158 C 334 204 332 258 304 302 C 294 320 276 332 258 338 C 290 330 312 302 322 266 C 330 230 332 192 326 158 Z", fill=skin_sh, opacity=0.82)
        # forehead creases & heavy cheek lines
        for (x0, y0, x1, y1) in [(222, 176, 250, 172), (262, 172, 290, 176), (230, 186, 282, 184), (198, 262, 220, 280), (314, 262, 292, 280)]:
            L.line(x0, y0, x1, y1, skin_dp, sw=3.0, opacity=0.65)
        # red war-paint stripe across left eye & cheek (screen-left)
        L.path("M 182 214 L 232 206 L 236 232 L 196 268 L 184 258 L 216 232 L 182 236 Z", fill=red, opacity=0.85)
        L.path("M 196 196 C 190 214 190 232 196 250", fill=None, stroke="#e07868", sw=1.8, opacity=0.5)
        # scar across right cheek
        L.path("M 318 250 L 302 276 L 310 292", fill=None, stroke="#c08878", sw=3.0, opacity=0.85)
    S.draw(face, "face", blur=0.45)
    def features(L):
        # small burning eyes
        draw_eye(L, 217, 228, -1, "#e09028", "#ffd870", "#6a340c", lash="#0e1208", ew=22, eh=8.6, tilt=1.8, sharp=2.2, pupil="#160a02", iris_r=7.2, white="#efe8d4")
        draw_eye(L, 295, 228, 1, "#e09028", "#ffd870", "#6a340c", lash="#0e1208", ew=22, eh=8.6, tilt=1.8, sharp=2.2, pupil="#160a02", iris_r=7.2, white="#efe8d4")
        # massive brows (black)
        L.path("M 184 206 Q 208 186 240 200 L 240 214 Q 210 204 188 220 Z", fill=hair_b, stroke="#0a0808", sw=2.2)
        L.path("M 328 206 Q 304 186 272 200 L 272 214 Q 302 204 324 220 Z", fill=hair_b, stroke="#0a0808", sw=2.2)
        # broad flat nose with ring
        L.path("M 236 238 C 242 224 270 224 276 238 C 286 250 292 262 282 272 C 270 278 264 272 256 272 C 248 272 242 278 230 272 C 220 262 226 250 236 238 Z", fill=skin_sh)
        L.path("M 242 238 C 248 230 264 230 270 238 C 274 244 268 252 256 252 C 244 252 238 244 242 238 Z", fill=skin_hi, opacity=0.5)
        L.ellipse(242, 268, 6.0, 3.6, fill=skin_dp, opacity=0.88)
        L.ellipse(270, 268, 6.0, 3.6, fill=skin_dp, opacity=0.88)
        L.circle(246, 274, 7.0, fill=None, stroke=iron_l, sw=3.2)
        # roaring mouth with huge tusks
        L.path("M 212 302 C 232 290 246 292 256 294 C 266 292 280 290 300 302 C 290 314 274 316 256 314 C 238 316 222 314 212 302 Z", fill="#1c240e")
        L.path("M 216 300 C 232 310 244 312 256 311 C 268 312 280 310 296 300", fill=None, stroke="#0c1208", sw=2.8)
        # lower teeth row hint
        for k in range(5):
            L.poly([(232 + k * 10, 308), (238 + k * 10, 308), (235 + k * 10, 315)], fill="#e8e0c4", opacity=0.85)
        # giant upward tusks from lower jaw
        tusk(L, 222, 318, 22, 64, lean=-10, fill=bone, shade="#b0a078", sw=2.6)
        tusk(L, 290, 318, 22, 60, lean=12, fill=bone, shade="#b0a078", sw=2.6)
        # broken third tusk
        L.poly([(250, 318), (260, 318), (258, 334), (252, 330)], fill=bone, stroke="#2a1c10", sw=2.2)
        L.path("M 238 326 Q 256 334 276 326", fill=None, stroke=skin_dp, sw=3.0, opacity=0.7)
        # left & right orc ears with iron rings
        # left ear (lit side)
        L.path("M 190 228 C 170 214 158 234 164 262 C 168 278 178 284 188 276 Z", fill=skin, stroke="#0e1208", sw=2.4)
        L.path("M 186 236 C 176 234 170 248 174 264 C 178 272 184 274 188 270 Z", fill=skin_sh, opacity=0.75)
        L.path("M 184 238 C 174 236 170 250 174 262", fill=None, stroke=skin_dp, sw=2.2, opacity=0.7)
        L.circle(166, 280, 7.5, fill=None, stroke=iron_l, sw=3.4)
        # right ear (shadow side)
        L.path("M 322 228 C 342 214 354 234 348 262 C 344 278 334 284 324 276 Z", fill=skin_sh, stroke="#0e1208", sw=2.4)
        L.path("M 328 238 C 338 236 342 250 338 262", fill=None, stroke=skin_dp, sw=2.2, opacity=0.7)
        L.circle(346, 280, 7.5, fill=None, stroke=iron_l, sw=3.4)
    S.draw(features, "features", blur=0.2)
    S.glow(217, 228, 26, 18, "#ff9a3a", inner=0.7, power=2.0, opacity=0.55, mode="screen")
    S.glow(295, 228, 26, 18, "#ff9a3a", inner=0.7, power=2.0, opacity=0.55, mode="screen")

    # grounded black topknot fan centered squarely on the crown of the skull
    def hair(L):
        # shaved stubble sides
        L.path("M 182 196 C 178 166 190 138 208 122 C 218 136 216 166 208 194 Z", fill="#2c3e1c", opacity=0.5)
        L.path("M 330 196 C 334 166 322 138 304 122 C 294 136 296 166 304 194 Z", fill="#2c3e1c", opacity=0.5)
        # rooted dark hair scalp cap hugging the top of the skull (y=100..118) so there is zero gap
        L.path("M 218 118 C 228 100 242 96 256 96 C 270 96 284 100 294 118 C 278 110 234 110 218 118 Z", fill=hair_b, stroke="#070606", sw=2.4)
        # rising black topknot tufts emerging directly from the tie
        L.path("M 232 100 C 208 74 206 38 228 18 C 228 40 238 56 250 66 C 250 42 262 22 282 14 C 280 36 282 52 290 66 C 300 48 316 40 332 46 C 316 60 304 80 294 100 Z", fill=hair_b, stroke="#070606", sw=2.8)
        L.path("M 238 86 C 226 64 230 40 246 28 C 248 48 254 64 266 74 C 270 54 278 40 292 32 C 290 52 292 68 294 86 Z", fill=hair_l, opacity=0.8)
        # rugged leather & iron hair-tie cuff wrapping tightly around the base of the topknot at y=100
        L.path("M 226 96 C 242 92 270 92 286 96 L 288 108 C 270 112 242 112 224 108 Z", fill="#3a2a1e", stroke="#0a0c12", sw=2.4)
        L.path("M 228 99 C 244 96 268 96 284 99 L 285 104 C 268 107 244 107 227 104 Z", fill=iron, stroke="#0a0c12", sw=1.8)
        for rx in (238, 256, 274):
            L.circle(rx, 101.5, 2.6, fill=iron_h)
    S.draw(hair, "hair", blur=0.35)

    rims(S, [([(22, 500), (32, 440), (74, 392), (130, 372)], "#ff9a5c", 4.4, 0.85),
             ([(186, 150), (176, 190), (178, 228)], "#ffb070", 3.8, 0.75),
             ([(506, 470), (498, 420), (462, 384), (420, 370)], "#ffcf90", 3.6, 0.75),
             ([(212, 40), (214, 72), (228, 96)], "#ffb070", 3.0, 0.65)])
    sparkles(S, [(112, 112, 5.5, 0.85), (388, 108, 5, 0.85), (456, 330, 4, 0.75), (54, 300, 4, 0.75), (300, 28, 4, 0.75)],
             color="#ffe0b8", glow_color="#ff7a3a", dots=30, dot_colors=["#ffe0b8", "#ffb070", "#ff6a3a", "#ffffff"], seed=2513,
             avoid=lambda x, y: 165 < x < 345 and 90 < y < 420)
    S.glow(70, 270, 210, 270, "#ff6a30", inner=0.4, power=2.2, opacity=0.28, mode="screen")
    return portrait_finish(S, "portrait_orc_chieftain", accent="#e85a2a", vg=0.66, seed=2511)


# ============================================================================
# 16. ENEMY ARCHER - goblin bowman, pointed leather hood, yellow eyes, grin
# ============================================================================
def goblin_ear(L, side, cx, cy, length, height, skin, skin_sh, skin_pink, lw=2.6, stroke="#16200e"):
    """Big pointed goblin ear sticking out sideways from (cx, cy)."""
    s = side
    tip = (cx + s * length, cy - height * 0.55)
    L.path(f"M {cx:.1f} {cy - height * 0.5:.1f} C {cx + s * length * 0.45:.1f} {cy - height * 0.8:.1f} {cx + s * length * 0.82:.1f} {cy - height * 0.86:.1f} {tip[0]:.1f} {tip[1]:.1f} "
           f"C {cx + s * length * 0.72:.1f} {cy - height * 0.2:.1f} {cx + s * length * 0.5:.1f} {cy + height * 0.28:.1f} {cx:.1f} {cy + height * 0.5:.1f} Z", fill=skin, stroke=stroke, sw=lw)
    L.path(f"M {cx + s * length * 0.08:.1f} {cy - height * 0.22:.1f} C {cx + s * length * 0.42:.1f} {cy - height * 0.52:.1f} {cx + s * length * 0.68:.1f} {cy - height * 0.62:.1f} {tip[0] - s * 6:.1f} {tip[1] + 4:.1f} "
           f"C {cx + s * length * 0.6:.1f} {cy - height * 0.16:.1f} {cx + s * length * 0.4:.1f} {cy + height * 0.14:.1f} {cx + s * length * 0.08:.1f} {cy + height * 0.28:.1f} Z", fill=skin_pink, opacity=0.85)
    L.path(f"M {cx + s * length * 0.1:.1f} {cy - height * 0.3:.1f} C {cx + s * length * 0.44:.1f} {cy - height * 0.62:.1f} {cx + s * length * 0.74:.1f} {cy - height * 0.74:.1f} {tip[0]:.1f} {tip[1]:.1f}", fill=None, stroke=skin_sh, sw=lw * 0.8, opacity=0.8)


def portrait_enemy_archer():
    S = Scene("portrait_enemy_archer", W, H)
    portrait_bg(S, accent="#c8a050", seed=2601, mid="#141c24", glow="#2a3a3c", glow_y=205)
    skin, skin_sh, skin_dp, skin_hi = "#86a852", "#5e7e3c", "#3c5428", "#b6d47e"
    skin_pink = "#c48874"
    cap, cap_l, cap_d = "#5c412e", "#8e6848", "#33221a"
    rust, rust_l, rust_d = "#a04a2a", "#cc6c3c", "#5a2414"
    lash = "#141c0e"

    # tattered leather hood/cap tail behind
    def cap_back(L):
        L.path("M 176 236 C 160 184 176 122 214 94 C 240 76 272 70 300 78 C 336 92 356 138 344 196 C 344 226 332 250 320 264 Z", fill=cap, stroke="#140e0a", sw=2.8)
        L.path("M 176 236 C 160 184 176 122 214 94 C 232 82 252 74 272 74 C 232 98 200 152 196 226 Z", fill=cap_l, opacity=0.9)
        L.path("M 176 190 C 172 214 176 238 186 254 L 208 242 C 198 222 194 200 198 178 Z", fill=rust, stroke="#140e0a", sw=2.4)
        L.path("M 336 190 C 340 214 336 238 326 254 L 304 242 C 314 222 318 200 314 178 Z", fill=rust_d, stroke="#140e0a", sw=2.4)
        L.line(194, 208, 202, 222, "#e8d0a0", sw=2.2, opacity=0.7)
        L.line(324, 208, 316, 222, "#e8d0a0", sw=2.2, opacity=0.7)
    S.draw(cap_back, "cap_back", blur=0.4)

    # ragged shoulder mantle (leather + rust scarf)
    def bust(L):
        L.path("M 70 524 C 78 456 112 408 162 384 C 196 368 228 380 256 396 C 284 380 316 368 350 384 C 400 408 434 456 442 524 Z", fill=cap_d)
        L.path("M 70 524 C 78 456 112 408 162 384 C 186 374 208 374 228 382 C 182 406 138 456 116 524 Z", fill=cap, opacity=0.92)
        # leather jerkin panels & stitches
        L.path("M 196 406 C 220 392 236 402 256 422 C 276 402 292 392 316 406 C 336 430 350 472 354 524 L 158 524 C 162 472 176 430 196 406 Z", fill=cap_l, opacity=0.85)
        L.path("M 196 406 C 220 392 236 402 256 422 L 256 524 L 158 524 C 162 472 176 430 196 406 Z", fill="#a47c58", opacity=0.6)
        L.path("M 160 422 L 190 438 L 176 524 L 142 524 Z", fill=rust, opacity=0.9)
        L.path("M 352 422 L 322 438 L 336 524 L 370 524 Z", fill=rust_d, opacity=0.85)
        for k in range(4):
            L.line(204 + k * 2, 446 + k * 18, 244, 452 + k * 18, "#2e1e12", sw=2.6, opacity=0.8)
            L.line(268, 452 + k * 18, 308 - k * 2, 446 + k * 18, "#2e1e12", sw=2.6, opacity=0.8)
        # crude bone buttons
        for k in range(3):
            L.circle(256, 462 + k * 20, 5.0, fill="#e6d8b4", stroke="#2a1c10", sw=1.8)
        # ragged ochre/rust scarf around the neck
        L.path("M 182 372 C 200 396 226 408 256 412 C 286 408 312 396 330 372 C 338 390 330 416 304 430 C 286 440 270 446 256 450 C 242 446 226 440 208 430 C 182 416 174 390 182 372 Z", fill=rust)
        L.path("M 182 372 C 200 396 226 408 256 412 C 286 408 312 396 330 372 C 334 382 332 394 324 404 C 300 420 278 426 256 430 C 234 426 212 420 188 404 C 180 394 178 382 182 372 Z", fill=rust_l)
        L.path("M 188 378 C 206 398 230 410 256 414 C 282 410 306 398 324 378", fill=None, stroke="#f0c888", sw=2.6, opacity=0.8)
        for (sx, sy, fx, fy) in [(216, 442, 204, 466), (298, 442, 312, 464)]:
            L.poly([(sx - 14, sy), (sx + 14, sy), (sx + 10, sy + 14), (fx, fy), (sx - 10, sy + 14)], fill=rust, stroke="#140e0a", sw=2.0)
    S.draw(bust, "bust", blur=0.4)

    # scrawny green neck
    def neck(L):
        L.path("M 228 292 L 228 362 C 234 388 246 400 256 404 C 266 400 278 388 284 362 L 284 292 Z", fill=skin_sh)
        L.path("M 228 292 L 228 332 C 236 350 246 356 256 356 C 266 356 276 350 284 332 L 284 292 Z", fill=skin_dp, opacity=0.85)
        # tendons
        L.line(238, 340, 246, 392, skin_dp, sw=2.4, opacity=0.6)
        L.line(274, 340, 266, 392, skin_dp, sw=2.4, opacity=0.6)
    S.draw(neck, "neck", blur=0.35)

    # big goblin ears behind the face
    def ears(L):
        goblin_ear(L, -1, 190, 222, 96, 84, skin, skin_sh, skin_pink, lw=2.8)
        goblin_ear(L, 1, 322, 222, 96, 84, skin, skin_sh, skin_pink, lw=2.8)
        # gold ear rings
        L.circle(128, 248, 7.5, fill=None, stroke="#e0b050", sw=3.2)
        L.circle(384, 248, 7.5, fill=None, stroke="#e0b050", sw=3.2)
    S.draw(ears, "ears", blur=0.35)

    # goblin face (narrow, pointy chin)
    def face(L):
        L.path(face_path(cx=CX, top=112, jaw=0.96, chin=322, temple=66, cheek=64, jaw_w=40), fill=skin)
        L.path("M 190 160 C 204 214 212 268 246 318 C 222 310 200 284 192 250 C 184 218 184 186 190 160 Z", fill=skin_hi, opacity=0.45)
        L.path("M 322 160 C 328 204 326 254 300 294 C 292 310 278 320 262 326 C 290 320 308 298 318 264 C 326 230 328 192 322 160 Z", fill=skin_sh, opacity=0.8)
        # warts & freckles
        for (x, y, r) in [(204, 190, 4.2), (212, 176, 2.8), (304, 184, 3.8), (314, 206, 2.6), (198, 234, 2.8), (318, 242, 3.0), (236, 304, 2.6)]:
            L.circle(x, y, r + 1.4, fill=skin_sh)
            L.circle(x, y, r, fill=skin_dp, opacity=0.85)
            L.circle(x - 1, y - 1, r * 0.45, fill=skin_hi, opacity=0.6)
        # brow ridge shading
        L.path("M 190 204 C 214 190 298 190 322 204 L 322 224 C 298 212 280 210 256 212 C 232 210 214 212 190 224 Z", fill=skin_sh, opacity=0.65)
    S.draw(face, "face", blur=0.45)
    def features(L):
        # shifty yellow eyes
        draw_eye(L, 221, 222, -1, "#e0b030", "#fff0a0", "#7a4a10", lash="#10160a", ew=22, eh=10.2, tilt=2.8, sharp=1.6, pupil="#120c02", iris_r=8.4, white="#f4eedc")
        draw_eye(L, 291, 222, 1, "#e0b030", "#fff0a0", "#7a4a10", lash="#10160a", ew=22, eh=10.2, tilt=2.8, sharp=1.6, pupil="#120c02", iris_r=8.4, white="#f4eedc")
        # brows: dark green, arched & mischievous
        L.path("M 194 202 Q 212 188 240 198 L 238 208 Q 212 200 196 212 Z", fill="#2e4420", stroke="#141c0e", sw=1.8)
        L.path("M 318 202 Q 300 188 272 198 L 274 208 Q 300 200 316 212 Z", fill="#2e4420", stroke="#141c0e", sw=1.8)
        # long hooked nose pointing down-right
        L.path("M 252 226 C 262 220 278 230 284 244 C 290 256 296 264 300 270 C 290 276 278 274 268 268 C 258 262 248 254 246 244 C 246 236 248 230 252 226 Z", fill=skin_sh, stroke="#141c0e", sw=2.4)
        L.path("M 254 230 C 262 226 274 234 280 246 C 274 244 264 240 256 240 Z", fill=skin_hi, opacity=0.65)
        L.ellipse(288, 268, 5.2, 3.2, fill=skin_dp, opacity=0.9)
        L.ellipse(266, 262, 4.0, 2.6, fill=skin_dp, opacity=0.8)
        # wide toothy grin
        L.path("M 216 290 C 232 280 248 286 266 286 C 282 286 294 280 302 288 C 300 302 284 310 262 312 C 240 310 220 302 216 290 Z", fill="#1e2210", stroke="#141c0e", sw=2.6)
        # teeth
        for k in range(6):
            tx = 226 + k * 12
            ty = 288 + (2 if k in (0, 5) else 0)
            L.poly([(tx, ty), (tx + 9, ty + 1), (tx + 4.5, ty + 9)], fill="#f0ead0", stroke="#2a2214", sw=1.4)
        L.path("M 222 296 C 238 304 246 306 262 306 C 278 306 288 302 298 294", fill=None, stroke=skin_dp, sw=2.0, opacity=0.6)
        # scar on the chin
        L.line(270, 312, 276, 322, skin_dp, sw=2.0, opacity=0.7)
    S.draw(features, "features", blur=0.2)

    # leather skull cap / hood top with ear notches & teeth charms
    def cap_top(L):
        L.path("M 178 214 C 172 172 188 124 222 96 C 244 78 270 72 294 78 C 328 90 348 138 338 208 C 328 190 318 178 306 174 C 286 162 228 162 206 176 C 194 184 184 198 178 214 Z", fill=cap, stroke="#140e0a", sw=2.8)
        L.path("M 178 214 C 172 172 188 124 222 96 C 240 82 262 76 282 78 C 240 96 204 142 194 206 Z", fill=cap_l, opacity=0.9)
        L.path("M 196 150 C 216 116 250 92 292 90", fill=None, stroke=cap_d, sw=2.8, opacity=0.6)
        L.path("M 226 82 C 244 66 268 56 296 60 C 280 70 274 82 276 96 C 260 82 244 78 226 82 Z", fill=cap, stroke="#140e0a", sw=2.6)
        # patch + stitches
        L.path("M 268 106 L 310 104 L 312 138 L 270 140 Z", fill=rust, stroke="#2a1a10", sw=2.2)
        L.rect(276, 110, 26, 24, fill=None, stroke="#f0c888", sw=1.8, opacity=0.0)
        for k in range(4):
            L.line(272 + k * 10, 106, 274 + k * 10, 100, "#f0d0a0", sw=2.0, opacity=0.85)
            L.line(272 + k * 10, 140, 274 + k * 10, 146, "#f0d0a0", sw=2.0, opacity=0.85)
        # teeth & feather charms hanging on the right side
        L.path("M 332 188 C 340 198 344 210 344 224", fill=None, stroke="#2a1c12", sw=2.4)
        for (tx, ty, s) in [(336, 190, 1.0), (344, 206, 0.85)]:
            L.poly([(tx - 4 * s, ty), (tx + 4 * s, ty), (tx + 1.4 * s, ty + 16 * s), (tx - 1.4 * s, ty + 16 * s)], fill="#efe4c4", stroke="#2a1c10", sw=1.8)
        L.path("M 188 168 C 176 150 172 128 178 106 C 186 122 196 138 202 156 Z", fill=rust_l, stroke="#140e0a", sw=2.0)
    S.draw(cap_top, "cap_top", blur=0.3)

    # crude short bow + nocked arrow at screen-right, quiver fletchings at left
    def gear(L):
        d = "M 488 236 C 452 260 438 316 450 378 C 460 428 474 476 458 536"
        L.path(d, fill=None, stroke="#120e0c", sw=11.0)
        L.path(d, fill=None, stroke="#6e5232", sw=6.6)
        L.path("M 486 238 C 454 262 440 316 452 378 C 462 426 476 474 460 532", fill=None, stroke="#c0a068", sw=2.0, opacity=0.85)
        L.line(486, 238, 460, 532, "#e8e0c8", sw=1.6, opacity=0.85)
        for k in range(4):
            t = k / 3.0
            L.line(444 + t * 6, 388 + t * 14, 460 + t * 6, 382 + t * 14, rust, sw=3.0, opacity=0.9)
        # nocked crude arrow pointing left
        L.line(450, 380, 372, 392, "#2a1c12", sw=5.0)
        L.line(450, 380, 372, 392, "#d4bc8c", sw=2.4)
        L.poly([(372, 392), (390, 380), (386, 393), (392, 404)], fill="#9aa4b0", stroke="#10141c", sw=2.0)
        for k in range(2):
            L.poly([(450 - k * 12, 380 + k * 1.4), (436 - k * 12, 366 + k * 1.4), (424 - k * 12, 369 + k * 1.4), (438 - k * 12, 383 + k * 1.4)], fill=rust_l)
            L.poly([(450 - k * 12, 380 + k * 1.4), (436 - k * 12, 394 + k * 1.4), (424 - k * 12, 391 + k * 1.4), (438 - k * 12, 377 + k * 1.4)], fill=rust)
        # arrows peeking behind left shoulder
        for (x0, y0, x1, y1) in [(92, 396, 72, 318), (104, 390, 102, 306), (114, 394, 130, 322)]:
            L.line(x0, y0, x1, y1, "#d4bc8c", sw=4.0)
            for k in (-1, 1):
                L.poly([(x1 - 12, y1 + 12), (x1 + k * 8, y1 + 4), (x1 + k * 6 - 2, y1 - 4), (x1 - 2, y1 + 4)], fill=rust_l if k > 0 else rust_d)
    S.draw(gear, "gear", blur=0.35)

    rims(S, [([(176, 118), (160, 156), (152, 200)], "#ffe0a0", 3.8, 0.8),
             ([(86, 484), (96, 436), (128, 404), (166, 388)], "#ffd088", 3.4, 0.75),
             ([(336, 160), (348, 208), (354, 258)], "#ffe0a0", 3.0, 0.6),
             ([(120, 200), (140, 180), (176, 170)], "#c8f0a0", 3.0, 0.6)])
    sparkles(S, [(104, 106, 5.5, 0.85), (400, 84, 5, 0.85), (446, 318, 4, 0.75), (62, 300, 4, 0.75), (350, 50, 4, 0.75)],
             color="#f0f0d0", glow_color="#c8d060", dots=28, dot_colors=["#f0f0d0", "#ffe0a0", "#b6d47e", "#ffffff"], seed=2613,
             avoid=lambda x, y: 170 < x < 345 and 100 < y < 420)
    S.glow(80, 280, 190, 250, "#c8b050", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_enemy_archer", accent="#c8a050", vg=0.64, seed=2611)


# ============================================================================
# 17. GOBLIN SHAMAN - Zogzog, pointed hood, bone charms, glowing green flame
# ============================================================================
def portrait_goblin_shaman():
    S = Scene("portrait_goblin_shaman", W, H)
    portrait_bg(S, accent="#7fe07a", seed=2701, mid="#101e24", glow="#1e4038", glow_y=205)
    skin, skin_sh, skin_dp, skin_hi = "#7ea64e", "#56783a", "#345026", "#acd07c"
    skin_pink = "#c48874"
    hood, hood_l, hood_h, hood_d = "#6c2c30", "#9e4640", "#c86858", "#38141a"
    cloth, cloth_l, cloth_d = "#4a3858", "#6c5480", "#241a30"
    fur, fur_l, fur_sh = "#8a7a5c", "#b4a280", "#5c5038"
    bone, bone_l = "#ebe0c0", "#fcf4dc"
    flame, flame_l, flame_c = "#4fe87a", "#b8ffcc", "#f0fff4"
    wood, wood_l, wood_d = "#5a4430", "#8e6c48", "#2e2014"
    lash = "#10180a"

    # gnarled staff rising on the right with green flame
    def staff(L):
        # crooked staff shaft
        d = "M 500 524 C 478 470 470 420 478 370 C 484 330 462 300 450 268 C 440 242 446 214 462 196"
        L.path(d, fill=None, stroke="#120e0a", sw=15.0)
        L.path(d, fill=None, stroke=wood, sw=10.0)
        L.path("M 498 524 C 476 470 468 420 476 370 C 482 330 460 300 448 268 C 438 242 444 216 460 198", fill=None, stroke=wood_l, sw=2.6, opacity=0.85)
        # knots & branch stubs
        for (kx, ky, s) in [(472, 420, 5.5), (478, 362, 4.5), (456, 286, 5.0), (446, 246, 4.0)]:
            L.circle(kx, ky, s, fill=wood_d, opacity=0.8)
        L.path("M 454 264 C 434 256 420 240 416 220 C 428 226 442 234 456 240 Z", fill=wood, stroke="#120e0a", sw=2.4)
        # wrapped leather & feather bindings
        for k in range(4):
            L.line(448 + k * 2, 224 + k * 8, 468 - k * 1, 220 + k * 8, "#b84a30", sw=4.2, opacity=0.9)
        L.path("M 446 236 C 428 246 418 262 418 280 C 430 266 444 254 456 250 Z", fill="#4a9a5a", stroke="#0e1c10", sw=2.2)
        L.path("M 450 238 C 436 250 428 262 424 274", fill=None, stroke="#9fe0a8", sw=2.0, opacity=0.8)
        # claw-like wooden cradle holding the flame
        L.path("M 452 200 C 436 192 424 178 420 158 C 432 166 446 172 458 176 Z", fill=wood, stroke="#120e0a", sw=2.4)
        L.path("M 464 196 C 474 180 478 162 474 146 C 468 160 458 172 448 180 Z", fill=wood_l, stroke="#120e0a", sw=2.4)
    S.draw(staff, "staff", blur=0.35)

    # glowing green flame in the staff's cradle
    def green_flame(L):
        fx, fy = 448, 152
        L.path(f"M {fx} {fy - 64} C {fx - 26} {fy - 26} {fx - 30} {fy + 12} {fx} {fy + 40} C {fx + 30} {fy + 12} {fx + 26} {fy - 26} {fx} {fy - 64} Z", fill=flame, opacity=0.9)
        L.path(f"M {fx + 2} {fy - 42} C {fx - 16} {fy - 14} {fx - 16} {fy + 10} {fx + 2} {fy + 30} C {fx + 18} {fy + 10} {fx + 16} {fy - 14} {fx + 2} {fy - 42} Z", fill=flame_l)
        L.path(f"M {fx + 2} {fy - 18} C {fx - 7} {fy - 2} {fx - 6} {fy + 10} {fx + 2} {fy + 22} C {fx + 10} {fy + 10} {fx + 10} {fy - 2} {fx + 2} {fy - 18} Z", fill=flame_c)
        # curling side tongues
        L.path(f"M {fx - 16} {fy - 26} C {fx - 36} {fy - 38} {fx - 44} {fy - 20} {fx - 32} {fy - 6} C {fx - 34} {fy - 22} {fx - 26} {fy - 28} {fx - 16} {fy - 26} Z", fill=flame_l, opacity=0.9)
        L.path(f"M {fx + 18} {fy - 22} C {fx + 34} {fy - 34} {fx + 44} {fy - 18} {fx + 34} {fy - 4} C {fx + 34} {fy - 18} {fx + 28} {fy - 24} {fx + 18} {fy - 22} Z", fill=flame, opacity=0.85)
        rnd = random.Random(2711)
        for _ in range(16):
            px = fx + rnd.gauss(0, 24)
            py = fy - rnd.uniform(0, 86)
            L.circle(px, py, rnd.uniform(1.2, 3.2), fill=rnd.choice([flame_l, flame, flame_c]), opacity=rnd.uniform(0.45, 0.9))
    S.draw(green_flame, "green_flame", blur=0.5, mode="screen")
    S.glow(448, 146, 74, 84, "#4fe87a", inner=0.7, power=1.9, opacity=0.7, mode="screen")
    S.glow(448, 146, 30, 38, "#d8ffe4", inner=0.9, power=2.2, opacity=0.75, mode="screen")

    # ragged fur & cloth mantle
    def mantle(L):
        L.path("M 46 524 C 56 456 94 406 156 382 C 194 366 228 378 256 396 C 284 378 318 366 356 382 C 420 406 456 456 466 524 Z", fill=cloth_d)
        rnd = random.Random(2702)
        for i in range(20):
            t = (i + 0.5) / 20.0
            ang = lerp(math.radians(190), math.radians(350), t)
            cx = 256 + math.cos(ang) * 186
            cy = 396 + math.sin(ang) * 62
            r = rnd.uniform(18, 28)
            L.circle(cx + 3, cy + 5, r, fill=fur_sh)
            L.circle(cx, cy, r, fill=fur)
            if rnd.random() < 0.7:
                L.circle(cx - 5, cy - 6, r * 0.5, fill=fur_l, opacity=0.8)
    S.draw(mantle, "fur_mantle", blur=0.6)

    def bust(L):
        L.path("M 96 422 C 132 396 190 386 256 402 C 322 386 380 396 416 422 C 442 448 458 486 464 524 L 48 524 C 54 486 70 448 96 422 Z", fill=cloth)
        L.path("M 96 422 C 132 396 190 386 226 396 C 186 416 146 456 120 524 L 48 524 C 54 486 70 448 96 422 Z", fill=cloth_l, opacity=0.75)
        L.path("M 330 396 C 360 402 388 420 408 448 L 392 524 L 256 524 L 256 402 C 282 392 308 390 330 396 Z", fill=cloth_d, opacity=0.65)
        # ragged cloth collar & hanging charms
        L.path("M 190 368 C 206 394 232 406 256 410 C 280 406 306 394 322 368 C 332 382 328 406 304 422 C 286 434 270 440 256 444 C 242 440 226 434 208 422 C 184 406 180 382 190 368 Z", fill=hood)
        L.path("M 190 368 C 206 394 232 406 256 410 C 280 406 306 394 322 368 C 326 378 326 390 320 400 C 298 414 276 420 256 424 C 236 420 214 414 192 400 C 186 390 186 378 190 368 Z", fill=hood_l)
        L.path("M 194 372 C 210 396 234 408 256 412 C 278 408 302 396 318 372", fill=None, stroke=hood_h, sw=2.6, opacity=0.8)
        # bone necklace with fangs, beads and a tiny skull
        L.path("M 198 406 C 216 434 238 448 256 452 C 274 448 296 434 314 406", fill=None, stroke="#2a1c12", sw=3.0)
        for (tx, ty, w, h, ln, col) in [(212, 420, 9, 20, 0, bone), (228, 434, 10, 24, -2, bone), (284, 434, 10, 24, 2, bone), (300, 420, 9, 20, 0, bone)]:
            tusk(L, tx, ty + h, w + 4, h, lean=ln, fill=col, shade="#b0a078", sw=2.0)
        for (bx, by, col) in [(220, 428, "#b84a30"), (244, 444, "#4a9a5a"), (268, 444, "#b84a30"), (292, 428, "#4a9a5a")]:
            L.circle(bx, by, 5.0, fill=col, stroke="#1a120c", sw=1.6)
        # tiny skull pendant at the centre
        L.ellipse(256, 452, 11, 10, fill=bone, stroke="#2a1c12", sw=2.0)
        L.rect(249, 458, 14, 8, fill=bone, stroke="#2a1c12", sw=1.8)
        L.circle(252, 451, 2.6, fill="#1a1410")
        L.circle(260, 451, 2.6, fill="#1a1410")
        L.line(254, 461, 254, 466, "#1a1410", sw=1.4)
        L.line(258, 461, 258, 466, "#1a1410", sw=1.4)
        # feathers & trinket strings on the chest
        for (fx, fy, ang, c1, c2) in [(196, 452, 20, "#4a9a5a", "#9fe0a8"), (316, 452, -20, "#b84a30", "#f09070"), (206, 478, 12, "#e0b050", "#fff0a8")]:
            a = math.radians(ang + 90)
            dx, dy = math.cos(a) * 26, math.sin(a) * 26
            nx, ny = -math.sin(a) * 7, math.cos(a) * 7
            L.path(f"M {fx:.1f} {fy:.1f} Q {fx + dx * 0.5 + nx:.1f} {fy + dy * 0.5 + ny:.1f} {fx + dx:.1f} {fy + dy:.1f} Q {fx + dx * 0.5 - nx:.1f} {fy + dy * 0.5 - ny:.1f} {fx:.1f} {fy:.1f} Z", fill=c1, stroke="#141c12", sw=1.8)
            L.line(fx, fy, fx + dx, fy + dy, c2, sw=1.8, opacity=0.85)
        # ragged sleeves
        for s in (-1, 1):
            cx = 256 + s * 150
            L.ellipse(cx, 452, 52, 36, fill=cloth if s < 0 else cloth_d, rot=s * 18)
            L.path(f"M {cx - s * 44:.1f} 446 Q {cx:.1f} 470 {cx + s * 44:.1f} 440", fill=None, stroke=hood, sw=5.0, opacity=0.85)
            L.path(f"M {cx - s * 44:.1f} 442 Q {cx:.1f} 466 {cx + s * 44:.1f} 436", fill=None, stroke=hood_h, sw=1.8, opacity=0.7)
    S.draw(bust, "bust", blur=0.4)

    # green neck
    def neck(L):
        L.path("M 228 292 L 228 364 C 234 390 246 402 256 406 C 266 402 278 390 284 364 L 284 292 Z", fill=skin_sh)
        L.path("M 228 292 L 228 334 C 236 352 246 358 256 358 C 266 358 276 352 284 334 L 284 292 Z", fill=skin_dp, opacity=0.85)
    S.draw(neck, "neck", blur=0.35)

    # goblin ears
    def ears(L):
        goblin_ear(L, -1, 190, 226, 88, 74, skin, skin_sh, skin_pink, lw=2.8)
        goblin_ear(L, 1, 322, 226, 88, 74, skin, skin_sh, skin_pink, lw=2.8)
        L.circle(132, 250, 7.0, fill=None, stroke=bone, sw=3.2)
        L.circle(380, 250, 7.0, fill=None, stroke=bone, sw=3.2)
    S.draw(ears, "ears", blur=0.35)

    # goblin face
    def face(L):
        L.path(face_path(cx=CX, top=112, jaw=0.98, chin=322, temple=66, cheek=64, jaw_w=41), fill=skin)
        L.path("M 190 160 C 204 214 212 268 246 318 C 222 310 200 284 192 250 C 184 218 184 186 190 160 Z", fill=skin_hi, opacity=0.45)
        L.path("M 322 160 C 328 204 326 254 300 294 C 292 310 278 320 262 326 C 290 320 308 298 318 264 C 326 230 328 192 322 160 Z", fill=skin_sh, opacity=0.8)
        # warts & ritual paint (green-dark stripes)
        for (x, y, r) in [(204, 196, 4.0), (214, 178, 2.8), (306, 186, 3.8), (316, 208, 2.6), (198, 238, 2.8), (318, 246, 3.0), (234, 302, 2.6)]:
            L.circle(x, y, r + 1.4, fill=skin_sh)
            L.circle(x, y, r, fill=skin_dp, opacity=0.85)
            L.circle(x - 1, y - 1, r * 0.45, fill=skin_hi, opacity=0.6)
        L.path("M 198 202 L 222 196 L 220 206 L 200 214 Z", fill=hood_h, opacity=0.7)
        L.path("M 314 202 L 290 196 L 292 206 L 312 214 Z", fill=hood_h, opacity=0.7)
        L.path("M 190 204 C 214 190 298 190 322 204 L 322 224 C 298 212 280 210 256 212 C 232 210 214 212 190 224 Z", fill=skin_sh, opacity=0.65)
    S.draw(face, "face", blur=0.45)
    def features(L):
        draw_eye(L, 221, 222, -1, "#c8e050", "#f4ffb0", "#5c7a1c", lash="#10160a", ew=22, eh=10.4, tilt=2.6, sharp=1.6, pupil="#0e1204", iris_r=8.4, white="#f4f0dc")
        draw_eye(L, 291, 222, 1, "#c8e050", "#f4ffb0", "#5c7a1c", lash="#10160a", ew=22, eh=10.4, tilt=2.6, sharp=1.6, pupil="#0e1204", iris_r=8.4, white="#f4f0dc")
        # bushy pale brows
        L.path("M 192 200 Q 212 184 242 196 L 240 208 Q 212 198 196 212 Z", fill="#d8d0b0", stroke="#141c0e", sw=1.8)
        L.path("M 320 200 Q 300 184 270 196 L 272 208 Q 300 198 316 212 Z", fill="#d8d0b0", stroke="#141c0e", sw=1.8)
        # long hooked nose
        L.path("M 250 226 C 262 220 280 230 286 246 C 292 258 298 266 302 272 C 292 278 278 276 268 270 C 258 264 246 254 244 244 C 244 236 246 230 250 226 Z", fill=skin_sh, stroke="#141c0e", sw=2.4)
        L.path("M 254 230 C 262 226 274 234 280 246 C 274 244 264 240 256 240 Z", fill=skin_hi, opacity=0.65)
        L.ellipse(290, 270, 5.2, 3.2, fill=skin_dp, opacity=0.9)
        L.ellipse(266, 263, 4.0, 2.6, fill=skin_dp, opacity=0.8)
        # cackling toothy grin
        L.path("M 214 290 C 230 278 248 286 266 286 C 282 286 296 278 304 288 C 302 304 284 314 262 316 C 238 314 218 304 214 290 Z", fill="#1c2410", stroke="#141c0e", sw=2.6)
        for k in range(6):
            tx = 224 + k * 12.5
            ty = 288 + (2 if k in (0, 5) else 0)
            L.poly([(tx, ty), (tx + 9.5, ty + 1), (tx + 4.8, ty + 10)], fill="#f0ead0", stroke="#2a2214", sw=1.4)
        tusk(L, 230, 304, 10, 16, lean=-3, fill="#f4eed8", shade="#c0b490", sw=1.8)
        tusk(L, 284, 304, 10, 16, lean=3, fill="#f4eed8", shade="#c0b490", sw=1.8)
        L.path("M 222 298 C 238 308 246 310 262 310 C 278 310 288 304 298 296", fill=None, stroke=skin_dp, sw=2.0, opacity=0.6)
    S.draw(features, "features", blur=0.2)

    # pointed floppy shaman hood with bone & feather trinkets
    def hood_top(L):
        # hood crown & long floppy point bending to the right
        L.path("M 176 212 C 168 164 184 112 216 82 C 244 56 280 36 318 30 C 348 26 372 36 380 54 C 356 52 336 60 322 78 C 342 78 356 90 360 108 C 340 102 320 106 304 118 C 322 128 330 148 326 170 C 318 194 300 212 280 220 L 292 240 C 270 228 246 224 226 224 L 204 244 C 198 230 190 220 176 212 Z", fill=hood, stroke="#160a0e", sw=2.8)
        L.path("M 176 212 C 168 164 184 112 216 82 C 240 58 270 40 302 32 C 268 52 238 84 216 128 C 202 158 194 190 196 220 Z", fill=hood_l, opacity=0.9)
        L.path("M 216 128 C 200 158 192 186 194 212", fill=None, stroke=hood_h, sw=3.2, opacity=0.75)
        # drooping tip highlight
        L.path("M 300 40 C 330 32 356 38 372 52", fill=None, stroke=hood_h, sw=3.4, opacity=0.8)
        # hood folds
        for (d, col, sw, op) in [("M 244 82 C 226 108 212 144 206 186", hood_d, 2.6, 0.6), ("M 282 72 C 262 96 250 128 246 166", hood_d, 2.4, 0.55),
                                 ("M 318 86 C 300 104 288 128 284 152", hood_d, 2.2, 0.5)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # patch with stitches on the hood
        L.path("M 262 74 L 300 64 L 310 96 L 272 106 Z", fill="#4a7a4a", stroke="#160a0e", sw=2.2)
        for k in range(3):
            L.line(268 + k * 10, 72 - k * 2.4, 270 + k * 10, 66 - k * 2.4, bone, sw=2.0, opacity=0.85)
            L.line(274 + k * 10, 104 - k * 2.4, 276 + k * 10, 110 - k * 2.4, bone, sw=2.0, opacity=0.85)
        # dangling bone & bead charms from the hood edge
        for (hx, hy, ln) in [(184, 210, 26), (326, 190, 24), (338, 156, 22)]:
            L.line(hx, hy, hx, hy + ln, "#2a1c12", sw=2.2)
            L.poly([(hx - 4, hy + ln), (hx + 4, hy + ln), (hx + 1.4, hy + ln + 15), (hx - 1.4, hy + ln + 15)], fill=bone, stroke="#2a1c10", sw=1.8)
            L.circle(hx, hy + 6, 3.6, fill=hood_h)
        # feather & horn trinket at the left temple
        L.path("M 186 190 C 172 172 164 148 168 124 C 178 140 190 158 198 178 Z", fill="#4a9a5a", stroke="#0e1c10", sw=2.2)
        L.path("M 186 186 C 176 168 170 148 170 132", fill=None, stroke="#a8e8b0", sw=2.0, opacity=0.85)
        L.circle(190, 192, 6.0, fill=bone, stroke="#2a1c10", sw=1.8)
    S.draw(hood_top, "hood_top", blur=0.3)

    rims(S, [([(176, 160), (168, 196), (176, 222)], "#c8f0a0", 3.8, 0.8),
             ([(56, 470), (66, 430), (100, 400), (150, 386)], "#b8e890", 3.4, 0.75),
             ([(248, 60), (290, 38), (332, 30), (368, 44)], "#e0a890", 3.8, 0.8),
             ([(456, 132), (450, 166), (440, 196)], "#b8ffcc", 3.0, 0.8)])
    sparkles(S, [(104, 108, 5.5, 0.85), (392, 106, 5, 0.85), (446, 300, 4.5, 0.8), (62, 300, 4, 0.75), (330, 34, 4, 0.75)],
             color="#e0ffe0", glow_color="#5fe87a", dots=30, dot_colors=["#e0ffe0", "#b8ffcc", "#7fe07a", "#ffffff"], seed=2713,
             avoid=lambda x, y: 170 < x < 345 and 110 < y < 420)
    S.glow(446, 150, 150, 170, "#4fe87a", inner=0.4, power=2.2, opacity=0.3, mode="screen")
    S.glow(80, 280, 190, 250, "#58c86a", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_goblin_shaman", accent="#7fe07a", vg=0.64, seed=2711)


# ============================================================================
# 18. THRAIN - dwarf tank, horned helm, huge red braided beard, warhammer
# ============================================================================
def portrait_thrain():
    S = Scene("portrait_thrain", W, H)
    portrait_bg(S, accent="#f09a40", seed=2801, mid="#1a1a2a", glow="#3a3a4a", glow_y=205)
    skin, skin_sh, skin_dp, skin_hi = "#e8a67e", "#ba7456", "#8c5040", "#ffd2ac"
    hair_b, hair_l, hair_h, hair_d = "#b84a24", "#e2783a", "#f6a45c", "#6a2610"
    steel, steel_l, steel_h, steel_d = "#8a96a8", "#c4d0de", "#eef4fa", "#4c586c"
    gold, gold_l, gold_d = "#d8a848", "#f8dc88", "#8a6424"
    cloth, cloth_l, cloth_d = "#7a3a24", "#a85a34", "#40200e"
    horn, horn_l, horn_d = "#e8dcc0", "#fff6e0", "#a89070"
    lash = "#2a160e"
    P = dict(armor=steel, armor_l=steel_l, armor_h=steel_h, armor_d=steel_d, gold=gold, gold_l=gold_l, gold_d=gold_d,
             cloth=cloth, cloth_l=cloth_l, cloth_d=cloth_d, cape="#4a2e24", cape_l="#6e4a38", cape_d="#241410", cape_trim=gold,
             emblem_col=gold_l, emblem_col2=gold, emblem_bg="#2c3648", emblem_bg2="#3e4c62")
    generic_bust(S, P, emblem="hammer", sash_side=-1, back_collar=True)

    # warhammer behind right shoulder (big blocky head)
    def hammer(L):
        L.line(508, 526, 432, 170, "#120c0a", sw=14.0)
        L.line(508, 526, 432, 170, "#5c4634", sw=9.0)
        L.line(505, 526, 429, 170, "#a0805c", sw=2.2, opacity=0.85)
        # hammer head: rotated blocky steel block around (430, 160)
        hx, hy, ang = 430, 164, -18
        def R(px, py):
            a = math.radians(ang)
            return (hx + px * math.cos(a) - py * math.sin(a), hy + px * math.sin(a) + py * math.cos(a))
        head = [R(-64, -40), R(62, -40), R(72, -16), R(72, 16), R(62, 40), R(-64, 40), R(-72, 16), R(-72, -16)]
        L.poly(head, fill=steel, stroke="#0e1622", sw=3.0)
        L.poly([R(-62, -38), R(60, -38), R(66, -18), R(-66, -18)], fill=steel_l, opacity=0.92)
        L.poly([R(44, 10), R(70, 8), R(62, 38), R(44, 38)], fill=steel_d, opacity=0.8)
        L.poly([R(-68, 12), R(-56, 12), R(-56, 36), R(-64, 36)], fill=steel_d, opacity=0.75)
        # gold bands & rune on the hammer head
        L.poly([R(-10, -40), R(10, -40), R(10, 40), R(-10, 40)], fill=gold_d, opacity=0.95)
        L.poly([R(-4, -38), R(2, -38), R(2, 38), R(-4, 38)], fill=gold, opacity=0.95)
        L.poly([R(-26, -10), R(-18, -10), R(-18, 10), R(-26, 10)], fill="#c8d4e2", stroke="#0e1622", sw=1.6)
        L.poly([R(24, -10), R(32, -10), R(32, 10), R(24, 10)], fill="#c8d4e2", stroke="#0e1622", sw=1.6)
        # side spike
        L.poly([R(-72, -12), R(-94, 0), R(-72, 12)], fill=steel_l, stroke="#0e1622", sw=2.4)
        L.poly([R(72, -12), R(92, 0), R(72, 12)], fill=steel, stroke="#0e1622", sw=2.4)
        # collar rings on shaft
        for t in (0.30, 0.52):
            x, y = lerp(508, 432, t), lerp(526, 170, t)
            L.line(x - 9, y + 3, x + 9, y - 3, gold, sw=5.4)
        # leather grip wraps lower on shaft
        for k in range(4):
            x, y = lerp(508, 432, 0.72 + k * 0.05), lerp(526, 170, 0.72 + k * 0.05)
            L.line(x - 8, y + 3, x + 8, y - 3, cloth_d, sw=4.0, opacity=0.85)
    S.draw(hammer, "hammer", blur=0.35)

    # round iron-banded shield rim behind left shoulder
    def shield(L):
        cx, cy, r = 88, 462, 82
        L.circle(cx, cy, r, fill="#5a3c28", stroke="#140e0a", sw=3.0)
        L.circle(cx, cy, r - 10, fill=steel_d, stroke="#140e0a", sw=2.6)
        L.circle(cx - 6, cy - 6, r - 26, fill=steel, opacity=0.85)
        L.circle(cx, cy, 30, fill=gold, stroke="#14100c", sw=2.8)
        L.circle(cx - 6, cy - 6, 14, fill=gold_l, opacity=0.9)
        for k in range(8):
            a = k * math.tau / 8 + 0.2
            L.circle(cx + math.cos(a) * (r - 5), cy + math.sin(a) * (r - 5), 5.4, fill=gold, stroke="#14100c", sw=1.6)
        L.path(f"M {cx - r + 14} {cy - 30} A {r - 18} {r - 18} 0 0 1 {cx + 10} {cy - r + 16}", fill=None, stroke=steel_h, sw=3.4, opacity=0.8)
    S.draw(shield, "shield", blur=0.35)

    # neck (short, thick)
    plain_neck(S, skin, skin_sh, skin_dp, width=44, top=296, bottom=400)

    # hair back (red, under helm)
    def hair_back(L):
        L.path("M 172 236 C 158 194 164 140 196 110 C 218 92 242 88 256 92 C 270 88 294 92 316 110 C 348 140 354 194 340 236 C 326 260 300 280 256 288 C 212 280 186 260 172 236 Z", fill=hair_b)
    S.draw(hair_back, "hair_back", blur=0.4)

    face_base(S, {"skin": skin, "skin_sh": skin_sh, "skin_dp": skin_dp, "skin_hi": skin_hi}, top=118, jaw=1.05, chin=324, temple=75, cheek=72, jaw_w=47,
              blush="#d6745a", blush_op=0.34, eye_y=228, eye_d=34, side_shade=0.68)
    def extras(L):
        for (x0, y0, x1, y1) in [(224, 182, 248, 180), (264, 180, 288, 182), (232, 192, 252, 191), (260, 191, 280, 192), (206, 270, 200, 282), (306, 270, 312, 282)]:
            L.line(x0, y0, x1, y1, skin_sh, sw=2.4, opacity=0.6)
        L.ellipse(256, 252, 16, 11, fill="#e07a60", opacity=0.35)
        # freckles
        rnd = random.Random(2802)
        for _ in range(10):
            x = rnd.uniform(210, 302)
            y = rnd.uniform(238, 262)
            L.circle(x, y, rnd.uniform(0.8, 1.5), fill=skin_dp, opacity=0.5)
    S.draw(extras, "extras", blur=0.4)
    face_features(S, {"eye_y": 228, "eye_d": 34, "ew": 23.5, "eh": 11.2, "tilt": 1.2, "sharp": 1.0,
                      "iris": ("#8a5a2c", "#e2b060", "#4a2a10"), "pupil": "#1e1008", "lash": lash, "white": "#f8f2ea",
                      "brow_color": hair_b, "brow_style": "arch", "brow_thick": 7.0, "brow_slope": -0.6, "brow_lift": -1.0, "brow_len": 35,
                      "nose_style": "soft", "nose_y": 256, "nose_len": 11, "nose_shadow": skin_dp, "nose_hi": skin_hi,
                      "mouth_style": "confident", "mouth_y": 286, "mouth_w": 13, "mouth_dark": "#6a3428", "mouth_shadow": skin_sh, "mouth_lw": 2.9})

    # bulbous nose & red moustache / beard
    def beard(L):
        # big bulbous nose
        L.ellipse(256, 254, 17, 14, fill=skin_sh)
        L.ellipse(254, 250, 13, 10, fill=skin_hi, opacity=0.55)
        L.ellipse(244, 258, 4.2, 2.8, fill=skin_dp, opacity=0.8)
        L.ellipse(268, 258, 4.2, 2.8, fill=skin_dp, opacity=0.8)
        # huge red beard mass covering jaw, cheeks & lower face
        L.path("M 176 240 C 168 290 186 344 214 388 C 232 418 244 452 256 478 C 268 452 280 418 298 388 C 326 344 344 290 336 240 "
               "C 326 282 310 306 286 318 C 274 300 264 290 256 284 C 248 290 238 300 226 318 C 202 306 186 282 176 240 Z", fill=hair_b)
        # lit left locks
        L.path("M 182 250 C 178 296 194 342 220 384 C 234 408 244 438 254 462 C 240 420 224 376 206 332 C 194 302 186 276 182 250 Z", fill=hair_l, opacity=0.9)
        L.path("M 190 270 C 190 306 204 342 224 376", fill=None, stroke=hair_h, sw=3.4, opacity=0.8)
        L.path("M 214 330 C 228 368 242 408 254 448", fill=None, stroke=hair_h, sw=2.8, opacity=0.75)
        L.path("M 330 250 C 336 296 320 342 294 384 C 280 408 268 438 258 462 C 272 420 288 376 306 332 C 318 302 326 276 330 250 Z", fill=hair_d, opacity=0.55)
        # central flow lines
        for (d, col, sw, op) in [("M 256 290 C 254 340 252 400 256 456", hair_d, 2.6, 0.6), ("M 238 320 C 236 360 242 404 252 444", hair_d, 2.2, 0.5),
                                 ("M 274 320 C 276 360 270 404 260 444", hair_d, 2.2, 0.5), ("M 206 316 C 208 350 222 386 240 420", hair_l, 2.6, 0.75),
                                 ("M 306 316 C 304 350 290 386 272 420", hair_l, 2.4, 0.6)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
        # two thick front braids with gold rings
        for (pts, side) in [([(224, 372), (220, 400), (222, 428), (228, 456)], -1), ([(288, 372), (292, 400), (290, 428), (284, 456)], 1)]:
            for i in range(len(pts) - 1):
                x0, y0 = pts[i]
                x1, y1 = pts[i + 1]
                cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
                ang = math.degrees(math.atan2(y1 - y0, x1 - x0)) - 90
                lobe = side * (-1 if i % 2 == 0 else 1)
                L.ellipse(cx, cy, 17, 14.5, fill=hair_d, rot=ang)
                L.ellipse(cx + lobe * 2.5, cy, 14.5, 12, fill=hair_b, rot=ang)
                L.ellipse(cx - 3 + lobe * 2.5, cy - 2.5, 9, 6.5, fill=hair_l, rot=ang, opacity=0.9)
                L.ellipse(cx - 5 + lobe * 2.5, cy - 5, 4.4, 3.0, fill=hair_h, rot=ang, opacity=0.85)
            ex, ey = pts[-1]
            L.ellipse(ex, ey, 15, 5.6, fill=gold, stroke=gold_d, sw=2.2)
            L.ellipse(ex, ey - 1.2, 12, 1.8, fill=gold_l, opacity=0.85)
            L.poly([(ex, ey + 5), (ex + 8, ey + 16), (ex, ey + 32), (ex - 8, ey + 16)], fill=hair_b, stroke=hair_d, sw=2.2)
            L.line(ex, ey + 10, ex, ey + 28, hair_l, sw=2.2, opacity=0.85)
        # bushy moustache sweeping into the beard
        L.path("M 256 282 C 236 270 206 270 184 292 C 196 306 214 306 228 298 C 240 290 250 290 256 294 C 262 290 272 290 284 298 C 298 306 316 306 328 292 C 306 270 276 270 256 282 Z", fill=hair_b)
        L.path("M 256 282 C 238 272 212 272 192 288 C 210 284 232 282 250 290 Z", fill=hair_l, opacity=0.9)
        L.path("M 256 282 C 274 272 300 272 320 288 C 302 284 280 282 262 290 Z", fill=hair_d, opacity=0.6)
        L.path("M 232 290 C 212 286 196 288 184 294", fill=None, stroke=hair_h, sw=2.6, opacity=0.8)
    S.draw(beard, "beard", blur=0.35)

    # horned steel helmet
    def helm(L):
        # curved horns (behind dome)
        for s in (-1, 1):
            bx, by = 256 + s * 70, 164
            L.path(f"M {bx:.1f} {by - 16:.1f} C {bx + s * 26:.1f} {by - 42:.1f} {bx + s * 50:.1f} {by - 76:.1f} {bx + s * 42:.1f} {by - 118:.1f} "
                   f"C {bx + s * 68:.1f} {by - 84:.1f} {bx + s * 66:.1f} {by - 36:.1f} {bx + s * 22:.1f} {by + 20:.1f} Z", fill=horn, stroke="#241a10", sw=2.8)
            L.path(f"M {bx + s * 10:.1f} {by - 14:.1f} C {bx + s * 28:.1f} {by - 42:.1f} {bx + s * 46:.1f} {by - 74:.1f} {bx + s * 42:.1f} {by - 108:.1f}", fill=None, stroke=horn_l, sw=3.0, opacity=0.85)
            for k in range(4):
                t = (k + 0.8) / 5.0
                hx = bx + s * lerp(14, 50, t) * 0.86
                hy = by - lerp(14, 92, t) + 6
                L.path(f"M {hx - s * 9:.1f} {hy + 4:.1f} Q {hx:.1f} {hy - 4:.1f} {hx + s * 5:.1f} {hy + 2:.1f}", fill=None, stroke=horn_d, sw=2.4, opacity=0.75)
            # gold horn base rings
            L.ellipse(bx + s * 12, by - 4, 30, 10, fill=None, stroke=gold, sw=3.4, rot=s * 30)
        # dome
        L.path("M 176 200 C 170 142 206 102 256 102 C 306 102 342 142 336 200 C 332 178 322 164 308 158 C 286 150 226 150 204 158 C 190 164 180 178 176 200 Z", fill=steel)
        L.path("M 176 200 C 170 142 206 102 256 102 C 232 110 206 132 192 166 C 184 180 178 190 176 200 Z", fill=steel_l, opacity=0.95)
        L.path("M 256 102 C 286 102 314 118 328 144 C 310 128 288 118 256 114 Z", fill=steel_h, opacity=0.75)
        L.path("M 336 200 C 342 142 306 102 256 102 C 280 110 300 128 312 154 Z", fill=steel_d, opacity=0.6)
        # gold brow band with rivets + center plate
        L.path("M 174 192 C 196 170 226 162 256 162 C 286 162 316 170 338 192 L 334 202 C 314 182 286 174 256 174 C 226 174 198 182 178 202 Z", fill=gold)
        L.path("M 178 190 C 198 170 226 162 256 162", fill=None, stroke=gold_l, sw=2.2, opacity=0.92)
        for k in range(7):
            t = (k + 0.5) / 7.0
            px = 184 + t * 144
            py = 190 - math.sin(t * math.pi) * 15 - 3
            L.circle(px, py, 3.2, fill=gold_l, stroke=gold_d, sw=1.2)
        L.poly([(256, 160), (270, 184), (256, 208), (242, 184)], fill=steel_l, stroke="#241a10", sw=2.2)
        L.poly([(256, 166), (263, 184), (256, 198), (249, 184)], fill="#ffcf70")
        L.path("M 198 154 C 214 130 236 116 260 112", fill=None, stroke="#ffffff", sw=3.4, opacity=0.85)
        # cheek guards beside face
        L.path("M 174 196 C 164 224 162 256 172 284 L 190 276 C 180 252 178 222 186 200 Z", fill=steel)
        L.path("M 338 196 C 348 224 350 256 340 284 L 322 276 C 332 252 334 222 326 200 Z", fill=steel_d)
    S.draw(helm, "helm", blur=0.3)

    rims(S, [([(176, 150), (164, 190), (160, 230)], "#ffe0a8", 4.0, 0.85),
             ([(36, 470), (44, 420), (80, 384), (128, 368)], "#ffd088", 3.6, 0.8),
             ([(184, 292), (190, 340), (212, 386)], "#ffb878", 3.4, 0.7),
             ([(238, 98), (208, 110), (184, 134)], "#ffe8b8", 3.6, 0.8),
             ([(452, 140), (458, 220), (476, 320)], "#ffd28a", 3.0, 0.65)])
    sparkles(S, [(104, 110, 6, 0.9), (404, 92, 5, 0.85), (446, 300, 4, 0.75), (62, 300, 4, 0.75), (352, 54, 4, 0.75)],
             color="#fff0cc", glow_color="#ffb050", dots=28, dot_colors=["#fff0cc", "#ffd890", "#ffffff"], seed=2813,
             avoid=lambda x, y: 170 < x < 345 and 110 < y < 430)
    S.glow(80, 280, 190, 250, "#ffa850", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_thrain", accent="#f09a40", vg=0.62, seed=2811)


# ============================================================================
# 19. KREX - lizardman champion, teal scales, orange crest, spear & buckler
# ============================================================================
def portrait_krex():
    S = Scene("portrait_krex", W, H)
    portrait_bg(S, accent="#5fcf9a", seed=2901, mid="#0f1e26", glow="#1e3c3a", glow_y=205)
    scale, scale_l, scale_d, scale_h = "#3f9088", "#2a6864", "#163c40", "#84d0bc"
    belly, belly_l, belly_d = "#a8d8b8", "#c8eccf", "#7ab498"
    crest, crest_l, crest_d = "#c85a30", "#f08a50", "#7a2e1a"
    horn, horn_l, horn_d = "#e2d6b0", "#f8f0d8", "#8e7a56"
    leather, leather_l, leather_d = "#5a3c2a", "#8c6646", "#33200f"
    bronze, bronze_l, bronze_d = "#b87a3a", "#e8b060", "#6a4220"
    steel, steel_l, steel_d = "#b8c4d4", "#f0f5fb", "#64748c"
    bone, bone_l = "#ebe0c0", "#fcf4dc"

    # faint scaled sigil arcs in bg
    def bg_fx(L):
        for (r, a0, a1) in [(210, -150, -100), (210, -80, -30), (210, 30, 80), (210, 100, 150)]:
            L.polyline(arc_pts(256, 236, r, a0, a1), stroke="#8fe0c0", sw=2.0, opacity=0.24)
    S.draw(bg_fx, "bg_fx", blur=0.5, mode="screen")

    # spear behind right shoulder
    def spear(L):
        L.line(512, 528, 438, 138, "#0c1414", sw=12.0)
        L.line(512, 528, 438, 138, "#8a6a44", sw=7.4)
        L.line(509, 528, 435, 138, "#c8a878", sw=2.0, opacity=0.85)
        # leaf-shaped steel spearhead
        L.poly([(424, 140), (450, 128), (468, 54), (438, 86)], fill=steel_l, stroke="#0c1414", sw=2.6)
        L.poly([(428, 134), (443, 127), (460, 68), (441, 90)], fill="#ffffff", opacity=0.9)
        L.poly([(424, 140), (438, 86), (468, 54), (458, 88)], fill=steel_d, opacity=0.6)
        # bronze binding & tassel
        L.path("M 426 140 C 446 132 462 134 476 144 L 466 148 L 444 142 L 428 150 Z", fill=bronze, stroke="#1a120a", sw=2.2)
        L.path("M 430 146 C 422 164 424 180 436 194 C 434 176 438 160 446 148 Z", fill=crest, stroke="#1a120a", sw=2.0)
        for k in range(3):
            L.line(466 - k * 2, 176 + k * 26, 494 - k * 2, 168 + k * 26, bronze, sw=5.0)
    S.draw(spear, "spear", blur=0.35)

    # scaled shoulders & chest
    def bust(L):
        L.path("M 40 524 C 50 452 86 400 150 374 C 190 358 228 372 256 392 C 284 372 322 358 362 374 C 426 400 462 452 472 524 Z", fill=scale)
        L.path("M 40 524 C 50 452 86 400 150 374 C 178 362 204 364 226 374 C 178 398 128 452 102 524 Z", fill=scale_h, opacity=0.45)
        L.path("M 472 524 C 462 452 426 400 362 374 C 334 362 308 364 286 374 C 334 398 384 452 410 524 Z", fill=scale_d, opacity=0.82)
        # lighter belly/chest plates
        L.path("M 196 448 C 216 420 236 400 256 388 C 276 400 296 420 316 448 C 330 476 338 502 340 524 L 172 524 C 174 502 182 476 196 448 Z", fill=belly)
        for k in range(5):
            yy = 436 + k * 20
            L.path(f"M {204 - k * 5:.1f} {yy:.1f} Q 256 {yy + 14:.1f} {308 + k * 5:.1f} {yy:.1f}", fill=None, stroke=belly_d, sw=3.0, opacity=0.75)
        L.path("M 198 450 C 218 422 238 402 256 392 C 240 410 224 436 212 470 Z", fill=belly_l, opacity=0.8)
        # scale texture arcs on shoulders
        rnd = random.Random(2902)
        for _ in range(34):
            side = rnd.choice((-1, 1))
            x = 256 + side * rnd.uniform(96, 206)
            y = rnd.uniform(392, 516)
            r = rnd.uniform(8, 14)
            col = scale_h if side < 0 else scale_l
            L.path(f"M {x - r:.1f} {y:.1f} Q {x:.1f} {y + r * 0.9:.1f} {x + r:.1f} {y:.1f}", fill=None, stroke=col, sw=2.2, opacity=0.45)
        # leather harness straps
        L.path("M 148 384 L 178 374 L 372 524 L 338 524 Z", fill=leather, stroke="#140e0a", sw=2.6)
        L.path("M 148 384 L 160 380 L 352 524 L 338 524 Z", fill=leather_l, opacity=0.85)
        L.path("M 366 380 L 338 372 L 132 524 L 164 524 Z", fill=leather, stroke="#140e0a", sw=2.6)
        for k in range(4):
            t = (k + 0.5) / 4.5
            L.circle(lerp(160, 342, t), lerp(388, 506, t), 4.6, fill=bronze, stroke="#1a120a", sw=1.4)
        # shoulder spikes (small teal/bone spikes)
        for (sx, sy, tx, ty) in [(96, 388, 72, 344), (132, 374, 126, 326), (408, 386, 432, 342), (372, 372, 380, 324)]:
            L.poly([(sx - 12, sy + 6), (tx, ty), (sx + 12, sy + 4)], fill=horn, stroke="#1a1810", sw=2.4)
            L.line(sx, sy, tx, ty, horn_l, sw=2.0, opacity=0.7)
    S.draw(bust, "bust", blur=0.4)

    # round bronze buckler at lower-left
    def buckler(L):
        cx, cy, r = 76, 462, 80
        L.circle(cx, cy, r, fill=bronze, stroke="#1a120a", sw=3.2)
        L.circle(cx, cy, r - 12, fill=scale_d, stroke="#1a120a", sw=2.6)
        L.circle(cx - 6, cy - 6, r - 26, fill=scale, opacity=0.95)
        L.circle(cx, cy, 26, fill=bronze, stroke="#1a120a", sw=2.8)
        L.circle(cx - 6, cy - 6, 12, fill=bronze_l, opacity=0.9)
        for k in range(10):
            a = k * math.tau / 10
            L.circle(cx + math.cos(a) * (r - 6), cy + math.sin(a) * (r - 6), 5.0, fill=bronze_l, stroke="#1a120a", sw=1.6)
        # teal spiral engraving
        pts = [(cx + math.cos(t * 0.5) * (8 + t * 3.4), cy + math.sin(t * 0.5) * (8 + t * 3.4)) for t in range(14)]
        L.polyline(pts, stroke=bronze_l, sw=2.8, opacity=0.8)
        L.path(f"M {cx - r + 16} {cy - 28} A {r - 20} {r - 20} 0 0 1 {cx + 10} {cy - r + 18}", fill=None, stroke="#ffe2a8", sw=3.4, opacity=0.85)
    S.draw(buckler, "buckler", blur=0.35)

    # thick neck
    def neck(L):
        L.path("M 222 300 L 208 380 C 214 410 236 424 256 428 C 282 424 304 406 310 376 L 312 280 Z", fill=scale)
        L.path("M 222 300 L 212 380 C 218 404 236 416 256 420 C 240 406 232 388 232 364 L 238 300 Z", fill=scale_h, opacity=0.75)
        L.path("M 300 296 L 310 376 C 306 400 290 416 270 422 C 286 408 294 388 294 364 L 288 296 Z", fill=scale_d, opacity=0.8)
        # neck belly plates (front)
        for k in range(4):
            yy = 330 + k * 22
            L.path(f"M 240 {yy} Q 262 {yy + 12} 288 {yy - 2}", fill=None, stroke=belly_d, sw=5.0, opacity=0.55)
        # scales
        for (x, y, r) in [(240, 318, 8), (268, 330, 9), (288, 350, 8), (244, 356, 7), (278, 376, 8)]:
            L.path(f"M {x - r} {y} Q {x} {y + r} {x + r} {y}", fill=None, stroke=scale_l, sw=2.4, opacity=0.6)
    S.draw(neck, "neck", blur=0.4)

    # head (3/4 profile facing screen-left)
    def head(L):
        # ---- lower jaw (open maw) ----
        L.path("M 88 280 C 110 292 150 300 196 296 C 232 292 262 286 286 274 L 300 312 C 268 336 220 348 168 342 C 128 336 96 318 76 296 Z", fill=scale)
        L.path("M 76 296 C 96 318 128 336 168 342 C 220 348 268 336 300 312 L 290 336 C 256 356 206 362 160 354 C 116 346 82 326 62 302 Z", fill=belly)
        L.path("M 66 300 C 88 320 122 336 164 342", fill=None, stroke=belly_l, sw=3.0, opacity=0.75)
        # ---- mouth interior ----
        L.path("M 84 268 C 120 274 180 276 258 266 C 264 284 280 296 286 300 C 256 318 206 326 160 320 C 124 316 96 300 78 282 Z", fill="#5e1626")
        # tongue
        L.path("M 104 288 C 140 296 190 300 240 292 C 248 300 236 310 214 314 C 180 318 136 312 108 300 Z", fill="#c84a48")
        L.path("M 116 292 C 150 298 190 300 228 296", fill=None, stroke="#e87870", sw=2.4, opacity=0.7)
        # ---- upper skull / snout ----
        upper = ("M 288 300 C 304 266 318 224 300 182 C 288 154 264 138 236 138 C 214 138 196 150 178 166 C 156 178 126 190 100 206 "
                 "C 84 216 72 232 72 248 C 72 258 78 266 88 268 C 132 274 190 276 258 266 C 270 280 280 294 288 300 Z")
        L.path(upper, fill=scale)
        # lit top plane of the snout
        L.path("M 300 182 C 288 154 264 138 236 138 C 214 138 196 150 178 166 C 156 178 126 190 100 206 C 84 216 72 232 72 248 C 80 236 98 224 124 214 C 152 202 186 196 214 186 C 240 176 262 174 280 186 C 288 194 296 204 300 220 Z", fill=scale_h, opacity=0.55)
        # darker lower snout & cheek
        L.path("M 288 300 C 296 280 306 256 306 232 C 292 246 272 256 250 260 C 224 266 196 270 168 270 C 204 276 232 272 258 266 C 270 280 280 294 288 300 Z", fill=scale_d, opacity=0.75)
        # snout ridge highlight
        L.path("M 96 214 C 130 196 176 182 216 172 C 244 166 270 166 288 180", fill=None, stroke="#c8f4e4", sw=3.6, opacity=0.7)
        # nostril
        L.ellipse(96, 232, 8, 5.5, fill=scale_d, rot=-30)
        L.ellipse(94, 230, 4, 2.4, fill="#0c2224", rot=-30)
        # scales on cheek & snout
        rnd = random.Random(2903)
        for _ in range(26):
            x = rnd.uniform(150, 300)
            y = rnd.uniform(190, 280)
            r = rnd.uniform(6, 10)
            L.path(f"M {x - r:.1f} {y:.1f} Q {x:.1f} {y + r * 0.85:.1f} {x + r:.1f} {y:.1f}", fill=None, stroke=scale_l, sw=2.2, opacity=0.5)
        # ---- teeth ----
        up_teeth = [(94, 268, 11, 16), (112, 270, 12, 20), (134, 272, 11, 17), (156, 273, 12, 21), (180, 273, 11, 17), (202, 272, 12, 22),
                    (226, 270, 11, 18), (248, 268, 12, 20), (268, 264, 10, 15)]
        for (tx, ty, w, h) in up_teeth:
            L.poly([(tx - w * 0.5, ty), (tx + w * 0.5, ty), (tx + 1.2, ty + h)], fill="#f4eed8", stroke="#2a2218", sw=1.8)
        lo_teeth = [(104, 298, 10, 15), (124, 304, 11, 19), (148, 310, 11, 17), (172, 314, 12, 20), (198, 314, 11, 17), (222, 310, 12, 19),
                    (246, 304, 11, 16), (266, 296, 10, 14)]
        for (tx, ty, w, h) in lo_teeth:
            L.poly([(tx - w * 0.5, ty), (tx + w * 0.5, ty), (tx + 0.8, ty - h)], fill="#ece2c8", stroke="#2a2218", sw=1.8)
        # big fangs
        L.poly([(150, 318), (166, 320), (160, 292)], fill="#f8f2e0", stroke="#2a2218", sw=2.0)
        L.poly([(236, 312), (252, 308), (246, 282)], fill="#f8f2e0", stroke="#2a2218", sw=2.0)
        # jaw line
        L.path("M 88 268 C 132 274 190 276 258 266", fill=None, stroke="#102426", sw=3.0, opacity=0.85)
        L.path("M 78 292 C 100 314 132 330 170 336 C 214 342 258 332 290 314", fill=None, stroke="#102426", sw=2.8, opacity=0.8)
        # jaw hinge & cheek spikes
        L.circle(282, 274, 10, fill=scale_d, stroke="#102426", sw=2.4)
        L.poly([(292, 252), (336, 240), (300, 272)], fill=scale_l, stroke="#102426", sw=2.4)
        L.poly([(280, 300), (322, 314), (292, 322)], fill=scale_l, stroke="#102426", sw=2.4)
    S.draw(head, "head", blur=0.35)

    # eye, brow ridge, horns & orange crest
    def eye_crest(L):
        # brow ridge plate over the eye
        L.path("M 204 184 C 218 170 242 166 262 176 C 270 182 276 190 278 200 C 262 190 244 186 226 190 C 216 192 208 196 200 202 Z", fill=scale_d, stroke="#102426", sw=2.4)
        # eye
        L.ellipse(230, 200, 17, 13, fill="#f0d040", stroke="#102426", sw=2.6, rot=-10)
        L.ellipse(230, 200, 12, 9.5, fill="#fff4a0", rot=-10)
        L.ellipse(229, 200, 3.6, 10.5, fill="#1c1404", rot=-10)
        L.circle(224, 195, 3.2, fill="#ffffff", opacity=0.95)
        L.circle(235, 205, 1.8, fill="#ffffff", opacity=0.8)
        # brow highlight
        L.path("M 208 182 C 222 172 242 170 258 178", fill=None, stroke=scale_h, sw=2.6, opacity=0.75)
        # main horns sweeping back from the brow
        for (pts, w) in [([(262, 164), (318, 122), (372, 98), (414, 96), (366, 118), (320, 150), (286, 186)], 1.0),
                         ([(276, 186), (330, 160), (376, 148), (404, 150), (362, 168), (320, 190), (296, 214)], 0.85)]:
            L.path(f"M {pts[0][0]} {pts[0][1]} C {pts[1][0]} {pts[1][1]} {pts[2][0]} {pts[2][1]} {pts[3][0]} {pts[3][1]} "
                   f"C {pts[4][0]} {pts[4][1]} {pts[5][0]} {pts[5][1]} {pts[6][0]} {pts[6][1]} Z", fill=horn, stroke="#1e140c", sw=2.8)
        L.path("M 268 166 C 312 130 356 102 400 96", fill=None, stroke=horn_l, sw=3.2, opacity=0.85)
        for k in range(4):
            t = (k + 0.8) / 5.0
            hx = lerp(270, 372, t)
            hy = lerp(162, 102, t)
            L.path(f"M {hx - 6:.1f} {hy + 8:.1f} Q {hx:.1f} {hy - 4:.1f} {hx + 8:.1f} {hy + 2:.1f}", fill=None, stroke=horn_d, sw=2.4, opacity=0.75)
        L.ellipse(266, 172, 12, 20, fill=None, stroke=bronze, sw=4.0, rot=-30)
        # orange crest spines from crown back down the neck
        for (sx, sy, tx, ty, bx, by) in [(238, 142, 230, 84, 268, 138), (262, 142, 278, 74, 296, 148), (286, 156, 324, 94, 318, 170),
                                         (300, 180, 354, 132, 336, 200), (304, 214, 368, 190, 330, 232), (300, 248, 360, 252, 320, 266)]:
            L.path(f"M {sx} {sy} C {sx + (tx - sx) * 0.3:.1f} {sy + (ty - sy) * 0.5:.1f} {tx - 6:.1f} {ty + 10:.1f} {tx} {ty} "
                   f"C {tx + (bx - tx) * 0.4:.1f} {ty + (by - ty) * 0.6:.1f} {bx + 4:.1f} {by - 6:.1f} {bx} {by} Z", fill=crest, stroke="#2a120c", sw=2.4)
            L.path(f"M {sx + 2} {sy} C {sx + (tx - sx) * 0.3:.1f} {sy + (ty - sy) * 0.5:.1f} {tx - 8:.1f} {ty + 12:.1f} {tx - 2:.1f} {ty + 4:.1f}", fill=None, stroke=crest_l, sw=2.4, opacity=0.8)
    S.draw(eye_crest, "eye_crest", blur=0.3)
    S.glow(230, 200, 34, 26, "#ffe070", inner=0.6, power=2.0, opacity=0.45, mode="screen")

    # bone tooth necklace over the chest
    def necklace(L):
        L.path("M 208 420 C 222 446 240 460 256 466 C 272 460 290 446 304 420", fill=None, stroke="#2a1c12", sw=3.2)
        for (tx, ty, w, h, ln) in [(226, 440, 10, 22, -2), (244, 452, 12, 28, -1), (268, 452, 12, 28, 1), (286, 440, 10, 22, 2)]:
            tusk(L, tx, ty + h, w + 5, h, lean=ln + 4, fill=bone, shade="#b0a078", sw=2.2)
        for (bx, by, col) in [(236, 448, bronze), (256, 462, "#3fa8a0"), (276, 448, bronze)]:
            L.circle(bx, by, 5.4, fill=col, stroke="#1a120a", sw=1.8)
    S.draw(necklace, "necklace", blur=0.3)

    rims(S, [([(300, 182), (288, 154), (262, 140), (236, 138)], "#b8f4e4", 4.2, 0.85),
             ([(78, 222), (100, 204), (140, 188), (182, 170)], "#d8fbf0", 3.8, 0.8),
             ([(62, 300), (92, 318), (130, 330)], "#b8f0d8", 3.4, 0.7),
             ([(258, 140), (280, 96), (296, 78)], "#ffb070", 3.0, 0.75),
             ([(100, 398), (140, 380), (184, 372)], "#b8f4d8", 3.4, 0.65)])
    sparkles(S, [(108, 110, 5.5, 0.85), (398, 90, 5, 0.85), (446, 300, 4, 0.75), (60, 300, 4, 0.75), (352, 52, 4, 0.75)],
             color="#e0fff4", glow_color="#5fd0a8", dots=28, dot_colors=["#e0fff4", "#b8f4d8", "#5fd0a8", "#ffffff"], seed=2913,
             avoid=lambda x, y: 150 < x < 345 and 100 < y < 430)
    S.glow(90, 280, 200, 250, "#4fc89a", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    return portrait_finish(S, "portrait_krex", accent="#5fcf9a", vg=0.64, seed=2911)


# ============================================================================
# 20. SKELETON - undead warrior, cracked skull, ember-lit sockets, crimson rags
# ============================================================================
def portrait_skeleton():
    S = Scene("portrait_skeleton", W, H)
    portrait_bg(S, accent="#8fe0c8", seed=3001, mid="#101624", glow="#26323e", glow_y=205)
    bone, bone_l, bone_h, bone_sh, bone_dp = "#e0d6ba", "#c0b492", "#fbf5e4", "#9e9276", "#625846"
    cloth, cloth_l, cloth_d = "#8a2a2c", "#bc4038", "#4a1418"
    iron, iron_l, iron_d = "#6a5c54", "#9a8a7e", "#362e2a"
    eye_glow, eye_core = "#ff8a3a", "#ffe6b0"
    lash = "#181210"

    # ghostly wisps in the bg
    def wisps(L):
        for (d, col, sw, op) in [("M 60 140 C 110 90 170 120 210 70 C 236 40 280 60 300 30", "#8fe8d4", 9.0, 0.25),
                                 ("M 60 140 C 110 90 170 120 210 70 C 236 40 280 60 300 30", "#d8fff4", 2.4, 0.55),
                                 ("M 470 420 C 430 370 390 390 372 330 C 362 298 388 276 416 290", "#8fe8d4", 8.0, 0.22),
                                 ("M 470 420 C 430 370 390 390 372 330 C 362 298 388 276 416 290", "#d8fff4", 2.2, 0.5)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(wisps, "wisps", blur=2.0, mode="screen")

    # tattered crimson cowl / hood scraps behind
    def hood_rags(L):
        L.path("M 118 512 C 100 430 114 330 148 258 C 176 196 214 152 256 140 C 298 152 336 196 364 258 C 398 330 412 430 394 512 "
               "L 376 478 L 388 440 L 360 430 L 366 384 L 186 384 L 160 470 Z", fill=cloth_d)
        L.path("M 118 512 C 100 430 114 330 148 258 C 170 208 198 170 230 152 C 196 192 168 250 154 322 C 142 388 140 456 148 512 Z", fill=cloth, opacity=0.9)
        L.path("M 148 258 C 176 196 214 152 256 140 C 298 152 336 196 364 258", fill=None, stroke="#e07860", sw=3.0, opacity=0.55)
        # inner shadow
        L.path("M 168 390 C 156 320 168 236 200 188 C 218 162 238 150 256 150 C 274 150 294 162 312 188 C 344 236 356 320 344 390 Z", fill="#180c12")
        # ragged lower cowl points over shoulders (drawn under bust)
    S.draw(hood_rags, "hood_rags", blur=0.5)

    # rusty notched sword at right & round board shield rim at left
    def gear(L):
        # sword blade rising behind right shoulder
        L.poly([(430, 470), (462, 466), (478, 250), (458, 150), (444, 252)], fill="#9a9488", stroke="#141210", sw=2.8)
        L.poly([(434, 464), (448, 462), (462, 166), (452, 252)], fill="#d8d0bc", opacity=0.85)
        L.poly([(454, 462), (462, 466), (476, 254), (462, 166)], fill="#5a544c", opacity=0.8)
        # rust patches & nicks on blade
        for (x, y, r) in [(452, 300, 7), (462, 360, 9), (448, 410, 6), (468, 320, 5)]:
            L.ellipse(x, y, r, r * 1.6, fill="#8a4a2c", opacity=0.55)
        L.poly([(456, 264), (446, 276), (458, 280)], fill="#141210")
        L.poly([(452, 402), (442, 412), (454, 416)], fill="#141210")
        # corroded crossguard
        L.path("M 404 462 C 424 452 470 448 492 460 L 488 474 C 466 464 426 466 408 476 Z", fill=iron, stroke="#141210", sw=2.6)
        L.path("M 408 462 C 428 454 468 452 488 460", fill=None, stroke=iron_l, sw=2.4, opacity=0.85)
        L.poly([(444, 470), (462, 470), (460, 524), (446, 524)], fill="#3a2c22", stroke="#141210", sw=2.2)
        for k in range(3):
            L.line(445, 482 + k * 12, 461, 480 + k * 12, iron_l, sw=2.2, opacity=0.7)
        # round wooden shield rim at left
        cx, cy, r = 72, 468, 80
        L.circle(cx, cy, r, fill="#4a3828", stroke="#141210", sw=3.2)
        L.circle(cx, cy, r - 10, fill=iron, stroke="#141210", sw=2.8)
        L.circle(cx, cy, r - 16, fill="#5c4632", stroke="#141210", sw=2.4)
        for k in range(4):
            x = cx - 52 + k * 34
            L.line(x, cy - 56, x, cy + 56, "#32241a", sw=2.4, opacity=0.7)
        L.circle(cx, cy, 20, fill=iron_l, stroke="#141210", sw=2.8)
        L.circle(cx - 5, cy - 5, 8, fill="#d0bca0", opacity=0.75)
        for k in range(8):
            a = k * math.tau / 8 + 0.3
            L.circle(cx + math.cos(a) * (r - 5), cy + math.sin(a) * (r - 5), 4.6, fill=iron_l, stroke="#141210", sw=1.6)
        # notch & crack in the shield
        L.poly([(126, 430), (104, 444), (130, 452)], fill="#141210")
    S.draw(gear, "gear", blur=0.35)

    # skeletal bust: ribs, spine, collar bones, rag strips, rusty pauldron scrap
    def bust(L):
        # dark under-shadow
        L.path("M 74 524 C 84 456 116 408 168 386 C 200 372 230 382 256 398 C 282 382 312 372 344 386 C 396 408 428 456 438 524 Z", fill="#1c1a20")
        # spine column
        for k in range(6):
            yy = 426 + k * 17
            L.ellipse(256, yy, 15, 8.5, fill=bone, stroke="#1c1612", sw=2.2)
            L.ellipse(253, yy - 2, 7, 3.2, fill=bone_h, opacity=0.85)
            L.circle(256, yy + 3, 3.2, fill=bone_dp, opacity=0.7)
        # ribcage: pairs of curved ribs
        for k in range(4):
            y0 = 438 + k * 21
            spread = 124 - k * 8
            droop = 26 - k * 3
            for s in (-1, 1):
                x_out = 256 + s * spread
                c1x = 256 + s * 30
                c4x = 256 + s * 16
                L.path(f"M 244 {y0 - 14} C {c1x} {y0 - 24} {x_out - s * 20:.1f} {y0 - 12} {x_out:.1f} {y0 + 12} "
                       f"C {x_out - s * 10:.1f} {y0 + 18} {x_out - s * 22:.1f} {y0 + 22} {x_out - s * 34:.1f} {y0 + droop} "
                       f"C {x_out - s * 26:.1f} {y0 + 6} {x_out - s * 52:.1f} {y0 - 6} {c4x} {y0 - 2} Z", fill=bone)
                L.path(f"M {258 + s * 26} {y0 - 16} C {x_out - s * 30:.1f} {y0 - 16} {x_out - s * 8:.1f} {y0 - 2} {x_out:.1f} {y0 + 12}", fill=None, stroke=bone_h, sw=2.6, opacity=0.85)
                L.path(f"M {x_out - s * 6:.1f} {y0 + 22} C {x_out - s * 22:.1f} {y0 + 26} {x_out - s * 36:.1f} {y0 + 30} {x_out - s * 44:.1f} {y0 + droop + 6}", fill=None, stroke=bone_sh, sw=2.2, opacity=0.75)
        # gap between ribs reveals dark cavity
        L.ellipse(256, 498, 42, 30, fill="#18161c", opacity=0.5)
        # breastbone (sternum) plate over the centre
        L.path("M 244 430 L 268 430 L 274 470 L 266 508 L 256 520 L 246 508 L 238 470 Z", fill=bone, stroke="#1c1612", sw=2.6)
        L.path("M 248 434 L 258 434 L 262 470 L 256 500 Z", fill=bone_h, opacity=0.85)
        for k in range(4):
            L.line(242, 446 + k * 15, 270, 444 + k * 15, bone_sh, sw=2.2, opacity=0.7)
        # clavicles (collar bones)
        for s in (-1, 1):
            L.path(f"M 252 420 C {256 + s * 34} 404 {256 + s * 74} 398 {256 + s * 112} 412 C {256 + s * 112} 422 {256 + s * 74} 412 {256 + s * 34} 420 "
                   f"C {256 + s * 20} 424 252 424 252 420 Z", fill=bone, stroke="#1c1612", sw=2.4)
            L.path(f"M {256 + s * 30} 416 C {256 + s * 62} 404 {256 + s * 88} 404 {256 + s * 108} 410", fill=None, stroke=bone_h, sw=2.4, opacity=0.85)
        # left shoulder (screen-left): rusty iron pauldron scrap with rivets
        L.path("M 40 470 C 48 418 88 388 146 384 C 166 384 180 396 184 414 C 148 420 122 444 112 476 C 104 498 72 496 40 470 Z", fill=iron, stroke="#141210", sw=2.8)
        L.path("M 40 470 C 48 418 88 388 146 384 C 160 384 172 390 180 402 C 138 406 98 430 80 474 C 70 488 56 488 40 470 Z", fill=iron_l, opacity=0.85)
        L.path("M 54 468 C 68 434 96 410 140 398", fill=None, stroke="#d0c0a8", sw=2.6, opacity=0.55)
        for (rx, ry) in [(94, 412), (140, 396), (72, 450), (122, 438)]:
            L.circle(rx, ry, 5.0, fill=iron_d)
            L.circle(rx - 1.2, ry - 1.2, 1.8, fill="#c8b498", opacity=0.75)
        for (x0, y0, x1, y1) in [(84, 430, 112, 422), (110, 458, 124, 442), (66, 452, 82, 444)]:
            L.line(x0, y0, x1, y1, "#8a4a2c", sw=3.0, opacity=0.6)
        # tattered crimson cloth wrapped across the right shoulder & chest
        L.path("M 330 384 C 368 388 404 416 424 456 L 452 524 L 392 524 L 372 470 L 350 480 L 344 430 L 326 424 Z", fill=cloth, stroke="#1a0c10", sw=2.6)
        L.path("M 334 390 C 368 396 398 420 416 458 L 436 524 L 414 524 L 396 466 C 382 430 358 404 330 394 Z", fill=cloth_l, opacity=0.85)
        L.path("M 372 470 L 380 524 M 344 430 L 356 478 M 404 444 L 424 524", fill=None, stroke=cloth_d, sw=2.8, opacity=0.6)
        # hanging bone charms & beads on the right shoulder
        L.line(360, 412, 372, 446, "#2a1c12", sw=2.4)
        L.poly([(366, 446), (378, 446), (374, 470), (370, 470)], fill=bone, stroke="#1c1612", sw=2.0)
        # ragged crimson waist wrap over the lower ribs
        L.path("M 150 506 C 210 488 302 488 366 506 L 374 524 L 144 524 Z", fill=cloth_d, opacity=0.9)
        L.path("M 150 506 C 210 490 302 490 366 506", fill=None, stroke="#c85048", sw=2.6, opacity=0.75)
    S.draw(bust, "bust", blur=0.4)

    # cervical vertebrae neck
    def neck(L):
        for k in range(3):
            yy = 328 + k * 20
            L.ellipse(256, yy, 24 - k * 2, 10, fill=bone, stroke="#1c1612", sw=2.4)
            L.ellipse(252, yy - 3, 12, 4, fill=bone_h, opacity=0.8)
            L.circle(256, yy + 4, 4.0, fill=bone_dp, opacity=0.65)
        L.path("M 232 300 L 232 340", fill=None, stroke=bone_sh, sw=10.0, opacity=0.9)
        L.path("M 280 300 L 280 340", fill=None, stroke=bone_sh, sw=10.0, opacity=0.9)
    S.draw(neck, "neck", blur=0.35)

    # skull
    # rebuild skull layer cleanly
    def skull2(L):
        # cranium dome
        d = ("M 256 108 C 204 108 172 144 172 196 C 172 232 186 264 214 286 C 228 298 240 302 246 306 L 266 306 C 272 302 284 298 298 286 "
             "C 326 264 340 232 340 196 C 340 144 308 108 256 108 Z")
        L.path(d, fill=bone, stroke="#1c1612", sw=3.2)
        L.path("M 256 110 C 206 110 174 146 174 196 C 174 228 186 258 210 280 C 198 252 192 224 194 194 C 196 152 220 122 258 114 Z", fill=bone_h, opacity=0.85)
        L.path("M 204 148 C 220 128 240 118 262 116", fill=None, stroke="#ffffff", sw=4.0, opacity=0.75)
        L.path("M 338 196 C 338 146 306 110 256 110 C 292 122 318 154 320 196 C 320 236 306 268 278 292 C 314 270 338 236 338 196 Z", fill=bone_sh, opacity=0.7)
        L.ellipse(186, 218, 10, 22, fill=bone_sh, opacity=0.55, rot=8)
        L.ellipse(326, 218, 10, 22, fill=bone_sh, opacity=0.7, rot=-8)
        # zygomatic arches / cheekbones
        for s in (-1, 1):
            L.path(f"M {256 + s * 58} 246 C {256 + s * 68} 252 {256 + s * 70} 266 {256 + s * 58} 278 C {256 + s * 50} 272 {256 + s * 48} 260 {256 + s * 58} 246 Z", fill=bone, stroke="#1c1612", sw=2.4)
            L.ellipse(256 + s * 58, 262, 5.0, 10, fill=bone_l, opacity=0.85, rot=s * 10)
        # cheek hollows
        L.path("M 196 276 C 206 292 222 300 236 300 L 236 286 C 220 284 208 278 200 268 Z", fill=bone_sh, opacity=0.55)
        L.path("M 316 276 C 306 292 290 300 276 300 L 276 286 C 292 284 304 278 312 268 Z", fill=bone_sh, opacity=0.65)
        # upper jaw (maxilla) down to teeth line
        L.path("M 212 292 C 228 306 242 310 256 310 C 270 310 284 306 300 292 L 296 326 C 282 334 268 336 256 336 C 244 336 230 334 216 326 Z", fill=bone, stroke="#1c1612", sw=2.8)
        L.path("M 216 296 C 232 310 244 314 256 314 L 256 332 C 242 330 228 326 218 320 Z", fill=bone_h, opacity=0.75)
        # nasal cavity (inverted heart / triangle)
        L.path("M 256 252 C 266 252 272 260 270 270 C 268 278 262 282 256 288 C 250 282 244 278 242 270 C 240 260 246 252 256 252 Z", fill="#1c1414")
        L.path("M 256 258 L 256 284", fill=None, stroke=bone_sh, sw=2.2, opacity=0.7)
        # eye sockets: large dark hollows, tilted & angry
        for s in (-1, 1):
            cx = 256 + s * 41
            L.ellipse(cx, 222, 29, 25, fill="#1e1618", rot=s * 10)
            L.ellipse(cx, 222, 25, 21, fill="#0e0a0c", rot=s * 10)
            L.ellipse(cx - 4, 214, 14, 8, fill="#3a2a28", opacity=0.5, rot=s * 10)
            # angry socket ridge above
            L.path(f"M {cx - s * 28:.1f} 198 C {cx - s * 10:.1f} 190 {cx + s * 14:.1f} 194 {cx + s * 28:.1f} 206", fill=None, stroke=bone_sh, sw=4.0, opacity=0.85)
        # glowing ember eyes deep in the sockets
        for s in (-1, 1):
            cx = 256 + s * 41
            L.circle(cx, 224, 8.0, fill=eye_glow, opacity=0.95)
            L.circle(cx, 224, 4.2, fill=eye_core, opacity=0.98)
            L.circle(cx - 1.2, 222.5, 1.8, fill="#ffffff", opacity=0.95)
    S.draw(skull2, "skull", blur=0.3)
    S.glow(215, 224, 30, 22, "#ff7a30", inner=0.85, power=2.0, opacity=0.72, mode="screen")
    S.glow(297, 224, 30, 22, "#ff7a30", inner=0.85, power=2.0, opacity=0.72, mode="screen")

    # lower jaw (mandible) with teeth rows, slightly open
    def jaw(L):
        # gap shadow
        L.path("M 214 334 C 230 342 244 344 256 344 C 268 344 282 342 298 334 L 300 352 C 284 360 270 362 256 362 C 242 362 228 360 212 352 Z", fill="#1a1214")
        # mandible bone
        L.path("M 196 336 C 208 356 226 372 244 378 C 250 380 262 380 268 378 C 286 372 304 356 316 336 L 306 322 C 294 338 280 346 266 348 L 246 348 C 232 346 218 338 206 322 Z", fill=bone, stroke="#1c1612", sw=3.0)
        L.path("M 200 334 C 212 352 228 366 246 372 L 246 352 C 230 348 216 340 206 324 Z", fill=bone_h, opacity=0.8)
        # lower teeth row (rising from mandible)
        for k in range(7):
            tx = 218 + k * 12.4
            ty = 336 + (2 if k in (0, 6) else 0)
            th = 12 + (3 if k in (1, 5) else 0)
            if k == 3:
                continue  # missing tooth
            L.poly([(tx, ty + 8), (tx + 9.6, ty + 8), (tx + 8.6, ty - th + 6), (tx + 1.2, ty - th + 6)], fill=bone_h, stroke="#1c1612", sw=1.8)
        # upper teeth row (hanging from maxilla)
        for k in range(7):
            tx = 218 + k * 12.4
            th = 13 + (3 if k in (1, 5) else 0)
            if k == 3:
                continue
            L.poly([(tx, 332), (tx + 9.6, 332), (tx + 8.6, 332 + th), (tx + 1.2, 332 + th)], fill=bone_h, stroke="#1c1612", sw=1.8)
        L.line(214, 334, 298, 334, bone_sh, sw=2.4, opacity=0.75)
        # jaw cracks
        L.path("M 230 356 L 236 364 L 232 372", fill=None, stroke=bone_dp, sw=2.2, opacity=0.75)
        L.path("M 284 352 L 280 362 L 286 370", fill=None, stroke=bone_dp, sw=2.2, opacity=0.75)
    S.draw(jaw, "jaw", blur=0.3)

    # skull cracks & chips
    def cracks(L):
        c_dp, c_hi = "#4a4034", "#ffffff"
        for (d, sw) in [("M 240 112 L 232 132 L 244 146 L 236 164 L 250 178", 2.6),
                        ("M 292 122 L 300 140 L 288 152 L 298 168", 2.2),
                        ("M 184 178 L 198 190 L 192 204", 2.0),
                        ("M 322 168 L 314 184 L 324 198 L 318 210", 2.2),
                        ("M 264 300 L 270 312 L 264 322", 2.0)]:
            L.path(d, fill=None, stroke=c_dp, sw=sw, opacity=0.8)
            L.path(d, fill=None, stroke=c_hi, sw=sw * 0.4, opacity=0.55)
        # chipped notch at top-left of cranium
        L.poly([(196, 128), (212, 116), (216, 132), (204, 142)], fill="#0e0c12")
        L.polyline([(196, 128), (204, 142), (216, 132)], stroke=bone_sh, sw=2.2, opacity=0.8)
    S.draw(cracks, "cracks", blur=0.25)

    # ghostly aura & motes
    def aura(L):
        for (d, col, sw, op) in [("M 150 150 C 120 170 104 200 106 236", "#8fe8d4", 4.0, 0.4),
                                 ("M 366 150 C 396 170 412 200 410 236", "#8fe8d4", 4.0, 0.35),
                                 ("M 140 380 C 120 400 112 428 116 456", "#8fe8d4", 3.6, 0.35)]:
            L.path(d, fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(aura, "aura", blur=2.4, mode="screen")
    S.glow(256, 360, 90, 56, "#8fe8d4", inner=0.5, power=2.0, opacity=0.3, mode="screen")

    rims(S, [([(172, 190), (176, 150), (204, 122), (240, 110)], "#b8f4e4", 4.0, 0.8),
             ([(100, 180), (150, 150), (206, 130)], "#d8fff4", 3.0, 0.55),
             ([(40, 468), (48, 420), (86, 390), (144, 386)], "#b8f0e0", 3.2, 0.7)])
    sparkles(S, [(108, 108, 5.5, 0.85), (400, 100, 5, 0.85), (446, 300, 4, 0.75), (62, 300, 4, 0.75), (344, 58, 4, 0.75)],
             color="#d8fff4", glow_color="#7fd8c0", dots=34, dot_colors=["#d8fff4", "#8fe8d4", "#ffd0a0", "#ffffff"], seed=3013,
             avoid=lambda x, y: 170 < x < 342 and 110 < y < 390)
    S.glow(80, 280, 190, 250, "#5fc8b0", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_skeleton", accent="#8fe0c8", vg=0.64, seed=3011)


# ============================================================================
# 21. WYVERN - Vexis, green wyvern & crimson-armoured rider
# ============================================================================
def portrait_wyvern():
    S = Scene("portrait_wyvern", W, H)
    portrait_bg(S, accent="#e85a3a", seed=3101, mid="#141626", glow="#3a2a3a", glow_y=205)
    scale, scale_l, scale_d, scale_h = "#4f9c56", "#2f7042", "#1c462e", "#8fd47c"
    belly, belly_l, belly_d = "#b8d070", "#d8e898", "#7c9c48"
    horn, horn_l, horn_d = "#e4d8ac", "#faf2d8", "#8e7c58"
    maw, tongue = "#6e1c2c", "#c84a48"
    tooth = "#f6efd8"
    red, red_l, red_d = "#b02a2c", "#e24c3c", "#5c1418"
    steel, steel_l, steel_d = "#b0bccc", "#e4ecf6", "#5c687c"
    gold, gold_l, gold_d = "#d8a848", "#f8dc88", "#8a6424"
    eye_c = "#f0d040"

    # wing membrane silhouettes behind
    def wings(L):
        # left wing arc
        L.path("M 40 220 C 90 130 180 92 290 104 C 240 128 200 164 178 214 C 150 180 108 186 60 240 Z", fill=scale_d, stroke="#0e1e16", sw=2.8)
        L.path("M 60 208 C 110 140 190 108 270 108 C 228 130 196 160 176 200 C 150 172 110 178 74 220 Z", fill=scale, opacity=0.7)
        for (x0, y0, x1, y1) in [(236, 108, 110, 190), (210, 128, 120, 200), (186, 152, 100, 196)]:
            L.line(x0, y0, x1, y1, "#7cc070", sw=2.4, opacity=0.6)
        # right wing arc
        L.path("M 470 190 C 430 110 350 76 250 92 C 300 116 330 148 346 190 C 376 160 418 170 456 214 Z", fill=scale_d, stroke="#0e1e16", sw=2.8)
        L.path("M 452 180 C 414 122 342 92 270 96 C 312 116 338 142 350 176 C 374 154 412 162 442 196 Z", fill=scale, opacity=0.65)
    S.draw(wings, "wings", blur=0.5)

    # rider behind (crimson armour, plumed helm, lance)
    def rider(L):
        # rider lance
        L.line(300, 380, 470, 60, "#140e10", sw=9.0)
        L.line(300, 380, 470, 60, "#6a4a34", sw=5.4)
        L.line(470, 60, 490, 34, "#140e10", sw=9.0)
        L.line(470, 60, 490, 34, steel_l, sw=5.0)
        # rider torso (crimson armour) & pauldrons
        L.path("M 342 336 C 350 292 372 268 404 262 C 436 266 456 290 462 336 C 466 368 466 396 462 424 L 352 424 C 346 394 342 366 342 336 Z", fill=red, stroke="#140e10", sw=2.8)
        L.path("M 344 334 C 352 294 372 270 402 264 C 388 286 376 314 372 350 C 370 380 372 404 376 424 L 352 424 C 346 394 342 366 344 334 Z", fill=red_l, opacity=0.9)
        L.path("M 462 388 C 460 360 456 340 448 318 L 440 424 L 462 424 Z", fill=red_d, opacity=0.75)
        # gold chest emblem
        L.circle(410, 332, 20, fill=red_d, stroke=gold, sw=3.2)
        draw_emblem(L, "flame", 410, 332, 13, gold_l, gold, dark="#3a0c10")
        # pauldrons
        L.path("M 334 306 C 340 284 362 272 388 274 C 388 292 378 308 356 314 C 346 312 338 310 334 306 Z", fill=steel, stroke="#140e10", sw=2.6)
        L.path("M 338 302 C 344 286 362 276 384 276 C 372 284 360 294 352 306 Z", fill=steel_l, opacity=0.9)
        L.path("M 458 326 C 470 306 472 288 462 272 C 444 270 428 282 420 300 C 434 316 446 324 458 326 Z", fill=steel, stroke="#140e10", sw=2.6)
        # rider helm + red plume
        L.path("M 404 228 C 402 262 390 284 372 296 L 400 298 L 410 270 L 420 298 L 448 296 C 430 284 420 262 418 228 Z", fill=red, stroke="#140e10", sw=2.6)
        L.path("M 378 220 C 366 190 378 164 402 152 C 394 172 396 192 408 208 C 404 216 392 222 378 220 Z", fill=red_l, stroke="#140e10", sw=2.4)
        L.circle(400, 236, 26, fill=steel_d, stroke="#140e10", sw=2.8)
        L.path("M 380 238 C 384 216 398 206 414 208 C 404 218 396 230 394 248 Z", fill=steel_l, opacity=0.9)
        L.path("M 386 250 C 394 244 408 244 418 250 L 412 262 L 394 262 Z", fill="#1a1418")
        L.ellipse(404, 234, 16, 9, fill="#ffb45c", opacity=0.85)
        L.path("M 424 236 C 470 214 506 210 530 222 C 502 224 478 236 460 254 C 448 246 436 240 424 236 Z", fill=red_l, stroke="#140e10", sw=2.6)
        L.path("M 424 232 C 464 208 496 204 520 210", fill=None, stroke="#ffb090", sw=2.8, opacity=0.8)
    S.draw(rider, "rider", blur=0.35)

    # wyvern neck/body mass and saddle cloth
    def neck_back(L):
        L.path("M 250 360 C 290 350 340 366 390 396 C 440 426 478 468 500 524 L 300 524 C 286 470 268 420 250 360 Z", fill=scale)
        L.path("M 250 360 C 280 352 318 360 350 376 C 318 392 296 420 288 456 C 278 422 264 390 250 360 Z", fill=scale_h, opacity=0.6)
        L.path("M 420 414 C 454 444 480 480 498 524 L 430 524 C 420 486 404 450 386 420 Z", fill=scale_d, opacity=0.8)
        # belly plates on the front of the neck (lighter)
        for k in range(6):
            yy = 420 + k * 19
            L.path(f"M 282 {yy} C 306 {yy + 10} 344 {yy + 10} {360 - k * 4} {yy - 2} C {350 - k * 4} {yy + 22} 314 {yy + 26} 290 {yy + 22} Z", fill=belly)
            L.path(f"M 288 {yy + 4} C 312 {yy + 12} 340 {yy + 12} {356 - k * 4} {yy + 2}", fill=None, stroke=belly_l, sw=2.6, opacity=0.8)
        # dorsal spines along the back of the neck
        for (sx, sy, tx, ty, bx, by) in [(300, 360, 296, 320, 326, 372), (336, 376, 340, 340, 360, 392), (374, 400, 388, 364, 398, 420),
                                         (408, 430, 430, 398, 430, 446), (438, 466, 466, 442, 456, 480)]:
            L.path(f"M {sx} {sy} Q {(sx + tx) * 0.5 + 6:.1f} {(sy + ty) * 0.5:.1f} {tx} {ty} Q {(tx + bx) * 0.5:.1f} {(ty + by) * 0.5:.1f} {bx} {by} Z", fill=red if (sx + sy) % 2 == 0 else scale_l, stroke="#140e10", sw=2.4)
        # scale arcs
        rnd = random.Random(3102)
        for _ in range(26):
            x = rnd.uniform(310, 480)
            y = rnd.uniform(380, 516)
            r = rnd.uniform(8, 13)
            L.path(f"M {x - r:.1f} {y:.1f} Q {x:.1f} {y + r * 0.85:.1f} {x + r:.1f} {y:.1f}", fill=None, stroke=scale_l, sw=2.2, opacity=0.5)
        # crimson saddle cloth with gold trim draped over the shoulder
        L.path("M 350 392 C 392 380 442 398 476 438 C 492 458 500 486 502 524 L 440 524 C 432 486 414 452 386 430 C 372 418 358 406 350 392 Z", fill=red, stroke="#140e10", sw=2.8)
        L.path("M 354 396 C 392 388 436 404 466 440 C 448 426 414 412 384 410 C 372 408 362 402 354 396 Z", fill=red_l, opacity=0.9)
        L.path("M 360 398 C 396 392 436 408 466 442 C 482 462 490 488 494 516", fill=None, stroke=gold, sw=4.0, opacity=0.95)
        draw_emblem(L, "flame", 432, 472, 22, gold_l, gold, dark="#3a0c10")
        for k in range(4):
            L.path(f"M {420 + k * 14} {508 - k * 4} L {426 + k * 14} {524 - k * 4}", fill=None, stroke=gold, sw=2.8, opacity=0.8)
    S.draw(neck_back, "neck_back", blur=0.4)

    # saddle straps & rider leg
    def saddle_front(L):
        L.path("M 350 386 C 372 420 380 466 372 524 L 346 524 C 352 470 344 426 326 398 Z", fill="#3a2a1e", stroke="#140e10", sw=2.4)
        for k in range(4):
            L.circle(352 + k * 2 - k * 1, 420 + k * 24, 5.0, fill=gold, stroke="#1a120a", sw=1.6)
    S.draw(saddle_front, "saddle_front", blur=0.35)

    # wyvern head (facing left, maw open)
    def head(L):
        # ---- lower jaw ----
        L.path("M 78 322 C 110 334 160 340 210 330 C 244 322 270 310 290 294 L 306 328 C 276 354 224 372 168 372 C 130 372 96 360 66 338 Z", fill=scale)
        L.path("M 76 334 C 104 354 142 366 186 368 C 232 368 274 352 300 332 L 294 350 C 262 372 212 384 164 382 C 122 380 86 364 62 342 Z", fill=belly)
        L.path("M 70 344 C 100 362 140 374 186 376", fill=None, stroke=belly_l, sw=3.2, opacity=0.75)
        # jaw spikes (chin beard)
        for (x, y, tx, ty) in [(150, 362, 142, 392), (186, 368, 184, 398), (222, 364, 230, 390), (256, 352, 270, 374)]:
            L.poly([(x - 9, y - 4), (tx, ty), (x + 9, y - 6)], fill=scale_l, stroke="#0e1e16", sw=2.2)
        # ---- mouth interior ----
        L.path("M 80 286 C 124 294 190 296 270 280 C 280 300 292 318 298 326 C 264 346 214 356 164 348 C 128 342 98 324 76 302 Z", fill=maw)
        # tongue coiling inside the maw
        L.path("M 104 310 C 140 316 190 316 240 302 C 256 312 242 326 216 332 C 180 340 136 332 108 320 Z", fill=tongue)
        L.path("M 116 312 C 150 318 190 318 226 308", fill=None, stroke="#e88078", sw=2.6, opacity=0.7)
        # ---- upper skull & snout ----
        upper = ("M 302 318 C 318 278 326 228 300 182 C 282 152 252 138 222 142 C 198 144 178 158 158 172 C 132 182 100 200 74 222 "
                 "C 58 236 48 256 50 272 C 52 282 60 288 74 288 C 122 294 190 296 266 280 C 278 294 290 310 302 318 Z")
        L.path(upper, fill=scale)
        # lit top plane of the snout & brow
        L.path("M 300 182 C 282 152 252 138 222 142 C 198 144 178 158 158 172 C 132 182 100 200 74 222 C 58 236 48 256 50 272 C 62 254 86 238 118 226 C 150 214 184 206 212 196 C 238 186 262 184 282 196 C 290 204 296 214 300 226 Z", fill=scale_h, opacity=0.55)
        # darker lower cheek plane
        L.path("M 302 318 C 310 296 320 268 322 240 C 306 258 284 270 258 276 C 226 284 190 288 154 288 C 194 296 234 290 266 280 C 278 294 290 310 302 318 Z", fill=scale_d, opacity=0.75)
        # snout ridge highlight
        L.path("M 70 240 C 108 214 160 194 212 182 C 246 174 276 176 294 192", fill=None, stroke="#c8f4d4", sw=3.8, opacity=0.7)
        # nostril bump & slit
        L.path("M 62 262 C 58 248 70 238 86 240 C 94 242 98 250 94 258 C 88 268 70 272 62 262 Z", fill=scale_l, stroke="#0e1e16", sw=2.4)
        L.ellipse(76, 252, 8, 4.6, fill="#0c1e16", rot=-24)
        # scales on cheek & snout
        rnd = random.Random(3103)
        for _ in range(30):
            x = rnd.uniform(120, 300)
            y = rnd.uniform(190, 290)
            r = rnd.uniform(7, 11)
            L.path(f"M {x - r:.1f} {y:.1f} Q {x:.1f} {y + r * 0.85:.1f} {x + r:.1f} {y:.1f}", fill=None, stroke=scale_l, sw=2.2, opacity=0.5)
        # ---- teeth ----
        for (tx, ty, w, h) in [(78, 290, 12, 18), (96, 292, 13, 22), (118, 294, 12, 19), (142, 295, 14, 24), (166, 295, 12, 19), (190, 294, 14, 25),
                               (214, 292, 12, 20), (238, 290, 13, 22), (260, 286, 12, 18), (282, 280, 11, 16)]:
            L.poly([(tx - w * 0.5, ty), (tx + w * 0.5, ty), (tx + 1.4, ty + h)], fill=tooth, stroke="#2a2218", sw=1.8)
        for (tx, ty, w, h) in [(92, 326, 11, 17), (116, 334, 12, 21), (142, 342, 12, 19), (170, 348, 13, 23), (198, 348, 12, 19), (226, 342, 13, 22),
                               (254, 332, 12, 18), (278, 318, 11, 16)]:
            L.poly([(tx - w * 0.5, ty), (tx + w * 0.5, ty), (tx + 1.0, ty - h)], fill="#ece2c8", stroke="#2a2218", sw=1.8)
        # huge front fangs
        L.poly([(150, 350), (172, 352), (164, 316)], fill="#fbf5e2", stroke="#2a2218", sw=2.2)
        L.poly([(244, 338), (264, 330), (258, 298)], fill="#fbf5e2", stroke="#2a2218", sw=2.2)
        # mouth line
        L.path("M 74 288 C 122 294 190 296 266 280", fill=None, stroke="#0e1e16", sw=3.0, opacity=0.85)
        L.path("M 68 326 C 96 350 138 366 186 368 C 230 370 272 352 300 330", fill=None, stroke="#0e1e16", sw=2.8, opacity=0.8)
        # jaw hinge
        L.circle(294, 300, 13, fill=scale_d, stroke="#0e1e16", sw=2.6)
    S.draw(head, "head", blur=0.35)

    # horns, crest, brow ridge, eye & frill
    def crest_eye(L):
        # brow ridge plate
        L.path("M 186 178 C 202 160 232 154 258 164 C 268 170 276 180 280 192 C 262 180 240 174 216 180 C 204 184 192 190 184 198 Z", fill=scale_d, stroke="#0e1e16", sw=2.6)
        # eye: large golden slit pupil
        L.ellipse(214, 196, 20, 15, fill=eye_c, stroke="#0e1e16", sw=2.8, rot=-12)
        L.ellipse(214, 196, 14, 11, fill="#fff4a0", rot=-12)
        L.ellipse(213, 196, 4.0, 12, fill="#1a1204", rot=-12)
        L.circle(207, 190, 3.6, fill="#ffffff", opacity=0.95)
        L.circle(220, 202, 2.0, fill="#ffffff", opacity=0.8)
        L.path("M 190 178 C 206 166 230 164 250 172", fill=None, stroke=scale_h, sw=2.6, opacity=0.75)
        # main horns sweeping back/up to the right
        L.path("M 244 158 C 276 112 330 78 398 72 C 414 72 424 78 430 88 C 398 90 364 102 336 124 C 308 146 288 172 276 198 C 272 178 262 164 244 158 Z", fill=horn, stroke="#1e140c", sw=3.0)
        L.path("M 252 158 C 284 118 334 88 396 80", fill=None, stroke=horn_l, sw=3.6, opacity=0.85)
        L.path("M 286 146 C 296 166 292 186 280 204", fill=None, stroke=horn_d, sw=2.8, opacity=0.7)
        for k in range(5):
            t = (k + 0.7) / 6.0
            hx = lerp(256, 380, t)
            hy = lerp(156, 82, t) + (1 - t) * 2
            L.path(f"M {hx - 8:.1f} {hy + 12:.1f} Q {hx:.1f} {hy - 4:.1f} {hx + 10:.1f} {hy + 4:.1f}", fill=None, stroke=horn_d, sw=2.6, opacity=0.75)
        L.ellipse(250, 166, 14, 22, fill=None, stroke=gold, sw=4.2, rot=-36)
        # second horn (smaller, lower)
        L.path("M 276 200 C 304 172 344 152 388 148 C 398 148 406 152 410 160 C 380 164 348 180 322 206 C 306 222 292 226 284 222 Z", fill=horn, stroke="#1e140c", sw=2.8)
        L.path("M 282 200 C 308 176 342 158 384 152", fill=None, stroke=horn_l, sw=2.8, opacity=0.8)
        L.ellipse(288, 206, 10, 16, fill=None, stroke=red, sw=3.8, rot=-36)
        # frill spines along the cheek / back of the head
        for (sx, sy, tx, ty, bx, by) in [(286, 236, 346, 222, 300, 262), (288, 262, 350, 276, 296, 286), (280, 286, 326, 320, 286, 304)]:
            L.path(f"M {sx} {sy} C {(sx + tx) * 0.5:.1f} {(sy + ty) * 0.5 - 12:.1f} {tx - 6:.1f} {ty + 8:.1f} {tx} {ty} "
                   f"C {(tx + bx) * 0.5:.1f} {(ty + by) * 0.5:.1f} {bx + 4:.1f} {by - 4:.1f} {bx} {by} Z", fill=red, stroke="#140e10", sw=2.4)
            L.path(f"M {sx + 2} {sy} C {(sx + tx) * 0.5:.1f} {(sy + ty) * 0.5 - 10:.1f} {tx - 8:.1f} {ty + 8:.1f} {tx - 2} {ty + 2}", fill=None, stroke=red_l, sw=2.4, opacity=0.85)
    S.draw(crest_eye, "crest_eye", blur=0.3)
    S.glow(214, 196, 34, 26, "#ffe060", inner=0.6, power=2.0, opacity=0.45, mode="screen")

    rims(S, [([(302, 182), (282, 152), (252, 140), (222, 142)], "#d8fbe0", 4.4, 0.85),
             ([(56, 262), (66, 232), (100, 204), (150, 178)], "#e8fff0", 4.0, 0.8),
             ([(66, 344), (96, 360), (140, 372)], "#d8f4c8", 3.4, 0.65),
             ([(244, 156), (300, 98), (372, 74)], "#ffe0a0", 3.4, 0.8),
             ([(350, 390), (400, 396), (446, 424)], "#ff9a70", 3.2, 0.7)])
    sparkles(S, [(108, 110, 5.5, 0.85), (398, 100, 5, 0.85), (446, 310, 4, 0.75), (62, 300, 4, 0.75), (352, 50, 4, 0.75)],
             color="#ffe8c8", glow_color="#ff8a4a", dots=30, dot_colors=["#ffe8c8", "#ffb070", "#ff7a4a", "#ffffff"], seed=3113,
             avoid=lambda x, y: 170 < x < 345 and 100 < y < 400)
    S.glow(80, 280, 190, 250, "#e8603c", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    return portrait_finish(S, "portrait_wyvern", accent="#e85a3a", vg=0.64, seed=3111)


REGISTRY = {
    "portrait_seren": portrait_seren,
    "portrait_draven": portrait_draven,
    "portrait_veil_queen": portrait_veil_queen,
    "portrait_aldric": portrait_aldric,
    "portrait_cavalier": portrait_cavalier,
    "portrait_cedric": portrait_cedric,
    "portrait_garrison_captain": portrait_garrison_captain,
    "portrait_knight_boss": portrait_knight_boss,
    "portrait_wall_archer": portrait_wall_archer,
    "portrait_faye": portrait_faye,
    "portrait_wren": portrait_wren,
    "portrait_citadel_warden": portrait_citadel_warden,
    "portrait_dark_mage": portrait_dark_mage,
    "portrait_brigand": portrait_brigand,
    "portrait_orc_chieftain": portrait_orc_chieftain,
    "portrait_enemy_archer": portrait_enemy_archer,
    "portrait_goblin_shaman": portrait_goblin_shaman,
    "portrait_thrain": portrait_thrain,
    "portrait_krex": portrait_krex,
    "portrait_skeleton": portrait_skeleton,
    "portrait_wyvern": portrait_wyvern,
}


def main(argv):
    if len(argv) > 1 and argv[1] == "--list":
        for k in REGISTRY:
            print(k)
        return
    names = argv[1:] or list(REGISTRY.keys())
    for n in names:
        if n not in REGISTRY:
            print("unknown portrait:", n)
            continue
        p = REGISTRY[n]()
        print("wrote", os.path.relpath(p, ROOT), flush=True)


if __name__ == "__main__":
    main(sys.argv)
