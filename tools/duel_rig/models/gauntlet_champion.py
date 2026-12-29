"""The gauntlet champion: big bald man with a full beard, golden mask pushed up on the brow between laurel leaves, red drape with a medal, dark plate with one spiked arm, spear."""
from face_drawn import drawn_face
from parts import *
from parts_finery import circlet
from parts_head import human_ear
from parts_man import man
from parts_poles import outline_blade
from parts_props import *

S_ = 1.25  # he is stocky: the head is large for the body
SKELETON = {
    "hip": (0.096, 0.560, 0.000), "knee": (0.120, 0.318, 0.008), "ankle": (0.148, 0.126, -0.006),
    "shoulder": (0.176, 0.812, -0.012), "neck": (0, 0.914, -0.034), "waist": 0.600,
    "elbow": (0.240, 0.660, -0.022), "hand": (0.302, 0.482, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.800, "base": 0.500},
    "cape": [(0.130, 0.815, -0.095), (0.180, 0.580, -0.135), (0.262, 0.165, -0.125)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.128), (0, 0.45, 0.148), (0, 0.300, 0.154)])},
}
F = Fighter("gauntlet_champion", SKELETON, {
    "Skin": painted("gauntlet_champion_face.png", 0.60, faces=4), "Dark": metal("#413c42", 0.38, 0.40), "Steel": metal("#6c666c", 0.32, 0.50), "Gold": GOLD, "Silver_": metal("#cfcdd6"),
    "Cloth": matte("#2a2527", 0.82), "Mail": metal("#5c5a62", 0.42, 0.40), "Cloak": matte("#a8261f", 0.80), "Hole": matte("#2c2423", 0.85),
    "Leather": matte("#35302f", 0.62), "Glove": matte("#3f393b", 0.66), "Boot": matte("#40383a", 0.55), "Sole": matte("#3a2f2e", 0.74), "Wood": matte("#643829", 0.55),
})
# ---------------------------------------------------------------- head
FACE = ((0.7760, 0.0110), (0.7800, 0.0200), (0.7850, 0.0325), (0.7920, 0.0470), (0.8000, 0.0560), (0.8100, 0.0600), (0.8200, 0.0610), (0.8400, 0.0604), (0.8600, 0.0602), (0.8800, 0.0618), (0.9000, 0.0600), (0.9200, 0.0570), (0.9400, 0.0500))
HEAD = man(FACE, chin=0.010, width=0.655, ear=0, socket=1.6, soft=0.45, under=0.28, neck=(0.058, 0.055), nose={"y": 0.8440, "z": 0.1125, "tip": 0.0088, "bridge": 0.0062, "wing": 0.0088, "wing_x": 0.0125})


EAR = {"width": 0.740, "ear": 0.95, "ear_low": 0.018, "ear_turn": -38, "ear_from": 0.060}  # small ears that stand off a narrow skull


def low(p):
    """The bald skull is lower and shorter than the one that carries hair."""
    y, z = p[..., 1], p[..., 2]
    return np.stack([p[..., 0], y + 0.60 * np.maximum(0, y - 0.900), np.where(z < -0.020, -0.020 + (z + 0.020) * 1.20, z)], -1)


def dome_(p, d):
    """Round bald top, and the beard that stands out below the lip."""
    d = common(d * 0.8, ball(np.stack([p[..., 0], np.maximum(p[..., 1], 0.872), p[..., 2]], -1), (0, 0.872, 0.0), (0.082, 0.084, 0.112)), 0.014)
    d = join(d, ball(p, (0, 0.8010, 0.0560), (0.0450, 0.0235, 0.0440)), 0.018)
    return join(d, human_ear(mirror(p) + v3(0, EAR["ear_low"], 0), EAR["ear"], EAR["width"], EAR["ear_turn"])[0], 0.005)


shape, (calm, share) = HEAD["field"], HEAD["soft"]
HEAD["shape"].update(EAR)
H = F.head(scale=S_, **{**HEAD, "field": lambda p: dome_(p, shape(low(p))), "soft": (lambda p: dome_(p, calm(low(p))), share)})
drawn_face(H, "gauntlet_champion_face.png", "faces_gauntlet_champion.png", marks=(197, 369, 578), outline=FACE,
           hide=[[(-0.085, 0.985), (-0.085, 0.866), (-0.0625, 0.866), (-0.0600, 0.886), (-0.0540, 0.898), (-0.0440, 0.9060), (-0.0265, 0.9060), (0, 0.9220),
                  (0.0265, 0.9060), (0.0440, 0.9060), (0.0540, 0.898), (0.0600, 0.886), (0.0625, 0.866), (0.085, 0.866), (0.085, 0.985)]],
           keep=[[(0.054, 0.842), (0.054, 0.868), (0.026, 0.874), (0.026, 0.842)], [(-0.056, 0.842), (-0.056, 0.858), (-0.028, 0.871), (-0.026, 0.864), (-0.046, 0.842)], [(-0.075, 0.76), (-0.075, 0.856), (-0.050, 0.856), (0.050, 0.856), (0.075, 0.856), (0.075, 0.76)]],
           spread=[(1, 0.770, 0.841, 0.042), (-1, 0.770, 0.841, 0.042)])
H.build(2900)
band = circlet(H, [(0, 0.9320), (17, 0.9170), (34, 0.9180), (52, 0.9120), (72, 0.9010), (100, 0.8900), (180, 0.8660)], "Gold", w=0.0130, h=0.0075, count=60, off=0.0030)
# The mask: pushed up on the brow, leaning back, two eye holes.
top = np.array([(0, 0, 0.9725, 0.052), (15, 0.0170, 0.9675, 0.052), (30, 0.0330, 0.9605, 0.048), (45, 0.0470, 0.9520, 0.040), (62, 0.0590, 0.9420, 0.026), (76, 0.0660, 0.9280, 0.012)])


def mask(a, v, off=0.0):
    """Point and normal of the mask: a degrees to the left, v from the band (0) to the upper edge (1)."""
    def p(a, v):
        b, n = band(a)
        t = np.array([math.copysign(1, a) * np.interp(abs(a), top[:, 0], top[:, 1]), np.interp(abs(a), top[:, 0], top[:, 2]), np.interp(abs(a), top[:, 0], top[:, 3])])
        return b + n * 0.001 + (t - b) * v + (n * 0.9 + v3(0, 0.5, 0)) * 0.0110 * math.sin(math.pi * v) + v3(0, 0, 0.0040) * max(0, 1 - abs(a) / 11)
    q = p(a, v)
    e = p(min(a + 2, 76), v) - p(max(a - 2, -76), v), p(a, min(v + 0.03, 1)) - p(a, max(v - 0.03, 0))
    n = unit(np.cross(*e))
    n = n if n @ v3(0, 0.3, 1) > 0 else -n
    return q + n * off, n


def petal(name, region, a, b, n, w, h):
    """Small ridged leaf from a to b."""
    a, b = v3(*a), v3(*b)
    n = unit(n - unit(b - a) * (n @ unit(b - a)))
    x = np.cross(unit(b - a), n)
    G = np.array([[a + (b - a) * t + x * w * k * u + n * h * (1 - abs(u)) * r for u in (-1, 0, 1)] for t, k, r in ((0, .20, .5), (.28, .86, 1), (.60, .84, 1), (.84, .42, .7), (1, .01, .1))])
    P, N = sheet(G, 0.0022, crease=24, center=(a + b) / 2 - n * 0.05, back=region == "head")
    F.add(name, region, "Gold", P, N, ao=0.5)


az = np.array([-76, -64, -52, -42, -32, -22, -11, 0, 11, 22, 32, 42, 52, 64, 76.0])
G = np.array([[mask(a, v)[0] for a in az] for v in np.linspace(1, 0, 6)])
H.add("mask", "Gold", *sheet(G, 0.0040, crease=28, center=v3(0, 0.90, -0.02)), ao=0.5)
e, n = zip(*(mask(a, 0.985, 0.0005) for a in az))
H.add("mask_edge", "Gold", *sweep(np.array(e), half_round(0.0075, 0.0034, 4), np.array(n), crease=60), ao=0.5)
e, n = zip(*(mask(0, v, 0.0005) for v in np.linspace(0.02, 1, 7)))
H.add("mask_keel", "Gold", *sweep(np.array(e), half_round(0.0060, 0.0030, 4), np.array(n), crease=30), ao=0.5)
for s in (1, -1):
    q = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    u, w = 15.0 * np.cos(q), 0.29 * np.sin(q) * (1 + 0.18 * np.cos(q) * -1)
    pts, ns = zip(*(mask(s * (22.5 + i), 0.50 - 0.0125 * i + j, 0.0008) for i, j in zip(u, w)))
    pts, ns = np.array(pts), np.array(ns)
    mid = np.array(mask(s * 22.5, 0.50, 0.0014)[0])
    inner = [np.array([mask(s * (22.5 + i * k), 0.50 + (-0.0125 * i + j) * k, 0.0012)[0] for i, j in zip(u, w)]) for k in (1.0, 0.55)]
    P = np.concatenate([grid_tris(np.array(inner), wrap_u=True), [[inner[1][i], inner[1][(i + 1) % 18], mid] for i in range(18)]])
    P = facing(P, np.broadcast_to(ns.mean(0), P.shape))
    H.add("mask_hole", "Hole", P, corner_normals(P, 60), ao=0.3)
    H.add("mask_hole_rim", "Gold", *sweep(pts, half_round(0.0052, 0.0044, 4), ns, closed=True, crease=60), ao=0.5)
    # Laurel: (root z, y), (tip x, y, z), half width; from the boss above the ear forwards and up.
    for (rx, ry, rz), (tx, ty, tz), w in (((.0740, .9215, .0080), (.0480, .9680, .0330), .0072), ((.0780, .9240, .0010), (.0680, .9660, .0040), .0080), ((.0790, .9120, .0060), (.0670, .9430, .0320), .0070),
                                          ((.0800, .9130, -.0030), (.0830, .9450, -.0130), .0076), ((.0800, .9030, .0040), (.0760, .9230, .0260), .0062), ((.0810, .9020, -.0090), (.0890, .9240, -.0250), .0070),
                                          ((.0810, .8930, -.0100), (.0920, .9040, -.0290), .0060)):
        a, b = H.place(v3(rx * s, ry, rz)), H.place(v3(tx * s, ty, tz))
        petal("laurel", "head", a, b, v3(s * 0.8, 0.10, 0.62), w * S_ * 1.18, 0.0050)
    c = H.place(v3(0.0815 * s, 0.8950, -0.0030))
    turned_piece(F, "laurel_boss", "head", "Gold", [(0.0170, -0.010), (0.0170, 0.0040), (0.0140, 0.0062), (0.0118, 0.0040), (0.0100, 0.0042), (0.0070, 0.0090), (0.0004, 0.0105)], c, v3(s, 0.05, 0.10), 14)

# ---------------------------------------------------------------- trunk
F.trunk([(0.520, 0.116, 0.110, 0.098), (0.590, 0.116, 0.112, 0.100), (0.675, 0.126, 0.122, 0.104), (0.750, 0.140, 0.130, 0.110), (0.812, 0.134, 0.112, 0.104), (0.860, 0.096, 0.080, 0.084)])
F.cuirass(0.578, 0.852, "Cloth")
F.trunk_plate("breast", 0.660, lambda a: 0.772 + 0.00072 * np.abs(a), -76, 76, mat="Dark", off=0.007, keel=0.006, trim=("Gold", "t", 0.0190, 0.0070), rivets=[(0.80, 0.42, 0.0090)])
F.trunk_plate("belly", 0.600, 0.664, -76, 76, mat="Dark", off=0.004, trim=("Gold", "t", 0.0130, 0.0050))
rows = [0.832, 0.818, 0.804, 0.791]
def net(u, y):
    p, n = F.T.on(np.array([y]), np.radians(np.array([u])), 0.0045)
    return p[0], n[0]
mail(F, "mail", "chest", "Mail", net, lambda y: np.arange(56, 72, 8.4) if y > 0.826 else np.arange(-20, 62 if y > 0.80 else 24 if y > 0.785 else 20, 8.4), rows, r=0.0112, thick=0.0032, count=6)
mail(F, "mail", "chest", "Mail", net, lambda y: np.arange(140, 222, 10.0), [0.858], r=0.0112, thick=0.0032, count=6)
F.belt(0.587, mat="Leather", w=0.050, off=0.0125, size=(0.0430, 0.0365))
stand_collar(F, 0.826, 0.908, (0.100, 0.108), (0.106, 0.104), -0.022, open_=2.5, open_top=4, mat="Cloth", trim=("Gold", 0.0145, 0.0065), notch=0.034, back_up=0.004)

# ---------------------------------------------------------------- cape and drape
F.cape(mat="Cloak", width=(0.134, 0.182, 0.240), wrap=(62, 84, 98), depth=(0.032, 0.076, 0.155), z=(-0.082, -0.092, -0.094), hem=0.160, top=0.826, folds=5, fold=0.034, wave=0.0, nu=25, nv=9, trim=("Gold", "b", 0.0340, 0.0065))
# Across the breast: folds that fan out from the medal to his left hip.
for q, h in ((((-50, .782), (-20, .768), (15, .742), (50, .714), (86, .696)), .0150), (((-52, .768), (-26, .746), (8, .714), (45, .688), (87, .670)), .0185), (((-55, .754), (-33, .722), (-2, .688), (38, .662), (88, .645)), .0195),
             (((-58, .740), (-41, .698), (-14, .660), (28, .637), (86, .622)), .0185), (((-62, .728), (-50, .688), (-28, .648), (12, .626), (78, .612)), .0150)):
    q = spline(np.array(q, float), np.linspace(0, 1, 15))
    p, n = F.T.on(q[:, 1], np.radians(q[:, 0]), 0.0110)
    F.add("drape", "torso", "Cloak", *sweep(p, half_round(0.0420, h, 6), n, scale=np.linspace(0.74, 1.0, 15), crease=70))
# Over his right shoulder, and hanging behind from one shoulder to the other.
ax, out, fwd = F.shoulder_frame(-1)
c0 = F.j("uarm_r") + v3(-0.004, 0, 0)
coils = []
for r, h, thick in ((0.040, 0.062, 0.0240), (0.076, 0.044, 0.0250), (0.096, 0.014, 0.0250), (0.105, -0.018, 0.0215)):
    a = np.linspace(-np.pi, np.pi, 26, endpoint=False)
    coils.append(((c0 + ax * h + out * (np.cos(a) * r)[:, None] + fwd * (np.sin(a) * r * 0.98)[:, None]), thick * (0.80 + 0.20 * np.cos(a))))


def shoulder(p):
    d = ball(p, c0 - ax * 0.010, (0.090, 0.066, 0.086))
    for path, radii in coils:
        d = join(d, loop_field(p, path, radii), 0.004)
    return d


P, N = field_mesh(shoulder, c0 - 0.17, c0 + 0.17, 0.0065, 1000)
F.add("drape_shoulder", "pauldron", "Cloak", P, N, side="r")
hung = []
for y, sag, z, thick, x0, x1 in ((0.880, 0.034, -0.122, 0.021, 0.108, -0.120), (0.872, 0.076, -0.144, 0.025, 0.122, -0.150), (0.858, 0.124, -0.164, 0.027, 0.130, -0.172), (0.836, 0.172, -0.178, 0.025, 0.134, -0.186)):
    t = np.linspace(0, 1, 11)
    path = np.stack([x0 + (x1 - x0) * t, y - 0.012 * (1 - t) - sag * np.sin(np.pi * t) ** 1.25, -0.030 + (z + 0.030) * np.sin(np.pi * np.clip(t, 0, 1)) ** 0.62], -1)
    hung.append((path, thick * (0.68 + 0.42 * np.sin(np.pi * (0.12 + 0.80 * t)))))


def behind(p):
    d = None
    for path, radii in hung:
        e = chain(p, list(path), list(radii))
        d = e if d is None else join(d, e, 0.014)
    return d


P, N = field_mesh(behind, (-0.24, 0.60, -0.20), (0.20, 0.92, 0.02), 0.0065, 1500)
F.add("drape_back", "chest", "Cloak", P, N)
# The medal with a laurel wreath.
mc, mn = v3(-0.113, 0.801, 0.119), unit(v3(-0.30, 0.16, 1))
turned_piece(F, "medal", "chest", "Gold", [(0.0500, -0.016), (0.0500, 0.005), (0.0470, 0.0085), (0.0400, 0.0085), (0.0380, 0.0050)], mc, mn, 26)
turned_piece(F, "medal_field", "chest", "Hole", [(0.0385, 0.0045), (0.0005, 0.0050)], mc, mn, 20)
mx = unit(np.cross(v3(0, 1, 0), mn))
my = np.cross(mn, mx)
for s in (1, -1):
    for i in range(5):
        t = D(-82 + 30 * i)
        p = mc + mn * 0.0055 + (mx * s * math.cos(t) + my * math.sin(t)) * 0.0235
        way = -mx * s * math.sin(t) + my * math.cos(t)
        for q in ((0.55, -0.62) if i < 4 else (0.0,)):
            petal("wreath", "chest", p, p + unit(way + (mx * s * math.cos(t) + my * math.sin(t)) * q) * 0.0165, mn, 0.0046, 0.0030)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    if s > 0:
        F.shoulder_plate("lame", s, [(0.076, 0.000), (0.090, -0.036), (0.100, -0.076)], (-132, 132), region="lame", nv=4, mat="Dark", trim=("Gold", "lbr", 0.0170, 0.0065))
        F.shoulder_plate("pauldron", s, [(0.001, 0.060), (0.055, 0.053), (0.092, 0.022), (0.107, -0.028)], (-138, 138), closed=True, mat="Dark", trim=("Gold", "b", 0.0190, 0.0070))
    else:
        F.shoulder_plate("lame", s, [(0.080, -0.010), (0.092, -0.044), (0.101, -0.080)], (-132, 132), region="lame", nv=4, mat="Dark", trim=("Gold", "lbr", 0.0170, 0.0065))
    F.arm(s, mat="Cloth", r=(0.052, 0.050, 0.047, 0.038), to=0.66)
    G = F.vambrace(s, r=(0.066, 0.053, 0.046, 0.052), trims=(("Gold", 0.0210, 0.0070), ("Gold", 0.0190, 0.0072)), mat="Dark" if s > 0 else "Steel", rivets=[(a, k, 0.0080) for a in (-42, 42) for k in (0.36, 0.70)] if s > 0 else ())
    F.fist(s, "Glove", 1.08, **({} if s < 0 else {"second": True}))
    if s > 0:  # two spikes on the outside
        el, wr, fa, o, side = F.forearm_frame(s)
        for k in (0.34, 0.70):
            p = at(np.concatenate([G, G[:, :1]], 1), 0.0, k)
            turned_piece(F, "spike", "farm", "Gold", [(0.0190, -0.004), (0.0190, 0.003), (0.0160, 0.006), (0.0006, 0.0480)], p, unit(o - fa * 0.12), 12, side="l")

# ---------------------------------------------------------------- hips and legs
F.trousers("Cloth", hip_r=(0.118, 0.062, 0.100), r=(0.062, 0.072, 0.064, 0.048))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.530, lambda u: 0.440 - 0.034 * np.clip(u / 0.40, 0, 1) + 0.012 * u, 26, 150, r=(0.124, 0.108), off=0.012, mat="Dark", back=True, trim=("Gold", "lb", 0.0170, 0.0065))
    F.tasset("tasset", s, 0.584, lambda u: 0.518 - 0.034 * np.clip(u / 0.40, 0, 1) + 0.012 * u, 24, 148, r=(0.122, 0.106), off=0.023, mat="Dark", back=True, trim=("Gold", "lb", 0.0170, 0.0065), rivets=[(0.24, 0.46, 0.0095)])
    F.greave(s, r=(0.070, 0.069, 0.065, 0.060, 0.067), trims=(("Gold", 0.0210, 0.0068), ("Gold", 0.0210, 0.0074)))
    F.kneecap(s, w=0.064, full=True, trim=("Gold", 0.0145, 0.0062))
    F.boot(s, (1.28, 1.02, 1.04))
# Golden edge round the toe caps.
for part in [q for q in F.M.parts if q["name"] == "toe_cap"]:
    P = part["P"].reshape(-1, 3)
    mid = np.array([(P[:, 0].min() + P[:, 0].max()) / 2, 0, P[:, 2].min() + 0.012])
    low_ = P[(P[:, 1] > 0.030) & (P[:, 1] < 0.056)] - mid
    ang, far = np.degrees(np.arctan2(low_[:, 0], low_[:, 2])), np.hypot(low_[:, 0], low_[:, 2])
    way = np.linspace(-74, 74, 13)
    r = np.array([far[np.abs(ang - a) < 9].max() for a in way])
    path = mid + np.stack([np.sin(np.radians(way)) * r, 0 * r + 0.0420, np.cos(np.radians(way)) * r], -1)
    F.add("toe_edge", part["region"], "Gold", *sweep(path, bar(0.0200, 0.0060, 0.3), np.stack([np.sin(np.radians(way)), 0 * r + 0.12, np.cos(np.radians(way))], -1), crease=50), **part["extra"])
F.tabard(0.551, 0.298, half=(0.045, 0.060), z=([0.58, 0.50, 0.40, 0.28], [0.118, 0.142, 0.154, 0.158]), mat="Cloak", trim=("Gold", 0.0145, 0.0055), gem=None)

# ---------------------------------------------------------------- spear
F.lathe("shaft", "Wood", [(0.0165, y) for y in np.linspace(-0.420, 0.440, 6)], 12)
F.ball_pommel(-0.460, 0.0340)
F.lathe("pommel_rings", "Gold", [(0.0165, -0.420), (0.0245, -0.419), (0.0245, -0.409), (0.0205, -0.407), (0.0205, -0.402), (0.0245, -0.400), (0.0245, -0.390), (0.0165, -0.389)], 14)
F.lathe("socket", "Gold", [(0.0160, 0.420), (0.0260, 0.421), (0.0270, 0.424), (0.0270, 0.436), (0.0225, 0.440), (0.0225, 0.484), (0.0270, 0.488), (0.0270, 0.500), (0.0255, 0.503), (0.0120, 0.505)], 14)
for q in (1, -1):
    wx = F.bones["weapon"][1][:, 0]
    F.add("socket_stud", "weapon", "Gold", *dome(F.wp((0.0215 * q, 0.462, 0)), wx * q, 0.0100, 0.0070, 12, 3))
edge = [(0.800, 0.0), (0.770, 0.0125), (0.730, 0.0270), (0.680, 0.0400), (0.664, 0.0415), (0.640, 0.0380), (0.580, 0.0290), (0.500, 0.0200)]
outline_blade(F, "blade", edge, [(y, z * 0.50) for y, z in edge], [(y, 0.0) for y, _ in edge], ("Silver_", "Silver_"), (0.0080, 0.0170))
F.save()
