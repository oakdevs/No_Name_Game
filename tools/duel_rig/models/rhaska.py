"""Rhaska, halberdier with dragon's blood: ridged horns with golden edges, crimson mane, scales on her cheeks, laced lamellar in dark plum with gold, halberd with a dragon on its cheek."""
from parts import *
from parts_lamellar import cone, cord_tassel, curl, four_leaf, lamellar, laces, plate_scales, relief
from parts_poles import pole
from parts_robe import collar, gown_chains

from parts_body_rhaska import leg, grip, sleeve

HEAD_BASE = v3(0, .885, -.030)
NECK = v3(0, .873, -.004)
HEAD_SIZE = .78


def place_head(points, chain):
    p = NECK + HEAD_SIZE * (np.asarray(points) - HEAD_BASE)
    # Seat the free lengths against the smaller cuirass, including their guides.
    y = p[..., 1]
    if chain == "hair3":
        p[..., 2] -= np.interp(y, [.70,.76,.81,.85,.88], [.068,.067,.040,.010,0])
        p[..., 0] += -.006*smoothstep(.875, .773, y) + .012*np.exp(-((y-.855)/.032)**2)
        p[..., 2] += .015*smoothstep(.875, .773, y) + .008*np.exp(-((y-.834)/.032)**2)
    elif chain.startswith("hair"):
        bend = smoothstep(.919, .678, y)
        p[..., 2] += (.066 + .41*(-p[..., 2]-.160))*bend
        p[..., 2] += .023*smoothstep(.972,.861,y)*smoothstep(.64,.805,y)*smoothstep(-.088,-.193,p[...,2])
        p[..., 0] *= 1-.37*bend
        # Shape the hanging lengths and guides together below the crown.
        wave = smoothstep(.935,.827,y)
        phase = 44*(y-.790) + 19*p[...,0]
        p[...,2] += wave*(.007 + .013*np.sin(phase)) + .012*smoothstep(.753,.632,y)
        # Reduce the outer bulge without shifting the roots inside the collar.
        p[...,2] += .020*smoothstep(-.091,-.158,p[...,2])*smoothstep(.963,.873,y)*smoothstep(.776,.855,y)
        p[...,0] += wave*.009*np.cos(phase)
        p[...,1] += .083*smoothstep(.802,.568,y)
    return p


SKELETON = {
    "hip": (.071, .538, .007), "knee": (.107, .299, .015), "ankle": (.151, .104, -.012),
    "shoulder": (.108, .809, -.010), "elbow": (.194, .648, -.026), "hand": (.282, .476, .010),
    "neck": tuple(NECK), "waist": .613,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.700, "base": 0.440},
    "skirt": {"follow": 1.0, "swing": 0.34},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.674, 0.290, (.054, .045), (.182, .130), joints=4),
               "hair0": ("head", 6, [(0.000, 0.980, -0.150), (0.000, 0.780, -0.220), (0.020, 0.560, -0.215)]),
               "hair1": ("head", 5, [(0.090, 0.960, -0.090), (0.140, 0.820, -0.150), (0.100, 0.640, -0.190)]),
               "hair2": ("head", 5, [(-0.090, 0.960, -0.090), (-0.140, 0.820, -0.150), (-0.100, 0.640, -0.190)]),
               "hair3": ("head", 4, [(-0.086, 0.895, 0.020), (-0.088, 0.810, 0.080), (-0.076, 0.700, 0.140)])},
}
for key, (parent, count, points) in SKELETON["chains"].items():
    if key.startswith("hair"):
        SKELETON["chains"][key] = parent, count, place_head(points, key).tolist()

F = Fighter("rhaska", SKELETON, {
    "Skin": painted("rhaska_face.png", 0.60, 0.14, faces=4), "Hair": painted("rhaska_hair.png", 0.84, 0.08),
    "Plate": matte("#582f3b", 0.78), "Scale": matte("#865564", 0.74), "Cheek": matte("#b5808e", 0.74), "Horn": matte("#583440", 0.66), "Dark": matte("#351c24", 0.80), "Cloth": matte("#391d24", 0.90),
    "Gold": metal("#efa23c", 0.34, 0.45), "Red": matte("#b0121a", 0.82), "Ruby": metal("#d81a16", 0.15, 0.2, glow=0.25), "Glove": matte("#4b2932", 0.82), "Boot": matte("#573138", 0.76), "Sole": matte("#3c2228", 0.84), "Wood": matte("#4c323e", 0.52),
})
# ---------------------------------------------------------------- head

from head_rhaska import head

# Place the head and its world-space hair guides in the same frame.
H = F.head(scale=.88)
H.origin = HEAD_BASE
head(F, H)
for piece in F.M.parts:
    piece["P"] = place_head(piece["P"], piece["region"].split(":")[-1])
    if piece["region"] == "neck":
        # Centre the lower neck inside the stand collar, keeping its jaw end fixed.
        neck = piece["P"]
        neck[..., 2] -= np.interp(neck[..., 1], [.819, .897, .936], [.014, .009, 0])
        neck[..., 0] *= np.interp(neck[..., 1], [.819, .897, .936], [.87, .96, 1])
        piece["N"] = corner_normals(neck)
    if piece["region"].startswith("dyn:hair"):
        piece["N"] = corner_normals(piece["P"], 70 if piece["mat"] == "Hair" else 42)

# ---------------------------------------------------------------- body
F.trunk([
    (.520,.069,.038,.045), (.610,.053,.032,.038),
    (.659,.044,.029,.033), (.697,.040,.026,.032),
    (.722,.043,.031,.034), (.744,.051,.044,.037),
    (.768,.061,.056,.038), (.787,.066,.060,.040),
    (.805,.072,.054,.046), (.827,.060,.037,.052),
    (.842,.044,.033,.055)])
ON = lambda a, y, off=0.0: F.T.on(np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float))[0], np.radians(np.broadcast_arrays(np.asarray(a, float), np.asarray(y, float))[0]), off)
F.cuirass(0.585, 0.729, "Dark", rows=3, count=20)
F.cuirass(0.810, 0.835, "Plate", rows=3, count=20)
ROWS = [0.827, 0.805, 0.784, 0.763, 0.742, 0.720]
lamellar(F, ON, ROWS, 0, 360, "torso", nu=17, off=0.0015, step=0.0080, gap=0.50, tone=(1.0, 0.90), top=1.0)
laces(F, ON, [(a, y) for y in ROWS[1:-1] for a in (-34, -11, 11, 34)], "torso", off=0.0100)
F.trunk_band("belt", 0.6970, 0, 360, "Dark", 0.050, 0.0065, 0.0065, 20, closed=True)
for y in (0.7195, 0.6745):
    F.trunk_band("belt_edge", y, 10, 350, "Gold", 0.0095, 0.0050, 0.0100, 20, round_=True)
DRAGON = [(267, 642), (283.7, 650), (297.7, 653), (306, 662.3), (313.3, 664), (313.3, 678.3), (308, 681), (299.7, 674), (291.7, 671), (283.7, 671), (280, 674.7), (282, 680.7), (294, 689.7), (307, 689.7), (314, 695), (310, 697), (295, 697), (267.3, 688), (268.3, 674.7), (272, 670), (259.7, 671), (252.7, 677), (242.3, 677.3), (248.7, 670), (237, 665), (250, 658.3), (244, 648), (251.3, 653), (272.7, 651)]
DRAGON = (np.array(DRAGON) - (277, 670)) * [1, -1] / 78.0  # one unit long, looks to the right
for s in (1, -1):  # they face each other
    def on(q, s=s):
        return ON(s * (31 - q[:, 0] * 48), 0.697 + q[:, 1] * 0.075, 0.0135)
    relief(F, "belt_dragon", "torso", "Gold", DRAGON * [0.86, 0.62], on, 0.0035, 0.012)
R_ = [(.040,.051,.046,.865,-.004), (.039,.051,.045,.848,-.006),
      (.043,.051,.048,.827,-.010), (.051,.055,.053,.805,-.010)]
collar(F, R_, "Dark", slit=4, count=23, trim=("Gold", 0.0095, 0.0055))
for s in (1, -1):
    def on(q, s=s):
        a = np.radians(s * (33 - q[:, 0] * 46))
        y = 0.844 + q[:, 1] * 0.052
        g = np.array(sorted([(r[3], r[0], r[1], r[4]) for r in R_])).T
        rx, rz, z = (np.interp(y, g[0], g[i]) for i in (1, 2, 3))
        n = unit(np.stack([np.sin(a), 0 * a, np.cos(a)], -1))
        return np.stack([rx * np.sin(a), y, rz * np.cos(a) + z], -1) + n * 0.0040, n
    relief(F, "collar_dragon", "chest", "Gold", DRAGON * [0.80, 0.60], on, 0.0030, 0.012)

# Skirt of lamellae: side panels, red cloth over the gaps, long aprons in front and behind.
skirt_surface = cone([.600,.560,.500,.440,.380,.320,.240],
          [.041,.056,.078,.100,.124,.150,.178],
          [.027,.031,.040,.052,.068,.088,.107],
          [.031,.038,.052,.068,.088,.109,.131])


def SK(angle, height, off=0.0):
    # Preserve the spacing of the pattern but finish just below the knee.
    points, normals = skirt_surface(angle, height, off)
    points[..., 1] = .687 + (points[..., 1] - .600) * 1.104 + .016*np.sin(np.radians(angle))**2 * smoothstep(.38,.24,height)
    normals[..., 1] /= 1.104
    return points, unit(normals)


GO = "gown:skirt"


def hem(name, grid):
    # Share the exact edge ring so gold and plate receive identical skin weights.
    seam = .37*grid[-2] + .63*grid[-1]
    surface = np.array([*grid[:-1], seam, grid[-1]])
    P, N = sheet(surface, .004, center=(0, .3, 0))
    # Assign the bottom course of this single shell to the border material.
    sample = P.mean(axis=1)
    nearest = np.linalg.norm(sample[:, None, ::2] - seam[None, :, ::2], axis=2).argmin(axis=1)
    gold = sample[:, 1] < seam[nearest, 1]
    F.add(name, GO, "Plate", P[~gold], N[~gold])
    F.add(name + "_trim", GO, "Gold", P[gold], N[gold])

q = np.linspace(0, 360, 14)
G = np.array([SK(q, np.full(14, y), -0.003)[0] for y in (0.590, 0.480, 0.380, 0.285)])
F.cloth("skirt_lining", GO, "Dark", G, 0.004, 75, (0, 0.4, 0))
ST = dict(step=0.0055, lip=(0.0080, 0.0028), gap=0.55, tone=(1.0, 0.90), top=1.0)
SIDE = [0.592, 0.548, 0.496, 0.442, 0.388, 0.336]
FRONT = [0.592, 0.534, 0.487, 0.437, 0.384, 0.334, 0.286]
for s in (1, -1):
    a = sorted((26 * s, 154 * s))
    lamellar(F, SK, SIDE, *a, GO, nu=12, **ST)
    G = np.array([SK(np.linspace(*a, 15), np.full(15, y), o)[0] for y, o in ((0.336, 0.003), (0.292, 0.006), (0.246, 0.009))])
    hem("skirt_foot", G)
    laces(F, SK, [(b * s, y) for y in SIDE[2:] for b in (61, 86, 115)], GO, off=0.0070, h=.014, w=.007)
    F.add("skirt_band", GO, "Gold", *(lambda p: sweep(p[0], half_round(0.0130, 0.0065, 4), p[1], crease=60))(SK(np.linspace(43, 137, 13) * s, np.interp(np.linspace(43, 137, 13), [34, 60, 120, 146], [0.572, 0.545, 0.545, 0.572]), 0.0095)))
    for t in (1, -1):  # clouds of gold above the hem
        on = lambda q, s=s, t=t: SK(s * (90 + t * q[:, 0]), q[:, 1], 0.0085)
        curl(F, on, [(1, .284), (8, .276), (17, .279), (23, .292), (20, .307), (12, .307), (10, .297), (15, .293)], 0.0120, 0.0055, region=GO, steps=9)
        curl(F, on, [(19, .280), (27, .273), (34, .280), (35, .293), (30, .299), (26, .292)], 0.0130, 0.0050, region=GO, steps=8)
for f, lift in ((0, 0.0), (180, -0.006)):
    # Fold under the belt at the top edge too.
    angles = np.linspace(f - 29, f + 29, 9)
    fold = np.array([SK(angles, y, off)[0] for y, off in
                     ((.592, .010), (.598, -.003))])
    P = grid_tris(fold)
    P = facing(P, np.broadcast_to(v3(0, 1, 0), P.shape))
    F.add("apron_return", GO, "Dark", P, corner_normals(P))
    lamellar(F, SK, FRONT, f - 29, f + 29, GO, nu=9, off=0.0100, **ST)
    G = np.array([SK(np.linspace(f - 29, f + 29, 9), np.full(9, y), o)[0] for y, o in ((0.286, 0.0125), (0.262, 0.018), (0.236, 0.021))])
    hem("apron_foot", G)
    laces(F, SK, [(f + b, y) for y in FRONT[1:] for b in (-20, -7, 7, 20)], GO, off=0.0195, h=.017)
    for t in (1, -1):
        y = np.linspace(0.350, 0.238, 8)
        p, n = SK(np.full(8, f + 28.0 * t), y, 0.0235)
        F.add("apron_edge", GO, "Gold", *sweep(p, half_round(0.0110, 0.0050, 4), n, crease=60))
        p, n = SK(f + t * np.linspace(27.0, 20.5, 3), np.full(3, 0.347), 0.0245)
        F.add("apron_edge", GO, "Gold", *sweep(p, half_round(0.0120, 0.0065, 4), n, crease=60))
        on = lambda q, f=f, t=t: SK(f + t * q[:, 0], q[:, 1], 0.0225)
        curl(F, on, [(27, .252), (22, .254), (18, .262), (18, .274), (22, .279), (24, .272), (21, .267)], 0.0120, 0.0055, region=GO, steps=9)
        curl(F, on, [(26, .258), (24, .280), (19, .293), (14, .289), (14, .280)], 0.0125, 0.0050, region=GO, steps=8)
        # Turn the apron edges back into the lining. At the hip the apron
        # stands proud of the side plate and would otherwise show daylight.
        fold = np.array([SK(f + t*np.array([29., 27.]), y,
                            np.array([.0105, -.004]))[0] for y in FRONT])
        P = grid_tris(fold)
        P = facing(P, np.broadcast_to(v3(t if f==0 else -t, 0, 0), P.shape))
        F.add("apron_return", GO, "Dark", P, corner_normals(P))
        # Red cloth between apron and side.
        G = np.array([SK(f + t * np.linspace(u0, u1, 4), np.full(4, y), o)[0] for y, u0, u1, o in ((0.572, 26, 34, .016), (0.535, 28, 37, .016), (0.500, 28, 38, .018), (0.400, 30, 40, .023), (0.350, 31, 41, .028), (0.300, 32, 43, .030), (0.260, 33, 44, .030), (0.222, 33, 45, .028))])
        F.cloth("sash", GO, "Red", G, 0.0045, 60, (0, 0.4, 0))
# Cords with four-leaved clasps and tassels, at the breast and at the waist.
F.add("cord", "chest", "Red", *(lambda p: sweep(p[0], half_round(0.0130, 0.0055, 4), p[1], crease=60))(ON(np.linspace(-70, 70, 17), 0.812 + 0.004 * smoothstep(34, 70, np.abs(np.linspace(-70, 70, 17))), 0.0110)))
F.add("cord", GO, "Red", *(lambda p: sweep(p[0], half_round(0.0130, 0.0055, 4), p[1], crease=60))(SK(np.linspace(-150, 150, 17), np.full(17, 0.5690), 0.0205)))
for s in (1, -1):
    for on, y, a, off, reg, ln in ((ON, 0.813, 26 * s, 0.017, "chest", 0.047), (SK, 0.567, 33 * s, 0.027, GO, 0.085)):
        p, n = (v[0] for v in on(np.array([float(a)]), np.array([y]), off))
        n = unit(n * [0.6, 0.3, 1])
        four_leaf(F, p, n, r=0.0185, region=reg)
        way = unit(v3(0, -1, 0) + n * (0.05 if reg == "chest" else 0.12))
        cord_tassel(F, p - v3(0, 0.022, 0) + n * (.011 if reg == "chest" else .010), ln, (.017 if reg=="chest" else .020), way, reg)

# ---------------------------------------------------------------- shoulders and arms
for s in (1, -1):
    t = TAG[s]
    sleeve(F, s)
    L = (0.40, 0.92, 0.02)
    low = lambda ph: 0.004 * np.cos(np.radians(ph) * 1.5) - 0.014 * smoothstep(70, 112, np.abs(ph))
    # The lower plate leans outwards with the arm, so that the sleeve stays inside it.
    for name, region, prof, arc, rows in (("lame", "lame", [(0.068, -0.040), (0.082, -0.074), (0.093, -0.108), (0.101, -0.134)], 104, [(.10, .10, .90, 6), (.34, .17, .83, 5), (.56, .12, .88, 5)]),
                                          ("pauldron", "pauldron", [(0.004, 0.074), (0.040, 0.066), (0.074, 0.046), (0.097, 0.014), (0.113, -0.030)], 112, [(.10, .22, .78, 3), (.32, .12, .88, 5), (.54, .16, .84, 6)])):
        G = F.shoulder_plate(name, s, np.array(prof)*[.34 if name == "lame" else .38,.47], (-79, 94 if name=="pauldron" else arc), region, center=(-.008, .002, .007), lean=(-0.26, 0.96, 0.18) if name == "lame" else L, dip=(lambda ph: -0.015 * np.cos(np.radians(ph))) if name == "lame" else low, nu=10, nv=4, mat="Scale", trim=("Gold", "lbr", 0.0100, 0.0045), thick=0.005, back=True)
        plate_scales(F, G, rows, (0.014, 0.023), region, center=F.j("uarm_" + t) - v3(0, .03, 0), side=t, smooth_=True, lift=.0042, tone=(1.0, .92))
    G = F.vambrace(s, r=(0.027, 0.026, 0.022, 0.020), start=0.02, end=0.85, crest=0.016, notch=0.0, trims=(("Gold", 0.0120, 0.0052), ("Gold", 0.0120, 0.0050)), mat="Glove", count=13, rows=4)
    el, wr, fa, out, side = F.forearm_frame(s)
    ring_ = np.concatenate([G, G[:, :1]], 1)
    n_ = surface_normals(ring_, tuple((el + wr) / 2))

    def on(q, g=ring_, m=n_):
        return np.array([at(g, (u % 1.0), v) for u, v in q]) + np.array([at(m, (u % 1.0), v) for u, v in q]) * 0.0008, np.array([at(m, (u % 1.0), v) for u, v in q])
    for b in (0.0, 0.5):  # two branches of gold, outside and inside
        curl(F, on, [(b - .02, .90), (b + .03, .72), (b + .11, .58), (b + .12, .40), (b + .05, .32), (b + .02, .42), (b + .06, .48)], 0.0100, 0.0040, region="farm", side=t, steps=9)
        curl(F, on, [(b - .02, .80), (b - .10, .66), (b - .13, .46), (b - .08, .30), (b - .03, .36)], 0.0090, 0.0040, region="farm", side=t, steps=8)
    grip(F, s)

# ---------------------------------------------------------------- legs
for s in (1, -1):
    leg(F, s)

# ---------------------------------------------------------------- halberd
K = 0.875  # the whole weapon against the scale of the drawing's grip: longer it would reach the opponent on guard
m = 0.000706 * K
Y = lambda r: 0.700 - (r - 12) * m
Z = lambda c: (1303 - c) * m
pole(F, -0.424, 0.534, 0.0135, "Wood", bands=(0.442, 0.302, 0.188, -0.045, -0.240), band="Gold", sides=9, w=0.015)
F.lathe("butt", "Gold", [(0.0005, -0.455), (0.0100, -0.448), (0.0205, -0.413), (0.0215, -0.404), (0.0160, -0.395), (0.0160, -0.387), (0.0200, -0.383), (0.0200, -0.372), (0.0140, -0.370)], 8, crease=28)
F.lathe("socket", "Gold", [(0.0145, Y(378)), (0.0215, Y(374)), (0.0215, Y(345)), (0.0160, Y(338)), (0.0215, Y(330)), (0.0215, Y(304)), (0.0145, Y(300))], 8, crease=28)
F.lathe("socket", "Gold", [(0.0140, Y(216)), (0.0185, Y(212)), (0.0185, Y(184)), (0.0140, Y(178)), (0.0185, Y(166)), (0.0185, Y(148)), (0.0110, Y(142)), (0.0140, Y(128)), (0.0185, Y(114)), (0.0100, Y(108))], 8, crease=28)
F.spearhead(Y(110), 0.700, 0.0180, 0.0098, "Gold", belly=0.10)
for y in (0.286, 0.172):  # red wraps under the bands
    F.lathe("wrap", "Red", [(0.0140, y - 0.024), (0.0180, y - 0.022), (0.0168, y - 0.012), (0.0184, y - 0.001), (0.0168, y + 0.005), (0.0180, y + 0.009), (0.0140, y + 0.011)], 9)
F.lathe("wrap", "Red", [(0.0140, 0.392), (0.0184, 0.395), (0.0168, 0.405), (0.0186, 0.415), (0.0168, 0.425), (0.0180, 0.433), (0.0140, 0.436)], 9)
pt = lambda *q: [(Y(r), Z(c)) for c, r in q]
EDGE = pt((1240, 66), (1168, 112), (1108, 178), (1072, 250), (1076, 325), (1112, 398), (1200, 472))
BEVEL = pt((1236, 78), (1186, 122), (1138, 184), (1110, 252), (1113, 322), (1140, 388), (1194, 462))
NECK_ = pt((1234, 84), (1204, 122), (1224, 186), (1290, 200), (1290, 312), (1204, 346), (1190, 452))
F.crescent(EDGE, BEVEL, NECK_, thick=(0.0100, 0.0088, 0.0080, 0.0004), mats=("Horn", "Gold"), rows=13)
wx = F.bones["weapon"][1][:, 0]
DR = [(1167.3, 165), (1189.7, 170), (1207.7, 194), (1226.3, 206.7), (1229.7, 203), (1241, 214.3), (1244, 210.3), (1260.3, 228.7), (1272, 229.3), (1276.3, 242.7), (1271.7, 249), (1256, 239), (1241, 238), (1253.7, 249), (1263.3, 251), (1258, 262), (1236.7, 247), (1218.7, 245), (1210, 250.7), (1214, 238), (1204.3, 238), (1189, 248.3), (1185, 258.7), (1188, 271.7), (1202.7, 280.3), (1207.3, 271.7), (1214.7, 267.3), (1214.7, 277.3), (1235.7, 272.3), (1251, 272.3), (1265, 278.3), (1273.7, 292), (1255.7, 281), (1240, 284), (1216, 293), (1196, 306), (1183, 322), (1172, 346), (1160.7, 351), (1148, 346), (1145, 333), (1153.7, 326.7), (1153.7, 336.7), (1167.3, 330.7), (1172.3, 320.7), (1169.3, 303), (1155.3, 289.3), (1139.7, 297), (1130.3, 310.3), (1132, 293.7), (1146, 275.7), (1148.7, 255), (1139.3, 253), (1122.7, 266.7), (1131.3, 246.3), (1147, 237.7), (1166.7, 219), (1149.3, 215), (1136, 221), (1144.3, 210.3), (1167.7, 202), (1190.7, 204), (1179.3, 176), (1157.3, 170)]
for q_ in (1, -1):
    on = lambda q, k=q_: (F.wp(np.column_stack([np.full(len(q), 0.0096 * k), q[:, 0], q[:, 1]])), np.broadcast_to(wx * k, (len(q), 3)))
    relief(F, "axe_dragon", "weapon", "Gold", [(Y(r), Z(c)) for c, r in DR], on, 0.0050, 0.0022)
    for line in (((1238, 78), (1206, 122), (1218, 168), (1246, 190), (1286, 192)), ((1286, 322), (1248, 320), (1212, 344), (1192, 390), (1190, 452))):
        p, n = on(spline(np.array([(Y(r), Z(c)) for c, r in line]), np.linspace(0, 1, 11)))
        F.add("axe_rim", "weapon", "Gold", *sweep(p, half_round(0.0095, 0.0055, 4), n, scale=np.interp(np.linspace(0, 1, 11), [0, .2, 1], [0.5, 1, 1]), crease=60))
F.save()
