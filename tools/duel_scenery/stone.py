"""The high road: battlements, tower, broken arch, rubble, banners, brazier, rock spire, flat stones and pebbles.

Everything built from cut stone, metal and cloth shares one picture, masonry.png.
"""
import sys

import numpy as np

import paints as A
from green import GREY, LEAF, plank, rock
from scenery_kit import Prop, K, ball, box, cells, fbm, grid_tris, join, lathe, leaf, lerp, merge, noise, ramp, rgb, rot, smoothstep, stone, tube, unit, v3

SAND = ("#7f6b57", "#c2ab8f", "#ead9bd")
MOSS = ("#5d7a17", "#93ad22", "#bfcf45")


def flat(u, v, sx, sy, seed):
    return np.stack([u * sx, v * sy, np.full_like(u, seed * 7.3)], -1)


def stone_face(seed, w, h, moss=0.0, tones=SAND):
    """One dressed face, w x h metres: soft chisel marks, light worn rim, dark joint, a crack or two."""
    def paint(u, v):
        p = flat(u, v, w, h, seed)
        wob = 0.010 * noise(p, 14, 3) + 0.006 * noise(p, 40, 4)
        d = np.minimum(np.minimum(u, 1 - u) * w, np.minimum(v, 1 - v) * h) + wob
        corner = np.hypot(np.minimum(u, 1 - u) * w, np.minimum(v, 1 - v) * h)
        f1, f2, who = cells(p + 0.03 * fbm(p, 9, 2, 8)[..., None], 9.0, seed)
        t = 0.50 + 0.13 * (who - 0.5) + 0.10 * fbm(p, 5, 4, 5) + 0.05 * noise(p, 60, 6) + 0.05 * (0.5 - v)
        t = t + 0.10 * smoothstep(0.05, 0.0, f2 - f1) * smoothstep(-0.1, 0.3, noise(p, 4, 12))
        # Worn rim: light on top, darker towards the bottom.
        rim = smoothstep(0.045, 0.022, d) * smoothstep(0.004, 0.014, d)
        t = t + rim * (0.22 - 0.26 * smoothstep(0.55, 1.0, v))
        c = ramp(t, (0, tones[0]), (0.5, tones[1]), (1, tones[2]))
        c = c * (1 + 0.035 * noise(p, 3, 31))[..., None] * lerp(v3(1, 1, 1), v3(0.965, 0.98, 1.05), smoothstep(-0.2, 0.5, noise(p, 2.2, 32)))
        k = A.cracks(p + v3(3.1, 1.7, 0), 3.4, seed, 0.03) * smoothstep(0.0, 0.25, noise(p, 3.0, 9))
        c = lerp(c, rgb("#6e5a49"), 0.65 * k)
        c = lerp(c, rgb("#5f4f40"), smoothstep(0.012, 0.002, d) * 0.85)
        c = lerp(c, rgb("#5f4f40"), smoothstep(0.030, 0.012, corner) * 0.5)
        if moss:
            m = smoothstep(0.0, 0.10, v - (1 - moss) + 0.26 * fbm(p, 8, 3, 21) + 0.10 * noise(p, 30, 22))
            c = lerp(c, moss_tone(p, v), m)
        return c
    return paint


def moss_tone(p, v):
    return ramp(0.45 + 0.35 * fbm(p, 30, 2, 41) + 0.2 * noise(p, 70, 42), (0, MOSS[0]), (0.5, MOSS[1]), (1, MOSS[2]))


def courses(u, v):
    """Round wall of the tower, 2.3 m around by 1.8 m high, blocks in seven rows; goes on at both sides."""
    rows, w, h = 6, 2.3, 1.8
    p = flat(np.cos(u * 2 * np.pi) * 0.366, v, 1.0, h, 1)
    p[..., 2] = np.sin(u * 2 * np.pi) * 0.366
    y = v * rows
    r = np.floor(y).astype(int)
    fy = y - r
    out = np.zeros(u.shape + (3,))
    for k in range(rows):
        n = 4
        x = (u * n + 0.5 * (k % 2) + 0.12 * np.sin(k * 5.1)) % n
        cut = np.array([0, 1.15, 1.95, 3.1, 4.0]) + (0.1 * np.sin(k * 2.7) * np.array([0, 1, -1, 1, 0]))
        i = np.clip(np.searchsorted(cut, x, side="right") - 1, 0, n - 1)
        fx = (x - cut[i]) / (cut[i + 1] - cut[i])
        here = r == k
        for j in range(n):
            sel = here & (i == j)
            if sel.any():
                out[sel] = stone_face(k * 7 + j + 3, (cut[j + 1] - cut[j]) / n * w, h / rows, 0.0)(fx[sel], fy[sel]) * (0.94 + 0.10 * ((k * 3 + j * 5) % 7) / 7)
    low = smoothstep(0.86, 1.0, v + 0.14 * fbm(p, 6, 3, 21))
    seams = smoothstep(0.10, 0.02, np.minimum(fy, 1 - fy)) * smoothstep(0.16, 0.30, fbm(p, 3.2, 2, 55))
    return lerp(out, moss_tone(p, v), np.clip(low + seams, 0, 1))


def slates(u, v):
    """Roof: v = 0 at the top. Six rows of blue slates."""
    rows = 6
    y = v * rows
    r = np.floor(y)
    fy = y - r
    n = 8
    x = u * n + 0.5 * (r % 2)
    i = np.floor(x) % n
    fx = x - np.floor(x)
    k = np.sin(i * 12.9 + r * 78.2) * 43758.5453
    k = k - np.floor(k)
    p = flat(np.cos(u * 2 * np.pi), v, 1.0, 2.0, 2)
    p[..., 2] = np.sin(u * 2 * np.pi)
    side = np.minimum(fx, 1 - fx)
    t = 0.44 + 0.22 * (k - 0.5) + 0.14 * fy + 0.10 * fbm(p, 9, 3, 3)
    t = t + 0.24 * smoothstep(0.80, 0.90, fy) * smoothstep(1.0, 0.95, fy) + 0.10 * smoothstep(0.10, 0.05, side)
    c = ramp(t, (0, "#22366f"), (0.5, "#4664b4"), (1, "#8ba4e0"))
    dark = np.clip(smoothstep(0.045, 0.015, side) + smoothstep(0.16, 0.0, fy) * 0.8 + smoothstep(0.975, 1.0, fy), 0, 1)
    return lerp(c, rgb("#18234d"), dark * 0.75)


def cloth(u, v):
    """Banner: gold border along the pointed outline, gold diamond in the middle. The point is at v = 1."""
    w, h = 0.40, 0.92
    x, y = np.abs(u - 0.5) * w, v * h
    tip = 0.20                                 # height of the point
    d = np.minimum(w / 2 - x, y + 0.02)
    slant = ((h - y) - x / (w / 2) * tip) * np.cos(np.arctan2(tip, w / 2))
    d = np.minimum(d, slant)
    p = flat(u, v, w, h, 3)
    fold = np.cos((u - 0.5) * 17 + 0.8 * np.sin(v * 3)) * (0.3 + 0.7 * v)
    blue = ramp(0.48 + 0.24 * fold + 0.10 * noise(p, 9, 2) + 0.03 * noise(p * v3(1, 3, 1), 90, 3) - 0.10 * v, (0, "#122a78"), (0.5, "#2450c0"), (1, "#4f7ce6"))
    gold = ramp(0.55 + 0.22 * fold + 0.12 * noise(p, 26, 5), (0, "#9a6416"), (0.5, "#dba230"), (1, "#ffe08a"))
    c = lerp(blue, gold, smoothstep(0.037, 0.034, d))
    c = lerp(c, rgb("#6d4510"), smoothstep(0.005, 0.0, np.abs(d - 0.036)) * 0.6)
    dx, dy = np.abs(u - 0.5) * w / 0.075, np.abs(y - 0.34) / 0.125
    q = dx + dy
    side = np.where((u < 0.5) ^ (y > 0.34), 0.80, 0.45) + np.where(y < 0.34, 0.08, -0.05)
    c = lerp(c, ramp(side + 0.05 * noise(p, 40, 6), (0, "#9a6416"), (0.5, "#e0a732"), (1, "#ffe79c")), smoothstep(1.0, 0.96, q))
    return lerp(c, rgb("#5c3b10"), smoothstep(0.06, 0.0, np.abs(q - 1.0)) * 0.7)


def metal(tones):
    """Turned metal: v along, bright band where the sky lies on it."""
    def paint(u, v):
        p = flat(np.cos(u * 2 * np.pi), v, 0.5, 2.0, 5)
        p[..., 2] = np.sin(u * 2 * np.pi) * 0.5
        t = 0.50 + 0.16 * fbm(p, 4, 3, 2) + 0.10 * noise(p, 18, 3)
        return ramp(t, (0, tones[0]), (0.5, tones[1]), (1, tones[2]))
    return paint


# Places on masonry.png: x, y, width, height.
WIDE = [(0.25 * i, 0.0, 0.25, 0.125) for i in range(4)] + [(0.0, 0.125, 0.25, 0.125)]
WIDE_MOSS = [(0.25, 0.125, 0.25, 0.125), (0.50, 0.75, 0.25, 0.125), (0.50, 0.875, 0.25, 0.125)]
SQUARE = [(0.50 + 0.125 * i, 0.125, 0.125, 0.125) for i in range(3)]
SQUARE_MOSS = [(0.875, 0.125, 0.125, 0.125)]
ROUND, SLATE, CLOTH = (0.0, 0.25, 0.5, 0.5), (0.5, 0.25, 0.5, 0.25), (0.5, 0.5, 0.25, 0.25)
GOLD, BRONZE, WOOD, DARK = [(0.75 + 0.0625 * i, 0.5, 0.0625, 0.25) for i in range(4)]
IVY = (0.75, 0.75, 0.125, 0.25)


def masonry(name, paint=False):
    o = Prop(name, 2048)
    if paint:
        for i, r in enumerate(WIDE):
            o.swatch(r, stone_face(i + 1, 0.50, 0.25))
        for i, r in enumerate(WIDE_MOSS):
            o.swatch(r, stone_face(i + 11, 0.50, 0.25, (0.24, 0.34, 0.16)[i]))
        for i, r in enumerate(SQUARE):
            o.swatch(r, stone_face(i + 21, 0.25, 0.25))
        o.swatch(SQUARE_MOSS[0], stone_face(29, 0.25, 0.25, 0.28))
        o.swatch(ROUND, courses)
        o.swatch(SLATE, slates)
        o.swatch(CLOTH, cloth)
        o.swatch(GOLD, metal(("#8a5410", "#dc9d2c", "#ffe48e")))
        o.swatch(BRONZE, metal(("#3a2010", "#8a5426", "#d8974e")))
        o.swatch(WOOD, plank(("#2e1a12", "#6a3f28", "#a06a44")))
        o.swatch(DARK, lambda u, v: ramp(v, (0, "#2a211d"), (1, "#0f0b0a")))
        o.swatch(IVY, A.leaf_swatch(LEAF, 3))
    return o


def block(o, rng, c, size, m=None, bevel=0.022, rough=0.006, moss=False, tint=None):
    P, N, U, S, F = stone(c, size, m, bevel, rng, rough)
    tone = rng.uniform(0.86, 1.0) if tint is None else tint
    warm = rng.uniform(-0.025, 0.025)
    col = v3(1 + warm, 1, 1 - warm) * tone
    pick = {}
    for i in range(len(P)):
        w, h = S[i]
        long = w / max(h, 1e-6)
        # Faces that stand on end use the picture sideways.
        turn = long < 0.6
        kind = "wide" if long > 1.45 or turn else "square"
        key = (F[i], kind)
        if key not in pick:
            green = moss and F[i] != 1
            pool = (WIDE_MOSS if green else WIDE) if kind == "wide" else (SQUARE_MOSS if green else SQUARE)
            pick[key] = (pool[rng.integers(len(pool))], rng.random() < 0.5)
        rect, swap = pick[key]
        u = U[i:i + 1]
        if turn:
            u = u[..., ::-1]
        if swap:
            u = np.stack([1 - u[..., 0], u[..., 1]], -1)
        o.add((P[i:i + 1], N[i:i + 1], u), rect, col)


def folded(soup, times):
    """Repeats a swatch `times` times around: every triangle moves into the unit square."""
    P, N, U = soup
    u = U[..., 0] * times
    u = u - np.floor(u.min(1, keepdims=True) + 1e-6)
    return P, N, np.stack([np.clip(u, 0, 1), U[..., 1]], -1)


def ivy(o, rng, spots, size=0.075):
    for at, out in spots:
        out = unit(np.asarray(out, float) + rng.uniform(-0.45, 0.45, 3))
        down = unit(v3(rng.uniform(-0.7, 0.7), -1, rng.uniform(-0.2, 0.5)) + out * 0.5)
        s = size * rng.uniform(0.75, 1.25)
        o.add(leaf(at, np.asarray(at) + down * s, np.cross(out, down), s * 0.85, 0.12, 2, 0.15, ((0, 0.0), (0.42, 1), (1, 0)), up=out), IVY, rng.uniform(0.62, 1.0), 0.15, lit=0.6)


def wall():
    rng = np.random.default_rng(3)
    o = masonry("wall")
    y = 0.0
    for k, (h, cuts) in enumerate(((0.36, (-1.35, -0.95, -0.15, 0.62, 1.35)), (0.34, (-1.35, -0.68, 0.30, 0.92, 1.35)), (0.34, (-1.35, -0.92, -0.18, 0.58, 1.35)))):
        for a, b in zip(cuts[:-1], cuts[1:]):
            block(o, rng, ((a + b) / 2, y + h / 2, 0), (b - a - 0.006, h - 0.004, 0.42), moss=k == 0)
        y += h
    cuts = (-1.39, -0.92, -0.45, 0.10, 0.46, 0.93, 1.39)
    for a, b in zip(cuts[:-1], cuts[1:]):
        block(o, rng, ((a + b) / 2, y + 0.10, 0), (b - a - 0.006, 0.20, 0.52))
    for x in (-1.10, -0.38, 0.34, 1.08):
        block(o, rng, (x, y + 0.20 + 0.135, 0.0), (0.42, 0.27, 0.44), bevel=0.03)
    o.shade(0.4, 0.62)
    o.save(look=False)


def tower():
    rng = np.random.default_rng(4)
    o = masonry("tower")
    n = 28
    body = lathe([(0.74, 0.16), (0.72, 0.30), (0.71, 1.96)], n)
    o.add(folded(body, 2), ROUND)
    foot = lathe([(0.82, 0.0), (0.82, 0.13), (0.80, 0.16), (0.72, 0.19)], n)
    o.add(folded(foot, 7), WIDE_MOSS[0])
    ring = lathe([(0.71, 1.93), (0.89, 1.96), (0.91, 1.98), (0.91, 2.17), (0.89, 2.19), (0.62, 2.20)], n)
    o.add(folded(ring, 8), WIDE[1])
    for k in range(14):
        a = 2 * np.pi * (k + 0.5) / 14
        m = rot((0, 1, 0), np.degrees(a))
        block(o, rng, m @ v3(0, 1.845, 0.765), (0.13, 0.23, 0.15), m, 0.03, 0.0)
    for k in range(8):
        a = 2 * np.pi * (k + 0.0) / 8
        m = rot((0, 1, 0), np.degrees(a))
        block(o, rng, m @ v3(0, 2.30, 0.815), (0.40, 0.24, 0.17), m, 0.03, 0.0)
    # Every row of slates hangs a little over the next.
    prof = []
    for k in range(7):
        t = k / 6
        r = 0.845 - 0.745 * t ** 0.90
        y = 2.24 + 0.60 * t ** 0.97
        if k:
            prof.append((r + 0.022, y))
        prof.append((r, y + 0.004))
    roof = lathe(prof[:-1], n, crease=35)
    o.add(folded(roof, 2), SLATE, 1.0, lit=0.5)
    o.add(lathe([(0.15, 2.80), (0.135, 2.84), (0.05, 2.92), (0.032, 3.0), (0.06, 3.03), (0.065, 3.06), (0.035, 3.09), (0.018, 3.12), (0.022, 3.16), (0.0, 3.23)], 12, crease=70), GOLD)
    # Window with a round arch.
    zz = lambda x: np.sqrt(max(0.71 ** 2 - x ** 2, 0.0))
    for s in (-1, 1):
        for k in range(3):
            block(o, rng, (s * 0.165, 1.04 + 0.125 * k, zz(0.165) + 0.005), (0.085, 0.122, 0.10), None, 0.014, 0.0)
    for k in range(5):
        a = np.radians(-72 + 36 * k)
        m = rot((0, 0, 1), -np.degrees(a))
        x = np.sin(a) * 0.165
        block(o, rng, (x, 1.355 + np.cos(a) * 0.165, zz(x) + 0.012), (0.105, 0.085, 0.10), m, 0.014, 0.0)
    block(o, rng, (0, 0.945, 0.725), (0.46, 0.085, 0.16), None, 0.018, 0.0)
    g = np.array([[(x, y, 0.722) for x in (-0.125, 0, 0.125)] for y in (0.98, 1.36, 1.49)])
    g[2, [0, 2], 0] *= 0.55
    P = grid_tris(g)
    P = P if np.cross(P[0, 1] - P[0, 0], P[0, 2] - P[0, 0])[2] > 0 else P[:, ::-1]
    o.add((P, np.broadcast_to(v3(0, 0, 1), P.shape), np.full(P.shape[:2] + (2,), 0.5)), DARK, 1.0, lit=0.0)
    o.shade(0.4, 0.62)
    o.save(look=False)


def ruin():
    rng = np.random.default_rng(5)
    o = masonry("ruin")
    rows = [
        (0.00, 0.25, 0.46, (-1.24, -0.98, -0.42, -0.02, 0.54, 1.03, 1.24)),
        (0.25, 0.24, 0.44, (-1.24, -0.82, -0.44, 0.24, 0.53, 0.82, 1.09)),
        (0.49, 0.21, 0.40, (-0.97, -0.50, -0.205)), (0.49, 0.22, 0.38, (0.33, 0.53, 0.80)),
        (0.70, 0.15, 0.36, (-0.80, -0.50, -0.205)), (0.71, 0.18, 0.36, (0.33, 0.54)),
        (0.85, 0.19, 0.36, (-0.42, -0.215)), (0.89, 0.16, 0.36, (0.33, 0.49)),
        (1.04, 0.15, 0.36, (-0.36, -0.20)), (1.05, 0.15, 0.36, (0.30, 0.49)),
        (1.20, 0.16, 0.40, (-0.38, 0.02, 0.25)), (1.20, 0.12, 0.36, (0.25, 0.44)),
    ]
    for y, h, d, cuts in rows:
        for a, b in zip(cuts[:-1], cuts[1:]):
            block(o, rng, ((a + b) / 2, y + h / 2, rng.uniform(-0.01, 0.01)), (b - a - 0.005, h - 0.004, d), bevel=0.028, rough=0.010, moss=y < 0.45 and rng.random() < 0.7)
    for k in range(7):
        a = np.radians(-81 + 27 * k)
        block(o, rng, (0.063 + np.sin(a) * 0.225, 0.945 + np.cos(a) * 0.225, 0), (0.118, 0.105, 0.40), rot((0, 0, 1), -np.degrees(a)), 0.018, 0.0)
    for s in (-1, 1):
        for k in range(3):
            block(o, rng, (0.063 + s * 0.225, 0.62 + 0.13 * k, 0), (0.10, 0.126, 0.42), None, 0.016, 0.0)
    block(o, rng, (0.063, 0.525, 0.02), (0.56, 0.085, 0.50), None, 0.02, 0.0)
    spots = []
    for x0, x1, y, long, n in ((-0.72, -0.44, 0.86, 0.62, 58), (-0.24, 0.20, 1.37, 0.20, 34)):
        for k in range(n):
            t = rng.random() ** 1.6
            x = rng.uniform(x0, x1) if t < 0.2 else (x0 + x1) / 2 + rng.normal() * (x1 - x0) * 0.16 * (1.2 - t)
            z = rng.uniform(-0.10, 0.22) if t < 0.12 else 0.205 + 0.02 * rng.random()
            spots.append(((x, y + (0.03 if t < 0.12 else -t * long), z), (0, 1.0, 0.4) if t < 0.12 else (0, 0.25, 1)))
    ivy(o, rng, spots, 0.085)
    o.shade(0.4, 0.62)
    o.save(look=False)


def rubble():
    rng = np.random.default_rng(6)
    o = masonry("rubble")
    for c, s, r, moss in (((-0.27, 0.13, 0.02), (0.34, 0.25, 0.30), ((0, 1, 0.2), 14), True), ((0.06, 0.24, -0.03), (0.32, 0.29, 0.28), ((0.2, 0.3, 1), 33), False), ((0.33, 0.10, 0.0), (0.28, 0.21, 0.26), ((0.1, 1, -0.2), -18), True),
                          ((-0.04, 0.07, 0.20), (0.24, 0.15, 0.17), ((0.1, 1, 0.12), 24), False), ((0.17, 0.045, 0.22), (0.15, 0.10, 0.12), ((0.2, 1, 0), -30), False), ((-0.40, 0.04, 0.22), (0.12, 0.09, 0.10), ((0.1, 1, 0.2), 40), False), ((0.50, 0.035, 0.16), (0.10, 0.075, 0.09), ((0, 1, 0.3), 10), False)):
        block(o, rng, c, s, rot(*r), min(s) * 0.17, min(s) * 0.09, moss)
    o.shade(0.3, 0.65)
    o.save(look=False)




def cloth_sheet(at, z, w=0.42, h=0.96, tip=0.21):
    """Banner cloth with soft folds and a point below."""
    u = np.linspace(0, 1, 9)
    v = np.linspace(0, 1, 9)
    U, V = np.meshgrid(u, v)
    low = h - tip * np.abs(U - 0.5) * 2
    y = -V * low
    zz = z + 0.016 * np.cos((U - 0.5) * 17) * (0.3 + 0.7 * V) + 0.03 * np.sin(V * 2.2)
    G = np.stack([(U - 0.5) * w * (1 - 0.03 * V), y, zz], -1) + np.asarray(at, float)
    T = np.stack([U, V * low / h], -1)
    P, Q = grid_tris(G), grid_tris(T)
    if np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])[:, 2].sum() < 0:
        P, Q = P[:, ::-1], Q[:, ::-1]
    return P, K.corner_normals(P, 80), Q


def crossbar(o, y, z):
    """Gold bar with round ends and two holders; the cloth hangs from it."""
    side = lambda soup: (soup[0] @ rot((0, 0, 1), 90).T, soup[1] @ rot((0, 0, 1), 90).T, soup[2])
    o.add([q + v3(0, y, z) if i == 0 else q for i, q in enumerate(side(lathe([(0.030, -0.38), (0.030, 0.38)], 10, crease=80)))], GOLD)
    for s in (-1, 1):
        knob = side(lathe([(0.030, 0.0), (0.045, 0.012), (0.045, 0.03), (0.032, 0.045), (0.055, 0.08), (0.062, 0.115), (0.045, 0.155), (0.016, 0.18), (0.0, 0.205)], 12, crease=70))
        P = knob[0] * v3(-s, 1, 1) + v3(0.36 * s, y, z)
        o.add((P if s < 0 else P[:, ::-1], (knob[1] * v3(-s, 1, 1)) if s < 0 else (knob[1] * v3(-s, 1, 1))[:, ::-1], knob[2] if s < 0 else knob[2][:, ::-1]), GOLD)
        ring = side(lathe([(0.030, -0.028), (0.050, -0.024), (0.050, 0.024), (0.030, 0.028)], 10, crease=50))
        o.add((ring[0] + v3(0.25 * s, y, z), ring[1], ring[2]), GOLD)


def banner():
    rng = np.random.default_rng(7)
    o = masonry("banner")
    for y, h, w in ((0.0, 0.10, 0.36), (0.10, 0.10, 0.27), (0.20, 0.07, 0.19)):
        block(o, rng, (0, y + h / 2, 0), (w, h, w), None, 0.018, 0.004, y == 0)
    o.add(lathe([(0.042, 0.26), (0.040, 1.30)], 10, crease=80), WOOD)
    for y in (0.30, 0.52):
        o.add(lathe([(0.044, y - 0.035), (0.056, y - 0.028), (0.056, y + 0.028), (0.044, y + 0.035)], 10, crease=50), GOLD)
    crossbar(o, 1.32, 0.03)
    o.add(cloth_sheet((0, 1.30, 0), 0.075, 0.42, 0.88), CLOTH, 1.0, np.zeros(()))
    o.shade(0.3, 0.5)
    o.save(look=False)
    # For a wall: the same bar on two hooks, middle of the bar at the origin.
    o = masonry("banner_wall")
    crossbar(o, 0.0, 0.10)
    for s in (-1, 1):
        o.add(tube([(0.25 * s, -0.02, 0.10), (0.25 * s, -0.12, 0.09), (0.25 * s, -0.17, 0.03), (0.25 * s, -0.12, 0.0)], (0.016, 0.018, 0.018, 0.016), 6, 6), GOLD)
        block(o, rng, (0.25 * s, -0.09, 0.012), (0.055, 0.16, 0.025), None, 0.008, 0.0)
    o.add(cloth_sheet((0, -0.02, 0), 0.115, 0.44, 1.02), CLOTH)
    o.shade(0.3, 0.5, ground=False)
    o.save(look=False)


def brazier():
    rng = np.random.default_rng(8)
    o = masonry("brazier")
    block(o, rng, (0, 0.055, 0), (0.50, 0.11, 0.46), None, 0.022, 0.004, True)
    # Tapered plinth.
    P, N, U, S, F = stone((0, 0.24, 0), (0.42, 0.27, 0.38), None, 0.022, rng, 0.0)
    k = 1 - (P[..., 1:2] - 0.10) * 0.62
    P = P * np.concatenate([k, np.ones_like(k), k], -1)
    o.add((P, K.corner_normals(P, 100), U), SQUARE[0], 0.98)
    block(o, rng, (0, 0.405, 0), (0.40, 0.075, 0.37), None, 0.02, 0.004)
    d = 0.050
    g = v3(0, 0.235, 0.183)
    c = [g + v3(0, d, 0), g + v3(d, 0, 0), g + v3(0, -d, 0), g + v3(-d, 0, 0)]
    top = g + v3(0, 0, 0.018)
    T = np.array([[top, c[(i + 1) % 4], c[i]] for i in range(4)])
    o.add((T, K.corner_normals(T, 10), np.full((4, 3, 2), 0.5)), GOLD)
    bowl = [(0.095, 0.44), (0.13, 0.445), (0.13, 0.465), (0.075, 0.485), (0.070, 0.505), (0.10, 0.525), (0.175, 0.565), (0.225, 0.625), (0.242, 0.672), (0.262, 0.678), (0.262, 0.700), (0.236, 0.704), (0.215, 0.672), (0.0, 0.650)]
    o.add(lathe(bowl, 20, crease=45), BRONZE)
    for s in (-1, 1):
        a = np.linspace(0, 2 * np.pi, 11)
        ring = np.stack([0.268 * s + 0.052 * np.sin(a) * s * 0.9, 0.585 + 0.052 * np.cos(a), 0.012 * np.sin(a)], -1)
        o.add(tube(ring, 0.0115, 6, 13, cap=False), BRONZE, 1.0)
        block(o, rng, (0.250 * s, 0.632, 0), (0.030, 0.045, 0.040), None, 0.008, 0.0)
        o.parts[-1]["C"] *= 0.7
    coals = lathe([(0.20, 0.672), (0.12, 0.70), (0.0, 0.715)], 10, crease=20, wobble=lambda a, h: 1 + 0.08 * np.sin(a * 5))
    o.add((coals[0], coals[1], coals[2] * 0 + 0.5), GOLD, v3(1.0, 0.55, 0.25), lit=0.0)
    o.shade(0.3, 0.6)
    o.save(look=False)


BLUE_GREY = ("#4a4c5a", "#7d7f8e", "#b9b4b4")


def spire():
    rng = np.random.default_rng(12)
    cols = [((0.02, -0.12), (0.52, 3.10, 0.46), 7), ((-0.30, 0.10), (0.44, 2.20, 0.40), 8), ((0.42, 0.02), (0.42, 2.45, 0.42), 9), ((0.12, 0.38), (0.48, 1.95, 0.36), 10), ((-0.62, 0.18), (0.36, 1.45, 0.34), 11), ((0.66, 0.34), (0.40, 1.20, 0.36), 12),
            ((-0.18, 0.62), (0.44, 0.80, 0.32), 13), ((0.40, 0.66), (0.30, 0.62, 0.26), 14), ((-0.72, 0.52), (0.30, 0.52, 0.28), 15), ((0.90, 0.10), (0.30, 0.85, 0.34), 16)]
    parts = []
    for (x, z), r, s in cols:
        g = rock(s, (r[0], r[1] * 1.04, r[2]), 7, 0.05, 0.76)
        parts.append((v3(x, -0.03, z), g))

    def f(p):
        d = None
        for c, g in parts:
            # Columns lean towards the middle a little.
            q = p - c
            q = np.stack([q[..., 0] + 0.10 * c[0] * p[..., 1], q[..., 1], q[..., 2] + 0.10 * c[2] * p[..., 1]], -1)
            e = g(q) * 0.75
            d = e if d is None else join(d, e, 0.03)
        return np.maximum(d, -p[..., 1] - 0.01)

    def fine(p):
        # Long soft faces that run down the rock.
        q = p * v3(1, 0.28, 1)
        f1, f2, who = cells(q + 0.06 * noise(p, 2.4, 3)[..., None], 4.2, 6)
        return f(p) + 0.018 * f1 - 0.02 * who + 0.008 * A.cracks(q, 2.6, 9, 0.04) * smoothstep(0.0, 0.3, noise(p, 1.7, 5)) + 0.004 * fbm(p, 12, 3, 5)
    stone_ = A.rock_paint(BLUE_GREY, None, crack=1.4, crack_tone="#5d6070", some=0.16)

    def paint(p, n, light, edge):
        q = p * v3(1, 0.28, 1)
        _, _, who = cells(q + 0.06 * noise(p, 2.4, 3)[..., None], 4.2, 6)
        c = stone_(p, n, light, edge) * (0.92 + 0.18 * who)[..., None]
        m = smoothstep(0.42, 0.72, n[..., 1] + 0.30 * fbm(p, 6, 3, 9) + 0.12 * noise(p, 26, 4)) * smoothstep(2.35, 2.0, p[..., 1])
        return lerp(c, ramp(0.35 + 0.3 * n[..., 1] + 0.35 * fbm(p, 30, 2, 8), (0, MOSS[0]), (0.5, "#8ba020"), (1, "#b5c63e")) * (0.65 + 0.35 * light)[..., None], m)
    o = Prop("spire", 1024, 1024)
    o.solid(f, v3(-1.25, -0.03, -0.85), v3(1.4, 3.4, 1.15), 0.030, 1800, (0, 0, 1, 1), paint, fine)
    o.shade(0.5, 0.55)
    o.save()


def small_stones():
    """Flat stones let into the ground, and pebbles."""
    def slab(p):
        ring = np.arctan2(p[..., 2], p[..., 0])
        r = np.hypot(p[..., 0] / 0.36, p[..., 2] / 0.24) / (1 + 0.07 * np.sin(ring * 3 + 1) + 0.05 * np.sin(ring * 5) + 0.03 * np.sin(ring * 9 + 2))
        side = (r - 1) * 0.24
        return np.maximum(-join(-side, -(p[..., 1] - 0.034), 0.018) + 0.004 * noise(p, 5, 2), -p[..., 1] - 0.02)
    o = Prop("slab", 256, 256)
    paint = A.rock_paint(("#77675a", "#b09c88", "#d8c8b2"), None, crack=4.5, crack_tone="#6a5a4c", some=0.05)
    o.solid(slab, v3(-0.45, -0.03, -0.35), v3(0.45, 0.08, 0.35), 0.010, 130, (0, 0, 1, 1), paint, lambda p: slab(p) + 0.006 * A.cracks(p, 4.5, 5, 0.04) + 0.003 * fbm(p, 16, 2, 3), relax=3)
    o.shade(0.1, 0.4)
    o.save()
    o = Prop("pebble", 128)
    g = rock(41, (0.105, 0.075, 0.080), 6, 0.02, 0.8)
    o.solid(lambda p: np.maximum(g(p), -p[..., 1] - 0.012), v3(-0.13, -0.02, -0.1), v3(0.13, 0.1, 0.1), 0.008, 80, (0, 0, 1, 1), A.rock_paint(("#7a6a5c", "#ab9c8c", "#d6c9b8"), None, 5.0, 9))
    o.shade(0.1, 0.4)
    o.save()




def _picture():
    import os

    from PIL import Image

    from scenery_kit import OUT
    img, _ = masonry("masonry", True).picture()
    Image.fromarray(np.clip(img[..., :3] * 255 + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "masonry.png"))
    print("PROP masonry picture")


ALL = {"wall": wall, "tower": tower, "ruin": ruin, "rubble": rubble, "banner": banner, "brazier": brazier, "spire": spire, "stones": small_stones, "masonry": _picture}

if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        ALL[n]()
