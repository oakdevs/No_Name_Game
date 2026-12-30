"""Armour of laced lamellae, figures in relief, ridged horns, four-leaf clasps with tassels.

Most pieces take a surface `on(degrees, heights, off) -> (points, normals)`, such as Trunk.on with radians or cone() below.
"""
from surfaces import *  # noqa: F401,F403


def cone(ys, rx, front, back, z=0.0):
    """Surface of a wide skirt from tables over the height (falling): half width, depth in front and behind."""
    o = np.argsort(ys)
    ys, rx, front, back = (np.array(q, float)[o] for q in (ys, rx, front, back))

    def p(a, y, off):
        q = np.radians(a)
        c = np.cos(q)
        d = np.where(c > 0, np.interp(y, ys, front), np.interp(y, ys, back))
        return np.stack([(np.interp(y, ys, rx) + off) * np.sin(q), y + 0.0 * q, (d + off) * c + z], -1)

    def on(a, y, off=0.0):
        a, y = np.broadcast_arrays(np.asarray(a, float), np.asarray(y, float))
        P = p(a, y, off)
        n = unit(np.cross(p(a, y - 0.004, off) - P, p(a + 0.5, y, off) - P))
        n = np.where((n * (P - v3(0, 0, z)) * [1, 0, 1]).sum(-1, keepdims=True) < 0, -n, n)
        return P, n
    return on


def lamellar(F, on, edges, a0, a1, region="torso", mat="Plate", nu=17, off=0.0, step=0.0075, lip=(0.0065, 0.0035), plates=1, tone=(1.0, 0.86), top=0.90, gap=0.0, name="lamellar", **k):
    """Rows of upright plates that overlap downwards like shingles. edges: heights from the upper edge of the first row down;
    a0, a1: degrees. lip: height and thickness of the thicker lower edge. plates: columns of the grid per plate, for the change of tone.
    gap: how dark the shadow under the row above is (0 none)."""
    q = np.linspace(a0, a1, nu)
    for hi, lo in zip(edges[:-1], edges[1:]):
        prof = [(hi, off), (hi - (hi - lo) * 0.14, off + step * 0.14), (lo + lip[0] * 1.15, off + step), (lo + lip[0], off + step + lip[1]), (lo, off + step + lip[1]), (lo, off + 0.0005)]
        G = np.array([on(q, np.full(nu, y), o)[0] for y, o in prof])
        n = on(q, np.full(nu, (hi + lo) / 2), 0.0)[1]
        P = grid_tris(G)
        P = facing(P, grid_tris(np.array([n, n, n, n, n, n - [0, 1.2, 0]])))
        where = grid_tris(np.stack(np.meshgrid(np.arange(nu, dtype=float), np.arange(6.0)), -1))
        v, where = where[..., 1], where.mean(1)
        j = where[:, 0].astype(int) // plates
        flat = where[:, 1] < 2  # the plates themselves, not the lip
        col = np.where(flat, top * np.where(j % 2 == 0, tone[0], tone[1]), 1.0)[:, None, None] * np.ones(P.shape)
        if gap:
            col = col * np.where((v == 0) | (v == 5), 1 - gap, 1.0)[..., None]
        F.add(name, region, mat, P, corner_normals(P, 32), None, col, **k)


def laces(F, on, spots, region="torso", mat="Red", w=0.0085, h=0.0200, off=0.0105, name="lace", **k):
    """Loops of cord that hold two rows together. spots: (degree, height of the lower edge of the row)."""
    for a, y in spots:
        p, n = (q[0] for q in on(np.array([float(a)]), np.array([float(y)]), 0.0))
        up = unit(v3(0, 1, 0) - n * n[1])
        x = np.cross(up, n)
        path = np.array([p + up * h * 0.62 + n * off * 0.45, p + up * h * 0.46 + n * (off + 0.0018), p - up * h * 0.20 + n * (off + 0.0018), p - up * h * 0.42 - n * 0.002])
        rows = np.array([[c - x * w / 2, c + n * 0.0030, c + x * w / 2] for c in path])
        P = facing(grid_tris(rows), np.broadcast_to(n, (12, 3, 3)))
        F.add(name, region, mat, P, corner_normals(P, 60), **k)


def _ears(Q):
    """Triangles of a simple polygon (k, 2), counter-clockwise."""
    cross = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    left, out = list(range(len(Q))), []
    while len(left) > 3:
        best = None
        for i in range(len(left)):
            a, b, c = (Q[left[(i + d) % len(left)]] for d in (-1, 0, 1))
            if cross(a, b, c) <= 1e-14:
                continue
            if any(cross(a, b, Q[j]) >= 0 and cross(b, c, Q[j]) >= 0 and cross(c, a, Q[j]) >= 0 for j in left if j not in (left[i - 1], left[i], left[(i + 1) % len(left)])):
                continue
            size = max(np.linalg.norm(a - c), 1e-9)
            if best is None or size < best[0]:
                best = (size, i)
        i = best[1] if best else 0
        out.append((left[i - 1], left[i], left[(i + 1) % len(left)]))
        left.pop(i)
    return out + [tuple(left)]


def relief(F, name, region, mat, outline, on, h=0.003, bevel=0.0012, sink=0.001, **k):
    """Flat figure with a bevelled edge on a surface. outline (k, 2); on(points): (points, normals) in space for flat ones."""
    Q = np.array(outline, float)
    if (Q[:, 0] * np.roll(Q[:, 1], -1) - np.roll(Q[:, 0], -1) * Q[:, 1]).sum() < 0:
        Q = Q[::-1]
    a, b = unit(Q - np.roll(Q, 1, 0)), unit(np.roll(Q, -1, 0) - Q)
    into = np.stack([-(a + b)[:, 1], (a + b)[:, 0]], -1)
    into /= np.maximum(np.linalg.norm(into, axis=-1, keepdims=True), 0.6)
    p, n = on(Q)
    pi, ni = on(Q + into * bevel)
    top = pi + ni * h
    T = np.array([[top[i] for i in t] for t in _ears(Q)])
    T = facing(T, np.broadcast_to(n.mean(0), T.shape))
    m = len(Q)
    W = []
    for i in range(m):
        j = (i + 1) % m
        lo, lo2 = p[i] - n[i] * sink, p[j] - n[j] * sink
        W += [[lo, lo2, top[j]], [lo, top[j], top[i]]]
    W = np.array(W)
    e = np.repeat(unit(np.roll(p, -1, 0) - p), 2, 0)
    out = np.cross(e, np.repeat(n, 2, 0))
    mid = np.repeat((p + np.roll(p, -1, 0)) / 2, 2, 0)
    inner = np.repeat((pi + np.roll(pi, -1, 0)) / 2, 2, 0)
    out *= np.sign(((mid - inner) * out).sum(-1, keepdims=True))
    W = facing(W, np.broadcast_to(out[:, None], W.shape))
    P = np.concatenate([T, W])
    F.add(name, region, mat, P, corner_normals(P, 50), **k)


def ridged_horn(H, path, radii, mat="Horn", gold="Gold", rings=6, sides=9, up=(0, 0, 1), scallop=0.016, teeth=4, line=None, flat=0.86, name="horn"):
    """Heavy horn whose rings overlap like scales, facets sharp, with a scalloped golden edge at the root. path, radii: from the root to
    the tip (head's space); line: degree round the horn of a golden seam that runs up the inner side."""
    path = np.array(path, float)
    fine = np.linspace(0, 1, rings + 1)
    fine = np.concatenate([[t, t + 0.0001] for t in fine[:-1]] + [[1.0]])
    seg = np.arange(len(fine))
    c = spline(path, fine)
    d = unit(np.gradient(spline(path, np.linspace(0, 1, 41)), axis=0))
    d = np.stack([np.interp(fine, np.linspace(0, 1, 41), d[:, i]) for i in range(3)], -1)
    r = np.interp(fine, np.linspace(0, 1, len(radii)), radii)
    r = r * np.where(seg % 2 == 0, 1.0, 1.0)
    base = np.asarray(up, float)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    G = []
    ring_ = lambda i, k, shift=0.0: [c[i] + (x_[i] * math.cos(q) + y_[i] * math.sin(q) * flat) * r[i] * k + d[i] * shift * r[i] * (1 - 2 * (j % 2)) for j, q in enumerate(a)]
    x_ = np.array([unit(np.cross(base, e)) for e in d])
    y_ = np.cross(d, x_)
    rows = []
    for i in range(0, len(fine) - 1, 2):
        rows.append(ring_(i, 1.06, 0.10))
        if i + 2 < len(fine):
            j = min(i + 2, len(fine) - 1)
            rows.append([p * 1.0 for p in ring_(j, 0.90 if j < len(fine) - 1 else 1.0, 0.10)])
    G = np.array(rows)
    P = grid_tris(G, wrap_u=True)  # one winding for the whole horn: the narrow steps between the rings have no clear outside of their own
    out = grid_tris(np.array([[p - q.mean(0) for p in q] for q in G]), wrap_u=True).mean(1)
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * out).sum() < 0:
        P = P[:, ::-1]
    t = np.array([np.linalg.norm(q - c, axis=-1).argmin() for q in P.mean(1)]) / len(c)
    H.add(name, mat, P, corner_normals(P, 14), col=np.repeat((0.80 + 0.20 * smoothstep(0.0, 0.5, t))[:, None, None], 3, 1).repeat(3, 2), ao=0.7)
    # The golden edge round the root, with teeth that point down.
    q = np.linspace(0, 2 * np.pi, teeth * 4, endpoint=False)
    saw = 1 - np.abs(((q / (2 * np.pi) * teeth) % 1) - 0.5) * 2
    o = np.stack([x_[0] * math.cos(e) + y_[0] * math.sin(e) * flat for e in q])
    E = c[0] + o * (r[0] * (1.02 + 0.06 * (1 - saw)))[:, None] - d[0] * (scallop * (1 - saw) - 0.002)[:, None]
    H.add(name + "_edge", gold, *sweep(E, bar(0.0125, 0.0080, 0.35), unit(o), closed=True, crease=38), ao=0.8)
    S = np.array([c[0] + o * r[0] * 0.88 + d[0] * 0.012, E])
    P = facing(grid_tris(S, wrap_u=True), grid_tris(np.array([o, o]), wrap_u=True))
    H.add(name + "_root", mat, P, corner_normals(P, 30), ao=0.8)
    if line is not None:
        k = np.linspace(0.0, 0.80, 11)
        cc = spline(path, k)
        dd = np.stack([np.interp(k, fine, d[:, i]) for i in range(3)], -1)
        rr = np.interp(k, np.linspace(0, 1, len(radii)), radii)
        xx = np.array([unit(np.cross(base, e)) for e in dd])
        oo = xx * math.cos(D(line)) + np.cross(dd, xx) * math.sin(D(line)) * flat
        H.add(name + "_seam", gold, *sweep(cc + oo * rr[:, None] * (1.0 + 0.05 * np.sin(k * 2 * np.pi * rings))[:, None], half_round(0.0100, 0.0060, 4), unit(oo), scale=np.linspace(1, 0.5, 11), crease=50), ao=0.8)


def curl(F, on, path, w=0.0090, h=0.0045, mat="Gold", region="chest", name="cloud", steps=9, **k):
    """Raised curl on a surface with few triangles; as scroll() in parts_magic."""
    t = np.linspace(0, 1, steps)
    p, n = on(spline(np.array(path, float), t))
    F.add(name, region, mat, *sweep(p, np.array([(w / 2, -h * 0.3), (0.0, h), (-w / 2, -h * 0.3)]), n, scale=np.interp(t, [0, 0.35, 1], [0.6, 1.0, 0.65]), crease=100), **k)


def four_leaf(F, c, n, up=(0, 1, 0), r=0.024, mat="Gold", region="chest", name="clasp", **k):
    """Open clasp in the shape of a four-leaved flower, with a boss."""
    n = unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x = np.cross(y, n)
    path = []
    for i in range(4):
        m = (math.cos(i * math.pi / 2 + math.pi / 4 * 0), math.sin(i * math.pi / 2))
        for b in np.radians(np.linspace(-115, 115, 5)):
            g = i * math.pi / 2 + b
            path.append((m[0] * r * 0.52 + math.cos(g) * r * 0.46, m[1] * r * 0.52 + math.sin(g) * r * 0.46))
    p = np.array([np.asarray(c, float) + x * u + y * v for u, v in path])
    F.add(name, region, mat, *sweep(p + n * r * 0.10, half_round(r * 0.36, r * 0.24, 3), n, closed=True, crease=50), **k)
    F.add(name + "_bed", region, k.pop("bed", "Dark") if "bed" in k else "Dark", *dome(np.asarray(c, float) - n * 0.001, n, r * 0.62, r * 0.08, 8, 1), **k)
    F.add(name + "_boss", region, mat, *dome(np.asarray(c, float) + n * r * 0.08, n, r * 0.27, r * 0.30, 8, 3), **k)


def cord_tassel(F, c, ln, r, way=(0, -1, 0), region="chest", mat="Red", cap="Gold", folds=9, flat=0.8, face=(0, 0, 1), name="tassel", **k):
    """Heavy tassel of threads that opens downwards, under a golden cap. c: where it hangs."""
    d = unit(way)
    z = unit(np.asarray(face, float) - d * (np.asarray(face, float) @ d))
    x = np.cross(d, z)
    a = np.linspace(0, 2 * np.pi, folds * 2, endpoint=False)
    star = 1 + 0.09 * np.where(np.arange(folds * 2) % 2 == 0, 1, -1)
    c = np.asarray(c, float)
    ring_ = lambda rr, v, s=1.0: c + d * v * ln + (x * np.cos(a)[:, None] + z * (np.sin(a) * flat)[:, None]) * (rr * (1 + (star - 1) * s))[:, None]
    G = np.array([ring_(r * 0.42, 0.20, 0.2), ring_(r * 0.66, 0.42), ring_(r * 0.86, 0.72), ring_(r, 0.99), ring_(r * 0.2, 0.97)])
    P = outward(grid_tris(G, wrap_u=True), c + d * ln * 0.7)
    F.add(name, region, mat, P, corner_normals(P, 34), **k)
    b = np.linspace(0, 2 * np.pi, 10, endpoint=False)
    rows = [(0.20, -0.02), (0.36, 0.05), (0.30, 0.10), (0.54, 0.13), (0.50, 0.24)]
    G = np.array([c + d * v * ln + (x * np.cos(b)[:, None] + z * np.sin(b)[:, None] * flat) * r * q for q, v in rows])
    P = outward(grid_tris(G, wrap_u=True), c + d * ln * 0.12)
    F.add(name + "_cap", region, cap, P, corner_normals(P, 40), **k)


def plate_scales(F, G, rows, size, region, mat="Scale", center=(0, 0, 0), lift=0.0075, tone=(1.0, 0.86), smooth_=False, rim=0.55, name="scales", **k):
    """Rounded scales laid over a plate given as a grid of points. rows: (v, first u, last u, count); size: half width, length in metres.
    smooth_: broad and evenly round, shaded as one surface with a dark rim, instead of faceted."""
    n = surface_normals(G, center)
    w, ln = size
    soup, cols, norms = [], [], []
    for i, (v, u0, u1, count) in enumerate(rows):
        for j, u in enumerate(np.linspace(u0, u1, count)):
            p, m = at(G, u, v), unit(at(n, u, v))
            dn = unit(at(G, u, min(v + 0.05, 1)) - at(G, u, v - (0.05 if v + 0.05 > 1 else 0)))
            dn = unit(dn - m * (dn @ m))
            x = np.cross(dn, m)
            q = lambda a, b, o: p + x * a * w + dn * b * ln + m * o
            if smooth_:
                g = np.radians(np.linspace(-98, 98, 7))
                rim_ = [(math.sin(b), 0.42 + 0.60 * math.cos(b) * (1.0 if abs(b) < 1.6 else 3.0), lift * (0.30 + 0.70 * max(0.0, math.cos(b)))) for b in g]
                e = [q(*b) for b in rim_]
                mid = q(0, 0.42, lift * 1.12)
                T = np.array([[a, b, mid] for a, b in zip(e[:-1], e[1:])] + [w_ for a, b in zip(e[1:-2], e[2:-1]) for w_ in ([a, b, b - m * lift], [a, b - m * lift, a - m * lift])])
                out = np.array([m] * 6 + [unit((a + b) / 2 - mid) for a, b in zip(e[1:-2], e[2:-1]) for _ in (0, 1)])
                T = facing(T, np.broadcast_to(out[:, None], T.shape))
                N_ = np.where(np.arange(len(T))[:, None, None] < 6, unit(m + (T - mid) / w * 0.22), out[:, None])
                soup.append(T)
                norms.append(N_)
                cols.append(np.full(T.shape, tone[(i + j) % len(tone)]) * np.where(np.arange(len(T)) < 6, 1.0, rim)[:, None, None])
                continue
            e = [q(-1, 0, 0.0004), q(-0.96, 0.50, lift * .6), q(-0.55, 0.88, lift * .85), q(0, 1.02, lift), q(0.55, 0.88, lift * .85), q(0.96, 0.50, lift * .6), q(1, 0, 0.0004)]
            mid = q(0, 0.30, lift * 0.95)
            t = [[a, b, mid] for a, b in zip(e[:-1], e[1:])]
            t += [[a, b, b - m * lift * 0.9] for a, b in zip(e[1:5], e[2:6])]
            T = np.array(t)
            out = np.concatenate([np.tile(m, (6, 1)), np.array([unit((a + b) / 2 - q(0, 0.3, lift)) for a, b in zip(e[1:5], e[2:6])])])
            soup.append(facing(T, np.broadcast_to(out[:, None], T.shape)))
            cols.append(np.full(T.shape, tone[(i + j) % len(tone)]) * np.where(np.arange(len(T)) < 6, 1.0, 0.72)[:, None, None])
    P = np.concatenate(soup)
    F.add(name, region, mat, P, np.concatenate(norms) if smooth_ else corner_normals(P, 30), None, np.concatenate(cols), **k)
