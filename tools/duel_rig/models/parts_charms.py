"""Charms of shamans and bone folk: small skull, teeth, soft leaves, drop pendants, staff of bones with two wooden horns round a crystal.

All in the model's space with any region; the staff in weapon space (y to the tip, z to the edge, the origin in the hand).
"""
from parts_props import turned_piece
from surfaces import *  # noqa: F401,F403


def frame(n, up=(0, 1, 0)):
    """x (to the right hand of someone who looks at the piece is -x), y up, z = n."""
    n = unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    return np.stack([np.cross(y, n), y, n], 1)


def bead(F, c, r, mat, region="chest", name="bead", sides=10, rows=6, **k):
    turned_piece(F, name, region, mat, [(r * math.sin(a), -r * math.cos(a)) for a in np.linspace(0.05, np.pi - 0.05, rows)], c, unit(v3(0.2, 1, 0.1)), sides, crease=80, **k)


def tooth(F, a, b, r, mat="Bone", region="chest", name="tooth", sides=9, belly=0.42, **k):
    """Fang or long seed from its thick end a to its tip b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.array([0.0, 0.08, 0.22, belly, 0.62, 0.80, 0.93, 1.0])
    w = np.array([0.10, 0.55, 0.88, 1.0, 0.86, 0.52, 0.20, 0.02]) * r
    turned_piece(F, name, region, mat, list(zip(w, t * np.linalg.norm(b - a))), a, b - a, sides, crease=80, **k)


def spike(F, a, b, r, mat="Bone", region="head", name="spike", sides=9, **k):
    """Carved drop: a flat thick end that runs out to a point."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    turned_piece(F, name, region, mat, [(q * r, t * np.linalg.norm(b - a)) for q, t in ((0.02, 0), (0.72, 0.015), (0.97, 0.10), (1.0, 0.20), (0.72, 0.50), (0.36, 0.80), (0.02, 1.0))], a, b - a, sides, crease=62, **k)


def soft_leaf(F, c, way, n, ln, w, mat="Leaf", region="chest", bend=0.0, turn=0.0, name="soft_leaf", steps=9, thick=0.0040, tone=None, **k):
    """Leaf with a crease along the middle, from its stalk at c. bend: share of the length its tip leans along n; turn: sideways."""
    M = frame(n, way)
    t = np.linspace(0, 1, steps)
    h = np.interp(t, [0, 0.10, 0.35, 0.60, 0.85, 1], [0.10, 0.52, 1.0, 0.86, 0.34, 0.01]) * w
    mid = np.asarray(c, float) + M[:, 1] * (t * ln)[:, None] + M[:, 2] * (bend * ln * t ** 2)[:, None] + M[:, 0] * (turn * ln * t ** 2)[:, None]
    u = np.array([-1, -0.55, 0, 0.55, 1])
    G = mid[:, None] + M[:, 0] * (h[:, None] * u)[..., None] - M[:, 2] * (((1 - np.abs(u))[None] * h[:, None]) * 0.28)[..., None]
    P, N = sheet(G, thick, center=G.mean((0, 1)) - M[:, 2] * 0.05, crease=24)
    if tone is not None:
        k["col"] = np.broadcast_to(np.array(tone, float), P.shape)
    F.add(name, region, mat, P, N, **k)


def small_skull(F, c, n, size=0.056, up=(0, 1, 0), mat="Bone", region="chest", tris=620, dark=0.16, **k):
    """Carved skull with holes for eyes and nose and four teeth. size: its height."""
    M, c = frame(n, up) * size, np.asarray(c, float)

    def holes(q):
        p = mirror(q)
        eye = ball(p, (0.205, 0.02, 0.30), (0.135, 0.150, 0.20))
        nose = bone(p, (0.030, -0.215, 0.32), (0.0, -0.130, 0.32), 0.045, 0.030)
        gap = np.minimum(box(p, (0.0, -0.460, 0.30), (0.016, 0.085, 0.16), 0.008), box(p, (0.130, -0.460, 0.26), (0.016, 0.085, 0.16), 0.008))
        return np.minimum(np.minimum(eye, nose), gap)

    def f(P_):
        q = (P_ - c) @ M / size ** 2
        d = ball(q, (0, 0.085, 0.0), (0.475, 0.405, 0.34))
        d = join(d, box(q, (0, -0.300, 0.050), (0.235, 0.190, 0.190), 0.075), 0.07)
        return carve(d, holes(q), 0.02) * size
    P, N = field_mesh(f, c - size * 0.72, c + size * 0.72, size * 0.036, tris)
    q = (P - c) @ M / size ** 2
    inside = smoothstep(0.075, 0.0, holes(q)) * (ball(q, (0, 0.085, 0.0), (0.475, 0.405, 0.34)) < -0.012)
    F.add("small_skull", region, mat, P, N, None, 1 - inside[..., None] * (1 - dark) * np.array([0.92, 1.0, 1.0]), **k)


def bone_shaft(F, y0, y1, joints, r=0.0150, knob=0.0228, mat="Bone", sides=12):
    """Bones set end to end. joints: heights where two of them meet; the lowest one ends in two knuckles at y0."""
    cuts = [y0 + knob * 0.9, *sorted(joints), y1]
    rows = []
    for i, (a, b) in enumerate(zip(cuts[:-1], cuts[1:])):
        e = min(0.030, (b - a) * 0.30)
        if i:
            rows += [(r * 0.98, a), (knob, a + e * 0.16), (knob, a + e * 0.42)]
        rows += [(r * 1.10, a + e * (1.0 if i else 0.6)), (r, (a + b) / 2), (r * 1.10, b - e), (knob, b - e * 0.42), (knob, b - e * 0.16), (r * 0.98, b)]
    rows += [(0.0005, y1 + 0.0004)]
    F.lathe("bone_shaft", mat, rows, sides, crease=50)
    c = [v3(0, y0 + knob * 0.80, s * knob * 0.72) for s in (1, -1)]
    f = lambda p: join(join(ball(p, c[0], (knob * 0.86,) * 3), ball(p, c[1], (knob * 0.86,) * 3), 0.003), bone(p, (0, y0 + knob * 0.8, 0), (0, y0 + knob * 2.4, 0), r * 1.0, r * 1.0), 0.012)
    P, N = field_mesh(f, (-0.034, y0 - 0.01, -0.046), (0.034, y0 + knob * 2.3, 0.046), 0.0030, 260)
    W = F.bones["weapon"][1]
    F.add("bone_knuckle", "weapon", mat, F.wp(P), N @ W.T)


def horned_crystal(F, y0, path, r=(0.017, 0.015, 0.012, 0.0045), gem=(0.032, 0.0, 0.070, 0.140), wood="Wood", stone="Crystal", twist=0.35, steps=17, sides=8):
    """Two wooden horns that grow from the shaft at y0 and close round a long stone. path: (sideways, height above y0) of one horn;
    gem: (half width, lower tip, widest place, upper tip), heights above y0."""
    W = F.bones["weapon"][1]
    t = np.linspace(0, 1, steps)
    for s in (1, -1):
        p = spline(np.array([(0.0, h, o * s) for o, h in path], float), t)
        p[:, 1] += y0
        p[:, 0] += s * 0.010 * np.sin(np.pi * np.clip(t * 2.0, 0, 1)) * twist / 0.35
        k = np.interp(t, np.linspace(0, 1, len(r)), r)
        F.add("horn_wood", "weapon", wood, *sweep(F.wp(p), round_profile(sides), W[:, 0], scale=k, crease=70))
    w, a, b, c = gem
    F.lathe("staff_crystal", stone, [(0.0005, y0 + a), (w * 0.62, y0 + a + (b - a) * 0.45), (w, y0 + b), (w * 0.55, y0 + b + (c - b) * 0.52), (0.0005, y0 + c)], 6, crease=6)
