"""Trial Reaver: green orc with a red band of paint over the nose, white fur on one shoulder, spikes on the other, red gambeson, dark axe.

head() holds face, hair and headgear and nothing else, body() everything from the neck down; neither needs the other."""
from hair_paint import ribbons
from parts_orc import *
from parts_tufts import fur_cuff, tufts
from parts_body_trial_reaver import fit_head, shoulder, panels, thigh_bands, mount, tread, fit_breeches, rivet, elbow_clearance, hip_shell, wrist, grip_hand, boot_back
from head_trial_reaver import head

SKELETON = orc_table(shoulder=(.218, .803, -.042), elbow=(.301, .620, -.051), hand=(.312, .430, .020),
                     neck=(0, .867, .014), waist=.590, hip=(.101, .507, -.006),
                     knee=(.128, .287, .007), ankle=(.153, .115, -.012), tip=(0.370, 0.140), base=(0.110, 0.135),
                     chains={"tabard0": ("hips", 4, [(0, 0.555, 0.161), (0, 0.410, 0.166), (0, 0.262, 0.165)]), "tabard1": ("hips", 4, [(0, 0.555, -0.153), (0, 0.410, -0.137), (0, 0.262, -0.133)])})
F = Orc("trial_reaver", SKELETON, {
    "Skin": painted("trial_reaver_face.png", 0.58, 0.05, faces=4), "Hair": painted("trial_reaver_hair.png", 0.66, 0.06), "Fur": painted("trial_reaver_fur.png", 0.88, 0.03),
    "Steel": metal("#aca2a4", 0.36, 0.72), "Gold": GOLD, "Red": matte("#a82420", 0.74), "Cloth": matte("#b41c1a", 0.78),
    "Leather": matte("#7f4328", 0.60), "Dark": matte("#332b2c", 0.66), "Trousers": matte("#3a2a26", 0.80), "Ivory": matte("#efdcb4", 0.42), "Wood": matte("#4c3028", 0.62),
})
SKIN = "#a3a82a"


def body(F):
    # ---------------------------------------------------------------- trunk
    F.trunk([(.494,.159,.144,.139), (.555,.156,.148,.132), (.606,.150,.149,.126),
             (.640,.155,.157,.130), (.704,.179,.171,.151), (.760,.195,.177,.165),
             (.806,.195,.169,.163), (.852,.171,.149,.138), (.885,.101,.105,.092),
             (.908,.087,.098,.084)], power=2.26)
    F.waist(0.500, 0.600, "Dark")
    pec = lambda y, a: 0.007 * np.exp(-((np.abs(np.angle(np.exp(1j * a))) - 0.55) / 0.42) ** 2 - ((y - 0.755) / 0.045) ** 2)
    F.bare_trunk(0.560, 0.859, "Red", bulge=pec, rows=15, count=30)
    F.sash("panel", [(0, 0.585), (0, 0.680), (0, 0.780), (0, 0.849)], "Dark", w=0.042, h=0.0040, n=10, off=0.0015)
    F.sash("panel", [(180, 0.585), (180, 0.680), (180, 0.780), (180, 0.875)], "Dark", w=0.038, h=0.0040, n=10, off=0.0015)
    for m, q in ((0, 1), (180, 1)):
        F.sash("panel", [(m - 72, 0.770), (m - 36, 0.766), (m, 0.764), (m + 36, 0.766), (m + 72, 0.770)], "Dark", w=0.024, h=0.0045, n=15, off=0.0015)
        for s in (1, -1):
            F.sash("panel", [(m + 52 * s, 0.768), (m + 50 * s, 0.815), (m + 46 * s, 0.865)], "Dark", w=0.026, h=0.0045, n=7, off=0.0015)
    # Collar under the neck.
    a = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    c = np.stack([np.sin(a) * 0.138, 0.855 + 0.024 * np.sin(a)**2, np.cos(a) * 0.137 + 0.014], -1)
    F.add("neckline", "torso", "Dark", *sweep(c, round_profile(7) * 0.013, unit(c * [1, 0, 1]), closed=True, crease=80))
    for x, y in ((-0.118, 0.812), (-0.122, 0.712), (0.088, 0.704), (0.138, 0.712), (0.078, 0.638), (0.132, 0.642), (-0.060, 0.812)):
        p, n = F.on_front(np.array([(x, y)]), 0.001)
        rivet(F, p[0], n[0])
    for g, y in ((136, 0.712), (-140, 0.712), (152, 0.640), (-160, 0.800), (-139, 0.805), (128, 0.640)):
        p, n = F.skin_at(np.array([y]), np.array([D(g)]), 0.001)
        rivet(F, p[0], n[0])
    # Baldric from the left shoulder to the right hip.
    F.sash("baldric", [(66, 0.868), (48, 0.832), (24, 0.782), (-4, 0.726), (-32, 0.668), (-62, 0.606)], "Leather", w=0.054, h=0.0080, n=22, off=0.0060)
    F.sash("baldric", [(112, 0.862), (140, 0.800), (172, 0.730), (204, 0.664), (240, 0.606)], "Leather", w=0.054, h=0.0080, n=18, off=0.0060)
    for g, y in ((52, 0.842), (33, 0.801), (-48, 0.634), (180, 0.712), (222, 0.634)):
        p, n = F.skin_at(np.array([y]), np.array([D(g)]), 0.0135)
        F.add("baldric_stud", "torso", "Steel", *dome(p[0], n[0], 0.0125, 0.0090, 10, 2))
    # Six-sided plate with a steel point where the straps meet.
    z0 = F.on_front(np.array([(0.0, 0.736)]), 0.0)[0][0][2] + 0.016
    z0 += 0.007
    on = lambda q, off=0.0: (np.column_stack([q, np.full(len(q), z0 + off)]), np.broadcast_to(v3(0, 0, 1), (len(q), 3)))
    F.slab("hexagon", "torso", "Dark", [(0.052 * math.sin(D(60 * i)), 0.736 + 0.054 * math.cos(D(60 * i))) for i in range(6)], on, thick=0.018, size=0.09, back="Dark", border=("Dark", 0.0100, 0.0040))
    F.pyramid("hexagon_point", "torso", "Steel", (0, 0.736, z0), (0, 0, 1), 0.0200, 0.0240, 0.0150)
    F.belt(0.567, "Dark", w=0.060, off=0.008, buckle=None)
    mount(F)
    z1 = F.T.on(np.array([0.567]), np.array([0.0]), 0.036)[0][0][2]
    F.pyramid("buckle", "hips", "Steel", (0, 0.565, z1 - 0.006), (0, 0, 1), 0.0480, 0.0500, 0.0130)
    F.pyramid("buckle_gem", "hips", "Cloth", (0, 0.565, z1 + 0.0015), (0, 0, 1), 0.0360, 0.0380, 0.0165)

    # Necklace of fangs on brown beads.
    B = [(-.095,.849,.047), (-0.064, 0.830, 0.050), (0.0, 0.820, 0.060), (0.058, 0.830, 0.050), (.095,.849,.047)]
    cord = spline(np.array([(-0.126, 0.888)] + [b[:2] for b in B] + [(0.120, 0.884)]), np.linspace(0, 1, 26))
    p, n = F.on_front(cord, 0.024)
    F.add("necklace", "torso", "Leather", *sweep(p, round_profile(7) * 0.0085, n, scale=1 + 0.16 * np.cos(np.arange(26) * np.pi), crease=80))
    for x, y, ln in B:
        c, n = (q[0] for q in F.on_front(np.array([(x, y)]), 0.027))
        d = unit(v3(x * 5.1, -1, 0))
        lower = F.on_front(np.array([(x + d[0] * ln, y - ln)]), 0.023)[0][0]
        F.tooth("necklace_fang", "torso", [c + UP * 0.004, c * 0.6 + lower * 0.4 + n * 0.010, lower], 0.0165 if x else 0.0195, steps=6, sides=7, ao=0.6)
        F.add("fang_ring", "torso", "Leather", *dome(c - n * 0.002, n, 0.0115, 0.0100, 9, 3))

    # ---------------------------------------------------------------- fur over the right shoulder and round the neck
    T1, T2, T3 = ("#7a5a3a", "#bf9a6c", "#e6c89c", "#d3b283"), ("#705235", "#b38e62", "#dbbb8e", "#c8a677"), ("#815f3f", "#c9a476", "#eed2a8", "#dabb8d")
    ribbons(F.picture("trial_reaver_fur.png"), [T1, T2, T3, T1, T2, T3, T2, T1], dark=.24, shine=.71, at_=(0.45, 0.72))
    KEYS = [(34, (.094,.891,.065), (.132,.832,.102)), (70, (0.092, 0.935, 0.042), (0.150, 0.888, 0.044)), (110, (0.090, 0.955, -0.030), (0.164, 0.866, -0.078)), (145, (0.062, 0.965, -0.068), (0.130, 0.806, -0.148)),
            (180, (0.0, 0.968, -0.080), (0.0, 0.797, -0.193)), (215, (-0.062, 0.965, -0.068), (-0.165, 0.812, -0.166)), (250, (-0.092, 0.955, -0.028), (-0.286, 0.810, -0.101)), (285, (-0.098, 0.940, 0.032), (-0.288, 0.821, 0.020)),
            (314, (-.114,.910,.057), (-0.196, 0.798, 0.132)), (332, (-.097,.889,.067), (-.151,.805,.119))]
    tufts(F, "shawl", KEYS, ((.33,.74,15), (.045,.68,13), (-.085,.50,10)), w=.055, thick=.35, point=1.45, jitter=0.18, lean=10, longest=(180, 1.10, 30), base=0.75, steps=6, bulge=0.029, lift=0.016, hook=0.10, seed=12)

    # ---------------------------------------------------------------- spiked plates on the left shoulder
    shoulder(F)

    # ---------------------------------------------------------------- arms
    for s in (1, -1):
        sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
        F.bare_arm(s, r=(.081,.073,.079,.052), muscle=.026, tris=956, to=.62, top=(0.32, "Red", None))
        F.limb_wrap(s, sh, el, 0.05, 0.36, (.087,.086), "Red", "uarm", folds=1, h=0.004, name="sleeve")
        F.limb_wrap(s, sh, el, .31,.475, (.086,.082), "Cloth", "uarm", folds=1, h=0.008, name="sleeve_cuff")
        F.vambrace(s, r=(.092,.089,.082,.072), start=.20, end=.60, crest=0.0, notch=0.0, trims=(("Steel", 0.0165, 0.0075), ("Steel", 0.0165, 0.0080)), mat="Dark")
        _, _, fa, o, side = F.forearm_frame(s)
        L_ = np.linalg.norm(wr - el)
        for i, g in enumerate(range(-150, 180, 60)):
            d = o * math.cos(D(g)) + side * math.sin(D(g))
            F.add("bracer_stud", "farm", "Steel", *dome(el + fa * L_ * .42 + d * .085, d, .016, .012, 7, 2), side=TAG[s])
        elbow_clearance(F, s)
        grip_hand(F, s)
    wrist(F)
    # ---------------------------------------------------------------- hips and legs
    F.trousers("Trousers", hip_r=(0.146, 0.070, 0.126), r=(.086,.087,.087,.069), tris=1360, folds=.003, puff=.002, to=.415)
    for s in (1, -1):
        t = TAG[s]
        G = hip_shell(F, s)
        for u in (.10,.345,.655,.90):
            for v in (.34,.69):
                p, n = at(G, u, v), at(surface_normals(G, (0, 0.48, 0)), u, v)
                F.add("flap_stud", "hips", "Steel", *dome(p-unit(n)*.002, unit(n), .013, .011, 6, 2), side=t)
        thigh_bands(F, s)
        kn = F.j("shin_" + t)
        F.stomper(s, turn=0, shift=.002, top=.135, instep=("Leather",.013,.004,"Leather"), mat="Leather", toe="Steel", sole="Dark", strap=False, rivets=(30, 52, 128, 150), tint=(0.86, 0.86))
        F.M.parts[:] = [part for part in F.M.parts if part["name"] != "sole" or part["extra"].get("side") != t]
        tread(F,s)
        boot_back(F,s)
        an = F.j("foot_" + t)
        c = an + (kn - an) * (0.205 - an[1]) / (kn[1] - an[1])
        fur_cuff(F, "boot_fur", c, 0.231, 0.156, 0.080, 0.095, rows=((.17,.83,11), (-.12,.88,10)), w=.047, bulge=0.015, thick=0.42, lift=0.005, jitter=0.12, base=0.84, point=.85, hook=0.0, region="shin", side=t, steps=5, seed=5 + s)
    fit_breeches(F)
    panels(F)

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
    fit_head(F)
    body(F)
    F.save()
