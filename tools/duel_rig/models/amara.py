"""Amara, the sorceress of the stars: wine-red waves down to the hip, golden crescent, violet robe with a star panel, spell book, a star of light."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_hair import Mane
from parts_magic import crescent, open_hand, rhomb_drop, scroll, spell_book, star8
from parts_robe import bell_sleeve, gown_chains, leave_away, panel
from parts_woman import lady

SKELETON = {
    "hip": (0.070, 0.575, 0.000), "knee": (0.092, 0.335, 0.008), "ankle": (0.118, 0.105, -0.012),
    "shoulder": (0.106, 0.800, -0.012), "elbow": (0.164, 0.672, -0.020), "hand": (0.236, 0.530, 0.020),
    "neck": (0, 0.913, -0.028), "waist": 0.665,
    "skirt": {"follow": 1.0, "swing": 0.24},
    # The light floats above the open right hand, the book is held at its edge by the left.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.095, "base": 0.045},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.020},
    "chains": {**gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.640, 0.130, (0.085, 0.076), (0.225, 0.170), joints=4, bulge=0.010),
               "hair0": ("head", 5, [(0.070, 0.965, -0.090), (0.105, 0.800, -0.145), (0.070, 0.580, -0.160)]),
               "hair1": ("head", 5, [(0.000, 0.965, -0.115), (0.000, 0.800, -0.160), (0.000, 0.560, -0.170)]),
               "hair2": ("head", 5, [(-0.070, 0.965, -0.090), (-0.105, 0.800, -0.145), (-0.070, 0.580, -0.160)]),
               "hair3": ("head", 5, [(0.095, 0.950, -0.020), (0.140, 0.860, 0.010), (0.155, 0.740, 0.035)]),
               "hair4": ("head", 5, [(-0.095, 0.950, -0.020), (-0.140, 0.860, 0.010), (-0.155, 0.740, 0.035)])},
}
F = Fighter("amara", SKELETON, {
    "Skin": painted("amara_face.png", 0.60, 0.17, faces=4), "Hair": painted("amara_hair.png", 0.80, 0.07),
    "Robe": matte("#701b68", 0.72, glow=0.05), "Panel": matte("#4d1246", 0.74, glow=0.04), "Dark": matte("#3a1040", 0.85),
    "Gold": GOLD, "Amethyst": metal("#a03cf0", 0.12, 0.2, glow=0.45), "Boot": matte("#5a1a62", 0.60), "Paper": matte("#ecd6b4", 0.8),
    "Light": matte("#c77bff", 0.30, glow=1.0),
})

# ---------------------------------------------------------------- head
def head(F):
    """Face, hair and everything worn on the head. Nothing below the neck reads anything from here."""
    # Outline of the drawn face: height, half width.
    FACE = ((0.7735, 0.0085), (0.7800, 0.0250), (0.7900, 0.0355), (0.8000, 0.0440), (0.8100, 0.0520), (0.8200, 0.0570), (0.8300, 0.0600), (0.8450, 0.0640), (0.8600, 0.0670), (0.8800, 0.0695), (0.9000, 0.0690), (0.9200, 0.0660), (0.9500, 0.0580))
    H = F.head(scale=0.80, **lady(FACE))
    STRAND = [(0.002, 0.872), (0.0105, 0.872), (0.0122, 0.888), (0.0165, 0.8995), (0.030, 0.9085), (0.042, 0.9120), (0.052, 0.9075), (0.060, 0.9010), (0.10, 0.899), (0.10, 0.975), (0.020, 0.975), (0.020, 0.930), (0.006, 0.905)]
    LOCKS = [[(0.0600, 0.9000), (0.0690, 0.8915), (0.0605, 0.8850), (0.0570, 0.8790), (0.0590, 0.8680), (0.10, 0.868), (0.10, 0.900)],
             [(-0.10, 0.880), (-0.068, 0.880), (-0.060, 0.862), (-0.046, 0.850), (-0.042, 0.838), (-0.048, 0.819), (-0.055, 0.819), (-0.054, 0.838), (-0.064, 0.850), (-0.10, 0.850)],
             [(0.10, 0.880), (0.068, 0.880), (0.062, 0.862), (0.048, 0.852), (0.044, 0.840), (0.051, 0.822), (0.057, 0.822), (0.055, 0.838), (0.066, 0.850), (0.10, 0.850)]]
    drawn_face(H, "amara_face.png", "faces_amara.png", marks=(214.5, 353, 467), outline=FACE, gain=0.95, warm=1.18, rose=0.26, hide={
        "normal": [[(-0.10, 0.975), (-0.003, 0.975), (-0.003, 0.868), (-0.10, 0.868)], STRAND, *LOCKS],  # the other eye is the free one
        # Here the inner end of the brow is only free on her right, the outer end on her left.
        "hurt": [[(-0.10, 0.980), (-0.022, 0.980), (-0.022, 0.9195), (-0.030, 0.9135), (-0.0375, 0.9095), (-0.0375, 0.8850), (-0.060, 0.880), (-0.10, 0.868)],
                 [(0.000, 0.870), (0.0145, 0.870), (0.0185, 0.892), (0.0230, 0.9025), (0.0320, 0.9095), (0.0400, 0.9170), (0.0520, 0.9085), (0.060, 0.9010), (0.10, 0.899), (0.10, 0.980), (0.000, 0.980)], *LOCKS]})
    H.build(2100, hide=lambda c: (c[:, 1] > 0.957 - 0.30 * np.maximum(0.05 - c[:, 2], 0)) | ((c[:, 2] < -0.040) & (c[:, 1] > 0.80)))
    W1, W2 = ("#3f0620", "#700e39", "#a82e60", "#690f39"), ("#37051c", "#610b31", "#922652", "#5b0d32")
    ribbons(F.picture("amara_hair.png"), [W1, W2, W1, W2, W1, W2, W1, W2], shine=0.80, dark=0.65)

    H.hair_cap(ears=True, tint=0.9, uv=(0.06, 0.30), cut=(0.955, 0.068, 0.76, 0.65), radii=(0.100, 0.114, 0.110), center=(0, 0.924, -0.026))
    M = Mane(H, seed=12)
    rng = np.random.default_rng(5)
    # The front as it is drawn: high rolls from a parting above the nose.
    C = dict(steps=15, sides=5, root=0.62, belly=0.42, point=2.0)
    for w, way in (
            # Over to her right.
            (.0210, ((.008, .954, .002), (.003, .984, .016), (-.018, .997, .024), (-.044, .982, .024), (-.050, .952, .020), (-.040, .925, .014), (-.042, .900, .008))),
            (.0310, ((.019, .970, .004), (.014, 1.024, .024), (-.026, 1.038, .034), (-.076, 1.018, .034), (-.108, .980, None, .010), (-.130, .950, None, .010), (-.150, .922, None, .008), (-.146, .892, None, .008))),
            (.0320, ((.026, .980, .004), (.034, 1.022, .012), (-.006, 1.044, .018), (-.052, 1.036, None, -.004), (-.094, 1.010, None, -.014), (-.122, .980, None, -.016), (-.134, .950, None, -.014), (-.138, .925, None, -.012))),
            (.0100, ((-.100, 1.000, None, -.004), (-.122, .974, None, -.002), (-.137, .966, None, -.002), (-.138, .984, None, -.002))),
            # Over to her left.
            (.0080, ((.018, .957, .002), (.031, .957, .009), (.037, .934, .009), (.022, .911, .007), (.009, .894, .006), (.011, .874, .004))),
            (.0290, ((.022, .968, .002), (.050, 1.000, .020), (.082, .985, .026), (.104, .945, None, .008), (.122, .915, None, .006), (.128, .885, None, .008))),
            (.0300, ((.030, .982, .004), (.056, 1.018, .020), (.088, 1.008, None, -.010), (.112, .970, None, -.016), (.124, .930, None, -.014), (.140, .895, None, -.012))),
            # The curls before the ears.
            (.0066, ((-.072, .905, .006), (-.083, .880, .009), (-.070, .858, .009), (-.050, .848, .007), (-.044, .834, .005), (-.050, .820, .003))),
            (.0066, ((.072, .905, .006), (.083, .880, .009), (.071, .860, .009), (.052, .850, .007), (.047, .836, .005), (.055, .822, .003)))):
        M.front(way, w, w * 0.68, **{**C, 'steps': 20 if w > 0.02 else 13})
    # A dark ground, then broad curls in two layers from the crown down to the hip; every wave runs in parallel with its neighbours.
    M.body([(0.950, 0.092, 0.098), (0.905, 0.100, 0.108), (0.850, 0.104, 0.118), (0.740, 0.108, 0.128), (0.620, 0.096, 0.130), (0.520, 0.060, 0.128)], chain="hair1", arc=(92, 268), tint=0.62, count=14)
    chain = lambda az: "hair0" if az < 146 else "hair2" if az > 214 else "hair1"
    K = dict(sides=6, root=0.55, belly=0.40, point=2.6, lift=0.30, start=0.10, fall=(0.88, 0.62))
    for i, (az, end) in enumerate(((93, .600), (114, .545), (136, .455), (158, .370), (180, .300), (203, .360), (225, .470), (247, .540), (267, .600))):
        t, o = az + (180 - az) * 0.18, 0.016 * (i % 2)
        M.flow([(180 + (az - 180) * 0.6, 1.022, .004), (az, 1.006 + o * .6, .056 + o), (az, .965, .096 + o), (az, .905, .114 + o), (az, .830, .130 + o), (az, .730, .148 + o), (t, (.730 + end) / 2, .160 + o), (t - 4, end, .150 + o)], .0590, wave=0.037, turns=0.45 + (1.02 - end) * 4.0, phase=0.35 + 0.10 * i, chain=chain(az), steps=int(29 + 40 * (.60 - end)), h=0.040, **K)
    for s in (1, -1):  # one curl on each side that leaves the outline
        m = lambda a: 180 - (180 - a) * s
        M.flow([(m(120), 1.022, .020), (m(103), .998, .080), (m(101), .950, .118), (m(101), .890, .136), (m(103), .810, .158), (m(107), .730, .176), (m(112), .650, .176)], .0460, wave=0.036, turns=1.95, phase=1.9 if s > 0 else 4.4, chain=chain(m(103)), steps=25, h=0.032, **K)
    # In front of the shoulders: long waves to the chest, as drawn on both sides.
    S = dict(sides=6, root=0.62, belly=0.40, point=2.6, fall=(0.88, 0.74))
    for s, ch in ((1, "hair3"), (-1, "hair4")):
        for w, h, step, way in ((.0400, .026, 18, ((.090, .960, -.024), (.130, .922, -.022), (.160, .876, -.022), (.150, .832, -.016), (.134, .796, -.008), (.158, .758, .004), (.184, .718, .014), (.168, .676, .024), (.150, .640, .030), (.168, .600, .034))),
                                (.0390, .025, 17, ((.092, .980, -.050), (.132, .935, -.056), (.156, .888, -.060), (.166, .842, -.058), (.150, .795, -.050), (.166, .748, -.038), (.192, .704, -.024), (.176, .655, -.010), (.160, .615, .002), (.176, .580, .010)))):
            M.front([(x * s, y, None, z) for x, y, z in way], w, h, chain=ch, steps=step, normals=unit(v3(0.62 * s, 0.10, 1)), **S)
        M.front([(.088 * s, .900, None, -.020), (.100 * s, .850, None, -.030), (.100 * s, .800, None, -.032), (.094 * s, .745, None, -.026)], 0.0320, 0.0160, chain=ch, strip=1, steps=8, sides=5, root=0.7, belly=0.4, point=2.5, fall=(0.88, 0.74))
    # Two rolls of the front run on into the first wave beside the cheek.
    M.front([(.014, .960, .002), (.002, .996, .018), (-.034, 1.002, .026), (-.066, .980, .026), (-.080, .942, .022), (-.088, .904, .022), (-.104, .866, None, .034), (-.116, .826, None, .024), (-.104, .788, None, .030), (-.128, .750, None, .042), (-.146, .712, None, .052), (-.122, .672, None, .060), (-.126, .632, None, .064)], .0370, .0250, chain="hair4", steps=26, normals=None, **S)
    M.front([(.018, .960, .002), (.036, .980, .014), (.058, .966, .020), (.072, .932, .018), (.082, .898, .020), (.098, .860, None, .034), (.112, .820, None, .024), (.102, .784, None, .030), (.126, .746, None, .042), (.142, .708, None, .052), (.118, .670, None, .060), (.122, .632, None, .064)], .0350, .0240, chain="hair3", steps=24, normals=None, **S)
    for s in (1, -1):  # over the temples, and the hairline between the rolls
        M.front([(.056 * s, .990, .006), (.090 * s, .960, None, .026), (.103 * s, .915, None, .020), (.107 * s, .870, None, .010), (.103 * s, .820, None, .004), (.114 * s, .775, None, .008)], .0400, .0240, chain="hair3" if s > 0 else "hair4", steps=12, normals=None, **S)
        M.front([(.014 - .006 * s, .972, .002), (.014 + .014 * s, .960, .006), (.010 + .034 * s, .944, .006), (.010 + .046 * s, .926, .004)], .0200, .0090, steps=7, sides=4, root=0.7, belly=0.4, point=2.5, normals=v3(0, 0.3, 1))
    M.done()

    # The crescent above her left temple with its drop, the long earrings.
    n = unit(v3(0.70, 0.12, 1))
    c = H.place(v3(0.083, 0.946, 0.092))
    crescent(F, c, n, v3(0, 1, 0), 0.0300, turn=-52, depth=0.0065, hollow=0.74, shift=0.42, region="head", scrolls=5, back=True, rows=15, ao=0.5)
    d = H.place(v3(0.0970, 0.909, 0.082))
    F.add("moon_ring", "head", "Gold", *sweep(d - v3(0, 0.0045, 0) + (np.cross(v3(0, 1, 0), n) * np.sin(np.linspace(0, 6.2832, 10, endpoint=False))[:, None] + v3(0, 1, 0) * np.cos(np.linspace(0, 6.2832, 10, endpoint=False))[:, None]) * 0.0042, round_profile(5) * 0.0016, n, closed=True), ao=0.5)
    rhomb_drop(F, d - v3(0, 0.0085, 0), n, size=(0.0098, 0.0195), beads=(0.0032,), tail=0, ao=0.5)
    for s in (1, -1):
        rhomb_drop(F, H.place(v3(0.0720 * s, 0.832, 0.022)), v3(0.45 * s, 0, 1), size=(0.0100, 0.0205), beads=(0.0050, 0.0034), tail=0.0028, ao=0.5)


head(F)

# ---------------------------------------------------------------- body
F.trunk([(0.560, 0.110, 0.090, 0.090), (0.625, 0.088, 0.076, 0.074), (0.680, 0.066, 0.060, 0.058), (0.735, 0.080, 0.079, 0.069), (0.782, 0.090, 0.081, 0.076), (0.828, 0.078, 0.056, 0.064), (0.865, 0.046, 0.041, 0.043)])
F.cuirass(0.630, 0.846, "Robe", rows=9, count=28)
p, n = F.T.on(np.linspace(0.826, 0.700, 11), np.zeros(11), 0.0006)
F.add("piping", "torso", "Gold", *sweep(p, half_round(0.0125, 0.0050, 5), n))
for y in (0.691, 0.670):
    F.trunk_band("belt", y, 0, 360, "Gold", 0.0185, 0.0080, 0.006, 26, closed=True)
F.trunk_band("belt_gap", 0.6805, 0, 360, "Dark", 0.008, 0.0060, 0.005, 20, closed=True)
c = F.T.on(np.array([0.681]), np.array([0.0]), 0.0165)[0][0]
star8(F, c + v3(0, 0, 0.002), v3(0, 0, 1), v3(0, 1, 0), 0.0560, 0.70, 0.0040, 0.32, wide=0.86)

# Standing collar: dips in the middle of its upper edge, runs down to a point.
a = np.radians(np.linspace(-180, 180, 41))
near = lambda w: np.clip(1 - np.abs(np.degrees(a)) / w, 0, 1)
COL = np.array([np.stack([x * np.sin(a), y - t * near(34) ** 1.4 - b * near(62) ** 1.2, np.where(np.cos(a) > 0, f, r) * np.cos(a) + z], -1)
                for x, f, r, y, t, b, z in ((0.0530, 0.0540, 0.0510, 0.8860, 0.0100, 0.0, -0.026), (0.0490, 0.0510, 0.0480, 0.8720, 0.0060, 0.0, -0.024), (0.0510, 0.0550, 0.0500, 0.8560, 0.002, 0.006, -0.022), (0.0720, 0.0920, 0.0660, 0.8380, 0.0, 0.0270, -0.019))])
F.cloth("collar", "chest", "Panel", COL, 0.005, 75, (0, 0.86, -0.02))
CN = surface_normals(COL, (0, 0.86, -0.02))
for r, w in ((0, 0.0095), (-1, 0.0110)):
    path, nn = COL[r][:-1], CN[r][:-1]
    F.add("collar_trim", "chest", "Gold", *rim(path, unit(COL[1] - COL[0])[:-1] if r == 0 else unit(COL[-2] - COL[-1])[:-1], nn, w, 0.0050, closed=True, sink=0.006))


def on_collar(q):  # degrees from the front, share of the height
    u, v = (q[:, 0] + 180) / 360, q[:, 1]
    p, n = (np.array([at(g, i, j) for i, j in zip(u, v)]) for g in (COL, CN))
    return p + unit(n) * 0.0004, unit(n)


p, n = on_collar(np.array([[0.0, 0.53]]))
star8(F, p[0], n[0], v3(0, 1, 0), 0.0210, 0.72, 0.0024, 0.32, region="chest", wide=0.9)
for s in (1, -1):
    for path in (((14, .74), (26, .56), (40, .44), (54, .50), (55, .68), (46, .70), (44, .60)), ((22, .36), (34, .30), (40, .42), (33, .52)), ((62, .72), (76, .52), (92, .40), (104, .50), (100, .68), (92, .62)), ((70, .34), (82, .30), (90, .38))):
        scroll(F, on_collar, [(x * s, y) for x, y in path], w=0.0056, h=0.0030, steps=9)

# Robe: one wide bell of deep pleats with a broad golden hem, the panel in front of it.
G = F.skirt("robe", 0.668, 0.122, (0.066, 0.060), (0.228, 0.174), "Robe", folds=11, fold=0.038, flare=0.86, region="gown:robe", trim=("Gold", "b", 0.0420, 0.0052), nu=61, nv=9, z=-0.004)
z_at = lambda y: np.interp(y, [0.110, 0.300, 0.500, 0.660], [0.190, 0.152, 0.108, 0.068])
left, right = ([(x * s, y, z_at(y) - 0.10 * x) for x, y in ((0.0160, 0.662), (0.0360, 0.500), (0.0660, 0.300), (0.1000, 0.124))] for s in (1, -1))
Q = panel(F, "panel", "gown:robe", "Panel", left, right, bulge=0.006, trim=("Gold", "blr", 0.0150, 0.0056), nu=9, nv=10, center=(0, 0.4, 0))
QN = surface_normals(Q, (0, 0.4, 0))
on = lambda x, y: (lambda v: (at(Q, (x / np.interp(v, np.linspace(0, 1, 10), Q[:, 0, 0]) * -0.5 + 0.5), v), unit(at(QN, 0.5, v))))(float(np.interp(-y, -Q[:, 4, 1], np.linspace(0, 1, 10))))
c, n = on(0, 0.445)
star8(F, c + n * 0.0014, n, v3(0, 1, 0), 0.0680, 0.62, 0.0040, 0.30, region="gown:robe", wide=0.72)
c, n = on(-0.002, 0.315)
crescent(F, c + n * 0.0012, n, v3(0, 1, 0), 0.0385, turn=42, depth=0.0062, hollow=0.80, shift=0.40, region="gown:robe", rows=13)
q = np.array([on(x, 0.148) for x in np.linspace(-0.088, 0.088, 9)])
F.add("panel_hem", "gown:robe", "Gold", *sweep(q[:, 0], bar(0.048, 0.0062, 0.14), q[:, 1]))
for s in (1, -1):  # two arcs that meet in the middle above the hem
    q = np.array([on(x * s, y) for x, y in spline(np.array([(0.077, 0.238), (0.048, 0.226), (0.022, 0.200), (0.002, 0.168)]), np.linspace(0, 1, 9))])
    F.add("panel_arc", "gown:robe", "Gold", *sweep(q[:, 0], bar(0.0170, 0.0058, 0.25), q[:, 1], scale=np.linspace(1, 1.25, 9)))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    bell_sleeve(F, s, r=(0.038, 0.045, 0.066, 0.084), to=0.76, sag=0.030, cuff=("Gold", 0.0300, 0.0066), inner="Panel", tris=560)
    F.arm(s, "Skin", r=(0.028, 0.027, 0.026, 0.023), wrinkles=0, tris=140, to=0.90, uv=0.004)
open_hand(F, -1, "Skin", 0.94, tris=900)
F.fist(1, "Skin", 0.90, uv=0.004, tris=800, tint=(0.72, 0.56, 0.50))
star8(F, F.wp((0, 0.095, 0.030)), F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1], 0.050, 0.72, 0.0150, 0.30, "Light", "weapon", "light", both=True)
star8(F, F.wp((0, 0.095, 0.030)), F.bones["weapon"][1][:, 2], F.bones["weapon"][1][:, 1], 0.044, 0.72, 0.0130, 0.30, "Light", "weapon", "light", both=True)
_, S = F.bones["shield"]
spell_book(F, (F.sp((-0.062, 0.012, 0.004)), S[:, 0], S[:, 1], S[:, 2]))

# ---------------------------------------------------------------- legs
F.trousers("Dark", hip_r=(0.070, 0.045, 0.058), r=(0.030, 0.029, 0.034, 0.053), puff=0.0, tris=760, to=0.78)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.400)  # hidden by the robe
for s in (1, -1):
    F.boot(s, (1.18, 1.05, 1.0), toe=None, sole="Gold", tris=480)
    F.boot_cuff(s, 0.200, 0.112, 0.0530, 0.0580, name="boot_shaft")
    F.boot_cuff(s, 0.132, 0.100, 0.0600, 0.0640, name="boot_fold")
F.save()
