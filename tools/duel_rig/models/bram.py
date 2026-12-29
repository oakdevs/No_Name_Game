"""Bram: broad grinning axeman with a copper beard and undercut, a scar over the left eye, quilted black jacket with blue borders, fur collar, bearded axe."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts_orc import Orc
from parts import *
from parts_beard import Beard, Traced, cap
from parts_curls import Curls
from parts_man import man
from parts_props import *
from parts_tufts import tufts
from parts_quilt import quilt, round_arm, round_body

SKELETON = {
    "hip": (0.088, 0.560, 0.000), "knee": (0.112, 0.335, 0.008), "ankle": (0.146, 0.128, -0.010),
    "shoulder": (0.170, 0.842, -0.014), "neck": (0, 0.985, -0.022), "waist": 0.625,
    "elbow": (0.234, 0.698, -0.028), "hand": (0.286, 0.540, 0.014),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.370, 0.150), "base": (0.120, 0.128)},
}
F = Orc("bram", SKELETON, {
    "Skin": painted("bram_face.png", 0.62, faces=4), "Hair": painted("bram_hair.png", 0.52, 0.06), "Fur": painted("bram_fur.png", 0.85, 0.05), "Quilt": painted("bram_quilt.png", 0.80, 0.04),
    "Jacket": matte("#262029", 0.82), "Blue": matte("#2a48b8", 0.62), "Trousers": matte("#1f1b26", 0.82), "Leather": matte("#583221", 0.60), "Edge": matte("#6b3d29", 0.58), "Glove": matte("#5c3526", 0.62),
    "Boot": matte("#512c1d", 0.58), "Sole": matte("#33201a", 0.72), "Gold": GOLD, "Steel": metal("#a9a6b2", 0.34, 0.75), "Blade": metal("#d9d7e2", 0.20), "Wood": matte("#a8602e", 0.62), "Iron": matte("#3a2d2c", 0.55),
})
# ---------------------------------------------------------------- head
FACE = ((0.7730, 0.0200), (0.7780, 0.0340), (0.7900, 0.0500), (0.8000, 0.0580), (0.8200, 0.0660), (0.8400, 0.0690), (0.8600, 0.0705), (0.8800, 0.0730), (0.9000, 0.0760), (0.9200, 0.0765), (0.9400, 0.0730))
S = 0.84
H = F.head(scale=S, **man(FACE, width=0.86, ear=1.25, ear_low=0.011, socket=1.6, soft=0.50, neck=(0.066, 0.062), nose={"y": 0.8545, "z": 0.1080, "tip": 0.0082, "bridge": 0.0062, "wing": 0.0078, "wing_x": 0.0130}))
drawn_face(H, "bram_face.png", "faces_bram.png", marks=(203, 367, 521), outline=FACE,
           hide=[[(0.0640 * s, 0.960), (0.0640 * s, 0.898), (0.0690 * s, 0.885), (0.0690 * s, 0.858), (0.0640 * s, 0.840), (0.090 * s, 0.840), (0.090 * s, 0.960)] for s in (1, -1)] + [[(-0.07, 0.9410), (0.07, 0.9410), (0.07, 0.97), (-0.07, 0.97)]],
           keep=[[(0.0225, 0.941), (0.031, 0.941), (0.050, 0.888), (0.066, 0.848), (0.062, 0.838), (0.034, 0.885)], [(-0.050, 0.912), (-0.050, 0.926), (0.050, 0.926), (0.050, 0.912)]])
STUB = v3(0.50, 0.41, 0.37)


def shaved(P):
    """Short stubble on temples, sides and neck."""
    x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
    side = np.maximum(smoothstep(0.0600, 0.0660, x), smoothstep(0.040, 0.030, z)) * smoothstep(0.872, 0.886, y + 0.10 * np.clip(0.0 - z, 0, 0.5))
    nape = smoothstep(-0.020, -0.034, z) * smoothstep(0.800, 0.816, y)
    ear = (1 - smoothstep(0.079, 0.083, x) * smoothstep(0.894, 0.888, y) * smoothstep(-0.036, -0.030, z))
    return 1 - np.maximum(side, nape)[..., None] * ear[..., None] * (1 - STUB)


H.build(2500, hide=lambda c: (c[:, 1] > 0.975) | (c[:, 1] < 0.792) & (c[:, 2] > 0.030), tint=shaved)
O1, O2, O3 = ("#54190a", "#a03d14", "#e07834", "#bc5019"), ("#471408", "#8e3410", "#cd6529", "#a84515"), ("#60200b", "#b04919", "#ec8a44", "#d0702f")
ribbons(F.picture("bram_hair.png"), [O1, O2, O1, O2, O3, O1, O2, ("#32100a", "#5a220d", "#7a3012", "#642609")], dark=0.45, shine=0.6)
cap(H, ((0, 0.949), (35, 0.950), (60, 0.945), (95, 0.938), (140, 0.915), (180, 0.892)), radii=(0.104, 0.104, 0.114), tris=420)
T = Traced(H, seed=3)
# Behind and on top first: swept back from the forehead over the crown to free tips.
BACK_ = dict(point=1.35, root=.75, belly=.45, steps=11, h=.62)
for x, y1, z1, w, strip in ((-6.6, 91.0, -11.6, 1.9, 1), (6.6, 90.8, -11.6, 1.9, 0), (-4.4, 90.0, -13.4, 2.1, 3), (4.4, 89.8, -13.4, 2.1, 1), (-1.9, 88.8, -14.2, 2.1, 2), (2.0, 88.4, -14.2, 2.1, 0)):
    T.lock([(x * .95, 98.0, -4.0), (x * 1.05, 97.0, -9.0), (x * .95, 94.2, -12.6), (x * .7, (y1 + 93) / 2, -13.2), (x * .35, y1, z1 + .4)], w, strip=strip, **BACK_)
for x, y0, y1, z1, w, strip in ((-5.6, 98.6, 94.4, -14.6, 2.1, 1), (5.8, 99.4, 94.4, -14.8, 2.2, 2), (-2.9, 100.3, 95.4, -16.6, 2.3, 3), (3.1, 101.0, 95.6, -16.4, 2.3, 0), (0.1, 101.6, 95.0, -16.8, 2.9, 4)):
    T.lock([(x * .75, y0 - 1.0, 6.0), (x * .95, y0 + .5, 1.0), (x * 1.05, y0 - .4, -5.5), (x * 1.15, y0 - 2.8, -11.0), (x * 1.25, y1 + .2, -14.2), (x * 1.35, y1, z1)], w, strip=strip, **BACK_)
# The sides of the crown, over the shaved temples.
for s in (1, -1):
    T.lock([(5.6 * s, 94.4, 5.6), (7.7 * s, 95.4, 1.0), (8.2 * s, 95.0, -4.5), (7.5 * s, 93.0, -9.6), (8.2 * s, 91.4, -12.4)], 1.7, strip=6, **BACK_)
    T.lock([(5.2 * s, 96.0, 5.4), (7.2 * s, 97.6, 0.0), (7.6 * s, 97.2, -6.0), (7.2 * s, 95.6, -11.0), (8.3 * s, 95.2, -14.0)], 1.9, strip=0 if s > 0 else 3, **BACK_)
# Front, from the forehead: one lock after the other as drawn, thin tips that curl over.
f = dict(normals=(0, .45, 1), root=.72, belly=.42, point=1.25, steps=12, h=.75)
T.lock([(-4.2, 94.0, 7.6), (-6.6, 93.2, 6.0), (-8.6, 92.0, 4.4), (-9.6, 91.4, 3.8), (-10.1, 91.9, 3.6)], .85, strip=1, **f)
T.lock([(2.2, 94.8, 8.2), (4.8, 95.8, 7.6), (7.1, 95.2, 6.2), (8.5, 93.4, 4.6), (8.7, 91.1, 4.0)], 1.35, strip=2, **f)
T.lock([(-2.6, 94.7, 8.6), (-6.0, 94.8, 7.4), (-8.6, 94.5, 5.6), (-10.1, 95.6, 4.4), (-9.8, 97.6, 4.0)], 1.45, strip=0, **f)
T.lock([(.8, 94.6, 9.0), (2.9, 96.9, 9.0), (5.8, 98.0, 7.6), (8.4, 96.9, 6.0), (9.5, 95.2, 5.0), (10.0, 93.4, 4.6)], 1.50, strip=1, **f)
T.lock([(-1.6, 94.6, 9.0), (-4.5, 95.9, 8.4), (-6.8, 97.6, 6.8), (-7.3, 99.5, 5.4), (-6.2, 101.4, 4.8)], 1.70, strip=4, **f)
T.lock([(-.3, 94.4, 9.4), (.1, 97.8, 10.0), (2.6, 100.2, 9.0), (5.6, 100.6, 7.4), (8.0, 99.9, 6.0), (10.0, 98.3, 5.2)], 1.95, strip=0, **f)
T.lock([(-.8, 94.4, 9.4), (-3.2, 97.6, 9.6), (-2.7, 100.8, 8.4), (.2, 102.4, 6.8), (3.0, 102.9, 5.4), (5.8, 102.2, 4.6)], 2.05, strip=4, **f)
T.done()

# Beard: from the ears to the point, broad pointed locks over each other, then the moustache.
B = Beard(H, rows=((0.700, 0.010, 0.074), (0.712, 0.034, 0.088), (0.735, 0.062, 0.098), (0.765, 0.080, 0.100), (0.800, 0.083, 0.094), (0.835, 0.077, 0.086), (0.870, 0.073, 0.072)), top=((0.0, 0.846), (0.045, 0.842), (0.064, 0.846), (0.072, 0.872)), z=0.006)
B.ground(mouth=(0.045, 0.0270, 0.8170), uv=(0.19, 0.42), tint=0.95)
K = dict(both=True, steps=8, point=1.25, root=.55, belly=.40, h=.62)
B.lock([(3.4, 79.2, .0), (3.6, 76.0, .7), (3.0, 72.8, .8), (2.0, 70.6, .5)], 1.75, strip=3, strips2=0, **K)
B.lock([(5.2, 80.0, .0), (6.1, 76.4, .7), (6.0, 73.2, .8), (5.0, 71.2, .4)], 1.85, strip=1, strips2=3, **K)
B.lock([(6.4, 81.4, .0), (7.6, 77.6, .6), (7.8, 74.8, .7), (7.2, 72.6, .4)], 1.80, strip=2, strips2=1, **K)
B.lock([(6.9, 83.6, .0, 4.6), (7.9, 80.4, .6), (8.6, 77.4, .7), (8.7, 74.8, .4, 3.0)], 1.80, strip=0, strips2=1, **K)
B.lock([(6.5, 85.0, .0, 4.6), (7.6, 82.6, .6, 4.2), (8.5, 79.8, .7, 3.6), (9.9, 78.6, .4, 3.4)], 1.45, strip=1, strips2=0, **{**K, "root": .20})
B.lock([(6.5, 86.4, .0, 3.8), (7.2, 84.4, .5, 4.6), (8.0, 82.8, .7, 4.4), (9.5, 81.5, .5, 4.2)], .95, strip=4, **{**K, "root": .08})
B.lock([(1.7, 79.4, .1), (2.2, 76.4, 1.3), (1.9, 73.4, 1.4), (.9, 70.4, .7)], 1.45, strip=0, strips2=2, **K)
B.lock([(4.4, 79.4, .1), (4.9, 76.6, 1.3), (4.3, 74.0, 1.4), (3.2, 72.0, 1.0)], 1.25, strip=4, strips2=1, **K)
B.lock([(0, 80.2, .1), (0, 77.6, 1.6), (0, 73.8, 1.8), (0, 69.6, .5)], 1.45, strip=4, steps=9, point=1.4, root=.55, h=.6)
B.done()
M = Traced(H, seed=2)
W = dict(normals=(.35, .1, 1), both=True, belly=.38, point=1.45, flat=.8, h=.70)
M.lock([(.4, 83.7, 9.8), (2.6, 83.5, 9.7), (4.6, 82.7, 8.8), (5.8, 82.1, 7.9), (6.6, 82.1, 7.2)], .62, strip=2, steps=10, root=.75, **W)
M.lock([(-.1, 84.4, 9.9), (2.2, 84.2, 9.9), (4.7, 83.2, 8.8), (6.3, 82.3, 7.6), (7.6, 82.3, 6.8)], .98, strip=1, shift=3, steps=12, root=.62, **W)
M.done("moustache", hide=False)

# ---------------------------------------------------------------- quilted jacket
F.trunk([(0.520, 0.130, 0.128, 0.110), (0.625, 0.124, 0.126, 0.110), (0.710, 0.130, 0.130, 0.114), (0.790, 0.138, 0.126, 0.116), (0.850, 0.128, 0.104, 0.106), (0.895, 0.092, 0.082, 0.088), (0.930, 0.066, 0.066, 0.066)])
F.cuirass(0.600, 0.925, "Jacket", rows=11, count=32)
F.skirt("coat", 0.640, 0.442, (0.124, 0.126), (0.184, 0.158), "Jacket", folds=6, fold=0.006, a0=2.5, a1=357.5, region="robe", trim=("Blue", "lbr", 0.0215, 0.0060), nu=45, nv=7, z=0.0)


def line(name, points, w, h, off, mat="Blue", count=13):
    """Border over the chest along (x, height) points."""
    q = even(np.array([(a, b, 0) for a, b in points], float), np.linspace(0, 1, count))
    t = np.radians(np.linspace(-89, 89, 179))
    ang = np.array([np.interp(p[0], F.T.at(np.full(179, p[1]), t)[:, 0], t) for p in q])
    p, n = F.T.on(q[:, 1], ang, off)
    F.add(name, "chest" if q[:, 1].mean() > 0.85 else "torso", mat, *sweep(p, bar(w, h, 0.3), n, crease=42))


line("placket", [(0, 0.878), (0, 0.80), (0, 0.72), (0, 0.640)], 0.0225, 0.0070, 0.001)
stand_collar(F, 0.885, 0.968, (0.092, 0.088), (0.080, 0.076), -0.012, open_=14, open_top=34, mat="Jacket", trim=("Blue", 0.0150, 0.0060), notch=0.032, thick=0.008)
for s in (1, -1):
    line("neckline", [(0.030 * s, 0.914), (0.020 * s, 0.896), (0.0, 0.870)], 0.0170, 0.0070, 0.002, count=7)
F.belt(0.644, "Leather", w=0.046, off=0.010, buckle="Gold", size=(0.037, 0.031))
quilt(F.picture("bram_quilt.png"), body="#2b2231", seam="#100d13", light="#3f3846")
round_body(F, ("cuirass", "coat"), "Quilt", 0.44, 0.93)

# ---------------------------------------------------------------- fur
T1, T2 = ("#6a4022", "#9c653a", "#dca673", "#c68c5c"), ("#5e381e", "#8d5932", "#cf9763", "#ba8051")
ribbons(F.picture("bram_fur.png"), [T1, T2, T1, ("#70462a", "#a66e42", "#e6b27e", "#cf9766"), T2, T1, T2, T1], dark=0.40, shine=0.65, at_=(0.45, 0.72))
KEYS = [(14, (0.062, 0.926, 0.080), (0.052, 0.846, 0.128)), (38, (0.078, 0.955, 0.056), (0.122, 0.828, 0.140)), (66, (0.086, 0.972, 0.014), (0.200, 0.856, 0.086)), (95, (0.088, 0.982, -0.030), (0.226, 0.872, -0.012)),
        (135, (0.066, 0.990, -0.076), (0.172, 0.856, -0.124)), (180, (0.0, 0.992, -0.094), (0.0, 0.830, -0.166))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
tufts(F, "fur", KEYS, ((0.56, 0.54, 26), (0.32, 0.54, 25), (0.08, 0.52, 22), (-0.14, 0.44, 16)), w=0.0260, thick=0.34, lean=22, longest=(180, 1.45, 24), base=0.75, steps=8)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Jacket", r=(0.066, 0.058, 0.058, 0.052), wrinkles=0.0035, to=0.62, tris=520)
    round_arm(F, "sleeve", "Quilt", s)
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua = unit(el - sh)
    # Short upper sleeve that ends in a blue band.
    o = unit(np.cross(ua, v3(0, 0, 1)))
    b = np.cross(ua, o)
    q = np.linspace(0, 2 * np.pi, 22, endpoint=False)
    way = o * np.cos(q)[:, None] + b * np.sin(q)[:, None]
    G = np.array([sh + ua * h + way * r for h, r in ((0.000, 0.066), (0.030, 0.0705), (0.075, 0.0690), (0.088, 0.0675), (0.090, 0.0600))])
    F.tube("oversleeve", "sleeve", "Jacket", G[:4], 60, side=t)
    round_arm(F, "oversleeve", "Quilt", s)
    F.add("sleeve_band", "sleeve", "Blue", *sweep(sh + ua * 0.080 + way * 0.0680, bar(0.0190, 0.0070, 0.3), way, closed=True, crease=45), side=t)
    F.vambrace(s, r=(0.068, 0.064, 0.060, 0.060), start=0.34, end=0.80, crest=0.0, notch=0.0, mat="Leather", trims=(("Edge", 0.0170, 0.0060), ("Edge", 0.0170, 0.0060)), rows=4)
    el, wr, fa, out, side = F.forearm_frame(s)
    L = np.linalg.norm(wr - el)
    c = el + fa * L * 0.315
    w_ = out * np.cos(q)[:, None] + side * np.sin(q)[:, None]
    F.add("cuff_line", "farm", "Blue", *sweep(c + w_ * 0.0640, bar(0.0120, 0.0070, 0.3), w_, closed=True, crease=45), side=t)
    for a in (0, 90, 180, 270):
        d = out * math.cos(D(a + 35)) + side * math.sin(D(a + 35))
        F.add("cuff_stud", "farm", "Gold", *dome(el + fa * L * 0.57 + d * 0.0610, d, 0.0110, 0.0085, 10, 3), side=t)
    F.fist(s, "Glove", 1.18, grip=0.0165, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.116, 0.064, 0.104), r=(0.070, 0.072, 0.074, 0.068), tris=1000, puff=0.012, to=0.42, folds=0.0045)
for s in (1, -1):
    F.boot_cuff(s, 0.270, 0.192, 0.0900, 0.0850, thick=0.012, mat="Leather", count=24, trim=((1, "Edge", 0.0080, 0.0025), (3, "Edge", 0.0080, 0.0025)))
    kn, an = F.j("shin_" + TAG[s]), F.j("foot_" + TAG[s])
    c = an + (kn - an) * (0.231 - an[1]) / (kn[1] - an[1])
    # Strap with a button on the outer side.
    a = np.radians(np.linspace(38, 92, 6)) * s
    path = np.stack([c[0] + np.sin(a) * 0.0890, 0 * a + 0.231, c[2] + np.cos(a) * 0.0920], -1)
    F.add("cuff_strap", "shin", "Edge", *sweep(path, bar(0.058, 0.0070, 0.25), unit(path - c * [1, 0, 1] - v3(0, 0.231, 0)), crease=42), side=TAG[s])
    d = unit(v3(math.sin(D(66)) * s, 0, math.cos(D(66))))
    F.add("cuff_button", "shin", "Gold", *dome(c + d * 0.0965, d, 0.0145, 0.0095, 12, 3), side=TAG[s])
    F.boot(s, (1.36, 1.10, 1.14), toe=None, shaft=0.070, tris=560)

# ---------------------------------------------------------------- bearded axe
F.lathe("shaft", "Wood", [(0.0190, y) for y in np.linspace(-0.400, 0.352, 7)], 12)
F.lathe("butt", "Wood", [(0.0004, -0.446), (0.0160, -0.440), (0.0232, -0.422), (0.0232, -0.404), (0.0190, -0.396)], 14)
F.lathe("shaft_top", "Wood", [(0.0190, 0.352), (0.0222, 0.356), (0.0222, 0.376), (0.0190, 0.384), (0.0004, 0.385)], 14)
for y in (-0.385, -0.205, 0.090):
    F.lathe("shaft_ring", "Iron", [(0.0185, y - 0.0165), (0.0228, y - 0.0150), (0.0228, y + 0.0150), (0.0185, y + 0.0165)], 14)
F.block("axe_socket", "Steel", 0.262, 0.350, -0.036, 0.034, 0.0265, 0.008, chamfer=0.34)
EDGE = [(0.378, 0.148), (0.345, 0.171), (0.290, 0.187), (0.230, 0.186), (0.170, 0.164), (0.120, 0.128), (0.086, 0.098)]
BACK = [(0.371, 0.146), (0.336, 0.157), (0.288, 0.165), (0.234, 0.162), (0.180, 0.146), (0.130, 0.120), (0.0865, 0.0978)]
NECK = [(0.342, 0.030), (0.320, 0.029), (0.296, 0.029), (0.276, 0.030), (0.264, 0.050), (0.215, 0.090), (0.0870, 0.0976)]
NECK = [(0.344, 0.030), (0.328, 0.030), (0.306, 0.030), (0.284, 0.030), (0.262, 0.040), (0.214, 0.092), (0.0870, 0.0976)]
F.crescent(EDGE, BACK, NECK, thick=(0.0170, 0.0110, 0.0085, 0.0003), mats=("Steel", "Blade"), rows=21)
wx = F.bones["weapon"][1][:, 0]
for s in (1, -1):
    F.add("axe_rivet", "weapon", "Iron", *dome(F.wp((0.0262 * s, 0.306, 0.0)), wx * s, 0.0135, 0.0085, 14, 3))
F.save()
