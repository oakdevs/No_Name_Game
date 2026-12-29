"""tiles_built.py - built / rocky biome top textures (seamless 512x512).

Generators: road, fort, mountain, bridge.
Every function writes the final opaque RGB PNG to `out_png` and builds its
intermediate layers inside `tmp` (a per-texture work directory).
"""
from __future__ import annotations

import math
import os
import random

import tilekit as tk
from tilekit import (SIZE, TileLayer, catmull_rom, clamp, darkenc, hexrgb, lightenc,
                     mixc, quad_bezier, smoothstep)

S = SIZE
N = S * S


def _edge_lit(field, S=S, lx=-0.58, ly=-0.81, eps=1e-4):
    """Directional lighting term for a scalar edge-distance field.

    For a field that is 0 at a shape boundary and positive inside (e.g. bevel
    depth or half edge gap), the outward normal is -grad(field); this returns
    its dot product with the light direction (lx, ly) pointing toward the light
    at the top-left. Positive => lit bevel, negative => shadowed bevel.
    """
    out = [0.0] * (S * S)
    for y in range(S):
        row = y * S
        ym = ((y - 1) % S) * S
        yp = ((y + 1) % S) * S
        for x in range(S):
            i = row + x
            gx = field[row + ((x + 1) % S)] - field[row + ((x - 1) % S)]
            gy = field[yp + x] - field[ym + x]
            gl = math.hypot(gx, gy)
            if gl > eps:
                out[i] = -(gx / gl) * lx - (gy / gl) * ly
    return out


def _apply_stone_bevel_depth(de, bevel0=0.6, bevel1=7.5):
    """Return (crack, bevel) arrays from half edge-gap field de."""
    crack = [0.0] * len(de)
    bev = [0.0] * len(de)
    for i, d in enumerate(de):
        e = d if d > 0.0 else 0.0
        crack[i] = smoothstep(bevel0, bevel0 + 2.3, e)       # 0 at seam, 1 on plate
        bev[i] = smoothstep(0.9, bevel1, e)                   # 0 at edge, 1 flat top
    return crack, bev


# ============================================================================
# 1. FORT - weathered dressed flagstone courtyard with mossy seams
# ============================================================================
_FORT_ROWS = [
    (0.0, [0.0, 180.0, 340.0, 512.0]),
    (96.0, [96.0, 246.0, 436.0, 608.0]),
    (28.0, [28.0, 232.0, 380.0, 540.0]),
    (152.0, [152.0, 308.0, 496.0, 664.0]),
]


def gen_fort(tmp, out_png):
    rng = random.Random(4701)
    f_mid = tk.fbm(S, 7, 7, octaves=3, gain=0.5, seed=4702)
    f_micro = tk.fbm(S, 38, 38, octaves=2, gain=0.5, seed=4703)
    f_stain = tk.fbm(S, 3, 6, octaves=3, gain=0.5, seed=4704)
    f_moss = tk.fbm(S, 3, 3, octaves=3, gain=0.52, seed=4705)
    f_lich = tk.fbm(S, 34, 34, octaves=2, gain=0.5, seed=4706)
    fwx = tk.fbm(S, 4, 4, octaves=3, gain=0.5, seed=4707)
    fwy = tk.fbm(S, 4, 4, octaves=3, gain=0.5, seed=4708)
    fwarp_x = [(v - 0.5) * 2.0 * 2.6 for v in fwx]
    fwarp_y = [(v - 0.5) * 2.0 * 2.6 for v in fwy]
    f_chip = tk.fbm(S, 18, 18, octaves=2, gain=0.5, seed=4709)

    palette = ["#a9a091", "#9b9fa0", "#b0a591", "#969a9c", "#a89d8e", "#a2a39b",
               "#b1a692", "#999590", "#a5a6a8", "#aca190", "#9e9a94", "#b3a996"]
    pcols = []
    for sid, hx in enumerate(palette):
        pp = random.Random(4700 + sid * 13)
        pcols.append(tk.jitter_color(pp, hx, amount=0.02))

    inner = [0.0] * N
    stone = [0] * N
    GAP = 3.0
    for y in range(S):
        row = y * S
        for x in range(S):
            i = row + x
            xw = (x + fwarp_x[i]) % S
            yw = (y + fwarp_y[i]) % S
            r = int(yw // 128.0) % 4
            off, bounds = _FORT_ROWS[r]
            xr = (xw - off) % S + off
            k = 0
            if xr > bounds[1]:
                k = 1
            if xr > bounds[2]:
                k = 2
            x0, x1 = bounds[k], bounds[k + 1]
            y0 = r * 128.0; y1 = y0 + 128.0
            rc = 15.0
            qx = abs(xr - (x0 + x1) * 0.5) - ((x1 - x0) * 0.5 - rc)
            qy = abs(yw - (y0 + y1) * 0.5) - (64.0 - rc)
            sd = math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - rc
            ins = -(sd + GAP) + (f_chip[i] - 0.5) * 2.3
            inner[i] = ins
            stone[i] = r * 3 + k

    lit = _edge_lit(inner)

    mortar_hi = hexrgb("#8d8374"); mortar_lo = hexrgb("#473f37")
    lichen_col = hexrgb("#cdd0aa")
    moss_lo = hexrgb("#3b5530"); moss_hi = hexrgb("#6f8c4a")
    rgb = [0.0] * (N * 3)
    for i in range(N):
        ins = inner[i]
        fm = f_mid[i] - 0.5
        fu = f_micro[i] - 0.5
        j = i * 3
        if ins <= 0.0:
            # mortar / joint groove: deep at the centre, dusty at the lips
            jt = clamp(-ins / GAP)
            n_ = 0.5 + fm * 0.5 + fu * 0.9
            base = [mortar_hi[c] + (mortar_lo[c] - mortar_hi[c]) * clamp(jt * 1.1 + n_ * 0.25) for c in range(3)]
            # sandy grains in the mortar
            grain = (tk.hash01(i, 91) - 0.5) * 26.0
            base = [v + grain for v in base]
            # ambient occlusion of nearby stone edges (lips slightly darker)
            lipsh = clamp(jt) * 0.85
            c_r, c_g, c_b = base[0] * (0.82 + 0.18 * (1.0 - lipsh)), base[1] * (0.82 + 0.18 * (1.0 - lipsh)), base[2] * (0.82 + 0.18 * (1.0 - lipsh))
        else:
            sid = stone[i]
            pc = pcols[sid]
            mott = 1.0 + fm * 0.13 + fu * 0.06
            # gentle warm/cool dust staining
            stain = 1.0 - 0.085 * smoothstep(0.52, 0.86, f_stain[i])
            c_r = pc[0] * mott * stain; c_g = pc[1] * mott * stain; c_b = pc[2] * mott * stain
            bevel = smoothstep(0.0, 9.5, ins)
            edge_l = lit[i]
            shade = 1.0 + (1.0 - bevel) * edge_l * 0.32 - 0.08 * (1.0 - smoothstep(0.0, 4.5, ins))
            # slightly sun-warmed flat tops
            shade += 0.04 * bevel
            c_r *= shade; c_g *= shade; c_b *= shade
            # pale lichen speckles on the stone faces (small crusty flecks, not large blotches)
            la = smoothstep(0.70, 0.84, f_lich[i] + fu * 0.5) * smoothstep(3.0, 11.0, ins) * 0.26
            if la > 0.0:
                c_r += (lichen_col[0] - c_r) * la; c_g += (lichen_col[1] - c_g) * la; c_b += (lichen_col[2] - c_b) * la
        # moss creeping along seams and chipped edges (in patches)
        moss_edge = 1.0 if ins <= 2.0 else 1.0 - smoothstep(2.0, 13.0, ins)
        moss_amt = smoothstep(0.52, 0.66, f_moss[i] + fu * 0.14) * (0.06 + 0.86 * moss_edge)
        if ins <= 0.0:
            moss_amt = clamp(moss_amt * 1.18)
        else:
            moss_amt = clamp(moss_amt * 0.72)
        if moss_amt > 0.002:
            mt = clamp(0.40 + fu * 0.9 + (f_moss[i] - 0.5) * 0.5)
            mr = moss_lo[0] + (moss_hi[0] - moss_lo[0]) * mt
            mg = moss_lo[1] + (moss_hi[1] - moss_lo[1]) * mt
            mb = moss_lo[2] + (moss_hi[2] - moss_lo[2]) * mt
            c_r += (mr - c_r) * moss_amt; c_g += (mg - c_g) * moss_amt; c_b += (mb - c_b) * moss_amt
        rgb[j] = clamp(c_r, 0, 255); rgb[j + 1] = clamp(c_g, 0, 255); rgb[j + 2] = clamp(c_b, 0, 255)

    cur = tk.rgb_to_png(tk.ints_to_bytes(rgb), tmp, "base")

    # --- layer 1: hairline cracks & chipped corners on slabs --------------------
    L = TileLayer()
    crack_col = "#3b3630"
    for _ in range(15):
        # choose a random stone interior point
        for _try in range(20):
            cx, cy = rng.uniform(0, S), rng.uniform(0, S)
            ins = inner[int(cy) % S * S + int(cx) % S]
            if ins > 16.0:
                break
        else:
            continue
        ang = rng.uniform(0, math.tau)
        pts = [(cx, cy)]
        for _k in range(rng.randint(2, 5)):
            ang += rng.uniform(-0.7, 0.7)
            ln = rng.uniform(5, 13)
            nx_ = pts[-1][0] + math.cos(ang) * ln; ny_ = pts[-1][1] + math.sin(ang) * ln
            if inner[int(ny_) % S * S + int(nx_) % S] < 4.0:
                break
            pts.append((nx_, ny_))
        if len(pts) < 2:
            continue
        L.stroke([(p[0] + 1.0, p[1] + 1.2) for p in pts], "#d6cfc0", 1.0, 0.22)
        L.stroke(pts, crack_col, rng.uniform(1.0, 1.7), rng.uniform(0.45, 0.68))
    L.render(os.path.join(tmp, "cracks.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "cracks.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: paint dabs for warm / cool / dusty tonal variation ------------
    L = TileLayer()
    for _ in range(70):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(18, 46); ry = rx * rng.uniform(0.5, 0.9)
        col = rng.choice(["#c9b89c", "#9aa3ab", "#d8c8ae", "#7f8791", "#b7a488", "#a9b0b0", "#8c8274"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.05, 0.11), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dabs.png"), blur=6.0)
    cur = tk.composite(cur, os.path.join(tmp, "dabs.png"), os.path.join(tmp, "s2.png"))

    # --- layer 3: joint debris (tiny pebbles, leaf bits, moss tufts) ------------
    L = TileLayer()
    for _ in range(48):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        if inner[int(cy) % S * S + int(cx) % S] > 1.5:
            continue
        rx = rng.uniform(1.2, 2.6); ry = rx * rng.uniform(0.6, 0.9)
        col = rng.choice(["#c4b597", "#8b9580", "#6f8a4c", "#b3a184", "#5f7a3e"])
        L.ellipse(cx, cy, rx, ry, col, 0.85, rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "debris.png"), blur=0.35)
    cur = tk.composite(cur, os.path.join(tmp, "debris.png"), os.path.join(tmp, "s3.png"))

    # --- layer 4: little grass tufts sprouting from mossy joints ----------------
    L = TileLayer()
    blades = ["#5f8a3f", "#6f9c48", "#82ad52", "#4f7836", "#97bb5e"]
    count = 0; tries = 0
    while count < 58 and tries < 4000:
        tries += 1
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        idx = int(cy) % S * S + int(cx) % S
        if inner[idx] > 1.0 or f_moss[idx] < 0.55:
            continue
        count += 1
        for _b in range(rng.randint(2, 4)):
            ang = -math.pi * 0.5 + rng.uniform(-0.7, 0.7)
            ln = rng.uniform(4, 9)
            bend = rng.uniform(-0.5, 0.5)
            p0 = (cx + rng.uniform(-2.5, 2.5), cy + rng.uniform(-1.5, 1.5))
            p1 = (p0[0] + math.cos(ang + bend * 0.5) * ln * 0.55, p0[1] + math.sin(ang + bend * 0.55) * ln * 0.55)
            p2 = (p0[0] + math.cos(ang + bend) * ln, p0[1] + math.sin(ang + bend) * ln)
            L.stroke(quad_bezier(p0, p1, p2, 4), rng.choice(blades), rng.uniform(1.0, 1.7), rng.uniform(0.55, 0.82))
    L.render(os.path.join(tmp, "tufts.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "tufts.png"), os.path.join(tmp, "s4.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=4710, grain_sigma=0.55, grain_strength=0.38,
                   grain_opacity=0.48, brightness=101.0, saturation=103.0)
    return out_png


# ============================================================================
# 2. MOUNTAIN - fractured crag rock with stratified bands, lichen, scree
# ============================================================================
def gen_mountain(tmp, out_png):
    rng = random.Random(4801)
    f_wx = tk.fbm(S, 3, 3, octaves=3, gain=0.55, seed=4802)
    f_wy = tk.fbm(S, 3, 3, octaves=3, gain=0.55, seed=4803)
    wx = [(v - 0.5) * 2.0 * 15.0 for v in f_wx]
    wy = [(v - 0.5) * 2.0 * 15.0 for v in f_wy]
    cid, d1, d2, ddx, ddy = tk.voronoi(S, 7, 7, 4810, jitter=0.92, wx=wx, wy=wy, power=1.75)
    de = [(d2[i] - d1[i] + 1e-4) * 0.5 for i in range(N)]
    lit = _edge_lit(de)
    crack, bevel = _apply_stone_bevel_depth(de, bevel0=0.7, bevel1=8.0)

    f_strata_warp = tk.fbm(S, 2, 2, octaves=2, gain=0.5, seed=4811)
    f_fine = tk.fbm(S, 16, 16, octaves=3, gain=0.55, seed=4812)
    f_micro = tk.fbm(S, 42, 42, octaves=2, gain=0.5, seed=4813)
    f_lich = tk.fbm(S, 9, 9, octaves=3, gain=0.5, seed=4814)
    f_lich2 = tk.fbm(S, 26, 26, octaves=2, gain=0.5, seed=4815)
    f_warm = tk.fbm(S, 2, 2, octaves=2, gain=0.5, seed=4816)

    cool_cols = [hexrgb(c) for c in ["#586575", "#616f7e", "#6b7987", "#75828e", "#505d6c", "#7e8a94", "#647282", "#6f7b86"]]
    warm_cols = [hexrgb(c) for c in ["#72675b", "#7b6f62", "#857768", "#6b6056", "#8c7e6e", "#756a5e"]]
    cell_cols = []
    for c in range(49):
        h = tk.hash01(c, 4817)
        h2 = tk.hash01(c, 4818)
        cool = cool_cols[int(h * len(cool_cols)) % len(cool_cols)]
        warm = warm_cols[int(h2 * len(warm_cols)) % len(warm_cols)]
        # global warm/cool blend, per-cell bias
        warm_mix = clamp(0.22 + 0.25 * (tk.hash01(c, 4819) - 0.5) * 2.0)
        cell_cols.append(mixc(cool, warm, warm_mix))
    # strata bands: 15 diagonal beds, each with own brightness & warm bias
    NB = 15
    band_tone = [0.5 + 0.5 * (tk.hash01(b, 4820) * 2 - 1) for b in range(NB)]
    band_seam = [smoothstep(0.10, 0.02, (i * 0.5 + 0.05) % 1.0) if False else 0.0 for i in range(NB)]

    crevice_col = hexrgb("#232a33")
    crevice_warm = hexrgb("#2c2622")
    lichen_cols = [hexrgb(c) for c in ["#b4b56b", "#c9bf7b", "#95a87f", "#a9ad6e", "#d3c687"]]

    rgb = [0.0] * (N * 3)
    for y in range(S):
        for x in range(S):
            i = y * S + x
            j = i * 3
            cid_i = cid[i]
            base = cell_cols[cid_i]
            cw = S / 7.0
            ox = clamp(ddx[i] / (cw * 0.5), -1.3, 1.3)
            oy = clamp(ddy[i] / (cw * 0.5), -1.3, 1.3)
            # planar facet lighting from top-left + per-cell tilt variation
            tilt = (tk.hash01(cid_i, 4821) - 0.5) * 0.12
            facet = 1.0 + (0.115 * (-(ox * 0.60 + oy * 0.80)) + tilt) * bevel[i]

            # strata bedding coordinate (integer wave counts -> periodic)
            bb = ((3.0 * x + 4.0 * y) / S + 0.085 * (f_strata_warp[i] - 0.5)) % 1.0
            bi = int(bb * NB) % NB
            within = bb * NB - int(bb * NB)
            bt = band_tone[bi]
            strata_shade = 0.885 + 0.23 * bt
            # thin darker bedding seams + pale top line within each bed
            seam = smoothstep(0.075, 0.0, within)
            lip = smoothstep(0.09, 0.15, within) * (1.0 - smoothstep(0.15, 0.26, within))
            # alternate warm/cool bed tint
            warm_b = (bi % 3 == 1) or (tk.hash01(bi, 4822) > 0.62)
            warm_amt = 0.24 if warm_b else 0.02
            cr, cg, cb = base

            # switch some beds toward sandstone-brown
            if warm_b:
                wc = warm_cols[(bi * 3 + 1) % len(warm_cols)]
                cr += (wc[0] - cr) * warm_amt; cg += (wc[1] - cg) * warm_amt; cb += (wc[2] - cb) * warm_amt

            fm = (f_fine[i] - 0.5) * 0.17 + (f_micro[i] - 0.5) * 0.10
            val = facet * strata_shade * (1.0 + fm)
            val *= (1.0 - 0.20 * seam)
            val += 0.07 * lip
            cr *= val; cg *= val; cb *= val

            # warm/cool large-scale drift
            wt = smoothstep(0.45, 0.75, f_warm[i]) * 0.18
            cr += (cr * 1.10 - cr) * wt + 10.0 * wt; cg += 2.0 * wt; cb += (-6.0) * wt

            # lichen patches (small crusty, speckled flecks)
            lmask = smoothstep(0.63, 0.74, f_lich[i] + 0.42 * (f_lich2[i] - 0.5))
            if lmask > 0.002:
                lcol = lichen_cols[int(tk.hash01(int(f_lich[i] * 97.0), 4823) * 5.0) % len(lichen_cols)]
                la = clamp(lmask * 0.31 * (0.55 + 0.45 * smoothstep(2.0, 8.0, de[i])))
                cr += (lcol[0] - cr) * la; cg += (lcol[1] - cg) * la; cb += (lcol[2] - cb) * la

            # chiselled bevel highlight / shadow toward edges
            bv = bevel[i]
            sh = 1.0 + (1.0 - bv) * lit[i] * 0.30 - 0.06 * (1.0 - bv)
            cr *= sh; cg *= sh; cb *= sh

            # crevice fill: near-black with slight cool/warm hue
            ck = 1.0 - crack[i]
            ckf = ck ** 1.4
            if ckf > 0.001:
                ccol = crevice_warm if (f_warm[i] > 0.56) else crevice_col
                grit = (f_micro[i] - 0.5) * 22.0
                cr += (ccol[0] + grit - cr) * ckf
                cg += (ccol[1] + grit - cg) * ckf
                cb += (ccol[2] + grit - cb) * ckf

            rgb[j] = clamp(cr, 0, 255); rgb[j + 1] = clamp(cg, 0, 255); rgb[j + 2] = clamp(cb, 0, 255)

    cur = tk.rgb_to_png(tk.ints_to_bytes(rgb), tmp, "base")

    # --- layer 1: soft paint dabs (cool/warm washes across the crag) -----------
    L = TileLayer()
    for _ in range(64):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(20, 54); ry = rx * rng.uniform(0.5, 0.95)
        col = rng.choice(["#8b98a6", "#4e5b6b", "#9a8b78", "#6c7d8f", "#a39a8c", "#566270", "#7d6f5f"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.06, 0.13), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dabs.png"), blur=6.5)
    cur = tk.composite(cur, os.path.join(tmp, "dabs.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: fracture cracks running across facets -------------------------
    L = TileLayer()
    for _ in range(16):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0.3, 0.9) + rng.choice([0.0, math.pi])
        ang += rng.uniform(-0.25, 0.25)
        pts = [(x, y)]
        for _k in range(rng.randint(3, 7)):
            ang += rng.uniform(-0.45, 0.45)
            ln = rng.uniform(8, 20)
            x += math.cos(ang) * ln; y += math.sin(ang) * ln
            pts.append((x, y))
        # sunlit lip slightly offset up-left, then dark crack
        L.stroke([(p[0] - 1.3, p[1] - 1.5) for p in pts], "#c1cad2", 1.3, 0.24)
        L.stroke(pts, "#1f2630", rng.uniform(1.3, 2.3), rng.uniform(0.45, 0.68))
        # short side splinter
        bi = rng.randint(1, len(pts) - 2)
        bx, by = pts[bi]
        sa = ang + rng.choice([-1.0, 1.0]) * rng.uniform(0.5, 0.9)
        sl = rng.uniform(6, 16)
        L.stroke([(bx, by), (bx + math.cos(sa) * sl, by + math.sin(sa) * sl)], "#232a33", 1.2, 0.5)
    L.render(os.path.join(tmp, "cracks.png"), blur=0.35)
    cur = tk.composite(cur, os.path.join(tmp, "cracks.png"), os.path.join(tmp, "s2.png"))

    # --- layer 3: lichen speckle clusters ---------------------------------------
    L = TileLayer()
    for _ in range(15):
        gx, gy = rng.uniform(0, S), rng.uniform(0, S)
        col = rng.choice(["#c7c078", "#b3b56b", "#d8cf92", "#a3b184", "#e0d49a"])
        for _k in range(rng.randint(5, 12)):
            cx = gx + rng.gauss(0, 10); cy = gy + rng.gauss(0, 8)
            L.ellipse(cx, cy, rng.uniform(1.2, 3.4), rng.uniform(0.9, 2.2), col, rng.uniform(0.22, 0.42), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "lichen.png"), blur=0.6)
    cur = tk.composite(cur, os.path.join(tmp, "lichen.png"), os.path.join(tmp, "s3.png"))

    # --- layer 4: scree chips (small angular stones & pebbles) ------------------
    L = TileLayer()
    chip_cols = ["#8b96a1", "#75808c", "#9aa3ab", "#867b6f", "#6a7583", "#a2a9ad", "#7d7468"]
    for _ in range(13):
        gx, gy = rng.uniform(0, S), rng.uniform(0, S)
        for _k in range(rng.randint(3, 8)):
            cx = gx + rng.gauss(0, 15); cy = gy + rng.gauss(0, 11)
            sz = rng.uniform(2.2, 6.0)
            a0 = rng.uniform(0, math.tau)
            pts = []
            np_ = rng.choice([3, 4, 4, 5])
            for q in range(np_):
                a = a0 + q * math.tau / np_ + rng.uniform(-0.3, 0.3)
                rr = sz * rng.uniform(0.7, 1.15)
                pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.82))
            L.poly([(p[0] + 1.3, p[1] + 1.7) for p in pts], "#1b2129", 0.5)
            col = rng.choice(chip_cols)
            L.poly(pts, col, 0.95)
            # lit facet top-left
            L.poly([pts[0], pts[1], (cx, cy)], lightenc(col, 0.26), 0.75)
    L.render(os.path.join(tmp, "scree.png"), blur=0.35)
    cur = tk.composite(cur, os.path.join(tmp, "scree.png"), os.path.join(tmp, "s4.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=4830, grain_sigma=0.55, grain_strength=0.36,
                   grain_opacity=0.42, brightness=101.0, saturation=104.0)
    return out_png


# ============================================================================
# 3. ROAD - winding flagstone band over packed earth with grassy verges
# ============================================================================
def _road_band_center(y):
    return 256.0 + 60.0 * math.sin(math.tau * y / 512.0 + 0.55) + 20.0 * math.sin(2.0 * math.tau * y / 512.0 + 1.35)


def _road_band_halfwidth(y):
    return 146.0 + 15.0 * math.sin(math.tau * y / 512.0 + 2.15)


def gen_road(tmp, out_png):
    rng = random.Random(4901)
    # --- earth base fields -------------------------------------------------------
    f_earth = tk.fbm(S, 2, 2, octaves=4, gain=0.52, seed=4902)
    f_efine = tk.fbm(S, 12, 12, octaves=3, gain=0.55, seed=4903)
    f_emicro = tk.fbm(S, 40, 40, octaves=2, gain=0.5, seed=4904)
    f_eflow = tk.fbm(S, 2, 8, octaves=3, gain=0.5, seed=4905)   # flow streaks along road
    lut_earth = tk.make_lut([
        (0.00, "#6e583c"), (0.18, "#7e6646"), (0.38, "#8f7450"),
        (0.56, "#9c8059"), (0.74, "#a98d64"), (0.88, "#b69a70"), (1.00, "#c4a97f"),
    ])
    lut_earth2 = tk.make_lut([
        (0.00, "#66543b"), (0.18, "#776044"), (0.38, "#88704d"),
        (0.56, "#987c56"), (0.74, "#a58860"), (0.88, "#b2976d"), (1.00, "#bfa47b"),
    ])
    efield = [clamp(0.5 + (f_earth[i] - 0.5) * 0.95 + (f_efine[i] - 0.5) * 0.24 + (f_emicro[i] - 0.5) * 0.08 + (f_eflow[i] - 0.5) * 0.10) for i in range(N)]
    rgb = tk.blend_lut(efield, lut_earth, lut_earth2, f_earth, ratio=1.0)

    # --- band mask (winding road) ------------------------------------------------
    f_edge = tk.fbm(S, 4, 4, octaves=3, gain=0.5, seed=4906)
    band = [0.0] * N
    for y in range(S):
        cx = _road_band_center(y)
        hw = _road_band_halfwidth(y)
        row = y * S
        for x in range(S):
            i = row + x
            dx = tk.wrap_delta(x, cx, S)
            nz = (f_edge[i] - 0.5) * 2.0 * 15.0
            d = abs(dx) + nz
            band[i] = 1.0 - smoothstep(hw - 15.0, hw + 11.0, d)

    # --- flagstone voronoi -------------------------------------------------------
    f_wx = tk.fbm(S, 3, 3, octaves=3, gain=0.55, seed=4907)
    f_wy = tk.fbm(S, 3, 3, octaves=3, gain=0.55, seed=4908)
    wx = [(v - 0.5) * 2.0 * 14.0 for v in f_wx]
    wy = [(v - 0.5) * 2.0 * 14.0 for v in f_wy]
    cid, d1, d2, ddx, ddy = tk.voronoi(S, 9, 9, 4910, jitter=0.92, wx=wx, wy=wy, power=1.85)
    de = [(d2[i] - d1[i] + 1e-4) * 0.5 for i in range(N)]
    lit = _edge_lit(de)
    crack, bevel = _apply_stone_bevel_depth(de, bevel0=0.9, bevel1=8.5)

    stone_palette = ["#b9a284", "#c2a988", "#ae977c", "#c9b08d", "#b49d82", "#a8947f",
                     "#cdb592", "#a3907c", "#bfa37f", "#c6a886", "#b09a82", "#d0b995"]
    scols = []
    for c, hx in enumerate(stone_palette):
        pp = random.Random(4950 + c * 7)
        scols.append(tk.jitter_color(pp, hx, amount=0.03))
    stone_mid = f_emicro
    mortar_col = hexrgb("#7c6449")
    mortar_dark = hexrgb("#57432f")

    # --- composite earth + stones + mossy/dirt transition ------------------------
    f_moss = tk.fbm(S, 5, 5, octaves=3, gain=0.5, seed=4911)
    for y in range(S):
        for x in range(S):
            i = y * S + x
            j = i * 3
            m = band[i]
            if m > 0.004:
                sid = cid[i]
                base = scols[sid % len(scols)]
                cw = S / 9.0
                ox = clamp(ddx[i] / (cw * 0.5), -1.2, 1.2)
                oy = clamp(ddy[i] / (cw * 0.5), -1.2, 1.2)
                tilt = (tk.hash01(sid, 4912) - 0.5) * 0.08
                dome = 1.0 + (0.065 * (-(ox * 0.55 + oy * 0.80)) + tilt) * bevel[i]
                fm = (f_efine[i] - 0.5) * 0.16 + (stone_mid[i] - 0.5) * 0.09
                val = dome * (1.0 + fm) * (1.0 + 0.03 * bevel[i])
                # bevel highlight/shadow
                bv = bevel[i]
                val *= 1.0 + (1.0 - bv) * lit[i] * 0.28 - 0.05 * (1.0 - bv)
                cr = base[0] * val; cg = base[1] * val; cb = base[2] * val
                # mortar seam
                ck = (1.0 - crack[i]) ** 1.25
                if ck > 0.001:
                    mn = 0.5 + 0.5 * (f_emicro[i] - 0.5) + 0.25 * (f_efine[i] - 0.5)
                    mr = mortar_dark[0] + (mortar_col[0] - mortar_dark[0]) * clamp(mn)
                    mg = mortar_dark[1] + (mortar_col[1] - mortar_dark[1]) * clamp(mn)
                    mb = mortar_dark[2] + (mortar_col[2] - mortar_dark[2]) * clamp(mn)
                    cr += (mr - cr) * ck; cg += (mg - cg) * ck; cb += (mb - cb) * ck
                # little moss/earth creeping onto stone corners in damp patches
                mmoss = smoothstep(0.58, 0.72, f_moss[i]) * (1.0 - smoothstep(0.0, 9.0, de[i])) * 0.55
                if mmoss > 0.002:
                    cr += (104.0 - cr) * mmoss; cg += (131.0 - cg) * mmoss; cb += (64.0 - cb) * mmoss
            else:
                cr = cg = cb = 0.0
            if m < 0.996:
                er, eg, eb = rgb[j], rgb[j + 1], rgb[j + 2]
                # contact shadow ring just outside the stones
                sh = 1.0 - 0.20 * smoothstep(0.06, 0.34, m) * (1.0 - smoothstep(0.34, 0.62, m))
                er *= sh; eg *= sh; eb *= sh
                # blend earth -> stone
                sm = smoothstep(0.30, 0.72, m)
                cr = er + (cr - er) * sm; cg = eg + (cg - eg) * sm; cb = eb + (cb - eb) * sm
            rgb[j] = clamp(cr, 0, 255); rgb[j + 1] = clamp(cg, 0, 255); rgb[j + 2] = clamp(cb, 0, 255)

    cur = tk.rgb_to_png(tk.ints_to_bytes(rgb), tmp, "base")

    # --- layer 1: soft earth / stone paint dabs --------------------------------
    L = TileLayer()
    for _ in range(70):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(18, 50); ry = rx * rng.uniform(0.45, 0.9)
        col = rng.choice(["#c9af85", "#b09469", "#8a7050", "#d2b68a", "#a3875e", "#7c674c", "#cdb595", "#e0c8a0"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.06, 0.13), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "dabs.png"), blur=7.0)
    cur = tk.composite(cur, os.path.join(tmp, "dabs.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: fine cracks in earth and across a few stones ------------------
    L = TileLayer()
    for _ in range(16):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        for _k in range(rng.randint(2, 5)):
            ang += rng.uniform(-0.6, 0.6)
            ln = rng.uniform(5, 12)
            x += math.cos(ang) * ln; y += math.sin(ang) * ln
            pts.append((x, y))
        inside = band[int(pts[0][1]) % S * S + int(pts[0][0]) % S]
        if inside > 0.7:
            L.stroke(pts, "#4a3a2a", rng.uniform(1.0, 1.7), rng.uniform(0.35, 0.55))
        elif inside < 0.25:
            L.stroke([(p[0] + 1.0, p[1] + 1.2) for p in pts], "#d8bd93", 1.0, 0.25)
            L.stroke(pts, "#5e4a32", rng.uniform(1.0, 1.6), rng.uniform(0.35, 0.55))
    L.render(os.path.join(tmp, "cracks.png"), blur=0.35)
    cur = tk.composite(cur, os.path.join(tmp, "cracks.png"), os.path.join(tmp, "s2.png"))

    # --- layer 3: earth pebbles & margin cobbles --------------------------------
    L = TileLayer()
    for _ in range(150):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        if band[int(cy) % S * S + int(cx) % S] > 0.22:
            continue
        rx = rng.uniform(1.6, 4.2); ry = rx * rng.uniform(0.6, 0.85)
        rot = rng.uniform(0, 180)
        L.ellipse(cx + 1.2, cy + 1.5, rx * 1.12, ry * 1.08, "#4f3e2b", 0.5, rot=rot)
        col = rng.choice(["#b39f82", "#c3ae90", "#9c8a72", "#cdb896", "#8d7c68", "#a99a84"])
        L.ellipse(cx, cy, rx, ry, col, 0.92, rot=rot)
        L.ellipse(cx - rx * 0.25, cy - ry * 0.3, rx * 0.5, ry * 0.4, lightenc(col, 0.3), 0.6, rot=rot)
    # sparse tiny cobbles embedded at band edges
    for _ in range(40):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        b = band[int(cy) % S * S + int(cx) % S]
        if not (0.05 < b < 0.45):
            continue
        rx = rng.uniform(2.6, 5.4); ry = rx * rng.uniform(0.6, 0.85)
        L.ellipse(cx + 1.2, cy + 1.5, rx * 1.1, ry * 1.05, "#4a3928", 0.45)
        col = rng.choice(["#b7a288", "#a8957e", "#c4ae92", "#9c8d7a"])
        L.ellipse(cx, cy, rx, ry, col, 0.9, rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "pebbles.png"), blur=0.35)
    cur = tk.composite(cur, os.path.join(tmp, "pebbles.png"), os.path.join(tmp, "s3.png"))

    # --- layer 4: soft grass/moss cushions hugging the road edges ---------------
    L = TileLayer()
    for _ in range(80):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        b = band[int(cy) % S * S + int(cx) % S]
        if not (0.03 < b < 0.55):
            continue
        rx = rng.uniform(5, 13); ry = rx * rng.uniform(0.45, 0.8)
        L.ellipse(cx, cy, rx, ry, rng.choice(["#6f8a4a", "#7d9552", "#5f7a40", "#8c9a58", "#667f47"]), rng.uniform(0.30, 0.55), rot=rng.uniform(0, 180))
    L.render(os.path.join(tmp, "moss.png"), blur=2.2)
    cur = tk.composite(cur, os.path.join(tmp, "moss.png"), os.path.join(tmp, "s4.png"))

    # --- layer 5: grass tufts creeping along the verges + in earth gaps ---------
    L = TileLayer()
    tones = [["#5d8a3b", "#6f9c46", "#84ad52"], ["#4d7a35", "#5d8a3b", "#6f9a41"],
             ["#7da34c", "#8fb356", "#a3c262"], ["#6b8f42", "#86a34d", "#98b257"]]
    count = 0; tries = 0
    while count < 150 and tries < 8000:
        tries += 1
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        b = band[int(cy) % S * S + int(cx) % S]
        if b > 0.42:
            continue
        if b < 0.05 and rng.random() < 0.45:
            continue
        count += 1
        ts = rng.choice(tones)
        for _bl in range(rng.randint(3, 5)):
            bx = cx + rng.uniform(-3.5, 3.5); by = cy + rng.uniform(-2.0, 2.0)
            ang = -math.pi * 0.5 + rng.uniform(-0.65, 0.65)
            ln = rng.uniform(6, 13)
            bend = rng.uniform(-0.6, 0.6)
            p1 = (bx + math.cos(ang + bend * 0.5) * ln * 0.55, by + math.sin(ang + bend * 0.5) * ln * 0.55)
            p2 = (bx + math.cos(ang + bend) * ln, by + math.sin(ang + bend) * ln)
            L.stroke(quad_bezier((bx, by), p1, p2, 4), rng.choice(ts), rng.uniform(1.2, 2.1), rng.uniform(0.55, 0.82))
    L.render(os.path.join(tmp, "tufts.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "tufts.png"), os.path.join(tmp, "s5.png"))

    # --- layer 6: a handful of tiny verge flowers --------------------------------
    L = TileLayer()
    for _ in range(16):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        b = band[int(cy) % S * S + int(cx) % S]
        if b > 0.22:
            continue
        petal, center = rng.choice([("#fff6df", "#ffd24e"), ("#ffe36b", "#e39a36"), ("#d7e7ff", "#fff2c0")])
        fx = cx + rng.uniform(-14, 14); fy = cy + rng.uniform(-10, 10)
        for k in range(5):
            a = k * math.tau / 5 + rng.uniform(-0.2, 0.2)
            L.ellipse(fx + math.cos(a) * 1.8, fy + math.sin(a) * 1.8, 1.5, 1.1, petal, 0.92, rot=math.degrees(a))
        L.circle(fx, fy, 0.95, center, 0.95)
    L.render(os.path.join(tmp, "flowers.png"), blur=0.25)
    cur = tk.composite(cur, os.path.join(tmp, "flowers.png"), os.path.join(tmp, "s6.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=4913, grain_sigma=0.55, grain_strength=0.40,
                   grain_opacity=0.5, brightness=101.0, saturation=103.0)
    return out_png


# ============================================================================
# 4. BRIDGE - weathered timber deck boards (grain along U/X), nails, knots
# ============================================================================
def gen_bridge(tmp, out_png):
    rng = random.Random(5001)
    ROW_H = 128.0
    NROWS = 4
    row_cols = [hexrgb(c) for c in ["#8f5e36", "#9c6b3d", "#845731", "#a07042"]]
    row_rng = [random.Random(5010 + r * 17) for r in range(NROWS)]

    f_mottle = tk.fbm(S, 3, 3, octaves=3, gain=0.5, seed=5002)
    f_streak = tk.fbm(S, 2, 14, octaves=3, gain=0.55, seed=5003)     # horizontal wood fibre streaks
    f_bleach = tk.fbm(S, 2, 4, octaves=3, gain=0.5, seed=5004)
    f_grain = tk.fbm(S, 40, 40, octaves=2, gain=0.5, seed=5005)
    f_warpy = tk.fbm(S, 3, 3, octaves=3, gain=0.5, seed=5006)

    bleach_col = hexrgb("#b59b7c")
    gap_col = hexrgb("#22140b")

    rgb = [0.0] * (N * 3)
    for y in range(S):
        for x in range(S):
            i = y * S + x
            j = i * 3
            yw = (y + (f_warpy[i] - 0.5) * 2.6) % S
            r = int(yw // ROW_H) % NROWS
            ly = yw - r * ROW_H            # 0..128 inside the board
            base = row_cols[r]
            # wood fibre streaks + mottling along the board
            st = f_streak[i] - 0.5
            mo = f_mottle[i] - 0.5
            gr = f_grain[i] - 0.5
            val = 1.0 + st * 0.26 + mo * 0.16 + gr * 0.07
            cr = base[0] * val; cg = base[1] * val; cb = base[2] * val
            # sun-bleached silvered patches
            bl = smoothstep(0.54, 0.78, f_bleach[i] + st * 0.35) * 0.42
            cr += (bleach_col[0] - cr) * bl; cg += (bleach_col[1] - cg) * bl; cb += (bleach_col[2] - cb) * bl
            # board edge shading: top edge catches light, bottom edge falls into shadow
            top_hi = math.exp(-ly / 2.2) * 0.16
            bot_sh = math.exp(-(ROW_H - ly) / 3.0) * 0.30
            val2 = 1.0 + top_hi - bot_sh
            # dark gap between boards (2 px half-gap at each side)
            edge_d = min(ly, ROW_H - ly)
            gap_t = 1.0 - smoothstep(0.6, 2.4, edge_d)
            cr *= val2; cg *= val2; cb *= val2
            if gap_t > 0.002:
                cr += (gap_col[0] - cr) * gap_t; cg += (gap_col[1] - cg) * gap_t; cb += (gap_col[2] - cb) * gap_t
            rgb[j] = clamp(cr, 0, 255); rgb[j + 1] = clamp(cg, 0, 255); rgb[j + 2] = clamp(cb, 0, 255)

    cur = tk.rgb_to_png(tk.ints_to_bytes(rgb), tmp, "base")

    # --- layer 1: soft damp / sun-bleached washes -------------------------------
    L = TileLayer()
    for _ in range(42):
        cx, cy = rng.uniform(0, S), rng.uniform(0, S)
        rx = rng.uniform(26, 66); ry = rng.uniform(5, 13)
        col = rng.choice(["#c9a878", "#d6b98c", "#6b4526", "#5c3a20", "#b28f63", "#7d5330", "#9a7550"])
        L.ellipse(cx, cy, rx, ry, col, rng.uniform(0.045, 0.095), rot=rng.uniform(-7, 7))
    L.render(os.path.join(tmp, "dabs.png"), blur=5.0)
    cur = tk.composite(cur, os.path.join(tmp, "dabs.png"), os.path.join(tmp, "s1.png"))

    # --- layer 2: wood grain fibres (periodic flowing curves along X) -----------
    Lg_dark = TileLayer()
    Lg_light = TileLayer()
    for r in range(NROWS):
        rr = row_rng[r]
        y0r = r * ROW_H
        for k_i in range(34):
            by = y0r + 9.0 + (k_i + 0.5) * (ROW_H - 18.0) / 34.0 + rr.uniform(-1.5, 1.5)
            # integer harmonics -> perfectly periodic along X
            h1a = rr.uniform(1.2, 4.6); h1p = rr.uniform(0, math.tau)
            h2a = rr.uniform(0.5, 2.2); h2p = rr.uniform(0, math.tau)
            h3a = rr.uniform(0.15, 0.8); h3p = rr.uniform(0, math.tau)
            if rr.random() < 0.45:
                # full-length grain line
                xa, xb = 0.0, 512.0
            else:
                xa = rr.uniform(0, 512); xb = xa + rr.uniform(40, 170)
            pts = []
            steps = max(8, int((xb - xa) / 8))
            for s_i in range(steps + 1):
                x = xa + (xb - xa) * s_i / steps
                t = math.tau * x / 512.0
                yy = by + h1a * math.sin(t + h1p) + h2a * math.sin(2 * t + h2p) + h3a * math.sin(3 * t + h3p)
                yy = y0r + 5.0 + (yy - y0r - 5.0) % (ROW_H - 10.0) if False else yy
                yy = max(y0r + 5.0, min(y0r + ROW_H - 5.0, yy))
                pts.append((x, yy))
            dark = rr.random() < 0.66
            if dark:
                col = rr.choice(["#4a2d17", "#57361d", "#3e2513", "#633e21"])
                Lg_dark.stroke(pts, col, rr.uniform(0.9, 2.1), rr.uniform(0.16, 0.38))
            else:
                col = rr.choice(["#d2a66e", "#c4955c", "#e0b782", "#b98a55"])
                Lg_light.stroke(pts, col, rr.uniform(0.9, 1.9), rr.uniform(0.14, 0.32))
    Lg_dark.render(os.path.join(tmp, "grain_dark.png"), blur=0.45)
    cur = tk.composite(cur, os.path.join(tmp, "grain_dark.png"), os.path.join(tmp, "s2a.png"))
    Lg_light.render(os.path.join(tmp, "grain_light.png"), blur=0.45)
    cur = tk.composite(cur, os.path.join(tmp, "grain_light.png"), os.path.join(tmp, "s2b.png"))

    # --- layer 3: knots with concentric grain rings ------------------------------
    L = TileLayer()
    knots = [(118, 46, 1.0), (330, 104, 0.8), (444, 214, 1.15), (74, 296, 0.9),
             (250, 372, 1.2), (392, 452, 0.85), (168, 486, 0.75)]
    for (kx, ky, ks) in knots:
        rot = rng.uniform(-12, 12)
        for q in range(6):
            rx = (10 + q * 7.5) * ks; ry = (3.2 + q * 2.1) * ks
            L.ellipse(kx, ky, rx, ry, None, 0.0, rot=rot, stroke=rng.choice(["#422813", "#523319", "#3a2211"]),
                      sw=rng.uniform(1.2, 2.0), stroke_opacity=rng.uniform(0.34, 0.54))
        L.ellipse(kx + 1.0, ky + 1.2, 6.2 * ks, 4.2 * ks, "#1f1209", 0.5, rot=rot)
        L.ellipse(kx, ky, 5.6 * ks, 3.8 * ks, "#3a2212", 0.92, rot=rot)
        L.ellipse(kx - 1.2 * ks, ky - 1.0 * ks, 2.4 * ks, 1.3 * ks, "#8a5c33", 0.55, rot=rot)
    L.render(os.path.join(tmp, "knots.png"), blur=0.5)
    cur = tk.composite(cur, os.path.join(tmp, "knots.png"), os.path.join(tmp, "s3.png"))

    # --- layer 4: splits, checks & gouges ---------------------------------------
    L = TileLayer()
    for _ in range(13):
        # longitudinal split starting somewhere inside a board
        r = rng.randrange(NROWS)
        y = r * ROW_H + rng.uniform(22, ROW_H - 22)
        x = rng.uniform(0, S)
        ln = rng.uniform(36, 110)
        pts = []
        steps = max(4, int(ln / 9))
        wob = rng.uniform(-3, 3)
        slope = rng.uniform(-0.04, 0.04)
        for s_i in range(steps + 1):
            t = s_i / steps
            px = x + ln * t
            py = y + slope * ln * t + wob * math.sin(math.pi * t) * 0.8
            pts.append((px, py))
        # tapering: draw as a few segments with decreasing width, plus light splinter lip
        for s_i in range(steps):
            t = s_i / steps
            w_ = (2.0 * (1.0 - t) + 0.6) * rng.uniform(0.85, 1.1)
            L.stroke([pts[s_i], pts[s_i + 1]], "#2a180c", w_, 0.72)
            L.stroke([(pts[s_i][0], pts[s_i][1] - 1.6), (pts[s_i + 1][0], pts[s_i + 1][1] - 1.6)], "#d5ad78", 0.9, 0.28 * (1.0 - t))
    # short cross-grain checks
    for _ in range(10):
        x = rng.uniform(0, S); y = rng.uniform(0, S)
        ln = rng.uniform(5, 12)
        a = rng.uniform(0.9, 2.2) * rng.choice([-1, 1])
        L.stroke([(x, y), (x + math.cos(a) * ln * 0.5, y + math.sin(a) * ln * 0.5 - 1.0), (x + math.cos(a) * ln, y + math.sin(a) * ln)],
                 "#2c1a0d", rng.uniform(1.0, 1.6), 0.55)
    L.render(os.path.join(tmp, "splits.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "splits.png"), os.path.join(tmp, "s4.png"))

    # --- layer 5: forged iron nail heads near board ends -------------------------
    L = TileLayer()
    for r in range(NROWS):
        cy = r * ROW_H
        for nx_ in (40.0 + r * 3.0, 472.0 - r * 2.0):
            for ny_ in (cy + 40.0, cy + 88.0):
                # rusty stain halo + recess shadow
                L.ellipse(nx_ + 0.6, ny_ + 0.9, 5.4, 5.0, "#22140b", 0.55)
                L.ellipse(nx_, ny_, 5.0, 4.7, "#5a3a20", 0.42)
                # iron head
                L.ellipse(nx_, ny_, 3.5, 3.3, "#3d3c3e", 0.98)
                L.ellipse(nx_ - 0.9, ny_ - 1.0, 1.7, 1.3, "#8f8d8a", 0.72)
                L.ellipse(nx_ + 0.9, ny_ + 1.0, 1.4, 1.1, "#1e1d20", 0.6)
                # tiny hammered facets
                L.ellipse(nx_ + 1.6, ny_ - 0.6, 0.8, 0.6, "#a7a39c", 0.4)
                # rust drip streak below the nail
                L.stroke([(nx_ + rng.uniform(-1, 1), ny_ + 3.4), (nx_ + rng.uniform(-1.5, 1.5), ny_ + 12.0 + rng.uniform(0, 6))],
                         "#6e3d1e", 1.6, 0.22)
    L.render(os.path.join(tmp, "nails.png"), blur=0.3)
    cur = tk.composite(cur, os.path.join(tmp, "nails.png"), os.path.join(tmp, "s5.png"))

    # --- layer 6: subtle damp moss/dirt hugging a few seam segments -------------
    L = TileLayer()
    for _ in range(16):
        r = rng.randrange(NROWS)
        yb = r * ROW_H + rng.choice([-1.2, 1.2])
        cx = rng.uniform(0, S)
        rx = rng.uniform(14, 44); ry = rng.uniform(2.2, 5.0)
        L.ellipse(cx, yb, rx, ry, rng.choice(["#6c7a48", "#5c6b3f", "#7c8650", "#4f5c38"]), rng.uniform(0.14, 0.26))
    L.render(os.path.join(tmp, "damp.png"), blur=2.4)
    cur = tk.composite(cur, os.path.join(tmp, "damp.png"), os.path.join(tmp, "s6.png"))

    tk.finish_tile(cur, out_png, tmp, grain_seed=5020, grain_sigma=0.55, grain_strength=0.40,
                   grain_opacity=0.5, brightness=101.0, saturation=103.0)
    return out_png
