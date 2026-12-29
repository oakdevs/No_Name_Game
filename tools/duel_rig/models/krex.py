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
FACE = ((0.7760, 0.0120), (0.7800, 0.0220), (0.7840, 0.0300), (0.7920, 0.0390), (0.8000, 0.0475), (0.8160, 0.0585), (0.8320, 0.0670), (0.8440, 0.0740), (0.8570, 0.0780), (0.8700, 0.0765), (0.8790, 0.0705), (0.8900, 0.0690), (0.9050, 0.0705), (0.9150, 0.0630), (0.9210, 0.0480))
H = dragon_head(F, 1.36, sections=((-0.030, 0.064, 0.890, 0.800), (0.000, 0.0710, 0.884, 0.784), (0.030, 0.0695, 0.876, 0.778), (0.060, 0.0620, 0.8690, 0.7755), (0.085, 0.0520, 0.8640, 0.7755), (0.108, 0.0420, 0.8580, 0.778), (0.130, 0.0310, 0.8500, 0.782)), bridge=(((0, 0.896, 0.040), 0.0120), ((0, 0.878, 0.062), 0.0110), ((0, 0.858, 0.092), 0.0100)),
                skull=((0, 0.878, -0.012), (0.0680, 0.043, 0.054)), brow=(((0.013, 0.884, 0.058), 0.0080), ((0.030, 0.902, 0.046), 0.0125), ((0.052, 0.910, 0.026), 0.0125), ((0.066, 0.898, 0.002), 0.0085)),
                cheek=((0.058, 0.857, -0.002), (0.0205, 0.0230, 0.0300)), nostril=((0.0240, 0.8460, 0.1050), (0.0140, 0.0110, 0.0190)), neck=(((0, 0.690, -0.040), 0.054), ((0, 0.800, -0.032), 0.050), ((0, 0.850, -0.022), 0.048)))
# Beside the temples the drawing shows the crest; in the hurt face the brows drop outside and it shows above them as well.
TEMPLES = [[(x * s, y) for x, y in ((0.0695, 0.900), (0.0695, 0.877), (0.090, 0.877), (0.090, 0.900))] for s in (1, -1)]
OVER_BROWS = [[(x * s, y) for x, y in ((0.026, 0.9180), (0.046, 0.9085), (0.058, 0.8980), (0.0660, 0.8890), (0.0690, 0.8780), (0.095, 0.8740), (0.095, 0.970), (0.026, 0.970))] for s in (1, -1)]
drawn_face(H, "krex_face.png", "faces_krex.png", marks=(196, 362, 490), outline=FACE, hide=TEMPLES + [[(0, 0.886), (-0.030, 0.9110), (-0.048, 0.9170), (-0.085, 0.9170), (-0.085, 0.970), (0.085, 0.970), (0.085, 0.9170), (0.048, 0.9170), (0.030, 0.9110)]], only={"hurt": OVER_BROWS}, rows=421, keep=[whole(FACE)], hold=0.0, rose=0.0, flat=0.25, gain=0.88)
plain_neck(F.picture("krex_face.png"))
H.build(3000)
throat(H, "Belly", None, (0.690, 0.792), rows=4)
O1, O2 = ("#d94a06", "#f66c10", "#ffa038", "#fd821c"), ("#cf4406", "#ee600c", "#ff942e", "#f77614")
ribbons(F.picture("krex_hair.png"), [O1, O2, O1, O2, O1, O2, ("#c04206", "#e2600e", "#fb8e2c", "#ee761a"), O1], dark=0.30)
X = lambda c, r, z: ((c - 196) * 0.000805, 0.879 + (362 - r) * 0.000805, z)
fin(H, [X(196, 336, .052), X(168, 296, .034), X(176, 246, .012), X(192, 212, .002), X(180, 188, .010), X(155, 173, .024)], .0220, strip=0, h=.95, belly=.36, steps=12)
fin(H, [X(199, 336, .050), X(212, 294, .022), X(236, 248, -.012), X(243, 218, -.026), X(230, 194, -.024), X(206, 179, -.012)], .0220, strip=1, h=.95, belly=.36, steps=12)
fin(H, [(0, .905, -.030), (0, .945, -.046), (0, .978, -.058), (0, 1.004, -.050)], .0230, strip=2, face=(0, .2, -1), h=.55)
for s in (1, -1):
    m = lambda x, y, z: (x * s, y, z)
    fin(H, [m(.040, .908, -.014), m(.062, .920, -.046), m(.087, .938, -.078), m(.100, .960, -.112)], .0260, strip=1, face=(.45 * s, -.45, .75), h=.42)
    fin(H, [m(.052, .872, -.030), m(.078, .884, -.064), m(.102, .898, -.096), m(.120, .920, -.124)], .0250, strip=2, face=(.55 * s, -.35, .75), h=.42)
    fin(H, [m(.050, .840, -.040), m(.078, .848, -.072), m(.106, .846, -.102), m(.126, .838, -.124)], .0205, strip=0, face=(.6 * s, .10, .75), h=.42)
    fin(H, [m(.042, .812, -.048), m(.066, .814, -.076), m(.088, .804, -.098), m(.102, .790, -.110)], .0175, strip=3, face=(.6 * s, .20, .75), h=.42)
    fin(H, [m(.036, .786, -.052), m(.054, .786, -.074), m(.070, .777, -.088), m(.080, .765, -.094)], .0145, strip=6, face=(.6 * s, .25, .75), h=.42)
    # Down the back: wings that meet in a point.
    fin(H, [m(-.002, .838, -.074), m(.014, .868, -.074), m(.036, .890, -.070), m(.066, .902, -.070)], .0190, strip=4, face=(.30 * s, .25, -1), h=.40, root=.25)
    fin(H, [m(-.002, .800, -.090), m(.014, .826, -.086), m(.034, .842, -.080), m(.060, .842, -.076)], .0170, strip=5, face=(.30 * s, .10, -1), h=.40, root=.25)
    fin(H, [m(-.002, .772, -.098), m(.012, .794, -.094), m(.024, .806, -.088), m(.036, .812, -.080)], .0140, strip=6, face=(.30 * s, .10, -1), h=.40, root=.25)
    H.horn([m(.036, .915, -.036), m(.056, .952, -.066), m(.080, .984, -.104), m(.108, 1.001, -.138), m(.142, .998, -.168)], 0.0210, "Ivory", sides=10, steps=13, dark=0.80)
fin(H, [(0, .930, -.052), (0, .900, -.064), (0, .872, -.074), (0, .850, -.078)], .0230, strip=0, face=(0, .2, -1), h=.40, root=.4)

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
