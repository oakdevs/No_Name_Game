"""Armory Reaver: green orc with a spiked headband, a shoulder plate like an axe blade, fur collar and a long axe."""
from hair_paint import columns
from parts_orc import *
from parts_tufts import tufts

SKELETON = orc_table(shoulder=(0.200, 0.750, -0.012), elbow=(0.264, 0.602, -0.030), hand=(0.300, 0.436, 0.010), neck=(0, 0.810, 0.004), waist=0.545, tip=(0.385, 0.132), base=(0.100, 0.122),
                     chains={"tabard0": ("hips", 4, [(0, 0.535, 0.178), (0, 0.400, 0.186), (0, 0.225, 0.186)])})
F = Orc("armory_reaver", SKELETON, {
    "Skin": painted("armory_reaver_face.png", 0.58, 0.05, faces=4), "Hair": painted("armory_reaver_hair.png", 0.66, 0.06), "Fur": painted("armory_reaver_fur.png", 0.85, 0.05),
    "Steel": metal("#aca2a4", 0.36, 0.72), "Iron": metal("#625a5b", 0.48, 0.55), "Gold": GOLD, "Red": matte("#a03c26", 0.60), "Cloth": matte("#a51f1c", 0.75), "Cream": matte("#d9bc92", 0.76),
    "Leather": matte("#6e3c28", 0.62), "Dark": matte("#38221b", 0.74), "Ivory": matte("#efdcb4", 0.42), "Wood": matte("#6b3a24", 0.64),
})
SKIN = "#8d922d"

# ---------------------------------------------------------------- head
def head():
    """Everything above the neck. The body below does not depend on it."""
    H = F.orc_head({"jaw": 0.106, "jaw_out": 0.137, "lip_w": 0.080, "lip": 1.35, "lip_drop": 0.044, "nose": 1.18, "neck": (0.092, 0.080)}, up=0.045, ahead=0.035)
    H.paint_orc("armory_reaver_face.png", skin=SKIN, lines=1.0,
                eyes=dict(shape="glare", x=0.0225, y=0.9335, width=0.039, height=0.0118, r=0.0070, iris=("#1c0f06", "#3c2410", "#6b4520"), line="#1d1a08", lid=0.0050, look=0.42, rise=0.45),
                brows=dict(points=[(0.0120, 0.9480), (0.030, 0.9530), (0.050, 0.9590), (0.073, 0.9600)], width=[0.0075, 0.0105, 0.0085, 0.0020], color="#33220f", frown=0.9),
                mouth=dict(kind="line", y=0.8790, width=0.070, line="#1f1d08", folds=False),
                faces={"effort": {"mouth": dict(y=0.8850, width=0.104, height=0.031)}, "hurt": {"mouth": dict(y=0.8800, width=0.098, height=0.050)}})
    H.build(2700, hide=lambda c: (c[:, 1] > 0.990) | (c[:, 1] < 0.775) & (c[:, 2] < -0.04))
    H.pointed_ears(length=0.090, half=0.034, way=(0.92, 0.46, -0.36), root=(0.080, 0.910, -0.026), inner=(0.70, 0.62, 0.55))
    H.tusks([(0.060, 0.846, 0.108), (0.0695, 0.868, 0.122), (0.0700, 0.888, 0.126), (0.0590, 0.916, 0.124)], 0.0136)
    for s in (1, -1):
        H.tusk([(0.0370 * s, 0.865, 0.126), (0.0390 * s, 0.876, 0.1315), (0.0365 * s, 0.888, 0.1300)], 0.0068, sides=6, steps=6, name="tooth")
        H.hoop((0.106 * s, 0.874, -0.030), 0.0125, 0.0042, axis=(0.35 * s, 0, 1))
    H.band(0.979, 0.007, 0.050, 0.0115, "Iron", tilt=0.005, name="band", count=32)
    for az in (0, 36, -36, 72, -72):
        p, n = H.ring(np.array([0.979 + 0.005 * math.cos(D(az))]), np.array([D(az)]), 0.018)
        F.pyramid("band_stud", "head", "Steel", H.place(p[0]), unit(n[0] * [1, 0.2, 1]), 0.0150, 0.0180, 0.0110)

    R1, R2 = ("#6a1408", "#b83a20", "#d9603c", "#a52c18"), ("#5c1006", "#a8321c", "#cf5434", "#8f2412")
    columns(F.picture("armory_reaver_hair.png"), [R1, R2] * 4)
    T1, T2, T3 = ("#7a5b40", "#b8926c", "#d9b890", "#c9a47c"), ("#6e5038", "#ad8762", "#d0ad86", "#bd9770"), ("#80624a", "#c29c76", "#e0c29c", "#d2ae88")
    columns(F.picture("armory_reaver_fur.png"), [T1, T2, T3, T1, T2, T3, T2, T1], contrast=0.20, lines=7)
    # Combed back and to the left, in rows from the nape to the brow so that the front lies on top.
    H.hair_cap(radii=(0.094, 0.090, 0.104), center=(0, 0.950, -0.010), cut=(0.992, 0.090, 0.95, 0.30), tint=0.75, ears=False, tris=360)
    L = Locks(seed=11)
    for z, count, wide, up, back in ((-0.092, 4, 0.060, 0.012, 0.050), (-0.070, 5, 0.076, 0.036, 0.056), (-0.044, 5, 0.082, 0.056, 0.054), (-0.014, 6, 0.086, 0.070, 0.046), (0.018, 6, 0.084, 0.074, 0.036), (0.048, 6, 0.074, 0.072, 0.022), (0.072, 5, 0.056, 0.060, 0.010)):
        for i in range(count):
            x = wide * (2 * (i + 0.5) / count - 1) + L.rng.uniform(-0.006, 0.006)
            y = 0.950 + 0.086 * math.sqrt(max(0.02, 1 - (x / 0.098) ** 2 - (z / 0.106) ** 2))
            q = L.rng.uniform(0.80, 1.20)
            r = v3(x * 0.92, y - 0.014, z)
            side = 0.030 + x * 0.42
            L.add([r, r + v3(side * 0.02 - 0.004, up * 0.50 * q, back * 0.05), r + v3(side * 0.30, up * 0.90 * q, -back * 0.35), r + v3(side * 1.45, up * 1.16 * q, -back * 1.30 * q)], 0.0215, 0.0150, center=(x * 0.6, 0.94, z * 0.6), steps=8, root=0.72, belly=0.32, point=1.45)
    for x, y1, z1 in ((0.052, 0.905, -0.140), (0.020, 0.880, -0.150), (-0.016, 0.892, -0.146), (-0.048, 0.912, -0.136), (0.036, 0.935, -0.150), (-0.032, 0.940, -0.148), (0.0, 0.925, -0.156)):  # over the band at the back
        L.add([(x * 0.5, 1.030, -0.040), (x * 0.9, 1.022, -0.108), (x, 0.965, -0.143), (x * 1.10 + 0.004, y1, z1)], 0.0215, 0.0140, center=(0, 0.95, -0.03), steps=8, root=0.7, belly=0.35, point=1.7)
    H.locks(L, hide=False)


head()

# ---------------------------------------------------------------- trunk
F.trunk([(0.480, 0.150, 0.150, 0.118), (0.560, 0.158, 0.172, 0.126), (0.640, 0.170, 0.178, 0.134), (0.705, 0.182, 0.170, 0.138), (0.765, 0.180, 0.146, 0.132), (0.820, 0.140, 0.110, 0.112), (0.862, 0.090, 0.080, 0.085)], power=2.25)


def chest(y, a):
    w = np.abs(np.angle(np.exp(1j * a)))
    pec = 0.013 * np.exp(-((w - 0.50) / 0.40) ** 2 - ((y - 0.708) / 0.042) ** 2)
    return pec - 0.006 * np.exp(-(w / 0.10) ** 2 - ((y - 0.70) / 0.05) ** 2) - 0.004 * np.exp(-((np.pi - w) / 0.12) ** 2) + 0.006 * np.exp(-((w - 2.4) / 0.35) ** 2 - ((y - 0.72) / 0.06) ** 2)


F.waist(0.480, 0.560, "Dark")
F.bare_trunk(0.540, 0.858, bulge=chest, rows=13, count=34)
F.mark("bolt", "torso", "Cream", [(0.0108, 0.7038), (0.0378, 0.7156), (0.1023, 0.6491), (0.0675, 0.6407), (0.1023, 0.5908), (0.0260, 0.6491), (0.0584, 0.6589)], F.on_front, size=0.016, lift=0.0020)
F.mark("bolt", "torso", "Cream", [(-0.0354, 0.6633), (-0.0320, 0.6954), (-0.0236, 0.7038), (0.0034, 0.7038)], F.on_front, size=0.016, lift=0.0020)
# Red strap across the chest, buckled at the left collar bone; a dark one runs down from it to the belt.
F.sash("sling", [(-112, 0.700), (-80, 0.712), (-48, 0.724), (-16, 0.745), (12, 0.766), (36, 0.792), (58, 0.822)], "Red", w=0.066, h=0.012, n=24, off=0.004)
F.sash("sling_drop", [(-22, 0.795), (-22, 0.740), (-21, 0.680), (-20, 0.620), (-20, 0.575)], "Dark", w=0.040, h=0.0075, n=14, off=0.013)
for a, y in ((-50, 0.724), (2, 0.757)):
    p, n = F.skin_at(np.array([y]), np.array([D(a)]), 0.016)
    F.pyramid("sling_stud", "torso", "Steel", p[0], n[0], 0.0165, 0.0195, 0.0125)
p, n = F.skin_at(np.array([0.776]), np.array([D(25)]), 0.026)
F.loop("sling_buckle", "torso", "Gold", p[0], n[0], (-0.30, 1, 0), (0.034, 0.028), 0.0100, 0.0080)
# The back: two straps cross under the fur.
for s in (1, -1):
    F.sash("cross", [(118 * s, 0.795), (150 * s, 0.735), (180 * s, 0.675), (212 * s, 0.620), (242 * s, 0.575)], "Dark", w=0.040, n=16, off=0.002 + 0.004 * (s > 0))
p, n = F.skin_at(np.array([0.675]), np.array([D(180)]), 0.012)
F.add("cross_stud", "torso", "Steel", *dome(p[0], n[0], 0.0165, 0.0110, 12, 3))
F.belt(0.561, "Dark", w=0.058, off=0.006, buckle=None)
p, n = F.T.on(np.array([0.560, 0.566]), np.array([D(-24), D(4)]), 0.020)
F.loop("belt_buckle", "torso", "Gold", p[0], n[0], UP, (0.040, 0.034), 0.0125, 0.0095)
F.pyramid("belt_stud", "torso", "Steel", p[1], n[1], 0.0270, 0.0330, 0.0190)

# ---------------------------------------------------------------- fur collar
KEYS = [(9, (0.022, 0.790, 0.136), (0.046, 0.736, 0.186)), (38, (0.072, 0.812, 0.116), (0.140, 0.786, 0.150)), (66, (0.092, 0.848, 0.066), (0.190, 0.852, 0.078)), (95, (0.100, 0.880, 0.002), (0.206, 0.882, -0.010)),
        (135, (0.076, 0.905, -0.062), (0.186, 0.800, -0.138)), (180, (0.0, 0.910, -0.074), (0.0, 0.742, -0.170))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
KEYS[0], KEYS[1] = (9, (0.030, 0.800, 0.134), (0.046, 0.772, 0.156)), (38, (0.080, 0.832, 0.108), (0.142, 0.822, 0.128))  # room for the buckle on the left
tufts(F, "collar_fur", KEYS, ((0.52, 0.56, 21), (0.28, 0.54, 19), (0.04, 0.50, 16), (-0.12, 0.40, 11)), w=0.0360, bulge=0.034, thick=0.28, lift=0.014, lean=24, longest=(180, 1.16, 28), base=0.90, steps=7, point=1.2, hook=0.35, jitter=0.20, seed=6, region="chest")

# ---------------------------------------------------------------- shoulders
# Right: a red dome with a dark band, two spikes and a cream sign.
G = F.shoulder_plate("pad", -1, [(0.004, 0.130), (0.088, 0.106), (0.126, 0.052), (0.140, -0.012)], (-104, 104), center=(0.014, 0.016, 0.0), lean=(0.42, 0.90, 0.02), mat="Red", closed=True, thick=0.012, nu=21, nv=7, back=True)
ax, out, fwd = F.shoulder_frame(-1, (0.42, 0.90, 0.02))
c0 = F.j("uarm_r") + v3(-0.014, 0.016, 0)
F.plate("pad_band", "pauldron", G[-3:] + unit(G[-3:] - c0) * 0.006, "Iron", c0, 0.012, None, side="r")
for a in (-62, -22, 20, 60):
    p = at(G[-3:], (a + 104) / 208, 0.5)
    F.add("pad_rivet", "pauldron", "Steel", *dome(p + unit(p - c0) * 0.006, unit(p - c0), 0.0105, 0.0072, 10, 2), side="r")
for d, r, ln in ((out * 0.30 + ax * 0.95 + fwd * 0.10, 0.0230, 0.078), (out * 0.84 + ax * 0.62 - fwd * 0.42, 0.0240, 0.072)):
    d = unit(d)
    F.spike("pad_spike", "pauldron", c0 + d * 0.122, unit(d + v3(-0.10, 0.45, -0.15)), r, ln, side="r")


def on_pad(q, off=0.0):  # degrees round the pad, share from the top
    p = np.array([at(G, (a + 104) / 208, v) for a, v in q])
    return p + unit(p - c0) * off, unit(p - c0)


F.pyramid("pad_side", "pauldron", "Steel", *[k[0] for k in on_pad(np.array([(-10, 0.58)]), 0.002)], 0.014, 0.016, 0.012, side="r")
for mat, up, shape in (("Cream", 0.0024, [(24, 0.52), (36, 0.38), (50, 0.52), (36, 0.68)]), ("Cream", 0.0024, [(36, 0.42), (46, 0.50), (76, 0.20), (58, 0.26)]), ("Cream", 0.0024, [(26, 0.55), (32, 0.44), (14, 0.36)]), ("Red", 0.0044, [(31, 0.52), (36, 0.46), (42, 0.52), (36, 0.59)])):
    F.mark("pad_sign", "pauldron", mat, shape, on_pad, size=0.02, lift=up, side="r")

# Left: a red dome under a plate shaped like an axe blade.
F.shoulder_plate("pad", 1, [(0.004, 0.100), (0.074, 0.084), (0.098, 0.040), (0.105, -0.024)], (-112, 112), center=(0.008, 0.012, 0.0), lean=(0.42, 0.90, 0.02), mat="Red", closed=True, thick=0.012, nu=19, nv=6, back=True)
O, AL = v3(0.190, 0.0, 0.142), unit(v3(0.75, 0, -0.66))
OUT = unit(v3(0.66, 0, 0.75))


def on_blade(q, off=0.0):
    """(metres along the plate from its front edge, height)."""
    u, y = q[:, 0], q[:, 1]
    bend = 0.034 * (1 - ((u - 0.17) / 0.17) ** 2) - 0.55 * np.clip(y - 0.78, 0, 1) ** 1.6 * 0.5
    slope = -0.034 * 2 * (u - 0.17) / 0.17 ** 2
    n = unit(OUT[None] - AL[None] * slope[:, None] + UP[None] * (0.10 + 0.9 * np.clip(y - 0.80, 0, 1))[:, None])
    return O + AL * u[:, None] + UP * y[:, None] + OUT * bend[:, None] + n * off, n


BLADE = [(0.150, 0.838), (0.158, 0.888), (0.186, 0.938), (0.232, 0.974), (0.262, 0.980), (0.298, 0.944), (0.326, 0.896), (0.316, 0.862), (0.322, 0.790), (0.316, 0.732), (0.262, 0.690), (0.196, 0.634), (0.150, 0.664), (0.086, 0.704), (0.030, 0.714), (0.046, 0.792), (0.090, 0.812)]
F.slab("blade_pad", "pauldron", "Red", BLADE, on_blade, thick=0.018, size=0.07, back="Red", border=("Iron", 0.030, 0.0085), runs=[(0, 12)], side="l")
for u, y, w in ((0.236, 0.880, 0.019), (0.222, 0.788, 0.021)):
    p, n = on_blade(np.array([(u, y)]))
    F.pyramid("blade_stud", "pauldron", "Steel", p[0], n[0], w, w * 1.1, 0.013, side="l")
    if y > 0.85:
        F.pyramid("blade_stud", "pauldron", "Steel", p[0] - n[0] * 0.018, -n[0], w, w * 1.1, 0.013, side="l")
F.mark("blade_sign", "pauldron", "Cream", [(0.112, 0.808), (0.150, 0.758), (0.112, 0.708), (0.076, 0.758)], on_blade, size=0.05, lift=0.0020, side="l")
q = np.array([(0.036, 0.812), (0.080, 0.832), (0.130, 0.838), (0.176, 0.832)])
p, n = on_blade(spline(q, np.linspace(0, 1, 9)), 0.006)
F.add("blade_strap", "pauldron", "Iron", *sweep(p, bar(0.038, 0.010, 0.25, 1.0), n, crease=40), side="l")
for u in (0.060, 0.142):
    p, n = on_blade(np.array([(u, 0.832 - 0.12 * abs(u - 0.142) - 0.002)]), 0.015)
    F.add("blade_rivet", "pauldron", "Steel", *dome(p[0], n[0], 0.0100, 0.0070, 10, 2), side="l")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
    F.bare_arm(s, r=(0.084, 0.076, 0.075, 0.056), tris=460, to=0.95)
    F.limb_wrap(s, sh, el, 0.30, 0.62, (0.091, 0.088), "Cream", "uarm", folds=2, h=0.006, name="sleeve_wrap")
    F.limb_wrap(s, el, wr, 0.02, 0.26, (0.081, 0.079), "Cream", "farm", folds=3, h=0.006, tilt=0.004)
    F.vambrace(s, r=(0.081, 0.081, 0.077, 0.073), start=0.24, end=0.72, crest=0.0, notch=0.0, trims=(("Dark", 0.018, 0.0090), ("Dark", 0.020, 0.0100)), mat="Red")
    _, _, fa, o, side = F.forearm_frame(s)
    L_ = np.linalg.norm(wr - el)
    for g, kind in ((-20, 1), (30, 1), (78, 0), (-72, 0), (130, 1), (-125, 1)):
        d = o * math.cos(D(g)) + side * math.sin(D(g))
        p = el + fa * L_ * 0.485 + d * 0.0800
        if kind:
            F.pyramid("bracer_stud", "farm", "Steel", p, d, 0.0130, 0.0150, 0.0105, up=-fa, side=TAG[s])
        else:
            F.add("bracer_rivet", "farm", "Steel", *dome(p, d, 0.0135, 0.0100, 10, 3), side=TAG[s])
    F.big_fist(s, 1.13)

# ---------------------------------------------------------------- hips and legs
F.trousers("Dark", hip_r=(0.148, 0.070, 0.126), r=(0.082, 0.080, 0.084, 0.078), tris=900, folds=0.0045)
for s in (1, -1):
    for name, y0, low, a0, a1, off, y, w in (("flap_low", 0.520, 0.338, 24, 146, 0.030, 0.392, 0.020), ("flap_top", 0.532, 0.456, 30, 150, 0.040, 0.492, 0.0165)):
        G = F.tasset(name, s, y0, lambda u, low=low: low + 0.014 * (2 * u - 1) ** 6 - 0.012 * np.sin(np.pi * u), a0, a1, r=(0.152, 0.146), flare=0.21, off=off, mat="Leather", trim=("Leather", "lbr", 0.0100, 0.0038), nu=13, nv=5)
        for u in (0.24, 0.62, 0.90):
            v = (y0 - y) / (y0 - low)
            p, n = at(G, u, v), at(surface_normals(G, (0, 0.45, 0)), u, v)
            F.pyramid(name + "_stud", "tasset", "Steel", p, n, w, w * 1.1, 0.012, side=TAG[s])
    F.leg_ring("cuff", s, "Leather", ((0.088, 0.250), (0.097, 0.263), (0.107, 0.263), (0.113, 0.250), (0.116, 0.215), (0.120, 0.172), (0.114, 0.164), (0.096, 0.170)), notch=0.052, low=(0.212, 0.168), width=0.20)
    F.stomper(s, mat="Wood", toe="Steel", sole="Iron")

# Red cloth in front.
v, u = np.linspace(0, 1, 9), np.linspace(-1, 1, 7)
y = 0.532 - 0.312 * v
zz = np.interp(v, [0, 0.3, 1], [0.176, 0.190, 0.190])
G = np.array([np.stack([0.012 + u * (0.060 + 0.006 * a), 0 * u + b, c - 0.008 * u ** 2 + 0.002 * np.cos(u * 5) * a], -1) for a, b, c in zip(v, y, zz)])
F.cloth("tabard", "dyn:tabard0", "Cloth", G[:-1], 0.008, 60, (0, 0.38, 0))
F.cloth("tabard_hem", "dyn:tabard0", "Cream", np.array([G[-2] * 1.0 + v3(0, 0.004, 0.0015), G[-1] + v3(0, 0, 0.0015)]), 0.011, 60, (0, 0.38, 0))


def on_cloth(q, off=0.0):
    p = np.array([at(G, (a + 1) / 2, (0.532 - b) / 0.312) for a, b in q])
    return p + v3(0, 0, off), np.broadcast_to(v3(0, 0, 1), p.shape)


F.mark("tabard_sign", "dyn:tabard0", "Cream", [(-0.30, 0.330), (0.86, 0.330), (0.86, 0.284), (-0.30, 0.284)], on_cloth, size=0.02, lift=0.0030)
F.mark("tabard_sign", "dyn:tabard0", "Dark", [(-0.08, 0.313), (0.64, 0.313), (0.64, 0.301), (-0.08, 0.301)], on_cloth, size=0.02, lift=0.0048)
F.pyramid("tabard_stud", "dyn:tabard0", "Steel", on_cloth(np.array([(0.0, 0.482)]))[0][0], (0, 0, 1), 0.034, 0.041, 0.020)

# ---------------------------------------------------------------- axe
F.lathe("haft", "Wood", [(0.0215, -0.378), (0.0215, -0.15), (0.0215, 0.05), (0.0215, 0.200)], 12)
F.lathe("butt", "Iron", [(0.0004, -0.480), (0.0330, -0.480), (0.0355, -0.472), (0.0355, -0.438), (0.0300, -0.430), (0.0275, -0.380), (0.0215, -0.374)], 14)
W = F.bones["weapon"][1]
for d in range(4):
    n = W @ v3(math.cos(D(90 * d)), 0, math.sin(D(90 * d)))
    F.pyramid("butt_stud", "weapon", "Steel", F.wp((0, -0.455, 0)) + n * 0.0345, n, 0.013, 0.015, 0.009, up=W[:, 1])
yy = np.linspace(0.066, 0.152, 13)
F.lathe("wrap", "Cream", [(0.0210, 0.064)] + [(0.0245 + 0.0024 * abs(math.sin(math.pi * (q - 0.066) / 0.0215)), q) for q in yy] + [(0.0210, 0.154)], 12, crease=70)
EDGE = [(0.4200, 0.107), (0.356, 0.142), (0.269, 0.160), (0.187, 0.152), (0.128, 0.130), (0.068, 0.092)]
BACK = [(0.4190, 0.106), (0.350, 0.116), (0.269, 0.120), (0.200, 0.110), (0.142, 0.096), (0.069, 0.0915)]
NECK = [(0.4185, 0.1055), (0.345, 0.062), (0.318, 0.028), (0.268, 0.026), (0.212, 0.028), (0.156, 0.074), (0.0690, 0.0914)]
F.crescent(EDGE, BACK, NECK, thick=(0.0150, 0.0125, 0.0085, 0.0003), mats=("Red", "Steel"), rows=19)
F.block("axe_body", "Red", 0.222, 0.312, -0.050, 0.062, 0.0265, 0.007)
F.block("axe_cap", "Iron", 0.306, 0.366, -0.034, 0.034, 0.0320, 0.007, chamfer=0.3)
F.block("axe_poll", "Iron", 0.214, 0.316, -0.102, -0.052, 0.0310, 0.012)
F.block("axe_foot", "Iron", 0.188, 0.236, -0.036, 0.064, 0.0310, 0.006)
for s in (1, -1):
    n = W[:, 0] * s
    for y, z in ((0.212, -0.006), (0.212, 0.044)):
        F.add("axe_rivet", "weapon", "Steel", *dome(F.wp((0.0305 * s, y, z)), n, 0.0100, 0.0068, 10, 2))
    F.add("axe_rivet", "weapon", "Steel", *dome(F.wp((0.0305 * s, 0.265, -0.076)), n, 0.0085, 0.0060, 10, 2))
    on = lambda q, off=0.0, s=s: (F.wp(np.stack([np.full(len(q), (0.0290 + off) * s), q[:, 0], q[:, 1]], 1)) - W[:, 0] * s * np.interp(q[:, 1], [0.03, 0.085, 0.12], [0.0, 0.0150, 0.0170])[:, None], np.broadcast_to(W[:, 0] * s, (len(q), 3)))
    F.pyramid("axe_stud", "weapon", "Steel", on(np.array([(0.306, 0.040)]))[0][0], n, 0.0165, 0.0195, 0.0110, up=W[:, 1])
    F.pyramid("axe_stud", "weapon", "Steel", on(np.array([(0.332, 0.098)]))[0][0], n, 0.0125, 0.0145, 0.0090, up=W[:, 1])
    c = np.array([0.262, 0.084])
    F.mark("axe_sign", "weapon", "Cream", [c + (0.044, 0), c + (0, 0.031), c + (-0.044, 0), c + (0, -0.031)], on, size=0.1, lift=0.0005)
    F.mark("axe_sign", "weapon", "Red", [c + (0.020, 0), c + (0, 0.014), c + (-0.020, 0), c + (0, -0.014)], on, size=0.1, lift=0.0022)
F.save()
