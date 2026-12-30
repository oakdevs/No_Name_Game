"""Torgal, the beast tamer: heavy brown dreadlocks with cream bands, tied beard, white stripe over the nose, ochre coat with zigzag hem and fleece, short crescent axe."""
from head_torgal import build_head
from parts_fleece import fleece, lay_coat, lay_sleeve, plain, woven
from parts_orc import Orc
from parts import *

UP = v3(0, 1, 0)
SKELETON = {
    "hip": (0.092, 0.550, 0.000), "knee": (0.122, 0.325, 0.008), "ankle": (0.150, 0.125, -0.010),
    "shoulder": (0.172, 0.858, -0.012), "elbow": (0.242, 0.700, -0.028), "hand": (0.292, 0.530, 0.014),
    "neck": (0, 0.986, -0.018), "waist": 0.620,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.400, 0.190), "base": (0.215, 0.120), "held": 0.110},
    "chains": {"hair0": ("head", 5, [(-0.095, 1.090, 0.060), (-0.125, 0.930, 0.085), (-0.105, 0.690, 0.140)]),
               "hair1": ("head", 5, [(0.085, 1.080, -0.120), (0.110, 0.920, -0.170), (0.085, 0.720, -0.165)]),
               "hair2": ("head", 5, [(0.000, 1.080, -0.150), (0.000, 0.900, -0.195), (0.005, 0.660, -0.165)]),
               "hair3": ("head", 5, [(-0.085, 1.080, -0.120), (-0.110, 0.920, -0.170), (-0.085, 0.720, -0.165)])},
}
F = Orc("torgal", SKELETON, {
    "Skin": painted("torgal_face.png", 0.60, faces=4), "Hair": painted("torgal_hair.png", 0.62, 0.05), "Cloth": painted("torgal_cloth.png", 0.82, 0.05),
    "Fleece": matte("#f6cda0", 0.88, glow=0.04), "Leather": matte("#643629", 0.60), "Boot": matte("#603327", 0.62), "Grip": matte("#55291f", 0.58), "Gold": GOLD,
    "Steel": metal("#77747c", 0.40, 0.70), "Blade": metal("#cfcbd6", 0.22), "Dark": matte("#2c1613", 0.80),
})
# ---------------------------------------------------------------- head
H = F.head(scale=1.05)
build_head(F, H)

# ---------------------------------------------------------------- coat
F.trunk([(0.560, 0.136, 0.134, 0.116), (0.630, 0.138, 0.138, 0.122), (0.700, 0.136, 0.133, 0.118), (0.780, 0.150, 0.134, 0.124), (0.850, 0.150, 0.120, 0.120), (0.900, 0.120, 0.100, 0.104), (0.945, 0.080, 0.080, 0.080)])
F.cuirass(0.626, 0.940, "Cloth", rows=12, count=32)
G = F.skirt("coat", 0.662, 0.338, (0.122, 0.122), (0.222, 0.180), "Cloth", folds=5, fold=0.008, a0=5.5, a1=354.5, region="robe", nu=57, nv=9, z=0.0, thick=0.007)
GN = surface_normals(G, (0, 0.5, 0))
O, L1, B0 = "#c9752f", "#eba561", "#5b3027"
woven(F.picture("torgal_cloth.png"), ground=O,
      coat=[(L1, 12, 0.500, 0.075, None, 0.25), (B0, 12, 0.690, 0.075, None, 0.25), (O, 12, 0.880, 0.062, None, 0.25)],
      sleeve_ground=B0, sleeve=[("#e39a57", 5, 0.545, 0.085, 0.135, 0.0)])
lay_coat(F, "coat", "Cloth", 0.338, 0.662, lining="Dark")
fleece(F, "coat_hem", "robe", "Fleece", G[-1] + GN[-1] * -0.002 + UP * 0.004, GN[-1], w=0.0290, h=0.0200, count=64, lump=0.24, sway=0.0060, across=UP, wave=0.050, sides=8)
for e, s in ((0, 1), (-1, -1)):
    # The border runs up the opening of the coat and on over the chest to the collar.
    low = G[::-1, e] + np.array([0.013 * s, 0, 0]) + GN[::-1, e] * 0.002
    y = np.linspace(0.668, 0.850, 7)
    p, n = F.T.on(y, np.arcsin(np.linspace(0.0165, 0.0150, 7) * s / 0.134), 0.003)
    fleece(F, "front_low", "robe", "Fleece", low, GN[::-1, e], w=0.0150, h=0.0105, seed=5 + s, lump=0.08, sides=7)
    fleece(F, "front", "torso", "Fleece", p, n, w=0.0145, h=0.0105, seed=8 + s, lump=0.08, sides=7)

# Shoulders: the lowered hood in soft folds, its fleece border runs down to the first toggle.
F.cowl([cloth_roll(0.108, 0.094, 0.930, front=0.050, z=-0.012, r=0.026), cloth_roll(0.140, 0.112, 0.900, front=0.055, side=0.004, z=-0.012, r=0.030),
        cloth_roll(0.160, 0.122, 0.862, front=0.050, side=0.010, z=-0.012, r=0.028)], base=(0.140, 0.055, 0.105), mat="Cloth", tris=1900, blend=0.008, cell=0.0062)
half = [(0.0145, 0.842, 0.1390), (0.034, 0.876, 0.1400), (0.072, 0.912, 0.1200), (0.110, 0.940, 0.0720), (0.126, 0.955, 0.0050), (0.108, 0.964, -0.0620), (0.056, 0.968, -0.1040)]
line = spline(np.array(half + [(0, 0.968, -0.1140)] + [(-x, y, z) for x, y, z in half[::-1]]), np.linspace(0, 1, 44))
fleece(F, "collar", "chest", "Fleece", line, unit((line - v3(0, 0.90, -0.01)) * [1, 1.6, 1]), w=0.0235, h=0.0185, seed=2, lump=0.18, taper=0.03)

for y in (0.772, 0.676):  # two toggles
    x = np.linspace(-0.070, 0.070, 11)
    a = np.linspace(-1.2, 1.2, 241)
    q = F.T.at(np.full(241, y), a)
    p, n = F.T.on(np.full(11, y), np.interp(x, q[:, 0], a), 0.0105)
    F.add("toggle", "torso", "Leather", *sweep(p, bar(0.0480, 0.0120, 0.30), n, scale=np.interp(np.abs(x), [0, 0.060, 0.070], [1, 1, 0.80])[:, None] * [[1, 1]], crease=42))
    for s in (1, -1):
        c, n = F.T.on(np.array([y]), np.array([np.interp(0.0440 * s, q[:, 0], a)]), 0.0215)
        F.add("toggle_button", "torso", "Gold", *dome(c[0], n[0], 0.0170, 0.0125, 14, 4))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = (F.j(b + t) for b in ("uarm_", "farm_", "hand_"))
    G = F.shoulder_plate("cap_sleeve", s, [(0.0004, 0.071), (0.054, 0.064), (0.083, 0.024), (0.094, -0.046)], (-180, 180), center=(-0.004, -0.004, 0.0), lean=(0.56, 0.83, 0.02), mat="Cloth", closed=True, thick=0.007, nu=27, nv=7, back=True, crease=70)
    ring = G[-1][:-1]
    c = ring.mean(0)
    fleece(F, "cap_fleece", "pauldron", "Fleece", ring, unit(ring - c), w=0.0250, h=0.0190, closed=True, seed=4 + s, lump=0.20, side=t)
    F.arm(s, "Leather", r=(0.050, 0.070, 0.069, 0.066), wrinkles=0.0022, to=0.46, tris=620)
    lay_sleeve(F, "sleeve", "Cloth", s, 0.270)
    fa = unit(wr - el)
    x = unit(np.cross(fa, v3(0, 0, 1)))
    z = np.cross(x, fa)
    g = np.linspace(0, 2 * np.pi, 22, endpoint=False)
    way = x * np.cos(g)[:, None] + z * np.sin(g)[:, None]
    Lf = np.linalg.norm(wr - el)
    fleece(F, "cuff", "farm", "Fleece", el + fa * Lf * 0.36 + way * 0.0640, way, w=0.0265, h=0.0200, closed=True, seed=7 + s, lump=0.22, side=t)
    F.limb_wrap(s, el, wr, 0.40, 0.86, (0.0560, 0.0520), "Leather", "farm", folds=2, h=0.0050, name="glove_shaft")
    F.fist(s, "Leather", 1.36, grip=0.0235, tris=980, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- legs
F.trousers("Boot", hip_r=(0.102, 0.060, 0.086), r=(0.045, 0.043, 0.060, 0.064), tris=900, puff=0.0, to=0.45, folds=0.0040)
for s in (1, -1):
    F.stomper(s, size=(1.0, 0.98, 0.98), mat="Boot", toe="Boot", sole="Boot", rivets=(), tint=(1.0, 0.84), tris=620, strap=False)
    F.leg_ring("knee_fold", s, "Boot", ((0.062, 0.328), (0.0820, 0.312), (0.0930, 0.284), (0.0950, 0.262), (0.0860, 0.238), (0.0660, 0.224)), count=24)
    F.leg_ring("boot_shaft", s, "Boot", ((0.060, 0.226), (0.0730, 0.222), (0.0760, 0.200), (0.0770, 0.170), (0.0800, 0.140)), count=24)
    F.leg_ring("boot_fold", s, "Boot", ((0.074, 0.180), (0.0850, 0.176), (0.0900, 0.160), (0.0900, 0.142), (0.0800, 0.134)), count=26, notch=0.0, shift=0.004)

# ---------------------------------------------------------------- axe
F.grip(-0.140, 0.306, 0.0245, "Grip", pitch=0.040, sides=10, groove=0.0030, rows=30)
for a, b, r in ((-0.196, -0.124, 0.0330), (0.300, 0.386, 0.0440)):
    F.lathe("ring", "Gold", [(0.0004, a), (r * 0.90, a), (r, a + 0.006), (r, b - 0.006), (r * 0.90, b), (0.0004, b)], 16, crease=40)
F.lathe("axe_core", "Steel", [(0.0370, 0.380), (0.0385, 0.386), (0.0385, 0.404), (0.0350, 0.408), (0.0350, 0.414), (0.0385, 0.418), (0.0385, 0.436), (0.0330, 0.444), (0.0004, 0.445)], 16, crease=40)
EDGE = [(0.592, 0.058), (0.560, 0.118), (0.515, 0.172), (0.460, 0.210), (0.410, 0.222), (0.350, 0.214), (0.290, 0.190), (0.235, 0.160), (0.196, 0.136)]
BACK = [(0.588, 0.0575), (0.545, 0.105), (0.500, 0.146), (0.455, 0.172), (0.408, 0.181), (0.355, 0.177), (0.300, 0.162), (0.245, 0.146), (0.1975, 0.1355)]
NECK = [(0.5870, 0.0570), (0.540, 0.074), (0.494, 0.068), (0.460, 0.046), (0.436, 0.030), (0.345, 0.040), (0.332, 0.082), (0.280, 0.124), (0.1985, 0.1350)]
F.crescent(EDGE, BACK, NECK, thick=(0.0165, 0.0115, 0.0090, 0.0003), mats=("Steel", "Blade"), rows=23)
wx = F.bones["weapon"][1][:, 0]
wz = F.bones["weapon"][1][:, 2]
for y, r in ((-0.160, 0.0330), (0.343, 0.0440)):
    for d in (wx, -wx):
        F.add("ring_stud", "weapon", "Gold", *dome(F.wp((0, y, 0)) + d * (r - 0.001), d, 0.0125, 0.0100, 12, 3))
plain(F, "Cloth")
F.save()
