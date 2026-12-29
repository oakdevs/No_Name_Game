"""Maren, the sorceress: long violet waves under a silver circlet, indigo robe with a pointed mantle, crystal staff, book at the belt."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_finery import circlet, drops, lens_brooch, open_diamonds
from parts_hair import Mane, ring_point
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
SKIN = "#f9b285"

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width.
FACE = ((0.7735, 0.0080), (0.7800, 0.0265), (0.7900, 0.0400), (0.8000, 0.0480), (0.8100, 0.0545), (0.8200, 0.0590), (0.8300, 0.0625), (0.8450, 0.0665), (0.8600, 0.0690), (0.8800, 0.0710), (0.9000, 0.0705), (0.9200, 0.0680), (0.9500, 0.0600))
H = F.head(scale=0.80, **lady(FACE))
drawn_face(H, "maren_face.png", "faces_maren.png", marks=(214, 387.5, 514), outline=FACE, hide=[[(-0.012, 0.970), (0.012, 0.970), (0.0035, 0.919), (-0.0035, 0.919)]] + [both_ for s in (1, -1) for both_ in ([(0.0685 * s, 0.896), (0.0685 * s, 0.940), (0.09 * s, 0.940), (0.09 * s, 0.896)], [(0.0705 * s, 0.897), (0.0690 * s, 0.888), (0.0690 * s, 0.868), (0.09 * s, 0.868), (0.09 * s, 0.897)])], gain=0.90, warm=1.22, rose=0.30)
H.build(2700, hide=lambda c: c[:, 1] > 0.968 - 0.30 * (0.05 - c[:, 2]))
V1, V2 = ("#26072f", "#4c165f", "#9a49b2", "#5e2074"), ("#1d052a", "#3d1150", "#82389b", "#4c1862")
ribbons(F.picture("maren_hair.png"), [V1, V2, V1, V2, V1, V2, V1, V2])

H.hair_cap(ears=True, tint=1.0, uv=(0.06, 0.30), cut=(0.952, 0.070, 0.76, 0.65), radii=(0.104, 0.116, 0.112), center=(0, 0.922, -0.026))
M = Mane(H, seed=11)
rng = np.random.default_rng(4)
BAND = [(0, 0.950), (22, 0.950), (55, 0.932), (90, 0.904), (130, 0.898), (180, 0.896)]
band_y = lambda az: np.interp(abs((az + 180) % 360 - 180), *zip(*BAND))
band_r = lambda az: np.interp(abs((az + 180) % 360 - 180), [60, 90, 130, 180], [0.094, 0.102, 0.112, 0.114])
# Combed from a parting on her left over to both sides and back; every strand ends below the circlet.
B = lambda az, d=0.0: (az, band_y(az) - 0.004, band_r(az) + d)
for e, root, lift, w in ((180, (10, 66, .004), .036, .036), (158, (30, 80, .004), .038, .034), (202, (60, 84, .004), .042, .034), (136, (26, 74, .002), .036, .033), (224, (20, 82, .004), .046, .034),
                         (114, (23, 66, .000), .034, .032), (246, (16, 74, .002), .048, .034),):
    M.swoop(root, B(e), lift * (0.45 if abs(e) > 130 else 0.12) + rng.uniform(-.003, .003), bow=0.012, w=w, h=w * 0.6)
# The front as it is drawn: big rolls that rise at the diadem and fall to both sides over the circlet.
R_ = dict(steps=12, sides=6, root=0.62, belly=0.45, point=3.0)
for w, way in ((0.0230, ((0.004, 0.962, .002), (-0.022, 0.982, .010), (-0.058, 0.970, .014), (-0.090, 0.935, .018), (-0.108, 0.900, .026))),
               (0.0250, ((0.008, 0.968, .002), (-0.018, 1.003, .012), (-0.062, 0.996, .022), (-0.098, 0.962, .028), (-0.122, 0.925, .040))),
               (0.0270, ((0.012, 0.975, .002), (0.002, 1.022, .020), (-0.045, 1.028, .030), (-0.088, 1.000, .034), (-0.110, 0.950, .034), (-0.112, 0.910, .034))),
               (0.0260, ((0.030, 0.985, .004), (0.022, 1.020, .018), (-0.018, 1.036, .028), (-0.066, 1.020, .036), (-0.104, 0.988, .042), (-0.114, 0.940, .040))),
               (0.0220, ((0.016, 0.962, .002), (0.042, 0.974, .010), (0.066, 0.960, .012), (0.084, 0.930, .014), (0.094, 0.898, .018))),
               (0.0250, ((0.022, 0.968, .002), (0.048, 0.990, .012), (0.074, 0.974, .016), (0.092, 0.940, .018), (0.097, 0.903, .022))),
               (0.0260, ((0.032, 0.985, .004), (0.044, 1.014, .018), (0.068, 1.004, .024), (0.090, 0.970, .026), (0.097, 0.925, .026)))):
    M.front(way, w, w * 0.70, **R_)
# Below the circlet: a dark ground, then combed waves in two layers down the back.
M.body([(0.905, 0.098, 0.104), (0.850, 0.112, 0.134), (0.760, 0.130, 0.160), (0.660, 0.118, 0.166), (0.590, 0.080, 0.160)], chain="hair1", arc=(92, 268), tint=0.8)
chain = lambda az: "hair0" if az < 146 else "hair2" if az > 214 else "hair1"
K = dict(steps=18, h=0.026, root=0.80, belly=0.5, point=2.0, lift=0.6)
K = {**K, "steps": 15}
for s in (1, -1):  # two halves that mirror each other, longest in the middle
    g = lambda *w: [w[0]] + [(180 - (180 - a) * s, y, r) for a, y, r in w[1:]]
    m = lambda a: 180 - (180 - a) * s
    M.sheaf(g(B(m(88)), (92, 0.850, 0.138), (100, 0.745, 0.178), (118, 0.650, 0.200), (146, 0.585, 0.208)), g(B(m(176)), (174, 0.850, 0.150), (168, 0.745, 0.188), (180, 0.610, 0.204), (188, 0.462, 0.212)),
            5, 0.0450, chain, wave=0.027 * s, phase=0.3, step=0.10, turns=1.35, uneven=0.25, **K)
    M.sheaf(g(B(m(112), .006), (114, 0.850, 0.154), (122, 0.750, 0.198), (142, 0.670, 0.214), (158, 0.590, 0.224)), g(B(m(160), .006), (158, 0.850, 0.162), (148, 0.745, 0.204), (166, 0.640, 0.218), (176, 0.520, 0.224)),
            3, 0.0400, chain, wave=0.030 * s, phase=0.9, step=0.15, turns=1.30, uneven=0.3, **K)
# Curls that leave the outline.
for az, d, c in ((104, 0, "hair0"), (256, 1, "hair2"), (118, 1, "hair0"), (240, 0, "hair2")):
    s = 1 if az < 180 else -1
    M.flow([B(az), (az - 4 * s, 0.850, 0.150), (az - 8 * s, 0.760 - 0.03 * d, 0.196), (az - 2 * s, 0.690 - 0.05 * d, 0.206), (az - 22 * s, 0.655 - 0.06 * d, 0.232), (az - 30 * s, 0.690 - 0.06 * d, 0.250)], 0.030, wave=0.014, turns=1.2, phase=1.0 + d, chain=c, **K)
# Behind the ears and forward over the shoulders, more of it on the right.
for s, ch, more in ((1, "hair3", 0), (-1, "hair4", 1)):
    q = 0.93 if s > 0 else 1.0  # narrower on her left
    fl = lambda *w: [(a * s, y, r) for a, y, r in w]
    M.sheaf(fl(B(100), (100, 0.870, 0.140), (100, 0.780, 0.166), (88, 0.690, 0.186), (70, 0.620 - 0.04 * more, 0.190)), fl(B(112), (110, 0.870, 0.146), (108, 0.780, 0.180), (96, 0.690, 0.206 + .010 * more), (80, 0.600 - 0.05 * more, 0.222 + .026 * more)),
            2 + more, 0.0290, ch, wave=0.024, phase=1.2 if s > 0 else 4.0, step=0.35, turns=1.8, start=-0.10, fall=(0.89, 0.76), **K)
    # Two full waves close beside the cheek, as drawn, and the short strand in front of the ear.
    S = dict(chain=ch, steps=16, sides=5, root=0.60, belly=0.32, point=2.4, fall=(0.88, 0.74))
    M.front([(0.080 * s, 0.920, None, .026), (0.089 * s, 0.893, None, .028), (0.114 * s * q, 0.862, None, .024), (0.127 * s * q, 0.825, None, .018), (0.108 * s * q, 0.782, None, .026), (0.090 * s, 0.742, None, .056), (0.100 * s * q, 0.700, None, .104), (0.124 * s * q, 0.664 - .02 * more, None, .110), (0.116 * s * q, 0.626 - .03 * more, None, .112)], 0.0285, 0.0180, **S)
    M.front([(0.090 * s, 0.915, None, -.008), (0.112 * s * q, 0.888, None, -.014), (0.143 * s * q, 0.852, None, -.020), (0.146 * s * q, 0.812, None, -.016), (0.124 * s * q, 0.768, None, .008), (0.122 * s * q, 0.725, None, .056), (0.150 * s * q, 0.684, None, .070), (0.150 * s * q, 0.645 - .03 * more, None, .070)], 0.0290, 0.0185, **S)
    M.front([(0.084 * s, 0.905, None, -.022), (0.096 * s, 0.860, None, -.022), (0.098 * s, 0.815, None, -.018), (0.082 * s, 0.772, None, -.008)], 0.0300, 0.0160, chain=ch, strip=1, steps=9, sides=5, root=0.7, belly=0.4, point=2.5, fall=(0.88, 0.74))
    M.front([(0.060 * s, 0.950, .004), (0.0715 * s, 0.925, .004), (0.0765 * s, 0.895, .004), (0.0755 * s, 0.868, .003), (0.0685 * s, 0.843, .001)], 0.0105, 0.006, steps=9, sides=5, root=0.8, belly=0.3, point=1.6)
on = circlet(H, BAND, w=0.0125, h=0.0080, over=M, dip=0.012, limit=lambda a: band_r(a) + np.interp(abs(a), [60, 100, 135, 180], [0.013, 0.016, 0.032, 0.050]))
M.done()
p, n = on(0)
F.gem("brow_gem", "head", "Amethyst", H.place(p + n * 0.009 + v3(0, 0.002, 0)), n, v3(0, 1, 0), 0.0132, 0.0212, 0.009, "Silver", 0.0040, ao=0.4)
drops(H, on, 45, r=0.0085, link=0.017)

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
