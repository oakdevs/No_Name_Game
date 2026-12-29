"""Vargan: grey-skinned dragoon with ram's horns and a dark mane, black plate with gold, red plume on his left shoulder, winged helmet on the hip, winged lance."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bald import FrontSkin
from parts_curls import Curls
from parts_man import man
from parts_poles import outline_blade
from parts_props import *
from parts_wings import emblem, ram_horn, tufts, wing

SKELETON = {
    "hip": (0.096, 0.545, 0.000), "knee": (0.114, 0.312, 0.008), "ankle": (0.138, 0.124, -0.006),
    "shoulder": (0.164, 0.792, -0.012), "neck": (0, 0.930, -0.036), "waist": 0.600,
    "elbow": (0.232, 0.645, -0.022), "hand": (0.298, 0.472, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.820, "base": 0.500},
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.120), (0, 0.46, 0.140), (0, 0.360, 0.150)]),
               "tabard1": ("hips", 4, [(0, 0.560, -0.112), (0, 0.46, -0.136), (0, 0.360, -0.148)]),
               "helm0": ("hips", 2, [(0, 0.600, -0.130), (0, 0.500, -0.160)])},
}
F = Fighter("vargan", SKELETON, {
    "Skin": painted("vargan_face.png", 0.62, faces=4), "Hair": painted("vargan_hair.png", 0.50, 0.06),
    "Dark": metal("#4c3c47", 0.40, 0.35), "Gold": GOLD, "Steel": metal("#c9c2cc"), "Visor": metal("#75687a", 0.40, 0.40), "Black": matte("#17121a", 0.8),
    "Horn": matte("#a37a6c", 0.55), "HornLine": matte("#5d4038", 0.60), "Scale": metal("#b9afbc", 0.50, 0.12), "Shirt": matte("#3b303c", 0.80), "Glove": matte("#5b4d5a", 0.70), "Boot": matte("#574955", 0.55), "Sole": matte("#463a45", 0.70), "Wood": matte("#4a3d4a", 0.50),
})
# ---------------------------------------------------------------- head
FACE = ((0.7755, 0.0200), (0.7810, 0.0290), (0.7900, 0.0400), (0.8000, 0.0545), (0.8080, 0.0600), (0.8340, 0.0660), (0.8680, 0.0690), (0.8950, 0.0700), (0.9150, 0.0660), (0.9300, 0.0580), (0.9450, 0.0500))
args = man(FACE, width=0.88, ear=0, neck=(0.054, 0.050), nose={"y": 0.8420, "z": 0.1040, "tip": 0.0060, "bridge": 0.0056, "wing": 0.0050, "wing_x": 0.0100})
H = F.head(scale=1.0, **args)
drawn_face(H, "vargan_face.png", "faces_vargan.png", marks=(200, 388, 507), outline=FACE,
           hide=[[(-0.075, 0.970), (-0.012, 0.970), (-0.024, 0.930), (-0.036, 0.922), (-0.034, 0.9075), (-0.030, 0.8995), (-0.044, 0.9080), (-0.058, 0.9010), (-0.075, 0.9060)],
                 [(0.075, 0.970), (0.012, 0.970), (0.030, 0.9450), (0.034, 0.9260), (0.056, 0.9240), (0.0640, 0.9080), (0.075, 0.9000)], [(-0.02, 0.970), (0, 0.9260), (0.02, 0.970)]]
           + [[(0.0705 * s, 0.905), (0.0705 * s, 0.868), (0.0745 * s, 0.850), (0.0700 * s, 0.830), (0.0700 * s, 0.815), (0.095 * s, 0.815), (0.095 * s, 0.905)] for s in (1, -1)]
           + [[(0.0390 * s, 0.846), (0.0560 * s, 0.872), (0.0800 * s, 0.872), (0.0800 * s, 0.804), (0.0540 * s, 0.804)] for s in (1, -1)])
H.build(2400, hide=lambda c: c[:, 1] > 0.965 - 0.25 * (0.05 - c[:, 2]))
D1, D2 = ("#150f17", "#2c202e", "#4c384d", "#745775"), ("#120d14", "#271c29", "#423143", "#604861")
P1 = ("#3c2a40", "#73537a", "#a681ab", "#8a668f")
ribbons(F.picture("vargan_hair.png"), [D1, D2, D1, D2, P1, ("#5e1a20", "#a42c33", "#cf484b", "#b93a3e"), ("#521519", "#962730", "#c03f44", "#a83238"), ("#0d080f", "#1e1522", "#32243a", "#281c2d")], dark=0.45)
H.hair_cap(tint=0.7, radii=(0.104, 0.112, 0.112), cut=(0.950, 0.062, 0.76, 0.65), tris=420, uv=(0.94, 0.30))
DARK, STREAK, DEEP = (0, 1, 2, 3), 4, 7
C = Curls(H, seed=4, pixel=0.000866, middle=200, eyes=382, sheet=(0.0013, ((650, 750, 850), (.113, -.017, -.147)), ((57, 187, 317), (1.048, .879, .710))))
# The big locks of the front, traced from the face sheet: they start at the peak and bend over to his left.
C.front([(190, 322, .082), (150, 280, .092), (124, 225, .080), (146, 178, .046), (184, 160, .014), (224, 159, -.014)], .0235, lean=0, strip=2, steps=13)
C.front([(150, 300, .080), (108, 278, .088), (80, 238, .082), (86, 204, .066), (108, 186, .052)], .0190, strip=0, steps=11)
C.front([(192, 318, .080), (172, 262, .086), (196, 212, .060), (240, 196, .012), (278, 193, -.036), (299, 167, -.062)], .0230, strip=1, steps=13)
C.front([(196, 318, .080), (192, 268, .084), (228, 232, .062), (278, 228, .010), (318, 236, -.050), (333, 207, -.080)], .0225, strip=3, steps=13)
C.front([(199, 326, .078), (202, 274, .092), (236, 243, .080), (288, 242, .024), (334, 268, -.066), (366, 256, -.104)], .0205, strip=STREAK, steps=13)
C.front([(204, 326, .080), (226, 288, .086), (258, 264, .062), (300, 262, -.004), (340, 276, -.074)], .0200, strip=0)
C.front([(196, 316, .088), (162, 294, .108), (132, 303, .118), (130, 334, .116), (146, 352, .112), (166, 364, .108)], .0138, lean=-.2, strip=2, steps=12)
# The hair line: a peak in the middle, dark hair up to the horns.
C.front([(200, 292, .074), (200, 314, .086), (200, 335, .0900)], .0190, strip=DEEP, steps=7)
for s in (1, -1):
    m = lambda u: 200 + (u - 200) * s
    C.front([(m(198), 318, .086), (m(214), 300, .087), (m(234), 296, .076), (m(250), 301, .054)], .0165, strip=DEEP, steps=6)
    C.front([(m(206), 300, .086), (m(228), 280, .084), (m(252), 280, .064), (m(268), 290, .030)], .0200, strip=DEEP, steps=6)
# Sides: three tiers of tips that stand off, over and under the ears.
for s, k in ((1, (3, 1, 0, 2)), (-1, (2, 0, 3, 1))):
    m = lambda u: 200 + (u - 200) * s
    C.front([(m(268), 318, .056), (m(302), 335, .030), (m(338), 354, -.040), (m(364), 354, -.080), (m(377), 337, -.100)], .0200, face=(.8 * s, .3, .5), strip=k[0], steps=11)
    C.front([(m(272), 338, .020), (m(298), 358, -.036), (m(328), 386, -.084), (m(350), 398, -.106), (m(365), 389, -.120)], .0190, face=(.8 * s, .2, .5), strip=k[1], steps=11)
    C.front([(m(284), 376, -.050), (m(312), 404, -.080), (m(333), 426, -.094), (m(329), 456, -.094)], .0170, face=(.6 * s, .1, .7), strip=k[2])
    C.front([(m(280), 416, -.050), (m(302), 440, -.068), (m(314), 458, -.076), (m(303), 476, -.076)], .0165, face=(.4 * s, .1, .8), strip=k[3])
    C.front([(m(270), 440, -.040), (m(288), 466, -.060), (m(294), 484, -.064), (m(290), 500, -.060)], .0175, face=(.10 * s, 0, 1), strip=k[0])
    C.front([(m(262), 310, .064), (m(280), 342, .050), (m(289), 374, .034), (m(284), 402, .018)], .0160, face=(.9 * s, .1, .4), strip=DEEP, steps=8)
# Crown and back of the head: locks that end in tips behind.
for x, h, strip in ((-.055, .030, 1), (-.020, .036, 0), (.018, .036, 3), (.055, .030, 2)):
    C.add([(x * .7, .985, .050), (x, 1.012 + h * .3, -.010), (x * 1.1, .990 + h * .3, -.080), (x * 1.2, .930, -.120)], .029, .015, strip=strip, center=(0, .900, -.018), root=.7, belly=.5, point=1.9, steps=8, open_=True)
for q, w, strip in (([(.012, .985, -.060), (.026, .990, -.112), (.034, .966, -.152), (.036, .966, -.180), (.036, .984, -.198)], .0310, 1), ([(-.040, .960, -.070), (-.050, .952, -.120), (-.056, .930, -.156), (-.058, .930, -.180), (-.058, .944, -.200)], .0300, 3),
                    ([(.000, .945, -.090), (-.006, .926, -.138), (-.010, .902, -.170), (-.010, .896, -.194), (-.010, .906, -.216)], .0320, 0), ([(.052, .930, -.080), (.062, .912, -.126), (.068, .888, -.158), (.070, .884, -.182), (.070, .896, -.202)], .0300, 2),
                    ([(-.048, .900, -.086), (-.056, .872, -.130), (-.060, .846, -.154), (-.060, .840, -.176), (-.060, .848, -.196)], .0290, 1), ([(.020, .890, -.098), (.028, .862, -.138), (.032, .838, -.158), (.032, .830, -.180), (.032, .838, -.198)], .0290, 3)):
    C.add([v3(*p) for p in q], w, w * .6, strip=strip, center=(0, .885, -.018), steps=11, point=1.35, belly=.36)
C.back([(1290, 112, .030), (1262, 92, .052), (1226, 100, .054), (1200, 124, .046)], .0145, middle=1250, strip=STREAK)
C.back([(1286, 118, .034), (1248, 128, .058), (1232, 156, .060), (1226, 192, .050)], .0165, middle=1250, strip=STREAK)
for way, w, strip in (([(1240, 130, .028), (1200, 145, .046), (1178, 170, .046), (1158, 190, .040)], .020, 0), ([(1282, 135, .028), (1264, 170, .048), (1264, 200, .046), (1272, 232, .036)], .021, 2), ([(1292, 130, .024), (1312, 160, .040), (1320, 190, .040), (1312, 216, .034)], .019, 1),
                      ([(1215, 165, .030), (1190, 195, .044), (1182, 225, .040), (1192, 256, .030)], .021, 3), ([(1245, 175, .030), (1244, 210, .046), (1232, 240, .040), (1212, 268, .026)], .022, 0), ([(1285, 185, .028), (1290, 215, .042), (1298, 240, .038), (1318, 260, .030)], .021, 1),
                      ([(1262, 200, .028), (1268, 235, .036), (1262, 262, .026), (1250, 280, .016)], .021, 3), ([(1200, 215, .022), (1198, 245, .028), (1206, 270, .020), (1222, 284, .012)], .020, 2), ([(1300, 215, .020), (1302, 245, .026), (1290, 268, .020), (1278, 284, .012)], .020, 0)):
    C.back(way, w, middle=1250, strip=strip, steps=10, open_=True)
C.done()
H.pointed_ears(length=0.078, half=0.0155, way=(0.68, 0.36, -0.58), root=(0.0640, 0.841, 0.000), inner=(0.52, 0.42, 0.46))
for s in (1, -1):
    ram_horn(H, [(0.0500 * s, 0.9150, 0.044), (0.0620 * s, 0.9430, 0.046), (0.0860 * s, 0.9620, 0.028), (0.1110 * s, 0.9560, -0.014), (0.1280 * s, 0.9400, -0.056), (0.1370 * s, 0.9390, -0.092), (0.1420 * s, 0.9680, -0.118)], 0.0275, "Horn", lines="HornLine")

# Three plates on each cheekbone, their tips to the mouth, where the face sheet shows them.
S = FrontSkin(H)
for col, row, rise, ln, w in ((126, 410, 40, .0200, .0118), (136, 430, 26, .0245, .0140), (134, 450, 24, .0215, .0130)):
    for s in (1, -1):
        X, Y = (200 - col) * 0.000866 * s, 0.879 + (388 - row) * 0.000866
        c, e = S.at(X, Y), 0.006
        n = unit(np.cross(S.at(X + e, Y) - S.at(X - e, Y), S.at(X, Y + e) - S.at(X, Y - e)))
        n = n if n[2] > 0 else -n
        d = unit(v3(-s * math.cos(D(rise)), math.sin(D(rise)), 0.35))
        d = unit(d - n * (d @ n))
        x = np.cross(d, n) * w
        a, b, j, k, m = c + d * ln + n * .0050, c - d * ln * 0.9 + n * .0020, c - d * .005 + x + n * .0045, c - d * .005 - x + n * .0045, c - d * .003 + n * .0120
        P = np.array([[a, j, m], [j, b, m], [b, k, m], [k, a, m]])
        P = facing(P, np.broadcast_to(n, P.shape))
        H.add("scale", "Scale", P, corner_normals(P, 10))

# ---------------------------------------------------------------- trunk
F.trunk([(0.500, 0.116, 0.104, 0.092), (0.590, 0.106, 0.100, 0.088), (0.665, 0.120, 0.112, 0.094), (0.735, 0.138, 0.124, 0.102), (0.795, 0.128, 0.104, 0.096), (0.845, 0.090, 0.070, 0.076)])
F.cuirass(0.570, 0.838, "Dark")


def on(a, y, off=0.0):
    return F.T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), off)


F.trunk_band("breast_edge", lambda a: 0.664 + 0.010 * np.sin(np.clip(np.abs(a) / 52, 0, 1) * np.pi) - 0.028 * np.clip(1 - np.abs(a) / 24, 0, 1), -52, 52, "Gold", 0.0190, 0.0068, off=0.004, n=29)
for s in (1, -1):
    a, y = np.array([50, 56, 58, 52, 47]) * s, np.array([0.660, 0.690, 0.730, 0.770, 0.812])
    p, n = on(a, y, 0.004)
    F.add("breast_edge", "torso", "Gold", *sweep(p, bar(0.0165, 0.0068, 0.3), n, crease=42))
    for x0, x1 in ((22, 26),):
        p, n = on([x0 * s, x1 * s], [0.650, 0.606], 0.003)
        F.add("belly_line", "torso", "Gold", *sweep(p, bar(0.0095, 0.0050, 0.3), n, crease=42))
F.trunk_band("neck_edge", lambda a: np.where(np.abs(a) < 90, 0.782 + 0.058 * np.clip(np.abs(a) / 60, 0, 1), 0.840 - 0.024 * np.clip(1 - (180 - np.abs(a)) / 40, 0, 1)), -180, 180, "Gold", 0.0180, 0.0075, off=0.006, n=45, closed=True)
F.trunk_band("belt", lambda a: 0.606 - 0.040 * np.clip(1.6 - np.abs(a) / 20, 0, 1), -180, 180, "Gold", 0.0220, 0.0080, off=0.010, n=49, closed=True)
SHAPE = [(221, 419), (228, 407), (238, 398), (252, 393), (269, 392), (262, 402), (253, 425), (264, 415), (279, 407), (303, 405), (300, 424), (301, 447), (310, 424), (322, 404), (338, 388), (360, 370), (342, 373), (322, 380), (302, 387), (290, 387), (286, 380), (290, 370), (277, 367), (260, 371), (244, 380), (231, 396)]
emblem(F, lambda q: F.T.on((965 - q[:, 1]) * 0.0013, np.arcsin(np.clip((q[:, 0] - 298) * 0.00142 / 0.128, -1, 1)), 0.0025), SHAPE, thick=0.0062)
# ---------------------------------------------------------------- collars
stand_collar(F, 0.796, 0.868, (0.084, 0.080), (0.072, 0.068), -0.026, open_=0.5, open_top=0.5, mat="Dark", trim=None)
q = np.radians(np.linspace(-62, 62, 13))
F.add("inner_edge", "chest", "Gold", *sweep(np.stack([0.0735 * np.sin(q), 0 * q + 0.865, 0.0695 * np.cos(q) - 0.026], -1), bar(0.0150, 0.0070, 0.3), np.stack([np.sin(q), 0 * q, np.cos(q)], -1), crease=42))
F.add("inner_edge", "chest", "Gold", *sweep(np.array([(0, 0.862, 0.0455), (0, 0.826, 0.0520), (0, 0.798, 0.0600)]), bar(0.0145, 0.0070, 0.3), (0, 0, 1), crease=42))
for y, z, r in ((0.848, 0.0480, 0.0125), (0.812, 0.0590, 0.0135)):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0, y, z), (0, 0.1, 1), r, r * 0.9, 12, 3))
for s in (1, -1):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0.034 * s, 0.828, 0.0470), (0.45 * s, 0.1, 1), 0.0062, 0.0055, 8, 2))
stand_collar(F, 0.808, 0.914, (0.092, 0.092), (0.118, 0.110), -0.030, open_=48, open_top=38, mat="Dark", trim=("Gold", 0.0170, 0.0068), notch=0.014, back_up=-0.022)
stand_collar(F, 0.802, 0.868, (0.102, 0.098), (0.134, 0.120), -0.032, open_=58, open_top=56, mat="Dark", trim=("Gold", 0.0140, 0.0062), notch=0.0, back_up=-0.004, name="collar_low")

# ---------------------------------------------------------------- arms
F.shoulder_plate("lame", -1, [(0.070, -0.004), (0.090, -0.036), (0.103, -0.074)], (-136, 136), region="lame", nv=4, mat="Dark", trim=("Gold", "lbr", 0.0185, 0.0062))
F.shoulder_plate("pauldron", -1, [(0.001, 0.046), (0.048, 0.040), (0.082, 0.016), (0.098, -0.026)], (-140, 140), closed=True, mat="Dark", dip=lambda a: -0.022 * np.clip(1 - np.abs(a - 62) / 40, 0, 1) - 0.022 * np.clip(1 - np.abs(a + 62) / 40, 0, 1), trim=("Gold", "b", 0.0185, 0.0068), rivets=[(0.70, 0.56, 0.0115), (0.30, 0.56, 0.0115)])
F.shoulder_plate("pauldron", 1, [(0.001, 0.030), (0.044, 0.024), (0.074, 0.002), (0.087, -0.034)], (-140, 140), closed=True, mat="Dark", trim=("Gold", "b", 0.0165, 0.0062))
# The plume lies on the shoulder: thick locks side by side on a rounded ground, from the clasp in front over the top and down behind.
c, form = F.j("uarm_l") + v3(0.008, -0.022, 0), v3(0.102, 0.090, 0.112)
root = unit(v3(-0.30, -0.30, 1))
high = unit(v3(0, 1, 0) - root * root[1])
out = np.cross(high, root)
out = out * np.sign(out[0])
ways = []
for i, (turn, far) in enumerate(((-20, 146), (6, 158), (32, 164), (58, 158), (82, 140))):
    d = high * math.cos(D(turn)) + out * math.sin(D(turn))
    path = []
    for t in (0.0, 0.25, 0.5, 0.75, 1.0):
        q = D(8 + (far - 8) * t)
        p = c + (root * math.cos(q) + d * math.sin(q)) * form * (0.93 + 0.07 * math.sin(math.pi * t))
        path.append(p + v3(0, -0.058 * t ** 2.4 * (0.45 + 0.55 * turn / 82), 0))
    ways.append((path, 0.0350, tuple(c)))
tufts(F, "plume", "pauldron", ways, side="l", steps=11, thick=0.62, point=3.0)
boss = c + root * form * 1.12 + v3(0, 0, 0.012)
bn = unit(v3(0.04, -0.02, 1))
turned_piece(F, "clasp", "pauldron", "Gold", [(0.0240, -0.012), (0.0255, 0.002), (0.0225, 0.0065), (0.0175, 0.0065), (0.0165, 0.0125), (0.0095, 0.0175), (0.0004, 0.0190)], boss, bn, 16, side="l")
wing(F, boss + bn * 0.008 + v3(0.012, 0.004, 0), unit(v3(0.40, 0.12, 1)), (0.90, 0.46, -0.3), [(0.098, 0.0140, 0), (0.082, 0.0130, -26), (0.060, 0.0120, -52)], region="pauldron", side="l", thick=0.0070)
for s in (1, -1):
    F.arm(s, r=(0.052, 0.054, 0.047, 0.036), to=0.66, tris=300)
    F.vambrace(s, r=(0.064, 0.050, 0.043, 0.049), crest=0.040, mat="Dark", trims=(("Gold", 0.0200, 0.0070), ("Gold", 0.0190, 0.0072)), ridge="Gold")
    F.fist(s, "Glove", 1.08, tris=980, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.114, 0.062, 0.094), r=(0.064, 0.074, 0.066, 0.050), tris=700)
for s in (1, -1):
    F.tasset("tasset", s, 0.596, lambda u: 0.476 - 0.026 * np.sin(np.pi * u), 17, 163, r=(0.110, 0.096), flare=0.54, off=0.015, back=True, mat="Dark", nu=17, nv=5, trim=("Gold", "lbr", 0.0185, 0.0064))
    F.greave(s, top=-0.010, dip=-0.052, wide=62, r=(0.076, 0.070, 0.060, 0.056, 0.064), mat="Dark", trims=(("Gold", 0.0190, 0.0068), ("Gold", 0.0200, 0.0080)), keel=0.006)
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    out = lambda a, y, r: v3(an[0] + (kn[0] - an[0]) * (y - an[1]) / (kn[1] - an[1]) + math.sin(D(a)) * r * s, y, an[2] + (kn[2] - an[2]) * (y - an[1]) / (kn[1] - an[1]) + math.cos(D(a)) * r)
    F.add("boot_stud", "shin", "Gold", *dome(out(0, 0.170, 0.0640), (0, 0, 1), 0.0155, 0.0140, 12, 3), side=t)
    wing(F, out(50, 0.160, 0.0640), unit(v3(math.sin(D(62)) * s, 0.10, math.cos(D(62)))), (0.34 * s, 1, -0.30), [(0.190, 0.0230, 0), (0.130, 0.0210, -15 * s)], region="shin", side=t, thick=0.0090, bend=0.06, steps=8)
    F.add("boot_line", "shin", "Gold", *sweep(np.array([out(-34, 0.160, 0.0600), out(-38, 0.215, 0.0640), out(-46, 0.262, 0.0720)]), bar(0.0125, 0.0070, 0.3), unit(v3(math.sin(D(-38)) * s, 0, math.cos(D(-38)))), crease=42), side=t)
    F.boot(s, (1.30, 1.04, 1.06), toe="Boot")
F.tabard(0.590, 0.372, half=(0.038, 0.062), z=([0.59, 0.50, 0.44, 0.36], [0.108, 0.136, 0.150, 0.158]), mat="Dark", trim=("Gold", 0.0170, 0.0060), gem=None, point=0.040, nv=8)
F.tabard(0.590, 0.372, half=(0.038, 0.062), z=([0.59, 0.50, 0.44, 0.36], [0.100, 0.128, 0.142, 0.150]), mat="Dark", trim=("Gold", 0.0170, 0.0060), gem=None, point=0.040, nv=8, chain="tabard1", front=-1)

# ---------------------------------------------------------------- the helmet on his hip, its face to the back
O, lean = v3(0, 0.538, -0.176), rot((1, 0, 0), -10)
h = lambda x, y, z: O + lean @ v3(-x, y, -z) * 1.26
hd = lambda x, y, z: lean @ v3(-x, y, -z)
add_ = F.add


def hung(name, region, mat, P, N, uv=None, col=None, **k):
    """Everything on this chain hangs as one stiff piece."""
    if region == "dyn:helm0":
        k["share"] = np.full(np.shape(P)[:2], 0.35)
    add_(name, region, mat, P, N, uv, col, **k)


F.add = hung


def hang(name, mat, P, N, uv=None):
    F.add(name, "dyn:helm0", mat, P, N, uv)


shell = [(0.0400, -0.062), (0.0480, -0.040), (0.0500, -0.010), (0.0480, 0.012), (0.0400, 0.032), (0.0260, 0.046), (0.0140, 0.051)]
a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
G = np.array([[h(r * math.sin(b), y, r * 1.02 * math.cos(b)) for b in a] for r, y in shell])
P = outward(grid_tris(G, wrap_u=True), h(0, -0.01, 0))
hang("helm", "Dark", P, corner_normals(P, 45))
az = np.linspace(-66, 66, 13)
low = -0.034 - 0.030 * np.clip(1 - np.abs(az) / 60, 0, 1)
up = 0.004 + 0.014 * np.cos(np.radians(az) * 1.2)
G = np.array([[h((0.0545 + 0.004 * math.exp(-(b / 12) ** 2)) * math.sin(D(b)), u + (l - u) * v, (0.0565 + 0.007 * math.exp(-(b / 14) ** 2)) * math.cos(D(b))) for b, u, l in zip(az, up, low)] for v in np.linspace(0, 1, 4)])
P, N = sheet(G, 0.004, crease=40, center=h(0, -0.01, 0), back=False)
hang("visor", "Visor", P, N)
edge = np.concatenate([G[0], G[1:-1, -1], G[-1, ::-1], G[1:-1, 0][::-1]])
hang("visor_edge", "Gold", *sweep(edge, bar(0.0130, 0.0075, 0.3), unit(edge - h(0, -0.01, 0)), closed=True, crease=50))
for b in (-34, -13, 13, 34):
    n = hd(math.sin(D(b)), 0, math.cos(D(b)))
    p = np.array([h(0.0592 * math.sin(D(b)), y, 0.0625 * math.cos(D(b))) for y in (0.002, -0.032 + 0.006 * (abs(b) > 20))])
    hang("slot", "Black", *sweep(p, bar(0.0068, 0.0040, 0.2), n, crease=30))
turned_piece(F, "helm_ring", "dyn:helm0", "Gold", [(0.0200, -0.010), (0.0270, -0.008), (0.0270, 0.010), (0.0190, 0.012)], h(0, 0.053, 0), hd(0, 1, 0), 14)
for s in (1, -1):
    p = h(0.0545 * s, -0.010, 0.020)
    hang("helm_boss", "Gold", *dome(p, hd(0.90 * s, 0, 0.45), 0.0175, 0.0135, 12, 3))
    wing(F, p + hd(0.002 * s, 0.006, 0), hd(0.35 * s, 0, 1), hd(0.30 * s, 1, 0), [(0.084, 0.0140, 0), (0.064, 0.0130, 24 * s), (0.044, 0.0120, 48 * s)], region="dyn:helm0", name="helm_wing", both=True)
ways = []
for i, (f, z) in enumerate(((-88, .010), (-60, .026), (-34, -.010), (-8, .028), (18, .000), (44, .024), (72, .006), (-20, -.030), (30, -.032))):
    q = D(f)
    x, y = math.sin(q), math.cos(q)
    ways.append(([h(0, 0.054, 0), h(x * 0.032, 0.066 + y * 0.036, z * 0.7), h(x * 0.054 + 0.012, 0.080 + y * 0.056, z), h(x * 0.046 + 0.042, 0.076 + y * 0.052, z), h(0.050 + x * 0.034, 0.058 + y * 0.034, z * 0.8)], 0.0265, tuple(h(0.014, 0.076, 0))))
ways.append(([h(0.004, 0.056, 0), h(0.040, 0.088, 0.012), h(0.076, 0.076, 0.012), h(0.082, 0.030, 0.006), h(0.068, -0.004, 0)], 0.0270, tuple(h(0.02, 0.03, 0))))
tufts(F, "helm_plume", "dyn:helm0", ways, steps=9, thick=0.62, point=3.0)

F.add = add_

# ---------------------------------------------------------------- winged lance
F.lathe("shaft", "Wood", [(0.0165, y) for y in np.linspace(-0.360, 0.560, 5)], 12)
for y, w in ((0.553, 0.012), (0.477, 0.013), (0.402, 0.013)):
    F.lathe("shaft_ring", "Gold", [(0.0165, y - w), (0.0245, y - w * 0.92), (0.0245, y + w * 0.92), (0.0165, y + w)], 12, crease=35)
F.lathe("butt", "Gold", [(0.0004, -0.500), (0.0250, -0.388), (0.0300, -0.380), (0.0300, -0.366), (0.0165, -0.358)], 10, crease=30)
edge = [(0.820, 0.0), (0.765, 0.0120), (0.710, 0.0245), (0.668, 0.0350), (0.638, 0.0440), (0.604, 0.0270), (0.560, 0.0200)]
line = [(0.790, 0.0), (0.750, 0.0050), (0.705, 0.0105), (0.665, 0.0150), (0.640, 0.0180), (0.604, 0.0130), (0.560, 0.0100)]
outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Steel", "Steel"), (0.0110, 0.0170))
wx, wy, wz = (F.bones["weapon"][1][:, i] for i in range(3))
for s in (1, -1):
    wing(F, F.wp((0, 0.490, 0.018 * s)), wx, wy * 0.8 + wz * s * 0.50, [(0.084, 0.0165, 0), (0.066, 0.0150, -20 * s), (0.048, 0.0130, -40 * s)], region="weapon", name="lance_wing", both=True, thick=0.0060)
F.save()
