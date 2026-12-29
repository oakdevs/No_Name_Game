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
from head_neris import head_neris
head_neris(F, F.head(scale=0.80))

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
F.save()
