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


from head_brug_chieftain import head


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
