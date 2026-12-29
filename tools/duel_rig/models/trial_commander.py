"""Commander Thorne: massive old warrior, iron grey mane, blackened plate with golden thorns, green cloak over the right shoulder, lance and round shield."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls, fit_hair
from parts_finery import star
from parts_poles import outline_blade, pole
from parts_man import man
from parts_props import *
from parts_thorns import ridge, thorn

NECK = (0, 0.930, -0.030)
SKELETON = {
    "hip": (0.094, 0.575, 0.000), "knee": (0.120, 0.328, 0.008), "ankle": (0.148, 0.130, -0.008),
    "shoulder": (0.170, 0.828, -0.014), "neck": NECK, "waist": 0.606,
    "elbow": (0.245, 0.672, -0.030), "hand": (0.262, 0.602, 0.120),
    "elbow_r": (-0.248, 0.668, -0.024), "hand_r": (-0.312, 0.502, 0.026),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.760, "base": 0.520},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.080, "held": -0.010},
    "cape": [(0.130, 0.830, -0.095), (0.180, 0.585, -0.135), (0.282, 0.165, -0.125)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.590, 0.134), (0, 0.45, 0.156), (0, 0.290, 0.162)])},
}
F = Fighter("trial_commander", SKELETON, {
    "Skin": painted("trial_commander_face.png", 0.62, faces=4), "Hair": painted("trial_commander_hair.png", 0.52, 0.05),
    "Dark": metal("#3a3240", 0.42, 0.35), "Cloth": matte("#2b2530", 0.80), "Gold": GOLD, "Emerald": metal("#58b81c", 0.15, 0.2, glow=0.25),
    "Cloak": matte("#24503a", 0.80), "Boot": matte("#352e3a", 0.46), "Sole": matte("#4a342c", 0.70), "Wood": matte("#4a3026", 0.58), "Leather": matte("#4a2c20", 0.62),
})
# ---------------------------------------------------------------- head
FACE = ((0.7730, 0.0150), (0.7780, 0.0310), (0.7850, 0.0415), (0.7900, 0.0480), (0.8000, 0.0585), (0.8100, 0.0632), (0.8200, 0.0642), (0.8400, 0.0642), (0.8600, 0.0640), (0.8800, 0.0635), (0.9000, 0.0620), (0.9200, 0.0575), (0.9400, 0.0470))
H = F.head(scale=0.95, **man(FACE, chin=0.008, width=0.78, ear=1.20, ear_low=0.012, socket=1.7, soft=0.45, under=0.55, neck=(0.062, 0.060), nose={"y": 0.8520, "z": 0.1060, "tip": 0.0082, "bridge": 0.0066, "wing": 0.0078, "wing_x": 0.0125}))
drawn_face(H, "trial_commander_face.png", "faces_commander_thorne.png", marks=(213, 399, 551), outline=FACE, hide=[[(-0.062, 0.955), (-0.016, 0.955), (-0.023, 0.920), (-0.030, 0.911), (-0.0470, 0.902), (-0.062, 0.912)]]
           + [[(0.0615 * s, 0.930), (0.0615 * s, 0.862), (0.080 * s, 0.862), (0.080 * s, 0.930)] for s in (1, -1)],
           keep=[[(-0.018, 0.885), (-0.018, 0.922), (0.026, 0.922), (0.026, 0.885)]] + [[(0.022 * s, 0.860), (0.032 * s, 0.862), (0.046 * s, 0.835), (0.044 * s, 0.808), (0.034 * s, 0.808)] for s in (1, -1)])
H.build(2080, hide=lambda c: (c[:, 1] > 0.965) | (c[:, 2] < -0.045) & (c[:, 1] > 0.83))
fit_hair(H, 0.869, 0.0057, 0.99, 0.90)
G1, G2 = ("#453c48", "#7c707e", "#b6a9b8", "#9a8c9c"), ("#3d3540", "#6e6270", "#a497a6", "#8a7d8c")
S1, S2 = ("#7c727a", "#bdb2b8", "#ece4e6", "#d8ced2"), ("#6e646c", "#aca1a8", "#ded5d8", "#c8bdc2")
ribbons(F.picture("trial_commander_hair.png"), [G1, G2, G1, G2, G1, S1, S2, ("#2c2630", "#4a414c", "#6e6270", "#564c58")], dark=0.45)
H.hair_cap(tint=0.8, radii=(0.108, 0.116, 0.118), cut=(0.958, 0.064, 0.76, 0.65), tris=420, uv=(0.94, 0.35))
# Side view: five times the sheet from (640, 80), columns less 0; front view: three times the first face from (0, 180).
class Mane(Curls):
    """The drawn mane is wider for its height than the pixels give, seen over the broad face."""
    def at(self, u, v, z):
        return super().at(u, v, z) * [1.03, 1, 1]


C = Mane(H, seed=4, pixel=0.00026, middle=639, eyes=660, sheet=(0.00033, ((179, 549, 1040), (.108, -.010, -.186)), ((60, 515, 790), (1.034, .884, .796))))
LOCK = dict(point=2.3, root=.60, belly=.45, steps=8)
B = lambda *q: [((c - 1242) * 5, (r - 80) * 5, h) for c, r, h in q]
# Nape.
for q in (B((1212, 195, .020), (1208, 222, .026), (1198, 256, .008)), B((1240, 195, .022), (1242, 225, .028), (1234, 262, .008)), B((1268, 195, .020), (1270, 222, .026), (1280, 256, .008)),
          B((1190, 185, .020), (1184, 212, .030), (1172, 232, .034)), B((1295, 185, .020), (1300, 212, .030), (1312, 232, .034))):
    C.back(q, .025, middle=0, strip=(1, 3, 7), **{**LOCK, "open_": True, "steps": 8})
# From the whorl to both sides, each with a hooked tip.
for q, w, strip in ((B((1218, 128, .012), (1240, 172, .044), (1285, 212, .046), (1316, 218, .056), (1331, 203, .066)), .0215, 0),
                    (B((1216, 128, .012), (1196, 175, .044), (1176, 208, .046), (1160, 212, .056), (1148, 198, .067)), .0215, 1),
                    (B((1218, 126, .012), (1250, 155, .050), (1300, 190, .050), (1328, 194, .060), (1343, 179, .070)), .0215, 2),
                    (B((1215, 126, .012), (1185, 160, .050), (1163, 186, .050), (1150, 188, .060), (1136, 184, .064)), .0205, 3),
                    (B((1218, 124, .012), (1255, 135, .054), (1300, 158, .054), (1326, 160, .064), (1338, 146, .071)), .0205, 1),
                    (B((1215, 124, .012), (1186, 138, .054), (1164, 160, .054), (1150, 158, .064), (1137, 157, .066)), .0190, 0),
                    (B((1218, 122, .012), (1250, 115, .056), (1286, 126, .056), (1304, 126, .068), (1314, 112, .074)), .0190, 2),
                    (B((1215, 122, .012), (1192, 118, .056), (1172, 130, .056), (1160, 126, .068), (1146, 122, .070)), .0175, 3),
                    (B((1218, 120, .012), (1240, 100, .058), (1262, 104, .058), (1274, 109, .059), (1283, 97, .062)), .0170, 0),
                    (B((1216, 122, .020), (1205, 145, .060), (1212, 168, .062), (1228, 184, .072)), .0165, 5),
                    (B((1218, 150, .010), (1212, 185, .036), (1222, 215, .036), (1216, 238, .040)), .0230, 1), (B((1228, 160, .010), (1250, 192, .036), (1256, 220, .036), (1262, 240, .040)), .0230, 3)):
    C.back(q, w, middle=0, strip=strip, **LOCK)
# Over the top, from the forehead to the back, as the side view shows it.
T = lambda *q: [v3(x, 1.040 - (r - 60) * .00036, float(np.interp(c, (179, 549, 1040), (.108, -.010, -.186)))) for c, r, x in q]
for q, w, strip in ((T((330, 260, -.012), (390, 150, -.018), (490, 78, -.022), (630, 78, -.024), (740, 98, -.022), (786, 66, -.022), (800, 8, -.022)), .0250, 0),
                    (T((330, 270, .030), (400, 165, .040), (500, 92, .044), (640, 100, .040), (760, 130, .034), (816, 96, .032), (832, 32, .032)), .0245, 2),
                    (T((330, 280, -.050), (420, 175, -.062), (560, 135, -.066), (700, 165, -.058), (830, 200, -.046), (912, 180, -.040), (950, 108, -.038)), .0240, 1),
                    (T((340, 285, .064), (430, 190, .074), (570, 155, .076), (710, 180, .066), (850, 215, .050), (925, 190, .040), (962, 118, .038)), .0230, 3),
                    (T((480, 130, .008), (620, 120, .010), (760, 170, .006), (890, 235, .002), (980, 220, .000), (1022, 150, .000)), .0250, 4),
                    (T((330, 300, -.076), (420, 205, -.084), (540, 165, -.086), (650, 178, -.080), (748, 196, -.070)), .0150, 5)):
    C.add(q, w, w * .60, strip=strip, center=(0, .915, -.030), **{**LOCK, "steps": 9})
# Sides, combed back over the ears.
C.side([(420, 470, .006), (500, 500, .022), (640, 530, .030), (790, 580, .032), (832, 668, .034)], .0205, strip=1, **LOCK)
C.side([(600, 560, .012), (690, 620, .022), (738, 690, .026), (742, 762, .022)], .0170, strip=7, **LOCK)
C.side([(700, 540, .016), (820, 620, .028), (890, 690, .030), (900, 735, .034)], .0190, strip=3, **LOCK)
C.side([(400, 420, .006), (560, 440, .034), (760, 480, .040), (900, 545, .044), (990, 552, .056), (1048, 488, .068)], .0215, strip=0, **LOCK)
C.side([(385, 372, .008), (540, 385, .040), (700, 425, .050), (825, 512, .058)], .0185, h=.5, strip=6, **LOCK)
C.side([(380, 330, .006), (560, 300, .040), (760, 330, .048), (900, 400, .050), (975, 392, .062), (1026, 325, .072)], .0220, strip=2, **LOCK)
C.side([(345, 320, .006), (470, 275, .038), (610, 300, .050), (755, 332, .062)], .0180, h=.5, strip=5, **LOCK)
# Sideburns.
# His right: swept over from the parting in big layers.
C.front([(330, 690, -.040), (250, 800, -.056), (258, 900, -.064), (330, 1000, -.064)], .0160, strip=7, **LOCK)
C.front([(350, 600, -.016), (258, 720, -.044), (206, 820, -.052), (234, 904, -.052)], .0165, strip=1, **LOCK)
C.front([(400, 500, .036), (290, 580, .000), (186, 670, -.022), (134, 760, -.032), (166, 830, -.034)], .0190, strip=0, **LOCK)
C.front([(440, 440, .064), (300, 475, .044), (170, 560, .016), (90, 605, -.002), (26, 552, -.012)], .0205, strip=2, **LOCK)
C.front([(470, 420, .082), (350, 465, .070), (235, 540, .048), (141, 608, .026)], .0175, h=.55, strip=6, **LOCK)
C.front([(520, 330, .060), (370, 310, .046), (230, 370, .020), (145, 420, .004), (98, 350, -.004)], .0200, strip=1, **LOCK)
C.front([(690, 420, .092), (620, 300, .096), (460, 310, .086), (310, 370, .072), (192, 406, .054)], .0205, h=.55, strip=5, **LOCK)
C.front([(700, 300, .056), (520, 180, .042), (380, 205, .026), (270, 240, .014), (216, 152, .006)], .0200, strip=3, **LOCK)
C.front([(712, 400, .090), (660, 250, .082), (500, 215, .072), (370, 245, .060), (282, 302, .048)], .0185, strip=0, **LOCK)
C.front([(780, 380, .078), (760, 200, .054), (640, 82, .040), (500, 72, .030), (408, 86, .024), (350, 20, .018)], .0185, strip=4, **LOCK)
C.front([(742, 420, .092), (775, 310, .090), (700, 212, .078), (536, 172, .064)], .0165, h=.55, strip=6, **LOCK)
# His left.
C.front([(800, 400, .084), (865, 280, .068), (850, 130, .054), (745, 30, .044)], .0175, strip=1, **LOCK)
C.front([(790, 415, .082), (870, 300, .062), (965, 262, .038), (1022, 262, .020), (1044, 204, .008)], .0185, strip=2, **LOCK)
C.front([(790, 420, .086), (905, 365, .064), (985, 395, .040), (1056, 424, .022), (1098, 372, .012)], .0180, strip=0, **LOCK)
C.front([(930, 620, -.016), (1016, 740, -.046), (1012, 830, -.052), (968, 904, -.052)], .0165, strip=3, **LOCK)
C.front([(945, 700, -.040), (990, 800, -.056), (976, 900, -.064), (918, 984, -.064)], .0160, strip=7, **LOCK)
C.front([(880, 510, .036), (1000, 590, .000), (1072, 680, -.022), (1072, 760, -.032), (1036, 828, -.034)], .0185, strip=1, **LOCK)
C.front([(850, 450, .070), (965, 475, .040), (1062, 560, .012), (1112, 576, .002), (1146, 516, -.006)], .0195, strip=2, **LOCK)
C.front([(800, 425, .088), (895, 395, .078), (970, 430, .056), (1026, 480, .042)], .0145, h=.55, strip=6, **LOCK)
C.front([(840, 440, .082), (930, 490, .062), (1000, 560, .044), (1042, 616, .032)], .0155, h=.55, strip=5, **LOCK)
# The silver lock that falls on the forehead.
C.front([(676, 446, .092), (668, 340, .108), (590, 292, .120), (500, 350, .124), (452, 440, .118), (442, 516, .110)], .0190, h=.6, strip=5, **{**LOCK, "steps": 12})
for s in (1, -1):  # temples, in front of the ears
    C.add([H.unfit(s * a, b, c) for a, b, c in ((0.056, 0.930, .062), (0.0655, 0.908, .044), (0.0675, 0.884, .034), (0.0655, 0.864, .036), (0.0625, 0.849, .044))], .0095, .0055, normals=(s * .8, 0, .6), strip=7, steps=9, root=.7, belly=.35, point=1.9)
C.done()

# ---------------------------------------------------------------- trunk
F.trunk([(0.545, 0.114, 0.106, 0.096), (0.606, 0.112, 0.106, 0.096), (0.675, 0.122, 0.116, 0.102), (0.750, 0.138, 0.128, 0.112), (0.815, 0.138, 0.114, 0.110), (0.865, 0.100, 0.080, 0.088)])
F.cuirass(0.575, 0.858, "Cloth")
F.trunk_plate("breast", 0.700, 0.838, -80, 80, mat="Dark", off=0.008, keel=0.005, trim=None)
wave = lambda a: 0.700 + 0.022 * np.cos(np.radians(np.clip(np.abs(a) / 40, 0, 1) * 180)) * -1 * (np.abs(a) < 40) + (np.abs(a) >= 40) * (0.022 - 0.0) + 0.0
arch = lambda a: np.interp(np.abs(a), [0, 12, 26, 40, 47, 56, 72], [0.722, 0.720, 0.712, 0.692, 0.680, 0.700, 0.722])
F.trunk_band("breast_line", arch, -72, 72, "Gold", 0.0225, 0.0090, 0.0130, 37)
def on(y, a, off=0.0):
    p, n = F.T.on(np.array([float(y)]), np.radians(np.array([float(a)])), off)
    return p[0], n[0]
def trunk_thorn(y0, a0, y1, a1, w=0.0085, bend=0.2, lift=0.004, off=0.014):
    (p, n), (q, _) = on(y0, a0, off), on(y1, a1, off)
    thorn(F, "breast_thorn", "torso", "Gold", p, q, n, w, 0.008, bend, lift)
p, n = on(0.728, 0, 0.016)
star(F, p, n, v3(0, 1, 0), 0.0300, 0.0360, 0.0120, mat="Gold", region="torso", pinch=0.34, name="breast_star")
for s in (1, -1):
    trunk_thorn(0.710, 30 * s, 0.744, 33 * s, bend=0.15 * s)
    trunk_thorn(0.690, 52 * s, 0.722, 66 * s, 0.0075, 0.2 * s)
    # Ribs of the breastplate below the brooch, as on his left side.
    q = np.linspace(0, 1, 9)
    F.trunk_band("rib", lambda a, s=s: 0.812 - 0.00045 * np.abs(a) - 0.000007 * a ** 2, *sorted((16 * s, 76 * s)), "Gold", 0.0125, 0.0070, 0.0140, 11)
    F.trunk_band("rib", lambda a, s=s: 0.786 - 0.00035 * np.abs(a) - 0.0000085 * a ** 2, *sorted((14 * s, 76 * s)), "Gold", 0.0125, 0.0070, 0.0145, 11)
F.trunk_plate("belly", 0.622, 0.694, -58, 58, mat="Dark", off=0.006, keel=0.004)
F.trunk_band("belly_line", lambda a: np.interp(np.abs(a), [0, 17, 21, 45, 58, 110, 180], [0.622, 0.622, 0.626, 0.664, 0.672, 0.668, 0.664]), -178, 182, "Gold", 0.0195, 0.0085, 0.0115, 48, closed=True)
F.trunk_band("belt", 0.634, 0, 360, "Dark", 0.050, 0.0070, 0.006, 26, closed=True)
F.trunk_band("belt_line", lambda a: np.interp(np.abs(a), [0, 30, 60, 180], [0.562, 0.602, 0.612, 0.610]), -178, 182, "Gold", 0.0205, 0.0090, 0.0185, 48, closed=True)
F.trunk_plate("belt_plate", lambda a: 0.564 + 0.0013 * np.abs(a), 0.620, -30, 30, mat="Dark", off=0.0165, nu=9, nv=3)
for s in (1, -1):
    F.trunk_band("belt_prong", lambda a, s=s: np.interp(np.abs(a), [17, 20], [0.622, 0.590]), *sorted((17 * s, 20 * s)), "Gold", 0.0130, 0.0070, 0.0185, 4)

# ---------------------------------------------------------------- cloak: cape, drape over his right shoulder, folds behind
F.cape(mat="Cloak", width=(0.140, 0.205, 0.298), wrap=(64, 88, 104), depth=(0.050, 0.092, 0.165), z=(-0.080, -0.092, -0.100), hem=0.160, top=0.846, folds=5, fold=0.036, wave=-0.022, nu=25, nv=9, trim=("Gold", "lbr", 0.0230, 0.0060))
BR = v3(-0.030, 0.812, 0.132)
guides = [[BR + (0, 0.022, -0.002), (-0.070, 0.858, 0.100), (-0.120, 0.906, 0.050), (-0.135, 0.922, -0.020), (-0.085, 0.900, -0.108)],
          [BR + (0, 0.012, 0.004), (-0.080, 0.838, 0.124), (-0.162, 0.882, 0.090), (-0.206, 0.902, -0.016), (-0.135, 0.872, -0.140)],
          [BR + (0, 0.000, 0.006), (-0.086, 0.808, 0.138), (-0.180, 0.822, 0.110), (-0.264, 0.838, -0.016), (-0.160, 0.816, -0.160)],
          [BR + (0, -0.012, 0.004), (-0.082, 0.776, 0.140), (-0.182, 0.764, 0.116), (-0.292, 0.762, -0.016), (-0.186, 0.752, -0.166)],
          [BR + (0, -0.024, 0.000), (-0.074, 0.746, 0.134), (-0.170, 0.718, 0.108), (-0.296, 0.700, -0.016), (-0.190, 0.694, -0.166)]]
across = np.array([spline(np.array([tuple(q) for q in g], float), np.linspace(0, 1, 15)) for g in guides])
v = np.linspace(0, 1, 19)
G = np.stack([spline(across[:, j], v) for j in range(15)], 1)
MID = (-0.08, 0.77, -0.01)
n = surface_normals(G, MID)
fold = np.sin(v * 2 * np.pi * 3.6 + 0.3)[:, None] * np.interp(np.linspace(0, 1, 15), [0, .15, .5, .8, 1], [.003, .0080, .0115, .0100, .006])[None]
G = G + n * fold[..., None]
tone = 0.78 + 0.22 * np.clip(fold / 0.0110 + 0.45, 0, 1)
P, N = sheet(G, 0.006, crease=75, center=MID)
near = np.linalg.norm(P.reshape(-1, 1, 3) - G.reshape(1, -1, 3), axis=-1).argmin(1)
F.add("drape", "capelet", "Cloak", P, N, None, np.repeat(tone.reshape(-1)[near].reshape(P.shape[:2])[..., None], 3, -1))
G = []
for v in np.linspace(0, 1, 15):  # folds that hang between the shoulders behind, higher on his right
    u = np.linspace(-1, 1, 15)
    ripple = 0.0095 * math.sin(v * 2 * math.pi * 2.6 + 0.6)
    G.append(np.stack([u * (0.130 + 0.026 * v) * np.where(u < 0, 1.30, 1), 0.884 - 0.120 * v - 0.020 * u * (1 - v * .5) - (0.020 + 0.110 * v) * (1 - np.abs(u) ** 1.7), -0.098 + 0.030 * smoothstep(0.75, 1, v) - 0.054 * math.sin(math.pi * min(v * .8 + .12, 1)) - 0.032 * (1 - u ** 2) * (0.4 + v) - ripple], -1))
F.cloth("cowl_back", "capelet", "Cloak", np.array(G), 0.006, 75, (0, 0.74, 0))
stand_collar(F, 0.840, 0.922, (0.102, 0.098), (0.098, 0.092), -0.028, open_=2.5, open_top=11, mat="Dark", trim=("Gold", 0.0170, 0.0070), notch=0.010)
for s in (1, -1):  # straps from the collar to the shoulders
    F.add("collar_strap", "chest", "Gold", *sweep(even(np.array([(0.030 * s, 0.846, 0.106), (0.066 * s, 0.862, 0.084), (0.108 * s, 0.872, 0.036), (0.118 * s, 0.872, -0.010)]), np.linspace(0, 1, 9)), bar(0.0140, 0.0070, 0.3), unit(v3(0.25 * s, 0.8, 0.5)), crease=42))
bn = unit(v3(0, 0.16, 1))
bc = v3(0, 0.812, 0.140)
turned_piece(F, "brooch", "capelet", "Dark", [(0.044, -0.012), (0.044, 0.004), (0.0005, 0.004)], bc, bn, 24)
ring(F, "brooch_rim", "capelet", "Gold", bc + bn * 0.004, bn, 0.0420, 0.0080, 6, 28)
ring(F, "brooch_ring", "capelet", "Gold", bc + bn * 0.006, bn, 0.0225, 0.0032, 5, 20)
by = unit(v3(0, 1, 0) - bn * bn[1])
for i in range(8):
    d = by * math.cos(i * math.pi / 4) + v3(1, 0, 0) * math.sin(i * math.pi / 4)
    thorn(F, "brooch_thorn", "capelet", "Gold", bc + bn * 0.0055 + d * 0.0215, bc + bn * 0.0055 + d * 0.0340, bn, 0.0052, 0.0050, 0.0, 0.0, 3)
F.gem("brooch_gem", "capelet", "Emerald", bc + bn * 0.0075, bn, by, 0.0135, 0.0215, 0.012)

# ---------------------------------------------------------------- arms
def plate_thorn(G, i, v0, tip, w=0.0095, region="pauldron", side="l", bend=0.2, lift=0.010):
    """Thorn on a shoulder plate, from its grid at column i and row v0 towards the grid point `tip` (column, row)."""
    p, q = G[v0, i], at(G, tip[0], tip[1])
    n = surface_normals(G, tuple(G.mean((0, 1)) - v3(0.03, 0.03, 0)))[v0, i]
    thorn(F, "shoulder_thorn", region, "Gold", p + n * 0.004, q + n * 0.004, n, w, 0.0085, bend, lift, side=side)
zig = lambda ph: 0.0 - 0.024 * np.clip(1 - np.abs(ph - 48) / 34, 0, 1) - 0.012 * np.clip(1 - np.abs(ph + 48) / 34, 0, 1)
F.shoulder_plate("lame", 1, [(0.074, 0.000), (0.094, -0.044), (0.106, -0.100)], (-134, 134), region="lame", nv=5, dip=zig, nu=25, mat="Dark", trim=("Gold", "lbr", 0.0220, 0.0085))
G = F.shoulder_plate("pauldron", 1, [(0.001, 0.046), (0.048, 0.040), (0.084, 0.016), (0.102, -0.024)], (-140, 140), closed=True, dip=zig, nu=25, mat="Dark", trim=("Gold", "b", 0.0250, 0.0095))
nu = G.shape[1]
for a, tip in ((26, (36, 0.62)), (78, (70, 0.58)), (-26, (-36, 0.62)), (-78, (-70, 0.58))):
    c = lambda q: (q + 140) / 280
    plate_thorn(G, int(round(c(a) * (nu - 1))), -1, (c(tip[0]), tip[1]), 0.0120, bend=0.25 * np.sign(a), lift=0.010)
top = F.j("uarm_l") + v3(0.004, 0.066, 0.010)
thorn(F, "shoulder_spike", "pauldron", "Gold", top + v3(-0.006, -0.010, 0), top + v3(-0.004, 0.044, 0.004), v3(0, 0.1, 1), 0.0170, 0.0110, -0.30, 0.0, side="l")
thorn(F, "shoulder_spike", "pauldron", "Gold", top + v3(-0.006, -0.010, 0), top + v3(-0.004, 0.044, 0.004), v3(0, 0.1, -1), 0.0170, 0.0110, 0.30, 0.0, side="l")
# The cloak covers most of the other one.
F.shoulder_plate("lame", -1, [(0.062, -0.052), (0.072, -0.078), (0.082, -0.114)], (-138, 138), region="lame", nv=4, dip=lambda ph: zig(ph) * 0.7, nu=25, mat="Dark", trim=("Gold", "lbr", 0.0165, 0.0070))
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cloth", r=(0.060 if s > 0 else 0.052, 0.059, 0.052, 0.042), tris=280, to=0.60)
    V = F.vambrace(s, r=(0.070, 0.060, 0.050, 0.051), start=0.06, end=0.80, crest=0.030, notch=0.0, mat="Dark", trims=(("Gold", 0.0230, 0.0080), ("Gold", 0.0215, 0.0085)), rows=6)
    el, wr, fa, out, side = F.forearm_frame(s)
    W = np.concatenate([V, V[:, :1]], 1)
    def spot(a, k):
        p = at(W, (a % 360) / 360, k)
        return p, unit(p - el - fa * ((p - el) @ fa))
    a, n0 = spot(0, 0.10)
    thorn(F, "elbow_thorn", "farm", "Gold", a, a - fa * 0.052 + n0 * 0.006, n0, 0.0150, 0.0120, 0.0, 0.010, side=t)
    for q in (1, -1):
        pts = [spot(b * q, k) for b, k in ((100, 0.14), (76, 0.30), (62, 0.55), (60, 0.95))]
        ridge(F, "arm_line", "farm", "Gold", [p + n * 0.001 for p, n in pts], [n for _, n in pts], 0.0068, 0.0058, side=t)
        (p, n), (e, _) = spot(68 * q, 0.42), spot(38 * q, 0.16)
        thorn(F, "arm_thorn", "farm", "Gold", p, e, n, 0.0070, 0.0060, 0.25 * q, 0.002, side=t)
    F.fist(s, "Skin", 1.10, uv=0.004)

# ---------------------------------------------------------------- hips and legs
F.trousers("Cloth", hip_r=(0.120, 0.062, 0.100), r=(0.060, 0.068, 0.064, 0.048), tris=700)
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: np.interp(u, [0, 0.14, 0.45, 1], [0.418, 0.396, 0.432, 0.424]), 20, 150, r=(0.126, 0.112), off=0.017, back=True, flare=0.46, nu=15, mat="Dark", trim=("Gold", "lb", 0.0195, 0.0080))
    T_ = F.tasset("tasset", s, 0.594, lambda u: np.interp(u, [0, 0.25, 0.55, 1], [0.580, 0.532, 0.508, 0.500]), 20, 150, r=(0.122, 0.106), off=0.020, back=True, nu=15, mat="Dark", trim=("Gold", "b", 0.0190, 0.0080))
    nn = surface_normals(T_, (0, 0.53, 0))
    p, n = T_[-1, 5], nn[-1, 5]
    thorn(F, "tasset_thorn", "tasset", "Gold", p + n * 0.004, p + n * 0.004 + v3(-0.004 * s, 0.036, -0.006), n, 0.0095, 0.0080, 0.2 * s, 0.002, side=TAG[s])
    F.greave(s, r=(0.073, 0.070, 0.064, 0.058, 0.062), dip=0.0, top=-0.012, mat="Dark", trims=(("Gold", 0.0340, 0.0090), ("Gold", 0.0300, 0.0110)))
    F.boot(s, (1.38, 1.05, 1.08), toe=None)
    kn, an = F.j("shin_" + TAG[s]), F.j("foot_" + TAG[s])
    f = unit(v3(0.10 * s, 0.03, 1))
    star(F, kn + f * 0.0830 + v3(0, -0.014, 0), f, v3(0, 1, 0), 0.0430, 0.0560, 0.0190, mat="Gold", region="shin", pinch=0.52, name="knee_star", side=TAG[s])
    for q in (1, -1):
        pts = []
        for a, y, r in ((74, 0.052, 0.0700), (46, 0.066, 0.0690), (28, 0.100, 0.0650), (22, 0.150, 0.0610)):
            c = kn + (an - kn) * (y / (kn[1] - an[1]))
            d = v3(math.sin(D(a) * q), 0, math.cos(D(a)))
            pts.append((c + d * (r + 0.0045), d))
        ridge(F, "shin_line", "shin", "Gold", [p for p, _ in pts], [d for _, d in pts], 0.0072, 0.0064, side=TAG[s])
F.tabard(0.588, 0.288, half=(0.050, 0.058), z=([0.60, 0.555, 0.50, 0.40, 0.26], [0.112, 0.122, 0.150, 0.162, 0.166]), mat="Dark", trim=("Gold", 0.0170, 0.0060), gem=None)
F.gem("tabard_gem", "dyn:tabard0", "Emerald", (0, 0.378, 0.164), (0, 0.05, 1), (0, 1, 0), 0.0190, 0.0400, 0.014, setting="Gold", setting_w=0.0070)

# ---------------------------------------------------------------- lance
pole(F, -0.420, 0.450, 0.0165, "Wood", (-0.319,), "Gold", w=0.022)
F.lathe("socket", "Gold", [(0.0165, 0.436), (0.0270, 0.438), (0.0270, 0.452), (0.0205, 0.456), (0.0205, 0.466), (0.0245, 0.468), (0.0245, 0.480), (0.0150, 0.486), (0.0150, 0.500)], 14)
outer = [(0.760, 0.0), (0.690, 0.0170), (0.625, 0.0320), (0.572, 0.0460), (0.532, 0.0660), (0.538, 0.0420), (0.528, 0.0270), (0.508, 0.0180), (0.482, 0.0170)]
inner = [(0.716, 0.0), (0.676, 0.0060), (0.625, 0.0140), (0.584, 0.0200), (0.566, 0.0215), (0.553, 0.0180), (0.530, 0.0080), (0.508, 0.0040), (0.482, 0.0040)]
rows = [(y, 0.0) for y in (0.716, 0.676, 0.625, 0.584, 0.566, 0.553, 0.530, 0.508, 0.482)]
outline_blade(F, "lance_head", outer, inner, rows, ("Gold", "Dark"), (0.0135, 0.0125))
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
for q in (1, -1):
    F.gem("lance_gem", "weapon", "Emerald", F.wp((0.0120 * q, 0.602, 0)), wx * q, wy, 0.0125, 0.0440, 0.0100)
F.lathe("butt", "Gold", [(0.0005, -0.506), (0.0200, -0.480), (0.0270, -0.462), (0.0270, -0.448), (0.0220, -0.444), (0.0190, -0.430), (0.0235, -0.426), (0.0235, -0.414), (0.0160, -0.412)], 14)

# ---------------------------------------------------------------- shield
R, FACE, BULGE = 0.172, 0.080, 0.030
F.round_shield(R, FACE, BULGE, "Dark", ("Gold", 0.0230, 0.0095), boss=None, back="Leather")
S = F.bones["shield"][1]
flat = lambda x, y, up=0.0: F.sp((x, y, FACE + BULGE * (1 - (x * x + y * y) / R ** 2) + up))
polar = lambda r, a, up=0.0: flat(r * math.sin(D(a)), r * math.cos(D(a)), up)
for a in (0, 90, 180, 270):
    c = polar(R * 0.985, a, 0.006)
    d = S[:, 1] * math.cos(D(a)) + S[:, 0] * math.sin(D(a))
    star(F, c, S[:, 2], d, 0.0230, 0.0320, 0.0090, mat="Gold", region="shield", pinch=0.40, name="shield_spike")
ring(F, "shield_ring", "shield", "Gold", flat(0, 0, 0.002), S[:, 2], 0.0400, 0.0055, 6, 26)
for i in range(8):
    thorn(F, "shield_thorn", "shield", "Gold", polar(0.040, i * 45, 0.002), polar(0.061, i * 45, 0.001), S[:, 2], 0.0075, 0.0065, 0.0, 0.0, 3)
F.gem("shield_gem", "shield", "Emerald", flat(0, 0, 0.003), S[:, 2], S[:, 1], 0.0240, 0.0370, 0.0180)
def vine(points, w, thorns=()):
    """Curved branch on the shield: (radius, degrees) from its root to its tip; thorns: (share, radius, degrees, half width)."""
    ridge(F, "shield_vine", "shield", "Gold", [polar(r, a, 0.001) for r, a in points], S[:, 2], [w * .5, w, w * .9, w * .6, 0.0003], [0.005, 0.0085, 0.0080, 0.0060, 0.0005], 9)
    for t, r, a, q in thorns:
        i = np.interp(t, np.linspace(0, 1, len(points)), np.arange(len(points)))
        k = int(min(i, len(points) - 2))
        a0, b0 = np.array(points[k], float), np.array(points[k + 1], float)
        m = a0 + (b0 - a0) * (i - k)
        thorn(F, "shield_vine", "shield", "Gold", polar(m[0], m[1], 0.002), polar(r, a, 0.001), S[:, 2], q, 0.0075, 0.15, 0.0)
vine([(0.100, 246), (0.108, 275), (0.112, 305), (0.112, 335), (0.118, 365), (0.142, 393)], 0.0150, [(0.36, 0.148, 284, 0.0120), (0.62, 0.152, 338, 0.0120), (0.22, 0.090, 290, 0.0085)])
vine([(0.076, 82), (0.104, 88), (0.124, 98), (0.128, 114), (0.124, 130)], 0.0145, [(0.35, 0.150, 66, 0.0125), (0.45, 0.100, 110, 0.0095)])
vine([(0.062, 168), (0.096, 172), (0.112, 156), (0.114, 142), (0.112, 122)], 0.0145, [(0.55, 0.080, 142, 0.0110), (0.70, 0.144, 134, 0.0100)])
vine([(0.052, 205), (0.082, 217), (0.106, 226), (0.132, 238), (0.150, 251)], 0.0145, [(0.45, 0.132, 211, 0.0120), (0.60, 0.088, 246, 0.0100)])
F.save()
