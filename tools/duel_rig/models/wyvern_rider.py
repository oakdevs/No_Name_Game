"""Rider of the teal wyvern. The body and equipment follow Vexis."""
from beast import Rider
from parts import *
from parts_fur import collar, strokes
from parts_props import stand_collar
from parts_body_wyvern_rider import limbs, mantle, ruff

KEY = "wyvern_rider"
SKELETON = {
    "hip": (.083,.587,-.006), "knee": (.093,.348,.019), "ankle": (.110,.134,-.012),
    "shoulder": (.149,.812,.006), "neck": (0,.922,-.021), "waist": .630,
    "elbow_r": (-.223,.674,-.029), "hand_r": (-.278,.490,.022),
    "elbow": (.223,.674,-.029), "hand": (.273,.519,.025),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.84, "base": 0.56},
    "cape": [(.163,.832,-.066),(.183,.614,-.085),(.218,.395,-.095),(.272,.19,-.110)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.612, 0.095), (0, 0.48, 0.112), (0, 0.423, 0.128)]),
               "hair0": ("head", 5, [(0, 0.880, -0.125), (0, 0.770, -0.185), (0, 0.610, -0.200)])},
}
TINTS = {"Cloak": "#991f39", "Shirt": "#2b272d", "Glove": "#332d33", "Belt": "#4d3026", "Boot": "#3a353b", "Sole": "#29262a", "Rune": "#2f2b33"}
F = Rider(KEY, SKELETON, {
    "Skin": painted(KEY + "_face.png", 0.62, faces=4), "Hair": painted(KEY + "_hair.png", 0.52, 0.08), "Fur": painted(KEY + "_fur.png", 0.85, 0.05),
    "Steel": metal("#514b59", 0.34), "Gold": GOLD, "Cyan": metal("#27b8ff", 0.14, 0.15, glow=0.55)},
    TINTS)

# ---------------------------------------------------------------- head
from head_wyvern_rider import build_head
build_head(F, F.head(scale=.93))
strokes(F.picture(KEY + "_fur.png"), root="#b3988d", body="#d8c2b8", light="#ead9cf", tip="#f5e9e1", contrast=0.08, hairs=2000)
# ---------------------------------------------------------------- trunk
F.trunk([(.555,.119,.088,.092),(.626,.091,.091,.083),(.67,.079,.094,.073),
         (.72,.106,.109,.080),(.771,.141,.126,.096),(.81,.143,.117,.095),
         (.842,.113,.087,.082),(.868,.067,.062,.062)],power=2.15)
F.cuirass(.596,.863,count=22,rows=10)
vee = lambda y, k, w: (lambda a: y + k * np.clip(np.abs(a) / w, 0, 1) ** 0.9)
F.trunk_plate("belly", 0.656, vee(0.716, 0.026, 56), -64, 64, off=0.004, keel=0.004)
F.trunk_plate("breast", vee(0.712, 0.030, 56), 0.822, -74, 74, off=0.009, keel=0.006)
F.trunk_band("breast_v", vee(0.749, 0.030, 40), -72, 72, "Gold", 0.0090, 0.0055, 0.012, 21)
F.trunk_band("waist_v", vee(0.658, 0.019, 46), -80, 80, "Gold", 0.0095, 0.0045, 0.007, 21)
F.belt(0.630, mat="Belt", off=.004, w=0.041, size=(0.034, 0.028))

# ---------------------------------------------------------------- cape, fur, collar, clasp
mantle(F)
KEYS = [
    (24, (.046,.867,.045), (.091,.818,.129)),
    (54, (.069,.893,.033), (.204,.803,.112)),
    (89, (.078,.903,-.018), (.251,.795,.004)),
    (121,(.072,.899,-.065), (.228,.782,-.103)),
    (150,(.047,.884,-.094), (.135,.773,-.147)),
    (180,(0,.880,-.102), (0,.730,-.172))]
KEYS = KEYS + [(360 - a, tuple(np.array(p) * [-1, 1, 1]), tuple(np.array(q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
lie = collar(F, "fur", KEYS, [(0.28, .99, 16, 1.0), (0.06, .69, 12, 1.0)], bulge=.070, thick=.049, lean=35, droop=.004, seed=12, front=0.85, region="chest", along=5, across=5, jitter=.085, shadow=0.20, split=0.61, blunt=1.60, uneven=0.20, base=False)
ruff(F)
az = np.linspace(KEYS[0][0], KEYS[-1][0], 25)
P, N = sheet(np.array([lie(az, 0 * az + v)[0] for v in (0.02, 0.25, 0.45, 0.62)]), 0.010, center=v3(0, 0.75, 0), crease=80)
F.add("fur_base", "chest", "Fur", P, N, np.full(P.shape[:2] + (2,), [0.06, 0.20]), np.full(P.shape, 0.66), ao=0.9)
stand_collar(F, 0.842, 0.935, (0.071, 0.079), (0.071, 0.078), -0.006, open_=2, open_top=9, mat="Shirt", trim=("Gold", 0.0085, 0.0042), notch=0.012)
F.gem("collar_gem", "chest", "Cyan", v3(0, 0.861, 0.079), v3(0, 0.30, 1), v3(0, 1, 0), 0.0115, 0.0165, 0.011, "Gold", 0.0066)
c = v3(0, 0.815, 0.144)
F.gem("clasp_gem", "chest", "Cyan", c, v3(0, 0.12, 1), v3(0, 1, 0), 0.0165, 0.0250, 0.014, "Gold", 0.0080)
F.gem("clasp_drop", "chest", "Gold", c + v3(0, -0.0480, -0.001), v3(0, 0.12, 1), v3(0, 1, 0), 0.0075, 0.0150, 0.009)
for s in (1, -1):  # wing: five feathers, the upper ones longest
    for i, (x, y, drop, w) in enumerate(((0.098, 0.042, 0.006, 0.0100), (0.090, 0.022, 0.008, 0.0100), (0.076, 0.004, 0.008, 0.0095), (0.058, -0.012, 0.006, 0.0085))):
        a, b = c + v3(0.014 * s, 0.006 - 0.005 * i, 0.004 + 0.0025 * (3 - i)), c + v3(x * s, y, -0.012 - 0.10 * x + 0.0025 * (3 - i))
        m = (a + b) / 2 + v3(0.004 * s, -drop - 0.004, 0.006)
        path = spline(np.array([a, m, b]), np.linspace(0, 1, 7))
        F.add("clasp_wing", "chest", "Gold", *sweep(path, half_round(1.0, 0.55, 5, 0.42), unit(v3(s * 0.35, 0.1, 1)), scale=w * np.interp(np.linspace(0, 1, 7), [0, .3, .7, 1], [.70, 1.10, .90, .08]) * 1.25, crease=60), ao=0.6)

limbs(F)

# ---------------------------------------------------------------- lance: along the weapon's own axis, the hand is at 0
F.lathe("shaft", "Boot", [(0.0145, -0.360), (0.0145, -0.1), (0.0145, 0.2), (0.0145, 0.505)], 10)
F.lathe("butt", "Gold", [(0.0145, -0.352), (0.0205, -0.350), (0.0205, -0.338), (0.0150, -0.334)], 12)
F.lathe("butt_cone", "Gold", [(0.0004, -0.440), (0.0100, -0.418), (0.0215, -0.386), (0.0240, -0.376), (0.0225, -0.364), (0.0145, -0.358)], 12, crease=35)
for y in (0.440, 0.462):
    F.lathe("shaft_ring", "Gold", [(0.0140, y - 0.0085), (0.0205, y - 0.0070), (0.0205, y + 0.0070), (0.0140, y + 0.0085)], 12)
F.lathe("socket", "Steel", [(0.0150, 0.468), (0.0190, 0.486), (0.0330, 0.520), (0.0370, 0.545), (0.0330, 0.566)], 12)


def flat(P2, z):
    """Points (across, along) of the weapon at the height z over its flat side."""
    P2 = np.atleast_2d(np.asarray(P2, float))
    return F.wp(np.stack([np.broadcast_to(z, len(P2)), P2[:, 1], P2[:, 0]], 1))


W_ = F.bones["weapon"][1]
# Blade: a long flat triangle with a wide bevel.
rows = np.array([(0.556, 0.034, 0.0120), (0.572, 0.041, 0.0130), (0.660, 0.0315, 0.0115), (0.760, 0.0165, 0.0085), (0.815, 0.0070, 0.0050), (0.840, 0.0003, 0.0004)])
P, tone = [], []
for a, b in zip(rows, rows[1:]):
    for z in (1, -1):
        for q in (1, -1):
            for (u0, h0), (u1, h1), c_ in (((0, 1), (0.66, 1), 0.72), ((0.66, 1), (1.0, 0.10), 1.0)):
                k = [flat([(q * u * r[1], r[0])], z * h * r[2])[0] for r in (a, b) for u, h in ((u0, h0), (u1, h1))]
                way = unit((W_ @ v3(z, 0, 0)) + (W_ @ v3(0, 0, q)) * (0.0 if u0 == 0 else 0.5))
                P += [facing(np.array([[k[0], k[1], k[2]], [k[1], k[3], k[2]]]), np.broadcast_to(way, (2, 3, 3)))]
                tone += [c_, c_]
P = np.concatenate(P)
F.add("blade", "weapon", "Steel", P, corner_normals(P, 12), None, np.array(tone)[:, None, None] * np.ones((len(P), 3, 3)), ao=0.2)


def sign(poly, z, closed=False, w=0.0042):
    """Glowing line on the flat of the blade."""
    poly = np.array(poly, float)
    h = np.interp(poly[:, 1], rows[:, 0], rows[:, 2]) + 0.0002
    path = np.concatenate([flat([p], z * q) for p, q in zip(poly, h)])
    F.add("rune", "weapon", "Cyan", *sweep(path, half_round(w, 0.0014, 3), W_ @ v3(z, 0, 0), closed=closed, crease=60), ao=0)


for z in (1, -1):
    sign([(0, 0.692), (0.0105, 0.660), (0, 0.628), (-0.0105, 0.660)], z, True)
    sign([(0, 0.668), (0.0025, 0.660), (0, 0.652), (-0.0025, 0.660)], z, True, 0.003)
    for y, w in ((0.706, 0.0085), (0.720, 0.0078)):
        sign([(-w, y), (0, y + 0.010), (w, y)], z)
    for y, w in ((0.612, 0.0120), (0.598, 0.0120)):
        sign([(-w, y), (0, y - 0.010), (w, y)], z)
    sign([(0, 0.762), (0.0034, 0.750), (0, 0.738), (-0.0034, 0.750)], z, True, 0.0032)
    n = W_ @ v3(z, 0, 0)
    F.gem("lance_gem", "weapon", "Cyan", flat([(0, 0.535)], z * 0.0360)[0], n, W_ @ v3(0, 1, 0), 0.0125, 0.0190, 0.010, "Gold", 0.0065)
    F.gem("butt_gem", "weapon", "Cyan", flat([(0, -0.396)], z * 0.0165)[0], unit(n - (W_ @ v3(0, 1, 0)) * 0.35), W_ @ v3(0, 1, 0), 0.0075, 0.0130, 0.0055)
    sign_ = [(-0.036, 0.566), (-0.018, 0.576), (0, 0.584), (0.018, 0.576), (0.036, 0.566)]
    path = np.concatenate([flat([p], z * 0.0135) for p in sign_])
    F.add("blade_foot", "weapon", "Gold", *sweep(path, half_round(0.0110, 0.0050, 4), n, crease=60), ao=0.3)
for q in (1, -1):  # golden wings on both sides of the socket
    for a, m, b, w in (((0.020, 0.520), (0.062, 0.532), (0.066, 0.606), 0.0125), ((0.020, 0.512), (0.076, 0.520), (0.080, 0.574), 0.0110), ((0.018, 0.502), (0.066, 0.500), (0.080, 0.540), 0.0095), ((0.014, 0.498), (0.044, 0.492), (0.054, 0.470), 0.0095)):
        path = spline(np.concatenate([flat([(q * x, y)], 0.0) for x, y in (a, m, b)]), np.linspace(0, 1, 7))
        F.add("lance_wing", "weapon", "Gold", *sweep(path, round_profile(5) * [1.0, 0.95], W_ @ v3(1, 0, 0), scale=w * np.interp(np.linspace(0, 1, 7), [0, .3, .7, 1], [.8, 1.05, .8, .06]), crease=60), ao=0.4)
F.save()
