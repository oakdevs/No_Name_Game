"""Jewellery and small ornaments: circlets with stones and drops, earrings, brooches, open diamonds."""
from surfaces import *  # noqa: F401,F403


def circlet(H, points, mat="Silver", w=0.011, h=0.0065, count=56, name="circlet", over=None, off=0.004, dip=0.0, limit=None):
    """Band round head and hair. points: (azimuth, height) from the front round the left side to the back, mirrored. over: a Mane
    whose strands it lies on (call it before done()), limit(azimuth): at most so far from the axis; off: distance from skin or hair; dip: small point downwards at the back."""
    q = np.array(points, float)
    a = np.linspace(-180, 180, count, endpoint=False)
    y = np.interp(np.abs(a), q[:, 0], q[:, 1]) - dip * np.clip(1 - (180 - np.abs(a)) / 16, 0, 1)
    skin, n = H.ring(y, np.radians(a), 0.0, z=-0.020)
    r = np.hypot(skin[:, 0], skin[:, 2] + 0.020)
    if over:
        hair = np.array([over.outer(i, j) - 0.002 if abs(i) > 24 else 0.0 for i, j in zip(a, y)])  # in front it lies on the brow
        r = np.maximum(r, hair)
        if limit:
            r = np.minimum(r, np.array([limit(i) for i in a]))
        r = np.maximum(r, np.maximum(np.roll(r, 1), np.roll(r, -1)) - 0.006)
        for _ in range(4):
            r = np.where(np.abs(a) > 20, (np.roll(r, 1) + 2 * r + np.roll(r, -1)) / 4, r)
    out = np.stack([np.sin(np.radians(a)), 0 * a, np.cos(np.radians(a))], -1)
    p = out * (r + off)[:, None] + np.stack([0 * a, y, 0 * a - 0.020], -1)
    d = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    out = unit(np.cross(d, v3(0, 1, 0)))
    out = np.where((out * (p - v3(0, 0, -0.02)) * [1, 0, 1]).sum(-1, keepdims=True) < 0, -out, out)
    H.add(name, mat, *sweep(p, bar(w, h, 0.34, 0.8), out, closed=True, crease=50), ao=0.6)
    return lambda az: (np.array([np.interp(az, np.append(a, 180), np.append(p[:, i], p[0, i])) for i in range(3)]), unit(np.array([np.interp(az, np.append(a, 180), np.append(out[:, i], out[0, i])) for i in range(3)])))


def drops(H, on, az, bead="Amethyst", mat="Silver", low=0.010, link=0.016, r=0.0072, name="drop", region="head", **k):
    """Beads on short links below a circlet, on both sides. on: what circlet() returned."""
    for s in (1, -1):
        p, n = on(az * s)
        p = p + n * 0.002 - v3(0, low, 0)
        H.add(name + "_hook", mat, *ball_mesh(p, 0.0052, 7, 4), region=region, ao=0.5, **k)
        H.add(name + "_link", mat, *sweep([p, p - v3(0, link, 0)], round_profile(6) * 0.0028), region=region, ao=0.5, **k)
        H.add(name, bead, *ball_mesh(p - v3(0, link + r * 0.7, 0), r, 10, 6), region=region, ao=0.5, **k)


def ball_mesh(c, r, sides=10, rings=6, squash=1.0):
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    t = np.linspace(-np.pi / 2 * 0.999, np.pi / 2 * 0.999, rings)
    G = np.array([np.stack([np.cos(q) * np.sin(a) * r, 0 * a + np.sin(q) * r * squash, np.cos(q) * np.cos(a) * r], -1) for q in t]) + np.asarray(c, float)
    P = outward(grid_tris(G, wrap_u=True), np.asarray(c, float))
    return P, corner_normals(P, 80)


def hoops(H, r=0.0145, w=0.0038, mat="Gold", at_=(0.094, 0.832, -0.006), sides=(1, -1), name="earring", turn=0.35):
    """Ring through the ear lobe. turn: 0 seen from the side, 1 and more shows it to the front."""
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
    for s in sides:
        c = np.array(at_, float) * [s, 1, 1] - v3(0, r * 0.75, 0)
        x = unit(v3(turn * s, 0, 1))
        path = c + (x * np.sin(a)[:, None] + v3(0, 1, 0) * np.cos(a)[:, None]) * r
        fat = w * (1 + 0.45 * (1 - np.cos(a)) / 2)
        H.add(name, mat, *sweep(path, round_profile(7), np.cross(x, v3(0, 1, 0)), closed=True, scale=fat, crease=80), ao=0.5)


def open_diamonds(F, c, n, count=3, w=0.0115, h=0.0165, gap=0.001, wire=0.0040, mat="Gold", region="torso", name="diamond", on=None):
    """Chain of open rhombs that hang below each other. on(y): (point, normal) of the cloth at that height."""
    y = c[1]
    for _ in range(count):
        m, nn = on(y - h) if on else (np.asarray(c, float) * [1, 0, 1] + v3(0, y - h, 0), unit(n))
        x, up = unit(np.cross(v3(0, 1, 0), nn)), None
        up = np.cross(nn, x)
        path = [m + up * h, m + x * w, m - up * h, m - x * w]
        fine = np.concatenate([np.linspace(path[i], path[(i + 1) % 4], 4)[:-1] for i in range(4)]) + nn * wire * 0.4
        F.add(name, region, mat, *sweep(fine, bar(wire * 1.25, wire, 0.35, 0.6), nn, closed=True, crease=30))
        y -= 2 * h + gap


def lens_brooch(F, c, n, r, h=0.012, rim_mat="Silver", gem="Amethyst", region="capelet", name="brooch", **k):
    """Round metal frame with a cut stone: a table, a girdle and facets."""
    c, n = np.asarray(c, float), unit(n)
    x = unit(np.cross(v3(0, 1, 0), n))
    y = np.cross(n, x)
    a = np.linspace(0, 2 * np.pi, 18, endpoint=False)[:, None]
    F.add(name + "_bed", region, rim_mat, *dome(c - n * h * 0.4, n, r * 1.0, h * 0.7, 18, 1), **k)
    F.add(name + "_rim", region, rim_mat, *sweep(c + (x * np.cos(a) + y * np.sin(a)) * r * 0.84 + n * h * 0.25, round_profile(7) * [r * 0.17, r * 0.20], n, closed=True, crease=70), **k)
    b = np.linspace(0, 2 * np.pi, 8, endpoint=False)[:, None]
    G = np.array([c + (x * np.cos(b + o) + y * np.sin(b + o)) * r * q + n * h * z for q, z, o in ((0.72, 0.15, 0), (0.44, 0.75, 0), (0.002, 0.95, 0))])
    P = outward(grid_tris(G, wrap_u=True), c - n * r)
    F.add(name, region, gem, P, corner_normals(P, 8), **k)


def buckle(F, c, n, up, size=(0.022, 0.020), mat="Gold", wire=0.0075, region="torso", pin=True, name="buckle", **k):
    """Square frame of a small buckle at c, upright along `up`."""
    c, n = np.asarray(c, float), unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x, r = np.cross(y, n), wire * 0.8
    ring = [c + x * (cx * (size[0] - r) + r * math.cos(g)) + y * (cy * (size[1] - r) + r * math.sin(g)) for cx, cy in ((-1, -1), (1, -1), (1, 1), (-1, 1)) for q in (-0.7, 0, 0.7) for g in [math.atan2(cy, cx) + q]]
    F.add(name, region, mat, *sweep(np.array(ring), bar(wire, wire * 0.75, 0.32, 0.8), n, closed=True, crease=38), **k)
    if pin:
        F.add(name + "_pin", region, mat, *sweep(np.array([c - y * size[1] * 0.95 + n * wire * 0.5, c + n * wire * 0.95, c + y * size[1] * 0.6 + n * wire * 0.6]), half_round(wire * 0.65, wire * 0.42), n), **k)


def strap(F, path, normals, w=0.026, h=0.006, mat="Leather", region="torso", edge=None, name="strap", **k):
    """Leather strap along points on the body, with a stitched edge if `edge` names a material."""
    t = np.linspace(0, 1, max(14, len(path) * 2))
    p, n = spline(np.array(path, float), t), unit(spline(np.array(normals, float), t))
    F.add(name, region, mat, *sweep(p, bar(w, h, 0.3), n, crease=42), **k)
    if edge:
        d = unit(np.gradient(p, axis=0))
        x = np.cross(d, n)
        for q in (1, -1):
            F.add(name + "_edge", region, edge, *sweep(p + x * q * w * 0.40 + n * h * 0.9, half_round(w * 0.12, h * 0.35, 4), n), **k)


def leaf(F, c, way, n, ln, w, mat="Gold", region="capelet", ribs=3, curve_=0.12, name="leaf", **k):
    """Metal leaf with a midrib and side veins, from its stalk at c."""
    c, way, n = np.asarray(c, float), unit(way), unit(n)
    way = unit(way - n * (way @ n))
    x = np.cross(way, n)
    t = np.linspace(0, 1, 9)
    k_ = np.interp(t, [0, 0.12, 0.40, 0.72, 1], [0.12, 0.62, 1.0, 0.62, 0.01]) * w
    mid = c + way * (t * ln)[:, None] + x * (curve_ * ln * t ** 2)[:, None]
    u = np.array([-1, -0.5, 0, 0.5, 1])
    G = mid[:, None] + x * (k_[:, None] * u)[..., None] + n * ((0.0050 * (1 - np.abs(u)) + 0.0006)[None] * np.ones((9, 1)))[..., None]
    P, N = sheet(G, 0.003, crease=20, center=c - n * 0.05, back=False)
    F.add(name, region, mat, P, N, **k)
    for i in range(ribs):
        v = 0.22 + 0.20 * i
        m = np.array([np.interp(v, t, mid[:, j]) for j in range(3)])
        for s in (1, -1):
            e = m + way * ln * 0.13 + x * s * np.interp(v + 0.13, t, k_) * 0.80
            F.add(name + "_vein", region, mat, *sweep([m + n * 0.0050, (m + e) / 2 + n * 0.0040, e + n * 0.0022], half_round(0.0022, 0.0016, 4), n), **k)


def star(F, c, n, up, w, h, depth, mat="Gold", region="torso", pinch=0.30, name="star", **k):
    """Four-pointed star with ridges."""
    c, n = np.asarray(c, float), unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    x = np.cross(y, n)
    pts = []
    for i in range(8):
        a = i * np.pi / 4
        q = 1.0 if i % 2 == 0 else pinch
        pts.append(c + x * math.sin(a) * w * q + y * math.cos(a) * (h if i % 2 == 0 else w * 1.2) * q)
    P = np.array([[pts[i] - n * 0.002, pts[(i + 1) % 8] - n * 0.002, c + n * depth] for i in range(8)])
    P = facing(P, np.broadcast_to(n, P.shape))
    F.add(name, region, mat, P, corner_normals(P, 5), **k)


def small_leaf(F, c, way, n, ln, w, h=None, mat="Gold", region="capelet", bend=0.0, name="leaf", **k):
    """Leaf with one raised rib, eight triangles: for laurels and reliefs. bend: how far its tip turns to the side."""
    c, n = np.asarray(c, float), unit(n)
    way = unit(np.asarray(way, float) - n * (np.asarray(way, float) @ n) * 0.8)
    x = unit(np.cross(way, n))
    h = w * 0.55 if h is None else h
    q = lambda t, u, z: c + way * ln * t + x * (u * w + bend * ln * t * t) + n * z
    a, b = q(0, 0, 0), q(1, 0, 0)
    m1, m2 = q(0.30, 0, h), q(0.64, 0, h * 0.85)
    P = []
    for s in (1, -1):
        e1, e2 = q(0.28, 0.92 * s, 0), q(0.60, 0.82 * s, 0)
        P += [[a, e1, m1], [e1, e2, m1], [m1, e2, m2], [e2, b, m2]]
    P = np.array(P)
    P = facing(P, np.broadcast_to(n, P.shape))
    F.add(name, region, mat, P, corner_normals(P, 24), **k)
