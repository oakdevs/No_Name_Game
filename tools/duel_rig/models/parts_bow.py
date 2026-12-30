"""Bows with a string that can be drawn, arrows and quivers.

Weapon space of a bow: the origin in the grip, y to the tip of the upper limb, z towards the target; the string lies at
z = -brace. Limbs use the region "bow", the string "string": the bone "weapon_string" (skeleton.py) draws both.
"""
from surfaces import *  # noqa: F401,F403


def bow(F, limb, w=(0.019, 0.017, 0.010), d=(0.0125, 0.0105, 0.0070), mat="Wood", grip_="Leather", rings="Gold", grip_y=(-0.066, 0.066), tips="Gold", string=(-0.075, 0.0016), string_mat="String", steps=17, sides=10):
    """limb: (y, z) points of the upper limb's middle line from the grip to the tip, mirrored below.
    w, d: half width across and half depth along the shot, at the grip, half-way and at the tip. string: (z at rest, radius)."""
    W = F.bones["weapon"][1]
    line = spline(np.array(limb, float), np.linspace(0, 1, steps))
    t = np.linspace(0, 1, steps)
    k = spline(np.array(w, float), t), spline(np.array(d, float), t)
    whole = np.concatenate([(line * [-1, 1])[:0:-1], line])
    sc = np.stack([np.concatenate([q[:0:-1], q]) for q in k], 1)
    path = F.wp(np.column_stack([0 * whole[:, 0], whole]))
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    prof = np.stack([np.cos(a), np.sin(a) * (1 - 0.12 * np.cos(2 * a))], 1)
    P, N = sweep(path, prof, W[:, 2], scale=sc, crease=60)
    F.add("limbs", "bow", mat, P, N, ao=0.7)
    if grip_:
        F.grip(*grip_y, r=max(w[0], d[0]) * 1.02 + 0.001, mat=grip_, pitch=0.021, rows=18, sides=10, groove=0.0014)
    if rings:
        for s in (1, -1):
            for i in range(3):
                y = (grip_y[1] + 0.006 + i * 0.0125) * s
                c = np.interp(abs(y), line[:, 0], line[:, 1])
                x = np.interp(abs(y) / line[-1, 0], t, k[0])
                F.lathe("bow_ring", rings, [(x * 0.80, y - 0.006), (x * 1.16, y - 0.0045), (x * 1.24, y), (x * 1.16, y + 0.0045), (x * 0.80, y + 0.006)], 9, crease=60, at_=(0, 0, c))
    top = line[-1]
    if tips:
        for s in (1, -1):
            F.lathe("bow_collar", tips, [(w[2] * 0.7, s * (top[0] - 0.022)), (w[2] * 1.25, s * (top[0] - 0.018)), (w[2] * 1.25, s * (top[0] - 0.011)), (w[2] * 0.7, s * (top[0] - 0.008))], 10, crease=50, at_=(0, 0, np.interp(top[0] - 0.015, line[:, 0], line[:, 1])), region="bow")
            P = [(0.0005, s * (top[0] - 0.010)), (w[2] * 1.15, s * (top[0] - 0.006)), (w[2] * 1.45, s * (top[0] + 0.005)), (w[2] * 1.0, s * (top[0] + 0.016)), (0.0005, s * (top[0] + 0.020))]
            F.lathe("bow_knob", tips, P, 11, crease=80, at_=(0, 0, top[1]), region="bow")
    # String: from the tips to the nock, in enough pieces to bend sharply in the middle.
    z, r = string
    ys = np.concatenate([np.linspace(-top[0], -0.02, 7), [0.0], np.linspace(0.02, top[0], 7)])
    zs = np.interp(np.abs(ys), [0, top[0] * 0.90, top[0]], [z, z, top[1] - d[2] * 0.6])
    F.add("string", "string", string_mat, *sweep(F.wp(np.column_stack([0 * ys, ys, zs])), round_profile(5) * r, W[:, 0], crease=80), ao=0.0)


def bow_table(limb, brace, way=(0, 0.10, 1), edge=(0, -1, 0), hand="l"):
    """The "weapon" entry of the skeleton table that belongs to bow()."""
    top = limb[-1][0]
    return {"hand": hand, "way": way, "edge": edge, "tip": (top, limb[-1][1]), "base": (top * 0.30, limb[len(limb) // 3][1]), "string": {"nock": (0.0, brace), "ends": (top, -top)}}


def feather(c, d, n, ln, w, mat_n=6):
    """One vane of a fletching: a flat leaf from c along d, standing out along n."""
    t = np.linspace(0, 1, mat_n)
    k = np.interp(t, [0, 0.18, 0.62, 0.90, 1], [0.12, 0.72, 1.0, 0.72, 0.02]) * w
    G = np.stack([c + d * (t * ln)[:, None], c + d * (t * ln + k * 0.45)[:, None] + n * k[:, None]], 1)
    P = grid_tris(G)
    N = facing(P, np.broadcast_to(np.cross(d, n), P.shape))
    return np.concatenate([N, N[:, ::-1]]), np.concatenate([np.broadcast_to(unit(np.cross(d, n)), P.shape), np.broadcast_to(-unit(np.cross(d, n)), P.shape)])  # a leaf seen from both sides


def arrow(add, at_, d, up, length, shaft_=("Wood", 0.0042), fletch=(("Red", 0), ("Fletch", 120), ("Fletch", 240)), size=(0.070, 0.019), ring="Gold", head=("Steel", 0.034, 0.010), back=0.012, sides=6):
    """Arrow from the nock `at_` along d. add(name, material, P, N). head None: only the end that sticks out of a quiver."""
    d, at_ = unit(d), np.asarray(at_, float)
    x = unit(np.asarray(up, float) - d * (np.asarray(up, float) @ d))
    y = np.cross(d, x)
    add("arrow_shaft", shaft_[0], *sweep([at_, at_ + d * length], round_profile(sides) * shaft_[1], x))
    for m, a in fletch:
        n = x * math.cos(D(a)) + y * math.sin(D(a))
        c = at_ + d * (back + size[0]) + n * shaft_[1] * 0.6
        add("arrow_vane", m, *feather(c, -d, n, size[0], size[1]))
    if ring:
        add("arrow_ring", ring, *sweep([at_ + d * (back + size[0] + 0.002), at_ + d * (back + size[0] + 0.013)], round_profile(8) * shaft_[1] * 1.5, x))
    if head:
        m, ln, r = head
        o = at_ + d * length
        add("arrow_ring", ring or m, *sweep([o - d * 0.014, o + d * 0.002], round_profile(8) * shaft_[1] * 1.5, x))
        a = np.arange(4) * np.pi / 2
        G = np.array([o + d * q + (x * np.cos(a)[:, None] + y * np.sin(a)[:, None] * 0.6) * k for q, k in ((0, r * 0.35), (ln * 0.22, r), (ln, 0.0003))])
        P = outward(grid_tris(G, wrap_u=True), o + d * ln * 0.3)
        add("arrow_head", m, P, corner_normals(P, 12))


def quiver(F, low, high, r=(0.034, 0.038), mat="Leather", trim="Gold", bands=(0.0, 0.18, 1.0), inside="Dark", stitches=None, arrows=(), region="chest", squash=0.92, sides=18, out=(0, 0, -1), name="quiver", **k):
    """Tube with a rounded bottom at `low` and its mouth at `high`. bands: metal rings (share of the length); stitches: (material, count, from, to)
    along the line that faces `out`. arrows: functions of (add, mouth, direction) that put arrows in."""
    a, b = np.asarray(low, float), np.asarray(high, float)
    d, L = unit(b - a), np.linalg.norm(b - a)
    n = unit(np.asarray(out, float) - d * (np.asarray(out, float) @ d))
    x = np.cross(d, n)
    q = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    ring = lambda v, rr: a + d * v * L + (n * np.cos(q)[:, None] * squash + x * np.sin(q)[:, None]) * rr
    rad = lambda v: r[0] + (r[1] - r[0]) * v
    G = np.array([ring(-0.045, 0.0005), ring(-0.040, rad(0) * 0.72), ring(0.0, rad(0)), ring(0.5, rad(0.5)), ring(1.0, rad(1)), ring(1.0, rad(1) * 0.86)])
    P = outward(grid_tris(G, wrap_u=True), a + d * L * 0.4)
    F.add(name, region, mat, P, corner_normals(P, 50), **k)
    G = np.array([ring(1.0, rad(1) * 0.87), ring(0.86, rad(1) * 0.84), ring(0.86, 0.0005)])
    P = grid_tris(G, wrap_u=True)
    P = facing(P, grid_tris(np.broadcast_to(d + 0 * G, G.shape) * 0.4 + (a + d * L - G) * 4, wrap_u=True))
    F.add(name + "_inside", region, inside, P, corner_normals(P, 50), **k)
    for i, v in enumerate(bands):
        path = ring(v, rad(v) + 0.0005)
        w, h = (0.015, 0.0065) if v in (bands[0], bands[-1]) else (0.010, 0.0045)
        F.add(name + "_band", region, trim, *sweep(path, half_round(w, h, 5, foot=0.6), unit(path - (a + d * v * L)), closed=True, crease=50), **k)
    if stitches:
        m, count, v0, v1 = stitches
        for v in np.linspace(v0, v1, count):
            c = a + d * v * L + n * (rad(v) * squash + 0.0008)
            for s in (1, -1):
                w = 0.0085
                F.add(name + "_stitch", region, m, *sweep([c - x * w * s - d * w - n * 0.004, c - x * w * 0.5 * s - d * w * 0.5 + n * 0.0015, c + x * w * 0.5 * s + d * w * 0.5 + n * 0.0015, c + x * w * s + d * w - n * 0.004], round_profile(5) * 0.0028, n, crease=80), **k)
    for f in arrows:
        f(lambda nm, m, P, N: F.add(name + "_" + nm, region, m, P, N, **k), b, d)
    return n, x, d
