"""Thorn relief: pointed ridges that lie on armour, shields and bands, and curl away from them."""
from surfaces import *  # noqa: F401,F403


def ridge(F, name, region, mat, path, normals, w, h, steps=7, crease=30, sink=0.0015, **k):
    """Relief with a sharp back along a path. w, h: half width and height, numbers or lists along the path."""
    t = np.linspace(0, 1, steps)
    p = spline(np.array(path, float), t)
    n = np.broadcast_to(np.array(normals, float), (len(path), 3)) if np.ndim(normals) == 1 else np.array(normals, float)
    n = unit(np.stack([np.interp(t, np.linspace(0, 1, len(n)), n[:, i]) for i in range(3)], -1))
    w, h = (np.interp(t, np.linspace(0, 1, len(q)), q) if np.ndim(q) else np.full(steps, float(q)) for q in (w, h))
    d = unit(np.gradient(p, axis=0))
    n = unit(n - d * (n * d).sum(-1, keepdims=True))
    s = np.cross(d, n)
    low = -n * sink
    G = np.array([p + s * w[:, None] + low, p + s * (w * 0.80)[:, None] + n * (h * 0.55)[:, None], p + n * h[:, None], p - s * (w * 0.80)[:, None] + n * (h * 0.55)[:, None], p - s * w[:, None] + low])
    P = facing(grid_tris(G), grid_tris(np.stack([s + n * .2, s + n, n, -s + n, -s + n * .2]) + 0.0))
    size = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=-1)
    P = P[size > 1e-10]
    F.add(name, region, mat, P, corner_normals(P, crease), **k)


def thorn(F, name, region, mat, root, tip, n, w=0.010, h=0.008, bend=0.25, lift=0.0, steps=4, **k):
    """One thorn from root to tip that swings to the side by `bend` of its length and lifts off by `lift` metres at the tip."""
    root, tip, n = v3(*root), v3(*tip), unit(v3(*n))
    d = tip - root
    s = np.cross(n, d) * bend
    path = [root, root + d * 0.35 + s * 0.55 + n * lift * 0.10, root + d * 0.70 + s * 0.60 + n * lift * 0.45, tip + n * lift]
    ridge(F, name, region, mat, path, n, [w, w * 0.62, w * 0.34, 0.0002], [h, h * 0.92, h * 0.65, 0.0004], steps, **k)
