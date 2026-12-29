"""Brug, chieftain of the orcs: topknot in a studded band, spiked shoulder plates, necklace of fangs, skull belt, double axe."""
from hair_paint import columns
from parts_orc import *

SKELETON = orc_table(shoulder=(0.212, 0.765, -0.010), elbow=(0.276, 0.606, -0.028), hand=(0.314, 0.432, 0.012), neck=(0, 0.835, 0.004), waist=0.550, tip=(0.300, 0.150), base=(0.080, 0.130),
                     chains={"tabard0": ("hips", 4, [(0, 0.485, 0.186), (0, 0.360, 0.196), (0, 0.235, 0.196)]), "tabard1": ("hips", 4, [(0, 0.485, -0.150), (0, 0.360, -0.170), (0, 0.245, -0.176)])})
F = Orc("brug_chieftain", SKELETON, {
    "Skin": painted("brug_chieftain_face.png", 0.58, 0.05, faces=4), "Hair": painted("brug_chieftain_hair.png", 0.62, 0.05), "Fur": painted("brug_chieftain_fur.png", 0.85, 0.05),
    "Steel": metal("#a0948f", 0.40, 0.66), "Plate": metal("#554c4e", 0.55, 0.42), "Shirt": matte("#2c2426", 0.80), "Strap": matte("#6a3a24", 0.62), "Red": matte("#c0231b", 0.60),
    "Ivory": matte("#efdcb4", 0.42), "Wood": matte("#7a4022", 0.64),
})
SKIN = "#a69828"

# ---------------------------------------------------------------- head
H = F.orc_head({"jaw": 0.094, "jaw_out": 0.134, "jaw_h": 0.049, "face": 0.084, "temple": 0.091, "crown": 1.060, "lip_w": 0.070, "lip": 1.25, "lip_drop": 0.032, "nose": 1.12, "brow": 1.1, "round_ear": 1.50, "neck": (0.090, 0.080)}, up=0.051, ahead=0.035)
RED = "#c8281c"


def war_paint(o):
    o.paint(RED, [(-0.034, 0.997), (-0.013, 0.999), (-0.034, 0.968), (-0.057, 0.967)], 0.95, 0.0005)
    o.paint(RED, curve([(-0.034, 0.924), (-0.050, 0.929), (-0.063, 0.925), (-0.0685, 0.905), (-0.0710, 0.868), (-0.062, 0.890), (-0.052, 0.907), (-0.042, 0.915), (-0.034, 0.924)]), 0.95, 0.0005)


def peak(o):  # black hair runs to a point under the band
    o.paint("#2b2527", [(-0.044, 1.030), (0.044, 1.030), (0.018, 1.0075), (0.0, 0.998), (-0.018, 1.0075)], 1, 0.0006)
    for y, w in ((0.9880, 0.030), (0.9800, 0.036)):
        o.line(deep(SKIN, 0.6), [(-w, y - 0.003), (-w * 0.4, y + 0.002), (0, y - 0.0015), (w * 0.4, y + 0.002), (w, y - 0.003)], [0.0002, 0.0014, 0.0010, 0.0014, 0.0002], 0.6, 0.0004)


H.paint_orc("brug_chieftain_face.png", skin=SKIN, lines=1.0, under=[war_paint, peak],
            eyes=dict(shape="glare", x=0.0225, y=0.9335, width=0.040, height=0.0128, r=0.0074, iris=("#6a2204", "#d8740c", "#ffcb40"), line="#1d1a08", lid=0.0050, look=0.42, rise=0.45),
            brows=dict(points=[(0.0120, 0.9470), (0.030, 0.9545), (0.053, 0.9655), (0.079, 0.9610)], width=[0.0095, 0.0145, 0.0135, 0.0020], color="#251d1e", frown=0.9),
            mouth=dict(kind="line", y=0.8790, width=0.066, line="#1f1d08", folds=False),
            faces={"effort": {"mouth": dict(y=0.8850, width=0.092, height=0.031)}, "hurt": {"mouth": dict(y=0.8800, width=0.088, height=0.050)}})
H.build(2350, hide=lambda c: (c[:, 1] > 1.030) | (c[:, 1] < 0.780) & (c[:, 2] < -0.03))


def shaved(p):
    z, y = p[..., 2], p[..., 1]
    low = np.interp(z, [-0.075, -0.050, -0.030, 0.020], [0.884, 0.925, 0.952, 0.948])
    return np.minimum(np.minimum(np.minimum(0.022 + 0.60 * (y - 0.975) - z, y - low), 1.030 - y), 0.0935 - np.abs(p[..., 0]))


H.shaved(shaved, tris=380)
H.tusks([(0.0560, 0.848, 0.106), (0.0620, 0.868, 0.1195), (0.0625, 0.886, 0.1235), (0.0540, 0.912, 0.1210)], 0.0132)
H.tusk([(0.0040, 0.857, 0.1270), (0.0045, 0.844, 0.1400), (0.0030, 0.824, 0.1370)], 0.0100, sides=7, steps=7, name="fang")
for s in (1, -1):
    H.hoop((0.1060 * s, 0.8665, -0.018), 0.0175, 0.0052, axis=(0.40 * s, 0, 1))
H.hoop((0, 0.9030, 0.1240), 0.0115, 0.0034, axis=(0, 0, 1), name="nose_ring", swell=0.5)
H.band(1.0130, 0.011, 0.040, 0.0120, "Shirt", tilt=0.014, name="band", count=32)
for az in range(0, 360, 36):
    p, n = H.ring(np.array([1.0130 + 0.014 * math.cos(D(az))]), np.array([D(az)]), 0.0215)
    H.add("band_stud", "Steel", *dome(p[0], unit(n[0] * [1, 0.2, 1]), 0.0082, 0.0066, 8, 2))

B1, B2 = ("#171113", "#342c2f", "#6a5f64", "#2a2326"), ("#120d0f", "#2b2427", "#584e53", "#231d20")
SHORT = ("#8f7f73", "#a08f82", "#ab9a8c", "#94857a")
columns(F.picture("brug_chieftain_hair.png"), [B1, B2, B1, B2, B1, B2, B1, SHORT], contrast=0.22, lines=6)
T1, T2, T3 = ("#7f5d40", "#bd9068", "#dfba90", "#cfa67c"), ("#72523a", "#b28660", "#d4ae86", "#c39a72"), ("#86654a", "#c79c74", "#e6c49c", "#d8b188")
columns(F.picture("brug_chieftain_fur.png"), [T1, T2, T3, T1, T2, T3, T2, T1], contrast=0.20, lines=7)
# The topknot opens like a fan above the band; its ends curl to the back and to the left.
L = Locks(strips=8, seed=4)
for z, y0, count, wide, up, back in ((-0.062, 1.022, 3, 0.036, 0.034, 0.072), (-0.040, 1.026, 4, 0.052, 0.080, 0.076), (-0.010, 1.028, 4, 0.062, 0.118, 0.066), (0.018, 1.030, 4, 0.062, 0.136, 0.054), (0.042, 1.030, 4, 0.054, 0.122, 0.040), (0.060, 1.028, 3, 0.036, 0.088, 0.022)):
    for i in range(count):
        u = 2 * (i + 0.5) / count - 1
        q = L.rng.uniform(0.90, 1.12)
        r = v3(u * wide * 0.80, y0, z)
        lean = u * 0.085
        L.add([r, r + v3(lean * 0.62 - 0.010, up * 0.48 * q, back * 0.10), r + v3(lean * 1.05 - 0.004, up * 0.92 * q, -back * 0.45), r + v3(lean * 1.18 + 0.026, up * 1.10 * q, -back * 1.45 * q)], 0.0300, 0.0230, center=(0, 0.99, -0.01), steps=8, root=0.62, belly=0.44, point=1.55, strip=range(7))
H.locks(L, hide=False)

# ---------------------------------------------------------------- trunk
F.trunk([(0.440, 0.152, 0.158, 0.122), (0.520, 0.166, 0.174, 0.134), (0.600, 0.176, 0.182, 0.142), (0.680, 0.188, 0.180, 0.146), (0.750, 0.186, 0.158, 0.140), (0.810, 0.150, 0.122, 0.118), (0.860, 0.100, 0.092, 0.092)], power=2.25)


def chest(y, a):
    w = np.abs(np.angle(np.exp(1j * a)))
    return 0.011 * np.exp(-((w - 0.50) / 0.40) ** 2 - ((y - 0.715) / 0.045) ** 2) - 0.0025 * np.cos((y - 0.56) * 2 * np.pi / 0.030) * np.exp(-((y - 0.565) / 0.035) ** 2) - 0.004 * np.exp(-((np.pi - w) / 0.12) ** 2)


F.bare_trunk(0.450, 0.855, "Shirt", bulge=chest, rows=15, count=32)
for s in (1, -1):
    F.sash("cross", [(76 * s, 0.532), (48 * s, 0.590), (18 * s, 0.655), (-10 * s, 0.712), (-36 * s, 0.770), (-56 * s, 0.832)], "Strap", w=0.044, n=14, off=0.002 + 0.005 * (s > 0))
    F.sash("cross", [(104 * s, 0.536), (142 * s, 0.610), (180 * s, 0.675), (214 * s, 0.735), (236 * s, 0.790)], "Strap", w=0.044, n=13, off=0.002 + 0.005 * (s > 0))
    for a, y in ((58, 0.569), (124, 0.580)):
        p, n = F.skin_at(np.array([y]), np.array([D(a * s)]), 0.013)
        F.add("cross_stud", "torso", "Steel", *dome(p[0], n[0], 0.0100, 0.0075, 8, 2))
p, n = F.skin_at(np.array([0.675]), np.array([D(180)]), 0.015)
F.add("cross_stud", "torso", "Steel", *dome(p[0], n[0], 0.0135, 0.0095, 10, 3))
F.belt(0.512, "Strap", w=0.062, off=0.010, buckle=None)
for a in (-64, -38, 38, 64, 145, 215):
    p, n = F.T.on(np.array([0.512]), np.array([D(a)]), 0.019)
    F.add("belt_stud", "torso", "Steel", *dome(p[0], n[0], 0.0110, 0.0080, 9, 2))
p, _ = F.T.on(np.array([0.505]), np.array([0.0]), 0.020)
F.skull("skull", "torso", "Steel", None, p[0], (0, 0, 1), h=0.146, tris=800)

# Collar of two halves with steel borders.
for s in (1, -1):
    a = np.radians(np.linspace(3, 150, 10)) * s
    k = np.linspace(0, 1, 10)
    top = 0.838 + 0.026 * smoothstep(0.0, 0.40, k)
    G = [np.stack([np.sin(a) * rx, y, np.cos(a) * rz + z], -1) for rx, rz, z, y in ((0.103, 0.104, 0.022, top), (0.112, 0.112, 0.018, top * 0.5 + 0.397), (0.124, 0.124, 0.014, 0 * top + 0.788))]
    F.plate("collar", "torso", np.array(G), "Shirt", (0, 0.80, 0), 0.008, ("Steel", "tl", 0.0125, 0.0050), back=True)

# Necklace: red beads and five fangs.
B = [(-0.090, 0.770, 0.060), (-0.050, 0.749, 0.078), (0.0, 0.738, 0.108), (0.050, 0.749, 0.078), (0.090, 0.770, 0.060)]
cord = spline(np.array([(-0.118, 0.800)] + [b[:2] for b in B] + [(0.118, 0.800)]), np.linspace(0, 1, 22))
p, n = F.on_front(cord, 0.012)
F.add("necklace", "torso", "Strap", *sweep(p, round_profile(5) * 0.0042, n, crease=80))
for x, y, ln in B:
    p, n = F.on_front(np.array([(x, y)]), 0.0165)
    c, n = p[0], n[0]
    q = 1 if x == 0 else 0.84
    F.add("bead", "torso", "Red", *dome(c - n * 0.004, n, 0.0128 * q, 0.0150 * q, 10, 4))
    d = unit(v3(x * 1.4, -1, 0))
    lower = F.on_front(np.array([(x + d[0] * ln, y - ln)]), 0.013)[0][0]
    F.tooth("necklace_fang", "torso", [c - UP * 0.004, c * 0.6 + lower * 0.4 + n * 0.006, lower], 0.0175 * q, ao=0.6)

# ---------------------------------------------------------------- fur collar
KEYS = [(30, (0.060, 0.822, 0.130), (0.098, 0.764, 0.180)), (52, (0.086, 0.850, 0.088), (0.158, 0.834, 0.118)), (88, (0.106, 0.866, 0.005), (0.190, 0.874, -0.002)),
        (135, (0.080, 0.915, -0.064), (0.170, 0.842, -0.126)), (180, (0.0, 0.920, -0.078), (0.0, 0.766, -0.170))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
F.shawl("collar_fur", KEYS, [(0.42, 1.10, 18, 0.0275), (0.18, 0.90, 18, 0.0275), (-0.04, 0.66, 16, 0.0265), (-0.22, 0.40, 14, 0.0225)], bulge=0.034, lean=14, seed=6, curl=0.5)

# ---------------------------------------------------------------- shoulders
WAVE = ([-125, -98, -64, -34, 0, 34, 64, 98, 125], [0.012, -0.004, -0.016, 0.012, -0.012, 0.012, -0.016, -0.004, 0.012])
for s in (1, -1):
    G = F.shoulder_plate("pad", s, [(0.004, 0.100), (0.074, 0.091), (0.122, 0.042), (0.142, -0.022)], (-112, 112), center=(0.010, 0.010, 0.0), lean=(0.40, 0.92, 0.02), dip=lambda q: np.interp(q, *WAVE), mat="Plate", closed=True, thick=0.012, nu=23, nv=6, back=True, trim=("Steel", "blr", 0.0270, 0.0075))
    ax, out, fwd = F.shoulder_frame(s, (0.40, 0.92, 0.02))
    c0 = F.j("uarm_" + TAG[s]) + v3(0.010 * s, 0.010, 0)
    F.spike("pad_spike", "pauldron", c0 + ax * 0.094 - out * 0.010, unit(UP + ax * 0.30), 0.0420, 0.118, sides=12, base=("Plate", 1.32), side=TAG[s])
    d = unit(out * 0.80 + ax * 0.60)
    F.spike("pad_spike", "pauldron", c0 + d * 0.112, unit(d + UP * 0.30), 0.0290, 0.078, side=TAG[s])
    for a, v in ((-72, 0.62), (-24, 0.62), (24, 0.62), (72, 0.62)):
        p = at(G, (a + 112) / 224, v)
        F.add("pad_rivet", "pauldron", "Steel", *dome(p + unit(p - c0) * 0.001, unit(p - c0), 0.0130, 0.0095, 10, 2), side=TAG[s])

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
    f = F.bare_arm(s, r=(0.076, 0.064, 0.062, 0.048), mat="Shirt", tris=340, to=0.5, wrinkles=0.0018)
    on = F.on_limb(f, sh, el)
    for a in (-84, -37, 11, 58):
        F.mark("stripe", "sleeve", "Red", [(a, 0.40), (a + 27, 0.40), (a + 27, 0.82), (a, 0.82)], on, size=0.026, lift=0.0036, side=TAG[s])
    G = F.vambrace(s, r=(0.086, 0.080, 0.073, 0.068), start=-0.02, end=0.80, crest=0.0, notch=0.0, trims=(("Steel", 0.0250, 0.0100), ("Steel", 0.0220, 0.0100)), mat="Plate")
    _, _, fa, o, side = F.forearm_frame(s)
    L_ = np.linalg.norm(wr - el)
    for g in range(-150, 180, 60):
        d = o * math.cos(D(g)) + side * math.sin(D(g))
        F.add("bracer_stud", "farm", "Steel", *dome(el + fa * L_ * 0.30 + d * 0.0815, d, 0.0145, 0.0115, 9, 2), side=TAG[s])
        d = o * math.cos(D(g + 24)) + side * math.sin(D(g + 24))
        F.add("bracer_stud", "farm", "Steel", *dome(el + fa * L_ * 0.55 + d * 0.0735, d, 0.0095, 0.0075, 8, 2), side=TAG[s])
    F.big_fist(s, 1.20, grip=0.0235, tris=1000)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.152, 0.070, 0.132), r=(0.080, 0.080, 0.080, 0.068), tris=900, folds=0.0045)
for s in (1, -1):
    for name, y0, low, a0, a1, off, y in (("flap_low", 0.470, 0.345, 36, 146, 0.026, 0.385), ("flap_top", 0.488, 0.412, 33, 150, 0.040, None)):
        G = F.tasset(name, s, y0, lambda u, low=low: low - 0.010 * np.cos(np.pi * u) ** 2, a0, a1, r=(0.158, 0.156), flare=0.26, off=off, mat="Plate", trim=("Steel", "lbr", 0.0165, 0.0055), nu=13, nv=4)
        for u in (0.16, 0.5, 0.84) if y else ():
            v = (y0 - y) / (y0 - low)
            F.add(name + "_stud", "tasset", "Steel", *dome(at(G, u, v), at(surface_normals(G, (0, 0.45, 0)), u, v), 0.0100, 0.0075, 8, 3), side=TAG[s])
    F.leg_ring("greave", s, "Plate", ((0.080, 0.175), (0.086, 0.168), (0.086, 0.110)))
    F.leg_ring("greave_low", s, "Steel", ((0.080, 0.206), (0.097, 0.206), (0.102, 0.200), (0.104, 0.166), (0.099, 0.158), (0.084, 0.160)), col=0.62)
    G = F.leg_ring("greave_top", s, "Steel", ((0.078, 0.262), (0.098, 0.268), (0.105, 0.260), (0.108, 0.216), (0.103, 0.206), (0.084, 0.208)), col=0.72, notch=-0.018, low=(0.262, 0.216), width=0.8)
    for row, y in ((2, 0.238), (0, 0.184)):
        for a in (-42, 38) if row else (-60, 58):
            an, kn = F.j("foot_" + TAG[s]), F.j("shin_" + TAG[s])
            c = an + (kn - an) * (y - an[1]) / (kn[1] - an[1])
            d = rot((0, 1, 0), 9.0 * s) @ v3(math.sin(D(a)), 0, math.cos(D(a)))
            F.add("greave_stud", "shin", "Steel", *dome(v3(c[0], y, c[2]) + d * (0.107 if row else 0.103), d, 0.0110, 0.0085, 8, 3), side=TAG[s])
    F.stomper(s, mat="Plate", toe="Steel", sole="Plate", instep=("Steel", 0.034, 0.0080, "Steel"), strap=False, tint=(0.72, 0.72))

# Leather strips from the belt: five in front, three behind.
for chain_, face_, strips in (("tabard0", 1, ((-0.084, 0.312, 0.031), (0.084, 0.312, 0.031), (-0.043, 0.272, 0.033), (0.043, 0.272, 0.033), (0.0, 0.236, 0.038))), ("tabard1", -1, ((-0.060, 0.292, 0.042), (0.060, 0.292, 0.042), (0.0, 0.250, 0.047)))):
    for i, (x, low, w) in enumerate(strips):
        v = np.linspace(0, 1, 6)
        y = 0.492 + (low + 0.020 - 0.492) * v
        front = np.interp(y, [0.24, 0.36, 0.49], [0.200, 0.200, 0.188] if face_ > 0 else [0.182, 0.176, 0.152]) - 1.5 * x * x + 0.0050 * (abs(x) in (0.0, 0.084))
        G = np.array([[(x + u * w / 2 + 0.06 * x * k, b - (0.020 * (1 - abs(u)) if k == 1 else 0), z * face_) for u in (-1, 0, 1)] for k, b, z in zip(v, y, front)])
        F.cloth("strip", "dyn:" + chain_, "Strap", G, 0.012, 50, (0, 0.37, 0), col=1.0 if abs(x) in (0.0, 0.084, 0.060) else 0.72)
        F.add("strip_stud", "dyn:" + chain_, "Steel", *dome(v3(x * 1.05, low + 0.040, (np.interp(low + 0.04, y[::-1], front[::-1]) + 0.004) * face_), (0, 0, face_), 0.0120, 0.0085, 9, 2))

# ---------------------------------------------------------------- double axe
F.lathe("haft", "Wood", [(0.0235, -0.410), (0.0235, -0.2), (0.0235, 0.0), (0.0235, 0.145)], 12)
F.lathe("butt", "Plate", [(0.0004, -0.482), (0.0200, -0.479), (0.0310, -0.466), (0.0345, -0.452), (0.0360, -0.446), (0.0360, -0.424), (0.0310, -0.418), (0.0330, -0.412), (0.0330, -0.404), (0.0230, -0.402)], 14)
W = F.bones["weapon"][1]
for d in range(6):
    n = W @ v3(math.cos(D(60 * d)), 0, math.sin(D(60 * d)))
    F.add("butt_stud", "weapon", "Steel", *dome(F.wp((0, -0.435, 0)) + n * 0.0350, n, 0.0095, 0.0070, 8, 2))
F.block("axe_socket", "Plate", 0.140, 0.292, -0.036, 0.036, 0.0335, 0.006, chamfer=0.10)
F.block("axe_socket_low", "Plate", 0.134, 0.160, -0.040, 0.040, 0.0370, 0.005, chamfer=0.25)
F.block("axe_socket_top", "Plate", 0.272, 0.296, -0.040, 0.040, 0.0370, 0.005, chamfer=0.25)
F.lathe("axe_spike", "Steel", [(0.0310, 0.294), (0.0310, 0.302), (0.0255, 0.306), (0.0225, 0.308), (0.0125, 0.340), (0.0004, 0.382)], 12)
for s in (1, -1):
    for y in (0.258, 0.216, 0.174):
        F.add("axe_rivet", "weapon", "Steel", *dome(F.wp((0.0330 * s, y, 0)), W[:, 0] * s, 0.0125, 0.0095, 10, 2))
EDGE = [(0.3370, 0.0865), (0.3000, 0.1350), (0.2560, 0.1680), (0.2050, 0.1800), (0.1540, 0.1720), (0.1050, 0.1420), (0.0620, 0.0880)]
BACK = [(0.3360, 0.0860), (0.2960, 0.1140), (0.2540, 0.1380), (0.2050, 0.1470), (0.1560, 0.1420), (0.1090, 0.1210), (0.0630, 0.0880)]
NECK = [(0.3350, 0.0855), (0.3080, 0.0890), (0.2790, 0.0800), (0.2590, 0.0560), (0.2520, 0.0300), (0.2200, 0.0300), (0.1880, 0.0300), (0.1770, 0.0580), (0.1480, 0.0850), (0.1120, 0.0940), (0.0640, 0.0875)]
for d in (1, -1):
    F.crescent(EDGE, BACK, NECK, thick=(0.0130, 0.0120, 0.0080, 0.0003), mats=("Plate", "Steel"), rows=21, side=d)
    F.neck_bevel("axe_inner", "Steel", spline(np.array(NECK), np.linspace(0.04, 0.96, 15)) + [0, 0.004], 0.0124, side=d)
F.save()
