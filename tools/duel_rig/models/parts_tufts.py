"""Fur of full, pointed tufts, each rounded and lit on its own as in the drawings (parts_fur.py lays flat sheets that split instead).

    tufts(F, "fur", KEYS, rows=((0.70, 0.34, 26), (0.42, 0.34, 24), (0.12, 0.36, 20)), w=0.026)

KEYS as in parts_fur.collar: [(degrees from the front, inner point, outer point)], the last one is the first + 360 for a closed collar.
The strands' picture comes from hair_paint.ribbons, four columns are enough.
"""
from parts_curls import curl
from surfaces import *  # noqa: F401,F403


UP = v3(0, 1, 0)


def pelt_surface(keys, bulge=0.030):
    """on(degrees, v) -> point; v 0 at the inner border, 1 at the outer one, a little more hangs over."""
    K = np.array([q[0] for q in keys], float)
    A, B = np.array([q[1] for q in keys], float), np.array([q[2] for q in keys], float)
    full = abs(K[-1] - K[0] - 360) < 1e-6

    def on(a, v):
        a, v = np.broadcast_arrays(np.asarray(a, float), np.asarray(v, float))
        a = K[0] + (a - K[0]) % 360 if full else np.clip(a, K[0], K[-1])
        t = np.ravel(np.interp(a, K, np.arange(len(K))) / (len(K) - 1))
        p, q = spline(A, t).reshape(a.shape + (3,)), spline(B, t).reshape(a.shape + (3,))
        m = (p + q) / 2 + unit((q - p) * [1, 0, 1] + 1e-6) * bulge * 0.55 + UP * bulge
        w = np.clip(v, 0, 1)[..., None]
        r = (1 - w) ** 2 * p + 2 * w * (1 - w) * m + w ** 2 * q
        return r + np.maximum(v - 1, 0)[..., None] * unit(q - m) * np.linalg.norm(q - p, axis=-1, keepdims=True) + np.minimum(v, 0)[..., None] * (m - p) * 2
    return on


def tufts(F, name, keys, rows, w=0.026, bulge=0.030, thick=0.45, lift=0.016, region="capelet", mat="Fur", strips=8, seed=4, lean=0.0, jitter=0.30, longest=None, base=0.62, sides=5, steps=7,
          point=1.35, tint=1.0, hook=0.35, ao=0.75, center=(0, 0, 0), **k):
    """rows: (v of the roots, length in v, how many), the lowest first. w: half width of a tuft, thick: height as a share of it. lift: how far the tips stand off.
    lean: degrees by which the tips sweep to the back. longest: (degrees, factor, width in degrees). base: the plain ground reaches to this v (0: none).
    center: the keys are measured from here, for a cuff round a leg."""
    rng = np.random.default_rng(seed)
    on = pelt_surface(keys, bulge)
    lo, hi = keys[0][0], keys[-1][0]
    full = abs(hi - lo - 360) < 1e-6

    def out(a, v):
        n = unit(np.cross(on(a + 2.0, v) - on(a - 2.0, v), on(a, v + 0.03) - on(a, v - 0.03)))
        c = on(a, v)
        return n if n @ (UP * 0.6 + unit(c * [1, 0, 1])) > 0 else -n
    items = []
    for r, (v0, length, count) in enumerate(rows):
        for i in range(count):
            a = lo + (hi - lo) * (i + (0.5 if full or r % 2 == 0 else 0.5 * (i % 2) + 0.25) + rng.uniform(-0.22, 0.22)) / count
            if full and r == 0 and longest:
                a = longest[0] + 360 / count * i + (rng.uniform(-0.2, 0.2) * 360 / count if i else 0)
            d = (a + 180) % 360 - 180
            ln = length * rng.uniform(1 - jitter, 1 + jitter * 0.6)
            if longest:
                ln *= 1 + (longest[1] - 1) * math.exp(-(((d - longest[0] + 180) % 360 - 180) / longest[2]) ** 2)
            side = lean * math.sin(math.radians(min(abs(d), 180))) * np.sign(d) + rng.uniform(-9, 9)
            v1 = v0 + rng.uniform(-0.04, 0.04)
            q = np.array([0, 0.35, 0.72, 1.0])
            P = np.array([on(a + side * x ** 1.5, v1 + ln * x) + out(a + side * x ** 1.5, v1 + ln * x) * lift * (0.25 + h) for x, h in zip(q, (0, 0.75, 0.75, 0.55 + hook))])
            wd = w * rng.uniform(0.85, 1.15)
            items.append(curl(P, wd, wd * thick, normals=out(a + side * 0.4, v1 + ln * 0.5), strip=int(rng.integers(strips)), strips=strips, steps=steps, sides=sides, root=0.55, belly=0.45, point=point, open_=True))
    P, N, uv, _ = (np.concatenate([q[i] for q in items]) for i in range(4))
    F.add(name, region, mat, P + np.array(center), N, uv, np.full(P.shape, tint), ao=ao, **k)
    if base:
        A = np.linspace(lo, hi, 37)
        G = np.stack([on(A, v) for v in np.linspace(0.0, base, 5)])
        g = grid_tris(G)
        n = np.cross(g[:, 1] - g[:, 0], g[:, 2] - g[:, 0])
        flip = (n * (UP * 0.6 + unit(g.mean(1) * [1, 0, 1]))).sum(-1).sum() < 0
        g = g[:, ::-1] if flip else g
        F.add(name + "_base", region, mat, g + np.array(center), corner_normals(g, 80), np.full(g.shape[:2] + (2,), (0.5 / strips, 0.12)), np.full(g.shape, 0.8), ao=0.5, **k)


def fur_cuff(F, name, c, y0, y1, r0, r1, rows=((0.45, 0.55, 13), (0.15, 0.55, 12), (-0.12, 0.50, 11)), w=0.0200, bulge=0.012, **k):
    """Fur round a leg or an arm that hangs straight: c = its axis at the height 0, y0 above, y1 below."""
    keys = [(a, (r0 * math.sin(math.radians(a)), y0, r0 * math.cos(math.radians(a))), (r1 * math.sin(math.radians(a)), y1, r1 * math.cos(math.radians(a)))) for a in range(0, 361, 45)]
    tufts(F, name, keys, rows, w=w, bulge=bulge, center=(c[0], 0, c[2]), **{**dict(steps=6, lift=0.010, base=0.8), **k})
