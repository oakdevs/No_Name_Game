"""Desert: saguaro, dry bush, sandstone stack, date palm."""
import sys

import numpy as np

import paints as A
from scenery_kit import Prop, K, ball, box, cells, fbm, grid_tris, join, lathe, leaf, lerp, merge, noise, ramp, rgb, rot, smoothstep, spline, tube, unit, v3

GREEN = ("#2f5f28", "#5f9a45", "#a5cc74")


def ribbed(path, radius, ribs, steps, per=4, round_top=True):
    """Fleshy column with ribs along a curve. Returns soup and a tint per corner: dark in the grooves."""
    t = np.linspace(0, 1, steps)
    if round_top:
        t = np.r_[t[:-1] * 0.93, 0.955, 0.985, 1.0]
    c = spline(path, t)
    r = spline(np.asarray(radius, float), t)
    if round_top:
        top = np.clip((t - 0.93) / 0.07, 0, 1)
        r = r * np.sqrt(np.clip(1 - top ** 2, 0, 1))
        end = unit(c[-1] - c[-3])
        c = c + end * (np.asarray(radius)[-1] * 0.35 * top)[:, None]
    d, n, b = K.frames(c)
    m = ribs * per
    a = np.linspace(0, 2 * np.pi, m + 1)
    rib = np.abs(np.cos(a * ribs / 2)) ** 0.75
    R = r[:, None] * (0.80 + 0.20 * rib[None])
    G = c[:, None] + (n[:, None] * np.cos(a)[None, :, None] + b[:, None] * np.sin(a)[None, :, None]) * R[..., None]
    T = np.stack(np.broadcast_arrays(np.linspace(0, 1, m + 1)[None], t[:, None]), -1)
    S = np.broadcast_to(rib[None, :, None], G.shape[:2] + (1,))
    P, U, S = grid_tris(G), grid_tris(T), grid_tris(S)[..., 0]
    good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-9
    P, U, S = P[good], U[good], S[good]
    ref = grid_tris(np.broadcast_to(c[:, None], G.shape))[good]
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - ref.mean(1))).sum() < 0:
        P, U, S = P[:, ::-1], U[:, ::-1], S[:, ::-1]
    return (P, K.corner_normals(P, 70), U), 0.50 + 0.50 * S


def cactus():
    o = Prop("cactus", 256)

    def skin(u, v):
        p = np.stack([np.cos(u * 2 * np.pi), v * 6, np.sin(u * 2 * np.pi)], -1)
        t = 0.36 + 0.34 * v + 0.10 * fbm(p, 1.5, 3, 2) + 0.05 * noise(p, 14, 3)
        return ramp(t, (0, GREEN[0]), (0.5, GREEN[1]), (1, GREEN[2]))
    body = o.swatch((0, 0, 0.5, 1), skin)
    petal = o.swatch((0.5, 0, 0.25, 0.5), A.leaf_swatch(("#d8402e", "#f57a5e", "#ffc3a4"), 0, 0.05))
    gold = o.swatch((0.75, 0, 0.25, 0.25), lambda u, v: ramp(1 - v, (0, "#d08a10"), (1, "#ffe060")))
    s, tint = ribbed([(0, -0.03, 0), (0, 0.35, 0), (0.005, 0.75, 0), (0, 1.12, 0)], (0.140, 0.172, 0.182, 0.160), 11, 7)
    o.add(s, body, tint)
    for path, rad in (([(-0.10, 0.36, 0.02), (-0.26, 0.37, 0.02), (-0.345, 0.46, 0.02), (-0.355, 0.62, 0.02), (-0.345, 0.80, 0.02)], (0.075, 0.092, 0.100, 0.103, 0.092)),
                      ([(0.10, 0.30, 0.0), (0.25, 0.31, 0.01), (0.325, 0.39, 0.02), (0.335, 0.52, 0.02), (0.325, 0.68, 0.02)], (0.070, 0.085, 0.092, 0.095, 0.085))):
        s, tint = ribbed(path, rad, 8, 8, 3)
        o.add(s, body, tint)
    rng = np.random.default_rng(2)
    for n, size, lift, r0 in ((8, 0.17, 0.02, 0.0), (7, 0.145, 0.085, 0.3)):
        for k in range(n):
            a = 2 * np.pi * (k + r0) / n
            d = v3(np.sin(a), 0, np.cos(a))
            base = v3(0, 1.165, 0) + d * 0.02
            o.add(leaf(base, base + d * size + v3(0, lift, 0), v3(np.cos(a), 0, -np.sin(a)), 0.105, -0.12, 3, -0.25, ((0, 0.35), (0.5, 1), (0.85, 0.75), (1, 0.1)), up=v3(0, 1, 0) + d * -0.3), petal, rng.uniform(0.88, 1.0), lit=0.5)
    for k in range(7):
        a = 2.4 * k
        q = v3(np.sin(a), 0, np.cos(a)) * 0.012 * np.sqrt(k)
        o.add(tube([v3(0, 1.17, 0) + q, v3(0, 1.235, 0) + q * 2.2], (0.008, 0.011), 4, 2), gold, 1.0, lit=0.3)
    o.shade(0.3, 0.6)
    o.save()


def dry_bush():
    o = Prop("dry_bush", 128)
    bud = o.swatch((0, 0, 0.5, 1), A.leaf_swatch(("#9a5f12", "#dca02c", "#ffda74"), 0))
    wood = o.swatch((0.5, 0, 0.5, 1), lambda u, v: ramp(v, (0, "#7a4a22"), (1, "#c48a34")))
    rng = np.random.default_rng(3)
    for k in range(26):
        a = 2.399 * k
        s = np.sqrt((k + 0.5) / 26)
        out = v3(np.sin(a) * 1.0, 0, np.cos(a) * 0.72)
        tip = out * 0.31 * s + v3(0, 0.31 * (1 - 0.62 * s ** 2.2), 0) * rng.uniform(0.9, 1.1)
        path = [out * 0.02, out * 0.09 * s + v3(0, tip[1] * 0.45, 0), tip]
        o.add(tube(path, (0.010, 0.007, 0.003), 3, 4, cap=False), wood, 0.9, lit=0.8)
        t = np.linspace(0.42, 1.0, 7)
        c = spline(path, t)
        d = unit(np.gradient(c, axis=0))
        for i in range(len(t)):
            for side in ((-1, 1) if i < len(t) - 1 else (0,)):
                x = unit(np.cross(d[i], rng.normal(size=3)))
                w = unit(d[i] * 0.8 + x * side * 0.9)
                long = rng.uniform(0.040, 0.056)
                n = unit(np.cross(w, np.cross(v3(0, 1, 0) + out, w)))
                o.add(leaf(c[i], c[i] + w * long, np.cross(w, n), 0.030, 0.1, 2, 0.5, ((0, 0.0), (0.62, 1), (1, 0)), up=n), bud, rng.uniform(0.80, 1.0), 0.15, lit=0.8)
    o.shade(0.2, 0.75)
    o.save()


SANDSTONE = ("#8f4a34", "#cd7a58", "#f2b48c")


def strata(p):
    """Layers of the rock: soft bands that wave along."""
    y = p[..., 1] + 0.035 * noise(p, 2.6, 4) + 0.012 * noise(p, 8, 6)
    return y


def sandstone():
    slabs = [((0.03, 0.12, 0.03), (0.70, 0.150, 0.44), 0), ((-0.16, 0.30, -0.02), (0.54, 0.130, 0.38), 4), ((0.20, 0.36, 0.04), (0.46, 0.115, 0.34), -5), ((-0.07, 0.53, 0.0), (0.45, 0.130, 0.33), 3), ((0.12, 0.69, 0.01), (0.33, 0.110, 0.28), -6), ((0.02, 0.82, 0.0), (0.29, 0.09, 0.25), 2), ((0.02, 0.98, 0.0), (0.39, 0.125, 0.29), 1)]

    def f(p):
        d = None
        for i, (c, r, tilt) in enumerate(slabs):
            q = (p - np.asarray(c)) @ rot((0, 0, 1), tilt)
            x = np.hypot(q[..., 0] / r[0], q[..., 2] / r[2])
            a = np.arctan2(q[..., 2], q[..., 0])
            x = x / (1 + 0.05 * np.sin(a * 3 + i) + 0.04 * np.sin(a * 5 + 2 * i))
            e = ((x ** 3.2 + np.abs(q[..., 1] / r[1]) ** 2.4) ** (1 / 2.6) - 1) * min(r[1], r[2]) * 0.8
            d = e if d is None else join(d, e, 0.022)
        return np.maximum(d, -p[..., 1] - 0.01)

    def fine(p):
        y = strata(p)
        return f(p) + 0.012 * smoothstep(0.45, 1.0, np.cos(y * 2 * np.pi / 0.115)) * smoothstep(-0.4, 0.2, noise(p, 2.2, 15)) + 0.003 * fbm(p, 9, 3, 3)

    def paint(p, n, light, edge):
        y = strata(p)
        t = 0.46 + 0.24 * n[..., 1] + 0.13 * noise(np.stack([p[..., 0] * 0.8, y * 9, p[..., 2] * 0.8], -1), 1.0, 9) + 0.12 * fbm(p, 4, 3, 7) + 0.16 * np.clip(edge, -0.6, 1)
        c = ramp(t, (0, SANDSTONE[0]), (0.45, SANDSTONE[1]), (1, SANDSTONE[2]))
        c = lerp(c, rgb("#a4553c"), 0.38 * smoothstep(0.45, 1.0, np.cos(y * 2 * np.pi / 0.115)) * smoothstep(-0.4, 0.2, noise(p, 2.2, 15)))
        k = A.cracks(p * v3(1, 1.8, 1), 3.0, 5, 0.03) * smoothstep(0.1, 0.35, fbm(p, 2.4, 2, 14))
        return lerp(c, rgb("#7a3c2a"), k * 0.5) * (0.58 + 0.42 * light)[..., None]
    o = Prop("sandstone", 1024, 1024)
    o.solid(f, v3(-0.85, -0.02, -0.6), v3(0.90, 1.2, 0.6), 0.020, 1200, (0, 0, 1, 1), paint, fine)
    o.shade(0.4, 0.6)
    o.save()
    # Lying stones for the corners of the picture.
    g = rock_sand()
    o = Prop("sandrock", 512, 512)
    o.solid(lambda p: np.maximum(g(p), -p[..., 1] - 0.01), v3(-0.45, -0.02, -0.36), v3(0.45, 0.4, 0.36), 0.013, 420, (0, 0, 1, 1), paint, lambda p: np.maximum(g(p), -p[..., 1] - 0.01) + 0.007 * smoothstep(0.45, 1.0, np.cos(strata(p) * 2 * np.pi / 0.115)) * smoothstep(-0.4, 0.2, noise(p, 2.2, 15)) + 0.003 * fbm(p, 9, 3, 3) + 0.006 * A.cracks(p * v3(1, 1.8, 1), 3.0, 5, 0.04) * smoothstep(0.1, 0.35, fbm(p, 2.4, 2, 14)))
    o.shade(0.3, 0.5)
    o.save()


def rock_sand():
    from green import rock
    return rock(23, (0.40, 0.32, 0.29), 6, 0.09, 0.82)


def palm():
    o = Prop("palm", 512)

    def frond_paint(u, v):
        x = np.abs(u - 0.5) * 2
        q = np.stack([u * 5, v * 9, np.zeros_like(u)], -1)
        t = 0.50 + 0.22 * (1 - v) + 0.10 * noise(q, 1.2, 2)
        k = ((v + 0.10 * (1 - x)) * 15) % 1
        t = t + 0.24 * (np.abs(k - 0.5) * 2 - 0.55) * smoothstep(0.08, 0.3, x)
        t = t + 0.26 * smoothstep(0.10, 0.03, x) + 0.12 * smoothstep(0.75, 1.0, x)
        return ramp(t, (0, "#3c5f1a"), (0.5, "#7d9f34"), (1, "#c9d46c"))

    def bark(u, v):
        n = 11
        y = v * n + 0.06 * np.sin(u * 2 * np.pi * 3)
        f = y - np.floor(y)
        p = np.stack([np.cos(u * 2 * np.pi), y * 0.6, np.sin(u * 2 * np.pi)], -1)
        x = (u * 5 + 0.5 * (np.floor(y) % 2)) % 1
        t = 0.62 - 0.30 * f + 0.14 * fbm(p, 2.4, 3, 2) + 0.16 * smoothstep(0.20, 0.06, f) - 0.30 * smoothstep(0.06, 0.0, np.minimum(x, 1 - x)) * smoothstep(0.0, 0.2, f)
        t = t - 0.42 * smoothstep(0.88, 1.0, f)
        return ramp(t, (0, "#6a4022"), (0.5, "#b57e46"), (1, "#e2b87a"))
    g = o.swatch((0, 0, 0.45, 1), frond_paint)
    w = o.swatch((0.45, 0, 0.40, 1), bark)
    date = o.swatch((0.86, 0, 0.14, 0.3), lambda u, v: ramp(0.75 - 0.6 * v + 0.1 * np.sin(u * 6), (0, "#7a2a10"), (0.5, "#c4541f"), (1, "#f0a058")))
    # Trunk: every ring flares a little over the next one.
    n = 11
    path = lambda t: np.stack([-0.10 + 0.34 * t ** 1.4, 1.18 * t, np.zeros_like(t)], -1)
    rows, rad, along = [], [], []
    for k in range(n):
        a, b = k / n, (k + 1) / n
        r = 0.150 - 0.060 * a
        rows += [a + 0.004, b - 0.010]
        rad += [r * 0.90, r * 1.10]
        along += [k / n, (k + 0.97) / n]
    rows, rad, along = np.array(rows), np.array(rad), np.array(along)
    c = path(rows)
    _, nn, bb = K.frames(c)
    sides = 11
    a = np.linspace(0, 2 * np.pi, sides + 1)
    G = c[:, None] + (nn[:, None] * np.cos(a)[None, :, None] + bb[:, None] * np.sin(a)[None, :, None]) * rad[:, None, None]
    T = np.stack(np.broadcast_arrays(np.linspace(0, 1, sides + 1)[None], 1 - along[:, None]), -1)
    P, U = grid_tris(G), grid_tris(T)
    ref = grid_tris(np.broadcast_to(c[:, None], G.shape))
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - ref.mean(1))).sum() < 0:
        P, U = P[:, ::-1], U[:, ::-1]
    o.add((P, K.corner_normals(P, 50), U), w)
    head = path(np.array([1.0]))[0]
    rng = np.random.default_rng(4)
    fronds = [(80, 0.96, 0.30, 0.42), (-78, 0.98, 0.32, 0.40), (120, 0.92, 0.10, 0.60), (-118, 0.94, 0.08, 0.62), (48, 0.88, 0.05, 0.72), (-40, 0.90, 0.02, 0.78), (12, 0.80, 0.46, 0.22), (170, 0.86, 0.34, 0.40), (-160, 0.82, 0.20, 0.5), (100, 0.72, 0.62, -0.10), (-20, 0.70, 0.60, -0.02)]
    for az, long, rise, fall in fronds:
        a = np.radians(az + rng.uniform(-6, 6))
        out = v3(np.sin(a), 0, np.cos(a) * 0.85)
        side = v3(np.cos(a), 0, -np.sin(a))
        pts = [head, head + out * long * 0.30 + v3(0, rise * 0.62 + 0.10, 0), head + out * long * 0.66 + v3(0, rise * 0.75 + 0.06 - fall * 0.10, 0), head + out * long * 0.95 + v3(0, rise * 0.45 - fall * 0.55, 0), head + out * long * 1.02 + v3(0, rise * 0.1 - fall * 1.05, 0)]
        m = 11
        t = np.linspace(0, 1, m)
        c = spline(pts, t)
        d = unit(np.gradient(c, axis=0))
        nrm = unit(np.cross(d, side))
        nrm = nrm * np.sign(nrm[:, 1:2] + 1e-6 + (nrm @ out)[:, None])
        wide = 0.155 * np.interp(t, [0, 0.12, 0.35, 0.7, 0.92, 1], [0.12, 0.45, 1.0, 0.92, 0.5, 0.0])
        cut = np.where(np.arange(m) % 2 == 0, 1.0, 0.70)          # notched rim
        cut[:2] = 1
        back = d * (wide * 0.35)[:, None]
        L = np.stack([c - side * (wide * cut)[:, None] - nrm * (wide * 0.42)[:, None] + back * (cut - 0.8)[:, None] * 3, c - side * (wide * 0.5)[:, None] - nrm * (wide * 0.08)[:, None], c, c + side * (wide * 0.5)[:, None] - nrm * (wide * 0.08)[:, None], c + side * (wide * cut)[:, None] - nrm * (wide * 0.42)[:, None] + back * (cut - 0.8)[:, None] * 3], 1)
        T = np.stack(np.broadcast_arrays(np.array([0, 0.25, 0.5, 0.75, 1.0])[None], (1 - t)[:, None]), -1)
        P, U = grid_tris(L), grid_tris(T)
        good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-9
        P, U = P[good], U[good]
        if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * grid_tris(np.broadcast_to(nrm[:, None], L.shape))[good].mean(1)).sum() < 0:
            P, U = P[:, ::-1], U[:, ::-1]
        o.add((P, K.corner_normals(P, 60), U), g, rng.uniform(0.88, 1.0), np.clip(1 - U[..., 1], 0, 1) * 0.6, lit=0.7)
    for at in ((0.13, 0), (-0.15, 0.06)):
        base = head + v3(at[0] * 0.9, -0.10, 0.10)
        for k in range(11 if at[0] > 0 else 6):
            q = base + v3(0.056 * np.sin(k * 2.4) * (1 - k / 16), -0.030 * k, 0.050 * np.cos(k * 2.4) * (1 - k / 16) + 0.03)
            o.add(lathe([(0.0, -0.055), (0.030, -0.028), (0.034, 0.004), (0.021, 0.032), (0.0, 0.042)], 7, q, crease=90), date, rng.uniform(0.75, 1.0))
    o.shade(0.4, 0.65)
    o.save()


ALL = {"cactus": cactus, "dry_bush": dry_bush, "sandstone": sandstone, "palm": palm}

if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        ALL[n]()
