"""Detailed duel model of the river raider, a broad green axe fighter. See build_duel_rigs.py for how to run it."""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403

args = sys.argv[sys.argv.index("--") + 1:]
RIG = {k: (np.array(v["pos"]), np.array(v["rot"])) for k, v in json.load(open(args[0])).items()}
M = Model()
M.material("Skin", [1, 1, 1], 0.0, 0.58, texture="raider_face.png", glow=0.05)
M.material("Fur", [1, 1, 1], 0.0, 0.85, texture="raider_fur.png", glow=0.05)
M.material("Leather", [0.130, 0.050, 0.030], 0.0, 0.58)
M.material("Tan", [0.300, 0.115, 0.045], 0.0, 0.62)
M.material("Ochre", [0.480, 0.215, 0.070], 0.0, 0.62)
M.material("Trousers", [0.040, 0.016, 0.011], 0.0, 0.85)
M.material("Boot", [0.150, 0.048, 0.020], 0.0, 0.60)
M.material("Sole", [0.040, 0.030, 0.028], 0.0, 0.80)
M.material("Red", [0.62, 0.045, 0.05], 0.0, 0.62)
M.material("Ivory", [0.88, 0.74, 0.50], 0.0, 0.40)
M.material("Steel", [0.56, 0.58, 0.64], 0.80, 0.30)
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


# ---------------------------------------------------------------- head

def head_field(q):
    p = mirror(q)
    d = ball(p, (0, 0.945, -0.004), (0.098, 0.088, 0.104))
    # A heavy jaw that juts forward, wider than the brow.
    d = join(d, ball(p, (0, 0.862, 0.034), (0.094, 0.056, 0.088)), 0.030)
    d = join(d, ball(p, (0.052, 0.852, 0.062), (0.050, 0.044, 0.056)), 0.024)
    d = join(d, ball(p, (0, 0.838, 0.096), (0.046, 0.030, 0.036)), 0.024)
    # Flat face, deep sockets under a strong brow.
    d = join(d, box(p, (0, 0.925, 0.070), (0.068, 0.034, 0.034), 0.026), 0.026)
    d = carve(d, ball(p, (0.042, 0.936, 0.140), (0.032, 0.017, 0.036)), 0.014)
    d = join(d, chain(p, [v3(0.010, 0.953, 0.108), v3(0.042, 0.963, 0.104), v3(0.074, 0.962, 0.078)], [0.0095, 0.0105, 0.0070], 0.004), 0.012)
    # Broad nose.
    d = join(d, chain(p, [v3(0, 0.945, 0.106), v3(0, 0.918, 0.126)], [0.0110, 0.0160], 0.004), 0.012)
    d = join(d, ball(p, (0.0165, 0.9125, 0.1180), (0.0130, 0.0100, 0.0130)), 0.008)
    # Lower lip pushed up over the upper one.
    lip = chain(p, [v3(0, 0.8720, 0.1290), v3(0.028, 0.8700, 0.1230), v3(0.062, 0.8580, 0.0980)], [0.0110, 0.0110, 0.0070], 0.004)
    d = join(d, lip, 0.010)
    d = carve(d, chain(p, [v3(0, 0.8845, 0.1400), v3(0.028, 0.8830, 0.1330), v3(0.064, 0.8700, 0.1050)], [0.0036, 0.0036, 0.0020], 0.003), 0.004)
    # Cheekbones.
    d = join(d, ball(p, (0.066, 0.908, 0.066), (0.026, 0.018, 0.030)), 0.018)
    return d


P, N = field_mesh(head_field, (-0.125, 0.775, -0.125), (0.125, 1.045, 0.16), 0.0030, 2700)
c = P.mean(1)
hidden = (c[:, 1] > 0.985) & (c[:, 2] < 0.2)
skin("head", "head", P[~hidden], N[~hidden], True, ao=0.75)

# Pointed ears, cupped towards the front.
for s in (1, -1):
    axis = unit(v3(0.80 * s, 0.46, -0.30))
    front = unit(v3(0.25 * s, 0.0, 1.0) - axis * (v3(0.25 * s, 0, 1.0) @ axis))
    up = np.cross(front, axis) * s
    G = []
    for k in np.linspace(0, 1, 9):
        half = 0.030 * (0.55 + 0.55 * math.sin(math.pi * min(1, 0.18 + k * 0.62))) * (1 - k ** 2.6) + 0.0008
        m = v3(0.086 * s, 0.925, -0.004) + axis * 0.088 * k + up * 0.010 * math.sin(math.pi * k * 0.5)
        u = np.linspace(-1, 1, 7)
        G.append(m + up * (u * half)[:, None] - front * (0.016 * (1 - u ** 2) * (1 - 0.6 * k))[:, None])
    G = np.array(G)
    P, N = sheet(G, 0.0075, center=G.mean((0, 1)) - front * 0.05, crease=75)
    skin("ear", "head", P, N, col=np.broadcast_to(np.array([0.95, 0.95, 0.9]), P.shape), ao=0.7)

# Brows: heavy dark wedges.
for s in (1, -1):
    def brow(q, s=s):
        p = q * v3(s, 1, 1)
        return chain(p, [v3(0.0125, 0.9490, 0.1210), v3(0.034, 0.9625, 0.1190), v3(0.058, 0.9735, 0.1040), v3(0.078, 0.9750, 0.0800)], [0.0080, 0.0098, 0.0082, 0.0024], 0.004)

    lo, hi = sorted((0.002 * s, 0.092 * s))
    P, N = field_mesh(brow, (lo, 0.935, 0.06), (hi, 0.99, 0.14), 0.0024, 240)
    M.add("brow", "head", "Trousers", P, N, col=np.ones(P.shape), ao=0.3)


def horn(name, region, pts, r, sides=8, steps=8, **extra):
    """Tusk or tooth: a round cone along a curve."""
    t = np.linspace(0, 1, steps)
    c = spline(np.array(pts, float), t)
    w = r * np.interp(t, [0, 0.35, 0.8, 1], [0.92, 1.0, 0.48, 0.05])
    M.add(name, region, "Ivory", *sweep(c, round_profile(sides), scale=np.stack([w, w], 1), crease=80), **extra)


for s in (1, -1):
    horn("tusk", "head", [(0.054 * s, 0.862, 0.106), (0.064 * s, 0.880, 0.127), (0.067 * s, 0.900, 0.134), (0.061 * s, 0.920, 0.133)], 0.0140, 8, 8, ao=0.5)
    horn("tooth", "head", [(0.031 * s, 0.872, 0.126), (0.032 * s, 0.885, 0.135), (0.031 * s, 0.896, 0.136)], 0.0066, 6, 5, ao=0.5)

# Headband with soft folds, its knot and two loose ends.
a = np.linspace(0, 2 * np.pi, 28, endpoint=False)
rows = []
for k, (y, off) in enumerate(((0.969, 0.001), (0.970, 0.0110), (0.978, 0.0130), (0.985, 0.0085), (0.992, 0.0130), (1.000, 0.0070), (1.007, 0.0085), (1.013, 0.0030), (1.011, -0.016))):
    lift = 0.004 * np.cos(a) + 0.0015 * np.sin(3 * a + k)
    p = ring(head_field, 0.976 + 0 * a, a, off, v3(0, 0, -0.004))[0]
    rows.append(np.stack([p[:, 0], y + lift, p[:, 2]], 1))
P = outward(grid_tris(np.array(rows), False, wrap_u=True), v3(0, 0.985, 0))
M.add("headband", "head", "Red", P, corner_normals(P, 70), ao=0.7)
KNOT = v3(0, 0.990, -0.124)


def knot(p):
    d = ball(p, KNOT, (0.018, 0.017, 0.014))
    for s in (1, -1):
        d = join(d, ball(p, KNOT + v3(0.024 * s, 0.004, 0.003), (0.018, 0.015, 0.011)), 0.004)
    return d


M.add("headband_knot", "head", "Red", *field_mesh(knot, KNOT - 0.05, KNOT + 0.05, 0.0035, 220))
for i, s in enumerate((1, -1)):
    line = np.array([KNOT + v3(0.006 * s, -0.004, -0.006), v3(0.028 * s, 0.930, -0.166), v3(0.046 * s, 0.862, -0.206), v3(0.058 * s, 0.792, -0.226)])
    M.guides[f"bandana{i}"] = line
    t = np.linspace(0, 1, 9)
    mid = spline(line, t)
    half = np.interp(t, [0, 0.25, 0.9, 1], [0.010, 0.018, 0.030, 0.030])
    u = np.linspace(-1, 1, 5)
    G = np.array([m + v3(1, 0, 0) * (u * h)[:, None] + v3(0, 0, 1) * (0.005 * np.cos(u * 3.4 + 0.6))[:, None] + v3(0, 1, 0) * (0.020 * s * u * (k > 0.95))[:, None] for m, h, k in zip(mid, half, t)])
    M.add("headband_tail", f"dyn:bandana{i}", "Red", *sheet(G, 0.005, crease=70, center=v3(0, 0.90, 0)))

# Dark hair: a cap combed up to the topknot, strands at the temples and the nape.
HAIR_TINT = v3(0.30, 0.17, 0.13)
TOP = v3(0, 1.038, -0.030)
hair = Clumps(blend=0.0035, strips=8, groove=0.12)
for i in range(15):
    q = 2 * np.pi * i / 15
    base, n = ring(head_field, 1.006, np.array([q]), 0.004, v3(0, 0, -0.004))
    b = base[0]
    hair.add([b - v3(0, 0.012, 0), b * [0.78, 1, 0.80] + v3(0, 0.019, -0.004), TOP + v3(0.026 * math.sin(q), -0.004, 0.026 * math.cos(q))], 0.026, 0.011, v3(0, 0.93, -0.01), strip=int(rng.integers(4)), root=0.45, belly=0.4, steps=8, taper=(0.9, 0.75))
for s in (1, -1):
    hair.add([(0.092 * s, 0.972, 0.036), (0.099 * s, 0.940, 0.034), (0.096 * s, 0.908, 0.036), (0.090 * s, 0.884, 0.042)], 0.013, 0.007, v3(0, 0.93, 0), strip=1, steps=9)
    for k, (x, z, y1, out) in enumerate(((0.092, -0.052, 0.850, 0.030), (0.078, -0.078, 0.842, 0.022), (0.052, -0.098, 0.838, 0.012), (0.018, -0.106, 0.834, 0.006))):
        hair.add([(x * s, 0.975, z), (x * 1.08 * s, 0.925, z * 1.08), (x * 1.08 * s, 0.880, z * 1.06), ((x + out) * s, y1, z * 1.10)], 0.021, 0.012, v3(0, 0.92, 0), strip=k, steps=9)
P, N = field_mesh(hair.field(lambda p: common(ball(p, (0, 0.952, -0.010), (0.095, 0.092, 0.100)), 0.990 - p[..., 1], 0.006)), (-0.15, 0.82, -0.15), (0.15, 1.065, 0.13), 0.0036, 1160)
inside = head_field(P.mean(1)) < -0.002
M.add("hair", "head", "Fur", P[~inside], N[~inside], hair.uv(P[~inside]), np.broadcast_to(HAIR_TINT, P[~inside].shape), ao=0.8)
tuft = Clumps(blend=0.003, strips=8, groove=0.12)
for q, up, out, drop in ((80, 0.088, 0.058, 0.020), (40, 0.104, 0.036, 0.004), (0, 0.098, 0.030, 0.012), (-50, 0.106, 0.034, 0.002), (-85, 0.092, 0.060, 0.018), (-110, 0.066, 0.072, 0.040), (150, 0.090, 0.060, 0.022), (180, 0.070, 0.084, 0.046), (215, 0.096, 0.058, 0.020)):
    d = v3(math.sin(D(q)), 0, math.cos(D(q)))
    tuft.add([TOP + d * 0.008, TOP + d * (0.012 + out * 0.10) + v3(0, up * 0.55, 0), TOP + d * (0.008 + out * 0.60) + v3(0, up * 0.98, 0), TOP + d * (0.010 + out * 0.95) + v3(0, up - drop * 0.35, 0), TOP + d * (0.014 + out * 1.18) + v3(0, up - drop - 0.012, 0)],
             0.0195, 0.0125, TOP + v3(0, 0.03, 0) - d * 0.05, strip=int(rng.integers(4)), root=0.7, steps=12, taper=(0.72, 0.34), belly=0.42)
P, N = field_mesh(tuft.field(), TOP + v3(-0.14, -0.01, -0.16), TOP + v3(0.12, 0.13, 0.08), 0.0034, 980)
M.add("topknot", "head", "Fur", P, N, tuft.uv(P), np.broadcast_to(HAIR_TINT, P.shape), ao=0.8)
q = np.linspace(0, 2 * np.pi, 14, endpoint=False)
for y, r in ((-0.008, 0.0300), (0.004, 0.0300), (0.016, 0.0290)):
    M.add("topknot_tie", "head", "Ochre", *sweep(TOP + np.stack([np.sin(q) * r, 0 * q + y, np.cos(q) * r], 1), round_profile(6) * [0.0072, 0.0060], v3(0, 1, 0), closed=True, crease=70), col=None)


# ---------------------------------------------------------------- trunk

def trunk(q):
    p = mirror(q)
    d = ball(p, (0, 0.566, 0.036), (0.212, 0.140, 0.178))
    d = join(d, ball(p, (0, 0.690, -0.018), (0.205, 0.105, 0.128)), 0.05)
    d = join(d, bone(p, v3(0, 0.742, -0.020), v3(0.200, 0.728, -0.010), 0.092, 0.082), 0.04)
    d = join(d, ball(p, (0.088, 0.692, 0.060), (0.092, 0.058, 0.056)), 0.022)
    d = join(d, ball(p, (0, 0.470, -0.004), (0.180, 0.070, 0.140)), 0.04)
    d = join(d, bone(p, v3(0, 0.740, 0.000), v3(0, 0.850, 0.010), 0.086, 0.080), 0.03)
    # Shoulder blades and the groove of the spine.
    d = join(d, ball(p, (0.092, 0.680, -0.098), (0.070, 0.070, 0.040)), 0.03)
    return carve(d, ball(p, (0, 0.546, 0.216), (0.010, 0.011, 0.018)), 0.008)


P, N = field_mesh(trunk, (-0.30, 0.43, -0.20), (0.30, 0.86, 0.23), 0.0060, 1800)
hide = P.mean(1)[:, 1] < 0.452
skin("trunk", "torso", P[~hide], N[~hide])


def strap(name, pts, w=0.042, h=0.0075, n=20, mat="Leather", region="torso", off=0.002):
    """Leather strap over the trunk through (angle, height) points, with stitched-looking raised edges."""
    q = spline(np.array(pts, float), np.linspace(0, 1, n))
    p, nn = ring(trunk, q[:, 1], np.radians(q[:, 0]), off, v3(0, 0, 0.0))
    prof = np.array([[w / 2, -0.004], [w / 2, h], [w / 2 - 0.004, h * 1.25], [w / 2 - 0.008, h * 0.85], [-w / 2 + 0.008, h * 0.85], [-w / 2 + 0.004, h * 1.25], [-w / 2, h], [-w / 2, -0.004]])
    M.add(name, region, mat, *sweep(p, prof, nn, crease=40))
    return p, nn


strap("harness_front", [(-112, 0.500), (-88, 0.548), (-52, 0.612), (-24, 0.642), (0, 0.650), (24, 0.642), (52, 0.612), (88, 0.548), (112, 0.500)], 0.044, n=31)
for s in (1, -1):
    p, n = strap("harness_strap", [(34 * s, 0.655), (36 * s, 0.700), (40 * s, 0.752), (52 * s, 0.790)], 0.042, n=10)
    c, nn = ring(trunk, np.array([0.722]), np.array([D(37 * s)]), 0.010)
    c, nn = c[0], nn[0]
    x = unit(np.cross(v3(0, 1, 0), nn))
    y = np.cross(nn, x)
    loop = np.array([c + x * (ax * 0.0290) + y * (ay * 0.0215) for ax, ay in ((-1, -0.7), (-0.75, -1), (0.75, -1), (1, -0.7), (1, 0.7), (0.75, 1), (-0.75, 1), (-1, 0.7))])
    M.add("buckle", "torso", "Steel", *sweep(loop, round_profile(6) * 0.0052, nn, closed=True, crease=50))
    M.add("buckle_pin", "torso", "Steel", *sweep(np.array([c + y * 0.021, c + nn * 0.004, c - y * 0.021]), half_round(0.0065, 0.004, 4), nn))
    # The back: two straps cross under the fur.
    strap("harness_back", [(130 * s, 0.790), (152 * s, 0.735), (180 * s, 0.650), (212 * s, 0.565), (240 * s, 0.505)], 0.044, n=17, off=0.002 + 0.004 * (s > 0))
c, nn = ring(trunk, np.array([0.650]), np.array([D(180)]), 0.015)
studs("back_stud", "torso", c, nn, 0.0155, 0.010)
c, nn = ring(trunk, np.array([0.533, 0.533]), np.array([D(132), D(-132)]), 0.010)
studs("back_stud", "torso", c, nn, 0.0135, 0.009)

# Necklace: cord, bead sleeves and three fangs.
q = np.linspace(-62, 62, 15)
y = 0.798 - 0.074 * np.cos(np.radians(q * 1.35)).clip(0, 1) ** 0.9
cord, nn = ring(trunk, y, np.radians(q), 0.008)
M.add("necklace", "torso", "Leather", *sweep(cord, round_profile(6) * 0.0072, nn, crease=70))
for q, ln, r in ((0, 0.092, 0.0185), (21, 0.062, 0.0140), (-21, 0.062, 0.0140)):
    p, n = ring(trunk, np.array([0.798 - 0.074 * math.cos(D(q * 1.35)) ** 0.9]), np.array([D(q)]), 0.012)
    p, n = p[0], n[0]
    M.add("bead", "torso", "Tan", *sweep(np.array([p + v3(-0.011, 0, 0), p + v3(0.011, 0, 0)]), round_profile(8) * 0.0115, n, crease=50))
    horn("fang", "torso", [p + v3(0, -0.004, 0.002), p + v3(0, -ln * 0.45, 0.012), p + v3(0.002, -ln, 0.004)], r, 8, 7)


# ---------------------------------------------------------------- fur

LEATHER_AX = {}


def tuft_row(fur, c, radii, frame, lat0, lat1, count, w, h, flick, phase=0.0, arc=(0, 360), length=1.0):
    """A ring of fur tufts combed away from the axis of an ellipsoid."""
    ax, out, fwd = frame
    step = (arc[1] - arc[0]) / count
    for i in range(count):
        phi = arc[0] + step * (i + 0.5 + phase) + rng.uniform(-4, 4)
        turn = rng.uniform(-9, 9)
        l1 = lat1 + rng.uniform(-6, 6)
        pts = []
        for k, lift in ((0.0, 0.0), (0.4, h), (0.75, h * 1.1), (1.0, h * 0.8 + flick * rng.uniform(0.5, 1.1))):
            t, f = D(lat0 + (l1 - lat0) * k), D(phi + turn * k)
            d = ax * math.cos(t) + (out * math.cos(f) + fwd * math.sin(f)) * math.sin(t)
            pts.append(c + d * (radii + lift))
        fur.add(np.array(pts), w * rng.uniform(0.85, 1.15), w * 0.52, c, strip=int(rng.integers(8)), steps=9, root=0.6, grooves=1.5)


for s, tag in ((1, "l"), (-1, "r")):
    sh = RIG["pauldron_" + tag][0]
    c = sh + v3(-0.006 * s, 0.018, -0.004)
    ax = unit(v3(0.58 * s, 0.81, 0.02))
    out = unit(v3(s, 0, 0) - ax * ax[0] * s)
    fwd = unit(np.cross(out, ax)) * (1 if np.cross(out, ax)[2] > 0 else -1)
    radii = v3(0.112, 0.104, 0.122)
    fur = Clumps(blend=0.004, strips=8, groove=0.14)
    pole = unit(v3(-0.50 * s, 0.86, 0.0))
    po = unit(v3(s, 0, 0) - pole * pole[0] * s)
    comb = (pole, po, v3(0, 0, 1))
    tuft_row(fur, c, radii, comb, 8, 48, 9, 0.028, 0.017, 0.006, 0.0, (-130, 130))
    tuft_row(fur, c, radii, comb, 34, 78, 10, 0.028, 0.016, 0.008, 0.5, (-120, 120))
    tuft_row(fur, c, radii, comb, 72, 116, 11, 0.027, 0.013, 0.008, 0.0, (-105, 105))
    tuft_row(fur, c, radii, comb, 98, 146, 12, 0.026, 0.010, 0.012, 0.0, (-112, 112))
    tuft_row(fur, c, radii, comb, 104, 156, 10, 0.022, 0.004, 0.010, 0.5, (-105, 105))
    base = lambda p, c=c, radii=radii, ax=ax: common(ball(p, c, radii * 1.02), 0.012 - (p - c) @ ax, 0.02)
    P, N = field_mesh(fur.field(base), c - 0.185, c + 0.185, 0.0048, 1600)
    deep = trunk(P.mean(1)) < -0.012
    M.add("pad_fur", "pauldron", "Fur", P[~deep], N[~deep], fur.uv(P[~deep]), side=tag)
    # Leather cap between the two rows, with three studs.
    ph = np.linspace(D(-84), D(84), 15)
    G = []
    for k in np.linspace(0, 1, 5):
        t = D(38 + 36 * k) + D(3.0) * np.cos(ph * 2) * k
        G.append(c + (ax * np.cos(t)[:, None] + (out * np.cos(ph)[:, None] + fwd * np.sin(ph)[:, None]) * np.sin(t)[:, None]) * (radii + 0.030 + 0.004 * math.sin(math.pi * k)))
    G = np.array(G)
    M.add("pad_leather", "pauldron", "Leather", *sheet(G, 0.007, crease=60, center=c, back=False), side=tag)
    nn = unit(G - c)
    edge = np.concatenate([G[0], G[1:-1, -1], G[-1, ::-1], G[-2:0:-1, 0]])
    M.add("pad_edge", "pauldron", "Leather", *sweep(edge, round_profile(6) * [0.0058, 0.0058], unit(edge - c), closed=True, crease=70), side=tag)
    for f in (2, 7, 12):
        studs("pad_stud", "pauldron", (G[2, f] + G[2, f]) / 2, unit(nn[2, f]), 0.0165, 0.0120, side=tag)

# Fur collar: lies around the neck, open at the throat.
fur = Clumps(blend=0.004, strips=8, groove=0.14)
BACK = D(180)
for r0, y0, r1, y1, count, w, ph in ((0.104, 0.822, 0.176, 0.768, 17, 0.030, 0.0), (0.130, 0.808, 0.212, 0.722, 17, 0.029, 0.5), (0.100, 0.836, 0.146, 0.806, 15, 0.024, 0.25)):
    for i in range(count):
        q = D(34 + (360 - 68) * (i + 0.5 + (ph if i < count - 1 else 0)) / count) + rng.uniform(-0.05, 0.05)
        back = max(0.0, -math.cos(q)) ** 1.5
        front = max(0.0, math.cos(q)) ** 1.0
        d = v3(math.sin(q), 0, math.cos(q) * 0.90)
        e = v3(0, 0, -0.018)
        fall = v3(0, -0.055 * back - 0.040 * front, 0)
        side = np.cross(v3(0, 1, 0), d) * rng.uniform(-0.02, 0.02)
        a0, a1 = e + d * r0 + v3(0, y0, 0), e + d * r1 + v3(0, y1, 0) + fall + side
        mid = (a0 + a1) / 2 + d * 0.020 + v3(0, 0.022, 0)
        fur.add(np.array([a0, (a0 + mid) / 2 + v3(0, 0.012, 0) + d * 0.004, mid, a1 + d * rng.uniform(0.0, 0.012)]), w * rng.uniform(0.88, 1.12), w * 0.55, v3(0, 0.70, -0.02), strip=int(rng.integers(8)), steps=9)


def collar_base(p):
    q = p - v3(0, 0.788, -0.022)
    r = np.sqrt(q[..., 0] ** 2 + (q[..., 2] / 0.88) ** 2)
    d = np.sqrt((r - 0.134) ** 2 + (q[..., 1] * 1.1) ** 2) - 0.038
    ang = np.abs(np.arctan2(q[..., 0], q[..., 2]))
    return np.maximum(d, (D(44) - ang) * 0.12)


P, N = field_mesh(fur.field(collar_base), (-0.27, 0.64, -0.26), (0.27, 0.90, 0.21), 0.0052, 2300)
deep = (trunk(P.mean(1)) < -0.010) | (head_field(P.mean(1)) < -0.010)
M.add("collar_fur", "chest", "Fur", P[~deep], N[~deep], fur.uv(P[~deep]))


# ---------------------------------------------------------------- arms

for s, tag in ((1, "l"), (-1, "r")):
    sh, el, wr = RIG["uarm_" + tag][0], RIG["farm_" + tag][0], RIG["hand_" + tag][0]
    ua, fa = unit(el - sh), unit(wr - el)
    L1, L2 = np.linalg.norm(el - sh), np.linalg.norm(wr - el)

    def arm(p):
        d = join(ball(p, sh - ua * 0.004, 0.082), bone(p, sh + ua * 0.02, el, 0.074, 0.060), 0.03)
        d = join(d, ball(p, sh + ua * L1 * 0.62 + v3(0, 0.0, 0.016), (0.060, 0.062, 0.062)), 0.03)
        d = join(d, chain(p, [el, el + fa * L2 * 0.35, el + fa * L2 * 0.92], [0.055, 0.058, 0.045], 0.02), 0.022)
        return d

    lo, hi = np.minimum(np.minimum(sh, el), wr) - 0.10, np.maximum(np.maximum(sh, el), wr) + 0.10
    P, N = field_mesh(arm, lo, hi, 0.0055, 800)
    skin("arm", "sleeve", P, N, side=tag)

    def around(center, axis, count, off, wave=0.0):
        """Ring on the arm across `axis`."""
        x = unit(np.cross(axis, v3(0, 0, 1)))
        y = np.cross(axis, x)
        q = np.linspace(0, 2 * np.pi, count, endpoint=False)
        way = x * np.cos(q)[:, None] + y * np.sin(q)[:, None]
        p, _ = reach(arm, np.broadcast_to(center, way.shape), way, 0.14)
        far = np.linalg.norm(p - center, axis=1)
        p = center + way * np.minimum(far, np.median(far) * 1.12)[:, None]  # rays through the bent elbow stop at the arm
        return p + way * off + axis * (wave * np.sin(2 * q + 1))[:, None], way

    # Red wrap around the upper arm.
    rows, prof = [], ((-0.026, -0.002), (-0.024, 0.0065), (-0.014, 0.0090), (-0.007, 0.0055), (0.001, 0.0095), (0.010, 0.0055), (0.018, 0.0085), (0.026, 0.0055), (0.027, -0.002))
    for h, off in prof:
        rows.append(around(sh + ua * (L1 * 0.66 + h), ua, 20, off, 0.003)[0])
    P = outward(grid_tris(np.array(rows), False, wrap_u=True), sh + ua * L1 * 0.66)
    M.add("arm_wrap", "uarm", "Red", P, corner_normals(P, 75), side=tag)
    # Studded bracer.
    rows = []
    mid = el + fa * L2 * 0.66
    for h, off in ((-0.030, -0.003), (-0.030, 0.0100), (-0.025, 0.0130), (-0.020, 0.0095), (0.020, 0.0095), (0.025, 0.0130), (0.030, 0.0100), (0.030, -0.003)):
        rows.append(around(mid + fa * h, fa, 20, off)[0])
    P = outward(grid_tris(np.array(rows), False, wrap_u=True), mid)
    M.add("bracer", "farm", "Leather", P, corner_normals(P, 40), side=tag)
    p, n = around(mid, fa, 6, 0.009)
    studs("bracer_stud", "farm", p, n, 0.0130, 0.0095, side=tag)

    # Fists. In the resting pose both close around a haft that points where the axe points.
    R = RIG["weapon"][1]
    H = np.stack([-R[:, 2], R[:, 1], R[:, 0]], 1)
    m = v3(-s, 1, 1)
    b = (-fa * 0.046) @ H * m
    b = unit(b * [1, 0.35, 1]) * np.linalg.norm(b)  # the arm meets the hand from behind, not through the thumb
    P, N = field_mesh(lambda p: big_fist((p - wr) @ H * m * 1.025, b, 0.020, tag == "l"), wr - 0.115, wr + 0.115, 0.0030, 1350)
    skin("fist", "hand", P, N, side=tag, ao=0.9)


# ---------------------------------------------------------------- waist: sash, buckle, hip plates, torn ends

a = np.linspace(0, 2 * np.pi, 34, endpoint=False)
rows = []
for k, (y, off) in enumerate(((0.440, -0.002), (0.441, 0.016), (0.454, 0.022), (0.463, 0.016), (0.473, 0.024), (0.483, 0.017), (0.494, 0.022), (0.506, 0.013), (0.508, -0.004))):
    rows.append(ring(trunk, y + 0.003 * np.sin(2 * a + 0.8 * k), a, off)[0])
P = outward(grid_tris(np.array(rows), False, wrap_u=True), v3(0, 0.47, 0))
M.add("sash", "torso", "Red", P, corner_normals(P, 70))

BZ = ring(trunk, np.array([0.476]), np.array([0.0]), 0.030)[0][0][2]
c = v3(0, 0.474, BZ)
corners = []
for cx, cy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
    for k in (-0.6, 0, 0.6):
        g = math.atan2(cy, cx) + k
        corners.append(c + v3(cx * 0.042 + 0.009 * math.cos(g), cy * 0.036 + 0.009 * math.sin(g), 0))
M.add("belt_buckle", "torso", "Steel", *sweep(np.array(corners), bar(0.0165, 0.0110, 0.3, 1.0), v3(0, 0, 1), closed=True, crease=35))
G = np.array([[c + v3(x, y, 0.0045) for x in np.linspace(-0.042, 0.042, 3)] for y in np.linspace(0.036, -0.036, 3)])
M.add("belt_plate", "torso", "Leather", *sheet(G, 0.012, back=False, center=v3(0, 0.47, 0)))
M.add("belt_pin", "torso", "Steel", *sweep(np.array([c + v3(-0.046, 0, 0.010), c + v3(-0.010, 0, 0.014), c + v3(0.004, 0, 0.009)]), half_round(0.0120, 0.0065), v3(0, 0, 1)))


def hip(y, q, off=0.0):
    f = (0.480 - y) * 0.62
    return np.stack([(0.184 + f + off) * np.sin(q), y, (0.150 + f + off) * np.cos(q)], -1)


def flap(name, region, a0, a1, y0, low, off, n=11, stud=None, **extra):
    """Leather hip panel with a raised lighter border."""
    k = np.linspace(0, 1, n)
    q = D(a0) + D(a1 - a0) * k
    G = np.array([hip(y0 + (low(k) - y0) * v, q, off + 0.006 * math.sin(math.pi * v)) for v in np.linspace(0, 1, 5)])
    M.add(name, region, "Leather", *sheet(G, 0.008, center=v3(0, 0.45, 0), crease=60), **extra)
    edge = np.concatenate([G[1:, 0], G[-1, 1:-1], G[-1:0:-1, -1]])
    inner = np.concatenate([G[1:, 1], G[-2, 1:-1], G[-1:0:-1, -2]])
    nn = unit(np.stack([edge[:, 0], 0.08 + 0 * edge[:, 0], edge[:, 2]], 1))
    M.add(name + "_edge", region, "Tan", *sweep(edge * 0.90 + inner * 0.10, bar(0.0150, 0.0050, 0.4, 1.4), nn, crease=50), **extra)
    if stud:
        p = hip(np.array(stud[1]), np.array(D(stud[0])), off + 0.006)
        studs(name + "_stud", region, p, unit(p * v3(1, 0, 1) + v3(0, 0.05, 0)), 0.0210, 0.0140, "Red", **extra)


flap("back_panel", "hips", 128, 232, 0.458, lambda k: 0.372 + 0 * k, 0.016, 11)
for q in (-146, 146):
    p = hip(np.array(0.396), np.array(D(q)), 0.026)
    studs("back_panel_stud", "hips", p, unit(p * v3(1, 0, 1) + v3(0, 0.05, 0)), 0.0190, 0.0130, "Red")
for s, tag in ((1, "l"), (-1, "r")):
    flap("hip_low", "tasset", 24 * s, 128 * s, 0.458, lambda k: 0.352 - 0.030 * np.sin(np.pi * (0.15 + 0.7 * k)) + 0.02 * (1 - k), 0.024, 13, (40 * s, 0.386), side=tag)
    flap("hip_top", "tasset", 46 * s, 150 * s, 0.460, lambda k: 0.418 - 0.016 * np.sin(np.pi * k), 0.037, 11, side=tag)

# Torn sash ends in front.
for name, x0, x1, y1, w in (("tabard0", -0.028, -0.052, 0.262, 0.038), ("sash0", 0.032, 0.056, 0.218, 0.038)):
    line = np.array([(x0, 0.452, BZ - 0.020), ((x0 * 2 + x1) / 3, 0.385, BZ - 0.004), ((x0 + x1 * 2) / 3, 0.315, BZ - 0.004), (x1, y1 + 0.01, BZ - 0.014)])
    M.guides[name] = line
    t = np.linspace(0, 1, 9)
    mid = spline(line, t)
    u = np.linspace(-1, 1, 7)
    half = np.interp(t, [0, 0.3, 1], [0.024, w * 0.92, w])
    tear = np.array([0.000, 0.026, 0.006, 0.034, 0.004, 0.020, -0.018]) * (1 if name == "sash0" else 1)
    tear = tear if name == "sash0" else tear[::-1]
    G = np.array([m + v3(1, 0, 0) * (u * h)[:, None] + v3(0, 0, 1) * (0.006 * np.cos(u * 5.0 + 0.9))[:, None] + v3(0, 1, 0) * (tear * smoothstep(0.80, 1.0, k))[:, None] for m, h, k in zip(mid, half, t)])
    M.add("sash_end", "dyn:" + name, "Red", *sheet(G, 0.006, crease=70, center=v3(0, 0.36, 0)))
M.guides["sash1"] = np.array([RIG[f"dyn_sash1_{i}"][0] for i in range(3)])


# ---------------------------------------------------------------- legs

def trousers(q):
    p = mirror(q)
    d = ball(p, (0, 0.462, -0.004), (0.164, 0.060, 0.126))
    leg = chain(p, [v3(0.116, 0.440, -0.006), v3(0.136, 0.350, 0.004), v3(0.138, 0.270, 0.006), v3(0.138, 0.190, 0.000)], [0.074, 0.086, 0.082, 0.066], 0.03)
    k = np.clip(1 - np.abs(p[..., 1] - 0.285) / 0.055, 0, 1)
    leg = leg - 0.0045 * k * np.sin((p[..., 1] + 0.14 * p[..., 0] + 0.010 * np.sin(p[..., 2] * 50)) * 2 * np.pi / 0.032)
    return join(d, leg, 0.022)


P, N = field_mesh(trousers, (-0.26, 0.18, -0.16), (0.26, 0.53, 0.16), 0.0065, 1100)
for s, tag in ((1, "l"), (-1, "r")):
    sel = (P.mean(1)[:, 0] > 0) == (s > 0)
    M.add("trousers", "leg", "Trousers", P[sel], N[sel], side=tag)

TURN = 9.0
for s, tag in ((1, "l"), (-1, "r")):
    kn, an = RIG["shin_" + tag][0], RIG["foot_" + tag][0]
    ground = an * v3(1, 0, 1)
    m = rot((0, 1, 0), TURN * s)
    # Two folded cuffs; the upper one is notched at the front.
    ph = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    notch = np.exp(-(np.angle(np.exp(1j * ph)) / 0.16) ** 2)
    for name, mat, prof, cut in (("cuff_top", "Boot", ((0.074, 0.226), (0.082, 0.236), (0.091, 0.236), (0.096, 0.226), (0.100, 0.190), (0.103, 0.158), (0.097, 0.154), (0.084, 0.160)), 0.045),
                                 ("cuff_low", "Boot", ((0.082, 0.165), (0.088, 0.150), (0.090, 0.128), (0.084, 0.120), (0.074, 0.124)), 0.0)):
        G = []
        for i, (r, y) in enumerate(prof):
            low = smoothstep(0.200, 0.156, y)
            G.append(ground + np.stack([np.sin(ph) * r * 0.97, y + cut * notch * low, np.cos(ph) * r * 1.03 + 0.003], -1) @ m.T)
        P = outward(grid_tris(np.array(G), False, wrap_u=True), ground + v3(0, 0.19 if cut else 0.14, 0))
        M.add(name, "shin", mat, P, corner_normals(P, 55), side=tag)

    def boot(p):
        q = (p - ground) @ m * v3(0.89, 1, 1)
        d = join(bone(q, (0, 0.066, -0.052), (0, 0.062, 0.070), 0.066, 0.066), bone(q, (0, 0.070, -0.014), (0, 0.140, -0.006), 0.070, 0.072), 0.035)
        d = join(d, ball(q, (0, 0.050, 0.094), (0.074, 0.054, 0.056)), 0.02)
        d = join(d, bone(q, (-0.050, 0.112, 0.036), (0.050, 0.112, 0.036), 0.018), 0.012)
        return common(d, 0.026 - q[..., 1], 0.006)

    M.add("boot", "boot", "Boot", *field_mesh(boot, ground + v3(-0.115, 0.01, -0.145), ground + v3(0.115, 0.22, 0.19), 0.0060, 620), side=tag)
    cap = []
    for a in np.linspace(0, 1, 6):
        g = np.linspace(-0.10, 1.10, 13) * np.pi
        r = math.cos(a * math.pi / 2 * 0.985) ** 0.9
        cap.append(np.stack([-0.0940 * np.cos(g) * r, np.maximum(0.046 - 0.014 * a + np.sin(g) * 0.0680 * r, 0.030), 0.086 + 0.014 * (1 - a) * np.sin(g) + 0.078 * math.sin(a * math.pi / 2)], -1))
    cap = np.array(cap)
    M.add("toe_cap", "foot", "Steel", *sheet(cap @ m.T + ground, 0.005, crease=60, back=False, center=ground + v3(0, 0.03, 0.08)), side=tag)
    seam = cap[0] @ m.T + ground
    M.add("toe_seam", "foot", "Steel", *sweep(seam, half_round(0.0100, 0.0045, 4), unit(cap[0] * v3(1, 1, 0) - v3(0, 0.04, 0)) @ m.T, crease=60), side=tag)
    for f in (2, 5, 7, 10):
        q0 = (cap[0, f] * 0.40 + cap[1, f] * 0.60)
        n = unit((q0 - v3(0, 0.040, 0.070)) * v3(1, 1, 0.8))
        M.add("toe_rivet", "foot", "Steel", *dome(q0 @ m.T + ground, n @ m.T, 0.0070, 0.0050, 7, 1), side=tag)
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
    ca = np.cos(a)
    out = np.stack([np.sin(a) * np.interp(ca, [-1, -0.2, 0.5, 1], [0.082, 0.085, 0.100, 0.095]), np.where(ca > 0, 0.150, 0.138) * np.sign(ca) * np.abs(ca) ** 0.75 + 0.020], 1)
    rows = np.array([[out[:, 0] * k, 0 * a + y, 0.020 + (out[:, 1] - 0.020) * k] for k, y in ((0.0, 0.0), (0.94, 0.0), (0.99, 0.006), (1.0, 0.030), (0.88, 0.038))]).transpose(0, 2, 1)
    P = outward(grid_tris(rows @ m.T + ground, False, wrap_u=True), ground + v3(0, 0.018, 0.02))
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

M.save(args[1])
