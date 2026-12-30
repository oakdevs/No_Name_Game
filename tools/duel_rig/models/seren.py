"""Seren, the night ranger: silver-violet hair with a straight fringe, a high ponytail in waves, navy mantle and cape with silver hems under a moon clasp, recurved bow with silver horns."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import strap
from parts_fringe import core, fringe, over_skull
from parts_hair import Mane
from parts_locks import PARTED, Traced
from parts_magic import crescent
from parts_props import turned_piece
from parts_robe import collar, mantle
from parts_witch import on_grid
from parts_woman import lady

S, NECK = 0.75, v3(0, 0.912, -0.030)
LIMB = [(0.0, 0.0), (0.075, 0.003), (0.160, 0.021), (0.240, 0.000), (0.300, -0.036), (0.352, -0.073)]
SKELETON = {
    "hip": (0.064, 0.555, 0.000), "knee": (0.088, 0.348, 0.008), "ankle": (0.120, 0.102, -0.012),
    "shoulder": (0.108, 0.800, -0.012), "elbow": (0.170, 0.674, -0.022), "hand": (0.234, 0.522, 0.020),
    "neck": tuple(NECK), "waist": 0.645,
    "weapon": bow_table(LIMB, -0.077),
    "cape": [(0.084, 0.800, -0.078), (0.128, 0.580, -0.128), (0.240, 0.205, -0.160)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.632, 0.082), (0, 0.51, 0.104), (0, 0.380, 0.112)]),
               "tail0": ("head", 6, [(0.004, 1.040, -0.130), (0.010, 0.920, -0.165), (0.010, 0.790, -0.185), (0.006, 0.640, -0.180)]),
               "hair3": ("head", 5, [(0.060, 0.905, 0.045), (0.072, 0.820, 0.108), (0.068, 0.700, 0.120)]),
               "hair4": ("head", 5, [(-0.060, 0.905, 0.045), (-0.072, 0.820, 0.108), (-0.068, 0.700, 0.120)])},
}
F = Fighter("seren", SKELETON, {
    "Skin": painted("seren_face.png", 0.60, 0.17, faces=4), "Hair": painted("seren_hair.png", 0.52, 0.10),
    "Cloak": matte("#232e60", 0.82), "Tunic": matte("#212746", 0.80), "Blue": matte("#3b5a7e", 0.80), "Dark": matte("#23232f", 0.62),
    "Silver": metal("#cbc4d2", 0.34, 0.45), "Leather": matte("#7d4b2d", 0.60), "Boot": matte("#734429", 0.58), "Sole": matte("#54331f", 0.72),
    "Wood": matte("#262a4a", 0.42), "String": matte("#ece8f2", 0.7), "Fletch": matte("#5c94e2", 0.72),
})

# ---------------------------------------------------------------- head

from head_seren import head

head(F, F.head(scale=S))

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.092, 0.074, 0.076), (0.560, 0.090, 0.074, 0.074), (0.640, 0.066, 0.060, 0.058), (0.705, 0.075, 0.071, 0.066), (0.760, 0.085, 0.077, 0.074), (0.815, 0.078, 0.058, 0.066), (0.860, 0.047, 0.042, 0.044)])
F.cuirass(0.590, 0.858, "Tunic", rows=8, count=24)
for s in (1, -1):
    p, n = F.T.on(np.linspace(0.790, 0.664, 8), np.radians(np.interp(np.linspace(0, 1, 8), [0, .5, 1], [40, 37, 32])) * s, 0.0006)
    F.add("seam", "torso", "Silver", *sweep(p, half_round(0.0036, 0.0020, 3), n))
F.belt(0.646, mat="Dark", w=0.040, off=0.010, buckle=None)
c = F.T.on(np.array([0.646]), np.array([0.0]), 0.0190)[0][0]
F.add("buckle", "torso", "Silver", *sweep(np.array([c + v3(0, 0.0245, 0), c, c - v3(0, 0.0245, 0)]), bar(0.0185, 0.0080, 0.35, 0.8), v3(0, 0, 1), crease=38))
collar(F, [(0.057, 0.058, 0.053, 0.886, -0.024), (0.052, 0.054, 0.050, 0.870, -0.022), (0.054, 0.057, 0.051, 0.856, -0.020), (0.062, 0.066, 0.058, 0.834, -0.018)], "Cloak", slit=13, trim=("Silver", 0.0085, 0.0045))
a, y = np.linspace(46, -70, 11), np.linspace(0.806, 0.640, 11)
p, n = F.T.on(y, np.radians(a), 0.0055)
strap(F, p, n, 0.024, 0.0060, "Leather")

# Blue skirt in two halves, tabard with a moon, two flaps of leather on each hip.
F.skirt("shirt", 0.622, 0.520, (0.066, 0.058), (0.090, 0.080), "Tunic", folds=6, fold=0.004, region="robe", nu=9, nv=3, a0=-40, a1=40)
for s in (1, -1):
    F.skirt("skirt", 0.630, 0.506, (0.072, 0.066), (0.126, 0.094), "Blue", folds=4, fold=0.005, region="robe", nu=14, nv=5, a0=20 if s > 0 else -176, a1=176 if s > 0 else -20, trim=("Silver", "lb" if s > 0 else "br", 0.0095, 0.0042), side_drop=-0.012)
    FR_ = dict(r=(0.074, 0.067), flare=0.44, region=None)
    g = F.tasset("flap", s, 0.622, lambda u: 0.566 + 0.010 * np.cos(u * np.pi), 34, 84, r=(0.074, 0.067), flare=0.44, off=0.0125, nu=8, nv=4, belly=0.004, mat="Leather", trim=("Boot", "lbr", 0.0060, 0.0024))
    h = F.tasset("flap", s, 0.654, lambda u: 0.606 + 0.004 * np.cos(u * np.pi), 34, 76, r=(0.070, 0.063), flare=0.44, off=0.0185, nu=8, nv=4, belly=0.004, mat="Leather", trim=("Boot", "lbr", 0.0060, 0.0024))
    for q, u, v in ((g, .40, .74), (h, .40, .66)):
        m = surface_normals(q, (0, 0.58, 0))
        F.add("flap_stud", "tasset", "Silver", *dome(at(q, u, v) + at(m, u, v) * 0.001, at(m, u, v), 0.0080, 0.0066, 10, 3), side=TAG[s])
ZT = ([0.64, 0.56, 0.48, 0.36], [0.0765, 0.0900, 0.0965, 0.0985])
F.tabard(0.630, 0.425, half=(0.035, 0.054), z=ZT, point=0.050, mat="Blue", trim=("Silver", 0.0105, 0.0046), nv=8)
crescent(F, v3(0.004, 0.484, 0.1010), v3(0, 0.05, 1), v3(0, 1, 0), 0.0295, turn=72, depth=0.0070, hollow=0.80, shift=0.42, mat="Silver", region="dyn:tabard0")

# Mantle with silver hem, a second silver line that runs from the clasp over the shoulders, the long cape.
ROWS = [(0.064, 0.064, 0.060, 0.866, -0.012, 0.0, 0.0, -0.018), (0.106, 0.092, 0.090, 0.855, -0.012, 0.0, 0.0, -0.018), (0.150, 0.106, 0.114, 0.826, 0.004, 0.010, 0.000, -0.016), (0.182, 0.106, 0.124, 0.774, 0.030, 0.024, 0.004, -0.014), (0.190, 0.102, 0.128, 0.732, 0.064, 0.030, 0.004, -0.012)]
G = mantle(F, ROWS, "Cloak", ("Silver", 0.0125, 0.0050), open_=2, depth=0.0100, folds=3.6, nu=35, calm=0.8, fine=10)
on = on_grid(G, (0, 0.78, -0.014))
u = np.linspace(0.0, 1.0, 30)
v = np.interp(np.minimum(u, 1 - u) * 2, [0, .16, .42, .60, 1.0], [.46, .40, .27, .30, .36])
p, n = on(np.stack([u, v], -1))
F.add("mantle_line", "capelet", "Silver", *sweep(p + n * 0.0015, half_round(0.0100, 0.0050, 4), n))
c, nn = v3(0, 0.8270, 0.0960), unit(v3(0, 0.25, 1))
crescent(F, c, nn, v3(0, 1, 0), 0.0265, turn=78, depth=0.0085, hollow=0.72, shift=0.44, mat="Silver", region="capelet", name="clasp", back=True)
F.add("clasp_bed", "capelet", "Cloak", *dome(c - nn * 0.008, nn, 0.0210, 0.0075, 12, 2))
F.cape("Cloak", width=(0.084, 0.130, 0.244), wrap=(58, 70, 82), depth=(0.046, 0.078, 0.124), z=(-0.052, -0.070, -0.080), hem=0.205, top=0.792, folds=5, fold=0.030, wave=-0.004, trim=("Silver", "lbr", 0.0165, 0.0046), nu=29, shade=0.40)

# ---------------------------------------------------------------- arms
def limb_ring(name, region, a, b, y, r, w, h, side, mat="Silver", squash=1.0):
    """Metal ring round a limb at the share y of the way from a to b."""
    d = unit(b - a)
    x = unit(np.cross(d, v3(0, 0, 1)))
    o = np.stack([x * math.cos(q) + np.cross(d, x) * math.sin(q) for q in np.linspace(0, 2 * np.pi, 15, endpoint=False)])
    F.add(name, region, mat, *sweep(a + (b - a) * y + o * r, bar(w, h, 0.35), o, closed=True, crease=60), side=side)


for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Tunic", r=(0.038, 0.044, 0.041, 0.030), wrinkles=0.0042, tris=360, to=0.55)
    F.vambrace(s, r=(0.0470, 0.0430, 0.0380, 0.0345), start=0.17, end=0.80, crest=0.0, notch=0.0, trims=(("Silver", 0.0140, 0.0066), ("Silver", 0.0135, 0.0062)), mat="Leather", count=20, rows=4)
    el, wr = F.j("farm_" + t), F.j("hand_" + t)
    for k, r in ((.40, .0425), (.63, .0382)):
        limb_ring("vambrace_ring", "farm", el, wr, k, r, 0.0090, 0.0052, t)
    F.fist(s, "Tunic", 0.93, tint=(0.62, 0.64, 0.74), tris=700)

# ---------------------------------------------------------------- legs
F.trousers("Tunic", hip_r=(0.086, 0.056, 0.070), r=(0.052, 0.050, 0.047, 0.036), folds=0.0052, tris=820)
for s in (1, -1):
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    F.boot(s, (0.99, 1.02, 0.96), toe=None, shaft=0.0, tris=460)
    R = (0.0525, 0.0500, 0.0435, 0.0390, 0.0375, 0.0395)
    F.greave(s, top=-0.018, dip=0.0, bottom=0.004, r=R, mat="Boot", trims=(("Silver", 0.0170, 0.0070), None), keel=0.0, rows=7, count=20)
    for y in (0.264, 0.200, 0.138):
        f = (kn[1] - 0.018 - y) / (kn[1] - 0.018 - an[1] - 0.004)
        limb_ring("boot_ring", "shin", an, kn, (y - an[1]) / (kn[1] - an[1]), float(spline(np.array(R), [f])[0]) + 0.0020, 0.0140, 0.0072, t)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(-0.030, 0.630, -0.158), v3(-0.146, 0.846, -0.134)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h) in enumerate(((-.018, .012, .100), (.006, .017, .112), (.022, -.002, .098), (-.010, -.008, .118), (.010, -.015, .106))):
        w = unit(d + x * u * 7 + y * v * 7)
        arrow(add, mouth + x * u + y * v + w * h, -w, x + y * 0.3 * i, h + 0.030, shaft_=("Wood", 0.0042), fletch=(("Fletch", 20), ("Fletch", 140), ("Fletch", 260)), size=(0.060, 0.0150), head=None, ring=None, back=-0.004, sides=4)


n, x, d = quiver(F, low, high, (0.0330, 0.0385), "Tunic", trim="Silver", bands=(0.02, 1.0), arrows=(shafts,), out=(-0.45, 0, -1), inside="Dark")
L = np.linalg.norm(high - low)
rq = lambda v: 0.0330 + 0.0055 * v
shell = lambda g, v, up: low + d * v * L + (n * math.cos(g) * 0.92 + x * math.sin(g)) * (rq(v) + up)
g_ = np.linspace(0, 2 * np.pi, 18, endpoint=False)
band = np.array([shell(g, .80 + .035 * math.sin(g), 0.0004) for g in g_])
F.add("quiver_strap", "chest", "Leather", *sweep(band, bar(0.0230, 0.0050, 0.3), unit(band - (low + d * .80 * L)), closed=True, crease=45))
Q = np.array([[shell(g, v0 + (v1 - v0) * k - (0.10 * (1 - abs(g) / .62) * k ** 3), 0.0035) for g in np.linspace(-.62, .62, 7)] for v0, v1 in ((.70, .24),) for k in np.linspace(0, 1, 6)])
F.plate("quiver_panel", "chest", Q, "Blue", low + d * .5 * L, 0.0035, trim=("Silver", "lbr", 0.0060, 0.0028))
crescent(F, shell(0, .50, 0.0045), n, d, 0.0150, turn=60, depth=0.0040, hollow=0.78, shift=0.42, mat="Silver", region="chest", name="quiver_moon", rows=11)
bow(F, LIMB, w=(0.0125, 0.0130, 0.0075), d=(0.0130, 0.0150, 0.0080), grip_="Leather", rings=None, tips=None, string=(-0.077, 0.0017), grip_y=(-0.052, 0.052), steps=15, string_mat="String")
line = spline(np.array(LIMB, float), np.linspace(0, 1, 60))
W = F.bones["weapon"][1]


def sleeve_on_limb(name, y0, y1, grow, region, rows=3):
    """Silver sleeve round the limb between two heights, on both ends of the bow."""
    for s in (1, -1):
        t = np.linspace(y0, y1, rows)
        z = np.interp(t, line[:, 0], line[:, 1])
        k = np.interp(t, line[:, 0], np.linspace(0, 1, 60))
        w = np.stack([np.interp(k, [0, .5, 1], q) for q in ((0.0125, 0.0130, 0.0075), (0.0130, 0.0150, 0.0080))], 1)
        g = np.array(grow)[:, None] if np.ndim(grow) else grow
        a = np.linspace(0, 2 * np.pi, 10, endpoint=False)
        F.add(name, region, "Silver", *sweep(F.wp(np.column_stack([0 * t, t * s, z])), np.stack([np.cos(a), np.sin(a)], 1), W[:, 2], scale=w * g, crease=50))


for y in (0.055, 0.074):
    sleeve_on_limb("bow_ring", y, y + 0.012, 1.24, "bow", 2)
sleeve_on_limb("bow_fitting", 0.196, 0.207, 1.30, "bow", 2)
sleeve_on_limb("bow_fitting", 0.205, 0.236, (1.20, 1.14, 0.90), "bow")
for s in (1, -1):  # horns that curl over at both ends
    q = spline(np.array([(0.326, -0.054), (0.352, -0.0745), (0.374, -0.0860), (0.394, -0.0850), (0.404, -0.0720), (0.402, -0.0620)]), np.linspace(0, 1, 9))
    F.add("bow_horn", "bow", "Silver", *sweep(F.wp(np.column_stack([0 * q[:, 0], q[:, 0] * s, q[:, 1]])), round_profile(8), W[:, 0], scale=np.interp(np.linspace(0, 1, 9), [0, .15, .45, 1], [0.0098, 0.0115, 0.0100, 0.0006]), crease=70))
F.save()
