"""Trial Reaver: green orc with a red band of paint over the nose, white fur on one shoulder, spikes on the other, red gambeson, dark axe.

head() holds face, hair and headgear and nothing else, body() everything from the neck down; neither needs the other."""
from hair_paint import columns, ribbons
from parts_orc import *
from parts_tufts import fur_cuff, tufts

SKELETON = orc_table(shoulder=(0.205, 0.800, -0.010), elbow=(0.272, 0.652, -0.028), hand=(0.310, 0.480, 0.010), neck=(0, 0.872, 0.002), waist=0.590, hip=(0.098, 0.500, 0.0), knee=(0.126, 0.300, 0.008), tip=(0.370, 0.140), base=(0.110, 0.135),
                     chains={"tabard0": ("hips", 4, [(0, 0.555, 0.180), (0, 0.410, 0.188), (0, 0.262, 0.188)]), "tabard1": ("hips", 4, [(0, 0.555, -0.146), (0, 0.410, -0.166), (0, 0.262, -0.172)])})
F = Orc("trial_reaver", SKELETON, {
    "Skin": painted("trial_reaver_face.png", 0.58, 0.05, faces=4), "Hair": painted("trial_reaver_hair.png", 0.66, 0.06), "Fur": painted("trial_reaver_fur.png", 0.88, 0.03),
    "Steel": metal("#aca2a4", 0.36, 0.72), "Gold": GOLD, "Red": matte("#a82420", 0.74), "Cloth": matte("#b41c1a", 0.78),
    "Leather": matte("#7f4328", 0.60), "Dark": matte("#332b2c", 0.66), "Trousers": matte("#3a2a26", 0.80), "Ivory": matte("#efdcb4", 0.42), "Wood": matte("#4c3028", 0.62),
})
SKIN = "#a3a82a"
PAINT = "#b8402c"


def head(F):
    def war_paint(o):
        for s in (1, -1):
            o.line(PAINT, both([(0.0, 0.9265), (0.018, 0.9235), (0.040, 0.9110), (0.066, 0.8935)], s), [0.0100, 0.0096, 0.0052, 0.0006], 0.92, 0.0004)
            o.line(PAINT, both([(0.0085, 0.9660), (0.0170, 0.9725), (0.0290, 0.9800)], s), [0.0008, 0.0024, 0.0006], 0.90, 0.0003)
            for y in (0.9130, 0.9060):  # lines beside the eyes
                o.line(deep(SKIN, 0.75), both([(0.068, y), (0.078, y + 0.0035)], s), [0.0003, 0.0014, 0.0003], 0.6, 0.0003)


    H = F.orc_head({"jaw": 0.089, "jaw_out": 0.131, "jaw_h": 0.050, "face": 0.091, "temple": 0.093, "crown": 1.034, "lip_w": 0.071, "lip": 1.20, "lip_drop": 0.026, "nose": 1.12, "brow": 1.05, "neck": (0.100, 0.088)}, up=0.062, ahead=0.040, scale=0.86)
    H.paint_orc("trial_reaver_face.png", skin=SKIN, lines=0.75, under=(war_paint,),
                eyes=dict(shape="glare", x=0.0225, y=0.9335, width=0.040, height=0.0138, r=0.0078, iris=("#4a0607", "#a01414", "#e23a30"), line="#1a1a08", lid=0.0050, look=0.42, rise=0.30),
                brows=dict(points=[(0.0110, 0.9470), (0.030, 0.9540), (0.052, 0.9620), (0.076, 0.9600)], width=[0.0110, 0.0185, 0.0165, 0.0040], color="#2e201b", frown=0.9),
                mouth=dict(kind="line", y=0.8790, width=0.070, line="#23240a", folds=False),
                faces={"effort": {"mouth": dict(y=0.8850, width=0.100, height=0.034, teeth=(8, 8))}, "hurt": {"mouth": dict(y=0.8790, width=0.100, height=0.052, teeth=(0, 0))}})
    H.build(2400, hide=lambda c: (c[:, 1] > 1.030) | (c[:, 1] < 0.850) & (c[:, 2] < -0.04))
    H.pointed_ears(length=0.092, half=0.040, way=(0.80, 0.62, -0.36), root=(0.080, 0.918, -0.018), inner=(0.72, 0.66, 0.55))
    H.tusks([(0.0560, 0.854, 0.112), (0.0640, 0.872, 0.1215), (0.0640, 0.889, 0.1225), (0.0565, 0.908, 0.1190)], 0.0142)
    for y, x in ((0.932, -0.121), (0.903, -0.106)):
        H.hoop((x, y, -0.036), 0.0120, 0.0046, axis=(0.45, 0, 1), mat="Gold")

    R1, R2, R3 = ("#1d1210", "#3a2822", "#59403a", "#30211c"), ("#1a100e", "#332320", "#4d3732", "#2a1c18"), ("#221613", "#422e28", "#664b43", "#37261f")
    columns(F.picture("trial_reaver_hair.png"), [R1, R2, R3, R1, R2, R3, R2, R1])
    H.hair_cap(radii=(0.096, 0.092, 0.108), center=(0, 0.950, -0.010), cut=(0.994, 0.090, 0.95, 0.30), tint=0.7, ears=False, tris=360)
    L = Locks(seed=7)
    CR = (12.0, 74.0)  # the whorl: everything runs away from it


    def on_skull(az, el, h):
        a, e = D(az), D(el)
        return v3(0, 0.950, -0.006) + v3((0.093 + h) * math.sin(a) * math.cos(e), (0.086 + h) * math.sin(e), (0.104 + h) * math.cos(a) * math.cos(e))


    def end_of(az):  # height of the hair line, degrees above the equator of the skull
        w = abs((az + 180) % 360 - 180)
        return float(np.interp(w, [0, 45, 62, 80, 100, 130, 180], [31, 25, 8, 0, -12, -36, -44]))


    for start, share, count, h0, h1, w, flick in ((58, 0.0, 13, 0.002, 0.014, 0.0330, 0.014), (72, 0.34, 11, 0.008, 0.026, 0.0330, 0.022), (84, 0.66, 8, 0.012, 0.036, 0.0310, 0.026)):
        for i in range(count):
            az = 360 * (i + 0.5) / count + L.rng.uniform(-8, 8) + 13 * share * 3
            low = end_of(az) + share * (start - end_of(az)) + L.rng.uniform(-5, 5)
            turn, q = L.rng.uniform(4, 20), L.rng.uniform(0.8, 1.25)
            L.add([on_skull(az * 0.98 + 4, start, h0), on_skull(az, start - (start - low) * 0.35, h0 + 0.018), on_skull(az + turn * 0.4, start - (start - low) * 0.75, h1 + 0.004), on_skull(az + turn, low - 7, h1 + flick * q)], w * L.rng.uniform(0.9, 1.12), 0.0190, center=(0, 0.95, -0.006), steps=7, root=0.60, belly=0.42, point=1.35)
    for az, el, ln in ((25, 74, 0.062), (-40, 68, 0.056), (80, 66, 0.054), (145, 70, 0.060), (-100, 66, 0.056), (205, 62, 0.054), (-150, 74, 0.060), (-10, 58, 0.050)):  # tips that stand up
        a = on_skull(az, el + 10, 0.006)
        d = unit(on_skull(az, el - 40, 0.0) - a)
        L.add([a, a + d * ln * 0.45 + UP * 0.040, a + d * ln * 1.00 + UP * 0.072], 0.0300, 0.0190, center=(0, 0.95, -0.006), steps=7, root=0.65, belly=0.35, point=1.3)
    H.locks(L, hide=False)
    return H


def body(F):
    # ---------------------------------------------------------------- trunk
    F.trunk([(0.500, 0.150, 0.150, 0.120), (0.580, 0.156, 0.160, 0.126), (0.680, 0.166, 0.168, 0.132), (0.750, 0.176, 0.166, 0.137), (0.812, 0.172, 0.144, 0.130), (0.868, 0.132, 0.112, 0.108), (0.905, 0.094, 0.090, 0.086)], power=2.25)
    F.waist(0.500, 0.600, "Dark")
    pec = lambda y, a: 0.010 * np.exp(-((np.abs(np.angle(np.exp(1j * a))) - 0.55) / 0.42) ** 2 - ((y - 0.755) / 0.045) ** 2)
    F.bare_trunk(0.560, 0.902, "Red", bulge=pec, rows=12, count=32)
    F.sash("panel", [(0, 0.585), (0, 0.680), (0, 0.780), (0, 0.875)], "Dark", w=0.042, h=0.0040, n=10, off=0.0015)
    F.sash("panel", [(180, 0.585), (180, 0.680), (180, 0.780), (180, 0.875)], "Dark", w=0.038, h=0.0040, n=10, off=0.0015)
    for m, q in ((0, 1), (180, 1)):
        F.sash("panel", [(m - 72, 0.770), (m - 36, 0.766), (m, 0.764), (m + 36, 0.766), (m + 72, 0.770)], "Dark", w=0.024, h=0.0045, n=15, off=0.0015)
        for s in (1, -1):
            F.sash("panel", [(m + 52 * s, 0.768), (m + 50 * s, 0.815), (m + 46 * s, 0.865)], "Dark", w=0.026, h=0.0045, n=7, off=0.0015)
    # Collar under the neck.
    a = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    c = np.stack([np.sin(a) * 0.106, 0.884 + 0.018 * (1 - np.cos(a)) / 2, np.cos(a) * 0.106 + 0.004], -1)
    F.add("neckline", "torso", "Dark", *sweep(c, round_profile(7) * 0.0145, unit(c * [1, 0, 1]), closed=True, crease=80))
    for x, y in ((-0.118, 0.812), (-0.122, 0.712), (0.088, 0.704), (0.138, 0.712), (0.078, 0.638), (0.132, 0.642), (-0.060, 0.812)):
        p, n = F.on_front(np.array([(x, y)]), 0.001)
        F.pyramid("stud", "torso", "Steel", p[0], n[0], 0.0175, 0.0205, 0.0140)
    for g, y in ((136, 0.712), (-140, 0.712), (152, 0.640), (-160, 0.800), (-139, 0.805), (128, 0.640)):
        p, n = F.skin_at(np.array([y]), np.array([D(g)]), 0.001)
        F.pyramid("stud", "torso", "Steel", p[0], n[0], 0.0175, 0.0205, 0.0140)
    # Baldric from the left shoulder to the right hip.
    F.sash("baldric", [(66, 0.868), (48, 0.832), (24, 0.782), (-4, 0.726), (-32, 0.668), (-62, 0.606)], "Leather", w=0.046, h=0.0080, n=22, off=0.0060)
    F.sash("baldric", [(112, 0.862), (140, 0.800), (172, 0.730), (204, 0.664), (240, 0.606)], "Leather", w=0.046, h=0.0080, n=18, off=0.0060)
    for g, y in ((52, 0.842), (33, 0.801), (-48, 0.634), (180, 0.712), (222, 0.634)):
        p, n = F.skin_at(np.array([y]), np.array([D(g)]), 0.0135)
        F.add("baldric_stud", "torso", "Steel", *dome(p[0], n[0], 0.0100, 0.0070, 10, 2))
    # Six-sided plate with a steel point where the straps meet.
    z0 = F.on_front(np.array([(0.0, 0.736)]), 0.0)[0][0][2] + 0.016
    z0 += 0.007
    on = lambda q, off=0.0: (np.column_stack([q, np.full(len(q), z0 + off)]), np.broadcast_to(v3(0, 0, 1), (len(q), 3)))
    F.slab("hexagon", "torso", "Dark", [(0.052 * math.sin(D(60 * i)), 0.736 + 0.054 * math.cos(D(60 * i))) for i in range(6)], on, thick=0.018, size=0.09, back="Dark", border=("Dark", 0.0100, 0.0040))
    F.pyramid("hexagon_point", "torso", "Steel", (0, 0.736, z0), (0, 0, 1), 0.0200, 0.0240, 0.0150)
    F.belt(0.567, "Dark", w=0.060, off=0.008, buckle=None)
    z1 = F.T.on(np.array([0.567]), np.array([0.0]), 0.036)[0][0][2]
    F.pyramid("buckle", "torso", "Steel", (0, 0.565, z1 - 0.006), (0, 0, 1), 0.0480, 0.0500, 0.0130)
    F.pyramid("buckle_gem", "torso", "Cloth", (0, 0.565, z1 + 0.0015), (0, 0, 1), 0.0360, 0.0380, 0.0165)

    # Necklace of fangs on brown beads.
    B = [(-0.112, 0.872, 0.044), (-0.064, 0.853, 0.050), (0.0, 0.843, 0.070), (0.058, 0.851, 0.050), (0.100, 0.868, 0.044)]
    cord = spline(np.array([(-0.126, 0.888)] + [b[:2] for b in B] + [(0.120, 0.884)]), np.linspace(0, 1, 26))
    p, n = F.on_front(cord, 0.016)
    F.add("necklace", "torso", "Leather", *sweep(p, round_profile(7) * 0.0085, n, scale=1 + 0.16 * np.cos(np.arange(26) * np.pi), crease=80))
    for x, y, ln in B:
        c, n = (q[0] for q in F.on_front(np.array([(x, y)]), 0.020))
        d = unit(v3(x * 1.8, -1, 0))
        lower = F.on_front(np.array([(x + d[0] * ln, y - ln)]), 0.016)[0][0]
        F.tooth("necklace_fang", "torso", [c + UP * 0.004, c * 0.6 + lower * 0.4 + n * 0.010, lower], 0.0165 if x else 0.0195, ao=0.6)
        F.add("fang_ring", "torso", "Leather", *dome(c - n * 0.002, n, 0.0115, 0.0100, 9, 3))

    # ---------------------------------------------------------------- fur over the right shoulder and round the neck
    T1, T2, T3 = ("#7a5a3a", "#bf9a6c", "#e6c89c", "#d3b283"), ("#705235", "#b38e62", "#dbbb8e", "#c8a677"), ("#815f3f", "#c9a476", "#eed2a8", "#dabb8d")
    ribbons(F.picture("trial_reaver_fur.png"), [T1, T2, T3, T1, T2, T3, T2, T1], dark=0.40, shine=0.55, at_=(0.45, 0.72))
    KEYS = [(34, (0.066, 0.912, 0.086), (0.100, 0.850, 0.124)), (70, (0.092, 0.935, 0.042), (0.150, 0.888, 0.044)), (110, (0.090, 0.955, -0.030), (0.164, 0.866, -0.078)), (145, (0.062, 0.965, -0.068), (0.130, 0.806, -0.148)),
            (180, (0.0, 0.968, -0.080), (0.0, 0.758, -0.172)), (215, (-0.062, 0.965, -0.068), (-0.165, 0.782, -0.158)), (250, (-0.092, 0.955, -0.028), (-0.262, 0.790, -0.085)), (285, (-0.098, 0.940, 0.032), (-0.282, 0.788, 0.020)),
            (314, (-0.088, 0.918, 0.080), (-0.208, 0.784, 0.112)), (332, (-0.074, 0.900, 0.100), (-0.128, 0.806, 0.142))]
    tufts(F, "shawl", KEYS, ((0.56, 0.52, 17), (0.32, 0.54, 16), (0.06, 0.54, 14), (-0.16, 0.46, 11)), w=0.0470, thick=0.34, point=1.8, jitter=0.18, lean=10, longest=(180, 1.10, 30), base=0.66, steps=6, bulge=0.046, lift=0.012, hook=0.10, seed=12)

    # ---------------------------------------------------------------- spiked plates on the left shoulder
    LEAN = (0.46, 0.88, 0.02)
    F.shoulder_plate("low_pad", 1, [(0.100, 0.052), (0.126, 0.022), (0.141, -0.008), (0.148, -0.034)], (-92, 92), center=(0.0, 0.010, 0.0), lean=LEAN, mat="Dark", thick=0.010, nu=17, nv=4, back=True, trim=("Steel", "lbr", 0.0150, 0.0055))
    G = F.shoulder_plate("pad", 1, [(0.004, 0.103), (0.076, 0.096), (0.118, 0.062), (0.134, 0.020)], (-104, 104), center=(-0.004, 0.016, 0.0), lean=LEAN, mat="Dark", closed=True, thick=0.011, nu=19, nv=7, back=True, trim=("Steel", "b", 0.0150, 0.0060))
    ax, out, fwd = F.shoulder_frame(1, LEAN)
    c0 = F.j("uarm_l") + v3(-0.004, 0.016, 0)
    NG = surface_normals(G, c0)
    for g, v, r, ln in ((56, 0.44, 0.0250, 0.092), (-4, 0.34, 0.0290, 0.118), (-58, 0.46, 0.0250, 0.092)):
        u = (g + 104) / 208
        n = unit(at(NG, u, v))
        F.spike("pad_spike", "pauldron", at(G, u, v), unit(n + UP * 0.45), r, ln, side="l", sides=16, base=("Steel", 1.18))
    for g, v, r in ((-72, 0.80, 0.0115), (72, 0.80, 0.0115)):
        p, n = at(G, (g + 104) / 208, v), unit(at(NG, (g + 104) / 208, v))
        F.add("pad_rivet", "pauldron", "Steel", *dome(p, n, r, 0.0085, 10, 3), side="l")
    p, n = at(G, 0.5, 0.80), unit(at(NG, 0.5, 0.80))
    F.pyramid("pad_point", "pauldron", "Steel", p, n, 0.0190, 0.0220, 0.0140, side="l")
    for g in (-56, 0, 56):
        d = out * math.cos(D(g)) + fwd * math.sin(D(g))
        F.add("pad_rivet", "pauldron", "Steel", *dome(F.j("uarm_l") + UP * 0.010 + d * 0.1420 - ax * 0.008, d, 0.0110, 0.0080, 10, 2), side="l")

    # ---------------------------------------------------------------- arms
    for s in (1, -1):
        sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
        F.bare_arm(s, r=(0.074, 0.064, 0.064, 0.050), tris=520, to=0.95, top=(0.43, "Red", None))
        F.limb_wrap(s, sh, el, 0.10 if s > 0 else 0.13, 0.40, (0.082, 0.083) if s < 0 else (0.080, 0.081), "Red", "uarm", folds=1, h=0.004, name="sleeve")
        F.limb_wrap(s, sh, el, 0.34 if s < 0 else 0.38, 0.56, (0.083, 0.082), "Cloth", "uarm", folds=1, h=0.008, name="sleeve_cuff")
        F.vambrace(s, r=(0.076, 0.072, 0.067, 0.066), start=0.10, end=0.72, crest=0.0, notch=0.0, trims=(("Steel", 0.0165, 0.0075), ("Steel", 0.0165, 0.0080)), mat="Dark")
        _, _, fa, o, side = F.forearm_frame(s)
        L_ = np.linalg.norm(wr - el)
        for i, g in enumerate(range(-150, 180, 60)):
            d = o * math.cos(D(g)) + side * math.sin(D(g))
            F.add("bracer_stud", "farm", "Steel", *dome(el + fa * L_ * 0.41 + d * 0.0710, d, 0.0145, 0.0110, 10, 3), side=TAG[s])
        F.fist(s, "Skin", 1.52, grip=0.0225, tris=1080, uv=0.004, tint=(0.70, 0.72, 0.60), **({} if s < 0 else {"second": True}))

    # ---------------------------------------------------------------- hips and legs
    F.trousers("Trousers", hip_r=(0.146, 0.070, 0.126), r=(0.080, 0.082, 0.080, 0.066), tris=900, folds=0.0050)
    for s in (1, -1):
        t = TAG[s]
        G = F.tasset("flap", s, 0.548, lambda u: 0.452 + 0.012 * (2 * u - 1) ** 6 - 0.006 * np.sin(np.pi * u), 27, 152, r=(0.150, 0.148), flare=0.16, off=0.020, mat="Dark", trim=("Leather", "lbr", 0.0120, 0.0045), nu=14, nv=4)
        for u, v in ((0.14, 0.36), (0.16, 0.74), (0.42, 0.42), (0.64, 0.42), (0.88, 0.36), (0.86, 0.74)):
            p, n = at(G, u, v), at(surface_normals(G, (0, 0.48, 0)), u, v)
            F.pyramid("flap_stud", "tasset", "Steel", p, n, 0.0115, 0.0135, 0.0100, side=t)
        hp, kn = F.j("thigh_" + t), F.j("shin_" + t)
        for tilt in (0.072, -0.072):  # straps that cross on the thigh
            F.limb_wrap(s, hp, kn, 0.42, 0.56, (0.096, 0.094) if tilt > 0 else (0.0945, 0.0925), "Leather", "leg", folds=1, h=0.004, tilt=tilt, phase=0.0, name="thigh_strap")
        F.stomper(s, mat="Leather", toe="Steel", sole="Dark", strap=False, rivets=(30, 52, 128, 150), tint=(0.86, 0.86))
        F.leg_ring("boot_shaft", s, "Leather", ((0.078, 0.200), (0.088, 0.170), (0.089, 0.140), (0.092, 0.112)), col=0.86)
        an = F.j("foot_" + t)
        c = an + (kn - an) * (0.205 - an[1]) / (kn[1] - an[1])
        fur_cuff(F, "boot_fur", c, 0.244, 0.172, 0.074, 0.099, rows=((0.36, 0.70, 11), (0.02, 0.76, 10), (-0.20, 0.60, 9)), w=0.0340, bulge=0.018, thick=0.17, lift=0.005, jitter=0.12, base=0.84, point=2.2, hook=0.0, region="shin", side=t, steps=5, seed=5 + s)
    F.tabard(0.548, 0.258, half=(0.072, 0.074), z=((0.25, 0.41, 0.56), (0.176, 0.178, 0.176)), point=0.0, mat="Cloth", trim=None, nv=8)
    F.tabard(0.548, 0.258, half=(0.076, 0.078), z=((0.25, 0.41, 0.56), (0.154, 0.153, 0.146)), point=0.0, mat="Cloth", trim=None, nv=8, chain="tabard1", front=-1)

    # ---------------------------------------------------------------- axe
    F.lathe("haft", "Wood", [(0.0225, -0.332), (0.0225, -0.20), (0.0225, 0.0), (0.0225, 0.190)], 12)
    F.lathe("collar_low", "Steel", [(0.0226, -0.232), (0.0262, -0.230), (0.0262, -0.196), (0.0226, -0.194)], 14)
    F.lathe("collar_top", "Steel", [(0.0225, 0.046), (0.0305, 0.047), (0.0320, 0.053), (0.0290, 0.060), (0.0290, 0.076), (0.0320, 0.083), (0.0305, 0.089), (0.0225, 0.090)], 14)
    F.lathe("collar_ring", "Leather", [(0.0225, 0.128), (0.0370, 0.129), (0.0390, 0.135), (0.0390, 0.172), (0.0370, 0.178), (0.0225, 0.180)], 16)
    F.lathe("butt", "Steel", [(0.0004, -0.478), (0.0075, -0.442), (0.0225, -0.366), (0.0300, -0.362), (0.0310, -0.356), (0.0310, -0.316), (0.0300, -0.310), (0.0225, -0.308)], 14)
    W = F.bones["weapon"][1]
    for d in range(4):
        n = W @ v3(math.cos(D(90 * d)), 0, math.sin(D(90 * d)))
        F.pyramid("butt_stud", "weapon", "Steel", F.wp((0, -0.336, 0)) + n * 0.0300, n, 0.0110, 0.0135, 0.0075, up=W[:, 1])
    k = lambda px, py: ((485 - py) * 0.00090, (px - 1325) * 0.00090)
    EDGE = [k(*q) for q in ((1433, 16), (1482, 80), (1513, 165), (1510, 245), (1480, 322), (1440, 388))]
    BACK = [k(*q) for q in ((1434, 24), (1456, 85), (1478, 165), (1473, 240), (1458, 310), (1439, 380))]
    SPINE = [k(*q) for q in ((1430, 32), (1412, 62), (1386, 80), (1345, 82), (1292, 74), (1286, 180), (1286, 284), (1362, 284), (1366, 258), (1392, 252), (1418, 272), (1436, 310), (1437, 374))]
    body = np.concatenate([spline(np.array(BACK), np.linspace(0, 1, 13)), np.array(SPINE)[::-1]])
    F.flat_blade("axe", "Dark", body, 0.0150)
    F.crescent(EDGE, BACK, [(a, b - 0.006) for a, b in BACK], thick=(0.0145, 0.0160, 0.0095, 0.0003), mats=("Steel", "Steel"), rows=17, name="axe_bevel")
    F.block("axe_body", "Dark", 0.180, 0.372, -0.046, 0.040, 0.0270, 0.007)
    F.block("axe_poll", "Steel", 0.176, 0.404, -0.100, -0.042, 0.0330, 0.016, chamfer=0.30)
    RIDGE = [k(*q) for q in ((1366, 262), (1376, 222), (1400, 196), (1432, 184), (1466, 192))]
    F.neck_bevel("axe_ridge", "Dark", spline(np.array(RIDGE), np.linspace(0, 1, 9)), 0.0150, w=0.0100, h=0.0045)
    for s in (1, -1):
        for y in (0.318, 0.245):
            F.pyramid("axe_stud", "weapon", "Steel", F.wp((0.0268 * s, y, 0.0)), W[:, 0] * s, 0.0185, 0.0205, 0.0125, up=W[:, 1])


if __name__ == "__main__":
    head(F)
    body(F)
    F.save()
