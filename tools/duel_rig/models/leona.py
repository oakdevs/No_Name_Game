"""Leona, the sword lord: wild dark hair with a golden laurel, studded green cuirass, silver shoulder guard, lion cloak, greatsword."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_cloak import cape_picture, drape, field_texture, short_sleeve
from parts_finery import buckle, small_leaf
from parts_greatsword import greatsword
from parts_hair import Mane, plait
from parts_props import tassel, turned_piece
from parts_robe import collar, leave_away
from parts_woman import lady

SKELETON = {
    "hip": (0.068, 0.555, 0.000), "knee": (0.092, 0.340, 0.006), "ankle": (0.124, 0.105, -0.012),
    "shoulder": (0.114, 0.800, -0.012), "elbow": (0.176, 0.672, -0.022), "hand": (0.246, 0.524, 0.020),
    "neck": (0, 0.911, -0.030), "waist": 0.640,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.560, "base": 0.120},
    "cape": [(0.095, 0.790, -0.085), (0.140, 0.570, -0.130), (0.235, 0.215, -0.165)],
    "chains": {"hairbraid0": ("head", 4, [(0.070, 0.945, 0.005), (0.072, 0.880, 0.040), (0.072, 0.790, 0.090)])},
}
F = Fighter("leona", SKELETON, {
    "Skin": painted("leona_face.png", 0.60, 0.17, faces=4), "Hair": painted("leona_hair.png", 0.55, 0.08),
    "Green": matte("#28301f", 0.72), "Cloak": matte("#f29a0c", 0.80, glow=0.05), "Lion": painted("leona_lion.png", 0.75, 0.10),
    "Steel": metal("#c5c0c9", 0.30), "Gold": GOLD, "Shirt": matte("#ecdcc2", 0.84), "Breeches": matte("#51363a", 0.84),
    "Leather": matte("#5c3a30", 0.60), "Glove": matte("#5a3a36", 0.64), "Boot": matte("#694339", 0.58), "Sole": matte("#5b3a31", 0.72),
})

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width.
FACE = ((0.7735, 0.0080), (0.7800, 0.0250), (0.7900, 0.0360), (0.8000, 0.0440), (0.8100, 0.0520), (0.8200, 0.0580), (0.8300, 0.0615), (0.8450, 0.0660), (0.8600, 0.0690), (0.8800, 0.0705), (0.9000, 0.0705), (0.9200, 0.0680), (0.9500, 0.0600))
H = F.head(scale=0.80, **lady(FACE))
drawn_face(H, "leona_face.png", "faces_leona.png", marks=(219, 381, 497.5), outline=FACE, gain=0.94, warm=1.18, rose=0.30, hide=[
    [(-0.10, 0.975), (-0.022, 0.975), (-0.026, 0.930), (-0.022, 0.916), (-0.008, 0.9045), (-0.010, 0.9000), (-0.030, 0.9080), (-0.045, 0.9200), (-0.052, 0.9240), (-0.062, 0.926), (-0.10, 0.920)],  # forelock
    [(-0.018, 0.975), (-0.018, 0.930), (-0.009, 0.915), (-0.004, 0.919), (-0.005, 0.940), (0.004, 0.955), (0.018, 0.950), (0.026, 0.955), (0.040, 0.950), (0.033, 0.928), (0.038, 0.922), (0.052, 0.940), (0.060, 0.975)],
    [(-0.10, 0.890), (-0.0725, 0.888), (-0.068, 0.868), (-0.050, 0.850), (-0.052, 0.843), (-0.072, 0.845), (-0.10, 0.845)],
    [(0.10, 0.890), (0.0720, 0.888), (0.069, 0.868), (0.056, 0.850), (0.056, 0.843), (0.072, 0.845), (0.10, 0.845)]])
H.build(2000, hide=lambda c: (c[:, 1] > 0.957 - 0.30 * np.maximum(0.05 - c[:, 2], 0)) | ((c[:, 2] < -0.040) & (c[:, 1] > 0.80)))
C1, C2 = ("#0f120e", "#2b2f27", "#6a7064", "#363b31"), ("#0c0e0b", "#23271f", "#565c50", "#2e332a")
ribbons(F.picture("leona_hair.png"), [C1, C2, C1, C2, C1, C2, C1[:3] + ("#4a5045",), C2[:3] + ("#40463b",)], shine=0.62)

H.hair_cap(tint=0.8, uv=(0.06, 0.30), cut=(0.955, 0.066, 0.76, 0.65), radii=(0.104, 0.112, 0.112), center=(0, 0.920, -0.026))
M = Mane(H, seed=9)
rng = np.random.default_rng(3)
PLAIN, TIPS = (0, 1, 2, 3, 4, 5), (6, 7)
C = dict(steps=13, sides=5, root=0.6, belly=0.42, point=1.8)
T_ = dict(steps=16, sides=5, normals=v3(-0.15, 0.45, 1), root=0.7, belly=0.45, point=1.7)
U_ = {**T_, "normals": v3(0.15, 0.45, 1)}
for w, tip, way in (
        # From a point above her left brow to her right: three big locks that end in hooks, the forelock, wisps.
        (.0230, 0, ((.020, .952, .002), (.016, .985, .018), (-.008, 1.002, .026), (-.036, .985, .026), (-.045, .950, .022), (-.034, .922, .018), (-.012, .904, .010))),
        (.0240, 0, ((.024, .960, .002), (.010, 1.004, .022), (-.034, 1.004, .030), (-.066, .966, .028), (-.085, .925, None, .050), (-.112, .897, None, .044), (-.140, .893, None, .036), (-.153, .910, None, .034))),
        (.0230, 1, ((.028, .968, .004), (.014, 1.016, .024), (-.034, 1.026, .036), (-.080, 1.006, None, .044), (-.112, .998, None, .034), (-.140, 1.008, None, .028), (-.137, 1.030, None, .028))),
        (.0230, 1, ((.032, .976, .004), (.026, 1.032, .026), (-.016, 1.056, .034), (-.056, 1.046, None, .010), (-.084, 1.038, None, .006), (-.102, 1.046, None, .004), (-.098, 1.066, None, .004))),
        (.0200, 1, ((-.060, .985, .010), (-.098, .966, None, .020), (-.134, .955, None, .012), (-.162, .964, None, .008), (-.170, .985, None, .008))),
        (.0060, 0, ((.006, .957, .002), (-.006, .953, .007), (-.0125, .940, .007), (-.008, .918, .003))),
        (.0060, 0, ((.040, .955, .002), (.049, .948, .006), (.048, .937, .006), (.038, .926, .003))),
        # To her left.
        (.0230, 0, ((.024, .952, .002), (.042, .974, .016), (.062, .950, .022), (.082, .915, None, .046), (.110, .895, None, .036), (.134, .880, None, .030), (.136, .862, None, .030))),
        (.0210, 1, ((.028, .960, .002), (.052, .988, .018), (.082, .970, None, .040), (.104, .938, None, .030), (.124, .930, None, .024), (.140, .940, None, .022), (.140, .952, None, .022))),
        (.0220, 0, ((.032, .970, .004), (.062, 1.004, .018), (.092, .990, None, .010), (.112, .962, None, .004), (.116, .930, None, .004))),
        (.0180, 1, ((.034, .985, .004), (.060, 1.008, .012), (.073, 1.034, None, .012), (.060, 1.060, None, .010), (.020, 1.066, None, .008))),
        (.0240, 0, ((.036, .985, .008), (.080, 1.016, None, -.016), (.112, .988, None, -.026), (.124, .945, None, -.030), (.118, .900, None, -.030))),
        (.0150, 0, ((-.044, .972, .012), (-.063, .946, .016), (-.075, .918, .016), (-.088, .893, None, .044))),
        # Beside the cheeks, down to the jaw.
        (.0130, 0, ((-.070, .910, .006), (-.078, .885, .010), (-.076, .864, .010), (-.054, .847, .006))),
        (.0120, 0, ((.070, .915, .006), (.080, .888, .010), (.077, .864, .010), (.059, .847, .006))),
        (.0190, 0, ((-.084, .905, None, .024), (-.104, .872, None, .024), (-.104, .840, None, .024), (-.070, .809, None, .034))),
        (.0220, 0, ((-.088, .900, None, .004), (-.130, .872, None, .004), (-.152, .845, None, .002), (-.134, .802, None, .006))),
        (.0200, 0, ((-.088, .880, None, -.020), (-.112, .840, None, -.016), (-.114, .795, None, -.012), (-.084, .770, None, -.006))),
        (.0190, 0, ((-.080, .860, None, -.030), (-.082, .815, None, -.026), (-.058, .772, None, -.018))),
        (.0170, 0, ((-.066, .845, None, -.044), (-.062, .800, None, -.040), (-.040, .770, None, -.032))),
        (.0200, 0, ((.088, .905, None, .000), (.118, .880, None, .000), (.124, .845, None, .000), (.096, .802, None, .006))),
        (.0190, 0, ((.084, .880, None, -.022), (.100, .835, None, -.018), (.090, .795, None, -.014), (.048, .772, None, -.012))),
        (.0170, 0, ((.066, .845, None, -.044), (.060, .800, None, -.040), (.038, .770, None, -.032)))):
    M.front(way, w, w * 0.62, strip=TIPS if tip else PLAIN, **(T_ if way[-1][0] < 0.01 else U_) if tip else {**C, **(dict(normals=unit(v3(3.2 * way[-1][0], 0.30, 1))) if w > .015 and abs(way[-1][0]) > .06 else {})})
# The back: three layers of locks combed from the crown; their tips turn outwards, away from the middle.
for lay, row in enumerate((((100, .806), (124, .788), (150, .776), (178, .772), (206, .776), (234, .788), (260, .806)),
                           ((98, .862), (126, .840), (156, .826), (188, .824), (220, .834), (246, .850), (266, .868)),
                           ((106, .925), (136, .905), (166, .895), (198, .897), (230, .908), (256, .928)))):
    for i, (az, y) in enumerate(row):
        s = -1 if az < 178 else 1
        side = min(1, abs(az - 180) / 80)  # wide at the sides, flatter behind
        r = (0.098, 0.120, 0.134)[lay] + 0.012 * side
        y, turn = y + rng.uniform(-.006, .006), 14 + 12 * (1 - side) + rng.uniform(-3, 3)
        a0 = 180 + (az - 180) * 0.80 - s * 6
        on = lambda a, h, q: v3(math.sin(D(a)) * q, h, math.cos(D(a)) * q - 0.020)
        path = [H.point(a0, (34, 56, 76)[lay], .008), H.point(180 + (az - 180) * 0.92 - s * 5, (8, 20, 44)[lay], (.030, .036, .036)[lay]),
                on(az - s * 4, y + 0.052, r + 0.004), on(az + s * turn * 0.25, y + 0.010, r + 0.004), on(az + s * turn * 0.90, y - 0.002, r + 0.014), on(az + s * turn * 1.7, y + 0.010, r + 0.030), on(az + s * turn * 2.3, y + 0.034, r + 0.040)]
        n = unit(v3(math.sin(D(az)), 0.35, math.cos(D(az))))
        M.raw(path, 0.034 - 0.004 * (lay == 0), 0.020, strip=PLAIN, steps=11, sides=5, root=0.6, belly=0.36, point=1.35, normals=n)
M.body([(0.900, 0.088, 0.092), (0.850, 0.088, 0.096), (0.805, 0.078, 0.088), (0.780, 0.070, 0.078)], arc=(80, 280), tint=0.6, count=12)
# The crown, combed back from the point above the brow.
for az, el, w in ((-62, 66, .024), (-24, 80, .024), (150, 78, .024), (74, 62, .024)):
    M.raw([H.point(18, 52, .002), H.point(20 + (az - 20) * 0.3, 78, .024), H.point(az, el, .036), H.point(az, el - 34, .034), H.point(az, el - 52, .038)], w, w * 0.6, strip=PLAIN, steps=10, sides=5, root=0.5, belly=0.45, point=1.8)
M.raw([v3(.058, .990, .052), v3(.080, .957, .044), v3(.091, .925, .032), v3(.090, .890, .022)], .0360, .0170, steps=7, sides=4, root=0.7, belly=0.4, point=2.5, normals=unit(v3(1, 0.1, 0.4)))  # over the temple
M.done()

# Thin braid in front of her left ear, with a golden tassel.
on_braid = (H.local(v3(0, 0.945, 0))[1], H.local(v3(0, 0.900, 0))[1])
way = [v3(.084, .892, .020), v3(.083, .850, .030), v3(.080, .815, .040), v3(.077, .778, .056)]
plait(H, way, 0.0185, count=4, region="dyn:hairbraid0", fall=on_braid, taper=0.86, tail=0, strip=PLAIN, steps=6, sides=6, front=(0.5, 0, 1))
c, d = H.place(v3(.0765, .7785, .056)), unit(v3(0, -1, 0.14))
turned_piece(F, "tassel_knob", "dyn:hairbraid0", "Gold", [(0.004, 0), (0.0095, 0.002), (0.0125, 0.008), (0.0100, 0.0155), (0.0060, 0.018)], c, d, 12, crease=60)
tassel(F, "tassel", "dyn:hairbraid0", "Gold", c + d * 0.015, d, 0.052, 0.0165)

# Laurel over the right temple: a stem with four pairs of leaves, on top of the hair.
def on_hair(x, y):
    q = M_top[np.argmin((M_top[:, 0] - x) ** 2 + (M_top[:, 1] - y) ** 2 - 0.35 * np.maximum(M_top[:, 2], 0) ** 2)]
    return v3(x, y, q[2])


M_top = np.concatenate([p["P"].reshape(-1, 3) for p in F.M.parts if p["name"] == "hair"])
M_top = np.array([H.local(q) for q in M_top[M_top[:, 2] > 0]])
STEM = [(-.116, .900), (-.104, .928), (-.086, .957), (-.064, .985)]
xy = spline(np.array(STEM), np.linspace(0, 1, 9))
z = np.array([on_hair(*q)[2] for q in xy])
z = np.maximum(np.interp(np.arange(9), [0, 8], [z[:3].max(), z[-3:].max()]), 0) + 0.010
stem = np.column_stack([xy, z])
n = unit(v3(-0.55, 0.30, 1))
F.add("laurel_stem", "head", "Gold", *sweep(H.place(stem), round_profile(5) * 0.0024, n), ao=0.5)
for t, s, ln, turn in ((0.10, 1, .040, 52), (0.10, -1, .040, -30), (0.34, 1, .044, 48), (0.34, -1, .043, -30), (0.60, 1, .046, 42), (0.60, -1, .044, -28), (0.90, 1, .044, 36), (0.96, -1, .040, -4)):
    e = (t * 8, min(int(t * 8), 7))
    p = stem[e[1]] + (stem[e[1] + 1] - stem[e[1]]) * (e[0] - e[1])
    d = rot(n, -turn) @ unit(stem[min(e[1] + 1, 8)] - stem[max(e[1] - 1, 0)])
    small_leaf(F, H.place(p + n * 0.001), d + n * 0.12, n, ln * 0.8, 0.0092 * 0.8, region="head", bend=-0.10 * np.sign(turn), name="laurel", ao=0.5)

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.110, 0.092, 0.092), (0.560, 0.098, 0.082, 0.082), (0.640, 0.075, 0.066, 0.064), (0.710, 0.084, 0.080, 0.072), (0.765, 0.093, 0.084, 0.080), (0.820, 0.084, 0.060, 0.070), (0.860, 0.050, 0.044, 0.046)])
F.cuirass(0.585, 0.858, "Green", rows=9, count=28)
HALF = ([0.585, 0.640, 0.700, 0.760, 0.800], [50, 47, 46, 45, 48])
y = np.linspace(0.800, 0.585, 10)
Q = np.array([F.T.on(np.full(11, b), np.radians(np.linspace(-w, w, 11)), 0.0050)[0] for b, w in zip(y, np.interp(y, *HALF))])
F.plate("front", "torso", Q, "Green", (0, 0.70, 0), 0.005, trim=("Gold", "lr", 0.0085, 0.0044))
for b in np.linspace(0.780, 0.610, 6):
    for a in (-22, 1, 24):
        p, n = F.T.on(np.array([b]), np.radians([float(a)]), 0.0050)
        F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0070, 0.0056, 7, 2))
for i, b in enumerate((0.644, 0.588)):  # two belts that end at the front
    for s in (1, -1):
        q = np.linspace(48, 182, 11) * s
        p, n = F.T.on(np.full(11, b + 0.004 * i), np.radians(q), 0.0040 + 0.004 * i)
        F.add("side_belt", "torso", "Leather", *sweep(p, bar(0.0290, 0.0068, 0.3), n, crease=42))
    p, n = F.T.on(np.array([b]), np.radians([-66.0]), 0.0105 + 0.004 * i)
    buckle(F, p[0], n[0], np.cross(n[0], v3(0, 1, 0)), (0.0205, 0.0180), wire=0.0072)
    p, n = F.T.on(np.array([b]), np.radians([68.0]), 0.0105 + 0.004 * i)
    F.add("belt_stud", "torso", "Gold", *dome(p[0], n[0], 0.0036, 0.0030, 6, 2))
# Skirt of the tunic: the front panel hangs lower than the sides.
for s in (1, -1):
    F.skirt("skirt", 0.600, 0.506, (0.096, 0.082), (0.136, 0.112), "Green", folds=4, fold=0.003, region="robe", nu=10, nv=4, a0=50 if s > 0 else -181, a1=181 if s > 0 else -50, trim=("Gold", "b", 0.0100, 0.0044))
G = F.skirt("skirt_front", 0.592, 0.468, (0.0935, 0.0835), (0.1200, 0.1220), "Green", folds=0, fold=0.0, region="robe", nu=13, nv=6, a0=-48, a1=48, trim=("Gold", "blr", 0.0100, 0.0044))
n = surface_normals(G, (0, 0.5, 0))
for v in (0.12, 0.42, 0.72):
    for u in (0.27, 0.5, 0.73):
        F.add("stud", "robe", "Gold", *dome(at(G, u, v), at(n, u, v), 0.0070, 0.0056, 7, 2))
collar(F, [(0.055, 0.055, 0.052, 0.875, -0.024), (0.053, 0.054, 0.051, 0.862, -0.022), (0.056, 0.058, 0.053, 0.846, -0.020), (0.064, 0.066, 0.060, 0.826, -0.018)], "Green", slit=2.5, count=25, trim=("Gold", 0.0075, 0.0042))
for s in (1, -1):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0.0165 * s, 0.857, 0.0315), v3(0.25 * s, 0, 1), 0.0050, 0.0042, 8, 2))

# ---------------------------------------------------------------- cloak
G = drape(F, [(-96, (.058, .864), (.112, .836), .006), (-75, (.060, .864), (.112, .838), .010), (-40, (.070, .858), (.104, .824), .010), (0, (.082, .838), (.114, .792), .008), (24, (.100, .815), (.122, .772), .005), (45, (.086, .846), (.138, .738), .016),
              (70, (.080, .860), (.188, .728), .024), (92, (.076, .864), (.206, .718), .026), (125, (.076, .862), (.182, .700), .022), (155, (.076, .856), (.136, .700), .014), (180, (.078, .848), (.130, .694), .016), (215, (.076, .852), (.122, .722), .014), (252, (.074, .864), (.124, .800), .014)],
          folds=3, depth=0.019, nu=42, per=4, hem=0.0060, sway=0.22)
c, nn = v3(0.052, 0.793, 0.0985), unit(v3(0.40, 0.18, 1))
F.disc("clasp", "capelet", "Gold", c, nn, 0.0255, 0.0080, ring="Gold")
for turn, ln in ((0, .030), (42, .026), (-42, .026)):
    small_leaf(F, c + nn * 0.0100 - v3(0, 0.012, 0), rot(nn, turn) @ v3(0, 1, 0), nn, ln, 0.0062)
G = F.cape("Cloak", width=(0.100, 0.165, 0.242), wrap=(60, 74, 84), depth=(0.050, 0.080, 0.132), z=(-0.058, -0.070, -0.084), hem=0.215, top=0.792, folds=5, fold=0.026, wave=0.010, nu=25, shade=0.40)
field_texture(F.picture("drawn/lion_leona.png"), F.picture("leona_lion.png"), "#5a2c1c", [(24, 0), (18, 80), (17, 120), (22, 190), (52, 245), (82, 280), (178, 280), (198, 240), (206, 200), (206, 125), (204, 108), (198, 88), (182, 62), (178, 0)], light=1.02)
cape_picture(F, G, "Lion", [(0.738, 0.080), (0.660, 0.100), (0.550, 0.108), (0.480, 0.103), (0.420, 0.080), (0.360, 0.045), (0.297, 0.0)], (-0.129, 0.119, 0.401, 0.703), off=(0.0030, 0.0062), nu=13)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Skin", r=(0.036, 0.034, 0.034, 0.028), wrinkles=0, tris=220, to=0.72, uv=0.004)
    short_sleeve(F, s, r=(0.040, 0.0480), to=0.80, roll=0.0105)
    F.vambrace(s, r=(0.0445, 0.0415, 0.0360, 0.0340), start=0.34, end=0.88, crest=0.0, notch=0.0, trims=(("Glove", 0.0170, 0.0080), None), mat="Glove", count=20, rows=5)
    F.fist(s, "Glove", 1.0, tint=(0.70, 0.62, 0.60), tris=740, second=True)
# Three silver plates over the right shoulder, the upper one with a branch in relief.
low = F.shoulder_plate("lame", -1, [(0.056, -0.034), (0.066, -0.062), (0.074, -0.092)], (-108, 108), region="lame", nv=4, trim=("Gold", "lbr", 0.0115, 0.0052))
mid = F.shoulder_plate("lame", -1, [(0.058, 0.004), (0.071, -0.026), (0.080, -0.058)], (-114, 114), region="lame", nv=4, trim=("Gold", "lbr", 0.0120, 0.0054))
top = F.shoulder_plate("pauldron", -1, [(0.001, 0.054), (0.042, 0.047), (0.070, 0.022), (0.084, -0.020)], (-128, 128), closed=True, trim=("Gold", "b", 0.0150, 0.0064), rivets=[(0.10, 0.70, 0.0058), (0.90, 0.70, 0.0058)])
for g, reg, v, us in ((top, "pauldron", 0.66, np.linspace(0.30, 0.70, 5)), (mid, "lame", 0.46, np.linspace(0.38, 0.62, 3)), (low, "lame", 0.46, np.linspace(0.40, 0.60, 3))):
    g = np.asarray(g[0] if isinstance(g, tuple) else g)
    n = surface_normals(g, F.j("uarm_r"))
    p = np.array([at(g, u, v) for u in us])
    m = np.array([at(n, u, v) for u in us])
    F.add("relief", reg, "Gold", *sweep(p + m * 0.0006, half_round(0.0040, 0.0030, 4), m), side="r")
    d = unit(np.gradient(p, axis=0))
    k = 1.0 if reg == "pauldron" else 0.74
    for i in range(len(us)):
        for q in (1, -1):
            small_leaf(F, p[i] + m[i] * 0.0014, rot(m[i], 46 * q) @ d[i], m[i], 0.0280 * k, 0.0066 * k, region=reg, name="relief", side="r")
    small_leaf(F, p[-1] + m[-1] * 0.0014, d[-1], m[-1], 0.0280 * k, 0.0066 * k, region=reg, name="relief", side="r")
leave_away(F, "sleeve", lambda c: c[:, 1] > 0.745)  # inside the shirt
leave_away(F, "short_sleeve", lambda c: (c[:, 1] > 0.735) & (c[:, 0] > 0))  # below the cloak

# ---------------------------------------------------------------- legs
F.trousers("Breeches", hip_r=(0.092, 0.058, 0.078), r=(0.058, 0.067, 0.066, 0.060), folds=0.0065, tris=860, puff=0.0, to=0.56)
for s in (1, -1):
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    G = np.array([np.stack([c[0] + np.sin(ph) * r, 0 * ph + b + 0.009 * np.sin(2 * ph + s) * (b > .23) + 0.004 * np.sin(5 * ph), c[2] + np.cos(ph) * r], -1) for b, r in ((0.330, 0.058), (0.304, 0.0690), (0.280, 0.0745), (0.254, 0.0755), (0.222, 0.064)) for c in [an + (kn - an) * (b - an[1]) / (kn[1] - an[1])]])
    F.tube("puff", "shin", "Breeches", G, 75, side=t)
    F.boot(s, (1.30, 1.12, 1.02), toe=None, shaft=0.0, tris=530)
    F.boot_cuff(s, 0.230, 0.166, 0.0765, 0.0790, thick=0.010, name="boot_cuff")
    F.boot_cuff(s, 0.172, 0.112, 0.0610, 0.0620, name="boot_shaft")
    F.boot_cuff(s, 0.114, 0.094, 0.0640, 0.0710, name="boot_fold")
    F.boot_cuff(s, 0.158, 0.130, 0.0650, 0.0655, mat="Leather", name="boot_strap")
    m = an + (kn - an) * (0.142 - an[1]) / (kn[1] - an[1])
    n = unit(v3(0.12 * s, 0, 1))
    buckle(F, m + n * 0.0770, n, v3(0, 1, 0), (0.0265, 0.0235), region="shin", side=t, wire=0.0095)

greatsword(F)
F.save()
