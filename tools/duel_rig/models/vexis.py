"""Vexis, who rides the green wyvern (wyvern_vexis.py): wild lavender hair, black plate with golden borders, white fur over a crimson cape,
the winged clasp with its cyan stones and a black lance with glowing signs. The cape ends above the croup, as for every rider."""
from beast import Rider
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_fur import collar, strokes
from parts_hair import Mane
from parts_man import man
from parts_props import stand_collar

KEY = globals().get("KEY", "vexis")  # set by wyvern_rider.py
SKELETON = {
    "hip": (0.090, 0.572, 0.000), "knee": (0.108, 0.330, 0.008), "ankle": (0.128, 0.126, -0.006),
    "shoulder": (0.152, 0.805, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow_r": (-0.214, 0.655, -0.022), "hand_r": (-0.278, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.214, 0.655, -0.022), "hand": (0.276, 0.492, 0.030),         # free, for the handle of the saddle or the reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.84, "base": 0.56},
    "cape": [(0.120, 0.800, -0.095), (0.160, 0.630, -0.120), (0.203, 0.440, -0.115)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.48, 0.136), (0, 0.375, 0.143)]),
               "hair0": ("head", 5, [(0, 0.880, -0.125), (0, 0.770, -0.185), (0, 0.610, -0.200)])},
}
TINTS = {"Cloak": "#8a1f33", "Shirt": "#2b272d", "Glove": "#332d33", "Belt": "#4d3026", "Boot": "#3a353b", "Sole": "#29262a", "Rune": "#2f2b33"}
F = Rider(KEY, SKELETON, {
    "Skin": painted(KEY + "_face.png", 0.62, faces=4), "Hair": painted(KEY + "_hair.png", 0.52, 0.08), "Fur": painted(KEY + "_fur.png", 0.85, 0.05),
    "Steel": metal("#4a454d", 0.34), "Gold": GOLD, "Cyan": metal("#27b8ff", 0.14, 0.15, glow=0.55)},
    TINTS)

# ---------------------------------------------------------------- head
FACE = ((0.7745, 0.0100), (0.7777, 0.0128), (0.7840, 0.0215), (0.7929, 0.0315), (0.8030, 0.0420), (0.8140, 0.0525), (0.8275, 0.0592), (0.8402, 0.0632), (0.8579, 0.0675), (0.8748, 0.0698), (0.8917, 0.0702), (0.9085, 0.0698), (0.9254, 0.0680), (0.9450, 0.0620))
H = F.head(scale=1.00, **man(FACE, width=0.84, ear=1.05, ear_low=0.004, neck=(0.050, 0.045), nose={"y": 0.8370, "z": 0.1030, "tip": 0.0058, "bridge": 0.0044, "wing": 0.0044, "wing_x": 0.0095}))
R = lambda x, y: ((x - 234) * 0.000844, 0.879 + (375 - y) * 0.000844)  # from the drawing of the face
drawn_face(H, KEY + "_face.png", "faces_wyvern_rider.png", marks=(234, 375, 497), outline=FACE, hide=[
    [R(172, 320), R(180, 341), R(199, 349), R(212, 357), R(216, 320)],
    [R(140, 270), R(140, 366), R(158, 359), R(176, 353), R(188, 345), R(212, 330), R(218, 318), R(228, 270)],  # the locks over his right brow
    [R(222, 270), R(217, 330), R(204, 362), R(207, 371), R(216, 370), R(242, 345), R(248, 270)],
    [R(140, 340), R(148, 375), R(153, 400), R(163, 422), R(166, 415), R(158, 385), R(156, 345)],
    [R(330, 270), R(330, 420), R(304, 415), R(312, 392), R(319, 370), R(316, 340), R(300, 300), R(296, 270)]])
H.build(tris=2100, hide=lambda c: c[:, 1] > 0.968 - 0.28 * (0.05 - c[:, 2]))
L1, L2, L3 = ("#6d5a72", "#b9a6b8", "#f3dfe2", "#cdb9cb"), ("#5d4c63", "#a693a8", "#e2ced6", "#c0acc2"), ("#75627a", "#c6b2c2", "#fbe9e6", "#d6c2d0")
ribbons(F.picture(KEY + "_hair.png"), [L1, L2, L3, L1, L2, L3, L1, L2], shine=0.62, dark=0.5)
strokes(F.picture(KEY + "_fur.png"), root="#b3988d", body="#d8c2b8", light="#ead9cf", tip="#f5e9e1", contrast=0.08, hairs=2000)
H.hair_cap(tint=0.80, uv=(0.06, 0.12), cut=(0.957, 0.062, 0.76, 0.62), radii=(0.106, 0.114, 0.112), center=(0, 0.921, -0.026))
M = Mane(H, seed=8)


def seen(way, w, h=None, near=0.0, **k):
    """One strand by its place in the drawing: (column, row, distance forward) of the first head on the face sheet."""
    pts = np.array([v3(*R(x, y), z) for x, y, z in way])
    if near:  # lies on the forehead instead of standing out before it
        o = np.abs(pts[:, 0]) < 0.074
        skin = reach(H.field, pts[o] * [1, 1, 0], np.broadcast_to(v3(0, 0, 1), (o.sum(), 3)))[0][:, 2]
        pts[o, 2] = np.minimum(pts[o, 2], skin + near + 0.018 * smoothstep(0.935, 0.972, pts[o, 1]))
    M.raw(pts, w, h or w * 0.62, **{**dict(steps=11, sides=5, root=0.50, belly=0.42, point=2.4), **k})


# Down the back: long waves that part from the crown and swing with the head below the nape.
FALL = (0.800, 0.690)
for i, (az, y, r, w) in enumerate(((108, .700, .146, .027), (130, .640, .163, .029), (152, .590, .176, .030), (172, .545, .184, .031), (192, .560, .184, .031), (212, .600, .174, .030), (232, .650, .160, .029), (252, .710, .144, .027))):
    s = -1 if i % 2 else 1
    M.flow([(az, .915, .100), (az + 3 * s, .850, .118), (az, .780, r - .014), (az + 4 * s, .5 * (.780 + y), r), (az - 5 * s, y, r + .008)], w, wave=.018, turns=1.9, phase=i * 0.8, chain="hair0", fall=FALL, steps=12, sides=5, root=.75, belly=.35, point=2.2)
for i, (az, y, r, w) in enumerate(((100, .770, .148, .028), (122, .730, .166, .029), (143, .690, .180, .030), (163, .645, .194, .031), (183, .630, .200, .031), (203, .660, .192, .031), (222, .705, .176, .030), (241, .750, .160, .029), (260, .790, .146, .027))):
    s = 1 if i % 2 else -1
    M.flow([(az + 4 * s, .985, .092), (az + 7 * s, .940, .117), (az, .880, .126), (az - 4 * s, .820, .138), (az + 3 * s, .5 * (.820 + y), .5 * (.140 + r)), (az - 6 * s, y, r + .008)], w, wave=.019, turns=1.9, phase=i * 0.9 + 1, chain="hair0", fall=FALL, steps=14, sides=5, root=.60, belly=.40, point=2.2)
# Crown and temples: from the parting over the skull, so close that nothing of it shows.
for i, (a0, az, y, r) in enumerate(((70, 80, .850, .124), (72, 98, .835, .134), (88, 118, .815, .144), (110, 138, .795, .154), (135, 158, .780, .162), (165, 178, .770, .166), (195, 199, .780, .164), (225, 220, .795, .156), (252, 240, .815, .146), (274, 260, .835, .134), (284, 280, .850, .124))):
    s = 1 if i % 2 else -1
    M.flow([(a0, 1.022, .020), (a0 + .2 * (az - a0), 1.010, .078), (a0 + .5 * (az - a0) + 4 * s, .965, .116), (az + 5 * s, .905, .131), (az, y, r)], .0300, steps=9, sides=5, root=.45, belly=.42, point=2.3, wave=.010, turns=1.2, phase=i * .8)
# His right side, blown back: from behind forwards.
S_ = dict(steps=10, sides=5)
seen([(170, 370, -.030), (150, 440, -.040), (138, 490, -.035), (158, 529, -.022)], .0175, **S_)
seen([(160, 340, -.015), (128, 425, -.030), (99, 485, -.030), (104, 526, -.022), (133, 544, -.014)], .0220, **S_)
seen([(170, 320, .000), (120, 400, -.020), (62, 432, -.030), (41, 475, -.030), (52, 505, -.024), (76, 518, -.018)], .0235, **S_)
seen([(180, 290, .014), (120, 360, -.004), (58, 386, -.018), (22, 412, -.022), (20, 436, -.022), (31, 452, -.018)], .0225, **S_)
seen([(195, 270, .030), (130, 335, .010), (72, 350, -.006), (48, 378, -.012)], .0170, **S_)
seen([(215, 235, .040), (160, 285, .026), (100, 306, .010), (50, 322, -.002), (24, 344, -.008), (24, 369, -.008)], .0225, **S_)
# Over the forehead to his right: the big waves.
seen([(292, 262, .040), (276, 214, .044), (232, 196, .034), (172, 204, .026), (128, 224, .018), (115, 250, .012)], .0200, .014, near=.014, steps=13)
seen([(290, 272, .060), (280, 222, .074), (232, 200, .076), (180, 226, .064), (135, 262, .044), (92, 268, .026), (66, 244, .018), (78, 209, .014)], .0240, .016, near=.014, steps=15)
seen([(278, 285, .084), (270, 240, .098), (235, 222, .102), (190, 256, .096), (152, 304, .082), (122, 328, .068), (90, 324, .058)], .0235, .016, near=.013, steps=14)
seen([(276, 292, .088), (262, 246, .102), (226, 258, .106), (192, 304, .102), (150, 344, .086), (104, 362, .064), (82, 390, .050), (98, 422, .044)], .0215, .015, near=.012, steps=15)
seen([(266, 258, .104), (250, 288, .108), (238, 332, .106), (208, 367, .101)], .0100, .007, near=.010, steps=11, sides=5, point=1.8)
seen([(156, 345, .062), (147, 378, .055), (152, 402, .058), (164, 418, .064)], .0085, .007, steps=8, sides=5)
# To his left.
seen([(300, 262, .006), (310, 220, -.004), (290, 196, -.018), (254, 189, -.032), (214, 196, -.046)], .0190, .014, near=.014, steps=12)
seen([(292, 268, .046), (314, 232, .040), (344, 244, .026), (358, 285, .014)], .0200, .014, near=.014, steps=11)
seen([(278, 286, .086), (302, 262, .088), (332, 278, .068), (352, 305, .046), (377, 325, .034)], .0185, .013, near=.013, steps=12)
seen([(277, 292, .090), (308, 284, .092), (334, 320, .068), (354, 342, .050), (373, 358, .038)], .0180, .013, near=.012, steps=12)
seen([(290, 300, .092), (318, 330, .074), (330, 366, .058), (322, 395, .058), (306, 413, .066)], .0110, .008, near=.010, steps=11, sides=5)
seen([(318, 285, .030), (350, 345, .004), (374, 382, -.012), (360, 425, -.012)], .0205, **S_)
seen([(322, 330, .000), (340, 400, -.022), (350, 440, -.028), (370, 470, -.026), (364, 491, -.020)], .0195, **S_)
seen([(315, 370, -.020), (322, 440, -.034), (347, 480, -.032), (342, 512, -.026), (318, 528, -.018)], .0195, **S_)
M.done()

# ---------------------------------------------------------------- trunk
F.trunk([(0.558, 0.102, 0.090, 0.082), (0.620, 0.100, 0.092, 0.082), (0.690, 0.110, 0.104, 0.088), (0.762, 0.122, 0.114, 0.094), (0.822, 0.112, 0.092, 0.088), (0.862, 0.076, 0.060, 0.066)])
F.cuirass(0.590, 0.854)
vee = lambda y, k, w: (lambda a: y + k * np.clip(np.abs(a) / w, 0, 1) ** 0.9)
F.trunk_plate("belly", 0.640, vee(0.708, 0.026, 56), -64, 64, off=0.004, keel=0.004)
F.trunk_plate("breast", vee(0.702, 0.030, 56), 0.822, -74, 74, off=0.009, keel=0.006)
F.trunk_band("breast_v", vee(0.722, 0.030, 40), -72, 72, "Gold", 0.0120, 0.0055, 0.014, 25)
F.trunk_band("waist_v", vee(0.638, 0.016, 34), -80, 80, "Gold", 0.0095, 0.0045, 0.006, 25)
F.belt(0.606, mat="Belt", w=0.036, size=(0.034, 0.028))

# ---------------------------------------------------------------- cape, fur, collar, clasp
hem = np.broadcast_to(0.520 - 0.080 * smoothstep(0.35, 0.95, np.abs(np.linspace(-1, 1, 23))), (8, 23))
F.cape(width=(0.134, 0.172, 0.206), wrap=(64, 80, 92), depth=(0.056, 0.098, 0.140), z=(-0.072, -0.078, -0.085), hem=hem, top=0.800, folds=5, fold=0.034, wave=0.014, trim=("Gold", "blr", 0.0165, 0.0050), nv=8, nu=23)
KEYS = [(24, (0.046, 0.872, 0.050), (0.092, 0.806, 0.128)), (55, (0.070, 0.884, 0.030), (0.200, 0.800, 0.100)), (90, (0.078, 0.892, -0.028), (0.252, 0.796, -0.012)), (125, (0.068, 0.894, -0.076), (0.212, 0.770, -0.110)),
        (155, (0.036, 0.894, -0.098), (0.110, 0.725, -0.158)), (180, (0.0, 0.894, -0.102), (0.0, 0.690, -0.172))]
KEYS = KEYS + [(360 - a, tuple(np.array(p) * [-1, 1, 1]), tuple(np.array(q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
lie = collar(F, "fur", KEYS, [(0.36, 1.10, 16, 1.0), (0.10, 0.84, 13, 1.0), (-0.14, 0.50, 11, 0.9)], bulge=0.044, thick=0.040, lean=10, seed=12, front=0.85, region="capelet", along=6, across=5, jitter=0.13, shadow=0.20, split=0.46, blunt=1.28, uneven=0.20, base=False)
az = np.linspace(KEYS[0][0], KEYS[-1][0], 25)
P, N = sheet(np.array([lie(az, 0 * az + v)[0] for v in (0.02, 0.25, 0.45, 0.62)]), 0.010, center=v3(0, 0.75, 0), crease=80)
F.add("fur_base", "capelet", "Fur", P, N, np.full(P.shape[:2] + (2,), [0.06, 0.20]), np.full(P.shape, 0.66), ao=0.9)
stand_collar(F, 0.846, 0.902, (0.064, 0.066), (0.070, 0.070), -0.030, open_=2, open_top=9, mat="Shirt", trim=("Gold", 0.0085, 0.0042), notch=0.012)
F.gem("collar_gem", "chest", "Cyan", v3(0, 0.852, 0.070), v3(0, 0.30, 1), v3(0, 1, 0), 0.0115, 0.0165, 0.011, "Gold", 0.0066)
c = v3(0, 0.800, 0.128)
F.gem("clasp_gem", "chest", "Cyan", c, v3(0, 0.12, 1), v3(0, 1, 0), 0.0165, 0.0250, 0.014, "Gold", 0.0080)
F.gem("clasp_drop", "chest", "Gold", c + v3(0, -0.0480, -0.001), v3(0, 0.12, 1), v3(0, 1, 0), 0.0075, 0.0150, 0.009)
for s in (1, -1):  # wing: five feathers, the upper ones longest
    for i, (x, y, drop, w) in enumerate(((0.098, 0.042, 0.006, 0.0100), (0.090, 0.022, 0.008, 0.0100), (0.076, 0.004, 0.008, 0.0095), (0.058, -0.012, 0.006, 0.0085))):
        a, b = c + v3(0.014 * s, 0.006 - 0.005 * i, 0.004 + 0.0025 * (3 - i)), c + v3(x * s, y, -0.012 - 0.10 * x + 0.0025 * (3 - i))
        m = (a + b) / 2 + v3(0.004 * s, -drop - 0.004, 0.006)
        path = spline(np.array([a, m, b]), np.linspace(0, 1, 7))
        F.add("clasp_wing", "chest", "Gold", *sweep(path, half_round(1.0, 0.55, 5, 0.42), unit(v3(s * 0.35, 0.1, 1)), scale=w * np.interp(np.linspace(0, 1, 7), [0, .3, .7, 1], [.70, 1.10, .90, .08]) * 1.25, crease=60), ao=0.6)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("pauldron", s, [(0.010, 0.030), (0.050, 0.024), (0.078, -0.004), (0.090, -0.056)], (-132, 132), closed=True, trim=("Gold", "b", 0.0125, 0.0055), rivets=[(0.30, 0.74, 0.0085), (0.70, 0.74, 0.0085)])
    F.shoulder_plate("drape", s, [(0.004, 0.044), (0.052, 0.036), (0.083, 0.010), (0.097, -0.026)], (-160, 160), mat="Cloak", region="pauldron", closed=True, nu=17, nv=5, trim=("Gold", "b", 0.0105, 0.0050))
    F.arm(s, r=(0.046, 0.042, 0.037, 0.031), to=0.62, tris=230)
    F.vambrace(s, r=(0.055, 0.044, 0.039, 0.046), ridge="Gold")
    F.fist(s, "Glove", 0.98, tris=690)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", tris=880, hip_r=(0.108, 0.060, 0.090), r=(0.054, 0.063, 0.056, 0.043))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.470 - 0.024 * np.sin(np.pi * u), 26, 120, r=(0.114, 0.100), off=0.012, trim=("Gold", "lbr", 0.0115, 0.0052))
    F.tasset("tasset", s, 0.588, lambda u: 0.524 - 0.016 * np.sin(np.pi * u) + 0.010 * u, 22, 112, r=(0.114, 0.098), off=0.021, trim=("Gold", "tlbr", 0.0095, 0.0045), rivets=[(0.28, 0.45, 0.0090)])
    F.greave(s, r=(0.060, 0.059, 0.056, 0.053, 0.059))
    F.kneecap(s, w=0.056)
    F.boot(s, (1.12, 1.04, 1.03))
F.tabard(0.586, 0.375, half=(0.034, 0.042), z=([0.60, 0.50, 0.40, 0.30], [0.110, 0.133, 0.144, 0.147]), mat="Shirt", nv=8, trim=("Gold", 0.0110, 0.0046))

# ---------------------------------------------------------------- lance: along the weapon's own axis, the hand is at 0
F.lathe("shaft", "Boot", [(0.0145, -0.360), (0.0145, -0.1), (0.0145, 0.2), (0.0145, 0.505)], 10)
F.lathe("butt", "Gold", [(0.0145, -0.352), (0.0205, -0.350), (0.0205, -0.338), (0.0150, -0.334)], 12)
F.lathe("butt_cone", "Gold", [(0.0004, -0.440), (0.0100, -0.418), (0.0215, -0.386), (0.0240, -0.376), (0.0225, -0.364), (0.0145, -0.358)], 12, crease=35)
for y in (0.440, 0.462):
    F.lathe("shaft_ring", "Gold", [(0.0140, y - 0.0085), (0.0205, y - 0.0070), (0.0205, y + 0.0070), (0.0140, y + 0.0085)], 12)
F.lathe("socket", "Steel", [(0.0150, 0.468), (0.0190, 0.486), (0.0330, 0.520), (0.0370, 0.545), (0.0330, 0.566)], 12)


def flat(P2, z):
    """Points (across, along) of the weapon at the height z over its flat side."""
    P2 = np.atleast_2d(np.asarray(P2, float))
    return F.wp(np.stack([np.broadcast_to(z, len(P2)), P2[:, 1], P2[:, 0]], 1))


W_ = F.bones["weapon"][1]
# Blade: a long flat triangle with a wide bevel.
rows = np.array([(0.556, 0.034, 0.0120), (0.572, 0.041, 0.0130), (0.660, 0.0315, 0.0115), (0.760, 0.0165, 0.0085), (0.815, 0.0070, 0.0050), (0.840, 0.0003, 0.0004)])
P, tone = [], []
for a, b in zip(rows, rows[1:]):
    for z in (1, -1):
        for q in (1, -1):
            for (u0, h0), (u1, h1), c_ in (((0, 1), (0.66, 1), 0.72), ((0.66, 1), (1.0, 0.10), 1.0)):
                k = [flat([(q * u * r[1], r[0])], z * h * r[2])[0] for r in (a, b) for u, h in ((u0, h0), (u1, h1))]
                way = unit((W_ @ v3(z, 0, 0)) + (W_ @ v3(0, 0, q)) * (0.0 if u0 == 0 else 0.5))
                P += [facing(np.array([[k[0], k[1], k[2]], [k[1], k[3], k[2]]]), np.broadcast_to(way, (2, 3, 3)))]
                tone += [c_, c_]
P = np.concatenate(P)
F.add("blade", "weapon", "Steel", P, corner_normals(P, 12), None, np.array(tone)[:, None, None] * np.ones((len(P), 3, 3)), ao=0.2)


def sign(poly, z, closed=False, w=0.0042):
    """Glowing line on the flat of the blade."""
    poly = np.array(poly, float)
    h = np.interp(poly[:, 1], rows[:, 0], rows[:, 2]) + 0.0002
    path = np.concatenate([flat([p], z * q) for p, q in zip(poly, h)])
    F.add("rune", "weapon", "Cyan", *sweep(path, half_round(w, 0.0014, 3), W_ @ v3(z, 0, 0), closed=closed, crease=60), ao=0)


for z in (1, -1):
    sign([(0, 0.692), (0.0105, 0.660), (0, 0.628), (-0.0105, 0.660)], z, True)
    sign([(0, 0.668), (0.0025, 0.660), (0, 0.652), (-0.0025, 0.660)], z, True, 0.003)
    for y, w in ((0.706, 0.0085), (0.720, 0.0078)):
        sign([(-w, y), (0, y + 0.010), (w, y)], z)
    for y, w in ((0.612, 0.0120), (0.598, 0.0120)):
        sign([(-w, y), (0, y - 0.010), (w, y)], z)
    sign([(0, 0.762), (0.0034, 0.750), (0, 0.738), (-0.0034, 0.750)], z, True, 0.0032)
    n = W_ @ v3(z, 0, 0)
    F.gem("lance_gem", "weapon", "Cyan", flat([(0, 0.535)], z * 0.0360)[0], n, W_ @ v3(0, 1, 0), 0.0125, 0.0190, 0.010, "Gold", 0.0065)
    F.gem("butt_gem", "weapon", "Cyan", flat([(0, -0.396)], z * 0.0165)[0], unit(n - (W_ @ v3(0, 1, 0)) * 0.35), W_ @ v3(0, 1, 0), 0.0075, 0.0130, 0.0055)
    sign_ = [(-0.036, 0.566), (-0.018, 0.576), (0, 0.584), (0.018, 0.576), (0.036, 0.566)]
    path = np.concatenate([flat([p], z * 0.0135) for p in sign_])
    F.add("blade_foot", "weapon", "Gold", *sweep(path, half_round(0.0110, 0.0050, 4), n, crease=60), ao=0.3)
for q in (1, -1):  # golden wings on both sides of the socket
    for a, m, b, w in (((0.020, 0.520), (0.062, 0.532), (0.066, 0.606), 0.0125), ((0.020, 0.512), (0.076, 0.520), (0.080, 0.574), 0.0110), ((0.018, 0.502), (0.066, 0.500), (0.080, 0.540), 0.0095), ((0.014, 0.498), (0.044, 0.492), (0.054, 0.470), 0.0095)):
        path = spline(np.concatenate([flat([(q * x, y)], 0.0) for x, y in (a, m, b)]), np.linspace(0, 1, 7))
        F.add("lance_wing", "weapon", "Gold", *sweep(path, round_profile(5) * [1.0, 0.95], W_ @ v3(1, 0, 0), scale=w * np.interp(np.linspace(0, 1, 7), [0, .3, .7, 1], [.8, 1.05, .8, .06]), crease=60), ao=0.4)
F.save()
