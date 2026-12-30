"""Rattlebones: grinning skeleton in a black suit, torn red hood and cape, rusty shoulder plates and bracers, notched sword and round wooden shield."""
from parts import *
from parts_props import *
from parts_poles import outline_blade
from parts_skeleton import rib_cage, skull
from parts_tattered import Weathered

SCALE, NECK = 1.075, v3(0, 0.874, -0.042)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (0.078, 0.526, -0.024), "knee": (0.108, 0.329, 0.0395), "ankle": (0.132, 0.146, -0.008),
    "shoulder": (0.145, 0.783, -0.029), "neck": tuple(NECK), "waist": 0.560,
    "elbow": (0.211, 0.643, -0.036), "hand": (0.236, 0.580, 0.120),       # the shield arm rests bent
    "elbow_r": (-0.209, 0.644, -0.047), "hand_r": (-0.277, 0.473, -0.003),  # the other one hangs
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.500, "base": 0.120},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.080, "held": -0.010},
    "cape": [(0.115, 0.818, -0.082), (0.171, 0.570, -0.107), (0.249, 0.150, -0.096)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.545, 0.118), (0, 0.42, 0.140), (0, 0.280, 0.148)])},
}
F = Fighter("rattlebones", SKELETON, {
    "Skin": painted("rattlebones_face.png", 0.66, 0.16, faces=4), "Bone": matte("#e6c8a2", 0.62), "Suit": matte("#2b2628", 0.82),
    "Rust": {**painted("rattlebones_metal.png", 0.46, 0.05), "metallic": 0.35}, "Cloak": matte("#b21425", 0.84), "Leather": matte("#74331f", 0.60),
    "Steel": metal("#bdb2b6", 0.34, 0.6), "Boot": matte("#3b3132", 0.58), "Grip": matte("#4f2c20", 0.66), "Wood": matte("#9a5a34", 0.70), "Lining": matte("#3a0a10", 0.90),
})
Weathered(F, "rattlebones_metal.png", "Rust", swap={"Gold": "Steel"}, steel=("#8c7e84", "#9c5a3e", 0.055), blade=("#cbbfc4", "#ae6440", 0.035), border=("#a58d86", "#9c5a3c", 0.10), cuff=("#7a605c", "#8e5038", 0.05))

# ---------------------------------------------------------------- head
H = F.head(field=skull(), shape={"ear": 0}, scale=SCALE)
from head_rattlebones import build_head
build_head(F, H)
turned_piece(F, "neck_core", "neck", "Suit", [(0.034, 0), (0.034, 0.075), (0.040, 0.105), (0.052, 0.135), (0.0005, 0.150)], NECK + v3(0, -0.075, 0.012), (0, 1, 0), 14)

# ---------------------------------------------------------------- trunk
from parts_body_rattlebones import gloved_bones, legs, mantle, skirts
F.trunk([(0.490,.103,.088,.092),(.554,.099,.091,.091),(.597,.094,.084,.087),
         (.630,.100,.087,.089),(.688,.117,.098,.090),(.732,.120,.093,.096),
         (.772,.110,.076,.099),(.803,.098,.066,.092),(.842,.052,.040,.072)])
F.cuirass(.510,.841,"Suit",count=24,rows=12)
rib_cage(F,.774,.612,[(.733,.716,56),(.699,.667,55),(.666,.636,48)],
         breast=(.020,.014),plate=(.014,.022),collar=(.762,.781,56),off=.003)
turned_piece(F, "neck_ring", "chest", "Rust:steel", [(0.050, -0.017), (0.062, -0.018), (0.066, -0.013), (0.066, 0.013), (0.062, 0.018), (0.050, 0.017), (0.049, -0.002)], (0, 0.836, -0.012), (0, 1, 0.06), 22, crease=38)
for i in range(7):
    a = D(-84 + 28 * i)
    d = v3(math.sin(a), 0, math.cos(a))
    F.add("neck_stud", "chest", "Steel", *dome(v3(0, 0.836 - 0.06 * d[2] * 0.066, -0.012) + d * 0.0655, d, 0.0062, 0.0045, 7, 2))
# Belt in two layers with its big buckle.
F.belt(0.566, w=0.052, off=0.018, buckle="Steel", size=(0.039, 0.036))
for s in (1, -1):
    F.trunk_band("belt_wing", 0.566, *sorted((40 * s, 112 * s)), "Leather", 0.062, 0.0080, 0.026, 11)
    p, n = F.T.on(np.array([0.566]), np.array([D(58) * s]), 0.034)
    F.add("belt_stud", "torso", "Steel", *dome(p[0], n[0], 0.0105, 0.0080, 10, 3))
    p, n = F.T.on(np.array([0.566, 0.566]), np.array([D(27) * s, D(34) * s]), 0.0285)
    for q, m in zip(p, n):
        F.add("belt_hole", "torso", "Suit", *dome(q, m, 0.0036, 0.0010, 7, 1))

# ---------------------------------------------------------------- cape, folds behind, clasp
mantle(F)
c, n = v3(0.082, 0.744, 0.093), unit(v3(0.42, 0.10, 1))
x = unit(np.cross(v3(0, 1, 0), n))
y = np.cross(n, x)
F.add("clasp", "chest", "Steel", *solid([(-0.0215, 0.022), (0.0215, 0.022), (0.004, -0.030), (-0.004, -0.030)], 0.0100, (c, x, y, n), 0.18))
F.add("clasp_heart", "chest", "Rust:border", *solid([(-0.0125, 0.014), (0.0125, 0.014), (0.0, -0.018)], 0.0075, (c + n * 0.0075, x, y, n), 0.30, 0.5))

# ---------------------------------------------------------------- arms
mount = dict(lean=(-.42,.90,.08), center=(.004,.003,0), region="uarm")
corner = lambda ph: -0.004 * np.clip(1 - np.abs(np.abs(ph) - 92) / 40, 0, 1) - 0.029 * np.cos(np.radians(ph))
for s in (1, -1):
    t = TAG[s]
    F.shoulder_plate("lame", s, [(.057, .002), (.055, -.034), (.048, -.068)], (-166, 166), **mount, nv=4, nu=17, dip=corner, mat="Rust:steel", trim=("Rust:border", "b", 0.013, 0.005), rivets=[(0.90, 0.50, 0.0075), (0.10, 0.50, 0.0075)], rivet_mat="Steel")
    F.shoulder_plate("pauldron", s, [(0.001, 0.061), (0.040, 0.050), (0.065, 0.023), (.071, -.033)], (-145, 145), closed=True, **mount, nu=19, dip=corner, mat="Rust:steel", trim=("Rust:border", "b", 0.015, 0.0080), rivets=[(0.84, 0.72, 0.0130), (0.16, 0.72, 0.0130)], rivet_mat="Steel")
    F.arm(s, "Suit", r=(0.034, 0.040, 0.035, 0.027), to=0.75, tris=530)
    V = F.vambrace(s, r=(0.049, 0.044, 0.041, 0.045), start=0.02, end=0.72, count=16, crest=0.026, notch=0.0, mat="Rust:steel", trims=(("Rust:border", 0.0190, 0.0070), ("Rust:border", 0.0170, 0.0070)))
    el, wr, fa = F.forearm_frame(s)[:3]
    W = np.concatenate([V, V[:, :1]], 1)
    for a, k, r in ((52, 0.22, 0.0100), (-52, 0.22, 0.0100), (18, 0.40, 0.0085)):
        p = at(W, (a % 360) / 360, k)
        n = unit(p - el - fa * ((p - el) @ fa))
        F.add("vambrace_stud", "farm", "Steel", *dome(p + n * 0.001, n, r, r * 0.65, 9, 3), side=t)
    gloved_bones(F, s, scale=1.15, core_scale=.65, fat=1.06, sides=6)

# ---------------------------------------------------------------- hips and legs
skirts(F)
for s in (1, -1):
    legs(F,s)

# ---------------------------------------------------------------- sword
K = 0.00066  # metres per pixel of the drawn sword, the fist round row 785
up = lambda row: (785 - row) * K
right = [(22, 0), (60, 12), (110, 26), (160, 35), (182, 36), (192, 20), (200, 22), (212, 36), (300, 37), (388, 37), (396, 22), (404, 20), (416, 37), (520, 37), (632, 37)]
left = [(r, -min(37, z) if z > 34 or r < 170 else -37) for r, z in right]
line = lambda q, k: [(up(r + (10 if r == 22 else 0)), z * K * k) for r, z in q]
mid = [(up(r + (10 if r == 22 else 0)), 0.0) for r, _ in right]
for side_ in (right, left):
    outline_blade(F, "blade", [(up(r), z * K) for r, z in side_], line(side_, 0.52), mid, ("Rust:blade", "Rust:blade"), (0.0058, 0.0075), both_sides=False)
F.lathe("blade_foot", "Rust:border", [(0.0150, up(640)), (0.0275, up(636)), (0.0275, up(616)), (0.0100, up(612))], 12, squash=0.55)
F.lathe("sword_guard", "Rust:border", [(0.010, up(683)), (0.054, up(682)), (0.0600, up(674)), (0.0600, up(644)), (0.054, up(636)), (0.010, up(635))], 24, crease=38, squash=0.72)
F.grip(up(893), up(680), r=0.0148, mat="Grip", pitch=0.0190)
x_ = F.bones["weapon"][1][:, 0]
F.lathe("pommel_neck", "Rust:border", [(0.010, up(898)), (0.0185, up(896)), (0.0185, up(886)), (0.010, up(882))], 12)
turned_piece(F, "pommel", "weapon", "Rust:border", [(0.0005, -0.0125), (0.0230, -0.0125), (0.0275, -0.0080), (0.0275, 0.0080), (0.0230, 0.0125), (0.0005, 0.0125)], F.wp((0, up(932), 0)), x_, 18, crease=38)
for q in (1, -1):
    F.add("pommel_boss", "weapon", "Steel", *dome(F.wp((0.0115 * q, up(932), 0)), x_ * q, 0.0165, 0.0095, 12, 3))

# ---------------------------------------------------------------- shield
R, FACE, BULGE = 0.158, 0.080, 0.022
F.round_shield(R, FACE, BULGE, "Wood", ("Rust:border", 0.030, 0.0100), boss=None, back="Grip", segments=30)
S = F.bones["shield"][1]
top = lambda x, y, u=0.0: F.sp((x, y, FACE + BULGE * (1 - (x * x + y * y) / R ** 2) + u))
for x in (-0.098, -0.058, -0.019, 0.022, 0.062, 0.100):  # gaps between the boards
    h = math.sqrt((R - 0.014) ** 2 - x * x)
    F.add("shield_gap", "shield", "Grip", *sweep(np.array([top(x + 0.0015 * math.sin(q * 60), q, 0.0002) for q in np.linspace(-h, h, 7)]), bar(0.0038, 0.0012, 0.2), S[:, 2]))
turned_piece(F, "shield_boss_ring", "shield", "Rust:border", [(0.036, 0.004), (0.036, 0.010), (0.056, 0.009), (0.060, 0.005), (0.060, -0.004)], top(0, 0), S[:, 2], 24, crease=38)
F.add("shield_boss", "shield", "Rust:steel", *dome(top(0, 0, 0.004), S[:, 2], 0.0400, 0.0290, 18, 5))
for r, count, size, up_ in ((R - 0.002, 10, 0.0082, 0.0095), (0.0485, 4, 0.0060, 0.0095)):
    for i in range(count):
        a = 2 * math.pi * i / count
        F.add("shield_stud", "shield", "Steel", *dome(top(r * math.sin(a), r * math.cos(a), up_ - 0.001), S[:, 2], size, size * 0.65, 8, 2))
F.save()
