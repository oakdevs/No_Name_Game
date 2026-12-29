"""Detailed duel model of Rowan, the young knight. See build_duel_rigs.py for how to run it."""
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
M.material("Skin", [1, 1, 1], 0.0, 0.62, texture="rowan_face.png", glow=0.16)
M.material("Hair", [1, 1, 1], 0.0, 0.46, texture="rowan_hair.png", glow=0.07)
M.material("Steel", [0.60, 0.64, 0.74], 0.88, 0.25)
M.material("Gold", [1.0, 0.54, 0.075], 0.45, 0.30, glow=0.06)
M.material("Cobalt", [0.014, 0.068, 0.58], 0.0, 0.70)
M.material("Navy", [0.018, 0.028, 0.075], 0.0, 0.85)
M.material("Leather", [0.150, 0.054, 0.032], 0.0, 0.55)
M.material("Boot", [0.115, 0.034, 0.018], 0.0, 0.52)

FACE_LO, FACE_HI = (-0.1, 0.77), (0.1, 0.97)
SKULL = v3(0, 0.905, -0.014)
D = math.radians


# ---------------------------------------------------------------- head

def head_field(q):
    p = mirror(q)
    d = ball(p, (0, 0.912, -0.012), (0.092, 0.100, 0.104))
    d = join(d, ball(p, (0, 0.862, 0.020), (0.074, 0.070, 0.074)), 0.030)
    d = join(d, chain(p, [v3(0.055, 0.852, 0.002), v3(0.038, 0.814, 0.030), v3(0.010, 0.795, 0.058)], [0.019, 0.017, 0.016], 0.01), 0.028)
    d = join(d, ball(p, (0, 0.794, 0.066), (0.018, 0.015, 0.018)), 0.016)
    d = join(d, ball(p, (0.046, 0.853, 0.056), (0.026, 0.020, 0.028)), 0.026)
    # The mask of the face is flatter than a ball, which keeps the painted eyes in one plane.
    d = join(d, box(p, (0, 0.885, 0.058), (0.052, 0.030, 0.030), 0.024), 0.030)
    d = carve(d, ball(p, (0.036, 0.884, 0.121), (0.030, 0.017, 0.030)), 0.014)
    d = join(d, chain(p, [v3(0.012, 0.901, 0.086), v3(0.036, 0.909, 0.082), v3(0.060, 0.906, 0.062)], [0.006, 0.0065, 0.004], 0.004), 0.014)
    # Nose: a slim bridge and a small upturned tip.
    d = join(d, chain(p, [v3(0, 0.892, 0.088), v3(0, 0.868, 0.099), v3(0, 0.8535, 0.1075)], [0.0050, 0.0050, 0.0064], 0.004), 0.011)
    d = join(d, ball(p, (0.0065, 0.8500, 0.0985), (0.0050, 0.0042, 0.0060)), 0.006)
    # Lips.
    d = join(d, ball(p, (0, 0.822, 0.074), (0.030, 0.018, 0.018)), 0.022)
    d = join(d, chain(p, [v3(0, 0.8110, 0.0915), v3(0.013, 0.8140, 0.0860)], [0.0034, 0.0020]), 0.007)
    # Ears.
    m = rot((0, 0, 1), -12) @ rot((0, 1, 0), 24)
    e = turned(p, (0.090, 0.868, -0.010), m)
    ear = ball(e, (0.090, 0.868, -0.010), (0.0085, 0.028, 0.0185))
    ear = carve(ear, ball(e, (0.099, 0.871, -0.006), (0.0075, 0.018, 0.0110)), 0.004)
    ear = join(ear, ball(e, (0.0925, 0.862, -0.001), (0.004, 0.006, 0.004)), 0.004)
    d = join(d, ear, 0.006)
    # Neck.
    return join(d, chain(p, [v3(0, 0.725, -0.020), v3(0, 0.800, -0.014)], [0.047, 0.042]), 0.016)


def skin(name, region, P, N, **extra):
    uv = planar_uv(P, FACE_LO, FACE_HI)
    uv[N.mean(1)[:, 2] < 0.05] = 0.002
    M.add(name, region, "Skin", lift(P), N, np.clip(uv, 0.002, 0.998), **extra)


LIFT = 0.014  # the head sits this much higher than on the miniature


def lift(P):
    """Raises everything above the collar; the neck stretches."""
    P = np.array(P, float)
    P[..., 1] += LIFT * smoothstep(0.745, 0.785, P[..., 1])
    return P


P, N = field_mesh(head_field, (-0.118, 0.728, -0.128), (0.118, 1.02, 0.124), 0.0026, 3080)
low = P.mean(1)[:, 1] < 0.775
skin("neck", "head", P[low], N[low], ao=0.9)  # stiff: a round neck may turn inside the collar
# The skull under the hair is never seen.
hidden = (P.mean(1)[:, 1] > 1.000) | ((P.mean(1)[:, 1] > 0.945) & (P.mean(1)[:, 2] < 0.020)) | ((P.mean(1)[:, 2] < -0.062) & (P.mean(1)[:, 1] > 0.870))
skin("head", "head", P[~low & ~hidden], N[~low & ~hidden], ao=0.55)


# ---------------------------------------------------------------- hair

HAIR = Clumps(blend=0.0040, strips=8, groove=0.10)
CROWN = v3(0.030, 1.020, -0.020)
rng = np.random.default_rng(5)


def lock(pts, w, h=None, gold=False, center=SKULL, **k):
    """A clump through points in model space. Golden ones use the sunlit half of the picture."""
    pts = np.array(pts, float)
    if gold:
        pts[-1] += (pts[-1] - pts[-2]) * 0.30
        k.setdefault("taper", (0.78, 0.40))
    HAIR.add(pts, w, h or w * 0.62, center, strip=int(rng.integers(4)) + (4 if gold else 0), **k)


def hp(az, el, h):
    """Point above the skull: azimuth (0 front, positive to the fighter's left), elevation, height."""
    a, e = D(az), D(el)
    return v3(0, 0.915, -0.018) + v3(math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)) * (v3(0.100, 0.104, 0.110) + h)


# Fringe: parted above the fighter's left eye. Broad clumps sweep to the right, two narrow ones frame the left eye.
lock([(0.040, 1.034, 0.020), (-0.030, 1.046, 0.066), (-0.082, 1.000, 0.094), (-0.106, 0.945, 0.084), (-0.104, 0.898, 0.070)], 0.031)
lock([(0.044, 1.034, 0.026), (0.000, 1.038, 0.088), (-0.044, 0.990, 0.120), (-0.066, 0.940, 0.115), (-0.076, 0.899, 0.100)], 0.028)
lock([(0.046, 1.032, 0.030), (0.020, 1.028, 0.098), (-0.014, 0.980, 0.126), (-0.036, 0.934, 0.120), (-0.050, 0.902, 0.110)], 0.025)
lock([(0.048, 1.030, 0.032), (0.038, 1.018, 0.098), (0.018, 0.972, 0.122), (0.000, 0.926, 0.118), (-0.012, 0.892, 0.108)], 0.023)
lock([(0.052, 1.030, 0.032), (0.078, 1.004, 0.088), (0.080, 0.962, 0.102), (0.070, 0.928, 0.100), (0.054, 0.904, 0.100)], 0.018)
lock([(0.054, 1.030, 0.026), (0.094, 1.006, 0.074), (0.104, 0.955, 0.082), (0.096, 0.905, 0.078), (0.078, 0.864, 0.074)], 0.023)
lock([(0.056, 1.030, 0.010), (0.108, 1.000, 0.046), (0.124, 0.950, 0.046), (0.118, 0.896, 0.042), (0.100, 0.850, 0.040)], 0.024)
# Wind-swept side: long clumps leave the parting, bulge over the temple and run out backwards into golden tips.
lock([(0.030, 1.034, 0.000), (-0.030, 1.074, 0.020), (-0.072, 1.074, 0.012), (-0.108, 1.066, -0.010), (-0.126, 1.074, -0.034)], 0.026, 0.015, True)
lock([(0.034, 1.034, 0.010), (-0.052, 1.050, 0.036), (-0.110, 1.012, 0.024), (-0.142, 0.994, -0.012), (-0.158, 1.010, -0.046)], 0.034, 0.018, True)
lock([(0.020, 1.034, 0.000), (-0.066, 1.028, 0.034), (-0.128, 0.972, 0.028), (-0.162, 0.944, -0.002), (-0.184, 0.958, -0.034)], 0.036, 0.020, True)
lock([(-0.030, 1.010, 0.000), (-0.106, 0.985, 0.012), (-0.134, 0.930, 0.002), (-0.152, 0.900, -0.026), (-0.168, 0.906, -0.054)], 0.029, 0.017)
# The calmer left side.
lock([(0.046, 1.034, 0.000), (0.094, 1.036, 0.016), (0.128, 1.000, 0.012), (0.146, 0.980, -0.012), (0.162, 0.988, -0.038)], 0.032, 0.018)
lock([(0.050, 1.030, -0.010), (0.112, 1.000, 0.004), (0.135, 0.950, -0.004), (0.151, 0.918, -0.028), (0.166, 0.924, -0.054)], 0.030, 0.017)


def swept(s, az0, el0, az1, el1, w, out, up, gold=False, h=0.017):
    """A clump that is combed back along the side of the head; its end stands off by `out` and turns up by `up` degrees."""
    q = lambda f, e, r: hp(s * (az0 + (az1 - az0) * f), e, r)
    lock([q(0.0, el0, 0.004), q(0.34, el0 * 0.72 + el1 * 0.28, h * 1.15), q(0.70, el0 * 0.22 + el1 * 0.78, h * 1.15), q(0.90, el1 - 2, h + out * 0.45), q(1.02, el1 + up, h + out)], w, h, gold)


for s, big in ((-1, 1.0), (1, 0.9)):
    swept(s, 60, 72, 142, 26, 0.038 * big, 0.030, 10)
    swept(s, 78, 40, 146, -8, 0.032 * big, 0.030, 12)
    swept(s, 104, 14, 152, -34, 0.024 * big, 0.024, 12, h=0.013)
    # Behind and in front of the ear.
    lock([hp(s * 112, 16, 0.004), hp(s * 116, -10, 0.012), hp(s * 122, -36, 0.008), hp(s * 128, -56, 0.014)], 0.024, 0.013)
    lock([hp(s * 48, 50, 0.004), hp(s * 66, 24, 0.018), hp(s * 74, -4, 0.013), hp(s * 72, -30, 0.006)], 0.022, 0.012)
# Back of the head: long pointed clumps fall from the crown, the nape below lies close.
for az, e0, e1, w, h in ((180, 82, -12, 0.044, 0.024), (150, 80, 4, 0.040, 0.026), (210, 80, 0, 0.040, 0.026), (164, 34, -34, 0.029, 0.016), (197, 34, -36, 0.029, 0.016), (136, 30, -26, 0.027, 0.016), (224, 30, -28, 0.027, 0.016)):
    turn = 8 if az > 180 else -8
    lock([hp(az, e0, 0.012), hp(az + turn * 0.3, e0 * 0.6 + e1 * 0.4, h), hp(az + turn * 0.7, e0 * 0.22 + e1 * 0.78, h), hp(az + turn, e1, h * 0.75 + 0.010)], w, h * 0.80)
for i in range(7):
    az = 180 + (i - 3) * 20 + rng.uniform(-3, 3)
    lock([hp(az, -8, 0.004), hp(az, -30, 0.010), hp(az + rng.uniform(-5, 5), -47, 0.004), hp(az + rng.uniform(-8, 8), -61, 0.006 + 0.010 * (i % 2))], 0.021)
# The unruly tuft on top: a curl and two shorter clumps that lean away from it.
TOP = v3(0.0, 1.06, -0.012)
lock([(0.030, 1.018, -0.016), (0.050, 1.060, -0.032), (0.052, 1.094, -0.036), (0.030, 1.118, -0.022), (0.002, 1.116, -0.002)], 0.0175, 0.0100, center=TOP, root=0.8)
lock([(0.026, 1.020, -0.012), (0.010, 1.056, -0.050), (-0.006, 1.050, -0.092), (-0.020, 1.026, -0.126), (-0.030, 1.030, -0.150)], 0.036, 0.0180)


def hair_base(p):
    d = ball(p, (0.0, 0.924, -0.026), (0.108, 0.120, 0.112))
    d = carve(d, ball(mirror(p), (0.104, 0.866, -0.004), (0.030, 0.036, 0.026)), 0.006)  # room for the ears
    return common(d, (p - v3(0, 0.975, 0.060)) @ unit(v3(0, -0.76, 0.65)), 0.012)


P, N = field_mesh(HAIR.field(hair_base), (-0.21, 0.78, -0.19), (0.19, 1.135, 0.16), 0.0032, 5300)
inside = head_field(P.mean(1)) < -0.0015
P, N = P[~inside], N[~inside]
M.add("hair", "hair", "Hair", lift(P), N, HAIR.uv(P), loose=0.45, ao=0.8)


# ---------------------------------------------------------------- torso

LEVEL = np.array([0.490, 0.520, 0.550, 0.585, 0.625, 0.665, 0.700, 0.730, 0.755])
HALF = np.array([0.119, 0.107, 0.104, 0.117, 0.140, 0.152, 0.150, 0.128, 0.085])
FRONT = np.array([0.090, 0.082, 0.084, 0.098, 0.118, 0.128, 0.118, 0.092, 0.066])
BACK = np.array([0.092, 0.084, 0.084, 0.096, 0.112, 0.118, 0.112, 0.096, 0.076])


def torso(y, a):
    """Point on the trunk at height y; a = 0 is the front, positive to the fighter's left."""
    y, a = np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float))
    x = np.interp(y, LEVEL, np.arange(len(LEVEL))) / (len(LEVEL) - 1)
    h, f, b = [spline(v, x.ravel()).reshape(y.shape) for v in (HALF, FRONT, BACK)]
    s, c, e = np.sin(a), np.cos(a), 2.35
    k = (np.abs(s) ** e + np.abs(c) ** e) ** (-1 / e)
    return np.stack([h * s * k, y, np.where(c > 0, f, b) * c * k], -1)


def on_torso(y, a, off):
    e = 1e-3
    p = torso(y, a)
    n = unit(np.cross(torso(y + e, a) - torso(y - e, a), torso(y, a + e) - torso(y, a - e)))
    n = np.where((p * v3(1, 0, 1) * n).sum(-1, keepdims=True) < 0, -n, n)
    return p + n * off, n


a = np.linspace(0, 2 * np.pi, 32, endpoint=False)
G = np.array([torso(np.full(32, y), a) for y in np.linspace(0.500, 0.735, 9)])
P = outward(grid_tris(G, False, wrap_u=True), v3(0, 0.62, 0))
M.add("cuirass", "torso", "Steel", P, corner_normals(P, 60))


def plate(name, y0, y1, a0, a1, off, thick, nu=22, nv=7, keel=0.0, mat="Steel", region="torso"):
    """Armour plate on the trunk between two edge functions of the angle."""
    aa = np.linspace(D(a0), D(a1), nu)
    G = []
    for v in np.linspace(0, 1, nv):
        y = y0(aa) + (y1(aa) - y0(aa)) * v
        bulge = off * (0.55 + 0.45 * np.sin(np.pi * min(1, 0.15 + v))) + keel * np.exp(-(aa / D(9)) ** 2) * np.sin(np.pi * np.clip(v * 0.9 + 0.1, 0, 1))
        G.append(on_torso(y, aa, bulge[:, None])[0])
    M.add(name, region, mat, *sheet(np.array(G), thick, back=False))


def band(name, y, a0, a1, off, w, h, n=26, region="torso", mat="Gold", prof=None, closed=False):
    aa = np.linspace(D(a0), D(a1), n, endpoint=not closed)
    p, nn = on_torso(y(aa), aa, off)
    M.add(name, region, mat, *sweep(p, prof if prof is not None else bar(w, h), nn, closed=closed))


# Breastplate with a golden chevron along its lower edge.
chev = lambda q: 0.612 + 0.070 * np.clip(np.abs(q) / D(62), 0, 1) ** 0.85
plate("breastplate", chev, lambda q: 0.738 + 0 * q, -84, 84, 0.011, 0.008, 25, 6, keel=0.006)
band("chevron", lambda q: chev(q) + 0.005, -84, 84, 0.0125, 0.019, 0.0060, 25)
# Overlapping plates on the belly.
plate("belly", lambda q: 0.512 + 0 * q, lambda q: 0.592 + 0.050 * np.clip(np.abs(q) / D(70), 0, 1), -78, 78, 0.0060, 0.005, 19, 4, keel=0.004)
for s in (-1, 1):
    lo, hi = sorted((s * 26, s * 96))
    plate("flank", lambda q: 0.512 + 0 * q, lambda q: 0.560 + 0.040 * smoothstep(D(20), D(95), np.abs(q)), lo, hi, 0.0105, 0.005, 12, 4)
plate("backplate", lambda q: 0.560 + 0 * q, lambda q: 0.738 + 0 * q, 105, 255, 0.008, 0.007, 15, 5)

# Belt with its buckle.
band("belt", lambda q: 0.528 + 0 * q, 0, 360, 0.0135, 0.040, 0.0090, 32, mat="Leather", closed=True)
c, n = on_torso(np.array([0.528]), np.array([0.0]), 0.031)
c, n, r = c[0], v3(0, 0, 1), 0.006
ring = []
for cx, cy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
    for k in (-0.6, 0, 0.6):
        g = math.atan2(cy, cx) + k
        ring.append(c + v3(cx * (0.030 - r) + r * math.cos(g), cy * (0.027 - r) + r * math.sin(g), 0))
M.add("buckle", "torso", "Gold", *sweep(np.array(ring), bar(0.0095, 0.0075, 0.3), n, closed=True, crease=35))
M.add("buckle_pin", "torso", "Gold", *sweep(np.array([c + v3(-0.026, 0, 0.003), c + v3(0.0, 0, 0.007), c + v3(0.004, 0, 0.004)]), half_round(0.007, 0.004), n))


# ---------------------------------------------------------------- mantle and collar

def mantle(u, v):
    """Draped cloth ring: u around the neck (0 front, positive left), v from the collar (0) to the rim (1)."""
    s, c = np.sin(u), np.cos(u)
    front, back, side = np.clip(c, 0, 1) ** 1.6, np.clip(-c, 0, 1) ** 1.3, np.abs(s) ** 1.5
    r0 = np.stack([0.064 * s, 0.768 + 0 * s, 0.056 * c - 0.016], -1)
    rim = np.stack([(0.205 - 0.030 * front) * s, 0.744 - 0.060 * front - 0.150 * back - 0.004 * side, np.where(c > 0, 0.168, 0.176) * c - 0.010], -1)
    mid = (r0 + rim) / 2 + np.stack([0.036 * s, 0.026 + 0.012 * side - 0.018 * front, 0.040 * c], -1)
    w = v[..., None]
    p = (1 - w) ** 2 * r0 + 2 * w * (1 - w) * mid + w ** 2 * rim
    # Folds follow the drape: strong at the front and the back, calm on the shoulders.
    depth = 0.0105 * np.sin(np.pi * np.clip(v * 1.04, 0, 1)) ** 0.7 * (0.45 + 0.75 * front + 0.95 * back)
    wave = np.sin(2 * np.pi * (2.6 * v + 0.10 * np.sin(3 * u + 0.6) + 0.05 * np.sin(5 * u)))
    return p, depth * np.sign(wave) * np.abs(wave) ** 0.8


def mantle_grid(nu, nv, off=0.0, u0=0.0, u1=2 * np.pi, wrap=True):
    U, V = np.meshgrid(np.linspace(u0, u1, nu, endpoint=not wrap), np.linspace(0, 1, nv))
    p, d = mantle(U, V)
    e = 1e-3
    pu = mantle(U + e, V)[0] - mantle(U - e, V)[0]
    pv = mantle(U, np.clip(V + e, 0, 1))[0] - mantle(U, np.clip(V - e, 0, 1))[0]
    n = unit(np.cross(pv, pu))
    n = np.where((n * (p - v3(0, 0.66, 0))).sum(-1, keepdims=True) < 0, -n, n)
    return p + n * (d[..., None] + off), n


G, NN = mantle_grid(34, 14, 0.006)
I, _ = mantle_grid(34, 14, -0.003)
P = np.concatenate([outward(grid_tris(G, False, wrap_u=True), v3(0, 0.66, 0)), outward(grid_tris(I[10:], False, wrap_u=True), v3(0, 0.66, 0))[:, ::-1]])
M.add("mantle", "chest", "Cobalt", P, corner_normals(P, 80))
M.add("mantle_rim", "chest", "Cobalt", *sweep((G[-1] + I[-1]) / 2, round_profile(6) * [0.0050, 0.0066], NN[-1], closed=True, crease=70))

# Standing collar, open in a V at the throat.
u = np.linspace(D(12), D(348), 30)
near = np.minimum(u, 2 * np.pi - u)
rise = 0.044 * smoothstep(D(10), D(75), near) + 0.008
G = np.array([np.stack([(0.060 + 0.014 * k) * np.sin(u), 0.752 - 0.022 * (1 - smoothstep(D(10), D(50), near)) + (rise + 0.012) * k,
                        (0.060 + 0.016 * k) * np.cos(u) - 0.017 + 0.024 * (1 - smoothstep(D(10), D(60), near))], -1) for k in np.linspace(0, 1, 4)])
M.add("collar", "chest", "Cobalt", *sheet(G, 0.0045, crease=70))
cn = unit((G[-1] - v3(0, 0.78, -0.017)) * v3(1, 0, 1))
M.add("collar_trim", "chest", "Gold", *sweep(G[-1] - cn * 0.002, round_profile(6) * [0.0046, 0.0050], cn, crease=70))
# Dark shirt under the armour.
u = np.linspace(0, 2 * np.pi, 22, endpoint=False)
G = np.array([np.stack([(0.0540 + 0.018 * k) * np.sin(u), 0.770 - 0.036 * k + 0 * u, (0.0550 + 0.026 * k) * np.cos(u) - 0.017], -1) for k in np.linspace(0, 1, 3)])
P = outward(grid_tris(G, False, wrap_u=True), v3(0, 0.74, -0.017))
M.add("shirt", "chest", "Navy", P, corner_normals(P, 70))
M.add("shirt_hem", "chest", "Navy", *sweep(G[0], round_profile(6) * 0.0036, unit(G[0] - v3(0, 0.774, -0.017)), closed=True, crease=70))

# Cape: hangs between the two chains of the skeleton, with folds that open towards the hem.
LN, RN = [np.array([RIG[f"cape_{q}_{i}"][0] for i in range(6)]) for q in "lr"]


def cape(u, v, off=0.0):
    a, b = spline(RN, v), spline(LN, v)
    e = 0.02
    down = spline((LN + RN) / 2, np.minimum(v + e, 1)) - spline((LN + RN) / 2, np.maximum(v - e, 0))
    n = unit(np.cross(b - a, down))
    n = np.where(n[:, 2:] > 0, -n, n)
    x = -0.10 + 1.20 * u
    fold = (0.004 + 0.022 * v ** 0.8) * np.cos(x * np.pi * 7 + 0.5 * np.sin(3 * v)) + 0.040 * v ** 0.7 * (np.sin(np.pi * np.clip(u, 0, 1)) - 0.55)
    p = a + (b - a) * x[:, None] + n * (fold + off)[:, None]
    # The top edge is gathered under the mantle.
    top = np.stack([(x - 0.5) * 0.250, 0.715 - 0.055 * np.abs(2 * x - 1) ** 2, -0.120 + 0.050 * np.abs(2 * x - 1) ** 2 + 0.3 * fold], -1)
    g = (1 - smoothstep(0.0, 0.42, v))[:, None]
    return p * (1 - g) + top * g, n


NU, NV = 27, 10
U, V = np.meshgrid(np.linspace(0, 1, NU), np.linspace(0, 1, NV))
G = cape(U.ravel(), V.ravel())[0].reshape(NV, NU, 3)
G[..., 1] = np.maximum(G[..., 1], 0.10)
M.add("cape", "cape", "Cobalt", *sheet(G, 0.005, crease=75))
edge = np.concatenate([G[:, 0] * 0.8 + G[:, 1] * 0.2, G[-1, 1:-1] * 0.8 + G[-2, 1:-1] * 0.2, (G[:, -1] * 0.8 + G[:, -2] * 0.2)[::-1]])
nn = unit(np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)))
nn = np.concatenate([nn[:, 0], nn[-1, 1:-1], nn[::-1, -1]])
flat = np.array([[1, -0.9], [1, 0.9], [-1, 0.9], [-1, -0.9]]) * [0.0085, 0.0062]
M.add("cape_trim", "cape", "Gold", *sweep(edge - nn * 0.0025, flat, nn, crease=45))

# Two round clasps hold the cloak.
for s in (-1, 1):
    p, d = mantle_grid(3, 9, 0.006, D(s * 41 - 1), D(s * 41 + 1), False)
    n = unit(v3(0.50 * s, 0.12, 1))
    c = p[6, 1] + n * 0.013
    x = unit(np.cross(v3(0, 1, 0), n))
    y = np.cross(n, x)
    ang = np.linspace(0, 2 * np.pi, 18, endpoint=False)[:, None]
    M.add("clasp", "chest", "Gold", *dome(c + n * 0.003, n, 0.0320, 0.0040, 16, 1))
    M.add("clasp_boss", "chest", "Gold", *dome(c + n * 0.006, n, 0.0225, 0.0110, 14, 3))
    M.add("clasp_rim", "chest", "Gold", *sweep(c + (x * np.cos(ang) + y * np.sin(ang)) * 0.0305 + n * 0.005, round_profile(6) * 0.0060, n, closed=True, crease=70))


# ---------------------------------------------------------------- arms

def turned_plate(c, axis, prof, phi0, phi1, nphi, squash=1.0, lift=None):
    """Turned plate: profile (radius, height along the axis) swept from phi0 to phi1; phi 0 points outwards."""
    s = np.sign(axis[0])
    out = unit(v3(s, 0, 0) - axis * axis[0] * s)
    fwd = np.cross(axis, out)
    fwd = fwd if fwd[2] > 0 else -fwd
    ph = np.linspace(D(phi0), D(phi1), nphi, endpoint=abs(phi1 - phi0) < 359)
    G = []
    for i, (r, h) in enumerate(prof):
        hh = h + (lift(ph) * i / (len(prof) - 1) if lift else 0 * ph)
        G.append(c + out * (r * np.cos(ph))[:, None] + fwd * (r * np.sin(ph) * squash)[:, None] + axis * hh[:, None])
    return np.array(G)


for s, tag in ((1, "l"), (-1, "r")):
    sh, el, wr = RIG["uarm_" + tag][0], RIG["farm_" + tag][0], RIG["hand_" + tag][0]
    ax = unit(v3(0.50 * s, 0.87, 0.02))
    c = sh + v3(0.020 * s, -0.004, 0.0)
    # Main shoulder plate: a deep dome with a flared rim.
    prof = spline(np.array([[0.001, 0.0900], [0.030, 0.0870], [0.058, 0.0750], [0.079, 0.0530], [0.091, 0.0240], [0.0965, 0.0020], [0.1025, -0.0060]]), np.linspace(0, 1, 8))
    G = turned_plate(c, ax, prof, 0, 360, 28, 1.04)
    P = outward(grid_tris(G, False, wrap_u=True), c)
    M.add("pauldron", "pauldron", "Steel", P, corner_normals(P, 65), side=tag)
    M.add("pauldron_rim", "pauldron", "Gold", *sweep(G[-1], round_profile(6) * [0.0062, 0.0074], unit(G[-1] - c), closed=True, crease=70), side=tag)
    for ph in (66, -66):
        q = turned_plate(c, ax, prof[4:6], ph, ph + 1, 2, 1.04).mean((0, 1))
        M.add("rivet", "pauldron", "Gold", *dome(q, unit(q - c), 0.0105, 0.0070, 10, 2), side=tag)
    # Second plate below with a broad golden border that also runs up its ends.
    lift = lambda ph: 0.010 * smoothstep(D(80), D(125), np.abs(ph)) - 0.006
    prof = np.array([[0.0880, 0.0040], [0.0990, -0.0240], [0.1065, -0.0480], [0.1120, -0.0660]])
    G = turned_plate(c, ax, prof, -128, 128, 21, 1.03, lift)
    M.add("lame", "lame", "Steel", *sheet(G, 0.005, center=c), side=tag)
    nn = unit(np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)))
    nn = np.where((nn * (G - c)).sum(-1, keepdims=True) < 0, -nn, nn)
    M.add("lame_trim", "lame", "Gold", *sweep(G[-1] * 0.62 + G[-2] * 0.38 + nn[-1] * 0.0005, bar(0.0185, 0.0058, 0.3), nn[-1]), side=tag)
    for e in (0, -1):
        inner = 1 if e == 0 else -2
        M.add("lame_trim", "lame", "Gold", *sweep((G[:, e] * 0.55 + G[:, inner] * 0.45) + nn[:, e] * 0.0004, bar(0.0135, 0.0054, 0.3), nn[:, e]), side=tag)

    # Sleeve: one soft shape over the elbow, creased where the cloth gathers.
    ua, fa = unit(el - sh), unit(wr - el)

    def sleeve(p):
        d = join(bone(p, sh - ua * 0.01, el, 0.054, 0.046), bone(p, el, el + (wr - el) * 0.80, 0.044, 0.034), 0.02)
        t = (p - sh) @ ua
        k = np.clip(1 - np.abs(t - 0.100) / 0.050, 0, 1)
        w = np.sin((t + 0.35 * (p[..., 2] - sh[2]) + 0.012 * np.sin(p[..., 2] * 90)) * 2 * np.pi / 0.021)
        return d - 0.0030 * k * w

    lo, hi = np.minimum(np.minimum(sh, el), wr) - 0.075, np.maximum(np.maximum(sh, el), wr) + 0.075
    M.add("sleeve", "sleeve", "Navy", *field_mesh(sleeve, lo, hi, 0.0045, 460), side=tag)

    # Forearm guard. Its upper edge rises to a point over the elbow.
    outer = v3(s, 0.25, 0.0)
    outer = unit(outer - fa * (outer @ fa))
    up = np.cross(fa, outer)
    ph = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    L = np.linalg.norm(wr - el)
    crest = np.clip(np.cos(ph), 0, 1) ** 1.5
    G = []
    for k in np.linspace(0, 1, 6):
        start = 0.012 - 0.040 * crest + 0.020 * np.clip(-np.cos(ph), 0, 1)
        t = start + (L * 0.72 - start) * k
        rr = np.interp(k, [0, 0.15, 0.45, 0.85, 1], [0.0545, 0.0520, 0.0485, 0.0410, 0.0425])
        G.append(el + fa * t[:, None] + outer * (np.cos(ph) * (rr + 0.004 * crest))[:, None] + up * (np.sin(ph) * rr)[:, None])
    G = np.array(G)
    core = (el + wr) / 2
    back = G[:3] - (G[:3] - (el + fa * 0.02)) * 0.06
    P = np.concatenate([outward(grid_tris(G, False, wrap_u=True), core), outward(grid_tris(back, False, wrap_u=True), core)[:, ::-1]])
    M.add("vambrace", "farm", "Steel", P, corner_normals(P, 60), side=tag)
    for row, w, h in ((0, 0.0130, 0.0060), (5, 0.0125, 0.0065)):
        nn = unit(G[row] - (el + fa * ((G[row] - el) @ fa)[:, None]))
        M.add("vambrace_trim", "farm", "Gold", *sweep(G[row], bar(w, h, 0.32), nn, closed=True), side=tag)

    # Gloved fist around the grip.
    R = RIG["weapon"][1]
    H = np.stack([R[:, 2], R[:, 1], -R[:, 0]], 1) if tag == "r" else np.eye(3)
    m = v3(-s, 1, 1)  # palm on the outer side, fingers close towards the body
    b = (-fa * 0.034) @ H * m

    M.add("glove", "hand", "Leather", *field_mesh(lambda p: fist((p - wr) @ H * m, b), wr - 0.075, wr + 0.075, 0.0019, 960), side=tag, ao=0.9)


# ---------------------------------------------------------------- sword

O, W = RIG["weapon"]
tip = (RIG["weapon_tip"][0] - O) @ W[:, 1]


def wp(p):
    """Weapon space to model space: x across the flat, y to the tip, z to the edge."""
    return O + np.asarray(p, float) @ W.T


ys = np.array([0.070, 0.10, 0.18, 0.28, tip - 0.075, tip - 0.074, tip - 0.036, tip])
hw = np.array([0.0315, 0.0300, 0.0290, 0.0290, 0.0290, 0.0288, 0.0160, 0.0004])
G = np.array([[[0, y, w], [0.0030 * k, y, w * 0.80], [0.0078 * k, y, 0], [0.0030 * k, y, -w * 0.80], [0, y, -w], [-0.0030 * k, y, -w * 0.80], [-0.0078 * k, y, 0], [-0.0030 * k, y, w * 0.80]]
              for y, w in zip(ys, hw) for k in [min(1, w / 0.02)]])
P = outward(grid_tris(wp(G), False, wrap_u=True), wp((0, 0.2, 0)))
M.add("blade", "weapon", "Steel", P, corner_normals(P, 12))
# Winged crossguard.
z = np.linspace(-0.092, 0.092, 17)
az = np.abs(z)
top = np.interp(az, [0, 0.012, 0.045, 0.064, 0.082, 0.092], [0.0850, 0.0790, 0.0750, 0.0780, 0.0960, 0.0880])
low = np.interp(az, [0, 0.014, 0.045, 0.066, 0.084, 0.092], [0.0360, 0.0440, 0.0490, 0.0440, 0.0480, 0.0740])
deep = np.interp(az, [0, 0.05, 0.092], [0.0185, 0.0135, 0.0095])
mid, half = (top + low) / 2, (top - low) / 2
G = np.array([[[0, m0 + h, q], [d * 0.75, m0 + h * 0.72, q], [d, m0, q], [d * 0.75, m0 - h * 0.72, q], [0, m0 - h, q], [-d * 0.75, m0 - h * 0.72, q], [-d, m0, q], [-d * 0.75, m0 + h * 0.72, q]]
              for q, m0, h, d in zip(z, mid, half, deep)])
G = np.concatenate([np.broadcast_to(G[0].mean(0), G[:1].shape), G, np.broadcast_to(G[-1].mean(0), G[:1].shape)])
P = outward(grid_tris(wp(G), False, wrap_u=True), wp((0, 0.062, 0)))
M.add("guard", "weapon", "Gold", P, corner_normals(P, 40))
for s in (-1, 1):
    M.add("blade_gem", "weapon", "Gold", *solid(np.array([[0, 0.040], [0.0135, 0.0], [0, -0.030], [-0.0135, 0.0]]), 0.0080, (wp((0.0055 * s, 0.108, 0)), W[:, 2], W[:, 1], W[:, 0] * s), 0.85, 0.1))
# Grip with a spiral wrap.
y, a = np.linspace(-0.072, 0.054, 24), np.linspace(0, 2 * np.pi, 9, endpoint=False)
A, Y = np.meshgrid(a, y)
r = 0.0118 + 0.0016 * np.abs(np.sin(np.pi * Y / 0.0165 + A / 2))
P = outward(grid_tris(wp(np.stack([np.sin(A) * r, Y, np.cos(A) * r], -1)), False, wrap_u=True), wp((0, 0, 0)))
M.add("grip", "weapon", "Leather", P, corner_normals(P, 70))
pc = wp((0, -0.090, 0))
ang = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
M.add("pommel", "weapon", "Gold", *sweep(pc + (W[:, 2] * np.cos(ang) + W[:, 1] * np.sin(ang)) * 0.0215, round_profile(6) * 0.0072, W[:, 0], closed=True, crease=70))
for s in (-1, 1):
    M.add("pommel_boss", "weapon", "Gold", *dome(pc, W[:, 0] * s, 0.0195, 0.0130, 14, 3))


# ---------------------------------------------------------------- shield

O2, S2 = RIG["shield"]
FACE = 0.112  # distance of the field in front of the hand, as on the miniature


def sp(x, y, z=0.0):
    """Shield space to model space on the gently curved face; z lifts off the field."""
    x, y, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float), np.asarray(z, float))
    return O2 + np.stack([x, y - 0.003, FACE + z - 1.1 * x ** 2], -1) @ S2.T


half_line = np.array([[0, 0.272], [0.045, 0.264], [0.095, 0.249], [0.140, 0.224], [0.158, 0.208], [0.158, 0.150], [0.154, 0.060], [0.142, -0.030], [0.118, -0.115], [0.080, -0.190], [0.040, -0.242], [0, -0.272]])
right = np.concatenate([spline(half_line[:4], np.linspace(0, 1, 8)), spline(half_line[4:], np.linspace(0, 1, 16))])
OUT = np.concatenate([right, (right * [-1, 1])[-2:0:-1]])


def inset(line, d):
    """The outline moved inwards by d."""
    t = np.roll(line, -1, 0) - np.roll(line, 1, 0)
    n = unit(np.stack([t[:, 1], -t[:, 0]], 1))
    return line - n * d * np.where((n * line).sum(1) > 0, 1, -1)[:, None]


fz = S2[:, 2]
L = inset(OUT, 0.014)
G = np.array([sp(L[:, 0] * k, 0.02 * (1 - k) + L[:, 1] * k) for k in (0.02, 0.5, 1.0)])
P = outward(grid_tris(G, False, wrap_u=True), O2)
M.add("shield_field", "shield", "Cobalt", P, corner_normals(P, 60))
G = np.array([sp(L[:, 0] * k, 0.02 * (1 - k) + L[:, 1] * k, -0.010) for k in (0.02, 0.5, 1.0)])
P = outward(grid_tris(G, False, wrap_u=True), O2)[:, ::-1]
M.add("shield_back", "shield", "Leather", P, corner_normals(P, 60))
L = inset(OUT, 0.013)
M.add("shield_rim", "shield", "Gold", *sweep(sp(L[:, 0], L[:, 1]), np.array([[0.0135, -0.012], [0.0145, 0.004], [0.0095, 0.0105], [-0.0095, 0.0105], [-0.0140, 0.004], [-0.0136, -0.012]]), fz, closed=True, crease=40))
L = inset(OUT, 0.040)
L = L[(np.sign(L[:, 0]) == np.sign(OUT[:, 0])) | (np.abs(OUT[:, 0]) < 1e-6)]  # no loop at the point
M.add("shield_line", "shield", "Gold", *sweep(sp(L[:, 0], L[:, 1]), half_round(0.0052, 0.0032, 4), fz, closed=True, crease=50))
SY = 0.030
star = []
for i, r in enumerate((0.112, 0.098, 0.162, 0.098, 0.112, 0.098, 0.178, 0.098)):
    g = i * math.pi / 4
    d, e = v3(math.cos(g), math.sin(g), 0), v3(-math.sin(g), math.cos(g), 0)
    w = 0.0165 if i % 2 == 0 else 0.0125
    pts = [d * 0.024 - e * w, d * r, d * 0.024 + e * w, v3(0, 0, 0)]
    f = [sp(q[0], SY + q[1], 0.0005) for q in pts]
    ridge = [sp(d[0] * 0.02, SY + d[1] * 0.02, 0.0135), sp(d[0] * r, SY + d[1] * r, 0.0035)]
    star += [[f[0], ridge[1], ridge[0]], [ridge[0], ridge[1], f[2]], [f[0], f[1], ridge[1]], [f[2], ridge[1], f[1]]]
P = np.array(star)
nz = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) @ fz
P[nz < 0] = P[nz < 0][:, ::-1]
M.add("shield_star", "shield", "Gold", P, corner_normals(P, 10))
M.add("shield_boss", "shield", "Gold", *dome(sp(0, SY, 0.008), fz, 0.0300, 0.0200, 18, 4))
M.add("shield_boss_rim", "shield", "Gold", *sweep(np.array([sp(0.0320 * math.cos(q), SY + 0.0320 * math.sin(q), 0.0095) for q in np.linspace(0, 2 * np.pi, 20, endpoint=False)]), round_profile(6) * 0.0052, fz, closed=True, crease=70))
# Handle behind the shield, through the left fist.
hy = np.linspace(-0.062, 0.062, 11)
hz = np.interp(np.abs(hy), [0, 0.040, 0.062], [0.0, 0.004, 0.090])
M.add("shield_handle", "shield", "Leather", *sweep(O2 + np.stack([0 * hy, hy, hz], 1) @ S2.T, round_profile(7) * 0.0115, S2[:, 0], crease=70))
for y in (-0.062, 0.062):
    M.add("shield_mount", "shield", "Gold", *sweep(O2 + np.array([[0, y, 0.072], [0, y, 0.100]]) @ S2.T, bar(0.034, 0.012, 0.3, 1.0), S2[:, 1]))

# ---------------------------------------------------------------- hips: trousers, hip plates, tabard

def trousers(q):
    p = mirror(q)
    d = ball(p, (0, 0.478, -0.004), (0.116, 0.062, 0.092))
    leg = chain(p, [v3(0.076, 0.450, -0.010), v3(0.100, 0.370, 0.000), v3(0.105, 0.300, 0.006), v3(0.1055, 0.200, 0.004)], [0.058, 0.066, 0.058, 0.042], 0.03)
    # Cloth gathers above the knee.
    k = np.clip(1 - np.abs(p[..., 1] - 0.330) / 0.050, 0, 1)
    leg = leg - 0.0035 * k * np.sin((p[..., 1] + 0.16 * p[..., 0] + 0.010 * np.sin(p[..., 2] * 60)) * 2 * np.pi / 0.025)
    return join(d, leg, 0.022)


P, N = field_mesh(trousers, (-0.19, 0.19, -0.12), (0.19, 0.55, 0.12), 0.0055, 1150)
for s, tag in ((1, "l"), (-1, "r")):
    sel = (P.mean(1)[:, 0] > 0) == (s > 0)
    M.add("trousers", "leg", "Navy", P[sel], N[sel], side=tag)


def hip(y, q, off=0.0):
    """Surface the hip plates lie on: a skirt that opens downwards. q: angle from the front."""
    f = (0.520 - y) * 0.50
    return np.stack([(0.130 + f + off) * np.sin(q), y, (0.102 + f + off) * np.cos(q)], -1)


for s, tag in ((1, "l"), (-1, "r")):
    for name, y0, low, a0, a1, off in (("tasset_low", 0.470, lambda k: 0.392 - 0.026 * np.sin(np.pi * k * 0.9), 28, 116, 0.009), ("tasset_top", 0.520, lambda k: 0.440 - 0.024 * np.sin(np.pi * k * 0.9), 24, 110, 0.023)):
        k = np.linspace(0, 1, 11)
        q = D(a0) + (D(a1) - D(a0)) * k
        G = np.array([hip(y0 + (low(k) - y0) * v, s * q, off + 0.005 * math.sin(math.pi * v)) for v in np.linspace(0, 1, 4)])
        M.add(name, "tasset", "Steel", *sheet(G, 0.005, center=v3(0, 0.45, 0)), side=tag)
        nn = unit(np.stack([np.sin(s * q), 0.35 + 0 * q, np.cos(q)], -1))
        if name == "tasset_low":
            M.add("tasset_trim", "tasset", "Gold", *sweep(G[-1] * 0.90 + G[-2] * 0.10, bar(0.0160, 0.0052, 0.3, 1.0), nn), side=tag)
            M.add("tasset_trim", "tasset", "Gold", *sweep(G[2:, 0] * 0.90 + G[2:, 1] * 0.10, bar(0.0130, 0.0050, 0.3, 1.0), nn[0]), side=tag)
        else:
            M.add("tasset_edge", "tasset", "Steel", *sweep(G[-1] * 0.94 + G[-2] * 0.06, half_round(0.0070, 0.0036), nn), side=tag)
    for q, y in ((37, 0.462), (33, 0.415)):
        c = hip(np.array(y), np.array(s * D(q)), 0.029 if y > 0.44 else 0.014)
        M.add("tasset_rivet", "tasset", "Gold", *dome(c, unit(v3(math.sin(s * D(q)), 0.35, math.cos(D(q)))), 0.0088, 0.0060, 10, 2), side=tag)

# Tabard: a blue strip with a pointed end and golden border.
v = np.linspace(0, 1, 9)
ty = 0.514 + (0.272 - 0.514) * v
tz = np.interp(ty, [0.27, 0.36, 0.44, 0.48, 0.52], [0.146, 0.154, 0.150, 0.134, 0.094])
u = np.linspace(-1, 1, 7)
G = np.array([np.stack([u * (0.043 + 0.014 * a), y - 0.034 * (1 - np.abs(u)) * smoothstep(0.55, 1, a), z - 0.010 * u ** 2 + 0.002 * np.cos(u * 6) * a], -1) for a, y, z in zip(v, ty, tz)])
M.add("tabard", "dyn:tabard0", "Cobalt", *sheet(G, 0.005, crease=60))
edge = np.concatenate([G[:, 0], G[-1, 1:-1], G[::-1, -1]])
cen = np.concatenate([G[:, 1], G[-2, 1:-1], G[::-1, -2]])
M.add("tabard_trim", "dyn:tabard0", "Gold", *sweep(edge * 0.92 + cen * 0.08 + v3(0, 0, 0.0004), bar(0.0190, 0.0050, 0.3, 1.8), v3(0, 0, 1)))
gem = np.array([v3(0, 0.052, 0), v3(0.028, 0, 0), v3(0, -0.052, 0), v3(-0.028, 0, 0)]) + v3(0, 0.335, 0.153)
P = np.array([[gem[a], gem[(a + 1) % 4], v3(0, 0.335, 0.167)] for a in range(4)])
P = outward(P, v3(0, 0.335, 0.14))
M.add("tabard_gem", "dyn:tabard0", "Gold", P, corner_normals(P, 5))

# ---------------------------------------------------------------- legs

TURN = 7.0  # toes point a little outwards
for s, tag in ((1, "l"), (-1, "r")):
    kn, an = RIG["shin_" + tag][0], RIG["foot_" + tag][0]
    # Greave: closed plate around the shin, its upper edge dips to a point at the front.
    ph = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    front = np.clip(np.cos(ph), 0, 1)
    top = 0.262 - 0.036 * front ** 2.2
    G = []
    for k in np.linspace(0, 1, 6):
        y = top + (0.098 - top) * k
        r = np.interp(y, [0.095, 0.115, 0.17, 0.22, 0.262], [0.0590, 0.0530, 0.0560, 0.0600, 0.0610])
        ax = np.interp(y, [an[1], kn[1]], [an[0], kn[0]])
        az = np.interp(y, [an[1], 0.18, kn[1]], [0.006, -0.002, 0.004])
        keel = 0.0040 * np.exp(-(np.angle(np.exp(1j * ph)) / 0.20) ** 2)
        G.append(np.stack([ax + np.sin(ph) * r, y, az + np.cos(ph) * (r + 0.003 + keel)], -1))
    G = np.array(G)
    mid = G.mean((0, 1))
    back = G[:3] + (v3(mid[0], 0, 0.003) + G[:3] * [0, 1, 0] - G[:3]) * 0.07
    P = np.concatenate([outward(grid_tris(G, False, wrap_u=True), mid), outward(grid_tris(back, False, wrap_u=True), mid)[:, ::-1]])
    M.add("greave", "shin", "Steel", P, corner_normals(P, 45), side=tag)
    for row, w, h in ((0, 0.0140, 0.0058), (5, 0.0150, 0.0070)):
        nn = unit((G[row] - G[row].mean(0)) * v3(1, 0, 1))
        M.add("greave_trim", "shin", "Gold", *sweep(G[row][:-1] + v3(0, -0.004 if row == 0 else 0.006, 0), bar(w, h, 0.32), nn[:-1], closed=True), side=tag)
    # Knee cap: a pointed shield with a ridge.
    G = []
    for a in np.linspace(0, 1, 7):
        half = np.interp(a, [0, 0.12, 0.45, 0.72, 1.0], [0.040, 0.050, 0.055, 0.040, 0.004])
        x = np.linspace(-1, 1, 9) * half
        y = 0.336 - 0.106 * a - 0.012 * (1 - a) * (x / 0.055) ** 2
        z = 0.080 * np.sqrt(np.maximum(1 - (x / 0.076) ** 2, 0)) + 0.012 * math.sin(math.pi * (0.10 + 0.8 * a)) - 0.004 + 0.007 * np.exp(-(x / 0.010) ** 2) * math.sin(math.pi * min(1, a + 0.15))
        G.append(np.stack([kn[0] + x, y, kn[2] - 0.004 + z], -1))
    G = np.array(G)
    M.add("knee_cap", "knee", "Steel", *sheet(G, 0.006, crease=35, back=False, center=kn), side=tag)
    edge = np.concatenate([G[:, 0], G[-1, 4:5], G[::-1, -1], G[0, -2:0:-1]])
    cen = v3(kn[0], 0.290, kn[2] + 0.02)
    M.add("knee_trim", "knee", "Gold", *sweep(edge, bar(0.0115, 0.0056, 0.3, 0.8), unit((edge - cen) * v3(1, 0.3, 1.6)), closed=True), side=tag)

    # Boot: leather body, steel toe, thick sole.
    m = rot((0, 1, 0), TURN * s)

    def boot(p):
        q = (p - an * v3(1, 0, 1)) @ m * v3(0.87, 1, 1)
        d = join(bone(q, (0, 0.046, -0.036), (0, 0.042, 0.052), 0.046, 0.046), bone(q, (0, 0.050, -0.012), (0, 0.098, -0.010), 0.046, 0.036), 0.030)
        d = join(d, ball(q, (0, 0.036, 0.074), (0.050, 0.040, 0.046)), 0.02)
        # Tongue fold and a soft cuff under the greave.
        d = join(d, bone(q, (-0.035, 0.076, 0.030), (0.035, 0.076, 0.030), 0.014), 0.012)
        return common(d, 0.014 - q[..., 1], 0.006)

    lo, hi = an * v3(1, 0, 1) + v3(-0.085, 0.0, -0.10), an * v3(1, 0, 1) + v3(0.085, 0.165, 0.165)
    M.add("boot", "boot", "Boot", *field_mesh(boot, lo, hi, 0.0045, 520), side=tag)
    cap = []
    for a in np.linspace(0, 1, 6):  # from the seam forward to the tip
        g = np.linspace(-0.12, 1.12, 13) * np.pi
        r = math.cos(a * math.pi / 2 * 0.985)
        lean = 0.012 * (1 - a) * np.sin(g)
        cap.append(np.stack([-0.0680 * np.cos(g) * r ** 0.9, np.maximum(0.036 - 0.018 * a + np.sin(g) * 0.0530 * r ** 0.9, 0.016), 0.074 + lean + 0.070 * math.sin(a * math.pi / 2)], -1))
    M.add("toe_cap", "foot", "Steel", *sheet(np.array(cap) @ m.T + an * v3(1, 0, 1), 0.004, crease=60, back=False, center=an * v3(1, 0, 1) + v3(0, 0.02, 0.05)), side=tag)
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
    out = np.stack([np.sin(a) * np.interp(np.cos(a), [-1, -0.2, 0.5, 1], [0.057, 0.059, 0.073, 0.068]), np.where(np.cos(a) > 0, 0.128, 0.110) * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.8 + 0.018], 1)
    rows = np.array([[out[:, 0] * k, 0 * a + y, 0.018 + (out[:, 1] - 0.018) * k] for k, y in ((0.0, 0.0), (0.93, 0.0), (0.985, 0.004), (1.0, 0.017), (0.86, 0.024))]).transpose(0, 2, 1)
    P = outward(grid_tris(rows @ m.T + an * v3(1, 0, 1), False, wrap_u=True), an * v3(1, 0, 1) + v3(0, 0.012, 0.018))
    M.add("sole", "foot", "Leather", P, corner_normals(P, 45), side=tag)

M.guides["hair0"] = np.array([hp(180, 5, 0.02), hp(180, -20, 0.03), hp(180, -45, 0.02)])
M.guides["tabard0"] = np.array([RIG[f"dyn_tabard0_{i}"][0] for i in range(4)])
M.save(args[1])
