"""The outrider: silver helmet with golden brow and a big blue plume, chestnut curls, blue scarf, plain ash lance with ribbons.
He rides (horse_cavalier.py), without shield or cape; the left hand holds the reins."""
from beast import Rider
from parts import *

AT = lambda x, y, z: (1.04 * x, 0.914 + 1.04 * (y - 0.801), -0.033 + 1.04 * (z + 0.030))
PLUME = [(-0.004, 1.046, -0.040), (-0.030, 1.105, -0.080), (-0.085, 1.070, -0.150), (-0.118, 0.975, -0.190), (-0.124, 0.880, -0.195)]
SWORD = globals().get("SWORD", False)  # set by cavalier_1_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.090, 0.572, 0.000), "knee": (0.108, 0.330, 0.008), "ankle": (0.128, 0.126, -0.006),
    "shoulder": (0.150, 0.805, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow_r": (-0.214, 0.655, -0.022), "hand_r": (-0.278, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.208, 0.652, -0.030), "hand": (0.236, 0.655, 0.145),         # reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.68},
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.48, 0.136), (0, 0.375, 0.143)]),
               "hairplume0": ("head", 5, [AT(*p) for p in PLUME])},
}
TINTS = {"Cloak": "#22398f", "Enamel": "#2c49a6", "Navy": "#1d2752", "Shirt": "#1c2344", "Leather": "#6d4032", "Glove": "#5c3427", "Boot": "#6d4032", "Sole": "#4b2c22", "Wood": "#7d4a2c"}

F = Rider("cavalier_1", SKELETON, {
    "Skin": painted("cavalier_1_face.png", 0.62, faces=4), "Hair": painted("cavalier_1_hair.png", 0.50, 0.08),
    "Steel": metal("#c1c0db"), "Gold": GOLD, "Sapphire": metal("#1c44c4", 0.14, 0.2, glow=0.25)},
    TINTS)

# ---------------------------------------------------------------- head
from head_cavalier_1 import build_head
H = F.head(scale=1.04)
build_head(F, H)

# ---------------------------------------------------------------- trunk
F.trunk([(0.558, 0.102, 0.090, 0.082), (0.620, 0.099, 0.090, 0.081), (0.690, 0.110, 0.104, 0.088), (0.762, 0.123, 0.114, 0.094), (0.822, 0.112, 0.092, 0.088), (0.862, 0.076, 0.060, 0.066)])
F.cuirass(0.590, 0.854)
arch = lambda y, k: (lambda a: y - k * (np.abs(a) / 62) ** 2)
F.trunk_plate("belly", 0.606, arch(0.690, 0.012), -80, 80, off=0.004, keel=0.004)
F.trunk_plate("breast", arch(0.684, 0.010), 0.828, -78, 78, off=0.009, keel=0.004)
for s in (1, -1):  # crossed golden lines
    F.trunk_band("cross", lambda a, s=s: 0.744 + 0.050 * (s * a) / 70, -70, 70, "Gold", 0.0085, 0.0040, 0.0125, 25)
# Blue strap from the left shoulder to the right hip, round the back again.
F.trunk_band("strap", lambda a: 0.628 + (0.826 - 0.628) * (a + 52) / 86, -52, 21, "Enamel", 0.030, 0.0055, 0.0150, 21)
F.trunk_band("strap_back", lambda a: 0.826 - (0.826 - 0.628) * (a - 146) / 82, 146, 228, "Enamel", 0.030, 0.0055, 0.0060, 17)
p, n = F.T.on(np.array([0.750]), np.radians([1.0]), 0.0190)
F.disc("strap_clasp", "torso", "Gold", p[0], n[0], 0.0205, 0.0120)
F.belt(0.606, w=0.040, size=(0.034, 0.030))


# ---------------------------------------------------------------- scarf and collar
def open_front(p, d):
    return carve(d, ball(p, (0, 0.878, 0.060), (0.058, 0.040, 0.075)), 0.012)


cowl = F.cowl([
    cloth_roll(0.104, 0.106, 0.858, front=0.020, back=0.002, r=0.019, z=-0.026),
    cloth_roll(0.128, 0.134, 0.842, front=0.034, back=0.026, point=0.5, r=0.021, r_back=0.024, z=-0.024, tilt=-0.004, turn=-6),
    cloth_roll(0.136, 0.146, 0.826, front=0.050, back=0.066, point=0.8, r=0.018, r_back=0.026, z=-0.022, tilt=-0.004),
], base=(0.112, 0.026, 0.066), base_y=0.832, extra=open_front, tris=1500)
for name, a0, a1 in (("collar_l", 9, 178), ("collar_r", 182, 351)):
    a = np.radians(np.linspace(a0, a1, 17))
    G = np.array([np.stack([np.sin(a) * r, y - 0.012 * np.cos(a) * (1 - t) - 0.006 * np.cos(a) * t, np.cos(a) * (r + 0.004) - 0.030], -1) for r, y, t in ((0.083, 0.898, 1), (0.075, 0.876, 0.5), (0.071, 0.852, 0))])
    F.plate(name, "chest", G, "Navy", (0, 0.88, -0.03), 0.005, ("Gold", "tl" if a0 < 90 else "tr", 0.0085, 0.0045), back=True)
p = v3(0, 0.806, 0.1000)
hit, nn = F.on_field(cowl, 0.0, 0.806) if callable(cowl) else (p, v3(0, 0.1, 1))
n = unit(v3(0, 0.12, 1))
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)[:, None]
F.add("scarf_ring", "chest", "Gold", *sweep(np.asarray(hit) + n * 0.006 + (v3(1, 0, 0) * np.cos(a) + np.cross(n, v3(1, 0, 0)) * np.sin(a)) * 0.0215, round_profile(6) * 0.0062, n, closed=True, crease=80))

# ---------------------------------------------------------------- arms
point = lambda q: -0.020 * np.exp(-(q / 34) ** 2)
PROFILE = [(0.001, 0.050), (0.046, 0.043), (0.078, 0.018), (0.093, -0.018)]
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.062, 0.004), (0.078, -0.030), (0.087, -0.064)], (-122, 122), region="lame", nv=4, dip=point, trim=("Gold", "lbr", 0.0115, 0.0052))
    F.shoulder_plate("pauldron", s, PROFILE, (-134, 134), mat="Steel", closed=True, dip=point, trim=("Gold", "b", 0.0130, 0.0058), rivets=[(0.17, 0.70, 0.0100), (0.83, 0.70, 0.0100)])
    ax, out, fwd = F.shoulder_frame(s)
    c0 = F.j("uarm_" + TAG[s]) + v3(0.012 * s, 0, 0)
    prof = spline(np.array(PROFILE + [(0.098, -0.060)]), np.linspace(0, 1, 90))

    def cap(d, off):  # on the shoulder cap in a direction
        h, w = d @ ax, np.sqrt(np.maximum(1 - (d @ ax) ** 2, 0))
        return c0 + d * (np.interp(np.arctan2(h, w), np.arctan2(prof[:, 1], prof[:, 0])[::-1], np.hypot(prof[:, 0], prof[:, 1])[::-1]) + off)[:, None]
    g = np.radians(np.linspace(-74, 74, 15))[:, None]  # golden line from front to back above the stone
    d = unit(ax * (0.34 + 0.42 * np.cos(g)) + out * np.cos(g) * 0.46 + fwd * np.sin(g) * 0.95)
    F.add("pauldron_line", "pauldron", "Gold", *sweep(cap(d, 0.0025), half_round(0.0100, 0.0045, 4), d, crease=60), side=TAG[s])
    n = unit(out * 0.90 + ax * 0.30 + fwd * 0.42)
    x = unit(fwd - n * (fwd @ n))
    y = np.cross(n, x)
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    oval = lambda k, off: cap(unit(n + (x * np.cos(a) * 0.0265 + y * np.sin(a) * 0.0170) * k / 0.050), off)
    G = np.array([oval(k, 0.0015 + 0.0085 * math.sqrt(1 - k * k)) for k in (1.0, 0.85, 0.6, 0.3, 0.001)])
    P = outward(grid_tris(G, wrap_u=True), c0)
    F.add("pauldron_gem", "pauldron", "Sapphire", P, corner_normals(P, 70), side=TAG[s])
    F.add("pauldron_frame", "pauldron", "Leather", *sweep(oval(1.06, 0.0020), round_profile(5) * 0.0036, n, closed=True, crease=80), side=TAG[s])
    F.arm(s, r=(0.045, 0.041, 0.036, 0.030), to=0.62, tris=320)
    F.vambrace(s, r=(0.054, 0.043, 0.039, 0.045), ridge="Gold")
    F.fist(s, "Glove", 0.96, tris=900)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.108, 0.060, 0.090), r=(0.056, 0.066, 0.058, 0.043))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.476 - 0.012 * np.sin(np.pi * u), 26, 120, r=(0.114, 0.100), off=0.012, trim=("Gold", "lb", 0.0095, 0.0048), rivets=[(0.20, 0.72, 0.0085)])
    F.tasset("tasset", s, 0.588, lambda u: 0.522 - 0.014 * np.sin(np.pi * u) + 0.012 * u, 22, 112, r=(0.114, 0.098), off=0.021, trim=("Gold", "lb", 0.0095, 0.0045), rivets=[(0.22, 0.36, 0.0085)])
    F.greave(s, r=(0.059, 0.058, 0.055, 0.052, 0.058))
    F.kneecap(s, w=0.056)
    F.boot(s, (1.08, 1.0, 1.00))
F.tabard(0.586, 0.375, half=(0.038, 0.050), z=([0.60, 0.50, 0.40, 0.30], [0.110, 0.133, 0.144, 0.147]), mat="Enamel", nv=8)

# ---------------------------------------------------------------- lance or sword
if SWORD:  # a trooper's long blade
    F.sword(0.600, 0.070, half=0.0270, point=0.080)
    F.guard(span=0.098)
    F.grip(-0.096, 0.050, rows=8)
    F.ball_pommel(-0.120, 0.0225)
else:
    F.lathe("shaft", "Wood", [(0.0150, -0.345), (0.0150, -0.05), (0.0150, 0.225), (0.0145, 0.600)], 10)
    F.lathe("pommel", "Gold", [(0.0005, -0.408), (0.013, -0.403), (0.0225, -0.384), (0.0215, -0.368), (0.0150, -0.356), (0.0210, -0.352), (0.0210, -0.334), (0.0145, -0.330)], 14)
    F.lathe("ribbon_knot", "Cloak", [(0.0140, 0.570), (0.0190, 0.573), (0.0190, 0.594), (0.0140, 0.598)], 12)
    F.lathe("socket", "Gold", [(0.0140, 0.596), (0.0215, 0.600), (0.0215, 0.612), (0.0185, 0.616), (0.0185, 0.630), (0.0225, 0.634), (0.0225, 0.648), (0.0120, 0.652)], 14)
    F.lathe("spearhead", "Steel", [(0.0100, 0.640), (0.0120, 0.662), (0.0330, 0.702), (0.0200, 0.765), (0.0004, 0.840)], 4, crease=20)
    for ln, w, bend, ph in ((0.225, 0.040, 0.060, 0.0), (0.170, 0.036, 0.100, 2.0)):  # two ribbons, blown back along the shaft, broad side to the picture
        s_ = np.linspace(0, 1, 8)
        path = np.stack([0.012 * np.sin(s_ * 6 + ph) * s_, 0.584 - ln * s_, -(0.014 + bend * np.sin(s_ * 1.8) + 0.010 * np.sin(s_ * 7 + ph) * s_)], 1)
        way = np.gradient(path, axis=0)
        across = unit(np.cross(way, v3(1, 0, 0)))
        half_w = w / 2 * np.array([.5, .8, .95, 1.05, 1.15, 1.2, 1.25, 1.25])
        G = np.array([path + across * (half_w * q)[:, None] + way / np.linalg.norm(way, axis=1, keepdims=True) * (0.018 * q * (s_ > 0.9))[:, None] for q in (-1, 0, 1)])
        F.add("ribbon", "weapon", "Cloak", *sheet(F.wp(G), 0.0035, crease=70, center=F.wp((0.5, 0.4, 0))))

F.save()
