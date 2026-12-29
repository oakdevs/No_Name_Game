"""Draven, the lantern warden: plate with gold trim, blue mantle and cape, curly hair with grey temples, lance and lantern."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls, fit_hair
from parts_man import man
from parts_props import *

SKELETON = {
    "hip": (0.090, 0.572, 0.000), "knee": (0.108, 0.330, 0.008), "ankle": (0.128, 0.126, -0.006),
    "shoulder": (0.150, 0.805, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow_r": (-0.212, 0.655, -0.022), "hand_r": (-0.276, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.206, 0.652, -0.030), "hand": (0.236, 0.655, 0.145),         # holds the lantern in front of him
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.70, "base": 0.53},
    "cape": [(0.118, 0.810, -0.085), (0.168, 0.580, -0.120), (0.268, 0.180, -0.110)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.45, 0.138), (0, 0.330, 0.146)]),
               "lantern0": ("hand_l", 2, [(0.236, 0.655, 0.145), (0.236, 0.455, 0.145)])},
}
F = Fighter("draven", SKELETON, {
    "Skin": painted("draven_face.png", 0.62, faces=4), "Hair": painted("draven_hair.png", 0.55, 0.06),
    "Steel": metal("#bfbccc"), "Gold": GOLD, "Sapphire": metal("#1a6ad8", 0.16, 0.2, glow=0.25),
    "Cloak": matte("#1c3aa4", 0.80), "Shirt": matte("#262f50", 0.82), "Glow": matte("#ff9a28", 0.4, glow=0.85), "Flame": matte("#fff0a0", 0.4, glow=1.0),
    "Leather": matte("#6a3f28", 0.62), "Glove": matte("#5c3322", 0.66), "Wood": matte("#6b3a22", 0.60), "Boot": matte("#64402c", 0.60), "Sole": matte("#4a2c1e", 0.75),
})
# ---------------------------------------------------------------- head
from head_draven import build_head
build_head(F, F.head(scale=0.92))

# ---------------------------------------------------------------- trunk
F.trunk([(0.545, 0.104, 0.094, 0.086), (0.606, 0.102, 0.098, 0.086), (0.675, 0.108, 0.108, 0.090), (0.750, 0.120, 0.116, 0.096), (0.810, 0.112, 0.094, 0.090), (0.850, 0.080, 0.064, 0.070)])
F.cuirass(0.575, 0.842)
F.trunk_plate("breast", lambda a: 0.700 + 0.034 * np.clip(np.abs(a) / 58, 0, 1) ** 0.9, 0.815, -74, 74, off=0.005, keel=0.005, trim=("Gold", "b", 0.0130, 0.0055))
F.trunk_plate("belly", 0.625, lambda a: 0.692 + 0.030 * np.clip(np.abs(a) / 58, 0, 1), -60, 60, off=0.005, keel=0.005)
F.trunk_band("breast_v", lambda a: 0.760 + 0.052 * np.clip(np.abs(a) / 34, 0, 1), -34, 34, "Gold", 0.011, 0.0055, 0.0095, 17)
strap_y = lambda a: 0.7225 - 0.00215 * np.asarray(a) * -1
F.trunk_band("bandolier", strap_y, -66, 46, "Leather", 0.030, 0.0075, 0.0105, 27)
p, n = F.T.on(np.array([0.700]), np.radians(np.array([-10.5])), 0.0185)
y = unit(v3(0.60, 0.80, 0))
x = np.cross(y, n[0])
F.add("strap_buckle", "torso", "Gold", *sweep(np.array([p[0] + x * a * 0.017 + y * b * 0.018 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]), bar(0.0085, 0.0070, 0.3), n[0], closed=True, crease=38))
F.belt(0.606, w=0.040, off=0.007, size=(0.036, 0.030))

# ---------------------------------------------------------------- cape, mantle, collar
F.cape(mat="Cloak", width=(0.118, 0.182, 0.268), wrap=(62, 88, 104), depth=(0.050, 0.092, 0.160), z=(-0.070, -0.078, -0.082), hem=0.190, top=0.815, folds=5, fold=0.036, wave=-0.022, nu=25, nv=8, trim=("Gold", "blr", 0.0250, 0.0055))
F.capelet((0.084, 0.870, 0.078, -0.030), (0.222, 0.752, 0.136, 0.128, -0.022, -0.072, -0.020), bulge=(0.062, 0.050, 0.040), folds=2.3, depth=0.008, trim=("Gold", 0.0125, 0.0050))
F.cowl([
    cloth_roll(0.098, 0.090, 0.874, front=0.034, back=0.006, r=0.018, z=-0.030, tilt=0.002),
    cloth_roll(0.142, 0.112, 0.855, front=0.028, back=0.050, r=0.021, r_front=0.013, z=-0.024),
    cloth_roll(0.176, 0.128, 0.828, front=0.000, back=0.110, point=0.7, r=0.020, r_front=0.012, r_back=0.030, z=-0.030),
], base=(0.130, 0.024, 0.070), base_y=0.826, tris=940)
stand_collar(F, 0.868, 0.920, (0.066, 0.064), (0.074, 0.072), -0.026, open_=26, notch=0.010)
F.disc("clasp", "chest", "Gold", (0, 0.818, 0.128), (0, 0.25, 1), 0.0255, 0.013, boss="Sapphire")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.064, 0.000), (0.076, -0.030), (0.083, -0.058)], (-132, 132), region="lame", nv=4, trim=("Gold", "lbr", 0.0130, 0.0055), rivets=[(0.86, 0.45, 0.0070)])
    F.shoulder_plate("pauldron", s, [(0.001, 0.022), (0.040, 0.019), (0.068, 0.004), (0.082, -0.022)], (-138, 138), closed=True, trim=("Gold", "b", 0.0125, 0.0055))
    F.arm(s, r=(0.043, 0.041, 0.038, 0.032), tris=280, to=0.66)
    F.vambrace(s, r=(0.053, 0.042, 0.037, 0.043), ridge="Gold")
F.fist(-1, "Glove", 0.98)
fist_across(F, 1, (-1, 0, 0), "Glove", 0.98, grip=0.009)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.108, 0.060, 0.090), r=(0.054, 0.063, 0.056, 0.043), tris=700)
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.478 - 0.022 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) + 0.010 * u, 24, 150, r=(0.114, 0.100), off=0.012, back=True, trim=("Gold", "lb", 0.0125, 0.0055))
    F.tasset("tasset", s, 0.586, lambda u: 0.512 - 0.016 * u * (1 - u) * 4 + 0.008 * u, 22, 146, r=(0.114, 0.098), off=0.022, back=True, trim=("Steel", "lbr", 0.007, 0.003), rivets=[(0.16, 0.30, 0.0115), (0.16, 0.74, 0.0115)])
    F.greave(s, r=(0.059, 0.058, 0.055, 0.052, 0.058))
    F.kneecap(s, w=0.056, full=True)
    F.boot(s, (1.10, 1.0, 1.02))
F.tabard(0.582, 0.336, half=(0.042, 0.055), z=([0.60, 0.50, 0.40, 0.30], [0.110, 0.134, 0.146, 0.149]), mat="Cloak", gem=("Gold", 0.425, 0.034, 0.054))

# ---------------------------------------------------------------- lance and lantern
F.lathe("shaft", "Wood", [(0.0150, -0.395), (0.0150, -0.1), (0.0150, 0.2), (0.0150, 0.540)], 10)
F.ball_pommel(-0.412, 0.0295)
for y in (-0.175, 0.105, 0.340):
    F.lathe("shaft_ring", "Gold", [(0.0145, y - 0.0185), (0.0205, y - 0.0180), (0.0205, y - 0.0115), (0.0180, y - 0.0100), (0.0180, y + 0.0100), (0.0205, y + 0.0115), (0.0205, y + 0.0180), (0.0145, y + 0.0185)], 11)
F.lathe("socket", "Gold", [(0.0145, 0.500), (0.0210, 0.502), (0.0210, 0.520), (0.0190, 0.524), (0.0205, 0.536), (0.0300, 0.540), (0.0300, 0.554), (0.0200, 0.557)], 16)
F.spearhead(0.552, 0.700, half=0.0285, thick=0.0200, belly=0.10)
lantern(F, (0.236, 0.672, 0.145), h=0.175, r=0.043)
F.save()
