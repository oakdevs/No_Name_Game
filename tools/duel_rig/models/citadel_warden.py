"""The citadel warden (Dori): old warrior woman, thick silver twists and two braids with golden clasps, fur collar, lilac plate with golden points, long broad spear."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls, curl, fit_hair, over_top
from parts_finery import hoops
from parts_hair import plait
from parts_man import man
from parts_poles import outline_blade
from parts_props import *

SKELETON = {
    "hip": (0.092, 0.572, 0.000), "knee": (0.112, 0.326, 0.008), "ankle": (0.142, 0.126, -0.006),
    "shoulder": (0.156, 0.800, -0.012), "neck": (0, 0.912, -0.033), "waist": 0.612,
    "elbow": (0.226, 0.652, -0.022), "hand": (0.292, 0.482, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.860, "base": 0.440},
    "cape": [(0.122, 0.810, -0.090), (0.178, 0.580, -0.125), (0.285, 0.170, -0.112)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.122), (0, 0.45, 0.140), (0, 0.285, 0.150)]),
               "hairbraid0": ("head", 4, [(0.086, 0.880, 0.060), (0.089, 0.800, 0.132), (0.087, 0.720, 0.158), (0.086, 0.630, 0.160)]),
               "hairbraid1": ("head", 4, [(-0.086, 0.880, 0.060), (-0.089, 0.800, 0.132), (-0.087, 0.720, 0.158), (-0.086, 0.630, 0.160)])},
}
F = Fighter("citadel_warden", SKELETON, {
    "Skin": painted("citadel_warden_face.png", 0.62, faces=4), "Hair": painted("citadel_warden_hair.png", 0.52, 0.05), "Fur": painted("citadel_warden_fur.png", 0.85, 0.06),
    "Lilac": metal("#8a7ca2", 0.34, 0.45), "Steel": metal("#bdb8c6"), "Gold": GOLD, "Cloak": matte("#232356", 0.80), "Shirt": matte("#20244a", 0.82),
    "Leather": matte("#4a3034", 0.60), "Boot": matte("#4c363e", 0.58), "Sole": matte("#43302f", 0.72),
})
# ---------------------------------------------------------------- head
from head_citadel_warden import build_head
build_head(F, F.head(scale=0.92))
ribbons(F.picture("citadel_warden_fur.png"), [("#7d6856", "#b5a08a", "#dccab6", "#c8b49e"), ("#725e4e", "#a8937e", "#d0bda8", "#bba791")] * 4, dark=0.35)

# ---------------------------------------------------------------- trunk
F.trunk([(0.500, 0.116, 0.112, 0.092), (0.545, 0.110, 0.104, 0.090), (0.606, 0.100, 0.098, 0.086), (0.675, 0.108, 0.108, 0.090), (0.750, 0.122, 0.116, 0.096), (0.810, 0.114, 0.094, 0.090), (0.850, 0.080, 0.062, 0.070)])
F.cuirass(0.578, 0.842, "Shirt")
for i, (tip, rise, wide, top) in enumerate(((0.524, .00150, 78, 0.640), (0.596, .00125, 84, 0.690), (0.650, .00100, 84, 0.750), (0.700, .00105, 76, 0.790), (0.746, .00110, 62, 0.815), (0.782, .00100, 44, 0.830))):
    F.trunk_plate("chevron", lambda a, t=tip, r=rise: t + r * np.abs(a), top, -wide, wide, mat="Lilac", off=0.0060 + 0.0014 * i, keel=0.006, nu=13, nv=4, trim=("Gold", "b", 0.0135, 0.0058))

# ---------------------------------------------------------------- cape, collar, fur
F.cape(mat="Cloak", width=(0.126, 0.198, 0.292), wrap=(62, 88, 104), depth=(0.050, 0.095, 0.170), z=(-0.072, -0.080, -0.084), hem=0.170, top=0.826, folds=5, fold=0.036, wave=-0.020, nu=25, nv=8, trim=("Gold", "blr", 0.0230, 0.0058))
stand_collar(F, 0.838, 0.892, (0.070, 0.068), (0.064, 0.062), -0.026, open_=2, open_top=9, mat="Shirt", trim=("Gold", 0.0105, 0.0050), notch=0.010)
F.fur_collar([(0.166, 0.124, -0.002, 16, 1.0, 0.95, 1.22), (0.148, 0.112, 0.018, 14, 1.0, 0.55, 1.20), (0.112, 0.094, 0.032, 12, 1.0, 0.20, 1.10), (0.080, 0.076, 0.036, 9, 1.0, -0.05, 0.85)], 0.858, z=-0.034, open_=44, size=0.0345, length=0.086, steps=5, lift=0.62)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.070, 0.000), (0.084, -0.030), (0.093, -0.062)], (-132, 132), region="lame", nv=4, mat="Lilac", trim=("Gold", "lbr", 0.0150, 0.0060))
    F.shoulder_plate("pauldron", s, [(0.001, 0.034), (0.046, 0.030), (0.079, 0.010), (0.095, -0.020)], (-138, 138), closed=True, mat="Lilac", trim=("Gold", "b", 0.0135, 0.0060), rivets=[(0.22, 0.72, 0.0100), (0.78, 0.72, 0.0100)])
    F.arm(s, r=(0.045, 0.044, 0.041, 0.034), to=0.66, tris=300)
    F.vambrace(s, r=(0.056, 0.045, 0.040, 0.046), trims=(("Gold", 0.0180, 0.0065), ("Gold", 0.0170, 0.0068)))
    F.fist(s, "Skin", 1.00, uv=0.004, tris=820, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.112, 0.062, 0.094), r=(0.057, 0.066, 0.059, 0.044), tris=720)
for s in (1, -1):
    F.tasset("tasset_low", s, 0.555, lambda u: 0.494 - 0.066 * np.clip(u / 0.45, 0, 1) ** 0.8 + 0.012 * u, 26, 150, r=(0.120, 0.102), off=0.012, mat="Lilac", back=True, trim=("Gold", "lb", 0.0145, 0.0060), rivets=[(0.18, 0.62, 0.0085)])
    F.tasset("tasset", s, 0.606, lambda u: 0.548 - 0.056 * np.clip(u / 0.45, 0, 1) ** 0.8 + 0.012 * u, 24, 148, r=(0.116, 0.098), off=0.021, mat="Lilac", back=True, trim=("Gold", "lb", 0.0145, 0.0060), rivets=[(0.18, 0.52, 0.0095)])
    F.greave(s, r=(0.063, 0.062, 0.058, 0.054, 0.060))
    F.kneecap(s, w=0.058, full=True, trim=("Gold", 0.0135, 0.0060))
    F.boot(s, (1.22, 1.02, 1.04))
F.tabard(0.530, 0.284, half=(0.046, 0.060), z=([0.58, 0.50, 0.40, 0.28], [0.112, 0.134, 0.148, 0.153]), mat="Cloak", trim=("Gold", 0.0125, 0.0050), gem=None)

# ---------------------------------------------------------------- spear
F.grip(-0.392, 0.290, 0.0155, pitch=0.045, sides=8, groove=0.0014, rows=22)
for y0, y1 in ((-0.420, -0.385), (0.278, 0.320)):
    F.lathe("ferrule", "Gold", [(0.0150, y0), (0.0195, y0 + 0.001), (0.0195, y0 + 0.010), (0.0178, y0 + 0.012), (0.0178, y1 - 0.012), (0.0195, y1 - 0.010), (0.0195, y1 - 0.001), (0.0150, y1)], 12)
F.ball_pommel(-0.440, 0.0290)
F.lathe("cone", "Lilac", [(0.0370, 0.330), (0.0345, 0.348), (0.0290, 0.405), (0.0255, 0.452), (0.0200, 0.457)], 14)
F.lathe("cone_rim", "Gold", [(0.0180, 0.316), (0.0390, 0.318), (0.0420, 0.322), (0.0420, 0.332), (0.0385, 0.344), (0.0345, 0.347)], 16)
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
for y, r, w, peak in ((0.374, 0.0322, 0.0110, 0.024), (0.424, 0.0280, 0.0150, 0.042)):  # golden points round the cone
    h = y + peak * (np.abs(np.sin(a)) - 0.4)
    q = np.stack([np.sin(a) * r, h, np.cos(a) * r], -1)
    o = F.wp(np.stack([np.sin(a), 0 * a, np.cos(a)], -1)) - F.wp((0, 0, 0))
    F.add("cone_point", "weapon", "Gold", *sweep(F.wp(q), bar(w, 0.0055, 0.3), o, closed=True, crease=40))
edge = [(0.860, 0.0), (0.820, 0.0075), (0.730, 0.0170), (0.630, 0.0240), (0.530, 0.0280), (0.442, 0.0290)]
outline_blade(F, "blade", edge, [(y, z * 0.55) for y, z in edge], [(y, 0.0) for y, _ in edge], ("Steel", "Steel"), (0.0065, 0.0135))
F.save()
