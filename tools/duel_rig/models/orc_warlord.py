"""Grommash, warlord of the orcs: tilted helmet, red beard in three gold rings, great fur shawl, red cape, broad axe."""
from hair_paint import columns
from parts_fur import strokes
from parts_orc import *
from parts_tufts import tufts

SKELETON = orc_table(shoulder=(0.200, 0.738, -0.012), elbow=(0.250, 0.588, -0.030), hand=(0.288, 0.430, 0.010), neck=(0, 0.800, 0.004), waist=0.560, tip=(0.335, 0.075), base=(0.110, 0.115),
                     cape=[(0.112, 0.780, -0.105), (0.150, 0.470, -0.140), (0.204, 0.165, -0.145)],
                     chains={"tabard0": ("hips", 4, [(0, 0.480, 0.186), (0, 0.330, 0.200), (0, 0.185, 0.200)]), "hair0": ("head", 3, [(0, 0.780, 0.150), (0, 0.730, 0.156), (0, 0.670, 0.156)])})
F = Orc("orc_warlord", SKELETON, {
    "Skin": painted("orc_warlord_face.png", 0.58, 0.05, faces=4), "Hair": painted("orc_warlord_hair.png", 0.60, 0.05), "Fur": painted("orc_warlord_fur.png", 0.85, 0.05),
    "Steel": metal("#a69a9b", 0.38, 0.70), "Plate": metal("#554c51", 0.52, 0.45), "Gold": GOLD, "Cloth": matte("#8e1f1e", 0.76), "Dark": matte("#3a2d2e", 0.78),
    "Strap": matte("#6b3022", 0.62), "Ivory": matte("#efdcb4", 0.42), "Wrap": matte("#7a2a20", 0.72),
})
SKIN = "#bb8339"
BEARD = "#5a2416"

# ---------------------------------------------------------------- head
from head_orc_warlord import build_head
H = F.orc_head(up=.034, ahead=.030)
build_head(F, H)
strokes(F.picture("orc_warlord_fur.png"), root="#a5683f", body="#bd7e4e", light="#d59b69", tip="#e6b888", contrast=0.12, hairs=2200)

# ---------------------------------------------------------------- trunk
F.trunk([(0.440, 0.150, 0.158, 0.122), (0.520, 0.162, 0.180, 0.134), (0.600, 0.174, 0.186, 0.142), (0.680, 0.182, 0.176, 0.144), (0.745, 0.178, 0.150, 0.136), (0.805, 0.138, 0.114, 0.114), (0.850, 0.092, 0.084, 0.088)], power=2.25)
F.bare_trunk(0.440, 0.845, "Plate", bulge=lambda y, a: 0.004 * np.cos(np.clip(np.abs(np.angle(np.exp(1j * a))) * 0.5, 0, 1.5)), rows=11, count=28)
arch = lambda q: 0.618 - 0.052 * np.abs(np.sin(np.radians(q))) ** 1.2
F.trunk_band("breast_trim", arch, -118, 118, "Gold", 0.0150, 0.0065, off=0.005, n=23, round_=True)
F.trunk_band("waist_trim", lambda q: 0.488 + 0.020 * np.abs(np.sin(np.radians(q))) ** 1.5, -118, 118, "Gold", 0.0170, 0.0070, off=0.005, n=23, round_=True)
for a in (-62, -21, 21, 62):
    p, n = F.skin_at(np.array([0.540]), np.array([D(a)]), 0.0)
    F.add("breast_rivet", "torso", "Gold", *dome(p[0], n[0], 0.0140, 0.0110, 10, 3))
F.add("belt_plate", "torso", "Gold", *sweep(F.skin_at(np.full(7, 0.481), np.radians(np.linspace(-19, 19, 7)), 0.008)[0], bar(0.032, 0.013, 0.3), F.skin_at(np.full(7, 0.481), np.radians(np.linspace(-19, 19, 7)), 0.0)[1], crease=40))

# ---------------------------------------------------------------- fur shawl, clasp, strap
KEYS = [(-36, (-0.062, 0.716, 0.156), (-0.110, 0.646, 0.170)), (4, (0.024, 0.692, 0.164), (0.040, 0.596, 0.190)), (38, (0.118, 0.752, 0.128), (0.150, 0.650, 0.148)), (68, (0.142, 0.822, 0.066), (0.246, 0.692, 0.056)),
        (100, (0.104, 0.878, 0.0), (0.284, 0.698, -0.030)), (140, (0.074, 0.898, -0.066), (0.214, 0.676, -0.172)), (180, (0.0, 0.905, -0.080), (0.0, 0.650, -0.206)), (220, (-0.074, 0.898, -0.066), (-0.214, 0.676, -0.172)),
        (260, (-0.104, 0.878, 0.0), (-0.284, 0.698, -0.030)), (292, (-0.142, 0.822, 0.066), (-0.246, 0.692, 0.056)), (310, (-0.118, 0.762, 0.130), (-0.180, 0.660, 0.158)), (324, (-0.062, 0.716, 0.156), (-0.110, 0.646, 0.170))]
tufts(F, "shawl", KEYS, ((0.50, 0.60, 19), (0.26, 0.58, 17), (0.02, 0.54, 14), (-0.14, 0.42, 10)), w=0.0520, bulge=0.052, thick=0.25, lift=0.020, lean=30, longest=(180, 1.22, 24), base=0.92, steps=9, point=1.15, hook=0.45, jitter=0.20, seed=9, region="capelet")
c, n = v3(-0.104, 0.668, 0.208), unit(v3(-0.36, 0.05, 1))
F.disc("clasp", "torso", "Gold", c, n, 0.046, 0.013)
x = unit(np.cross(UP, n))
for i in range(8):
    d = x * math.cos(i * math.pi / 4) + np.cross(n, x) * math.sin(i * math.pi / 4)
    F.add("clasp_stud", "torso", "Gold", *dome(c + d * 0.036 + n * 0.006, n, 0.0052, 0.0050, 6, 2))
way = np.array([(-0.108, 0.645, 0.203), (-0.122, 0.590, 0.180), (-0.140, 0.530, 0.172), (-0.160, 0.460, 0.204), (-0.182, 0.380, 0.226)])
q = spline(way, np.linspace(0, 1, 11))
nn = np.broadcast_to(unit(v3(-0.55, 0.05, 1)), q.shape)
F.add("sling", "torso", "Strap", *sweep(q, np.array([[0.020, -0.005], [0.020, 0.006], [0.017, 0.008], [-0.017, 0.008], [-0.020, 0.006], [-0.020, -0.005]]), nn, crease=42))
F.loop("sling_buckle", "torso", "Gold", q[4] + nn[0] * 0.004, nn[0], q[3] - q[5], (0.034, 0.031), 0.0125, 0.0095)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
    F.bare_arm(s, r=(0.076, 0.079, 0.068, 0.050), mat="Cloth", tris=360, to=0.7, wrinkles=0.0035, top=(0.26, "Fur", (0.3, 0.45)))
    F.limb_wrap(s, sh, el, 0.62, 0.84, (0.092, 0.088), "Cloth", "uarm", folds=1, h=0.006, name="sleeve_hem")
    F.vambrace(s, r=(0.092, 0.084, 0.077, 0.071), start=0.02, end=0.78, crest=0.0, notch=0.0, trims=(("Gold", 0.0230, 0.0095), ("Gold", 0.0210, 0.0100)), mat="Plate")
    _, _, fa, o, side = F.forearm_frame(s)
    L_ = np.linalg.norm(wr - el)
    for g in range(-150, 180, 60):
        d = o * math.cos(D(g)) + side * math.sin(D(g))
        F.add("bracer_stud", "farm", "Gold", *dome(el + fa * L_ * 0.42 + d * 0.0820, d, 0.0135, 0.0105, 9, 2), side=TAG[s])
    F.big_fist(s, 1.16, grip=0.0225, tris=1000)

# ---------------------------------------------------------------- hips and legs
F.trousers("Dark", hip_r=(0.148, 0.070, 0.128), r=(0.078, 0.078, 0.076, 0.066), tris=850, folds=0.0045)
for s in (1, -1):
    F.tasset("skirt", s, 0.450, lambda u: 0.302 + 0.014 * np.cos(np.pi * u), 18, 128, r=(0.158, 0.156), flare=0.15, off=0.030, mat="Cloth", trim=("Gold", "b", 0.0165, 0.0050), nu=12, nv=4)
    F.tasset("hip", s, 0.486, lambda u: 0.402 - 0.004 * np.cos(np.pi * u), 21, 122, r=(0.160, 0.158), flare=0.18, off=0.036, mat="Plate", trim=("Gold", "lbr", 0.0155, 0.0055), nu=12, nv=3)
    F.leg_ring("boot_top", s, "Gold", ((0.074, 0.212), (0.090, 0.215), (0.097, 0.210), (0.097, 0.194), (0.090, 0.188), (0.076, 0.190)))
    F.leg_ring("boot_shaft", s, "Plate", ((0.086, 0.196), (0.088, 0.150), (0.086, 0.105)), region="shin", count=20)
    F.stomper(s, mat="Plate", toe="Steel", sole="Plate", rivet_mat="Gold", rivets=(28, 152), strap=False, tint=(0.80, 0.80))
F.tabard(0.482, 0.214, half=(0.047, 0.064), z=((0.21, 0.34, 0.48), (0.202, 0.202, 0.186)), point=0.034, mat="Cloth", trim=("Gold", 0.0150, 0.0050), nv=8)

# ---------------------------------------------------------------- cape
# Red cloth flat on the back: a raised elbow pushes the cape aside, and the cuirass must not show there.
F.trunk_plate("cape_lining", 0.470, 0.790, 112, 248, mat="Cloth", off=0.007, nu=13, nv=5, thick=0.004)
F.cape(mat="Cloth", width=(0.124, 0.164, 0.215), wrap=(66, 84, 94), depth=(0.056, 0.096, 0.125), z=(-0.095, -0.092, -0.095), top=0.780, hem=0.165, folds=6, fold=0.034, wave=0.016, nu=29, nv=8, trim=("Gold", "b", 0.0240, 0.0050), shade=0.35)

# ---------------------------------------------------------------- axe (the drawn shaft is lengthened so that both hands find room)
F.grip(-0.440, 0.128, r=0.0240, mat="Wrap", pitch=0.036, sides=10, groove=0.0030, rows=40)
F.lathe("pommel", "Plate", [(0.0004, -0.500), (0.0220, -0.494), (0.0330, -0.480), (0.0360, -0.464), (0.0330, -0.448), (0.0240, -0.436)], 14, squash=0.80)
F.lathe("axe_collar", "Steel", [(0.0230, 0.118), (0.0400, 0.118), (0.0430, 0.124), (0.0400, 0.130), (0.0390, 0.152), (0.0420, 0.158), (0.0400, 0.166), (0.0230, 0.168)], 14)
W = F.bones["weapon"][1]
for s in (1, -1):
    n = W[:, 0] * s
    F.add("pommel_boss", "weapon", "Gold", *dome(F.wp((0.0255 * s, -0.466, 0)), n, 0.0190, 0.0130, 12, 3))
for d in range(6):
    n = W @ v3(math.cos(D(60 * d)), 0, math.sin(D(60 * d)))
    F.add("collar_rivet", "weapon", "Gold", *dome(F.wp((0, 0.141, 0)) + n * 0.0385, n, 0.0085, 0.0065, 8, 2))
k = lambda px, py: (0.392 - (py - 20) * 0.00070, (1345 - px) * 0.00070)
EDGE = [k(*q) for q in ((1450, 22), (1330, 42), (1232, 125), (1178, 235), (1166, 330), (1184, 403))]
BACK = [k(*q) for q in ((1446, 26), (1330, 78), (1262, 155), (1222, 250), (1212, 325), (1187, 398))]
SPINE = [k(*q) for q in ((1440, 32), (1398, 75), (1385, 120), (1402, 158), (1445, 180), (1445, 210), (1402, 238), (1380, 285), (1376, 336), (1300, 336), (1296, 300), (1262, 292), (1222, 325), (1190, 396))]
body = np.concatenate([spline(np.array(BACK), np.linspace(0, 1, 13)), np.array(SPINE)[::-1]])
F.flat_blade("axe", "Plate", body, 0.0125, border=("Steel", 0.0085, 0.0030), runs=[(18, 26)])
F.crescent(EDGE, BACK, [(a + 0.002 * (0.24 - a), b * 0.97 - 0.004) for a, b in BACK], thick=(0.0120, 0.0135, 0.0085, 0.0003), mats=("Steel", "Steel"), rows=17, name="axe_bevel")
F.block("axe_horn", "Steel", k(0, 212)[0], k(0, 178)[0], k(1470, 0)[1], k(1440, 0)[1], 0.0140, 0.003, chamfer=0.10)
F.save()
