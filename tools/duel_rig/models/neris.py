"""Neris, the witch: tilted hat with raven's skull and herbs, sage-grey hair in two coils, green coat with golden leaves, lantern with a green flame."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_hair import Mane
from parts_magic import open_hand, rhomb_drop
from parts_robe import bell_sleeve, collar, gown_chains, leave_away, mantle
from parts_witch import WitchHat, bird_skull, chain_of, coil, fist_round_ring, flower, hanging_lantern, lavender, long_bone, on_grid, ruffle, sprig
from parts_finery import small_leaf
from parts_woman import lady

SKELETON = {
    "hip": (0.074, 0.560, 0.000), "knee": (0.104, 0.330, 0.006), "ankle": (0.136, 0.105, -0.012),
    "shoulder": (0.108, 0.795, -0.012), "elbow": (0.168, 0.664, -0.022), "hand": (0.244, 0.526, 0.020),
    "neck": (0, 0.906, -0.028), "waist": 0.645,
    "skirt": {"follow": 1.0, "swing": 0.24},
    # The lantern hangs from the right fist by a chain of its own; the weapon's axis runs along the ring in the fist.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.060, "base": -0.060},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.620, 0.180, (0.090, 0.082), (0.232, 0.190), joints=4, bulge=0.008),
               "lantern0": ("hand_r", 3, [(-0.244, 0.526, 0.020), (-0.244, 0.390, 0.020), (-0.244, 0.200, 0.020)]),
               "hair0": ("head", 5, [(0.050, 0.865, -0.120), (0.068, 0.720, -0.160), (0.040, 0.540, -0.180)]),
               "hair2": ("head", 5, [(-0.050, 0.865, -0.120), (-0.068, 0.720, -0.160), (-0.040, 0.540, -0.180)]),
               "hair3": ("head", 5, [(0.054, 0.875, 0.015), (0.074, 0.780, 0.085), (0.080, 0.620, 0.120)]),
               "hair4": ("head", 5, [(-0.054, 0.875, 0.015), (-0.074, 0.780, 0.085), (-0.080, 0.620, 0.120)])},
}
F = Fighter("neris", SKELETON, {
    "Skin": painted("neris_face.png", 0.60, 0.17, faces=4), "Hair": painted("neris_hair.png", 0.55, 0.08),
    "Green": matte("#2b3526", 0.80), "Dark": matte("#1f271f", 0.84), "Mauve": matte("#7a4f55", 0.82), "Lace": matte("#3b2929", 0.86),
    "Gold": GOLD, "Amber": metal("#ee7806", 0.14, 0.2, glow=0.30), "Boot": matte("#4e2e25", 0.56),
    "Bone": matte("#eccdb6", 0.66), "Leaf": matte("#8a8a22", 0.72, side_colour=False), "Petal": matte("#fbefe0", 0.75), "Lavender": matte("#8f6fa3", 0.75),
    "Thread": matte("#d9952a", 0.55),
    "Flame": matte("#7dff1c", 0.40, glow=1.0),
})

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width.
FACE = ((0.7735, 0.0085), (0.7800, 0.0265), (0.7900, 0.0395), (0.8000, 0.0475), (0.8100, 0.0540), (0.8200, 0.0585), (0.8300, 0.0620), (0.8450, 0.0660), (0.8600, 0.0685), (0.8800, 0.0705), (0.9000, 0.0705), (0.9200, 0.0690), (0.9500, 0.0630))
H = F.head(scale=0.80, **lady(FACE))
drawn_face(H, "neris_face.png", "faces_neris.png", marks=(207, 395.5, 495), outline=FACE, gain=0.93, warm=1.14, rose=0.30, own=[[(0.045, 0.858), (0.061, 0.858), (0.061, 0.871), (0.045, 0.871)]], hide=[
    [(-0.10, 0.975), (-0.003, 0.975), (-0.003, 0.8755), (-0.10, 0.8755)],  # the other eye is the free one
    [(0.0600, 0.9020), (0.0680, 0.8975), (0.0685, 0.8910), (0.0635, 0.8865), (0.0650, 0.8780), (0.0680, 0.868), (0.10, 0.868), (0.10, 0.902)],
    [(0.000, 0.867), (0.0140, 0.867), (0.0110, 0.880), (0.0110, 0.890), (0.0135, 0.900), (0.0165, 0.912), (0.023, 0.935), (0.026, 0.975), (0.000, 0.975)],
    [(0.020, 0.975), (0.022, 0.930), (0.030, 0.9165), (0.038, 0.9180), (0.047, 0.9155), (0.060, 0.9095), (0.069, 0.9035), (0.10, 0.903), (0.10, 0.975)],
    [(0.10, 0.878), (0.0700, 0.878), (0.068, 0.868), (0.060, 0.858), (0.052, 0.853), (0.052, 0.846), (0.10, 0.846)],
    [(-0.10, 0.880), (-0.068, 0.880), (-0.060, 0.862), (-0.046, 0.853), (-0.045, 0.847), (-0.060, 0.846), (-0.10, 0.846)]])
H.build(2100, hide=lambda c: (c[:, 1] > 0.955 - 0.30 * (0.05 - c[:, 2])) | ((c[:, 2] < -0.040) & (c[:, 1] > 0.80)))
G1, G2 = ("#39433e", "#83918a", "#dfe8dd", "#a9b5ab"), ("#303a35", "#727f78", "#c7d2c6", "#98a59b")
ribbons(F.picture("neris_hair.png"), [G1, G2, G1, G2, G1, G2, G1, G2], shine=0.80, dark=0.85)
H.hair_cap(ears=True, tint=0.85, uv=(0.06, 0.30), cut=(0.950, 0.070, 0.76, 0.65), radii=(0.096, 0.104, 0.108), center=(0, 0.912, -0.026))
M = Mane(H, seed=6)
C = dict(steps=12, sides=5, root=0.62, belly=0.42, point=1.7)
for w, way in ((.0165, ((-.010, .985, .012), (-.018, .952, .020), (-.018, .918, .020), (-.004, .888, .018), (.012, .867, .013))),
               (.0105, ((.014, .985, .010), (.009, .950, .016), (.007, .922, .015), (.012, .893, .009))),
               (.0120, ((-.036, .985, .010), (-.044, .948, .016), (-.043, .924, .014), (-.037, .901, .008))),
               (.0135, ((-.052, .985, .010), (-.069, .945, .014), (-.073, .915, .014), (-.065, .888, .009))),
               (.0190, ((-.060, .985, .012), (-.086, .945, .018), (-.095, .905, .020), (-.085, .868, .018), (-.066, .853, .012), (-.045, .849, .007))),
               (.0220, ((-.084, .980, .010), (-.112, .935, None, .016), (-.122, .895, None, .012), (-.112, .855, None, .010), (-.094, .826, None, .014))),
               (.0140, ((-.086, .985, .012), (-.118, .942, None, .030), (-.140, .913, None, .026), (-.158, .911, None, .024))),
               (.0165, ((-.095, .970, None, .000), (-.130, .920, None, .000), (-.148, .885, None, -.002), (-.143, .842, None, .000))),
               (.0170, ((.028, .980, .012), (.050, .950, .018), (.070, .920, .018), (.087, .892, .016), (.086, .866, .014), (.072, .854, .010), (.052, .849, .006))),
               (.0200, ((.050, .980, .012), (.086, .935, .020), (.106, .895, None, .016), (.112, .862, None, .010), (.100, .830, None, .012))),
               (.0190, ((.078, .970, None, .000), (.108, .925, None, -.010), (.122, .885, None, -.014), (.114, .840, None, -.012)))):
    M.front(way, w, w * 0.66, **C)
# From the hat down to the nape and into the two coils.
for s in (1, -1):
    for az, w in ((96, .030), (120, .034), (146, .034), (170, .032)):
        M.raw([v3(math.sin(D(az * s)) * .100, .940, math.cos(D(az * s)) * .100 - .020), v3(math.sin(D(az * s)) * .114, .885, math.cos(D(az * s)) * .114 - .020), v3(math.sin(D((az * 0.6 + 44) * s)) * .118, .830, math.cos(D((az * 0.6 + 44) * s)) * .118 - .026)], w, w * 0.6, steps=8, sides=5, root=0.8, belly=0.5, point=3.0)
    # A thick roll from the ring in front round the outside to the ring behind.
    loop = [(.078, .756, .004), (.099, .768, -.030), (.109, .772, -.080), (.098, .762, -.128), (.070, .742, -.148)]
    coil(M, [v3(x * s, y, z) for x, y, z in loop], (0.011, 0.034, 0.042, 0.035, 0.011), count=9, w=0.0350, turns=0.22 * s, steps=10)
    ch = "hair3" if s > 0 else "hair4"
    # Ring in front, below it one long lock down each side of the clasps.
    S = dict(chain=ch, fall=(0.745, 0.640), sides=6, root=0.60, belly=0.30, point=2.2)
    M.raw([v3(x * s, y, z) for x, y, z in ((.080, .752, .010), (.088, .717, .044), (.116, .675, .098), (.098, .626, .136), (.062, .560, .150), (.066, .500, .152), (.106, .436, .154), (.096, .385, .156))], 0.0330, 0.0250, steps=18, normals=v3(0.35 * s, 0, 1), **S)
    M.raw([v3(x * s, y, z) for x, y, z in ((.074, .750, .014), (.076, .712, .052), (.098, .668, .102), (.080, .618, .136), (.048, .560, .148), (.054, .510, .151), (.084, .462, .152))], 0.0190, 0.0160, steps=15, normals=v3(0.15 * s, 0, 1), **S)
    # Behind: broad waves fan out below the ring, close again and cross in the middle.
    ch = "hair0" if s > 0 else "hair2"
    S = dict(chain=ch, fall=(0.720, 0.560), sides=5, root=0.45, belly=0.36, point=2.2, normals=unit(v3(0.30 * s, 0.10, -1)))
    m = -0.012 * s  # the two sides are not quite alike
    tail = ((.070, .738, -.158), (.104, .665, -.208), (.108, .590, -.236), (.058, .520, -.228), (-.004, .455, -.206), (-.036, .392, -.200), (-.018, .332, -.196), (.026, .285, -.172))
    curl = ((.070, .738, -.158), (.100, .665, -.212), (.100, .590, -.232), (.052, .522, -.222), (.014, .462, -.204), (.020, .408, -.196), (.052, .372, -.190))
    for w, step, way in ((.0420, 18, ((.074, .738, -.150), (.118, .672, -.182), (.146, .595, -.208), (.116, .520, -.204), (.066, .460, -.182), (.050, .400, -.180), (.084, .345 - .02 * s, -.188))),
                         (.0480, 20 if s > 0 else 17, tail if s > 0 else curl),
                         (.0380, 17, ((.062, .738, -.154), (.034, .665, -.196), (.014, .590, -.206), (.042, .520, -.214), (.080, .455, -.212), (.064, .400, -.194), (.026, .355, -.186))),
                         (.0300, 12, ((.078, .734, -.144), (.140, .665, -.170), (.166, .600, -.186), (.144, .545, -.194), (.166, .490, -.196)))):
        M.raw([v3(x * s, y, z) for x, y, z in way], w, w * 0.70, steps=step, **S)
    for x0, x1 in ((.010, .024), (.036, .046), (.062, .066)):  # parted at the nape, combed to the rings
        M.raw([v3(x0 * s, .925, -.128), v3(x1 * s, .845, -.140), v3((x1 * .5 + .030) * s, .790, -.146), v3(.066 * s, .738, -.150)], 0.0340, 0.0200, steps=8, sides=5, root=0.7, belly=0.4, point=3.5, normals=unit(v3(0.25 * s, 0, -1)))
M.body([(0.850, 0.080, 0.104), (0.780, 0.070, 0.112), (0.680, 0.064, 0.140), (0.560, 0.060, 0.168)], chain="hair0", arc=(110, 250), tint=0.7, count=9, fall=(0.720, 0.560))

# The hat: raised over her right eye, lower on her left and behind; the crown leans over to her left and back.
brim = lambda x, z: 0.905 - 0.275 * x - 0.45 * np.maximum(x, 0) ** 2 + np.where(z > -0.02, 0.24, 0.32) * (z + 0.020) + 0.034 * (1 - smoothstep(0.115, 0.215, np.hypot(x, z + 0.02)))
hat = WitchHat(H, brim, [(0.004, 0.940, -0.025), (0.018, 1.010, -0.042), (0.060, 1.066, -0.068), (0.120, 1.078, -0.118), (0.170, 1.040, -0.170), (0.192, 0.985, -0.205), (0.194, 0.915, -0.224)],
               (0.121, 0.115, 0.096, 0.070, 0.055, 0.036, 0.003), size=(0.300, 0.292), hole=0.118).build(rings=4, crease=0.12)
for q in M.items.values():
    for i, (P, N, uv) in enumerate(q):
        keep = ~hat.covers(P.mean(1))
        q[i] = (P[keep], N[keep], uv[keep])
M.done(hide=False)
for s in (1, -1):
    for c, d in (((.0805, .752, .012), (.10, -1, .42)), ((.070, .738, -.152), (.10, -1, -.40))):
        c, d = H.place(v3(c[0] * s, c[1], c[2])), unit(v3(d[0] * s, d[1], d[2]))
        x = unit(np.cross(d, v3(0, 0, 1)))
        a = np.linspace(0, 2 * np.pi, 14, endpoint=False)[:, None]
        o = x * np.cos(a) + np.cross(d, x) * np.sin(a)
        F.add("hair_ring", "head", "Gold", *sweep(c + o * 0.0225, half_round(0.0270, 0.0036, 4), o, closed=True, crease=60), ao=0.5)
V = lambda *q: H.place(v3(*q))
K = dict(region="head", ao=0.5)
AT = (29, 1.014)  # the skull; everything else is placed from there, as measured in the drawing
pin = lambda dx, dy, off=0.0: hat.pin(*AT, dx, dy, off)
long_bone(H, pin(-0.142, 0.030, 0.012)[0], pin(-0.070, -0.006, 0.010)[0], 0.0085)
long_bone(H, pin(-0.152, 0.000, 0.012)[0], pin(-0.074, -0.024, 0.010)[0], 0.0085)
x_ = lambda n: unit(np.cross(v3(0, 1, 0), n))
for dx, dy, ang, ln, w in ((-.050, .000, 128, .086, .0165), (-.050, .010, 158, .078, .0155), (-.056, -.012, 100, .074, .0150), (-.052, .010, 182, .060, .0140), (-.060, -.020, 74, .056, .0130), (-.036, -.012, 112, .060, .0140),
                           (.056, -.066, -34, .078, .0150), (.050, -.050, -62, .070, .0145), (.050, -.074, -12, .066, .0140)):  # degrees from straight down towards her right
    p, n = pin(dx, dy, 0.007)
    d = -x_(n) * math.sin(D(ang)) - np.cross(n, x_(n)) * math.cos(D(ang))
    small_leaf(F, H.place(p), d + n * 0.05, n, ln * 0.8, w * 0.8, 0.0050, "Leaf", name="herb", **K)
p, n = pin(-0.004, 0.004, 0.024)
n = unit(n + v3(-0.10, 0, 0.45))
along = lambda a, b: unit(b - a)
beak = unit(x_(n) * 0.52 - np.cross(n, x_(n)) * 0.86 - n * 0.16)
bird_skull(H, p, beak, n, 0.0385)
p_ = p
p, n = pin(-0.036, -0.026, 0.012)
flower(F, H.place(p), n, 0.0200, **K)
for a, b in (((-.020, -.024), (.004, -.090)), ((.052, -.030), (.086, -.074))):
    (p, n), (q, _) = pin(*a, 0.008), pin(*b, 0.008)
    lavender(F, H.place(p), H.place(q), n, buds=8, **K)
tip = p_ + beak * 0.108
def rim_at(az):
    q = v3(math.sin(D(az)) * 0.303, 0, math.cos(D(az)) * 0.295 - 0.020)
    return q + v3(0, float(brim(q[0], q[2])) - 0.002, 0)


first, rim = rim_at(44), rim_at(60)  # so far round that the loop does not hang before an eye in the duel's camera
chain_of(F, [H.place(q) for q in (tip, (tip + first) / 2 + v3(0, 0.006, 0), first, first - v3(0, 0.014, 0), (first + rim) / 2 - v3(0, 0.034, 0), rim - v3(0, 0.010, 0))], r=0.0042, **K)
chain_of(F, [H.place(q) for q in (rim, rim - v3(0, 0.034, 0))], r=0.0042, **K)
rhomb_drop(F, H.place(rim - v3(0, 0.034, 0)), v3(0.6, 0, 1), size=(0.0125, 0.0230), gem="Amber", beads=(0.0030,), tail=0.0026, almond=0.7, ao=0.5)
for s in (1, -1):
    rhomb_drop(F, V(0.0715 * s, 0.846, 0.024), v3(0.45 * s, 0, 1), size=(0.0098, 0.0200), gem="Amber", beads=(0.0036,), tail=0.0024, almond=0.7, ao=0.5)

# ---------------------------------------------------------------- body
F.trunk([(0.540, 0.116, 0.098, 0.098), (0.600, 0.092, 0.082, 0.078), (0.650, 0.069, 0.063, 0.060), (0.710, 0.081, 0.080, 0.070), (0.765, 0.091, 0.083, 0.077), (0.815, 0.080, 0.058, 0.066), (0.858, 0.048, 0.042, 0.044)])
F.cuirass(0.755, 0.856, "Lace", rows=5, count=24)
F.cuirass(0.595, 0.762, "Green", off=0.0030, rows=6, count=24)
for s in (1, -1):  # heart-shaped upper edge and the seams beside the clasps
    q = np.linspace(0, 1, 9)
    p, m = F.T.on(np.interp(q, [0, .35, .75, 1], [0.728, 0.768, 0.778, 0.766]), np.radians(np.interp(q, [0, .35, .75, 1], [2, 14, 40, 62])) * s, 0.0040)
    F.add("bodice_edge", "torso", "Gold", *sweep(p, half_round(0.0085, 0.0042, 4), m))
    p, m = F.T.on(np.linspace(0.750, 0.632, 8), np.radians(np.linspace(20, 15, 8)) * s, 0.0036)
    F.add("bodice_seam", "torso", "Gold", *sweep(p, half_round(0.0050, 0.0026, 3), m))


def clasp(c, n, w=0.0160, h=0.0095, region="torso", flat=True):
    """Oval amber in a golden setting with a curl at each end."""
    n = unit(n)
    x = unit(np.cross(v3(0, 1, 0), n))
    y = np.cross(n, x)
    a = np.linspace(0, 2 * np.pi, 12, endpoint=False)[:, None]
    F.add("clasp_frame", region, "Gold", *sweep(c + x * np.cos(a) * w + y * np.sin(a) * h + n * 0.002, round_profile(4) * 0.0032, n, closed=True, crease=80))
    G = np.array([c + (x * np.cos(a) * w + y * np.sin(a) * h) * q + n * z for q, z in ((0.96, 0.001), (0.62, 0.0062), (0.01, 0.0082))])
    P = facing(grid_tris(G, wrap_u=True), np.broadcast_to(n, grid_tris(G, wrap_u=True).shape))
    F.add("clasp", region, "Amber", P, corner_normals(P, 60))
    for s in (1, -1):
        for u, r in ((1.42, 0.0044), (1.86, 0.0030)) if flat else ((1.42, 0.0036),):
            F.add("clasp_curl", region, "Gold", *dome(c + x * s * w * u, n, r, r * 0.8, 7, 2))
        if not flat:
            F.add("clasp_curl", region, "Gold", *dome(c + y * s * h * 1.40, n, 0.0036, 0.0030, 7, 2))


for y in (0.700, 0.659, 0.616):
    p, m = F.T.on(np.array([y]), np.array([0.0]), 0.0075)
    clasp(p[0], m[0])
top = np.sin(np.radians(np.linspace(6, 354, 37)) * 13) * 0.0042
R = collar(F, [(0.058, 0.057, 0.054, 0.873, -0.024), (0.052, 0.053, 0.050, 0.856, -0.022), (0.054, 0.056, 0.051, 0.842, -0.020), (0.064, 0.066, 0.060, 0.822, -0.018)], "Lace", trim=None, slit=1.5, count=23)
p = R[0]
F.add("collar_lace", "chest", "Lace", *sweep(p + v3(0, 1, 0) * (np.abs(np.sin(np.linspace(0, 11 * np.pi, 23))) * 0.008)[:, None], round_profile(4) * [0.0055, 0.0040], unit(p - v3(0, 0.873, -0.024)), crease=80))
clasp(v3(0, 0.815, 0.0555), v3(0, 0.35, 1), 0.0155, 0.0215, "chest", flat=False)

# ---------------------------------------------------------------- skirts, from inside to outside
BACK = lambda a: smoothstep(12, 95, np.abs(a))
cone = lambda y, d=0.0: tuple(np.array(r0) + (np.array(r1) - r0) * np.clip((0.650 - np.asarray(y)) / 0.480, 0, 1) ** 0.88 + d for r0, r1 in ((0.070, 0.236), (0.064, 0.190)))
G = F.skirt("skirt", 0.640, 0.168, (0.072, 0.066), (0.236, 0.190), "Dark", folds=11, fold=0.018, flare=0.88, region="gown:skirt", trim=("Gold", "b", 0.0190, 0.0050), nu=41, nv=6)
on = on_grid(G, (0, 0.45, 0))
u = lambda a: (a % 360) / 360


def front(q, G=G):
    """The seam of the skirt lies in the middle of the front: straight down on the ridge."""
    p = np.array([at(G, 0.0, b) for _, b in q])
    return np.stack([0 * p[:, 0], p[:, 1], p[:, 2] + 0.007], 1), np.broadcast_to(unit(v3(0, 0.28, 1)), p.shape).copy()


sprig(F, front, [(0, .915), (0, .820), (0, .660)], leaves=7, size=0.0400, w=0.0105, region="gown:skirt", spread=40, mat="Thread")
for a in (42, 128, 232, 318):
    s = 1 if a < 180 else -1
    sprig(F, on, [(u(a - 16 * s), .925), (u(a), .905), (u(a + 14 * s), .790)], leaves=6, size=0.0346, w=0.0103, region="gown:skirt", mat="Thread")
q = lambda a, y, d: (*cone(y, d), y)
for name, y0, y1, d0, d1, waves, dep in (("ruffle", (0.470, 0.400), (0.392, 0.262), 0.012, 0.026, 17, 0.016),):
    ruffle(F, name, "gown:skirt", "Mauve", 13, 347, lambda a: ((lambda k: q(a, y0[0] + (y0[1] - y0[0]) * k, d0))(BACK(((a + 180) % 360) - 180)), (lambda k: q(a, y1[0] + (y1[1] - y1[0]) * k, d1))(BACK(((a + 180) % 360) - 180))), waves=waves, depth=dep, nu=61, nv=2)
# Coat: open in front, its hem falls in a step to the longer back.
A = np.linspace(7, 353, 45)
AA = (A + 180) % 360 - 180
low = np.interp(np.abs(AA), [0, 8, 44, 62, 90, 140, 180], [0.446, 0.446, 0.424, 0.372, 0.350, 0.336, 0.312])
G = []
for v in np.linspace(0, 1, 6):
    y = 0.632 + (low - 0.632) * v
    rx, rz = cone(y, 0.008 + 0.034 * v)
    w = 0.010 * v * np.cos(np.radians(AA) * 9)
    open_ = np.radians(AA + np.sign(AA) * np.where(np.abs(AA) < 30, 8 * v * (1 - np.abs(AA) / 30), 0))
    G.append(np.stack([(rx + w) * np.sin(open_), y, (rz + w) * np.cos(open_)], -1))
G = np.array(G)
F.cloth("coat", "gown:skirt", "Green", G, 0.005, 75, (0, 0.45, 0), ("Gold", "lbr", 0.0105, 0.0048))
on = on_grid(G, (0, 0.45, 0))
for s in (1, -1):
    k = lambda x: x if s > 0 else 1 - x
    sprig(F, on, [(k(.052), .18), (k(.046), .55), (k(.058), .84)], leaves=8, size=0.0294, w=0.0084, region="gown:skirt", tip=False, mat="Thread")
    sprig(F, on, [(k(.060), .86), (k(.105), .84), (k(.150), .76)], leaves=5, size=0.0282, w=0.0084, region="gown:skirt", mat="Thread")
    sprig(F, on, [(k(.190), .84), (k(.250), .86), (k(.300), .74)], leaves=6, size=0.0307, w=0.0089, region="gown:skirt", mat="Thread")
    sprig(F, on, [(k(.350), .84), (k(.410), .86), (k(.450), .70)], leaves=6, size=0.0320, w=0.0092, region="gown:skirt", mat="Thread")

# Shoulder cape with a golden hem over a mauve ruffle.
ROWS = [(0.066, 0.066, 0.062, 0.850, -0.012, 0.0, 0.0, -0.016), (0.128, 0.094, 0.096, 0.832, -0.008, 0.0, 0.0, -0.016), (0.174, 0.110, 0.122, 0.792, 0.000, 0.0, 0.004, -0.016), (0.198, 0.118, 0.136, 0.742, 0.004, -0.004, 0.012, -0.014), (0.214, 0.124, 0.146, 0.700, 0.008, -0.006, 0.020, -0.012)]
G = mantle(F, ROWS, "Green", ("Gold", 0.0130, 0.0052), open_=38, open_top=42, depth=0.0055, folds=3, nu=33, calm=0.5, fine=7)
on = on_grid(G, (0, 0.72, -0.012))
for s in (1, -1):
    k = lambda x: x if s > 0 else 1 - x
    sprig(F, on, [(k(.025), .80), (k(.090), .86), (k(.150), .78)], leaves=6, size=0.0294, w=0.0086, spread=38, mat="Thread")
    sprig(F, on, [(k(.340), .80), (k(.260), .86), (k(.185), .78)], leaves=7, size=0.0307, w=0.0086, spread=38, mat="Thread")
ruffle(F, "ruffle_top", "capelet", "Mauve", 40, 320, lambda a: ((0.186 + 0 * a, 0.114 + 0.018 * (np.cos(np.radians(a)) < 0), 0.735 - 0.016 * np.sin(np.radians(a)) ** 2), (0.202 + 0 * a, 0.120 + 0.018 * (np.cos(np.radians(a)) < 0), 0.664 - 0.016 * np.sin(np.radians(a)) ** 2)), waves=14, depth=0.014, nu=49, nv=2, center=(0, 0.70, -0.012))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    bell_sleeve(F, s, mat="Green", r=(0.038, 0.047, 0.064, 0.080), to=0.76, sag=0.026, cuff=("Gold", 0.0135, 0.0056), inner="Lace", tris=400)
    F.arm(s, "Skin", r=(0.028, 0.027, 0.026, 0.023), wrinkles=0, tris=140, to=0.90, uv=0.004)
    el, wr, fa, out, side = F.forearm_frame(s)
    a = np.linspace(0, 2 * np.pi, 15, endpoint=False)[:, None]
    o = out * np.cos(a) + side * np.sin(a)
    F.add("wrist_lace", "farm", "Lace", *sweep(el + (wr - el) * 0.80 + o * 0.0310 + fa * np.cos(a * 5) * 0.003, round_profile(5) * [0.0130, 0.0060], o, closed=True, crease=80), side=TAG[s])
    # A branch of golden leaves on the outside of the sleeve.
    L = np.linalg.norm(wr - el) * 0.76
    down = unit(v3(0, -1, 0) + fa * fa[1])

    def on(q, el=el, fa=fa, out=out, side=side, L=L, down=down):
        g, h = np.radians(q[:, 0] + (48 if side[2] > 0 else -48)), q[:, 1] * L  # a little to the front
        o = out * np.cos(g)[:, None] + side * np.sin(g)[:, None]
        r = np.interp(h, [0, L * 0.5, L], [0.047, 0.064, 0.080]) + 0.0025
        return el + fa * h[:, None] + down * (0.026 * smoothstep(0, L, h))[:, None] + o * r[:, None], o
    for g in (1, -1):
        sprig(F, on, [(4 * g, .78), (42 * g, .82), (66 * g, .62)], leaves=5, size=0.0307, w=0.0089, region="farm", side=TAG[s], mat="Thread", sink=0.16)
    sprig(F, on, [(0, .84), (3, .50), (-4, .14)], leaves=5, size=0.0307, w=0.0089, region="farm", side=TAG[s], mat="Thread", sink=0.16)
# The left hand is open, the right one holds the ring of the lantern.
keep = F.bones["weapon"], F.table["weapon"]
el, wr, fa = F.forearm_frame(1)[:3]
z = fa
y = unit(v3(-0.75, 0.1, 0.65) - z * (v3(-0.75, 0.1, 0.65) @ z))
F.bones["weapon"] = (wr, np.stack([np.cross(y, z), y, z], 1))
open_hand(F, 1, "Skin", 0.94, tris=640, nails="Dark")
F.bones["weapon"] = keep[0]
fist_round_ring(F, -1, v3(0, 0.10, 1), "Skin", 0.90, uv=0.004, tris=620, tint=(0.72, 0.56, 0.50))
hanging_lantern(F, F.j("hand_r") + v3(0, 0.0, 0.0), axis=(1, 0, 0))

# ---------------------------------------------------------------- legs
F.trousers("Dark", hip_r=(0.070, 0.045, 0.058), r=(0.034, 0.034, 0.040, 0.054), puff=0.0, tris=400, to=0.70)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.400)  # hidden by the skirt
for s in (1, -1):
    F.boot(s, (1.34, 1.14, 1.0), toe=None, sole="Boot", tris=430)
    F.boot_cuff(s, 0.215, 0.160, 0.0600, 0.0630, name="boot_shaft")
    F.boot_cuff(s, 0.168, 0.120, 0.0655, 0.0700, name="boot_fold")
leave_away(F, "hair_cap", lambda c: hat.covers(H.local(c)))
F.save()
