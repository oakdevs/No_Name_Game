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
from head_bram import build_head

H = F.head(scale=0.84)
build_head(F, H)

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
# Nearly the same colours share one material: at most 13 on a fighter.
SAME = {"Glove": "Leather", "Boot": "Leather", "Trousers": "Jacket"}
for part in F.M.parts:
    part["mat"] = SAME.get(part["mat"], part["mat"])
F.save()
