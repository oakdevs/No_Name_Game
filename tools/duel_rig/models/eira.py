"""Eira, the frost warden: wind-blown silver hair with an ice flower, white fur over silver plate, blue cape and tabard, crystal lance with a pennon."""
from face_drawn import drawn_face
from hair_paint import clumps, ribbons
from parts import *
from parts_finery import ball_mesh
from parts_hair import Mane
from parts_puffs import between, hook, traced
from parts_robe import collar, leave_away
from parts_tufts import tufts
from parts_woman import lady

SCALE, NECK = 0.73, v3(0, 0.915, -0.030)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (0.070, 0.555, 0.000), "knee": (0.090, 0.342, 0.008), "ankle": (0.116, 0.112, -0.012),
    "shoulder": (0.120, 0.800, -0.012), "elbow": (0.180, 0.676, -0.022), "hand": (0.246, 0.526, 0.020),
    "neck": tuple(NECK), "waist": 0.640,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.738, "base": 0.518},
    "cape": [(0.098, 0.800, -0.092), (0.146, 0.575, -0.138), (0.246, 0.200, -0.172)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.650, 0.094), (0, 0.50, 0.128), (0, 0.345, 0.134)]),
               "hair0": ("head", 5, [AT(0.050, 0.960, -0.100), AT(0.070, 0.800, -0.200), AT(0.030, 0.600, -0.255)]),
               "hair1": ("head", 5, [AT(-0.040, 0.960, -0.120), AT(-0.055, 0.780, -0.215), AT(-0.070, 0.560, -0.265)]),
               "hair3": ("head", 5, [AT(0.095, 0.930, 0.000), AT(0.110, 0.840, 0.030), AT(0.092, 0.740, 0.040)]),
               "hair4": ("head", 5, [AT(-0.100, 0.930, -0.010), AT(-0.140, 0.830, 0.010), AT(-0.125, 0.720, 0.020)])},
}
F = Fighter("eira", SKELETON, {
    "Skin": painted("eira_face.png", 0.60, 0.17, faces=4), "Hair": painted("eira_hair.png", 0.60, 0.12), "Fur": painted("eira_fur.png", 0.85, 0.06),
    "Steel": metal("#c6c1d1", 0.33), "Dark": metal("#5b5a6c", 0.40, 0.55), "Gold": GOLD, "Cloak": matte("#00387c", 0.74, glow=0.04), "Cloth": matte("#262a42", 0.80),
    "Leather": matte("#58342a", 0.60), "Shaft": matte("#10347e", 0.42), "Ice": metal("#6cbcff", 0.10, 0.15, glow=0.42), "Frost": metal("#d2efff", 0.10, 0.15, glow=0.40),
})

# ---------------------------------------------------------------- head
from head_eira import head
head(F, F.head(scale=SCALE))

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.112, 0.092, 0.092), (0.560, 0.100, 0.084, 0.084), (0.650, 0.071, 0.064, 0.062), (0.710, 0.078, 0.076, 0.069), (0.765, 0.088, 0.083, 0.076), (0.820, 0.082, 0.060, 0.068), (0.862, 0.052, 0.046, 0.048)])
F.cuirass(0.585, 0.862, "Steel", rows=9, count=30)
vee = lambda y, rise, wide=60: (lambda a: y + rise * np.abs(np.asarray(a, float)) / wide)
F.trunk_plate("chest_plate", vee(0.752, 0.050), 0.846, -62, 62, off=0.0040, thick=0.004, nu=15, nv=3)
F.trunk_band("chest_vee", vee(0.7560, 0.050), -62, 62, "Gold", 0.0230, 0.0068, 0.0030, 23)
F.trunk_plate("chest_plate", vee(0.792, 0.034, 40), 0.850, -44, 44, off=0.0070, thick=0.004, nu=13, nv=2)
F.trunk_band("chest_vee", vee(0.7940, 0.034, 40), -44, 44, "Gold", 0.0110, 0.0056, 0.0078, 17)
F.trunk_plate("chest_plate", vee(0.822, 0.028, 40), 0.856, -44, 44, off=0.0105, thick=0.004, nu=13, nv=2)
for s in (1, -1):  # seams of the plate below the breast
    for pts in (((58, .765), (44, .728), (30, .716), (24, .690), (22, .672)), ((60, .705), (44, .700), (32, .690), (27, .672))):
        q = spline(np.array(pts, float), np.linspace(0, 1, 6))
        p, n = F.T.on(q[:, 1], np.radians(q[:, 0]) * s, 0.0004)
        F.add("plate_seam", "torso", "Dark", *sweep(p, half_round(0.0040, 0.0020, 4), n))
F.belt(0.664, w=0.042, buckle=None)
c = F.T.on(np.array([0.664]), np.array([0.0]), 0.0205)[0][0]
from parts_finery import buckle  # noqa: E402
buckle(F, c, v3(0, 0, 1), v3(1, 0, 0), (0.0270, 0.0305), wire=0.0115)
G = collar(F, [(0.0520, 0.0540, 0.0500, 0.9000, -0.026), (0.0485, 0.0510, 0.0475, 0.8840, -0.024), (0.0500, 0.0540, 0.0490, 0.8680, -0.022), (0.0560, 0.0620, 0.0540, 0.8500, -0.019)], "Dark", slit=2.0, count=21, trim=("Gold", 0.0085, 0.0046))
q = np.linspace(-78, 78, 17)
p = np.stack([0.0575 * np.sin(np.radians(q)), 0.8440 + 0.022 * np.abs(q) / 78, 0.0660 * np.cos(np.radians(q)) - 0.016], -1)
F.add("collar_vee", "chest", "Gold", *sweep(p, bar(0.0120, 0.0060, 0.3), unit(p * [1, 0, 1] + [0, 0.02, 0.016])))

# Hip plates in three layers, tabard with a golden diamond.
for s in (1, -1):
    F.tasset("tasset", s, 0.648, lambda u: 0.545 - 0.032 * np.sin(np.pi * 0.62 * u) - 0.004, 26, 128, r=(0.080, 0.074), flare=0.40, off=0.006, trim=("Gold", "b", 0.0130, 0.0056), nu=10, nv=4)
    F.tasset("tasset", s, 0.650, lambda u: 0.584 - 0.018 * u, 24, 122, r=(0.080, 0.074), flare=0.40, off=0.014, trim=("Steel", "lbr", 0.0050, 0.0026), nu=9, nv=3, rivets=((0.17, 0.70, 0.0088),))
    F.tasset("tasset", s, 0.652, lambda u: 0.612 + 0.010 * np.clip(u - .25, 0, 1) - 0.010 * np.exp(-((u - .20) / .14) ** 2), 24, 104, r=(0.080, 0.074), flare=0.40, off=0.021, trim=("Steel", "lbr", 0.0050, 0.0026), nu=9, nv=2, rivets=((0.22, 0.62, 0.0088),))
F.tabard(0.652, 0.372, half=(0.0400, 0.0480), z=([0.66, 0.50, 0.34], [0.092, 0.134, 0.142]), point=0.034, mat="Cloak", trim=("Gold", 0.0120, 0.0048), gem=("Gold", 0.427, 0.0215, 0.0390))
F.cape("Cloak", width=(0.096, 0.150, 0.254), wrap=(60, 73, 83), depth=(0.050, 0.080, 0.128), z=(-0.062, -0.074, -0.090), hem=0.192, top=0.832, folds=6, fold=0.032, wave=-0.006, trim=("Gold", "lbr", 0.0150, 0.0050), nu=27, shade=0.45)

# ---------------------------------------------------------------- fur
clumps(F.picture("eira_fur.png"), (150, 134, 152), (212, 199, 209), (242, 233, 239), (253, 247, 250), 6, tip_plain=1.0, lines=6, contrast=0.07, tip_from=0.45)
KEYS = [(21, (0.044, 0.858, 0.036), (0.048, 0.806, 0.090)), (44, (0.059, 0.878, 0.016), (0.100, 0.812, 0.086)), (70, (0.067, 0.896, -0.006), (0.150, 0.838, 0.048)), (95, (0.068, 0.906, -0.026), (0.164, 0.848, -0.020)),
        (135, (0.050, 0.908, -0.062), (0.130, 0.826, -0.112)), (180, (0.0, 0.908, -0.078), (0.0, 0.806, -0.146))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
tufts(F, "fur", KEYS, ((0.72, 0.42, 38), (0.50, 0.44, 35), (0.28, 0.44, 30), (0.05, 0.42, 22)), w=0.0128, tint=0.95, thick=0.50, lean=20, longest=(180, 1.25, 24), base=0.88, steps=5, sides=4, bulge=0.036, lift=0.017, strips=8, hook=0.75, point=1.25, region="capelet")

for p in F.M.parts:  # the light sees the soft shape of the whole collar more than the single tufts
    if p["name"] == "fur":
        p["N"] = unit(p["N"] * 0.45 + unit((p["P"] - v3(0, 0.790, -0.030)) * [1, 1.3, 1]) * 0.55).astype(np.float32)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Cloth", r=(0.031, 0.029, 0.032, 0.030), wrinkles=0.0034, tris=340, to=0.88)
    dip = lambda ph, a=0.016: -a * np.clip(1 - np.abs(ph - 52) / 40, 0, 1)
    F.shoulder_plate("lame", s, [(0.062, 0.018), (0.084, -0.020), (0.105, -0.060)], (-118, 112), region="lame", nv=4, nu=15, dip=dip, squash=0.80, trim=("Gold", "lbr", 0.0135, 0.0056), rivet_mat="Steel", rivets=((0.74, 0.60, 0.0040),))
    F.shoulder_plate("pauldron", s, [(0.001, 0.058), (0.042, 0.051), (0.070, 0.030), (0.086, 0.000)], (-128, 122), closed=True, nu=15, dip=dip, squash=0.80, trim=("Gold", "b", 0.0115, 0.0056), rivets=((0.70, 0.74, 0.0092),))
    F.vambrace(s, r=(0.0490, 0.0420, 0.0365, 0.0360), start=0.04, end=0.80, crest=0.020, notch=0.010, trims=(("Gold", 0.0160, 0.0060), ("Gold", 0.0155, 0.0062)), ridge="Gold", count=18, rows=4)
    F.fist(s, "Cloth", 0.97, tint=(0.62, 0.60, 0.66), tris=700, **({} if s < 0 else {"second": True}))
lame = np.concatenate([p["P"].reshape(-1, 3) for p in F.M.parts if p["name"].startswith("lame")])
low = [min(lame[(lame[:, 0] * s > 0.17)][:, 1]) for s in (1, -1)]
leave_away(F, "sleeve", lambda c: c[:, 1] > np.where(np.abs(c[:, 0]) > 0.185, low[0] + 0.004, 0.715))  # under the shoulder plates it would only come through their trim

# ---------------------------------------------------------------- legs
F.trousers("Cloth", hip_r=(0.092, 0.058, 0.076), r=(0.050, 0.050, 0.043, 0.030), folds=0.0040, to=0.30, tris=600, puff=0.004)
for s in (1, -1):
    t = TAG[s]
    F.greave(s, top=-0.010, bottom=0.014, r=(0.0400, 0.0400, 0.0460, 0.0525, 0.0530), dip=0.062, wide=78, trims=(("Gold", 0.0150, 0.0062), None), keel=0.004, count=22, rows=6)
    F.kneecap(s, w=0.046, up=0.066, down=0.064, out=0.060, ridge=0.022, trim=("Gold", 0.0105, 0.0052), count=20, full=True)
    F.boot(s, (0.98, 1.02, 0.97), mat="Steel", sole="Steel", toe="Steel", tris=420)
    an, kn = F.j("foot_" + t), F.j("shin_" + t)
    a = np.linspace(0, 2 * np.pi, 15, endpoint=False)
    y = 0.122 + 0.016 * np.cos(a)
    c = an + (kn - an) * ((y - an[1]) / (kn[1] - an[1]))[:, None]
    out = np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
    F.add("ankle_band", "shin", "Gold", *sweep(np.stack([c[:, 0], y, c[:, 2]], -1) + out * 0.0520, bar(0.0195, 0.0090, 0.3), out, closed=True, crease=42), side=t)

# ---------------------------------------------------------------- lance: crystal, socket with two fins, pennon, blue shaft
F.lathe("shaft", "Shaft", [(0.0145, y) for y in np.linspace(-0.360, 0.440, 5)], 12)
for y, w in ((0.290, 0.024), (-0.150, 0.016)):
    F.lathe("shaft_ring", "Gold", [(0.0145, y - w / 2), (0.0205, y - w / 2 + 0.001), (0.0205, y + w / 2 - 0.001), (0.0145, y + w / 2)], 12)
F.lathe("shaft_ring", "Gold", [(0.0145, 0.408), (0.0225, 0.410), (0.0225, 0.422), (0.0190, 0.4235), (0.0190, 0.4265), (0.0225, 0.428), (0.0225, 0.440), (0.0145, 0.442)], 12)
F.lathe("socket", "Steel", [(0.0200, 0.438), (0.0215, 0.444), (0.0255, 0.500), (0.0265, 0.536), (0.0200, 0.540)], 12)
F.lathe("shaft_ring", "Gold", [(0.0255, 0.530), (0.0305, 0.532), (0.0305, 0.544), (0.0200, 0.546)], 12)
F.lathe("butt", "Gold", [(0.0145, -0.356), (0.0205, -0.358), (0.0205, -0.370), (0.0150, -0.372)], 12)
F.lathe("butt", "Steel", [(0.0165, -0.370), (0.0190, -0.378), (0.0285, -0.420), (0.0290, -0.432), (0.0200, -0.434)], 12)
F.lathe("butt", "Gold", [(0.0290, -0.428), (0.0320, -0.431), (0.0320, -0.439), (0.0255, -0.442), (0.0330, -0.452), (0.0345, -0.464), (0.0290, -0.480), (0.0160, -0.490), (0.0004, -0.493)], 12, crease=50)
wx, wy, wz = (F.bones["weapon"][1][:, i] for i in range(3))
rows = [(0.0240, 0.540), (0.0330, 0.566), (0.0470, 0.612), (0.0004, 0.780)]
F.lathe("crystal", "Ice", rows[:3], 6, squash=0.55, crease=6)
F.lathe("crystal", "Frost", rows[2:], 6, squash=0.55, crease=6)
for q in (1, -1):
    F.gem("socket_gem", "weapon", "Ice", F.wp((0.0245 * q, 0.490, 0)), wx * q, wy, 0.0125, 0.0220, 0.0080, "Gold", 0.0050)
    F.gem("shaft_gem", "weapon", "Gold", F.wp((0.0135 * q, -0.265, 0)), wx * q, wy, 0.0100, 0.0350, 0.0060)
    # Fins: from the socket outwards and down, their long point beside the crystal.
    K_ = np.array([(0.022, 0.505), (0.022, 0.528), (0.034, 0.548), (0.046, 0.590), (0.0510, 0.552), (0.0600, 0.522), (0.0760, 0.490), (0.0530, 0.5010)]) * [q, 1]
    for f in (1, -1):
        F.add("fin", "weapon", "Steel", *solid(K_, 0.0075, (F.wp((0, 0, 0)), wz, wy, wx * f), bevel=0.42))
# The pennon hangs from a small knob beside the socket, its free end falls away from the shaft.
F.add("pennon_knob", "weapon", "Gold", *ball_mesh(F.wp((0, 0.452, 0.0290)), 0.0090, 10, 6))
u, v = np.linspace(0, 1, 9), np.linspace(0, 1, 5)
top = spline(np.array([(0.448, 0.026), (0.440, 0.048), (0.424, 0.076), (0.418, 0.096)], float), u)
low = spline(np.array([(0.338, 0.018), (0.342, 0.042), (0.332, 0.070), (0.314, 0.098)], float), u)
P = np.array([F.wp(np.stack([0.010 * np.sin(u * 5.2 + 0.3) * u, *(top * (1 - b) + low * b).T], -1)) for b in v])
F.cloth("pennon", "weapon", "Cloak", P, 0.004, 60, F.wp((-0.3, 0.4, 0.07)), ("Gold", "tbr", 0.0090, 0.0036))
# The shaft is a hand shorter ahead of the grip than first laid out: the point stays clear of the other one's head on guard.
for p in F.M.parts:
    if p["region"] == "weapon":
        y = (p["P"] - F.wp((0, 0, 0))) @ wy
        p["P"] = p["P"] - 0.042 * np.clip((y - 0.05) / 0.20, 0, 1)[..., None] * wy
F.save()
