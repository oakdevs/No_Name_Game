"""Zogzog, the goblin shaman: crimson cap pulled over one eye, big nose, fur collar, bone necklace, purple tunic, staff of bones."""
from face_drawn import drawn_face
from parts_charms import bead, bone_shaft, horned_crystal, small_skull, soft_leaf, spike, tooth
from parts_fur import collar as fur_collar, strokes
from parts_goblin import *
from parts_orc import *
from parts_props import wide_sleeve
from parts_robe import mantle

SKELETON = {
    "hip": (0.086, 0.290, 0.000), "knee": (0.116, 0.186, 0.008), "ankle": (0.126, 0.080, -0.008),
    "shoulder": (0.146, 0.545, -0.012), "elbow": (0.206, 0.450, -0.024), "hand": (0.262, 0.356, 0.020),
    "neck": (0, 0.655, -0.045), "waist": 0.400,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.440, "base": 0.340},
    "chains": {"tabard0": ("hips", 4, [(0, 0.370, 0.140), (0, 0.285, 0.154), (0, 0.200, 0.160)]), "tabard1": ("hips", 4, [(0, 0.370, -0.128), (0, 0.285, -0.156), (0, 0.200, -0.172)])},
}
F = Orc("zogzog", SKELETON, {
    "Skin": painted("zogzog_face.png", 0.55, 0.10, faces=4), "EarIn": matte("#d98a58", 0.70), "Red": matte("#b31a30", 0.74, glow=0.04), "Purple": matte("#4e2449", 0.80, glow=0.04),
    "Fur": painted("zogzog_fur.png", 0.85, 0.05), "Bone": matte("#ecd3a8", 0.55), "Leaf": matte("#4f9423", 0.60, side_colour=False), "Bead": metal("#e3140f", 0.18, 0.05),
    "Leather": matte("#6e3a22", 0.58), "Gold": GOLD, "Steel": metal("#aca2a4", 0.34, 0.72), "Dark": matte("#3a2120", 0.74), "Crystal": matte("#b4ff1e", 0.20, glow=0.95),
})

# ---------------------------------------------------------------- head
from head_zogzog import head
head(F, F.head())

# ---------------------------------------------------------------- body
F.trunk([(0.290, 0.150, 0.126, 0.120), (0.360, 0.150, 0.132, 0.120), (0.410, 0.146, 0.132, 0.117), (0.470, 0.140, 0.132, 0.113), (0.530, 0.128, 0.120, 0.104), (0.580, 0.104, 0.098, 0.088), (0.625, 0.070, 0.070, 0.070)])
F.cuirass(0.345, 0.620, "Purple", rows=10, count=28)
F.belt(0.400, "Leather", w=0.044, off=0.005, size=(0.052, 0.033))
for x in (0.034, 0.066, 0.086):
    p, n = F.T.on(np.array([0.400]), np.array([math.atan2(x, 0.128)]), 0.0142)
    F.add("belt_hole", "torso", "Dark", *dome(p[0], n[0], 0.0042, 0.0010, 8, 2))
for s in (1, -1):
    F.skirt("skirt", 0.384, 0.268, (0.149, 0.132), (0.204, 0.168), "Purple", folds=0, fold=0.0, region="robe", nu=15, nv=5, a0=27 if s > 0 else -153, a1=153 if s > 0 else -27, trim=("Red", "lbr", 0.0165, 0.0055), side_drop=-0.006)
F.tabard(0.384, 0.222, half=(0.058, 0.072), z=([0.200, 0.285, 0.384], [0.166, 0.158, 0.140]), point=0.024, mat="Purple", trim=("Red", 0.0175, 0.0055))
F.tabard(0.384, 0.222, half=(0.056, 0.072), z=([0.200, 0.285, 0.384], [0.178, 0.162, 0.128]), point=0.024, mat="Purple", trim=("Red", 0.0175, 0.0055), chain="tabard1", front=-1)

# Short mantle, open wide in front.
mantle(F, [(0.080, 0.080, 0.078, 0.630, 0, 0, 0, -0.012), (0.168, 0.110, 0.108, 0.600, 0, 0, 0, -0.014), (0.232, 0.130, 0.134, 0.552, 0, 0.004, 0, -0.018), (0.262, 0.150, 0.152, 0.476, 0, 0.032, -0.020, -0.022)],
       "Purple", ("Red", 0.0185, 0.0055), open_=48, folds=0, depth=0.0, nu=37, fine=6)

# Neck cloth: two folds that meet in a point.
a = np.radians(np.linspace(-180, 180, 37))
near = np.clip(1 - np.abs(np.degrees(a)) / 75, 0, 1)
G = []
for v in (0, 0.07, 0.20, 0.36, 0.46, 0.60, 0.80, 1):
    top = 0.688 - 0.042 * near ** 1.2
    low_ = 0.610 - 0.062 * near ** 1.1
    out = np.interp(v, [0, 0.07, 0.20, 0.36, 0.46, 0.60, 0.80, 1], [-0.005, 0.004, 0.006, 0.0, 0.004, 0.012, 0.012, 0.0])
    y = top + (low_ - top) * v
    rx, rf, rb = 0.092 + 0.010 * v + out, 0.122 + 0.002 * v + out, 0.082 + 0.012 * v + out
    G.append(np.stack([rx * np.sin(a), y, np.where(np.cos(a) > 0, rf, rb) * np.cos(a) * (1 + 0.02 * near ** 6) - 0.014], -1))
F.cloth("neckcloth", "chest", "Red", np.array(G), 0.006, 60, (0, 0.62, -0.02))

# Fur over the shoulders.
strokes(F.picture("zogzog_fur.png"), root="#74503a", body="#a88062", light="#c39c7c", tip="#d8b797", contrast=0.12, hairs=2200)
HALF = [(30, (0.066, 0.612, 0.112), (0.084, 0.552, 0.128)), (52, (0.086, 0.655, 0.080), (0.166, 0.566, 0.104)), (90, (0.094, 0.680, -0.018), (0.236, 0.580, -0.026)), (132, (0.074, 0.688, -0.070), (0.200, 0.578, -0.140))]
KEYS = HALF + [(180, (0.0, 0.690, -0.090), (0.0, 0.572, -0.180))] + [(360 - g, tuple(np.array(p) * [-1, 1, 1]), tuple(np.array(q) * [-1, 1, 1])) for g, p, q in HALF[::-1]]
fur_collar(F, "fur", KEYS, [(0.28, 1.12, 11, 1.0), (0.02, 0.90, 9, 1.0), (-0.14, 0.58, 7, 0.85)], bulge=0.050, thick=0.036, lean=14, seed=4, front=0.75, region="capelet", jitter=0.16, longest=(180, 0.14, 24), shadow=0.17, split=0.50, blunt=1.10, across=6, along=7, uneven=0.18)

# Necklace.
n = v3(0, 0.10, 1)
small_skull(F, v3(0, 0.531, 0.139), v3(0, -0.05, 1), 0.060)
for s in (1, -1):
    at_s = lambda x, y, z: v3(x * s, y, z)
    bead(F, at_s(0.063, 0.592, 0.126), 0.0098, "Leather", sides=10, rows=6)
    bead(F, at_s(0.048, 0.571, 0.135), 0.0112, "Bead")
    bead(F, at_s(0.0305, 0.555, 0.139), 0.0100, "Leaf")
    for x, y, z in ((0.0555, 0.582, 0.131), (0.0395, 0.562, 0.138), (0.0400, 0.549, 0.138)):
        bead(F, at_s(x, y, z), 0.0048, "Gold", sides=8, rows=5)
    tooth(F, at_s(0.066, 0.588, 0.130), at_s(0.094, 0.534, 0.128), 0.0140)
    tooth(F, at_s(0.0440, 0.557, 0.138), at_s(0.0570, 0.490, 0.140), 0.0128)
    bead(F, at_s(0.0915, 0.531, 0.130), 0.0042, "Gold", sides=8, rows=5)
    soft_leaf(F, at_s(0.0915, 0.529, 0.131), v3(0.02 * s, -1, 0.06), v3(0.25 * s, 0.05, 1), 0.072, 0.0165, "EarIn" if s > 0 else "Leaf", "chest", steps=8, tone=(1.1, 0.92, 0.55) if s > 0 else None)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    wide_sleeve(F, s, r=(0.052, 0.062, 0.075), end=0.42, mat="Purple", hem=("Red", 0.0190, 0.0060), fold=0.0025, lead=0.03, rows=8, count=20, sag=0.016)
    F.arm(s, "Skin", r=(0.040, 0.038, 0.037, 0.032), wrinkles=0, tris=300, to=0.92, uv=0.004)
    F.fist(s, "Skin", 1.10, tris=700, uv=0.004, tint=(0.70, 0.72, 0.60), second=s > 0)

# ---------------------------------------------------------------- legs
F.trousers("Purple", hip_r=(0.146, 0.060, 0.114), r=(0.074, 0.082, 0.076, 0.050), puff=0.004, folds=0.003, tris=900)
for s in (1, -1):
    F.stomper(s, size=(0.86, 0.86, 0.85), mat="Leather", toe="Leather", sole="Leather", rivets=(), tint=(0.96, 0.62), tris=620)
    F.leg_ring("boot_shaft", s, "Leather", ((0.060, 0.120), (0.066, 0.104), (0.070, 0.084), (0.074, 0.066)), count=20)
    F.leg_ring("boot_cuff", s, "Leather", ((0.066, 0.1690), (0.0800, 0.1705), (0.0850, 0.1660), (0.0860, 0.1400), (0.0850, 0.1130), (0.0800, 0.1080), (0.066, 0.1090)), count=26)
    t = TAG[s]
    an, kn = F.j("foot_" + t), F.j("shin_" + t)
    m = rot((0, 1, 0), 9 * s)
    for i in range(8):
        g = D(45 * i + 10)
        d = m @ v3(math.sin(g), 0, math.cos(g))
        c = an + (kn - an) * ((0.140 - an[1]) / (kn[1] - an[1]))
        F.add("stud", "shin", "Steel", *dome(c + d * 0.0865, d, 0.0115, 0.0085, 10, 3), side=t)

# ---------------------------------------------------------------- staff
U = 0.00083
y = lambda px: (560 - px) * U
bone_shaft(F, y(990), y(396), [y(q) for q in (828, 718, 612, 505)], r=0.0148, knob=0.0225)
F.lathe("staff_wood", "Leather", [(0.0140, y(398)), (0.0150, y(380)), (0.0142, y(345)), (0.0158, y(300)), (0.0170, y(262)), (0.0190, y(236)), (0.0150, y(222))], 10, crease=70)
for a, b in ((330, 300), (300, 268)):
    F.lathe("staff_wrap", "Red", [(0.0150, y(a)), (0.0235, y(a - 4)), (0.0250, y((a + b) / 2)), (0.0235, y(b + 4)), (0.0150, y(b))], 14, crease=70)
horned_crystal(F, y(236), [(0.004, 0.0), (0.026, 0.022), (0.052, 0.058), (0.058, 0.092), (0.044, 0.116), (0.026, 0.122)], gem=(0.0325, 0.040, 0.108, 0.178), wood="Leather")
W = F.bones["weapon"][1]
soft_leaf(F, F.wp((0.004, y(262), 0.018)), W @ v3(0, 0.05, 1), W @ v3(0.2, 1, 0), 0.070, 0.0120, "Leaf", "weapon", bend=-0.55)
F.save()
