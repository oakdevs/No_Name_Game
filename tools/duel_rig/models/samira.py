"""Samira, the sun dancer: plum curls with a tail of tied tufts, golden suns, a halter top and skirt panels with golden scrolls, sabre."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_dancer import RIDGE, bare_arm, clog, coins, engraved_band, halter, hang, print_on, printed_cloth, sabre, sun, tuft
from parts_finery import ball_mesh
from parts_hair import Mane
from parts_magic import open_hand
from parts_robe import bell_sleeve, collar, gown_chains, leave_away, panel
from parts_witch import chain_of
from parts_woman import lady

SKELETON = {
    "hip": (0.070, 0.550, 0.000), "knee": (0.098, 0.335, 0.008), "ankle": (0.118, 0.105, -0.012),
    "shoulder": (0.108, 0.788, -0.012), "elbow": (0.168, 0.658, -0.022), "hand": (0.240, 0.518, 0.020),
    "neck": (0, 0.882, -0.030), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": 0.14},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.500, "base": 0.110},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.600, 0.340, (0.090, 0.080), (0.200, 0.128), joints=3, bulge=0.006),
               "hairtail0": ("head", 7, [(0.000, 1.000, -0.128), (0.000, 0.800, -0.158), (0.000, 0.560, -0.160), (0.000, 0.380, -0.150)]),
               "hair1": ("head", 4, [(-0.085, 0.945, -0.030), (-0.105, 0.865, -0.030), (-0.100, 0.780, -0.020)]),
               "hair2": ("head", 4, [(0.080, 0.945, -0.040), (0.088, 0.880, -0.040), (0.080, 0.810, -0.040)])},
}
F = Fighter("samira", SKELETON, {
    "Skin": painted("samira_face.png", 0.60, 0.17, faces=4), "Hair": painted("samira_hair.png", 0.78, 0.10),
    "Cloth": painted("samira_cloth.png", 0.72, 0.06), "Pink": matte("#d62a60", 0.76, glow=0.05), "Inner": matte("#8a1048", 0.80), "Dark": matte("#520528", 0.85),
    "Gold": GOLD, "Ruby": metal("#e3115c", 0.14, 0.2, glow=0.40), "Steel": metal("#cdc8d6", 0.28), "Leather": matte("#5b2f22", 0.60),
})

# ---------------------------------------------------------------- head
def head(F):
    """Face, hair and everything worn on the head. Nothing below the neck reads anything from here."""
    # Outline of the drawn face: height, half width.
    FACE = ((0.7735, 0.0085), (0.7800, 0.0210), (0.7900, 0.0335), (0.8000, 0.0430), (0.8100, 0.0505), (0.8200, 0.0565), (0.8300, 0.0605), (0.8450, 0.0645), (0.8600, 0.0670), (0.8800, 0.0695), (0.9000, 0.0695), (0.9200, 0.0660), (0.9500, 0.0580))
    H = F.head(scale=0.80, **lady(FACE))
    drawn_face(H, "samira_face.png", "faces_samira.png", marks=(215, 388, 507), outline=FACE, gain=0.96, warm=1.12, rose=0.30, only={"hurt": [[(0.0002, 0.897), (0.0085, 0.897), (0.0085, 0.924), (0.0002, 0.924)], [(0.0575, 0.8830), (0.0575, 0.8930), (0.10, 0.8930), (0.10, 0.8830)], [(-0.0575, 0.8830), (-0.0575, 0.8930), (-0.10, 0.8930), (-0.10, 0.8830)]], "closed": [[(0.0575, 0.8830), (0.0575, 0.8930), (0.10, 0.8930), (0.10, 0.8830)], [(-0.0575, 0.8830), (-0.0575, 0.8930), (-0.10, 0.8930), (-0.10, 0.8830)]]}, hide=[
        [(0.003, 0.880), (0.0125, 0.880), (0.0200, 0.898), (0.0300, 0.912), (0.0480, 0.932), (0.0480, 0.975), (0.012, 0.975), (0.012, 0.920), (0.005, 0.902)],
        [(-0.10, 0.975), (-0.008, 0.975), (-0.010, 0.938), (-0.024, 0.9180), (-0.038, 0.9110), (-0.046, 0.9078), (-0.058, 0.9020), (-0.074, 0.8960), (-0.10, 0.890)],
        [(0.0650, 0.9040), (0.0615, 0.9150), (0.056, 0.9240), (0.050, 0.930), (0.050, 0.975), (0.10, 0.975), (0.10, 0.890), (0.0700, 0.8950)],
        [(-0.10, 0.884), (-0.071, 0.880), (-0.067, 0.862), (-0.054, 0.853), (-0.0505, 0.838), (-0.057, 0.826), (-0.10, 0.826)],
        [(0.10, 0.884), (0.071, 0.880), (0.067, 0.866), (0.057, 0.853), (0.0535, 0.838), (0.060, 0.826), (0.10, 0.826)]])
    H.build(2100, hide=lambda c: (c[:, 1] > 0.957 - 0.30 * np.maximum(0.05 - c[:, 2], 0)) | ((c[:, 2] < -0.040) & (c[:, 1] > 0.80)))
    W1, W2 = ("#1e0718", "#43183a", "#7a3a6c", "#3d1634"), ("#1a0615", "#381330", "#653059", "#331129")
    ribbons(F.picture("samira_hair.png"), [W1, W2, W1, W2, W1, W2, W1, W2], shine=0.70, dark=0.60)
    H.hair_cap(ears=True, tris=420, tint=0.9, uv=(0.06, 0.30), cut=(0.955, 0.066, 0.76, 0.65), radii=(0.102, 0.112, 0.112), center=(0, 0.920, -0.026))
    M = Mane(H, seed=8)
    C = dict(steps=16, sides=5, root=0.62, belly=0.42, point=2.0)
    R_, L_ = dict(chain="hair1", fall=(0.90, 0.74)), dict(chain="hair2", fall=(0.90, 0.76))
    for w, k, way in (
            # Three waves to her right that end in hooks; the innermost frames the forehead and runs on past the ear.
            (.0190, {}, ((.030, .956, .002), (.022, .974, .014), (-.004, .980, .020), (-.032, .972, .020), (-.041, .954, .016), (-.053, .938, .016), (-.080, .923, .020), (-.104, .902, None, .040), (-.110, .866, None, .034), (-.105, .842, None, .030), (-.125, .822, None, .034), (-.152, .800, None, .034), (-.153, .775, None, .034), (-.130, .764, None, .034))),
            (.0200, {}, ((.034, .966, .002), (.022, .990, .016), (-.022, .992, .022), (-.060, .974, .024), (-.098, .962, None, .030), (-.122, .930, None, .024), (-.118, .895, None, .016), (-.112, .868, None, .012), (-.130, .850, None, .012), (-.153, .848, None, .012), (-.164, .862, None, .012), (-.160, .876, None, .012))),
            (.0210, {}, ((.036, .976, .002), (.022, 1.002, .010), (-.030, 1.004, .014), (-.080, .984, None, .006), (-.122, .974, None, .000), (-.146, .938, None, -.004), (-.142, .902, None, -.006), (-.126, .876, None, -.008), (-.128, .846, None, -.008), (-.142, .826, None, -.006))),
            # Below them the heavy curl behind the shoulder.
            (.0240, R_, ((-.096, .880, None, -.010), (-.118, .840, None, -.014), (-.112, .800, None, -.018), (-.108, .770, None, -.014), (-.126, .746, None, -.006), (-.140, .722, None, .002), (-.128, .700, None, .006), (-.110, .702, None, .006))),
            (.0220, R_, ((-.092, .860, None, -.036), (-.108, .816, None, -.040), (-.098, .776, None, -.044), (-.112, .744, None, -.040), (-.108, .712, None, -.034), (-.088, .700, None, -.030))),
            # To her left, partly below the sun.
            (.0190, {}, ((.030, .956, .002), (.046, .974, .014), (.066, .958, .018), (.084, .930, .018), (.104, .906, None, .030), (.112, .878, None, .024), (.104, .850, None, .020), (.112, .826, None, .022), (.126, .804, None, .022), (.122, .782, None, .022), (.106, .776, None, .022))),
            (.0210, {}, ((.034, .972, .002), (.056, 1.004, .016), (.086, .988, .014), (.106, .952, None, .004), (.118, .914, None, .000), (.118, .880, None, -.004), (.106, .850, None, -.006), (.114, .820, None, -.004))),
            (.0220, L_, ((.088, .870, None, -.030), (.104, .830, None, -.034), (.094, .790, None, -.034), (.100, .756, None, -.030), (.090, .732, None, -.026), (.072, .728, None, -.024))),
            # The wisp over the brow, the curls before the ears.
            (.0056, {}, ((.027, .958, .002), (.036, .945, .009), (.030, .925, .008), (.0165, .908, .006), (.0085, .896, .005), (.0080, .884, .003))),
            (.0066, {}, ((-.076, .905, .006), (-.077, .880, .008), (-.066, .861, .008), (-.0545, .850, .006), (-.0530, .838, .004), (-.062, .831, .003))),
            (.0066, {}, ((.076, .905, .006), (.077, .880, .008), (.068, .862, .008), (.0580, .851, .006), (.0560, .839, .004), (.064, .831, .003)))):
        M.front(way, w * (1.42 if w > .01 else 1.15), w * (0.86 if w > .01 else 0.8), **{**C, "steps": 22 if len(way) > 10 else 17 if len(way) > 7 else 13, **k})
    for s in (1, -1):  # over the temples
        M.raw([v3(.050 * s, .990, .050), v3(.078 * s, .962, .050), v3(.092 * s, .928, .036), v3(.093 * s, .890, .020), v3(.090 * s, .850, .006)], .0340, .0170, steps=8, sides=4, root=0.7, belly=0.4, point=2.5, normals=unit(v3(1.0 * s, 0.1, 0.5)))
    for y, z, w in ((.905, -.040, .030), (.862, -.052, .030)):  # what fills the outline between the waves on her right
        M.raw([v3(-.075, y + .06, z), v3(-.108, y + .035, z), v3(-.122, y, z), v3(-.112, y - .045, z), v3(-.120, y - .085, z + .006)], w, .022, steps=9, sides=5, root=.7, belly=.45, point=2.6)
    # Combed up from all sides to the band.
    KNOT = v3(-0.017, 1.032, -0.086)  # the band, in the head's space
    for i, (az, el, w) in enumerate(((-34, 50, .030), (-58, 32, .032), (-84, 12, .032), (-108, -2, .032), (-132, -14, .032), (-157, -20, .032), (180, -22, .032), (157, -20, .032), (132, -14, .032), (108, -2, .032), (84, 12, .032), (58, 32, .032), (34, 50, .030), (0, 62, .030))):
        a, b = H.point(az, el, .004), KNOT + v3(math.sin(D(az)) * .034, -0.030, math.cos(D(az)) * .032)
        top = H.point(az if abs(az) != 180 else 180, (el + 62) / 2 + 6, .020 if abs(az) > 70 else .004)
        M.raw([a, H.point(az, el + (62 - el) * .28, .006 + .030 * (abs(az) > 70)), (top + b) / 2 + unit((top + b) / 2 - v3(0, .92, -.03)) * .010, b], w, w * (.60 if abs(az) > 70 else .40), steps=7, sides=5, root=.70, belly=.35, point=4.0)
    # The big knot above the band: thick arcs from one side to the other.
    o, q = v3(-0.028, 1.068, -0.104), v3(.066, .036, .050)
    for i, (phi, g) in enumerate(((40, .98), (14, 1.04), (-14, 1.04), (-42, 1.0), (-70, .94))):
        t = np.radians(np.linspace(212, -32, 13))
        d = np.stack([np.cos(t), np.sin(t) * math.cos(D(phi)), np.sin(t) * math.sin(D(phi))], -1)
        M.raw(o + d * q * g, .0270, .0190, steps=13, sides=5, root=.72, belly=.5, point=4.0, strip=i % 4, normals=unit(d * [1, 1, 1] + 1e-6))
    M.raw([v3(-.050, .990, -.085), v3(-.080, 1.002, -.076), v3(-.090, 1.034, -.078), v3(-.074, 1.064, -.084), v3(-.050, 1.074, -.09)], .0230, .0200, steps=11, sides=5, root=.7, belly=.45, point=3.0)
    M.body([(0.930, 0.092, 0.092), (0.880, 0.094, 0.092), (0.830, 0.090, 0.086), (0.770, 0.084, 0.076), (0.735, 0.070, 0.066)], arc=(86, 274), tint=0.60, count=12)
    M.done()
    F.add("knot", "head", "Hair", *ball_mesh(H.place(o), 0.046, 14, 8), np.full((14 * 7 * 2, 3, 2), 0.06))
    engraved_band(F, H.place(KNOT), (0.0, 1, -0.20), 0.0500, 0.0340, region="head", zigs=10, sides=20, ao=0.5)
    # The tail: tufts and bands by turns.
    TAIL = ((0.955, 0.0700, 0.056, -0.122), (0.838, 0.0545, 0.047, -0.153), (0.738, 0.0530, 0.045, -0.158), (0.637, 0.0510, 0.044, -0.160), (0.538, 0.0480, 0.042, -0.158))
    for i, (y, r, h, z) in enumerate(TAIL):
        tuft(F, (0, y, z), r, h, strip=i % 4)
    for y, r, z in ((0.898, .0330, -.147), (0.788, .0290, -.156), (0.688, .0280, -.160), (0.587, .0275, -.160), (0.488, .0265, -.156)):
        engraved_band(F, (0, y, z), (0, 1, 0.04), r, 0.0230, zigs=7, sides=14)
    tuft(F, (0, 0.440, -0.152), 0.0410, 0.040, tip=0.044, strip=2)
    hang(F, "dyn:hairtail0", 1.00, 0.86)
    # The sun above her left temple, the earrings.
    n = unit(v3(0.60, 0.16, 1))
    sun(F, H.place(v3(0.082, 0.966, 0.072)), n, v3(0, 1, 0), 0.0225, [(-4, .084, .0150, .0056), (44, .056, .0138, .0044), (88, .049, .0138, .0040), (132, .062, .0138, .0044), (168, .062, .0138, .0040), (208, .054, .0138, .0036), (250, .052, .0138, -.0040), (274 + 10, .054, .0138, -.0044), (312, .062, .0138, -.0044)], region="head", ao=0.5)
    for s in (1, -1):
        c, m = H.place(v3(0.0755 * s, 0.7995, 0.020)), unit(v3(0.35 * s, 0, 1))
        x = np.cross(v3(0, 1, 0), m)
        a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
        oval = np.array([c + x * math.sin(q) * (0.0140 - 0.0026 * math.cos(q)) + v3(0, math.cos(q) * 0.0205, 0) for q in a])
        F.add("hoop", "head", "Gold", *sweep(oval, round_profile(6) * [0.0036, 0.0040], m, closed=True, crease=70), ao=0.5)
        F.add("hoop_link", "head", "Gold", *sweep([c + v3(0, 0.0195, 0), c + v3(0, 0.0275, -0.003), c + v3(0, 0.034, -0.006)], round_profile(5) * 0.0030, m), ao=0.5)
        for q in (1, -1):
            F.gem("hoop_gem", "head", "Ruby", c, m * q, v3(0, 1, 0), 0.0078, 0.0155, 0.0060, ao=0.5)


head(F)

# ---------------------------------------------------------------- body
MAGENTA = "#a60a43"
maps = printed_cloth(F.picture("drawn/cloth_samira.png"), F.picture("samira_cloth.png"), MAGENTA, {
    "top": (-0.095, 0.095, 0.655, 0.800, 24, 24, [[(-0.006, 0.655), (-0.030, 0.695), (-0.066, 0.700), (-0.084, 0.735), (-0.080, 0.765), (-0.054, 0.796), (-0.036, 0.794), (-0.010, 0.745), (-0.001, 0.700), (0.001, 0.700), (0.010, 0.745), (0.036, 0.794), (0.054, 0.796), (0.080, 0.765), (0.084, 0.735), (0.066, 0.700), (0.030, 0.695), (0.006, 0.655)]]),
    "panel": (-0.085, 0.085, 0.240, 0.600, 540, 24, [[(-0.0265, 0.575), (-0.0520, 0.334), (0.000, 0.2790), (0.0520, 0.334), (0.0265, 0.575)]]),
    "flap": (0.030, 0.170, 0.330, 0.560, 24, 420, [[(0.0600, 0.545), (0.0925, 0.3870), (0.160, 0.3730), (0.168, 0.392), (0.150, 0.420), (0.135, 0.470), (0.110, 0.510)]]),
}, middle=303, soles=986, metre=0.00115)
F.trunk([(0.560, 0.106, 0.092, 0.090), (0.610, 0.092, 0.082, 0.078), (0.650, 0.074, 0.069, 0.064), (0.700, 0.081, 0.078, 0.067), (0.750, 0.090, 0.083, 0.073), (0.785, 0.088, 0.073, 0.073), (0.808, 0.070, 0.054, 0.061), (0.826, 0.042, 0.036, 0.040), (0.856, 0.030, 0.026, 0.030)])
F.cuirass(0.700, 0.824, "Skin", rows=8, count=28)
halter(F, front=((0.824, 0.036), (0.812, 0.043), (0.792, 0.058), (0.772, 0.075), (0.752, 0.086)), back=((0.824, 0.036), (0.806, 0.050), (0.778, 0.064), (0.752, 0.080)), rows=7)
print_on(F, "top", maps["top"], where=lambda c: c[:, 2] > 0)
print_on(F, "top_low", maps["top"], where=lambda c: c[:, 2] > 0.012)
G = collar(F, [(0.0395, 0.0425, 0.0405, 0.8560, -0.024), (0.0410, 0.0440, 0.0415, 0.8400, -0.022), (0.0490, 0.0520, 0.0470, 0.8180, -0.019)], "Cloth", trim=("Gold", 0.0085, 0.0046), slit=2.5, count=27, deep=0.013)
F.add("collar_foot", "chest", "Gold", *sweep(G[-1] + unit((G[-1] - G[-1].mean(0)) * [1, 0, 1]) * 0.0010, RIDGE * [0.0056, 0.0056], unit((G[-1] - G[-1].mean(0)) * [1, 0, 1])))
for s in (1, -1):  # a curl on each side of the opening
    m = lambda u, v: (lambda p: p + unit((p - G.mean((0, 1))) * [1, 0, 1]) * 0.0006)(at(G, u, v))
    us = [0.035, 0.075, 0.105, 0.085, 0.060]
    p = np.array([m(u if s > 0 else 1 - u, v) for u, v in zip(us, (0.62, 0.64, 0.40, 0.22, 0.36))])
    F.add("collar_curl", "chest", "Gold", *sweep(spline(p, np.linspace(0, 1, 9)), half_round(0.0042, 0.0026, 3), unit((p.mean(0) - G.mean((0, 1))) * [1, 0, 1])))
for x, y, w, h in ((0.0, 0.7890, 0.0085, 0.0135), (0.0235, 0.8000, 0.0068, 0.0100), (-0.0235, 0.8000, 0.0068, 0.0100)):
    a = np.linspace(-1.2, 1.2, 60)
    p, nn = F.T.on(np.full(60, y), a, 0.0060)
    i = int(np.abs(p[:, 0] - x).argmin())
    F.gem("ruby", "chest", "Ruby", p[i], nn[i], v3(0, 1, 0), w, h, 0.0060, setting="Gold", setting_w=0.0040)
# Belt: two bands, the sun, coins on a chain.
F.trunk_band("belt_ground", 0.6400, 0, 360, "Dark", 0.026, 0.0040, 0.005, 24, closed=True)
for y in (0.6560, 0.6250):
    F.trunk_band("belt", y, 0, 360, "Gold", 0.0098, 0.0075, 0.006, 26, closed=True)
c = F.T.on(np.array([0.6330]), np.array([0.0]), 0.017)[0][0]
sun(F, c, v3(0, 0, 1), v3(0, 1, 0), 0.0265, [(30 * i, .058 if i % 3 == 0 else .052, .0125, 0) for i in range(12)])
for s in (1, -1):
    q = np.radians(np.linspace(20, 165, 40)) * s
    y = 0.6080 - 0.007 * np.abs(np.sin(np.linspace(0, 3 * np.pi, 40)))
    p, nn = F.T.on(y, q, 0.016)
    chain_of(F, p, r=0.0070, region="torso")
    coins(F, p, nn, (0.10, 0.32, 0.72, 0.92))

# ---------------------------------------------------------------- skirt
HEM = lambda q: 0.372 - 0.050 * np.abs(np.sin(q)) ** 2.0
for s in (1, -1):
    q = np.radians(np.linspace(24, 156, 17)) * s
    rows = []
    for v in np.linspace(0, 1, 9):
        wave = 0.007 * v * np.cos(5 * (np.abs(q) - np.pi / 2)) * np.sin(np.linspace(0, np.pi, 17))
        rows.append(np.stack([(0.093 + 0.120 * v ** 0.72 + wave) * np.sin(q), 0.606 + (HEM(q) - 0.606) * v, (0.084 + 0.062 * v ** 0.65 + wave) * np.cos(q)], -1))
    rows = np.array(rows)
    F.cloth("skirt", "gown:skirt", "Cloth", rows, 0.0055, 75, (0, 0.45, 0), ("Gold", "blr", 0.0130, 0.0056))
    nn = surface_normals(rows, (0, 0.45, 0))
    u = np.linspace(0.065, 0.935, 46)  # a fine wave above the hem
    p = np.array([at(rows, a, 0.885 + 0.016 * math.sin(i * 1.45)) for i, a in enumerate(u)])
    F.add("skirt_wave", "gown:skirt", "Gold", *sweep(p, RIDGE * [0.0026, 0.0022], np.array([at(nn, a, 0.885) for a in u]), crease=80))
print_on(F, "skirt", maps["flap"], mirror=True)
for z, nm, low in ((1, "panel", 0.262), (-1, "panel_back", 0.250)):
    ys = np.array([0.612, 0.520, 0.420, low + 0.062])
    xs = np.interp(ys, [0.32, 0.60], [0.0665, 0.0260])
    zs = np.interp(ys, [0.30, 0.45, 0.61], [0.146, 0.129, 0.088]) * (1 if z > 0 else 0.96)
    left, right = ([(x * k, y, w * z) for x, y, w in zip(xs, ys, zs)] for k in (1, -1))
    P_ = panel(F, nm, "gown:skirt", "Cloth", left, right, bulge=0.004, trim=("Gold", "blr", 0.0120, 0.0056), nu=9 if z > 0 else 5, nv=10 if z > 0 else 7, center=(0, 0.42, 0), point=0.062)
    print_on(F, nm, maps["panel"])

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    bare_arm(F, s, r=(0.0400, 0.0290, 0.0300, 0.0250))
    bell_sleeve(F, s, r=(0.0400, 0.0450, 0.0700, 0.0960), mat="Pink", inner="Inner", to=0.76, sag=0.066, cuff=("Gold", 0.0075, 0.0045), band=("Gold", 0.0060, 0.0040, 0.0400), tris=460)
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fa = unit(el - sh), unit(wr - el)
    cut = sh + (el - sh) * 0.60
    parts = [p for p in F.M.parts if p["name"] == "sleeve" and p["mat"] == "Pink"]
    keep = ((parts[-1]["P"].mean(1) - cut) @ ua) > 0
    for k in ("P", "N", "uv", "col", "share"):
        if parts[-1][k] is not None:
            parts[-1][k] = parts[-1][k][keep]
    # The gathered top of the sleeve: a clean ring from below the band over the ragged edge of the cut.
    fr = unit(v3(0, 0, 1) - ua * ua[2])
    ot = np.cross(ua, fr)
    q = np.linspace(0, 2 * np.pi, 12, endpoint=False)[:, None]
    F.tube("sleeve_top", "sleeve", "Pink", np.array([sh + (el - sh) * g + (ot * np.sin(q) + fr * np.cos(q)) * r for g, r in ((0.47, 0.0385), (0.585, 0.0405), (0.67, 0.0470), (0.86, 0.0445))]), 75, side=t)
    engraved_band(F, sh + (el - sh) * 0.47, ua, 0.0425, 0.0400, region="sleeve", zigs=8, sides=20, side=t)
    engraved_band(F, el + (wr - el) * 0.84, fa, 0.0315, 0.0290, region="farm", zigs=7, sides=18, side=t)
    # Scrolls between the two borders of the sleeve.
    L, r = np.linalg.norm(wr - el) * 0.76, (0.0440, 0.0700, 0.0960)
    down = unit(v3(0, -1, 0) + fa * fa[1])
    y = np.cross(fa, down)
    a = np.linspace(0, 2 * np.pi, 66, endpoint=False)
    back = 0.0215 + 0.0085 * np.sin(a * 11)
    o = down * np.cos(a)[:, None] + y * np.sin(a)[:, None]
    p = el + fa * (L - back)[:, None] + down * (0.066 * smoothstep(0, L, L - back))[:, None] + o * (np.interp(L - back, [0, L * 0.5, L], r) + 0.0008)[:, None]
    F.add("sleeve_wave", "farm", "Gold", *sweep(p, RIDGE * [0.0032, 0.0028], o, closed=True, crease=80), side=t)
F.fist(-1, "Skin", 0.92, uv=0.004, tris=620, tint=(0.72, 0.56, 0.50))
keep = F.bones["weapon"], F.table["weapon"]
el, wr, fa = F.forearm_frame(1)[:3]
y = unit(v3(-0.75, 0.1, 0.65) - fa * (v3(-0.75, 0.1, 0.65) @ fa))
F.bones["weapon"] = (wr, np.stack([np.cross(y, fa), y, fa], 1))
open_hand(F, 1, "Skin", 0.92, tris=580, nails="Ruby")
F.bones["weapon"] = keep[0]

# ---------------------------------------------------------------- legs
F.trousers("Cloth", hip_r=(0.084, 0.120, 0.066), r=(0.052, 0.046, 0.046, 0.046), folds=0.0, tris=420, puff=0.0, to=0.10)
leave_away(F, "trousers", lambda c: c[:, 1] < 0.395)
for s in (1, -1):
    t = TAG[s]
    hp, kn, an = F.j("thigh_" + t), F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    rows = []
    # One soft piece from the thigh to the ankle, so that a bent knee does not break it.
    for b, r in ((0.470, 0.0500), (0.430, 0.0610), (0.395, 0.0725), (0.365, 0.0810), (0.335, 0.0900), (0.305, 0.0980), (0.270, 0.1035), (0.232, 0.0960), (0.196, 0.0720), (0.166, 0.0500)):
        far, k = (an, (b - an[1]) / (kn[1] - an[1])) if b <= kn[1] else (hp, (b - hp[1]) / (kn[1] - hp[1]))
        c = far + (kn - far) * k
        fold = 1 + 0.045 * np.cos(ph * 6 + 0.4 * s) * float(np.interp(b, [0.166, 0.21, 0.30, 0.40], [1.6, 1.3, 0.7, 0]))
        rows.append(np.stack([c[0] + np.sin(ph) * r * fold, 0 * ph + b, c[2] + np.cos(ph) * r * fold], -1))
    F.tube("puff", "leg", "Cloth", np.array(rows), 75, side=t)
    clog(F, s, tris=330)
    F.boot_cuff(s, 0.172, 0.140, 0.0560, 0.0560, mat="Gold", name="anklet", thick=0.008, count=18)
    F.boot_cuff(s, 0.143, 0.114, 0.0590, 0.0600, mat="Gold", name="anklet", thick=0.008, count=18)

# The flaps always cover the outside of the thighs: without it nothing can push through them in a deep lunge.
for nm in ("trousers", "puff"):
    leave_away(F, nm, lambda c: (c[:, 1] > 0.400) & (np.abs(c[:, 0]) > 0.100) & (np.abs(c[:, 0]) > 1.1 * np.abs(c[:, 2])))

sabre(F)
F.save()
