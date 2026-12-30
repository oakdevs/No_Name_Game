"""The Veil Queen: crescent crown over dark violet rolls of hair, gauze from both temples, high collar, robe in curved layers, an open star book."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_finery import star
from parts_hair import Mane
from parts_magic import crescent, open_hand
from parts_robe import bell_sleeve, gown_chains, leave_away, mantle, panel
from parts_tome import above_hand, loose_hand, open_tome
from parts_veil import overskirt, sculpted_hair, star_pages, veil, veil_picture
from parts_woman import lady

SKELETON = {
    "hip": (0.070, 0.580, 0.000), "knee": (0.090, 0.335, 0.008), "ankle": (0.112, 0.105, -0.012),
    "shoulder": (0.108, 0.785, -0.012), "elbow": (0.168, 0.660, -0.020), "hand": (0.236, 0.524, 0.020),
    "neck": (0, 0.9115, -0.028), "waist": 0.660,
    "skirt": {"follow": 1.0, "swing": 0.22},
    # The book floats over the open right hand: the palm looks along +Y, the fingers point along +Z.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.150, "base": 0.060},
    "chains": {**gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.640, 0.120, (0.082, 0.076), (0.235, 0.180), z=-0.010, joints=4, bulge=0.012),
               "hair0": ("head", 5, [(0.070, 0.965, -0.120), (0.105, 0.830, -0.185), (0.060, 0.640, -0.200)]),
               "hair1": ("head", 5, [(0.000, 0.965, -0.150), (0.000, 0.820, -0.200), (0.000, 0.590, -0.200)]),
               "hair2": ("head", 5, [(-0.080, 0.965, -0.110), (-0.125, 0.830, -0.170), (-0.070, 0.640, -0.190)]),
               "hair3": ("head", 5, [(-0.105, 0.990, -0.030), (-0.180, 0.900, -0.040), (-0.185, 0.760, -0.050)]),
               "hairveil0": ("head", 5, [(0.094, 0.985, 0.016), (0.154, 0.830, -0.040), (0.214, 0.660, -0.096)]),
               "hairveil1": ("head", 5, [(-0.094, 0.985, 0.016), (-0.154, 0.830, -0.040), (-0.214, 0.660, -0.096)])},
}
F = Fighter("veil_queen", SKELETON, {
    "Skin": painted("veil_queen_face.png", 0.60, 0.17, faces=4), "Hair": painted("veil_queen_hair.png", 0.60, 0.08), "Veil": painted("veil_queen_veil.png", 0.60, 0.10),
    "Robe": matte("#4b2355", 0.80, glow=0.03), "Panel": matte("#371840", 0.80), "Violet": matte("#6a2c71", 0.76, glow=0.03), "Glove": matte("#43214b", 0.62),
    "Gold": metal("#edbd94", 0.38, 0.30, glow=0.08), "Amethyst": metal("#c038cf", 0.14, 0.2, glow=0.35), "Paper": matte("#eed9e2", 0.80), "Ink": matte("#8a4fc4", 0.60, glow=0.10),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
from head_veil_queen import build_head
build_head(F, F.head(scale=.86))

# ---------------------------------------------------------------- body
F.trunk([(0.560, 0.104, 0.088, 0.088), (0.620, 0.088, 0.077, 0.074), (0.668, 0.074, 0.067, 0.063), (0.725, 0.083, 0.078, 0.069), (0.775, 0.092, 0.080, 0.077), (0.822, 0.080, 0.058, 0.066), (0.860, 0.048, 0.043, 0.045)])
F.cuirass(0.625, 0.850, "Robe", rows=9, count=28)
p, n = F.T.on(np.linspace(0.775, 0.680, 7), np.zeros(7), 0.0006)
F.add("piping", "torso", "Gold", *sweep(p, bar(0.0095, 0.0050, 0.3), n))
for y in (0.742, 0.718, 0.698):  # three pairs of bars that point down to the piping
    for s in (1, -1):
        a = np.array([1.5, 9.0, 16.0]) * s
        p, n = F.T.on(np.array([y - .010, y - .002, y + .006]), np.radians(a), 0.0010)
        F.add("bar", "torso", "Gold", *sweep(p, bar(0.0078, 0.0044, 0.3), n))
for s in (1, -1):
    p, n = F.T.on(np.array([0.748]), np.radians([34.0 * s]), 0.0008)
    F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0056, 0.0044, 8, 2))
F.trunk_band("sash", 0.666, 0, 360, "Violet", 0.0330, 0.0085, 0.005, 28, closed=True)
# Inner collar with a stone, the mantle, the high collar that stands open to the front, the clasp.
a = np.radians(np.linspace(-180, 180, 29))
dip = np.clip(1 - np.abs(np.degrees(a)) / 46, 0, 1)
COL = np.array([np.stack([x * np.sin(a), y - t * dip, np.where(np.cos(a) > 0, f, b) * np.cos(a) + z], -1) for x, f, b, y, t, z in ((.052, .053, .050, .886, .018, -.024), (.050, .052, .049, .866, .008, -.022), (.054, .058, .052, .846, .0, -.020), (.066, .078, .062, .816, .0, -.018))])
F.cloth("collar", "chest", "Robe", COL, 0.005, 70, (0, .86, -.02), ("Gold", "t", 0.0085, 0.0046))
F.gem("collar_gem", "chest", "Amethyst", (0, 0.8440, 0.0480), (0, .50, 1), UP, .0125, .0215, .0090, "Gold", .0026)
ROWS = [(0.066, 0.066, 0.064, 0.856, -0.028, 0.0, 0.0, -0.014), (0.118, 0.092, 0.092, 0.842, -0.024, 0.006, 0.004, -0.016), (0.175, 0.108, 0.114, 0.809, 0.004, 0.024, 0.008, -0.016), (0.202, 0.113, 0.130, 0.750, 0.042, 0.046, 0.014, -0.016), (0.212, 0.112, 0.146, 0.690, 0.090, 0.058, 0.016, -0.016)]
mantle(F, ROWS, "Robe", ("Gold", 0.0190, 0.0062), depth=0.0125, folds=8, nu=33, calm=0.9, fine=11)
G = []
for v in np.linspace(0, 1, 5):  # stands up beside the neck; its front edges run down to the clasp
    a = np.radians(np.linspace(1, -1, 25) * (180 - (32 - 13 * v)) + 180)
    fr = np.clip(np.cos(a), 0, 1) ** 1.5
    rx, rz = .1160 - .0360 * v ** .8, np.where(np.cos(a) > 0, .1260, .0760 + .0040 * v)
    G.append(np.stack([rx * np.sin(a), .9080 - .0280 * fr - (.0660 + .0100 * fr) * v, rz * np.cos(a) - .020], -1))
F.cloth("high_collar", "chest", "Panel", np.array(G), 0.003, 70, (0, .87, -.024), ("Gold", "ltr", 0.0120, 0.0095))
c, n = v3(0, .7950, .1080), unit(v3(0, .22, 1))
F.add("clasp_bed", "capelet", "Panel", *dome(c - n * .004, n, .0250, .0080, 18, 2))
x = np.cross(UP, n)
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)[:, None]
F.add("clasp_ring", "capelet", "Gold", *sweep(c + (x * np.cos(a) + np.cross(n, x) * np.sin(a)) * .0235 + n * .001, round_profile(6) * [.0046, .0056], n, closed=True, crease=70))
star(F, c + n * .0035, n, UP, .0165, .0195, .0060, region="capelet", pinch=.26, name="clasp_star")

# ---------------------------------------------------------------- robe in layers
R0 = (0.076, 0.070)
F.skirt("robe", 0.650, 0.106, R0, (0.232, 0.176), "Robe", folds=8, fold=0.026, flare=0.84, region="gown:robe", trim=("Gold", "b", 0.0290, 0.0056), nu=41, nv=7, z=-0.010)
# The long layer: open in front, its corner hangs down beside a strip of gauze.
A_ = overskirt(F, "robe_long", 0.648, ((38, .186), (56, .236), (76, .214), (100, .196), (180, .138)), R0, (0.252, 0.196), -0.010, 38, 322, "Robe", ("Gold", "lbr", 0.0200, 0.0060), "gown:robe", flare=.72, nu=41, nv=8, wave=.007, waves=11)
B_ = overskirt(F, "drape_low", 0.646, ((13, .600), (20, .545), (32, .480), (48, .425), (66, .392), (90, .368), (130, .306), (180, .252)), R0, (0.262, 0.206), -0.010, 13, 347, "Robe", ("Violet", "b", 0.0300, 0.0075), "gown:robe", flare=.60, nu=41, nv=8, pull=.0090, pulls=3.0)
C_ = overskirt(F, "drape", 0.644, ((16, .622), (24, .588), (38, .546), (56, .508), (76, .486), (100, .466), (140, .428), (180, .396)), R0, (0.236, 0.200), -0.010, 16, 344, "Robe", ("Gold", "b", 0.0185, 0.0070), "gown:robe", flare=.58, nu=41, nv=8, pull=.0085, pulls=2.5)
# What lies below the next layer for good.
turn = lambda c: np.degrees(np.abs(np.arctan2(c[:, 0], c[:, 2] + .010)))
low_b = lambda c: np.interp(turn(c), (13, 20, 32, 48, 66, 90, 130, 180), (.600, .545, .480, .425, .392, .368, .306, .252))
low_c = lambda c: np.interp(turn(c), (16, 24, 38, 56, 76, 100, 140, 180), (.622, .588, .546, .508, .486, .466, .428, .396))
leave_away(F, "robe", lambda c: (turn(c) > 60) & (c[:, 1] > .330) | (turn(c) > 32) & (c[:, 1] > low_b(c) + .090))
leave_away(F, "robe_long", lambda c: c[:, 1] > low_b(c) + .090)
leave_away(F, "drape_low", lambda c: c[:, 1] > low_c(c) + .090)
for s in (1, -1):  # gauze over the front of the long layer
    G = A_ if s > 0 else A_[:, ::-1]
    nn = surface_normals(G, (0, .4, 0))
    us = np.linspace(0.020, 0.090, 5)
    Q = np.array([[at(G, u, v) + at(nn, u, v) * .0045 for u in us] for v in np.linspace(.40, .985, 8)])
    A = np.concatenate([Q, np.stack(np.meshgrid(np.linspace(.12, .86, 5), np.linspace(.3, .9, 8)), -1)], -1)
    T = grid_tris(A)
    P = facing(T[..., :3], grid_tris(surface_normals(Q, (0, .4, 0))))
    turned_ = (np.abs(P - T[..., :3]).sum((1, 2)) > 1e-9)
    uv = T[..., 3:]
    uv[turned_] = uv[turned_][:, ::-1]
    F.add("gauze", "gown:robe", "Veil", P, corner_normals(P, 60), uv)
    m, n = at(G, .054, .82), at(nn, .054, .82)
    F.gem("gauze_diamond", "gown:robe", "Gold", m + n * .0055, n, UP, .0120, .0205, .0060)
for f in (1, -1):  # panels in front and behind with a pointed end
    if f > 0:
        z_at = lambda y: np.interp(y, [.20, .30, .38, .45, .55, .652], [.172, .158, .144, .130, .109, .082])
    else:  # lies on the layers behind: at every height on the outermost one that reaches so far down, without a jump at their hems
        yy = np.linspace(.200, .652, 24)
        zz = np.array([min(np.interp(-y, -L[:, L.shape[1] // 2, 1], L[:, L.shape[1] // 2, 2]) for L in (A_, B_, C_) if y > L[-1, L.shape[1] // 2, 1] - .012) for y in yy])
        zz = np.array([zz[max(0, i - 1):i + 2].min() for i in range(len(zz))])
        zz = np.convolve(np.pad(zz, 2, mode="edge"), [.1, .2, .4, .2, .1], mode="valid") - .0165
        z_at = lambda y: np.interp(y, yy, zz)
    left, right = ([(x * q, y, z_at(y)) for x, y in ((.0290, .650), (.0420, .560), (.0500, .500), (.0580, .440), (.0650, .360), (.0720, .270))] for q in (1, -1))
    Q = panel(F, "panel", "gown:robe", "Panel", left, right, bulge=.004, trim=("Gold", "blr", 0.0135, 0.0056), nu=9, nv=9, center=(0, .4, 0), point=.066)
    QN = surface_normals(Q, (0, .4, 0))
    def spot(y):
        v = float(np.interp(-y, -Q[:, 4, 1], np.linspace(0, 1, 9)))
        return at(Q, .5, v) + unit(at(QN, .5, v)) * .001, unit(at(QN, .5, v))
    if f > 0:
        q = np.array([spot(y) for y in np.linspace(.648, .500, 7)])
        F.add("panel_line", "gown:robe", "Gold", *sweep(q[:, 0], bar(.0085, .0046, .3), q[:, 1], scale=[1, 1, 1, 1, 1, 1, .15]))
    for y, w, h, mat in ((.466, .0120, .0215, "Gold"), (.3825, .0235, .0440, "Amethyst"), (.2960, .0115, .0205, "Gold")):
        p, n = spot(y)
        F.gem("panel_gem", "gown:robe", mat, p, n, UP, w, h, .0095 if mat != "Gold" else .0065, "Gold" if mat != "Gold" else None, .0070)

# ---------------------------------------------------------------- arms, hands, book
for s in (1, -1):
    bell_sleeve(F, s, r=(0.044, 0.046, 0.047, 0.049), to=0.78, sag=0.004, cuff=("Gold", 0.0240, 0.0066), inner="Panel", tris=520)
    F.arm(s, "Glove", r=(0.032, 0.030, 0.030, 0.027), wrinkles=0, tris=140, to=0.92)
open_hand(F, -1, "Glove", 1.0, tris=760, uv=.004, tint=(.62, .58, .66))
loose_hand(F, 1, "Glove", 1.0, tint=(.62, .58, .66), tris=760)
PAGE = (.096, .150)
book = above_hand(F, .090, .040)
open_tome(F, book, page=PAGE, rise=20, stack=.026, cover="Glove", paper="Paper", metal_="Gold", corner=.030, leaves=1)
star_pages(F, book, PAGE, 20, .026)
F.gem("tome_gem", "weapon", "Amethyst", book[0] - book[3] * (PAGE[1] / 2 + .0095) + book[2] * .004, -book[3], book[2], .0115, .0185, .0080, "Gold", .0050)

# ---------------------------------------------------------------- legs
F.trousers("Panel", hip_r=(0.070, 0.045, 0.058), r=(0.030, 0.029, 0.034, 0.053), puff=0.0, tris=760, to=0.78)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.400)  # hidden by the robe
for s in (1, -1):
    F.boot(s, (1.28, 1.12, 1.02), toe=None, mat="Glove", sole="Glove", tris=480, seams=False)
    F.boot_cuff(s, 0.200, 0.112, 0.0550, 0.0600, mat="Glove", name="boot_shaft")
    an, m = F.j("foot_" + TAG[s]), rot((0, 1, 0), 7.0 * s)  # golden welt above the sole, as long as the drawn one
    a = np.linspace(D(-128), D(128), 15)
    ca = np.cos(a)
    line = np.stack([np.sin(a) * np.interp(ca, [-1, -0.2, 0.5, 1], [0.058, 0.060, 0.074, 0.070]), 0 * a + .0270, np.where(ca > 0, 0.132, 0.112) * np.sign(ca) * np.abs(ca) ** 0.8 + 0.016], 1)
    out = unit(line - [0, .0270, .016])
    F.add("welt", "foot", "Gold", *sweep((line * [1.28, 1.12, 1.02]) @ m.T + an * [1, 0, 1], bar(.0125, .0040, .3, .8), out @ m.T, crease=45), side=TAG[s])
F.save()
