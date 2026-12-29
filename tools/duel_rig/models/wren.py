"""Wren, the wind mage: short teal hair blown to one side, golden laurel circlet with a diamond, teal cowl over a two-layered ivory mantle, the gale tome."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_finery import circlet, small_leaf
from parts_hair import Mane
from parts_magic import open_hand, star8
from parts_puffs import between, hook, line_cape, traced
from parts_robe import leave_away
from parts_staff import tome
from parts_woman import lady

SCALE = 0.80
SKELETON = {
    "hip": (0.066, 0.555, 0.000), "knee": (0.088, 0.330, 0.008), "ankle": (0.118, 0.106, -0.012),
    "shoulder": (0.108, 0.800, -0.012), "elbow": (0.158, 0.672, -0.022), "hand": (0.230, 0.520, 0.020),
    "neck": (0, 0.900, -0.026), "waist": 0.655,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.095, "base": 0.045},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.020},
    "cape": [(0.096, 0.800, -0.088), (0.146, 0.580, -0.136), (0.248, 0.225, -0.172)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.645, 0.092), (0, 0.51, 0.128), (0, 0.390, 0.136)])},
}
F = Fighter("wren", SKELETON, {
    "Skin": painted("wren_face.png", 0.60, 0.17, faces=4), "Hair": painted("wren_hair.png", 0.55, 0.08),
    "Ivory": matte("#d8cbc5", 0.74), "Cowl": matte("#0d565c", 0.74), "Tabard": matte("#0f767c", 0.66), "Glove": matte("#0f474f", 0.62), "Boot": matte("#136a71", 0.42), "Belt": matte("#0b3a42", 0.58),
    "Gold": GOLD, "Gem": metal("#1fd0cc", 0.12, 0.1, glow=0.28), "Paper": matte("#f0d9b8", 0.80), "Light": matte("#8ff5ea", 0.30, glow=1.0),
})

# ---------------------------------------------------------------- head
def head(F):
    """Face, neck, hair and headgear, all in the head's own space (parts_head.py). Nothing below uses anything from here."""
    # Outline of the drawn face: height, half width.
    FACE = ((0.7755, 0.0080), (0.7840, 0.0150), (0.7924, 0.0270), (0.8008, 0.0395), (0.8092, 0.0500), (0.8176, 0.0580), (0.8260, 0.0635), (0.8344, 0.0675), (0.8512, 0.0715), (0.8680, 0.0735), (0.8850, 0.0738), (0.9020, 0.0725), (0.9200, 0.0690), (0.9500, 0.0600))
    S = 0.103 / 122.5
    X, Y = lambda u: (u - 210.5) * S, lambda v: 0.879 - (v - 457) * S
    px = lambda *q: [(X(u), Y(v)) for u, v in q]
    H = F.head(scale=SCALE, **lady(FACE, neck=(0.0400, 0.0350)))
    drawn_face(H, "wren_face.png", "faces_wren.png", marks=(210.5, 457, 579.5), outline=FACE, gain=0.95, warm=1.10, rose=0.22, hide=[
        px((40, 280), (380, 280), (380, 384), (278, 384), (244, 381), (212, 415), (178, 381), (168, 392), (40, 392)),
        px((40, 380), (176, 380), (152, 401), (136, 418), (124, 440), (119, 447), (119, 474), (128, 490), (141, 501), (40, 510)),
        px((380, 380), (274, 380), (290, 390), (301, 411), (304, 441), (304, 470), (298, 486), (284, 501), (380, 510))])
    BAND = [(0, 0.9530), (30, 0.9500), (60, 0.9360), (90, 0.9190), (120, 0.9030), (180, 0.8930)]
    above = lambda c: c[:, 1] > np.interp(np.degrees(np.abs(np.arctan2(c[:, 0], c[:, 2] + 0.020))), *np.array(BAND).T) - 0.001
    H.build(2300, hide=lambda c: above(c) | (c[:, 1] > 0.962 - 0.30 * np.maximum(0.05 - c[:, 2], 0)) | ((c[:, 2] < -0.050) & (c[:, 1] > 0.82)))
    W1, W2 = ("#0a5a62", "#1aa2a8", "#8eeef0", "#3cc9cc"), ("#085058", "#15939a", "#74e2e4", "#2fb9bd")
    ribbons(F.picture("wren_hair.png"), [W1, W2, W1, W2, W1, W2, W1[:3] + ("#c4fbfa",), W2[:3] + ("#b4f6f5",)], shine=0.58, dark=0.42)
    PLAIN, TIPS = (0, 1, 2, 3, 4, 5), (6, 7)

    H.hair_cap(tint=0.85, uv=(0.06, 0.24), cut=(0.957, 0.062, 0.78, 0.66), radii=(0.099, 0.107, 0.109), center=(0, 0.918, -0.022))
    M = Mane(H, seed=5)
    # The back: rounded layers from the whorl on the crown, the nape cropped to a point.
    for tier, (y0, w) in enumerate(((0.800, .024), (0.846, .029), (0.892, .030))):
        for a in np.arange(96, 265, 24) + 8 * tier:
            d = abs(a - 180) / 84
            M.swoop((a - 14, 26 + 24 * tier, .004), (a + 10, y0 + 0.030 * min(d, 1.1) ** 2 * (tier == 0) + 0.006 * math.sin(a * 5), (0.068, 0.108, 0.124)[tier]), 0.006 + 0.004 * tier, bow=0.008, w=w, h=w * 0.62, strip=PLAIN, steps=8, sides=5, point=2.0)
    for a, y in ((104, .838), (256, .838), (118, .816), (242, .816)):
        M.swoop((a, 10, .003), (a + 2, y, .078), 0.004, w=0.018, h=0.011, strip=PLAIN, steps=7, sides=5, point=1.8)
    # Over the top from the parting to the back.
    for a, e, a1, y1, w in ((40, 66, 118, .915, .027), (30, 78, 150, .925, .029), (-20, 80, 190, .930, .029), (-28, 74, 214, .930, .027)):
        M.swoop((a, e, .006), (a1, y1, .122), 0.012, bow=0.010, w=w, h=w * 0.6, strip=PLAIN, steps=9, sides=5, point=1.8)
    # The temples: from below the circlet to the ear.
    for s in (1, -1):
        for way, w in ((((40, 17), (56, 7), (71, -4), (82, -17)), .019), (((58, 13), (74, 3), (90, -8), (101, -22)), .021), (((44, 27), (64, 20), (86, 12), (106, 2)), .024), (((30, 31), (52, 33), (78, 28), (102, 20)), .024), (((80, 10), (98, 0), (114, -12), (128, -26)), .024)):
            M.raw([H.point(a * s, e, .004 + .003 * i) for i, (a, e) in enumerate(way)], w, w * 0.40, steps=7, sides=5, root=0.6, belly=0.5, point=2.4, strip=PLAIN)
    R3 = np.array([0.100 * H.shape["width"], 0.104, 0.110])


    def trace(pts, h=0.020, far=0.010, back=0.0, most=1.0):
        """Points of the drawn head (column, row, or with a depth of their own): h above the skull, outside of it at the depth `far`."""
        out, n = [], len(pts)
        for i, q in enumerate(pts):
            x, y = X(q[0]), Y(q[1])
            r = R3 + h * min(1, 0.25 + i)
            up = (y - 0.915) / r[1] * (1 if y > 0.915 else 0.35)
            z = -0.018 + r[2] * math.sqrt(max(0.0, 1 - (x / r[0]) ** 2 - up ** 2))
            out.append((x, y, None, q[2] if len(q) > 2 else min(most, max(z, far - back * i / (n - 1)))))
        return out


    K = dict(sides=5, root=0.55, belly=0.42, point=1.6)
    # Every lock of the front view by its two drawn outlines, blown over to the right with broad bellies and curled tips.
    FINE = (((-0.62, 0.30), 0.64),)
    for tip, steps, over, k, one, two in (
            (0, 13, (), dict(h=.034, far=-.022), ((296, 330), (316, 304), (323, 276), (315, 250), (295, 232), (270, 221), (245, 219), (222, 226), (204, 237)), ((262, 330), (284, 306), (287, 285), (280, 267), (266, 252), (250, 243), (232, 236), (216, 234), (204, 237))),
            (1, 18, FINE, dict(h=.044, far=.000), ((288, 338), (287, 300), (268, 266), (240, 248), (205, 244), (180, 239), (164, 226), (160, 210), (168, 197), (182, 191), (199, 190)), ((258, 338), (258, 305), (240, 280), (205, 269), (170, 271), (146, 268), (134, 252), (130, 233), (136, 210), (155, 193), (177, 186), (199, 190))),
            (1, 18, FINE, dict(h=.038, far=.008), ((264, 342), (260, 300), (240, 275), (205, 266), (170, 268), (140, 274), (115, 275), (97, 266), (87, 250), (86, 238), (93, 225)), ((232, 348), (234, 318), (216, 299), (180, 296), (145, 302), (118, 311), (98, 313), (80, 298), (69, 278), (68, 260), (76, 241), (93, 225))),
            (1, 18, FINE, dict(h=.024, far=.016), ((240, 350), (232, 312), (210, 297), (180, 293), (150, 299), (120, 311), (90, 321), (68, 320), (50, 312), (41, 300), (42, 284)), ((208, 356), (202, 336), (180, 330), (150, 339), (125, 352), (95, 360), (72, 358), (48, 346), (33, 328), (28, 310), (32, 295), (42, 284))),
            (1, 16, FINE, dict(h=.013, far=.020), ((214, 348), (190, 330), (160, 336), (125, 350), (90, 358), (68, 362), (54, 372), (38, 378), (20, 374), (11, 366), (9, 355)), ((200, 376), (165, 378), (130, 390), (92, 406), (60, 412), (38, 408), (18, 393), (8, 376), (6, 364), (9, 355))),
            (1, 15, FINE, dict(h=.009, far=.026), ((186, 370), (145, 384), (112, 402), (85, 421), (60, 432), (40, 434), (25, 428), (16, 416)), ((176, 392), (140, 424), (115, 447), (90, 456), (62, 458), (40, 452), (22, 436), (16, 416))),
            (1, 9, (), dict(h=.014, far=.000), ((66, 452), (57, 470), (56, 485), (62, 496), (74, 503)), ((92, 456), (76, 470), (69, 484), (69, 494), (74, 503))),
            (0, 9, (), dict(h=.010, far=-.024, most=-.016), ((90, 462), (84, 480), (88, 497), (100, 509), (118, 514)), ((112, 462), (103, 480), (104, 495), (110, 505), (118, 514))),
            (0, 11, (), dict(h=.010, far=.030), ((118, 424), (104, 452), (108, 474), (120, 491), (138, 499)), ((140, 420), (124, 444), (122, 464), (127, 483), (138, 499))),
            (0, 12, (((-.6, .3), .8),), dict(h=.010, far=.036), ((186, 372), (150, 390), (118, 418), (98, 446), (91, 477)), ((206, 376), (180, 390), (150, 410), (124, 436), (104, 458), (91, 477))),
            # To the other side.
            (1, 9, (), dict(h=.030, far=-.030), ((296, 322), (316, 292), (335, 287), (350, 300), (358, 331)), ((300, 334), (322, 317), (339, 314), (351, 319), (358, 331))),
            (1, 11, (), dict(h=.028, far=-.018), ((296, 322), (330, 316), (355, 335), (371, 360), (376, 389)), ((306, 346), (335, 344), (356, 354), (369, 370), (376, 389))),
            (0, 12, (((-.6, .3), .85),), dict(h=.020, far=-.012), ((322, 338), (350, 362), (366, 392), (365, 420), (350, 446)), ((306, 352), (332, 376), (344, 402), (349, 426), (350, 446))),
            (0, 12, (((-.5, .4), .85),), dict(h=.016, far=.018), ((254, 348), (282, 322), (310, 319), (332, 336), (341, 364), (338, 402)), ((250, 372), (278, 366), (300, 374), (316, 388), (328, 398), (338, 402))),
            (0, 11, (), dict(h=.012, far=.004), ((322, 382), (340, 416), (350, 444), (347, 465), (334, 484)), ((304, 386), (322, 424), (331, 450), (333, 468), (334, 484))),
            (0, 12, (((-.6, .2), .8),), dict(h=.012, far=.040), ((282, 368), (305, 388), (320, 414), (326, 440), (320, 465), (308, 485), (287, 499)), ((266, 374), (290, 400), (300, 425), (303, 450), (299, 475), (287, 499)))):
        between(M, traced(M, trace(one, **k)), traced(M, trace(two, **k)), h=0.55, tall=0.0135, over=over, strip=TIPS if tip else PLAIN, steps=steps)
    for w, steps, k, way in (
            (.0065, 8, dict(h=.004, far=-.052), ((116, 505, -.052), (128, 525, -.052), (136, 541, -.048))), (.0065, 8, dict(h=.004, far=-.052), ((305, 505, -.052), (294, 525, -.052), (288, 541, -.048))),
            (.0060, 8, dict(h=.004, far=-.062), ((142, 520, -.066), (150, 540, -.062), (158, 555, -.056))), (.0060, 8, dict(h=.004, far=-.062), ((280, 520, -.066), (274, 540, -.062), (269, 555, -.056)))):
        n = unit(v3(-0.12 if way[-1][0] < 210 else 0.12, 0.40, 1))
        hook(M, traced(M, trace(way, **k)), w, w * 0.62, strip=int(M.rng.choice(PLAIN)), steps=steps, normals=n, **K)
    # The sides and the back of the profile: (column, row) of the side view.
    for s in (1, -1):
        for w, tip, far, way in ((.0190, 0, .085, ((385, 220), (450, 190), (530, 205), (585, 238), (619, 229))), (.0120, 0, .050, ((400, 175), (470, 160), (520, 135), (553, 150), (573, 190))),
                                 (.0200, 0, .088, ((395, 235), (470, 240), (535, 268), (578, 292), (586, 328))), (.0190, 0, .084, ((440, 262), (500, 298), (542, 336), (552, 372), (532, 382))),
                                 (.0170, 0, .074, ((455, 290), (494, 336), (506, 382), (488, 422)))):
            if s < 0 and way[0][0] < 440:  # there the locks of the front are blown over it
                continue
            p = []
            for i, (c, r) in enumerate(way):
                y, z = 0.879 - (r - 318) * 0.000763, 0.065 - (c - 312) * 0.000763
                q = 1 - ((y - 0.915) / 0.116 * (1 if y > 0.915 else 0.35)) ** 2 - ((z + 0.018) / 0.122) ** 2
                p.append(v3(s * max((R3[0] + 0.010) * math.sqrt(max(q, 0)), far * (0.92 - 0.10 * i)), y, z))
            hook(M, p, w, w * 0.6, strip=int(M.rng.choice(TIPS if tip else PLAIN)), steps=10, normals=unit(v3(s, 0.55, -0.15)), **K)

    band = circlet(H, BAND, "Gold", w=0.0120, h=0.0075, count=44, over=M, off=0.0085, limit=lambda a: float(np.interp(abs(a), [24, 60, 100, 140, 180], [0.113, 0.128, 0.134, 0.140, 0.140])))
    M.done()
    place = lambda p: H.place(np.asarray(p, float))
    p, n = band(0)
    F.gem("circlet_gem", "head", "Gem", place(v3(0, Y(364), p[2] + 0.0105)), unit(v3(0, 0.10, 1)), v3(0, 1, 0), 0.0185 * SCALE, 0.0315 * SCALE, 0.0085, "Gold", 0.0078)
    for s in (1, -1):
        for a, ln, lift in ((17, .042, 1.05), (39, .036, .55), (150, .034, 1.0), (128, .034, .65)):
            p, n = band(a * s)
            t = unit(band((a + 4) * s)[0] - band((a - 4) * s)[0]) * (1 if a < 90 else -1)
            way = unit(t + v3(0, lift, 0))
            for f in (1, -1):
                small_leaf(F, place(p + n * 0.004), way, unit(n + v3(0, 0.15, 0)) * f, ln * SCALE, 0.0105 * SCALE, 0.0045, region="head", name="laurel")


head(F)

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.092, 0.076, 0.076), (0.560, 0.089, 0.075, 0.074), (0.655, 0.068, 0.062, 0.060), (0.710, 0.075, 0.069, 0.066), (0.765, 0.084, 0.075, 0.072), (0.815, 0.076, 0.056, 0.064), (0.860, 0.048, 0.042, 0.044)])
F.cuirass(0.600, 0.858, "Ivory", rows=8, count=24)
F.trunk_plate("front_panel", 0.655, 0.835, -29, 29, "Tabard", off=0.0035, thick=0.003, nu=9, nv=7)
for s in (1, -1):
    p, n = F.T.on(np.linspace(0.838, 0.655, 9), np.radians(np.full(9, 30.0)) * s, 0.0040)
    F.add("panel_edge", "torso", "Gold", *sweep(p, bar(0.0110, 0.0056, 0.3), n, crease=42))
F.belt(0.656, mat="Belt", w=0.050, buckle=None)
c = F.T.on(np.array([0.655]), np.array([0.0]), 0.0205)[0][0]
F.disc("belt_disc", "torso", "Gold", c + v3(0, 0, 0.002), v3(0, 0, 1), 0.0285, 0.0085, ring="Gold")
F.add("belt_gem", "torso", "Gem", *dome(c + v3(0, 0, 0.0090), v3(0, 0, 1), 0.0190, 0.0100, 14, 3))
F.skirt("skirt", 0.642, 0.468, (0.071, 0.065), (0.128, 0.106), "Ivory", folds=6, fold=0.004, region="robe", nu=31, nv=6, a0=9, a1=351, trim=("Gold", "b", 0.0130, 0.0050), side_drop=-0.026)
for s in (1, -1):  # flaps over it
    F.skirt("flap", 0.644, 0.555, (0.076, 0.070), (0.116, 0.098), "Ivory", folds=2, fold=0.0, region="robe", nu=9, nv=4, a0=22 if s > 0 else -112, a1=112 if s > 0 else -22, trim=("Ivory", "blr", 0.0100, 0.0034), side_drop=-0.010, thick=0.005)
F.tabard(0.640, 0.386, half=(0.0360, 0.0560), z=([0.64, 0.51, 0.37], [0.093, 0.128, 0.139]), point=0.046, mat="Tabard", trim=("Gold", 0.0130, 0.0050))

# Two layers of the mantle, open in a V below the clasp.
def layer(name, a0, a1, top, hem, count, rows, trim, seed, drop=0.55):
    """hem: [(degrees from the front, half width, depth, height)]."""
    A = np.concatenate([np.linspace(a0, a1, count)])
    q = np.array(hem, float)
    G = []
    for v in np.linspace(0, 1, rows):
        rx, rz, y = (np.interp(np.abs(A), q[:, 0], q[:, i]) for i in (1, 2, 3))
        f, g = v ** drop, v ** 1.5
        wave = 0.0045 * v * np.sin(np.radians(A) * 11 + seed) * np.clip(np.abs(np.sin(np.radians(A))), 0.2, 1)
        r = lambda o, e: o + (e - o) * f + wave
        G.append(np.stack([r(top[0], rx) * np.sin(np.radians(A)), top[2] + (y - top[2]) * g, r(top[1], rz) * np.cos(np.radians(A)) + top[3]], -1))
    G = np.array(G)
    F.cloth(name, "capelet", "Ivory", G, 0.005, 70, (0, 0.72, -0.02), ("Gold", trim, 0.0130, 0.0052))
    return G


for s in (1, -1):
    a0, a1 = (14, 138) if s > 0 else (-138, -14)
    layer("mantle_low", a0, a1, (0.082, 0.076, 0.836, -0.020), [(14, 0.112, 0.103, 0.778), (40, 0.150, 0.114, 0.742), (70, 0.186, 0.118, 0.708), (95, 0.194, 0.114, 0.696), (138, 0.166, 0.114, 0.690)], 15, 6, "b" + ("l" if s > 0 else "r"), 1.0 * s)
A_ = np.linspace(7, 353, 37)
G = []
hem = np.array([(7, 0.112, 0.108, 0.806), (40, 0.146, 0.116, 0.786), (72, 0.168, 0.118, 0.770), (100, 0.172, 0.116, 0.764), (140, 0.150, 0.118, 0.722), (180, 0.140, 0.122, 0.694)])
near = 180 - np.abs(A_ - 180)
TOP = np.interp(near, [7, 60, 180], [0.822, 0.846, 0.846])
for v in np.linspace(0, 1, 6):
    rx, rz, y = (np.interp(near, hem[:, 0], hem[:, i]) for i in (1, 2, 3))
    wave = 0.0045 * v * np.sin(np.radians(A_) * 9) * np.clip(np.abs(np.sin(np.radians(A_))), 0.25, 1)
    r = lambda o, e: o + (e - o) * v ** 0.55 + wave
    G.append(np.stack([r(0.080, rx) * np.sin(np.radians(A_)), TOP + (y - TOP) * v ** 1.5, r(0.074, rz) * np.cos(np.radians(A_)) - 0.020], -1))
F.cloth("mantle_top", "capelet", "Ivory", np.array(G), 0.005, 70, (0, 0.72, -0.02), ("Gold", "b", 0.0135, 0.0054))

# The cowl: two soft rolls, the lower one hangs down behind as a hood.
th = np.linspace(0, 2 * np.pi, 31)[:-1]
f, b = np.clip(np.cos(th), 0, 1) ** 1.6, np.clip(-np.cos(th), 0, 1) ** 2.0
mix = lambda q: q[0] * f + q[1] * (1 - f - b) + q[2] * b
G = []
# (half width, depth in front, depth behind, height in front, at the sides, behind); behind it falls in three soft folds to a point.
# (half width, depth in front, depth behind, height in front, at the sides, behind, light); behind it falls in three soft folds to a point.
LIGHT = []
for rx, zf, zb, *y, light in ((.028, .034, .026, .806, .806, .806, .55), (.052, .058, .050, .812, .812, .812, .55), (.050, .058, .052, .848, .866, .874, .62), (.060, .070, .062, .867, .893, .896, .86), (.071, .082, .073, .872, .899, .900, 1.12), (.085, .095, .087, .862, .888, .886, 1.04),
                              (.085, .095, .082, .847, .870, .862, .62), (.105, .105, .100, .841, .870, .852, 1.04), (.121, .110, .113, .828, .855, .832, 1.12), (.121, .109, .103, .820, .846, .812, .64), (.127, .110, .122, .812, .838, .792, 1.10), (.121, .107, .114, .807, .831, .772, .68),
                              (.116, .105, .124, .803, .826, .750, 1.0), (.098, .092, .108, .808, .830, .758, .55)):
    LIGHT.append(np.full((len(th), 3), light))
    G.append(np.stack([rx * np.sin(th), mix(y) + 0.0025 * np.sin(4 * th + rx * 60) * (1 - f), np.where(np.cos(th) > 0, zf, zb) * np.cos(th) - 0.022], -1))
# One winding for the whole cloth: the rows inside the neck look at the neck, those outside away from it.
P, last = grid_tris(np.array(G), wrap_u=True), grid_tris(np.array(G[-4:-2]), wrap_u=True)
turned = (np.cross(last[:, 1] - last[:, 0], last[:, 2] - last[:, 0]) * (last.mean(1) - v3(0, 0.83, -0.022))).sum() < 0
if turned:
    P = P[:, ::-1]
F.add("cowl", "capelet", "Cowl", P, corner_normals(P, 80), None, grid_tris(np.array(LIGHT), wrap_u=True)[:, ::-1 if turned else 1])
q = np.linspace(D(75), D(285), 15)
F.add("cowl_edge", "capelet", "Gold", *sweep(np.stack([0.0605 * np.sin(q), 0.8930 + 0.003 * np.clip(-np.cos(q), 0, 1), 0.0630 * np.cos(q) - 0.022], -1), half_round(0.0070, 0.0040, 4), v3(0, 1, 0)))
c, n = v3(0, 0.804, 0.0890), unit(v3(0, 0.30, 1))
F.disc("clasp", "capelet", "Gold", c, n, 0.0265, 0.0095, ring="Gold")
F.add("clasp_gem", "capelet", "Gem", *dome(c + n * 0.0085, n, 0.0180, 0.0105, 14, 3))
G = F.cape("Ivory", width=(0.098, 0.148, 0.246), wrap=(60, 72, 84), depth=(0.050, 0.082, 0.130), z=(-0.062, -0.076, -0.090), hem=0.226, top=0.800, folds=6, fold=0.030, wave=-0.010, trim=("Gold", "lbr", 0.0165, 0.0052), nu=27, shade=0.32)
line_cape(F, G, "Belt")
for name in sorted({p["name"] for p in F.M.parts if p["region"].startswith("cape") and p["region"] != "capelet"}):  # what lies under the mantle would only come through it
    leave_away(F, name, lambda c: c[:, 1] > 0.748)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Ivory", r=(0.033, 0.036, 0.039, 0.035), wrinkles=0.0034, tris=420, to=0.86)
    F.vambrace(s, r=(0.0480, 0.0465, 0.0450, 0.0445), start=0.24, end=0.82, crest=0.002, notch=0.002, trims=(("Gold", 0.0150, 0.0062), ("Gold", 0.0150, 0.0062)), mat="Ivory", count=18, rows=4)
leave_away(F, "sleeve", lambda c: c[:, 1] > 0.752)
open_hand(F, -1, "Glove", 0.95, tris=900)
F.fist(1, "Glove", 0.92, tris=800, tint=(0.70, 0.72, 0.74))

# ---------------------------------------------------------------- legs
F.trousers("Ivory", hip_r=(0.088, 0.056, 0.072), r=(0.050, 0.047, 0.046, 0.032), folds=0.0042, to=0.32, tris=700)
for s in (1, -1):
    t = TAG[s]
    F.greave(s, top=0.012, bottom=0.020, r=(0.0510, 0.0500, 0.0480, 0.0440, 0.0430), dip=0.048, wide=70, trims=(("Gold", 0.0130, 0.0060), None), keel=0.002, mat="Ivory", count=22, rows=6)
    an, kn = F.j("foot_" + t), F.j("shin_" + t)
    ph = np.linspace(-np.pi, np.pi, 21)[:-1]
    out = np.stack([np.sin(ph), 0 * ph, np.cos(ph)], -1)
    for y, r, w, h in ((0.262 - 0.032 * np.clip(1 - np.abs(ph) / 1.0, 0, 1), 0.0500, 0.0085, 0.0050), (0.132 + 0.008 * np.cos(ph), 0.0490, 0.0230, 0.0105)):
        c = an + (kn - an) * ((y - an[1]) / (kn[1] - an[1]))[:, None]
        F.add("shin_band", "shin", "Gold", *sweep(np.stack([c[:, 0], y, c[:, 2]], -1) + out * [r, 0, r * 1.02], bar(w, h, 0.32, 0.8), out, closed=True, crease=45), side=t)
    F.boot(s, (0.98, 1.02, 0.94), toe="Boot", tris=420, sole="Belt")

# ---------------------------------------------------------------- the light over the right hand, the gale tome in the left
W = F.bones["weapon"][1]
for q, r, d in ((W[:, 0], .050, .0150), (W[:, 2], .044, .0130)):
    star8(F, F.wp((0, 0.095, 0.030)), q, W[:, 1], r, 0.72, d, 0.30, "Light", "weapon", "light", both=True)
B = F.bones["shield"][1]
c, x, y, n = F.sp((-0.062, 0.012, 0.004)), B[:, 0], B[:, 1], B[:, 2]
w, h, d = 0.158, 0.204, 0.036
tome(F, "tome", "shield", (c, x, y, n), (w, h, d), "Glove", "Paper", "Gold", gem=None)
L = np.array([(-0.06, 1.05), (1.0, 1.05), (1.0, 0.62), (0.80, 0.60), (0.62, 0.40), (0.42, 0.36), (0.40, -0.02), (-0.06, -0.02)]) * 0.046
at_ = lambda u, v, e=0.0: c + x * np.asarray(u, float)[..., None] + y * np.asarray(v, float)[..., None] + n * (d / 2 + e)
for sx in (1, -1):
    for sy in (1, -1):
        for f in (1, -1):
            F.add("tome_corner", "shield", "Gold", *solid(np.stack([-L[:, 0], L[:, 1] - 0.046], -1), 0.0060, (c + x * sx * w / 2 + y * sy * h / 2 + n * f * (d / 2 - 0.0005), x * sx, y * sy, n * f), bevel=0.15))
u, v, k = 0.062, 0.084, 0.013  # frame with hollowed corners
ring = [(sx * (u - a), sy * (v - b_)) for sx, sy, turn in ((-1, 1, 0), (1, 1, 1), (1, -1, 0), (-1, -1, 1)) for a, b_ in (((0, k), (k * .7, k * .7), (k, 0)) if not turn else ((k, 0), (k * .7, k * .7), (0, k)))]
ring = np.array(ring)
F.add("tome_frame", "shield", "Gold", *sweep(at_(ring[:, 0], ring[:, 1], 0.0004), bar(0.0062, 0.0038, 0.3), n, closed=True, crease=40))
for s in (1, -1):
    for y0, y1 in ((0.030, -0.030), (-0.024, -0.082)):
        t = np.linspace(0, 1, 8)
        q = spline(np.array([(0.061 * s, y0), (0.036 * s, y0 - 0.004), (0.014 * s, (y0 + y1) / 2), (0.002 * s, y1)], float), t)
        F.add("tome_arc", "shield", "Gold", *sweep(at_(q[:, 0], q[:, 1], 0.0004), bar(0.0062, 0.0040, 0.3), n, scale=np.linspace(1, 0.55, 8), crease=40))
q = np.array([(0, 0.010), (0, -0.040), (0, -0.080)])
F.add("tome_stem", "shield", "Gold", *sweep(at_(q[:, 0], q[:, 1], 0.0006), bar(0.0120, 0.0060, 0.4), n, scale=np.array([1.2, 0.8, 0.12]), crease=40))
F.gem("tome_gem", "shield", "Gem", at_(0.0, 0.018, 0.0030), n, y, 0.0135, 0.0290, 0.0090, "Gold", 0.0060)
F.save()
