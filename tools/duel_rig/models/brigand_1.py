"""Detailed duel model of the river raider, a broad green axe fighter. See build_duel_rigs.py for how to run it."""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403
import parts_body_brigand_1 as body
from parts_tufts import tufts
from parts_orc import crease  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from skeleton import bones  # noqa: E402

if len(args) == 1:
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "brigand_1_rig.json")) as source:
        TABLE = json.load(source)
    body.stance(TABLE)
    RIG = {name: (pos, rot) for name, parent, pos, rot in bones(TABLE)}
else:
    TABLE, RIG = None, {k: (np.array(v["pos"]), np.array(v["rot"])) for k, v in json.load(open(args[0])).items()}
M = Model()
if TABLE:
    M.skeleton = TABLE
M.material("Skin", [1, 1, 1], 0.0, 0.58, texture="brigand_1_face.png", faces=4, glow=0.05)
M.material("Fur", [1, 1, 1], 0.0, 0.85, texture="raider_fur.png", glow=0.05)
M.material("Leather", [0.110, 0.037, 0.021], 0.0, 0.58)
M.material("Tan", [0.300, 0.115, 0.045], 0.0, 0.62)
M.material("Ochre", [0.480, 0.215, 0.070], 0.0, 0.62)
M.material("Trousers", [0.048, 0.018, 0.012], 0.0, 0.85)
M.material("Boot", [0.203, 0.066, 0.029], 0.0, 0.60)
M.material("Sole", [0.040, 0.030, 0.028], 0.0, 0.80)
M.material("Red", [0.63, 0.014, 0.022], 0.0, 0.62)
M.material("Ivory", [0.88, 0.74, 0.50], 0.0, 0.40)
M.material("Steel", [0.47, 0.46, 0.51], 0.80, 0.30)
M.material("Iron", [0.115, 0.100, 0.115], 0.60, 0.42)
M.material("Wood", [0.330, 0.115, 0.034], 0.0, 0.60)

FACE_LO, FACE_HI = (-0.12, 0.79), (0.12, 1.03)
D = math.radians
rng = np.random.default_rng(4)


def skin(name, region, P, N, face=False, **extra):
    uv = np.full(P.shape[:2] + (2,), 0.002)
    if face:
        f = planar_uv(P, FACE_LO, FACE_HI)
        front = N.mean(1)[:, 2] > 0.10
        uv[front] = np.clip(f[front], 0.002, 0.998)
    M.add(name, region, "Skin", P, N, uv, **extra)


def ring(f, y, a, off, center=v3(0, 0, 0), tilt=None):
    """Points around a body at height y (number or per angle); a = 0 is the front, positive to the fighter's left."""
    a = np.asarray(a, float)
    o = np.stack([0 * a + center[0], 0 * a + y, 0 * a + center[2]], -1)
    p, n = reach(f, o, np.stack([np.sin(a), 0 * a, np.cos(a)], -1))
    return p + n * (off[..., None] if np.ndim(off) else off), n


def studs(name, region, points, normals, r, h=None, mat="Steel", **extra):
    for p, n in zip(np.atleast_2d(points), np.atleast_2d(normals)):
        M.add(name, region, mat, *dome(p, n, r, h, 9, 2), **extra)


def horn(name, region, pts, r, sides=8, steps=8, **extra):
    """Tusk or tooth: a round cone along a curve."""
    t = np.linspace(0, 1, steps)
    c = spline(np.array(pts, float), t)
    w = r * np.interp(t, [0, 0.35, 0.8, 1], [0.92, 1.0, 0.48, 0.05])
    M.add(name, region, "Ivory", *sweep(c, round_profile(sides), scale=np.stack([w, w], 1), crease=80), **extra)


from head_brigand_1 import build_head  # noqa: E402
build_head(M, horn)
body.seat_head(M)

# ---------------------------------------------------------------- trunk

def trunk(q):
    p = mirror(q)
    # From the side: the belly bulges out over the belt, the upper back is round, the waist behind draws in.
    d = ball(p, (0, 0.582, 0.053), (0.199, 0.124, 0.215))
    d = join(d, ball(p, (0, 0.687, -0.012), (0.218, 0.144, 0.162)), 0.05)
    d = join(d, bone(p, v3(0, 0.770, 0.006), v3(0.227, 0.721, -0.040), 0.102, 0.091), 0.04)
    d = join(d, ball(p, (0.084, 0.710, 0.122), (0.105, 0.084, 0.083)), 0.022)
    d = join(d, ball(p, (0, 0.480, 0.016), (0.185, 0.070, 0.144)), 0.04)
    d = join(d, bone(p, v3(0, 0.747, 0.024), v3(0, 0.846, 0.064), 0.122, 0.073), 0.03)
    # Shoulder blades and the groove of the spine.
    d = join(d, ball(p, (0.092, 0.684, -0.126), (0.072, 0.074, 0.044)), 0.03)
    return d


P, N = field_mesh(trunk, (-0.30, 0.43, -0.25), (0.30, 0.97, 0.30), 0.0060, 1580)
hide = P.mean(1)[:, 1] < 0.458
skin("trunk", "torso", P[~hide], N[~hide])


def strap(name, pts, w=0.042, h=0.0075, n=20, mat="Leather", region="torso", off=0.002):
    """Leather strap over the trunk through (angle, height) points, with stitched-looking raised edges."""
    q = spline(np.array(pts, float), np.linspace(0, 1, n))
    p, nn = ring(trunk, q[:, 1], np.radians(q[:, 0]), off, v3(0, 0, 0.0))
    prof = np.array([[w / 2, -0.004], [w / 2, h], [w / 2 - 0.004, h * 1.25], [w / 2 - 0.008, h * 0.85], [-w / 2 + 0.008, h * 0.85], [-w / 2 + 0.004, h * 1.25], [-w / 2, h], [-w / 2, -0.004]])
    M.add(name, region, mat, *sweep(p, prof, nn, crease=40))
    return p, nn


strap("harness_front", [(-112, 0.500), (-88, 0.548), (-52, 0.632), (-24, 0.675), (0, 0.692), (24, 0.675), (52, 0.632), (88, 0.548), (112, 0.500)], 0.052, n=31)
for s in (1, -1):
    p, n = strap("harness_strap", [(34 * s, 0.675), (36 * s, 0.700), (40 * s, 0.752), (52 * s, 0.790)], 0.042, n=10)
    c, nn = ring(trunk, np.array([0.746]), np.array([D(37 * s)]), 0.010)
    c, nn = c[0], nn[0]
    x = unit(np.cross(v3(0, 1, 0), nn))
    y = np.cross(nn, x)
    loop = np.array([c + x * (ax * 0.0290) + y * (ay * 0.0215) for ax, ay in ((-1, -0.7), (-0.75, -1), (0.75, -1), (1, -0.7), (1, 0.7), (0.75, 1), (-0.75, 1), (-1, 0.7))])
    M.add("buckle", "torso", "Steel", *sweep(loop, round_profile(6) * 0.0052, nn, closed=True, crease=50))
    M.add("buckle_pin", "torso", "Steel", *sweep(np.array([c + y * 0.021, c + nn * 0.004, c - y * 0.021]), half_round(0.0065, 0.004, 4), nn))
    # The back: two straps cross under the fur.
    strap("harness_back", [(130 * s, 0.790), (152 * s, 0.735), (180 * s, 0.675), (212 * s, 0.565), (240 * s, 0.505)], 0.052, n=17, off=0.002 + 0.004 * (s > 0))
c, nn = ring(trunk, np.array([0.675]), np.array([D(180)]), 0.015)
studs("back_stud", "torso", c, nn, 0.0155, 0.010)
c, nn = ring(trunk, np.array([0.533, 0.533]), np.array([D(132), D(-132)]), 0.010)
studs("back_stud", "torso", c, nn, 0.0135, 0.012)

# Necklace: cord, bead sleeves and three fangs.
q = np.linspace(-62, 62, 15)
y = 0.819 - 0.066 * np.cos(np.radians(q * 1.35)).clip(0, 1) ** 0.9
cord, nn = ring(trunk, y, np.radians(q), 0.008)
M.add("necklace", "torso", "Leather", *sweep(cord, round_profile(6) * 0.0072, nn, crease=70))
for q, ln, r in ((0, 0.092, 0.0185), (21, 0.062, 0.0140), (-21, 0.062, 0.0140)):
    p, n = ring(trunk, np.array([0.819 - 0.066 * math.cos(D(q * 1.35)) ** 0.9]), np.array([D(q)]), 0.012)
    p, n = p[0], n[0]
    M.add("bead", "torso", "Tan", *sweep(np.array([p + v3(-0.011, 0, 0), p + v3(0.011, 0, 0)]), round_profile(8) * 0.0115, n, crease=50))
    low = ring(trunk, p[1] - ln * np.array([0.45, 1.0]), np.full(2, math.atan2(p[0], p[2])), r * np.array([0.60, 0.20]))[0]  # they lie on the slope of the belly
    horn("fang", "torso", [p + v3(0, -0.004, 0.002), low[0], low[1]], r, 8, 7)


# ---------------------------------------------------------------- fur

class Stand:
    """What the shared parts ask of a fighter."""

    def add(self, name, region, mat, P, N, uv=None, col=None, **k):
        M.add(name, region, mat, P, N, uv, col, **k)


FUR = dict(mat="Fur", steps=4, sides=5, thick=0.40, point=4.5, hook=-1.45)
for s, tag in ((1, "l"), (-1, "r")):
    body.shoulder(M, Stand(), studs, s, tag)

body.armhole(M)

# Fur collar: lies round the neck and on the back, open at the throat.
KEYS = [(34, (0.066, 0.800, 0.136), (0.122, 0.771, 0.170)), (62, (0.098, 0.862, 0.056), (0.202, 0.810, 0.106)), (96, (0.106, 0.887, -0.010), (0.241, 0.854, -0.034)), (138, (0.080, 0.876, -0.070), (0.174, 0.752, -0.170)), (180, (0, 0.882, -0.090), (0, 0.721, -0.174))]
KEYS += [(360 - q, tuple(v3(*i) * [-1, 1, 1]), tuple(v3(*o) * [-1, 1, 1])) for q, i, o in KEYS[-2::-1]]
tufts(Stand(), "collar_fur", KEYS, ((0.54, 0.49, 19), (0.30, 0.52, 19), (0.06, 0.48, 16), (-0.12, 0.40, 11)), w=0.0380, bulge=0.036, lift=0.013, seed=9, lean=32, longest=(180, 1.04, 30), base=0.94, region="chest", jitter=0.12, **FUR)


# ---------------------------------------------------------------- arms

for s, tag in ((1, "l"), (-1, "r")):
    sh, el, wr = RIG["uarm_" + tag][0], RIG["farm_" + tag][0], RIG["hand_" + tag][0]
    if s > 0:
        sh = v3(.244,.718,-.043)  # centre of the shoulder mass
    ua, fa = unit(el - sh), unit(wr - el)
    L1, L2 = np.linalg.norm(el - sh), np.linalg.norm(wr - el)

    def arm(p):
        d = join(ball(p, sh - ua * 0.004, 0.099), bone(p, sh + ua * 0.02, el, 0.096, 0.080), 0.03)
        d = join(d, ball(p, sh + ua * L1 * 0.62 + v3(0, 0.0, 0.016), (0.078, 0.076, 0.080)), 0.03)
        d = join(d, chain(p, [el, el + fa * L2 * 0.35, el + fa * L2 * (0.72 if s == 1 else 0.69)], [0.076, 0.085, 0.046], 0.02), 0.022)
        return d

    lo, hi = np.minimum(np.minimum(sh, el), wr) - 0.12, np.maximum(np.maximum(sh, el), wr) + 0.12
    P, N = field_mesh(arm, lo, hi, 0.0060, 600)
    skin("arm", "sleeve", P, N, side=tag)

    def around(center, axis, count, off, wave=0.0):
        """Ring on the arm across `axis`."""
        x = unit(np.cross(axis, v3(0, 0, 1)))
        y = np.cross(axis, x)
        q = np.linspace(0, 2 * np.pi, count, endpoint=False)
        way = x * np.cos(q)[:, None] + y * np.sin(q)[:, None]
        p, _ = reach(arm, np.broadcast_to(center, way.shape), way, 0.17)
        far = np.linalg.norm(p - center, axis=1)
        p = center + way * np.minimum(far, np.median(far) * 1.12)[:, None]  # rays through the bent elbow stop at the arm
        return p + way * off + axis * (wave * np.sin(2 * q + 1))[:, None], way

    # Red wrap around the upper arm.
    rows, prof = [], ((-0.034, -0.002), (-0.031, 0.0085), (-0.019, 0.0120), (-0.010, 0.0065), (0.001, 0.0125), (0.012, 0.0070), (0.023, 0.0115), (0.033, 0.0075), (0.034, -0.002))
    for h, off in prof:
        rows.append(around(sh + ua * (L1 * 0.61 + h), ua, 20, off, 0.003)[0])
    P = outward(grid_tris(np.array(rows), False, wrap_u=True), sh + ua * L1 * 0.61)
    M.add("arm_wrap", "uarm", "Red", P, corner_normals(P, 75), side=tag)
    # Studded bracer.
    rows = []
    mid = el + fa * L2 * (0.54 if s > 0 else 0.60)
    for h, off in ((-0.040, -0.003), (-0.040, 0.0140), (-0.034, 0.0175), (-0.028, 0.0140), (0.028, 0.0140), (0.034, 0.0175), (0.040, 0.0140), (0.040, -0.003)):
        rows.append(around(mid + fa * h, fa, 20, off)[0])
    P = outward(grid_tris(np.array(rows), False, wrap_u=True), mid)
    M.add("bracer", "farm", "Leather", P, corner_normals(P, 40), side=tag)
    p, n = around(mid, fa, 6, 0.012)
    studs("bracer_stud", "farm", p, n, 0.0170, 0.0120, side=tag)

    # Fists. Turn the free knuckles outward and cut the shaft channel through the axe hand.
    R = RIG["weapon"][1]
    H = np.stack([-R[:, 2], R[:, 1], R[:, 0]], 1)
    m = v3(-s, 1, 1)
    if tag == "l":
        H = rot((0, 1, 0), 79) @ rot((1, 0, 0), 24) @ H
    b = (-fa * 0.046) @ H * m
    b = unit(b * [1, 0.35, 1]) * np.linalg.norm(b)  # the arm meets the hand from behind, not through the thumb
    def fist(p):
        local = (p - wr) @ H * m
        if tag == "l":
            return body.fist_field(local * .722, b, .020, True)
        grip = np.hypot(local[..., 0], local[..., 2]) - .021
        return carve(body.fist_field(local * .808, b, .020), grip, .002)

    P, N = field_mesh(fist, wr - .130, wr + .130, .0030, 1280)
    tint = crease(fist, P, N, .006, .75)
    if tag == "l":
        P[..., 1] -= .046 * smoothstep(.51, .40, P[..., 1])
        P[..., 0] += .047 * smoothstep(.51, .40, P[..., 1])
        P[..., 2] -= .018 * smoothstep(.51, .40, P[..., 1])
    # Tuck the wrist below the turned leather edge.
    along = (P - wr) @ fa
    radial = P - wr - along[..., None] * fa
    P = P - radial * ((.28 if tag == "l" else .06) * smoothstep(-.024, -.064, along))[..., None]
    N = corner_normals(P, 75)
    skin("fist", "hand", P, N, side=tag, col=tint, ao=0.9)


# ---------------------------------------------------------------- waist: sash, buckle, hip plates, torn ends

body.sash(M)
BZ = .235
c = v3(0, 0.467, BZ)
corners = []
for cx, cy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
    for k in (-0.6, 0, 0.6):
        g = math.atan2(cy, cx) + k
        corners.append(c + v3(cx * 0.042 + 0.009 * math.cos(g), cy * 0.036 + 0.009 * math.sin(g), 0))
M.add("belt_buckle", "torso", "Steel", *sweep(np.array(corners), bar(0.0165, 0.0110, 0.3, 1.0), v3(0, 0, 1), closed=True, crease=35))
G = np.array([[c + v3(x, y, 0.0045) for x in np.linspace(-0.042, 0.042, 3)] for y in np.linspace(0.036, -0.036, 3)])
M.add("belt_plate", "torso", "Leather", *sheet(G, 0.012, back=False, center=v3(0, 0.47, 0)))
M.add("belt_pin", "torso", "Steel", *sweep(np.array([c + v3(-0.046, 0, 0.010), c + v3(-0.010, 0, 0.014), c + v3(0.004, 0, 0.012)]), half_round(0.0120, 0.0065), v3(0, 0, 1)))


def hip(y, q, off=0.0):
    f = 0.480 - y  # wide over the hips, but close to the thighs in front and behind
    return np.stack([(0.170 + f * 0.46 + off) * np.sin(q), y, (0.149 + f * 0.14 + off) * np.cos(q) * (1 + .18 * np.sin(q)**2) + 0.006], -1)


def flap(name, region, a0, a1, y0, low, off, n=11, stud=None, **extra):
    """Leather hip panel with a raised border. a0, a1: its two edges in degrees as (at the belt, at the hem)."""
    k = np.linspace(0, 1, n)
    G = []
    for v in np.linspace(0, 1, 6):
        p, r = (D(e[0] + (e[1] - e[0]) * v ** 0.8) for e in (a0, a1))
        q = p + (r - p) * k
        G.append(hip(y0 + (low(k) - y0) * v, q, off + 0.009 * math.sin(math.pi * v) - .020 * (1-v)**4))
    G = np.array(G)
    M.add(name, region, "Leather", *sheet(G, 0.010, center=v3(0, 0.45, 0), crease=60), **extra)
    edge = np.concatenate([G[:, 0], G[-1, 1:-1], G[::-1, -1]])
    inner = np.concatenate([G[:, 1], G[-2, 1:-1], G[::-1, -2]])
    nn = unit(np.stack([edge[:, 0], 0.08 + 0 * edge[:, 0], edge[:, 2]], 1))
    M.add(name + "_edge", region, "Tan", *sweep(edge * 0.88 + inner * 0.12, bar(0.0190, 0.0070, 0.4, 1.2), nn, crease=50), **extra)
    if stud:
        p = hip(np.array(stud[1]), np.array(D(stud[0])), off + 0.013)
        studs(name + "_stud", region, p, unit(p * v3(1, 0, 1) + v3(0, 0.05, 0)), 0.0200, 0.0140, "Red", **extra)


flap("back_panel", "robe", (128, 133), (232, 227), 0.470, lambda k: 0.383 + 0 * k, 0.012, 9)
for s, tag in ((1, "l"), (-1, "r")):
    # The lower plate reaches from beside the buckle to the back, its edges run outwards from the belt; the upper one lies on its side.
    flap("hip_low", "robe", (14 * s, 26 * s), (163 * s, 141 * s), 0.492, lambda k: 0.334 - 0.012 * np.sin(np.pi * k) + 0.006 * (2 * k - 1) ** 2, 0.021, 15, (40 * s, 0.384), side=tag)
    p = hip(np.array(0.384), np.array(D(140 * s)), 0.032)
    studs("hip_low_stud", "robe", p, unit(p * v3(1, 0, 1) + v3(0, 0.05, 0)), 0.0200, 0.0140, "Red", side=tag)
    flap("hip_top", "robe", (34 * s, 66 * s), (147 * s, 116 * s), 0.480, lambda k: 0.404 - 0.012 * np.sin(np.pi * k), 0.033, 9, side=tag)

body.fit_panels(M)

# Torn sash ends in front.
for name, x0, x1, y1, w in (("tabard0", -0.028, -0.052, 0.262, 0.038), ("sash0", 0.032, 0.035, 0.229, 0.032)):
    line = np.array([(x0, 0.452, BZ - 0.027), ((x0 * 2 + x1) / 3, 0.378, BZ - 0.019), ((x0 + x1 * 2) / 3, 0.315, BZ - 0.011), (x1, y1 + 0.01, BZ - 0.012)])
    M.guides[name] = line
    if TABLE:
        TABLE['chains'][name][2] = line[[0,2,3]].tolist()
    t = np.linspace(0, 1, 9)
    mid = spline(line, t)
    u = np.linspace(-1, 1, 7)
    half = np.interp(t, [0, 0.3, 1], [0.024, w * 0.92, w])
    tear = np.array([0.000, 0.026, 0.006, 0.034, 0.004, 0.020, -0.018]) * (1 if name == "sash0" else 1)
    tear = tear if name == "sash0" else tear[::-1]
    G = np.array([m + v3(1, 0, 0) * (u * h)[:, None] + v3(0, 0, 1) * ((.008 + .007*k) * np.cos(u * 4.1 + k * .7) - np.sign(x0)*u*.014)[:, None] + v3(0, 1, 0) * (tear * smoothstep(0.80, 1.0, k))[:, None] for m, h, k in zip(mid, half, t)])
    M.add("sash_end", "dyn:" + name, "Red", *sheet(G, 0.006, crease=70, center=v3(0, 0.36, 0)))
M.guides["sash1"] = np.array([RIG[f"dyn_sash1_{i}"][0] for i in range(3)])


# ---------------------------------------------------------------- legs

for s, tag in ((1, "l"), (-1, "r")):
    body.trousers(M, s, tag)

TURN = 2.0
BIG = v3(1.10, 1.02, 1.11)  # the heavy boots of the drawing
for s, tag in ((1, "l"), (-1, "r")):
    kn, an = RIG["shin_" + tag][0], RIG["foot_" + tag][0]
    ground = an * v3(1, 0, 1)
    m = rot((0, 1, 0), TURN * s)
    # Two folded cuffs; the upper one is notched at the front.
    ph = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    notch = np.exp(-(np.angle(np.exp(1j * ph)) / 0.16) ** 2)
    for name, mat, prof, cut in (("cuff_top", "Boot", ((0.060, 0.200), (0.090, 0.238), (0.108, 0.239), (0.115, 0.228), (0.121, 0.190), (0.127, 0.158), (0.117, 0.150), (0.098, 0.155)), 0.045),
                                 ("cuff_low", "Boot", ((0.090, 0.166), (0.094, 0.150), (0.097, 0.139), (0.096, 0.129), (0.083, 0.131)), 0.0)):
        G = []
        for i, (r, y) in enumerate(prof):
            low = smoothstep(0.200, 0.156, y)
            G.append(ground + np.stack([np.sin(ph) * r * 0.94, y - .009 + cut * notch * low + .13 * r * np.sin(ph) * s - 0.094 * r * np.cos(ph), np.cos(ph) * r * 1.03 - 0.004], -1) @ m.T)
        P = outward(grid_tris(np.array(G), False, wrap_u=True), ground + v3(0, 0.19 if cut else 0.14, 0))
        M.add(name, "shin", mat, P, corner_normals(P, 55), col=None if cut else np.full(P.shape, 0.66), side=tag)

    def boot(p):
        q = (p - ground) @ m / BIG * v3(0.89, 1, 1)
        d = join(bone(q, (0, 0.066, -0.052), (0, 0.062, 0.070), 0.066, 0.066), bone(q, (0, 0.070, -0.014), (0, 0.140, -0.006), 0.070, 0.072), 0.035)
        d = join(d, ball(q, (0, 0.046, 0.090), (0.070, 0.048, 0.052)), 0.02)
        d = join(d, bone(q, (-0.046, 0.106, 0.026), (0.046, 0.106, 0.026), 0.018), 0.012)
        return common(d, 0.026 - q[..., 1], 0.006)

    P, N = field_mesh(boot, ground + v3(-0.150, 0.01, -0.180), ground + v3(0.150, 0.24, 0.24), 0.0060, 600)
    M.add("boot", "boot", "Boot", P, N, col=np.full(P.shape, 0.66), side=tag)
    cap = []
    for a in np.linspace(0, 1, 6):
        g = np.linspace(-0.03, 1.03, 13) * np.pi
        r = math.cos(a * math.pi / 2 * 0.985) ** 0.9
        cap.append(np.stack([-0.0940 * np.cos(g) * r, np.maximum(0.046 - 0.014 * a + np.sin(g) * 0.0680 * r, 0.030), 0.086 + 0.014 * (1 - a) * np.sin(g) + 0.078 * math.sin(a * math.pi / 2)], -1))
    cap = np.array(cap) * BIG
    M.add("toe_cap", "foot", "Steel", *sheet(cap @ m.T + ground, 0.005, crease=60, back=False, center=ground + v3(0, 0.03, 0.09)), side=tag)
    seam = cap[0] @ m.T + ground
    M.add("toe_seam", "foot", "Steel", *sweep(seam, half_round(0.0100, 0.0045, 4), unit(cap[0] * v3(1, 1, 0) - v3(0, 0.04, 0)) @ m.T, crease=60), side=tag)
    for f in (2, 5, 7, 10):
        q0 = (cap[0, f] * 0.40 + cap[1, f] * 0.60)
        n = unit((q0 - v3(0, 0.040, 0.070)) * v3(1, 1, 0.8))
        M.add("toe_rivet", "foot", "Steel", *dome(q0 @ m.T + ground, n @ m.T, 0.0070, 0.0050, 7, 1), side=tag)
    a = np.linspace(0, 2 * np.pi, 28, endpoint=False)
    ca = np.cos(a)
    out = np.stack([np.sin(a) * np.interp(ca, [-1, -0.2, 0.5, 1], [0.082, 0.085, 0.100, 0.095]), np.where(ca > 0, 0.150, 0.138) * np.sign(ca) * np.abs(ca) ** 0.75 + 0.020], 1)
    rows = np.array([[out[:, 0] * k, 0 * a + y, 0.020 + (out[:, 1] - 0.020) * k] for k, y in ((0.0, 0.0), (0.94, 0.0), (0.99, 0.006), (1.0, 0.030), (0.88, 0.038))]).transpose(0, 2, 1)
    # Cut away the arch between tread and heel.
    rows[:3,:,1] += .017 * smoothstep(.037,.019,rows[:3,:,2]) * smoothstep(-.075,-.048,rows[:3,:,2])
    P = outward(grid_tris(rows * BIG @ m.T + ground, False, wrap_u=True), ground + v3(0, 0.018, 0.02))
    M.add("sole", "foot", "Sole", P, corner_normals(P, 45), side=tag)


# ---------------------------------------------------------------- axe

O, W = RIG["weapon"]


def wp(p):
    """Weapon space to model space: x across the flat, y to the head, z to the edge."""
    return O + np.asarray(p, float) @ W.T


def lathe(name, mat, rows, sides=12, squash=1.0, region="weapon", crease=45):
    q = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    G = np.array([np.stack([np.sin(q) * r, 0 * q + y, np.cos(q) * r * squash], 1) for r, y in rows])
    P = outward(grid_tris(wp(G), False, wrap_u=True), wp((0, (rows[0][1] + rows[-1][1]) / 2, 0)))
    M.add(name, region, mat, P, corner_normals(P, crease))


lathe("haft", "Wood", [(0.0195, -0.470), (0.0195, -0.20), (0.0195, 0.05), (0.0195, 0.265), (0.0165, 0.272), (0.0004, 0.272)], 12)
lathe("haft_butt", "Iron", [(0.0004, -0.496), (0.0290, -0.496), (0.0310, -0.488), (0.0265, -0.440), (0.0240, -0.434), (0.0190, -0.434)], 14)
# Red grip wrap below the hand and the tie under the head.
y = np.linspace(-0.245, -0.072, 25)
lathe("grip_wrap", "Red", [(0.0190, -0.247)] + [(0.0225 + 0.0022 * abs(math.sin(math.pi * (v + 0.245) / 0.0288)), v) for v in y] + [(0.0190, -0.070)], 10, crease=80)
lathe("head_tie", "Red", [(0.0190, 0.082), (0.0265, 0.086), (0.0280, 0.095), (0.0245, 0.102), (0.0285, 0.110), (0.0270, 0.120), (0.0190, 0.123)], 10, crease=80)
t = np.linspace(0, 1, 7)
mid = spline(np.array([(0.006, 0.100, -0.024), (0.010, 0.070, -0.046), (0.006, 0.020, -0.062), (0.010, -0.030, -0.074)]), t)
u = np.linspace(-1, 1, 4)
G = np.array([p + v3(0, 0.3, 1) * (u * h)[:, None] + v3(1, 0, 0) * (0.004 * np.cos(3 * u + 4 * k))[:, None] + v3(0, 1, 0) * (np.array([0, 0.020, 0.004, -0.014]) * (k > 0.95))[:, None] for p, h, k in zip(mid, np.interp(t, [0, 1], [0.009, 0.022]), t)])
M.add("tie_end", "weapon", "Red", *sheet(wp(G), 0.0045, crease=70))
# Socket: leather over iron, with two studs on each side; the poll behind it ends in bright steel.
def block(name, mat, y0, y1, z0, z1, x, bev=0.005):
    G = []
    for z, k in ((z0, 0.0), (z0, 1.0), (z0 + bev, 1.12), (z1 - bev, 1.12), (z1, 1.0), (z1, 0.0)):
        yc, h, w = (y0 + y1) / 2, (y1 - y0) / 2 * min(k, 1.12), x * min(k, 1.12)
        G.append([(sx * w, yc + sy * h, z) for sx, sy in ((-1, -0.8), (-0.8, -1), (0.8, -1), (1, -0.8), (1, 0.8), (0.8, 1), (-0.8, 1), (-1, 0.8))])
    P = outward(grid_tris(wp(G), False, wrap_u=True), wp((0, (y0 + y1) / 2, (z0 + z1) / 2)))
    M.add(name, "weapon", mat, P, corner_normals(P, 35))


block("socket", "Leather", 0.132, 0.250, -0.036, 0.036, 0.0285)
block("poll", "Iron", 0.160, 0.222, -0.092, -0.030, 0.0200)
block("poll_face", "Steel", 0.154, 0.228, -0.106, -0.090, 0.0235)
for sx in (-1, 1):
    for y in (0.162, 0.220):
        studs("socket_stud", "weapon", wp((0.0300 * sx, y, 0)), W[:, 0] * sx, 0.0125, 0.0085)
# One broad blade: dark iron cheek, bright bevelled crescent.
a = np.linspace(0, 1, 15)
E = spline(np.array([(0.392, 0.098), (0.345, 0.150), (0.275, 0.190), (0.195, 0.204), (0.115, 0.188), (0.050, 0.150), (0.004, 0.100)]), a)
B = spline(np.array([(0.383, 0.096), (0.334, 0.124), (0.268, 0.150), (0.195, 0.160), (0.122, 0.149), (0.060, 0.123), (0.012, 0.098)]), a)
C = spline(np.array([(0.268, 0.070), (0.250, 0.074), (0.225, 0.076), (0.195, 0.077), (0.165, 0.076), (0.140, 0.074), (0.122, 0.070)]), a)
S = np.stack([0.236 - 0.082 * a, 0.028 + 0 * a], 1)
rows = {"cheek": [(S, 0.0150), (C, 0.0125), (C * 0.45 + B * 0.55, 0.0110), (B, 0.0090)], "blade_edge": [(B, 0.0092), (B * 0.94 + E * 0.06, 0.0098), (B * 0.5 + E * 0.5, 0.0060), (E, 0.0003)]}
for name, mat in (("cheek", "Iron"), ("blade_edge", "Steel")):
    side = np.array([np.column_stack([np.full(len(a), x), r]) for r, x in rows[name]])
    tri = [outward(grid_tris(wp(side * [q, 1, 1]), False), wp((-0.05 * q, 0.195, 0.10))) for q in (1, -1)]
    P = np.concatenate(tri)
    if name == "cheek":
        for e in (0, -1):  # close the upper and lower outline
            rim = np.stack([side[:, e], side[:, e] * [-1, 1, 1]])
            P = np.concatenate([P, outward(grid_tris(wp(rim), False), wp((0, 0.195, 0.10)))])
    M.add(name, "weapon", mat, P, corner_normals(P, 28))

M.save(args[-1])
