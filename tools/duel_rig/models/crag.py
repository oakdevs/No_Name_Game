"""Crag: huge berserker with a black topknot and beard, scars and a red stripe over the left eye, studded leather, fur mantle, red cape and sash, double-bladed axe."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts_orc import Orc
from parts import *
from parts_beard import Beard, Traced
from parts_man import man
from parts_props import *
from parts_tufts import fur_cuff, tufts

SKELETON = {
    "hip": (0.094, 0.570, 0.000), "knee": (0.118, 0.330, 0.008), "ankle": (0.152, 0.130, -0.010),
    "shoulder": (0.186, 0.842, -0.014), "neck": (0, 1.012, -0.022), "waist": 0.640,
    "elbow": (0.258, 0.700, -0.030), "hand": (0.306, 0.530, 0.014),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.330, 0.140), "base": (0.090, 0.130)},
    "cape": [(0.150, 0.850, -0.110), (0.200, 0.560, -0.150), (0.285, 0.190, -0.140)],
    "chains": {"tabard0": ("hips", 4, [(0.020, 0.615, 0.150), (0.020, 0.48, 0.172), (0.020, 0.310, 0.180)])},
}
F = Orc("crag", SKELETON, {
    "Skin": painted("crag_face.png", 0.62, faces=4), "Hair": painted("crag_hair.png", 0.50, 0.06), "Fur": painted("crag_fur.png", 0.85, 0.05),
    "Leather": matte("#3f2822", 0.62), "Edge": matte("#6b4130", 0.60), "Red": matte("#a8161f", 0.78), "Cloak": matte("#9c121c", 0.82), "Trousers": matte("#2b201f", 0.84),
    "Boot": matte("#4e2f23", 0.62), "Sole": matte("#2c2526", 0.70), "Steel": metal("#a9a6b2", 0.32, 0.75), "Toe": metal("#6f6d77", 0.46, 0.55), "Blade": metal("#d9d7e2", 0.20), "Dark": metal("#3a383d", 0.46, 0.35), "Wood": matte("#7a4326", 0.62),
    "Ivory": matte("#e8d8b4", 0.45), "Band": matte("#b8702c", 0.60), "Cord": matte("#2a1f1e", 0.7),
})
# ---------------------------------------------------------------- head
from head_crag import build_head
build_head(F, F.head(scale=0.83))

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.134, 0.124, 0.112), (0.640, 0.132, 0.124, 0.112), (0.710, 0.138, 0.130, 0.116), (0.780, 0.150, 0.136, 0.120), (0.845, 0.146, 0.114, 0.116), (0.895, 0.108, 0.088, 0.096), (0.935, 0.078, 0.070, 0.074)])
F.cuirass(0.600, 0.930, "Leather", rows=10, count=32)


def front(x, y, off=0.0):
    t = np.radians(np.linspace(-89, 89, 179))
    P, n = F.T.on(np.array([y]), np.array([np.interp(x, F.T.at(np.full(179, y), t)[:, 0], t)]), off)
    return P[0], n[0]


def line(name, points, w, h, off, mat="Edge", count=9):
    q = even(np.array([(b, c, 0) for b, c in points], float), np.linspace(0, 1, count))
    P, n = (np.array(z) for z in zip(*[front(x, y, off) for x, y, _ in q]))
    F.add(name, "torso", mat, *sweep(P, bar(w, h, 0.3), n, crease=42))


F.trunk_band("seam", lambda a: 0.700 + 0.00020 * np.abs(a), -95, 95, "Edge", 0.0085, 0.0045, 0.0015, 21)
F.trunk_band("seam", lambda a: 0.764 - 0.00012 * np.abs(a), -95, 95, "Edge", 0.0085, 0.0045, 0.0015, 21)
for s in (1, -1):
    line("seam", [(0.030 * s, 0.768), (0.033 * s, 0.735), (0.036 * s, 0.702)], 0.0080, 0.0045, 0.0015, count=5)
    line("seam", [(0.126 * s, 0.802), (0.090 * s, 0.784), (0.034 * s, 0.764)], 0.0080, 0.0045, 0.0015, count=7)
    line("seam", [(0.024 * s, 0.700), (0.024 * s, 0.680)], 0.0080, 0.0045, 0.0015, count=3)
    for x, y in ((0.080, 0.808), (0.080, 0.735)):
        c, n = front(x * s, y, 0.001)
        F.pyramid("stud", "torso", "Steel", c, n, 0.0150, 0.0180, 0.0120)
# Red shirt: a crossed V over the leather.
F.trunk_plate("shirt", lambda a: 0.786 + 0.0021 * np.abs(a - 12), 0.915, -58, 58, mat="Red", off=0.0050, nu=17, nv=5, region="chest", thick=0.005)
F.trunk_plate("shirt", lambda a: 0.752 + 0.0030 * np.abs(a + 14), lambda a: 0.840 + 0.0016 * np.clip(a + 14, 0, 80), -46, 56, mat="Red", off=0.0100, nu=15, nv=4, region="chest", thick=0.006)
# Necklace with three teeth.
F.trunk_band("cord", lambda a: 0.858 + 0.00050 * np.abs(a), -62, 62, "Cord", 0.0130, 0.0120, 0.0160, 21, region="chest", round_=True)
for a, ln, r in ((0, 0.068, 0.0125), (20, 0.046, 0.0100), (-20, 0.046, 0.0100)):
    c, n = (z[0] for z in F.T.on(np.array([0.858 + 0.0005 * abs(a)]), np.radians([float(a)]), 0.022))
    F.tooth("tooth", "chest", [c + v3(0, 0.004, 0), c + v3(0, -ln * 0.5, 0.006), c + v3(0, -ln, 0.001)], r)
    ring(F, "tooth_ring", "chest", "Cord", c + v3(0, -0.002, 0), v3(0, 1, 0), r * 1.08, 0.0032, 5, 12)
stand_collar(F, 0.895, 1.000, (0.106, 0.098), (0.090, 0.084), -0.020, open_=2.5, open_top=6, mat="Leather", trim=("Edge", 0.0140, 0.0060), notch=0.014, thick=0.009)
for deg in (26, -26, 70, -70):
    q = D(deg)
    n = unit(v3(math.sin(q), 0.12, math.cos(q)))
    F.pyramid("collar_stud", "chest", "Steel", v3(0.1010 * math.sin(q), 0.944, 0.0935 * math.cos(q) - 0.020) + n * 0.002, n, 0.0125, 0.0150, 0.0100)

# ---------------------------------------------------------------- sash
for i, (y, tilt, off) in enumerate(((0.676, 0.006, 0.004), (0.652, -0.005, 0.008), (0.627, 0.004, 0.005))):
    F.trunk_band("sash", lambda a, y=y, t=tilt: y + t * np.sin(np.radians(a)), -180, 180, "Red", 0.0370, 0.0150, off, 30, closed=True, round_=True)
KN = v3(0.058, 0.652, 0.142)
F.add("sash_knot", "torso", "Red", *field_mesh(lambda p: join(ball(p, KN, (0.030, 0.034, 0.020)), ball(p, KN + v3(0.004, 0.024, -0.004), (0.026, 0.020, 0.018)), 0.004) - 0.0018 * np.sin((p[..., 0] - KN[0]) * 380 + (p[..., 1] - KN[1]) * 120), KN - 0.050, KN + 0.050, 0.0055, 260))


def end(name, x0, x1, w0, w1, y0, y1, z, jag, mat="Red", region="dyn:tabard0", nv=8, thick=0.006, bow=0.006):
    """Torn end of the sash: from x0 at the belt to x1 at the hem. z: (heights, distance in front); jag: drop of the hem across it."""
    v, u = np.linspace(0, 1, nv), np.linspace(-1, 1, len(jag))
    G = np.array([np.stack([x0 + (x1 - x0) * t + u * (w0 + (w1 - w0) * t), y0 + (y1 - y0) * t - np.array(jag) * smoothstep(0.6, 1, t), np.interp(y0 + (y1 - y0) * t, *z) - 0.010 * u ** 2 + bow * np.sin(u * 4 + 5 * t) * t], -1) for t in v])
    F.cloth(name, region, mat, G, thick, 60, (0, (y0 + y1) / 2, 0))


Z = ([0.28, 0.40, 0.50, 0.58, 0.66], [0.186, 0.186, 0.176, 0.160, 0.142])
end("sash_end", 0.024, -0.016, 0.026, 0.034, 0.640, 0.372, Z, (0.000, 0.012, 0.030, 0.010, -0.010))
end("sash_end", 0.050, 0.044, 0.026, 0.038, 0.640, 0.318, (Z[0], [q + 0.010 for q in Z[1]]), (0.034, 0.010, 0.016, -0.010, -0.016))
end("sash_flap", 0.066, 0.084, 0.018, 0.022, 0.650, 0.560, ([0.52, 0.66], [0.178, 0.152]), (0.030, 0.018, 0.000), region="torso", nv=5)

# ---------------------------------------------------------------- hips: three tiers of leather
for s in (1, -1):
    for i, (y0, y1, r, off, a0) in enumerate(((0.580, 0.382, (0.138, 0.128), 0.010, 17), (0.600, 0.470, (0.136, 0.126), 0.020, 19), (0.622, 0.556, (0.134, 0.124), 0.026, 22))):
        T_ = F.tasset("flap", s, y0, lambda u, y1=y1: y1 + 0.016 * u, a0, 138, r=r, off=off, flare=0.38, nu=11, nv=4, mat="Leather", trim=("Edge", "lbr", 0.0150, 0.0060))
        nn = surface_normals(T_, (0, (y0 + y1) / 2, 0))
        for j in ((2, 5, 8) if i < 2 else ()):
            c, n = at(T_, j / 10, 0.72), nn[2, j]
            F.pyramid("flap_stud", "tasset", "Steel", c + n * 0.003, n, 0.0150, 0.0190, 0.0125, side=TAG[s])
        if i == 2:
            c, n = at(T_, 0.16, 0.55), nn[2, 2]
            F.add("flap_rivet", "tasset", "Steel", *dome(c + n * 0.002, n, 0.0060, 0.0045, 8, 2), side=TAG[s])

# ---------------------------------------------------------------- cape and fur
F.cape(mat="Cloak", width=(0.150, 0.205, 0.292), wrap=(64, 86, 100), depth=(0.055, 0.105, 0.165), z=(-0.085, -0.086, -0.092), hem=0.186, top=0.870, folds=6, fold=0.042, wave=-0.018, nu=29, nv=8)
T1, T2 = ("#5e442e", "#9a7655", "#d0ab84", "#b58f69"), ("#533b27", "#8a6849", "#c09b74", "#a6815d")
ribbons(F.picture("crag_fur.png"), [T1, T2, T1, ("#664b34", "#a4805e", "#dab792", "#c09b75"), T2, T1, T2, T1], dark=0.40, shine=0.65, at_=(0.45, 0.72))
KEYS = [(17, (0.070, 0.962, 0.074), (0.088, 0.842, 0.134)), (42, (0.094, 0.982, 0.050), (0.158, 0.806, 0.150)), (68, (0.102, 0.996, 0.010), (0.250, 0.812, 0.094)), (95, (0.104, 1.000, -0.034), (0.286, 0.832, -0.014)),
        (135, (0.078, 1.002, -0.086), (0.212, 0.800, -0.146)), (180, (0.0, 1.000, -0.108), (0.0, 0.770, -0.186))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
tufts(F, "fur", KEYS, ((0.56, 0.52, 27), (0.32, 0.54, 25), (0.08, 0.52, 22), (-0.12, 0.42, 17)), w=0.0310, thick=0.34, lean=20, longest=(180, 1.45, 24), base=0.78, steps=6, bulge=0.036, lift=0.018)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fw = unit(el - sh), v3(0, 0, 1)
    L, ot = np.linalg.norm(el - sh), unit(v3(s, 0, 0) - unit(el - sh) * (v3(s, 0, 0) @ unit(el - sh)))

    def arm(p, sh=sh, el=el, wr=wr, ua=ua, L=L, ot=ot):
        """Deltoid over biceps and triceps, each with a soft furrow between."""
        d = bone(p, sh + ua * 0.02, el + (wr - el) * 0.26, 0.058, 0.056)
        d = join(d, ball(p, sh + ua * L * 0.66 + fw * 0.026 + ot * 0.004, (0.046, 0.058, 0.046)), 0.010)
        d = join(d, ball(p, sh + ua * L * 0.60 - fw * 0.026 + ot * 0.012, (0.046, 0.066, 0.046)), 0.010)
        return join(d, ball(p, sh + ua * 0.012 + ot * 0.010, (0.078, 0.080, 0.076)), 0.007)
    P, N = field_mesh(arm, np.minimum(sh, el) - 0.10, np.maximum(sh, el) + 0.10, 0.0055, 520)
    F.add("arm", "sleeve", "Skin", P, N, np.full(P.shape[:2] + (2,), 0.004), side=t)
    V = F.vambrace(s, r=(0.075, 0.070, 0.062, 0.058), start=0.10, end=0.82, crest=0.0, notch=0.0, mat="Leather", trims=(("Edge", 0.0170, 0.0065), ("Edge", 0.0170, 0.0065)), rows=5)
    el, wr, fa, out, side = F.forearm_frame(s)
    W_ = np.concatenate([V, V[:, :1]], 1)

    def spot(deg, k):
        p = at(W_, (deg % 360) / 360, k)
        return p, unit(p - el - fa * ((p - el) @ fa))
    pts = [spot(a, 0.52) for a in np.arange(0, 360, 18)]
    F.add("cuff_line", "farm", "Edge", *sweep(np.array([p + n * 0.001 for p, n in pts]), bar(0.0130, 0.0060, 0.3), np.array([n for _, n in pts]), closed=True, crease=45), side=t)
    for k, first, h in ((0.29, 0, 0.0190), (0.76, 36, 0.0150)):
        for i in range(5):
            p, n = spot(first + 72 * i, k)
            F.pyramid("cuff_stud", "farm", "Steel", p + n * 0.001, n, h * 0.85, h, 0.0130, up=fa, side=t)
    F.fist(s, "Skin", 1.26, grip=0.0165, uv=0.004, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.126, 0.064, 0.112), r=(0.070, 0.070, 0.084, 0.072), tris=620, puff=0.014, to=0.44, folds=0.0050)
for s in (1, -1):
    t = TAG[s]
    F.boot(s, (1.46, 1.16, 1.10), toe="Toe", shaft=0.070, tris=380)
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    c = an + (kn - an) * (0.205 - an[1]) / (kn[1] - an[1])
    fur_cuff(F, "boot_fur", c, 0.262, 0.166, 0.078, 0.104, rows=((0.42, 0.62, 12), (0.06, 0.62, 11), (-0.14, 0.40, 8)), w=0.0265, thick=0.30, region="shin", side=t)
    m = rot((0, 1, 0), 7.0 * s)
    for a in (-52, -18, 18, 52):
        d = v3(math.sin(D(a)) * 0.090, 0.052, 0.074 + 0.075 * math.cos(D(a))) @ m.T + an * v3(1, 0, 1)
        F.add("toe_rivet", "foot", "Steel", *dome(d, unit(v3(math.sin(D(a)), 0.35, math.cos(D(a))) @ m.T), 0.0075, 0.0055, 8, 2), side=t)

# ---------------------------------------------------------------- double-bladed axe
F.lathe("shaft", "Wood", [(0.0185, y) for y in np.linspace(-0.410, 0.330, 7)], 12)
F.lathe("butt", "Dark", [(0.0004, -0.456), (0.0255, -0.455), (0.0275, -0.448), (0.0235, -0.412), (0.0185, -0.410)], 12)
for y in (-0.375, -0.185, 0.030):
    F.lathe("shaft_ring", "Dark", [(0.0180, y - 0.0165), (0.0232, y - 0.0150), (0.0232, y + 0.0150), (0.0180, y + 0.0165)], 14)
F.lathe("spike", "Dark", [(0.0185, 0.322), (0.0260, 0.326), (0.0230, 0.345), (0.0135, 0.375), (0.0003, 0.420)], 10, crease=25)
F.block("axe_block", "Dark", 0.136, 0.290, -0.033, 0.033, 0.0265, 0.007, chamfer=0.30)
EDGE = [(0.352, 0.100), (0.312, 0.140), (0.262, 0.163), (0.213, 0.169), (0.164, 0.163), (0.114, 0.140), (0.074, 0.100)]
INNER = [(0.3510, 0.0990), (0.303, 0.122), (0.258, 0.138), (0.213, 0.143), (0.168, 0.138), (0.123, 0.122), (0.0750, 0.0990)]
NECK = [(0.3500, 0.0980), (0.296, 0.084), (0.270, 0.031), (0.213, 0.024), (0.156, 0.031), (0.130, 0.084), (0.0760, 0.0980)]
for k in (1, -1):
    F.crescent(EDGE, INNER, NECK, thick=(0.0150, 0.0110, 0.0085, 0.0003), mats=("Dark", "Blade"), rows=19, side=k)
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
for k in (1, -1):
    for y in (0.250, 0.176):
        F.pyramid("axe_stud", "weapon", "Steel", F.wp((0.0262 * k, y, 0.0)), wx * k, 0.0150, 0.0180, 0.0110, up=wy)
F.save()
