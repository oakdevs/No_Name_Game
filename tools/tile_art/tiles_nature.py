"""tiles_nature.py - organic / natural biome top textures (seamless 512x512).

Generators: plains, forest, desert, water, snow, ice.
Every function writes the final opaque RGB PNG to `out_png` and builds its
intermediate layers inside `tmp` (a per-texture work directory).
"""
from __future__ import annotations

import math
import os
import random

import tilekit as tk
from tilekit import (SIZE, TileLayer, bezier, catmull_rom, clamp, darkenc, hexrgb,
                     lightenc, mixc, mvg_rgba, quad_bezier, smoothstep)


# ============================================================================
# 1. PLAINS - lush stylized grassland
# ============================================================================
def gen_plains(tmp, out_png):
    S = SIZE
    N = S * S
    rng = random.Random(4101)

    # --- base colour field: layered greens with warm/cool drift -----------------
    f_val = tk.fbm(S, 2, 2, octaves=4, gain=0.52, seed=4102)
    f_hue = tk.fbm(S, 3, 3, octaves=3, gain=0.50, seed=4103)
    f_fine = tk.fbm(S, 9, 9, octaves=3, gain=0.55, seed=4104)
    f_micro = tk.fbm(S, 26, 26, octaves=2, gain=0.50, seed=4105)
    field = [clamp(0.50 + (f_val[i] - 0.5) * 0.92 + (f_hue[i] - 0.5) * 0.14
                   + (f_fine[i] - 0.5) * 0.24 + (f_micro[i] - 0.5) * 0.07) for i in range(N)]
    lut_cool = tk.make_lut([
        (0.00, "#27582f"), (0.18, "#326733"), (0.38, "#427c37"),
        (0.56, "#58933b"), (0.74, "#78aa43"), (0.90, "#9bc64d"), (1.00, "#bad868"),
    ])
    lut_warm = tk.make_lut([
        (0.00, "#315f2b"), (0.18, "#42732d"), (0.38, "#598e34"),
        (0.56, "#75a63b"), (0.74, "#95bd44"), (0.90, "#b6d356"), (1.00, "#d2e37a"),
    ])
    rgb = tk.ints_to_bytes(tk.blend_lut(field, lut_cool, lut_warm, f_hue, ratio=1.0))
    cur = tk.rgb_to_png(rgb, tmp, "base")

    # --- layer 1: big soft painterly dabs (mottled paint) ----------------------
    L = TileLayer()
    dab_cols = ["#3a7938", "#48893b", "#5d9a3c", "#78af42", "#93c04c", "#a9cf59", "#bcd96b", "#2f6c37", "#c9df74"]
    for _ in range(74):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(22, 62); ry = rx * rng.uniform(0.45, 0.95)
        col = rng.choice(dab_cols)
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.07, 0.16), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dabs_big.png"), blur=7.5)
    cur = tk.composite(cur, os.path.join(tmp, "dabs_big.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: small soft dirt / bare-earth patches -------------------------
    L = TileLayer()
    patches = [(86, 124, 21), (360, 392, 25), (438, 96, 15)]
    for (px, py, pr) in patches:
        # outer soft blob
        pts = _organic_blob(px, py, pr, 10, rng, wobble=0.34, squash=0.72, angle=rng.uniform(0, 3.14))
        L.poly(pts, "#987c53", 0.66)
        pts2 = _organic_blob(px + rng.uniform(-2, 2), py + rng.uniform(-2, 2), pr * 0.62, 9, rng, wobble=0.30, squash=0.72, angle=rng.uniform(0, 3.14))
        L.poly(pts2, "#b99b6b", 0.60)
        for _ in range(int(pr * 0.22) + 1):
            a = rng.uniform(0, math.tau); r = rng.uniform(0, pr * 0.65)
            sx_ = px + math.cos(a) * r; sy_ = py + math.sin(a) * r * 0.72
            rr = rng.uniform(1.3, 2.8)
            L.ellipse(sx_ + 0.8, sy_ + 1.0, rr * 1.1, rr * 0.75, "#6e5a3c", 0.45)
            L.ellipse(sx_, sy_, rr, rr * 0.72, rng.choice(["#d3bf95", "#c2ac83", "#dfcda8"]), 0.8, rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dirt.png"), blur=1.5)
    cur = tk.composite(cur, os.path.join(tmp, "dirt.png"), os.path.join(tmp, "s2.png"), opacity=0.78)

    # --- layer 3: medium soft mottling dabs ------------------------------------
    L = TileLayer()
    for _ in range(95):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(7, 19); ry = rx * rng.uniform(0.5, 1.0)
        col = rng.choice(["#a6cc58", "#8ebf4b", "#6ea840", "#3f7e39", "#c3dd70", "#57953b"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.08, 0.16), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dabs_small.png"), blur=2.6)
    cur = tk.composite(cur, os.path.join(tmp, "dabs_small.png"), os.path.join(tmp, "s3.png"))

    # --- layer 4: clover patches (subtle round leaflets) -----------------------
    L = TileLayer()
    for _ in range(7):
        ccx, ccy = rng.uniform(0, S), rng.uniform(0, S)
        for _ in range(rng.randint(6, 11)):
            cx = ccx + rng.gauss(0, 11); cy = ccy + rng.gauss(0, 9)
            col = rng.choice(["#4f9442", "#5ea548", "#42853c", "#70b251"])
            for k in range(3):
                a = k * 2.094 + rng.uniform(-0.3, 0.3)
                L.ellipse(cx + math.cos(a) * 1.8, cy + math.sin(a) * 1.8, 1.9, 1.6, col, rng.uniform(0.45, 0.65), rot=math.degrees(a))
    L.render(os.path.join(tmp, "clover.png"), blur=0.4)
    cur = tk.composite(cur, os.path.join(tmp, "clover.png"), os.path.join(tmp, "s4.png"))

    # --- layer 5: grass tufts (fan of curved blade strokes) --------------------
    L = TileLayer()
    dark_blades = ["#2e6431", "#356e33", "#3b7635"]
    tone_sets = [
        ["#4f8f3a", "#5c9c3d", "#6ba844"],          # mid
        ["#6ba844", "#7db44a", "#8fc150"],          # fresh
        ["#8fc150", "#a2cc59", "#b6d965"],          # sunlit
        ["#3d7a37", "#47863a", "#54943d"],          # deep
    ]
    # dark under-layer blades first (soft depth)
    for _ in range(150):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ln = rng.uniform(5, 11)
        ang = -math.pi * 0.5 + rng.uniform(-0.8, 0.8)
        bend = rng.uniform(-0.5, 0.5)
        p0 = (x, y)
        p1 = (x + math.cos(ang + bend * 0.4) * ln * 0.55, y + math.sin(ang + bend * 0.4) * ln * 0.55)
        p2 = (x + math.cos(ang + bend) * ln, y + math.sin(ang + bend) * ln)
        L.stroke(quad_bezier(p0, p1, p2, 4), rng.choice(dark_blades), rng.uniform(1.5, 2.4), rng.uniform(0.35, 0.5))
    L.render(os.path.join(tmp, "blades_dark.png"), blur=0.45)
    cur = tk.composite(cur, os.path.join(tmp, "blades_dark.png"), os.path.join(tmp, "s5a.png"))

    L = TileLayer()
    for _ in range(210):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        tones = rng.choice(tone_sets)
        lean = rng.uniform(-0.25, 0.25)
        for b in range(rng.randint(3, 6)):
            bx = x + rng.uniform(-3.5, 3.5); by = y + rng.uniform(-2.0, 2.0)
            ang = -math.pi * 0.5 + rng.uniform(-0.62, 0.62) + lean
            ln = rng.uniform(7, 16) * (0.8 + 0.25 * rng.random())
            bend = rng.uniform(-0.7, 0.7)
            p0 = (bx, by)
            p1 = (bx + math.cos(ang + bend * 0.5) * ln * 0.55, by + math.sin(ang + bend * 0.5) * ln * 0.55)
            p2 = (bx + math.cos(ang + bend) * ln, by + math.sin(ang + bend) * ln)
            col = rng.choice(tones)
            L.stroke(quad_bezier(p0, p1, p2, 5), col, rng.uniform(1.35, 2.35), rng.uniform(0.5, 0.78))
    # sparse individual blades for fill
    for _ in range(170):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        tones = rng.choice(tone_sets)
        ang = -math.pi * 0.5 + rng.uniform(-0.9, 0.9)
        ln = rng.uniform(5, 11)
        bend = rng.uniform(-0.6, 0.6)
        p0 = (x, y)
        p1 = (x + math.cos(ang + bend * 0.5) * ln * 0.55, y + math.sin(ang + bend * 0.5) * ln * 0.55)
        p2 = (x + math.cos(ang + bend) * ln, y + math.sin(ang + bend) * ln)
        L.stroke(quad_bezier(p0, p1, p2, 4), rng.choice(tones), rng.uniform(1.1, 1.8), rng.uniform(0.3, 0.5))
    L.render(os.path.join(tmp, "blades.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "blades.png"), os.path.join(tmp, "s5.png"))

    # --- layer 6: wildflowers & buds -------------------------------------------
    L = TileLayer()
    flower_types = [
        ("#fff8e6", "#ffd34d"),   # daisy
        ("#ffe36b", "#e89a34"),   # buttercup
        ("#c3dcff", "#fff2c0"),   # forget-me-not
        ("#f6bccb", "#ffe08a"),   # wild clover/pink
        ("#ffffff", "#ffcf4a"),   # white
    ]
    clusters = [(rng.uniform(0, S), rng.uniform(0, S), rng.randint(2, 4)) for _ in range(11)]
    for (ccx, ccy, nfl) in clusters:
        for _ in range(nfl):
            fx = ccx + rng.gauss(0, 20); fy = ccy + rng.gauss(0, 16)
            petal, center = rng.choice(flower_types)
            petals = rng.choice([5, 5, 6])
            pr = rng.uniform(1.65, 2.35)
            off = rng.uniform(1.9, 2.8)
            for k in range(petals):
                a = k * math.tau / petals + rng.uniform(-0.15, 0.15)
                L.ellipse(fx + math.cos(a) * off, fy + math.sin(a) * off, pr, pr * 0.72, petal, 0.95, rot=math.degrees(a))
            L.circle(fx, fy, rng.uniform(1.0, 1.45), center, 0.98)
    # scattered tiny buds
    for _ in range(48):
        fx, fy = rng.uniform(0, S), rng.uniform(0, S)
        col = rng.choice(["#fdf6dc", "#ffe57a", "#cfe2ff", "#fff2b8"])
        L.circle(fx, fy, rng.uniform(0.85, 1.4), col, rng.uniform(0.55, 0.85))
    L.render(os.path.join(tmp, "flowers.png"), blur=0.22)
    cur = tk.composite(cur, os.path.join(tmp, "flowers.png"), os.path.join(tmp, "s6.png"))

    # --- layer 7: gentle sunlit dapples (screen) --------------------------------
    L = TileLayer()
    for _ in range(8):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(45, 95); ry = rx * rng.uniform(0.45, 0.8)
        L.ellipse(cx, cy, rx, ry, "#fff3ad", rng.uniform(0.07, 0.12), rot=rng.uniform(20, 70))
    L.render(os.path.join(tmp, "dapple.png"), blur=17)
    cur = tk.composite(cur, os.path.join(tmp, "dapple.png"), os.path.join(tmp, "s7.png"), mode="screen")

    tk.finish_tile(cur, out_png, tmp, grain_seed=4106, grain_sigma=0.55, grain_strength=0.40,
                   grain_opacity=0.5, brightness=101.0, saturation=104.0)
    return out_png


def _leaf_poly(cx, cy, length, width, rot, curve=0.0, n=7):
    """Pointed almond leaf outline, centred on (cx, cy), long axis rotated by `rot`."""
    ca, sa = math.cos(rot), math.sin(rot)
    top, bot = [], []
    for i in range(1, n):
        t = -1.0 + 2.0 * i / n
        half = width * 0.5 * ((1.0 - t * t) ** 0.62) * (1.0 + 0.22 * t)
        yoff = curve * (1.0 - t * t)
        xs = t * length * 0.5
        top.append((cx + xs * ca - (half + yoff) * sa, cy + xs * sa + (half + yoff) * ca))
        bot.append((cx + xs * ca - (-half + yoff) * sa, cy + xs * sa + (-half + yoff) * ca))
    tip_a = (cx - length * 0.5 * ca, cy - length * 0.5 * sa)
    tip_b = (cx + length * 0.5 * ca, cy + length * 0.5 * sa)
    return [tip_a] + top + [tip_b] + list(reversed(bot))


def _organic_blob(cx, cy, r, n, rng, wobble=0.3, squash=1.0, angle=0.0, samples=6):
    """Closed smooth organic polygon blob."""
    pts = []
    ca, sa = math.cos(angle), math.sin(angle)
    for i in range(n):
        a = i * math.tau / n + rng.uniform(-0.12, 0.12)
        rr = r * (1.0 - wobble * 0.5 + wobble * rng.random())
        x = math.cos(a) * rr; y = math.sin(a) * rr * squash
        pts.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    return catmull_rom(pts, samples_per_seg=samples, closed=True)


# ============================================================================
# 2. FOREST - rich dark forest floor (mossy soil, leaf litter, roots, ferns)
# ============================================================================
def gen_forest(tmp, out_png):
    S = SIZE
    N = S * S
    rng = random.Random(4201)
    f_soil = tk.fbm(S, 2, 2, octaves=4, gain=0.52, seed=4202)
    f_val = tk.fbm(S, 3, 3, octaves=4, gain=0.52, seed=4203)
    f_fine = tk.fbm(S, 11, 11, octaves=3, gain=0.55, seed=4204)
    f_micro = tk.fbm(S, 30, 30, octaves=2, gain=0.5, seed=4205)
    field = [clamp(0.5 + (f_val[i] - 0.5) * 0.82 + (f_soil[i] - 0.5) * 0.22
                   + (f_fine[i] - 0.5) * 0.26 + (f_micro[i] - 0.5) * 0.08) for i in range(N)]
    soil_t = [smoothstep(0.42, 0.64, f_soil[i]) for i in range(N)]
    lut_moss = tk.make_lut([
        (0.00, "#152e1a"), (0.18, "#1e3c1d"), (0.38, "#294d22"),
        (0.56, "#375f27"), (0.74, "#4a742d"), (0.88, "#628837"), (1.00, "#7c9d44"),
    ])
    lut_soil = tk.make_lut([
        (0.00, "#1b1410"), (0.18, "#281f16"), (0.38, "#382b1d"),
        (0.56, "#4a3925"), (0.74, "#5d482e"), (0.88, "#73593a"), (1.00, "#8a6d49"),
    ])
    rgb = tk.ints_to_bytes(tk.blend_lut(field, lut_moss, lut_soil, soil_t, ratio=1.0))
    cur = tk.rgb_to_png(rgb, tmp, "base")

    # --- layer 1: big soft moss / soil / shadow paint dabs ---------------------
    L = TileLayer()
    moss_cols = ["#3c6b2a", "#4c7c2e", "#5f8f34", "#6f9c3a", "#2d5625", "#84a644"]
    soil_cols = ["#3b2d1e", "#4a3825", "#5a452c", "#2b2118", "#6a5132"]
    for _ in range(52):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(24, 64); ry = rx * rng.uniform(0.45, 0.9)
        col = rng.choice(moss_cols if rng.random() < 0.62 else soil_cols)
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.10, 0.22), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dabs_big.png"), blur=8.0)
    cur = tk.composite(cur, os.path.join(tmp, "dabs_big.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: canopy dapple shadows (deep soft pools) ----------------------
    L = TileLayer()
    for _ in range(15):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(34, 86); ry = rx * rng.uniform(0.5, 0.9)
        L.ellipse(cx, cy, rx, ry, rng.choice(["#08130c", "#0b1810", "#0a1a10", "#0e1611"]), rng.uniform(0.26, 0.42), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "shadows.png"), blur=14)
    cur = tk.composite(cur, os.path.join(tmp, "shadows.png"), os.path.join(tmp, "s2.png"))

    # --- layer 3: warm dappled sun spots (clustered, soft) ---------------------
    L = TileLayer()
    for _ in range(9):
        gx, gy = rng.uniform(0, S), rng.uniform(0, S)
        for _ in range(rng.randint(2, 4)):
            cx = gx + rng.gauss(0, 15); cy = gy + rng.gauss(0, 11)
            rx = rng.uniform(7, 18); ry = rx * rng.uniform(0.45, 0.8)
            L.ellipse(cx, cy, rx, ry, rng.choice(["#ffe89a", "#fff0b0", "#e8d27a"]), rng.uniform(0.13, 0.23), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "sunspots.png"), blur=3.2)
    cur = tk.composite(cur, os.path.join(tmp, "sunspots.png"), os.path.join(tmp, "s3.png"), mode="screen")

    # --- layer 4: small paint dabs (moss clusters / soil flecks) ---------------
    L = TileLayer()
    for _ in range(85):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(6, 17); ry = rx * rng.uniform(0.5, 0.95)
        col = rng.choice(["#5d9035", "#74a13c", "#4a7b2e", "#3a6027", "#7f9f3f", "#54412a", "#3d2f20"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.10, 0.2), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dabs_small.png"), blur=2.8)
    cur = tk.composite(cur, os.path.join(tmp, "dabs_small.png"), os.path.join(tmp, "s4.png"))

    # --- layer 5: gnarled roots -------------------------------------------------
    L = TileLayer()
    roots = []
    for r_i in range(6):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        n_seg = rng.randint(6, 9)
        seg_len = rng.uniform(18, 28)
        for k in range(n_seg):
            ang += rng.uniform(-0.55, 0.55)
            x += math.cos(ang) * seg_len
            y += math.sin(ang) * seg_len
            pts.append((x, y))
        smooth = catmull_rom(pts, samples_per_seg=7)
        roots.append((smooth, rng.uniform(7.5, 11.0), rng.choice([True, False])))
    for smooth, w0, rev in roots:
        pts = list(reversed(smooth)) if rev else smooth
        m = len(pts)
        # soft shadow pass
        for i in range(m - 1):
            t = i / max(1, m - 2)
            w = w0 * (1.0 - t * 0.78) + 1.2
            a = (pts[i][0] + 2.4, pts[i][1] + 3.2); b = (pts[i + 1][0] + 2.4, pts[i + 1][1] + 3.2)
            L.stroke([a, b], "#0d0a07", w + 2.8, 0.55)
        # main bark body
        for i in range(m - 1):
            t = i / max(1, m - 2)
            w = w0 * (1.0 - t * 0.80) + 1.0
            L.stroke([pts[i], pts[i + 1]], rng.choice(["#553d26", "#5e442b", "#4b3521"]), w, 0.94)
        # top-left highlight strip
        for i in range(m - 1):
            t = i / max(1, m - 2)
            w = w0 * (1.0 - t * 0.80) + 1.0
            a = (pts[i][0] - w * 0.20, pts[i][1] - w * 0.28); b = (pts[i + 1][0] - w * 0.20, pts[i + 1][1] - w * 0.28)
            L.stroke([a, b], "#a8875c", max(0.8, w * 0.28), 0.52 * (1.0 - 0.4 * t))
        # moss draping on some root segments
        if rng.random() < 0.7:
            for i in range(m - 1):
                t = i / max(1, m - 2)
                if 0.12 < t < 0.55 and rng.random() < 0.55:
                    w = w0 * (1.0 - t * 0.80) + 1.0
                    L.stroke([(pts[i][0] - w * 0.05, pts[i][1] - w * 0.42), (pts[i + 1][0] - w * 0.05, pts[i + 1][1] - w * 0.42)],
                             rng.choice(["#5c8836", "#6d9a3f", "#4e7a31"]), max(1.4, w * 0.42), 0.5)
        # rootlets branching off
        for b_i in range(3):
            idx = rng.randint(int(m * 0.25), int(m * 0.8))
            bx, by = pts[idx]
            ba = rng.uniform(0, math.tau)
            bl = rng.uniform(14, 34)
            bp = [(bx, by), (bx + math.cos(ba) * bl * 0.5, by + math.sin(ba) * bl * 0.5 + rng.uniform(-5, 5)),
                  (bx + math.cos(ba + rng.uniform(-0.6, 0.6)) * bl, by + math.sin(ba + rng.uniform(-0.6, 0.6)) * bl)]
            sm = quad_bezier(bp[0], bp[1], bp[2], 8)
            for i in range(len(sm) - 1):
                t = i / max(1, len(sm) - 2)
                w = 3.6 * (1.0 - t * 0.8) + 0.8
                L.stroke([(sm[i][0] + 1.5, sm[i][1] + 2.0), (sm[i + 1][0] + 1.5, sm[i + 1][1] + 2.0)], "#0d0a07", w + 2.0, 0.45)
                L.stroke([sm[i], sm[i + 1]], "#543c26", w, 0.9)
    L.render(os.path.join(tmp, "roots.png"), blur=0.45)
    cur = tk.composite(cur, os.path.join(tmp, "roots.png"), os.path.join(tmp, "s5.png"))

    # --- layer 6: pebbles & tiny stones on soil ---------------------------------
    L = TileLayer()
    for _ in range(38):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        if soil_t[int(cy) % S * S + int(cx) % S] < 0.3:
            continue
        rx = rng.uniform(1.8, 4.6); ry = rx * rng.uniform(0.6, 0.85)
        L.ellipse(cx + 1.0, cy + 1.3, rx * 1.08, ry * 1.05, "#0d0a07", 0.5)
        L.ellipse(cx, cy, rx, ry, rng.choice(["#7c776c", "#8d8779", "#6c675f", "#9a917f"]), 0.9, rot=rng.uniform(0, 180))
        L.ellipse(cx - rx * 0.25, cy - ry * 0.3, rx * 0.45, ry * 0.38, "#c7c0ad", 0.55)
    L.render(os.path.join(tmp, "pebbles.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "pebbles.png"), os.path.join(tmp, "s6.png"))

    # --- layer 6b: small fallen twigs -------------------------------------------
    L = TileLayer()
    for _ in range(20):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau); ln = rng.uniform(10, 26)
        ang2 = ang + rng.uniform(-0.35, 0.35)
        p2 = (x + math.cos(ang2) * ln, y + math.sin(ang2) * ln)
        L.stroke([(x + 1.2, y + 1.6), (p2[0] + 1.2, p2[1] + 1.6)], "#0d0a07", 2.6, 0.42)
        L.stroke([(x, y), (x + math.cos(ang) * ln * 0.5 + rng.uniform(-2, 2), y + math.sin(ang) * ln * 0.5 + rng.uniform(-2, 2)), p2],
                 rng.choice(["#5b4129", "#6a4c30", "#4e3822"]), 2.0, 0.85)
    L.render(os.path.join(tmp, "twigs.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "twigs.png"), os.path.join(tmp, "s6b.png"))

    # --- layer 7: leaf litter (autumn browns / rust / olive) -------------------
    leaf_cols = ["#87582d", "#966030", "#a36d36", "#7a512a", "#6a4a28", "#5c6a2e", "#8f5730",
                 "#70482a", "#b07c40", "#7d6a31", "#9a5a30", "#4e3a22"]
    L = TileLayer()
    for _ in range(250):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        st = soil_t[int(cy) % S * S + int(cx) % S]
        if rng.random() > 0.16 + st * 0.84:
            continue
        big = rng.random() < 0.18
        length = rng.uniform(15.0, 22.0) if big else rng.uniform(8.5, 14.5)
        width = length * rng.uniform(0.40, 0.56)
        rot = rng.uniform(0, math.tau)
        curve = rng.uniform(-0.18, 0.18) * width
        col = rng.choice(leaf_cols)
        poly = _leaf_poly(cx + 1.1, cy + 1.4, length, width, rot, curve)
        L.poly(poly, "#0c0906", 0.42)
        poly = _leaf_poly(cx, cy, length, width, rot, curve)
        L.poly(poly, col, rng.uniform(0.7, 0.92))
        # lighter inner blade + midrib + tiny stem
        L.ellipse(cx, cy, length * 0.30, width * 0.20, lightenc(col, 0.24), 0.42, rot=math.degrees(rot))
        ca, sa = math.cos(rot), math.sin(rot)
        L.line(cx - ca * length * 0.40, cy - sa * length * 0.40, cx + ca * length * 0.38, cy + sa * length * 0.38,
               darkenc(col, 0.28), 0.75, 0.5)
        L.line(cx - ca * length * 0.50, cy - sa * length * 0.50, cx - ca * (length * 0.5 + 2.4), cy - sa * (length * 0.5 + 2.4),
               darkenc(col, 0.35), 0.9, 0.65)
    L.render(os.path.join(tmp, "leaves.png"), blur=0.25)
    cur = tk.composite(cur, os.path.join(tmp, "leaves.png"), os.path.join(tmp, "s7.png"))

    # --- layer 8: delicate ferns & ground plants --------------------------------
    L = TileLayer()
    for _ in range(15):
        bx, by = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(-math.pi, 0.0) + rng.uniform(-0.3, 0.3)  # fan upward-ish
        ln = rng.uniform(26, 40)
        bend = rng.uniform(-0.55, 0.55)
        p1 = (bx + math.cos(ang + bend * 0.35) * ln * 0.55, by + math.sin(ang + bend * 0.35) * ln * 0.55)
        p2 = (bx + math.cos(ang + bend) * ln, by + math.sin(ang + bend) * ln)
        base_col = rng.choice(["#467534", "#51843a", "#497b36", "#588b3c", "#416f30"])
        n_st = 9

        def _stem_pt(t):
            mt = 1.0 - t
            return (mt * mt * bx + 2 * mt * t * p1[0] + t * t * p2[0],
                    mt * mt * by + 2 * mt * t * p1[1] + t * t * p2[1])

        # leaflet shadow pass, then rib, then slender leaflets
        for side in (-1, 1):
            for k in range(n_st):
                t = 0.18 + 0.78 * k / (n_st - 1)
                sx, sy = _stem_pt(t)
                tx = 2 * (1 - t) * (p1[0] - bx) + 2 * t * (p2[0] - p1[0])
                ty = 2 * (1 - t) * (p1[1] - by) + 2 * t * (p2[1] - p1[1])
                tl = math.hypot(tx, ty) or 1.0
                tx /= tl; ty /= tl
                nx, ny = -ty * side, tx * side
                dx = tx * 0.42 + nx * 0.92; dy = ty * 0.42 + ny * 0.92
                dl = math.hypot(dx, dy) or 1.0
                dx /= dl; dy /= dl
                ll = (3.2 + 7.4 * math.sin(math.pi * (0.10 + 0.82 * t))) * rng.uniform(0.9, 1.1)
                lrot = math.degrees(math.atan2(dy, dx))
                L.ellipse(sx + dx * ll * 0.5 + 1.6, sy + dy * ll * 0.5 + 2.2, ll * 0.55, 1.6, "#0b140b", 0.40, rot=lrot)
        for si in range(12):
            a = _stem_pt(si / 12.0); b = _stem_pt((si + 1) / 12.0)
            L.stroke([(a[0] + 1.6, a[1] + 2.2), (b[0] + 1.6, b[1] + 2.2)], "#0b140b", 2.0, 0.35)
        for si in range(12):
            a = _stem_pt(si / 12.0); b = _stem_pt((si + 1) / 12.0)
            L.stroke([a, b], darkenc(base_col, 0.22), 1.7, 0.92)
        for side in (-1, 1):
            for k in range(n_st):
                t = 0.18 + 0.78 * k / (n_st - 1)
                sx, sy = _stem_pt(t)
                tx = 2 * (1 - t) * (p1[0] - bx) + 2 * t * (p2[0] - p1[0])
                ty = 2 * (1 - t) * (p1[1] - by) + 2 * t * (p2[1] - p1[1])
                tl = math.hypot(tx, ty) or 1.0
                tx /= tl; ty /= tl
                nx, ny = -ty * side, tx * side
                dx = tx * 0.42 + nx * 0.92; dy = ty * 0.42 + ny * 0.92
                dl = math.hypot(dx, dy) or 1.0
                dx /= dl; dy /= dl
                ll = (3.2 + 7.4 * math.sin(math.pi * (0.10 + 0.82 * t))) * rng.uniform(0.9, 1.1)
                lrot = math.degrees(math.atan2(dy, dx))
                col = lightenc(base_col, 0.01 + 0.12 * t + rng.uniform(-0.05, 0.05))
                L.ellipse(sx + dx * ll * 0.5, sy + dy * ll * 0.5, ll * 0.55, 1.35, col, 0.86, rot=lrot)
    L.render(os.path.join(tmp, "ferns.png"), blur=0.28)
    cur = tk.composite(cur, os.path.join(tmp, "ferns.png"), os.path.join(tmp, "s8.png"))

    # --- layer 9: tiny mushrooms ------------------------------------------------
    L = TileLayer()
    for _ in range(9):
        mx, my = rng.uniform(0, S), rng.uniform(0, S)
        if soil_t[int(my) % S * S + int(mx) % S] < 0.35:
            continue
        red = rng.random() < 0.35
        capw = rng.uniform(2.8, 4.6)
        L.ellipse(mx + 0.8, my + 2.4, capw * 1.15, capw * 0.55, "#0c0906", 0.5)
        L.line(mx - 0.2, my, mx + 0.2, my + 2.6, "#d9cdb4", 1.5, 0.9)
        capc = "#c4563a" if red else "#cbb48f"
        L.ellipse(mx, my - 0.4, capw, capw * 0.62, capc, 0.95)
        L.ellipse(mx - capw * 0.25, my - capw * 0.40, capw * 0.45, capw * 0.22, lightenc(capc, 0.35), 0.7)
        if red:
            for _k in range(2):
                L.circle(mx + rng.uniform(-capw * 0.45, capw * 0.45), my - 0.6 + rng.uniform(-1.2, 0.8), 0.7, "#f7ecd8", 0.9)
    L.render(os.path.join(tmp, "mushrooms.png"), blur=0.25)
    cur = tk.composite(cur, os.path.join(tmp, "mushrooms.png"), os.path.join(tmp, "s9.png"))

    # --- layer 10: floating warm motes of light (very soft) --------------------
    L = TileLayer()
    for _ in range(10):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(36, 78); ry = rx * rng.uniform(0.4, 0.75)
        L.ellipse(cx, cy, rx, ry, "#d9e88a", rng.uniform(0.035, 0.075), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "haze.png"), blur=15)
    cur = tk.composite(cur, os.path.join(tmp, "haze.png"), os.path.join(tmp, "s10.png"), mode="screen")

    tk.finish_tile(cur, out_png, tmp, grain_seed=4206, grain_sigma=0.55, grain_strength=0.40,
                   grain_opacity=0.5, brightness=102.0, saturation=103.0)
    return out_png


# ============================================================================
# 3. DESERT - sun-warmed rippled sand with dune swells, pebbles, cracked earth
# ============================================================================
def _trace_contour(hfield, S, x, y, steps, step_len, sign=1.0):
    """Follow a contour of the periodic height field from (x, y) for `steps` steps
    forward and `steps//2` backwards (so the stroke is centred on the start point)."""
    def step(px, py, sgn):
        xi = int(px) % S; yi = int(py) % S
        gx = hfield[yi * S + (xi + 1) % S] - hfield[yi * S + (xi - 1) % S]
        gy = hfield[((yi + 1) % S) * S + xi] - hfield[((yi - 1) % S) * S + xi]
        gl = math.hypot(gx, gy) or 1e-6
        return px + (-gy / gl) * step_len * sgn, py + (gx / gl) * step_len * sgn

    fwd = [(x, y)]
    fx, fy = x, y
    for _ in range(steps):
        fx, fy = step(fx, fy, sign)
        fwd.append((fx, fy))
    bwd = []
    bx, by = x, y
    for _ in range(max(1, steps // 2)):
        bx, by = step(bx, by, -sign)
        bwd.append((bx, by))
    return list(reversed(bwd)) + fwd


def _apply_crack_patch(rgb, S, cx, cy, rx_, ry_, rot, seed, plate_lo, plate_hi, crack_col,
                       strength=0.85, nx=11, ny=11, warp_amp=7.0, noise_field=None):
    """Blend a small Voronoi dry-mud / cracked-earth patch into RGB (list of ints)."""
    ca, sa = math.cos(rot), math.sin(rot)

    def gate(x, y):
        dx = x - cx; dy = y - cy
        if dx > S / 2: dx -= S
        elif dx < -S / 2: dx += S
        if dy > S / 2: dy -= S
        elif dy < -S / 2: dy += S
        u = dx * ca + dy * sa; v = -dx * sa + dy * ca
        return (u / rx_) ** 2 + (v / ry_) ** 2 < 1.35 * 1.35

    wx = wy = None
    if warp_amp:
        fa = tk.fbm(S, 6, 6, octaves=2, gain=0.5, seed=seed + 11)
        fb = tk.fbm(S, 6, 6, octaves=2, gain=0.5, seed=seed + 12)
        wx = [(v - 0.5) * 2.0 * warp_amp for v in fa]
        wy = [(v - 0.5) * 2.0 * warp_amp for v in fb]
    cid, d1, d2, ddx, ddy = tk.voronoi(S, nx, ny, seed, jitter=0.9, wx=wx, wy=wy, power=1.7, gate=gate)
    lo = hexrgb(plate_lo); hi = hexrgb(plate_hi); cr = hexrgb(crack_col)
    for y in range(S):
        row = y * S
        for x in range(S):
            i = row + x
            if cid[i] < 0:
                continue
            dx = x - cx; dy = y - cy
            if dx > S / 2: dx -= S
            elif dx < -S / 2: dx += S
            if dy > S / 2: dy -= S
            elif dy < -S / 2: dy += S
            u = dx * ca + dy * sa; v = -dx * sa + dy * ca
            rn = math.sqrt((u / rx_) ** 2 + (v / ry_) ** 2)
            nz = (noise_field[i] - 0.5) * 0.55 if noise_field is not None else 0.0
            m = smoothstep(1.0, 0.62, rn + nz)
            if m <= 0.0:
                continue
            d_edge = (d2[i] - d1[i] + 1e-4) * 0.5
            crack = 1.0 - smoothstep(0.85, 2.7, d_edge)
            bevel = smoothstep(1.4, 5.5, d_edge)
            t = (0.25 + 0.75 * tk.hash01(cid[i], seed)) * (0.90 + 0.16 * bevel)
            t = clamp(t)
            pr = lo[0] + (hi[0] - lo[0]) * t
            pg = lo[1] + (hi[1] - lo[1]) * t
            pb = lo[2] + (hi[2] - lo[2]) * t
            # warm sunlit lip right beside the crack
            lip = smoothstep(2.0, 3.6, d_edge) * (1.0 - smoothstep(3.6, 6.0, d_edge))
            pr += 14.0 * lip; pg += 11.0 * lip; pb += 6.0 * lip
            pr += (cr[0] - pr) * crack; pg += (cr[1] - pg) * crack; pb += (cr[2] - pb) * crack
            k = m * strength
            j = i * 3
            rgb[j] = int(rgb[j] + (pr - rgb[j]) * k)
            rgb[j + 1] = int(rgb[j + 1] + (pg - rgb[j + 1]) * k)
            rgb[j + 2] = int(rgb[j + 2] + (pb - rgb[j + 2]) * k)


def gen_desert(tmp, out_png):
    S = SIZE
    N = S * S
    rng = random.Random(4301)
    f_dune = tk.fbm(S, 2, 2, octaves=3, gain=0.52, seed=4302)
    f_warp = tk.fbm(S, 2, 3, octaves=3, gain=0.55, seed=4303)
    f_amp = tk.fbm(S, 2, 2, octaves=2, gain=0.5, seed=4304)
    f_grain = tk.fbm(S, 36, 36, octaves=2, gain=0.5, seed=4305)
    f_patch = tk.fbm(S, 3, 3, octaves=3, gain=0.5, seed=4306)

    # wind-ripple wave vector (integer wave counts -> periodic)
    k1, k2 = 9, 4
    hfield = [0.0] * N
    for y in range(S):
        for x in range(S):
            i = y * S + x
            phase = math.tau * (k1 * x + k2 * y) / S + (f_warp[i] - 0.5) * 8.6
            amp = 0.35 + 1.0 * f_amp[i]
            r1 = math.sin(phase) + 0.30 * math.sin(2.0 * phase + 0.7)
            r2 = math.sin(2.0 * phase + 1.9 + (f_grain[i] - 0.5) * 2.2)
            h = (0.50
                 + 0.215 * r1 * amp
                 + 0.045 * r2 * amp
                 + 0.30 * (f_dune[i] - 0.5)
                 + 0.05 * (f_grain[i] - 0.5))
            hfield[i] = clamp(h)

    lut = tk.make_lut([
        (0.00, "#96653e"), (0.14, "#ac7a49"), (0.30, "#c08e55"),
        (0.46, "#d1a061"), (0.62, "#deb06c"), (0.78, "#e9be7b"),
        (0.90, "#f0cd8d"), (1.00, "#f6d99c"),
    ])
    rgb = tk.map_lut(hfield, lut)

    # cracked earth patches blended into base
    _apply_crack_patch(rgb, S, 128, 348, 56, 36, -0.35, 4310, "#b07e4c", "#dcb176", "#7a5435",
                       strength=0.92, nx=13, ny=13, noise_field=f_patch)
    _apply_crack_patch(rgb, S, 396, 136, 43, 28, 0.5, 4320, "#b58452", "#e0b57a", "#7e5838",
                       strength=0.88, nx=13, ny=13, noise_field=f_patch)
    cur = tk.rgb_to_png(tk.ints_to_bytes(rgb), tmp, "base")

    # --- layer 1: broad soft sand tonal dabs --------------------------------
    L = TileLayer()
    for _ in range(60):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(28, 70); ry = rx * rng.uniform(0.3, 0.55)
        col = rng.choice(["#f3d291", "#e8bd7a", "#d3a263", "#f7dca2", "#c4915a", "#e2b371"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.07, 0.15), rot=rng.uniform(100, 130))
    L.render(os.path.join(tmp, "dabs.png"), blur=9.0)
    cur = tk.composite(cur, os.path.join(tmp, "dabs.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: painterly ripple strokes that follow computed crests/troughs
    hs = sorted(hfield)
    thr_hi = hs[int(N * 0.80)]
    thr_lo = hs[int(N * 0.16)]
    L = TileLayer()
    tries = 0
    n_crest = 0
    while n_crest < 105 and tries < 6000:
        tries += 1
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        if hfield[int(y) % S * S + int(x) % S] < thr_hi:
            continue
        pts = _trace_contour(hfield, S, x, y, rng.randint(3, 7), 2.6, sign=rng.choice([-1.0, 1.0]))
        L.stroke(pts, rng.choice(["#fff0c0", "#fdf1c9", "#ffe9ae"]), rng.uniform(1.3, 2.5), rng.uniform(0.20, 0.38))
        n_crest += 1
    L.render(os.path.join(tmp, "crests.png"), blur=0.85)
    cur = tk.composite(cur, os.path.join(tmp, "crests.png"), os.path.join(tmp, "s2.png"))

    L = TileLayer()
    tries = 0
    n_trough = 0
    while n_trough < 78 and tries < 6000:
        tries += 1
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        if hfield[int(y) % S * S + int(x) % S] > thr_lo:
            continue
        pts = _trace_contour(hfield, S, x, y, rng.randint(3, 6), 2.8, sign=rng.choice([-1.0, 1.0]))
        L.stroke(pts, rng.choice(["#9a6a42", "#a57448", "#8f6040"]), rng.uniform(1.8, 3.2), rng.uniform(0.16, 0.28))
        n_trough += 1
    L.render(os.path.join(tmp, "troughs.png"), blur=1.1)
    cur = tk.composite(cur, os.path.join(tmp, "troughs.png"), os.path.join(tmp, "s3.png"))

    # --- layer 3: subtle fine wind lines (short light dashes) ------------------
    L = TileLayer()
    for _ in range(120):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ln = rng.uniform(8, 22)
        ang = math.radians(114.0) + rng.uniform(-0.25, 0.25)
        bend = rng.uniform(-3, 3)
        p1 = (x + math.cos(ang) * ln * 0.5 - math.sin(ang) * bend, y + math.sin(ang) * ln * 0.5 + math.cos(ang) * bend)
        p2 = (x + math.cos(ang) * ln, y + math.sin(ang) * ln)
        L.stroke(quad_bezier((x, y), p1, p2, 4), rng.choice(["#f8e2ae", "#fff0c8"]), rng.uniform(1.0, 1.7), rng.uniform(0.16, 0.3))
    L.render(os.path.join(tmp, "windlines.png"), blur=0.7)
    cur = tk.composite(cur, os.path.join(tmp, "windlines.png"), os.path.join(tmp, "s4.png"))

    # --- layer 4: pebbles & small stones (clustered) ---------------------------
    L = TileLayer()
    clusters = [(rng.uniform(0, S), rng.uniform(0, S), rng.randint(4, 8)) for _ in range(7)]
    for (ccx, ccy, n) in clusters:
        for _ in range(n):
            cx = ccx + rng.gauss(0, 17); cy = ccy + rng.gauss(0, 12)
            rx = rng.uniform(2.0, 4.8); ry = rx * rng.uniform(0.55, 0.8)
            rot = rng.uniform(0, 180)
            L.ellipse(cx + 1.4, cy + 1.8, rx * 1.15, ry * 1.1, "#7d5535", 0.5, rot=rot)
            col = rng.choice(["#c2a884", "#ad9270", "#d2ba95", "#967e66", "#b89a78", "#8f7a68"])
            L.ellipse(cx, cy, rx, ry, col, 0.92, rot=rot)
            L.ellipse(cx - rx * 0.25, cy - ry * 0.3, rx * 0.5, ry * 0.4, lightenc(col, 0.35), 0.6, rot=rot)
    # a scatter of tiny grains
    for _ in range(110):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        L.circle(cx, cy, rng.uniform(0.7, 1.5), rng.choice(["#b08d68", "#967858", "#d9bd92", "#f4dfb2"]), rng.uniform(0.3, 0.55))
    L.render(os.path.join(tmp, "pebbles.png"), blur=0.35)
    cur = tk.composite(cur, os.path.join(tmp, "pebbles.png"), os.path.join(tmp, "s5.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=4307, grain_sigma=0.55, grain_strength=0.38,
                   grain_opacity=0.5, brightness=99.0, saturation=107.0)
    return out_png


# ============================================================================
# 4. WATER - stylized deep teal water with painterly caustics, ripples, glints
# ============================================================================
def gen_water(tmp, out_png):
    S = SIZE
    N = S * S
    rng = random.Random(4401)
    f_depth = tk.fbm(S, 2, 2, octaves=3, gain=0.5, seed=4402)
    f_net = tk.fbm(S, 2, 3, octaves=3, gain=0.5, seed=4403)
    f_net2 = tk.fbm(S, 3, 2, octaves=3, gain=0.5, seed=4404)
    f_fine = tk.fbm(S, 18, 18, octaves=2, gain=0.5, seed=4405)

    # domain warp fields for organic caustic cell walls
    wa1 = tk.fbm(S, 2, 2, octaves=3, gain=0.55, seed=4410)
    wb1 = tk.fbm(S, 3, 3, octaves=3, gain=0.55, seed=4411)
    wx1 = [(v - 0.5) * 62.0 for v in wa1]
    wy1 = [(v - 0.5) * 62.0 for v in wb1]
    wa2 = tk.fbm(S, 3, 2, octaves=3, gain=0.55, seed=4412)
    wb2 = tk.fbm(S, 2, 3, octaves=3, gain=0.55, seed=4413)
    wx2 = [(v - 0.5) * 46.0 for v in wa2]
    wy2 = [(v - 0.5) * 46.0 for v in wb2]
    cid_a, d1a, d2a, _, _ = tk.voronoi(S, 7, 7, 4420, jitter=0.9, wx=wx1, wy=wy1, power=1.8)
    cid_b, d1b, d2b, _, _ = tk.voronoi(S, 12, 12, 4421, jitter=0.95, wx=wx2, wy=wy2, power=2.0)

    lut = tk.make_lut([
        (0.00, "#04203c"), (0.14, "#073252"), (0.30, "#0a4869"),
        (0.48, "#0f6485"), (0.66, "#18849e"), (0.82, "#2a9fb0"), (1.00, "#4dc3c8"),
    ])
    caustic_col = hexrgb("#c4fbf2")

    # wave interference phase fields (two crossing directions, periodic)
    def wave(x, y, kx, ky, ph):
        return math.sin(math.tau * (kx * x + ky * y) / S + ph)

    field = [0.0] * N
    base_rgb = [0.0] * (N * 3)
    for y in range(S):
        for x in range(S):
            i = y * S + x
            w = 0.5 * (wave(x, y, 5, 2, 0.4) + wave(x, y, 3, -4, 1.7)) * (0.35 + 0.3 * f_depth[i])
            v = clamp(0.44 + 0.34 * (f_depth[i] - 0.5) + 0.055 * w + 0.07 * (f_fine[i] - 0.5))
            field[i] = v
            lutc = lut[int(v * 255 + 0.5)]
            base_rgb[i * 3] = float(lutc[0]); base_rgb[i * 3 + 1] = float(lutc[1]); base_rgb[i * 3 + 2] = float(lutc[2])

    for i in range(N):
        de_a = (d2a[i] - d1a[i] + 1e-4) * 0.5
        de_b = (d2b[i] - d1b[i] + 1e-4) * 0.5
        core_a = math.exp(-(de_a / 2.9) ** 2)
        wide_a = math.exp(-(de_a / 8.5) ** 2)
        netmod = 0.16 + 0.84 * smoothstep(0.35, 0.63, f_net[i])
        ca = (core_a * 0.64 + wide_a * 0.18) * netmod
        core_b = math.exp(-(de_b / 2.2) ** 2)
        wide_b = math.exp(-(de_b / 6.0) ** 2)
        netmod2 = 0.14 + 0.86 * smoothstep(0.37, 0.65, f_net2[i])
        cb = (core_b * 0.40 + wide_b * 0.12) * netmod2
        a = clamp(ca + cb, 0.0, 0.80)
        j = i * 3
        base_rgb[j] += (caustic_col[0] - base_rgb[j]) * a
        base_rgb[j + 1] += (caustic_col[1] - base_rgb[j + 1]) * a
        base_rgb[j + 2] += (caustic_col[2] - base_rgb[j + 2]) * a

    rgb = [int(clamp(v, 0, 255)) for v in base_rgb]
    cur = tk.rgb_to_png(tk.ints_to_bytes(rgb), tmp, "base")

    # --- layer 1: deep soft swells (dark & bright painterly patches) ------------
    L = TileLayer()
    for _ in range(46):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(26, 70); ry = rx * rng.uniform(0.35, 0.65)
        col = rng.choice(["#062a47", "#083a5c", "#0d5476", "#17809a", "#052540", "#2196aa"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.10, 0.20), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "swells.png"), blur=9.0)
    cur = tk.composite(cur, os.path.join(tmp, "swells.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: dark ripple troughs (painterly curved strokes) ---------------
    L = TileLayer()
    for _ in range(60):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(-0.45, 0.45) + rng.choice([0.0, 0.45, -0.4])
        ln = rng.uniform(20, 52)
        bend = rng.uniform(-10, 10)
        p1 = (x + math.cos(ang) * ln * 0.5 - math.sin(ang) * bend, y + math.sin(ang) * ln * 0.5 + math.cos(ang) * bend)
        p2 = (x + math.cos(ang) * ln, y + math.sin(ang) * ln)
        L.stroke(quad_bezier((x, y), p1, p2, 8), rng.choice(["#04213c", "#062c4b", "#052744"]), rng.uniform(2.0, 4.2), rng.uniform(0.14, 0.26))
    L.render(os.path.join(tmp, "troughs.png"), blur=1.6)
    cur = tk.composite(cur, os.path.join(tmp, "troughs.png"), os.path.join(tmp, "s2.png"))

    # --- layer 3: bright ripple crests (soft glow + crisp core) -----------------
    Lg = TileLayer()
    Lc = TileLayer()
    crest_cols = ["#8ee9e2", "#7fe2dd", "#a6f2ea", "#6ad9d8", "#c0f8f0"]
    for _ in range(86):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(-0.5, 0.5) + rng.choice([0.0, 0.5, -0.45])
        ln = rng.uniform(16, 46)
        bend = rng.uniform(-9, 9)
        p1 = (x + math.cos(ang) * ln * 0.5 - math.sin(ang) * bend, y + math.sin(ang) * ln * 0.5 + math.cos(ang) * bend)
        p2 = (x + math.cos(ang) * ln, y + math.sin(ang) * ln)
        pts = quad_bezier((x, y), p1, p2, 8)
        col = rng.choice(crest_cols)
        sw = rng.uniform(1.5, 3.0)
        op = rng.uniform(0.30, 0.58)
        Lg.stroke(pts, col, sw * 2.6, op * 0.55)
        Lc.stroke(pts, lightenc(col, 0.18), sw * 0.75, op)
        # small secondary fork stroke
        fx, fy = pts[-1]
        fa = ang + rng.choice([-1.0, 1.0]) * rng.uniform(0.3, 0.7)
        fl = rng.uniform(6, 14)
        Lc.stroke([(fx, fy), (fx + math.cos(fa) * fl, fy + math.sin(fa) * fl)], lightenc(col, 0.22), sw * 0.55, op * 0.8)
    Lg.render(os.path.join(tmp, "crest_glow.png"), blur=3.2)
    cur = tk.composite(cur, os.path.join(tmp, "crest_glow.png"), os.path.join(tmp, "s3a.png"), mode="screen")
    Lc.render(os.path.join(tmp, "crest_core.png"), blur=0.45)
    cur = tk.composite(cur, os.path.join(tmp, "crest_core.png"), os.path.join(tmp, "s3b.png"))

    # --- layer 4: foam flecks, bubbles & sparkle glints -------------------------
    L = TileLayer()
    for _ in range(16):
        gx, gy = rng.uniform(0, S), rng.uniform(0, S)
        for _ in range(rng.randint(2, 5)):
            fx = gx + rng.gauss(0, 9); fy = gy + rng.gauss(0, 5)
            ln = rng.uniform(4, 11)
            ang = rng.uniform(-0.35, 0.35)
            L.stroke([(fx, fy), (fx + math.cos(ang) * ln, fy + math.sin(ang) * ln)], "#e8fffb", rng.uniform(1.2, 2.0), rng.uniform(0.35, 0.6))
    for _ in range(85):
        fx, fy = rng.uniform(0, S), rng.uniform(0, S)
        L.circle(fx, fy, rng.uniform(0.8, 1.9), rng.choice(["#d9fdf8", "#ffffff", "#aef3ec"]), rng.uniform(0.35, 0.7))
    L.render(os.path.join(tmp, "foam.png"), blur=0.4)
    cur = tk.composite(cur, os.path.join(tmp, "foam.png"), os.path.join(tmp, "s4.png"))

    Lg = TileLayer()
    Ls = TileLayer()
    for _ in range(34):
        fx, fy = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(1.6, 3.8)
        Lg.circle(fx, fy, r * 2.4, "#d6fbf7", 0.30)
        Ls.sparkle(fx, fy, r, "#f4fffd", rng.uniform(0.7, 0.95), width=max(0.5, r * 0.2), diamond=True)
    Lg.render(os.path.join(tmp, "glint_glow.png"), blur=2.2)
    cur = tk.composite(cur, os.path.join(tmp, "glint_glow.png"), os.path.join(tmp, "s5a.png"), mode="screen")
    Ls.render(os.path.join(tmp, "glints.png"), blur=0.25)
    cur = tk.composite(cur, os.path.join(tmp, "glints.png"), os.path.join(tmp, "s5b.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=4406, grain_sigma=0.5, grain_strength=0.34,
                   grain_opacity=0.45, brightness=100.0, saturation=107.0)
    return out_png


# ============================================================================
# 5. SNOW - soft pale snow drifts, blue shadows, sparkle glints, exposed rock/ice
# ============================================================================
def gen_snow(tmp, out_png):
    S = SIZE
    N = S * S
    rng = random.Random(4501)
    f_swell = tk.fbm(S, 2, 2, octaves=3, gain=0.5, seed=4502)
    f_warp = tk.fbm(S, 2, 2, octaves=3, gain=0.55, seed=4503)
    f_amp = tk.fbm(S, 2, 2, octaves=2, gain=0.5, seed=4504)
    f_drift = tk.fbm(S, 2, 6, octaves=3, gain=0.5, seed=4505)
    f_fine = tk.fbm(S, 26, 26, octaves=2, gain=0.5, seed=4506)

    # wind-blown drift ridges (diagonal, gently meandering, periodic)
    k1, k2 = 2, 6
    hfield = [0.0] * N
    for y in range(S):
        for x in range(S):
            i = y * S + x
            phase = math.tau * (k1 * x + k2 * y) / S + (f_warp[i] - 0.5) * 4.2
            amp = 0.62 + 0.55 * f_amp[i]
            ridge = math.sin(phase) + 0.24 * math.sin(2.0 * phase + 0.5)
            h = (0.56
                 + 0.18 * ridge * amp
                 + 0.20 * (f_swell[i] - 0.5)
                 + 0.13 * (f_drift[i] - 0.5)
                 + 0.025 * (f_fine[i] - 0.5))
            hfield[i] = clamp(h)
    lut = tk.make_lut([
        (0.00, "#86a9d6"), (0.14, "#98b8df"), (0.30, "#b0cbe9"),
        (0.46, "#c6dbf1"), (0.62, "#d9e8f7"), (0.78, "#e8f1fb"),
        (0.90, "#f3f8fe"), (1.00, "#fcfdff"),
    ])
    rgb = tk.ints_to_bytes(tk.map_lut(hfield, lut))
    cur = tk.rgb_to_png(rgb, tmp, "base")

    # --- layer 1: soft tonal paint dabs ----------------------------------------
    L = TileLayer()
    for _ in range(60):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(24, 64); ry = rx * rng.uniform(0.32, 0.62)
        col = rng.choice(["#ffffff", "#f2f8ff", "#d5e5f7", "#b6d0ec", "#9dbce2", "#e4effb", "#8fb0dc"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.07, 0.15), rot=rng.uniform(100, 130))
    L.render(os.path.join(tmp, "dabs.png"), blur=8.0)
    cur = tk.composite(cur, os.path.join(tmp, "dabs.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: drifts - soft blue shadow strokes + bright wind crest strokes -
    hs = sorted(hfield)
    thr_hi = hs[int(N * 0.78)]
    thr_lo = hs[int(N * 0.18)]
    L = TileLayer()
    tries = 0; n_done = 0
    while n_done < 70 and tries < 5000:
        tries += 1
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        if hfield[int(y) % S * S + int(x) % S] > thr_lo:
            continue
        pts = _trace_contour(hfield, S, x, y, rng.randint(3, 7), 3.0, sign=rng.choice([-1.0, 1.0]))
        L.stroke(pts, rng.choice(["#8eb0dc", "#9bbbe3", "#86a8d6", "#a6c3e7"]), rng.uniform(2.6, 5.2), rng.uniform(0.14, 0.25))
        n_done += 1
    L.render(os.path.join(tmp, "shadows.png"), blur=2.4)
    cur = tk.composite(cur, os.path.join(tmp, "shadows.png"), os.path.join(tmp, "s2.png"))

    L = TileLayer()
    tries = 0; n_done = 0
    while n_done < 95 and tries < 5000:
        tries += 1
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        if hfield[int(y) % S * S + int(x) % S] < thr_hi:
            continue
        pts = _trace_contour(hfield, S, x, y, rng.randint(3, 7), 3.0, sign=rng.choice([-1.0, 1.0]))
        L.stroke(pts, rng.choice(["#ffffff", "#fbfdff", "#f2f9ff"]), rng.uniform(1.6, 3.4), rng.uniform(0.26, 0.44))
        n_done += 1
    L.render(os.path.join(tmp, "crests.png"), blur=1.0)
    cur = tk.composite(cur, os.path.join(tmp, "crests.png"), os.path.join(tmp, "s3.png"))

    # --- layer 3: soft wind-scoured snow ripples & pale glazed ice sheen -------
    # (Avoid isolated high-contrast rocks/patches that create a polka-dot lattice when tiled.)
    L = TileLayer()
    for _ in range(36):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(18, 46); ry = rx * rng.uniform(0.22, 0.42)
        col = rng.choice(["#d2e6f8", "#c2dcf4", "#e6f3fd", "#b8d4f0"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.10, 0.22), rot=rng.uniform(106, 126))
    L.render(os.path.join(tmp, "sheen.png"), blur=5.5)
    cur = tk.composite(cur, os.path.join(tmp, "sheen.png"), os.path.join(tmp, "s4.png"))

    # --- layer 4: subtle crystalline wind-blown crust wisps --------------------
    L = TileLayer()
    for _ in range(44):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        ln = rng.uniform(16, 42)
        ang = math.radians(rng.uniform(148, 170))
        dx, dy = math.cos(ang) * ln, math.sin(ang) * ln
        pts = [(cx - dx * 0.5, cy - dy * 0.5),
               (cx + rng.uniform(-3, 3), cy + rng.uniform(-3, 3)),
               (cx + dx * 0.5, cy + dy * 0.5)]
        L.stroke(pts, rng.choice(["#ffffff", "#f4faff", "#dcedfa"]), rng.uniform(1.0, 2.2), rng.uniform(0.16, 0.34))
    L.render(os.path.join(tmp, "wisps.png"), blur=0.9)
    cur = tk.composite(cur, os.path.join(tmp, "wisps.png"), os.path.join(tmp, "s5.png"))

    # --- layer 5: sparkle glints & tiny ice crystals ----------------------------
    Lg = TileLayer()
    Ls = TileLayer()
    for k in range(78):
        fx, fy = rng.uniform(0, S), rng.uniform(0, S)
        if k < 12:
            r = rng.uniform(2.4, 4.0)
        elif k < 45:
            r = rng.uniform(1.5, 2.5)
        else:
            r = rng.uniform(0.7, 1.3)
        op = rng.uniform(0.6, 0.95)
        if r > 1.4:
            Lg.circle(fx, fy, r * 2.2, "#eaf6ff", 0.35)
            Ls.sparkle(fx, fy, r, "#ffffff", op, width=max(0.45, r * 0.2), diamond=True)
        else:
            Ls.circle(fx, fy, r, "#ffffff", op)
    Lg.render(os.path.join(tmp, "spark_glow.png"), blur=2.4)
    cur = tk.composite(cur, os.path.join(tmp, "spark_glow.png"), os.path.join(tmp, "s6a.png"), mode="screen")
    Ls.render(os.path.join(tmp, "sparkles.png"), blur=0.22)
    cur = tk.composite(cur, os.path.join(tmp, "sparkles.png"), os.path.join(tmp, "s6.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=4507, grain_sigma=0.5, grain_strength=0.30,
                   grain_opacity=0.42, brightness=101.0, saturation=103.0)
    return out_png


# ============================================================================
# 6. ICE - glossy pale blue glacier ice: facets, internal cracks, frost, glints
# ============================================================================
def gen_ice(tmp, out_png):
    S = SIZE
    N = S * S
    rng = random.Random(4601)
    f_depth = tk.fbm(S, 2, 2, octaves=3, gain=0.5, seed=4602)
    f_vein = tk.fbm(S, 2, 4, octaves=3, gain=0.55, seed=4603, ridged=True)
    f_frost = tk.fbm(S, 3, 3, octaves=3, gain=0.5, seed=4604)
    f_warp = tk.fbm(S, 2, 2, octaves=3, gain=0.55, seed=4605)
    f_warp2 = tk.fbm(S, 2, 3, octaves=3, gain=0.55, seed=4606)
    wx = [(v - 0.5) * 34.0 for v in f_warp]
    wy = [(v - 0.5) * 34.0 for v in f_warp2]
    cid, d1, d2, ddx, ddy = tk.voronoi(S, 6, 6, 4610, jitter=0.85, wx=wx, wy=wy, power=2.1)
    cw = S / 6.0

    lut = tk.make_lut([
        (0.00, "#3b82b4"), (0.16, "#4f97c5"), (0.34, "#67add5"),
        (0.52, "#83c1e1"), (0.70, "#a1d5ec"), (0.86, "#c2e6f6"), (1.00, "#e0f5fd"),
    ])
    rgb = [0.0] * (N * 3)
    edge_col = hexrgb("#f2fbff")
    deep_col = hexrgb("#2a6c9d")
    for y in range(S):
        for x in range(S):
            i = y * S + x
            cellv = tk.hash01(cid[i], 77)
            # per-cell tone + planar facet lighting (light from top-left)
            ox = ddx[i] / (cw * 0.5); oy = ddy[i] / (cw * 0.5)
            ox = clamp(ox, -1.2, 1.2); oy = clamp(oy, -1.2, 1.2)
            lit = -(ox * 0.62 + oy * 0.78)          # -1..1
            v = (0.47 + 0.34 * (cellv - 0.5) + 0.13 * lit
                 + 0.25 * (f_depth[i] - 0.5)
                 + 0.26 * (f_vein[i] - 0.5)
                 + 0.10 * (f_frost[i] - 0.5))
            # glossy diagonal reflection sheen (periodic)
            sheen = math.sin(math.tau * (2 * x + 1 * y) / S + 1.1 + (f_warp[i] - 0.5) * 2.4)
            v += 0.06 * sheen
            v = clamp(v)
            c = lut[int(v * 255 + 0.5)]
            r_, g_, b_ = float(c[0]), float(c[1]), float(c[2])
            de = (d2[i] - d1[i] + 1e-4) * 0.5
            # dark refractive inner line hugging the facet boundary, then bright frosted bevel edge
            dark = math.exp(-((de - 2.5) / 1.6) ** 2) * 0.27
            r_ += (deep_col[0] - r_) * dark; g_ += (deep_col[1] - g_) * dark; b_ += (deep_col[2] - b_) * dark
            edge = math.exp(-(de / 1.7) ** 2) * 0.52
            r_ += (edge_col[0] - r_) * edge; g_ += (edge_col[1] - g_) * edge; b_ += (edge_col[2] - b_) * edge
            j = i * 3
            rgb[j] = int(clamp(r_, 0, 255)); rgb[j + 1] = int(clamp(g_, 0, 255)); rgb[j + 2] = int(clamp(b_, 0, 255))
    cur = tk.rgb_to_png(tk.ints_to_bytes(rgb), tmp, "base")

    # --- layer 1: deep translucent blue blooms & pale frost blooms --------------
    L = TileLayer()
    for _ in range(34):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(22, 58); ry = rx * rng.uniform(0.45, 0.85)
        col = rng.choice(["#2f78ab", "#3c8cbd", "#bfe8f8", "#d5f2fc", "#4d9ccb", "#a9dbf0"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.08, 0.17), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "blooms.png"), blur=8.0)
    cur = tk.composite(cur, os.path.join(tmp, "blooms.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: crystalline highlight shards (small pale triangular facets) ---
    L = TileLayer()
    for _ in range(26):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        sz = rng.uniform(8, 22)
        pts = [(cx + math.cos(ang) * sz, cy + math.sin(ang) * sz),
               (cx + math.cos(ang + 2.2) * sz * 0.75, cy + math.sin(ang + 2.2) * sz * 0.75),
               (cx + math.cos(ang - 2.0) * sz * 0.45, cy + math.sin(ang - 2.0) * sz * 0.45)]
        col = rng.choice(["#e8f9ff", "#bfe8f8", "#f6fdff", "#8fd0e9"])
        L.poly(pts, col, rng.uniform(0.10, 0.22))
        L.stroke(pts, "#f6fdff", 1.3, rng.uniform(0.25, 0.45), closed=True)
    L.render(os.path.join(tmp, "shards.png"), blur=0.7)
    cur = tk.composite(cur, os.path.join(tmp, "shards.png"), os.path.join(tmp, "s2.png"))

    # --- layer 3: internal cracks (jagged, branching, with depth shadow) --------
    Lsh = TileLayer()   # depth shadow
    Lgl = TileLayer()   # soft glow
    Lcr = TileLayer()   # crisp core
    cracks = []
    for _ in range(17):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        nseg = rng.randint(4, 8)
        for _k in range(nseg):
            ang += rng.uniform(-0.55, 0.55)
            ln = rng.uniform(9, 24)
            x += math.cos(ang) * ln; y += math.sin(ang) * ln
            pts.append((x, y))
        cracks.append((pts, rng.uniform(1.1, 2.0), rng.uniform(0.62, 0.86)))
    # a few branches off existing cracks
    for _ in range(11):
        pts, _, _ = rng.choice(cracks)
        bi = rng.randint(1, len(pts) - 2)
        bx, by = pts[bi]
        ang = rng.uniform(0, math.tau)
        bp = [(bx, by)]
        for _k in range(rng.randint(2, 4)):
            ang += rng.uniform(-0.5, 0.5)
            ln = rng.uniform(7, 16)
            bx += math.cos(ang) * ln; by += math.sin(ang) * ln
            bp.append((bx, by))
        cracks.append((bp, rng.uniform(0.8, 1.3), rng.uniform(0.45, 0.7)))
    for pts, sw, op in cracks:
        # depth/refraction shadow offset down-right
        Lsh.stroke([(p[0] + 1.8, p[1] + 2.4) for p in pts], "#245f8c", sw * 2.2, 0.34 * op)
        Lgl.stroke(pts, "#d9f6ff", sw * 4.0, 0.26 * op)
        Lcr.stroke(pts, "#f4fcff", sw, op)
        # tiny side fracture glints at joints
        for p in pts[1:-1:2]:
            if rng.random() < 0.6:
                a2 = rng.uniform(0, math.tau); l2 = rng.uniform(3, 8)
                Lcr.stroke([p, (p[0] + math.cos(a2) * l2, p[1] + math.sin(a2) * l2)], "#e2f7ff", sw * 0.6, op * 0.65)
    Lsh.render(os.path.join(tmp, "crack_sh.png"), blur=1.2)
    cur = tk.composite(cur, os.path.join(tmp, "crack_sh.png"), os.path.join(tmp, "s3a.png"))
    Lgl.render(os.path.join(tmp, "crack_gl.png"), blur=2.6)
    cur = tk.composite(cur, os.path.join(tmp, "crack_gl.png"), os.path.join(tmp, "s3b.png"), mode="screen")
    Lcr.render(os.path.join(tmp, "crack_cr.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "crack_cr.png"), os.path.join(tmp, "s3c.png"))

    # --- layer 4: frosted condensation patches & frost speckles -----------------
    L = TileLayer()
    for _ in range(10):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(20, 46); ry = rx * rng.uniform(0.4, 0.8)
        L.ellipse(cx, cy, rx, ry, rng.choice(["#f2fbff", "#dff5ff", "#ffffff", "#bfe7f8"]), rng.uniform(0.09, 0.17), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "frost.png"), blur=5.0)
    cur = tk.composite(cur, os.path.join(tmp, "frost.png"), os.path.join(tmp, "s4.png"))

    L = TileLayer()
    for _ in range(160):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        L.circle(cx, cy, rng.uniform(0.6, 1.5), rng.choice(["#ffffff", "#e8f9ff", "#cdefff"]), rng.uniform(0.4, 0.8))
    L.render(os.path.join(tmp, "frost_specks.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "frost_specks.png"), os.path.join(tmp, "s5.png"))

    # --- layer 5: sparkle glints -------------------------------------------------
    Lg = TileLayer()
    Ls = TileLayer()
    for k in range(48):
        fx, fy = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(2.4, 4.2) if k < 10 else (rng.uniform(1.3, 2.3) if k < 30 else rng.uniform(0.7, 1.2))
        op = rng.uniform(0.65, 0.96)
        if r > 1.4:
            Lg.circle(fx, fy, r * 2.2, "#e6f8ff", 0.34)
            Ls.sparkle(fx, fy, r, "#ffffff", op, width=max(0.45, r * 0.2), diamond=True)
        else:
            Ls.circle(fx, fy, r, "#ffffff", op)
    Lg.render(os.path.join(tmp, "spark_glow.png"), blur=2.3)
    cur = tk.composite(cur, os.path.join(tmp, "spark_glow.png"), os.path.join(tmp, "s6a.png"), mode="screen")
    Ls.render(os.path.join(tmp, "sparkles.png"), blur=0.22)
    cur = tk.composite(cur, os.path.join(tmp, "sparkles.png"), os.path.join(tmp, "s6.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=4607, grain_sigma=0.45, grain_strength=0.28,
                   grain_opacity=0.40, brightness=102.0, saturation=105.0)
    return out_png
