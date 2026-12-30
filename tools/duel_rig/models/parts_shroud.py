"""Hood after a drawn outline, with a fold along the middle: pointed hoods, deep hoods, torn hoods. In the model's space.

    shape, path = shroud(F, ROWS, EDGE, "Purple", trim=("Violet", 0.020, 0.008), inside="Dark")

ROWS: (height, half width, front, back) from the drawing's front and side view, bottom to top. EDGE: (height, how far forward the
opening lies) from the side view. power: 2 = round, 1.4 = a sharp fold in front and behind.
"""
from surfaces import *  # noqa: F401,F403


def loft(rows, power=1.7, widest=None):
    """Field of a body with the given half width, front and back at every height. widest: (height, z) points where it is widest, by default
    half way between front and back. Behind the ears, the border of a hood runs in one arc and does not show from behind."""
    y, w, f, b = np.array(sorted(rows), float).T
    yy = np.linspace(y[0] - 0.02, y[-1] + 0.02, 240)

    def line(v, ends):
        t = np.interp(yy, np.r_[y[0] - 0.02, y, y[-1] + 0.02], np.r_[ends[0], v, ends[1]])
        for _ in range(2):
            t = np.convolve(np.pad(t, 3, mode="edge"), np.ones(7) / 7, mode="valid")
        return t
    w, f, b = line(w, (w[0], 0.0)), line(f, (f[0], f[-1])), line(b, (b[0], b[-1]))

    def shape(p, grow=0.0):
        h = p[..., 1]
        rx, a, c = np.interp(h, yy, w) + grow, np.interp(h, yy, f), np.interp(h, yy, b)
        m = (a + c) / 2 if widest is None else np.clip(np.interp(h, *np.array(sorted(widest), float).T), np.minimum(c + 0.004, a), a)
        rz = np.maximum(np.where(p[..., 2] > m, a - m, m - c) + grow, 0.002)
        rx = np.maximum(rx, 0.002)
        k = ((np.abs(p[..., 0]) / rx) ** power + (np.abs(p[..., 2] - m) / rz) ** power) ** (1 / power)
        return np.maximum((k - 1) * np.minimum(rx, rz) * 0.85, (h - yy[-1]) * 0.8)
    return shape


def shroud(F, rows, edge, mat="Cloak", trim=("Gold", 0.020, 0.008), inside=None, power=1.7, thick=0.008, tris=1700, cell=0.0050, region="head", low=None, dent=None, wave=None, name="hood", points=41, solid=None, widest=None):
    """low: height where it ends (inside collar or mantle). dent(p): added to the field, for folds. wave(y): moves the opening back and
    forth, for torn edges. widest: see loft(). solid: height above which it is not hollow. Returns the field and the path of the border, from the lower right over the brow to the lower left."""
    yy, zz = np.array(sorted(edge), float).T
    body = loft(rows, power, widest)
    shape = (lambda p, g=0.0: body(p, g) + dent(p)) if dent else body
    low = min(r[0] for r in rows) if low is None else low
    top = max(r[0] for r in rows)
    cut = lambda y: np.interp(y, yy, zz) + (wave(y) if wave else 0)

    crown = np.interp(zz.max() - 0.012, zz[np.argmin(zz):], yy[np.argmin(zz):]) + 0.012 if solid is None else solid  # solid above the brow, where nobody looks in

    def f(p):
        d = np.maximum(shape(p), -np.maximum(shape(p, -thick), p[..., 1] - crown))
        return np.maximum(np.maximum(d, (p[..., 2] - cut(p[..., 1])) * 0.7), low - p[..., 1])
    W, A, B = max(r[1] for r in rows) + 0.02, max(r[2] for r in rows) + 0.02, min(r[3] for r in rows) - 0.02
    P, N = field_mesh(f, (-W, low - 0.01, B), (W, top + 0.02, A), cell, tris)
    c = P.mean(1)
    m_ = unit(N.mean(1)) * 0.0015
    inner = shape(c + m_) < shape(c - m_)
    for sel, m in ((~inner, mat), (inner, inside or mat)):
        if sel.any():
            F.add(name, region, m, P[sel], N[sel], ao=0.9)
    # Border: where the cloth meets the cut, up one side to the brow.
    side = []
    x = np.linspace(0, W, 260)
    for y in np.linspace(low + 0.004, top, 90):
        q = np.stack([x, 0 * x + y, 0 * x + cut(y)], -1)
        d = shape(q, -thick * 0.5)
        if d[0] > 0:
            if side and y > yy.mean():
                break
            continue
        side.append(q[np.flatnonzero(d < 0)[-1]])
    side = np.array(side)
    path = np.concatenate([side * [-1, 1, 1], side[::-1]])
    path = even(path, np.linspace(0, 1, points))
    for _ in range(2):
        path[1:-1] = path[1:-1] * 0.5 + (path[:-2] + path[2:]) * 0.25
    h = 1e-4
    n = np.stack([shape(path + np.eye(3)[i] * h) - shape(path - np.eye(3)[i] * h) for i in range(3)], -1)
    n = unit(n + 1e-9)
    path = path - n * (shape(path) + thick * 0.35)[:, None]
    if trim:
        F.add(name + "_trim", region, trim[0], *sweep(path, bar(trim[1], trim[2] + thick, 0.3, 0.6), n, crease=70))
    return shape, path


def border(F, G, region, mat, edges, w, h, center=(0, 0.45, 0), thick=0.005, name="border", **k):
    """Raised border along edges ("l", "b", "r", "t") of a cloth grid that F.cloth() was given, for a second material on the same cloth."""
    n = surface_normals(G, center)
    for path, inward, nn, closed in edge_path(G, n, edges):
        P, N = rim(path + nn * 0.0002, inward, nn, w, h, 0.0022, closed, sink=thick + 0.001)
        F.add(name, region, mat, P, N, **k)


def coat_half(F, s, y0, y1, r0, r1, a0, a1, region, mat, z=0.0, hem=None, folds=5, fold=0.010, nu=17, nv=8, flare=1.0, thick=0.005, trim=None, name="coat", start=1.0):
    """One side of a coat's skirt between two slanted edges. a0, a1: degrees from the front of its two edges, each (at the top, at the hem);
    hem(angle): how much higher or lower the hem lies there. Returns the grid; its "l" edge is the front one."""
    u = np.linspace(0, 1, nu)
    G = []
    for v in np.linspace(0, 1, nv):
        f = v ** flare
        a = np.radians((a0[0] + (a0[1] - a0[0]) * v) * (1 - u) + (a1[0] + (a1[1] - a1[0]) * v) * u)
        wave = fold * v * (0.5 - 0.5 * np.cos(u * folds * 2 * np.pi))
        rx, rz = (r0[i] + (r1[i] - r0[i]) * f - wave for i in (0, 1))
        y = y0 + (y1 - y0) * v + (hem(np.degrees(a)) * v ** start if hem else 0) + 0 * a
        G.append(np.stack([s * rx * np.sin(a), y, rz * np.cos(a) + z], -1))
    G = np.array(G)
    F.cloth(name, region, mat, G, thick, 60, (0, (y0 + y1) / 2, z), trim)
    return G


def on_grid(G, center=(0, 0.45, 0), off=0.0):
    """(x, height) -> point and normal on a cloth grid seen from the front (or from behind, if it hangs there)."""
    n = surface_normals(G, center)
    fine_u, fine_v = np.linspace(0, 1, 60), np.linspace(0, 1, 40)
    P = np.array([[at(G, u, v) for u in fine_u] for v in fine_v])
    Q = np.array([[at(n, u, v) for u in fine_u] for v in fine_v])

    def on(x, y):
        d = (P[..., 0] - x) ** 2 + (P[..., 1] - y) ** 2
        i = np.unravel_index(d.argmin(), d.shape)
        m = unit(Q[i])
        return P[i] * [0, 0, 1] + v3(x, y, 0) + m * off, m
    return on


def strokes_on(F, on, paths, w, h, mat, region, name="ornament", steps=9, ends=0.25, **k):
    """Flat raised strokes with pointed ends along (x, height) paths on a cloth, see on_grid."""
    for path in paths:
        q = np.array([on(x, y) for x, y in even(np.array([(*p, 0.0) for p in path], float), np.linspace(0, 1, steps))[:, :2]])
        t = np.linspace(0, 1, steps)
        F.add(name, region, mat, *sweep(q[:, 0], bar(w, h, 0.25), q[:, 1], scale=np.interp(t, [0, 0.18, 0.82, 1], [ends, 1, 1, ends]), crease=50), **k)


def sole_line(F, s, size, mat="Gold", y=0.046, r=0.0060, turn=9.0, shift=-0.010, name="sole_line"):
    """Bright welt along the upper edge of an Orc.stomper()'s sole; size, turn and shift as there."""
    t = TAG[s]
    ground, m, k = F.j("foot_" + t) * v3(1, 0, 1) + v3(0, 0, shift), rot((0, 1, 0), turn * s), np.array(size, float)
    a = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    ca = np.cos(a)
    out = np.stack([np.sin(a) * np.interp(ca, [-1, -0.2, 0.5, 1], [0.084, 0.088, 0.104, 0.098]), 0 * a + y, np.where(ca > 0, 0.156, 0.140) * np.sign(ca) * np.abs(ca) ** 0.68 + 0.020], -1) * [0.985, 1, 0.985]
    F.add(name, "foot", mat, *sweep((out * k) @ m.T + ground, round_profile(5) * r, UP_, closed=True, crease=70), side=t, ao=0.4)


UP_ = v3(0, 1, 0)


def puff_sleeve(F, s, r=(0.044, 0.060, 0.068, 0.058, 0.036), mat="Cloth", end=0.30, gather=0.0035, pleats=7, rows=11, count=22, droop=0.010):
    """Full sleeve gathered into a cuff. r: radii from the shoulder to the cuff at even steps; end: share of the forearm it covers;
    gather: depth of the pleats at both ends; droop: how far the full part hangs."""
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua = unit(el - sh)
    path = even(np.array([sh - ua * 0.020, (sh + el) / 2, el, el + (wr - el) * end]), np.linspace(0, 1, rows))
    d = unit(np.gradient(path, axis=0))
    q = np.linspace(0, 2 * np.pi, count, endpoint=False)
    G = []
    for i, (p, a) in enumerate(zip(path, d)):
        v = i / (rows - 1)
        x = unit(np.cross(a, v3(0, 0.3, 1)))
        y = np.cross(a, x)
        full = np.interp(v, np.linspace(0, 1, len(r)), r)
        rr = full + gather * np.sin(q * pleats + v * 1.5) * smoothstep(0.45, 0.80, v)
        g = p + x * (np.cos(q) * rr)[:, None] + y * (np.sin(q) * rr)[:, None]
        g[:, 1] -= droop * math.sin(math.pi * v) ** 2 * (g[:, 1] < p[1])
        G.append(g)
    F.tube("puff_sleeve", "sleeve", mat, np.array(G), 75, side=t)
