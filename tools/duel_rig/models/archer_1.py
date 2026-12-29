"""Goblin archer: long hooked nose, stitched brown hood with one orange horn, red shawl, brown vest, crooked bow."""
from face_drawn import drawn_face
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import ball_mesh, buckle
from parts_goblin import *
from parts_orc import *
from parts_robe import mantle

LIMB = [(0.0, 0.0), (0.050, -0.004), (0.098, -0.022), (0.185, 0.036), (0.265, -0.004), (0.340, -0.050), (0.384, -0.086)]
SKELETON = {
    "hip": (0.066, 0.420, 0.000), "knee": (0.096, 0.255, 0.010), "ankle": (0.122, 0.100, -0.008),
    "shoulder": (0.116, 0.668, -0.012), "elbow": (0.182, 0.546, -0.022), "hand": (0.234, 0.415, 0.020),
    "neck": (0, 0.819, -0.052), "waist": 0.530,
    "weapon": bow_table(LIMB, -0.084),
}
F = Orc("archer_1", SKELETON, {
    "Skin": painted("archer_1_face.png", 0.60, 0.10, faces=4), "EarIn": matte("#c4786a", 0.70), "Hood": matte("#4d2c22", 0.70), "Cloth": matte("#b03218", 0.80), "Horn": matte("#dd6a14", 0.45),
    "Vest": matte("#5c3524", 0.62), "Boot": matte("#6f412a", 0.60), "Sleeve": matte("#3a2a38", 0.82), "Trousers": matte("#38231f", 0.80), "Beige": matte("#d2a878", 0.72),
    "Gold": GOLD, "Steel": metal("#b8b2b0", 0.30, 0.75), "Wood": matte("#7d4527", 0.52),
})

# ---------------------------------------------------------------- head
from head_archer_1 import build_head

build_head(F, F.head(scale=1.20))

# ---------------------------------------------------------------- body
F.trunk([(0.400, 0.096, 0.080, 0.080), (0.450, 0.100, 0.084, 0.084), (0.500, 0.100, 0.084, 0.080), (0.570, 0.102, 0.086, 0.080), (0.640, 0.108, 0.082, 0.080), (0.695, 0.092, 0.066, 0.070), (0.745, 0.052, 0.048, 0.052)])
F.bare_trunk(0.400, 0.740, "Vest", rows=10, count=26)
F.sash("placket", [(0, 0.525), (0, 0.590), (0, 0.660)], "Vest", w=0.030, h=0.0035, n=6, off=0.0010)
for y in (0.6345, 0.5985, 0.5625):
    p, n = F.skin_at(np.array([y]), np.array([0.0]), 0.0035)
    F.add("button", "torso", "Steel", *dome(p[0], n[0], 0.0125, 0.0095, 12, 3))
    for s in (1, -1):  # stitched button loops
        F.sash("loop", [(12 * s, y), (24 * s, y), (37 * s, y)], "Hood", w=0.0060, h=0.0022, n=6, off=0.0008)
for s in (1, -1):
    F.mark("bow_tie", "torso", "Cloth", [(0.029 * s, 0.6300), (0.029 * s, 0.6410), (0.066 * s, 0.6500), (0.060 * s, 0.6350), (0.066 * s, 0.6200)], F.on_front, size=0.03, lift=0.0035)
    F.sash("seam", [(64 * s, 0.665), (58 * s, 0.610), (60 * s, 0.530)], "Boot", w=0.0080, h=0.0030, n=8, off=0.0008)
F.belt(0.500, "Boot", w=0.044, off=0.008, buckle=None)
c = F.T.on(np.array([0.500]), np.array([0.0]), 0.0190)[0][0]
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0370, 0.0400), mat="Steel", wire=0.0115)
# Tunic below the belt: brown halves that end in points in front, red corners at the sides.
for s in (1, -1):
    G = F.skirt("skirt", 0.492, 0.374, (0.100, 0.088), (0.146, 0.124), "Vest", folds=2, fold=0.003, region="robe", nu=17, nv=6, a0=3 if s > 0 else -178, a1=178 if s > 0 else -3, trim=("Boot", "lb" if s > 0 else "br", 0.0110, 0.0042))
    for a0, a1 in ((34, 82), (112, 158)):
        F.tasset("side", s, 0.488, lambda u: 0.380 + 0.020 * np.abs(2 * u - 1) ** 2, a0, a1, r=(0.112, 0.100), flare=0.42, off=0.008, mat="Vest", trim=("Cloth", "lbr", 0.0160, 0.0045), nu=8, nv=4)

# ---------------------------------------------------------------- shawl: folds round the neck, a pointed cloth over the shoulders
ROWS = [(0.078, 0.066, 0.066, 0.758, 0.0, 0.0, 0.0, -0.026), (0.120, 0.092, 0.092, 0.738, 0.0, 0.0, 0.004, -0.022), (0.176, 0.106, 0.112, 0.702, 0.010, 0.022, 0.012, -0.016), (0.202, 0.112, 0.126, 0.662, 0.040, 0.060, 0.022, -0.014), (0.212, 0.114, 0.134, 0.641, 0.060, 0.082, 0.032, -0.014)]
G = mantle(F, ROWS, "Cloth", ("Cloth", 0.0100, 0.0035), folds=3, depth=0.005, nu=33, fine=8, calm=0.5)
F.cowl([cloth_roll(0.068, 0.062, 0.776, front=0.010, z=-0.034, r=0.0170), cloth_roll(0.090, 0.080, 0.756, front=0.022, side=0.004, z=-0.028, r=0.0180, tilt=0.006), cloth_roll(0.116, 0.102, 0.734, front=0.040, back=0.006, side=0.008, z=-0.020, r=0.0205, tilt=-0.010, turn=16),
        cloth_roll(0.142, 0.122, 0.716, front=0.050, back=0.016, side=0.016, z=-0.016, r=0.0205, tilt=0.010, turn=-16)], base=(0.110, 0.044, 0.084), mat="Cloth", tris=2300, blend=0.007)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    el, wr = F.j("farm_" + t), F.j("hand_" + t)
    F.arm(s, "Sleeve", r=(0.043, 0.046, 0.042, 0.034), wrinkles=0.0042, tris=420, to=0.60)
    F.vambrace(s, r=(0.047, 0.045, 0.041, 0.041), start=0.10, end=0.74, crest=0.0, notch=0.0, trims=(("Boot", 0.0080, 0.0040), ("Boot", 0.0140, 0.0052)), mat="Vest", count=20, rows=4)
    F.limb_wrap(s, el, wr, 0.02, 0.34, (0.0535, 0.0520), "Boot", "farm", folds=1, h=0.0055, name="cuff_fold")
    _, _, fa, o, side = F.forearm_frame(s)
    L_ = np.linalg.norm(wr - el)
    for g in (-70, -20, 30, 80):
        d = o * math.cos(D(g)) + side * math.sin(D(g))
        F.add("cuff_stud", "farm", "Steel", *dome(el + fa * L_ * 0.50 + d * 0.0440, d, 0.0080, 0.0065, 9, 3), side=t)
    F.fist(s, "Skin", 1.02, tris=780, uv=0.004, tint=(0.70, 0.72, 0.60))

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.092, 0.058, 0.080), r=(0.058, 0.054, 0.054, 0.046), folds=0.0052, tris=800)
for s in (1, -1):
    t = TAG[s]
    F.stomper(s, size=(0.80, 0.86, 0.80), mat="Boot", toe="Boot", sole="Boot", rivets=(), tint=(0.94, 0.72), tris=540)
    F.leg_ring("boot_shaft", s, "Vest", ((0.046, 0.200), (0.054, 0.180), (0.055, 0.150), (0.058, 0.122)), count=18)
    G = F.leg_ring("boot_cuff", s, "Boot", ((0.052, 0.238), (0.072, 0.240), (0.0765, 0.233), (0.0755, 0.200), (0.0745, 0.163), (0.0700, 0.157), (0.0560, 0.162)), count=22)
    p = G[3][2 if s > 0 else 20]
    n = unit((p - G[3].mean(0)) * [1, 0, 1])
    F.add("boot_stud", "shin", "Steel", *dome(p, n, 0.0105, 0.0080, 10, 3), side=t)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.004, 0.468, -0.138), v3(-0.142, 0.742, -0.176)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (a, b, h) in enumerate(((-.022, .006, .090), (-.004, .018, .104), (.020, .010, .096), (.004, -.014, .100), (.026, -.008, .084))):
        w = unit(d + x * a * 6 + y * b * 6)
        arrow(add, mouth + x * a + y * b + w * h, -w, x + y * 0.4 * i, h + 0.030, fletch=(("Cloth", 20), ("Cloth", 140), ("Cloth", 260)), size=(0.052, 0.0175), head=None, ring=None, back=0.012, sides=5)


quiver(F, low, high, (0.0370, 0.0460), "Vest", trim="Boot", bands=(0.0, 0.22, 0.82, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Hood")
lacing(F, low, high, (0.0370, 0.0460), count=4, span=(0.34, 0.70), dark="Hood")
bow(F, LIMB, w=(0.0125, 0.0135, 0.0075), d=(0.0130, 0.0140, 0.0075), string=(-0.084, 0.0017), grip_=None, rings=None, tips=None, string_mat="Beige", steps=19)
for i in range(7):
    y = (i - 3) * 0.0145
    F.lathe("bow_grip", "Cloth", [(0.0120, y - 0.0074), (0.0165, y - 0.0052), (0.0175, y), (0.0165, y + 0.0052), (0.0120, y + 0.0074)], 10, crease=70, at_=(0, 0, np.interp(abs(y), [q[0] for q in LIMB], [q[1] for q in LIMB])))
for s in (1, -1):
    P, N = ball_mesh(v3(0, 0, 0), 0.0125, 9, 6)
    W = F.bones["weapon"][1]
    F.add("bow_curl", "bow", "Wood", P * 1.0 @ W.T + F.wp((0, 0.386 * s, -0.096)), N @ W.T, ao=0.5)
F.save()
