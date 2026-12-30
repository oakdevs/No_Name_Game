"""Krex: teal dragonling with an orange crest and swept horns, scale mail under crossed straps, spiked shoulders, teal cape, silver lance and round shield."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_dragon import claws, dragon_head, fin, plain_neck, scales, throat, whole
from parts_finery import strap
from parts_poles import outline_blade
from parts_props import stand_collar, turned_piece

SKELETON = {
    "hip": (0.090, 0.490, 0.000), "knee": (0.112, 0.288, 0.008), "ankle": (0.134, 0.122, -0.006),
    "shoulder": (0.154, 0.748, -0.012), "neck": (0, 0.932, -0.030), "waist": 0.550,
    "elbow_r": (-0.222, 0.606, -0.022), "hand_r": (-0.288, 0.440, 0.022),
    "elbow": (0.214, 0.606, -0.030), "hand": (0.240, 0.552, 0.118),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.660, "base": 0.440},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.078, "held": -0.010},
    "cape": [(0.112, 0.770, -0.090), (0.166, 0.540, -0.128), (0.262, 0.190, -0.130)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.530, 0.120), (0, 0.44, 0.140), (0, 0.350, 0.148)]),
               "ribbon0": ("weapon", 4, [(-0.288, 0.482, 0.438), (-0.272, 0.462, 0.350), (-0.262, 0.450, 0.255)])},
}
F = Fighter("krex", SKELETON, {
    "Skin": painted("krex_face.png", 0.58, faces=4), "Hair": painted("krex_hair.png", 0.50, 0.18),
    "Dark": metal("#4b4b59", 0.38, 0.45), "Scale": metal("#686876", 0.36, 0.45), "Gold": GOLD, "Steel": metal("#dcd8e2", 0.24, 0.7),
    "Ivory": matte("#efdcc4", 0.45), "Belly": matte("#9cc49a", 0.62), "Cloak": matte("#0b7e8a", 0.80), "Shirt": matte("#32313e", 0.82), "Collar": matte("#2b2c38", 0.6),
    "Leather": matte("#6b3f2b", 0.60), "Boot": matte("#6b4030", 0.58), "Sole": matte("#4c2c22", 0.75), "Wood": matte("#a9603a", 0.55), "Ribbon": matte("#f2741f", 0.70), "Turquoise": metal("#19a5a5", 0.16, 0.2, glow=0.25), "Shield": metal("#17455f", 0.40, 0.35), "Grip": matte("#8a4c30", 0.65),
})
# ---------------------------------------------------------------- head
from head_krex import build_head
build_head(F, F.head(scale=1.36))

# ---------------------------------------------------------------- trunk
F.trunk([(0.440, 0.112, 0.100, 0.090), (0.530, 0.104, 0.098, 0.086), (0.610, 0.114, 0.108, 0.090), (0.685, 0.128, 0.116, 0.098), (0.745, 0.120, 0.098, 0.092), (0.795, 0.086, 0.066, 0.072)])
F.cuirass(0.515, 0.785, "Dark")
on = lambda a, y, off=0.0: F.T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), off)
rows = [(0.754 - 0.0375 * i, *((-72, 72, 6) if i % 2 else (-58, 58, 5))) for i in range(6)]
scales(F, on, rows, (0.0295, 0.0460), tone=(1.0, 0.92))
for s, off in ((1, 0.0100), (-1, 0.0125)):  # crossed straps
    q = spline(np.array([(-46 * s, .772), (-24 * s, .724), (0, .676), (30 * s, .622), (62 * s, .570)], float), np.linspace(0, 1, 13))
    p, n = on(q[:, 0], q[:, 1], off)
    F.add("strap", "torso", "Leather", *sweep(p, bar(0.0300, 0.0065, 0.3), n, crease=42))
    for a, y in ((-36 * s, .749),):
        p, n = (v[0] for v in on([a], [y], off + 0.005))
        F.add("strap_stud", "torso", "Gold", *dome(p, n, 0.0100, 0.0080, 10, 3))
p, n = (v[0] for v in on([0], [0.678], 0.0165))
turned_piece(F, "clasp", "torso", "Gold", [(0.0190, -0.004), (0.0200, 0.003), (0.0165, 0.0075), (0.0130, 0.0060)], p, n, 16)
F.add("clasp_gem", "torso", "Turquoise", *dome(p + n * 0.002, n, 0.0135, 0.0100, 12, 4))
for a, y, ln, r in ((-13, .690, .050, .0100), (0, .662, .064, .0115), (13, .690, .050, .0100)):
    p, n = (v[0] for v in on([a], [y], 0.0170))
    if a:
        F.add("strap_stud", "torso", "Gold", *dome(p, n, 0.0115, 0.0100, 10, 3))
    q = unit(v3(math.sin(D(a)) * 0.25, -1, 0.10))
    c = p + n * 0.003 + q * np.array([0.004, 0.018, 0.034, 0.050, 0.064])[:, None] * (ln / 0.064)
    F.add("tooth", "torso", "Ivory", *sweep(c, round_profile(7), n, scale=np.array([0.55, 0.95, 1.0, 0.62, 0.04]) * r, crease=60))
F.trunk_band("belt", lambda a: 0.538 - 0.030 * np.clip(1 - np.abs(a) / 26, 0, 1), -180, 180, "Leather", 0.0340, 0.0075, off=0.0110, n=45, closed=True)
for a in (-34, 34):
    p, n = (v[0] for v in on([a], [0.538], 0.0165))
    F.add("belt_loop", "torso", "Gold", *sweep(np.array([p + v3(0, 0.024, 0), p, p - v3(0, 0.024, 0)]), bar(0.0150, 0.0065, 0.35), n, crease=42))

# ---------------------------------------------------------------- collar and cape
stand_collar(F, 0.744, 0.846, (0.086, 0.082), (0.086, 0.084), -0.030, open_=1, open_top=26, mat="Collar", trim=("Gold", 0.0145, 0.0062), notch=0.026, back_up=0.010)
F.cape(mat="Cloak", width=(0.118, 0.184, 0.272), wrap=(62, 88, 104), depth=(0.040, 0.092, 0.170), z=(-0.072, -0.082, -0.092), hem=0.176, top=0.776, folds=5, fold=0.038, wave=-0.022, nu=27, nv=9)
F.cowl([
    cloth_roll(0.108, 0.098, 0.806, front=0.010, back=0.018, r=0.018, z=-0.034),
    cloth_roll(0.138, 0.112, 0.796, front=0.030, back=0.050, r=0.0220, r_front=0.012, z=-0.034),
    cloth_roll(0.146, 0.120, 0.776, front=0.028, back=0.092, point=0.35, r=0.0210, r_front=0.008, r_back=0.028, z=-0.040),
    cloth_roll(0.138, 0.126, 0.752, front=0.010, back=0.128, point=0.45, r=0.0150, r_front=0.004, r_back=0.026, z=-0.048),
], base=(0.112, 0.022, 0.066), base_y=0.772, blend=0.008, tris=1500, extra=lambda p, d: carve(d, ball(p, (0, 0.800, 0.095), (0.080, 0.120, 0.105)), 0.010))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.066, -0.006), (0.086, -0.036), (0.098, -0.070)], (-134, 134), region="lame", nv=4, mat="Dark", trim=("Gold", "lbr", 0.0150, 0.0060))
    F.shoulder_plate("pauldron", s, [(0.001, 0.046), (0.044, 0.041), (0.077, 0.018), (0.094, -0.024)], (-138, 138), closed=True, mat="Dark", dip=lambda a: -0.020 * np.clip(1 - np.abs(np.abs(a) - 62) / 40, 0, 1), trim=("Gold", "b", 0.0165, 0.0064), rivets=[(0.72, 0.62, 0.0105), (0.28, 0.62, 0.0105)])
    a0 = F.j("uarm_" + TAG[s]) + v3(0.030 * s, 0.036, 0)
    way = unit(v3(0.10 * s, 1, 0))
    c = a0 + way * np.array([0, 0.030, 0.062, 0.088, 0.104])[:, None] + v3(-0.018 * s, 0, 0) * (np.linspace(0, 1, 5) ** 2)[:, None]
    F.add("spike", "pauldron", "Ivory", *sweep(c, round_profile(9), scale=np.array([1.0, 0.76, 0.46, 0.20, 0.02]) * 0.0270, crease=50), side=TAG[s])
    F.arm(s, "Skin", r=(0.046, 0.046, 0.043, 0.036), to=0.66, tris=320, uv=0.004)
    F.vambrace(s, r=(0.060, 0.049, 0.043, 0.049), crest=0.030, mat="Dark", trims=(("Gold", 0.0190, 0.0070), ("Gold", 0.0175, 0.0070)), rivets=[(28, 0.30, 0.0115), (-10, 0.66, 0.0115)])
    F.fist(s, "Skin", 1.08, uv=0.004, tris=960, tint=(0.62, 0.70, 0.70))
    claws(F, s, scale=1.08)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.112, 0.064, 0.094), r=(0.066, 0.078, 0.072, 0.052), folds=0.005, tris=820)
for s in (1, -1):
    low = lambda u: 0.402 - 0.012 * np.sin(np.pi * u) + 0.018 * np.clip(1 - u / 0.2, 0, 1)
    F.tasset("tasset", s, 0.532, low, 20, 158, r=(0.108, 0.094), flare=0.56, off=0.012, back=True, mat="Dark", nu=15, nv=5, trim=("Gold", "lb", 0.0170, 0.0064))
    cone = lambda a, y, off=0.0: (np.stack([(0.108 + (0.532 - y) * 0.56 + 0.019 + off) * np.sin(np.radians(a)), y, (0.094 + (0.532 - y) * 0.56 + 0.019 + off) * np.cos(np.radians(a))], -1), unit(np.stack([np.sin(np.radians(a)), 0 * y + 0.42, np.cos(np.radians(a))], -1)))
    scales(F, cone, [(0.518, *sorted((38 * s, 136 * s)), 5), (0.488, *sorted((34 * s, 142 * s)), 6), (0.458, *sorted((42 * s, 134 * s)), 5)], (0.0270, 0.0360), region="tasset", side=TAG[s], lift=0.0090)
    kn, an = F.j("shin_" + TAG[s]), F.j("foot_" + TAG[s])
    F.boot(s, (1.30, 1.10, 1.08), toe="Boot", shaft=0.0)
    F.greave(s, top=-0.040, dip=0.0, bottom=0.016, r=(0.066, 0.064, 0.061, 0.058, 0.060), mat="Boot", trims=(("Boot", 0.0200, 0.0050), ("Gold", 0.0190, 0.0078)), keel=0.0, rows=5)
    for a in (-34, 34):
        y = 0.196
        f = (y - an[1]) / (kn[1] - an[1])
        c = an + (kn - an) * f + v3(math.sin(D(a)), 0, math.cos(D(a))) * 0.0660
        F.add("boot_stud", "shin", "Gold", *dome(c, (math.sin(D(a)), 0, math.cos(D(a))), 0.0125, 0.0100, 12, 3), side=TAG[s])
G = F.tabard(0.524, 0.352, half=(0.036, 0.062), z=([0.53, 0.45, 0.40, 0.34], [0.106, 0.134, 0.146, 0.152]), mat="Dark", trim=("Gold", 0.0165, 0.0060), gem=None, point=0.046, nv=9)
front = lambda a, y, off=0.0: (np.stack([np.asarray(a, float) * 0.001, y, np.interp(y, [0.34, 0.40, 0.45, 0.53], [0.152, 0.146, 0.134, 0.106]) + 0.0080 + off], -1), np.broadcast_to(unit(v3(0, 0.2, 1)), (len(np.atleast_1d(a)), 3)))
scales(F, front, [(0.500, -16, 16, 2), (0.472, 0, 0, 1), (0.444, -21, 21, 2), (0.414, 0, 0, 1)], (0.0200, 0.0360), region="dyn:tabard0", share=lambda P: np.clip((0.530 - P[..., 1]) / 0.18, 0, 1))

# ---------------------------------------------------------------- lance and shield
F.lathe("shaft", "Wood", [(0.0150, y) for y in np.linspace(-0.425, 0.440, 5)], 12)
F.lathe("butt", "Gold", [(0.0004, -0.442), (0.0140, -0.440), (0.0190, -0.432), (0.0190, -0.418), (0.0215, -0.414), (0.0215, -0.396), (0.0150, -0.393)], 12, crease=35)
for y, r in ((0.446, 0.0270), (0.398, 0.0235)):
    F.lathe("socket", "Gold", [(0.0150, y - 0.013), (r, y - 0.011), (r, y + 0.011), (0.0150, y + 0.013)], 12, crease=35)
F.lathe("knot", "Ribbon", [(0.0150, 0.408), (0.0225, 0.412), (0.0245, 0.421), (0.0225, 0.430), (0.0150, 0.434)], 10, crease=70)
edge = [(0.660, 0.0), (0.606, 0.0110), (0.552, 0.0225), (0.500, 0.0340), (0.458, 0.0440), (0.470, 0.0190), (0.452, 0.0140)]
line = [(0.640, 0.0), (0.594, 0.0045), (0.545, 0.0100), (0.500, 0.0150), (0.468, 0.0190), (0.474, 0.0120), (0.452, 0.0090)]
outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Steel", "Steel"), (0.0105, 0.0190))
k0 = F.wp((0, 0.420, 0))
wy = F.bones["weapon"][1][:, 1]
for side_, ln, lead in ((1, 1.0, 0.012), (-0.55, 0.80, -0.014)):  # two tails that trail back along the shaft
    t = np.linspace(0, 1, 9)
    c = np.array([F.wp((0.016 * side_ + 0.034 * side_ * q + lead * math.sin(q * 6.0), 0.418 - 0.185 * ln * q, -0.014 - 0.040 * math.sin(q * 2.2) - lead * math.sin(q * 5.0))) for q in t])
    half = np.interp(t, [0, 0.25, 0.8, 1], [0.006, 0.0150, 0.0190, 0.0170])
    x = unit(F.bones["weapon"][1] @ v3(0.55 * side_, 0.12, -0.83))
    G = np.stack([c + x * (half * q)[:, None] for q in (-1, 0, 1)], 1)
    G[-1, 1] += wy * 0.016  # swallowtail
    P, N = sheet(G, 0.0035, crease=75)
    F.add("ribbon", "dyn:ribbon0", "Ribbon", P, N, share=np.clip(((k0 - P) @ wy) / 0.18, 0, 1))
F.round_shield(0.172, 0.078, 0.034, "Shield", ("Gold", 0.0300, 0.0100), boss=("Gold", 0.064, 0.040), studs=[(0.156, 8, 0.0085, 0)], back="Dark")
F.save()
