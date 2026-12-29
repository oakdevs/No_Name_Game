"""Brug, chieftain of the orcs: topknot in a studded band, spiked shoulder plates, necklace of fangs, skull belt, double axe.

head() holds face, hair and headgear and nothing else, body() everything from the neck down; neither needs the other."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_beard import Traced
from parts_man import man
from parts_orc import *
from parts_tufts import tufts
from parts_crop import crop_column
from parts_goblin import tone_skin
from parts_head import human_ear

SKELETON = orc_table(shoulder=(0.212, 0.765, -0.010), elbow=(0.276, 0.606, -0.028), hand=(0.314, 0.432, 0.012), neck=(0, 0.835, 0.004), waist=0.550, tip=(0.300, 0.150), base=(0.080, 0.130),
                     chains={"tabard0": ("hips", 4, [(0, 0.485, 0.186), (0, 0.360, 0.196), (0, 0.235, 0.196)]), "tabard1": ("hips", 4, [(0, 0.485, -0.150), (0, 0.360, -0.170), (0, 0.245, -0.176)])})
F = Orc("brug_chieftain", SKELETON, {
    "Skin": painted("brug_chieftain_face.png", 0.58, 0.05, faces=4), "Hair": painted("brug_chieftain_hair.png", 0.62, 0.05), "Fur": painted("brug_chieftain_fur.png", 0.85, 0.05),
    "Steel": metal("#a0948f", 0.40, 0.66), "Plate": metal("#544d53", 0.50, 0.42), "Shirt": matte("#2c2426", 0.80), "Strap": matte("#6a3a24", 0.62), "Red": matte("#c0231b", 0.60),
    "Ivory": matte("#efdcb4", 0.42), "Wood": matte("#7a4022", 0.64),
})


def head(F):
    FACE = ((0.7760, 0.0230), (0.7800, 0.0370), (0.7860, 0.0470), (0.7950, 0.0560), (0.8050, 0.0615), (0.8200, 0.0645), (0.8400, 0.0645), (0.8600, 0.0635), (0.8800, 0.0630), (0.9000, 0.0615), (0.9200, 0.0580), (0.9400, 0.0530))
    k = man(FACE, chin=0.011, width=0.74, ear=0, socket=1.6, lips=0.2, soft=0.30, neck=(0.066, 0.062), nose={"y": 0.8640, "z": 0.1110, "tip": 0.0110, "bridge": 0.0080, "wing": 0.0088, "wing_x": 0.0130})
    plain = k["field"]


    def orc_mug(q):
        """The man's head with a heavy brow, an underlip that juts out, and a flat crown for the band."""
        p = mirror(q)
        t = np.maximum(0, p[..., 1] - 0.925) / 0.035
        d = plain(np.stack([p[..., 0] * (1 + 0.30 * smoothstep(0.885, 0.950, p[..., 1])), p[..., 1] + 0.034 * t ** 2, p[..., 2]], -1))
        d = join(d, chain(p, [v3(0.007, 0.8900, 0.0850), v3(0.028, 0.8990, 0.0800), v3(0.050, 0.8990, 0.0570)], [0.0065, 0.0085, 0.0060]), 0.014)
        return join(d, chain(p, [v3(0, 0.8220, 0.0895), v3(0.026, 0.8175, 0.0830), v3(0.047, 0.8085, 0.0635)], [0.0075, 0.0080, 0.0065]), 0.011)


    k["field"] = orc_mug
    H = F.head(scale=1.31, **k)
    H.origin = H.origin + v3(0, 0.040, 0.004)
    R = lambda s, *q: [(x * s, y) for x, y in q]
    TUSK = [R(s, (0.0285, 0.8260), (0.0360, 0.8560), (0.0440, 0.8560), (0.0520, 0.8330), (0.0505, 0.8170), (0.0400, 0.8220)) for s in (1, -1)]
    SIDES = [R(s, (0.0470, 0.9000), (0.0430, 0.9200), (0.0370, 0.9320), (0.0750, 0.9400), (0.0750, 0.8840), (0.0570, 0.8840)) for s in (1, -1)]
    RINGS = [[(-0.0150, 0.8620), (0.0150, 0.8620), (0.0150, 0.8420), (-0.0150, 0.8420)]] + SIDES
    MOUTH = [(-0.0540, 0.8060), (-0.0520, 0.8300), (-0.0420, 0.8560), (-0.0340, 0.8540), (-0.0250, 0.8320), (0.0, 0.8360), (0.0250, 0.8320), (0.0340, 0.8540), (0.0420, 0.8560), (0.0520, 0.8300), (0.0540, 0.8060), (0.0300, 0.7920), (-0.0300, 0.7920)]
    PEAK = [(-0.046, 0.9345), (-0.030, 0.9330), (-0.014, 0.9285), (0.0, 0.9220), (0.014, 0.9285), (0.030, 0.9330), (0.046, 0.9345), (0.046, 0.9600), (-0.046, 0.9600)]
    drawn_face(H, "brug_chieftain_face.png", "faces_orc_chieftain.png", marks=(196, 387, 563), outline=FACE, rose=0.0, gain=0.86, warm=1.00,
               hide={"normal": RINGS + TUSK, "hurt": RINGS},
               keep=[PEAK, MOUTH, [(-0.036, 0.902), (-0.012, 0.918), (-0.006, 0.912), (-0.024, 0.896)], [(-0.029, 0.874), (-0.044, 0.873), (-0.053, 0.866), (-0.061, 0.828), (-0.054, 0.838), (-0.040, 0.862), (-0.028, 0.869)]],
               own=[[(-0.036, 0.902), (-0.012, 0.918), (-0.006, 0.912), (-0.024, 0.896)], [(-0.029, 0.874), (-0.044, 0.873), (-0.053, 0.866), (-0.061, 0.828), (-0.054, 0.838), (-0.040, 0.862), (-0.028, 0.869)]])


    tone_skin(F.picture("brug_chieftain_face.png"), (0.88, 0.98, 1.0))
    H.build(2300, hide=lambda c: (c[:, 1] > 0.955) | (c[:, 1] > 0.850) & (c[:, 2] < -0.050) | (c[:, 1] < 0.765) & (c[:, 2] < -0.02))
    for s in (1, -1):  # round ears that stand off widely
        ear = lambda q: human_ear(mirror(q) + v3(-0.0120, 0.0010, 0.004), 1.02, 0.74, -68)
        P, N = field_mesh(lambda q: ear(q)[0], v3(0.074 * s, 0.866, -0.010) - 0.045, v3(0.074 * s, 0.866, -0.010) + 0.045, 0.0024, 380)
        H.add("ear", "Skin", P, N, np.full(P.shape[:2] + (2,), 0.004), 1 - ear(P)[1][..., None] * v3(0.42, 0.40, 0.45), ao=0.6)
    B1, B2 = ("#120d11", "#2f272d", "#75697a", "#3a3038"), ("#0e0a0d", "#261f25", "#5f5464", "#2c242b")
    ribbons(F.picture("brug_chieftain_hair.png"), [B1, B2, B1, B2, B1, B2, B1, B2], dark=0.55, shine=0.45, at_=(0.40, 0.70))
    crop_column(F.picture("brug_chieftain_hair.png"), 7, 8, "#a3917f", "#6a594c")


    BAND = lambda a: 0.9340 + 0.0145 * np.cos(a)


    def shorn(s):
        """Shaved side and nape: a skin over the skull with a clean border, strokes run to the back."""
        v, u = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 13), indexing="ij")
        low = np.interp(u, (0, 0.15, 0.28, 0.45, 0.62, 0.80, 1), (0.8840, 0.8720, 0.8800, 0.8600, 0.8300, 0.8150, 0.8100))
        y = 0.9400 + (low - 0.9400) * v
        a0 = np.interp(y, (0.868, 0.882, 0.900, 0.914, 0.925, 0.940), (64, 58, 49, 51, 56, 62))
        a = np.radians(a0 + (180 - a0) * u)
        y = np.minimum(y, BAND(a) - (1 - v) * 0.002)
        P, _ = H.ring(y, a * s, 0.0026)
        edge = np.stack([(7.08 + 0.84 * (0.5 - 0.5 * np.cos(np.pi * 3 * v))) / 8, 0.05 + 0.9 * (0.5 - 0.5 * np.cos(np.pi * 3 * u))], -1)
        Q = grid_tris(np.concatenate([P, edge], -1))
        n = np.cross(Q[:, 1, :3] - Q[:, 0, :3], Q[:, 2, :3] - Q[:, 0, :3])
        if (n * (Q[..., :3].mean(1) - v3(0, 0.88, -0.02))).sum() < 0:
            Q = Q[:, ::-1]
        H.add("shaved", "Hair", Q[..., :3], corner_normals(Q[..., :3], 80), Q[..., 3:], ao=0.8)


    for s in (1, -1):
        shorn(s)


    def fang(name, way, w):
        """Tusk that is widest at the lip and curves to its point."""
        q = np.linspace(0, 1, 9)
        b = np.interp(q, (0, 0.18, 0.45, 0.75, 1), (1.0, 0.98, 0.74, 0.40, 0.03)) * w
        c = spline(np.array(way, float), q)
        P, N = sweep(c, round_profile(9), np.broadcast_to(v3(0, 0.25, 1), c.shape), scale=np.stack([b, b * 0.80], 1), crease=80)
        k = 0.70 + 0.30 * smoothstep(0, 0.6, np.linalg.norm(P - c[0], axis=-1) / np.linalg.norm(c[-1] - c[0]))
        H.add(name, "Ivory", P, N, col=np.stack([k, k ** 1.25, k ** 1.6], -1), ao=0.4)


    for s in (1, -1):
        fang("tusk", [(0.0372 * s, 0.8120, 0.0690), (0.0390 * s, 0.8240, 0.0755), (0.0408 * s, 0.8390, 0.0775), (0.0405 * s, 0.8545, 0.0750)], 0.0122)
        OrcHead.hoop(H, (0.0775 * s, 0.8370, -0.010), 0.0100, 0.0030, axis=(0.45 * s, 0, 1), swell=0.45)
    fang("fang", [(0.0005, 0.8155, 0.0920), (0.0005, 0.8090, 0.0990), (0.0005, 0.8020, 0.0990), (0.0005, 0.7940, 0.0965)], 0.0082)
    OrcHead.hoop(H, (0, 0.8555, 0.1080), 0.0108, 0.0029, axis=(0, -0.35, 1), name="nose_ring", swell=0.5, count=18)

    # Band with a raised border and round studs; it arches over the brow and sinks towards the back.
    A = np.radians(np.arange(0, 360, 12))
    for dy, off, prof in ((0, 0.0030, bar(0.0215, 0.0060, 0.3, 0.8)), (0.0100, 0.0055, bar(0.0045, 0.0045, 0.3, 0.8)), (-0.0100, 0.0055, bar(0.0045, 0.0045, 0.3, 0.8))):
        p, n = H.ring(BAND(A) + 0 * dy, A, off)
        H.add("band", "Shirt" if dy == 0 else "Plate", *sweep(p + UP * dy, prof, unit(n * [1, 0.15, 1]), closed=True, crease=42), ao=0.7)
    for az in range(0, 360, 30):
        p, n = H.ring(np.array([BAND(D(az))]), np.array([D(az)]), 0.0085)
        H.add("band_stud", "Steel", *dome(p[0], unit(n[0] * [1, 0.2, 1]), 0.0064, 0.0056, 10, 2))
    P, N = field_mesh(lambda p: np.maximum(orc_mug(p) - 0.0040, 0.9400 + 0.10 * p[..., 2] - p[..., 1]), v3(-0.08, 0.90, -0.14), v3(0.08, 1.0, 0.10), 0.0055, 150)
    H.add("hair_cap", "Hair", P, N, np.full(P.shape[:2] + (2,), (0.06, 0.10)), ao=0.7)

    # Topknot: big smooth locks that open like a fan above the band; every tip hooks round to his left and to the back.
    L = Traced(H, seed=4, center=(0, 0.955, -0.020))
    Q = dict(steps=9, sides=5, root=0.72, belly=0.46, point=1.6, h=0.62, flat=0.7)
    for i, (w, way) in enumerate((
            (1.55, [(-2.6, 94.0, 4.6), (-5.0, 96.6, 6.0), (-5.4, 99.6, 6.0), (-3.4, 102.2, 5.2)]),
            (2.00, [(-1.4, 94.0, 3.4), (-3.4, 97.8, 4.0), (-2.6, 101.8, 2.6), (2.3, 104.4, 0.2)]),
            (2.00, [(0.6, 94.0, 3.6), (0.0, 97.6, 4.4), (1.8, 101.0, 3.0), (6.5, 102.3, 0.6)]),
            (1.90, [(2.0, 94.0, 3.2), (3.4, 97.0, 3.8), (6.0, 99.0, 2.4), (9.2, 98.1, 0.4)]),
            (1.65, [(3.2, 93.6, 1.8), (5.2, 95.4, 1.6), (7.2, 96.3, 0.2), (9.0, 94.7, -1.6)]),
            (1.40, [(3.6, 93.0, -.6), (5.8, 94.0, -1.8), (7.0, 94.0, -3.0), (7.4, 92.0, -4.6)]),
            (1.65, [(-3.4, 93.8, 2.6), (-6.4, 95.4, 3.2), (-7.4, 97.8, 2.6), (-6.2, 100.2, 1.2)]),
            (1.55, [(-4.0, 93.2, .4), (-7.0, 93.4, .4), (-8.3, 95.4, -.4), (-7.8, 97.6, -1.8)]),
            (1.40, [(-3.8, 92.6, -1.8), (-6.4, 91.8, -3.0), (-7.8, 92.8, -4.0), (-7.8, 94.8, -5.2)]),
            (2.00, [(-1.8, 94.0, .0), (-4.0, 97.8, -.8), (-3.6, 101.6, -2.4), (.4, 104.7, -5.8)]),
            (2.00, [(1.2, 94.0, -.4), (1.6, 98.0, -1.2), (2.8, 101.2, -4.0), (4.6, 101.9, -9.4)]),
            (1.95, [(-.6, 94.0, -2.6), (-1.8, 98.0, -4.4), (-1.2, 99.8, -8.2), (1.6, 96.8, -12.7)]),
            (1.80, [(2.0, 93.4, -3.0), (4.2, 96.2, -5.0), (5.6, 96.8, -8.0), (6.4, 93.8, -10.6)]),
            (1.80, [(-2.6, 93.4, -3.4), (-5.0, 95.8, -5.6), (-5.6, 97.2, -8.0), (-3.8, 97.6, -11.4)]),
            (1.75, [(-.8, 92.6, -5.0), (-1.4, 94.8, -7.8), (-.6, 95.0, -10.4), (1.4, 91.8, -12.0)]),
            (1.50, [(-2.6, 92.0, -5.0), (-4.6, 92.2, -7.4), (-4.8, 91.8, -9.0), (-3.0, 90.2, -10.0)]),
            (1.50, [(2.2, 92.0, -5.2), (3.6, 92.4, -7.6), (3.6, 91.4, -9.0), (2.4, 89.4, -9.6)]))):
        L.lock(way, w * 1.24, strip=i % 7, **Q)
    L.done("topknot", hide=False)
    return H


def body(F):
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
        a = np.radians(np.linspace(1.6, 150, 10)) * s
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
    T1, T2, T3 = ("#6d4c35", "#b28560", "#e2bc94", "#cda077"), ("#624430", "#a47954", "#d3ab84", "#bd9069"), ("#74523a", "#bb8f69", "#eac8a2", "#d6aa81")
    ribbons(F.picture("brug_chieftain_fur.png"), [T1, T2, T3, T1, T2, T3, T2, T1], dark=0.42, shine=0.60, at_=(0.45, 0.72))
    KEYS = [(30, (0.066, 0.838, 0.112), (0.084, 0.746, 0.158)), (52, (0.086, 0.862, 0.080), (0.146, 0.802, 0.124)), (88, (0.104, 0.900, 0.004), (0.186, 0.846, -0.002)),
            (135, (0.080, 0.940, -0.062), (0.166, 0.812, -0.134)), (180, (0.0, 0.948, -0.078), (0.0, 0.786, -0.176))]
    KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
    tufts(F, "fur", KEYS, ((0.56, 0.50, 24), (0.32, 0.52, 23), (0.08, 0.52, 20), (-0.14, 0.44, 15)), w=0.0330, thick=0.40, lean=14, longest=(180, 1.12, 26), base=0.62, steps=5, bulge=0.052, lift=0.012, hook=0.10)

    # ---------------------------------------------------------------- shoulders
    WAVE = ([-125, -98, -64, -34, 0, 34, 64, 98, 125], [0.012, -0.004, -0.016, 0.012, -0.012, 0.012, -0.016, -0.004, 0.012])
    for s in (1, -1):
        G = F.shoulder_plate("pad", s, [(0.004, 0.082), (0.078, 0.073), (0.126, 0.032), (0.146, -0.028)], (-112, 112), center=(0.006, 0.008, 0.0), lean=(0.40, 0.92, 0.02), dip=lambda q: np.interp(q, *WAVE), mat="Plate", closed=True, thick=0.012, nu=23, nv=6, back=True, trim=("Steel", "blr", 0.0270, 0.0075))
        ax, out, fwd = F.shoulder_frame(s, (0.40, 0.92, 0.02))
        c0 = F.j("uarm_" + TAG[s]) + v3(0.006 * s, 0.008, 0)
        F.spike("pad_spike", "pauldron", c0 + ax * 0.077 - out * 0.010, unit(UP + ax * 0.30), 0.0460, 0.112, sides=16, base=("Plate", 1.32), side=TAG[s])
        d = unit(out * 0.80 + ax * 0.60)
        F.spike("pad_spike", "pauldron", c0 + d * 0.106, unit(d + UP * 0.75), 0.0310, 0.084, sides=14, side=TAG[s])
        for a, v in ((-72, 0.62), (-24, 0.62), (24, 0.62), (72, 0.62)):
            p = at(G, (a + 112) / 224, v)
            F.add("pad_rivet", "pauldron", "Steel", *dome(p + unit(p - c0) * 0.001, unit(p - c0), 0.0130, 0.0095, 10, 2), side=TAG[s])

    # ---------------------------------------------------------------- arms
    for s in (1, -1):
        sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
        f = F.bare_arm(s, r=(0.076, 0.064, 0.062, 0.048), mat="Shirt", tris=340, to=0.5, wrinkles=0.0018)
        on = F.on_limb(f, sh, el)
        for a in (-84, -37, 11, 58):
            F.mark("stripe", "sleeve", "Red", [(a, 0.40), (a + 27, 0.40), (a + 27, 0.82), (a, 0.82)], on, size=0.026, lift=0.0060, side=TAG[s])
        G = F.vambrace(s, r=(0.086, 0.080, 0.073, 0.068), start=-0.02, end=0.80, crest=0.0, notch=0.0, trims=(("Steel", 0.0250, 0.0100), ("Steel", 0.0220, 0.0100)), mat="Plate")
        _, _, fa, o, side = F.forearm_frame(s)
        L_ = np.linalg.norm(wr - el)
        for g in range(-150, 180, 60):
            d = o * math.cos(D(g)) + side * math.sin(D(g))
            F.add("bracer_stud", "farm", "Steel", *dome(el + fa * L_ * 0.30 + d * 0.0815, d, 0.0145, 0.0115, 9, 2), side=TAG[s])
            d = o * math.cos(D(g + 24)) + side * math.sin(D(g + 24))
            F.add("bracer_stud", "farm", "Steel", *dome(el + fa * L_ * 0.55 + d * 0.0735, d, 0.0095, 0.0075, 8, 2), side=TAG[s])
        F.fist(s, "Skin", 1.62, grip=0.0235, tris=1080, uv=0.004, tint=(0.70, 0.72, 0.60), **({} if s < 0 else {"second": True}))

    # ---------------------------------------------------------------- hips and legs
    F.trousers("Shirt", hip_r=(0.152, 0.070, 0.132), r=(0.080, 0.080, 0.080, 0.068), tris=900, folds=0.0045)
    for s in (1, -1):
        for name, y0, low, a0, a1, off, y in (("flap_low", 0.470, 0.345, 36, 146, 0.026, 0.385), ("flap_top", 0.488, 0.412, 33, 150, 0.040, None)):
            G = F.tasset(name, s, y0, lambda u, low=low: low - 0.010 * np.cos(np.pi * u) ** 2, a0, a1, r=(0.158, 0.156), flare=0.15, off=off - 0.006, mat="Plate", trim=("Steel", "lbr", 0.0165, 0.0055), nu=13, nv=4)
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
            front = np.interp(y, [0.24, 0.36, 0.49], [0.184, 0.186, 0.184] if face_ > 0 else [0.160, 0.158, 0.150]) - 1.5 * x * x + 0.0050 * (abs(x) in (0.0, 0.084))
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


if __name__ == "__main__":
    head(F)
    body(F)
    F.save()
