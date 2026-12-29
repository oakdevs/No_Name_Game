#!/usr/bin/env python3
"""backdrops.py - generates all 1280x720 storybook backdrops into assets/backdrops/.

Usage: python3 tools/art/backdrops.py [name ...]   (no args = all)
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
from scenery import (Scene, draw_sun_disc, cloud_bank, haze_band, stars, rays, birds, mountain_layer, ridge_poly,
                     ridge_y, jagged_ridge, snow_caps, peak_facets, pine_forest, tower, wall, castle, flag_pole, banner,
                     reflection_streaks, sparkle_dots, particles, snow_streaks, grass_tufts, dead_tree, saguaro,
                     cloud_bank as cloud)

OUT_DIR = os.path.join(ROOT, "assets", "backdrops")
W, H = 1280, 720


def out(name):
    return os.path.join(OUT_DIR, f"{name}.png")


# ============================================================================
# 1. TITLE - dawn over a vast valley, distant castle, three tiny heroes
# ============================================================================
def backdrop_title():
    S = Scene("backdrop_title", W, H)
    S.start([(0.00, "#06131f"), (0.16, "#0c2b3c"), (0.34, "#16495a"), (0.48, "#3a7a7c"),
             (0.58, "#a08f68"), (0.64, "#e8a85c"), (0.72, "#f7c97c"), (1.00, "#2a2a24")])
    # stars high in the teal
    stars(S, n=150, seed=21, y_max=250, color="#eaf6ff", big_every=13, glow_color="#bfe8ff", opacity=0.9)

    # sun glow + disc just above the far ridge, left-center
    sun_x, sun_y = 442, 392
    S.glow(sun_x, sun_y + 30, 620, 380, "#ffb658", inner=0.85, power=1.5, opacity=0.75)
    S.glow(sun_x, sun_y, 300, 220, "#ffe29a", inner=1.0, power=2.0, opacity=0.85)
    rays(S, sun_x, sun_y, [-160, -136, -112, -88, -64, -40, -16], 900, 2.0, "#ffd590", opacity=0.075, blur=16)

    # high wispy clouds (teal-base, warm underside)
    cloud_bank(S, 250, 150, 520, 46, "#123c4e", "#2b6a76", "#e9b27a", seed=11, n=10, opacity=0.75, blur_body=7, blur_light=8)
    cloud_bank(S, 980, 110, 560, 52, "#0f3345", "#27606f", "#e0a26c", seed=12, n=11, opacity=0.8, blur_body=7, blur_light=8)
    cloud_bank(S, 700, 245, 420, 38, "#1b4d5c", "#3f7f84", "#ffcf8e", seed=13, n=9, opacity=0.7, blur_body=6, blur_light=7)
    cloud_bank(S, 120, 300, 360, 34, "#3c6f74", "#8a9a80", "#ffe0a0", seed=14, n=8, opacity=0.65, blur_body=6, blur_light=7)
    cloud_bank(S, 1120, 320, 430, 44, "#4a6e6c", "#c08c62", "#ffe6a8", seed=15, n=10, opacity=0.72, blur_body=6, blur_light=7)
    draw_sun_disc(S, sun_x, sun_y, 32, "#fff8e0", "#ffd070", 300, 200, halo=True)

    # far mountain range (hazy blue-teal, golden peaks)
    far_peaks = [(0.04, 372, 0.10), (0.17, 345, 0.12), (0.30, 368, 0.09), (0.43, 372, 0.08), (0.57, 372, 0.08),
                 (0.70, 340, 0.11), (0.83, 355, 0.10), (0.95, 338, 0.10)]
    far = jagged_ridge(-20, W + 20, 448, far_peaks, seed=31, rough=0.35)
    mountain_layer(S, far, "#4c7f8e", "#e2b27e", 560, label="far_mtn")
    snow_caps(S, far, 404, color="#ffe6bc", shade_color="#7fa6ae", seed=33, depth=34, opacity=0.85, label="far_snow")
    # warm sun-facing facets on far range
    peak_facets(S, far, "#ffd9a0", "#3a6a7c", [(x * W, side, 46, -18) for (x, side) in [(0.145, -1), (0.315, -1), (0.685, -1), (0.815, -1), (0.935, -1)]], 448, light_op=0.30, dark_op=0.22, label="far_facets")
    haze_band(S, 400, 520, "#ffd08a", alpha=0.55, mid=0.62)

    # second range, closer, teal-green
    mid_peaks = [(0.06, 405, 0.10), (0.22, 392, 0.09), (0.36, 415, 0.07), (0.52, 400, 0.08),
                 (0.64, 388, 0.09), (0.78, 405, 0.08), (0.91, 380, 0.11), (1.0, 398, 0.08)]
    mid = jagged_ridge(-20, W + 20, 478, mid_peaks, seed=32, rough=0.45)
    mountain_layer(S, mid, "#2f6270", "#b48a62", 580, label="mid_mtn")
    peak_facets(S, mid, "#ffc887", "#1e4a5a", [(x * W, side, 72, -30) for (x, side) in [(0.20, -1), (0.50, -1), (0.62, -1), (0.76, -1), (0.89, -1)]], 478, light_op=0.28, dark_op=0.30, label="mid_facets")

    # valley depth haze
    haze_band(S, 448, 560, "#ffd896", alpha=0.62, mid=0.5)

    # distant castle hill (right of center) -----------------------------------
    hill_pts = [(-20, 512), (120, 498), (300, 480), (480, 486), (640, 470), (760, 452), (860, 432),
                (950, 440), (1040, 452), (1160, 448), (1300, 462)]
    mountain_layer(S, hill_pts, "#3d6e70", "#2a5158", 620, label="castle_hill")
    # castle silhouette (tiny, backlit warm on left)
    c_cx, c_by, c_s = 880, 441, 0.62

    def draw_castle(L):
        castle(L, c_cx, c_by, c_s, "#2b4a5a", light_color="#4f7b82", dark_color="#1c3342", rim="#ffcf8e", rim_side="left",
               layout=[
                   {"t": "wall", "x0": -64, "x1": -12, "h": 26, "dy": 4},
                   {"t": "wall", "x0": 12, "x1": 70, "h": 24, "dy": 6},
                   {"t": "tower", "x": -72, "w": 16, "h": 46, "roof": "cone", "roof_h": 22, "flag": 11, "flag_color": "#e8a04a", "flag_dir": 1},
                   {"t": "tower", "x": -38, "w": 20, "h": 56, "roof": "cone", "roof_h": 26, "windows": 2, "win_color": "#ffd98a"},
                   {"t": "tower", "x": 0, "w": 26, "h": 82, "roof": "cone", "roof_h": 38, "windows": 3, "win_color": "#ffe2a0", "flag": 14, "flag_color": "#e8a04a"},
                   {"t": "tower", "x": 36, "w": 18, "h": 52, "roof": "cone", "roof_h": 22, "windows": 1, "win_color": "#ffd98a"},
                   {"t": "tower", "x": 68, "w": 22, "h": 42, "roof": "flat", "windows": 1, "win_color": "#ffd98a", "flag": 10, "flag_color": "#e8a04a"},
               ])
    S.draw(draw_castle, "castle")
    # castle glow / windows sparkle
    S.glow(c_cx, c_by - 40, 130, 90, "#ffd48a", inner=0.35, power=2.2, opacity=0.55)

    # valley floor bands: green-teal hills with pine forests
    for idx, (yb, amp, ctop, cbot, haze_col, haze_a) in enumerate([
        (510, 19, "#3c6c66", "#274c4f", "#ffd796", 0.45),
        (548, 24, "#2f5c57", "#1e3f44", "#f8c987", 0.30),
        (596, 28, "#264f4c", "#163439", "#e8b47c", 0.20),
        (652, 30, "#1b3d3d", "#0e272c", "#d8a26c", 0.10),
    ]):
        pts = mk.ridge_points(-20, W + 20, yb, amp, seed=40 + idx, octaves=3, n=60, roughness=0.5)
        pts = [(x, y + 10 * math.exp(-((x - 610) / 190.0) ** 2)) for (x, y) in pts]
        mountain_layer(S, pts, ctop, cbot, 740, label=f"valley{idx}")
        # tree line on top of this band, leaving a clearing around the river
        base_fn = lambda x, pts=pts: ridge_y(pts, x) + 3
        cols = [darken(ctop, 0.08), darken(ctop, 0.18), mix(ctop, cbot, 0.5)]
        gap_l, gap_r = 520, 700
        for (xa, xb, cnt, sd) in [(0, gap_l, 58, 1), (gap_r, W, 72, 2), (gap_l, gap_r, 16, 3)]:
            pine_forest(S, xa, xb, base_fn, cnt, 12 + idx * 4, 24 + idx * 7, cols, seed=50 + idx * 10 + sd, label=f"forest{idx}_{sd}")
        if haze_a > 0:
            haze_band(S, yb - 30, yb + 74, haze_col, alpha=haze_a, mid=0.4)

    # sunlit river of light winding from the horizon down through the valley
    def river(L):
        L.path("M 560 488 C 600 494 640 500 650 514 C 664 534 566 548 540 572 C 512 598 592 620 632 652 C 656 672 652 700 676 730 L 900 730 C 830 690 742 676 700 640 C 664 608 610 590 650 566 C 700 544 716 520 676 506 C 640 494 606 492 596 488 Z", fill="#ffffff")
    S.grad(river, [(0.0, "#ffeeb8"), (0.25, "#ffd488"), (0.5, "#e8ac70"), (0.75, "#7e9c8e"), (1.0, "#2c5a62")], label="river", blur=0.8)
    S.glow(600, 560, 190, 80, "#ffe0a0", inner=0.55, power=2.2, opacity=0.5)
    reflection_streaks(S, S.d, 560, 690, 498, 560, "#fff0c8", count=18, seed=5, opacity=0.65, max_len=60, thickness=2.0, blur=1.8, mode="screen", label="river_glint")
    # soft sun-glitter on the valley river
    _rs = random.Random(78)
    sparkle_dots(S, [(_rs.uniform(566, 664), _rs.uniform(506, 556), _rs.uniform(0.8, 2.0), _rs.uniform(0.45, 0.9)) for _ in range(16)], color="#fff4d0", label="river_sparkle")

    # lower rolling ridge (mid-foreground) sweeping from left up to the right
    ridge_fg = [(-30, 620), (90, 604), (220, 606), (360, 590), (500, 598), (620, 580), (720, 574), (800, 566),
                (880, 568), (960, 560), (1060, 566), (1180, 548), (1300, 552)]
    mountain_layer(S, ridge_fg, "#1c4040", "#0b2428", 740, label="fg_ridge")
    # warm horizon glow pooled over valley (before the dark foreground hill)
    S.glow(460, 470, 560, 260, "#ffcd80", inner=0.55, power=2.0, opacity=0.42, mode="screen")

    # main foreground hill: dark silhouette rising from bottom-left to right with the heroes
    fg = [(-30, 720), (-30, 668), (80, 650), (220, 664), (360, 678), (500, 670), (620, 646), (720, 616),
          (810, 598), (900, 592), (980, 584), (1070, 592), (1170, 572), (1300, 560), (1300, 740)]
    S.grad(lambda L: L.poly(fg, fill="#ffffff"), [(0.76, "#10262b"), (0.88, "#0a1a1f"), (1.0, "#050d11")], label="fg_hill")
    # warm rim light along the top edge of fg hill where the sun hits
    def fg_rim(L):
        top = fg[1:-1]
        L.polyline([(x, y + 1.5) for (x, y) in top], stroke="#e8a55c", sw=2.2, opacity=0.55)
    S.draw(fg_rim, "fg_rim", blur=1.4, mode="screen")
    # warm grass glints on hill
    grass_tufts(S, 20, 1260, lambda x: ridge_y(fg[1:-1], x) + 6, 46, seed=8, colors=["#1d3d3c", "#2c5148"], hmin=8, hmax=20, sw=1.4, opacity=0.9, label="fg_grass")

    # three tiny hero silhouettes + banners on the ridge crest around x 760..960
    def heroes(L):
        col = "#081318"
        rimc = "#ffc47a"
        def hero(hx, hy, hh, kind, flip=False):
            s = hh / 60.0
            # legs
            L.poly([(hx - 5 * s, hy), (hx - 1.5 * s, hy), (hx - 1 * s, hy - 26 * s), (hx - 5.5 * s, hy - 26 * s)], fill=col)
            L.poly([(hx + 1.5 * s, hy), (hx + 5 * s, hy), (hx + 5.5 * s, hy - 26 * s), (hx + 1 * s, hy - 26 * s)], fill=col)
            if kind == "sword":
                # cloak + torso
                L.path(f"M {hx - 9 * s:.1f} {hy - 24 * s:.1f} Q {hx - 14 * s:.1f} {hy - 44 * s:.1f} {hx - 7 * s:.1f} {hy - 56 * s:.1f} L {hx + 7 * s:.1f} {hy - 56 * s:.1f} Q {hx + 14 * s:.1f} {hy - 42 * s:.1f} {hx + 9 * s:.1f} {hy - 22 * s:.1f} L {hx + 7 * s:.1f} {hy - 30 * s:.1f} L {hx - 8 * s:.1f} {hy - 30 * s:.1f} Z", fill=col)
                # head
                L.circle(hx, hy - 61 * s, 6.2 * s, fill=col)
                # hair spike
                L.poly([(hx - 6 * s, hy - 64 * s), (hx - 9 * s, hy - 70 * s), (hx - 2 * s, hy - 67 * s), (hx + 4 * s, hy - 72 * s), (hx + 6 * s, hy - 64 * s)], fill=col)
                # sword held down-left
                L.line(hx - 9 * s, hy - 32 * s, hx - 22 * s, hy - 6 * s, col, sw=2.4 * s)
                L.line(hx - 6 * s, hy - 34 * s, hx - 20 * s, hy - 6 * s, rimc, sw=0.9 * s, opacity=0.75)
                # rim light on head/shoulder (sun is at left)
                L.path(f"M {hx - 6.2 * s:.1f} {hy - 62 * s:.1f} Q {hx - 9 * s:.1f} {hy - 56 * s:.1f} {hx - 8 * s:.1f} {hy - 48 * s:.1f}", fill=None, stroke=rimc, sw=1.5 * s, opacity=0.9)
                L.path(f"M {hx - 8 * s:.1f} {hy - 52 * s:.1f} Q {hx - 12 * s:.1f} {hy - 40 * s:.1f} {hx - 9 * s:.1f} {hy - 26 * s:.1f}", fill=None, stroke=rimc, sw=1.3 * s, opacity=0.7)
            elif kind == "lance":
                # tall cloak figure with lance & banner
                L.path(f"M {hx - 8 * s:.1f} {hy - 22 * s:.1f} Q {hx - 12 * s:.1f} {hy - 46 * s:.1f} {hx - 6 * s:.1f} {hy - 57 * s:.1f} L {hx + 6 * s:.1f} {hy - 57 * s:.1f} Q {hx + 10 * s:.1f} {hy - 40 * s:.1f} {hx + 8 * s:.1f} {hy - 20 * s:.1f} L {hx + 4 * s:.1f} {hy - 28 * s:.1f} L {hx - 6 * s:.1f} {hy - 28 * s:.1f} Z", fill=col)
                L.circle(hx, hy - 62 * s, 6.0 * s, fill=col)
                # lance
                L.line(hx + 8 * s, hy - 1 * s, hx + 13 * s, hy - 96 * s, col, sw=1.8 * s)
                L.poly([(hx + 11.4 * s, hy - 96 * s), (hx + 15.5 * s, hy - 84 * s), (hx + 10 * s, hy - 84 * s)], fill=rimc, opacity=0.85)
                # pennant
                L.path(f"M {hx + 12.5 * s:.1f} {hy - 92 * s:.1f} Q {hx + 22 * s:.1f} {hy - 90 * s:.1f} {hx + 34 * s:.1f} {hy - 82 * s:.1f} Q {hx + 23 * s:.1f} {hy - 82 * s:.1f} {hx + 12.8 * s:.1f} {hy - 78 * s:.1f} Z", fill="#c8452f")
                L.path(f"M {hx + 12.5 * s:.1f} {hy - 92 * s:.1f} Q {hx + 22 * s:.1f} {hy - 90 * s:.1f} {hx + 34 * s:.1f} {hy - 82 * s:.1f} Q {hx + 23 * s:.1f} {hy - 86 * s:.1f} {hx + 12.8 * s:.1f} {hy - 85 * s:.1f} Z", fill="#ffb05c", opacity=0.8)
                L.path(f"M {hx - 6 * s:.1f} {hy - 63 * s:.1f} Q {hx - 9 * s:.1f} {hy - 56 * s:.1f} {hx - 7.5 * s:.1f} {hy - 48 * s:.1f}", fill=None, stroke=rimc, sw=1.5 * s, opacity=0.9)
            else:
                # archer/hooded with bow & banner pole
                L.path(f"M {hx - 8 * s:.1f} {hy - 22 * s:.1f} Q {hx - 11 * s:.1f} {hy - 44 * s:.1f} {hx - 6 * s:.1f} {hy - 57 * s:.1f} L {hx + 6 * s:.1f} {hy - 57 * s:.1f} Q {hx + 11 * s:.1f} {hy - 42 * s:.1f} {hx + 8 * s:.1f} {hy - 22 * s:.1f} L {hx + 4 * s:.1f} {hy - 28 * s:.1f} L {hx - 6 * s:.1f} {hy - 28 * s:.1f} Z", fill=col)
                L.circle(hx, hy - 62 * s, 6.2 * s, fill=col)
                # hood peak
                L.poly([(hx - 7 * s, hy - 63 * s), (hx - 1 * s, hy - 72 * s), (hx + 7 * s, hy - 64 * s)], fill=col)
                # banner pole held
                L.line(hx - 9 * s, hy - 2 * s, hx - 11 * s, hy - 104 * s, col, sw=1.8 * s)
                L.path(f"M {hx - 11 * s:.1f} {hy - 104 * s:.1f} Q {hx - 26 * s:.1f} {hy - 102 * s:.1f} {hx - 40 * s:.1f} {hy - 94 * s:.1f} L {hx - 28 * s:.1f} {hy - 88 * s:.1f} L {hx - 40 * s:.1f} {hy - 80 * s:.1f} Q {hx - 24 * s:.1f} {hy - 86 * s:.1f} {hx - 11 * s:.1f} {hy - 88 * s:.1f} Z", fill="#b83a2c")
                L.path(f"M {hx - 11 * s:.1f} {hy - 104 * s:.1f} Q {hx - 26 * s:.1f} {hy - 102 * s:.1f} {hx - 40 * s:.1f} {hy - 94 * s:.1f} L {hx - 11 * s:.1f} {hy - 96 * s:.1f} Z", fill="#ffa858", opacity=0.85)
                L.path(f"M {hx - 6 * s:.1f} {hy - 63 * s:.1f} Q {hx - 9 * s:.1f} {hy - 56 * s:.1f} {hx - 7.5 * s:.1f} {hy - 48 * s:.1f}", fill=None, stroke=rimc, sw=1.5 * s, opacity=0.9)
        hero(730, ridge_y(fg[1:-1], 730) + 3, 54, "sword")
        hero(790, ridge_y(fg[1:-1], 790) + 3, 68, "lance")
        hero(848, ridge_y(fg[1:-1], 848) + 3, 60, "banner")
        # a smaller distant party hint further left along the ridge
        hero(628, ridge_y(fg[1:-1], 628) + 2, 36, "sword")
    S.draw(heroes, "heroes")
    # banners softly waving
    S.glow(800, 520, 90, 60, "#ffbf70", inner=0.3, power=2.4, opacity=0.45)

    # tall framing pines on the right edge and a branch on the top-left corner
    def frame_trees(L):
        for (px, py, hh, col) in [(1235, 640, 250, "#07161b"), (1180, 655, 190, "#081a20"), (1280, 630, 300, "#061318"),
                                  (1110, 640, 120, "#0a1e24"), (60, 715, 170, "#07161b"), (10, 720, 210, "#06141a"), (120, 720, 120, "#091c22")]:
            mk.pine_tree(L, px, py, hh, col, width_ratio=0.40, tiers=5, lean=px * 0.0008)
    S.draw(frame_trees, "frame_trees")

    birds(S, [(300, 250, 9, 0.5), (338, 232, 7, 0.4), (372, 262, 6, 0.55), (560, 180, 8, 0.45), (596, 196, 6, 0.5),
              (1040, 220, 7, 0.45), (1072, 236, 5, 0.5)], color="#0d2230", opacity=0.75)

    # finishing light + atmosphere
    S.glow(640, 470, 420, 200, "#ffd28a", inner=0.4, power=2.3, opacity=0.22, mode="screen")
    return S.finish(out("backdrop_title"), vignette=0.62, vig_power=1.9, vig_color="#03101a", noise=0.26, seed=11)


# ============================================================================
# 2. BORDER CROSSING - stone bridge, palisade, green hills, late-afternoon gold
# ============================================================================
def backdrop_border_crossing():
    S = Scene("backdrop_border_crossing", W, H)
    S.start([(0.00, "#3f7fb8"), (0.25, "#69a5d4"), (0.48, "#a9cfe2"), (0.60, "#f2e0b0"),
             (0.68, "#f8d693"), (1.00, "#3d5a3a")])
    sun_x, sun_y = 1010, 138
    S.glow(sun_x, sun_y, 640, 440, "#ffe2a0", inner=0.85, power=1.5, opacity=0.70)
    S.glow(sun_x, sun_y, 230, 230, "#fff6d8", inner=1.0, power=2.0, opacity=0.9)
    rays(S, sun_x, sun_y, [95, 110, 128, 148, 170, 12, 28, 55, 75], 1000, 2.2, "#fff0c4", opacity=0.12, blur=9)
    draw_sun_disc(S, sun_x, sun_y, 30, "#fffbe8", "#ffe4a0", 230, 200, halo=False)

    # clouds: fair-weather cumulus lit warm from the right, blue-lavender bodies
    cloud_bank(S, 260, 120, 430, 62, "#7f9cc0", "#e8e6dc", "#fff8e8", seed=101, n=9, opacity=0.92, blur_body=4, blur_light=5)
    cloud_bank(S, 640, 78, 330, 44, "#8aa5c4", "#eef0e6", "#fffaf0", seed=102, n=8, opacity=0.85, blur_body=4, blur_light=5)
    cloud_bank(S, 1180, 230, 360, 54, "#c9b7b0", "#ffe6b8", "#fff6dc", seed=103, n=9, opacity=0.85, blur_body=5, blur_light=5)
    cloud_bank(S, 420, 240, 300, 36, "#b7c6d6", "#f6ead0", "#fff8e4", seed=104, n=8, opacity=0.78, blur_body=5, blur_light=6)
    cloud_bank(S, 90, 320, 300, 40, "#c9cfd0", "#f8e8c4", "#fff4d8", seed=105, n=8, opacity=0.7, blur_body=6, blur_light=6)

    # far blue-green mountains
    far_peaks = [(0.05, 366, 0.10), (0.18, 340, 0.13), (0.33, 372, 0.09), (0.48, 352, 0.11), (0.62, 378, 0.08),
                 (0.77, 350, 0.10), (0.92, 330, 0.12)]
    far = jagged_ridge(-20, W + 20, 452, far_peaks, seed=111, rough=0.5)
    mountain_layer(S, far, "#6f9db4", "#c9dcb8", 560, label="far")
    peak_facets(S, far, "#f4f0cc", "#4f7f9c", [(x * W, side, 60, -20) for (x, side) in [(0.165, -1), (0.465, -1), (0.755, -1), (0.905, -1)]], 452, light_op=0.35, dark_op=0.25, label="far_f")
    haze_band(S, 395, 525, "#f8e8bc", alpha=0.6, mid=0.6)

    # mid green hills
    h1 = mk.ridge_points(-20, W + 20, 462, 16, seed=112, octaves=3, n=60, roughness=0.45)
    mountain_layer(S, h1, "#6fa06c", "#4d7d5c", 600, label="hill1")
    haze_band(S, 440, 530, "#f2e4b4", alpha=0.35, mid=0.5)
    h2 = [(x, y + 26 * math.exp(-((x - 560) / 260.0) ** 2) - 22 * math.exp(-((x - 1040) / 330.0) ** 2)) for (x, y) in mk.ridge_points(-20, W + 20, 506, 22, seed=113, octaves=3, n=70, roughness=0.5)]
    mountain_layer(S, h2, "#5d9463", "#38664a", 700, label="hill2")
    # forest patches on mid hills
    cols_f = ["#3c7252", "#47805a", "#346549"]
    for band_pts, cnt, seed in [(h1, 150, 120), (h2, 170, 121)]:
        base_fn = lambda x, bp=band_pts: ridge_y(bp, x) + 4
        # skip trees in the valley notch where river passes (x 430..650)
        pine_forest(S, 700, 1270, base_fn, cnt // 2, 16, 38, cols_f, seed=seed, label="fp_a")
        pine_forest(S, 0, 330, base_fn, cnt // 3, 16, 36, cols_f, seed=seed + 1, label="fp_b")
        pine_forest(S, 330, 430, base_fn, 18, 12, 26, cols_f, seed=seed + 2, label="fp_c")
    haze_band(S, 500, 590, "#f8e2b0", alpha=0.22, mid=0.45)

    # riverbanks and far meadow (river winds from upper right-center down to bottom-left) ---
    # far bank meadow
    far_bank = [(-20, 548), (140, 536), (300, 540), (460, 528), (640, 520), (760, 512), (900, 520), (1060, 504), (1300, 512), (1300, 560), (-20, 590)]
    mountain_layer(S, far_bank, "#6a9e58", "#4a7c46", 640, label="far_bank")

    # river water polygon (S-curve from x~700 at y 515 widening to bottom-left)
    river_d = ("M 640 514 C 720 512 820 520 860 540 C 900 562 820 590 720 610 C 600 634 470 650 380 680 "
               "C 320 700 290 720 280 740 L 40 740 C 110 690 230 650 350 626 C 470 600 600 586 640 566 "
               "C 670 550 610 530 600 516 Z")
    def river_shape(L):
        L.path(river_d, fill="#ffffff")
    S.grad(river_shape, [(0.0, "#9fc8dc"), (0.35, "#6fa8c8"), (0.6, "#4a86ae"), (0.85, "#356f98"), (1.0, "#2b5d86")], label="river", blur=0.8)
    # golden sun reflection on water
    def sunpath(L):
        L.path("M 700 520 C 780 524 830 538 842 548 C 850 560 800 580 740 596 C 660 616 560 630 470 650 C 560 618 680 596 742 574 C 790 556 770 540 700 520 Z", fill="#ffffff")
    S.grad(sunpath, [(0.0, "#ffeab0"), (0.5, "#ffd07c"), (1.0, "#f4a860")], label="sunpath", blur=6, opacity=0.85, mode="screen")
    reflection_streaks(S, S.d, 300, 860, 530, 700, "#fff0c4", count=46, seed=131, opacity=0.65, max_len=130, thickness=3.0, blur=2.6, mode="screen", label="glint")
    reflection_streaks(S, S.d, 250, 840, 545, 705, "#2c5f88", count=30, seed=132, opacity=0.45, max_len=150, thickness=2.4, blur=2.2, mode="over", label="ripple")
    S.glow(730, 560, 240, 80, "#ffe2a0", inner=0.55, power=2.0, opacity=0.55)

    # near bank (green meadow, right & lower-right) with path leading to bridge
    near_bank = [(1300, 504), (1040, 506), (900, 520), (800, 540), (760, 566), (820, 590), (900, 612), (980, 640),
                 (1040, 676), (1070, 740), (1320, 740)]
    def near_fn(L):
        L.path("M 1320 500 L 1040 500 C 950 508 880 518 800 538 C 760 552 760 566 820 584 C 900 606 990 628 1040 668 C 1060 688 1070 710 1075 740 L 1320 740 Z", fill="#ffffff")
    S.grad(near_fn, [(0.0, "#7bb05c"), (0.3, "#5f9a4c"), (0.65, "#3f7a40"), (1.0, "#285634")], label="near_bank")

    # near-left meadow bank that the bridge's left landing rests on
    def left_bank(L):
        L.path("M -20 560 C 50 548 150 540 270 532 C 320 528 360 532 380 542 C 388 554 378 574 344 588 C 280 608 190 626 110 660 L -20 672 Z", fill="#ffffff")
    S.grad(left_bank, [(0.72, "#6aa45c"), (0.82, "#4c8a4c"), (0.92, "#337042"), (1.0, "#204e34")], label="left_bank")

    def _bank_tree(L, x, y, s, col, col_l, seed=1):
        rnd2 = random.Random(seed)
        L.poly([(x - 4 * s, y), (x - 2.5 * s, y - 44 * s), (x + 2.5 * s, y - 44 * s), (x + 4 * s, y)], fill=darken(col, 0.35))
        for k in range(9):
            a = rnd2.uniform(0, math.tau)
            rr = rnd2.uniform(0, 28) * s
            ex = x + math.cos(a) * rr
            ey = y - 62 * s + math.sin(a) * rr * 0.62
            L.circle(ex, ey, rnd2.uniform(14, 22) * s, fill=col)
        for k in range(6):
            a = rnd2.uniform(-2.6, -0.6)
            rr = rnd2.uniform(4, 24) * s
            ex = x + math.cos(a) * rr
            ey = y - 64 * s + math.sin(a) * rr * 0.6
            L.circle(ex, ey, rnd2.uniform(9, 14) * s, fill=col_l, opacity=0.85)

    def left_bank_trees(L):
        for (x, y, s, c1, c2, sd) in [(58, 574, 1.0, "#2c6a44", "#5a9a58", 11), (126, 584, 0.8, "#2f6f48", "#62a45c", 12), (252, 560, 0.62, "#357450", "#6aa862", 13)]:
            _bank_tree(L, x, y, s, c1, c2, sd)
    S.draw(left_bank_trees, "left_bank_trees", blur=0.6)

    # --- stone bridge spanning river mid-ground (x 380..800, deck y ~486..520) ---
    br_col = "#a89a82"
    br_light = "#d6c7a6"
    br_dark = "#6f6458"

    def bridge(L):
        # bridge body: gentle hump deck
        deck = "M 372 522 Q 590 486 806 512 L 806 546 Q 590 538 372 562 Z"
        L.path(deck, fill=br_col)
        # lit top face / parapet
        L.path("M 372 522 Q 590 486 806 512 L 806 522 Q 590 497 372 533 Z", fill=br_light)
        # parapet top band + crenel blocks
        L.path("M 372 511 Q 590 475 806 501 L 806 512 Q 590 487 372 523 Z", fill=br_light)
        L.path("M 372 521 Q 590 485 806 511 L 806 516 Q 590 491 372 527 Z", fill=br_dark, opacity=0.55)
        for i in range(15):
            t = (i + 0.5) / 15.0
            bx = lerp(376, 802, t)
            by = (1 - t) ** 2 * 511 + 2 * (1 - t) * t * 475 + t * t * 501
            bw = 13 if i % 2 == 0 else 9
            L.rect(bx - bw / 2, by - 8, bw, 9, fill=br_light if i % 2 == 0 else mix(br_light, br_col, 0.4), rx=1.5, ry=1.5)
        # arches: draw dark arch openings (see-through to river) and shadow under bridge
        # spans: pier at x~440, 560, 690, 785
        for (ax, aw, ay_top, ay_bot) in [(478, 44, 544, 566), (558, 46, 536, 556), (656, 50, 534, 554), (748, 44, 540, 560)]:
            # arch opening: simulated with shadowed interior + water sliver
            ad = f"M {ax - aw:.1f} {ay_bot:.1f} L {ax - aw:.1f} {ay_top + 16:.1f} Q {ax:.1f} {ay_top - 26:.1f} {ax + aw:.1f} {ay_top + 16:.1f} L {ax + aw:.1f} {ay_bot:.1f} Z"
            L.path(ad, fill="#253f55", opacity=0.86)
        # under-deck shadow line
        L.path("M 372 562 Q 590 538 806 546 L 806 556 Q 590 549 372 574 Z", fill=br_dark, opacity=0.85)
        # piers going into water
        for (px, pw, ph) in [(428, 30, 42), (518, 28, 38), (607, 30, 40), (700, 28, 42), (790, 26, 36)]:
            L.poly([(px - pw / 2, 532 + (806 - px) * 0.0), (px - pw / 2 + 3, 580 + ph), (px + pw / 2 - 3, 580 + ph), (px + pw / 2, 532)], fill=mix(br_col, br_dark, 0.35))
            L.poly([(px - pw / 2, 532), (px - pw / 2 + 7, 532), (px - pw / 2 + 9, 580 + ph), (px - pw / 2 + 3, 580 + ph)], fill=br_light, opacity=0.5)
            # stone joint lines
            for k in range(2):
                yy = 548 + k * 14
                L.line(px - pw / 2 + 2, yy, px + pw / 2 - 2, yy, br_dark, sw=1.2, opacity=0.5)
        # water line foam at pier bases
        for (px, pw, ph) in [(428, 30, 42), (518, 28, 38), (607, 30, 40), (700, 28, 42), (790, 26, 36)]:
            L.ellipse(px, 582 + ph - 2, pw * 0.72, 4.2, fill="#eaf3f4", opacity=0.55)
        # stone texture strokes on deck face
        for k in range(20):
            t = (k + 0.5) / 20
            bx = lerp(385, 795, t)
            by = (1 - t) ** 2 * 540 + 2 * (1 - t) * t * 512 + t * t * 534
            L.line(bx - 8, by + (k % 3) * 3, bx + 9, by - 2 + (k % 3) * 3, br_dark, sw=1.1, opacity=0.45)
        # low guard posts with small banners at both bridge ends
        for (px, py) in [(380, 520), (800, 510)]:
            L.rect(px - 5, py - 30, 10, 36, fill=mix(br_col, br_dark, 0.3))
            L.rect(px - 5, py - 30, 4, 36, fill=br_light, opacity=0.6)
            L.rect(px - 8, py - 34, 16, 6, fill=br_light)
            flag_pole(L, px, py - 34, 26, 22, "#4a3b30", "#b63a2e", "#e86a48", direction=1 if px < 600 else -1)
    S.draw(bridge, "bridge")
    # bridge reflection in river
    def bridge_refl(L):
        L.path("M 430 588 L 796 566 L 800 596 Q 600 612 440 616 Z", fill="#54483e", opacity=0.22)
    S.draw(bridge_refl, "bridge_refl", blur=5)
    reflection_streaks(S, S.d, 420, 810, 586, 640, "#ffe2a8", count=16, seed=133, opacity=0.45, max_len=70, thickness=2.2, blur=2.2, mode="screen", label="glint2")

    # --- palisade on far bank (right-center, x 800..1150) ---
    def palisade_shadow(L):
        # earth berm
        L.path("M 760 548 C 860 528 1040 512 1300 500 L 1300 560 C 1100 560 900 572 780 588 Z", fill="#3c6338")
    S.draw(palisade_shadow, "berm", blur=2)

    rnd = random.Random(141)

    def palisade(L):
        wood = "#6d4b33"
        wood_l = "#9a6e48"
        wood_d = "#47301f"
        base_fn = lambda x: 548 - (x - 780) * 0.042
        # back row stakes
        for i in range(46):
            x = 790 + i * 8.2 + rnd.uniform(-1.5, 1.5)
            by = base_fn(x) - 6 + rnd.uniform(-2, 2)
            hh = rnd.uniform(38, 46)
            ww = 7.0
            L.poly([(x - ww / 2, by), (x - ww / 2, by - hh + 7), (x, by - hh), (x + ww / 2, by - hh + 7), (x + ww / 2, by)], fill=wood_d)
        # front row stakes
        for i in range(44):
            x = 786 + i * 8.6 + rnd.uniform(-1.5, 1.5)
            by = base_fn(x) + 4 + rnd.uniform(-2, 2)
            hh = rnd.uniform(46, 58)
            ww = 8.4
            L.poly([(x - ww / 2, by), (x - ww / 2, by - hh + 8), (x, by - hh), (x + ww / 2, by - hh + 8), (x + ww / 2, by)], fill=wood)
            L.poly([(x - ww / 2, by), (x - ww / 2, by - hh + 8), (x - ww / 2 + 2.6, by - hh + 8), (x - ww / 2 + 2.6, by)], fill=wood_l, opacity=0.85)
            L.line(x, by - 8, x, by - hh + 6, wood_d, sw=0.9, opacity=0.5)
        # horizontal lashing rails
        for ry_off in (14, 30):
            pts = [(x, base_fn(x) - ry_off + 4) for x in range(790, 1150, 20)]
            L.polyline(pts, stroke="#4c331f", sw=4.2, opacity=0.9)
            L.polyline([(x, y - 1.4) for x, y in pts], stroke="#a37650", sw=1.3, opacity=0.7)
        # watchtowers at both ends
        for (tx, tw, th, fl) in [(822, 46, 112, 1), (1126, 54, 132, 1)]:
            tby = base_fn(tx) + 8
            # legs / platform
            for lx in (-tw * 0.42, 0, tw * 0.42):
                L.poly([(tx + lx * 0.72 - 3.4, tby), (tx + lx * 0.72 + 3.4, tby), (tx + lx * 0.9 + 3.0, tby - 52), (tx + lx * 0.9 - 3.0, tby - 52)], fill=wood_d if lx else wood)
            # cross braces
            L.line(tx - tw * 0.36, tby - 4, tx + tw * 0.32, tby - 46, wood, sw=3.2)
            L.line(tx + tw * 0.36, tby - 4, tx - tw * 0.32, tby - 46, wood_d, sw=3.2)
            # platform & cabin
            L.rect(tx - tw * 0.62, tby - 62, tw * 1.24, 8, fill=wood_l)
            L.rect(tx - tw * 0.52, tby - 60, tw * 1.04, 5, fill=wood_d, opacity=0.7)
            cab_d = f"M {tx - tw * 0.46:.1f} {tby - 62:.1f} L {tx - tw * 0.40:.1f} {tby - 94:.1f} L {tx + tw * 0.40:.1f} {tby - 94:.1f} L {tx + tw * 0.46:.1f} {tby - 62:.1f} Z"
            L.path(cab_d, fill=wood)
            L.rect(tx - tw * 0.40, tby - 94, tw * 0.16, 32, fill=wood_l, opacity=0.8)
            L.rect(tx - 4, tby - 88, 8, 11, fill="#2a1c14", rx=3, ry=3)
            # roof: pointed thatch/plank
            roof_d = f"M {tx - tw * 0.66:.1f} {tby - 92:.1f} L {tx:.1f} {tby - th - 54:.1f} L {tx + tw * 0.66:.1f} {tby - 92:.1f} Z"
            L.path(roof_d, fill="#7a5a3a")
            L.path(f"M {tx - tw * 0.66:.1f} {tby - 92:.1f} L {tx:.1f} {tby - th - 54:.1f} L {tx + 3:.1f} {tby - 92:.1f} Z", fill="#b08050", opacity=0.8)
            L.line(tx, tby - 92, tx, tby - th - 54, "#4a3220", sw=2.0, opacity=0.6)
            flag_pole(L, tx, tby - th - 54, 24, 24, "#3f2c1c", "#b83a2c", "#e86a48", direction=fl)
            # little shield hanging
            L.ellipse(tx + tw * 0.22, tby - 76, 6, 8, fill="#a8322a")
            L.ellipse(tx + tw * 0.22 - 1, tby - 77, 2.5, 4, fill="#e2a35a", opacity=0.7)
        # gate opening in palisade (dark archway)
        gx = 975
        L.rect(gx - 20, 500, 40, 52, fill="#2b1d14")
        L.circle(gx, 502, 20, fill="#2b1d14")
        L.rect(gx - 15, 506, 30, 46, fill="#19110c", opacity=0.75)
        for k in range(4):
            L.line(gx - 13 + k * 8.6, 494 + (8 if k in (0, 3) else 0) * 0 + 8, gx - 13 + k * 8.6, 552, "#4a3322", sw=1.6, opacity=0.7)
        # two banner poles flanking gate
        for (fx, fd) in [(gx - 34, -1), (gx + 34, 1)]:
            flag_pole(L, fx, 540, 72, 34, "#3f2c1c", "#a3302a", "#d85a3c", direction=fd)
    S.draw(palisade, "palisade")

    # scattered deciduous trees on the right meadow behind palisade and left bank
    def tree_cluster(L, x, y, s, col, col_l, seed=1):
        rnd2 = random.Random(seed)
        L.poly([(x - 4 * s, y), (x - 2.5 * s, y - 44 * s), (x + 2.5 * s, y - 44 * s), (x + 4 * s, y)], fill=darken(col, 0.35))
        for k in range(9):
            a = rnd2.uniform(0, math.tau)
            rr = rnd2.uniform(0, 28) * s
            ex = x + math.cos(a) * rr
            ey = y - 62 * s + math.sin(a) * rr * 0.62
            L.circle(ex, ey, rnd2.uniform(14, 22) * s, fill=col)
        for k in range(6):
            a = rnd2.uniform(-2.6, -0.6)
            rr = rnd2.uniform(4, 24) * s
            ex = x + math.cos(a) * rr
            ey = y - 64 * s + math.sin(a) * rr * 0.6
            L.circle(ex, ey, rnd2.uniform(9, 14) * s, fill=col_l, opacity=0.85)

    def mid_trees(L):
        for (x, y, s, c1, c2, sd) in [(700, 512, 1.0, "#2f6a45", "#5a9a58", 1), (742, 520, 0.85, "#2c6342", "#56945a", 2),
                                     (1205, 505, 1.15, "#2c6444", "#589858", 3), (1250, 512, 1.0, "#285c40", "#4e8c52", 4),
                                     (690, 520, 0.7, "#34704a", "#68a660", 5), (1160, 512, 0.8, "#32704a", "#5f9e5e", 6)]:
            tree_cluster(L, x, y, s, c1, c2, sd)
    S.draw(mid_trees, "mid_trees", blur=0.6)

    # foreground left bank: grassy slope with rocks, reeds, wildflowers, framing tree at far left
    fg_d = ("M -20 560 C 60 566 120 584 170 612 C 230 644 280 676 310 740 L -20 740 Z")
    def fg_fn(L):
        L.path(fg_d, fill="#ffffff")
    S.grad(fg_fn, [(0.0, "#4a8a44"), (0.4, "#356f3a"), (1.0, "#173c24")], label="fg_bank_left")
    # foreground right corner slope
    fr_d = "M 1300 606 C 1220 612 1130 636 1040 670 C 990 690 960 708 940 740 L 1300 740 Z"
    def fr_fn(L):
        L.path(fr_d, fill="#ffffff")
    S.grad(fr_fn, [(0.0, "#3d7c40"), (0.5, "#28602f"), (1.0, "#12321f")], label="fg_bank_right")

    # path/worn road on right bank leading toward the bridge
    path_d = "M 760 552 C 800 560 870 574 920 596 C 960 614 940 640 880 654 C 800 672 700 688 600 740 L 470 740 C 590 684 760 652 850 630 C 900 618 890 604 850 590 C 810 576 770 566 748 558 Z"
    def path_fn(L):
        L.path(path_d, fill="#ffffff")
    S.grad(path_fn, [(0.0, "#d8bd88"), (0.5, "#b99868"), (1.0, "#8a6e4c")], label="road", opacity=0.92)
    # road texture stones
    rndp = random.Random(151)
    def road_stones(L):
        for _ in range(36):
            t = rndp.random()
            # sample along approximate road center
            cx = lerp(800, 560, t ** 1.2) + rndp.uniform(-60, 70) * (0.4 + t)
            cy = lerp(566, 720, t ** 1.05) + rndp.uniform(-10, 10)
            w = rndp.uniform(5, 16) * (0.5 + t * 1.2)
            L.ellipse(cx, cy, w, w * 0.42, fill=rndp.choice(["#8a7458", "#cdb488", "#9c8464"]), opacity=0.65)
    S.draw(road_stones, "road_stones", blur=0.7)

    # rocks on left foreground and right corner
    def rocks(L):
        for (x, y, rx, ry, c) in [(70, 668, 52, 30, "#6f6f66"), (130, 690, 36, 22, "#7f7e72"), (1150, 690, 60, 32, "#5d665c"),
                                  (1215, 664, 40, 24, "#6f786c"), (1060, 716, 44, 22, "#556056")]:
            L.ellipse(x, y, rx, ry, fill=c)
            L.ellipse(x - rx * 0.2, y - ry * 0.35, rx * 0.62, ry * 0.42, fill=lighten(c, 0.22), opacity=0.8)
            L.ellipse(x + rx * 0.25, y + ry * 0.25, rx * 0.55, ry * 0.3, fill=darken(c, 0.25), opacity=0.6)
    S.draw(rocks, "rocks")
    grass_tufts(S, 0, 300, lambda x: 565 + (x / 300.0) ** 1.6 * 150, 26, seed=161, colors=["#2a6a34", "#3d8442", "#55954a", "#71a652"], hmin=18, hmax=52, sw=2.6, label="grass_l")
    grass_tufts(S, 960, 1280, lambda x: 612 + ((1280 - x) / 320.0) ** 1.5 * 110, 22, seed=162, colors=["#235c30", "#35743c", "#4a8a44"], hmin=16, hmax=46, sw=2.4, label="grass_r")
    grass_tufts(S, 780, 1010, lambda x: 548 - (x - 780) * 0.042 + 6, 22, seed=163, colors=["#4a8a48", "#66a456", "#82b660"], hmin=8, hmax=20, sw=1.5, label="grass_far")

    # wildflowers in foreground
    rndf = random.Random(171)

    def flowers(L):
        for _ in range(70):
            x = rndf.choice([rndf.uniform(0, 280), rndf.uniform(1000, 1280)])
            y = rndf.uniform(600, 716)
            col = rndf.choice(["#fff2c0", "#ffd24a", "#ff8a6a", "#e8c4f0", "#ffffff"])
            L.circle(x, y, rndf.uniform(1.6, 3.2), fill=col, opacity=rndf.uniform(0.65, 0.95))
    S.draw(flowers, "flowers", blur=0.5)

    # reeds by the near river bank (left-bottom water edge)
    def reeds(L):
        rnd2 = random.Random(181)
        for _ in range(42):
            t = rnd2.random()
            x = lerp(300, 720, t) + rnd2.uniform(-12, 12)
            y = lerp(636, 612, math.sin(t * math.pi)) + t * 60 + rnd2.uniform(-6, 6)
            hh = rnd2.uniform(26, 64)
            bend = rnd2.uniform(-14, 14)
            col = rnd2.choice(["#3c7a42", "#5a9450", "#2c6238", "#7ba65a"])
            L.path(f"M {x - 2:.1f} {y:.1f} Q {x + bend * 0.3:.1f} {y - hh * 0.6:.1f} {x + bend:.1f} {y - hh:.1f} Q {x + bend * 0.4 + 2.4:.1f} {y - hh * 0.55:.1f} {x + 2.4:.1f} {y:.1f} Z", fill=col)
            if rnd2.random() < 0.3:
                L.ellipse(x + bend, y - hh, 2.6, 7, fill="#6b4a2c")
    S.draw(reeds, "reeds", blur=0.4)

    # big framing tree upper-left corner and foliage at right edge
    def frame(L):
        # trunk
        L.path("M -10 0 L 90 0 C 70 40 64 84 70 128 C 76 170 96 210 130 246 C 110 250 88 236 72 214 C 70 250 54 268 30 290 L -10 306 Z", fill="#2a1f1a")
        L.path("M 12 0 L 52 0 C 40 50 40 110 54 170 C 40 130 28 70 12 0 Z", fill="#4a382c", opacity=0.55)
        # leaf clusters
        rnd2 = random.Random(191)
        cols = ["#1c4a30", "#275c3a", "#337048", "#4a8a50", "#6aa25c"]
        anchors = [(30, 30, 120), (130, 16, 100), (210, 44, 78), (80, 110, 96), (180, 110, 72), (260, 84, 52), (10, 190, 70), (120, 186, 56)]
        for (ax, ay, spread) in anchors:
            for _ in range(12):
                px = ax + rnd2.uniform(-spread, spread)
                py = ay + rnd2.uniform(-spread * 0.52, spread * 0.52)
                r = rnd2.uniform(18, 40) * (spread / 100.0 + 0.5)
                col = rnd2.choice(cols[:3]) if py < ay + spread * 0.15 else rnd2.choice(cols)
                L.ellipse(px, py, r * 1.15, r * 0.82, fill=col, opacity=0.96)
        # sunlit leaf specs
        for _ in range(50):
            px = rnd2.uniform(20, 280)
            py = rnd2.uniform(0, 190)
            if py > 190 - (px - 20) * 0.52:
                continue
            L.ellipse(px, py, rnd2.uniform(5, 11), rnd2.uniform(3, 7), fill=rnd2.choice(["#8fbc68", "#b4d27c", "#e2d27c"]), opacity=0.7, rot=rnd2.uniform(-30, 30))
    S.draw(frame, "frame_tree", blur=0.5)

    def frame_r(L):
        rnd2 = random.Random(192)
        cols = ["#143c2c", "#1e5236", "#2c6a42", "#4c8a4e"]
        for (ax, ay, spread) in [(1265, 40, 70), (1235, 150, 80), (1280, 250, 60), (1180, 210, 44)]:
            for _ in range(10):
                px = ax + rnd2.uniform(-spread, spread)
                py = ay + rnd2.uniform(-spread * 0.6, spread * 0.6)
                r = rnd2.uniform(16, 32)
                L.ellipse(px, py, r * 1.1, r * 0.85, fill=rnd2.choice(cols), opacity=0.95)
    S.draw(frame_r, "frame_r", blur=0.6)

    # birds + sparkles + finish
    birds(S, [(470, 150, 8, 0.5), (505, 132, 6, 0.45), (538, 160, 5, 0.55), (840, 100, 7, 0.5), (874, 116, 5, 0.45)], color="#324a5c", opacity=0.7)
    sparkle_dots(S, [(rnd.uniform(350, 850), rnd.uniform(520, 640), rnd.uniform(0.8, 2.0), rnd.uniform(0.4, 0.8)) for _ in range(24)], color="#fff4cc", label="sparkles")
    particles(S, 46, seed=195, x0=0, x1=W, y0=200, y1=640, colors=["#fff0c0", "#ffe08a"], rmin=0.8, rmax=2.2, op_min=0.2, op_max=0.6, label="motes")

    S.glow(sun_x - 120, sun_y + 60, 720, 460, "#ffd98a", inner=0.5, power=2.0, opacity=0.32, mode="screen")
    # late-afternoon golden grade sweeping in from the sun side (screen right)
    S.hband(0, W, [(0.0, (255, 196, 110, 0.0)), (0.5, (255, 196, 110, 0.07)), (1.0, (255, 206, 120, 0.26))], mode="screen")
    haze_band(S, 540, 740, "#ffe0a0", alpha=0.10, mid=0.5, mode="screen")
    return S.finish(out("backdrop_border_crossing"), vignette=0.48, vig_power=2.0, vig_color="#102030", noise=0.24, seed=12)


# ============================================================================
# shared helpers for the remaining scenes
# ============================================================================
def catmull_path(pts):
    """Smooth cubic path through open polyline pts."""
    if len(pts) < 2:
        return ""
    d = f"M {pts[0][0]:.1f} {pts[0][1]:.1f}"
    P = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6.0, p1[1] + (p2[1] - p0[1]) / 6.0)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6.0, p2[1] - (p3[1] - p1[1]) / 6.0)
        d += f" C {c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {p2[0]:.1f} {p2[1]:.1f}"
    return d


def flame_cluster(S, x, y, w, h, seed=1, label="flames", lean=0.0, intensity=1.0):
    """Stylized glowing fire tongues standing on y, centered at x, spanning width w."""
    n = max(1, int(w / 24))

    def pass_shapes(L, sw, sh, cols, op):
        rnd = random.Random(seed)
        for i in range(n):
            fx = x + (i + 0.5 - n / 2.0) * (w / max(1, n)) + rnd.uniform(-7, 7)
            fh = h * rnd.uniform(0.55, 1.0) * sh
            fw = (w / n) * rnd.uniform(0.75, 1.2) * sw
            ln = (lean + rnd.uniform(-0.38, 0.32)) * fh
            fw_front = fw * rnd.uniform(0.8, 1.1)
            d = (f"M {fx - fw * 0.62:.1f} {y:.1f} C {fx - fw * 0.95:.1f} {y - fh * 0.35:.1f} {fx - fw * 0.2 + ln * 0.4:.1f} {y - fh * 0.58:.1f} {fx + ln:.1f} {y - fh:.1f} "
                 f"C {fx + fw * 0.22 + ln * 0.55:.1f} {y - fh * 0.6:.1f} {fx + fw * 0.95:.1f} {y - fh * 0.3:.1f} {fx + fw * 0.62:.1f} {y:.1f} Z")
            L.path(d, fill=cols, opacity=op)
            # small side tongue
            if rnd.random() < 0.7:
                ox = fx + rnd.choice((-1, 1)) * fw * 0.55
                fh2 = fh * rnd.uniform(0.35, 0.6)
                ln2 = (lean + rnd.uniform(-0.3, 0.3)) * fh2
                d2 = (f"M {ox - fw * 0.3:.1f} {y:.1f} C {ox - fw * 0.42:.1f} {y - fh2 * 0.4:.1f} {ox - fw * 0.08 + ln2 * 0.5:.1f} {y - fh2 * 0.6:.1f} {ox + ln2:.1f} {y - fh2:.1f} "
                      f"C {ox + fw * 0.25 + ln2 * 0.3:.1f} {y - fh2 * 0.5:.1f} {ox + fw * 0.42:.1f} {y - fh2 * 0.3:.1f} {ox + fw * 0.3:.1f} {y:.1f} Z")
                L.path(d2, fill=cols, opacity=op * 0.9)

    S.glow(x, y - h * 0.4, w * 1.6, h * 1.9, "#ff6a22", inner=0.62, power=2.0, opacity=0.55 * intensity)
    S.draw(lambda L: pass_shapes(L, 1.18, 1.10, "#ff4a1a", 0.62), label + "_o", blur=max(2.0, h * 0.05), mode="screen")
    S.draw(lambda L: pass_shapes(L, 0.86, 0.86, "#ff8a26", 0.88), label + "_m", blur=max(1.0, h * 0.018), mode="screen")
    S.draw(lambda L: pass_shapes(L, 0.52, 0.58, "#ffe27a", 0.95), label + "_i", blur=0.8, mode="screen")


def smoke_plume(S, x, y, height, drift, color, light_color=None, seed=1, width=None, label="smoke", opacity=0.6, n=12):
    rnd = random.Random(seed)
    w0 = width or height * 0.22
    puffs = []
    for i in range(n):
        t = (i + 0.5) / n
        px = x + drift * (t ** 1.5) + rnd.uniform(-0.25, 0.25) * w0 * (1 + t * 2.2)
        py = y - height * t + rnd.uniform(-0.04, 0.04) * height
        r = w0 * (0.55 + 1.15 * t) * rnd.uniform(0.75, 1.2)
        puffs.append((px, py, r, r * rnd.uniform(0.65, 0.9)))

    def body(L):
        for (px, py, rx, ry) in puffs:
            L.ellipse(px, py, rx, ry, fill=color, opacity=opacity)

    def lit(L):
        if not light_color:
            return
        for (px, py, rx, ry) in puffs:
            L.ellipse(px - rx * 0.15, py + ry * 0.25, rx * 0.62, ry * 0.5, fill=light_color, opacity=opacity * 0.55)

    S.draw(body, label, blur=max(3.0, w0 * 0.22))
    if light_color:
        S.draw(lit, label + "_lit", blur=max(4.0, w0 * 0.28))


def mesa_poly(xc, base_y, top_y, w_top, w_base, seed=1, talus=0.24, rough=5.0):
    rnd = random.Random(seed)
    h = base_y - top_y
    wt = w_top / 2.0
    wb = w_base / 2.0
    prof = [(0.0, 1.0), (talus * 0.55, 0.76), (talus, 0.60), (talus + 0.07, 0.575), (0.50, 0.545),
            (0.56, 0.515), (0.86, 0.50), (0.94, 0.535), (1.0, 0.52)]
    left, right = [], []
    for f, k in prof:
        y = base_y - h * f
        if f <= talus:
            t = f / talus
            hw = wb * (1 - t) + (wt * 1.22 + (wb - wt) * 0.0) * t if False else mk.lerp(wb, wt * 1.14, t) + (wb - wt) * 0.0
            # linear talus from wb down to ~1.14*wt at top of talus
            hw = mk.lerp(wb, wt * 1.15, t)
        else:
            hw = wt * k * 2.0
        left.append((xc - hw + rnd.uniform(-rough, rough), y + rnd.uniform(-rough * 0.5, rough * 0.5)))
        right.append((xc + hw + rnd.uniform(-rough, rough), y + rnd.uniform(-rough * 0.5, rough * 0.5)))
    return list(reversed(left)) + right


def mesa(S, xc, base_y, top_y, w_top, w_base, seed, top_color, bottom_color, band_colors=None, grain_colors=None, label="mesa"):
    pts = mesa_poly(xc, base_y, top_y, w_top, w_base, seed=seed)
    S.grad(lambda L: L.poly(pts, fill="#ffffff"), [(0.0, top_color), (0.55, mix(top_color, bottom_color, 0.5)), (1.0, bottom_color)], label=label)
    # horizontal strata bands
    if band_colors:
        rnd = random.Random(seed + 50)
        h = base_y - top_y
        def bands(L):
            for i in range(6):
                f = rnd.uniform(0.12, 0.88)
                yy = top_y + h * f
                half = (w_top * 0.5) * rnd.uniform(0.62, 1.08) + (w_base - w_top) * 0.5 * f * rnd.uniform(0.4, 0.8)
                th = rnd.uniform(2.0, 6.0)
                L.ellipse(xc + rnd.uniform(-0.1, 0.1) * w_base * 0.3, yy, half, th, fill=rnd.choice(band_colors), opacity=rnd.uniform(0.3, 0.6))
        S.draw(bands, label + "_bands", blur=1.6)
    # lit left face + shaded right side
    def faces(L):
        # left lit strip
        p_l = [(xc - w_base * 0.5, base_y), (xc - w_top * 0.56, top_y), (xc - w_top * 0.34, top_y), (xc - w_base * 0.3, base_y)]
        L.poly(p_l, fill="#ffe0a8", opacity=0.24)
        p_r = [(xc + w_base * 0.5, base_y), (xc + w_top * 0.56, top_y), (xc + w_top * 0.22, top_y), (xc + w_base * 0.2, base_y)]
        L.poly(p_r, fill="#3a1c2a", opacity=0.26)
    S.draw(faces, label + "_faces", blur=2.2)
    return pts


def _arch_opening(cx, hw, crown_y, spring_y, bottom, grow=0.0):
    hw2 = hw + grow
    cy = crown_y - grow
    sp = spring_y + grow
    return (f"M {cx - hw2:.1f} {bottom:.1f} L {cx - hw2:.1f} {sp:.1f} "
            f"C {cx - hw2:.1f} {cy + (sp - cy) * 0.28:.1f} {cx - hw2 * 0.56:.1f} {cy:.1f} {cx:.1f} {cy:.1f} "
            f"C {cx + hw2 * 0.56:.1f} {cy:.1f} {cx + hw2:.1f} {cy + (sp - cy) * 0.28:.1f} {cx + hw2:.1f} {sp:.1f} "
            f"L {cx + hw2:.1f} {bottom:.1f} Z")


def cuts_fn(cuts):
    def fn(C):
        for (cx, hw, crown, spring, bottom) in cuts:
            C.path(_arch_opening(cx, hw, crown, spring, bottom), fill="#ffffff")
    return fn


def arch_bridge(L, cuts, x0, x1, deck_y, deck_h, arches, pier_bottom, color, light, dark, rim=None, crenels=True, seed=1,
                crown_dy=22, spring_frac=0.62, block_lines=0, glow_soft=False):
    """Arched stone bridge drawn into L; opening tuples appended to cuts (used to punch holes via Scene.draw_cut).
    arches: list of (cx, half_w). crown_dy = crown depth below deck underside. spring_frac = fraction of hw below crown where the arch springs."""
    span = x1 - x0
    wall_bottom = pier_bottom + 2
    # solid wall body (openings punched out via cuts)
    L.rect(x0, deck_y, span, wall_bottom - deck_y, fill=color)
    # lower wall darker gradient (two stacked translucent strips)
    L.rect(x0, deck_y + (wall_bottom - deck_y) * 0.45, span, (wall_bottom - deck_y) * 0.55, fill=dark, opacity=0.40)
    L.rect(x0, deck_y + (wall_bottom - deck_y) * 0.72, span, (wall_bottom - deck_y) * 0.28, fill=dark, opacity=0.45)
    # warm underlight near the bottom (from sunset water)
    L.rect(x0, wall_bottom - 26, span, 26, fill="#ff9e6c", opacity=0.18)
    # openings
    for (cx, hw) in arches:
        crown = deck_y + deck_h + crown_dy
        spring = crown + hw * spring_frac
        cuts.append((cx - 2.0, hw + 2.0, crown - 2.0, spring + 2.0, wall_bottom + 90))
        # arch ring (voussoir highlight)
        ring = _arch_opening(cx, hw, crown, spring, spring + 9, grow=5.5)
        L.path(ring, fill=None, stroke=light, sw=4.0, opacity=0.85)
        d_ring = _arch_opening(cx, hw, crown, spring, spring + 6, grow=1.2)
        L.path(d_ring, fill=None, stroke=dark, sw=2.6, opacity=0.65)
        # voussoir joints around the ring
        for a in (-0.86, -0.55, 0.0, 0.55, 0.86):
            jx = cx + a * (hw + 4)
            jy = spring if abs(a) > 0.8 else (crown + (spring - crown) * (0.5 if a == 0 else 0.22))
            L.line(jx, jy - (4 if a == 0 else 2), jx + a * 5, jy + (11 if a == 0 else 10), dark, sw=1.4, opacity=0.5)
    # pier shading between/around arches
    a_sorted = sorted(arches, key=lambda a: a[0])
    piers = []
    for i in range(len(a_sorted) - 1):
        lx = a_sorted[i][0] + a_sorted[i][1]
        rx = a_sorted[i + 1][0] - a_sorted[i + 1][1]
        if rx - lx > 4:
            piers.append((lx, rx))
    if a_sorted:
        if a_sorted[0][0] - a_sorted[0][1] - x0 > 8:
            piers.append((x0, a_sorted[0][0] - a_sorted[0][1]))
        if x1 - (a_sorted[-1][0] + a_sorted[-1][1]) > 8:
            piers.append((a_sorted[-1][0] + a_sorted[-1][1], x1))
    rnd2 = random.Random(seed)
    for (lx, rx) in piers:
        pw = rx - lx
        # lit left face strip + dark right strip on each pier
        L.rect(lx, deck_y + deck_h, max(2.0, pw * 0.26), wall_bottom - deck_y - deck_h, fill=light, opacity=0.45)
        L.rect(rx - max(2.0, pw * 0.26), deck_y + deck_h, max(2.0, pw * 0.26), wall_bottom - deck_y - deck_h, fill=dark, opacity=0.5)
        for k in range(1, 6):
            yy = deck_y + deck_h + k * 16 + rnd2.uniform(-2, 2)
            if yy < wall_bottom:
                L.line(lx, yy, rx, yy, dark, sw=1.2, opacity=0.35)
    # deck face
    L.rect(x0, deck_y, span, deck_h * 0.34, fill=light, opacity=0.95)
    L.rect(x0, deck_y + deck_h * 0.74, span, deck_h * 0.26, fill=dark, opacity=0.6)
    if block_lines:
        for _ in range(block_lines):
            bx = rnd2.uniform(x0 + 8, x1 - 8)
            L.line(bx, deck_y + deck_h * 0.36, bx + rnd2.uniform(-3, 3), deck_y + deck_h * 0.74, dark, sw=1.2, opacity=0.4)
    if rim:
        L.rect(x0, deck_y, span, max(1.8, deck_h * 0.16), fill=rim, opacity=0.92)
    if crenels:
        mw = max(6.0, deck_h * 0.42)
        gap = mw * 0.95
        step = mw + gap
        n = max(1, int(round(span / step)))
        tot = n * mw + (n - 1) * gap
        sx = x0 + (span - tot) * 0.5
        for k in range(n):
            mx = sx + k * step
            L.rect(mx, deck_y - mw * 0.95, mw, mw, fill=color)
            L.rect(mx, deck_y - mw * 0.95, mw, max(1.6, mw * 0.28), fill=light)
            L.rect(mx + mw * 0.72, deck_y - mw * 0.6, mw * 0.28, mw * 0.6, fill=dark, opacity=0.45)


def crystal_spire(L, x, base_y, w, h, color, light, dark, rim="#ffffff", lean=0.0, facets=True):
    """Jagged ice/crystal shard tower rising from base_y."""
    tip = (x + lean, base_y - h)
    pts = [(x - w * 0.5, base_y), (x - w * 0.34 + lean * 0.35, base_y - h * 0.55), tip,
           (x + w * 0.26 + lean * 0.4, base_y - h * 0.48), (x + w * 0.5, base_y)]
    L.poly(pts, fill=color)
    if facets:
        # lit left facet
        L.poly([(x - w * 0.5, base_y), (x - w * 0.34 + lean * 0.35, base_y - h * 0.55), tip, (x - w * 0.08 + lean * 0.25, base_y - h * 0.30), (x - w * 0.14, base_y)], fill=light, opacity=0.85)
        # dark right facet
        L.poly([tip, (x + w * 0.26 + lean * 0.4, base_y - h * 0.48), (x + w * 0.5, base_y), (x + w * 0.12, base_y - h * 0.24)], fill=dark, opacity=0.62)
        # rim edge
        L.polyline([(x - w * 0.34 + lean * 0.35, base_y - h * 0.55), tip], stroke=rim, sw=max(1.4, w * 0.05), opacity=0.85)


def rock_shape(L, x, y, w, h, col, seed=1, opacity=None):
    """Angular faceted boulder sitting on y."""
    rnd = random.Random(seed)
    pts = [(x - w * 0.5, y), (x - w * 0.44 + rnd.uniform(-3, 3), y - h * 0.42), (x - w * 0.22 + rnd.uniform(-4, 4), y - h * 0.86),
           (x + w * 0.06, y - h), (x + w * 0.34, y - h * 0.66), (x + w * 0.5, y)]
    L.poly(pts, fill=col, opacity=opacity)
    L.poly([(x - w * 0.44, y - h * 0.42), (x - w * 0.22, y - h * 0.86), (x + w * 0.06, y - h), (x - w * 0.02, y - h * 0.45), (x - w * 0.2, y)], fill=lighten(col, 0.24), opacity=opacity)
    L.poly([(x + w * 0.06, y - h), (x + w * 0.34, y - h * 0.66), (x + w * 0.5, y), (x - w * 0.02, y - h * 0.45)], fill=darken(col, 0.25), opacity=opacity)


def snow_flake(L, x, y, r, color="#ffffff", opacity=0.8, sw=1.2, rot=0.0):
    for k in range(3):
        a = rot + k * math.pi / 3
        dx, dy = math.cos(a) * r, math.sin(a) * r
        L.line(x - dx, y - dy, x + dx, y + dy, color, sw=sw, opacity=opacity)
    for k in range(6):
        a = rot + k * math.pi / 3
        bx, by = x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.62
        for s in (-0.6, 0.6):
            aa = a + s
            L.line(bx, by, bx + math.cos(aa) * r * 0.3, by + math.sin(aa) * r * 0.3, color, sw=sw * 0.8, opacity=opacity)


# ============================================================================
# 3. EMBER VALE - besieged stone fortress at dusk, burning forests, embers
# ============================================================================
def backdrop_ember_vale():
    S = Scene("backdrop_ember_vale", W, H)
    S.start([(0.00, "#100711"), (0.18, "#2a0d1c"), (0.36, "#521522"), (0.52, "#8a2524"),
             (0.64, "#c84a26"), (0.74, "#ef7c2e"), (0.82, "#f6a646"), (1.00, "#3a1214")])
    stars(S, n=70, seed=31, y_max=170, color="#ffd9c0", big_every=17, opacity=0.55)
    # low obscured sun / fire glow
    sun_x, sun_y = 430, 452
    S.glow(sun_x, sun_y, 700, 360, "#ff5a22", inner=0.75, power=1.6, opacity=0.62)
    S.glow(sun_x, sun_y, 260, 170, "#ffb04a", inner=0.95, power=2.0, opacity=0.85)
    # smoky red sky clouds
    cloud_bank(S, 260, 120, 600, 84, "#1c0b18", "#4c1822", "#d85a2c", seed=201, n=11, opacity=0.9, blur_body=8, blur_light=9)
    cloud_bank(S, 940, 140, 680, 96, "#190a16", "#511a22", "#e86a30", seed=202, n=12, opacity=0.92, blur_body=8, blur_light=9)
    cloud_bank(S, 520, 250, 520, 64, "#2a0f1c", "#7a2622", "#ff9a48", seed=203, n=10, opacity=0.85, blur_body=7, blur_light=8)
    cloud_bank(S, 1080, 290, 480, 70, "#34111c", "#8a3024", "#ff9e4c", seed=204, n=10, opacity=0.88, blur_body=7, blur_light=8)
    cloud_bank(S, 160, 310, 420, 56, "#3a1420", "#9a3a26", "#ffae5a", seed=205, n=9, opacity=0.82, blur_body=6, blur_light=7)

    # far mountain ridge in smoky maroon
    far_peaks = [(0.05, 372, 0.11), (0.19, 350, 0.10), (0.33, 384, 0.09), (0.47, 392, 0.08),
                 (0.62, 372, 0.10), (0.78, 358, 0.10), (0.93, 374, 0.10)]
    far = jagged_ridge(-20, W + 20, 452, far_peaks, seed=211, rough=0.6)
    mountain_layer(S, far, "#4a1a26", "#9a3a2a", 600, label="far")
    peak_facets(S, far, "#ff8a44", "#2a0e1c", [(x * W, side, 64, -22) for (x, side) in [(0.17, -1), (0.45, -1), (0.60, -1), (0.76, -1), (0.91, -1)]], 452, light_op=0.30, dark_op=0.35, label="far_f")
    haze_band(S, 400, 540, "#ff7030", alpha=0.5, mid=0.55, mode="screen")

    # burning forest on distant ridge (left-center) ---------------------------
    ridge_b = mk.ridge_points(-20, W + 20, 500, 14, seed=212, octaves=3, n=60, roughness=0.5)
    ridge_b = [(x, y + 18 * math.exp(-((x - 560) / 260.0) ** 2)) for (x, y) in ridge_b]

    def fire_under(L):
        # wide fire glow behind tree line on left
        for (fx, fy, rx, ry) in [(150, 498, 190, 60), (350, 500, 170, 52), (520, 490, 120, 40), (60, 500, 100, 50)]:
            L.ellipse(fx, fy, rx, ry, fill="#ff8a2e", opacity=0.85)
        for (fx, fy, rx, ry) in [(150, 500, 110, 32), (350, 502, 90, 28), (520, 492, 60, 22)]:
            L.ellipse(fx, fy, rx, ry, fill="#ffd86a", opacity=0.9)
    S.draw(fire_under, "fire_under", blur=12, mode="screen")
    flame_cluster(S, 140, 508, 190, 86, seed=221, label="fl_a", lean=0.15, intensity=0.9)
    flame_cluster(S, 350, 508, 170, 76, seed=222, label="fl_b", lean=0.1, intensity=0.85)
    flame_cluster(S, 520, 496, 110, 52, seed=223, label="fl_c", lean=0.12, intensity=0.7)
    flame_cluster(S, 1080, 492, 120, 48, seed=224, label="fl_d", lean=-0.1, intensity=0.55)
    # mid-ground scorched hills + burning pine silhouettes
    mountain_layer(S, ridge_b, "#3a1620", "#200b14", 700, label="ridge_b")

    def burn_trees(L):
        cols = ["#150810", "#1d0b12", "#261017"]
        for (x, hh, col) in [(40, 64, cols[0]), (78, 86, cols[1]), (112, 70, cols[2]), (150, 96, cols[0]), (190, 78, cols[1]),
                             (228, 108, cols[2]), (270, 86, cols[0]), (310, 102, cols[1]), (352, 88, cols[2]), (392, 112, cols[0]),
                             (432, 86, cols[1]), (470, 98, cols[2]), (508, 76, cols[0]), (548, 84, cols[1]),
                             (1010, 66, cols[1]), (1052, 82, cols[2]), (1096, 70, cols[0]), (1140, 92, cols[1]), (1186, 74, cols[2]), (1230, 88, cols[0])]:
            gy = ridge_y(ridge_b, x) + 4
            mk.pine_tree(L, x, gy, hh, col, width_ratio=0.42, tiers=4)
    S.draw(burn_trees, "burn_trees", blur=0.5)
    # a few flames licking tree tops in the burning forest
    flame_cluster(S, 150, 452, 90, 40, seed=225, label="fl_t1", intensity=0.8)
    flame_cluster(S, 352, 444, 110, 46, seed=226, label="fl_t2", intensity=0.8)
    flame_cluster(S, 230, 450, 60, 30, seed=227, label="fl_t3", intensity=0.7)

    # smoke plumes rising and drifting right
    smoke_plume(S, 170, 450, 300, 290, "#200d18", "#a2402a", seed=231, width=70, opacity=0.55, n=13)
    smoke_plume(S, 360, 440, 250, 220, "#220e19", "#b04a2c", seed=232, width=58, opacity=0.5, n=12)
    smoke_plume(S, 560, 430, 180, 140, "#260f1a", "#c25a30", seed=233, width=42, opacity=0.42, n=10)
    smoke_plume(S, 1000, 470, 300, 180, "#1c0b16", "#7a2c24", seed=234, width=80, opacity=0.6, n=14)

    # scorched mid-ground valley ---------------------------------------------
    valley = mk.ridge_points(-20, W + 20, 560, 20, seed=214, octaves=3, n=64, roughness=0.5)
    valley = [(x, y - 46 * math.exp(-((x - 900) / 330.0) ** 2)) for (x, y) in valley]
    mountain_layer(S, valley, "#34151d", "#180a12", 740, label="valley")
    # burning patches on valley
    def valley_fires(L):
        for (fx, fy, rx, ry) in [(230, 566, 130, 16), (470, 574, 90, 12), (720, 556, 70, 10)]:
            L.ellipse(fx, fy, rx, ry, fill="#ff7a2a", opacity=0.75)
            L.ellipse(fx - rx * 0.15, fy, rx * 0.55, ry * 0.6, fill="#ffd060", opacity=0.8)
    S.draw(valley_fires, "valley_fires", blur=7, mode="screen")
    flame_cluster(S, 230, 570, 190, 48, seed=235, label="fl_v", lean=0.18, intensity=0.75)

    # --- besieged stone fortress on a rocky rise (right-center) -------------
    rise = [(-20, 620), (300, 600), (520, 578), (660, 552), (760, 520), (820, 486), (880, 462), (950, 464),
            (1020, 482), (1100, 508), (1200, 520), (1300, 500), (1300, 740), (-20, 740)]
    mountain_layer(S, rise, "#3e1a22", "#150a11", 740, label="fort_rise")
    # warm firelight on the rise's left slope
    def rise_light(L):
        L.poly([(560, 576), (760, 520), (820, 486), (880, 462), (900, 470), (790, 560), (640, 610)], fill="#ff8a3c", opacity=0.24)
    S.draw(rise_light, "rise_light", blur=6, mode="screen")

    fc = "#2b1a24"
    fl = "#4a2c33"
    fd = "#160d14"
    rimc = "#ff9448"
    f_cx, f_by, f_s = 878, 470, 1.22

    def draw_fort(L):
        castle(L, f_cx, f_by, f_s, fc, light_color=fl, dark_color=fd, rim=rimc, rim_side="left", roof_color="#1c1018",
               win_color="#ffb44a", win_alpha=0.95, flag_color="#8a1f1a", flag_light="#ff8a3c", flag_dir=1,
               layout=[
                   {"t": "wall", "x0": -128, "x1": -70, "h": 42, "dy": 10, "rim": rimc},
                   {"t": "wall", "x0": -70, "x1": 70, "h": 56, "dy": 0, "gate": [-10, 22, 36], "rim": rimc, "windows": 2},
                   {"t": "wall", "x0": 70, "x1": 128, "h": 40, "dy": 12, "rim": rimc},
                   {"t": "tower", "x": -130, "w": 26, "h": 70, "roof": "flat", "windows": 2, "flag": 16, "flag_color": "#a82a20", "rim": rimc, "rim_side": "left"},
                   {"t": "tower", "x": -84, "w": 34, "h": 104, "roof": "cone", "roof_h": 38, "windows": 3, "rim": rimc, "rim_side": "left", "flag": 12, "flag_color": "#a82a20"},
                   {"t": "tower", "x": 24, "w": 50, "h": 146, "roof": "cone", "roof_h": 46, "windows": 4, "win_color": "#ffc45a", "rim": rimc, "rim_side": "left", "flag": 20, "flag_color": "#b83022"},
                   {"t": "tower", "x": 82, "w": 32, "h": 92, "roof": "flat", "windows": 2, "rim": rimc, "rim_side": "left"},
                   {"t": "tower", "x": 126, "w": 24, "h": 62, "roof": "cone", "roof_h": 24, "windows": 1, "rim": "#ff8a44", "rim_side": "left"},
                   {"t": "banner", "x": -34, "y": -52, "w": 16, "h": 36, "color": "#8e1f1c", "emblem": "diamond", "emblem_color": "#f0a04a"},
               ])
    S.draw(draw_fort, "fort")
    # rocky outcrops & rubble hugging the wall base (seats the fortress on the rise crest)
    def fort_base(L):
        for (bx, by, bw, bh, col) in [(738, 492, 50, 26, "#3a1e26"), (772, 482, 34, 18, "#4a262c"), (1010, 492, 54, 26, "#2e1820"),
                                      (978, 484, 34, 18, "#3c1f27"), (880, 478, 60, 13, "#2a151d"), (826, 480, 30, 14, "#3e2028"), (940, 478, 34, 14, "#3a1e26")]:
            rock_shape(L, bx, by, bw, bh, col, seed=int(bx))
        # firelit rim on left-facing rocks
        L.polyline([(716, 490), (724, 478), (742, 468)], stroke="#ff9a4c", sw=2.4, opacity=0.7)
        L.polyline([(760, 482), (772, 472), (790, 466)], stroke="#ff9a4c", sw=2.2, opacity=0.6)
    S.draw(fort_base, "fort_base", blur=0.5)
    # fires on fortress: tower top, behind wall, breach
    flame_cluster(S, 878, 470 - 146 * 1.22 - 40, 54, 52, seed=242, label="fort_fire_top", intensity=0.9)
    flame_cluster(S, 790, 468, 62, 40, seed=243, label="fort_fire_wall", intensity=0.85, lean=0.12)
    flame_cluster(S, 948, 480, 46, 34, seed=244, label="fort_fire_r", intensity=0.8, lean=-0.1)
    # breach glow at gate
    S.glow(866, 440, 70, 44, "#ffb04a", inner=0.7, power=2.0, opacity=0.6)
    smoke_plume(S, 890, 290, 190, 150, "#160912", "#c0522c", seed=245, width=34, opacity=0.4, n=9)

    # foreground charred ground
    fg = [(-20, 740), (-20, 668), (140, 650), (320, 664), (470, 648), (600, 664), (760, 694), (900, 688),
          (1060, 662), (1200, 646), (1300, 656), (1300, 740)]
    S.grad(lambda L: L.poly(fg, fill="#ffffff"), [(0.86, "#1c0c13"), (0.94, "#11070c"), (1.0, "#070306")], label="fg")
    # glowing ground fissures
    def fissures(L):
        for d, sw in [("M 140 700 Q 240 690 300 712", 2.2), ("M 470 700 Q 540 690 590 716", 2.0), ("M 1030 690 Q 1120 678 1200 700", 2.2), ("M 760 716 Q 800 706 840 720", 1.8)]:
            L.path(d, fill=None, stroke="#ff7a2a", sw=sw, opacity=0.8)
            L.path(d, fill=None, stroke="#ffd76a", sw=sw * 0.4, opacity=0.9)
    S.draw(fissures, "fissures", blur=1.4, mode="screen")

    # charred dead trees framing left & right
    def dead_trees(L):
        col = "#0a0508"
        dead_tree(L, 118, 690, 286, col, seed=251, lean=26, branches=8, width=26)
        dead_tree(L, 20, 700, 230, "#0c0609", seed=252, lean=-10, branches=6, width=22)
        dead_tree(L, 1206, 672, 250, col, seed=253, lean=-22, branches=7, width=22)
        dead_tree(L, 1150, 690, 150, "#0c0609", seed=254, lean=12, branches=5, width=14)
    S.draw(dead_trees, "dead_trees")
    # rocks fg
    def fg_rocks(L):
        for (x, y, rx, ry, c) in [(330, 700, 50, 20, "#1a0c12"), (420, 712, 34, 14, "#221018"), (960, 702, 58, 20, "#190b11"), (1050, 712, 36, 14, "#231119")]:
            L.ellipse(x, y, rx, ry, fill=c)
            L.ellipse(x - rx * 0.2, y - ry * 0.3, rx * 0.55, ry * 0.4, fill="#3a1c20", opacity=0.65)
    S.draw(fg_rocks, "fg_rocks", blur=0.6)

    # embers: drifting orange sparks with glow, plus a few rising ember streams
    rnd = random.Random(261)
    def embers(L):
        for _ in range(190):
            # more dense on left/center (fires)
            x = rnd.uniform(0, W) ** 1.0
            if rnd.random() < 0.6:
                x = rnd.gauss(360, 300)
            y = rnd.uniform(120, 700)
            r = rnd.uniform(0.8, 3.4) * (1.0 if rnd.random() < 0.85 else 1.6)
            op = rnd.uniform(0.35, 0.95)
            col = rnd.choice(["#ffb347", "#ff7a2a", "#ffd76a", "#ff9a3a"])
            L.circle(x, y, r * 2.2, fill="#ff6a22", opacity=op * 0.20)
            if rnd.random() < 0.3:
                ang = rnd.uniform(-1.3, -0.7)
                ln = rnd.uniform(6, 20)
                L.line(x, y, x + math.cos(ang) * ln, y + math.sin(ang) * ln, col, sw=r * 0.9, opacity=op * 0.75)
            else:
                L.circle(x, y, r, fill=col, opacity=op)
    S.draw(embers, "embers", blur=0.45, mode="screen")
    # crisp bright core sparks
    def embers_crisp(L):
        rnd2 = random.Random(262)
        for _ in range(60):
            x = rnd2.gauss(380, 320)
            y = rnd2.uniform(120, 690)
            r = rnd2.uniform(0.7, 1.7)
            L.circle(x, y, r, fill=rnd2.choice(["#ffe9a0", "#ffd070", "#ffb050"]), opacity=rnd2.uniform(0.6, 1.0))
    S.draw(embers_crisp, "embers_core", blur=0.2, mode="screen")

    S.glow(520, 430, 520, 240, "#ff6a2a", inner=0.45, power=2.2, opacity=0.3, mode="screen")
    return S.finish(out("backdrop_ember_vale"), vignette=0.72, vig_power=1.7, vig_color="#0a0308", noise=0.28, seed=13)


# ============================================================================
# 4. DESERT CANYON - sunscorched mesas, ancient ruins, saguaros, dust haze
# ============================================================================
def backdrop_desert_canyon():
    S = Scene("backdrop_desert_canyon", W, H)
    S.start([(0.00, "#0f4f96"), (0.20, "#2775bd"), (0.42, "#5fa9dd"), (0.60, "#a5d5ee"),
             (0.72, "#e6e6d2"), (0.80, "#f8dca4"), (1.00, "#c07a3c")])
    sun_x, sun_y = 232, 118
    S.glow(sun_x, sun_y, 520, 380, "#fff0c0", inner=0.8, power=1.7, opacity=0.62)
    S.glow(sun_x, sun_y, 150, 150, "#ffffff", inner=1.0, power=2.2, opacity=0.95)
    rays(S, sun_x, sun_y, [18, 38, 62, 86, 112, 140, 162], 950, 2.2, "#fff4d0", opacity=0.085, blur=14)
    # high thin cirrus wisps
    cloud_bank(S, 760, 96, 520, 26, "#a8c8e2", "#ffffff", "#ffffff", seed=301, n=12, opacity=0.55, blur_body=5, blur_light=6)
    cloud_bank(S, 1080, 190, 380, 30, "#c4d4e2", "#fff6e6", "#ffffff", seed=302, n=10, opacity=0.55, blur_body=5, blur_light=6)
    cloud_bank(S, 420, 200, 300, 22, "#c8d8e6", "#fff4dc", "#ffffff", seed=303, n=9, opacity=0.45, blur_body=5, blur_light=6)
    cloud_bank(S, 880, 286, 460, 40, "#e8d8c0", "#fff0d6", "#fffaf0", seed=304, n=10, opacity=0.62, blur_body=6, blur_light=7)
    draw_sun_disc(S, sun_x, sun_y, 30, "#ffffff", "#fff2c8", 150, 150, halo=False)

    # distant hazy mesas (lavender-rose)
    def far_mesas(L):
        for (xc, by, ty, wt, wb, sd) in [(140, 470, 392, 90, 190, 1), (330, 470, 412, 100, 200, 2), (640, 470, 386, 120, 230, 3),
                                          (880, 470, 404, 80, 160, 4), (1060, 470, 376, 110, 210, 5), (1230, 470, 400, 90, 180, 6)]:
            L.poly(mesa_poly(xc, by, ty, wt, wb, seed=sd, talus=0.3, rough=3), fill="#ffffff")
    S.grad(far_mesas, [(0.50, "#a880a4"), (0.58, "#cf98a0"), (0.64, "#dba588")], label="far_mesas")
    haze_band(S, 400, 520, "#ffe2b4", alpha=0.42, mid=0.6)

    # mid-distance mesas: warm terracotta with strata
    mesa(S, 110, 500, 348, 122, 230, seed=311, top_color="#c46a48", bottom_color="#e8a468", band_colors=["#f2b274", "#9a4a3a", "#e08a54"], label="mesa1")
    mesa(S, 1180, 500, 338, 130, 250, seed=312, top_color="#c06246", bottom_color="#e6a066", band_colors=["#f0ac70", "#94443a", "#dc8652"], label="mesa2")
    mesa(S, 530, 498, 388, 84, 170, seed=313, top_color="#b85c42", bottom_color="#e09a60", band_colors=["#ea9e68", "#8e4034"], label="mesa3")

    # ancient step pyramid (right-center) --------------------------------------
    def pyramid(L):
        # base platform and 5 steps
        cx, by = 858, 506
        cols = ["#d69562", "#c58354", "#b4734a", "#a3653f", "#8f5636"]
        lit = ["#f0b478", "#e8a468", "#d9945a", "#c98552", "#b87748"]
        for i in range(5):
            t = i / 5.0
            hw = lerp(132, 36, t)
            hh = 22
            yy = by - i * hh
            L.rect(cx - hw, yy - hh, hw * 2, hh + 1, fill=cols[i])
            # lit left half
            L.poly([(cx - hw, yy - hh), (cx - hw * 0.15, yy - hh), (cx - hw * 0.05, yy), (cx - hw, yy)], fill=lit[i], opacity=0.9)
            # shadow right
            L.poly([(cx + hw * 0.45, yy - hh), (cx + hw, yy - hh), (cx + hw, yy), (cx + hw * 0.55, yy)], fill="#6a3a2c", opacity=0.45)
            # step top highlight
            L.rect(cx - hw, yy - hh, hw * 2, 2.4, fill="#ffdca4", opacity=0.65)
        # top temple
        ty = by - 5 * 22
        L.rect(cx - 28, ty - 24, 56, 24, fill="#a3653f")
        L.rect(cx - 28, ty - 24, 26, 24, fill="#d9945a", opacity=0.85)
        L.rect(cx - 32, ty - 28, 64, 5, fill="#e8a468")
        L.rect(cx - 9, ty - 15, 18, 15, fill="#2a1814")
        L.polyline([(cx - 28, ty), (cx - 28, ty - 24), (cx - 32, ty - 28), (cx + 32, ty - 28)], stroke="#ffd9a0", sw=1.6, opacity=0.6)
        # central stairway
        L.poly([(cx - 13, by + 4), (cx - 7, ty - 2), (cx + 7, ty - 2), (cx + 13, by + 4)], fill="#7a4a34")
        for k in range(9):
            yy = lerp(by, ty, (k + 0.5) / 9)
            L.line(cx - 12 + k * 0.45, yy, cx + 12 - k * 0.45, yy, "#ffcf92", sw=1.2, opacity=0.55)
        # small side shrine / columns at base
        for (px, ph) in [(cx - 170, 34), (cx - 148, 38), (cx - 120, 24), (cx + 150, 30), (cx + 124, 22)]:
            L.rect(px - 5, by - ph, 10, ph, fill="#b4734a")
            L.rect(px - 5, by - ph, 4, ph, fill="#e8a468")
            L.rect(px - 7, by - ph - 4, 14, 5, fill="#d9945a")
            L.line(px - 2, by - ph + 6, px - 2, by - 6, "#7a4a34", sw=1.0, opacity=0.6)
        # broken lintel across two left columns
        L.rect(cx - 176, by - 40, 44, 6, fill="#c58354")
        L.rect(cx - 176, by - 40, 44, 2.2, fill="#f0b478")
    S.draw(pyramid, "pyramid")

    # broken colonnade / arch ruin on left-mid
    def ruins_left(L):
        by = 546
        colc, coll, cold = "#b06e48", "#e6a66c", "#7a4630"
        for i, (px, ph) in enumerate([(296, 74), (344, 62), (392, 82), (440, 46), (488, 68)]):
            L.rect(px - 9, by - ph, 18, ph + 8, fill=colc)
            L.rect(px - 9, by - ph, 6, ph + 8, fill=coll, opacity=0.95)
            L.rect(px + 3, by - ph, 6, ph + 8, fill=cold, opacity=0.7)
            L.rect(px - 12, by - ph - 5, 24, 6, fill=coll)
            L.rect(px - 12, by - ph + 0, 24, 3, fill=cold, opacity=0.6)
            for k in range(1, 4):
                L.line(px - 9, by - ph + k * ph / 4.0, px + 9, by - ph + k * ph / 4.0, cold, sw=1.1, opacity=0.5)
            # flutes
            L.line(px - 3, by - ph + 6, px - 3, by + 4, cold, sw=1.0, opacity=0.45)
            L.line(px + 2, by - ph + 6, px + 2, by + 4, cold, sw=1.0, opacity=0.45)
        # partial lintel between first two columns
        L.rect(284, by - 86, 72, 11, fill=colc)
        L.rect(284, by - 86, 72, 4, fill=coll)
        # fallen drum pieces
        L.ellipse(540, by + 6, 22, 10, fill=colc)
        L.ellipse(538, by + 3, 20, 6, fill=coll)
        L.ellipse(576, by + 10, 16, 8, fill=colc)
    S.draw(ruins_left, "ruins_left")

    # canyon floor / sandy valley
    floor_pts = mk.ridge_points(-20, W + 20, 540, 12, seed=321, octaves=3, n=64, roughness=0.5)
    mountain_layer(S, floor_pts, "#e6ac6c", "#c8864e", 740, label="floor")
    # dry riverbed winding from right-mid to bottom-left
    def riverbed(L):
        L.path("M 720 520 C 760 524 840 530 860 544 C 882 560 760 574 660 590 C 560 606 470 622 420 648 C 380 670 360 700 350 740 L 560 740 C 570 704 610 676 680 654 C 770 626 890 604 930 578 C 960 558 900 538 820 532 C 770 528 740 524 720 520 Z", fill="#ffffff")
    S.grad(riverbed, [(0.70, "#f6d9a4"), (0.82, "#eec088"), (1.0, "#d89a62")], label="riverbed", opacity=0.9)
    # sandstone shelf lines
    def shelves(L):
        rnd2 = random.Random(322)
        for _ in range(26):
            x = rnd2.uniform(0, W)
            y = rnd2.uniform(552, 700)
            w = rnd2.uniform(50, 190)
            L.ellipse(x, y, w, rnd2.uniform(2.5, 6.0), fill=rnd2.choice(["#f0bc80", "#b06c40", "#d89860"]), opacity=rnd2.uniform(0.25, 0.5))
    S.draw(shelves, "shelves", blur=1.6)

    # mid-ground saguaros & scrub along floor
    def mid_cacti(L):
        for (x, by, hh, arms, sd) in [(620, 574, 92, 2, 1), (672, 570, 70, 1, 2), (980, 566, 104, 2, 3), (1046, 580, 82, 1, 4),
                                      (520, 592, 60, 1, 5), (750, 560, 56, 1, 6), (140, 566, 84, 2, 7), (236, 572, 70, 1, 8)]:
            saguaro(L, x, by, hh, "#2f5a3c", light_color="#5a8a50", arms=arms, seed=sd)
    S.draw(mid_cacti, "mid_cacti")

    # foreground canyon walls/rocks: bottom-left and bottom-right dark outcrops
    def fg_left(L):
        L.path("M -20 740 L -20 610 C 30 596 90 600 140 624 C 190 648 230 680 268 740 Z", fill="#ffffff")
    S.grad(fg_left, [(0.80, "#8a4a2e"), (0.9, "#6a3522"), (1.0, "#3e1e16")], label="fg_left")
    def fg_right(L):
        L.path("M 1300 740 L 1300 588 C 1240 584 1180 600 1120 628 C 1066 652 1020 694 986 740 Z", fill="#ffffff")
    S.grad(fg_right, [(0.80, "#8a4a2e"), (0.9, "#6a3522"), (1.0, "#3e1e16")], label="fg_right")
    # strata lines on foreground rocks
    def fg_strata(L):
        for (x0, y0, x1, y1, w, c, op) in [(0, 640, 150, 660, 7, "#b8703e", 0.5), (10, 676, 196, 704, 8, "#4a2418", 0.5), (20, 704, 236, 730, 7, "#b8703e", 0.4),
                                             (1300, 618, 1160, 644, 7, "#b8703e", 0.5), (1300, 656, 1100, 694, 8, "#4a2418", 0.5), (1290, 690, 1050, 726, 7, "#b8703e", 0.4)]:
            L.line(x0, y0, x1, y1, c, sw=w, opacity=op)
        # rock highlights on upper edges
        L.polyline([(0, 612), (60, 602), (120, 616), (176, 644), (230, 692)], stroke="#f2b478", sw=3.2, opacity=0.75)
        L.polyline([(1300, 590), (1240, 588), (1180, 604), (1120, 632), (1070, 660), (1020, 704)], stroke="#f2b478", sw=3.2, opacity=0.75)
    S.draw(fg_strata, "fg_strata", blur=1.2)

    # large foreground saguaro on left, smaller on right
    def fg_cacti(L):
        saguaro(L, 172, 704, 252, "#244a34", light_color="#4a7c48", arms=2, seed=331, sw=40)
        saguaro(L, 1108, 704, 172, "#244a34", light_color="#4a7c48", arms=2, seed=332, sw=28)
        # spines / ridges
        for k in range(7):
            yy = 704 - 240 + k * 30
            L.line(164, yy, 164, yy + 16, "#183424", sw=1.6, opacity=0.5)
    S.draw(fg_cacti, "fg_cacti")
    # dry scrub & rocks
    def scrub(L):
        rnd2 = random.Random(341)
        for (x, y, s) in [(300, 706, 1.0), (380, 720, 0.8), (960, 714, 0.9), (1240, 716, 1.0), (660, 706, 0.6)]:
            for _ in range(16):
                ang = rnd2.uniform(-2.6, -0.5)
                ln = rnd2.uniform(14, 34) * s
                L.line(x, y, x + math.cos(ang) * ln, y + math.sin(ang) * ln, rnd2.choice(["#5a4a2e", "#7a6a3c", "#3e3a24"]), sw=rnd2.uniform(1.4, 2.6) * s, opacity=0.85)
        for (x, y, rx, ry, c) in [(250, 712, 40, 17, "#7a452c"), (330, 722, 26, 12, "#9a5c38"), (930, 718, 34, 15, "#7a452c"), (1230, 710, 46, 18, "#6a3a26")]:
            L.ellipse(x, y, rx, ry, fill=c)
            L.ellipse(x - rx * 0.2, y - ry * 0.35, rx * 0.6, ry * 0.42, fill="#d89860", opacity=0.65)
    S.draw(scrub, "scrub", blur=0.5)
    # vulture/birds
    birds(S, [(600, 180, 10, 0.45), (640, 162, 8, 0.4), (676, 190, 7, 0.5), (470, 250, 6, 0.5), (1000, 150, 7, 0.5)], color="#1c2c40", opacity=0.65)

    # dust haze + motes
    haze_band(S, 470, 640, "#ffe0aa", alpha=0.30, mid=0.5, mode="screen")
    particles(S, 70, seed=351, x0=0, x1=W, y0=380, y1=690, colors=["#fff0c8", "#ffe0a0"], rmin=0.7, rmax=2.2, op_min=0.2, op_max=0.55, label="dust")
    S.glow(sun_x + 60, sun_y + 80, 760, 500, "#ffe8b0", inner=0.45, power=2.0, opacity=0.26, mode="screen")
    return S.finish(out("backdrop_desert_canyon"), vignette=0.42, vig_power=2.0, vig_color="#2a1408", noise=0.24, seed=14)


# ============================================================================
# 5. HIGHLAND FORTRESS - rugged cliffs, weathered fortress on ridge, pines
# ============================================================================
def backdrop_highland_fortress():
    S = Scene("backdrop_highland_fortress", W, H)
    S.start([(0.00, "#22598c"), (0.22, "#4585b6"), (0.45, "#82b4d6"), (0.64, "#c2d9e6"),
             (0.76, "#e2e9e6"), (1.00, "#9fb4b8")])
    sun_x, sun_y = 196, 104
    S.glow(sun_x, sun_y, 560, 400, "#eaf4ff", inner=0.8, power=1.7, opacity=0.6)
    S.glow(sun_x, sun_y, 140, 140, "#ffffff", inner=1.0, power=2.2, opacity=0.95)
    rays(S, sun_x, sun_y, [10, 28, 50, 72, 100, 132, 158], 1000, 2.2, "#f2f8ff", opacity=0.07, blur=14)
    draw_sun_disc(S, sun_x, sun_y, 26, "#ffffff", "#f4faff", 140, 140, halo=False)

    # crisp cumulus clouds
    cloud_bank(S, 620, 116, 430, 64, "#8ba6c4", "#eef2f4", "#ffffff", seed=401, n=9, opacity=0.92, blur_body=3.5, blur_light=4.5)
    cloud_bank(S, 1040, 170, 480, 78, "#8fa9c6", "#f2f4f4", "#ffffff", seed=402, n=10, opacity=0.94, blur_body=3.5, blur_light=4.5)
    cloud_bank(S, 320, 62, 290, 40, "#9cb2cc", "#f0f3f4", "#ffffff", seed=403, n=7, opacity=0.82, blur_body=4, blur_light=5)
    cloud_bank(S, 820, 290, 380, 44, "#b4c4d4", "#f4f2ea", "#ffffff", seed=404, n=9, opacity=0.75, blur_body=5, blur_light=6)
    cloud_bank(S, 120, 262, 280, 38, "#b8c8d8", "#f2f2ec", "#ffffff", seed=405, n=8, opacity=0.7, blur_body=5, blur_light=6)

    # far snowy peaks
    far_peaks = [(0.04, 348, 0.10), (0.15, 318, 0.12), (0.29, 352, 0.09), (0.41, 330, 0.10), (0.55, 360, 0.08),
                 (0.68, 322, 0.11), (0.82, 336, 0.10), (0.94, 310, 0.12)]
    far = jagged_ridge(-20, W + 20, 446, far_peaks, seed=411, rough=0.35)
    mountain_layer(S, far, "#7d9cbc", "#c4d8e4", 600, label="far")
    snow_caps(S, far, 372, color="#f6fbff", shade_color="#9cb8d4", seed=412, depth=50, opacity=0.95, label="far_snow")
    peak_facets(S, far, "#ffffff", "#557a9c", [(x * W, side, 66, -24) for (x, side) in [(0.125, -1), (0.265, -1), (0.535, -1), (0.655, -1), (0.805, -1), (0.92, -1)]], 446, light_op=0.32, dark_op=0.28, label="far_f")
    haze_band(S, 400, 540, "#eaf2f8", alpha=0.62, mid=0.58)

    # misty mid peaks
    mid_peaks = [(0.03, 402, 0.10), (0.17, 372, 0.12), (0.30, 408, 0.09), (0.44, 392, 0.09),
                 (0.60, 420, 0.08), (0.74, 386, 0.10), (0.89, 366, 0.11), (1.0, 400, 0.09)]
    mid = jagged_ridge(-20, W + 20, 486, mid_peaks, seed=413, rough=0.4)
    mountain_layer(S, mid, "#587f9e", "#9cb8ca", 620, label="mid")
    snow_caps(S, mid, 412, color="#f0f7fc", shade_color="#86a6c2", seed=414, depth=24, opacity=0.9, label="mid_snow")
    peak_facets(S, mid, "#e8f2fa", "#3c6284", [(x * W, side, 80, -34) for (x, side) in [(0.15, -1), (0.42, -1), (0.72, -1), (0.87, -1)]], 486, light_op=0.28, dark_op=0.30, label="mid_f")
    haze_band(S, 452, 570, "#eef4f8", alpha=0.66, mid=0.5)

    # distant forested foothills line
    foothill = mk.ridge_points(-20, W + 20, 540, 18, seed=415, octaves=3, n=64, roughness=0.5)
    mountain_layer(S, foothill, "#4a7278", "#2f555c", 720, label="foothill")
    pine_forest(S, 0, 520, lambda x: ridge_y(foothill, x) + 4, 110, 18, 44, ["#2f5a5e", "#3a6a6a", "#284f56"], seed=416, label="hill_forest_l")
    pine_forest(S, 1080, 1280, lambda x: ridge_y(foothill, x) + 4, 46, 20, 48, ["#2f5a5e", "#3a6a6a", "#284f56"], seed=417, label="hill_forest_r")
    haze_band(S, 500, 620, "#e6f0f6", alpha=0.4, mid=0.5)

    # --- great highland crag with the fortress on its ridge ------------------
    crag = [(-20, 640), (100, 592), (220, 560), (340, 530), (450, 500), (540, 462), (612, 420), (668, 366),
            (724, 330), (790, 314), (880, 308), (962, 314), (1012, 338), (1064, 384), (1114, 440), (1170, 494),
            (1240, 552), (1300, 590), (1300, 740), (-20, 740)]
    S.grad(lambda L: L.poly(crag, fill="#ffffff"), [(0.42, "#a2aeb2"), (0.56, "#77858e"), (0.72, "#52606c"), (1.0, "#28343e")], label="crag")
    # sunlit left-facing rock planes & shadowed right-facing planes
    def crag_planes(L):
        # wide sunlit slabs on left side
        L.poly([(612, 420), (668, 366), (724, 330), (760, 332), (716, 392), (650, 470), (560, 520), (540, 462)], fill="#c4ccc8", opacity=0.50)
        L.poly([(450, 500), (540, 462), (560, 520), (470, 580), (380, 560)], fill="#b2bcbc", opacity=0.40)
        L.poly([(790, 314), (860, 310), (866, 380), (806, 430), (756, 420), (724, 330)], fill="#8e9aa0", opacity=0.45)
        # shadowed right flank
        L.poly([(962, 314), (1012, 338), (1064, 384), (1114, 440), (1170, 494), (1240, 552), (1300, 590), (1300, 640), (1180, 560), (1040, 470), (940, 380)], fill="#2c3a46", opacity=0.55)
        L.poly([(880, 308), (962, 314), (940, 380), (900, 450), (846, 470), (860, 380)], fill="#3c4a56", opacity=0.45)
        # vertical cliff crevices
        rnd2 = random.Random(421)
        for (x0, y0, x1, y1, sw) in [(688, 352, 660, 470, 3.0), (756, 336, 742, 460, 2.6), (834, 330, 846, 470, 3.2), (910, 330, 940, 460, 3.0),
                                     (984, 342, 1024, 470, 3.2), (566, 470, 520, 590, 3.4), (640, 430, 600, 560, 3.0), (1080, 404, 1140, 540, 3.4),
                                     (420, 520, 370, 620, 3.2), (1180, 508, 1240, 620, 3.2)]:
            L.line(x0, y0, x1, y1, "#26333e", sw=sw, opacity=0.55)
        # lighter ledges
        for (x0, y0, x1, y1, sw) in [(668, 372, 726, 340, 2.4), (726, 340, 790, 322, 2.2), (540, 470, 606, 428, 2.4), (450, 508, 538, 470, 2.2), (1020, 350, 1062, 392, 2.2)]:
            L.line(x0, y0, x1, y1, "#dbe4e0", sw=sw, opacity=0.6)
    S.draw(crag_planes, "crag_planes", blur=1.4)

    # fortress on the ridge
    fo_col, fo_light, fo_dark, fo_rim = "#79848c", "#aeb6b8", "#4a5560", "#e8f0f2"
    f_cx, f_by, f_s = 872, 312, 0.86

    def draw_fort(L):
        castle(L, f_cx, f_by, f_s, fo_col, light_color=fo_light, dark_color=fo_dark, rim=fo_rim, rim_side="left",
               roof_color="#3c4c62", win_color="#2c3a48", win_alpha=0.85, flag_color="#9c2b2b", flag_light="#d85a44", flag_dir=1,
               layout=[
                   {"t": "wall", "x0": -146, "x1": -72, "h": 48, "dy": 6, "rim": fo_rim},
                   {"t": "wall", "x0": -72, "x1": 0, "h": 66, "dy": 0, "rim": fo_rim},
                   {"t": "wall", "x0": 0, "x1": 78, "h": 62, "dy": 2, "gate": [5, 24, 42], "rim": fo_rim, "windows": 2},
                   {"t": "wall", "x0": 78, "x1": 150, "h": 44, "dy": 8, "rim": fo_rim},
                   {"t": "tower", "x": -150, "w": 28, "h": 78, "roof": "flat", "windows": 2, "flag": 14, "flag_color": "#9c2b2b", "rim": fo_rim},
                   {"t": "tower", "x": -108, "w": 34, "h": 98, "roof": "cone", "roof_h": 34, "windows": 2, "rim": fo_rim, "flag": 12, "flag_color": "#9c2b2b"},
                   {"t": "tower", "x": -64, "w": 26, "h": 84, "roof": "cone", "roof_h": 26, "windows": 2, "rim": fo_rim},
                   {"t": "tower", "x": -14, "w": 44, "h": 140, "roof": "cone", "roof_h": 52, "windows": 4, "rim": fo_rim, "flag": 20, "flag_color": "#a83030", "flag_light": "#e06a4a"},
                   {"t": "tower", "x": 44, "w": 30, "h": 92, "roof": "cone", "roof_h": 28, "windows": 2, "rim": fo_rim},
                   {"t": "tower", "x": 96, "w": 40, "h": 118, "roof": "cone", "roof_h": 42, "windows": 3, "rim": fo_rim, "flag": 16, "flag_color": "#a83030"},
                   {"t": "tower", "x": 148, "w": 28, "h": 72, "roof": "flat", "windows": 1, "rim": fo_rim},
                   {"t": "banner", "x": 24, "y": -64, "w": 14, "h": 30, "color": "#8a2424", "emblem": "cross", "emblem_color": "#e0b060"},
                   {"t": "banner", "x": -14, "y": -122, "w": 16, "h": 34, "color": "#8a2424", "emblem": "cross", "emblem_color": "#e0b060"},
               ])
    S.draw(draw_fort, "fortress")
    # ridge rocks & turf seating the fortress into the crag crest
    def seat(L):
        L.rect(744, 312, 232, 8, fill="#3e4c56", opacity=0.5)
        for (x, y, w, h, c) in [(712, 336, 44, 22, "#6e7c84"), (742, 322, 34, 16, "#7e8c92"), (1020, 346, 46, 22, "#52606a"),
                                (994, 330, 30, 14, "#64727a"), (844, 316, 44, 10, "#8e9aa0")]:
            rock_shape(L, x, y, w, h, c, seed=int(x))
    S.draw(seat, "seat", blur=0.5)
    # a few small pines scattered on ledges of the crag for scale
    def crag_pines(L):
        for (x, y, hh) in [(704, 356, 26), (690, 372, 20), (1034, 350, 26), (1052, 370, 22), (1020, 366, 16), (640, 404, 18)]:
            mk.pine_tree(L, x, y, hh, "#1c4044", width_ratio=0.42, tiers=3)
    S.draw(crag_pines, "crag_pines")

    # pine forest climbing the lower slopes of the crag
    cols_p = ["#1f4646", "#295654", "#173a3e", "#33645e"]
    def slope_forest_left():
        def base_fn(x):
            return ridge_y(crag, x) + 26 + (x - 100) * 0.05 if x < 560 else 740
        pine_forest(S, -10, 470, base_fn, 78, 34, 78, cols_p, seed=431, label="crag_forest_l")
    slope_forest_left()
    def base_fn_r(x):
        return ridge_y(crag, x) + 30 if x > 1080 else 740
    pine_forest(S, 1120, 1290, base_fn_r, 34, 40, 84, cols_p, seed=432, label="crag_forest_r")

    # mid-ground meadow shelf & scattered trees/boulders
    shelf = [(-20, 640), (120, 620), (260, 612), (420, 606), (560, 590), (700, 576), (860, 584), (1000, 596),
             (1140, 604), (1300, 622), (1300, 740), (-20, 740)]
    mountain_layer(S, shelf, "#5a8a6a", "#2c5446", 740, label="shelf")
    # path winding up from shelf toward fortress
    def path(L):
        L.path("M 610 740 C 640 700 700 676 700 648 C 700 622 650 604 664 584 C 676 566 730 556 760 540", fill=None, stroke="#c4b590", sw=10, opacity=0.55)
        L.path("M 610 740 C 640 700 700 676 700 648 C 700 622 650 604 664 584 C 676 566 730 556 760 540", fill=None, stroke="#e6d9b4", sw=4, opacity=0.5)
    S.draw(path, "trail", blur=1.6)
    # meadow colour patches
    def meadow_patches(L):
        rnd2 = random.Random(440)
        for _ in range(22):
            x = rnd2.uniform(0, W)
            y = rnd2.uniform(604, 716)
            L.ellipse(x, y, rnd2.uniform(50, 150), rnd2.uniform(6, 16), fill=rnd2.choice(["#74a476", "#3a6a54", "#4e8062", "#88b47e"]), opacity=rnd2.uniform(0.18, 0.38))
    S.draw(meadow_patches, "meadow_patches", blur=6)
    # boulders & small pines on shelf
    def shelf_props(L):
        for (x, y, w, h, c) in [(820, 604, 58, 30, "#76848a"), (868, 608, 34, 19, "#8c9a9e"), (470, 618, 46, 25, "#6e7c82"),
                                (1130, 626, 64, 32, "#68767c"), (240, 628, 44, 23, "#76848a"), (660, 596, 28, 15, "#82909a")]:
            rock_shape(L, x, y, w, h, c, seed=int(x * 0.7))
    S.draw(shelf_props, "boulders", blur=0.5)
    pine_forest(S, 760, 980, lambda x: 590 + (x - 760) * 0.03, 14, 40, 74, ["#1c4444", "#275652", "#143a3c"], seed=442, label="shelf_pines_r")
    pine_forest(S, 180, 380, lambda x: 620 - (x - 180) * 0.06, 12, 34, 66, ["#1c4444", "#275652", "#143a3c"], seed=443, label="shelf_pines_l")
    grass_tufts(S, 0, W, lambda x: 616 + 34 * math.sin(x * 0.004 + 1.0) + (x / W) * 30, 70, seed=444, colors=["#3e7256", "#548a62", "#6a9c6c", "#2c5a48"], hmin=8, hmax=22, sw=1.6, label="meadow_grass", opacity=0.85)

    # foreground rocky ledge (left) + grassy bluff (right) with tall pines framing
    def fg_l(L):
        L.path("M -20 740 L -20 640 C 40 630 110 638 170 664 C 220 684 262 710 296 740 Z", fill="#ffffff")
    S.grad(fg_l, [(0.84, "#5c6a70"), (0.93, "#3a464e"), (1.0, "#1c262e")], label="fg_l")
    def fg_r(L):
        L.path("M 1300 740 L 1300 628 C 1230 632 1160 652 1100 680 C 1060 698 1030 718 1010 740 Z", fill="#ffffff")
    S.grad(fg_r, [(0.84, "#4e6a64"), (0.93, "#2c4a48"), (1.0, "#142c2e")], label="fg_r")
    def fg_rim(L):
        L.polyline([(-10, 642), (40, 634), (110, 642), (170, 668), (220, 688), (264, 716)], stroke="#dfe8e6", sw=3.0, opacity=0.7)
        L.polyline([(1300, 630), (1230, 636), (1160, 656), (1100, 684), (1060, 702), (1020, 728)], stroke="#d6e2e0", sw=3.0, opacity=0.65)
    S.draw(fg_rim, "fg_rim", blur=1.0)

    grass_tufts(S, 0, 300, lambda x: 644 + (x / 300.0) ** 1.4 * 90, 26, seed=451, colors=["#2c5a48", "#3e7256", "#5a8e62"], hmin=14, hmax=40, sw=2.2, label="grass_l")
    grass_tufts(S, 1000, 1280, lambda x: 636 + ((1280 - x) / 280.0) ** 1.4 * 96, 24, seed=452, colors=["#285646", "#3a6e54", "#52865e"], hmin=14, hmax=38, sw=2.2, label="grass_r")
    # heather flowers
    rndh = random.Random(453)
    def heather(L):
        for _ in range(90):
            x = rndh.choice([rndh.uniform(0, 280), rndh.uniform(1020, 1280)])
            y = rndh.uniform(650, 716)
            L.circle(x, y, rndh.uniform(1.6, 3.2), fill=rndh.choice(["#b48ad8", "#d8a8f0", "#8a6ac8", "#f0e0ff"]), opacity=rndh.uniform(0.6, 0.95))
    S.draw(heather, "heather", blur=0.5)

    # tall foreground pines framing left and right
    def frame_pines(L):
        for (px, py, hh, col, lean) in [(36, 706, 330, "#122c32", 0.02), (118, 716, 250, "#17363a", -0.02), (1236, 700, 320, "#102a30", -0.02),
                                         (1148, 712, 228, "#16343a", 0.03), (70, 712, 170, "#1c3e40", 0.0)]:
            mk.pine_tree(L, px, py, hh, col, width_ratio=0.42, tiers=6, lean=hh * lean)
            # sunlit snow-dusted boughs on left side
    S.draw(frame_pines, "frame_pines")
    def pine_light(L):
        # subtle cool highlights on upper-left boughs
        for (px, py, hh) in [(36, 706, 330), (1236, 700, 320), (118, 716, 250), (1148, 712, 228)]:
            for t in range(4):
                yy = py - hh * (0.38 + t * 0.16)
                half = hh * 0.22 * (0.8 + t * 0.2)
                L.line(px - half * 0.6, yy + 8, px - half * 0.1, yy - 4, "#7fa4a4", sw=2.2, opacity=0.35)
    S.draw(pine_light, "pine_light", blur=1.6)

    # drifting mist wisps across mid-slopes
    haze_band(S, 520, 600, "#eef5fa", alpha=0.22, mid=0.5)
    birds(S, [(430, 190, 9, 0.5), (470, 172, 7, 0.45), (506, 198, 6, 0.55), (700, 230, 6, 0.5), (900, 120, 7, 0.45)], color="#2a3e52", opacity=0.7)

    S.glow(sun_x + 80, sun_y + 100, 760, 520, "#eef6ff", inner=0.4, power=2.0, opacity=0.22, mode="screen")
    return S.finish(out("backdrop_highland_fortress"), vignette=0.46, vig_power=2.0, vig_color="#0e1c2a", noise=0.24, seed=15)


# ============================================================================
# 6. BORDER CITADEL - grand citadel, three arched bridges over a river gorge
# ============================================================================
def backdrop_border_citadel():
    S = Scene("backdrop_border_citadel", W, H)
    S.start([(0.00, "#14173c"), (0.16, "#2c2356"), (0.32, "#563064"), (0.46, "#8e3e60"),
             (0.57, "#cc5c54"), (0.66, "#f2884e"), (0.74, "#ffc06c"), (0.80, "#f4a060"), (1.00, "#1e1a38")])
    stars(S, n=70, seed=51, y_max=150, color="#ffe8d8", big_every=15, opacity=0.5)
    sun_x, sun_y = 344, 438
    S.glow(sun_x, sun_y, 720, 420, "#ff7a44", inner=0.8, power=1.5, opacity=0.62)
    S.glow(sun_x, sun_y, 260, 190, "#ffd27e", inner=1.0, power=1.9, opacity=0.9)
    rays(S, sun_x, sun_y, [-166, -146, -124, -102, -78, -54, -30, -8, 14], 1000, 2.4, "#ffd590", opacity=0.085, blur=14)

    # dramatic sunset cloud banks
    cloud_bank(S, 220, 150, 580, 92, "#33254e", "#a84862", "#ff9e62", seed=501, n=12, opacity=0.9, blur_body=6, blur_light=7)
    cloud_bank(S, 930, 110, 660, 104, "#2e2248", "#b04e60", "#ffb068", seed=502, n=13, opacity=0.92, blur_body=6, blur_light=7)
    cloud_bank(S, 620, 252, 520, 66, "#4c2c56", "#de6c5c", "#ffc47e", seed=503, n=11, opacity=0.86, blur_body=5, blur_light=6)
    cloud_bank(S, 1130, 268, 440, 62, "#482a54", "#d86458", "#ffb872", seed=504, n=10, opacity=0.85, blur_body=5, blur_light=6)
    cloud_bank(S, 90, 300, 380, 52, "#56305a", "#ec8258", "#ffd08c", seed=505, n=9, opacity=0.82, blur_body=5, blur_light=6)
    cloud_bank(S, 820, 340, 360, 44, "#6a3a58", "#f09060", "#ffd898", seed=506, n=9, opacity=0.75, blur_body=5, blur_light=6)
    cloud_bank(S, 300, 380, 420, 40, "#7c4058", "#f6a468", "#ffe2a8", seed=507, n=9, opacity=0.72, blur_body=5, blur_light=6)
    draw_sun_disc(S, sun_x, sun_y, 36, "#fff2cc", "#ffc870", 260, 190, halo=True)

    # far violet mountain range
    far_peaks = [(0.04, 404, 0.11), (0.17, 382, 0.12), (0.31, 410, 0.09), (0.45, 396, 0.09), (0.60, 414, 0.08),
                 (0.74, 386, 0.11), (0.88, 368, 0.12), (1.0, 394, 0.10)]
    far = jagged_ridge(-20, W + 20, 470, far_peaks, seed=511, rough=0.45)
    mountain_layer(S, far, "#4e3460", "#a25c66", 640, label="far")
    peak_facets(S, far, "#ff9e6a", "#2c2048", [(x * W, side, 62, -20) for (x, side) in [(0.15, -1), (0.43, -1), (0.72, -1), (0.86, -1)]], 470, light_op=0.35, dark_op=0.32, label="far_f")
    haze_band(S, 420, 540, "#ffb070", alpha=0.5, mid=0.55, mode="screen")

    # distant ridge behind citadel (left/right) with tiny city lights
    back_ridge = [(-20, 500), (100, 486), (230, 470), (360, 478), (480, 462), (600, 480), (760, 478), (900, 456),
                  (1040, 438), (1160, 446), (1300, 430), (1300, 560), (-20, 560)]
    mountain_layer(S, back_ridge, "#3c2a54", "#241c40", 640, label="back_ridge")

    # ---------------- river gorge (water visible at bottom) -----------------
    def water(L):
        L.path("M 280 740 C 330 690 430 640 520 584 C 540 570 560 560 600 556 L 760 556 C 800 562 840 574 880 592 C 950 640 1010 690 1050 740 Z", fill="#ffffff")
    S.grad(water, [(0.68, "#ffd088"), (0.78, "#ff9a62"), (0.86, "#c05c78"), (0.94, "#5a3a78"), (1.0, "#2c2460")], label="water")
    # sunset reflection column + streaks
    def sun_col(L):
        L.ellipse(610, 640, 70, 100, fill="#ffe2a0", opacity=0.55)
        L.ellipse(590, 610, 36, 60, fill="#fff0c0", opacity=0.6)
    S.draw(sun_col, "sun_col", blur=18, mode="screen")
    reflection_streaks(S, S.d, 330, 1000, 580, 720, "#ffd08a", count=54, seed=521, opacity=0.6, max_len=140, thickness=2.8, blur=2.4, mode="screen", label="glint")
    reflection_streaks(S, S.d, 300, 1020, 590, 720, "#2a2258", count=36, seed=522, opacity=0.5, max_len=170, thickness=3.0, blur=2.6, mode="over", label="ripple")

    # ---- high background viaduct bridge (left highland -> citadel) ---------
    bg_cuts = []
    def bg_bridge(L):
        arch_bridge(L, bg_cuts, 196, 548, 426, 15, arches=[(258, 26), (326, 30), (402, 30), (472, 28)], pier_bottom=590,
                    color="#6a4464", light="#f4a874", dark="#3a284c", rim="#ffc484", seed=512, crown_dy=16, crenels=True, block_lines=18)
        # slender posts + banners
        for (px, fd) in [(300, -1), (420, 1)]:
            L.rect(px - 5, 386, 10, 40, fill="#5e3a5a")
            L.rect(px - 5, 386, 3.4, 40, fill="#f0a070", opacity=0.8)
            L.rect(px - 8, 382, 16, 6, fill="#f4a874")
            flag_pole(L, px, 382, 22, 22, "#3a2648", "#c8303a", "#ff7a52", direction=fd)
        # western abutment gate-tower anchoring the viaduct into the highland
        tower(L, 196, 512, 34, 92, "#5e3c5c", roof="cone", roof_color="#33254a", roof_h=40, light_color="#8a5670", dark_color="#33244a",
              rim="#ffbe7e", rim_side="left", windows=2, win_color="#ffd27a", flag=16, flag_color="#c8303a", flag_light="#ff7a52")
    S.draw_cut(bg_bridge, cuts_fn(bg_cuts), "bg_bridge")

    # ---------------- great cliffs & plateaus --------------------------------
    # right cliff (with cascading town houses on its shoulder)
    right_cliff = [(1300, 740), (1300, 420), (1230, 412), (1150, 428), (1060, 440), (990, 452), (920, 472),
                   (872, 504), (838, 548), (806, 604), (780, 660), (766, 740)]
    S.grad(lambda L: L.poly(right_cliff, fill="#ffffff"), [(0.58, "#6a3e5c"), (0.72, "#442a4c"), (0.86, "#281c3a"), (1.0, "#140f24")], label="right_cliff")
    # left cliff
    left_cliff = [(-20, 740), (-20, 468), (60, 452), (140, 462), (220, 490), (300, 486), (380, 498), (446, 528),
                  (492, 572), (512, 624), (526, 686), (532, 740)]
    S.grad(lambda L: L.poly(left_cliff, fill="#ffffff"), [(0.60, "#7a4860"), (0.72, "#4c2e50"), (0.86, "#2a1e3e"), (1.0, "#140f24")], label="left_cliff")

    # cliff planes, crevices and warm rim light (sun at x~452 shines from center-left)
    def cliff_detail(L):
        # left cliff lit right-facing planes
        L.poly([(380, 498), (446, 528), (492, 572), (512, 624), (526, 686), (532, 740), (470, 740), (452, 640), (420, 560)], fill="#ff9c5e", opacity=0.30)
        L.poly([(300, 486), (380, 498), (420, 560), (360, 600), (300, 560)], fill="#8a566e", opacity=0.38)
        L.poly([(140, 462), (220, 490), (300, 486), (300, 560), (210, 560), (120, 520)], fill="#8c5670", opacity=0.35)
        # right cliff lit left-facing planes
        L.poly([(1060, 440), (990, 452), (920, 472), (872, 504), (838, 548), (806, 604), (780, 660), (766, 740), (840, 740), (860, 640), (900, 560), (960, 500), (1040, 462)], fill="#ff9458", opacity=0.30)
        L.poly([(1150, 428), (1060, 440), (1040, 462), (960, 500), (1000, 560), (1090, 520), (1160, 480)], fill="#84506a", opacity=0.36)
        L.poly([(1300, 420), (1230, 412), (1150, 428), (1160, 480), (1240, 520), (1300, 500)], fill="#6e425e", opacity=0.4)
        # dark crevices
        for (x0, y0, x1, y1, sw) in [(150, 470, 190, 620, 3.2), (260, 496, 280, 640, 3.0), (360, 510, 390, 660, 3.2), (440, 560, 462, 720, 3.0),
                                     (1180, 436, 1150, 600, 3.2), (1090, 452, 1050, 610, 3.0), (980, 474, 930, 640, 3.2), (880, 520, 840, 680, 3.0)]:
            L.line(x0, y0, x1, y1, "#140e26", sw=sw, opacity=0.55)
        # horizontal ledges
        for (x0, y0, x1, y1, sw) in [(40, 506, 140, 512, 2.4), (160, 540, 250, 552, 2.2), (60, 590, 200, 606, 2.6),
                                     (1160, 500, 1260, 494, 2.4), (1040, 540, 1150, 524, 2.2), (1220, 580, 1300, 566, 2.6)]:
            L.line(x0, y0, x1, y1, "#ffb078", sw=sw, opacity=0.35)
        # rim light lines along the gorge-facing top edges
        L.polyline([(380, 499), (446, 529), (492, 573), (512, 625), (526, 687), (532, 738)], stroke="#ffbe7e", sw=3.2, opacity=0.8)
        L.polyline([(1060, 441), (990, 453), (920, 473), (872, 505), (838, 549), (806, 605), (780, 661), (766, 738)], stroke="#ffbe7e", sw=3.2, opacity=0.8)
        L.polyline([(-10, 470), (60, 454), (140, 464), (220, 492), (300, 488), (380, 500)], stroke="#ffb87a", sw=2.6, opacity=0.65)
        L.polyline([(1300, 422), (1230, 414), (1150, 430), (1060, 442)], stroke="#ffb87a", sw=2.6, opacity=0.65)
    S.draw(cliff_detail, "cliff_detail", blur=1.3)

    # cascading town buildings on right shoulder (silhouettes with lit windows)
    def town(L):
        # a low town wall behind the rooftops to unify them
        L.poly([(1000, 470), (1050, 452), (1120, 440), (1200, 424), (1300, 414), (1300, 470), (1000, 500)], fill="#33254a", opacity=0.9)
        specs = [(1004, 462, 36, 22, "flat"), (1040, 452, 46, 26, "cone"), (1076, 446, 38, 20, "flat"), (1112, 448, 70, 30, "cone"),
                 (1154, 438, 50, 24, "flat"), (1192, 440, 88, 30, "cone"), (1236, 430, 58, 28, "cone"), (1274, 434, 76, 30, "flat"),
                 (466, 544, 34, 18, "cone"), (428, 562, 28, 16, "flat")]
        for (x, by, hh, ww, rf) in specs:
            tower(L, x, by + hh * 0.5, ww, hh, "#3e2a4e", light_color="#6e4460", dark_color="#241a3a", roof=rf,
                  roof_color="#2c2044", roof_h=hh * 0.6, windows=2, win_color="#ffd27a", win_alpha=0.92, win_w=3.0,
                  rim="#ff9e64", rim_side="left", rim_w=1.8)
    S.draw(town, "town")

    # citadel island plateau & retaining walls
    plateau = [(470, 620), (500, 560), (540, 512), (576, 486), (640, 476), (708, 486), (744, 512), (780, 560), (806, 620), (820, 740), (450, 740)]
    S.grad(lambda L: L.poly(plateau, fill="#ffffff"), [(0.66, "#4e3254"), (0.78, "#33243f"), (1.0, "#161128")], label="plateau")
    def plateau_detail(L):
        # buttress walls descending into gorge
        for (xa, xb, ya, yb) in [(500, 560, 560, 640), (540, 640, 560, 700), (560, 700, 540, 740), (760, 800, 560, 650), (720, 760, 560, 700), (690, 720, 560, 740)]:
            L.poly([(xa, ya), (xb, yb), (xb + 22, yb), (xa + 24, ya)], fill="#5a3a58", opacity=0.75)
        L.polyline([(500, 560), (540, 512), (576, 486), (640, 476), (708, 486), (744, 512), (780, 560), (806, 620)], stroke="#ffae72", sw=3.0, opacity=0.7)
        # lit ledges on left side of plateau
        L.poly([(500, 560), (540, 512), (576, 486), (590, 486), (556, 520), (520, 572), (510, 620), (492, 620)], fill="#ff9a5e", opacity=0.35)
        # arch windows in retaining wall
        for ax, ay in [(560, 610), (592, 628), (666, 632), (706, 614), (742, 626)]:
            L.path(f"M {ax - 7} {ay + 20} L {ax - 7} {ay + 6} Q {ax} {ay - 6} {ax + 7} {ay + 6} L {ax + 7} {ay + 20} Z", fill="#1c1430", opacity=0.8)
            L.circle(ax, ay + 12, 2.2, fill="#ffc878", opacity=0.85)
    S.draw(plateau_detail, "plateau_detail", blur=0.8)

    # ---------------- the grand citadel --------------------------------------
    ci_cx, ci_by, ci_s = 640, 480, 1.16
    ci_col, ci_light, ci_dark, ci_rim = "#3e2c50", "#6a4464", "#201834", "#ffb46c"

    def draw_citadel(L):
        castle(L, ci_cx, ci_by, ci_s, ci_col, light_color=ci_light, dark_color=ci_dark, rim=ci_rim, rim_side="left",
               roof_color="#281e42", win_color="#ffd27a", win_alpha=0.95, flag_color="#c22a2e", flag_light="#ff7a4a", flag_dir=1,
               layout=[
                   {"t": "wall", "x0": -168, "x1": -112, "h": 62, "dy": 12, "rim": ci_rim},
                   {"t": "wall", "x0": -112, "x1": -34, "h": 82, "dy": 2, "rim": ci_rim, "windows": 2},
                   {"t": "wall", "x0": -34, "x1": 38, "h": 102, "dy": -6, "gate": [0, 30, 50], "rim": ci_rim, "windows": 2},
                   {"t": "wall", "x0": 38, "x1": 116, "h": 84, "dy": 0, "rim": ci_rim, "windows": 2},
                   {"t": "wall", "x0": 116, "x1": 170, "h": 60, "dy": 12, "rim": ci_rim},
                   {"t": "tower", "x": -172, "w": 34, "h": 98, "roof": "flat", "windows": 2, "flag": 15, "flag_color": "#c22a2e", "rim": ci_rim},
                   {"t": "tower", "x": -126, "w": 44, "h": 148, "roof": "cone", "roof_h": 54, "windows": 4, "rim": ci_rim, "flag": 20, "flag_color": "#c22a2e"},
                   {"t": "tower", "x": -72, "w": 30, "h": 112, "roof": "cone", "roof_h": 36, "windows": 3, "rim": ci_rim},
                   {"t": "tower", "x": -30, "w": 36, "h": 150, "roof": "cone", "roof_h": 46, "windows": 4, "rim": ci_rim, "flag": 14, "flag_color": "#c22a2e"},
                   {"t": "tower", "x": 0, "w": 60, "h": 204, "roof": "cone", "roof_h": 76, "windows": 5, "win_color": "#ffe2a0", "rim": ci_rim, "flag": 30, "flag_color": "#d83a30", "flag_light": "#ff8a52", "banner": {"w": 20, "h": 46, "color": "#a8242c", "emblem": "sun", "emblem_color": "#f2c46a"}},
                   {"t": "tower", "x": 32, "w": 38, "h": 142, "roof": "cone", "roof_h": 44, "windows": 3, "rim": ci_rim},
                   {"t": "tower", "x": 76, "w": 32, "h": 118, "roof": "cone", "roof_h": 38, "windows": 3, "rim": ci_rim},
                   {"t": "tower", "x": 124, "w": 46, "h": 162, "roof": "cone", "roof_h": 58, "windows": 4, "rim": ci_rim, "flag": 20, "flag_color": "#c22a2e"},
                   {"t": "tower", "x": 172, "w": 34, "h": 96, "roof": "flat", "windows": 2, "flag": 15, "flag_color": "#c22a2e", "rim": ci_rim},
                   {"t": "banner", "x": -96, "y": -76, "w": 16, "h": 38, "color": "#a8242c", "emblem": "sun", "emblem_color": "#f2c46a"},
                   {"t": "banner", "x": 100, "y": -80, "w": 16, "h": 38, "color": "#a8242c", "emblem": "sun", "emblem_color": "#f2c46a"},
               ])
    S.draw(draw_citadel, "citadel")
    # citadel glow halo behind roofs
    S.glow(ci_cx, ci_by - 120 * ci_s, 260, 160, "#ffb46c", inner=0.35, power=2.2, opacity=0.45, mode="screen")

    # ---------------- foreground bridges (left & right) ----------------------
    l_cuts = []
    def br_left(L):
        arch_bridge(L, l_cuts, 286, 572, 540, 22, arches=[(346, 27), (418, 29), (494, 29)], pier_bottom=706,
                    color="#70465e", light="#f0a876", dark="#38244a", rim="#ffc685", seed=541, crown_dy=22, block_lines=26)
        # banner posts at ends
        for (px, fd) in [(304, 1), (556, -1)]:
            L.rect(px - 6, 494, 12, 50, fill="#5e3a56")
            L.rect(px - 6, 494, 4, 50, fill="#f4ac7c", opacity=0.85)
            L.rect(px - 9, 487, 18, 8, fill="#f0a876")
            flag_pole(L, px, 487, 30, 26, "#3a2446", "#c22a2e", "#ff7a4a", direction=fd)
        # lanterns on parapet
        for lx in (382, 456, 526):
            L.line(lx, 528, lx, 510, "#2c1c3c", sw=2.4)
            L.circle(lx, 508, 4.4, fill="#ffe09a")
        # stone milestones / low arches shadow line under deck
        L.rect(286, 558, 286, 3.0, fill="#2c1c3e", opacity=0.45)
    S.draw_cut(br_left, cuts_fn(l_cuts), "br_left")
    S.glow(382, 508, 30, 22, "#ffc870", inner=0.5, power=2.0, opacity=0.45)
    S.glow(456, 508, 30, 22, "#ffc870", inner=0.5, power=2.0, opacity=0.45)
    S.glow(526, 508, 30, 22, "#ffc870", inner=0.5, power=2.0, opacity=0.45)

    r_cuts = []
    def br_right(L):
        arch_bridge(L, r_cuts, 724, 1012, 514, 22, arches=[(792, 30), (868, 28), (942, 24)], pier_bottom=700,
                    color="#744860", light="#f2aa78", dark="#38244a", rim="#ffc685", seed=542, crown_dy=22, block_lines=24)
        for (px, fd) in [(742, -1), (994, 1)]:
            L.rect(px - 6, 468, 12, 50, fill="#603c58")
            L.rect(px - 6, 468, 4, 50, fill="#f4ac7c", opacity=0.85)
            L.rect(px - 9, 461, 18, 8, fill="#f2aa78")
            flag_pole(L, px, 461, 30, 26, "#3a2446", "#c22a2e", "#ff7a4a", direction=fd)
        for lx in (832, 908, 976):
            L.line(lx, 502, lx, 484, "#2c1c3c", sw=2.4)
            L.circle(lx, 482, 4.4, fill="#ffe09a")
        L.rect(724, 532, 288, 3.0, fill="#2c1c3e", opacity=0.45)
    S.draw_cut(br_right, cuts_fn(r_cuts), "br_right")
    for lx, ly in [(832, 482), (908, 482), (976, 482)]:
        S.glow(lx, ly, 30, 22, "#ffc870", inner=0.5, power=2.0, opacity=0.45)

    # bridge pier reflections in water
    def br_refl(L):
        for (px, w, y0, y1) in [(346, 24, 694, 724), (418, 20, 694, 724), (494, 22, 694, 724), (792, 22, 690, 724), (868, 20, 690, 724), (942, 18, 690, 724)]:
            L.poly([(px - w * 0.5, y0), (px + w * 0.5, y0), (px + w * 0.28, y1), (px - w * 0.28, y1)], fill="#2a1c40", opacity=0.35)
    S.draw(br_refl, "br_refl", blur=4)
    reflection_streaks(S, S.d, 300, 1000, 640, 720, "#ffd898", count=26, seed=543, opacity=0.5, max_len=90, thickness=2.2, blur=2.4, mode="screen", label="glint2")

    # thin waterfall from left cliff into the gorge
    def waterfall(L):
        L.path("M 470 560 C 468 600 478 640 486 690 L 500 690 C 492 640 486 600 486 560 Z", fill="#ffe2b8", opacity=0.5)
        L.path("M 474 562 C 474 602 482 642 490 686", fill=None, stroke="#fff2d8", sw=2.0, opacity=0.7)
    S.draw(waterfall, "waterfall", blur=2.4, mode="screen")
    S.glow(486, 684, 40, 22, "#ffe6c0", inner=0.5, power=2.0, opacity=0.5)

    # small boats / glints on river
    def boats(L):
        for (bx, by, s, fd) in [(410, 690, 1.0, 1), (930, 660, 0.75, -1)]:
            L.path(f"M {bx - 26 * s:.1f} {by:.1f} Q {bx:.1f} {by + 10 * s:.1f} {bx + 26 * s:.1f} {by - 2 * s:.1f} L {bx + 20 * s:.1f} {by + 6 * s:.1f} Q {bx:.1f} {by + 14 * s:.1f} {bx - 20 * s:.1f} {by + 6 * s:.1f} Z", fill="#241a3a")
            L.line(bx, by - 2, bx, by - 26 * s, "#241a3a", sw=1.6 * s)
            L.path(f"M {bx + 1:.1f} {by - 26 * s:.1f} L {bx + 16 * s * fd:.1f} {by - 14 * s:.1f} L {bx + 1:.1f} {by - 8 * s:.1f} Z", fill="#e8a060", opacity=0.85)
            L.ellipse(bx, by + 12 * s, 22 * s, 3.2 * s, fill="#ffd28a", opacity=0.4)
    S.draw(boats, "boats")

    # foreground cliff tops at bottom corners with banner pole
    def fg_left(L):
        L.path("M -20 740 L -20 664 C 30 660 90 668 140 690 C 170 704 190 722 206 740 Z", fill="#ffffff")
    S.grad(fg_left, [(0.88, "#33223e"), (0.95, "#1e142e"), (1.0, "#0e0a1c")], label="fg_left")
    def fg_right(L):
        L.path("M 1300 740 L 1300 660 C 1240 656 1170 668 1116 692 C 1086 706 1064 722 1048 740 Z", fill="#ffffff")
    S.grad(fg_right, [(0.88, "#30203c"), (0.95, "#1c132c"), (1.0, "#0e0a1c")], label="fg_right")
    def fg_stuff(L):
        # rim lights
        L.polyline([(-10, 666), (30, 662), (90, 670), (140, 692), (170, 706), (190, 726)], stroke="#ffae72", sw=2.6, opacity=0.7)
        L.polyline([(1300, 662), (1240, 658), (1170, 670), (1116, 694), (1086, 708), (1064, 726)], stroke="#ffae72", sw=2.6, opacity=0.7)
        # banner pole at left corner with crimson banner
        L.rect(74, 566, 7, 150, fill="#1c132c")
        L.rect(74, 566, 2.4, 150, fill="#ff9e66", opacity=0.7)
        L.circle(77.5, 562, 6, fill="#f2c46a")
        banner(L, 118, 580, 76, 104, "#a8242c", trim=True, trim_color="#f2c46a", emblem="sun", emblem_color="#f2c46a")
        L.path("M 80 580 Q 118 590 156 580 Q 150 600 156 620 L 156 584 Q 118 594 80 584 Z", fill="#ff8a52", opacity=0.45)
        # banner pole right with crimson pennant
        L.rect(1204, 596, 6, 124, fill="#1c132c")
        L.rect(1204, 596, 2.2, 124, fill="#ff9e66", opacity=0.65)
        L.circle(1207, 592, 5.5, fill="#f2c46a")
        flag_pole(L, 1207, 596, 12, 34, "#1c132c", "#8e2230", "#e05a44", direction=-1)
        # rocks & grass tufts on corners
        for (x, y, rx, ry, c) in [(40, 712, 40, 15, "#3a2842"), (150, 724, 30, 12, "#2a1c36"), (1236, 716, 38, 14, "#36263e"), (1130, 722, 32, 12, "#281a34")]:
            L.ellipse(x, y, rx, ry, fill=c)
            L.ellipse(x - rx * 0.2, y - ry * 0.35, rx * 0.55, ry * 0.4, fill="#7a5068", opacity=0.5)
    S.draw(fg_stuff, "fg_stuff", blur=0.4)
    grass_tufts(S, 0, 210, lambda x: 668 + (x / 210.0) ** 1.5 * 64, 16, seed=551, colors=["#2a1c36", "#3e2a44", "#5a3850"], hmin=12, hmax=32, sw=2.0, label="grass_l")
    grass_tufts(S, 1050, 1280, lambda x: 664 + ((1280 - x) / 230.0) ** 1.5 * 68, 16, seed=552, colors=["#2a1c36", "#3e2a44", "#5a3850"], hmin=12, hmax=32, sw=2.0, label="grass_r")

    # birds against the sunset clouds
    birds(S, [(250, 210, 10, 0.5), (292, 190, 8, 0.45), (330, 216, 7, 0.55), (760, 168, 9, 0.5), (802, 186, 7, 0.45),
              (1080, 210, 8, 0.5), (1114, 226, 6, 0.5), (560, 130, 7, 0.5)], color="#1e1838", opacity=0.8)

    # warm glow over the river + sunset bloom
    S.glow(560, 600, 300, 130, "#ffc47e", inner=0.45, power=2.2, opacity=0.34, mode="screen")
    S.glow(470, 460, 520, 280, "#ffb46a", inner=0.4, power=2.2, opacity=0.22, mode="screen")
    return S.finish(out("backdrop_border_citadel"), vignette=0.62, vig_power=1.9, vig_color="#0d0a22", noise=0.26, seed=16)


# ============================================================================
# 7. FROSTSPIRE PASS - snowy pass, frozen pines, teal/violet aurora, snow
# ============================================================================
def aurora_ribbon(S, pts_list, color, width, opacity, blur, seed, label, ray_h=(50, 140), ray_op=0.34, bright=True):
    rnd = random.Random(seed)

    def rays(L):
        for pts in pts_list:
            for k in range(len(pts) - 1):
                x0, y0 = pts[k]
                x1, y1 = pts[k + 1]
                for s in range(8):
                    t = (s + rnd.random()) / 8.0
                    x = lerp(x0, x1, t)
                    y = lerp(y0, y1, t)
                    hh = rnd.uniform(*ray_h)
                    L.line(x, y, x + rnd.uniform(-16, 16), y + hh, color, sw=rnd.uniform(2.2, 6.0), opacity=opacity * ray_op * rnd.uniform(0.35, 1.0))

    S.draw(rays, label + "_rays", blur=blur * 0.55, mode="screen")

    def ribbon(L):
        for pts in pts_list:
            d = catmull_path(pts)
            L.path(d, fill=None, stroke=color, sw=width, opacity=opacity)
            if bright:
                L.path(d, fill=None, stroke=lighten(color, 0.55), sw=width * 0.26, opacity=opacity * 0.9)

    S.draw(ribbon, label, blur=blur, mode="screen")


def snowy_pine(L, x, base_y, h, col, snow_col="#e6f2fc", shade_col="#8fb8da", width_ratio=0.40, tiers=4, lean=0.0):
    mk.pine_tree(L, x, base_y, h, col, width_ratio=width_ratio, tiers=tiers, lean=lean, trunk="#0a1a2c")
    w = h * width_ratio
    top = base_y - h
    for t in range(tiers):
        f0 = t / tiers
        f1 = (t + 1.0) / tiers
        y_top = top + h * f0 * 0.82
        y_bot = top + h * min(1.0, f1 * 0.92 + 0.14)
        half = w * 0.5 * (0.28 + 0.78 * f1)
        cx = x + lean * (f1 * 0.9)
        # snow cap on each bough tier (upper portion)
        y_mid = lerp(y_top, y_bot, 0.42)
        d = (f"M {cx:.1f} {y_top - 1:.1f} L {cx + half * 0.40:.1f} {lerp(y_top, y_bot, 0.52):.1f} L {cx + half * 0.24:.1f} {y_mid + 2:.1f} "
             f"L {cx + half * 0.08:.1f} {y_mid - 3:.1f} L {cx - half * 0.08:.1f} {y_mid + 3:.1f} L {cx - half * 0.3:.1f} {y_mid - 1:.1f} "
             f"L {cx - half * 0.42:.1f} {lerp(y_top, y_bot, 0.5):.1f} Z")
        L.path(d, fill=snow_col, opacity=0.92)
        # blue shadow under snow edge
        L.polyline([(cx - half * 0.34, lerp(y_top, y_bot, 0.52)), (cx - half * 0.12, y_mid + 3), (cx + half * 0.06, y_mid - 1), (cx + half * 0.2, y_mid + 3), (cx + half * 0.34, lerp(y_top, y_bot, 0.48))],
                   stroke=shade_col, sw=max(1.0, h * 0.012), opacity=0.65)


def backdrop_frostspire_pass():
    S = Scene("backdrop_frostspire_pass", W, H)
    S.start([(0.00, "#030714"), (0.20, "#081230"), (0.40, "#0f264c"), (0.58, "#173e62"), (0.72, "#235676"), (1.00, "#0e2240")])
    stars(S, n=300, seed=61, y_max=430, color="#eaf4ff", big_every=9, rmin=0.4, rmax=1.7, glow_color="#a8d8ff", opacity=1.0)
    # milky band of faint stars
    rnd = random.Random(62)
    def star_dust(L):
        for _ in range(240):
            x = rnd.uniform(0, W)
            y = 40 + (x / W) * 180 + rnd.gauss(0, 46)
            L.circle(x, y, rnd.uniform(0.4, 1.1), fill="#cfe4ff", opacity=rnd.uniform(0.15, 0.5))
    S.draw(star_dust, "star_dust", blur=0.5)

    # aurora borealis: violet upper ribbon, green main ribbons, teal lower
    aurora_ribbon(S, [[(60, 150), (240, 86), (450, 118), (640, 62), (850, 100), (1050, 58), (1240, 96)]], "#8f5cff", 30, 0.30, 12, 63, "aur_violet", ray_h=(40, 110), ray_op=0.25)
    aurora_ribbon(S, [[(30, 214), (210, 138), (410, 168), (620, 110), (840, 148), (1030, 104), (1260, 140)]], "#38f0b0", 40, 0.40, 10, 64, "aur_green", ray_h=(60, 160), ray_op=0.36)
    aurora_ribbon(S, [[(340, 250), (520, 206), (700, 232), (880, 196), (1040, 222)]], "#52e8e0", 24, 0.30, 9, 65, "aur_teal", ray_h=(40, 100), ray_op=0.28)
    S.glow(620, 150, 520, 150, "#40e8b0", inner=0.35, power=2.0, opacity=0.34, mode="screen")
    S.glow(820, 100, 360, 110, "#9a6cff", inner=0.3, power=2.0, opacity=0.26, mode="screen")

    # crescent moon (proper transparent crescent polygon — no opaque dark disc over aurora)
    S.glow(1028, 92, 130, 130, "#cfe8ff", inner=0.5, power=2.0, opacity=0.5)
    def moon(L):
        x1, y1, r1 = 1028.0, 92.0, 22.0
        x2, y2, r2 = 1037.0, 85.0, 19.5
        d = math.hypot(x2 - x1, y2 - y1)
        phi = math.atan2(y2 - y1, x2 - x1)
        a1 = math.acos((r1 * r1 + d * d - r2 * r2) / (2.0 * r1 * d))
        p_start = (x1 + r1 * math.cos(phi + a1), y1 + r1 * math.sin(phi + a1))
        p_end = (x1 + r1 * math.cos(phi - a1), y1 + r1 * math.sin(phi - a1))
        pts = []
        n_outer = 48
        for k in range(n_outer + 1):
            ang = (phi + a1) + (math.tau - 2.0 * a1) * (k / n_outer)
            pts.append((x1 + r1 * math.cos(ang), y1 + r1 * math.sin(ang)))
        b_end = math.atan2(p_end[1] - y2, p_end[0] - x2)
        b_start = math.atan2(p_start[1] - y2, p_start[0] - x2)
        delta = (b_start - b_end) % math.tau
        if delta > math.pi:
            delta -= math.tau
        n_inner = 40
        for k in range(1, n_inner):
            ang = b_end + delta * (k / n_inner)
            pts.append((x2 + r2 * math.cos(ang), y2 + r2 * math.sin(ang)))
        L.poly(pts, fill="#f2f8ff")
    S.draw(moon, "moon", blur=0.5)
    S.glow(1028, 92, 70, 70, "#eaf4ff", inner=0.35, power=2.2, opacity=0.55)

    # distant central peak seen through the pass
    gap = jagged_ridge(460, 900, 500, [(0.5, 316, 0.36), (0.28, 408, 0.14), (0.74, 392, 0.15)], seed=66, rough=0.5)
    mountain_layer(S, gap, "#3c6a96", "#5a8cb4", 640, label="gap_peak")
    snow_caps(S, gap, 392, color="#cfe6f8", shade_color="#7aa6ce", seed=67, depth=54, opacity=0.9, label="gap_snow")
    peak_facets(S, gap, "#a8d0f0", "#234a72", [(640, -1, 70, -40), (640, 1, 70, -40)], 500, light_op=0.30, dark_op=0.34, label="gap_f")
    S.glow(640, 480, 260, 120, "#7fc8e8", inner=0.45, power=2.2, opacity=0.35, mode="screen")

    # soft aurora-blue backdrop behind the massifs so their silhouettes separate from the sky
    S.vband(120, 560, [(0.0, (40, 90, 150, 0.0)), (0.55, (46, 104, 166, 0.42)), (1.0, (30, 70, 120, 0.0))])
    # left jagged massif
    left_peaks = [(0.04, 206, 0.10), (0.18, 116, 0.14), (0.34, 178, 0.13), (0.48, 232, 0.11), (0.62, 300, 0.10), (0.78, 372, 0.09), (0.92, 448, 0.08)]
    left = jagged_ridge(-80, 586, 620, left_peaks, seed=68, rough=0.75)
    mountain_layer(S, left, "#4a78a8", "#183660", 760, label="left_massif", haze=None)
    snow_caps(S, left, 246, color="#e8f4ff", shade_color="#8fb8e0", seed=69, depth=46, opacity=0.95, label="left_snow")
    peak_facets(S, left, "#8fc0ea", "#0c1c3c", [(x, -1, 110, -50) for x in (-53, 41, 148, 242)], 620, light_op=0.34, dark_op=0.40, label="left_f")
    def left_shade(L):
        L.poly([(-80, 760), (-80, 470), (120, 440), (290, 470), (440, 520), (540, 570), (586, 620), (586, 760)], fill="#0c2244", opacity=0.42)
    S.draw(left_shade, "left_shade", blur=10)
    # right jagged massif
    right_peaks = [(0.06, 430, 0.07), (0.20, 336, 0.10), (0.36, 246, 0.12), (0.52, 158, 0.13), (0.68, 116, 0.14), (0.84, 176, 0.12), (0.96, 250, 0.10)]
    right = jagged_ridge(694, W + 80, 620, right_peaks, seed=70, rough=0.75)
    mountain_layer(S, right, "#4674a4", "#16325c", 760, label="right_massif")
    snow_caps(S, right, 266, color="#e4f2ff", shade_color="#88b2dc", seed=71, depth=48, opacity=0.95, label="right_snow")
    peak_facets(S, right, "#8fc0ea", "#0c1c3c", [(x, -1, 116, -50) for x in (1000, 1102, 1198)], 620, light_op=0.34, dark_op=0.40, label="right_f")
    def right_shade(L):
        L.poly([(W + 80, 760), (W + 80, 450), (1190, 440), (1040, 470), (900, 510), (780, 560), (714, 610), (694, 760)], fill="#0c2244", opacity=0.42)
    S.draw(right_shade, "right_shade", blur=10)

    # aurora glow tinting the snow haze in the pass
    haze_band(S, 400, 560, "#58e8c8", alpha=0.22, mid=0.55, mode="screen")

    # pass floor: snowfield with winding path
    floor_pts = [(-40, 640), (140, 616), (300, 588), (420, 548), (510, 520), (580, 498), (640, 492), (700, 498),
                 (770, 520), (850, 550), (960, 580), (1100, 604), (1320, 630), (1320, 760), (-40, 760)]
    S.grad(lambda L: L.poly(floor_pts, fill="#ffffff"), [(0.66, "#9cc6e4"), (0.78, "#6e9ec8"), (0.9, "#3f6c9c"), (1.0, "#234a78")], label="pass_floor")
    # bright path / frozen stream winding toward viewer
    def path(L):
        L.path("M 612 500 C 660 520 690 544 650 566 C 600 592 520 606 540 640 C 560 672 660 680 640 740 L 800 740 C 760 690 650 678 630 646 C 610 614 700 596 730 566 C 756 540 700 514 668 500 Z", fill="#ffffff")
    S.grad(path, [(0.68, "#d4ebfa"), (0.82, "#a8d0ee"), (1.0, "#7fb0da")], label="path", blur=1.0, opacity=0.9)
    def path_glint(L):
        rnd2 = random.Random(72)
        for _ in range(24):
            t = rnd2.random()
            y = lerp(520, 716, t)
            x = lerp(640, 700, t) + rnd2.uniform(-40, 40) * (0.4 + t)
            L.ellipse(x, y, rnd2.uniform(10, 38) * (0.5 + t), rnd2.uniform(1.2, 2.6), fill="#eaf6ff", opacity=rnd2.uniform(0.4, 0.8))
    S.draw(path_glint, "path_glint", blur=1.2, mode="screen")
    # snowdrift shadows
    def drifts(L):
        rnd2 = random.Random(73)
        for _ in range(26):
            x = rnd2.uniform(0, W)
            y = rnd2.uniform(600, 716)
            rx = rnd2.uniform(40, 130)
            L.ellipse(x, y, rx, rnd2.uniform(4, 10), fill=rnd2.choice(["#2c5a8c", "#3a6a9c", "#1f4a7c"]), opacity=rnd2.uniform(0.25, 0.45))
    S.draw(drifts, "drifts", blur=3.5)

    # frozen pines on the slopes
    def slope_pines(L):
        rnd2 = random.Random(74)
        # left slope pines
        for (x, y, hh) in [(100, 640, 120), (160, 630, 156), (222, 620, 104), (286, 606, 134), (344, 592, 96), (398, 576, 118),
                           (452, 556, 80), (498, 536, 62), (52, 654, 96)]:
            snowy_pine(L, x + rnd2.uniform(-6, 6), y, hh, "#0e2a40", snow_col="#dceefc", shade_col="#7aa8d0", tiers=4)
        # right slope pines
        for (x, y, hh) in [(900, 572, 86), (952, 588, 116), (1010, 602, 144), (1076, 614, 108), (1146, 624, 152), (1214, 634, 122), (1268, 642, 92),
                           (846, 556, 66), (790, 534, 54)]:
            snowy_pine(L, x + rnd2.uniform(-6, 6), y, hh, "#0e2a40", snow_col="#dceefc", shade_col="#7aa8d0", tiers=4)
    S.draw(slope_pines, "slope_pines")

    # foreground snow banks & big snowy pines framing bottom corners
    def fg_l(L):
        L.path("M -20 740 L -20 636 C 40 632 110 646 170 676 C 214 698 250 722 272 740 Z", fill="#ffffff")
    S.grad(fg_l, [(0.86, "#cfe6f8"), (0.93, "#8fb8dc"), (1.0, "#4a7aa8")], label="fg_l")
    def fg_r(L):
        L.path("M 1300 740 L 1300 640 C 1236 642 1168 660 1112 690 C 1078 708 1054 724 1038 740 Z", fill="#ffffff")
    S.grad(fg_r, [(0.86, "#cbe4f8"), (0.93, "#8ab4d8"), (1.0, "#4676a4")], label="fg_r")
    # aurora-tinted snow highlights
    def fg_tint(L):
        L.ellipse(120, 660, 150, 22, fill="#5ae8c8", opacity=0.25)
        L.ellipse(1180, 666, 150, 22, fill="#8a7cff", opacity=0.22)
    S.draw(fg_tint, "fg_tint", blur=10, mode="screen")
    def fg_pines(L):
        for (x, y, hh, lean) in [(52, 686, 300, 0.02), (140, 704, 210, -0.02), (1236, 688, 310, -0.02), (1150, 706, 200, 0.03), (18, 700, 220, 0.0)]:
            snowy_pine(L, x, y, hh, "#0a2036", snow_col="#e2f0fc", shade_col="#7aa6d0", tiers=5, lean=hh * lean)
    S.draw(fg_pines, "fg_pines")
    # snow foreground particles & big flakes
    snow_streaks(S, 230, seed=75, colors=("#ffffff", "#dceeff", "#c8e4ff"), rmin=0.8, rmax=3.0, op_min=0.25, op_max=0.85, label="snow_far")
    def flakes(L):
        rnd2 = random.Random(76)
        for _ in range(16):
            x = rnd2.uniform(30, W - 30)
            y = rnd2.uniform(60, 680)
            snow_flake(L, x, y, rnd2.uniform(6, 13), color="#eaf6ff", opacity=rnd2.uniform(0.25, 0.5), sw=1.4, rot=rnd2.uniform(0, 1.0))
    S.draw(flakes, "flakes", blur=0.4, mode="screen")
    snow_streaks(S, 90, seed=77, colors=("#ffffff", "#e4f2ff"), rmin=1.6, rmax=4.6, op_min=0.35, op_max=0.9, label="snow_near", )

    S.glow(560, 560, 460, 180, "#58d8e0", inner=0.3, power=2.2, opacity=0.22, mode="screen")
    S.glow(640, 430, 300, 150, "#8fd8f8", inner=0.4, power=2.2, opacity=0.25, mode="screen")
    return S.finish(out("backdrop_frostspire_pass"), vignette=0.62, vig_power=1.9, vig_color="#020814", noise=0.26, seed=17)


# ============================================================================
# 8. GLACIER KEEP - ice fortress carved into a glacier, frozen lake reflection
# ============================================================================
def backdrop_glacier_keep():
    S = Scene("backdrop_glacier_keep", W, H)
    S.start([(0.00, "#0c2442"), (0.20, "#1c4e78"), (0.40, "#3f82ac"), (0.56, "#7cbad8"),
             (0.66, "#b8e0ee"), (0.72, "#dff0f2"), (1.00, "#3f739c")])
    # pale polar sun low right
    sun_x, sun_y = 962, 168
    S.glow(sun_x, sun_y, 620, 380, "#eaf8ff", inner=0.8, power=1.7, opacity=0.55)
    S.glow(sun_x, sun_y, 180, 180, "#ffffff", inner=1.0, power=2.2, opacity=0.9)
    rays(S, sun_x, sun_y, [120, 142, 166, 12, 36, 62, 88], 1000, 2.2, "#f4fcff", opacity=0.065, blur=14)
    draw_sun_disc(S, sun_x, sun_y, 28, "#ffffff", "#f0faff", 170, 160, halo=False)

    cloud_bank(S, 260, 130, 520, 56, "#9cc0dc", "#e8f4f8", "#ffffff", seed=801, n=10, opacity=0.85, blur_body=4, blur_light=5)
    cloud_bank(S, 760, 96, 420, 44, "#a8c8e0", "#f0f8fa", "#ffffff", seed=802, n=9, opacity=0.8, blur_body=4, blur_light=5)
    cloud_bank(S, 1160, 260, 360, 46, "#b8d4e6", "#f2f8fa", "#ffffff", seed=803, n=9, opacity=0.78, blur_body=5, blur_light=6)
    cloud_bank(S, 150, 290, 400, 42, "#c0d8e8", "#f4f8f8", "#ffffff", seed=804, n=9, opacity=0.72, blur_body=5, blur_light=6)

    # far snowy mountains across the horizon
    far_peaks = [(0.04, 352, 0.10), (0.16, 318, 0.12), (0.30, 356, 0.09), (0.44, 336, 0.10), (0.60, 350, 0.09),
                 (0.74, 312, 0.11), (0.88, 328, 0.10), (0.98, 300, 0.10)]
    far = jagged_ridge(-20, W + 20, 440, far_peaks, seed=811, rough=0.35)
    mountain_layer(S, far, "#8fb4d0", "#cfe4ee", 620, label="far")
    snow_caps(S, far, 366, color="#f6fbff", shade_color="#a4c2da", seed=812, depth=48, opacity=0.95, label="far_snow")
    peak_facets(S, far, "#ffffff", "#5f8cb2", [(x * W, side, 60, -22) for (x, side) in [(0.13, -1), (0.275, -1), (0.58, -1), (0.72, -1), (0.86, -1)]], 440, light_op=0.32, dark_op=0.26, label="far_f")
    haze_band(S, 400, 520, "#e8f4fa", alpha=0.62, mid=0.55)

    # ---------------- glacier wall with ice fortress --------------------------
    glacier = [(-40, 760), (-40, 420), (60, 404), (160, 416), (260, 398), (350, 408), (430, 388), (500, 398),
               (560, 420), (640, 440), (720, 430), (800, 438), (880, 422), (960, 434), (1060, 412), (1160, 424),
               (1240, 404), (1320, 414), (1320, 760)]
    S.grad(lambda L: L.poly(glacier, fill="#ffffff"), [(0.5, "#cfeaf6"), (0.62, "#9ccbe6"), (0.72, "#6aa6d0"), (0.84, "#3f7cae"), (1.0, "#234e7c")], label="glacier")
    # glacier facets & crevasses
    def glacier_detail(L):
        rnd2 = random.Random(821)
        # big pale ice planes
        for pts, op in [([(60, 404), (160, 416), (210, 470), (120, 540), (40, 500)], 0.5),
                        ([(260, 398), (350, 408), (400, 470), (330, 560), (230, 520)], 0.45),
                        ([(960, 434), (1060, 412), (1130, 470), (1080, 560), (990, 520)], 0.42),
                        ([(1160, 424), (1240, 404), (1320, 414), (1320, 560), (1200, 520)], 0.45)]:
            L.poly(pts, fill="#e8f6fc", opacity=op)
        # blue shadowed gullies
        for pts, op in [([(160, 416), (260, 398), (230, 480), (180, 540), (120, 520)], 0.4),
                        ([(800, 438), (880, 422), (900, 500), (840, 560), (790, 520)], 0.38),
                        ([(430, 388), (500, 398), (490, 470), (440, 520), (400, 470)], 0.38)]:
            L.poly(pts, fill="#3f78a8", opacity=op)
        # vertical crevasse lines
        for (x, y0, y1, sw, col, op) in [(110, 430, 560, 3.0, "#2c6294", 0.5), (150, 424, 600, 2.4, "#eaf6fc", 0.55), (290, 412, 580, 3.2, "#2c6294", 0.5),
                                         (322, 418, 540, 2.2, "#f0f8fc", 0.5), (372, 420, 610, 3.0, "#2c6294", 0.48), (450, 436, 580, 2.4, "#eaf6fc", 0.45),
                                         (1010, 430, 580, 3.0, "#2c6294", 0.5), (1120, 430, 600, 2.6, "#f0f8fc", 0.5), (1190, 426, 590, 3.2, "#2c6294", 0.5), (1260, 430, 620, 2.6, "#f0f8fc", 0.45)]:
            L.path(f"M {x} {y0} Q {x + rnd2.uniform(-14, 14):.1f} {(y0 + y1) / 2:.1f} {x + rnd2.uniform(-20, 20):.1f} {y1}", fill=None, stroke=col, sw=sw, opacity=op)
    S.draw(glacier_detail, "glacier_detail", blur=1.0)

    # crystal spires flanking the keep (drawn behind the main fortress walls)
    def back_spires(L):
        for (x, by, w, hh, lean) in [(462, 470, 34, 150, -10), (506, 452, 44, 200, 8), (544, 470, 28, 110, -4),
                                      (796, 474, 30, 120, 6), (832, 462, 42, 184, -8), (872, 476, 28, 104, 10),
                                      (398, 486, 26, 86, -6), (918, 490, 26, 80, 8), (1100, 464, 36, 150, 6), (1144, 476, 28, 100, -6),
                                      (1044, 482, 24, 76, -4), (214, 470, 30, 116, -8), (256, 484, 24, 78, 6), (164, 488, 22, 66, -4)]:
            crystal_spire(L, x, by + hh, w * 1.15, hh, "#9ccbea", "#eaf8ff", "#5a94c4", rim="#ffffff", lean=lean)
    S.draw(back_spires, "back_spires")
    S.glow(640, 380, 360, 200, "#9fe4ff", inner=0.35, power=2.2, opacity=0.32, mode="screen")

    # the Glacier Keep
    gk_cx, gk_by, gk_s = 668, 556, 1.1
    gk_col, gk_light, gk_dark, gk_rim = "#7fb6dc", "#d8f2fc", "#3a72a2", "#f4fcff"

    def draw_keep(L):
        castle(L, gk_cx, gk_by, gk_s, gk_col, light_color=gk_light, dark_color=gk_dark, rim=gk_rim, rim_side="left",
               roof_color="#5c98c8", win_color="#a8f4ff", win_alpha=0.95, flag_color="#2f6aa0", flag_light="#bfe6ff", flag_dir=1,
               layout=[
                   {"t": "wall", "x0": -162, "x1": -104, "h": 54, "dy": 10, "rim": gk_rim},
                   {"t": "wall", "x0": -104, "x1": -34, "h": 78, "dy": 0, "rim": gk_rim},
                   {"t": "wall", "x0": -34, "x1": 34, "h": 96, "dy": -4, "gate": [0, 28, 50], "rim": gk_rim},
                   {"t": "wall", "x0": 34, "x1": 104, "h": 76, "dy": 0, "rim": gk_rim},
                   {"t": "wall", "x0": 104, "x1": 162, "h": 52, "dy": 10, "rim": gk_rim},
                   {"t": "tower", "x": -166, "w": 32, "h": 88, "roof": "spire", "roof_h": 46, "windows": 2, "rim": gk_rim, "flag": 12, "flag_color": "#2f6aa0"},
                   {"t": "tower", "x": -122, "w": 42, "h": 132, "roof": "spire", "roof_h": 68, "windows": 3, "rim": gk_rim, "flag": 14, "flag_color": "#2f6aa0"},
                   {"t": "tower", "x": -74, "w": 30, "h": 100, "roof": "spire", "roof_h": 50, "windows": 3, "rim": gk_rim},
                   {"t": "tower", "x": -32, "w": 38, "h": 148, "roof": "spire", "roof_h": 74, "windows": 4, "rim": gk_rim, "flag": 16, "flag_color": "#2f6aa0"},
                   {"t": "tower", "x": 0, "w": 62, "h": 196, "roof": "spire", "roof_h": 98, "windows": 5, "win_color": "#c8f8ff", "rim": gk_rim, "flag": 26, "flag_color": "#3a80b8", "flag_light": "#d8f4ff", "banner": {"w": 22, "h": 48, "color": "#2c5f94", "trim_color": "#d8f2fc", "emblem": "diamond", "emblem_color": "#c8f4ff"}},
                   {"t": "tower", "x": 34, "w": 36, "h": 136, "roof": "spire", "roof_h": 66, "windows": 3, "rim": gk_rim},
                   {"t": "tower", "x": 78, "w": 30, "h": 104, "roof": "spire", "roof_h": 52, "windows": 3, "rim": gk_rim},
                   {"t": "tower", "x": 126, "w": 42, "h": 126, "roof": "spire", "roof_h": 66, "windows": 3, "rim": gk_rim, "flag": 14, "flag_color": "#2f6aa0"},
                   {"t": "tower", "x": 168, "w": 30, "h": 84, "roof": "spire", "roof_h": 44, "windows": 2, "rim": gk_rim},
                   {"t": "banner", "x": -96, "y": -70, "w": 16, "h": 38, "color": "#2c5f94", "trim_color": "#d8f2fc", "emblem": "diamond", "emblem_color": "#c8f4ff"},
                   {"t": "banner", "x": 100, "y": -72, "w": 16, "h": 38, "color": "#2c5f94", "trim_color": "#d8f2fc", "emblem": "diamond", "emblem_color": "#c8f4ff"},
               ])
    S.draw(draw_keep, "glacier_keep")

    # glowing ice gate arch over the dark gate
    def gate_glow(L):
        gx, gy = gk_cx, gk_by
        L.path(f"M {gx - 20:.1f} {gy - 2:.1f} L {gx - 20:.1f} {gy - 34:.1f} Q {gx:.1f} {gy - 66:.1f} {gx + 20:.1f} {gy - 34:.1f} L {gx + 20:.1f} {gy - 2:.1f}", fill=None, stroke="#b8f8ff", sw=3.2, opacity=0.9)
        L.path(f"M {gx - 12:.1f} {gy - 2:.1f} L {gx - 12:.1f} {gy - 32:.1f} Q {gx:.1f} {gy - 52:.1f} {gx + 12:.1f} {gy - 32:.1f} L {gx + 12:.1f} {gy - 2:.1f}", fill="#a8f4ff", opacity=0.55)
    S.draw(gate_glow, "gate_glow", blur=2.0, mode="screen")
    S.glow(gk_cx, gk_by - 24, 70, 44, "#a8f4ff", inner=0.6, power=2.0, opacity=0.65)
    # ice ramp/stair leading from gate to lake
    def ice_ramp(L):
        L.poly([(gk_cx - 30, gk_by - 4), (gk_cx + 30, gk_by - 4), (gk_cx + 66, 576), (gk_cx - 58, 576)], fill="#b8e2f4")
        L.poly([(gk_cx - 30, gk_by - 4), (gk_cx - 4, gk_by - 4), (gk_cx - 8, 576), (gk_cx - 58, 576)], fill="#e8f8ff", opacity=0.6)
        for k in range(4):
            yy = gk_by + 6 + k * 8
            L.line(gk_cx - 36 - k * 6, yy, gk_cx + 34 + k * 6, yy, "#5c98c8", sw=1.4, opacity=0.55)
    S.draw(ice_ramp, "ice_ramp", blur=0.5)

    # front ice crystals at glacier foot
    def foot_spires(L):
        for (x, by, w, hh, lean) in [(360, 582, 28, 96, -6), (330, 590, 20, 62, 8), (944, 584, 30, 106, 8), (980, 592, 22, 70, -8),
                                      (1016, 588, 24, 84, 6), (300, 600, 18, 52, -4), (1264, 590, 30, 92, -8), (58, 592, 34, 110, 8), (112, 588, 24, 76, -6)]:
            crystal_spire(L, x, by, w * 1.15, hh, "#a4d2ee", "#f0fbff", "#629cce", rim="#ffffff", lean=lean)
    S.draw(foot_spires, "foot_spires")
    S.glow(640, 590, 420, 40, "#d8f4ff", inner=0.5, power=2.2, opacity=0.4, mode="screen")

    # ---------------- frozen lake foreground (y 572..720) --------------------
    lake_y = 574
    def lake(L):
        L.rect(-10, lake_y, W + 20, H - lake_y + 10, fill="#ffffff")
    S.grad(lake, [(0.79, "#cfeaf6"), (0.84, "#9fcbe4"), (0.92, "#6aa2c8"), (1.0, "#3f76a4")], label="lake")
    # soft horizon glow at lake edge
    S.vband(lake_y - 10, lake_y + 22, [(0.0, (255, 255, 255, 0.0)), (0.5, (235, 248, 255, 0.65)), (1.0, (235, 248, 255, 0.0))], opacity=0.7)

    # mirrored keep reflection: dark-blue ghost shapes flipped below lake edge
    def reflection(L):
        cx, ly, s = gk_cx, lake_y + 2, gk_s
        col = "#3a74a4"
        # wall band
        L.rect(cx - 150 * s, ly, 300 * s, 26, fill=col, opacity=0.45)
        # towers as downward tapering blurred columns
        for (tx, tw, th) in [(-166, 32, 88), (-122, 42, 132), (-74, 30, 100), (-32, 38, 148), (0, 62, 196), (34, 36, 136), (78, 30, 104), (126, 42, 126), (168, 30, 84)]:
            x = cx + tx * s
            w = tw * s
            h = th * s * 0.46
            L.poly([(x - w * 0.5, ly), (x + w * 0.5, ly), (x + w * 0.34, ly + h), (x, ly + h * 1.16), (x - w * 0.34, ly + h)], fill=col, opacity=0.48)
        # pale spire reflections
        L.poly([(cx - 14, ly), (cx + 14, ly), (cx, ly + 156)], fill="#eaf8ff", opacity=0.55)
        L.poly([(cx - 22, ly), (cx - 10, ly), (cx - 34, ly + 80), (cx - 52, ly + 100)], fill="#eaf8ff", opacity=0.38)
        L.poly([(cx + 10, ly), (cx + 22, ly), (cx + 54, ly + 86), (cx + 34, ly + 96)], fill="#eaf8ff", opacity=0.34)
    S.draw(reflection, "reflection", blur=8.0)
    # horizontal shimmer bands cutting across the reflection
    reflection_streaks(S, S.d, 470, 880, lake_y + 4, lake_y + 120, "#d8f2fc", count=42, seed=831, opacity=0.5, max_len=110, thickness=2.4, blur=2.2, mode="screen", label="refl_light")
    reflection_streaks(S, S.d, 460, 900, lake_y + 10, lake_y + 130, "#2f6698", count=34, seed=832, opacity=0.4, max_len=130, thickness=2.6, blur=2.4, mode="over", label="refl_dark")
    # pale sun sheen on right side of lake
    S.glow(900, 610, 240, 34, "#f0faff", inner=0.5, power=2.2, opacity=0.45, mode="screen")
    reflection_streaks(S, S.d, 760, 1080, 588, 640, "#ffffff", count=20, seed=833, opacity=0.5, max_len=100, thickness=2.0, blur=2.0, mode="screen", label="sun_sheen")

    # ice cracks in foreground lake
    def cracks(L):
        rnd2 = random.Random(841)
        for (pts, sw, op, col) in [
            ([(120, 664), (190, 650), (250, 662), (320, 646), (382, 660)], 2.4, 0.7, "#eaf8ff"),
            ([(250, 662), (272, 682), (300, 700)], 1.8, 0.55, "#eaf8ff"),
            ([(760, 680), (830, 668), (900, 684), (980, 664), (1050, 676)], 2.4, 0.7, "#eaf8ff"),
            ([(900, 684), (928, 706), (920, 720)], 1.8, 0.55, "#eaf8ff"),
            ([(420, 706), (500, 694), (570, 708), (640, 696)], 2.2, 0.6, "#eaf8ff"),
            ([(570, 708), (596, 720)], 1.6, 0.5, "#eaf8ff")]:
            L.polyline(pts, stroke="#2c5e90", sw=sw * 1.9, opacity=op * 0.45)
            L.polyline(pts, stroke=col, sw=sw * 0.7, opacity=op)
    S.draw(cracks, "cracks", blur=0.4)

    # floating ice floes & foreground crystal clusters
    def floes(L):
        rnd2 = random.Random(842)
        for (x, y, sx, sy, tilt) in [(260, 626, 46, 11, -4), (430, 644, 34, 8, 3), (1000, 620, 52, 12, 4), (1100, 646, 36, 9, -3), (720, 612, 30, 7, 2)]:
            L.ellipse(x, y, sx, sy, fill="#7fb4d8", opacity=0.85)
            L.ellipse(x, y - sy * 0.5, sx * 0.94, sy * 0.62, fill="#e0f4fc")
            L.poly([(x - sx * 0.94, y - sy * 0.2), (x - sx * 0.5, y - sy * 1.9), (x - sx * 0.12, y - sy * 1.0), (x + sx * 0.2, y - sy * 2.2), (x + sx * 0.56, y - sy * 0.9), (x + sx * 0.94, y - sy * 0.2)], fill="#cfeaf8")
            L.poly([(x - sx * 0.12, y - sy * 1.0), (x + sx * 0.2, y - sy * 2.2), (x + sx * 0.56, y - sy * 0.9), (x + sx * 0.1, y - sy * 0.7)], fill="#9ccae4", opacity=0.75)
    S.draw(floes, "floes", blur=0.4)

    # foreground snow/ice banks bottom corners with crystal clusters
    def fg_l(L):
        L.path("M -20 740 L -20 650 C 40 644 110 654 170 680 C 216 700 250 720 270 740 Z", fill="#ffffff")
    S.grad(fg_l, [(0.88, "#e4f4fc"), (0.94, "#a4cee6"), (1.0, "#5a8eb8")], label="fg_l")
    def fg_r(L):
        L.path("M 1300 740 L 1300 652 C 1234 650 1160 664 1100 690 C 1070 704 1046 722 1030 740 Z", fill="#ffffff")
    S.grad(fg_r, [(0.88, "#e0f2fc"), (0.94, "#a0cae4"), (1.0, "#568ab4")], label="fg_r")
    def fg_crystals(L):
        for (x, by, w, hh, lean) in [(64, 712, 46, 170, -10), (118, 722, 34, 110, 10), (24, 724, 30, 96, -6),
                                      (1236, 714, 44, 160, 10), (1186, 726, 32, 100, -8), (1272, 724, 28, 86, 6)]:
            crystal_spire(L, x, by, w, hh, "#8fc4e6", "#ecf9ff", "#3f7aac", rim="#ffffff", lean=lean)
    S.draw(fg_crystals, "fg_crystals")
    # snow highlights on foreground banks
    def fg_snow(L):
        L.polyline([(-10, 652), (40, 646), (110, 656), (170, 682), (216, 702), (250, 726)], stroke="#ffffff", sw=3.4, opacity=0.8)
        L.polyline([(1300, 654), (1234, 652), (1160, 666), (1100, 692), (1070, 706), (1046, 726)], stroke="#ffffff", sw=3.4, opacity=0.8)
        rnd2 = random.Random(851)
        for _ in range(22):
            x = rnd2.uniform(0, W)
            y = rnd2.uniform(654, 712)
            L.ellipse(x, y, rnd2.uniform(20, 60), rnd2.uniform(3, 6), fill="#ffffff", opacity=rnd2.uniform(0.25, 0.5))
    S.draw(fg_snow, "fg_snow", blur=1.6)

    # drifting ice crystals / sparkles
    particles(S, 120, seed=861, x0=0, x1=W, y0=170, y1=690, colors=["#ffffff", "#d4f0ff", "#a8e4ff"], rmin=0.7, rmax=2.6, op_min=0.2, op_max=0.7, label="crystals", glow_color="#c8f0ff", glow_scale=2.6, glow_op=0.2)
    def big_flakes(L):
        rnd2 = random.Random(862)
        for _ in range(11):
            x = rnd2.uniform(40, W - 40)
            y = rnd2.uniform(80, 640)
            snow_flake(L, x, y, rnd2.uniform(5, 10), color="#f0fbff", opacity=rnd2.uniform(0.2, 0.42), sw=1.3, rot=rnd2.uniform(0, 1.0))
    S.draw(big_flakes, "big_flakes", blur=0.4, mode="screen")
    birds(S, [(360, 196, 8, 0.5), (396, 178, 6, 0.45), (430, 202, 5, 0.55)], color="#3a5a78", opacity=0.6)

    S.glow(660, 420, 420, 240, "#bfeaff", inner=0.35, power=2.2, opacity=0.24, mode="screen")
    return S.finish(out("backdrop_glacier_keep"), vignette=0.5, vig_power=2.0, vig_color="#081c30", noise=0.25, seed=18)


# ============================================================================
# 9. DUSK MARSH - twilight marshland, reeds, black water, willows, wisps, ruin
# ============================================================================
def willow_tree(L, x, base_y, height, color, seed=1, lean=0.0, strands=30, opacity=None, sw_scale=1.0):
    """Twisted weeping willow silhouette (trunk, arching limbs, drooping curtain strands)."""
    rnd = random.Random(seed)
    w0 = height * 0.082
    top_x = x + lean
    top_y = base_y - height * 0.52
    mid_y = (base_y + top_y) * 0.5
    mid_x = (x + top_x) * 0.5 + lean * 0.18
    # gnarled trunk
    trunk = (f"M {x - w0 * 1.05:.1f} {base_y:.1f} Q {mid_x - w0 * 1.1:.1f} {mid_y + height * 0.08:.1f} {top_x - w0 * 0.42:.1f} {top_y:.1f} "
             f"L {top_x + w0 * 0.42:.1f} {top_y:.1f} Q {mid_x + w0 * 1.0:.1f} {mid_y + height * 0.08:.1f} {x + w0 * 1.3:.1f} {base_y:.1f} Z")
    L.path(trunk, fill=color, opacity=opacity)
    # roots flare
    L.poly([(x - w0 * 2.6, base_y + 4), (x - w0 * 0.95, base_y - height * 0.07), (x + w0 * 0.95, base_y - height * 0.07), (x + w0 * 2.8, base_y + 4)], fill=color, opacity=opacity)
    # arching main limbs
    limbs = []
    for k in range(6):
        side = -1 if k % 2 == 0 else 1
        u = (k // 2 + 1) / 3.0
        sx = top_x + side * w0 * 0.25
        sy = top_y + height * 0.035 * k
        ex = top_x + side * height * (0.14 + 0.30 * u) + rnd.uniform(-12, 12)
        ey = top_y - height * (0.10 + 0.13 * rnd.random()) + u * height * 0.12
        cx = (sx + ex) * 0.5 + side * height * 0.05
        cy = sy - height * (0.15 + 0.06 * rnd.random())
        L.path(f"M {sx:.1f} {sy:.1f} Q {cx:.1f} {cy:.1f} {ex:.1f} {ey:.1f}", fill=None, stroke=color, sw=max(3.2, w0 * (0.62 - u * 0.26)) * sw_scale, opacity=opacity)
        limbs.append((sx, sy, cx, cy, ex, ey))
        if u < 0.9:
            ex2 = ex + side * height * 0.10
            ey2 = ey + height * 0.02
            cx2 = ex + side * height * 0.08
            cy2 = ey - height * 0.04
            L.path(f"M {ex:.1f} {ey:.1f} Q {cx2:.1f} {cy2:.1f} {ex2:.1f} {ey2:.1f}", fill=None, stroke=color, sw=max(1.8, w0 * 0.24) * sw_scale, opacity=opacity)
            limbs.append((ex, ey, cx2, cy2, ex2, ey2))
    # drooping curtain of slender strands
    for i in range(strands):
        l = rnd.choice(limbs)
        t = rnd.uniform(0.25, 1.05)
        t = min(1.0, t)
        bx = (1 - t) ** 2 * l[0] + 2 * (1 - t) * t * l[2] + t * t * l[4]
        by = (1 - t) ** 2 * l[1] + 2 * (1 - t) * t * l[3] + t * t * l[5]
        ln = height * rnd.uniform(0.24, 0.48) * (0.75 + 0.4 * t)
        sway = rnd.uniform(-11, 11)
        d = f"M {bx:.1f} {by:.1f} Q {bx + sway:.1f} {by + ln * 0.5:.1f} {bx + sway + rnd.uniform(-7, 7):.1f} {by + ln:.1f}"
        L.path(d, fill=None, stroke=color, sw=rnd.uniform(1.2, 2.4) * sw_scale, opacity=(opacity if opacity is not None else 1.0) * rnd.uniform(0.65, 0.95))


def cattails(L, x0, x1, base_fn, count, seed, colors, hmin=24, hmax=64, sw=2.4, heads=True, opacity=None):
    """Marsh reeds: thin arching blades with occasional cattail heads."""
    rnd = random.Random(seed)
    for _ in range(count):
        x = rnd.uniform(x0, x1)
        by = base_fn(x)
        n = rnd.randint(2, 4)
        for _b in range(n):
            bx = x + rnd.uniform(-7, 7)
            hh = rnd.uniform(hmin, hmax)
            bend = rnd.uniform(-0.28, 0.28) * hh
            col = rnd.choice(colors)
            d = (f"M {bx - sw * 0.45:.1f} {by:.1f} Q {bx + bend * 0.25:.1f} {by - hh * 0.6:.1f} {bx + bend:.1f} {by - hh:.1f} "
                 f"Q {bx + bend * 0.25 + sw * 0.55:.1f} {by - hh * 0.55:.1f} {bx + sw * 0.45:.1f} {by:.1f} Z")
            L.path(d, fill=col, opacity=opacity)
            if heads and rnd.random() < 0.34:
                hx, hy = bx + bend * 0.92, by - hh * 0.93
                L.ellipse(hx, hy, sw * 1.15, sw * 3.3, fill="#2a2018" if col.startswith("#0") or col.startswith("#1") else "#4a3222", opacity=opacity)
                L.line(hx, hy - sw * 4.2, hx + rnd.uniform(-2, 2), hy - sw * 5.6, col, sw=sw * 0.5, opacity=opacity)


def backdrop_dusk_marsh():
    S = Scene("backdrop_dusk_marsh", W, H)
    S.start([(0.00, "#0b0822"), (0.16, "#191140"), (0.34, "#33205e"), (0.48, "#54367c"),
             (0.58, "#3a4a82"), (0.65, "#2c6a7e"), (0.70, "#3f8f88"), (0.76, "#1d4058"), (0.84, "#0a1a2a"), (1.00, "#050b14")])
    stars(S, n=190, seed=901, y_max=290, color="#e8ecff", big_every=11, glow_color="#bfd0ff", opacity=0.9)
    moon_x, moon_y = 958, 126
    S.glow(moon_x, moon_y, 560, 360, "#6a7ce0", inner=0.75, power=1.6, opacity=0.55)
    S.glow(moon_x, moon_y, 240, 200, "#c8d4ff", inner=0.95, power=1.9, opacity=0.8)
    rays(S, moon_x, moon_y, [-170, -150, -128, -104, -80, -56, -32, -10, 16], 950, 2.2, "#b8c8ff", opacity=0.07, blur=14)

    # deep violet/teal dusk clouds
    cloud_bank(S, 250, 118, 560, 56, "#130e34", "#2c2660", "#8a84d8", seed=902, n=11, opacity=0.88, blur_body=7, blur_light=8)
    cloud_bank(S, 760, 86, 520, 48, "#120d30", "#2a2458", "#9a94e0", seed=903, n=10, opacity=0.82, blur_body=7, blur_light=8)
    cloud_bank(S, 1100, 222, 480, 52, "#1e1848", "#443a82", "#d4ccff", seed=904, n=10, opacity=0.86, blur_body=6, blur_light=7)
    cloud_bank(S, 260, 250, 500, 48, "#201a4c", "#44387e", "#a69ce4", seed=905, n=10, opacity=0.82, blur_body=6, blur_light=7)
    cloud_bank(S, 620, 336, 460, 38, "#1c2c54", "#3e5a78", "#a8d4d8", seed=906, n=9, opacity=0.72, blur_body=6, blur_light=7)

    # moon disc with subtle crater shading
    draw_sun_disc(S, moon_x, moon_y, 34, "#f2f4ff", "#c0d0ff", 240, 200, halo=False)
    def moon_detail(L):
        L.circle(moon_x - 10, moon_y - 8, 8, fill="#c8d0ee", opacity=0.55)
        L.circle(moon_x + 12, moon_y + 6, 6, fill="#c8d0ee", opacity=0.45)
        L.circle(moon_x - 2, moon_y + 14, 4, fill="#c8d0ee", opacity=0.4)
        L.circle(moon_x + 8, moon_y - 14, 3.2, fill="#c8d0ee", opacity=0.38)
    S.draw(moon_detail, "moon_detail", blur=1.2)
    # thin wisps crossing the moon
    cloud_bank(S, 952, 142, 260, 24, "#241e54", "#5e58a0", "#e4e0ff", seed=907, n=6, opacity=0.6, blur_body=4, blur_light=5)

    # faint aurora-like teal veil above the horizon
    S.glow(420, 380, 520, 80, "#3f9a9a", inner=0.4, power=2.0, opacity=0.30, mode="screen")

    # far hazy hills
    far_peaks = [(0.05, 386, 0.12), (0.20, 372, 0.10), (0.36, 392, 0.10), (0.52, 380, 0.11), (0.68, 396, 0.09),
                 (0.83, 374, 0.11), (0.96, 388, 0.10)]
    far = jagged_ridge(-20, W + 20, 442, far_peaks, seed=911, rough=0.7)
    mountain_layer(S, far, "#2c2a5c", "#3e5570", 560, label="far_hills")
    peak_facets(S, far, "#6a7ac0", "#161234", [(x * W, -1, 80, -26) for x in (180, 440, 860, 1210)], 442, light_op=0.28, dark_op=0.32, label="far_f")
    haze_band(S, 390, 500, "#7a8ad0", alpha=0.42, mid=0.55, mode="screen")

    # mid marsh tree line silhouettes (small willows & dead trees)
    mid_ridge = mk.ridge_points(-20, W + 20, 446, 7, seed=912, octaves=3, n=70, roughness=0.5)
    mountain_layer(S, mid_ridge, "#161a3c", "#101a30", 520, label="mid_ridge")
    def distant_trees(L):
        rnd2 = random.Random(913)
        for x in [40, 96, 150, 236, 300, 352, 420, 470, 530, 580, 650, 720, 760, 1010, 1058, 1120, 1180, 1230]:
            if 800 < x < 990:
                continue
            hh = rnd2.uniform(26, 58)
            by = ridge_y(mid_ridge, x) + 3
            if x in (150, 352, 580, 720, 1058, 1180):
                dead_tree(L, x, by, hh, "#0d1530", seed=x, lean=rnd2.uniform(-8, 8), branches=5, width=hh * 0.09)
            else:
                mk.pine_tree(L, x, by, hh, "#0e1834", width_ratio=0.5, tiers=3)
    S.draw(distant_trees, "distant_trees", blur=0.4)

    # ruined watchtower on a low rise (right-center) around x=868
    rise_pts = [(-20, 520), (300, 500), (560, 482), (720, 470), (800, 452), (880, 442), (960, 452), (1060, 466), (1180, 480), (1300, 486), (1300, 560), (-20, 560)]
    mountain_layer(S, rise_pts, "#141a3a", "#0c1628", 640, label="rise")

    def ruin(L):
        col, col_l, col_d = "#0f1430", "#232c5a", "#080b1c"
        rimc = "#9ab8f0"
        bx, by = 868, 446
        # broken curtain wall to the left
        L.poly([(776, by), (776, by - 44), (792, by - 44), (792, by - 38), (806, by - 38), (806, by - 50), (814, by - 44), (826, by - 30), (826, by - 12), (838, by - 8), (838, by)], fill=col)
        L.poly([(814, by - 44), (826, by - 30), (826, by - 12), (838, by - 8), (838, by), (820, by), (816, by - 28)], fill=col_l, opacity=0.55)
        # tower body with crumbled right parapet (high intact left, stepped collapse on right)
        L.poly([(840, by), (846, by - 144), (862, by - 144), (866, by - 134),
                (874, by - 132), (878, by - 122), (886, by - 118), (892, by)], fill=col)
        # lit right face
        L.poly([(880, by - 121), (886, by - 118), (892, by), (884, by)], fill=col_l, opacity=0.8)
        # remaining merlons seated solidly on the intact left parapet
        for mx in (844, 855):
            L.rect(mx, by - 152, 7, 10, fill=col)
        # exposed broken roof timber extending across the crumbled breach
        L.line(864, by - 134, 888, by - 116, col_d, sw=3.6)
        # stone courses & cracks
        for k in range(6):
            yy = by - 20 - k * 19
            L.line(846 + k * 0.6, yy, 888 - k * 0.6, yy, col_l, sw=1.4, opacity=0.4)
        L.path("M 862 396 L 868 412 L 858 424 L 866 442 L 860 458", fill=None, stroke=col_d, sw=2.6, opacity=0.75)
        L.path("M 856 306 C 858 320 852 332 858 346", fill=None, stroke=col_d, sw=2.0, opacity=0.6)
        # narrow glowing window slit (eerie pale cyan)
        L.rect(862, by - 104, 6, 16, fill="#8ff4e0", rx=3, ry=3, opacity=0.85)
        L.circle(865, by - 90, 10, fill="#6fffe0", opacity=0.22)
        # clean moonlit rim along the right tower wall & crumbled upper edge
        L.polyline([(874, by - 132), (878, by - 122), (886, by - 118), (892, by)], stroke=rimc, sw=2.0, opacity=0.58)
        L.polyline([(846, by - 144), (840, by)], stroke="#5f7ab8", sw=2.0, opacity=0.45)
        # a leaning broken arch on the right side of the tower
        L.path("M 900 446 L 904 404 Q 918 386 930 402 L 932 446 L 922 446 L 921 408 Q 917 398 912 408 L 910 446 Z", fill=col, opacity=0.95)
        L.path("M 930 402 L 932 446 L 926 446 L 926 408 Z", fill=col_l, opacity=0.65)
        L.path("M 904 404 Q 918 386 930 402", fill=None, stroke=rimc, sw=2.2, opacity=0.65)
    S.draw(ruin, "ruin_tower")
    # cold glow leaking from tower window
    S.glow(866, 352, 46, 40, "#6fffe0", inner=0.6, power=2.0, opacity=0.5)

    # drift of low mist behind marsh
    haze_band(S, 410, 490, "#8a86d8", alpha=0.42, mid=0.6, mode="screen")

    # ---- shallow black marsh water -------------------------------------------
    def water(L):
        L.rect(-10, 468, W + 20, H - 468 + 10, fill="#ffffff")
    S.grad(water, [(0.62, "#22405a"), (0.68, "#163650"), (0.76, "#0f263e"), (0.86, "#0a1a2e"), (0.95, "#071120"), (1.0, "#040a12")], label="water")
    # soft horizon mist glow on the water
    S.vband(458, 496, [(0.0, (120, 140, 220, 0.0)), (0.5, (110, 150, 200, 0.5)), (1.0, (110, 150, 200, 0.0))], mode="screen", opacity=0.75)
    # sky sheen patches
    def sheen(L):
        rnd2 = random.Random(921)
        for _ in range(22):
            x = rnd2.uniform(0, W)
            y = rnd2.uniform(486, 700)
            L.ellipse(x, y, rnd2.uniform(60, 190), rnd2.uniform(4, 11), fill=rnd2.choice(["#3f8f98", "#5a4a96", "#2a6a80", "#6a5aa8"]), opacity=rnd2.uniform(0.08, 0.2))
    S.draw(sheen, "sheen", blur=8, mode="screen")

    # moon reflection column
    S.glow(moon_x - 6, 560, 110, 130, "#b8c8ff", inner=0.5, power=2.0, opacity=0.42, mode="screen")
    reflection_streaks(S, S.d, 900, 1010, 478, 690, "#dfe6ff", count=44, seed=922, opacity=0.62, max_len=90, thickness=2.4, blur=2.0, mode="screen", label="moon_refl")
    reflection_streaks(S, S.d, 880, 1030, 486, 700, "#3a3a7c", count=26, seed=923, opacity=0.42, max_len=140, thickness=2.8, blur=2.4, mode="over", label="moon_ripple")
    # tower reflection ghost
    def tower_refl(L):
        L.poly([(838, 472), (892, 472), (884, 560), (848, 566)], fill="#0c1430", opacity=0.45)
        L.rect(862, 480, 6, 60, fill="#6fe8dc", opacity=0.35)
    S.draw(tower_refl, "tower_refl", blur=7)
    reflection_streaks(S, S.d, 830, 900, 482, 590, "#12203e", count=14, seed=924, opacity=0.4, max_len=70, thickness=3.0, blur=3.0, mode="over", label="tower_rip")

    # distant dark tree/hill reflections along horizon
    def horizon_refl(L):
        rnd2 = random.Random(925)
        for _ in range(34):
            x = rnd2.uniform(0, W)
            if 800 < x < 990:
                continue
            w = rnd2.uniform(16, 60)
            L.poly([(x - w * 0.5, 474), (x + w * 0.5, 474), (x + w * 0.3, 474 + rnd2.uniform(16, 34)), (x - w * 0.3, 474 + rnd2.uniform(16, 34))], fill="#0c1428", opacity=0.42)
    S.draw(horizon_refl, "horizon_refl", blur=3.2)

    # ---- mud banks / islets with reeds ----------------------------------------
    banks = [
        [(40, 508), (120, 494), (230, 498), (300, 512), (250, 524), (130, 526), (50, 520)],
        [(430, 506), (520, 492), (610, 496), (660, 512), (590, 528), (480, 526), (420, 518)],
        [(1020, 500), (1110, 488), (1210, 494), (1270, 508), (1200, 524), (1090, 526), (1020, 516)],
        [(640, 560), (700, 548), (770, 552), (800, 566), (740, 578), (660, 576)],
        [(250, 598), (330, 584), (420, 590), (450, 606), (380, 618), (280, 614)],
    ]
    def mud(L):
        for pts in banks:
            L.poly(pts, fill="#ffffff")
    S.grad(mud, [(0.66, "#16283a"), (0.72, "#0e1e2a"), (0.82, "#0a1620"), (1.0, "#060e16")], label="mud_banks", blur=1.2)
    # grass tops on banks
    def bank_grass(L):
        for pts in banks:
            L.polyline([(x, y + 1.5) for x, y in pts[:4]], stroke="#3f7a78", sw=2.2, opacity=0.5)
    S.draw(bank_grass, "bank_grass", blur=1.0)

    reed_light, reed_mid, reed_dark = ["#1c3a4a", "#284e5c", "#16303e", "#33606a"], ["#12283a", "#1c3848", "#0e2030"], ["#081420", "#0c1c2a", "#0a1824"]
    def mid_reeds(L):
        for i, pts in enumerate(banks):
            xs = [p[0] for p in pts]
            x0, x1 = min(xs), max(xs)
            by0 = min(p[1] for p in pts) + 10
            # reeds growing along top-left & right thirds of each bank
            cattails(L, x0 + 6, x0 + (x1 - x0) * 0.45, lambda x, b=by0: b, 12, seed=930 + i, colors=reed_light, hmin=26, hmax=64, sw=2.2)
            cattails(L, x1 - (x1 - x0) * 0.4, x1 - 4, lambda x, b=by0: b, 10, seed=950 + i, colors=reed_mid, hmin=24, hmax=58, sw=2.0)
    S.draw(mid_reeds, "mid_reeds", blur=0.35)

    # ---- twisted willows (silhouettes + cool rim) ------------------------------
    def back_willows(L):
        col = "#0a1526"
        willow_tree(L, 172, 542, 392, col, seed=941, lean=26, strands=34)
        willow_tree(L, 74, 556, 300, "#081220", seed=942, lean=-16, strands=26)
        willow_tree(L, 1138, 536, 372, col, seed=943, lean=-28, strands=34)
        willow_tree(L, 1232, 548, 286, "#081220", seed=944, lean=18, strands=24)
    S.draw(back_willows, "back_willows")
    # willow reflections
    def willow_refl(L):
        L.poly([(40, 548), (300, 548), (270, 640), (90, 660)], fill="#081220", opacity=0.4)
        L.poly([(1060, 544), (1260, 544), (1240, 640), (1090, 650)], fill="#081220", opacity=0.4)
    S.draw(willow_refl, "willow_refl", blur=8)
    # cool moonlit rim strokes on the willows (right-facing edges)
    def willow_rim(L):
        L.polyline([(198, 420), (198, 340), (190, 300)], stroke="#7fa8d8", sw=2.6, opacity=0.5)
        L.polyline([(1110, 420), (1112, 340), (1108, 300)], stroke="#8fb8e8", sw=2.6, opacity=0.55)
        L.polyline([(1138, 536), (1160, 470), (1196, 416), (1230, 388)], stroke="#6f98d0", sw=2.2, opacity=0.45)
        L.polyline([(172, 542), (190, 480), (212, 430), (238, 392)], stroke="#6f98d0", sw=2.0, opacity=0.4)
    S.draw(willow_rim, "willow_rim", blur=0.8, mode="screen")

    # ---- low drifting mist over the water ---------------------------------------
    haze_band(S, 520, 580, "#8a9ae0", alpha=0.22, mid=0.5, mode="screen")
    haze_band(S, 590, 660, "#6fa8b8", alpha=0.16, mid=0.5, mode="screen")

    # ---- will-o'-the-wisps ---------------------------------------------------------
    wisps = [(318, 476, 15, "#6affd8"), (372, 504, 8, "#8fffe4"), (612, 530, 12, "#7fe4ff"), (706, 492, 8, "#6affd8"),
             (986, 502, 10, "#8fffe4"), (466, 572, 7, "#8fffe4"), (1118, 476, 8, "#7fe4ff"), (176, 486, 7, "#6affd8"),
             (566, 456, 6, "#8fffe4"), (842, 470, 6, "#7fe4ff")]
    rndw = random.Random(960)
    for i, (wx, wy, wr, wc) in enumerate(wisps):
        # reflection below on water
        reflection_streaks(S, S.d, wx - 30, wx + 30, wy + 26, wy + 96, wc, count=8, seed=961 + i, opacity=0.55, max_len=28, thickness=1.8, blur=2.2, mode="screen", label=f"wisp_refl{i}")
        S.glow(wx, wy, wr * 7.5, wr * 6.5, wc, inner=0.62, power=1.9, opacity=0.62, mode="screen")
        S.glow(wx, wy, wr * 2.6, wr * 2.6, "#eafff8", inner=0.95, power=2.2, opacity=0.85, mode="screen")
        def core(L, wx=wx, wy=wy, wr=wr, wc=wc):
            L.circle(wx, wy, wr * 0.46, fill="#ffffff", opacity=0.95)
            L.circle(wx, wy, wr * 0.8, fill=lighten(wc, 0.5), opacity=0.55)
            # trailing sparks
            for k in range(5):
                a = rndw.uniform(0, math.tau)
                rr = wr * rndw.uniform(1.2, 2.8)
                L.circle(wx + math.cos(a) * rr, wy + math.sin(a) * rr * 0.8 + 4, rndw.uniform(0.8, 2.0), fill=wc, opacity=rndw.uniform(0.4, 0.85))
        S.draw(core, f"wisp_core{i}", blur=0.6, mode="screen")
        # thin tether wisp trail
        def trail(L, wx=wx, wy=wy, wc=wc, i=i):
            r2 = random.Random(970 + i)
            d = f"M {wx:.1f} {wy:.1f} C {wx - 14:.1f} {wy + 18:.1f} {wx + 12:.1f} {wy + 34:.1f} {wx - 6 + r2.uniform(-8, 8):.1f} {wy + 52:.1f}"
            L.path(d, fill=None, stroke=wc, sw=2.0, opacity=0.35)
        S.draw(trail, f"wisp_trail{i}", blur=2.2, mode="screen")

    # ---- foreground marsh banks, reeds, lily pads, fallen log -----------------------
    def fg_banks(L):
        L.path("M -20 740 L -20 632 C 50 626 130 642 200 668 C 262 692 300 716 330 740 Z", fill="#ffffff")
    S.grad(fg_banks, [(0.84, "#10202c"), (0.92, "#091420"), (1.0, "#040a12")], label="fg_bank_l")
    def fg_banks_r(L):
        L.path("M 1300 740 L 1300 618 C 1240 620 1170 640 1110 672 C 1066 696 1030 718 1008 740 Z", fill="#ffffff")
    S.grad(fg_banks_r, [(0.84, "#0e1c2a"), (0.92, "#08121e"), (1.0, "#040a12")], label="fg_bank_r")
    def fg_details(L):
        # moonlit top edges
        L.polyline([(-10, 634), (50, 628), (130, 644), (200, 670), (262, 694), (312, 726)], stroke="#5f88b8", sw=2.6, opacity=0.55)
        L.polyline([(1300, 620), (1240, 622), (1170, 642), (1110, 674), (1066, 698), (1024, 730)], stroke="#5f88b8", sw=2.6, opacity=0.55)
        # fallen mossy log in the left foreground
        L.path("M 120 706 C 150 686 220 680 286 692 C 296 696 296 706 284 710 C 228 700 168 706 138 722 Z", fill="#0a1420")
        L.path("M 136 700 C 170 686 226 684 280 694", fill=None, stroke="#3a5a6c", sw=2.2, opacity=0.6)
        L.line(210, 684, 228, 670, "#0a1420", sw=4.0)
        L.line(226, 670, 240, 674, "#0a1420", sw=2.6)
        # rocks
        for (x, y, w, h, c) in [(86, 690, 54, 26, "#132430"), (1176, 692, 58, 28, "#11202c"), (1216, 716, 36, 18, "#0c1a26")]:
            L.ellipse(x, y, w * 0.5, h * 0.5, fill=c)
            L.ellipse(x - w * 0.1, y - h * 0.25, w * 0.34, h * 0.22, fill="#2c4a5c", opacity=0.5)
    S.draw(fg_details, "fg_details", blur=0.5)

    # tall foreground reeds & cattails on both corners + scattered mid-foreground clumps
    def fg_reeds(L):
        cattails(L, -10, 260, lambda x: 636 + (max(0.0, x) / 300.0) ** 1.5 * 84, 26, seed=981, colors=["#0c1e2c", "#132a38", "#183646", "#0a1824"], hmin=40, hmax=112, sw=3.2)
        cattails(L, 1020, 1290, lambda x: 624 + (max(0.0, 1280 - x) / 280.0) ** 1.5 * 100, 24, seed=982, colors=["#0c1e2c", "#132a38", "#183646", "#0a1824"], hmin=40, hmax=116, sw=3.2)
        # reed clump rising out of the water at center-left (reflected)
        cattails(L, 450, 560, lambda x: 652, 9, seed=983, colors=["#0a1a26", "#122836", "#16303e"], hmin=44, hmax=92, sw=2.8)
        cattails(L, 800, 880, lambda x: 646, 7, seed=984, colors=["#0a1a26", "#122836"], hmin=36, hmax=76, sw=2.6)
    S.draw(fg_reeds, "fg_reeds", blur=0.3)
    # rim highlights on foreground reed tips
    def reed_rim(L):
        rnd2 = random.Random(985)
        for _ in range(34):
            x = rnd2.choice([rnd2.uniform(0, 250), rnd2.uniform(1030, 1280), rnd2.uniform(455, 555), rnd2.uniform(805, 875)])
            y = rnd2.uniform(520, 690)
            ln = rnd2.uniform(8, 22)
            L.line(x, y, x + rnd2.uniform(-4, 4), y - ln, "#6f98c8", sw=1.4, opacity=rnd2.uniform(0.25, 0.5))
    S.draw(reed_rim, "reed_rim", blur=0.6, mode="screen")

    # lily pads & floating plants
    def lilies(L):
        rnd2 = random.Random(991)
        for (x, y, r, col, op) in [(360, 646, 18, "#123a36", 0.9), (398, 662, 13, "#1c4e44", 0.85), (700, 676, 22, "#103430", 0.9), (740, 692, 14, "#1c4e44", 0.85),
                                   (946, 668, 16, "#123a36", 0.9), (620, 624, 12, "#123a36", 0.85), (270, 690, 15, "#0e2e2c", 0.9), (890, 700, 12, "#164038", 0.85)]:
            L.ellipse(x, y, r, r * 0.44, fill=col, opacity=op)
            L.path(f"M {x:.1f} {y:.1f} L {x + r * 0.95:.1f} {y - r * 0.14:.1f} L {x + r * 0.7:.1f} {y + r * 0.16:.1f} Z", fill="#0a1a22", opacity=0.9)
            L.ellipse(x - r * 0.25, y - r * 0.12, r * 0.42, r * 0.14, fill="#5f9a8a", opacity=0.3)
        # tiny pale marsh flowers
        for (x, y) in [(372, 640), (712, 670), (952, 662), (648, 620)]:
            L.circle(x, y, 3.2, fill="#e8e4ff", opacity=0.85)
            L.circle(x, y, 1.3, fill="#ffe6a0", opacity=0.95)
    S.draw(lilies, "lilies", blur=0.4)

    # fireflies / wisps dust
    def fireflies(L):
        rnd2 = random.Random(992)
        for _ in range(70):
            x = rnd2.uniform(10, W - 10)
            y = rnd2.uniform(300, 700)
            r = rnd2.uniform(0.8, 2.4)
            c = rnd2.choice(["#8fffe0", "#6affd8", "#bffcf0", "#8fe0ff"])
            op = rnd2.uniform(0.35, 0.9)
            L.circle(x, y, r * 3.0, fill=c, opacity=op * 0.2)
            L.circle(x, y, r, fill=c, opacity=op)
    S.draw(fireflies, "fireflies", blur=0.45, mode="screen")

    birds(S, [(520, 200, 7, 0.5), (556, 216, 5, 0.45), (470, 230, 5, 0.5)], color="#0e1030", opacity=0.7)

    # final atmosphere
    S.glow(958, 132, 340, 220, "#9fb0ff", inner=0.35, power=2.2, opacity=0.2, mode="screen")
    S.glow(560, 520, 380, 90, "#4fbfc0", inner=0.3, power=2.2, opacity=0.16, mode="screen")
    return S.finish(out("backdrop_dusk_marsh"), vignette=0.68, vig_power=1.85, vig_color="#05030f", noise=0.26, seed=19)


# ============================================================================
# 10. SHADOW CITADEL - obsidian citadel under a lunar eclipse, violet night
# ============================================================================
def backdrop_shadow_citadel():
    S = Scene("backdrop_shadow_citadel", W, H)
    S.start([(0.00, "#040216"), (0.16, "#0c062c"), (0.32, "#1a0c4c"), (0.46, "#2e146c"),
             (0.58, "#44208a"), (0.68, "#3a2c88"), (0.76, "#1e1856"), (0.84, "#0d0a2e"), (1.00, "#050414")])
    stars(S, n=260, seed=1001, y_max=430, color="#e8e4ff", big_every=9, rmin=0.4, rmax=1.6, glow_color="#b8a0ff", opacity=1.0)
    # faint nebula dust band
    rnd = random.Random(1002)
    def nebula(L):
        for _ in range(200):
            x = rnd.uniform(0, W)
            y = 50 + (x / W) * 160 + rnd.gauss(0, 52)
            L.circle(x, y, rnd.uniform(0.4, 1.2), fill=rnd.choice(["#c8b8ff", "#9a88e8", "#e0d4ff"]), opacity=rnd.uniform(0.12, 0.45))
    S.draw(nebula, "nebula", blur=0.5)

    # ---- lunar eclipse (right of center above the citadel) ---------------------
    mx, my, mr = 796, 136, 58
    S.glow(mx, my, 620, 400, "#5a2cc0", inner=0.75, power=1.5, opacity=0.60)
    S.glow(mx, my, 300, 240, "#9a5cff", inner=0.85, power=1.8, opacity=0.72)
    rays(S, mx, my, [0, 26, 52, 80, 106, 134, 160, 184, 210, 236, 262, 288, 314, 340], 900, 2.0, "#c8a4ff", opacity=0.075, blur=13)
    def corona(L):
        # outer pearly corona + crimson/copper inner ring + eclipsed disc
        L.circle(mx, my, mr + 13, fill="#e8d8ff", opacity=0.45)
        L.circle(mx, my, mr + 9, fill="#b48cff", opacity=0.65)
        L.circle(mx, my, mr + 5, fill="#f6ecff", opacity=0.95)
        # copper-red rim peeking on the lower-left
        L.circle(mx - 3, my + 3, mr + 2, fill="#ff8a5c", opacity=0.85)
        L.circle(mx - 2, my + 2, mr, fill="#3a1238")
        L.circle(mx + 4, my - 4, mr - 3, fill="#120a26")
        # subtle earthshine on the disc
        L.circle(mx + 2, my - 2, mr - 12, fill="#241244", opacity=0.6)
        # bright diamond bead at lower-left limb
        L.circle(mx - mr * 0.72, my + mr * 0.66, 6.5, fill="#ffffff", opacity=0.95)
        L.circle(mx - mr * 0.72, my + mr * 0.66, 14, fill="#ffd8c8", opacity=0.4)
    S.draw(corona, "eclipse", blur=1.2)
    S.glow(mx - mr * 0.72, my + mr * 0.66, 44, 44, "#ffe4d0", inner=0.8, power=2.0, opacity=0.75, mode="screen")

    # night storm clouds, violet rim-lit
    cloud_bank(S, 230, 128, 600, 72, "#120c3a", "#33246e", "#9a7ce8", seed=1003, n=11, opacity=0.86, blur_body=7, blur_light=8)
    cloud_bank(S, 1020, 92, 540, 64, "#130d3c", "#3a2a78", "#b494ff", seed=1004, n=11, opacity=0.86, blur_body=7, blur_light=8)
    cloud_bank(S, 640, 246, 620, 60, "#1a1246", "#3e2e80", "#a888ff", seed=1005, n=11, opacity=0.8, blur_body=6, blur_light=7)
    cloud_bank(S, 1120, 286, 460, 54, "#1c1248", "#46348a", "#b494ff", seed=1006, n=10, opacity=0.82, blur_body=6, blur_light=7)
    cloud_bank(S, 150, 316, 480, 50, "#1a1244", "#40307e", "#9478e0", seed=1007, n=10, opacity=0.8, blur_body=6, blur_light=7)
    # thin cloud veil drifting across the eclipse
    cloud_bank(S, 790, 158, 300, 24, "#241856", "#5a44a8", "#e8dcff", seed=1008, n=6, opacity=0.55, blur_body=4, blur_light=5)

    # ---- distant jagged violet mountains ---------------------------------------
    far_peaks = [(0.04, 360, 0.10), (0.13, 318, 0.12), (0.24, 372, 0.09), (0.35, 344, 0.10), (0.47, 380, 0.08),
                 (0.58, 350, 0.09), (0.70, 374, 0.08), (0.82, 330, 0.11), (0.93, 352, 0.11)]
    far = jagged_ridge(-20, W + 20, 452, far_peaks, seed=1011, rough=0.8)
    mountain_layer(S, far, "#2e1c68", "#3a2c84", 620, label="far")
    peak_facets(S, far, "#7a5cd8", "#120a34", [(x * W, -1, 78, -28) for x in (166, 450, 740, 1050, 1190)], 452, light_op=0.34, dark_op=0.36, label="far_f")
    haze_band(S, 400, 520, "#7a54d8", alpha=0.45, mid=0.55, mode="screen")

    # ---- floating rock pinnacles with broken spires + glowing crystals -----------
    def floating_rocks(L):
        # left floating island
        L.poly([(120, 300), (180, 286), (262, 296), (300, 316), (262, 352), (212, 404), (176, 360), (128, 336)], fill="#130e32")
        L.poly([(180, 286), (262, 296), (300, 316), (250, 326), (190, 312)], fill="#3a2c78", opacity=0.8)
        L.poly([(176, 360), (212, 404), (262, 352), (232, 356)], fill="#0a0720", opacity=0.8)
        # broken spire on the left island
        L.poly([(186, 294), (196, 212), (204, 224), (210, 190), (222, 294)], fill="#171138")
        L.poly([(208, 222), (210, 190), (222, 294), (214, 294)], fill="#4a3898", opacity=0.85)
        L.polyline([(196, 212), (204, 224), (210, 190)], stroke="#b090ff", sw=2.2, opacity=0.8)
        L.circle(204, 262, 4.5, fill="#9a7cff", opacity=0.95)
        # right floating island
        L.poly([(980, 292), (1040, 276), (1120, 286), (1162, 308), (1116, 344), (1076, 396), (1036, 352), (992, 326)], fill="#130e32")
        L.poly([(1040, 276), (1120, 286), (1162, 308), (1110, 318), (1048, 304)], fill="#3a2c78", opacity=0.8)
        L.poly([(1036, 352), (1076, 396), (1116, 344), (1084, 350)], fill="#0a0720", opacity=0.8)
        # twin spires on the right island
        L.poly([(1062, 284), (1074, 208), (1082, 222), (1092, 178), (1104, 288)], fill="#171138")
        L.poly([(1088, 240), (1092, 178), (1104, 288), (1094, 288)], fill="#4a3898", opacity=0.85)
        L.polyline([(1074, 208), (1082, 222), (1092, 178)], stroke="#b090ff", sw=2.2, opacity=0.8)
        L.poly([(1030, 290), (1038, 244), (1048, 290)], fill="#1a1440")
        L.circle(1086, 250, 4.5, fill="#7fe8ff", opacity=0.95)
        # floating shards
        for (x, y, s) in [(340, 244, 9), (360, 274, 5), (920, 222, 8), (948, 252, 5), (60, 380, 6), (1230, 372, 7)]:
            L.poly([(x, y - s * 1.8), (x + s * 0.8, y - s * 0.2), (x + s * 0.2, y + s * 1.4), (x - s * 0.8, y + s * 0.4)], fill="#1c1446")
            L.line(x, y - s * 1.8, x + s * 0.8, y - s * 0.2, "#a888ff", sw=1.8, opacity=0.8)
    S.draw(floating_rocks, "floating_rocks", blur=0.35)
    S.glow(204, 262, 34, 34, "#9a7cff", inner=0.6, power=2.0, opacity=0.6)
    S.glow(1086, 250, 34, 34, "#7fe8ff", inner=0.6, power=2.0, opacity=0.6)

    # ---- obsidian citadel on a dark crag ------------------------------------------
    crag = [(-20, 620), (180, 590), (330, 566), (430, 540), (500, 516), (560, 508), (640, 504), (720, 508), (780, 516),
            (850, 540), (950, 566), (1100, 590), (1300, 614), (1300, 760), (-20, 760)]
    S.grad(lambda L: L.poly(crag, fill="#ffffff"), [(0.66, "#1a1444"), (0.76, "#100c2c"), (0.88, "#080618"), (1.0, "#04030e")], label="crag")
    def crag_detail(L):
        for (x0, y0, x1, y1, sw) in [(240, 584, 210, 700, 4), (400, 552, 380, 680, 4), (520, 520, 500, 650, 3.4), (760, 520, 790, 650, 3.4),
                                     (900, 558, 940, 690, 4), (1040, 582, 1080, 700, 4)]:
            L.line(x0, y0, x1, y1, "#06041a", sw=sw, opacity=0.6)
        L.polyline([(430, 541), (500, 517), (560, 509), (640, 505), (720, 509), (780, 517), (850, 541)], stroke="#7a5ce0", sw=2.6, opacity=0.55)
    S.draw(crag_detail, "crag_detail", blur=1.2)

    # dramatic violet glow behind the citadel silhouette
    S.glow(640, 380, 420, 260, "#7a44e0", inner=0.45, power=2.0, opacity=0.5, mode="screen")

    ci_cx, ci_by, ci_s = 640, 512, 1.42
    ci_col, ci_light, ci_dark, ci_rim = "#15102e", "#3a2c70", "#070512", "#b490ff"

    def draw_citadel(L):
        # jagged obsidian buttress spires flanking the keep (background silhouette)
        for (x, by, w, hh, lean, col) in [(ci_cx - 258 * 1.0, ci_by, 38, 286, -22, "#0e0a26"), (ci_cx - 226, ci_by, 30, 226, -12, "#120d2e"),
                                           (ci_cx + 246, ci_by, 40, 300, 24, "#0e0a26"), (ci_cx + 212, ci_by, 28, 214, 12, "#120d2e"),
                                           (ci_cx - 150, ci_by, 26, 300, -8, "#0f0b28"), (ci_cx + 146, ci_by, 26, 310, 10, "#0f0b28")]:
            crystal_spire(L, x, by + 4, w, hh, col, "#3a2c78", "#05040f", rim="#9a78f0", lean=lean)
        castle(L, ci_cx, ci_by, ci_s, ci_col, light_color=ci_light, dark_color=ci_dark, rim=ci_rim, rim_side="left",
               roof_color="#1c1344", win_color="#b07cff", win_alpha=0.96, flag_color="#3a1e7a", flag_light="#b490ff", flag_dir=1,
               layout=[
                   {"t": "wall", "x0": -192, "x1": -128, "h": 62, "dy": 10, "rim": ci_rim, "windows": 2, "win_color": "#7fe8ff"},
                   {"t": "wall", "x0": -128, "x1": -56, "h": 88, "dy": 2, "rim": ci_rim, "windows": 3},
                   {"t": "wall", "x0": -56, "x1": 56, "h": 112, "dy": -6, "gate": [0, 34, 60], "rim": ci_rim, "windows": 2, "win_color": "#7fe8ff"},
                   {"t": "wall", "x0": 56, "x1": 128, "h": 88, "dy": 2, "rim": ci_rim, "windows": 3},
                   {"t": "wall", "x0": 128, "x1": 192, "h": 62, "dy": 10, "rim": ci_rim, "windows": 2, "win_color": "#7fe8ff"},
                   {"t": "tower", "x": -198, "w": 36, "h": 108, "roof": "spire", "roof_h": 72, "windows": 3, "win_color": "#7fe8ff", "rim": ci_rim, "flag": 16, "flag_color": "#5a2ab0"},
                   {"t": "tower", "x": -152, "w": 46, "h": 152, "roof": "spire", "roof_h": 98, "windows": 4, "rim": ci_rim, "flag": 22, "flag_color": "#5a2ab0"},
                   {"t": "tower", "x": -102, "w": 32, "h": 124, "roof": "spire", "roof_h": 74, "windows": 3, "win_color": "#7fe8ff", "rim": ci_rim},
                   {"t": "tower", "x": -54, "w": 42, "h": 172, "roof": "spire", "roof_h": 104, "windows": 5, "win_color": "#c8a0ff", "rim": ci_rim, "flag": 18, "flag_color": "#5a2ab0"},
                   {"t": "tower", "x": 0, "w": 68, "h": 206, "roof": "spire", "roof_h": 118, "windows": 6, "win_color": "#d0b0ff", "rim": ci_rim, "flag": 32, "flag_color": "#7a3ce0", "flag_light": "#e0ccff",
                    "banner": {"w": 24, "h": 50, "color": "#2c165e", "trim_color": "#d8b060", "emblem": "diamond", "emblem_color": "#bfeaff"}},
                   {"t": "tower", "x": 54, "w": 42, "h": 162, "roof": "spire", "roof_h": 98, "windows": 5, "win_color": "#7fe8ff", "rim": ci_rim},
                   {"t": "tower", "x": 104, "w": 34, "h": 128, "roof": "spire", "roof_h": 76, "windows": 3, "rim": ci_rim},
                   {"t": "tower", "x": 154, "w": 48, "h": 158, "roof": "spire", "roof_h": 102, "windows": 4, "win_color": "#c8a0ff", "rim": ci_rim, "flag": 22, "flag_color": "#5a2ab0"},
                   {"t": "tower", "x": 200, "w": 36, "h": 106, "roof": "spire", "roof_h": 70, "windows": 3, "win_color": "#7fe8ff", "rim": ci_rim, "flag": 14, "flag_color": "#5a2ab0"},
                   {"t": "banner", "x": -104, "y": -72, "w": 18, "h": 44, "color": "#2c165e", "trim_color": "#d8b060", "emblem": "diamond", "emblem_color": "#bfeaff"},
                   {"t": "banner", "x": 106, "y": -74, "w": 18, "h": 44, "color": "#2c165e", "trim_color": "#d8b060", "emblem": "diamond", "emblem_color": "#bfeaff"},
               ])
    S.draw(draw_citadel, "citadel")
    # obsidian glow / window bloom
    S.glow(ci_cx, ci_by - 150 * ci_s, 320, 210, "#8a5cff", inner=0.35, power=2.2, opacity=0.42, mode="screen")
    S.glow(ci_cx, ci_by - 36, 80, 56, "#9fe8ff", inner=0.65, power=2.0, opacity=0.6, mode="screen")
    def gate_arch(L):
        gx, gy = ci_cx, ci_by - 4
        L.path(f"M {gx - 26:.1f} {gy:.1f} L {gx - 26:.1f} {gy - 40:.1f} Q {gx:.1f} {gy - 78:.1f} {gx + 26:.1f} {gy - 40:.1f} L {gx + 26:.1f} {gy:.1f}", fill=None, stroke="#9fe8ff", sw=3.4, opacity=0.9)
        L.path(f"M {gx - 15:.1f} {gy:.1f} L {gx - 15:.1f} {gy - 34:.1f} Q {gx:.1f} {gy - 58:.1f} {gx + 15:.1f} {gy - 34:.1f} L {gx + 15:.1f} {gy:.1f} Z", fill="#7fe8ff", opacity=0.45)
    S.draw(gate_arch, "gate_arch", blur=1.8, mode="screen")
    # tiny cyan lantern lights along walls
    def wall_lights(L):
        for (lx, ly) in [(ci_cx - 204, 466), (ci_cx - 176, 462), (ci_cx + 178, 462), (ci_cx + 206, 466), (ci_cx - 130, 436), (ci_cx + 132, 436),
                         (ci_cx - 90, 430), (ci_cx + 92, 430)]:
            L.circle(lx, ly, 3.6, fill="#bff4ff", opacity=0.95)
            L.circle(lx, ly, 9, fill="#7fe8ff", opacity=0.28)
    S.draw(wall_lights, "wall_lights", blur=0.8, mode="screen")

    # ---- moat water ----------------------------------------------------------------
    def water(L):
        L.rect(-10, 588, W + 20, H - 588 + 10, fill="#ffffff")
    S.grad(water, [(0.80, "#2a1a60"), (0.85, "#1a1248"), (0.92, "#0e0a2c"), (1.0, "#050412")], label="moat")
    S.vband(578, 610, [(0.0, (140, 110, 240, 0.0)), (0.5, (110, 110, 230, 0.42)), (1.0, (110, 130, 230, 0.0))], mode="screen", opacity=0.8)
    # eclipse reflection column
    S.glow(mx, 636, 120, 80, "#b48cff", inner=0.5, power=2.0, opacity=0.42, mode="screen")
    reflection_streaks(S, S.d, 720, 880, 594, 716, "#d8c4ff", count=34, seed=1021, opacity=0.6, max_len=100, thickness=2.4, blur=2.2, mode="screen", label="eclipse_refl")
    reflection_streaks(S, S.d, 700, 900, 600, 720, "#2c1a66", count=26, seed=1022, opacity=0.5, max_len=150, thickness=3.0, blur=2.6, mode="over", label="moat_ripple")
    # citadel window reflections: violet + cyan vertical streaks
    def city_refl(L):
        rnd2 = random.Random(1023)
        for _ in range(46):
            x = 640 + rnd2.gauss(0, 150)
            if abs(x - mx) < 50:
                continue
            y = rnd2.uniform(598, 716)
            hh = rnd2.uniform(10, 34)
            col = rnd2.choice(["#b07cff", "#7fe8ff", "#8a5cff", "#5fd0ff", "#d0a8ff"])
            L.poly([(x - 3, y), (x + 3, y), (x + 1.5, y + hh), (x - 1.5, y + hh)], fill=col, opacity=rnd2.uniform(0.35, 0.75))
    S.draw(city_refl, "city_refl", blur=2.6, mode="screen")

    # ---- causeway bridge from foreground to the citadel gate -------------------------
    def causeway(L):
        # deck: perspective trapezoid from bottom (y=720) to gate (y=574)
        top_y, bot_y = 576, 730
        top_hw, bot_hw = 34, 150
        dark, mid, light, rimc2 = "#0c0a22", "#161236", "#2a2260", "#a888ff"
        L.poly([(ci_cx - bot_hw, bot_y), (ci_cx - top_hw, top_y), (ci_cx + top_hw, top_y), (ci_cx + bot_hw, bot_y)], fill=mid)
        # walking surface (slightly lighter, moonlit center strip)
        L.poly([(ci_cx - bot_hw * 0.74, bot_y), (ci_cx - top_hw * 0.72, top_y), (ci_cx + top_hw * 0.72, top_y), (ci_cx + bot_hw * 0.74, bot_y)], fill="#1f1a4c")
        L.poly([(ci_cx - bot_hw * 0.3, bot_y), (ci_cx - top_hw * 0.3, top_y), (ci_cx + top_hw * 0.3, top_y), (ci_cx + bot_hw * 0.3, bot_y)], fill="#3a2e84", opacity=0.55)
        # parapets: left & right raised walls with crenels
        for s in (-1, 1):
            outer = [(ci_cx + s * bot_hw, bot_y), (ci_cx + s * top_hw, top_y), (ci_cx + s * (top_hw - 9), top_y), (ci_cx + s * (bot_hw - 24), bot_y)]
            L.poly(outer, fill=dark)
            # top rail highlight
            L.polyline([(ci_cx + s * (bot_hw - 2), bot_y), (ci_cx + s * (top_hw - 1), top_y)], stroke="#5f4ab0", sw=2.6, opacity=0.75)
            L.polyline([(ci_cx + s * (bot_hw - 24), bot_y), (ci_cx + s * (top_hw - 9), top_y)], stroke="#060414", sw=2.0, opacity=0.8)
            # crenel merlons along the wall top (perspective scaled)
            for k in range(9):
                t = (k + 0.35) / 9.0
                py = lerp(top_y, bot_y, t)
                px = ci_cx + s * lerp(top_hw, bot_hw, t)
                mw = lerp(7, 16, t)
                mh = lerp(6, 13, t)
                tx = ci_cx + s * lerp(top_hw - 9, bot_hw - 24, t)
                L.poly([(px, py), (tx + s * mw * 0.3 - s * 2, py), (tx + s * mw * 0.3 - s * 2, py - mh), (px - s * 2, py - mh)], fill=dark)
                L.line(px, py, tx + s * mw * 0.3 - s * 2, py, "#8a6ce8", sw=max(1.4, t * 2.0), opacity=0.6)
        # stone joints on the walkway (perspective)
        for k in range(11):
            t = (k + 0.4) / 11.0
            py = lerp(top_y, bot_y, t)
            hw = lerp(top_hw, bot_hw, t)
            L.line(ci_cx - hw * 0.95, py, ci_cx + hw * 0.95, py, "#090718", sw=max(1.2, t * 2.4), opacity=0.7)
        for k in range(5):
            t = (k + 0.5) / 5.0
            py0 = lerp(top_y, bot_y, t - 0.08)
            py1 = lerp(top_y, bot_y, t + 0.08)
            hw = lerp(top_hw, bot_hw, t)
            L.line(ci_cx, py0, ci_cx, py1, "#090718", sw=1.6, opacity=0.6)
        # lane of faint cyan runes in the center of the causeway
        for k in range(6):
            t = (k + 0.5) / 6.0
            py = lerp(top_y + 12, bot_y - 16, t)
            r = lerp(2.2, 6.0, t)
            L.poly([(ci_cx, py - r * 1.5), (ci_cx + r, py), (ci_cx, py + r * 1.5), (ci_cx - r, py)], fill="#7fe8ff", opacity=0.7)
        # gate pylons at the citadel end of the bridge with braziers
        for s in (-1, 1):
            px = ci_cx + s * 56
            L.poly([(px - 13, 600), (px - 10, 528), (px, 512), (px + 10, 528), (px + 13, 600)], fill="#0e0b28")
            L.poly([(px - 13, 600), (px - 10, 528), (px, 512), (px - 3, 600)], fill="#2c2468", opacity=0.85)
            L.polyline([(px, 512), (px + 10, 528), (px + 13, 600)], stroke=rimc2, sw=2.0, opacity=0.75)
            L.circle(px, 506, 6, fill="#bff4ff", opacity=0.95)
            L.circle(px, 504, 3.0, fill="#ffffff", opacity=0.95)
        # bridge shadow / reflection below
        L.poly([(ci_cx - bot_hw * 0.8, bot_y), (ci_cx + bot_hw * 0.8, bot_y), (ci_cx + 150, 756), (ci_cx - 150, 756)], fill="#04030f", opacity=0.85)
    S.draw(causeway, "causeway")
    S.glow(ci_cx - 56, 502, 44, 40, "#8fe8ff", inner=0.7, power=2.0, opacity=0.68, mode="screen")
    S.glow(ci_cx + 56, 502, 44, 40, "#8fe8ff", inner=0.7, power=2.0, opacity=0.68, mode="screen")
    # brazier reflections
    reflection_streaks(S, S.d, ci_cx - 84, ci_cx - 28, 608, 690, "#9fe8ff", count=10, seed=1024, opacity=0.55, max_len=34, thickness=2.0, blur=2.2, mode="screen", label="brazier_refl_l")
    reflection_streaks(S, S.d, ci_cx + 28, ci_cx + 84, 608, 690, "#9fe8ff", count=10, seed=1025, opacity=0.55, max_len=34, thickness=2.0, blur=2.2, mode="screen", label="brazier_refl_r")

    # ---- shadow mist drifting around the moat & crag base -----------------------------
    def shadow_mist(L):
        rnd2 = random.Random(1031)
        for _ in range(30):
            x = rnd2.uniform(0, W)
            y = rnd2.uniform(566, 626)
            L.ellipse(x, y, rnd2.uniform(70, 190), rnd2.uniform(10, 24), fill=rnd2.choice(["#5a3ac0", "#7a4ae0", "#3a2a8a", "#2a4a9a"]), opacity=rnd2.uniform(0.10, 0.24))
    S.draw(shadow_mist, "shadow_mist", blur=13, mode="screen")
    haze_band(S, 540, 610, "#8a64e8", alpha=0.18, mid=0.5, mode="screen")

    # ---- foreground obsidian rock spikes & flying debris --------------------------------
    def fg_rocks(L):
        # bottom-left jagged obsidian shards
        for pts, col, rimc in [
            ([(-20, 740), (-20, 600), (30, 560), (58, 640), (104, 590), (150, 660), (196, 636), (230, 700), (260, 740)], "#07051a", "#8a6ce8"),
            ([(-10, 610), (30, 564), (16, 640), (-10, 660)], "#2a2066", "#b494ff"),
        ]:
            if col is None:
                continue
            L.poly(pts, fill=col)
        # bottom-right jagged obsidian shards
        L.poly([(1300, 740), (1300, 594), (1258, 560), (1228, 646), (1188, 588), (1148, 664), (1104, 628), (1068, 700), (1040, 740)], fill="#07051a")
        # crystalline rim planes
        L.poly([(-20, 600), (30, 560), (58, 640), (26, 614), (-20, 640)], fill="#2e2270", opacity=0.9)
        L.poly([(30, 560), (58, 640), (46, 610)], fill="#a888ff", opacity=0.55)
        L.poly([(104, 590), (150, 660), (120, 616)], fill="#8a6ce8", opacity=0.45)
        L.poly([(1300, 594), (1258, 560), (1228, 646), (1262, 616), (1300, 634)], fill="#2e2270", opacity=0.9)
        L.poly([(1258, 560), (1228, 646), (1244, 612)], fill="#a888ff", opacity=0.55)
        L.poly([(1188, 588), (1148, 664), (1170, 620)], fill="#8a6ce8", opacity=0.45)
        # glowing rune fissures in foreground rocks
        for (d, sw) in [("M 12 712 L 48 688 L 42 668 L 70 650", 2.4), ("M 1242 712 L 1216 686 L 1224 664 L 1198 644", 2.4), ("M 180 720 L 206 700", 2.0)]:
            L.path(d, fill=None, stroke="#8fe8ff", sw=sw, opacity=0.75)
            L.path(d, fill=None, stroke="#e8fbff", sw=sw * 0.4, opacity=0.85)
    S.draw(fg_rocks, "fg_rocks", blur=0.6)
    # dead trees framing far corners
    def fg_trees(L):
        dead_tree(L, 248, 712, 196, "#06041a", seed=1041, lean=22, branches=6, width=16)
        dead_tree(L, 1050, 716, 170, "#06041a", seed=1042, lean=-18, branches=6, width=14)
    S.draw(fg_trees, "fg_trees")

    # flying debris shards & violet/cyan motes
    def motes(L):
        rnd2 = random.Random(1051)
        for _ in range(80):
            x = rnd2.uniform(14, W - 14)
            y = rnd2.uniform(40, 700)
            r = rnd2.uniform(0.8, 2.8)
            c = rnd2.choice(["#c8a8ff", "#8fe8ff", "#b48cff", "#e8dcff", "#7fd0ff"])
            op = rnd2.uniform(0.3, 0.9)
            L.circle(x, y, r * 2.8, fill=c, opacity=op * 0.2)
            L.circle(x, y, r, fill=c, opacity=op)
        for (x, y, s) in [(330, 330, 6), (952, 328, 5), (420, 300, 4), (900, 420, 4), (120, 470, 4), (1180, 466, 4)]:
            L.poly([(x, y - s * 1.7), (x + s * 0.7, y), (x, y + s * 1.3), (x - s * 0.7, y)], fill="#1c1648", stroke="#b494ff", sw=1.4)
    S.draw(motes, "motes", blur=0.45, mode="screen")

    birds(S, [(360, 196, 8, 0.5), (396, 178, 6, 0.45), (430, 204, 5, 0.55), (980, 250, 7, 0.5), (1014, 234, 5, 0.45), (300, 250, 5, 0.5)], color="#0a0626", opacity=0.8)

    S.glow(mx, my, 360, 240, "#a070ff", inner=0.35, power=2.2, opacity=0.22, mode="screen")
    S.glow(640, 600, 420, 90, "#7a5ce0", inner=0.3, power=2.2, opacity=0.18, mode="screen")
    return S.finish(out("backdrop_shadow_citadel"), vignette=0.66, vig_power=1.9, vig_color="#030210", noise=0.26, seed=20)


REGISTRY = {
    "backdrop_title": backdrop_title,
    "backdrop_border_crossing": backdrop_border_crossing,
    "backdrop_ember_vale": backdrop_ember_vale,
    "backdrop_desert_canyon": backdrop_desert_canyon,
    "backdrop_highland_fortress": backdrop_highland_fortress,
    "backdrop_border_citadel": backdrop_border_citadel,
    "backdrop_frostspire_pass": backdrop_frostspire_pass,
    "backdrop_glacier_keep": backdrop_glacier_keep,
    "backdrop_dusk_marsh": backdrop_dusk_marsh,
    "backdrop_shadow_citadel": backdrop_shadow_citadel,
}


def main(argv):
    names = argv[1:] or list(REGISTRY.keys())
    for n in names:
        if n not in REGISTRY:
            print("unknown backdrop:", n)
            continue
        p = REGISTRY[n]()
        print("wrote", os.path.relpath(p, ROOT))


if __name__ == "__main__":
    main(sys.argv)
