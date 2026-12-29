"""Faye, the archer: two big hair puffs under an orange band with a turquoise plume, golden crescent collar, teal tunic and cape, ochre tabard, bow and quiver."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import ball_mesh, buckle, circlet, hoops, star, strap
from parts_hair import Mane
from parts_puffs import between, hook, line_cape, plume, puff, traced
from parts_robe import collar
from parts_woman import lady

LIMB = [(0.0, 0.0), (0.050, 0.000), (0.100, 0.014), (0.180, 0.032), (0.240, 0.029), (0.310, 0.000), (0.362, -0.040), (0.392, -0.074)]
SKELETON = {
    "hip": (0.066, 0.555, 0.000), "knee": (0.090, 0.340, 0.008), "ankle": (0.124, 0.102, -0.012),
    "shoulder": (0.114, 0.800, -0.012), "elbow": (0.180, 0.678, -0.022), "hand": (0.244, 0.522, 0.020),
    "neck": (0, 0.916, -0.030), "waist": 0.637,
    "weapon": bow_table(LIMB, -0.080),
    "cape": [(0.092, 0.800, -0.080), (0.140, 0.580, -0.132), (0.270, 0.190, -0.170)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.630, 0.096), (0, 0.50, 0.130), (0, 0.355, 0.138)])},
}
F = Fighter("faye", SKELETON, {
    "Skin": painted("faye_face.png", 0.60, 0.17, faces=4), "Hair": painted("faye_hair.png", 0.74, 0.07),
    "Teal": matte("#10626a", 0.72), "Lining": matte("#5c691a", 0.80), "Tabard": matte("#dc7f20", 0.62), "Trousers": matte("#432923", 0.78), "Leather": matte("#6e3c26", 0.56), "Boot": matte("#5e3728", 0.60),
    "Gold": GOLD, "Turquoise": matte("#1cb8b4", 0.36, glow=0.06), "Red": matte("#c4242a", 0.72), "Yellow": matte("#f0b02c", 0.72), "String": matte("#ecdcc0", 0.8),
})

# ---------------------------------------------------------------- head
def head(F):
    """Face, neck, hair and headgear, all in the head's own space (parts_head.py). Nothing below uses anything from here."""
    # Outline of the drawn face: height, half width.
    FACE = ((0.7760, 0.0090), (0.7825, 0.0180), (0.7890, 0.0260), (0.7965, 0.0370), (0.8050, 0.0465), (0.8130, 0.0530), (0.8220, 0.0585), (0.8300, 0.0625), (0.8450, 0.0665), (0.8600, 0.0695), (0.8800, 0.0715), (0.9000, 0.0715), (0.9200, 0.0690), (0.9500, 0.0600))
    S = 0.103 / 97.5
    X, Y = lambda u: (u - 196) * S, lambda v: 0.879 - (v - 382) * S
    H = F.head(scale=0.84, **lady(FACE))
    px = lambda *q: [(X(u), Y(v)) for u, v in q]
    drawn_face(H, "faye_face.png", "faces_faye.png", marks=(196, 382, 479.5), outline=FACE, gain=0.95, warm=1.06, rose=0.10, hide=[
        px((60, 260), (330, 260), (330, 352), (262, 358), (250, 340), (234, 332), (228, 326), (214, 322), (193, 340), (170, 322), (160, 332), (147, 342), (136, 352), (60, 352)),
        px((60, 345), (131, 345), (128, 372), (128, 392), (140, 399), (146, 412), (136, 424), (138, 440), (60, 440)),
        px((330, 345), (262, 345), (266, 372), (262, 392), (250, 398), (245, 412), (254, 424), (256, 440), (330, 440))])
    LINE = [(0, 0.968), (25, 0.963), (50, 0.949), (75, 0.927), (95, 0.908), (120, 0.887), (150, 0.874), (180, 0.871)]
    above = lambda c: c[:, 1] > np.interp(np.degrees(np.abs(np.arctan2(c[:, 0], c[:, 2] + 0.020))), *np.array(LINE).T) - 0.001
    H.build(2300, hide=lambda c: above(c) | (c[:, 1] > 0.964 - 0.30 * np.maximum(0.05 - c[:, 2], 0)) | ((c[:, 2] < -0.050) & (c[:, 1] > 0.82)))
    W1, W2 = ("#1d1011", "#3d2622", "#85584a", "#543430"), ("#190e0f", "#35201e", "#744b3e", "#492c28")
    ribbons(F.picture("faye_hair.png"), [W1, W2, W1, W2, W1, W2, W1, W2], shine=0.60, dark=0.40)

    H.hair_cap(tint=1.0, uv=(0.06, 0.24), cut=(0.957, 0.062, 0.78, 0.66), radii=(0.099, 0.106, 0.108), center=(0, 0.917, -0.022))
    M = Mane(H, seed=5)
    # Combed from the parting to the puffs, the nape combed up to them.
    for s in (1, -1):
        for a, e, h, end, w in ((8, 34, .004, (46, 60, .012), .021), (3, 44, .004, (40, 68, .009), .023), (2, 58, .004, (52, 74, .009), .024), (20, 24, .003, (58, 48, .010), .020), (178, 78, .004, (120, 64, .009), .025), (176, 58, .004, (130, 52, .009), .027), (177, 36, .004, (128, 36, .009), .028),
                                (177, 14, .003, (130, 20, .006), .029), (176, -8, .001, (128, 2, .002), .028), (156, -26, .002, (120, -8, .002), .026)):
            q = np.linspace(0, 1, 5)
            a1, e1, h1 = end
            M.raw([H.point((a + (a1 - a) * t) * s, e + (e1 - e) * t, h + (h1 - h) * t + 0.003 * math.sin(math.pi * t)) for t in q], w, w * 0.26, steps=7, sides=5, root=0.45, belly=0.5, point=5.0)
    M.done("hair")
    # The temples: from below the band past the ear.
    for s in (1, -1):
        for way, w in ((((46, 17), (62, 9), (79, 1), (95, -7)), .023), (((62, 5), (79, -3), (97, -11), (114, -19)), .021), (((88, 8), (106, -4), (124, -16), (142, -28)), .028), (((98, -10), (116, -22), (134, -33)), .024)):
            M.raw([H.point(a * s, e, .004 + .003 * i) for i, (a, e) in enumerate(way)], w, w * 0.34, steps=6, sides=5, root=0.6, belly=0.5, point=3.0)
    C = dict(steps=12, sides=5, root=0.6, belly=0.44, point=2.0)
    xy = lambda q, h: [(X(u), Y(v), h * min(1, 0.35 + 0.4 * i)) for i, (u, v) in enumerate(q)]
    for w, h, way in ((.0090, .005, ((166, 308), (150, 326), (138, 340), (129, 358), (124, 372))),
                      (.0085, .004, ((178, 304), (168, 316), (158, 328), (146, 340))),
                      (.0095, .004, ((178, 302), (186, 318), (193, 336))),
                      (.0080, .004, ((207, 302), (202, 316), (193, 334))),
                      (.0095, .005, ((222, 304), (238, 322), (250, 336), (259, 354), (266, 370))),
                      (.0045, .005, ((218, 310), (229, 320), (233, 330), (229, 337)))):
        hook(M, traced(M, xy(way, h)), w, w * 0.80, normals=(0.35 * np.sign(X(way[-1][0])), 0.15, 1), strip=(0, 1, 2, 3), **C)
    # The curls beside the face, each from its two drawn outlines.
    for h, one, two in ((.009, ((128, 326), (117, 350), (108, 366), (103, 373), (94, 377), (85, 388), (81, 400), (83, 412), (91, 420), (101, 422), (107, 418)), ((142, 330), (131, 355), (125, 372), (118, 385), (109, 393), (102, 399), (99, 406), (101, 413), (107, 418))),
                        (.012, ((134, 320), (120, 345), (110, 372), (107, 392), (112, 402), (122, 408), (127, 413), (120, 420), (115, 428), (118, 435), (125, 439), (131, 438)), ((160, 314), (146, 336), (136, 350), (130, 368), (128, 388), (134, 398), (142, 406), (143, 415), (137, 422), (129, 426), (127, 431), (131, 438))),
                        (.012, ((240, 308), (258, 326), (270, 346), (276, 366), (281, 380), (286, 392), (284, 402), (275, 408), (266, 411), (264, 415), (270, 421), (274, 427), (270, 434), (263, 438), (257, 438)), ((230, 314), (246, 336), (254, 352), (260, 372), (262, 390), (258, 398), (250, 403), (248, 412), (252, 421), (261, 427), (265, 431), (262, 435), (257, 438)))):
        # Beside the face they hang on level, however far out they swing.
        one, two = ([v3(p[0], p[1], max(p[2], 0.004 if h < .010 else 0.034 - 0.35 * max(0, abs(p[0]) - 0.074))) for p in traced(M, xy(q, h))] for q in (one, two))
        between(M, one, two, h=0.85, tall=0.0105, strip=(0, 1, 2, 3), steps=20)
    # Loose curls at the nape.
    for u, v, z, w in ((146, 458, -.056, .0165), (247, 458, -.056, .0165)):
        x, y = X(u), Y(v)
        M.raw([v3(x * 0.8, y + 0.050, z + .010), v3(x, y + 0.026, z - .006), v3(x * 1.08, y + 0.002, z - .002), v3(x * 0.9, y - 0.010, z + .014)], w, w * 0.70, steps=9, sides=6, root=0.7, belly=0.5, point=3.0)
    M.done("curls")
    # The nape, combed to a point.
    for x in (-.068, -.046, -.023, 0, .023, .046, .068):
        q = abs(x) / .068
        M.raw([v3(x, .884, -.024 - .100 * math.sqrt(1 - (x / .084) ** 2)), v3(x * .93, .852, -.026 - .092 * math.sqrt(1 - (x / .086) ** 2)), v3(x * .74, .824 + .006 * q, -.030 - .062 * math.sqrt(1 - (x / .090) ** 2)), v3(x * .50, .796 + .014 * q, -.030 - .040 * math.sqrt(1 - (x / .090) ** 2))],
              .0205, .0125, steps=7, sides=5, root=0.7, belly=0.4, point=2.2, strip=(0, 1, 2, 3))
    M.done("nape")

    band = circlet(H, [(0, 0.9680), (25, 0.9630), (50, 0.9490), (75, 0.9270), (95, 0.9080), (120, 0.8870), (150, 0.8740), (180, 0.8710)], "Tabard", w=0.0265, h=0.0085, count=44, name="headband", off=0.0125)
    for i, a in enumerate((0, 21, -21, 42, -42, 64, -64, 88, -88, 116, -116, 148, -148, 180)):
        p, n = band(a)
        b0, b1 = band(a - 5)[0], band(a + 5)[0] if a < 175 else band(-175)[0]
        d = unit(b1 - b0)
        n = unit(np.cross(d, v3(0, 1, 0)) * 1.0) if a else n
        n = n if n @ (p - v3(0, p[1], -0.02)) > 0 else -n
        k = 1.0 if abs(a) < 30 else 0.92
        H.F.gem("band_gem", "head", "Gold", H.place(p + n * 0.0070), n, unit(np.cross(n, d)) * (1 if np.cross(n, d)[1] > 0 else -1), 0.0118 * k, 0.0122 * k, 0.0058)
    # Plume with its golden clip over her right brow.
    p, n = band(-41)
    clip = v3(X(123), Y(304), p[2] + 0.017)
    face = unit(v3(-0.42, 0.05, 1))
    plume(H.add, clip + v3(0.002, -0.004, -0.004), v3(X(57), Y(157), clip[2] + 0.030), face, 0.0275, ("Turquoise", "Turquoise"), bend=-0.006, ao=0.4)
    way = unit(v3(0.10, -1, -0.10))
    side = unit(np.cross(way, face))
    face = np.cross(side, way)
    for f in (1, -1):
        P = np.array([[clip + way * a, clip + side * b, clip + face * 0.0085 * f] for a, b in ((-.026, .010), (.027, .010), (-.026, -.010), (.027, -.010))])
        P = facing(P, np.broadcast_to(face * f, P.shape))
        H.add("plume_clip", "Gold", P, corner_normals(P, 8), ao=0.4)

    for s in (1, -1):
        puff(H, (0.106 * s, 0.996, -0.104), (0.082, 0.093, 0.090), count=34, size=0.47, sides=8, seed=5 if s > 0 else 8, away=((-0.75 * s, -0.55, 0.45), 0.74))
    hoops(H, r=0.0138, w=0.0042, at_=(0.0800, 0.8440, -0.004), turn=1.5)
    for s in (1, -1):
        H.add("ear_bead", "Turquoise", *ball_mesh(v3(0.0805 * s, 0.7925, -0.004), 0.0112, 10, 7), ao=0.4)
        H.add("ear_link", "Gold", *ball_mesh(v3(0.0805 * s, 0.8060, -0.004), 0.0052, 7, 4), ao=0.4)


head(F)

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.096, 0.080, 0.078), (0.560, 0.092, 0.078, 0.076), (0.637, 0.071, 0.064, 0.062), (0.700, 0.078, 0.074, 0.068), (0.760, 0.088, 0.080, 0.074), (0.815, 0.080, 0.058, 0.066), (0.860, 0.050, 0.044, 0.046)])
F.cuirass(0.590, 0.858, "Teal", rows=8, count=24)
for y in (0.7480, 0.7160):  # golden chevrons
    a = np.array([-32, -16, 0, 16, 32.0])
    p, n = F.T.on(y + 0.026 * np.abs(a) / 32, np.radians(a), 0.0014)
    F.add("chevron", "torso", "Gold", *sweep(p, half_round(0.0078, 0.0044, 5), n, crease=50))
p, n = F.T.on(np.linspace(0.775, 0.660, 6), np.zeros(6), 0.0004)
F.add("seam", "torso", "Teal", *sweep(p, half_round(0.0040, 0.0018, 4), n))
F.trunk_band("belt_upper", 0.6830, -180, 180, "Leather", 0.0200, 0.0070, 0.0050, 25, closed=True)
F.belt(0.640, w=0.040, buckle=None)
c = F.T.on(np.array([0.640]), np.array([0.0]), 0.0215)[0][0]
F.disc("belt_disc", "torso", "Gold", c + v3(0, 0, 0.003), v3(0, 0, 1), 0.0275, 0.0075, ring="Gold")
F.add("belt_boss", "torso", "Gold", *dome(c + v3(0, 0, 0.0085), v3(0, 0, 1), 0.0170, 0.0060, 14, 3))
collar(F, [(0.0530, 0.0550, 0.0500, 0.8900, -0.026), (0.0500, 0.0530, 0.0480, 0.8740, -0.024), (0.0540, 0.0590, 0.0520, 0.8560, -0.021), (0.0600, 0.0680, 0.0580, 0.8360, -0.017)], "Teal", slit=13, deep=0.012, count=25, trim=("Gold", 0.0090, 0.0046))
# The crescent: a ring that lies on the shoulders, broad and low in front, with a turquoise stone.
q = np.linspace(0, 2 * np.pi, 33)[:-1]
f = (1 + np.cos(q)) / 2
p = np.stack([0.0800 * np.sin(q), 0.8880 - 0.0660 * f ** 1.15, -0.022 + np.where(np.cos(q) > 0, 0.1060, 0.0680) * np.cos(q)], -1)
out = unit(np.stack([np.sin(q), 0.75 + 0 * q, np.cos(q)], -1))
F.add("crescent_collar", "capelet", "Gold", *sweep(p, bar(0.0260, 0.0145, 0.42, 0.8), out, closed=True, scale=np.interp(f, [0, 0.4, 0.9, 1], [0.55, 0.80, 1.10, 1.12]), crease=40), ao=0.6)
c, n = p[0] + out[0] * 0.006, unit(v3(0, 0.45, 1))
F.disc("clasp", "capelet", "Gold", c, n, 0.0250, 0.0100, ring="Gold")
F.add("clasp_gem", "capelet", "Turquoise", *dome(c + n * 0.0085, n, 0.0180, 0.0100, 14, 3))
# Strap from the right shoulder to the left hip, with a diamond-shaped buckle.
a, y = np.linspace(-44, 100, 13), np.linspace(0.812, 0.592, 13)
p, n = F.T.on(y, np.radians(a), 0.0062)
p[7:] += n[7:] * np.array([0.004, 0.010, 0.0125, 0.0125, 0.0125, 0.0125])[:, None]
strap(F, p, n, 0.0290, 0.0062, "Leather", edge="Trousers")
i = 4
buckle(F, (p[i] + p[i + 1]) / 2 + n[i] * 0.005, n[i], v3(0, 1, 0) * 0 + unit(p[i + 1] - p[i - 1]), (0.0245, 0.0245), wire=0.0095, pin=False)
# Tunic skirt in two tiers with golden hems, the tabard over its opening.
F.skirt("skirt", 0.630, 0.468, (0.074, 0.067), (0.138, 0.114), "Teal", folds=5, fold=0.005, region="robe", nu=27, nv=5, a0=9, a1=351, trim=("Gold", "b", 0.0135, 0.0050), side_drop=-0.026)
F.skirt("skirt", 0.632, 0.518, (0.077, 0.070), (0.128, 0.107), "Teal", folds=5, fold=0.004, region="robe", nu=27, nv=4, a0=9, a1=351, trim=("Gold", "b", 0.0150, 0.0052), side_drop=-0.022)
F.tabard(0.628, 0.384, half=(0.0400, 0.0680), z=([0.63, 0.50, 0.34], [0.094, 0.136, 0.146]), point=0.046, mat="Tabard", trim=("Gold", 0.0130, 0.0048))
# Cape with an olive lining, the folds of a lowered hood at its top.
Q = np.array([[v3(math.sin(b) * w * (1 - 0.16 * abs(b / D(104)) ** 4), y - 0.004 - 0.034 * abs(b / D(104)) ** 4 - drop * math.cos(b / 2) ** 2, -0.020 - math.cos(b) * d) for b in np.linspace(D(-104), D(104), 15)] for y, w, d, drop in ((0.874, 0.082, 0.070, 0.000), (0.878, 0.106, 0.096, 0.010), (0.866, 0.128, 0.118, 0.030), (0.846, 0.130, 0.124, 0.054), (0.832, 0.122, 0.118, 0.066), (0.832, 0.108, 0.098, 0.060))])
F.plate("hood_down", "capelet", Q, "Teal", (0, 0.80, 0), 0.004)
G = F.cape("Teal", width=(0.092, 0.142, 0.268), wrap=(60, 70, 84), depth=(0.050, 0.082, 0.134), z=(-0.056, -0.072, -0.088), hem=0.190, top=0.800, folds=6, fold=0.034, wave=-0.006, trim=("Gold", "b", 0.0160, 0.0052), nu=27, shade=0.45)
line_cape(F, G, "Lining")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Teal", r=(0.035, 0.040, 0.043, 0.034), wrinkles=0.0038, tris=380, to=0.60)
    dip = lambda ph, a=0.014: -a * np.clip(1 - np.abs(ph - 52) / 40, 0, 1)
    F.shoulder_plate("shoulder_cap", s, [(0.001, 0.052), (0.040, 0.046), (0.072, 0.020), (0.096, -0.026)], (-128, 122), mat="Leather", closed=True, squash=0.82, nu=17, dip=dip, trim=("Gold", "b", 0.0130, 0.0058), rivets=((0.24, 0.66, 0.0075), (0.74, 0.66, 0.0075)))
    F.vambrace(s, r=(0.0510, 0.0490, 0.0470, 0.0460), start=0.05, end=0.80, crest=0.006, notch=0.004, trims=(("Gold", 0.0160, 0.0062), ("Gold", 0.0160, 0.0062)), mat="Teal", count=20, rows=4)
    F.fist(s, "Boot", 0.98, tint=(0.74, 0.68, 0.64), tris=800)

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.090, 0.058, 0.074), r=(0.052, 0.050, 0.047, 0.040), folds=0.0040, tris=760)
for s in (1, -1):
    t = TAG[s]
    F.boot(s, (1.02, 1.02, 0.97), toe=None, tris=440, sole="Trousers")
    F.boot_cuff(s, 0.199, 0.112, 0.0390, 0.0440, name="boot_shaft")
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    mid = an + (kn - an) * 0.62
    R_ = np.stack([np.sin(ph), 0 * ph, np.cos(ph) * 1.04], -1)
    low = lambda a: 0.198 + 0.013 * np.cos(2 * a)
    G = np.array([mid * [1, 0, 1] + R_ * r + v3(0, 1, 0) * (y if np.ndim(y) == 0 else y[:, None]) for r, y in ((0.0430, 0.300), (0.0525, 0.300), (0.0545, 0.250), (0.0565, low(ph)), (0.0460, low(ph)))])
    F.tube("boot_cuff", "shin", "Teal", G, 50, side=t)
    for r, y in ((0.0535, np.full(18, 0.296)), (0.0575, low(ph) + 0.004)):
        F.add("boot_cuff_trim", "shin", "Gold", *sweep(mid * [1, 0, 1] + R_ * r + np.stack([0 * ph, y, 0 * ph], -1), bar(0.0165, 0.0080, 0.32, 0.8), R_, closed=True, crease=45), side=t)
    # Golden plate on the instep, laid on the leather of the boot.
    boot = np.concatenate([p["P"].reshape(-1, 3) for p in F.M.parts if p["name"] == "boot" and p["extra"].get("side") == t])
    o, turn = an * v3(1, 0, 1), rot((0, 1, 0), 7.0 * s)
    q = (boot - o) @ turn
    top = q[(q[:, 1] > 0.045) & (np.abs(q[:, 0]) < 0.05) & (q[:, 2] > 0.045) & (q[:, 2] < 0.118)]
    basis = lambda x, z: np.stack([1 + 0 * x, x, x * x, z, z * z, z * x * x, z ** 3], -1)
    fit = np.linalg.lstsq(basis(top[:, 0], top[:, 2]), top[:, 1], rcond=None)[0]
    rows = []
    for v in np.linspace(0, 1, 3):
        row = []
        for u in np.linspace(-1, 1, 7):
            x = 0.0400 * u * (1 - 0.35 * v)
            z = 0.082 + 0.020 * v - (0.012 + 0.018 * (1 - v)) * u * u
            row.append(v3(x, float(basis(np.array(x), np.array(z)) @ fit) + 0.0035, z))
        rows.append(row)
    F.plate("toe_plate", "foot", np.array(rows) @ turn.T + o, "Gold", tuple(o + v3(0, -0.05, 0.08)), 0.004, side=t)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.072, 0.575, -0.186), v3(-0.112, 0.848, -0.156)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h, m) in enumerate(((-.022, .008, .092, "Yellow"), (.004, .014, .116, "Red"), (.024, .002, .096, "Yellow"), (-.008, -.012, .108, "Turquoise"), (.013, -.014, .104, "Turquoise"))):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 9 + y * v * 7)
        arrow(add, o + w * h, -w, x + y * 0.3 * i, h + 0.030, fletch=((m, 20), (m, 140), (m, 260)), size=(0.068, 0.0190), head=None, ring=None, back=-0.010, sides=4, shaft_=("Leather", 0.0042))


quiver(F, low, high, (0.0360, 0.0400), "Leather", bands=(0.02, 0.17, 0.84, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Trousers")
bow(F, LIMB, w=(0.0150, 0.0150, 0.0085), d=(0.0145, 0.0140, 0.0080), grip_="Turquoise", rings="Turquoise", grip_y=(-0.052, 0.052), tips=None, string=(-0.080, 0.0017), steps=15, mat="Leather")
for s in (1, -1):
    F.add("bow_ball", "bow", "Gold", *ball_mesh(F.wp((0, 0.398 * s, -0.080)), 0.0165, 12, 8))
    d = unit(v3(0, 0.030 * s, -0.034))
    e = v3(0, 0.392 * s, -0.074) - d * 0.014
    F.add("bow_collar", "bow", "Gold", *sweep([F.wp(e - d * 0.006), F.wp(e + d * 0.006)], round_profile(10) * 0.0125, F.bones["weapon"][1][:, 0]))
plume(lambda n, m, P, N, **k: F.add("bow_" + n, "bow", m, P, N, **k), F.wp((0, 0.352, -0.040)), F.wp((0, 0.232, -0.012)), F.bones["weapon"][1][:, 0], 0.0165, ("Turquoise", "Turquoise"), steps=9, veins=3, quill=0.0022, ao=0.4)
F.save()
