"""Maren, the sorceress: long violet waves under a silver circlet, indigo robe with a pointed mantle, crystal staff, book at the belt."""
from parts import *
from parts_finery import lens_brooch, open_diamonds
from parts_robe import bell_sleeve, cape_border, collar, gown_chains, leave_away, mantle
from parts_woman import lady
from parts_staff import crystal_head, ferrule, shaft, tome

SKELETON = {
    "hip": (0.072, 0.575, 0.000), "knee": (0.098, 0.335, 0.008), "ankle": (0.120, 0.105, -0.012),
    "shoulder": (0.112, 0.800, -0.012), "elbow": (0.160, 0.668, -0.020), "hand": (0.236, 0.516, 0.020),
    "neck": (0, 0.917, -0.028), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": 0.22},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.480, "base": 0.400},
    "cape": [(0.085, 0.800, -0.085), (0.136, 0.600, -0.125), (0.250, 0.185, -0.155)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.640, 0.092), (0, 0.45, 0.116), (0, 0.290, 0.128)]),
               **gown_chains("flap", (-125, -75, -28, 28, 75, 125), 0.640, 0.235, (0.090, 0.080), (0.205, 0.145), joints=4, bulge=0.012),
               "hair0": ("head", 5, [(0.070, 0.965, -0.100), (0.110, 0.830, -0.160), (0.075, 0.650, -0.180)]),
               "hair1": ("head", 5, [(0.000, 0.965, -0.130), (0.000, 0.820, -0.175), (0.000, 0.640, -0.190)]),
               "hair2": ("head", 5, [(-0.070, 0.965, -0.100), (-0.110, 0.830, -0.160), (-0.075, 0.650, -0.180)]),
               "hair3": ("head", 5, [(0.095, 0.950, -0.020), (0.135, 0.860, 0.030), (0.140, 0.760, 0.060)]),
               "hair4": ("head", 5, [(-0.095, 0.950, -0.020), (-0.150, 0.850, 0.030), (-0.175, 0.745, 0.055)])},
}
F = Fighter("maren", SKELETON, {
    "Skin": painted("maren_face.png", 0.60, 0.17, faces=4), "Hair": painted("maren_hair.png", 0.62, 0.06),
    "Robe": matte("#271b5c", 0.80, side_colour=False), "Violet": matte("#7432b0", 0.70, glow=0.05), "Dark": matte("#2a2038", 0.85),
    "Gold": GOLD, "Silver": metal("#c9c2d2", 0.28), "Amethyst": metal("#9a34f0", 0.14, 0.2, glow=0.35),
    "Leather": matte("#5c3626", 0.60), "Boot": matte("#4c2d23", 0.56), "Sole": matte("#4a2c22", 0.75), "Paper": matte("#f0dcb8", 0.8),
})

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width.
FACE = ((0.7735, 0.0080), (0.7800, 0.0265), (0.7900, 0.0400), (0.8000, 0.0480), (0.8100, 0.0545), (0.8200, 0.0590), (0.8300, 0.0625), (0.8450, 0.0665), (0.8600, 0.0690), (0.8800, 0.0710), (0.9000, 0.0705), (0.9200, 0.0680), (0.9500, 0.0600))
H = F.head(scale=0.80, **lady(FACE))
from head_maren import maren
maren(F, H)

# ---------------------------------------------------------------- body
F.trunk([(0.540, 0.104, 0.084, 0.084), (0.600, 0.096, 0.078, 0.076), (0.655, 0.076, 0.068, 0.064), (0.720, 0.090, 0.086, 0.076), (0.775, 0.100, 0.088, 0.082), (0.825, 0.086, 0.062, 0.070), (0.860, 0.050, 0.044, 0.046)])
F.cuirass(0.600, 0.858, "Robe", rows=9, count=30)
for s in (1, -1):  # violet insets with golden seams
    q = np.linspace(0, 1, 9)
    a, y = np.radians(np.interp(q, [0, 0.5, 1], [44, 34, 25])) * s, np.interp(q, [0, 1], [0.772, 0.672])
    p, n = F.T.on(y, a, 0.0012)
    F.add("inset", "torso", "Violet", *sweep(p, bar(0.013, 0.0022, 0.3), n))
    p, n = F.T.on(y, a - np.radians(7.5) * s, 0.0016)
    F.add("inset_seam", "torso", "Gold", *sweep(p, half_round(0.0055, 0.0034, 4), n))
F.belt(0.655, w=0.040, size=(0.036, 0.030))
collar(F, [(0.055, 0.056, 0.052, 0.883, -0.022), (0.052, 0.054, 0.050, 0.867, -0.020), (0.056, 0.058, 0.052, 0.850, -0.018), (0.064, 0.066, 0.058, 0.828, -0.016)], "Robe", slit=4)

# Mantle: the long pointed layer, the short one over it, a brooch where it closes.
ROWS = [(0.068, 0.066, 0.064, 0.860, -0.030, 0.0, 0.0, -0.014), (0.118, 0.092, 0.092, 0.842, -0.024, 0.006, 0.004, -0.016), (0.166, 0.102, 0.112, 0.800, 0.010, 0.030, 0.010, -0.016), (0.190, 0.105, 0.124, 0.752, 0.052, 0.075, 0.012, -0.014), (0.202, 0.106, 0.134, 0.708, 0.092, 0.125, 0.018, -0.012)]
mantle(F, ROWS, "Robe", ("Violet", 0.026, 0.0052), depth=0.013, folds=7, nu=35, calm=0.9, fine=11)
F.cloth("mantle_low", "capelet", "Robe", np.array([np.stack([x * np.sin(a), y - d * np.clip(1 - np.abs(a - np.pi) / 1.55, 0, 1), z * np.cos(a) - 0.016], -1)
        for a in [np.linspace(D(100), D(260), 25)] for x, y, d, z in ((0.150, 0.740, 0.02, 0.104), (0.170, 0.680, 0.06, 0.128), (0.180, 0.630, 0.10, 0.146), (0.172, 0.585, 0.130, 0.156))]), 0.005, 75, (0, 0.65, 0), ("Violet", "b", 0.025, 0.0048))
c = v3(0, 0.8000, 0.107)
lens_brooch(F, c, v3(0, 0.20, 1), 0.0215)
open_diamonds(F, c - v3(0, 0.016, 0), v3(0, 0, 1), 3, on=lambda y: tuple(q[0] for q in F.T.on(np.array([y]), np.array([0.0]), 0.0015)))

# The inner robe closes the gap between the flaps.
F.skirt("robe_in", 0.636, 0.262, (0.074, 0.054), (0.172, 0.084), "Robe", folds=9, fold=0.010, flare=0.80, a0=-36, a1=36, region="gown:flap", nu=8, nv=6)
# Coat: the long back hangs like a cape, two front flaps with golden borders, the violet strip between them.
G = F.cape("Robe", width=(0.085, 0.165, 0.250), wrap=(60, 74, 84), depth=(0.045, 0.074, 0.110), z=(-0.050, -0.066, -0.080), hem=0.176, top=0.780, folds=5, fold=0.030, wave=0.006, nu=31, shade=0.35)
cape_border(F, G, "Violet", "lr", 0.026, 0.0045)
cape_border(F, G, "Gold", "b", 0.022, 0.0062)
for s in (1, -1):
    G = F.skirt("flap", 0.640, 0.228, (0.080, 0.072), (0.198, 0.138), "Robe", folds=9, fold=0.012, flare=0.72, a0=30 if s > 0 else -128, a1=128 if s > 0 else -30, region="gown:flap", trim=("Gold", "lb" if s > 0 else "br", 0.0165, 0.0055), nu=15, nv=10)
    # Violet lines that run from the belt round the hips.
    q = np.linspace(0, 1, 12)
    p = np.array([at(G, (0.04 + 0.90 * i) if s > 0 else 1 - (0.04 + 0.90 * i), 0.02 + 0.34 * i ** 0.75) for i in q])
    F.add("hip_line", "gown:flap", "Violet", *sweep(p, bar(0.0165, 0.0060, 0.3), unit(p * [1, 0, 1])))
F.tabard(0.640, 0.280, half=(0.029, 0.041), z=([0.64, 0.45, 0.24], [0.080, 0.113, 0.134]), point=0.036, mat="Violet", trim=("Gold", 0.0125, 0.0048))

# ---------------------------------------------------------------- arms, legs
for s in (1, -1):
    bell_sleeve(F, s, r=(0.040, 0.044, 0.053, 0.062), to=0.74, sag=0.006, cuff=("Gold", 0.021, 0.0062))
    F.arm(s, "Skin", r=(0.030, 0.028, 0.027, 0.024), wrinkles=0, tris=140, to=0.90, uv=0.004)
    el, wr, fa, out, side = F.forearm_frame(s)
    q = el + (wr - el) * 0.76
    ph = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    F.add("wristband", "farm", "Gold", *sweep(q + (out * np.cos(ph) + side * np.sin(ph)) * 0.029, half_round(0.017, 0.0065, 5, foot=0.8), out * np.cos(ph) + side * np.sin(ph), closed=True), side=TAG[s])
    F.fist(s, "Skin", 0.90, uv=0.004, second=True, tris=770)
    F.boot(s, (1.22, 1.0, 0.98), toe=None, shaft=0.0, tris=480)
    F.boot_cuff(s, 0.184, 0.136, 0.057, 0.055)
    F.boot_cuff(s, 0.146, 0.106, 0.060, 0.065, name="boot_fold")
F.trousers("Dark", hip_r=(0.070, 0.045, 0.058), r=(0.030, 0.029, 0.034, 0.053), puff=0.0, tris=860, to=0.78)
leave_away(F, "trousers", lambda c: (c[:, 1] > 0.375) & (np.abs(c[:, 0]) > np.interp(c[:, 1], [0.335, 0.575], [0.080, 0.056])))  # hidden by the robe

# ---------------------------------------------------------------- staff and book
shaft(F, -0.500, 0.395, 0.0125, "Leather")
ferrule(F, -0.520, -0.470, 0.0150, cap=True)
mid = crystal_head(F, 0.390, w=0.030, h=0.110)
tome(F, "tome", "tasset", (v3(0.128, 0.560, 0.045), v3(0.35, 0, -1), v3(0.10, 1, 0), v3(1, 0, 0.35)), side="l")
F.add("tome_strap", "tasset", "Leather", *sweep([(0.082, 0.655, 0.034), (0.112, 0.640, 0.041), (0.128, 0.612, 0.045)], bar(0.022, 0.006), v3(1, 0, 0.35)), side="l")
F.save()
