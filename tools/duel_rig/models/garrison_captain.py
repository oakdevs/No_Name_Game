"""The garrison captain (Halen): silver plate with gold edges, red cloak with a star clasp, brown quiff with grey temples, big moustache, sword and star shield."""
from parts import *
from parts_finery import star
from parts_man import man
from parts_props import *

SKELETON = {
    "hip": (0.094, 0.572, 0.000), "knee": (0.116, 0.326, 0.008), "ankle": (0.142, 0.126, -0.006),
    "shoulder": (0.160, 0.803, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow": (0.226, 0.652, -0.030), "hand": (0.246, 0.596, 0.118),            # holds the shield bent
    "elbow_r": (-0.232, 0.652, -0.022), "hand_r": (-0.300, 0.486, 0.024),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.530, "base": 0.10},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.078, "held": -0.010},
    "cape": [(0.122, 0.810, -0.085), (0.180, 0.580, -0.122), (0.290, 0.170, -0.112)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.590, 0.120), (0, 0.45, 0.140), (0, 0.315, 0.148)])},
}
F = Fighter("garrison_captain", SKELETON, {
    "Skin": painted("garrison_captain_face.png", 0.62, faces=4), "Hair": painted("garrison_captain_hair.png", 0.55, 0.06),
    "Steel": metal("#c4c0cc"), "Gold": GOLD, "Ruby": metal("#d01c1c", 0.16, 0.2, glow=0.22),
    "Cloak": matte("#921822", 0.80), "Sash": matte("#8c2424", 0.76), "SashEdge": matte("#b04038", 0.70), "Shirt": matte("#232c4a", 0.82), "Blue": matte("#1d46b0", 0.45),
    "Leather": matte("#6a3b28", 0.62), "Boot": matte("#6b4030", 0.60), "Sole": matte("#54301f", 0.75),
})
# ---------------------------------------------------------------- head
FACE = ((0.7740, 0.0130), (0.7800, 0.0260), (0.7900, 0.0400), (0.8000, 0.0520), (0.8100, 0.0568), (0.8200, 0.0582), (0.8400, 0.0612), (0.8600, 0.0635), (0.8800, 0.0630), (0.9000, 0.0580), (0.9200, 0.0530), (0.9400, 0.0460))
H = F.head(scale=0.93, **man(FACE, width=0.79, ear=1.18, ear_low=0.012, neck=(0.054, 0.050), nose={"y": 0.8520, "z": 0.1045, "tip": 0.0072, "bridge": 0.0054, "wing": 0.0062, "wing_x": 0.0110}))
from head_garrison_captain import captain
captain(F, H)

# ---------------------------------------------------------------- trunk
F.trunk([(0.545, 0.108, 0.098, 0.088), (0.606, 0.106, 0.100, 0.088), (0.675, 0.114, 0.110, 0.092), (0.750, 0.128, 0.120, 0.098), (0.810, 0.118, 0.098, 0.092), (0.850, 0.084, 0.066, 0.072)])
F.cuirass(0.575, 0.842)
F.trunk_plate("breast", lambda a: 0.686 + 0.030 * np.clip(np.abs(a) / 58, 0, 1) ** 0.9, 0.815, -74, 74, off=0.005, keel=0.005)
F.trunk_plate("belly", 0.625, lambda a: 0.680 + 0.026 * np.clip(np.abs(a) / 58, 0, 1), -60, 60, off=0.004, keel=0.005)
for s in (1, -1):  # golden lines that fall from the middle of the breast to the sides
    F.trunk_band("breast_line", lambda a: 0.7480 - 0.00086 * np.abs(a), *sorted((2 * s, 66 * s)), "Gold", 0.0125, 0.0055, 0.0100, 15)
F.trunk_band("bandolier", lambda a: 0.7220 - 0.00200 * np.asarray(a), -44, 50, "Sash", 0.036, 0.0085, 0.0125, 25)
for d in (-1, 1):
    F.trunk_band("bandolier_edge", lambda a, d=d: 0.7220 - 0.00200 * np.asarray(a) + d * 0.0185, -44, 50, "SashEdge", 0.0070, 0.0050, 0.0165, 19, round_=True)
F.trunk_band("sash", 0.604, 0, 360, "Sash", 0.046, 0.0110, 0.010, 28, closed=True)
for y in (-0.0205, 0.0205):
    F.trunk_band("sash_edge", 0.604 + y, 0, 360, "SashEdge", 0.0105, 0.0070, 0.0140, 28, round_=True, closed=True)

# ---------------------------------------------------------------- cape, cowl, collar
F.cape(mat="Cloak", width=(0.126, 0.198, 0.300), wrap=(62, 88, 104), depth=(0.050, 0.095, 0.170), z=(-0.070, -0.078, -0.082), hem=0.165, top=0.822, folds=5, fold=0.038, wave=-0.020, nu=27, nv=9, trim=("Gold", "blr", 0.0250, 0.0060))
F.cowl([
    cloth_roll(0.104, 0.092, 0.876, front=0.040, back=0.004, r=0.019, z=-0.030),
    cloth_roll(0.146, 0.114, 0.866, front=0.050, back=0.042, r=0.0235, r_front=0.017, z=-0.026, turn=8),
    cloth_roll(0.184, 0.130, 0.858, front=0.080, back=0.092, point=0.7, r=0.0255, r_front=0.022, r_back=0.028, z=-0.028),
    cloth_roll(0.204, 0.132, 0.836, front=0.070, back=0.138, point=0.9, r=0.0200, r_front=0.018, r_back=0.030, z=-0.032),
], base=(0.166, 0.030, 0.072), base_y=0.846, blend=0.011, tris=1500)
stand_collar(F, 0.846, 0.915, (0.076, 0.074), (0.082, 0.078), -0.026, open_=5, open_top=16, mat="Steel", trim=("Gold", 0.0120, 0.0055), notch=0.012)
bn = unit(v3(0, 0.22, 1))
bc = v3(0, 0.802, 0.121)
turned_piece(F, "clasp", "chest", "Gold", [(0.0310, -0.010), (0.0310, 0.004), (0.0005, 0.0045)], bc, bn, 24)
ring(F, "clasp_rim", "chest", "Gold", bc + bn * 0.004, bn, 0.0285, 0.0055, 5, 24)
pts = [bc + bn * 0.0042 + (v3(math.sin(D(36 * i)), 0, 0) + unit(v3(0, 1, 0) - bn * bn[1]) * math.cos(D(36 * i))) * (0.0215 if i % 2 == 0 else 0.0098) for i in range(10)]
P = np.array([[pts[i], pts[(i + 1) % 10], bc + bn * 0.0135] for i in range(10)])
P = facing(P, np.broadcast_to(bn, P.shape))
F.add("clasp_star", "chest", "Gold", P, corner_normals(P, 5))
p, n = F.T.on(np.array([0.768]), np.radians(np.array([-33.0])), 0.0200)
F.disc("medal", "torso", "Gold", p[0], n[0], 0.0290, 0.010)
ring(F, "medal_rim", "torso", "Gold", p[0] + n[0] * 0.007, n[0], 0.0265, 0.0050, 5, 22)
turned_piece(F, "medal_field", "torso", "Ruby", [(0.0205, 0.004), (0.0205, 0.0115), (0.0005, 0.0115)], p[0], n[0], 18)
F.disc("medal_boss", "torso", "Gold", p[0] + n[0] * 0.010, n[0], 0.0130, 0.009)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.070, 0.000), (0.083, -0.032), (0.092, -0.066)], (-132, 132), region="lame", nv=4, trim=("Gold", "lbr", 0.0150, 0.0060))
    F.shoulder_plate("pauldron", s, [(0.001, 0.034), (0.046, 0.030), (0.079, 0.010), (0.096, -0.022)], (-138, 138), closed=True, trim=("Gold", "b", 0.0140, 0.0060), rivets=[(0.20, 0.74, 0.0100), (0.80, 0.74, 0.0100)])
    F.arm(s, r=(0.046, 0.044, 0.041, 0.034), to=0.66)
    F.vambrace(s, r=(0.057, 0.045, 0.040, 0.046), trims=(("Gold", 0.0190, 0.0065), ("Gold", 0.0170, 0.0068)))
    F.fist(s, "Skin", 1.02, uv=0.004)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.112, 0.062, 0.094), r=(0.057, 0.068, 0.060, 0.044))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.462 - 0.028 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) + 0.006 * u, 24, 150, r=(0.118, 0.102), off=0.012, back=True, trim=("Gold", "lb", 0.0145, 0.0060))
    F.tasset("tasset", s, 0.586, lambda u: 0.508 - 0.022 * u * (1 - u) * 4 + 0.010 * u, 22, 146, r=(0.118, 0.100), off=0.022, back=True, trim=("Steel", "lbr", 0.0080, 0.0032), rivets=[(0.20, 0.30, 0.0105)])
    F.greave(s, r=(0.064, 0.063, 0.059, 0.055, 0.061))
    F.kneecap(s, w=0.059, full=True, trim=("Gold", 0.0135, 0.0060))
    F.boot(s, (1.24, 1.02, 1.04))
F.tabard(0.582, 0.336, half=(0.044, 0.053), z=([0.60, 0.50, 0.40, 0.30], [0.114, 0.138, 0.149, 0.152]), mat="Cloak", trim=("Gold", 0.0125, 0.0050), gem=None)

# ---------------------------------------------------------------- sword and shield
F.sword(0.530, 0.074, half=0.0300, point=0.070, flat=0.012, taper=1.0)
F.guard(0.098, top=(0.080, 0.070, 0.066, 0.079), low=(0.046, 0.052, 0.046, 0.034), deep=(0.0200, 0.0150, 0.0100), gem="Ruby", gem_y=0.063, gem_size=(0.0170, 0.0170))
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
for q in (1, -1):
    star(F, F.wp((0.0085 * q, 0.098, 0)), wx * q, wy, 0.0130, 0.0330, 0.0090, mat="Gold", region="weapon", pinch=0.55, name="guard_spike")
F.grip(-0.090, 0.050, 0.0145)
F.ball_pommel(-0.116, 0.0255)
R_, FACE_, BULGE = 0.165, 0.078, 0.026
F.round_shield(R_, FACE_, BULGE, "Blue", ("Gold", 0.0250, 0.0100), boss=None, back="Shirt")
S = F.bones["shield"][1]
flat = lambda x, y, up=0.0: F.sp((x, y, FACE_ + BULGE * (1 - (x * x + y * y) / R_ ** 2) + up))
for i in range(8):  # star of eight ridged rays
    d, long_ = D(45 * i), 0.126 if i % 2 == 0 else 0.098
    a, b = np.array([math.sin(d), math.cos(d)]), np.array([math.cos(d), -math.sin(d)])
    base, tip = a * 0.020, a * long_
    lo, hi = base + a * 0.018 + b * 0.0175, base + a * 0.018 - b * 0.0175
    tri = []
    for e in (lo, hi):
        tri += [[flat(*(a * 0.004), 0.013), flat(*e, 0.001), flat(*(a * 0.055), 0.0085)], [flat(*(a * 0.055), 0.0085), flat(*e, 0.001), flat(*tip, 0.0015)]]
    P = facing(np.array(tri), np.broadcast_to(S[:, 2], (4, 3, 3)))
    F.add("shield_star", "shield", "Gold", P, corner_normals(P, 8))
F.disc("shield_boss", "shield", "Gold", flat(0, 0, 0.006), S[:, 2], 0.0300, 0.0080)
F.add("shield_gem", "shield", "Ruby", *dome(flat(0, 0, 0.012), S[:, 2], 0.0225, 0.0110, 16, 4))
F.save()
