"""Lyra, the ranger: copper hair with a thick braid, green mantle and cape under a leaf clasp, leather tunic, bow and quiver."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import buckle, hoops, leaf, strap
from parts_hair import Mane, plait
from parts_robe import collar, mantle
from parts_woman import lady

LIMB = [(0.0, 0.0), (0.070, -0.004), (0.174, -0.034), (0.250, -0.030), (0.330, -0.030), (0.385, -0.062)]
SKELETON = {
    "hip": (0.064, 0.555, 0.000), "knee": (0.090, 0.345, 0.008), "ankle": (0.128, 0.102, -0.012),
    "shoulder": (0.108, 0.800, -0.012), "elbow": (0.170, 0.676, -0.022), "hand": (0.230, 0.520, 0.020),
    "neck": (0, 0.911, -0.030), "waist": 0.630,
    "weapon": bow_table(LIMB, -0.066),
    "cape": [(0.082, 0.800, -0.075), (0.122, 0.580, -0.128), (0.225, 0.190, -0.165)],
    "chains": {"hairbraid0": ("head", 5, [(-0.078, 0.902, -0.020), (-0.104, 0.842, 0.040), (-0.100, 0.700, 0.092)])},
}
F = Fighter("lyra", SKELETON, {
    "Skin": painted("lyra_face.png", 0.60, 0.17, faces=4), "Hair": painted("lyra_hair.png", 0.58, 0.10),
    "Cloak": matte("#374c1c", 0.84), "Lining": matte("#7d8c30", 0.80), "Shirt": matte("#d9bd92", 0.84), "Trousers": matte("#5b4a30", 0.86),
    "Tunic": matte("#63402b", 0.66), "Leather": matte("#583322", 0.62), "Tan": matte("#8f5a38", 0.62), "Boot": matte("#6d3f2a", 0.60),
    "Gold": GOLD, "Emerald": metal("#3f9a34", 0.16, 0.2, glow=0.20), "Wood": matte("#8d4d28", 0.50), "Red": matte("#b8291c", 0.75), "Fletch": matte("#ecdcc0", 0.8),
})
SKIN = "#fbb585"

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width.
FACE = ((0.7735, 0.0080), (0.7800, 0.0240), (0.7900, 0.0385), (0.8000, 0.0480), (0.8100, 0.0545), (0.8200, 0.0592), (0.8300, 0.0625), (0.8450, 0.0675), (0.8600, 0.0705), (0.8800, 0.0725), (0.9000, 0.0720), (0.9200, 0.0700), (0.9500, 0.0640))
H = F.head(scale=0.80, **lady(FACE))
drawn_face(H, "lyra_face.png", "faces_lyra.png", marks=(215, 335, 449), outline=FACE, mirror=[[(-0.090, 0.960), (-0.002, 0.960), (-0.002, 0.880), (-0.020, 0.8655), (-0.090, 0.8655)]], hide=[
    [(-0.024, 0.960), (-0.021, 0.910), (-0.014, 0.885), (0.000, 0.869), (0.010, 0.863), (0.012, 0.868), (0.003, 0.885), (0.003, 0.905), (0.010, 0.930), (0.018, 0.960)],  # forelock
    [(-0.10, 0.960), (-0.013, 0.960), (-0.021, 0.932), (-0.046, 0.909), (-0.054, 0.903), (-0.075, 0.893), (-0.10, 0.885)],
    [(-0.08, 0.890), (-0.0745, 0.885), (-0.061, 0.850), (-0.056, 0.836), (-0.08, 0.830)],
    [(0.043, 0.960), (0.050, 0.922), (0.064, 0.908), (0.0750, 0.896), (0.0745, 0.870), (0.059, 0.850), (0.055, 0.830), (0.060, 0.816), (0.10, 0.820), (0.10, 0.960)]], gain=0.93, warm=1.18, rose=0.36)
H.build(2180, hide=lambda c: (c[:, 1] > 0.968 - 0.30 * (0.05 - c[:, 2])))
C1, C2 = ("#6a2408", "#b04c16", "#f09a4c", "#c25a1e"), ("#5a1d06", "#9c3f10", "#e2843a", "#ae4c18")
ribbons(F.picture("lyra_hair.png"), [C1, C2, C1, C2, C1, C2, C1[:3] + ("#ffc163",), C2[:3] + ("#f8b04e",)], shine=0.62)
hoops(H, r=0.0150, w=0.0042, at_=(0.0760, 0.842, 0.000), turn=1.5)

H.hair_cap(tint=0.9, uv=(0.06, 0.30), cut=(0.955, 0.066, 0.76, 0.65), radii=(0.108, 0.114, 0.112), center=(0, 0.920, -0.026))
M = Mane(H, seed=5)
N_ = dict(steps=10, sides=5)
rng = np.random.default_rng(6)
PLAIN, TIPS = (0, 1, 2, 3, 4, 5), (6, 7)
# Back: rounded layers combed down and gathered to the braid behind the right ear.
for i, (e, y, r) in enumerate(((96, 0.866, 0.112), (120, 0.846, 0.112), (145, 0.836, 0.112), (170, 0.830, 0.112), (195, 0.832, 0.112), (220, 0.842, 0.110), (244, 0.862, 0.106))):
    M.swoop((e - 20, 74, .004), (228 + (e - 228) * 0.74, y, r), 0.026 + rng.uniform(-.004, .004), bow=0.008, w=0.034, h=0.022, strip=PLAIN, point=4.0, **N_)
for i, (e, y, r) in enumerate(((108, 0.892, 0.112), (136, 0.872, 0.130), (164, 0.864, 0.140), (192, 0.872, 0.140), (222, 0.880, 0.134), (250, 0.895, 0.114))):
    M.swoop((e - 50, 84, .010), (232 + (e - 232) * 0.66, y - 0.028 * math.exp(-((e - 222) / 45) ** 2), r), 0.028 + rng.uniform(-.004, .006), bow=0.012, w=0.034, h=0.022, strip=PLAIN, point=2.6, **N_)
# Over the ears.
for s in (1, -1):
    M.swoop((30 * s, 60, .002), (112 * s, 0.862, 0.104), 0.014, bow=0.010, w=0.031, h=0.020, strip=PLAIN, point=3.5, **N_)
    M.swoop((24 * s, 50, .000), (92 * s, 0.888, 0.104), 0.014, bow=0.012, w=0.028, h=0.018, strip=PLAIN, point=2.4, **N_)
R = lambda *w: [H.point(*q) for q in w]
Z = dict(steps=12, sides=5, root=0.5, belly=0.42, point=2.0)
# The front, strand by strand as drawn: everything starts at a point above her left brow.
C = dict(steps=14, sides=5, root=0.55, belly=0.34, point=1.5)
for w, tip, way in ((.0150, 0, ((.037, .972, .002), (.018, .968, .016), (-.004, .945, .022), (-.0115, .915, .022), (-.006, .888, .018), (.007, .867, .014))),
                    (.0250, 0, ((.037, .976, .002), (.002, .974, .018), (-.036, .948, .026), (-.078, .915, .030), (-.118, .888, None, .046), (-.143, .858, None, .050), (-.146, .832, None, .052), (-.128, .813, None, .056))),
                    (.0190, 1, ((.038, .982, .002), (.000, .990, .024), (-.046, .968, .036), (-.084, .940, .038), (-.112, .931, None, .070), (-.136, .934, None, .062), (-.152, .945, None, .058))),
                    (.0190, 1, ((.040, .988, .004), (.000, 1.008, .026), (-.052, .990, .038), (-.092, .957, None, .066), (-.128, .935, None, .050), (-.156, .938, None, .044), (-.168, .956, None, .042), (-.160, .977, None, .042))),
                    (.0190, 1, ((.041, .996, .004), (.002, 1.028, .032), (-.048, 1.016, .044), (-.090, .997, None, .052), (-.119, 1.000, None, .040), (-.132, 1.020, None, .036), (-.116, 1.046, None, .036))),
                    (.0260, 0, ((.040, 1.000, .004), (.012, 1.036, .024), (-.030, 1.038, .032), (-.072, 1.010, None, -.030), (-.098, .965, None, -.034), (-.104, .915, None, -.030))),
                    (.0230, 0, ((-.050, .945, .008), (-.092, .928, None, .010), (-.132, .912, None, .004), (-.164, .898, None, .002), (-.176, .878, None, .002))),
                    (.0145, 0, ((-.074, .915, .008), (-.108, .888, None, .038), (-.124, .856, None, .040), (-.112, .828, None, .044), (-.084, .815, None, .052))),
                    (.0100, 0, ((-.070, .905, .004), (-.077, .880, .006), (-.074, .858, .004), (-.063, .840, .002))),
                    (.0200, 0, ((.043, .974, .002), (.060, .950, .014), (.078, .915, .020), (.104, .884, None, .046), (.130, .864, None, .044), (.134, .838, None, .046), (.112, .819, None, .052))),
                    (.0210, 0, ((.044, .982, .002), (.072, .974, .016), (.100, .950, None, .026), (.126, .932, None, .018), (.137, .910, None, .016), (.131, .893, None, .016))),
                    (.0250, 0, ((.045, .990, .004), (.066, 1.000, .018), (.086, .978, None, -.004), (.097, .940, None, -.008), (.098, .897, None, -.010))),
                    (.0110, 0, ((.069, .910, .004), (.0745, .880, .006), (.068, .852, .004), (.063, .830, .004), (.069, .815, .004))),
                    (.0230, 0, ((.074, .915, None, -.040), (.096, .880, None, -.034), (.102, .840, None, -.032), (.084, .800, None, -.034))),
                    (.0150, 0, ((.074, .860, None, -.050), (.076, .815, None, -.044), (.086, .788, None, -.036), (.101, .788, None, -.030)))):
    M.front(way, w, w * 0.62, strip=TIPS if tip else PLAIN, **{**C, **(dict(steps=19, sides=5, normals=v3(-0.15, 0.45, 1), root=0.7, belly=0.45, point=1.7) if tip else {})})
# The big curl on top.
M.front([(.043, 1.000, None, .030), (.057, 1.040, None, .022), (.042, 1.076, None, .016), (.000, 1.088, None, .012), (-.044, 1.082, None, .012), (-.069, 1.058, None, .014), (-.048, 1.038, None, .018)], 0.0125, 0.0095, strip=TIPS, steps=18, sides=5, root=0.9, belly=0.40, point=1.8, normals=v3(-0.1, 0.35, 1))
M.done()
# The nape: locks that sweep from her left to the braid.
for o, q, th in ((((112, -6, .006), (140, -24, .020)), ((0.006, 0.889, -0.080), (-0.050, 0.884, -0.066), (-0.088, 0.886, -0.016)), 0.034), (((138, 2, .012), (165, -14, .030)), ((-0.022, 0.900, -0.094), (-0.066, 0.894, -0.064), (-0.090, 0.892, -0.020)), 0.038)):
    M.raw(R(*o) + [H.local(v3(*p)) for p in q], th, 0.018, strip=PLAIN, steps=9, sides=5, root=0.35, point=4.0)
M.done("nape")
# The braid: from the nape round below the right ear to the front of the shoulder.
B = lambda *q: H.local(v3(*q))
M.raw([H.point(170, -20, .008), H.point(-150, -26, .026), H.point(-118, -28, .030), B(-0.086, 0.888, -0.004)], 0.030, 0.024, strip=PLAIN, steps=10, sides=6, root=0.6, point=5.0)
M.raw([H.point(-160, 6, .008), H.point(-132, -12, .034), H.point(-108, -22, .036), B(-0.088, 0.890, 0.002)], 0.030, 0.024, strip=PLAIN, steps=10, sides=6, root=0.6, point=5.0)
M.done("braid_root")
plait(H, [B(-0.078, 0.906, -0.014), B(-0.096, 0.872, 0.026), B(-0.103, 0.835, 0.058), B(-0.101, 0.800, 0.080)], 0.0400, count=4, region="dyn:hairbraid0", fall=(H.local(v3(0, 0.900, 0))[1], H.local(v3(0, 0.845, 0))[1]),
      taper=0.86, tie=("Gold", 0.030), tail=0.108, tail_w=1.05, curl=(0.014, 0.0, 0.012), strip=PLAIN, steps=7, sides=6)

# ---------------------------------------------------------------- body
T = F.trunk([(0.500, 0.092, 0.074, 0.076), (0.560, 0.090, 0.074, 0.074), (0.629, 0.067, 0.060, 0.058), (0.700, 0.076, 0.072, 0.066), (0.760, 0.086, 0.078, 0.074), (0.815, 0.078, 0.058, 0.066), (0.860, 0.047, 0.042, 0.044)])
F.cuirass(0.590, 0.858, "Tunic", rows=8, count=24)
for s in (1, -1):  # seams of the tunic
    p, n = F.T.on(np.linspace(0.780, 0.650, 9), np.radians(np.interp(np.linspace(0, 1, 9), [0, .5, 1], [40, 36, 28])) * s, 0.0008)
    F.add("seam", "torso", "Leather", *sweep(p, half_round(0.0050, 0.0026, 4), n))
F.trunk_band("chest_seam", lambda a: 0.752 + 0.012 * np.cos(np.radians(a) * 3), -62, 62, "Leather", 0.0045, 0.0024, 0.0008, 19, round_=True)
p, n = F.T.on(np.linspace(0.785, 0.650, 7), np.zeros(7), 0.0006)
F.add("seam", "torso", "Leather", *sweep(p, half_round(0.0055, 0.0020, 4), n))
for y in (0.742, 0.712, 0.682):  # tabs that close it
    F.trunk_band("tab", y, -15, 15, "Tan", 0.0095, 0.0048, 0.0012, 7, round_=True)
    for a in (-15, 15):
        p, n = F.T.on(np.array([y]), np.radians([float(a)]), 0.0014)
        F.add("tab_stud", "torso", "Leather", *dome(p[0], n[0], 0.0062, 0.0046, 8, 2))
F.belt(0.629, w=0.034, buckle=None)
c = F.T.on(np.array([0.629]), np.array([0.0]), 0.0215)[0][0]
buckle(F, c, v3(0, 0, 1), v3(1, 0, 0), (0.0255, 0.0275), wire=0.0095)
collar(F, [(0.056, 0.058, 0.053, 0.880, -0.024), (0.052, 0.054, 0.050, 0.867, -0.022), (0.055, 0.058, 0.052, 0.856, -0.020), (0.062, 0.066, 0.058, 0.836, -0.018)], "Cloak", slit=11, deep=0.0)
# Strap from the left shoulder to the right hip.
a, y = np.linspace(46, -70, 11), np.linspace(0.806, 0.598, 11)
p, n = F.T.on(y, np.radians(a), 0.0055)
p[-2:] += n[-2:] * 0.012
strap(F, p, n, 0.028, 0.0060, "Leather", edge="Tan")
for i, z in ((4, 0.024), (7, 0.022)):
    d = unit(p[i + 1] - p[i - 1])
    buckle(F, p[i] + n[i] * 0.004, n[i], d, (0.0215, 0.0190))
# Skirt of the tunic: two halves with a green lining, pockets, and the green shirt in the gap.
F.skirt("shirt", 0.622, 0.535, (0.066, 0.058), (0.088, 0.078), "Trousers", folds=6, fold=0.004, region="robe", nu=13, nv=4, a0=-40, a1=40)
for s in (1, -1):
    G = F.skirt("skirt", 0.624, 0.532, (0.070, 0.064), (0.118, 0.100), "Tunic", folds=4, fold=0.004, region="robe", nu=13, nv=5, a0=13 if s > 0 else -176, a1=176 if s > 0 else -13, trim=("Lining", "lb" if s > 0 else "br", 0.0100, 0.0040), side_drop=-0.012)
    for u0, u1 in ((0.16, 0.42),):  # pocket flaps
        q = lambda i, j: at(G, (u0 + (u1 - u0) * i) if s > 0 else 1 - (u0 + (u1 - u0) * i), 0.18 + 0.60 * j)
        Q = np.array([[q(i, j) for i in np.linspace(0, 1, 6)] for j in (0, 0.5, 1)])
        Q = Q + unit(Q * [1, 0, 1]) * 0.0045
        F.plate("pocket", "robe", Q, "Tunic", (0, 0.58, 0), 0.004, trim=("Tan", "b", 0.0050, 0.0022))
# Mantle with a golden hem, the leaf clasp on it, the long cape below.
ROWS = [(0.064, 0.064, 0.060, 0.864, -0.012, 0.0, 0.0, -0.018), (0.110, 0.090, 0.088, 0.851, -0.010, 0.0, 0.0, -0.018), (0.158, 0.102, 0.110, 0.818, 0.010, 0.010, 0.000, -0.016), (0.176, 0.104, 0.122, 0.772, 0.036, 0.026, 0.004, -0.014), (0.180, 0.102, 0.128, 0.736, 0.062, 0.034, 0.004, -0.012)]
G = mantle(F, ROWS, "Cloak", ("Gold", 0.0120, 0.0050), open_=9, depth=0.0075, folds=6, nu=29, calm=0.8, fine=9)
# The lowered hood: a fold that hangs in a bow below the collar.
Q = np.array([[v3(math.sin(b) * w * (1 - 0.16 * abs(b / D(104)) ** 4), y - 0.010 * abs(b / D(104)) ** 4 - drop * math.cos(b / 2 * 1.0) ** 2 * 1.0, -0.018 - math.cos(b) * d) for b in np.linspace(D(-104), D(104), 17)] for y, w, d, drop in ((0.868, 0.082, 0.078, 0.004), (0.868, 0.116, 0.108, 0.014), (0.856, 0.142, 0.130, 0.034), (0.838, 0.146, 0.137, 0.060), (0.824, 0.138, 0.131, 0.072), (0.824, 0.122, 0.110, 0.066))])
F.plate("hood_down", "capelet", Q, "Cloak", (0, 0.80, 0), 0.004)
c, nn = v3(0, 0.8300, 0.0930), unit(v3(0, 0.40, 1))
F.disc("clasp", "capelet", "Gold", c, nn, 0.0215, 0.0085, ring="Gold")
F.add("clasp_gem", "capelet", "Emerald", *dome(c + nn * 0.0080, nn, 0.0150, 0.0075, 12, 2))
g = G.reshape(-1, 3)
for s in (1, -1):  # the leaves lie on the cloth
    o, e = c + v3(0.012 * s, 0.002, -0.001), v3(0.062 * s, 0.846, 0.0)
    e[2] = max(p[2] for p in g if abs(p[0] - e[0]) < 0.012 and abs(p[1] - e[1]) < 0.014) + 0.010
    leaf(F, o, e - o, unit(v3(0.45 * s, 0.75, 1)), 0.062, 0.0165, curve_=0.12 * s)
F.cape("Cloak", width=(0.082, 0.126, 0.222), wrap=(58, 68, 82), depth=(0.046, 0.078, 0.128), z=(-0.052, -0.070, -0.080), hem=0.190, top=0.792, folds=6, fold=0.034, wave=-0.008, trim=("Gold", "b", 0.0110, 0.0048), nu=29, shade=0.45)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Shirt", r=(0.038, 0.044, 0.042, 0.032), wrinkles=0.0040, tris=360, to=0.50)
    F.vambrace(s, r=(0.041, 0.039, 0.034, 0.031), start=0.22, end=0.80, crest=0.0, notch=0.0, trims=(("Tan", 0.0125, 0.0058), ("Tan", 0.0125, 0.0055)), mat="Leather", ridge="Tan", count=20, rows=4)
    F.fist(s, "Leather", 0.93, tint=(0.76, 0.70, 0.66), tris=720)

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.086, 0.056, 0.070), r=(0.050, 0.046, 0.043, 0.040), folds=0.0036, tris=820)
for s in (1, -1):
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    F.boot(s, (0.99, 1.02, 0.94), toe=None, shaft=0.0, tris=430, sole="Leather")
    F.boot_cuff(s, 0.238, 0.118, 0.0435, 0.0425, name="boot_shaft")
    F.boot_cuff(s, 0.300, 0.230, 0.0500, 0.0580, notch=0.034, name="boot_cuff", trim=None)
    F.boot_cuff(s, 0.156, 0.112, 0.0470, 0.0540, name="boot_fold", notch=-0.022)
    F.boot_cuff(s, 0.206, 0.180, 0.0475, 0.0475, mat="Leather", name="boot_strap")
    m = an + (kn - an) * (0.193 - an[1]) / (kn[1] - an[1])
    n = unit(v3(0.62 * s, 0, 1))
    buckle(F, m + n * 0.0500, n, v3(0, 1, 0), (0.0170, 0.0185), region="shin", side=t)
# Strap and pouch round the right thigh.
hp, kn = F.j("thigh_r"), F.j("shin_r")
m = hp + (kn - hp) * 0.42
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
out = np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
F.add("thigh_strap", "thigh", "Leather", *sweep(m + out * 0.0500 + v3(0, 1, 0) * (0.014 * np.sin(a + 0.6))[:, None], bar(0.0225, 0.0060, 0.3), out, closed=True, crease=42), side="r")
buckle(F, m + v3(0.010, 0, 0.0535), v3(0.2, 0, 1), v3(0, 1, 0), (0.0180, 0.0170), region="thigh", side="r")
c = m + v3(-0.0570, 0.004, 0.010)
Q = np.array([[c + v3(math.sin(b) * 0.020 * w - 0.004, y, math.cos(b) * 0.021 * w) for b in np.linspace(0, 2 * np.pi, 13)[:-1]] for y, w in ((0.036, 0.05), (0.036, 0.9), (0.028, 1.0), (-0.026, 1.0), (-0.036, 0.8), (-0.036, 0.05))])
F.tube("pouch", "thigh", "Leather", Q, 40, side="r")
F.tube("pouch_flap", "thigh", "Tan", np.array([[c + v3(math.sin(b) * 0.0225 * w - 0.004, y - 0.006 * max(0, -math.sin(b)), math.cos(b) * 0.0235 * w) for b in np.linspace(0, 2 * np.pi, 13)[:-1]] for y, w in ((0.040, 0.05), (0.040, 0.9), (0.034, 1.0), (0.004, 1.0))]), 40, side="r")

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.012, 0.640, -0.156), v3(-0.108, 0.862, -0.150)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h, red) in enumerate(((-.019, .012, .112, 0), (.006, .017, .118, 1), (.023, -.002, .106, 0), (-.010, -.008, .124, 1), (.010, -.015, .116, 0))):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 7 + y * v * 7)
        arrow(add, o + w * h, -w, x + y * 0.3 * i, h + 0.030, fletch=((("Red" if red else "Fletch"), 20), (("Red" if red else "Fletch"), 140), ("Fletch", 260)), size=(0.066, 0.0150), head=None, ring=None, back=-0.010, sides=4)


quiver(F, low, high, (0.0345, 0.0385), "Tunic", bands=(0.10, 0.80, 1.0), stitches=("Tan", 4, 0.30, 0.68), arrows=(shafts,), out=(-0.1, 0, -1), inside="Leather")
strap(F, [low + v3(-0.004, 0.012, -0.020), v3(0.050, 0.590, -0.135), v3(0.092, 0.548, -0.098)], [v3(0, 0, -1), v3(0.3, 0, -1), v3(0.6, 0, -1)], 0.026, 0.0055, "Leather", region="chest", edge="Tan")
bow(F, LIMB, w=(0.0125, 0.0120, 0.0065), d=(0.0130, 0.0115, 0.0065), string=(-0.066, 0.0017), grip_y=(-0.058, 0.058), steps=14, string_mat="Fletch")
F.save()
