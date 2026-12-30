"""Winged gold fittings, plumes and flat emblems on curved ground.

    wing(F, c, n, way, [(0.09, 0.016, 0), (0.07, 0.014, 28)], region="pauldron", side="l")     # feathers: length, half width, turned by
    emblem(F, on, outline, mat="Gold", thick=0.006, region="torso")                            # on(points) -> (P, N) on the ground
    tufts(F, "plume", "pauldron", [(path, half width, center), ..], strips=(5, 6), side="l")   # thick locks of horsehair
"""
from parts import *  # noqa: F401,F403
from parts_orc import split, triangles


def wing(F, c, n, way, feathers, mat="Gold", region="torso", name="wing", both=False, bend=0.10, thick=0.0055, steps=6, **k):
    """Overlapping feathers that fan out from c. feathers: (length, half width, degrees turned from `way`), the uppermost first.
    bend: how much each curves towards the first one; both: also seen from behind."""
    c, n = np.asarray(c, float), unit(n)
    way = unit(np.asarray(way, float) - n * (np.asarray(way, float) @ n))
    t = np.linspace(0, 1, steps)
    for i, (ln, w, turn) in enumerate(feathers):
        d = rot(tuple(n), turn) @ way
        x = np.cross(n, d) * (-1 if feathers[-1][2] < feathers[0][2] else 1)
        half = np.interp(t, [0, 0.25, 0.55, 0.8, 1], [0.55, 0.85, 1.0, 0.70, 0.02]) * w
        mid = c + d * (t * ln)[:, None] - x * (bend * ln * t ** 2)[:, None]
        for s in (1, -1) if both else (1,):
            up = n * s
            high = thick * (1 + 0.45 * (len(feathers) - 1 - i))
            A, B, C = mid - x * half[:, None], mid + up * (high * (1 - 0.6 * t))[:, None], mid + x * half[:, None]
            low = up * (0.0 if both else -0.003)
            for G in (np.stack([A + low, B], 1), np.stack([B, C + low], 1)):
                P = grid_tris(G)
                P = P[np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=-1) > 1e-10]
                P = facing(P, np.broadcast_to(up, P.shape))
                F.add(name, region, mat, P, corner_normals(P, 25), **k)


def emblem(F, on, outline, mat="Gold", thick=0.006, size=0.028, region="torso", name="emblem", **k):
    """Flat shape with a raised edge that follows its ground. on: (m, 2) points of the outline's plane -> (P, N)."""
    K = np.asarray(outline, float)
    ground = lambda q, off=0.0: on(np.asarray(q, float).reshape(-1, 2))
    T = split(triangles(K), size, ground)
    p, n = on(T.reshape(-1, 2))
    P, N = (p + n * thick).reshape(-1, 3, 3), n.reshape(-1, 3, 3)
    F.add(name, region, mat, facing(P, N), N, **k)
    p, n = on(np.concatenate([K, K[:1]]))
    G = np.stack([p - n * 0.002, p + n * thick])
    mid = p[:-1].mean(0)
    P = grid_tris(G)
    out = np.cross(np.gradient(p, axis=0), n)
    turn = 1 if sum(K[i - 1][0] * K[i][1] - K[i][0] * K[i - 1][1] for i in range(len(K))) > 0 else -1
    P = facing(P, grid_tris(np.stack([out * turn, out * turn])))
    F.add(name + "_edge", region, mat, P, corner_normals(P, 30), **k)


def tufts(F, name, region, ways, strips=(5, 6), of=8, mat="Hair", steps=9, thick=0.62, point=2.2, **k):
    """Locks of a plume. ways: (path, half width, the point their flat side looks at)."""
    for i, (path, w, center) in enumerate(ways):
        P, N, uv, _ = lock(np.array(path, float), w, w * thick, center=center, strip=strips[i % len(strips)], strips=of, steps=steps, sides=6, root=0.40, belly=0.50, point=point, flat=0.5)
        F.add(name, region, mat, P, N, uv, **k)


def ram_horn(H, points, r, mat="Ivory", lines="HornLine", name="horn", rings=(0.02, 0.15, 0.29, 0.43, 0.56, 0.68, 0.79), steps=12, sides=11, line=0.0055, body=(1.0, 1.02, 0.98, 0.86, 0.64, 0.38, 0.03)):
    """Thick horn with narrow dark rings at these places along the curve (0 root .. 1 tip). body: share of r along it."""
    cuts = np.array([[q, q + line] for q in rings])
    even_ = np.array([q for q in np.linspace(0, 1, steps) if np.abs(cuts - q).min() > 0.022])
    t = np.sort(np.concatenate([[0.0], even_[even_ > 0], cuts.ravel()]))
    c = spline(np.array(points, float), t)
    w = r * np.interp(t, np.linspace(0, 1, len(body)), body)
    P, N = sweep(c, round_profile(sides), scale=np.stack([w, w], 1), crease=80)
    row = np.linalg.norm(P[..., None, :] - c, axis=-1).argmin(-1)
    dark = np.isin(row.min(1), np.searchsorted(t, cuts[:, 0])) & (np.ptp(row, axis=1) == 1)
    for sel, m, n in ((~dark, mat, name), (dark, lines, name + "_ring")):
        H.add(n, m, P[sel], N[sel], ao=0.6)
