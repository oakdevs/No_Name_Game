"""Rowan, the young knight: wild copper hair with golden tips, silver plate with golden borders, blue cloak with two round clasps, sword and star shield."""
from PIL import Image

from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls, over_top
from parts_man import man
from parts_props import *

SKELETON = {
    "hip": (0.094, 0.560, 0.000), "knee": (0.114, 0.320, 0.008), "ankle": (0.138, 0.122, -0.006),
    "shoulder": (0.158, 0.790, -0.012), "neck": (0, 0.890, -0.033), "waist": 0.600,
    "elbow": (0.222, 0.642, -0.030), "hand": (0.242, 0.586, 0.118),            # holds the shield bent
    "elbow_r": (-0.228, 0.642, -0.022), "hand_r": (-0.296, 0.478, 0.024),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.520, "base": 0.10},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.090, "held": 0.010},
    "cape": [(0.122, 0.800, -0.085), (0.180, 0.570, -0.125), (0.292, 0.165, -0.125)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.580, 0.120), (0, 0.45, 0.142), (0, 0.310, 0.150)])},
}
F = Fighter("rowan", SKELETON, {
    "Skin": painted("rowan_face.png", 0.62, faces=4), "Hair": painted("rowan_hair.png", 0.72, 0.05),
    "Steel": metal("#c9c7d2"), "Gold": GOLD, "Cobalt": matte("#1b45c8", 0.66), "Navy": matte("#1e2640", 0.84),
    "Leather": matte("#5f3222", 0.58), "Glove": matte("#5b3324", 0.62), "Boot": matte("#643626", 0.58), "Sole": matte("#54301f", 0.75),
})
# ---------------------------------------------------------------- head
from head_rowan import build_head
build_head(F, F.head(scale=0.88))

# ---------------------------------------------------------------- trunk
F.trunk([(0.535, 0.108, 0.098, 0.088), (0.598, 0.104, 0.098, 0.086), (0.665, 0.112, 0.108, 0.090), (0.740, 0.127, 0.118, 0.097), (0.800, 0.117, 0.097, 0.091), (0.840, 0.083, 0.066, 0.071)])
F.cuirass(0.566, 0.832)
V = lambda a: 0.676 + 0.062 * np.clip(np.abs(a) / 58, 0, 1) ** 0.9
F.trunk_plate("breast", lambda a: V(a) + 0.002, 0.796, -74, 74, off=0.005, keel=0.005)
F.trunk_band("breast_v", V, -76, 76, "Gold", 0.0210, 0.0070, 0.0025, 33)
F.trunk_plate("belly", 0.618, lambda a: V(a) - 0.010, -34, 34, off=0.007, keel=0.005)
for s in (1, -1):  # side plates, laid over each other
    F.trunk_plate("flank", 0.618, lambda a: V(a) - 0.026 - 0.018 * np.clip((np.abs(a) - 30) / 60, 0, 1), *sorted((30 * s, 96 * s)), off=0.0045, nu=11)
    F.trunk_plate("flank_low", 0.612, lambda a: 0.640 + 0.022 * np.clip((np.abs(a) - 22) / 70, 0, 1), *sorted((22 * s, 100 * s)), off=0.0125, nu=11, nv=4)
for s in (1, -1):  # straps from the clasps down the outer chest
    p, n = F.T.on(np.array([0.790, 0.758, 0.728, 0.700, 0.676, 0.660]), np.radians(np.array([42, 50, 60, 74, 92, 112]) * s), 0.0140)
    F.add("strap", "torso", "Leather", *sweep(p, bar(0.0190, 0.0060, 0.3), n, crease=42))
F.belt(0.594, w=0.044, size=(0.042, 0.034))

# ---------------------------------------------------------------- cape, cowl, collar
F.cape(mat="Cobalt", width=(0.126, 0.200, 0.304), wrap=(62, 88, 104), depth=(0.050, 0.098, 0.186), z=(-0.070, -0.078, -0.084), hem=0.172, top=0.808, folds=5, fold=0.038, wave=-0.016, nu=23, nv=9, trim=("Gold", "blr", 0.0240, 0.0060))
COWL = F.cowl([
    cloth_roll(0.108, 0.094, 0.852, front=0.020, back=0.002, r=0.017, z=-0.030),
    cloth_roll(0.146, 0.114, 0.846, front=0.040, back=0.040, r=0.0225, r_front=0.0165, z=-0.026, turn=8),
    cloth_roll(0.180, 0.136, 0.838, front=0.060, back=0.088, point=0.7, r=0.0240, r_front=0.0175, r_back=0.028, z=-0.028),
    cloth_roll(0.196, 0.144, 0.818, front=0.068, back=0.132, point=0.9, r=0.0200, r_front=0.0175, r_back=0.030, z=-0.032),
], base=(0.150, 0.024, 0.066), base_y=0.826, blend=0.0045, mat="Cobalt", tris=1280)
stand_collar(F, 0.828, 0.893, (0.092, 0.084), (0.103, 0.094), -0.030, open_=4, open_top=42, mat="Cobalt", trim=("Gold", 0.0115, 0.0055), notch=0.004, back_up=-0.004)
q = np.radians(np.arange(0, 360, 20))
F.tube("shirt", "chest", "Navy", np.array([np.stack([np.sin(q) * r, 0 * q + y, np.cos(q) * r - 0.020], -1) for r, y in ((0.0530, 0.852), (0.0575, 0.856), (0.0615, 0.851), (0.0670, 0.832), (0.0800, 0.815))]), 60)
for s in (1, -1):
    hit, n = F.on_field(COWL, 0.084 * s, 0.784)
    n = unit(unit(n) + v3(0.10 * s, 0.05, 1.0))
    c = hit + n * 0.004
    turned_piece(F, "clasp", "chest", "Gold", [(0.0270, -0.010), (0.0270, 0.0040), (0.0205, 0.0045)], c, n, 22)
    ring(F, "clasp_rim", "chest", "Gold", c + n * 0.0045, n, 0.0240, 0.0050, 6, 22)
    F.add("clasp_boss", "chest", "Gold", *dome(c + n * 0.0035, n, 0.0190, 0.0105, 16, 4))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.072, 0.000), (0.090, -0.034), (0.103, -0.066)], (-132, 132), region="lame", center=(0.012, 0.000, 0.002), lean=(0.20, 0.98, 0.02), nv=4, trim=("Gold", "lbr", 0.0175, 0.0062))
    F.shoulder_plate("pauldron", s, [(0.001, 0.036), (0.046, 0.032), (0.080, 0.011), (0.101, -0.022)], (-138, 138), closed=True, lean=(0.32, 0.95, 0.02), trim=("Gold", "b", 0.0085, 0.0055), rivets=[(0.20, 0.70, 0.0095), (0.80, 0.70, 0.0095)])
    F.arm(s, "Navy", r=(0.039, 0.044, 0.043, 0.035), to=0.66, tris=320)
    F.vambrace(s, r=(0.058, 0.047, 0.041, 0.046), crest=0.036, trims=(("Gold", 0.0165, 0.0065), ("Gold", 0.0170, 0.0068)))
    F.fist(s, "Glove", 1.02)

# ---------------------------------------------------------------- hips and legs
F.trousers("Navy", hip_r=(0.110, 0.062, 0.092), r=(0.057, 0.068, 0.060, 0.044))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.550, lambda u: 0.448 - 0.024 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) + 0.006 * u, 22, 128, r=(0.116, 0.101), off=0.012, trim=("Gold", "lb", 0.0145, 0.0060), rivets=[(0.17, 0.62, 0.0080)])
    F.tasset("tasset", s, 0.576, lambda u: 0.496 - 0.022 * u * (1 - u) * 4 + 0.010 * u, 18, 124, r=(0.116, 0.099), off=0.022, trim=("Steel", "lbr", 0.0080, 0.0032), rivets=[(0.17, 0.42, 0.0095)])
    F.greave(s, r=(0.064, 0.064, 0.060, 0.055, 0.061), trims=(("Gold", 0.0180, 0.0064), ("Gold", 0.0180, 0.0074)))
    F.kneecap(s, w=0.059, full=True, trim=("Gold", 0.0125, 0.0058))
    F.boot(s, (1.22, 1.02, 1.04))
F.tabard(0.572, 0.336, half=(0.046, 0.059), z=([0.60, 0.50, 0.40, 0.30], [0.112, 0.139, 0.151, 0.154]), mat="Cobalt", trim=("Gold", 0.0145, 0.0052))
F.gem("tabard_gem", "dyn:tabard0", "Gold", (0, 0.396, 0.1575), v3(0, 0.10, 1), v3(0, 1, 0), 0.030, 0.044, 0.014)

# ---------------------------------------------------------------- sword
F.sword(0.520, 0.074, half=0.0300, point=0.075, flat=0.004, taper=0.98)
F.guard(0.100, top=(0.082, 0.072, 0.070, 0.086), low=(0.044, 0.050, 0.044, 0.056), deep=(0.0190, 0.0140, 0.0095))
W = F.bones["weapon"][1]
for q in (1, -1):
    F.gem("blade_gem", "weapon", "Gold", F.wp((0.0115 * q, 0.122, 0)), W[:, 0] * q, W[:, 1], 0.0165, 0.0360, 0.0065)
F.grip(-0.090, 0.050, 0.0140)
turned_piece(F, "pommel", "weapon", "Gold", [(0.0005, -0.0100), (0.0190, -0.0100), (0.0240, -0.0050), (0.0240, 0.0050), (0.0190, 0.0100), (0.0005, 0.0100)], F.wp((0, -0.112, 0)), W[:, 0], 20)
for q in (1, -1):
    F.add("pommel_boss", "weapon", "Gold", *dome(F.wp((0.0085 * q, -0.112, 0)), W[:, 0] * q, 0.0160, 0.0080, 14, 3))

# ---------------------------------------------------------------- shield with the eight-rayed star
right = [(0.0, 0.272), (0.045, 0.264), (0.095, 0.249), (0.140, 0.224), (0.158, 0.206), (0.158, 0.150), (0.154, 0.060), (0.142, -0.030), (0.118, -0.115), (0.080, -0.190), (0.040, -0.242), (0.0, -0.272)]
on_s = F.heater_shield(right, 0.090, mat="Cobalt", curve_=1.1, line=0.022, w=0.028)
z_ = F.bones["shield"][1][:, 2]
SY = 0.030
spot = lambda p, up: on_s(np.array([p + np.array([0, SY])]), up)[0]
tri = []
for i, r in enumerate((0.110, 0.098, 0.162, 0.098, 0.110, 0.098, 0.180, 0.098)):
    d, e = np.array([math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)]), np.array([-math.sin(i * math.pi / 4), math.cos(i * math.pi / 4)])
    w = 0.0170 if i % 2 == 0 else 0.0130
    top, tip = spot(d * 0.012, 0.0140), spot(d * r, 0.0020)
    for q in (1, -1):
        tri.append([top, spot(d * 0.026 + e * w * q, 0.0010), tip])
P = facing(np.array(tri), np.broadcast_to(z_, (len(tri), 3, 3)))
F.add("shield_star", "shield", "Gold", P, corner_normals(P, 8))
F.disc("shield_boss", "shield", "Gold", spot(np.zeros(2), 0.006), z_, 0.0310, 0.0190)
F.save()
