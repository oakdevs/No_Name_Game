"""Big round hair puffs made of fat coiled curls, a plume, and a cape lining of another colour.

    puff(H, center, radii, count=34, seed=1)            # on the head, in the head's space
    plume(H.add, root, tip, face, width, ("Turquoise", "Quill"))
    line_cape(F, G, "Lining")                            # G: what F.cape() returned
    between(M, upper, lower, over=(((-.7, .1), .8),))    # a lock of a Mane from its two drawn outlines
"""
from surfaces import *  # noqa: F401,F403


def puff(H, center, radii, count=34, size=0.50, seed=1, mat="Hair", strips=8, away=None, name="puff", stretch=1.35, high=0.62, sides=9, rings=4, inside=0.72):
    """Ball of `count` curls. size: half length of a curl as a share of the radius. away: (direction, cosine): curls that point there more
    than the cosine are left out, such as those that sink into the head."""
    rng = np.random.default_rng(seed)
    c, r = np.asarray(center, float), np.asarray(radii, float)
    g = math.pi * (3 - math.sqrt(5))
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    out = []
    for i in range(count):
        y = 1 - 2 * (i + 0.5) / count
        t = g * i + rng.uniform(-0.18, 0.18)
        d = unit(v3(math.cos(t) * math.sqrt(1 - y * y), y, math.sin(t) * math.sqrt(1 - y * y)) + rng.uniform(-0.10, 0.10, 3))
        if away and d @ unit(v3(*away[0])) > away[1]:
            continue
        n = unit(d / r)
        x = unit(np.cross(n, unit(rng.normal(size=3))))
        z = np.cross(n, x)
        s = size * r.mean() * rng.uniform(0.86, 1.16)
        o = c + d * r * (inside + rng.uniform(-0.03, 0.05))
        G, V = [], []
        for k in range(rings + 1):
            q = k / rings * math.pi / 2
            w = math.cos(q) if k < rings else 0.002
            bend = 0.10 * s * np.cos(2 * a) * w  # a curl is not quite an egg
            G.append(o + (x * (np.cos(a) * s * stretch * 0.86)[:, None] + z * (np.sin(a) * s * 0.86 + bend)[:, None]) * w + n * (math.sin(q) * s * high * 1.25))
            V.append(np.stack([np.cos(a) * w, np.sin(a) * w], -1))
        A = grid_tris(np.concatenate([np.array(G), np.array(V)], -1), wrap_u=True)
        P = outward(A[..., :3], o - n * s)
        A = np.where((np.abs(P - A[..., :3]).sum((1, 2)) > 1e-12)[:, None, None], A[:, ::-1], A)
        P = A[..., :3]
        strip = int(rng.integers(strips))
        uv = np.stack([(strip + 0.5 + A[..., 4] * 0.44) / strips, np.clip(0.42 + 0.34 * A[..., 3], 0.02, 0.98)], -1)
        rim_ = np.hypot(A[..., 3], A[..., 4])
        col = np.repeat((1 - 0.55 * smoothstep(0.55, 1.0, rim_))[..., None], 3, -1)
        out.append((P, corner_normals(P, 80), uv, col))
    P, N, uv, col = (np.concatenate([q[i] for q in out]) for i in range(4))
    H.add(name, mat, P, N, uv, col, ao=0.8)
    # What shows between the curls.
    t = np.linspace(-np.pi / 2 * 0.99, np.pi / 2 * 0.99, 7)
    b = np.linspace(0, 2 * np.pi, 12, endpoint=False)
    G = np.array([np.stack([np.cos(q) * np.sin(b), 0 * b + np.sin(q), np.cos(q) * np.cos(b)], -1) for q in t]) * r * (inside + 0.10) + c
    P = outward(grid_tris(G, wrap_u=True), c)
    H.add(name + "_core", mat, P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), 0.06), np.full(P.shape, 0.55), ao=0.8)


def plume(add, root, tip, face, width, mats=("Turquoise", "Quill"), steps=13, bend=0.0, veins=5, name="plume", thick=0.0018, quill=0.0046, **k):
    """Long smooth feather with a raised midrib and darker veins. add(name, material, P, N, col=). face: where its broad side looks. bend: how far it bows to its right side."""
    a, b = np.asarray(root, float), np.asarray(tip, float)
    d, L = unit(b - a), np.linalg.norm(b - a)
    n = unit(np.asarray(face, float) - d * (np.asarray(face, float) @ d))
    x = np.cross(d, n)
    t = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, steps)) * (1 - 0.0)
    T_, W_ = np.array([0, 0.06, 0.16, 0.30, 0.46, 0.62, 0.76, 0.88, 0.96, 1.0]), np.array([0.10, 0.34, 0.66, 0.92, 1.0, 0.92, 0.70, 0.40, 0.15, 0.0])
    wide = lambda u: np.interp(u, np.linspace(0, 1, 60), spline(np.stack([T_, W_], -1), np.linspace(0, 1, 300))[:, 1][np.searchsorted(spline(np.stack([T_, W_], -1), np.linspace(0, 1, 300))[:, 0], np.linspace(0, 1, 60)).clip(0, 299)]).clip(0) * width
    mid = lambda u: a + d * (np.asarray(u) * L)[..., None] + x * (bend * np.sin(np.pi * np.asarray(u)))[..., None]
    at_ = lambda u, s, r, f: mid(u) + x * (wide(u) * s * r)[..., None] + n * (thick * (1 - r) * f - wide(u) * 0.14 * r)[..., None]
    for s in (1, -1):
        for f in (1, -1):
            P = grid_tris(np.stack([at_(t, s, 0.0 * t, f), at_(t, s, 0.0 * t + 1, f)], 1))
            P = P[np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-12]
            P = facing(P, np.broadcast_to(n * f, P.shape))
            add(name, mats[0], P, corner_normals(P, 40), col=np.full(P.shape, 0.88 if s > 0 else 0.76), **k)
            V = []
            for u in np.linspace(0.16, 0.74, veins):
                g = lambda uu, r: at_(np.array(uu), s, np.array(r), f) + n * 0.0005 * f
                V.append([g(u, 0.0), g(u + 0.017, 0.0), g(u + 0.105, 0.86)])
            V = facing(np.array(V), np.broadcast_to(n * f, (veins, 3, 3)))
            add(name + "_vein", mats[0], V, corner_normals(V, 40), col=np.full(V.shape, 0.50), **k)
    q = np.vstack([a - d * L * 0.06, mid(np.linspace(0, 0.94, 6))])
    P, N = sweep(q, round_profile(4) * 1.0, n, scale=np.linspace(quill, 0.0010, len(q)), crease=80)
    add(name + "_quill", mats[1], P, N, col=np.full(P.shape, 1.0), **k)


def line_cape(F, G, mat, name="cape"):
    """Gives the inner side of the cape another material. sheet() lists the triangles of the outer grid first, then those of the inner one, then the edge."""
    n = (G.shape[0] - 1) * (G.shape[1] - 1) * 2
    for p in [q for q in F.M.parts if q["name"] == name]:
        inner = (np.arange(len(p["P"])) >= n) & (np.arange(len(p["P"])) < 2 * n)
        parts = {k: p[k] for k in ("P", "N", "uv", "col", "share") if p[k] is not None}
        F.M.parts.append({**p, "name": name + "_lining", "mat": mat, **{k: v[inner] for k, v in parts.items()}})
        p.update({k: v[~inner] for k, v in parts.items()})


def hook(M, path, w, h=None, chain=None, strip=0, fall=None, normals=None, **k):
    """A strand for a Mane whose rings sit closer where it bends, so that hooked tips stay round."""
    from parts_curls import curl
    P, N, uv, _ = curl(path, w, h or w * 0.6, normals=(0, 0.3, 1) if normals is None else normals, strip=int(strip if np.ndim(strip) == 0 else M.rng.choice(strip)), strips=M.strips, **k)
    M.items.setdefault((chain, fall or M.fall), []).append((P, N, uv))


def traced(M, pts):
    """Points (x, height, distance above the skull) or (x, height, None, z) of a front view as in Mane.front(), in the head's space."""
    out = []
    for q in pts:
        if len(q) > 3:
            out.append(v3(q[0], q[1], q[3]))
            continue
        r = np.array([0.100 * M.H.shape["width"], 0.104, 0.110]) + q[2]
        up = (q[1] - 0.915) / r[1] * (1 if q[1] > 0.915 else 0.35)
        out.append(v3(q[0], q[1], -0.018 + r[2] * math.sqrt(max(0.0, 1 - (q[0] / r[0]) ** 2 - up ** 2))))
    return out


def between(M, one, two, h=0.42, tall=0.0150, over=(), strip=0, steps=14, chain=None, fall=None, strips=None, back=0.45, lie=0.0):
    """A lock drawn by its two outlines: one, two = points of its upper and of its lower edge in the head's space, from the root to the common tip,
    so that it shows the drawn shape with its broad belly and its curved end. h: how high it bulges as a share of its half width, tall: at most.
    over: finer strands that lie on it, (from, to) across the lock from -1 (one) to 1 (two), and where they end along it (0 to 1).
    lie: turns the broad side to the skull (1) instead of along the two outlines (0)."""
    q = np.linspace(0, 1, 160)
    A, B = even(one, q), even(two, q)
    c, half = (A + B) / 2, (B - A) / 2
    d = unit(np.gradient(c, axis=0))
    w = np.linalg.norm(half, axis=1)
    good = np.maximum.accumulate(np.where(w > 0.0012, np.arange(160), 0))
    b = unit(half[good])
    n = np.cross(d, b)
    out = unit((c - v3(0, 0.900, -0.020)) * [1, 0.7, 1] + v3(0, 0, 0.055))
    n = n * np.where((n * out).sum(-1, keepdims=True) < 0, -1, 1)
    n = unit(n * (1 - lie) + out * lie)
    k = np.ones(15) / 15
    n = unit(np.stack([np.convolve(np.pad(n[:, i], 7, mode="edge"), k, "valid") for i in range(3)], -1))
    turn = np.concatenate([[0], np.arccos(np.clip((d[1:] * d[:-1]).sum(-1), -1, 1))])
    turn = np.convolve(np.pad(np.minimum(turn, 0.25), 4, mode="edge"), np.ones(9) / 9, "valid")
    way = np.cumsum(turn / max(turn.sum(), 1e-9) * 0.9 + 1 / 160)
    way = (way - way[0]) / (way[-1] - way[0])
    H = np.minimum(w * h, tall)[:, None]
    lay = M.items.setdefault((chain, fall or M.fall), [])
    strips = strips or M.strips
    pick = lambda: int(M.rng.choice(strip)) if np.ndim(strip) else int(strip)

    def loft(at_, lo, hi, rise, prof, closed, column):
        """prof: (across -1..1, up 0..1); lo, hi: the edges across the lock at every ring."""
        G, V = [], []
        for t, a, e in zip(at_, lo, hi):
            f = lambda x: np.array([np.interp(t, q, x[:, i]) for i in range(x.shape[1])])
            cc, hh, nn, up = f(c), f(half), unit(f(n)), f(H)[0]
            x = (a + e) / 2 + (e - a) / 2 * prof[:, 0]
            own = rise * (e - a) / 2 * np.linalg.norm(hh)
            under = up * np.sqrt(np.clip(1 - x ** 2, 0, 1)) if not closed else 0 * x
            G.append(cc + hh * x[:, None] + nn * (under + prof[:, 1] * (own if not closed else up))[:, None])
            V.append(np.stack([prof[:, 0], np.full(len(prof), t if closed else t / at_[-1])], -1))
        T = grid_tris(np.concatenate([np.array(G), np.array(V)], -1), wrap_u=closed)
        P = T[..., :3]
        N = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        nn = np.stack([np.interp(np.clip(T[..., 4].mean(1) * at_[-1] if not closed else T[..., 4].mean(1), 0, 1), q, n[:, i]) for i in range(3)], -1)
        front = np.abs(T[..., 3]).max(1) < 0.99 if closed else np.ones(len(T), bool)
        if ((N * nn).sum(-1) * front).sum() < 0:
            T = T[:, ::-1]
        T = T[np.linalg.norm(N, axis=1) > 1e-12]
        uv = np.stack([(column + 0.5 + T[..., 3] * 0.46) / strips, np.clip(T[..., 4], 0.01, 0.99)], -1)
        lay.append((T[..., :3], corner_normals(T[..., :3], 75), uv))

    at_ = np.interp(np.linspace(0, 1, steps), way, q)
    at_[-1] = 1.0
    one_ = np.ones(steps)
    loft(at_, -one_, one_, 1.0, np.array([(-1, 0), (-0.55, 0.84), (0.10, 1.0), (0.66, 0.74), (1, 0), (0, -back)], float), True, pick())
    for (a, e), end in over:
        m = max(6, int(steps * end * 0.75))
        s = np.interp(np.linspace(0, 1, m), way, q) * end
        g = np.linspace(0, 1, m)
        r = np.clip(np.minimum(0.45 + 1.8 * g, 1 - np.clip((g - 0.45) / 0.55, 0, 1) ** 1.7), 0.01, 1)
        mid = (a + e) / 2 + 0.10 * np.sin(g * 5 + a * 9)
        loft(s, np.clip(mid - (e - a) / 2 * r, -0.97, 0.97), np.clip(mid + (e - a) / 2 * r, -0.97, 0.97), 0.42, np.array([(-1, -0.10), (-0.3, 1.0), (0.45, 0.8), (1, -0.10)], float), False, pick())
