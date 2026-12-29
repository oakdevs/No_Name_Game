"""Green country and the same land after a fire: oak, fir, bush, boulder, grass, fern, rail fence, embers."""
import sys

import numpy as np

import paints as A
from scenery_kit import (Prop, K, ball, bone, box, cells, fbm, join, lathe, leaf, lerp, merge, moved, noise, ramp, rgb, rot, smoothstep, spline, stone, tube, unit, v3)

LEAF = ("#4f7012", "#98b829", "#dde766")
CROWN = ("#3f6312", "#6f961c", "#a3bf2c", "#d3e05a")


# ---------------------------------------------------------------- oak

def oak_wood(burned=False):
    """Trunk of five strands wound around each other; every strand ends in a branch."""
    w = A.Strands(0.030)
    rng = np.random.default_rng(4)
    ends = {
        0: ([(0.42, 1.46, 0.12), (0.92, 1.60, 0.16), (1.42, 1.70, 0.10), (1.95, 1.96, 0.02)], (0.155, 0.120, 0.080, 0.030)),
        1: ([(0.10, 1.75, -0.12), (0.34, 2.22, -0.10), (0.62, 2.62, -0.02)], (0.150, 0.100, 0.035)),
        2: ([(-0.25, 1.72, -0.10), (-0.44, 2.16, -0.10), (-0.38, 2.75, 0.0)], (0.150, 0.095, 0.030)),
        3: ([(-0.46, 1.46, 0.04), (-0.95, 1.70, 0.05), (-1.45, 2.05, 0.05)], (0.150, 0.100, 0.030)),
        4: ([(-0.08, 1.68, 0.18), (0.02, 2.05, 0.36), (0.24, 2.42, 0.42)], (0.140, 0.085, 0.030)),
    }
    for i in range(5):
        a0 = np.radians(72 * i + 10)
        pts, rad = [], []
        for y, r, turn, th in ((-0.05, 0.70, -10, 0.090), (0.06, 0.50, 0, 0.140), (0.26, 0.345, 18, 0.180), (0.62, 0.235, 62, 0.185), (0.98, 0.205, 112, 0.178), (1.26, 0.215, 146, 0.168)):
            a = a0 + np.radians(turn)
            pts.append((np.sin(a) * r * 1.08, y, np.cos(a) * r * 0.86))
            rad.append(th)
        # The branch that lies nearest to where the strand comes out.
        last = np.array(pts[-1])
        ends_left = sorted(ends, key=lambda k: np.linalg.norm(np.array(ends[k][0][0]) - last))
        e = ends.pop(ends_left[0])
        w.add(pts + e[0], rad + list(e[1]), 22)
    twigs = [((0.92, 1.60, 0.16), (1.22, 1.50, 0.30), (1.50, 1.42, 0.34), 0.055), ((1.42, 1.70, 0.10), (1.70, 1.66, -0.06), (1.98, 1.58, -0.10), 0.045),
             ((-0.95, 1.70, 0.05), (-1.22, 1.68, 0.20), (-1.50, 1.60, 0.24), 0.05), ((0.34, 2.22, -0.10), (0.75, 2.34, -0.22), (1.10, 2.30, -0.25), 0.055),
             ((-0.44, 2.16, -0.10), (-0.80, 2.36, -0.16), (-1.10, 2.62, -0.12), 0.05), ((0.42, 1.46, 0.12), (0.62, 1.80, 0.02), (0.98, 2.02, -0.04), 0.07)]
    for a, b, c, r in twigs:
        w.add([a, b, c], (r, r * 0.75, r * 0.35), 7)
    if burned:
        for a, b, c, r in list(twigs):
            tip = np.array(c)
            for s in (-1, 1):
                d = unit(np.array(c) - np.array(b)) @ rot((0.3, 0.2, 1), 38 * s).T
                w.add([tip - d * 0.03, tip + d * 0.13, tip + d * 0.22 + v3(0, 0.05, 0)], (r * 0.45, r * 0.33, r * 0.16), 4)
        for tip, d in (((1.95, 1.96, 0.02), (0.7, 0.7, 0.1)), ((0.62, 2.62, -0.02), (0.3, 1, 0.1)), ((-0.38, 2.75, 0.0), (0.2, 1, 0.1)), ((-1.45, 2.05, 0.05), (-0.8, 0.7, 0)), ((0.24, 2.42, 0.42), (0.2, 1, 0.2))):
            for s in (-1, 1):
                q = unit(v3(*d)) @ rot((0.1, 0.2, 1), 34 * s).T
                w.add([v3(*tip) - q * 0.02, v3(*tip) + q * 0.17, v3(*tip) + q * 0.30 + v3(0, 0.03, 0)], (0.032, 0.024, 0.012), 4)
    return w


def oak_moss(p, n):
    low = smoothstep(0.62, 0.20, p[..., 1] + 0.35 * fbm(p, 3.0, 3, 12)) * smoothstep(0.12, 0.40, fbm(p, 2.4, 3, 31) + 0.35 * n[..., 1])
    high = smoothstep(0.55, 0.85, n[..., 1] + 0.5 * fbm(p, 4, 2, 6)) * smoothstep(0.9, 1.3, p[..., 1])
    return np.clip(low + high * 0.9, 0, 1)


def rosette(rng, at, size, down=0.5, petals=6):
    """A bunch of big round-ended leaves around one point, hanging a little."""
    out = []
    face = unit(v3(rng.uniform(-0.45, 0.45), rng.uniform(-0.55, 0.15), rng.uniform(0.6, 1.0)))
    x = unit(np.cross(face, v3(0, 1, 0)))
    y = np.cross(x, face)
    turn = rng.uniform(0, 360)
    for k in range(petals):
        a = np.radians(turn + 360.0 * k / petals + rng.uniform(-8, 8))
        # Every second leaf lies a little further back.
        d = unit(x * np.cos(a) + y * np.sin(a) + face * (0.28 if k % 2 else 0.02) + v3(0, -down * 0.35, 0))
        long = size * rng.uniform(0.90, 1.12)
        side = unit(np.cross(face, d))
        n = unit(np.cross(d, side))
        n = n if n @ face > 0 else -n
        rows = []
        for t, w, back in ((0.0, 0.16, 0.0), (0.60, 0.46, 0.02), (1.0, 0.24, 0.13)):
            mid = at + d * long * t + n * long * (0.10 * np.sin(np.pi * t) - 0.12 * t * t)
            rows.append([mid - side * w * long - d * back * long - n * w * long * 0.22, mid, mid + side * w * long - d * back * long - n * w * long * 0.22])
        G = np.array(rows)
        T = np.stack(np.broadcast_arrays(np.array([0.0, 0.5, 1.0])[None], np.array([1.0, 0.40, 0.0])[:, None]), -1)
        P, U = K.grid_tris(G), K.grid_tris(T)
        f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        if (f @ n).sum() < 0:
            P, U = P[:, ::-1], U[:, ::-1]
        # Lit softly, like one bunch and not like many flat pieces.
        out.append((P, unit(K.corner_normals(P, 80) * 0.55 + face * 0.35 + v3(0, 0.45, 0)), U))
    return out


def oak():
    w = oak_wood()
    o = Prop("oak", 1024, 1024)
    lo, hi = v3(-1.75, -0.02, -0.85), v3(2.15, 2.95, 0.95)
    o.solid(lambda p: np.maximum(w.field(p), -p[..., 1] - 0.01), lo, hi, 0.024, 1000, (0, 0, 1, 0.70), A.bark(w, oak_moss),
            lambda p: np.maximum(w.detailed(0.009)(p), -p[..., 1] - 0.01))
    # Masses of leaves that close the crown from above and behind.
    lumps = [((0.62, 2.72, -0.18), (0.62, 0.40, 0.50)), ((-0.40, 2.86, -0.10), (0.66, 0.42, 0.52)), ((-1.32, 2.38, 0.0), (0.56, 0.36, 0.44)), ((1.62, 2.30, -0.08), (0.62, 0.34, 0.44)), ((0.15, 3.12, -0.05), (0.58, 0.36, 0.46))]

    def crown(p):
        d = None
        for c, r in lumps:
            q = ball(p, c, r)
            d = q if d is None else join(d, q, 0.05)
        return d
    o.solid(crown, v3(-2, 1.9, -0.75), v3(2.4, 3.6, 0.6), 0.055, 280, (0, 0.70, 0.72, 0.30), A.leaf_paint(CROWN, 4.5), A.leafy(crown, 4.5, 0.07), bottom=False)
    r = o.swatch((0.74, 0.72, 0.24, 0.26), A.leaf_swatch(LEAF, slope=0.72))
    rng = np.random.default_rng(11)
    # Tufts hang from the branches: the long one to the right is the frame of the picture.
    spots = []
    for path, n in ((((0.55, 1.62, 0.18), (1.0, 1.66, 0.22), (1.45, 1.76, 0.14), (2.02, 1.98, 0.05)), 12), (((1.22, 1.50, 0.30), (1.38, 1.45, 0.32), (1.52, 1.42, 0.34)), 3), (((1.6, 1.68, 0), (1.82, 1.62, -0.05), (2.0, 1.56, -0.10)), 4),
                    (((-0.7, 1.68, 0.12), (-1.0, 1.76, 0.1), (-1.25, 1.88, 0.1), (-1.50, 2.02, 0.05)), 5), (((-1.2, 1.66, 0.2), (-1.35, 1.62, 0.2), (-1.52, 1.58, 0.22)), 2),
                    (((0.40, 2.25, 0.35), (0.8, 2.30, 0.3), (1.25, 2.18, 0.30), (1.9, 2.12, 0.2)), 5), (((-1.6, 2.2, 0.3), (-0.9, 2.45, 0.42), (-0.2, 2.6, 0.45), (0.4, 2.58, 0.45)), 5)):
        for q in spline(path, (np.arange(n) + 0.5) / n):
            spots.append(q + rng.uniform(-1, 1, 3) * v3(0.05, 0.075, 0.09))
    for q in spots:
        tone = rng.uniform(0.86, 1.0)
        for k, one in enumerate(rosette(rng, q, rng.uniform(0.185, 0.235))):
            # The leaves that lie further back are darker, so that a bunch does not melt into one shape.
            o.add(one, r, tone * (1.0 if k % 2 else 0.72) * v3(1, 1, 0.92), 0.5, lit=0.55)
    o.shade(0.5, 0.75)
    o.save()

    b = oak_wood(True)
    o = Prop("oak_burned", 1024, 1024)
    o.solid(lambda p: np.maximum(b.field(p), -p[..., 1] - 0.01), v3(-1.95, -0.02, -0.85), v3(2.35, 3.15, 0.95), 0.024, 2400, (0, 0, 1, 1), A.charred(b),
            lambda p: np.maximum(b.detailed(0.016)(p), -p[..., 1] - 0.01))
    o.shade(0.5, 0.7)
    o.save()


# ---------------------------------------------------------------- fir

FIR = ("#1a4d42", "#38826a", "#86c6a2")
# Height where the boughs of a tier grow, height of their ends, reach, number.
TIERS = [(1.40, 0.55, 1.02, 9), (1.78, 0.95, 0.86, 8), (2.14, 1.36, 0.70, 7), (2.48, 1.76, 0.54, 7), (2.78, 2.14, 0.39, 6), (3.05, 2.46, 0.25, 5)]


def bough(top, low, r, a, width, rows=5, cols=3, swell=0.10, arch=0.13, tilt=0.0):
    """One fan-shaped bough: narrow at the stem, wide and round at the end, arched like a roof tile."""
    t = np.linspace(0, 1, rows + 1)
    x = np.linspace(-1, 1, cols + 1)
    out = v3(np.sin(a), 0, np.cos(a) * 0.88)
    side = v3(np.cos(a), 0, -np.sin(a))
    # Falls steeply at the stem and flares out towards the end.
    far = r * (0.05 + 0.95 * t ** 1.25)
    high = top + (low - top) * t ** 0.86 + swell * r * np.sin(np.pi * t) * 0.4
    w = np.interp(t, [0, 0.3, 0.65, 0.88, 1.0], [0.16, 0.50, 0.90, 1.0, 0.72]) * width / 2
    # The rim is a rounded scallop: its middle reaches further than its corners.
    round_ = (1 - x ** 2)[None] * (t ** 4)[:, None] * width * 0.27
    G = v3(0, 1, 0) * (high[:, None] - (arch * width * (x ** 2)[None] * t[:, None]) + tilt * width * x[None] * t[:, None] - round_ * 0.75)[..., None] + out * (far[:, None] + round_)[..., None] + side * (x[None] * w[:, None])[..., None]
    T = np.stack(np.broadcast_arrays((x[None] + 1) / 2, (1 - t)[:, None]), -1)
    P, U = K.grid_tris(G), K.grid_tris(T)
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    if (f @ (out * 0.6 + v3(0, 1, 0))).sum() < 0:
        P, U = P[:, ::-1], U[:, ::-1]
    N = K.corner_normals(P, 80)
    # Shaded a little like the whole cone, so that a tier reads as one soft skirt.
    N = unit(N * 0.7 + unit(out + v3(0, 0.45, 0)) * 0.5)
    return P, N, U


def fir_skirts(rng, width=1.20, under=0.86):
    """Overlapping boughs, tier by tier. Yields (soup, tier, layer)."""
    for ti, (top, low, r, n) in enumerate(TIERS):
        for li in (0, 1):
            for k in range(n):
                a = 2 * np.pi * (k + 0.5 * li + 0.35 * ti) / n + rng.uniform(-0.03, 0.03)
                rr = r * (1 if li == 0 else under) * rng.uniform(0.94, 1.05)
                yield bough(top - 0.05 * li, low + (0.0 if li == 0 else -0.035) + rng.uniform(-0.025, 0.025), rr, a, 2 * np.pi * r / n * width, 4 if li == 0 else 3, 4 if li == 0 else 2, tilt=0.10), ti, li


def fir_trunk(w):
    for k in range(5):
        a = np.radians(72 * k + 20)
        o = v3(np.sin(a), 0, np.cos(a))
        w.add([o * 0.34 + v3(0, -0.03, 0), o * 0.20 + v3(0, 0.10, 0), o * 0.10 + v3(0, 0.34, 0), o * 0.055 + v3(0, 0.75, 0), v3(0, 1.3, 0)], (0.05, 0.075, 0.085, 0.085, 0.06), 9)
    return w


def fir_swatch(tones, rim=0.0, seed=0):
    def paint(u, v):
        x = np.abs(u - 0.5) * 2
        q = np.stack([u * 9 + (u - 0.5) * (1 - v) * 3, v * 1.1, np.full_like(u, seed)], -1)
        s = 0.6 * noise(q, 2.2, 3) + 0.4 * noise(q * v3(2.6, 1.6, 1), 2.2, 5)
        t = 0.20 + 0.52 * (1 - v) ** 1.3 + 0.20 * s + 0.10 * (1 - x)
        t = t + rim * smoothstep(0.20, 0.02, v + 0.04 * s)
        return ramp(t, (0, tones[0]), (0.45, tones[1]), (1, tones[2]))
    return paint


def fir():
    for name, tones in (("fir", FIR), ("fir_burned", ("#1e1a19", "#4a4341", "#8a7a70"))):
        o = Prop(name, 512, 512)
        w = fir_trunk(A.Strands(0.03))
        o.solid(w.field, v3(-0.42, -0.02, -0.42), v3(0.42, 1.0, 0.42), 0.02, 300, (0, 0, 0.5, 0.6), A.bark(w) if name == "fir" else A.charred(w, 0.4), w.detailed(0.012))
        r = [o.swatch((0.5 + 0.25 * k, 0, 0.25, 0.6), fir_swatch(tones, 0.10 if name == "fir" else 0.0, k)) for k in range(2)]
        if name == "fir_burned":
            for k in range(2):
                o.swatches.pop(0)
            r = [o.swatch((0.5 + 0.25 * k, 0, 0.25, 0.6), (lambda k: lambda u, v: lerp(fir_swatch(tones, 0, k)(u, v), ramp(1 - v * 6, (0, "#6b4632"), (1, "#c07a4a")), smoothstep(0.24, 0.03, v + 0.05 * noise(np.stack([u * 9, v * 4, u * 0], -1), 1.5, 4))))(k)) for k in range(2)]
        dark = o.swatch((0, 0.65, 0.2, 0.2), lambda u, v: np.broadcast_to(rgb(tones[0]) * 0.8, u.shape + (3,)))
        core, n, u = lathe([(0.10, 0.80), (0.48, 0.82), (0.26, 1.40), (0.14, 2.0), (0.02, 2.8)], 8)
        o.add((core, n, u), dark)
        rng = np.random.default_rng(3)
        for s, ti, li in fir_skirts(rng):
            o.add(s, r[(ti + li) % 2], rng.uniform(0.86, 1.0) * v3(1, 1, 1), 0.05 + 0.03 * ti, lit=0.85)
        o.shade(0.45, 0.80)
        o.save()


# ---------------------------------------------------------------- bush, boulder

def bush():
    rng = np.random.default_rng(8)
    lumps = [((0, 0.34, 0), 0.20), ((0.20, 0.25, 0.0), 0.17), ((-0.21, 0.23, 0.0), 0.17), ((0.30, 0.13, 0.0), 0.14), ((-0.31, 0.12, 0.0), 0.14), ((0, 0.18, 0.05), 0.20), ((0.16, 0.08, 0.06), 0.17), ((-0.16, 0.08, 0.06), 0.17)]
    # Small round tufts all over the big masses, like a cloud.
    core = lumps[:]
    for k in range(34):
        c, r = core[k % len(core)]
        d = unit(v3(rng.normal(), abs(rng.normal()) * 0.8 - 0.15, rng.normal() * 0.8 + 0.25))
        q = v3(*c) + d * r * 0.86
        if q[1] > 0.05:
            lumps.append((q, rng.uniform(0.062, 0.095)))

    def f(p):
        d = None
        for c, r in lumps:
            q = ball(p, c, r)
            d = q if d is None else join(d, q, 0.012)
        return np.maximum(d, -p[..., 1] - 0.005)
    o = Prop("bush", 512, 512)
    o.solid(f, v3(-0.55, -0.02, -0.45), v3(0.55, 0.70, 0.45), 0.012, 1050, (0, 0, 1, 1), A.leaf_paint(CROWN, 9, 2.4), A.leafy(f, 9, 0.018))
    o.shade(0.3, 0.6)
    ash = ("#1d1917", "#3d3634", "#665b56", "#8d7f77")
    o.save(variants={"bush_burned": {0: A.leaf_paint(ash, 9, 2.4)}})


# ---------------------------------------------------------------- boulder

def rock(seed, r, cuts=7, blend=0.05, low=0.72):
    """Rounded boulder with a few broad faces."""
    rng = np.random.default_rng(seed)
    r = np.asarray(r, float)
    planes = []
    for k in range(cuts):
        a = 2 * np.pi * (k + rng.uniform(-0.2, 0.2)) / cuts
        n = unit(v3(np.cos(a), rng.uniform(0.15, 0.75), np.sin(a)) / r * r.mean())
        planes.append((n, np.linalg.norm(n * r) * rng.uniform(low, 0.94)))

    def f(p):
        d = ball(p, (0, 0, 0), r)
        for n, h in planes:
            d = -join(-d, -(p @ n - h), blend)
        return d + 0.012 * fbm(p, 2.2 / r.max(), 3, seed)
    return f


GREY = ("#565760", "#8d8a8c", "#c6bfb8")


def boulder():
    base = rock(5, (0.50, 0.58, 0.34), 8, 0.06, 0.74)

    def cap(p):
        edge = 0.33 + 0.16 * noise(p * v3(1, 0, 1), 3.2, 4) + 0.05 * noise(p, 13, 6) - 0.12 * p[..., 0]
        top = smoothstep(-0.012, 0.030, p[..., 1] - edge)
        spots = smoothstep(0.42, 0.50, noise(p, 3.6, 19) + 0.12 * noise(p, 16, 3)) * smoothstep(0.30, 0.18, p[..., 1])
        return np.clip(top + spots, 0, 1)

    def f(p):
        return np.maximum(base(p), -p[..., 1] - 0.005)

    def shape(p):
        return f(p) - 0.016 * cap(p)

    def fine(p):
        m = cap(p)
        return f(p) - m * (0.020 + 0.012 * fbm(p, 30, 2, 8)) + (1 - m) * (0.008 * A.cracks(p, 2.6, 5, 0.04) * smoothstep(0.15, 0.35, fbm(p, 1.9, 2, 14)) + 0.004 * fbm(p, 14, 3, 5))
    o = Prop("boulder", 512, 512)
    o.solid(shape, v3(-0.62, -0.02, -0.5), v3(0.62, 0.72, 0.5), 0.017, 750, (0, 0, 1, 1), A.rock_paint(GREY, cap), fine)
    o.shade(0.3, 0.55)

    def ashes(p, n, light, edge):
        c = A.rock_paint(("#1f1d1f", "#454143", "#77706d"), None, crack_tone="#7a4a2c")(p, n, light, edge)
        return lerp(c, ramp(0.4 + 0.3 * n[..., 1] + 0.3 * fbm(p, 38, 2, 8), (0, "#77727a"), (1, "#c9c5c8")) * (0.7 + 0.3 * light)[..., None], cap(p) * 0.92)
    o.save(variants={"boulder_burned": {0: ashes}})


# ---------------------------------------------------------------- grass, fern

def grass():
    """One tuft; the colours come from the corners and can be tinted per tuft."""
    o = Prop("grass", 64)
    r = o.swatch((0, 0, 1, 1), lambda u, v: np.ones(u.shape + (3,)))
    rng = np.random.default_rng(2)
    n = 10
    for k in range(n):
        a = 2 * np.pi * k * 0.382
        s = (k + 0.7) / n
        base = v3(np.sin(a), 0, np.cos(a)) * 0.060 * s
        tall = 0.125 * (1.15 - 0.55 * s) * rng.uniform(0.85, 1.15)
        out = v3(np.sin(a), 0, np.cos(a))
        side = v3(np.cos(a), 0, -np.sin(a)) * 0.0115
        t = np.array([0, 0.5, 1.0])
        c = base + v3(0, 1, 0) * (tall * t * (1 - 0.16 * s * t))[:, None] + out * (tall * (0.12 + 0.75 * s) * t ** 2)[:, None]
        w = np.array([1.0, 0.85, 0.0])[:, None]
        G = np.stack([c - side * w, c + side * w], 1)
        P = K.grid_tris(G)
        T = K.grid_tris(np.broadcast_to(t[:, None, None], G.shape[:2] + (1,)))[..., 0]
        good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-9
        P, T = P[good], T[good]
        # Lit like the ground they stand on, only the points lean outwards.
        N = np.broadcast_to(unit(v3(0, 1, 0) + out * 0.35), P.shape)
        tint = ramp(T * rng.uniform(0.85, 1.0), (0, "#8c8c8c"), (0.45, "#c4c4c4"), (1, "#ffffff"))
        o.add((P, N, np.zeros(P.shape[:2] + (2,)) + 0.5), r, tint, T ** 2 * 0.8, lit=0.0)
    o.save(look=False)


def flower():
    """Meadow flower on a short stem, white; tinted per flower. The middle is yellow."""
    o = Prop("flower", 64)
    r = o.swatch((0, 0, 0.5, 1), lambda u, v: ramp(1 - v, (0, "#d8d4c0"), (0.4, "#ffffff"), (1, "#ffffff")))
    y = o.swatch((0.5, 0, 0.25, 1), lambda u, v: np.broadcast_to(rgb("#ffc62a"), u.shape + (3,)))
    g = o.swatch((0.75, 0, 0.25, 1), lambda u, v: np.broadcast_to(rgb("#7fa82c"), u.shape + (3,)))
    top = v3(0.004, 0.085, 0.006)
    up = unit(v3(0.1, 1, 0.55))
    x = unit(np.cross(up, v3(0, 0, 1)))
    z = np.cross(x, up)
    for k in range(5):
        a = 2 * np.pi * k / 5
        d = x * np.cos(a) + z * np.sin(a)
        s = leaf(top + d * 0.004, top + d * 0.030 + up * 0.006, np.cross(up, d), 0.024, 0, 2, 0, ((0, 0.0), (0.65, 1), (1, 0.0)), up=up)
        o.add((s[0], np.broadcast_to(unit(up + v3(0, 0.4, 0)), s[0].shape), s[2]), r, 1.0, 0.6, lit=0)
    o.add(lathe([(0.0085, 0.0), (0.0, 0.007)], 5, top + up * 0.002), y, 1.0, 0.6, lit=0)
    o.add(tube([(0, 0, 0), top * v3(0.5, 0.55, 0.3), top], (0.0025, 0.002, 0.002), 3, 3, cap=False), g, 1.0, 0.3, lit=0)
    o.save()


def fern():
    rng = np.random.default_rng(5)
    for name, tones in (("fern", ("#3f7a18", "#86b62c", "#d2e268")), ("fern_burned", ("#241c18", "#5f4030", "#b07548"))):
        rng = np.random.default_rng(5)
        o = Prop(name, 256)
        r = o.swatch((0, 0, 0.5, 1), A.leaf_swatch(tones, 0))
        stem = o.swatch((0.5, 0, 0.5, 1), lambda u, v: np.broadcast_to(rgb(tones[1]) * 0.8, u.shape + (3,)))
        for k in range(8):
            a = np.radians(360 * k / 8 + rng.uniform(-14, 14))
            out = v3(np.sin(a), 0, np.cos(a) * 0.9)
            up, far = [(0.40, 0.15), (0.20, 0.31), (0.29, 0.26), (0.17, 0.28)][k % 4]
            path = [v3(0, 0, 0) + out * 0.01, out * far * 0.30 + v3(0, up * 0.62, 0), out * far * 0.66 + v3(0, up * 0.98, 0), out * far * 1.02 + v3(0, up * 0.92, 0), out * far * 1.26 + v3(0, up * 0.66, 0)]
            t = np.linspace(0.22, 0.97, 10)
            c = spline(path, t)
            d = unit(np.gradient(c, axis=0))
            side = unit(np.cross(d, v3(0, 1, 0) + out * 0.2))
            n = np.cross(side, d)
            size = 0.092 * np.sin(np.pi * np.clip(t * 0.80 + 0.10, 0, 1)) ** 0.9
            for i in range(len(t)):
                for s in (-1, 1):
                    tip = c[i] + side[i] * s * size[i] + d[i] * size[i] * 0.55 - n[i] * size[i] * 0.12
                    o.add(leaf(c[i], tip, d[i], size[i] * 0.42, 0.06, 2, 0.1, ((0, 0.0), (0.45, 1), (1, 0)), up=n[i]), r, 0.72 + 0.28 * i / len(t), 0.35 * t[i], lit=0.6)
            o.add(leaf(c[-1], c[-1] + d[-1] * 0.05, side[-1], 0.022, 0, 2, 0.1, ((0, 0.0), (0.45, 1), (1, 0)), up=n[-1]), r, 1.0, 0.35, lit=0.6)
            o.add(tube(path, (0.006, 0.005, 0.004, 0.003, 0.0015), 3, 5, cap=False), stem, 0.9, 0.2, lit=0.6)
        o.shade(0.2, 0.6)
        o.save()


# ---------------------------------------------------------------- rail fence, embers

def plank(tones, hot=False, seed=0):
    """Side of a round timber: u around, v along."""
    def paint(u, v):
        q = np.stack([np.cos(u * 2 * np.pi) * 1.4, np.sin(u * 2 * np.pi) * 1.4, v * 1.3 + seed], -1)
        g = noise(q, 2.2, 1) * 0.55 + noise(q * v3(2.4, 2.4, 1.1), 2.4, 2) * 0.45
        line = smoothstep(0.0, 0.10, np.abs(g))
        t = 0.30 + 0.38 * line + 0.35 * g + 0.10 * fbm(q, 3, 3, 9)
        c = ramp(t, (0, tones[0]), (0.5, tones[1]), (1, tones[2]))
        if not hot:
            return c
        h = (1 - line) * smoothstep(0.05, 0.4, noise(q, 1.3, 40))
        return np.concatenate([lerp(c, ramp(h, (0, "#c03a08"), (1, "#ffb040")), np.clip(h * 1.5, 0, 1)), (1 - np.clip(h * 1.3, 0, 1))[..., None]], -1)
    return paint


def rings(tones):
    """Sawn end of a timber."""
    def paint(u, v):
        x, y = u * 2 - 1, v * 2 - 1
        r = np.hypot(x, y) + 0.05 * noise(np.stack([x, y, x * 0], -1), 2.5, 3)
        t = 0.62 + 0.22 * np.cos(r * 24) * smoothstep(1.0, 0.7, r) - 0.5 * smoothstep(0.80, 0.98, r)
        k = np.arctan2(y, x)
        t = t - 0.35 * smoothstep(0.985, 1.0, np.cos(k * 5 + 2 * r)) * smoothstep(0.15, 0.4, r)
        return ramp(t, (0, tones[0]), (0.5, tones[1]), (1, tones[2]))
    return paint


def flat_uv(soup, axis, c, r):
    """Projects an end cap onto the unit square."""
    P, N, U = soup
    i, j = [k for k in range(3) if k != axis]
    return P, N, np.stack([(P[..., i] - c[i]) / r * 0.48 + 0.5, (P[..., j] - c[j]) / r * 0.48 + 0.5], -1)


def post(o, side, end, at, r, h, rng, sides=12):
    lean = lambda a, y: 1 + 0.04 * np.sin(a * 2 + at[0] * 5) + 0.03 * np.sin(a * 3 + 1)
    P, N, U = lathe([(r * 1.10, -0.02), (r * 1.02, 0.06), (r * 0.96, h * 0.5), (r, h - 0.045), (r * 0.93, h - 0.012), (r * 0.80, h)], sides, at, wobble=lean, crease=55)
    o.add((P, N, U), side, 1.0)
    top = lathe([(r * 0.80, h), (0.0, h + 0.006)], sides, at, wobble=lean, crease=80)
    o.add(flat_uv(top, 1, at, r * 0.82), end)


def fence(name, tones, hot):
    rng = np.random.default_rng(6)
    o = Prop(name, 512)
    side = o.swatch((0, 0, 0.6, 1), plank(tones, hot))
    end = o.swatch((0.62, 0, 0.36, 0.36), rings(tones))
    for x in (-0.46, 0.46):
        post(o, side, end, v3(x, 0, 0), 0.085, 0.60, rng)
    for y, r, sag in ((0.42, 0.048, 0.016), (0.20, 0.050, -0.012)):
        path = [(-0.60, y + 0.01, 0.012), (-0.2, y - sag, 0.02), (0.2, y - sag, 0.02), (0.60, y + 0.008, 0.012)]
        o.add(tube(path, (r * 0.92, r, r * 0.97, r * 0.90), 10, 6, turn=1.0), side, 1.0)
        for s in (-1, 1):
            c = v3(0.602 * s, y + 0.009, 0.012)
            cap = tube([c - v3(0.004 * s, 0, 0), c + v3(0.004 * s, 0, 0)], (r * 0.88, r * 0.80), 10, 2)
            o.add(flat_uv(cap, 0, c, r * 0.9), end)
    o.shade(0.3, 0.7)
    o.save()


def embers():
    rng = np.random.default_rng(9)
    coals = []
    for k in range(9):
        a = rng.uniform(0, 2 * np.pi)
        far = 0.0 if k == 0 else (0.11 if k < 5 else 0.19)
        a = k * 2.4
        size = 0.085 if k == 0 else (0.070 if k < 5 else 0.040)
        coals.append((v3(np.sin(a) * far, 0.075 if k == 0 else size * 0.45, np.cos(a) * far * 0.8), rock(30 + k, (size * 1.15, size * 0.9, size), 6, 0.012, 0.66), rot(rng.normal(size=3), rng.uniform(0, 60))))

    def f(p):
        d = None
        for c, g, m in coals:
            q = g((p - c) @ m)
            d = q if d is None else np.minimum(d, q)
        return np.maximum(d, -p[..., 1] - 0.004)

    def paint(p, n, light, edge):
        c = ramp(0.35 + 0.3 * n[..., 1] + 0.25 * fbm(p, 14, 3, 2) + 0.2 * edge, (0, "#1b1514"), (0.5, "#4a3a35"), (1, "#8a6f62"))
        mid = np.exp(-((p[..., 0] / 0.13) ** 2 + (p[..., 2] / 0.12) ** 2 + ((p[..., 1] - 0.05) / 0.07) ** 2))
        h = np.clip(smoothstep(0.75, 0.25, light) * (0.25 + mid * 1.2) + A.cracks(p, 13, 3, 0.05) * mid * 0.8, 0, 1)
        return np.concatenate([lerp(c, ramp(h, (0, "#a02a05"), (0.5, "#ff6a10"), (1, "#ffd060")), np.clip(h * 1.4, 0, 1)), (1 - h)[..., None]], -1)
    o = Prop("embers", 256)
    o.solid(f, v3(-0.3, -0.02, -0.26), v3(0.3, 0.2, 0.26), 0.007, 550, (0, 0, 1, 1), paint)
    o.save()


ALL = {"oak": oak, "fir": fir, "bush": bush, "boulder": boulder, "grass": grass, "flower": flower, "fern": fern,
       "fence": lambda: fence("fence", ("#6b3f1e", "#a8703c", "#d3a066"), False), "fence_burned": lambda: fence("fence_burned", ("#17110f", "#41332d", "#7d6252"), True), "embers": embers}

if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        ALL[n]()
