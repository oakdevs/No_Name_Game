"""Sentinel Kael: young knight with a white lock in dark hair and yellow eyes, blue scarf and cape with a star brooch, dark plate with golden lines, sword with a dark fuller, silver and blue star shield."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_beard import Traced, cap
from parts_cloth import diamond
from parts_finery import star
from parts_man import man
from parts_poles import outline_blade
from parts_props import *

NECK = (0, 0.951, -0.022)
SKELETON = {
    "hip": (0.086, 0.560, 0.000), "knee": (0.112, 0.322, 0.008), "ankle": (0.142, 0.128, -0.010),
    "shoulder": (0.160, 0.808, -0.014), "neck": NECK, "waist": 0.600,
    "elbow": (0.236, 0.656, -0.030), "hand": (0.254, 0.590, 0.120),
    "elbow_r": (-0.234, 0.660, -0.026), "hand_r": (-0.292, 0.504, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.530, "base": 0.100},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.080, "held": -0.010},
    "cape": [(0.124, 0.822, -0.095), (0.175, 0.560, -0.140), (0.275, 0.170, -0.145)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.590, 0.128), (0, 0.46, 0.152), (0, 0.320, 0.160)])},
}
F = Fighter("trial_sentinel", SKELETON, {
    "Skin": painted("trial_sentinel_face.png", 0.62, faces=4), "Hair": painted("trial_sentinel_hair.png", 0.50, 0.06),
    "Dark": metal("#575268", 0.40, 0.45), "Plate": metal("#85819a", 0.42, 0.60), "Cloth": matte("#2a2735", 0.82), "Gold": GOLD, "Gem": metal("#1f6fe0", 0.12, 0.25, glow=0.22),
    "Cloak": matte("#1b2f9c", 0.78), "Leather": matte("#4a2e26", 0.60), "Boot": matte("#3d3843", 0.55), "Sole": matte("#3a2f35", 0.70), "Grip": matte("#332f42", 0.60),
    "Blade": metal("#d6d4df", 0.22), "Silver": metal("#b9b7c4", 0.30), "Field": matte("#1d34a8", 0.50),
})
# ---------------------------------------------------------------- head
FACE = ((0.7735, 0.0150), (0.7770, 0.0230), (0.7820, 0.0320), (0.7900, 0.0400), (0.8000, 0.0500), (0.8100, 0.0580), (0.8200, 0.0640), (0.8400, 0.0660), (0.8600, 0.0670), (0.8800, 0.0680), (0.9000, 0.0690), (0.9200, 0.0660), (0.9400, 0.0600))
H = F.head(scale=0.87, **man(FACE, width=0.84, ear=1.28, ear_low=0.008, socket=1.4, soft=0.5, neck=(0.060, 0.058), nose={"y": 0.8520, "z": 0.1040, "tip": 0.0070, "bridge": 0.0050, "wing": 0.0056, "wing_x": 0.0100}))
drawn_face(H, "trial_sentinel_face.png", "faces_sentinel_kael.png", marks=(212, 413, 558), outline=FACE,
           hide=[[(-0.070, 0.960), (0.070, 0.960), (0.070, 0.9330), (0.045, 0.9370), (0.0, 0.9370), (-0.0140, 0.9130), (-0.030, 0.9085), (-0.034, 0.9170), (-0.055, 0.9130), (-0.070, 0.905)]]
           + [[(0.0635 * s, 0.940), (0.0635 * s, 0.770), (0.090 * s, 0.770), (0.090 * s, 0.940)] for s in (1, -1)] + [[(-0.0600, 0.930), (-0.0610, 0.874), (-0.080, 0.874), (-0.080, 0.930)]],
           keep=[[(0.0460 * s, 0.870), (0.0650 * s, 0.870), (0.0650 * s, 0.846), (0.0460 * s, 0.846)] for s in (1, -1)])
STUB = v3(0.42, 0.34, 0.36)


def shaved(P):
    """Short dark hair on temples, sides and neck."""
    x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
    side = np.maximum(smoothstep(0.0650, 0.0690, x), smoothstep(0.040, 0.030, z)) * smoothstep(0.876, 0.886, y + 0.35 * np.clip(-0.012 - z, 0, 0.5))
    nape = smoothstep(-0.020, -0.034, z) * smoothstep(0.806, 0.820, y)
    return 1 - np.maximum(side, nape)[..., None] * (1 - smoothstep(0.079, 0.083, x) * smoothstep(0.894, 0.888, y) * smoothstep(-0.036, -0.030, z))[..., None] * (1 - STUB)


H.build(2050, hide=lambda c: c[:, 1] > 0.972, tint=shaved)
D1, D2 = ("#150e11", "#3d2d32", "#77606a", "#543f47"), ("#120c0e", "#34262b", "#665058", "#48363c")
W1 = ("#a8979a", "#e6dbd8", "#ffffff", "#f4ebe8")
ribbons(F.picture("trial_sentinel_hair.png"), [D1, D2, D1, D2, ("#1a1215", "#47353b", "#846c76", "#5e4850"), W1, ("#9c8b90", "#d8ccca", "#fbf4f1", "#ece1de"), ("#0f0a0c", "#20171a", "#382b30", "#2b2024")], dark=0.42, shine=0.65)
cap(H, ((0, 0.944), (35, 0.944), (58, 0.930), (95, 0.914), (140, 0.898), (180, 0.888)), radii=(0.100, 0.096, 0.108), tris=420, uv=(0.94, 0.35))
T = Traced(H, seed=3)
K = dict(root=.66, belly=.45, point=1.4, steps=9, h=.58)
# Back: from the whorl outwards, every tip hooked up.
for i, (x, y) in enumerate(((-7.6, 86.8), (-2.8, 85.8), (2.2, 85.6), (6.8, 86.8), (-10.0, 89.8), (10.0, 90.2), (-4.8, 90.0), (0.4, 89.6), (5.4, 90.4), (-10.6, 94.6), (10.6, 95.4), (-9.4, 99.4), (9.6, 100.0), (-5.6, 103.0), (5.2, 103.6), (-0.4, 104.4))):
    q = lambda t: (x * t, 97.5 + (y - 97.5) * t)
    d = (x * x + (y - 97.5) ** 2) / 121
    T.lock([(*q(.06), -11.6), (*q(.45), -13.0), (*q(.78), -12.8 + 3.2 * d), (*q(.97), -12.6 + 4.6 * d), (x * 1.08, y + .9, -13.4 + 5.0 * d)], 2.25, strip=(i * 3) % 5, **K)
for x, w, strip in ((-6.2, 2.2, 1), (6.4, 2.2, 0), (-3.2, 2.4, 3), (3.4, 2.4, 2), (0.0, 2.5, 4)):
    T.lock([(x * .8, 98.6, 6.0), (x, 104.2 - abs(x) * .36, 1.0), (x * 1.05, 104.4 - abs(x) * .38, -4.5), (x * 1.1, 102.2 - abs(x) * .3, -9.5), (x * 1.15, 101.8 - abs(x) * .3, -13.4)], w, strip=strip, **K)
for s in (1, -1):
    T.lock([(7.0 * s, 92.8, 4.4), (8.5 * s, 93.0, -.6), (8.9 * s, 91.0, -5.6), (9.0 * s, 88.8, -8.6), (10.2 * s, 89.0, -10.6)], 1.75, strip=1, **K)
    T.lock([(6.6 * s, 95.4, 5.0), (8.6 * s, 96.6, .2), (9.3 * s, 95.0, -5.2), (9.2 * s, 92.6, -9.0), (10.4 * s, 92.8, -11.0)], 1.95, strip=0 if s > 0 else 3, **K)
    T.lock([(6.2 * s, 98.0, 5.4), (7.9 * s, 99.8, .4), (8.2 * s, 98.8, -5.2), (7.8 * s, 96.6, -9.8), (8.8 * s, 97.0, -12.4)], 2.05, strip=2, **K)
f = dict(normals=(0, .30, 1), root=.70, belly=.42, point=1.3, steps=11, h=.70)
# Front, traced from the drawn face: his right side first, from below upwards.
T.lock([(-6.8, 92.0, 5.6), (-7.5, 89.6, 5.0), (-7.4, 87.2, 4.6), (-6.9, 85.2, 4.8)], .80, strip=1, **{**f, "normals": (-.6, 0, .8), "root": .4})
T.lock([(-6.8, 92.6, 5.0), (-8.8, 91.0, 3.0), (-9.8, 88.8, 1.8), (-11.0, 87.2, 1.4)], 1.10, strip=0, **f)
T.lock([(-5.8, 94.2, 6.2), (-9.0, 93.0, 4.0), (-11.0, 91.0, 2.4), (-13.2, 90.2, 1.6)], 1.40, strip=2, **f)
T.lock([(-4.8, 96.2, 6.6), (-9.0, 95.4, 4.4), (-12.2, 93.6, 2.4), (-14.1, 95.3, 1.6)], 1.45, strip=1, **f)
T.lock([(-3.6, 98.4, 6.4), (-8.4, 98.0, 4.2), (-11.8, 97.2, 2.2), (-13.4, 99.3, 1.4)], 1.45, strip=0, **f)
T.lock([(-1.6, 100.6, 6.0), (-6.0, 100.4, 4.2), (-9.4, 100.0, 2.4), (-11.4, 100.9, 1.6), (-10.7, 102.6, 1.2)], 1.35, strip=3, **f)
T.lock([(3.8, 101.4, 5.4), (.8, 103.4, 4.4), (-3.2, 103.3, 3.0), (-6.6, 103.2, 2.0), (-6.8, 105.4, 1.6)], 1.40, strip=2, **f)
T.lock([(3.4, 102.4, 5.0), (.8, 104.3, 4.0), (-2.2, 104.7, 2.8), (-4.8, 104.0, 2.2)], .90, strip=0, **f)
T.lock([(4.8, 98.4, 7.6), (2.6, 101.2, 7.6), (-1.6, 101.8, 6.8), (-5.6, 100.7, 5.4), (-9.3, 101.2, 4.0)], 1.45, strip=4, **f)
# His left.
T.lock([(6.7, 92.0, 5.6), (7.3, 89.4, 5.0), (7.2, 87.2, 4.6), (6.8, 85.0, 4.8)], .80, strip=1, **{**f, "normals": (.6, 0, .8), "root": .4})
T.lock([(6.9, 93.0, 5.0), (8.7, 91.6, 3.0), (9.5, 89.4, 1.8), (9.3, 87.0, 1.6)], 1.15, strip=0, **f)
T.lock([(5.4, 94.4, 7.0), (8.0, 95.0, 5.4), (10.0, 93.4, 3.6), (10.7, 91.4, 2.6), (10.5, 89.5, 2.2)], 1.30, strip=3, **f)
T.lock([(6.2, 97.0, 5.4), (8.8, 98.8, 3.8), (9.5, 100.8, 2.4), (7.6, 103.0, 1.6)], 1.25, strip=2, **f)
T.lock([(5.0, 95.0, 7.4), (7.4, 96.6, 6.2), (9.8, 96.5, 4.4), (11.2, 95.2, 3.2), (11.9, 93.4, 2.8)], 1.30, strip=1, **f)
T.lock([(4.4, 94.6, 8.0), (6.5, 98.4, 7.0), (6.0, 102.2, 5.0), (3.8, 104.8, 3.6), (1.4, 106.0, 2.8), (-.9, 106.4, 2.4)], 2.05, strip=4, **f)
T.lock([(1.4, 94.4, 8.6), (2.6, 96.8, 9.0), (3.4, 98.8, 8.4)], 1.6, strip=7, **f)
T.lock([(3.8, 94.6, 8.2), (3.4, 97.0, 8.6), (2.2, 98.6, 8.8)], 1.4, strip=7, **f)
# The white strand.
T.lock([(-6.2, 93.2, 7.8), (-7.3, 91.2, 7.4), (-7.3, 89.4, 7.0), (-6.5, 87.7, 6.8)], .75, strip=6, **f)
T.lock([(4.2, 98.0, 8.6), (.9, 97.8, 10.4), (-2.0, 95.5, 10.8), (-5.0, 93.6, 10.0), (-8.0, 92.6, 8.8), (-10.8, 93.7, 7.6)], 1.40, strip=6, **f)
T.lock([(4.7, 96.0, 8.6), (4.3, 98.6, 9.6), (1.8, 99.7, 10.2), (-1.6, 98.5, 10.2), (-5.0, 96.6, 9.4), (-8.2, 96.0, 8.2), (-11.2, 97.3, 7.0)], 1.35, strip=5, **{**f, "steps": 14})
T.lock([(2.6, 98.4, 9.6), (.3, 96.6, 11.0), (-.7, 93.8, 11.0), (-2.7, 90.9, 10.4)], .95, strip=5, **f)
T.done()

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.116, 0.104, 0.096), (0.620, 0.106, 0.100, 0.092), (0.680, 0.110, 0.108, 0.098), (0.750, 0.126, 0.120, 0.108), (0.810, 0.130, 0.110, 0.108), (0.860, 0.100, 0.080, 0.090), (0.900, 0.072, 0.066, 0.070)])
F.cuirass(0.580, 0.895, "Dark", rows=10, count=32)


def front(x, y, off=0.0):
    t = np.radians(np.linspace(-89, 89, 179))
    P, n = F.T.on(np.array([y]), np.array([np.interp(x, F.T.at(np.full(179, y), t)[:, 0], t)]), off)
    return P[0], n[0]


def line(name, points, w, h, off, mat="Gold", count=9):
    q = even(np.array([(b, c, 0) for b, c in points], float), np.linspace(0, 1, count))
    P, n = (np.array(z) for z in zip(*[front(x, y, off) for x, y, _ in q]))
    F.add(name, "torso", mat, *sweep(P, bar(w, h, 0.3), n, crease=42))


F.trunk_plate("breast", 0.700, 0.840, -86, 86, mat="Dark", off=0.007, keel=0.004, trim=None)
for s in (1, -1):
    line("breast_line", [(0.018 * s, 0.752), (0.050 * s, 0.756), (0.084 * s, 0.774), (0.106 * s, 0.792)], 0.0165, 0.0085, 0.010)
    line("breast_line", [(0.092 * s, 0.776), (0.082 * s, 0.744), (0.062 * s, 0.712), (0.064 * s, 0.680), (0.072 * s, 0.646)], 0.0145, 0.0080, 0.009, count=11)
c, n = front(0, 0.752, 0.010)
F.gem("breast_gem", "torso", "Gem", c, n, v3(0, 1, 0), 0.0185, 0.0290, 0.014, setting="Gold", setting_w=0.0110)
F.belt(0.622, "Leather", w=0.044, off=0.010, buckle="Gold", size=(0.036, 0.034), pin=False)
stand_collar(F, 0.846, 0.936, (0.092, 0.088), (0.078, 0.076), -0.022, open_=7, open_top=26, mat="Dark", trim=("Gold", 0.0155, 0.0065), notch=0.012, thick=0.008)
F.trunk_plate("throat", 0.845, 0.900, -34, 34, mat="Cloth", off=0.003, nu=9, nv=3, region="chest")

# ---------------------------------------------------------------- scarf, brooch, cape
F.cowl([v_roll(0.110, 0.096, 0.862, front=0.012, back=0.022, r=0.0190, z=-0.018, side=0.012), v_roll(0.136, 0.112, 0.846, front=0.020, back=0.050, r=0.0215, z=-0.016, side=0.022), v_roll(0.132, 0.120, 0.820, front=0.004, back=0.078, r=0.0200, z=-0.014, side=0.014)],
       base=None, mat="Cloak", tris=1500, region="capelet", name="scarf")
q = np.linspace(0, 1, 17)
for (dy, dz, r) in ((0.000, 0.000, 0.0190), (-0.024, 0.002, 0.0185), (-0.047, -0.004, 0.0165)):
    path = spline(np.array([(0.086, 0.838 + dy * 0.15, 0.108), (0.030, 0.822 + dy * 0.55, 0.128 + dz), (-0.040, 0.808 + dy * 0.95, 0.126 + dz), (-0.100, 0.798 + dy * 1.10, 0.090 + dz), (-0.138, 0.796 + dy * 1.15, 0.030 + dz)]), q)
    w = r * np.interp(q, [0, 0.25, 0.8, 1], [0.55, 0.9, 1, 0.85])
    F.add("scarf_front", "capelet", "Cloak", *sweep(path, round_profile(9), unit((path - v3(0, 0.80, -0.01)) * [1, 0.4, 1]), scale=np.stack([w, w * 0.8], 1), crease=75))
bn = unit(v3(0.42, 0.24, 1))
bc = v3(0.084, 0.842, 0.118)
by = unit(v3(0, 1, 0) - bn * bn[1])
turned_piece(F, "brooch", "capelet", "Leather", [(0.0290, -0.012), (0.0290, 0.005), (0.0005, 0.005)], bc, bn, 20)
ring(F, "brooch_rim", "capelet", "Gold", bc + bn * 0.005, bn, 0.0285, 0.0068, 6, 26)
star(F, bc + bn * 0.006, bn, by, 0.0210, 0.0215, 0.0090, mat="Gold", region="capelet", pinch=0.30, name="brooch_star")
F.cape(mat="Cloak", width=(0.126, 0.176, 0.280), wrap=(64, 86, 102), depth=(0.050, 0.100, 0.165), z=(-0.076, -0.080, -0.090), hem=0.166, top=0.832, folds=6, fold=0.036, wave=-0.018, nu=31, nv=9, trim=("Gold", "lbr", 0.0230, 0.0060))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cloth", r=(0.052, 0.054, 0.050, 0.040), to=0.50, tris=420)
    tip = lambda ph: -0.020 * np.clip(1 - np.abs(ph - 30) / 60, 0, 1)
    F.shoulder_plate("lame", s, [(0.064, -0.006), (0.080, -0.044), (0.086, -0.092)], (-130, 130), region="lame", nv=5, dip=tip, nu=19, mat="Dark", trim=("Gold", "lbr", 0.0175, 0.0075))
    G = F.shoulder_plate("pauldron", s, [(0.001, 0.052), (0.046, 0.046), (0.077, 0.022), (0.092, -0.022)], (-140, 140), closed=True, dip=tip, nu=19, mat="Dark", trim=("Gold", "b", 0.0205, 0.0085))
    nn = surface_normals(G, tuple(F.j("uarm_" + t)))
    c, n = at(G, 0.68, 0.72), nn[-2, int(0.68 * 18)]
    F.add("shoulder_stud", "pauldron", "Gold", *dome(c + n * 0.003, n, 0.0095, 0.0070, 10, 3), side=t)
    V = F.vambrace(s, r=(0.064, 0.057, 0.047, 0.046), start=0.06, end=0.82, crest=0.030, notch=0.0, mat="Plate", trims=(("Gold", 0.0200, 0.0080), ("Gold", 0.0185, 0.0080)), ridge="Dark", rows=6)
    F.fist(s, "Skin", 1.08, uv=0.004)

# ---------------------------------------------------------------- hips and legs
F.trousers("Cloth", hip_r=(0.112, 0.062, 0.098), r=(0.060, 0.064, 0.062, 0.050), folds=0.0045, tris=800)
for s in (1, -1):
    t = TAG[s]
    F.tasset("tasset_low", s, 0.560, lambda u: np.interp(u, [0, 0.3, 1], [0.446, 0.462, 0.476]), 22, 128, r=(0.122, 0.110), off=0.010, flare=0.40, nu=12, nv=5, mat="Dark", trim=("Gold", "lb", 0.0175, 0.0075))
    T_ = F.tasset("tasset", s, 0.602, lambda u: np.interp(u, [0, 0.3, 1], [0.506, 0.522, 0.536]), 20, 130, r=(0.118, 0.106), off=0.014, flare=0.42, nu=12, nv=5, mat="Dark", trim=("Gold", "lb", 0.0175, 0.0075))
    nn = surface_normals(T_, (0, 0.55, 0))
    c, n = at(T_, 0.20, 0.45), nn[2, 2]
    F.add("tasset_stud", "tasset", "Gold", *dome(c + n * 0.003, n, 0.0095, 0.0070, 10, 3), side=t)
    F.greave(s, r=(0.070, 0.070, 0.066, 0.060, 0.064), dip=0.0, top=-0.018, mat="Plate", trims=(("Gold", 0.0200, 0.0080), ("Gold", 0.0220, 0.0090)))
    F.kneecap(s, w=0.064, up=0.072, down=0.074, out=0.084, ridge=0.012, trim=("Gold", 0.0150, 0.0070), mat="Plate")
    F.boot(s, (1.42, 1.06, 1.08), toe="Plate", tris=440)
F.tabard(0.600, 0.338, half=(0.036, 0.056), z=([0.60, 0.555, 0.50, 0.40, 0.30], [0.112, 0.124, 0.146, 0.160, 0.164]), point=0.040, mat="Cloak", trim=("Gold", 0.0160, 0.0060), gem=None)
diamond(F, "tabard_star", "dyn:tabard0", "Gold", (0, 0.424, 0.162), (0, 0.05, 1), (0, 1, 0), 0.0220, 0.0400, 0.013)

# ---------------------------------------------------------------- sword
F.grip(-0.066, 0.032, 0.0145, mat="Grip")
F.guard(0.092, top=(0.086, 0.058, 0.050, 0.060), low=(0.020, 0.038, 0.034, 0.018), deep=(0.0185, 0.0140, 0.0080), gem="Gem", gem_y=0.054, gem_size=(0.0140, 0.0200))
for k in (1, -1):  # dark inlay of the wings
    for z in (1, -1):
        F.add("guard_inlay", "weapon", "Dark", *sweep(F.wp([(0.0125 * k, 0.0440, 0.030 * z), (0.0110 * k, 0.0430, 0.050 * z), (0.0088 * k, 0.0400, 0.068 * z), (0.0072 * k, 0.0380, 0.080 * z)]), bar(0.0060, 0.0042, 0.3), F.bones["weapon"][1][:, 0] * k, crease=42))
outer = [(0.530, 0.0), (0.492, 0.0170), (0.455, 0.0330), (0.300, 0.0315), (0.150, 0.0315), (0.056, 0.0330)]
inner = [(0.478, 0.0), (0.464, 0.0075), (0.450, 0.0130), (0.300, 0.0130), (0.150, 0.0130), (0.056, 0.0130)]
outline_blade(F, "blade", outer, inner, [(y, 0.0) for y, _ in inner], ("Blade", "Dark"), (0.0095, 0.0080))
F.lathe("pommel", "Gold", [(0.0004, -0.110), (0.0130, -0.106), (0.0205, -0.094), (0.0225, -0.088), (0.0250, -0.087), (0.0250, -0.070), (0.0215, -0.068), (0.0150, -0.062)], 16)

# ---------------------------------------------------------------- shield
R, OUT, BULGE = 0.170, 0.080, 0.028
F.round_shield(R, OUT, BULGE, "Silver", ("Silver", 0.0180, 0.0080), ring=("Gold", 0.126, 0.0100), boss=None, back="Grip")
S = F.bones["shield"][1]
flat = lambda x, y, up=0.0: F.sp((x, y, OUT + BULGE * (1 - (x * x + y * y) / R ** 2) + up))
a = np.linspace(0, 2 * np.pi, 30, endpoint=False)
G = np.array([[flat(math.sin(b) * q, math.cos(b) * q, 0.0022) for b in a] for q in (0.0005, 0.045, 0.088, 0.125)])
P = facing(grid_tris(G, wrap_u=True), grid_tris(np.broadcast_to(S[:, 2], G.shape), wrap_u=True))
F.add("shield_blue", "shield", "Field", P, corner_normals(P, 60))
c = flat(0, 0, -0.001)
star(F, c + S[:, 2] * 0.0015, S[:, 2], S[:, 1] + S[:, 0], 0.0760, 0.0760, 0.0190, mat="Gold", region="shield", pinch=0.24, name="shield_star")
star(F, c, S[:, 2], S[:, 1], 0.1060, 0.1120, 0.0230, mat="Gold", region="shield", pinch=0.19, name="shield_star")
F.add("shield_boss", "shield", "Gold", *dome(flat(0, 0, 0.004), S[:, 2], 0.0270, 0.0240, 16, 4))
for g in (0, 90, 180, 270):
    F.add("shield_stud", "shield", "Gold", *dome(flat(math.sin(D(g)) * 0.150, math.cos(D(g)) * 0.150, 0.001), S[:, 2], 0.0110, 0.0090, 10, 3))
F.save()
