"""Thrain, the ironbreaker: dwarf with a horned helmet, braided beard, red cape, axe-hammer and round shield.

The head is one function, `head`, with bones of its own (`HEAD_CHAINS`), and nothing below it depends on it: exchange both as a whole.
Body and weapon follow the drawn side view first."""
from face import freckles, wrinkles
from hair_paint import columns
from parts import *
from parts_harness import arch_plate, knee, shin, shoe
from parts_scarf import scarf, swags

UP = 0.050  # how much higher the head sits than when its numbers were written
HEAD_CHAINS = {
    "hairbraid0": ("head", 3, [(0.040, 0.615 + UP, 0.150), (0.040, 0.545 + UP, 0.160), (0.038, 0.470 + UP, 0.158)]),
    "hairbraid1": ("head", 3, [(-0.040, 0.615 + UP, 0.150), (-0.040, 0.545 + UP, 0.160), (-0.038, 0.470 + UP, 0.158)]),
    "hairplume0": ("head", 5, [(0, 0.862 + UP, -0.105), (0, 0.835 + UP, -0.190), (0, 0.730 + UP, -0.220), (0, 0.620 + UP, -0.240)]),
}
SKELETON = {
    "hip": (0.080, 0.430, 0.000), "knee": (0.112, 0.222, 0.010), "ankle": (0.130, 0.094, -0.012),
    "shoulder": (0.152, 0.596, -0.028), "neck": (0, 0.705 + UP, -0.028), "waist": 0.418,
    "elbow": (0.240, 0.490, -0.048), "hand": (0.250, 0.445, 0.124),       # the shield arm rests bent
    "elbow_r": (-0.243, 0.490, -0.044), "hand_r": (-0.284, 0.303, 0.012),  # the other one hangs
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.455, 0.066), "base": (0.200, 0.074), "held": 0.150},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.078, "held": -0.015},
    "cape": [(0.130, 0.690, -0.085), (0.170, 0.520, -0.130), (0.225, 0.310, -0.145), (0.280, 0.120, -0.150)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.418, 0.146), (0, 0.340, 0.164), (0, 0.255, 0.170)]), **HEAD_CHAINS},
}
F = Fighter("thrain", SKELETON, {
    "Skin": painted("thrain_face.png", 0.60, faces=4), "Hair": painted("thrain_hair.png", 0.58, 0.10),
    "Steel": metal("#8f919f"), "Dark": metal("#6c6e7c", 0.32), "Gold": GOLD, "Ruby": metal("#c9121a", 0.15, 0.2, glow=0.22),
    "Blade": metal("#d5d6e2", 0.20), "Ivory": matte("#f0d9a8", 0.45), "Cloak": matte("#8f111c", 0.84), "Plume": matte("#c22c22", 0.70),
    "Shirt": matte("#232b44", 0.84), "Leather": matte("#5b3320", 0.62), "Boot": matte("#5f3825", 0.62),
})


from head_thrain import head
head(F, F.head(scale=1.10))
# ---------------------------------------------------------------- trunk
F.trunk([(0.370, 0.132, 0.126, 0.108), (0.440, 0.146, 0.146, 0.114), (0.505, 0.150, 0.152, 0.116), (0.580, 0.144, 0.138, 0.112), (0.645, 0.120, 0.108, 0.100), (0.695, 0.080, 0.070, 0.072)], power=2.2)
F.cuirass(0.405, 0.685, "Steel")
F.trunk_plate("breast", lambda a: 0.500 + 0.014 * (np.abs(a) / 62) ** 2, 0.625, -64, 64, off=0.007, keel=0.005, rivets=[(0.20, 0.80, 0.0135), (0.80, 0.80, 0.0135)], trim=("Dark", "b", 0.007, 0.003))
F.trunk_plate("belly", 0.455, 0.496, -68, 68, off=0.005, keel=0.004)
F.belt(0.441, w=0.045, size=(0.048, 0.038))

# ---------------------------------------------------------------- cape, mantle over the shoulders, folds that hang between them behind
F.cape(mat="Cloak", width=(0.130, 0.200, 0.284), wrap=(62, 86, 96), depth=(0.062, 0.096, 0.128), z=(-0.082, -0.108, -0.128), top=0.700, hem=0.130, folds=4, fold=0.034, wave=-0.010, nu=25, nv=8, trim=("Gold", "b", 0.030, 0.0055), shade=0.36)
F.capelet((0.088, 0.735, 0.084, -0.030), (0.286, 0.583, 0.156, 0.136, -0.022, 0.046, -0.050), bulge=(0.050, 0.040, 0.040), folds=2.4, depth=0.009, nu=28, nv=8, trim=("Cloak", 0.0170, 0.0060))
scarf(F, [cloth_roll(0.104, 0.098, 0.734, front=0.030, back=0.018, r=0.024, z=-0.040, count=24)], sides=6, under=False)
swags(F, [(0.122, 0.722, 0.690, -0.080, -0.158, 0.014, 0.024), (0.142, 0.712, 0.652, -0.080, -0.172, 0.014, 0.027), (0.158, 0.700, 0.606, -0.080, -0.180, 0.014, 0.029), (0.170, 0.684, 0.556, -0.084, -0.180, 0.013, 0.028)])
F.disc("clasp", "chest", "Gold", (0.112, 0.600, 0.138), (0.42, 0.14, 1), 0.034, 0.016)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    arch_plate(F, "pauldron", s, [(0.136, 0.084, 0.062, 0.108), (0.106, 0.074, 0.108, 0.119), (0.060, 0.054, 0.144, 0.123)], turn=(-94, 92), center=(0, 0, -0.004), trim=("Gold", "tblr", 0.0180, 0.0070), rivets=[(0.80, 0.56, 0.0110), (0.20, 0.56, 0.0110)])
    F.arm(s, r=(0.060, 0.064, 0.058, 0.046), wrinkles=0.0038, tris=300, to=0.74)
    F.vambrace(s, r=(0.080, 0.077, 0.069, 0.071), start=-0.02, end=0.70, crest=0.040, notch=0.0, trims=(("Gold", 0.0300, 0.0075), ("Gold", 0.0230, 0.0070)))
    el, wr, fa, out, side = F.forearm_frame(s)
    way = unit(v3(s, 0, 0) - fa * fa[0] * s)  # straight outwards, where the side view shows the stud
    F.disc("elbow_disc", "farm", "Gold", el - fa * 0.026 + way * 0.087, way, 0.0265, 0.014, side=TAG[s])
    F.fist(s, "Leather", 1.18, grip=0.0195, tris=860)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.132, 0.062, 0.112), r=(0.064, 0.064, 0.061, 0.052), tris=700)
for s in (1, -1):
    F.tasset("tasset_low", s, 0.380, lambda u: 0.312 - 0.028 * np.sin(np.pi * np.clip(u * 1.1, 0, 1)), 24, 126, r=(0.166, 0.132), flare=0.22, off=0.016, trim=("Gold", "lb", 0.0170, 0.0066))
    F.tasset("tasset", s, 0.424, lambda u: 0.364 - 0.028 * np.sin(np.pi * np.clip(u * 1.1, 0, 1)), 20, 124, r=(0.154, 0.128), flare=0.30, off=0.020, trim=("Gold", "lb", 0.0170, 0.0066), rivets=[(0.17, 0.40, 0.0105)])
    shin(F, s, [(0.245, 0.074, 0.066, 0.084), (0.185, 0.073, 0.066, 0.094), (0.138, 0.068, 0.069, 0.081), (0.095, 0.076, 0.088, 0.092)],
         upper=lambda a: 0.238 - 0.052 * np.clip(1 - a / 60, 0, 1), lower=lambda a: 0.146 - 0.040 * smoothstep(15, 150, a), trims=(("Gold", 0.0240, 0.0072), ("Gold", 0.0250, 0.0080)))
    knee(F, s, up=0.066, down=0.050, high=0.012, half=0.078, round_=68, out=(0.090, 0.106, 0.070), trim=("Gold", 0.0140, 0.0066), count=24)
    shoe(F, s, (1.26, 1.02, 1.10), sole="Leather", turn=10, shaft=0.105, cap=((0.106, 0.100), (0.048, 0.030)))
# Plate in front that hangs from the belt.
v = np.linspace(0, 1, 7)
u = np.linspace(-1, 1, 9)
G = np.array([np.stack([u * (0.046 + 0.016 * a), 0.420 - 0.122 * a - 0.036 * (1 - np.abs(u)) * smoothstep(0.5, 1, a), 0.152 + 0.024 * a - 0.014 * u ** 2], -1) for a in v])
F.plate("front_plate", "dyn:tabard0", G, "Dark", (0, 0.3, 0), 0.006, ("Gold", "lbr", 0.0145, 0.0060), rivets=[(0.24, 0.70, 0.0105), (0.5, 0.80, 0.0105), (0.76, 0.70, 0.0105)])

# ---------------------------------------------------------------- axe-hammer and shield
EDGE = [(0.4575, 0.066), (0.422, 0.113), (0.368, 0.144), (0.322, 0.1525), (0.278, 0.145), (0.234, 0.117), (0.196, 0.074)]
BACK = [(0.4565, 0.066), (0.412, 0.096), (0.366, 0.115), (0.322, 0.120), (0.280, 0.115), (0.240, 0.099), (0.197, 0.074)]
NECK = [(0.4560, 0.065), (0.402, 0.079), (0.362, 0.088), (0.322, 0.091), (0.283, 0.087), (0.247, 0.081), (0.198, 0.073)]
F.crescent(EDGE, BACK, NECK, thick=(0.0170, 0.0135, 0.0100, 0.0003), mats=("Gold", "Blade"))
F.block("axe_neck", "Dark", 0.276, 0.368, 0.010, 0.092, 0.0215, 0.007)
F.block("hammer", "Dark", 0.264, 0.373, -0.094, 0.004, 0.0385, 0.011)
F.block("axe_band", "Gold", 0.258, 0.380, -0.020, 0.020, 0.0425, 0.004)
for s in (1, -1):
    for z, x in ((0.050, 0.0222), (-0.054, 0.0392)):
        P, N = sweep(F.wp([(x * s, 0.319 + b * 0.021, z + a * 0.0075) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]), half_round(0.0045, 0.0022, 4), F.bones["weapon"][1][:, 0] * s, closed=True, crease=30)
        F.add("axe_slot", "weapon", "Steel", P, N)
F.lathe("ferrule", "Gold", [(0.0215, 0.222), (0.0265, 0.226), (0.0265, 0.240), (0.0325, 0.244), (0.0325, 0.258), (0.020, 0.262)], 14)
F.grip(-0.152, 0.226, 0.0205, pitch=0.030, groove=0.0024)
F.ball_pommel(-0.180, 0.034)
F.round_shield(0.175, 0.078, 0.022, "Dark", ("Gold", 0.021, 0.0085), ring=("Gold", 0.110, 0.0100), boss=("Gold", 0.056, 0.036), studs=[(0.1365, 10, 0.0115, 0), (0.084, 2, 0.0086, 90)])
F.save()
