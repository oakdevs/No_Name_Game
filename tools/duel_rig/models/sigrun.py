"""Sigrun, the frost lancer: high violet ponytail with pale lightning in a silver ring, lamellar armour laced at the sides, white fur, blue scarf and cape, spear of ice."""
from face_drawn import drawn_face
from hair_paint import clumps, ribbons
from parts import *
from parts_finery import buckle
from parts_frost import arm_plates, comb, ice_head, lacing, lames, lightning, long_crystal, snowflake, tail, tail_ring
from parts_hair import Mane
from parts_poles import pole
from parts_robe import leave_away
from parts_woman import lady

SCALE, NECK = 0.86, v3(0, 0.8720, -0.030)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (0.072, 0.530, 0.000), "knee": (0.098, 0.325, 0.006), "ankle": (0.120, 0.112, -0.010),
    "shoulder": (0.116, 0.766, -0.014), "elbow": (0.178, 0.640, -0.026), "hand": (0.246, 0.490, 0.022),
    "neck": tuple(NECK), "waist": 0.580,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.780, "base": 0.560},
    "cape": [(0.100, 0.780, -0.092), (0.150, 0.560, -0.140), (0.246, 0.150, -0.205)],
    "chains": {"apron0": ("hips", 4, [(0, 0.548, 0.100), (0, 0.45, 0.120), (0, 0.340, 0.132)]),
               "hairtail0": ("head", 5, [AT(-0.050, 1.060, -0.130), AT(-0.135, 1.000, -0.215), AT(-0.165, 0.880, -0.235), AT(-0.150, 0.740, -0.215)])},
}
F = Fighter("sigrun", SKELETON, {
    "Skin": painted("sigrun_face.png", 0.60, 0.17, faces=4), "Hair": painted("sigrun_hair.png", 0.80, 0.10), "Fur": painted("sigrun_fur.png", 0.85, 0.08),
    "Steel": metal("#c1aeb1", 0.46, 0.42), "Silver": metal("#dccbc8", 0.36, 0.45, glow=0.08), "Pearl": matte("#d6cad0", 0.34, glow=0.16), "Purple": matte("#3a2250", 0.82, glow=0.04), "Blue": matte("#2c2270", 0.86, glow=0.02),
    "Leather": matte("#6e3f28", 0.62), "Shaft": matte("#332c3a", 0.48), "Ice": metal("#5aa6f2", 0.12, 0.20, glow=0.50), "Sole": matte("#4a3852", 0.70),
})

# ---------------------------------------------------------------- head
from head_sigrun import head
head(F, F.head(scale=SCALE))

# ---------------------------------------------------------------- body
F.trunk([(0.470, 0.112, 0.092, 0.092), (0.530, 0.104, 0.088, 0.086), (0.580, 0.092, 0.080, 0.076), (0.640, 0.092, 0.084, 0.076), (0.705, 0.099, 0.089, 0.082), (0.760, 0.098, 0.078, 0.080), (0.810, 0.070, 0.054, 0.060), (0.845, 0.046, 0.042, 0.046)])
F.cuirass(0.540, 0.826, "Purple", rows=8, count=26)
on = lambda q, y, off: F.T.on(np.asarray(y, float), np.radians(np.asarray(q, float)), off)[0]
lames(F, "lame_chest", on, np.linspace(0.782, 0.586, 7), (52, 50), center=(0, 0.68, 0))
for s in (1, -1):
    q = lambda t, g, off: on([g * s], [0.752 - 0.160 * t], off)[0]
    n = lambda g: unit(v3(math.sin(D(g * s)), 0, math.cos(D(g * s))))
    F.trunk_band("eyelet_strip", lambda a: 0.67 + 0 * a, 78 * s - 1, 78 * s + 1, "Purple", 0.002, 0.002, 0.0, n=2)
    lacing(F, lambda t: q(t, 50, 0.0110), lambda t: q(t, 74, 0.0040), n(54), n(74), 4, region="torso")
# The strap from the left shoulder to the right hip, with its buckle.
a = np.linspace(31, -48, 14)
p, n = F.T.on(np.interp(a, [-48, 14, 47], [0.596, 0.698, 0.786]), np.radians(a), 0.0175)
F.add("strap", "torso", "Leather", *sweep(p, bar(0.0250, 0.0065, 0.3), n, crease=42))
i = int(np.argmin(np.abs(a - 16)))
buckle(F, p[i] + n[i] * 0.0040, n[i], unit(p[i - 1] - p[i + 1]), (0.0235, 0.0205), mat="Silver", wire=0.0075, pin=False)
F.belt(0.569, w=0.0400, off=0.0140, buckle="Silver", size=(0.0320, 0.0290))
for a in (-46, -34, 30, 44):
    p, n = F.T.on(np.array([0.569]), np.radians([float(a)]), 0.0225)
    F.add("belt_hole", "torso", "Shaft", *dome(p[0], n[0], 0.0030, 0.0010, 6, 1))
# Three tiers of violet cloth round the hips, the apron of plates in front of them.
for y0, y1, r0, r1 in ((0.500, 0.420, (0.118, 0.098), (0.154, 0.124)), (0.532, 0.458, (0.110, 0.094), (0.150, 0.124)), (0.558, 0.498, (0.102, 0.087), (0.143, 0.120))):
    for t, a0, a1 in (("l", 28, 181), ("r", 179, 332)):  # in two halves that move like the trousers below them; the cape hides the seam
        have = len(F.M.parts)
        F.skirt("tier", y0, y1, r0, r1, "Purple", folds=0, fold=0.0, region="tasset", nu=8, nv=3, a0=a0, a1=a1, thick=0.006, trim=("Purple", "b", 0.0100, 0.0040))
        for p in F.M.parts[have:]:
            p["side"] = t
APRON = np.array([(0.560, 0.0640, 0.096), (0.500, 0.0690, 0.113), (0.420, 0.0760, 0.128), (0.336, 0.0850, 0.136)])  # height, half width, distance


def apron(q, y, off):
    w, z = (np.interp(-y, -APRON[:, 0], APRON[:, i]) for i in (1, 2))
    x = np.asarray(q, float) / 50
    return np.stack([x * w, y, z - 0.026 * np.abs(x) ** 2.4 + off], -1)


lames(F, "lame_apron", apron, np.linspace(0.556, 0.336, 6), (50, 50), region="dyn:apron0", center=(0, 0.45, 0))
G = np.array([apron(np.linspace(-49, 49, 5), np.full(5, y), -0.004) for y in np.linspace(0.548, 0.342, 5)])
F.plate("apron_lining", "dyn:apron0", G, "Purple", (0, 0.45, 0.6), 0.003)
for s in (1, -1):
    lacing(F, lambda t: apron(48 * s, 0.530 - 0.120 * t, 0.010), lambda t: v3(0.104 * s, 0.530 - 0.120 * t, 0.078 + 0.018 * t), unit(v3(0.4 * s, 0, 1)), unit(v3(0.75 * s, 0, 1)), 3, region="tasset", name="apron_cord", side=TAG[s])

# ---------------------------------------------------------------- scarf, cape, fur
F.cowl([
    cloth_roll(0.061, 0.060, 0.858, front=0.010, back=-0.004, r=0.0175, z=-0.024, tilt=0.002),
    cloth_roll(0.082, 0.082, 0.836, front=0.020, back=0.002, r=0.0205, z=-0.020, tilt=-0.004, turn=-10),
    cloth_roll(0.106, 0.100, 0.812, front=0.030, back=0.008, r=0.0225, z=-0.016, tilt=0.006, turn=16),
    cloth_roll(0.118, 0.106, 0.788, front=0.040, back=0.012, r=0.0200, r_front=0.0210, z=-0.012, tilt=0.004, turn=22),
], base=(0.100, 0.044, 0.090), mat="Blue", tris=1960, blend=0.0030)
F.cape("Blue", width=(0.108, 0.172, 0.256), wrap=(60, 74, 84), depth=(0.052, 0.100, 0.178), z=(-0.062, -0.080, -0.100), hem=0.150, top=0.786, folds=5, fold=0.030, wave=0.008, nu=23, nv=9, shade=0.42)
clumps(F.picture("sigrun_fur.png"), (170, 152, 156), (222, 205, 196), (242, 229, 219), (252, 242, 232), 5, tip_plain=0.8, lines=6, contrast=0.13, tip_from=0.5)
sh = F.j("uarm_r")
FC, FR = sh + v3(0.012, -0.004, 0.000), np.array([0.088, 0.066, 0.086])  # the body the coat lies on
origin = unit(v3(0.62, 0.50, 0.42))  # the tufts are combed away from the brooch
rng = np.random.default_rng(8)
roots = []
for ring, count, q in ((126, 15, 1.0), (106, 17, 1.05), (88, 17, 1.10), (70, 16, 1.12), (52, 12, 1.10), (34, 9, 1.00), (16, 6, 0.85)):
    x = unit(np.cross(origin, v3(0, 1, 0)))
    y = np.cross(x, origin)
    for k in range(count):
        g = 2 * np.pi * (k + 0.5 * (ring // 22 % 2)) / count + rng.uniform(-0.10, 0.10)
        e = D(ring + rng.uniform(-4, 4))
        o = unit(x * math.cos(g) + y * math.sin(g))
        d = origin * math.cos(e) + o * math.sin(e)
        if d[0] > 0.62 or d[1] < (-0.30 if d[2] > 0.45 else -0.80):
            continue
        way = o * math.cos(e) - origin * math.sin(e)
        roots.append((FC + d * FR, unit(way + v3(-0.10, -0.42, -0.05)), unit(d / FR), q))
F.fur("shoulder_fur", "capelet", roots, "Fur", size=0.0195, length=0.086, lift=0.55, jitter=0.20, steps=5, curl=0.55)
a = np.linspace(0, 2 * np.pi, 14, endpoint=False)
P = grid_tris(np.array([FC + np.stack([np.sin(a) * math.cos(D(e)), 0 * a + math.sin(D(e)), np.cos(a) * math.cos(D(e))], -1) * FR * 1.02 for e in (-24, 0, 24, 48, 70, 89)]), wrap_u=True)
P = outward(P, FC)
F.add("fur_ground", "capelet", "Fur", P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), [0.06, 0.18]), np.full(P.shape, 0.75), ao=0.8)
snowflake(F, v3(-0.080, 0.776, 0.112), unit(v3(-0.30, 0.16, 1)), v3(0, 1, 0), 0.0460)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Purple", r=(0.044, 0.050, 0.050, 0.036), wrinkles=0.0040, tris=330, to=0.45)
    F.vambrace(s, r=(0.0530, 0.0465, 0.0395, 0.0380), start=0.16, end=0.80, crest=0.0, notch=0.0, trims=(("Steel", 0.0230, 0.0070), ("Steel", 0.0190, 0.0080)), mat="Steel", count=20, rows=5)
    F.fist(s, "Steel", 1.02, tint=(0.62, 0.56, 0.64), tris=680, second=s > 0)
LOW, MID = (0.074, 0.122, 0.0600, 0.0690), (0.034, 0.084, 0.0640, 0.0750)
arm_plates(F, 1, [LOW, MID])
arm_plates(F, -1, [LOW])
TOP = ((0.0008, 0.047), (0.048, 0.041), (0.076, 0.018), (0.090, -0.016))
F.shoulder_plate("under_cloth", 1, ((0.080, -0.008), (0.088, -0.027)), (-84, 100), mat="Blue", nu=15, nv=2, thick=0.004)
F.shoulder_plate("pauldron", 1, TOP, (-118, 118), nu=17, nv=6, mat="Steel", closed=True, back=True, trim=("Steel", "b", 0.0120, 0.0044), rivets=[(0.20, 0.70, 0.0060), (0.80, 0.70, 0.0060)], rivet_mat="Silver")

# ---------------------------------------------------------------- legs
F.trousers("Purple", hip_r=(0.098, 0.062, 0.084), r=(0.050, 0.058, 0.084, 0.048), folds=0.0020, tris=560, puff=0.006, to=0.42)
for s in (1, -1):
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    F.boot(s, (1.36, 1.12, 1.02), mat="Steel", sole="Sole", toe=None, tris=520)
    F.boot_cuff(s, 0.262, 0.206, 0.0770, 0.0730, mat="Steel", thick=0.010, name="boot_cuff", count=20, trim=[(1, "Steel", 0.012, 0.005), (3, "Steel", 0.010, 0.004)])
    F.boot_cuff(s, 0.212, 0.130, 0.0610, 0.0600, mat="Steel", name="boot_shaft", count=20)
    # Two plates over the ankle, drawn down to a point in front.
    ph = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    w = np.abs(np.angle(np.exp(1j * ph)))
    for y0, y1, r0, r1, dip in ((0.166, 0.122, 0.0640, 0.0725, 0.020), (0.128, 0.090, 0.0660, 0.0770, 0.026)):
        G = []
        for k in (0.0, 0.5, 1.0):
            y = y0 + (y1 - y0) * k - dip * np.clip(1 - w / 1.2, 0, 1) * (0.5 + 0.5 * k)
            c = an + (kn - an) * ((y0 + y1) / 2 - an[1]) / (kn[1] - an[1])
            rr = r0 + (r1 - r0) * k + 0.004 * math.sin(math.pi * k)
            G.append(np.stack([c[0] + np.sin(ph) * rr, y, c[2] + np.cos(ph) * rr * 1.06], -1))
        F.tube("ankle_plate", "shin", "Steel", np.array(G), 45, side=t, trims=[(-1, "Steel", 0.0090, 0.0040)])

# ---------------------------------------------------------------- spear
pole(F, -0.385, 0.500, 0.0140, "Shaft", (), "Silver")
F.lathe("socket", "Silver", [(0.0145, 0.452), (0.0205, 0.454), (0.0215, 0.460), (0.0205, 0.466), (0.0165, 0.468), (0.0165, 0.474), (0.0200, 0.476), (0.0205, 0.484), (0.0185, 0.488), (0.0195, 0.530), (0.0230, 0.534), (0.0230, 0.542), (0.0150, 0.545)], 12, crease=35)
for q in (1, -1):
    snowflake(F, F.wp((q * 0.0185, 0.509, 0)), F.bones["weapon"][1][:, 0] * q, F.bones["weapon"][1][:, 1], 0.0140, region="weapon", name="socket_flake", twigs=(), wide=0.15)
F.lathe("butt", "Silver", [(0.0004, -0.440), (0.0100, -0.437), (0.0165, -0.426), (0.0180, -0.414), (0.0140, -0.404), (0.0205, -0.400), (0.0205, -0.388), (0.0145, -0.385)], 12, crease=40)
ice_head(F, 0.538, 0.780, 0.0420)
F.save()
