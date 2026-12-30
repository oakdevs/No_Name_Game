"""Raised hood whose opening is a sloping cut: forward over the brow, back at the neck. In the head's space (parts_head.py)."""
from surfaces import *  # noqa: F401,F403

# Height -> how far forward the edge lies; the border follows it.
EDGE = ((0.700, -0.010), (0.760, -0.036), (0.810, -0.058), (0.850, -0.056), (0.900, -0.024), (0.945, 0.024), (0.985, 0.072), (1.015, 0.112), (1.060, 0.150))


def hood(H, mat="Cloak", trim=("Gold", 0.0145), edge=EDGE, skull=((0, 0.888, -0.050), (0.150, 0.150, 0.140)), brow=((0, 0.955, 0.036), (0.113, 0.088, 0.098)), low=(0.700, 0.110, 0.116), peak=((0, 1.018, -0.018), 0.036), thick=0.008, tris=1700, region="head", fold=0.010, inside=None):
    """skull, brow: (middle, radii) of the two bodies the cloth lies on. low: (height where it ends inside the cowl, half width, depth).
    peak: (point, radius) where it runs out behind. inside: material of the inner face."""
    yy, zz = np.array(edge).T

    def cut(p):
        t = np.interp(p[..., 1], yy, zz)
        return t + 0.10 * np.maximum(0, 0.05 - np.abs(p[..., 0])) * smoothstep(0.95, 1.0, p[..., 1])

    def shape(p, g=0.0):
        d = ball(p, skull[0], np.array(skull[1]) + g)
        d = join(d, ball(p, brow[0], np.array(brow[1]) + g), 0.040)
        d = join(d, ball(p, (0, low[0], skull[0][2] + 0.008), (low[1] + g, 0.110, low[2] + g)), 0.050)
        if peak:
            d = join(d, bone(p, skull[0], peak[0], 0.10 + g, peak[1] + g), 0.05)
        if fold:  # the crease where the cloth hangs from the back of the skull
            d = d + fold * np.exp(-((p[..., 1] - 0.885 - 0.8 * np.abs(p[..., 0])) / 0.016) ** 2) * smoothstep(-0.10, -0.16, p[..., 2])
        return d

    def f(p):
        d = np.maximum(shape(p), -shape(p, -thick))
        return np.maximum(np.maximum(d, (p[..., 2] - cut(p)) * 0.75), low[0] - p[..., 1])

    P, N = field_mesh(f, (-0.19, low[0] - 0.01, -0.24), (0.19, 1.09, 0.17), 0.0046, tris)
    inner = shape(P.mean(1), -thick * 0.5) < 0
    for sel, m in ((~inner, mat), (inner, inside or mat)):
        H.add("hood", m, P[sel], N[sel], region=region, ao=0.9)
    # Border: for every height the point where the cloth meets the cut, up one side, over the brow and down again.
    side = []
    for y in np.concatenate([np.linspace(low[0] + 0.030, 0.93, 9), np.linspace(0.955, 1.045, 7)]):
        x = np.linspace(0, 0.18, 181)
        q = np.stack([x, 0 * x + y, 0 * x], -1)
        q[:, 2] = cut(q)
        ok = shape(q, -thick * 0.5) < 0
        if ok.any():
            side.append(q[ok][-1])
    top = side[-1]
    y = np.linspace(top[1], 1.09, 80)
    q = np.stack([0 * y, y, 0 * y], -1)
    q[:, 2] = cut(q)
    ok = shape(q, -thick * 0.5) < 0
    side.append(q[ok][-1])
    side = np.array([p for i, p in enumerate(side) if i == 0 or np.linalg.norm(p - side[i - 1]) > 0.011 and np.linalg.norm(p - side[-1]) > 0.011 or i == len(side) - 1])
    path = np.concatenate([side, (side * [-1, 1, 1])[:-1][::-1]])
    path = spline(path, np.linspace(0, 1, 37))
    for _ in range(2):  # no kink where the two sides meet
        path[1:-1] = path[1:-1] * 0.5 + (path[:-2] + path[2:]) * 0.25
    n = unit(path - v3(0, 0.88, -0.02))
    for _ in range(4):  # smoothing cut the corners: back onto the cloth
        path = path - n * (shape(path) + thick * 0.35)[:, None]
    path[1:-1] = path[1:-1] * 0.5 + (path[:-2] + path[2:]) * 0.25
    H.add("hood_trim", trim[0], *sweep(path, bar(trim[1] * 1.7, trim[1] * 0.75, 0.3, 0.6), n, crease=70), region=region)
    return shape, path
