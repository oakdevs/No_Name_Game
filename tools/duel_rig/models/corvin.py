"""Corvin, the thief: red hood slipped to one side, black spikes with a rose streak, teal scarf, dark coat with gold edges, two curved daggers."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls
from parts_layers import fold_layer
from parts_man import man
from parts_props import *
from parts_shroud import loft

SKELETON = {
    "hip": (0.066, 0.545, 0.000), "knee": (0.088, 0.322, 0.008), "ankle": (0.124, 0.122, -0.010),
    "shoulder": (0.122, 0.745, -0.012), "neck": (0, 0.873, -0.030), "waist": 0.626,
    "elbow": (0.176, 0.626, -0.024), "hand": (0.248, 0.468, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.295, -0.020), "base": (0.055, 0.020)},
    "weapon_l": {"hand": "l", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.295, -0.020), "base": (0.055, 0.020)},
}
F = Fighter("corvin", SKELETON, {
    "Skin": painted("corvin_face.png", 0.62, faces=4), "Hair": painted("corvin_hair.png", 0.66, 0.03),
    "Hood": matte("#93301f", 0.88), "Scarf": matte("#11676a", 0.82), "Coat": matte("#3a282a", 0.80), "Patch": matte("#d98c4e", 0.80), "Thread": matte("#e8a458", 0.7),
    "Leather": matte("#573530", 0.60), "Glove": matte("#5a342b", 0.64), "Boot": matte("#5c3a33", 0.58), "Sole": matte("#4c2f2a", 0.72),
    "Gold": GOLD, "Steel": metal("#c9c8dc", 0.24),
})
# ---------------------------------------------------------------- head
from head_corvin import build_head
H = F.head(scale=0.87)
build_head(F, H)

# ---------------------------------------------------------------- coat
F.trunk([(0.520, 0.092, 0.078, 0.080), (0.626, 0.086, 0.070, 0.076), (0.700, 0.098, 0.073, 0.082), (0.750, 0.104, 0.074, 0.080), (0.800, 0.082, 0.060, 0.068), (0.850, 0.050, 0.048, 0.050)])
F.cuirass(0.585, 0.842, "Coat")
F.trunk_band("coat_seam", 0.690, -1.5, 1.5, "Leather", 0.10, 0.003, 0.002, 3)
F.belt(0.626, w=0.042, off=0.007, size=(0.034, 0.028))
for s in (1, -1):
    p, n = F.T.on(np.array([0.626]), np.array([D(42 * s)]), 0.0145)
    F.add("belt_stud", "torso", "Gold", *dome(p[0], n[0], 0.0068, 0.0045, 9, 2))
    F.trunk_plate("lapel", lambda a: 0.710 + 0.044 * np.interp(np.abs(a), [32, 50, 78], [1, 0, 1]), 0.772, *sorted((32 * s, 78 * s)), mat="Coat", off=0.007, nu=14, nv=4, trim=("Gold", "b", 0.0100, 0.0042))
S = F.skirt("coat", 0.612, 0.482, (0.091, 0.075), (0.134, 0.100), "Coat", folds=10, fold=0.006, a0=17, a1=343, trim=("Gold", "blr", 0.0165, 0.0052), nu=41, nv=7, side_drop=-0.022, point=0.040)
F.add("coat_tab", "robe", "Leather", *sheet(S[:6, 18:20] + unit(S[:6, 18:20] * [1, 0, 1]) * 0.004, 0.004, center=(0, 0.55, 0)))
p = v3(0.086, 0.556, 0.058)
F.add("flap_stud", "robe", "Gold", *dome(p, (0.75, 0.12, 0.62), 0.0095, 0.0070, 10, 2))
stand_collar(F, 0.822, 0.856, (0.056, 0.054), (0.060, 0.058), -0.028, open_=22, mat="Coat", trim=("Gold", 0.0085, 0.0040), notch=0.006)

# ---------------------------------------------------------------- shoulder cape, scarf
G = open_mantle(F, "mantle", "Hood", (0.084, 0.076, 0.078, 0.834), (0.198, 0.106, 0.146, 0.758, 0.718, 0.630), z=-0.028, open_=(27, 42), round_=0.45, folds=7, fold=0.005, trim=None)
open_mantle(F, "mantle_fold", "Hood", (0.082, 0.074, 0.078, 0.842), (0.166, 0.098, 0.146, 0.796, 0.784, 0.732), z=-0.028, open_=(34, 54), round_=0.45, folds=5, fold=0.004, nu=33, nv=6, trim=None)
for i in (0, -1):
    p = G[5][i] + (G[5][1 if i == 0 else -2] - G[5][i]) * 0.9
    n = unit(p - v3(0, 0.74, -0.03))
    F.disc("mantle_button", "capelet", "Gold", p + n * 0.004, n, 0.0145, 0.008)
fold_layer(F, "scarf_low", "chest", "Scarf", (0.068, 0.830, 0.788, 0.812, 0.088, 0.070), (0.094, 0.812, 0.760, 0.806, 0.124, 0.090), 0.006, 0.008, 36, z=-0.020, square=1.0, front=(1.2, 1.35))
fold_layer(F, "scarf_top", "chest", "Scarf", (0.060, 0.866, 0.836, 0.850, 0.066, 0.064), (0.086, 0.846, 0.802, 0.822, 0.125, 0.088), 0.006, 0.008, 36, start=(0.052, 0.834, 0.812, 0.830, 0.052, 0.054), z=-0.020, square=1.0, front=(1.2, 1.35))
F.add("scarf_end", "chest", "Scarf", *strand(np.array([(0.004, 0.785, 0.076), (-0.006, 0.750, 0.092), (-0.024, 0.712, 0.090), (-0.044, 0.668, 0.084)]), 0.032, 0.012, np.array([0.0, 0, 1]), steps=8, belly=0.2, sharp=0.8)[:2])

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Coat", r=(0.044, 0.041, 0.037, 0.031), to=0.66)
    F.vambrace(s, r=(0.046, 0.041, 0.037, 0.039), start=0.004, crest=0.0, notch=0.0, mat="Leather", trims=(("Gold", 0.0115, 0.0045), ("Gold", 0.0165, 0.0062)))
    el, wr, fa = F.forearm_frame(s)[:3]
    L_ = np.linalg.norm(wr - el)
    for k, r in ((0.24, 0.0475), (0.44, 0.0450)):
        c = strap(F, "arm_strap", "farm", "Leather", el, wr, (el + fa * L_ * k)[1], r, w=0.027, h=0.0065, count=18, side=t)
        n = unit(v3(s * 0.75, 0, 0.55) - fa * (v3(s * 0.75, 0, 0.55) @ fa))
        F.add("arm_stud", "farm", "Gold", *dome(c + n * (r + 0.006), n, 0.0122, 0.0085, 10, 2), side=t)

# ---------------------------------------------------------------- daggers


def dagger(s):
    F.fist(s, "Glove", 0.96, grip=0.0145)
    F.grip(-0.085, 0.042, 0.0138, "Leather", pitch=0.017)
    F.ball_pommel(-0.098, 0.0190)
    bent_guard(F, 0.044, y=0.050, droop=0.020, r=0.0120)
    curved_blade(F, [(0.050, -0.028), (0.115, 0.000), (0.185, 0.006), (0.250, -0.006), (0.300, -0.030)], [0.050, 0.060, 0.053, 0.034, 0.0], thick=0.0085)


dagger(-1)
with other_hand(F, 1, (0, 0.10, 1), (0, -1, 0)):
    dagger(1)

# ---------------------------------------------------------------- legs
F.trousers("Coat", hip_r=(0.086, 0.058, 0.078), r=(0.052, 0.060, 0.056, 0.046), puff=0.003, folds=0.0020)
for s in (1, -1):
    t = TAG[s]
    hi, kn, an = F.j("thigh_" + t), F.j("shin_" + t), F.j("foot_" + t)
    c = strap(F, "thigh_strap", "leg", "Leather", hi, kn, 0.420, 0.0675, w=0.026, h=0.0065, count=20, side=t)
    F.boot_cuff(s, 0.292, 0.222, 0.063, 0.057, name="sock", mat="Leather", thick=0.007)
    F.boot_cuff(s, 0.228, 0.158, 0.081, 0.079, mat="Boot", thick=0.010)
    F.boot(s, (1.24, 1.28, 1.14), toe=None, shaft=0.030)
    m = an + (kn - an) * (0.193 - an[1]) / (kn[1] - an[1])
    n = unit(v3(s * 0.45, 0, 1))
    F.add("cuff_stud", "shin", "Gold", *dome(m + n * 0.082, n, 0.0135, 0.0085, 12, 3), side=t)
    n = unit(v3(s * 0.55, 0, 1))
    if s == 1:
        pouch(F, "pouch", "leg", c + n * 0.063 + v3(0, 0.012, 0), n, (0.040, 0.056, 0.030), side=t)
    else:
        x = unit(np.cross(UP, n))
        F.add("thigh_buckle", "leg", "Gold", *sweep(np.array([c + n * 0.0750 + x * a * 0.016 + UP * b * 0.0190 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]), bar(0.0085, 0.0065, 0.3), n, closed=True, crease=38), side=t)
F.save()
