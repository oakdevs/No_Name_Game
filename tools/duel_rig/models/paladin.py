"""The paladin: silver plate with golden borders, winged helmet with raised visor, ivory tabard, blue cape, lance with a winged
collar and pennant, heater shield with the sun. He rides (horse_paladin.py), so his cape ends above the croup."""
from beast import Rider
from face_drawn import drawn_face
from hair_paint import ribbons
from horse import Horse
from parts import *
from parts_hair import Mane
from parts_woman import lady

SWORD = globals().get("SWORD", False)  # set by paladin_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.090, 0.572, 0.000), "knee": (0.108, 0.330, 0.008), "ankle": (0.128, 0.126, -0.006),
    "shoulder": (0.156, 0.805, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow_r": (-0.218, 0.655, -0.022), "hand_r": (-0.280, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.212, 0.652, -0.030), "hand": (0.238, 0.655, 0.145),         # shield and reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.62},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.085, "held": 0.02},
    "cape": [(0.120, 0.812, -0.085), (0.160, 0.630, -0.115), (0.203, 0.440, -0.115)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.48, 0.136), (0, 0.345, 0.143)])},
}
TINTS = {"Cloak": "#24419a", "Enamel": "#2549a8", "Navy": "#1f2c5c", "Shirt": "#2d272e", "Leather": "#7a5239", "Ivory": "#efdcc0", "Sole": "#8d8893", "Slot": "#2a2024"}

F = Rider("paladin", SKELETON, {
    "Skin": painted("paladin_face.png", 0.62, faces=4), "Hair": painted("paladin_hair.png", 0.50, 0.08),
    "Steel": metal("#cfccd2"), "Gold": GOLD, "Sapphire": metal("#5f7fb4", 0.14, 0.3, glow=0.15)},
    TINTS)
lily = lambda *a, **k: Horse.lily(F, *a, **k)

# ---------------------------------------------------------------- head
FACE = ((0.7755, 0.0110), (0.7775, 0.0150), (0.7836, 0.0225), (0.7920, 0.0310), (0.8003, 0.0385), (0.8087, 0.0445), (0.8171, 0.0492), (0.8338, 0.0552), (0.8505, 0.0590), (0.8790, 0.0620), (0.9000, 0.0630), (0.9200, 0.0630), (0.9500, 0.0590))
H = F.head(scale=1.04, **lady(FACE, width=0.82, nose={"y": 0.8375, "z": 0.1010, "tip": 0.0064, "bridge": 0.0052}, neck=(0.054, 0.048), soft=0.60))
MID, EYE_ROW, PX = 193, 406, 0.103 / 123
at_ = lambda x, y: ((x - MID) * PX, 0.879 + (EYE_ROW - y) * PX)
poly = lambda *p: [at_(*q) for q in p]
both = lambda *p: [poly(*p), poly(*[(2 * MID - x, y) for x, y in p])]
drawn_face(H, "paladin_face.png", "faces_paladin.png", marks=(MID, EYE_ROW, 529), outline=FACE, hide=[
    poly((90, 290), (296, 290), (296, 371), (90, 371)), poly((160, 360), (178, 380), (193, 397), (208, 380), (226, 360)),
    *both((80, 350), (124, 350), (126, 398), (131, 430), (135, 470), (135, 506), (80, 506))])
H.build(tris=2100, hide=lambda c: (c[:, 1] > 0.965 - 0.28 * (0.05 - c[:, 2])) | ((c[:, 1] > 0.895) & (c[:, 2] < -0.015)))
D1, D2 = ("#120c0b", "#33241f", "#6a5046", "#402e27"), ("#0f0a09", "#2b1e1a", "#5b443b", "#372722")
ribbons(F.picture("paladin_hair.png"), [D1, D2, D1, D2, D1, D2, D1, D2], shine=0.6, dark=0.5)
H.hair_cap(tint=0.8, uv=(0.06, 0.12), cut=(0.957, 0.062, 0.76, 0.62), radii=(0.090, 0.098, 0.100), center=(0, 0.908, -0.020))
M = Mane(H, seed=4)


def seen(way, w, **k):
    """One strand by its place in the drawing: (column, row, distance forward)."""
    M.raw([v3(*at_(x, y), z) for x, y, z in way], w, w * 0.6, **{**dict(steps=7, sides=5, root=0.8, belly=0.35, point=1.8), **k})


# A fringe of short points under the visor, the longest in the middle.
seen([(193, 340, .088), (193, 360, .100), (193, 376, .102), (193, 393, .099)], .0230)
for s in (1, -1):
    c_ = lambda *w: [(MID + s * x, y, z) for x, y, z in w]
    seen(c_((14, 340, .088), (18, 358, .098), (20, 370, .099), (14, 384, .098)), .0170)
    seen(c_((34, 344, .084), (40, 360, .092), (42, 372, .092), (36, 381, .092)), .0170)
    seen(c_((54, 348, .076), (60, 364, .080), (62, 378, .079), (58, 389, .080)), .0165)
    seen(c_((66, 352, .062), (73, 372, .062), (74, 392, .060), (70, 412, .062)), .0165)
    seen(c_((70, 360, .046), (78, 384, .040), (78, 408, .036), (74, 432, .038)), .0190)
# Nape: rough points.
for i, az in enumerate((116, 132, 148, 164, 180, 196, 212, 228, 244)):
    s = -1 if i % 2 else 1
    M.flow([(az, .905, .074), (az, .870, .080), (az, .840, .088), (az + 3 * s, .815, .090), (az + 8 * s, .792 + .008 * (i % 3), .102)], .030, h=.018, steps=6, sides=5, root=.9, belly=.35, point=1.8)
for i, az in enumerate((124, 140, 156, 172, 188, 204, 220, 236)):
    s = 1 if i % 2 else -1
    M.flow([(az, .900, .072), (az, .860, .080), (az, .815, .084), (az + 5 * s, .772 + .006 * (i % 2), .098)], .030, h=.018, steps=5, sides=5, root=.9, belly=.35, point=1.8)
M.done()

# ---------------------------------------------------------------- helmet
BELL = dict(top=1.026, front=0.936, back=0.858, radii=(0.0975, 0.117), z=-0.014)
on = H.helmet(**BELL, mat="Steel", band=None, power=0.90, rows=7, count=28)


def bell(az, y, off=0.0):
    """Point and normal of the bell at an angle and a height (also a little below its edge)."""
    out = []
    for a, h in zip(np.atleast_1d(az), np.broadcast_to(y, np.shape(np.atleast_1d(az)))):
        low = on(a, 0.0)[0][1]
        v = math.asin(np.clip((h - low) / (BELL["top"] - low), 0, 0.98)) * 2 / math.pi
        p, n = on(a, v)
        n = unit(n)
        out.append((p + n * off - v3(0, max(low - h, 0), 0), n))
    return np.array([q[0] for q in out]), np.array([q[1] for q in out])


# Raised visor: a keel in the middle, pointed above, seven dark slots, golden upper border.
U = np.linspace(-1, 1, 25)
AZ = 100 * U
a_ = np.abs(U)
v_low = 0.9225 - 0.0270 * a_ ** 1.6
v_top = 1.0080 - 0.0560 * a_ ** 1.05
stand = lambda v: 0.0085 + 0.0090 * (1 - np.clip(a_ / 0.30, 0, 1)) ** 1.0 * (0.5 + 0.5 * v) + 0.0070 * (1 - v) * (1 - a_)
visor = np.array([bell(AZ, v_low + (v_top - v_low) * v, 0.0)[0] + unit(bell(AZ, v_low, 0.0)[1] * [1, 0, 1]) * stand(v)[:, None] for v in np.linspace(0, 1, 6)])
VN = surface_normals(visor, (0, 0.95, BELL["z"]))
H.add("visor", "Steel", *sheet(visor, 0.0055, crease=38, center=(0, 0.95, BELL["z"])), ao=0.7)
up_ = unit(visor[-2] - visor[-1])
H.add("visor_trim", "Gold", *rim(visor[-1], up_, VN[-1], 0.0125, 0.0070), ao=0.7)
for s in (1, -1):
    for a0, half_, lo, hi in ((0.110, 0.034, 0.20, 0.80), (0.270, 0.031, 0.21, 0.78), (0.420, 0.027, 0.23, 0.76), (0.560, 0.020, 0.27, 0.70)):
        q = np.array([[at(visor, 0.5 + s * (a0 + half_ * x * (0.72 if v in (lo, hi) else 1)) / 2, v) + at(VN, 0.5 + s * a0 / 2, v) * 0.0032 for x in (-1, 0, 1)] for v in (lo, lo + 0.05, (lo + hi) / 2, hi - 0.05, hi)])
        n = np.array([[at(VN, 0.5 + s * a0 / 2, v)] * 3 for v in (lo, lo + 0.05, (lo + hi) / 2, hi - 0.05, hi)])
        P, N = grid_tris(q), grid_tris(n)
        bad = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * N.mean(1)).sum(1) < 0
        P[bad], N[bad] = P[bad][:, ::-1], N[bad][:, ::-1]
        H.add("visor_slot", "Slot", P, unit(N), ao=0.3)
# Crest: a golden prow over the visor that runs out in a silver ridge with a golden line.
line = np.array([on(0.0, v) for v in (0.55, 0.66, 0.74, 0.82, 0.92)] + [on(180.0, v) for v in (0.93, 0.80, 0.62, 0.40, 0.18, 0.02)])
fin = np.array([.012, .042, .029, .017, .011, .009, .008, .007, .006, .005, .005])
wide = np.array([.026, .025, .021, .016, .013, .012, .011, .011, .010, .010, .009])
wedge = np.array([[-0.5, -0.3], [-0.5, 0.0], [0.0, 1.0], [0.5, 0.0], [0.5, -0.3]])[::-1]
H.add("crest", "Gold", *sweep(line[:2, 0], wedge, line[:2, 1], scale=np.stack([wide, fin], 1)[:2], crease=25), ao=0.7)
H.add("crest", "Steel", *sweep(line[1:, 0], wedge, line[1:, 1], scale=np.stack([wide, fin], 1)[1:], crease=25), ao=0.7)
H.add("crest_line", "Gold", *sweep(line[1:, 0] + line[1:, 1] * fin[1:, None] * 0.86, half_round(0.0065, 0.0035, 4), line[1:, 1], crease=60), ao=0.7)
# Neck guard and the two cheek plates.
side = np.linspace(112, 248, 21)
G = []
for v in np.linspace(0, 1, 4):
    p = np.array([on(a, 0.0)[0] for a in side])
    r = unit((p - v3(0, 0, BELL["z"])) * [1, 0, 1])
    G.append(p + r * (0.002 + 0.016 * v ** 1.6 * smoothstep(114, 140, np.minimum(side, 360 - side)))[:, None] - v3(0, 0.030 * v - 0.006, 0))
H.add("neck_guard", "Steel", *sheet(np.array(G), 0.0045, crease=50, center=(0, 0.86, -0.014)), ao=0.75)
for s in (1, -1):
    rows = []
    for y, x0, x1, z0, z1 in ((0.925, .082, .094, .054, -.006), (0.900, .077, .092, .050, -.002), (0.872, .071, .087, .048, .008), (0.845, .067, .083, .049, .014), (0.818, .062, .078, .051, .018), (0.800, .058, .072, .053, .030)):
        rows.append([v3(s * (x0 + (x1 - x0) * u ** 0.8), y + 0.012 * u * (y < 0.81), z0 + (z1 - z0) * u) for u in np.linspace(0, 1, 5)])
    G = np.array(rows)
    c = v3(0, 0.86, 0.02)
    H.add("cheek", "Steel", *sheet(G, 0.0055, crease=45, center=c), ao=0.7)
    n = surface_normals(G, c)
    H.add("cheek_trim", "Gold", *rim(G[1:, 0], unit(G[1:, 1] - G[1:, 0]), n[1:, 0], 0.0070, 0.0040), ao=0.7)
    # Wing: a round boss and six feathers, swept upwards, outwards and back.
    p, n = bell(96.0 * s, 0.9180, 0.012)
    n = unit(n[0] + v3(0, 0, 0.25))
    o = p[0]
    H.add("wing_boss", "Gold", *dome(o, n, 0.0165, 0.014, 14, 4), ao=0.7)
    x = unit(np.cross(n, v3(0, 1, 0)))
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    H.add("wing_boss", "Gold", *sweep(o + n * 0.002 + (x * np.cos(a) + np.cross(n, x) * np.sin(a)) * 0.0215, round_profile(5) * 0.0046, n, closed=True, crease=80), ao=0.7)
    flat = unit(v3(0.74 * s, 0.05, 0.66))
    for pts, w in (([(.091, .935, -.012), (.082, .966, -.026), (.092, 1.004, -.050), (.114, 1.040, -.085), (.127, 1.082, -.118)], .046),
                   ([(.095, .938, -.018), (.099, .966, -.040), (.120, .994, -.070), (.139, 1.012, -.098), (.151, 1.034, -.122)], .032),
                   ([(.096, .932, -.020), (.107, .950, -.044), (.128, .966, -.074), (.142, .974, -.098), (.153, .988, -.118)], .030),
                   ([(.096, .926, -.020), (.109, .934, -.046), (.128, .942, -.072), (.140, .946, -.090), (.149, .956, -.106)], .027),
                   ([(.095, .918, -.018), (.108, .920, -.042), (.123, .922, -.064), (.133, .926, -.078), (.139, .934, -.090)], .024),
                   ([(.093, .910, -.014), (.104, .907, -.034), (.114, .906, -.050), (.121, .908, -.060), (.125, .914, -.068)], .020)):
        t = np.linspace(0, 1, 9)
        path = spline(np.array(pts) * [s, 1, 1], t)
        H.add("wing", "Gold", *sweep(path, round_profile(6) * [0.5, 0.17], flat, scale=w * np.interp(t, [0, .25, .6, .85, 1], [.45, .85, 1.0, .62, .04]), crease=70), ao=0.6)

# ---------------------------------------------------------------- trunk
F.trunk([(0.558, 0.102, 0.090, 0.082), (0.620, 0.100, 0.092, 0.082), (0.690, 0.110, 0.104, 0.088), (0.762, 0.122, 0.114, 0.094), (0.822, 0.112, 0.092, 0.088), (0.862, 0.076, 0.060, 0.066)])
F.cuirass(0.590, 0.854, mat="Enamel")
F.trunk_plate("vest", 0.606, 0.836, -37, 37, mat="Ivory", off=0.007, nu=9, nv=6, trim=("Gold", "lr", 0.0110, 0.0045))
c, n = F.T.on(np.array([0.758]), np.array([0.0]), 0.0150)
c, n = c[0], unit(n[0])
x, y = v3(1, 0, 0), np.cross(n, v3(1, 0, 0))
F.sun("vest_sun", lambda q: (c + x * q[:, :1] + y * q[:, 1:] * np.sign(y[1]), np.broadcast_to(n, (len(q), 3))), 0.0300, region="torso", height=0.004)
F.add("vest_gem", "torso", "Sapphire", *dome(c + n * 0.004, n, 0.0110, 0.0070, 10, 3))
for s in (1, -1):  # branch of laurel under the sun
    for y0, a0, ln, turn in ((0.690, 5, .030, 40), (0.706, 11, .030, 30), (0.724, 17, .030, 18), (0.744, 21, .028, 8)):
        k = np.linspace(0, 1, 5)
        p, nn = F.T.on(y0 + ln * k * math.cos(D(turn)), np.radians((a0 + k * ln * math.sin(D(turn)) / 0.0019) * s), 0.0140)
        F.add("vest_leaf", "torso", "Gold", *sweep(p, half_round(1.0, 0.45, 4), nn, scale=0.0085 * np.array([.3, .9, 1, .7, .08]), crease=60))
F.belt(0.606, w=0.040, size=(0.034, 0.030))

# ---------------------------------------------------------------- cape, scarf, collar
hem = np.broadcast_to(0.545 - 0.105 * smoothstep(0.35, 0.95, np.abs(np.linspace(-1, 1, 24))), (9, 24))
F.cape(width=(0.122, 0.166, 0.206), wrap=(60, 80, 92), depth=(0.050, 0.095, 0.140), z=(-0.072, -0.078, -0.085), hem=hem, top=0.818, folds=5, fold=0.034, wave=0.014, trim=("Gold", "blr", 0.0165, 0.0050), nv=9, nu=24)


def open_front(p, d):
    return carve(d, ball(p, (0, 0.878, 0.060), (0.060, 0.042, 0.078)), 0.012)


COWL = F.cowl([
    cloth_roll(0.106, 0.108, 0.858, front=0.018, back=0.002, r=0.019, z=-0.026),
    cloth_roll(0.128, 0.134, 0.842, front=0.030, back=0.030, point=0.5, r=0.020, r_back=0.024, z=-0.024, tilt=-0.004, turn=-6),
    cloth_roll(0.134, 0.144, 0.828, front=0.040, back=0.074, point=0.9, r=0.017, r_back=0.026, z=-0.022, tilt=-0.004),
], base=(0.112, 0.026, 0.066), base_y=0.832, extra=open_front, tris=1260)
a = np.radians(np.linspace(-60, 60, 13))
G = np.array([np.stack([np.sin(a) * r, 0 * a + y, np.cos(a) * r - 0.030], -1) for r, y in ((0.066, 0.886), (0.072, 0.866), (0.086, 0.846))])
F.plate("gorget", "chest", G, "Steel", (0, 0.86, -0.03), 0.004)
for name, a0, a1 in (("collar_l", 24, 178), ("collar_r", 182, 336)):
    a = np.radians(np.linspace(a0, a1, 14))
    G = np.array([np.stack([np.sin(a) * r, y - 0.010 * np.cos(a), np.cos(a) * (r + 0.004) - 0.030], -1) for r, y in ((0.087, 0.902), (0.079, 0.878), (0.075, 0.854))])
    F.plate(name, "chest", G, "Navy", (0, 0.88, -0.03), 0.005, ("Gold", "tl" if a0 < 90 else "tr", 0.0085, 0.0045), back=True)

# ---------------------------------------------------------------- arms
point = lambda q: -0.022 * np.exp(-(q / 30) ** 2)
PROFILE = [(0.001, 0.054), (0.050, 0.047), (0.084, 0.020), (0.101, -0.018)]
for s in (1, -1):
    hit, n = F.on_field(COWL, 0.076 * s, 0.812)
    n = unit(unit(n) + v3(0.15 * s, 0.10, 0.8))
    F.disc("clasp", "chest", "Gold", hit + n * 0.0065, n, 0.0245, 0.0130)
    F.shoulder_plate("lame", s, [(0.070, -0.026), (0.086, -0.052), (0.090, -0.084)], (-122, 122), region="lame", nv=4, dip=point, trim=("Gold", "b", 0.0105, 0.0050))
    F.shoulder_plate("lame_top", s, [(0.068, 0.004), (0.086, -0.026), (0.096, -0.054)], (-124, 124), region="lame", nv=4, dip=point, trim=("Gold", "b", 0.0105, 0.0050))
    F.shoulder_plate("pauldron", s, PROFILE, (-134, 134), mat="Steel", closed=True, dip=point, trim=("Gold", "b", 0.0140, 0.0062))
    ax, out, fwd = F.shoulder_frame(s)
    c0 = F.j("uarm_" + TAG[s]) + v3(0.012 * s, 0, 0)
    prof = spline(np.array(PROFILE + [(0.105, -0.060)]), np.linspace(0, 1, 90))

    def cap(d, off):  # on the shoulder cap in a direction
        h, w = d @ ax, np.sqrt(np.maximum(1 - (d @ ax) ** 2, 0))
        return c0 + d * (np.interp(np.arctan2(h, w), np.arctan2(prof[:, 1], prof[:, 0])[::-1], np.hypot(prof[:, 0], prof[:, 1])[::-1]) + off)[:, None]
    n = unit(out * 0.90 + ax * 0.32 + fwd * 0.30)
    x = unit(fwd - n * (fwd @ n))
    y = np.cross(n, x)
    y = y if y @ ax > 0 else -y
    for q in (1, -1):  # emblem: two swept leaves that meet in a point below
        k = np.linspace(0, 1, 7)
        d = unit(n + x * (q * 0.62 * k ** 0.8)[:, None] + y * (-0.26 + 0.62 * k ** 0.7 - 0.10 * k ** 3)[:, None])
        F.add("pauldron_leaf", "pauldron", "Gold", *sweep(cap(d, 0.0022), half_round(1.0, 0.26, 4), d, scale=0.0185 * np.array([.55, .95, 1.1, 1.05, .9, .6, .06]), crease=60), side=TAG[s])
    F.arm(s, r=(0.045, 0.041, 0.036, 0.030), to=0.62, tris=300)
    F.vambrace(s, r=(0.055, 0.044, 0.040, 0.046), ridge="Gold")
    F.fist(s, "Steel", 0.98, tris=820)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.108, 0.060, 0.090), r=(0.054, 0.063, 0.056, 0.043), tris=800)
for s in (1, -1):
    F.tasset("tasset_cloth", s, 0.560, lambda u: 0.440 - 0.010 * u, 22, 100, r=(0.112, 0.098), off=0.006, mat="Cloak", trim=("Gold", "lb", 0.0105, 0.0045))
    F.tasset("tasset_low", s, 0.560, lambda u: 0.488 - 0.012 * np.sin(np.pi * u), 34, 124, r=(0.114, 0.100), off=0.013, trim=("Gold", "lb", 0.0095, 0.0048))
    F.tasset("tasset", s, 0.588, lambda u: 0.528 - 0.014 * np.sin(np.pi * u) + 0.012 * u, 26, 116, r=(0.114, 0.098), off=0.022, trim=("Gold", "lb", 0.0095, 0.0045), rivets=[(0.22, 0.36, 0.0080)], rivet_mat="Steel")
    F.greave(s, r=(0.060, 0.060, 0.056, 0.053, 0.060))
    F.kneecap(s, w=0.060, up=0.070, down=0.070)
    F.boot(s, (1.08, 1.0, 1.02), mat="Steel")
F.tabard(0.586, 0.345, half=(0.044, 0.056), z=([0.60, 0.50, 0.40, 0.30], [0.112, 0.137, 0.148, 0.151]), mat="Ivory", nv=9)
lily("tabard0_lily", v3(0, 0.428, 0.1490), v3(0, 0.06, 1), (0, 1, 0), 0.085, region="dyn:tabard0")

# ---------------------------------------------------------------- lance or sword
if SWORD:  # knight's sword with the golden wings of the lance
    F.sword(0.600, 0.078, half=0.0300, point=0.085)
    F.guard(top=(0.088, 0.076, 0.062, 0.040), low=(0.050, 0.054, 0.040, 0.018), gem="Sapphire", gem_y=0.066, gem_size=(0.017, 0.022))
    F.grip(-0.100, 0.054, rows=8)
    F.ball_pommel(-0.126, 0.024)
else:
    F.lathe("shaft", "Leather", [(0.0150, -0.330), (0.0150, -0.05), (0.0150, 0.225), (0.0145, 0.560)], 10)
    F.lathe("pommel", "Gold", [(0.0005, -0.408), (0.013, -0.404), (0.0215, -0.388), (0.0205, -0.372), (0.0140, -0.362), (0.0170, -0.356), (0.0170, -0.318), (0.0200, -0.314), (0.0200, -0.302), (0.0145, -0.298)], 12)
    F.lathe("shaft_ring", "Gold", [(0.0145, 0.300), (0.0195, 0.302), (0.0195, 0.316), (0.0145, 0.318)], 12)
    F.lathe("socket", "Gold", [(0.0140, 0.545), (0.0205, 0.548), (0.0205, 0.560), (0.0170, 0.564), (0.0170, 0.580), (0.0225, 0.586), (0.0225, 0.602), (0.0150, 0.610), (0.0125, 0.650), (0.0010, 0.690)], 12)
    F.spearhead(0.600, 0.840, half=0.030, thick=0.012)
    flat = v3(1, 0, 0)
    for s in (1, -1):  # the winged collar, broad side to the picture
        for pts, w in (([(.012, .590), (.045, .612), (.075, .606), (.098, .578)], .024), ([(.012, .586), (.040, .598), (.062, .592), (.080, .566)], .018), ([(.012, .580), (.032, .586), (.048, .580), (.060, .558)], .014)):
            t = np.linspace(0, 1, 7)
            q = spline(np.array([(0, b, s * a) for a, b in pts]), t)
            F.add("lance_wing", "weapon", "Gold", *sweep(F.wp(q), round_profile(6) * [0.5, 0.22], F.bones["weapon"][1][:, 0], scale=w * np.interp(t, [0, .4, .8, 1], [.6, 1, .7, .05]), crease=70))
    # Pennant, blown back along the shaft.
    s_ = np.linspace(0, 1, 9)
    top = np.stack([0 * s_, 0.540 - 0.270 * s_, -0.012 - 0.030 * np.sin(s_ * 2.4) - 0.028 * s_], 1)
    low = np.stack([0.016 * np.sin(s_ * 5), 0.548 - 0.262 * s_, -0.034 - 0.095 * np.sin(np.pi * np.clip(s_ * 0.9 + 0.12, 0, 1)) - 0.012 * s_], 1)
    G = np.array([top + (low - top) * v for v in np.linspace(0, 1, 4)])
    G[..., 0] += 0.010 * np.sin(np.linspace(0, 1, 4) * 3.0)[:, None] * np.sin(s_ * 5 + 0.6)
    for side_ in (1, -1):
        F.plate("pennant", "weapon", F.wp(G), "Ivory", F.wp((0.6 * side_, 0.4, -0.05)), 0.0018, ("Gold", "bl", 0.0085, 0.0030), crease=70)

# ---------------------------------------------------------------- shield
right = [(0.0, 0.225), (0.050, 0.196), (0.100, 0.176), (0.130, 0.172), (0.137, 0.150), (0.137, 0.050), (0.126, -0.030), (0.096, -0.110), (0.050, -0.190), (0.0, -0.262)]
on_s = F.heater_shield(right, 0.085, mat="Enamel", trim="Steel", curve_=1.3, line=0)
z_ = F.bones["shield"][1][:, 2]
R_ = spline(np.array(right, float), np.linspace(0, 1, 20)) * [0.80, 0.84] + [0, -0.002]
F.add("shield_line", "shield", "Gold", *sweep(on_s(np.concatenate([R_, (R_ * [-1, 1])[-2:0:-1]]), 0.0015), half_round(0.0085, 0.0045, 4), z_, closed=True, crease=60))
F.sun("shield_sun", lambda q: (on_s(q + [0, 0.004], 0.0015), np.broadcast_to(z_, (len(q), 3))), 0.092, height=0.010, core=0.36, region="shield")
F.save()
