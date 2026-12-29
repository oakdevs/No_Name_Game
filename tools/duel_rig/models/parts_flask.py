"""Alchemy: flasks and vials with cork and lip, whose glass, liquid, bubbles and highlights are painted; goggles; a stained apron.

    potions(F.picture("fizzik_potions.png"), POTIONS)                 # {"cyan": ("#039b9e", "#35c9c4"), ...}, at most seven
    bottle(F, "flask", "weapon", ROUND(0.052), at, axis, "Potion", cell=0)
Every colour has a column of the picture: once round the flask from left to right, from the bottom (0) to the lip (1) upwards.
The last column is cork (lower half) and the white lip (upper half).
"""
from PIL import Image, ImageDraw, ImageFilter

from surfaces import *  # noqa: F401,F403

CELLS = 8


def _rgb(c):
    return np.array([int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)], float)


def potions(path, colours, fill=0.66, cell=(128, 512)):
    """colours: list of (liquid, bubbles and surface, height of the liquid or None)."""
    w, h = cell
    im = Image.new("RGB", (w * CELLS, h), (200, 120, 70))
    y = np.linspace(1, 0, h)[:, None]
    for i, (liquid, light, *level) in enumerate(colours):
        lv = level[0] if level else fill
        a, b = _rgb(liquid), _rgb(light)
        glass = np.array([168, 176, 200.0])
        body = a * (0.74 + 0.42 * np.clip(y / lv, 0, 1)) + 0 * y
        body = np.where(y > lv, glass * (0.86 + 0.10 * y), body)
        body = np.where((y > lv - 0.035) & (y <= lv), a * 0.35 + b * 0.75, body)
        body = np.where(y < 0.035, body * 0.45 + glass * 0.55, body)
        px = np.clip(np.repeat(body[:, None], w, 1), 0, 255).astype(np.uint8)
        c = Image.fromarray(px)
        d = ImageDraw.Draw(c)
        # Three faces of a turned bottle: the same drawing three times round, so that every side has its bubbles and its light.
        t = w / 2
        for k in range(2):
            for x, q, r in ((0.62, 0.40, 0.11), (0.44, 0.52, 0.075), (0.78, 0.52, 0.045), (0.36, 0.28, 0.05), (0.70, 0.24, 0.04)):
                cx, cy, rx, ry = (k + x) * t, (1 - q * lv / 0.66) * h, r * t, r * t * 1.9
                d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=tuple(int(v) for v in a * 0.35 + b * 0.65))
            x0, x1, y0, y1 = (k + 0.13) * t, (k + 0.27) * t, (1 - 0.70) * h, (1 - 0.46) * h
            d.polygon([(x0 + 0.05 * t, y0), (x1 + 0.05 * t, y0), (x1 - 0.02 * t, y1), (x0 - 0.02 * t, y1)], fill=(238, 246, 250))
        im.paste(c.filter(ImageFilter.GaussianBlur(0.8)), (i * w, 0))
    d = ImageDraw.Draw(im)
    x = (CELLS - 1) * w
    d.rectangle([x, 0, x + w, h // 2], fill=(226, 220, 226))
    d.rectangle([x, h // 2, x + w, h], fill=(196, 122, 66))
    rng = np.random.default_rng(4)
    for _ in range(46):
        a, b, r = x + rng.uniform(4, w - 4), rng.uniform(h * 0.54, h - 6), rng.uniform(2, 5)
        d.ellipse([a - r, b - r * 1.7, a + r, b + r * 1.7], fill=(150, 86, 44))
    im.save(path, optimize=True)


def round_flask(r, neck=0.31, high=0.62):
    """(radius, height) from the bottom, then the height where the neck begins, the lip and the top of the cork. The flask stands."""
    n = r * neck
    a = np.linspace(np.pi * 0.86, math.asin(neck) * 1.25, 9)
    body = [(0.0004, 0.0), *[(r * math.sin(q), r * 0.905 + r * math.cos(q)) for q in a]]
    top = body[-1][1] + r * high
    return body + [(n, body[-1][1] + r * 0.16), (n, top)], n


def cone_flask(r, high=1.72, neck=0.23):
    n = r * neck
    body = [(0.0004, 0.0), (r * 0.90, 0.0), (r, r * 0.09), (r * 0.97, r * 0.22), (r * 0.62, r * 0.78), (r * 0.31, r * 1.26), (n, r * 1.42)]
    return body + [(n, r * high)], n


def tube(r, high):
    return [(0.0004, 0.0), (r * 0.62, r * 0.18), (r * 0.94, r * 0.62), (r, r * 1.1), (r, high)], r


def bottle(F, name, region, shape, at, axis, mat="Potion", cell=0, sides=14, front=(0, 0, 1), cork=1.0, **k):
    """shape: what round_flask, cone_flask or tube return. at: where its bottom is, axis: up along the neck, front: where the picture begins.
    Returns the height of the lip."""
    rows, n = shape
    y = unit(axis)
    z = unit(np.asarray(front, float) - y * (np.asarray(front, float) @ y))
    x = np.cross(y, z)
    at = np.asarray(at, float)
    top = rows[-1][1]

    def part(rows, u, v, crease, tag, m):
        q = np.linspace(0, 2 * np.pi, sides + 1)
        G = np.array([at + y * h + (x * np.sin(q)[:, None] + z * np.cos(q)[:, None]) * r for r, h in rows])
        UV = np.stack(np.broadcast_arrays(u[0] + (u[1] - u[0]) * q / (2 * np.pi), np.array(v)[:, None]), -1)
        T = grid_tris(np.concatenate([G, UV], -1))
        P = T[..., :3]
        mid = np.broadcast_to(np.array([at + y * h for _, h in rows])[:, None], G.shape)
        M = grid_tris(mid)
        if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - M.mean(1))).sum() < 0:
            T = T[:, ::-1]
            P = T[..., :3]
        ok = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-10
        T, P = T[ok], P[ok]
        F.add(tag, region, m, P, corner_normals(P, crease), T[..., 3:], **k)

    h = np.array([q[1] for q in rows]) / top
    part(rows, ((cell + 0.02) / CELLS, (cell + 0.98) / CELLS), 1 - np.clip(h, 0.004, 0.996), 60, name, mat)
    e = max(n * 0.42, 0.0030)
    last = ((CELLS - 0.9) / CELLS, (CELLS - 0.1) / CELLS)
    lip = [(n * 0.9, top - e * 0.9), (n + e, top - e * 0.7), (n + e * 1.15, top + e * 0.2), (n + e, top + e), (n * 0.80, top + e * 1.1)]
    part(lip, last, [0.1, 0.15, 0.2, 0.25, 0.3], 50, name + "_lip", mat)
    c = n * cork
    part([(c * 0.86, top + e * 0.8), (c * 1.10, top + e + c * 1.5), (c * 1.02, top + e + c * 1.75), (0.0004, top + e + c * 1.78)], last, [0.95, 0.72, 0.62, 0.56], 40, name + "_cork", mat)
    return top


def goggles(F, H, c, n, r=0.045, deep=0.034, squash=1.0, up=(0, 1, 0), rim="Gold", glass="Lens", rivets=8, sides=22):
    """One eyepiece on the brow. c: middle of its back and n: where it looks, in the head's space; r: radius in metres of the model."""
    c, n = H.place(np.asarray(c, float)), unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x = np.cross(y, n)
    q = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    rows = [(r * 0.96, 0.0), (r * 1.0, deep * 0.50), (r * 1.10, deep * 0.56), (r * 1.13, deep * 0.72), (r * 1.10, deep * 0.98), (r * 0.98, deep * 1.08), (r * 0.86, deep * 1.0), (r * 0.82, deep * 0.70)]
    ring = lambda rr, h: c + n * h + (x * np.cos(q)[:, None] + y * np.sin(q)[:, None] * squash) * rr
    G = np.array([ring(*p) for p in rows])
    P = grid_tris(G, wrap_u=True)
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - c - n * deep * 0.5))[: sides * 2].sum() < 0:
        P = P[:, ::-1]
    F.add("goggle", "head", rim, P, corner_normals(P, 42), ao=0.7)
    G = np.array([ring(r * 0.84 * k, deep * (0.80 + 0.16 * (1 - k * k))) for k in (1.0, 0.72, 0.38, 0.002)])
    P = facing(grid_tris(G, wrap_u=True), np.broadcast_to(n, (sides * 6, 3, 3)))
    s = ((P - c) @ y) / (r * 0.84 * squash)
    F.add("lens", "head", glass, P, corner_normals(P, 80), None, (1.0 + 0.32 * np.clip(-s, -0.6, 1))[..., None] * np.ones(3))
    for g in np.linspace(0, 2 * np.pi, rivets, endpoint=False):
        d = x * math.cos(g) + y * math.sin(g) * squash
        F.add("goggle_rivet", "head", rim, *dome(c + n * deep * 0.27 + d * r * 0.985, unit(d), r * 0.095, r * 0.070, 7, 2))


def stained(path, ground, stain, spots, size=256, fine=4, seed=5):
    """Leather with old stains. spots: (x, y from the top, radius), all shares of the picture."""
    n = size * fine
    im = Image.new("RGB", (n, n), tuple(int(v) for v in _rgb(ground)))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(seed)
    for x, y, r in spots:
        for _ in range(7 if r > 0.03 else 1):
            g, m = rng.uniform(0, 2 * np.pi), r * rng.uniform(0.25, 0.70) * (r > 0.03)
            k = r * rng.uniform(0.42, 0.66) if r > 0.03 else r
            a, b = x + math.cos(g) * m, y + math.sin(g) * m
            d.ellipse([(a - k) * n, (b - k) * n, (a + k) * n, (b + k) * n], fill=tuple(int(v) for v in _rgb(stain)))
    im.resize((size, size), Image.LANCZOS).save(path, optimize=True)
