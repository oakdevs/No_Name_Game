"""Snow and ice: snowed-in fir, capped boulder, ice crystals, frozen tree."""
import sys

import numpy as np

import paints as A
from green import bough, FIR, TIERS, fir_swatch, fir_trunk, rock
from scenery_kit import Prop, K, ball, box, cells, chain, fbm, grid_tris, join, lathe, leaf, lerp, merge, noise, ramp, rgb, rot, smoothstep, spline, tube, unit, v3

SNOW = ("#8f9fd0", "#d3dcf2", "#fffdfa")
SLATE = ("#3a4668", "#5f7197", "#9db0cf")


def snow_tone(p, n, light, edge):
    t = 0.52 + 0.30 * n[..., 1] + 0.10 * n[..., 2] - 0.10 * n[..., 0] + 0.10 * fbm(p, 5, 3, 3) + 0.03 * noise(p, 70, 4) + 0.10 * np.clip(edge, -1, 1)
    return ramp(t * (0.62 + 0.38 * light), (0.1, SNOW[0]), (0.55, SNOW[1]), (0.95, SNOW[2]))


def snow_fir():
    o = Prop("snow_fir", 512, 0)
    w = fir_trunk(A.Strands(0.03))
    o.solid(w.field, v3(-0.42, -0.02, -0.42), v3(0.42, 0.8, 0.42), 0.02, 200, (0, 0, 0.4, 0.4), A.bark(w), w.detailed(0.012))
    tones = ("#154a48", "#2c776c", "#6fb5a2")
    g = [o.swatch((0.5 + 0.25 * k, 0, 0.25, 0.6), fir_swatch(tones, 0.0, k)) for k in range(2)]

    def snow(u, v):
        p = np.stack([u * 2.0, v * 2.0, np.zeros_like(u)], -1)
        x = np.abs(u - 0.5) * 2
        t = 0.80 + 0.14 * fbm(p, 2.5, 3, 2) - 0.20 * x ** 3 - 0.30 * smoothstep(0.13, 0.0, v) + 0.03 * noise(p, 40, 4)
        return ramp(t, (0.2, SNOW[0]), (0.65, SNOW[1]), (0.95, SNOW[2]))
    s = o.swatch((0.0, 0.42, 0.45, 0.55), snow)
    dark = o.swatch((0.5, 0.65, 0.2, 0.2), lambda u, v: np.broadcast_to(rgb(tones[0]) * 0.8, u.shape + (3,)))
    o.add(lathe([(0.10, 0.62), (0.50, 0.64), (0.27, 1.25), (0.15, 1.9), (0.02, 2.7)], 8), dark)
    rng = np.random.default_rng(3)
    for ti, (top, low, r, n) in enumerate(TIERS):
        n = max(n - 1, 5)
        top, low = top - 0.06, low - 0.10
        for li in (0, 1):
            for k in range(n):
                a = 2 * np.pi * (k + 0.5 * li + 0.35 * ti) / n + rng.uniform(-0.04, 0.04)
                wide = 2 * np.pi * r / n
                b = bough(top, low + (0 if li == 0 else -0.07), r * (1 if li == 0 else 0.95), a, wide * 1.18, 3, 3 if li == 0 else 2, tilt=0.06)
                o.add(b, g[(ti + li + k) % 2], rng.uniform(0.86, 1.0), 0.02 + 0.02 * ti, lit=0.85)
                if li == 0 and (ti > 3 or (k + ti) % 5 != 4):
                    # A cushion of snow lies on the bough and hangs over its end in drops.
                    P, N, U = bough(top + 0.05, low + 0.075, r * 0.985, a, wide * rng.uniform(0.98, 1.14), 4, 4, swell=0.16, arch=0.20, tilt=0.06)
                    out = v3(np.sin(a), 0, np.cos(a))
                    v = 1 - U[..., 1]
                    drip = smoothstep(0.86, 1.0, v) * (0.035 + 0.045 * np.abs(np.sin(U[..., 0] * 2 * np.pi * 1.0 + k)))
                    P = P + (out * 0.05 + v3(0, 0.045, 0)) * (np.sin(np.clip(v, 0, 1) * np.pi * 0.8) * (1 - 0.6 * (U[..., 0] * 2 - 1) ** 2))[..., None] - v3(0, 1, 0) * drip[..., None]
                    good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-9
                    P, N, U = P[good], K.corner_normals(P[good], 80), U[good]
                    o.add((P, unit(N + unit(out * 0.5 + v3(0, 0.6, 0)) * 0.4), U), s, 1.0, 0.02 + 0.02 * ti, lit=0.55)
    o.shade(0.45, 0.72)
    o.save()


def snow_cap(base, p, thick, line):
    """Snow that lies on `base` above the wavy line, thick and round at its rim."""
    y = p[..., 1] - line(p)
    lay = np.maximum(base(p) - thick, -y)
    return -join(-lay, y * 0 + 9, 0.001) if False else K.common(base(p) - thick, -y, 0.05)


def boulder():
    big = rock(17, (0.40, 0.50, 0.32), 8, 0.05, 0.76)
    left = rock(18, (0.17, 0.17, 0.15), 6, 0.03, 0.8)
    right = rock(19, (0.22, 0.19, 0.17), 6, 0.03, 0.8)
    parts = [(v3(0.02, -0.02, 0), big, 0.23, 0.060), (v3(-0.38, -0.02, 0.18), left, 0.075, 0.035), (v3(0.40, -0.02, 0.16), right, 0.085, 0.040)]

    def stones(p):
        d = None
        for c, g, _, _ in parts:
            e = g(p - c)
            d = e if d is None else np.minimum(d, e)
        return np.maximum(d, -p[..., 1] - 0.005)

    def snow(p):
        d = None
        for c, g, h, th in parts:
            q = p - c
            line = h + 0.35 * h * noise(p * v3(1, 0, 1), 5.0, 4) - 0.25 * q[..., 0] * h + 0.03 * np.abs(np.sin(np.arctan2(q[..., 2], q[..., 0]) * 5))
            e = K.common(g(q) - th, line - q[..., 1], th * 0.9)
            d = e if d is None else join(d, e, 0.01)
        return d

    def f(p):
        return np.minimum(stones(p), snow(p))

    def fine(p):
        a, b = stones(p), snow(p)
        return np.minimum(a + 0.008 * A.cracks(p * v3(1, 0.7, 1), 3.4, 5, 0.05) + 0.004 * fbm(p, 14, 3, 5), b + 0.002 * noise(p, 40, 3))
    slate = A.rock_paint(SLATE, None, crack=3.4, crack_tone="#93a8cc", some=-0.1)

    def paint(p, n, light, edge):
        return lerp(slate(p, n, light, edge), snow_tone(p, n, light, edge), smoothstep(0.002, -0.002, snow(p) - stones(p)))
    o = Prop("snow_boulder", 512, 512)
    o.solid(f, v3(-0.62, -0.02, -0.42), v3(0.66, 0.66, 0.45), 0.013, 850, (0, 0, 1, 1), paint, fine)
    o.shade(0.3, 0.45)
    o.save()


def ice():
    o = Prop("ice", 512)

    def face(seed):
        def paint(u, v):
            p = np.stack([u * 0.5, v * 1.2, np.full_like(u, seed * 3.1)], -1)
            rim = np.minimum(np.minimum(u, 1 - u) * 0.5, np.minimum(v, 1.3) * 1.2)
            t = 0.45 - 0.30 * v + 0.16 * fbm(p, 2.2, 3, seed) + 0.05
            c = ramp(t, (0, "#23c9c4"), (0.35, "#5cdcd2"), (0.65, "#9deedd"), (1, "#e4fff4"))
            k = A.cracks(p, 2.4, seed + 3, 0.028) * smoothstep(-0.1, 0.25, noise(p, 2.4, seed))
            c = lerp(c, rgb("#d8fff6"), k * 0.6)
            c = lerp(c, rgb("#f1fff8"), smoothstep(0.030, 0.012, rim) * 0.85)
            # A little of its own light, most near the ground.
            return np.concatenate([c, (0.86 - 0.26 * v ** 2)[..., None]], -1)
        return paint
    sides = [o.swatch((0.25 * k, 0, 0.25, 0.7), face(k)) for k in range(4)]
    tips = [o.swatch((0.25 * k, 0.7, 0.25, 0.3), face(k + 5)) for k in range(4)]
    rng = np.random.default_rng(5)

    def crystal(at, lean, r, h, turn):
        m = rot((0, 1, 0), 0) @ rot((0, 0, 1), -lean[0]) @ rot((1, 0, 0), lean[1])
        a = np.radians(np.arange(6) * 60 + turn)
        ring = lambda k, y: np.stack([np.sin(a) * k, np.full(6, y), np.cos(a) * k], -1)
        low, mid = ring(r * 0.86, -0.08), ring(r, h * 0.72)
        off = v3(rng.uniform(-0.12, 0.12) * r, h, rng.uniform(-0.12, 0.12) * r)
        for k in range(6):
            j = (k + 1) % 6
            q = np.array([[low[k], low[j], mid[j]], [low[k], mid[j], mid[k]]])
            u = np.array([[(0, 1), (1, 1), (1, 0)], [(0, 1), (1, 0), (0, 0)]], float)
            t = np.array([[mid[k], mid[j], off]])
            for P, U, r_ in ((q, u, sides), (t, np.array([[(0, 1), (1, 1), (0.5, 0)]], float), tips)):
                P = P @ m.T + np.asarray(at, float)
                n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
                flip = (n * (P.mean(1) - (np.asarray(at) + m @ v3(0, h * 0.5, 0)))).sum(1) < 0
                P[flip], U[flip] = P[flip][:, ::-1], U[flip][:, ::-1]
                o.add((P, K.corner_normals(P, 10), U), r_[rng.integers(4)], rng.uniform(0.80, 1.0), lit=0.4)
    for c in (((0, 0, 0), (0, -2), 0.150, 0.80, 10), ((0.17, 0, 0.06), (24, 8), 0.095, 0.50, 25), ((-0.16, 0, 0.05), (-22, 5), 0.090, 0.46, 0), ((0.27, 0, 0.10), (38, 12), 0.050, 0.26, 30), ((-0.27, 0, 0.09), (-40, 10), 0.052, 0.25, 12), ((0.07, 0, 0.16), (10, 26), 0.055, 0.24, 40), ((-0.06, 0, -0.13), (-10, -20), 0.09, 0.42, 5)):
        crystal(*c)
    for k in range(9):
        a = 2.4 * k
        crystal((np.sin(a) * 0.24, -0.02, np.cos(a) * 0.17), (np.sin(a) * 30, np.cos(a) * 30), 0.035, 0.09, k * 20)
    o.shade(0.25, 0.45)
    o.save()


def frozen_tree():
    w = A.Strands(0.022)
    rng = np.random.default_rng(6)
    # Trunk winds up to the left, then parts.
    ends = {0: [(-0.02, 0.72, 0.0), (-0.12, 0.92, 0.02), (-0.30, 1.05, 0.03)], 1: [(0.12, 0.72, -0.02), (0.30, 0.84, 0.0), (0.52, 0.93, 0.02)], 2: [(-0.03, 0.74, 0.04), (-0.05, 0.98, 0.06), (0.06, 1.20, 0.05)], 3: [(0.06, 0.70, -0.05), (0.10, 0.92, -0.10), (0.22, 1.10, -0.16)]}
    for i in range(4):
        a0 = np.radians(90 * i + 200)
        pts, rad = [], []
        for y, r, turn, th, x in ((-0.03, 0.34, 0, 0.035, -0.12), (0.06, 0.20, 15, 0.055, -0.11), (0.20, 0.100, 50, 0.066, -0.08), (0.40, 0.064, 120, 0.062, -0.01), (0.58, 0.056, 190, 0.055, 0.05)):
            a = a0 + np.radians(turn)
            pts.append((np.sin(a) * r + x, y, np.cos(a) * r * 0.9))
            rad.append(th)
        w.add(pts + ends[i], rad + [0.046, 0.036, 0.024], 18)

    def twig(at, d, long, r, level):
        d = unit(np.asarray(d, float))
        bend = unit(rng.normal(size=3) * v3(1, 1, 0.6))
        b = at + d * long * 0.5 + bend * long * 0.12
        c = at + d * long + v3(0, long * 0.14, 0)
        w.add([at, b, c], (r, r * 0.8, r * 0.5), 5 if level < 2 else 3)
        if level < 2:
            for s in (-1, 1):
                q = unit(d @ rot((0.15, 0.3 * s, 1), 40 * s + rng.uniform(-8, 8)).T + v3(0, 0.15, 0))
                twig(c - d * 0.01, q, long * 0.62, r * 0.55, level + 1)
            q = unit(d @ rot((0.3, 0.2, 1), -55 * rng.choice([-1, 1])).T)
            twig(np.asarray(b), q, long * 0.55, r * 0.5, level + 1)
    for at, d in (((-0.30, 1.05, 0.03), (-1, 0.35, 0.1)), ((-0.12, 0.92, 0.02), (-1, -0.02, 0.2)), ((0.52, 0.93, 0.02), (1, 0.12, 0)), ((0.30, 0.84, 0.0), (0.9, -0.35, 0.2)), ((0.06, 1.20, 0.05), (0.15, 1, 0)), ((0.22, 1.10, -0.16), (0.7, 0.7, -0.2)), ((-0.05, 0.98, 0.06), (-0.55, 0.9, 0.2))):
        twig(np.array(at), d, 0.26, 0.026, 0)
    stones = [(v3(-0.36, -0.02, 0.16), rock(27, (0.20, 0.17, 0.15), 6, 0.03, 0.8), 0.07), (v3(0.16, -0.02, 0.22), rock(28, (0.24, 0.16, 0.16), 6, 0.03, 0.8), 0.06), (v3(0.30, -0.02, -0.05), rock(29, (0.20, 0.13, 0.17), 6, 0.03, 0.8), 0.05), (v3(-0.10, -0.03, 0.30), rock(30, (0.15, 0.10, 0.10), 6, 0.03, 0.8), 0.04)]

    def rocks(p):
        return np.min([g(p - c) for c, g, _ in stones], 0)

    def snow(p):
        d = None
        for c, g, h in stones:
            e = K.common(g(p - c) - 0.032, h + 0.02 * noise(p, 7, 3) - p[..., 1], 0.03)
            d = e if d is None else join(d, e, 0.02)
        return d

    def f(p):
        return np.maximum(np.minimum(w.field(p), np.minimum(rocks(p), snow(p))), -p[..., 1] - 0.005)

    def fine(p):
        return np.maximum(np.minimum(w.detailed(0.009)(p), np.minimum(rocks(p) + 0.006 * A.cracks(p, 5, 5, 0.05), snow(p))), -p[..., 1] - 0.005)
    wood = A.bark(w, None, ("#4a3f4c", "#857380", "#c3b2b4"))
    slate = A.rock_paint(SLATE, None, crack=5, crack_tone="#93a8cc")

    def paint(p, n, light, edge):
        d = np.stack([w.field(p), rocks(p), snow(p)], 0)
        k = d.argmin(0)
        c = np.where((k == 0)[..., None], wood(p, n, light, edge), np.where((k == 1)[..., None], slate(p, n, light, edge), snow_tone(p, n, light, edge)))
        # Snow on everything that looks up, frost towards the ends of the twigs.
        m = smoothstep(0.30, 0.50, n[..., 1] + 0.25 * fbm(p, 9, 2, 7))
        m = np.maximum(m, 0.85 * smoothstep(0.40, 0.62, np.hypot(p[..., 0] - 0.05, np.maximum(p[..., 1] - 0.75, 0) * 1.1)))
        return lerp(c, snow_tone(p, n, light, edge), np.where(k == 2, 1, m))
    o = Prop("frozen_tree", 1024, 1024)
    o.solid(f, v3(-0.98, -0.02, -0.55), v3(1.1, 1.75, 0.5), 0.0125, 2800, (0, 0, 1, 1), paint, fine, relax=1)
    o.shade(0.3, 0.5)
    o.save()


ALL = {"snow_fir": snow_fir, "snow_boulder": boulder, "ice": ice, "frozen_tree": frozen_tree}

if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        ALL[n]()
