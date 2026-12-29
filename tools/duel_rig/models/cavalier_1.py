"""The outrider: silver helmet with golden brow and a big blue plume, chestnut curls, blue scarf, plain ash lance with ribbons.
He rides (horse_cavalier.py), without shield or cape; the left hand holds the reins."""
from beast import Rider
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_hair import Mane
from parts_woman import lady

AT = lambda x, y, z: (1.04 * x, 0.914 + 1.04 * (y - 0.801), -0.033 + 1.04 * (z + 0.030))
PLUME = [(-0.004, 1.046, -0.040), (-0.030, 1.105, -0.080), (-0.085, 1.070, -0.150), (-0.118, 0.975, -0.190), (-0.124, 0.880, -0.195)]
SWORD = globals().get("SWORD", False)  # set by cavalier_1_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.090, 0.572, 0.000), "knee": (0.108, 0.330, 0.008), "ankle": (0.128, 0.126, -0.006),
    "shoulder": (0.150, 0.805, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow_r": (-0.214, 0.655, -0.022), "hand_r": (-0.278, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.208, 0.652, -0.030), "hand": (0.236, 0.655, 0.145),         # reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.68},
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.48, 0.136), (0, 0.375, 0.143)]),
               "hairplume0": ("head", 5, [AT(*p) for p in PLUME])},
}
TINTS = {"Cloak": "#22398f", "Enamel": "#2c49a6", "Navy": "#1d2752", "Shirt": "#1c2344", "Leather": "#6d4032", "Glove": "#5c3427", "Boot": "#6d4032", "Sole": "#4b2c22", "Wood": "#7d4a2c"}

F = Rider("cavalier_1", SKELETON, {
    "Skin": painted("cavalier_1_face.png", 0.62, faces=4), "Hair": painted("cavalier_1_hair.png", 0.50, 0.08),
    "Steel": metal("#c1c0db"), "Gold": GOLD, "Sapphire": metal("#1c44c4", 0.14, 0.2, glow=0.25)},
    TINTS)

# ---------------------------------------------------------------- head
FACE = ((0.7745, 0.0110), (0.7760, 0.0135), (0.7820, 0.0220), (0.7905, 0.0325), (0.7990, 0.0415), (0.8075, 0.0485), (0.8160, 0.0540), (0.8245, 0.0580), (0.8416, 0.0622), (0.8590, 0.0648), (0.8790, 0.0660), (0.9000, 0.0665), (0.9200, 0.0660), (0.9500, 0.0610))
H = F.head(scale=1.04, **lady(FACE, width=0.84, nose={"y": 0.8370, "z": 0.1010, "tip": 0.0060, "bridge": 0.0048}, neck=(0.052, 0.046), soft=0.60))
MID, EYE_ROW, PX = 238, 416, 0.103 / 121
at_ = lambda x, y: ((x - MID) * PX, 0.879 + (EYE_ROW - y) * PX)
poly = lambda *p: [at_(*q) for q in p]
drawn_face(H, "cavalier_1_face.png", "faces_cavalier.png", marks=(MID, EYE_ROW, 537), outline=FACE, hide=[
    poly((100, 270), (376, 270), (376, 352), (100, 352)),                                                       # helmet and the roots of the curls
    poly((194, 350), (194, 378), (214, 396), (240, 398), (262, 394), (286, 376), (292, 350)),                   # curls in the middle of the brow
    poly((120, 340), (200, 340), (198, 376), (184, 385), (164, 388), (160, 396), (164, 420), (170, 452), (184, 470), (176, 480), (140, 480), (120, 470)),
    poly((360, 340), (290, 340), (302, 372), (314, 384), (316, 398), (312, 424), (306, 446), (298, 462), (306, 474), (340, 484), (360, 470))])
H.build(tris=2260, hide=lambda c: c[:, 1] > 0.965 - 0.28 * (0.05 - c[:, 2]))
B1, B2 = ("#371509", "#7b3f22", "#b97243", "#8d4b2a"), ("#30120a", "#6b351d", "#a5633a", "#7d4124")
P1, P2 = ("#142566", "#2c50bd", "#6a9bff", "#3e6ade"), ("#101e58", "#2543a6", "#5586f2", "#3358c8")
ribbons(F.picture("cavalier_1_hair.png"), [B1, B2, B1, B2, P1, P2, P1, P2], shine=0.75, dark=0.5)
BROWN, BLUE = (0, 1, 2, 3), (4, 5, 6, 7)
H.hair_cap(tint=0.8, uv=(0.06, 0.12), cut=(0.957, 0.062, 0.76, 0.62), radii=(0.096, 0.100, 0.098), center=(0, 0.908, -0.022))
M = Mane(H, seed=8)


def seen(way, w, **k):
    """One strand by its place in the drawing: (column, row, distance forward)."""
    M.raw([v3(*at_(x, y), z) for x, y, z in way], w, w * 0.66, strip=BROWN, **{**dict(steps=10, sides=5, root=0.6, belly=0.45, point=2.2), **k})


# Curls over the brow, each ending in a hook.
seen([(232, 330, .090), (206, 344, .099), (202, 366, .103), (220, 387, .101), (250, 388, .100)], .0130)
seen([(238, 330, .090), (264, 338, .099), (290, 350, .102), (290, 374, .101), (262, 392, .100)], .0125)
seen([(214, 332, .088), (184, 342, .092), (166, 360, .092), (174, 384, .090), (198, 388, .092)], .0125)
seen([(262, 330, .088), (298, 344, .092), (314, 364, .091), (306, 386, .089), (290, 384, .092)], .0110)
# Both sides, down in front of the cheek plates.
seen([(196, 332, .086), (158, 348, .080), (134, 366, .070), (126, 392, .064), (140, 404, .070)], .0135)
seen([(180, 336, .088), (150, 366, .080), (146, 402, .074), (164, 424, .076), (182, 426, .079)], .0120)
seen([(160, 370, .076), (142, 412, .068), (146, 448, .066), (164, 470, .070), (186, 462, .076)], .0125)
seen([(280, 332, .086), (318, 348, .080), (346, 364, .070), (366, 372, .060), (374, 356, .056)], .0135)
seen([(296, 336, .088), (328, 366, .080), (332, 402, .074), (314, 424, .076), (298, 420, .080)], .0120)
seen([(316, 370, .076), (336, 412, .068), (332, 448, .066), (314, 470, .070), (294, 460, .076)], .0125)
for s in (1, -1):
    c_ = lambda *w: [(MID + s * (x - MID) if s > 0 else 2 * MID - x, y, z) for x, y, z in w]
    seen(c_((300, 330, .070), (330, 360, .058), (338, 396, .046), (326, 432, .044), (340, 462, .040)), .0170)
    seen(c_((306, 330, .050), (334, 362, .036), (340, 404, .024), (330, 446, .022), (344, 482, .018)), .0190)
    seen(c_((318, 350, .062), (344, 384, .052), (342, 424, .044), (318, 446, .052), (302, 440, .062)), .0125)
# Nape: thick curls below the rim that turn up at their ends.
for i, az in enumerate((104, 123, 142, 161, 180, 199, 218, 237, 256)):
    s = -1 if i % 2 else 1
    M.flow([(az, .880, .092), (az, .835, .098), (az + 4 * s, .808, .100), (az + 12 * s, .796, .116), (az + 20 * s, .812, .130)], .026, h=.018, steps=8, sides=5, root=.8, belly=.45, point=2.2, strip=BROWN)
for i, az in enumerate((113, 132, 151, 170, 190, 209, 228, 247)):
    s = 1 if i % 2 else -1
    M.flow([(az, .870, .090), (az, .815, .096), (az + 5 * s, .790, .096), (az + 12 * s, .774, .106), (az + 18 * s, .782, .120)], .026, h=.018, steps=8, sides=5, root=.8, belly=.45, point=2.2, strip=BROWN)
M.done()

# ---------------------------------------------------------------- helmet
BELL = dict(top=1.034, front=0.950, back=0.895, radii=(0.103, 0.122), z=-0.012)
on = H.helmet(**BELL, mat="Steel", band=None, power=0.92, rows=7, count=28)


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


# Two golden ribs over the brow, from temple to temple, ending in small knobs.
AZ = np.linspace(-104, 104, 29)
fall_ = (np.abs(AZ) / 104) ** 1.9
low_, top_ = 0.9475 - 0.0160 * fall_, 0.9800 - 0.0385 * fall_
G = np.array([bell(AZ, low_ + (top_ - low_) * v, 0.0050 + 0.0040 * math.sin(math.pi * v))[0] for v in np.linspace(0, 1, 5)])
G[0] += unit(G[0] * [1, 0, 1]) * 0.0030  # stands forward like a small peak
H.add("brow", "Gold", *sheet(G, 0.0060, crease=50, center=(0, 0.95, -0.012)), ao=0.7)
p, n = bell(AZ, 0.9870 - 0.0440 * fall_, 0.0030)
H.add("brow", "Gold", *sweep(p, half_round(0.0135, 0.0085, 5), n, crease=60), ao=0.7)
for s in (1, -1):
    p, n = bell(104.0 * s, 0.9385, 0.006)
    H.add("brow_knob", "Gold", *dome(p[0], n[0], 0.0125, 0.012, 10, 3), ao=0.7)
# Seams of the bell and the collar that holds the plume.
for a in (-14, 14, 166, 194):
    q = np.array([on(a, v) for v in np.linspace(0.42 if abs(a) < 90 else 0.05, 0.93, 7)])
    H.add("seam", "Steel", *sweep(q[:, 0] + q[:, 1] * 0.001, half_round(0.0030, 0.0022, 3), q[:, 1], crease=60), ao=0.7)
root, up = v3(-0.002, 1.030, -0.030), unit(v3(-0.10, 1.0, -0.22))
x_ = unit(np.cross(up, v3(0, 0, 1)))
z_ = np.cross(x_, up)
a_ = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
G = np.array([root + up * h + (x_ * np.cos(a_) + z_ * np.sin(a_)) * r for r, h in ((.0360, -.010), (.0375, .002), (.0375, .008), (.0325, .010), (.0325, .015), (.0365, .017), (.0365, .026), (.0250, .029), (.004, .027))])
P = outward(grid_tris(G, wrap_u=True), root)
H.add("plume_collar", "Gold", P, corner_normals(P, 45), ao=0.7)
# Cheek and neck guard in one piece: a long point before the ear, an arch over it, flared behind.
side = np.linspace(66, 294, 41)
half_ = np.minimum(side, 360 - side)
low = np.interp(half_, [66, 72, 80, 90, 104, 180], [0.838, 0.806, 0.803, 0.815, 0.822, 0.818])
flare = np.interp(half_, [66, 90, 180], [0.000, 0.012, 0.030])
top_y = np.array([on(a, 0.0)[0][1] for a in side]) + 0.012
G = []
for v in np.linspace(0, 1, 6):
    p = np.array([on(a, 0.0)[0] for a in side])
    r = unit((p - v3(0, 0, BELL["z"])) * [1, 0, 1])
    G.append(p * [1, 0, 1] + r * (0.003 + flare * v ** 1.8 - 0.020 * v ** 1.3 * smoothstep(98, 72, half_))[:, None] - v3(0, 0, 1) * (0.012 * v * np.exp(-((half_ - 66) / 12) ** 2))[:, None] + v3(0, 1, 0) * (top_y + (low - top_y) * v)[:, None])
G = np.array(G)
mid = v3(0, 0.87, BELL["z"])
nn = surface_normals(G, mid)
H.add("guard", "Steel", *sheet(G, 0.0050, crease=50, center=mid, back=True), ao=0.75)
k = (half_ > 92)
H.add("guard_trim", "Gold", *rim(G[-1][k], unit(G[-2][k] - G[-1][k]), nn[-1][k], 0.0105, 0.0055), ao=0.7)
for i0 in (slice(0, 1), slice(-1, None)):  # raised front edges
    H.add("guard_edge", "Steel", *sweep(G[:, i0][:, 0], half_round(0.0050, 0.0035, 4), nn[:, i0][:, 0], crease=60), ao=0.7)
for s in (1, -1):
    a = np.radians(np.linspace(-78, 78, 13))
    i = np.argmin(np.abs(side - (180 + s * -92)))
    c = at(G, i / (len(side) - 1), 0.58)
    n = at(nn, i / (len(side) - 1), 0.58)
    H.add("cheek_stud", "Gold", *dome(c + n * 0.002, n, 0.0135, 0.0095, 12, 3), ao=0.7)
    H.add("cheek_stud", "Gold", *sweep(c + n * 0.003 + (np.stack([np.cross(n, v3(0, 1, 0))] * 12) * np.cos(np.linspace(0, 2 * np.pi, 12, endpoint=False))[:, None] + v3(0, 1, 0) * np.sin(np.linspace(0, 2 * np.pi, 12, endpoint=False))[:, None]) * 0.0135, round_profile(5) * 0.0026, n, closed=True, crease=80), ao=0.7)
    j = np.linspace(100, 158, 13)  # arch over the ear
    pts = np.array([at(G, np.interp(180 + -s * (180 - q), side, np.linspace(0, 1, len(side))), 0.84 - 0.56 * math.sin(math.pi * t) ** 0.7) for q, t in zip(j, np.linspace(0, 1, 13))])
    H.add("guard_arch", "Steel", *sweep(pts, half_round(0.0055, 0.0042, 4), unit(pts - mid), crease=60), ao=0.7)

# Plume: big feathers that rise from the collar, turn over and fall back and to his right.
rng = np.random.default_rng(5)
R0 = v3(*PLUME[0])
back, right = unit(v3(-0.50, 0, -0.86)), unit(v3(-0.86, 0, 0.50))
feathers = [  # turn sideways, height of the bow, reach, height of the tip, width
    (0.80, .090, .135, 1.060, .042), (0.35, .098, .170, 1.030, .046), (-0.10, .100, .185, 1.010, .048), (-0.55, .092, .165, 1.020, .044),
    (0.62, .078, .190, 0.955, .048), (0.18, .086, .218, 0.935, .050), (-0.30, .082, .205, 0.940, .049), (1.00, .062, .140, 0.985, .040),
    (0.42, .062, .208, 0.880, .050), (-0.05, .068, .222, 0.862, .052), (-0.50, .060, .188, 0.885, .048),
    (0.20, .040, .182, 0.815, .046), (-0.22, .038, .172, 0.830, .044), (-0.95, .076, .095, 1.050, .036)]
for turn, rise, far, tip, w in feathers:
    d = unit(back * math.cos(turn) + right * math.sin(turn))
    pts = [R0 - v3(0, 0.012, 0) + d * 0.004, R0 + v3(0, rise * 0.72, 0) + d * far * 0.12, R0 + v3(0, rise, 0) + d * far * 0.42]
    end = v3(*(R0 + d * far)[[0]], tip, (R0 + d * far)[2])
    pts += [(pts[-1] + end) / 2 + d * far * 0.20 + v3(0, 0.022, 0), end]
    M.raw(pts, w, w * 0.46, chain="hairplume0", strip=BLUE, steps=11, sides=6, root=0.50, belly=0.52, point=2.4)
q = M.items[("hairplume0", M.fall)]
P, N, uv = (np.concatenate([i[j] for i in q]) for j in range(3))
M.items = {}
H.add("plume", "Hair", P, N, uv, ao=0.7, region="dyn:hairplume0", share=smoothstep(0.03, 0.16, np.linalg.norm(P - R0, axis=-1)))

# ---------------------------------------------------------------- trunk
F.trunk([(0.558, 0.102, 0.090, 0.082), (0.620, 0.099, 0.090, 0.081), (0.690, 0.110, 0.104, 0.088), (0.762, 0.123, 0.114, 0.094), (0.822, 0.112, 0.092, 0.088), (0.862, 0.076, 0.060, 0.066)])
F.cuirass(0.590, 0.854)
arch = lambda y, k: (lambda a: y - k * (np.abs(a) / 62) ** 2)
F.trunk_plate("belly", 0.606, arch(0.690, 0.012), -80, 80, off=0.004, keel=0.004)
F.trunk_plate("breast", arch(0.684, 0.010), 0.828, -78, 78, off=0.009, keel=0.004)
for s in (1, -1):  # crossed golden lines
    F.trunk_band("cross", lambda a, s=s: 0.744 + 0.050 * (s * a) / 70, -70, 70, "Gold", 0.0085, 0.0040, 0.0125, 25)
# Blue strap from the left shoulder to the right hip, round the back again.
F.trunk_band("strap", lambda a: 0.628 + (0.826 - 0.628) * (a + 52) / 86, -52, 21, "Enamel", 0.030, 0.0055, 0.0150, 21)
F.trunk_band("strap_back", lambda a: 0.826 - (0.826 - 0.628) * (a - 146) / 82, 146, 228, "Enamel", 0.030, 0.0055, 0.0060, 17)
p, n = F.T.on(np.array([0.750]), np.radians([1.0]), 0.0190)
F.disc("strap_clasp", "torso", "Gold", p[0], n[0], 0.0205, 0.0120)
F.belt(0.606, w=0.040, size=(0.034, 0.030))


# ---------------------------------------------------------------- scarf and collar
def open_front(p, d):
    return carve(d, ball(p, (0, 0.878, 0.060), (0.058, 0.040, 0.075)), 0.012)


cowl = F.cowl([
    cloth_roll(0.104, 0.106, 0.858, front=0.020, back=0.002, r=0.019, z=-0.026),
    cloth_roll(0.128, 0.134, 0.842, front=0.034, back=0.026, point=0.5, r=0.021, r_back=0.024, z=-0.024, tilt=-0.004, turn=-6),
    cloth_roll(0.136, 0.146, 0.826, front=0.050, back=0.066, point=0.8, r=0.018, r_back=0.026, z=-0.022, tilt=-0.004),
], base=(0.112, 0.026, 0.066), base_y=0.832, extra=open_front, tris=1500)
for name, a0, a1 in (("collar_l", 9, 178), ("collar_r", 182, 351)):
    a = np.radians(np.linspace(a0, a1, 17))
    G = np.array([np.stack([np.sin(a) * r, y - 0.012 * np.cos(a) * (1 - t) - 0.006 * np.cos(a) * t, np.cos(a) * (r + 0.004) - 0.030], -1) for r, y, t in ((0.083, 0.898, 1), (0.075, 0.876, 0.5), (0.071, 0.852, 0))])
    F.plate(name, "chest", G, "Navy", (0, 0.88, -0.03), 0.005, ("Gold", "tl" if a0 < 90 else "tr", 0.0085, 0.0045), back=True)
p = v3(0, 0.806, 0.1000)
hit, nn = F.on_field(cowl, 0.0, 0.806) if callable(cowl) else (p, v3(0, 0.1, 1))
n = unit(v3(0, 0.12, 1))
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)[:, None]
F.add("scarf_ring", "chest", "Gold", *sweep(np.asarray(hit) + n * 0.006 + (v3(1, 0, 0) * np.cos(a) + np.cross(n, v3(1, 0, 0)) * np.sin(a)) * 0.0215, round_profile(6) * 0.0062, n, closed=True, crease=80))

# ---------------------------------------------------------------- arms
point = lambda q: -0.020 * np.exp(-(q / 34) ** 2)
PROFILE = [(0.001, 0.050), (0.046, 0.043), (0.078, 0.018), (0.093, -0.018)]
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.062, 0.004), (0.078, -0.030), (0.087, -0.064)], (-122, 122), region="lame", nv=4, dip=point, trim=("Gold", "lbr", 0.0115, 0.0052))
    F.shoulder_plate("pauldron", s, PROFILE, (-134, 134), mat="Steel", closed=True, dip=point, trim=("Gold", "b", 0.0130, 0.0058), rivets=[(0.17, 0.70, 0.0100), (0.83, 0.70, 0.0100)])
    ax, out, fwd = F.shoulder_frame(s)
    c0 = F.j("uarm_" + TAG[s]) + v3(0.012 * s, 0, 0)
    prof = spline(np.array(PROFILE + [(0.098, -0.060)]), np.linspace(0, 1, 90))

    def cap(d, off):  # on the shoulder cap in a direction
        h, w = d @ ax, np.sqrt(np.maximum(1 - (d @ ax) ** 2, 0))
        return c0 + d * (np.interp(np.arctan2(h, w), np.arctan2(prof[:, 1], prof[:, 0])[::-1], np.hypot(prof[:, 0], prof[:, 1])[::-1]) + off)[:, None]
    g = np.radians(np.linspace(-74, 74, 15))[:, None]  # golden line from front to back above the stone
    d = unit(ax * (0.34 + 0.42 * np.cos(g)) + out * np.cos(g) * 0.46 + fwd * np.sin(g) * 0.95)
    F.add("pauldron_line", "pauldron", "Gold", *sweep(cap(d, 0.0025), half_round(0.0100, 0.0045, 4), d, crease=60), side=TAG[s])
    n = unit(out * 0.90 + ax * 0.30 + fwd * 0.42)
    x = unit(fwd - n * (fwd @ n))
    y = np.cross(n, x)
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    oval = lambda k, off: cap(unit(n + (x * np.cos(a) * 0.0265 + y * np.sin(a) * 0.0170) * k / 0.050), off)
    G = np.array([oval(k, 0.0015 + 0.0085 * math.sqrt(1 - k * k)) for k in (1.0, 0.85, 0.6, 0.3, 0.001)])
    P = outward(grid_tris(G, wrap_u=True), c0)
    F.add("pauldron_gem", "pauldron", "Sapphire", P, corner_normals(P, 70), side=TAG[s])
    F.add("pauldron_frame", "pauldron", "Leather", *sweep(oval(1.06, 0.0020), round_profile(5) * 0.0036, n, closed=True, crease=80), side=TAG[s])
    F.arm(s, r=(0.045, 0.041, 0.036, 0.030), to=0.62, tris=320)
    F.vambrace(s, r=(0.054, 0.043, 0.039, 0.045), ridge="Gold")
    F.fist(s, "Glove", 0.96, tris=900)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.108, 0.060, 0.090), r=(0.056, 0.066, 0.058, 0.043))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.476 - 0.012 * np.sin(np.pi * u), 26, 120, r=(0.114, 0.100), off=0.012, trim=("Gold", "lb", 0.0095, 0.0048), rivets=[(0.20, 0.72, 0.0085)])
    F.tasset("tasset", s, 0.588, lambda u: 0.522 - 0.014 * np.sin(np.pi * u) + 0.012 * u, 22, 112, r=(0.114, 0.098), off=0.021, trim=("Gold", "lb", 0.0095, 0.0045), rivets=[(0.22, 0.36, 0.0085)])
    F.greave(s, r=(0.059, 0.058, 0.055, 0.052, 0.058))
    F.kneecap(s, w=0.056)
    F.boot(s, (1.08, 1.0, 1.00))
F.tabard(0.586, 0.375, half=(0.038, 0.050), z=([0.60, 0.50, 0.40, 0.30], [0.110, 0.133, 0.144, 0.147]), mat="Enamel", nv=8)

# ---------------------------------------------------------------- lance or sword
if SWORD:  # a trooper's long blade
    F.sword(0.600, 0.070, half=0.0270, point=0.080)
    F.guard(span=0.098)
    F.grip(-0.096, 0.050, rows=8)
    F.ball_pommel(-0.120, 0.0225)
else:
    F.lathe("shaft", "Wood", [(0.0150, -0.345), (0.0150, -0.05), (0.0150, 0.225), (0.0145, 0.600)], 10)
    F.lathe("pommel", "Gold", [(0.0005, -0.408), (0.013, -0.403), (0.0225, -0.384), (0.0215, -0.368), (0.0150, -0.356), (0.0210, -0.352), (0.0210, -0.334), (0.0145, -0.330)], 14)
    F.lathe("ribbon_knot", "Cloak", [(0.0140, 0.570), (0.0190, 0.573), (0.0190, 0.594), (0.0140, 0.598)], 12)
    F.lathe("socket", "Gold", [(0.0140, 0.596), (0.0215, 0.600), (0.0215, 0.612), (0.0185, 0.616), (0.0185, 0.630), (0.0225, 0.634), (0.0225, 0.648), (0.0120, 0.652)], 14)
    F.lathe("spearhead", "Steel", [(0.0100, 0.640), (0.0120, 0.662), (0.0330, 0.702), (0.0200, 0.765), (0.0004, 0.840)], 4, crease=20)
    for ln, w, bend, ph in ((0.225, 0.040, 0.060, 0.0), (0.170, 0.036, 0.100, 2.0)):  # two ribbons, blown back along the shaft, broad side to the picture
        s_ = np.linspace(0, 1, 8)
        path = np.stack([0.012 * np.sin(s_ * 6 + ph) * s_, 0.584 - ln * s_, -(0.014 + bend * np.sin(s_ * 1.8) + 0.010 * np.sin(s_ * 7 + ph) * s_)], 1)
        way = np.gradient(path, axis=0)
        across = unit(np.cross(way, v3(1, 0, 0)))
        half_w = w / 2 * np.array([.5, .8, .95, 1.05, 1.15, 1.2, 1.25, 1.25])
        G = np.array([path + across * (half_w * q)[:, None] + way / np.linalg.norm(way, axis=1, keepdims=True) * (0.018 * q * (s_ > 0.9))[:, None] for q in (-1, 0, 1)])
        F.add("ribbon", "weapon", "Cloak", *sheet(F.wp(G), 0.0035, crease=70, center=F.wp((0.5, 0.4, 0))))

F.save()
