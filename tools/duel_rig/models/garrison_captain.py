"""The garrison captain (Halen): silver plate with gold edges, red cloak with a star clasp, brown quiff with grey temples, big moustache, sword and star shield."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls, fit_hair, over_top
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
drawn_face(H, "garrison_captain_face.png", "faces_garrison_captain.png", marks=(206, 387, 560), outline=FACE,
           hide=[[(-0.050, 0.960), (-0.030, 0.960), (-0.040, 0.930), (-0.054, 0.910), (-0.066, 0.915)]] + [[(0.0600 * s, 0.920), (0.0610 * s, 0.846), (0.0570 * s, 0.818), (0.080 * s, 0.818), (0.080 * s, 0.920)] for s in (1, -1)],
           keep=[[(-0.036, 0.906), (-0.036, 0.926), (0.036, 0.926), (0.036, 0.906)], [(0.030, 0.868), (0.040, 0.868), (0.053, 0.842), (0.046, 0.838)], [(-0.036, 0.866), (-0.054, 0.862), (-0.054, 0.846), (-0.046, 0.846)], [(-0.046, 0.838), (-0.030, 0.850), (0.030, 0.850), (0.046, 0.838), (0.046, 0.810), (-0.046, 0.810)]])
H.build(2150, hide=lambda c: (c[:, 1] > 0.968) | (c[:, 2] < -0.045) & (c[:, 1] > 0.84))
B1, B2 = ("#3a1c12", "#74402a", "#a8623c", "#8a5034"), ("#331810", "#643524", "#935233", "#78442e")
G1 = ("#5c5862", "#98949f", "#c4c0ca", "#aaa6b2")
ribbons(F.picture("garrison_captain_hair.png"), [B1, B2, B1, ("#4a2414", "#9a5630", "#e08a4c", "#b46a3c"), B2, G1, G1, ("#22100a", "#45251a", "#6a3a28", "#3a1e14")], dark=0.45)
FREE = H.place
fit_hair(H, (0.94, 0.86), 0.002, 0.92, 0.94)  # cap, back and sides; the front is traced from the face sheet itself
H.hair_cap(tint=0.8, radii=(0.108, 0.114, 0.116), cut=(0.962, 0.066, 0.76, 0.65), tris=420, uv=(0.94, 0.35))
C = Curls(H, seed=4, pixel=0.000595, middle=206, eyes=378.6, sheet=(0.00146, ((675, 770, 856), (.108, -.008, -.135)), ((100, 199, 280), (1.022, .879, .765))))
LOCK = dict(point=2.2, root=.60, belly=.45, steps=9)
back = lambda way, w, **k: C.back(way, w, middle=1245, **{**LOCK, **k})
# Nape.
for q in ([(1200, 205, .016), (1204, 235, .020), (1200, 258, .010)], [(1222, 205, .018), (1224, 235, .022), (1220, 260, .010)], [(1245, 205, .018), (1246, 235, .022), (1246, 260, .010)],
          [(1268, 205, .018), (1266, 235, .022), (1270, 260, .010)], [(1290, 205, .016), (1286, 235, .020), (1292, 258, .010)]):
    back(q, .021, strip=(1, 4, 7), open_=True, steps=7)
# Back: from the whorl over to his right.
back([(1210, 130, .012), (1204, 168, .032), (1206, 210, .030), (1216, 246, .022)], .0225, strip=1)
back([(1212, 130, .012), (1232, 168, .036), (1240, 212, .032), (1246, 248, .022)], .0230, strip=0)
back([(1214, 130, .012), (1250, 160, .038), (1274, 200, .034), (1282, 244, .024)], .0230, strip=2)
back([(1214, 128, .012), (1262, 146, .030), (1300, 180, .028), (1330, 192, .028)], .0215, strip=3)
back([(1214, 126, .012), (1266, 130, .028), (1308, 154, .030), (1332, 172, .030), (1344, 164, .038)], .0205, strip=1)
back([(1213, 124, .014), (1256, 112, .022), (1300, 130, .026), (1318, 137, .030), (1328, 126, .038)], .0195, strip=2)
back([(1207, 128, .012), (1180, 152, .032), (1172, 186, .026), (1184, 214, .022)], .0205, strip=2)
back([(1207, 128, .012), (1188, 150, .036), (1190, 186, .034), (1212, 206, .030)], .0205, strip=0)
# Crown: broad locks that close the top between the front and the back.
for a, low, w, strip in ((140, 34, .034, 0), (180, 28, .034, 2), (222, 34, .034, 1), (104, 38, .031, 4), (258, 40, .031, 3)):
    C.add([H.point(24, 66, .010), H.point(a, 84, .016), H.point(a, 60, .016), H.point(a - 6, low, .014)], w, w * .5, strip=strip, center=(0, .915, -.018), steps=8, point=2.4, open_=True)
# Sides: combed back over the ears; grey at the temples and behind the ears.
C.side([(786, 208, .002), (798, 218, .010), (812, 236, .012), (822, 256, .008)], .0195, strip=4, **LOCK)
C.side([(752, 180, .004), (790, 194, .014), (820, 218, .016), (832, 244, .012)], .0200, strip=1, **LOCK)
C.side([(736, 156, .004), (776, 160, .014), (816, 184, .020), (840, 216, .018)], .0205, strip=0, **LOCK)
C.side([(738, 146, .004), (782, 142, .016), (828, 158, .022), (850, 190, .024)], .0195, strip=2, **LOCK)
C.side([(778, 200, .008), (796, 210, .018), (804, 226, .020)], .0110, strip=6, **LOCK)
C.side([(738, 184, .010), (760, 196, .012), (786, 201, .015), (800, 212, .016)], .0135, strip=6, **LOCK)
C.side([(732, 168, .010), (762, 180, .015), (792, 192, .020), (812, 200, .023)], .0165, strip=5, **LOCK)
C.side([(738, 158, .008), (764, 166, .015), (790, 176, .020)], .0105, strip=6, **LOCK)
over_top(C, (-.056, -.028, .000, .028, .056), .014, .0260)
for s in (1, -1):  # temples, below the front locks
    C.add([H.point(28 * s, 38, .006), H.point(58 * s, 40, .012), H.point(92 * s, 34, .012), H.point(120 * s, 22, .010)], .0220, .011, strip=7, center=(0, .915, -.018), steps=7, open_=True)
C.done(name="hair_back")
H.place = FREE
R = lambda q: [(412 - u, v, z) for u, v, z in q]
for turn in (lambda q: q, R):
    C.front(turn([(292, 316, .064), (322, 336, .042), (356, 354, .014), (370, 362, -.012)]), .0120, lean=.5, strip=5, **LOCK)
    C.front(turn([(292, 330, .060), (324, 362, .040), (352, 384, .016), (362, 408, -.002), (350, 430, -.014)]), .0140, lean=.6, strip=6, **LOCK)
    C.front(turn([(300, 350, .052), (316, 386, .036), (314, 422, .036), (306, 452, .044)]), .0095, lean=.8, strip=5, **LOCK)
# The quiff: out of the parting on his left, over and down to his right, each lock with a hooked tip.
C.front([(292, 242, .010), (288, 200, .016), (240, 184, .012), (182, 186, .006)], .0190, lean=-.1, strip=4, **LOCK)
C.front([(284, 252, .034), (280, 204, .044), (226, 186, .046), (168, 186, .042), (138, 200, .036)], .0190, lean=-.1, strip=0, steps=11)
C.front([(276, 262, .054), (262, 206, .066), (200, 192, .070), (142, 210, .066), (110, 216, .056), (97, 194, .050)], .0185, lean=-.2, strip=2, steps=12)
C.front([(170, 276, .080), (116, 322, .078), (68, 354, .058), (32, 366, .034), (16, 352, .026)], .0170, lean=-.4, strip=7, steps=10)
C.front([(270, 270, .070), (252, 216, .082), (186, 208, .088), (112, 240, .082), (66, 264, .066), (44, 262, .054), (37, 242, .048)], .0205, lean=-.3, strip=1, steps=13)
C.front([(256, 278, .084), (240, 238, .096), (184, 236, .104), (122, 286, .102), (70, 324, .084), (30, 318, .064), (14, 284, .054)], .0235, lean=-.3, strip=3, steps=13)
for q in ([(186, 256, .086), (186, 272, .094), (194, 287, .092)], [(206, 250, .088), (206, 272, .096), (207, 290, .094)], [(228, 256, .086), (228, 272, .094), (220, 287, .092)]):
    C.front(q, .0120, strip=7, steps=6, point=2.4)
# His left of the parting.
C.front([(268, 258, .056), (308, 246, .046), (338, 280, .022), (352, 318, .000)], .0180, lean=.4, strip=4, **LOCK)
C.front([(260, 276, .080), (300, 274, .070), (334, 308, .046), (360, 346, .020), (367, 384, .000)], .0190, lean=.4, strip=1, **LOCK)
C.front([(268, 284, .080), (300, 304, .064), (332, 330, .044), (356, 348, .026)], .0125, lean=.4, strip=0, **LOCK)
C.done()
T = Locks(seed=3)
for x, w, end in ((0.0165, .0115, .770), (-0.0165, .0115, .770), (0.0085, .0125, .761), (-0.0085, .0125, .761), (0.0, .0135, .753)):
    T.add([(x * 0.45, 0.8060, 0.0775), (x * 1.0, 0.7900, 0.0850), (x * 0.95, 0.7760, 0.0855), (x * 0.30, end, 0.0790)], w, w * 0.75, normals=(x * 8, 0, 1), strip=7, steps=6, root=0.45, belly=0.40, point=1.3)
H.locks(T, name="goatee", hide=False)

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
