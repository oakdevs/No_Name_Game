"""Dune Duelist: lean swordsman of the desert with a moustache, cream turban with a jewelled band and feathers, teal scarf and cape, brown leather with golden straps, scimitar and round shield."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_beard import Traced
from parts_cloth import diamond, feather, head_band, head_cloth, turban
from parts_man import man
from parts_props import *

UP = v3(0, 1, 0)
NECK = (0, 1.016, -0.022)
SKELETON = {
    "hip": (0.080, 0.580, 0.000), "knee": (0.106, 0.342, 0.008), "ankle": (0.130, 0.122, -0.010),
    "shoulder": (0.160, 0.862, -0.014), "neck": NECK, "waist": 0.650,
    "elbow": (0.236, 0.706, -0.030), "hand": (0.256, 0.634, 0.118),
    "elbow_r": (-0.226, 0.714, -0.026), "hand_r": (-0.286, 0.556, 0.020),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.500, -0.110), "base": 0.100},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.080, "held": -0.010},
    "cape": [(0.120, 0.868, -0.095), (0.150, 0.640, -0.135), (0.205, 0.360, -0.150)],
    "chains": {"veil": ("head", 3, [(0, 1.050, -0.115), (0, 0.930, -0.150), (0, 0.815, -0.180)])},
}
F = Fighter("dune_duelist", SKELETON, {
    "Skin": painted("dune_duelist_face.png", 0.62, faces=4), "Hair": painted("dune_duelist_hair.png", 0.52, 0.05),
    "Cream": matte("#dcc4a2", 0.84), "Leather": matte("#5c3528", 0.60), "Boot": matte("#5a3427", 0.56), "Sole": matte("#6e4433", 0.70),
    "Teal": matte("#0f6472", 0.78), "Gem": metal("#0c8f98", 0.12, 0.25, glow=0.18), "Gold": GOLD, "Bronze": matte("#8f5c1c", 0.5), "Steel": metal("#c9c7d2", 0.24), "Field": matte("#0f6f7e", 0.55),
})
# ---------------------------------------------------------------- head
from head_dune_duelist import build_head
build_head(F, F.head(scale=.80))

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.114, 0.112, 0.094), (0.625, 0.109, 0.112, 0.088), (0.690, 0.111, 0.113, 0.088), (0.770, 0.129, 0.129, 0.102), (0.830, 0.133, 0.125, 0.106), (0.880, 0.107, 0.092, 0.092), (0.925, 0.072, 0.066, 0.070)])
F.cuirass(0.600, 0.920, "Leather", rows=10, count=30)


def line(name, points, w, h, off, count=11):
    """Golden strap over the chest along (x, height) points."""
    q = even(np.array([(b, c, 0) for b, c in points], float), np.linspace(0, 1, count))
    t = np.radians(np.linspace(-89, 89, 179))
    ang = np.array([np.interp(o[0], F.T.at(np.full(179, o[1]), t)[:, 0], t) for o in q])
    P, n = F.T.on(q[:, 1], ang, off)
    F.add(name, "torso", "Gold", *sweep(P, bar(w, h, 0.3), n, crease=42))
    return P, n


def front(x, y, off=0.0):
    t = np.radians(np.linspace(-89, 89, 179))
    P, n = F.T.on(np.array([y]), np.array([np.interp(x, F.T.at(np.full(179, y), t)[:, 0], t)]), off)
    return P[0], n[0]


for s in (1, -1):
    line("strap", [(0.112 * s, 0.875), (0.094 * s, 0.830), (0.068 * s, 0.780), (0.034 * s, 0.722)], 0.0175, 0.0080, 0.003)
    line("strap", [(0.016 * s, 0.806), (0.050 * s, 0.800), (0.084 * s, 0.780), (0.106 * s, 0.758)], 0.0165, 0.0080, 0.0025)
    c, n = front(0.103 * s, 0.822, 0.004)
    diamond(F, "chest_stud", "torso", "Gold", c, n, v3(0, 1, 0), 0.0120, 0.0190, 0.009)
c, n = front(0, 0.808, 0.006)
F.gem("chest_gem", "torso", "Gem", c, n, v3(0, 1, 0), 0.0210, 0.0260, 0.014, setting="Gold", setting_w=0.0090)
# Belt: leather between two golden lines that dip in front.
dip = lambda y, d: (lambda q: y - d * np.clip(1 - np.abs(q) / 34, 0, 1))
F.trunk_band("belt", 0.678, 0, 360, "Leather", 0.070, 0.0070, 0.006, 30, closed=True)
F.trunk_band("belt_line", dip(0.718, 0.0), -178, 182, "Gold", 0.0175, 0.0085, 0.0110, 40, closed=True)
F.trunk_band("belt_line", dip(0.642, 0.020), -178, 182, "Gold", 0.0190, 0.0090, 0.0125, 48, closed=True)
for q, w, h in ((0, 0.0230, 0.0300), (30, 0.0110, 0.0145), (-30, 0.0110, 0.0145), (56, 0.0110, 0.0145), (-56, 0.0110, 0.0145)):
    c, n = (z[0] for z in F.T.on(np.array([0.678]), np.radians([float(q)]), 0.012))
    if q:
        diamond(F, "belt_stud", "torso", "Gold", c, n, v3(0, 1, 0), w, h, 0.009)
    else:
        F.gem("belt_gem", "torso", "Gem", c, n, v3(0, 1, 0), w * 0.86, h * 0.9, 0.014, setting="Gold", setting_w=0.0085)

# ---------------------------------------------------------------- skirt
F.skirt("under", 0.625, 0.470, (0.096, 0.100), (0.120, 0.122), "Teal", folds=6, fold=0.004, a0=-24, a1=24, nu=9, nv=5, trim=("Gold", "b", 0.0170, 0.0060))
F.skirt("coat", 0.640, 0.352, (0.107, 0.106), (0.196, 0.158), "Cream", folds=11, fold=0.0150, z=0.008, a0=7, a1=353, trim=("Gold", "lbr", 0.0185, 0.0065), nu=43, nv=7, flare=0.62, side_drop=-0.022)
for s in (1, -1):
    T_ = F.tasset("tasset", s, 0.632, lambda u: np.interp(u, [0, 0.10, 0.36, 0.72, 1], [0.590, 0.552, 0.538, 0.512, 0.540]), 24, 118, r=(0.106, 0.110), off=0.016, flare=0.52, nu=11, mat="Leather", trim=("Gold", "lbr", 0.0175, 0.0075))
    nn = surface_normals(T_, (0, 0.53, 0))
    p_, n_ = T_[2, 9], nn[2, 9]
    diamond(F, "tasset_stud", "tasset", "Gold", p_ + n_ * 0.003, n_, v3(0, 1, 0), 0.0200, 0.0250, 0.016, side=TAG[s])

# ---------------------------------------------------------------- collar, scarf, cape
stand_collar(F, 0.888, 0.982, (0.084, 0.080), (0.066, 0.064), -0.020, open_=6, open_top=20, mat="Cream", trim=None, notch=0.018, thick=0.008)
F.cowl([v_roll(0.112, 0.098, 0.912, front=0.034, back=0.020, r=0.0185, z=-0.016, side=0.020), v_roll(0.128, 0.114, 0.896, front=0.056, back=0.046, r=0.0205, z=-0.010, side=0.026), v_roll(0.130, 0.124, 0.874, front=0.058, back=0.078, r=0.0190, z=-0.007, side=0.022)],
       base=None, mat="Teal", tris=1100, region="capelet", name="scarf")
# The cream end over his right shoulder lies on the teal one.
q = np.linspace(0, 1, 19)
for y0, y1, y2, rx, r in ((0.934, 0.930, 0.872, 0.110, 0.019), (0.912, 0.908, 0.846, 0.128, 0.020)):
    path = spline(np.array([(-0.040, y1 - 0.004, -0.120), (-rx * 0.80, y1 - 0.002, -0.085), (-rx - 0.006, y1 - 0.014, -0.012), (-rx * 0.84, y0 - 0.030, 0.066), (-0.040, y2 + 0.010, 0.120), (0.016, y2 - 0.004, 0.130)]), q)
    w = r * np.interp(q, [0, 0.12, 0.8, 1], [0.5, 1, 1, 0.35])
    F.add("scarf_end", "capelet", "Cream", *sweep(path, round_profile(9), unit((path - v3(0, 0.88, -0.01)) * [1, 0.6, 1]), scale=np.stack([w, w * 0.9], 1), crease=75))
c = v3(0, 0.922, 0.090)
F.gem("collar_gem", "capelet", "Gem", c, v3(0, 0.25, 1), v3(0, 1, 0), 0.0180, 0.0230, 0.012, setting="Gold", setting_w=0.0075)
F.cape(mat="Teal", width=(0.112, 0.140, 0.206), wrap=(66, 84, 92), depth=(0.054, 0.128, 0.186), z=(-0.070, -0.074, -0.076), hem=0.350, top=0.872, folds=6, fold=0.030, wave=-0.016, nu=29, nv=8, trim=("Gold", "lbr", 0.0215, 0.0060))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cream", r=(0.047, 0.060, 0.062, 0.046), wrinkles=0.0050, to=0.26, tris=460)
    tip = lambda ph: -0.016 * np.clip(1 - np.abs(ph) / 46, 0, 1)
    F.shoulder_plate("lame", s, [(0.062, 0.004), (0.076, -0.034), (0.082, -0.078)], (-128, 128), region="lame", nv=5, dip=tip, nu=17, mat="Leather", trim=("Gold", "lbr", 0.0175, 0.0075))
    F.shoulder_plate("pauldron", s, [(0.001, 0.056), (0.044, 0.050), (0.073, 0.026), (0.085, -0.012)], (-140, 140), closed=True, dip=tip, nu=17, mat="Leather", trim=("Gold", "b", 0.0200, 0.0085))
    V = F.vambrace(s, r=(0.064, 0.056, 0.047, 0.044), start=0.16, end=0.80, crest=0.0, notch=0.0, mat="Leather", trims=(("Gold", 0.0215, 0.0080), ("Gold", 0.0185, 0.0080)), rows=5)
    el, wr, fa, out_, side = F.forearm_frame(s)
    L = np.linalg.norm(wr - el)
    ring_ = np.concatenate([V, V[:, :1]], 1)

    def spot(deg, k):
        p_ = at(ring_, (deg % 360) / 360, k)
        return p_, unit(p_ - el - fa * ((p_ - el) @ fa))
    p_, n_ = spot(0, 0.40)
    diamond(F, "arm_stud", "farm", "Gold", p_ + n_ * 0.001, n_, fa, 0.0150, 0.0225, 0.012, side=t)
    for k in (54, -54):
        pts = [spot(k, x) for x in np.linspace(0.05, 0.95, 6)]
        F.add("arm_line", "farm", "Gold", *sweep(np.array([x + n * 0.002 for x, n in pts]), bar(0.0085, 0.0055, 0.3), np.array([n for _, n in pts]), crease=42), side=t)
    F.fist(s, "Skin", 1.08, uv=0.004)

# ---------------------------------------------------------------- legs
F.trousers("Cream", hip_r=(0.106, 0.062, 0.096), r=(0.060, 0.062, 0.074, 0.058), puff=0.016, to=0.44, folds=0.0060, tris=800)
for s in (1, -1):
    t = TAG[s]
    F.boot(s, (1.10, 1.00, 0.98), toe=None, tris=440)
    F.boot_cuff(s, 0.212, 0.096, 0.0600, 0.0520, thick=0.007, mat="Boot", count=22)
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    axis = lambda y: an + (kn - an) * (y - an[1]) / (kn[1] - an[1])
    b = np.linspace(0, 2 * np.pi, 22, endpoint=False)
    o = np.stack([np.sin(b), 0 * b, np.cos(b)], -1)
    for y, r, w, sink in ((0.204, 0.0630, 0.0220, 0.010), (0.104, 0.0560, 0.0170, 0.012)):
        F.add("boot_band", "shin" if y > 0.15 else "boot", "Gold", *sweep(axis(y) + o * r - UP * (sink * np.clip(np.cos(b), 0, 1) ** 3)[:, None], bar(w, 0.0080, 0.3), o, closed=True, crease=45), side=t)
        f = unit(v3(0.10 * s, 0.05, 1))
        diamond(F, "boot_stud", "shin" if y > 0.15 else "boot", "Gold", axis(y) + f * (r + 0.003) - UP * sink * 0.7, f, UP, 0.0175, 0.0230, 0.013, side=t)

# ---------------------------------------------------------------- scimitar
F.grip(-0.052, 0.034, 0.0150)
F.lathe("collar", "Gold", [(0.0150, 0.028), (0.0190, 0.030), (0.0190, 0.038), (0.0150, 0.042)], 12)
F.guard(0.088, top=(0.074, 0.056, 0.046, 0.072), low=(0.032, 0.036, 0.030, 0.052), deep=(0.0180, 0.0135, 0.0070), gem="Gem", gem_y=0.054, gem_size=(0.0145, 0.0190))
curved_blade(F, [(0.055, -0.022), (0.130, -0.014), (0.230, -0.012), (0.320, -0.024), (0.410, -0.058), (0.480, -0.108), (0.540, -0.168)], [0.044, 0.050, 0.060, 0.064, 0.056, 0.036, 0.0006], thick=0.0085, bevel=0.50, steps=19)
F.lathe("pommel_neck", "Gold", [(0.0140, -0.064), (0.0185, -0.062), (0.0185, -0.054), (0.0150, -0.050)], 12)
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
turned_piece(F, "pommel", "weapon", "Gold", [(0.0005, -0.0130), (0.0220, -0.0130), (0.0255, 0.0), (0.0220, 0.0130), (0.0005, 0.0130)], F.wp((0, -0.088, 0)), wx, 18)
for k in (1, -1):
    F.gem("pommel_gem", "weapon", "Gem", F.wp((0.0125 * k, -0.088, 0)), wx * k, wy, 0.0100, 0.0125, 0.0070)

# ---------------------------------------------------------------- shield
R, OUT, BULGE = 0.168, 0.080, 0.026
F.round_shield(R, OUT, BULGE, "Field", ("Gold", 0.0290, 0.0095), ring=("Gold", 0.078, 0.0085), boss=None, back="Leather")
S = F.bones["shield"][1]
flat = lambda x, y, up=0.0: F.sp((x, y, OUT + BULGE * (1 - (x * x + y * y) / R ** 2) + up))
F.gem("shield_boss", "shield", "Gold", flat(0, 0, 0.001), S[:, 2], S[:, 1], 0.0400, 0.0450, 0.0220)
for g in (0, 90, 180, 270):
    d = S[:, 1] * math.cos(D(g)) + S[:, 0] * math.sin(D(g))
    F.gem("shield_spike", "shield", "Gold", flat(math.sin(D(g)) * 0.133, math.cos(D(g)) * 0.133, 0.002), S[:, 2], d, 0.0200, 0.0350, 0.0130)
F.save()
