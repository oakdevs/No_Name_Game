"""Dolgrim, the siege engineer: dwarf with a flat cap and a lens, black beard in two copper clasps, studded purple coat, quiver with bolts and a rule, crossbow with a windlass."""
import os

from face_drawn import drawn_face, gaussian
from hair_paint import ribbons
from parts import *
from parts_beard import Traced
from parts_bow import arrow, quiver
from parts_crossbow import brick, crossbow_table, siege_crossbow
from parts_curls import curl
from parts_finery import buckle, strap
from parts_man import man
from parts_props import ring, stand_collar, turned_piece

S = 1.70
NECK = v3(0, 0.569, -0.100)
W = lambda *p: tuple(NECK + (v3(*p) - v3(0, 0.801, -0.042)) * S)
SKELETON = {
    "skirt": {"follow": 1.0},
    "hip": (0.088, 0.330, 0.000), "knee": (0.120, 0.205, 0.012), "ankle": (0.138, 0.088, -0.014),
    "shoulder": (0.150, 0.535, -0.010), "elbow": (0.232, 0.425, -0.020), "hand": (0.272, 0.272, 0.030),
    "neck": tuple(NECK), "waist": 0.390,
    "weapon": crossbow_table(0.452, 0.330, 0.155),
    "chains": {f"hairbraid{i}": ("head", 3, [W(0.048 * s, 0.742, 0.118), W(0.048 * s, 0.700, 0.124), W(0.048 * s, 0.630, 0.116)]) for i, s in ((0, 1), (1, -1))},
}
F = Fighter("dolgrim", SKELETON, {
    "Skin": painted("dolgrim_face.png", 0.60, faces=4), "Hair": painted("dolgrim_hair.png", 0.62, 0.08), "Beard": painted("dolgrim_beard.png", 0.78, 0.12), "BeardFront": painted("dolgrim_mass.png", 0.60),
    "Coat": matte("#5a4a58", 0.80), "Under": matte("#4a3c48", 0.82), "Hem": matte("#b89c8c", 0.80), "Cap": matte("#645a28", 0.88), "CapDark": matte("#524a1f", 0.88), "Sign": matte("#c89a56", 0.84), "Dark": matte("#2b2327", 0.8),
    "Leather": matte("#7a4328", 0.62), "Glove": matte("#6d3b27", 0.64), "Boot": matte("#6c3c28", 0.60), "Sole": matte("#3a2b2c", 0.72), "Trousers": matte("#3c2a25", 0.84),
    "Gold": metal("#eda22c", 0.34, 0.35), "Copper": metal("#e0763a", 0.30, 0.50), "Iron": metal("#8d858f", 0.42, 0.55), "Rivet": metal("#b9b0b8", 0.32, 0.60), "Glass": matte("#9aa0b4", 0.14), "Shine": matte("#e6e4ee", 0.2),
    "Wood": matte("#a85f2c", 0.55), "Rail": matte("#bf7236", 0.52), "Wrap": matte("#4a2c24", 0.66), "Rope": matte("#dca658", 0.80), "Rule": matte("#e0a23a", 0.50),
})
from head_dolgrim import build_head

build_head(F, F.head(scale=S))

# ---------------------------------------------------------------- coat
LEVELS = [(0.330, 0.170, 0.150, 0.140), (0.392, 0.160, 0.140, 0.130), (0.460, 0.166, 0.142, 0.134), (0.525, 0.162, 0.124, 0.130), (0.575, 0.132, 0.096, 0.112), (0.615, 0.090, 0.070, 0.080)]
F.trunk(LEVELS, power=2.2)
F.cuirass(0.360, 0.610, "Coat", rows=8, count=30)
for s in (1, -1):
    F.skirt("coat", 0.398, 0.165, (0.163, 0.143), (0.2137, 0.186), "Coat", folds=5, fold=0.0050, a0=17 if s > 0 else -170, a1=170 if s > 0 else -17, trim=("Hem", "lbr", 0.0290, 0.0075), nu=23, nv=6, thick=0.007)
F.skirt("under", 0.392, 0.178, (0.152, 0.132), (0.186, 0.160), "Under", folds=3, fold=0.002, a0=-34, a1=34, nu=9, nv=4)
F.skirt("under", 0.392, 0.190, (0.152, 0.132), (0.180, 0.150), "Dark", folds=3, fold=0.002, a0=150, a1=210, nu=7, nv=3)


def wall(x, y, back=False, off=0.0):
    """Point and normal of the coat at x and height, front or back."""
    def size(q):
        k = np.clip((0.398 - q) / 0.233, 0, 1)
        L_ = np.array(LEVELS)
        a_, f_, b_ = (np.interp(q, L_[:, 0], L_[:, j]) for j in (1, 2, 3))
        return (a_, b_ if back else f_) if q > 0.398 else (0.165 + 0.049 * k, 0.145 + 0.042 * k)
    a_, b_ = size(y)
    z = b_ * max(0.0, 1 - (abs(x) / a_) ** 2.2) ** (1 / 2.2)
    n = unit(v3(x / a_ ** 2, 0.12 if y < 0.40 else 0.0, z / b_ ** 2))
    p = v3(x, y, z) + n * off
    return (p * [1, 1, -1], n * [1, 1, -1]) if back else (p, n)


for y, m, h in ((0.420, "Iron", 0.0165), (0.348, "Iron", 0.0165), (0.268, "Iron", 0.0180)):
    p, n = wall(0.0, y, off=0.004)
    brick(F, "coat_clasp", "torso" if y > 0.40 else "robe", m, p + v3(0, 0, -0.002), (0.0460, h, 0.0065), 0.004)
    for s in (1, -1):
        F.add("coat_rivet", "torso" if y > 0.40 else "robe", "Rivet", *dome(p + v3(0.030 * s, 0, 0.004), v3(0, 0, 1), 0.0125, 0.0085, 10, 3))
for y0, y1, reg in ((0.505, 0.400, "torso"), (0.395, 0.182, "robe")):
    pts = [wall(0, y, off=0.003 if y > 0.398 else -0.008) for y in np.linspace(y0, y1, 6)]
    F.add("coat_strip", reg, "Hem", *sweep(np.array([p for p, _ in pts]), bar(0.0200, 0.0050, 0.3), v3(0, 0, 1), crease=42))
F.trunk_band("belt", 0.396, 14, 346, "Leather", 0.0320, 0.0080, 0.0070, 30)
for back in (False, True):
    for x in ((-0.182, -0.112, 0.112, 0.182) if not back else (-0.165, -0.095, 0.095, 0.165)):
        p, n = wall(x, 0.218, back, 0.005)
        F.add("hem_rivet", "robe", "Rivet", *dome(p, n, 0.0125, 0.0090, 10, 3))
for x in (0.042, -0.012):
    p, n = wall(x, 0.485, True, 0.002)
    F.add("back_rivet", "torso", "Rivet", *dome(p, n, 0.0120, 0.0085, 10, 3))
stand_collar(F, 0.520, 0.618, (0.150, 0.112), (0.205, 0.150), -0.020, open_=38, open_top=58, mat="Coat", trim=("Hem", 0.0200, 0.0080), notch=0.050, back_up=0.042, thick=0.010)

# ---------------------------------------------------------------- strap, quiver, rule
for back, way in ((False, ((0.140, 0.560), (0.100, 0.490), (0.055, 0.440), (0.006, 0.398), (-0.075, 0.322), (-0.160, 0.236))), (True, ((0.140, 0.560), (0.090, 0.490), (0.020, 0.420), (-0.040, 0.350), (-0.080, 0.285)))):
    for part, reg in ((way[:4 if not back else 3], "torso"), (way[3 if not back else 2:], "robe")):
        pts = [wall(x, y, back, 0.013 if y > 0.40 else 0.016) for x, y in part]
        strap(F, [p for p, _ in pts], [n for _, n in pts], 0.034, 0.0085, "Leather", region=reg)
p, n = wall(0.006, 0.398, off=0.030)
buckle(F, p, n, unit(v3(0.72, 0.70, 0)), (0.0310, 0.0310), wire=0.0135, ao=0.25)
p, n = wall(0.020, 0.420, True, 0.020)
buckle(F, p, n, unit(v3(0.72, 0.70, 0)), (0.0300, 0.0300), wire=0.0125)
LOW, HIGH = v3(-0.112, 0.440, -0.190), v3(-0.182, 0.590, -0.200)


def bolts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for u, v, h in ((-0.022, 0.006, 0.030), (0.000, -0.016, 0.046), (0.024, 0.004, 0.036)):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 3)
        arrow(add, o - w * 0.030, w, x, h + 0.030, shaft_=("Leather", 0.0085), fletch=(), ring=None, head=("Rivet", 0.062, 0.0185), sides=6)


quiver(F, LOW, HIGH, (0.0390, 0.0520), "Leather", trim="Leather", bands=(0.82, 1.0), arrows=(bolts,), out=(-0.3, 0, -1), inside="Dark")
d = unit(HIGH - LOW)
n = unit(v3(-0.2, 0, -1) - d * (v3(-0.2, 0, -1) @ d))
R3 = np.stack([np.cross(d, n), d, n], 1)
c = HIGH + v3(0.040, 0.070, -0.004)
brick(F, "rule", "chest", "Rule", c, (0.0190, 0.1050, 0.0075), 0.003, R3)
for sd in (1, -1):
    for i in range(7):
        k = 0.0150 if i % 3 == 0 else 0.0090
        brick(F, "rule_mark", "chest", "Leather", c + R3 @ v3(0.0165 - k * 0.5, -0.030 + i * 0.0160, 0.0078 * sd), (k * 0.5, 0.0014, 0.0008), 0.0003, R3)
    F.add("rule_rivet", "chest", "Leather", *dome(c + R3 @ v3(0, 0.088, 0.0074 * sd), n * sd, 0.0060, 0.0030, 8, 2))
brick(F, "rule_end", "chest", "Gold", c + d * 0.098, (0.0205, 0.0100, 0.0090), 0.003, R3)

# ---------------------------------------------------------------- arms: two wide tiers with pale hems
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)

    def tier(name, reg, rows, trim=0.0230):
        G = []
        for c_, dr, r_, q_ in rows:
            d_ = unit(v3(*dr) * [s, 1, 1])
            x_ = unit(np.cross(d_, v3(0, 0, 1)))
            z_ = np.cross(x_, d_)
            g = np.linspace(0, 2 * np.pi, 24, endpoint=False)
            G.append(v3(*c_) * [s, 1, 1] + (x_ * np.cos(g)[:, None] + z_ * np.sin(g)[:, None] * q_) * r_)
        G = np.array(G)
        F.tube(name, reg, "Coat", G, inside=0, trims=((-1, "Hem", trim, 0.0085),), side=t)
        F.tube(name + "_in", reg, "Dark", np.array([G[-1], G[-1] * 0.3 + G[-1].mean(0) * 0.7 + (G[-2].mean(0) - G[-1].mean(0)) * 0.3]) * 1.0, side=t)
        ax_ = G.mean(1)
        for a_ in (-62, -8, 48) if name == "shoulder_cape" else (-70, -22, 26, 74):
            f_ = unit(v3(s, 0.25, 0) * math.cos(D(a_)) + v3(0, 0, 1) * math.sin(D(a_)))
            m_ = ax_[-2] * 0.62 + ax_[-1] * 0.38
            ring_ = G[-2] * 0.62 + G[-1] * 0.38
            k_ = np.argmax(unit(ring_ - m_) @ f_)
            nn = unit(ring_[k_] - m_)
            F.add(name + "_rivet", reg, "Rivet", *dome(ring_[k_] + nn * 0.002, nn, 0.0125, 0.0090, 10, 3), side=t)

    tier("shoulder_cape", "pauldron", [((0.096, 0.572, -0.012), (1, -0.35, 0), 0.034, 1.3), ((0.118, 0.560, -0.012), (1, -0.55, 0), 0.055, 1.28), ((0.146, 0.535, -0.012), (0.9, -0.8, 0), 0.074, 1.18), ((0.168, 0.503, -0.012), (0.7, -1, 0), 0.082, 1.14), ((0.184, 0.468, -0.012), (0.55, -1, 0), 0.086, 1.14)])
    tier("cuff", "farm", [((0.200, 0.470, -0.016), (0.62, -1, 0), 0.056, 1.10), ((0.212, 0.446, -0.018), (0.5, -1, 0), 0.066, 1.12), ((0.228, 0.405, -0.014), (0.42, -1, 0.08), 0.074, 1.14), ((0.244, 0.352, -0.004), (0.35, -1, 0.18), 0.080, 1.14)])
    F.arm(s, "Coat", r=(0.060, 0.056, 0.046, 0.042), tris=240, to=0.60)
    F.fist(s, "Glove", 1.42, grip=0.0190, tris=960, second=s > 0)
    F.vambrace(s, r=(0.050, 0.050, 0.048, 0.040), start=0.40, end=0.92, crest=0.0, notch=0.0, trims=(), mat="Glove", count=16, rows=3)

# ---------------------------------------------------------------- legs
# Thin below the coat, or the thighs come through its sides in the wide stance; only what shows under the hem is full.
F.trousers("Trousers", hip_r=(0.095, 0.050, 0.075), r=(0.034, 0.024, 0.030, 0.063), tris=560, to=0.60, folds=0.0040)
for s in (1, -1):
    # Short boots with a round toe on a thick flat sole.
    t = TAG[s]
    o = F.j("foot_" + t) * v3(1, 0, 1) + v3(0, 0, 0.012)
    m = rot((0, 1, 0), 6 * s)

    def boot(p):
        q = (p - o) @ m
        d = join(ball(q, (0, 0.046, 0.058), (0.0900, 0.0660, 0.0800)), ball(q, (0, 0.046, -0.050), (0.0820, 0.0640, 0.0720)), 0.030)
        d = join(d, bone(q, (0, 0.06, -0.030), (0, 0.118, -0.028), 0.0790, 0.0760), 0.012)
        e = np.abs(q[..., 2] - 0.030 - 0.9 * (0.105 - q[..., 1]))
        d = d - 0.0030 * smoothstep(0.010, 0.004, np.abs(q[..., 1] - 0.122)) + 0.0022 * np.exp(-(e / 0.005) ** 2) * (q[..., 1] > 0.05)
        return common(common(d, 0.030 - q[..., 1], 0.004), q[..., 1] - 0.134, 0.006)

    F.add("boot", "boot", "Boot", *field_mesh(boot, o + v3(-0.125, 0.026, -0.150), o + v3(0.125, 0.145, 0.165), 0.0058, 640), side=t)
    a = np.linspace(0, 2 * np.pi, 26, endpoint=False)
    line = np.stack([0.0980 * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.72, 0 * a, 0.1340 * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.80 + 0.004], 1)
    P = outward(grid_tris(np.array([line * [k, 1, k] + v3(0, y, 0) for k, y in ((0.0, 0.0), (0.97, 0.0), (1.0, 0.004), (1.0, 0.033), (0.97, 0.038), (0.6, 0.038))]) @ m.T + o, wrap_u=True), o + v3(0, 0.019, 0))
    P = P[np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-10]
    F.add("sole", "foot", "Sole", P, corner_normals(P, 45), side=t)
siege_crossbow(F)
# At most 13 materials on a fighter: related ones share the lightest of them, their own colour goes into the tint of the corners.
for shared, others in {"Coat": ("Under", "Dark", "Trousers", "Sole"), "Leather": ("Glove", "Boot", "Wrap"), "Rail": ("Wood",)}.items():
    full = np.array(F.M.materials[shared]["color"][:3])
    for part in F.M.parts:
        if part["mat"] in others:
            tint = np.array(F.M.materials[part["mat"]]["color"][:3]) / full
            part["col"] = (np.ones_like(part["P"]) if part["col"] is None else part["col"]) * tint.astype(np.float32)
            part["mat"] = shared
F.save()
