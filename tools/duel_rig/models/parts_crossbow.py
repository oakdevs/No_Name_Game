"""Crossbows with a windlass, and the plain bricks, cogwheels and cranks they are made of.

Weapon space of a crossbow: the origin in the right hand behind the trigger, +Y along the stock to the muzzle, +Z down, +X to the
shooter's left. The limbs use the region "bow", the string "string": the bone "weapon_string" draws both when it moves towards -Y.

    "weapon": crossbow_table(muzzle=0.45, string=0.33, span=0.155)
"""
from parts_props import turned_piece
from surfaces import *  # noqa: F401,F403


def crossbow_table(muzzle, string, span, rail=-0.024, way=(0, 0.10, 1), edge=(0, -1, 0)):
    """The "weapon" entry of the skeleton table. string: height of the nock at rest; span: half width between the tips of the limbs."""
    return {"hand": "r", "way": way, "edge": edge, "tip": muzzle, "base": muzzle * 0.45, "string": {"nock": (string, rail), "ends": (span, -span), "across": True}}


def brick(F, name, region, mat, c, half, bevel=0.004, axes=None, taper=1.0, **k):
    """Block with bevelled edges. half: half sizes along the three axes; taper: size of the far end of the second axis against the near one."""
    A = np.eye(3) if axes is None else np.asarray(axes, float)
    hx, hy, hz = half
    G = []
    for y, e in ((-hy, bevel), (-hy + bevel, 0.0), (hy - bevel, 0.0), (hy, bevel)):
        t = 1 + (taper - 1) * (y + hy) / (2 * hy)
        a, b, q = hx * t - e, hz * t - e, bevel * 1.1
        G.append([(a, y, b - q), (a - q, y, b), (q - a, y, b), (-a, y, b - q), (-a, y, q - b), (q - a, y, -b), (a - q, y, -b), (a, y, q - b)])
    G = np.array(G)
    G = np.concatenate([G[:1] * [0, 1, 0], G, G[-1:] * [0, 1, 0]])
    P = outward(grid_tris(np.asarray(c, float) + G @ A.T, wrap_u=True), np.asarray(c, float))
    P = P[np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-10]
    F.add(name, region, mat, P, corner_normals(P, 28), **k)


def cogwheel(F, name, region, mat, c, axis, r, thick, teeth=14, deep=0.16, **k):
    """Toothed wheel with a flat face; r: to the tips of the teeth."""
    a = unit(axis)
    x = unit(np.cross(a, v3(0, 1, 0) if abs(a[1]) < 0.9 else v3(1, 0, 0)))
    y = np.cross(a, x)
    q, rr = [], []
    for i in range(teeth):
        for u, g in ((-0.30, 1 - deep), (-0.19, 1.0), (0.19, 1.0), (0.30, 1 - deep)):
            q.append((i + u) / teeth * 2 * np.pi)
            rr.append(r * g)
    q, rr = np.array(q), np.array(rr)
    d = x * np.cos(q)[:, None] + y * np.sin(q)[:, None]
    c = np.asarray(c, float)
    flat = np.full_like(rr, r)
    G = np.array([c + a * h + d * (k * s)[:, None] for h, s, k in ((-thick, 0.0, flat), (-thick, 1.0, rr), (thick, 1.0, rr), (thick, 0.70, flat), (thick * 0.45, 0.66, flat), (thick * 0.45, 0.0, flat))])
    P = grid_tris(G, wrap_u=True)
    P = P[np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-10]
    if ((P.mean(1) - c) * np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])).sum() < 0:
        P = P[:, ::-1]
    F.add(name, region, mat, P, corner_normals(P, 30), **k)


def siege_crossbow(F, muzzle=0.452, butt=-0.125, string=0.330, span=0.155, limb=0.400, drum=0.235, wood="Wood", light="Rail", steel="Iron", rope="Rope", cap_="Gold", grip_="Wrap", rail=-0.024):
    """Heavy crossbow with a drum, a cogwheel and a crank on the right side."""
    W = F.bones["weapon"][1]

    def put(name, mat, c, half, bevel=0.004, axes=None, region="weapon", **k):
        brick(F, name, region, mat, F.wp(c), half, bevel, W if axes is None else W @ np.asarray(axes, float), **k)

    def turned(name, mat, rows, c, axis, sides=14, region="weapon", crease=40):
        turned_piece(F, name, region, mat, rows, F.wp(c), W @ np.asarray(axis, float), sides, crease)

    def rivet(c, n, r=0.0075):
        F.add("bow_rivet", "weapon", "Rivet", *dome(F.wp(c), W @ np.asarray(n, float), r, r * 0.7, 9, 2))

    # Stock: butt plate, shoulder piece, wrapped handle, body with two cheeks round the drum, fore-end.
    put("butt_plate", steel, (0, butt + 0.014, 0.014), (0.0215, 0.0150, 0.0400), 0.005)
    put("butt", wood, (0, butt + 0.048, 0.010), (0.0180, 0.0220, 0.0350), 0.005, taper=0.62)
    F.grip(-0.066, 0.056, 0.0190, mat=grip_, pitch=0.026, rows=16, sides=10, groove=0.0020)
    put("stock", wood, (0, 0.092, 0.000), (0.0240, 0.0400, 0.0240), 0.006)
    put("stock_plate", steel, (0, 0.098, 0.000), (0.0262, 0.0175, 0.0180), 0.004)
    for s in (1, -1):
        put("cheek", wood, (0.0240 * s, 0.218, 0.004), (0.0090, 0.0960, 0.0270), 0.004)
        put("sleeve_plate", steel, (0.0215 * s, 0.355, 0.002), (0.0050, 0.0450, 0.0115), 0.003)
        rivet((0.0262 * s, 0.098, 0), (s, 0, 0))
        rivet((0.0265 * s, 0.318, 0.002), (s, 0, 0), 0.0060)
    put("stock_front", wood, (0, 0.364, 0.002), (0.0200, 0.0820, 0.0200), 0.005)
    put("stock_foot", wood, (0, 0.150, 0.006), (0.0180, 0.0260, 0.0230), 0.005)
    put("rail", light, (0, (0.135 + muzzle) / 2, rail + 0.006), (0.0115, (muzzle - 0.135) / 2, 0.0055), 0.003)
    put("rail_stop", light, (0, 0.142, rail - 0.001), (0.0200, 0.0080, 0.0100), 0.003)
    put("nose", cap_, (0, muzzle, 0.000), (0.0255, 0.0115, 0.0270), 0.006)
    # Trigger and its guard.
    g = np.radians(np.linspace(-90, 90, 9))
    F.add("guard", "weapon", steel, *sweep(F.wp(np.stack([0 * g, 0.082 + 0.030 * np.sin(g), 0.022 + 0.030 * np.cos(g) ** 0.7], -1)), bar(0.0100, 0.0050, 0.3), W[:, 0], crease=42))
    F.add("trigger", "weapon", steel, *sweep(F.wp(np.array([(0, 0.082, 0.020), (0, 0.080, 0.032), (0, 0.086, 0.042)])), round_profile(6) * 0.0035, W[:, 0]))
    # Drum with rope, cogwheel, crank.
    ys = np.linspace(-0.0150, 0.0150, 13)
    turned("drum", rope, [(0.0030, -0.0152)] + [(0.0215 + 0.0024 * abs(math.sin(i * math.pi / 3)), y) for i, y in enumerate(ys)] + [(0.0030, 0.0152)], (0, drum, -0.010), (1, 0, 0), 14)
    x = -0.0440
    cogwheel(F, "cog", "weapon", steel, F.wp((x, drum, 0.004)), -W[:, 0], 0.0580, 0.0078)
    turned("cog_hub", steel, [(0.0230, 0.0020), (0.0230, 0.0110), (0.0190, 0.0140), (0.0100, 0.0140), (0.0100, 0.0310), (0.0005, 0.0310)], (x, drum, 0.004), (-1, 0, 0), 14)
    a = unit(v3(0, -0.72, 0.70))
    arm = np.stack([v3(1, 0, 0), a, np.cross(v3(1, 0, 0), a)], 1)
    c = v3(x - 0.0290, drum, 0.004)
    put("crank", steel, c + a * 0.030, (0.0055, 0.0430, 0.0120), 0.004, arm, taper=0.80)
    rivet(c + v3(-0.0050, 0, 0), (-1, 0, 0), 0.0090)
    e = c + a * 0.062
    turned("crank_handle", light, [(0.0005, 0.0040), (0.0150, 0.0045), (0.0172, 0.0080), (0.0172, 0.0560), (0.0150, 0.0600), (0.0005, 0.0605)], e, (-1, 0, 0), 12)
    # Steel limbs, their sockets and the rope between them.
    for s in (1, -1):
        put("limb_socket", steel, (0.0300 * s, limb, 0.000), (0.0125, 0.0250, 0.0190), 0.005)
        q = np.array([(0.030, limb), (0.070, limb - 0.006), (0.110, limb - 0.028), (0.140, string + 0.022), (span, string)])
        p = spline(q, np.linspace(0, 1, 9))
        k = np.linspace(0, 1, 9)
        F.add("limb", "bow", steel, *sweep(F.wp(np.column_stack([p[:, 0] * s, p[:, 1], 0 * p[:, 0]])), bar(0.0300, 0.0240, 0.25), W[:, 2], scale=np.stack([1 - 0.35 * k, 1 - 0.15 * k], 1), crease=40))
        turned("limb_knob", steel, [(0.0005, -0.0165), (0.0135, -0.0160), (0.0150, -0.0120), (0.0150, 0.0120), (0.0135, 0.0160), (0.0005, 0.0165)], (span * s, string, 0), (0, 0, 1), 14, region="bow")
    xs = np.concatenate([np.linspace(-span, -0.02, 6), [0.0], np.linspace(0.02, span, 6)])
    F.add("string", "string", rope, *sweep(F.wp(np.column_stack([xs, 0 * xs + string, np.interp(np.abs(xs), [0, 0.03, span], [rail - 0.002, rail - 0.002, 0.0])])), round_profile(6) * 0.0048, W[:, 2], crease=80), ao=0.0)
