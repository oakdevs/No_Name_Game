"""Sentinel Kael: young knight with a white lock in dark hair and yellow eyes, blue scarf and cape with a star brooch, dark plate with golden lines, sword with a dark fuller, silver and blue star shield."""
from parts import *
from parts_cloth import diamond
from parts_finery import star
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
from head_trial_sentinel import build_head
build_head(F, F.head(scale=0.87))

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
# At most 13 materials on a fighter: soles and grip share the boots' finish, their own colour goes into the tint of the corners.
full = np.array(F.M.materials["Boot"]["color"][:3])
for part in F.M.parts:
    if part["mat"] in ("Sole", "Grip"):
        tint = np.array(F.M.materials[part["mat"]]["color"][:3]) / full
        part["col"] = (np.ones_like(part["P"]) if part["col"] is None else part["col"]) * tint.astype(np.float32)
        part["mat"] = "Boot"
F.save()
