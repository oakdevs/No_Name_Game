"""Staffs, books and lanterns. Weapon space as in parts_arms.py: y to the tip, z to the edge, the origin in the hand."""
from surfaces import *  # noqa: F401,F403


def shaft(F, y0, y1, r=0.0125, mat="Wood", rows=10, sides=9, knots=0.0008):
    """Wooden pole, a little uneven."""
    y = np.linspace(y0, y1, rows)
    F.lathe("staff", mat, [(r * (1 + knots / 0.0125 * math.sin(i * 2.4)), q) for i, q in enumerate(y)], sides, crease=70)


def ferrule(F, y0, y1, r, mat="Gold", cap=False, sides=12):
    """Metal sleeve on a shaft; cap: it closes the end at y0."""
    h = y1 - y0
    rows = [(r * 0.98, y0), (r * 1.18, y0 + h * 0.06), (r * 1.18, y0 + h * 0.28), (r, y0 + h * 0.36), (r, y0 + h * 0.70), (r * 1.14, y0 + h * 0.78), (r * 1.14, y0 + h * 0.94), (r * 0.9, y1)]
    if cap:
        rows = [(0.0005, y0 - h * 0.10), (r * 0.80, y0 - h * 0.07)] + rows
    F.lathe("staff_ferrule", mat, rows, sides, crease=40)


def crystal_head(F, y0, w=0.036, h=0.115, prongs=4, mat="Gold", gem="Amethyst", seat=0.030):
    """Long cut stone held by leaf-shaped prongs. y0: where the socket starts. Returns the height of the middle of the stone."""
    F.lathe("staff_socket", mat, [(0.014, y0), (0.019, y0 + 0.004), (0.019, y0 + 0.014), (0.015, y0 + 0.019), (0.020, y0 + seat), (0.012, y0 + seat + 0.006)], 12, crease=40)
    low = y0 + seat - 0.004
    F.lathe("staff_gem", gem, [(0.0005, low), (w * 0.74, low + h * 0.30), (w, low + h * 0.42), (w * 0.62, low + h * 0.70), (0.0005, low + h)], 6, crease=6)
    for i in range(prongs):
        a = 2 * np.pi * (i + 0.5) / prongs
        o = v3(math.sin(a), 0, math.cos(a))
        path = [o * 0.012 + v3(0, low - 0.004, 0), o * w * 0.72 + v3(0, low + h * 0.16, 0), o * w * 1.16 + v3(0, low + h * 0.36, 0), o * w * 1.10 + v3(0, low + h * 0.52, 0)]
        t = np.linspace(0, 1, 8)
        n = F.bones["weapon"][1] @ o
        F.add("staff_prong", "weapon", mat, *sweep(F.wp(spline(np.array(path), t)), half_round(0.017, 0.0075, 5, foot=0.5), n, scale=np.interp(t, [0, .35, .8, 1], [1.0, 1.05, 0.65, 0.06]), crease=55))
    return low + h * 0.45


def tome(F, name, region, frame, size=(0.085, 0.112, 0.034), cover="Leather", paper="Paper", metal_="Gold", gem="Amethyst", **k):
    """Closed book. frame = (centre, towards the fore edge, up, out of the front cover); size: width, height, thickness."""
    c, x, y, n = (np.asarray(q, float) for q in frame)
    w, h, d = size
    x, y, n = unit(x), unit(y), unit(n)
    at_ = lambda a, b, e: c + x * a + y * b + n * e

    def slab(tag, mat, x0, x1, y0, y1, z0, z1, bevel=0.003):
        G = []
        for z, q in ((z0, bevel), (z0 + bevel, 0), (z1 - bevel, 0), (z1, bevel)):
            G.append([at_(a, b, z) for a, b in ((x0 + q, y0 + q), (x1 - q, y0 + q), (x1 - q, y1 - q), (x0 + q, y1 - q))])
        G = np.array(G)
        G = np.concatenate([np.broadcast_to(G[0].mean(0), G[:1].shape), G, np.broadcast_to(G[-1].mean(0), G[:1].shape)])
        P = outward(grid_tris(G, wrap_u=True), at_((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
        F.add(name + tag, region, mat, P, corner_normals(P, 30), **k)
    t = 0.0055
    slab("_pages", paper, -w / 2, w / 2 - 0.005, -h / 2 + 0.005, h / 2 - 0.005, -d / 2 + t * 0.6, d / 2 - t * 0.6, 0.001)
    slab("_front", cover, -w / 2, w / 2, -h / 2, h / 2, d / 2 - t, d / 2)
    slab("_back", cover, -w / 2, w / 2, -h / 2, h / 2, -d / 2, -d / 2 + t)
    a = np.linspace(-np.pi / 2, np.pi / 2, 7)
    G = np.array([[at_(-w / 2 - math.cos(q) * 0.009, b, math.sin(q) * d * 0.5) for q in a] for b in (-h / 2, h / 2)])
    P = facing(grid_tris(G), grid_tris(np.broadcast_to(-x, G.shape)))
    F.add(name + "_spine", region, cover, P, corner_normals(P, 60), **k)
    for b in (-0.36, 0.36):  # rings on the spine
        F.add(name + "_ring", region, metal_, *sweep([at_(-w / 2 - math.cos(q) * 0.0095, b * h, math.sin(q) * d * 0.52) for q in np.linspace(-np.pi / 2, np.pi / 2, 7)], half_round(0.009, 0.004, 4), np.array([-x * math.cos(q) + n * math.sin(q) for q in np.linspace(-np.pi / 2, np.pi / 2, 7)])), **k)
    for b in (-1, 1):  # corners
        slab("_corner", metal_, w / 2 - 0.021, w / 2 + 0.0022, min(b * h / 2 + b * 0.0022, b * (h / 2 - 0.021)), max(b * h / 2 + b * 0.0022, b * (h / 2 - 0.021)), -d / 2 - 0.0022, d / 2 + 0.0022, 0.0025)
    if gem:
        F.gem(name + "_gem", region, gem, at_(0, 0, d / 2 + 0.001), n, y, w * 0.17, h * 0.21, 0.009, metal_, 0.0065, **k)
