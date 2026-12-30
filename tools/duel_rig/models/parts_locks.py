"""Broad locks traced from a drawing, flat with crisp edges and dark valleys between them, and smooth ringed horns.

    L = Traced(H, strips=8)
    L.lock(points, half_width, normals=..., tint=...)      # points in the head's space, half_width a number or one per point
    L.done("mane", chain="hair0", fall=(1.0, .85))
    smooth_horn(H, path, radii, inner=(0, 1.03, -.05))

A lock keeps its colour in the middle and sinks into shadow at both edges, so neighbours stay apart in any light.
"""
from surfaces import *  # noqa: F401,F403

# Section of a lock: across, up, how bright.
LENS = ((1.0, 0.0, .42), (0.66, 0.68, .84), (0.10, 1.0, 1.0), (-0.52, 0.80, .92), (-1.0, 0.0, .42))

# The same, flat, with a groove that parts it into two strands; the groove may wander (Traced.lock(wander=..)).
PARTED = ((1.0, 0.0, .68), (0.82, 0.72, .94), (0.34, 1.0, 1.0), (0.10, 0.52, .62), (-0.12, 0.92, .97), (-0.78, 0.74, .92), (-1.0, 0.0, .68))


def smooth(points, n, ease=1.0, bend=0.0):
    """n points along a rounded line through `points` and where they lie between them (0..1); evenly spaced, or closer together in the
    bends (bend: how much) and with the corners of the traced line taken off."""
    points = np.array(points, float)
    c = spline(points, np.linspace(0, 1, 160))
    step = np.linalg.norm(np.diff(c, axis=0), axis=-1)
    if bend:
        a, b = c[0].copy(), c[-1].copy()
        k = np.exp(-(np.arange(-14, 15) / 6.0) ** 2)
        c = np.stack([np.convolve(np.r_[2 * a[i] - c[14:0:-1, i], c[:, i], 2 * b[i] - c[-2:-16:-1, i]], k / k.sum(), "valid") for i in range(3)], -1)
        d = unit(np.diff(c, axis=0))
        turn = np.r_[0, np.linalg.norm(np.diff(d, axis=0), axis=-1)]
        step = np.linalg.norm(np.diff(c, axis=0), axis=-1)
        step = step / step.sum() + bend * np.convolve(turn, np.ones(7) / 7, "same") / max(turn.sum(), 1e-9)
    s = np.concatenate([[0], np.cumsum(step)])
    want = np.linspace(0, 1, n) ** ease * s[-1]
    return np.stack([np.interp(want, s, c[:, i]) for i in range(3)], -1), np.interp(want, s, np.linspace(0, 1, 160))


class Traced:
    def __init__(self, H, strips=8, mat="Hair"):
        self.H, self.strips, self.mat, self.items = H, strips, mat, {}

    def lock(self, points, w, thick=0.42, normals=None, strip=0, tint=1.0, steps=18, root=0.55, belly=0.30, point=2.6, chain=None, fall=(1.0, 0.85), section=LENS, end=0.06, begin=0.0, wander=0.0):
        """points: from the root to the tip. w: half width at the belly, or half widths at the points. normals: away from the body, one
        per point or one for all. thick: height as a share of the half width. end: length of the drawn-out tip as a share.
        wander: how far the inner points of the section move across from the root to the tip."""
        c, t = smooth(points, steps, bend=0.8)
        d = unit(np.gradient(c, axis=0))
        m = len(points)
        n = np.broadcast_to(np.asarray(normals, float), (m, 3))
        n = np.stack([np.interp(t, np.linspace(0, 1, m), n[:, i]) for i in range(3)], -1)
        n = unit(n - d * (n * d).sum(-1, keepdims=True))
        b = np.cross(d, n)
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=-1))])
        s = s / s[-1]
        env = np.where(s < belly, root + (1 - root) * np.sin(np.pi / 2 * np.clip(s / belly, 0, 1)), 1 - np.clip((s - belly) / (1 - belly), 0, 1) ** point)
        if np.ndim(w):
            env = np.interp(t, np.linspace(0, 1, m), np.array(w, float))
            env = env * np.clip((1 - s) / end, 0.0, 1) ** 0.7
            w = 1.0
        wide = np.maximum(env * w, 0.0004)
        prof = np.array(section)
        across = prof[None, :, 0] + wander * np.sin((s[:, None] * 1.6 + .25) * np.pi) * (np.abs(prof[None, :, 0]) < 0.6)
        G = c[:, None] + b[:, None] * across[..., None] * wide[:, None, None] + n[:, None] * prof[None, :, 1:2] * (wide * thick)[:, None, None]
        S = np.broadcast_to(s[:, None], G.shape[:2])
        X = across
        shade = prof[None, :, 2] * (tint if np.ndim(tint) == 0 else np.interp(s, np.linspace(0, 1, len(tint)), tint)[:, None]) * np.ones(G.shape[:2])
        A = grid_tris(np.concatenate([G, S[..., None], X[..., None], shade[..., None]], -1), wrap_u=True)
        mid = grid_tris(np.broadcast_to(c[:, None], G.shape), wrap_u=True)
        P = A[..., :3]
        if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - mid.mean(1))).sum() < 0:
            A = A[:, ::-1]
            P = A[..., :3]
        uv = np.stack([(strip + 0.5 + A[..., 4] * 0.46) / self.strips, np.clip(begin + A[..., 3] * (1 - begin), 0.01, 0.99)], -1)
        self.items.setdefault((chain, fall), []).append((P, corner_normals(P, 80), uv, np.repeat(A[..., 5:6], 3, -1)))

    def done(self, name="locks", hide=True, ao=0.5):
        for (chain, fall), q in self.items.items():
            P, N, uv, col = (np.concatenate([i[j] for i in q]) for j in range(4))
            if hide:
                keep = self.H.field(P.mean(1)) > -0.004
                P, N, uv, col = P[keep], N[keep], uv[keep], col[keep]
            k = {"region": "dyn:" + chain, "share": smoothstep(fall[0], fall[1], P[..., 1])} if chain else {}
            self.H.add(name, self.mat, P, N, uv, col, ao=ao, **k)
        self.items = {}


def carried(d, up):
    """A frame carried along the directions d without turning: (x, y) across them."""
    x = unit(np.cross(up, d[0]))
    xs = [x]
    for e in d[1:]:
        x = unit(x - e * (x @ e))
        xs.append(x)
    xs = np.array(xs)
    return xs, np.cross(d, xs)


def smooth_horn(H, path, radii, inner, mat="Horn", gold="Gold", rings=6, sides=11, rows=3, flare=(0.91, 1.09), seam=0.66, edge=(0.0165, 0.0070), teeth=3, scallop=0.020, skew=0.0, name="horn"):
    """Slender round horn of a few rings; each widens to its rim and the next one comes out of it. inner: point the crescent bends round;
    a golden seam runs up that side as far as `seam` (0..1). path, radii: from the root to the tip, in the head's space."""
    t = np.concatenate([np.linspace(i / rings, (i + 1) / rings, rows) for i in range(rings)])
    k = np.tile(np.linspace(0, 1, rows), rings)
    fine, where = smooth(path, 81)
    dirs = unit(np.gradient(fine, axis=0))
    X, Y = carried(dirs, v3(0, 0, 1))
    pick = lambda q, s: np.stack([np.interp(s, np.linspace(0, 1, 81), q[:, i]) for i in range(3)], -1)
    r = lambda s: np.interp(np.interp(s, np.linspace(0, 1, 81), where), np.linspace(0, 1, len(radii)), radii)
    t = t ** 0.92
    c, x, y = pick(fine, t), unit(pick(X, t)), unit(pick(Y, t))
    size = r(t) * (flare[0] + (flare[1] - flare[0]) * k ** 1.4)
    size[-1] = 0.0006
    size[:rows] = r(t[:rows]) * np.linspace(1.0, flare[1], rows)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    o = x[:, None] * np.cos(a)[None, :, None] + y[:, None] * np.sin(a)[None, :, None]
    G = c[:, None] + o * size[:, None, None]
    dark = np.where(k == 0, 0.62, np.where(k == 1, 1.08, 0.96)) * (0.86 + 0.14 * t)
    A = grid_tris(np.concatenate([G, np.broadcast_to(dark[:, None, None], G.shape[:2] + (1,))], -1), wrap_u=True)
    P = A[..., :3]
    if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * grid_tris(o, wrap_u=True).mean(1)).sum() < 0:
        A = A[:, ::-1]
        P = A[..., :3]
    H.add(name, mat, P, corner_normals(P, 48), col=np.repeat(A[..., 3:4], 3, -1), ao=0.8)
    # The golden rim of the root, drawn down to points.
    q = np.linspace(0, 2 * np.pi, teeth * 6, endpoint=False)
    saw = np.abs(((q / (2 * np.pi) * teeth) % 1) - 0.5) * 2
    e = x[0] * np.cos(q)[:, None] + y[0] * np.sin(q)[:, None]
    d0 = dirs[0]
    E = c[0] + e * (size[0] * (1.02 + 0.06 * saw))[:, None] - d0 * (scallop * saw)[:, None]
    H.add(name + "_edge", gold, *sweep(E, bar(*edge, 0.35), unit(e + d0 * 0.15), closed=True, crease=38), ao=0.8)
    S = np.array([c[1] + e * size[1] * 0.86, E])
    P = facing(grid_tris(S, wrap_u=True), grid_tris(np.array([e, e]), wrap_u=True))
    H.add(name + "_root", mat, P, corner_normals(P, 60), col=np.full(P.shape, 0.7), ao=0.8)
    if seam:
        s = np.linspace(0.02, seam, 13)
        cc, dd = pick(fine, s), unit(pick(dirs, s))
        oo = np.array(inner, float) - cc
        oo = unit(oo - dd * (oo * dd).sum(-1, keepdims=True))
        H.add(name + "_seam", gold, *sweep(cc + oo * (r(s) * 0.99)[:, None], half_round(0.0115, 0.0065, 4), oo, scale=np.interp(s, [0, seam * .7, seam], [1, .9, .35]), crease=55), ao=0.8)
