"""Cedric, the oathkeeper: plate with gold trim, green scarf and cape, bare hands, a broad sword.

The head is one function, `head`, that nothing below it depends on: exchange it as a whole. Body and weapon follow the drawn side view first."""
from parts import *
from parts_harness import arch_plate, knee, shin, shoe
from parts_scarf import scarf

SKELETON = {
    "hip": (0.094, 0.555, 0.000), "knee": (0.126, 0.322, 0.006), "ankle": (0.150, 0.118, -0.004),
    "shoulder": (0.176, 0.786, -0.020), "elbow": (0.240, 0.648, -0.040), "hand": (0.302, 0.500, 0.010),
    "neck": (0, 0.906, -0.033), "waist": 0.590,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.52, "base": 0.10},
    "cape": [(0.128, 0.790, -0.085), (0.190, 0.560, -0.120), (0.300, 0.165, -0.100)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.585, 0.128), (0, 0.44, 0.146), (0, 0.336, 0.150)])},
}
F = Fighter("cedric", SKELETON, {
    "Skin": painted("cedric_face.png", 0.62, faces=4), "Hair": painted("cedric_hair.png", 0.55, 0.06),
    "Hand": matte("#e39f63", 0.62), "Steel": metal("#c1becd"), "Gold": GOLD, "Emerald": metal("#088467", 0.16, 0.2, glow=0.18),
    "Cloak": matte("#233c26", 0.88), "Shirt": matte("#222943", 0.84), "Tabard": matte("#22347e", 0.80),
    "Leather": matte("#5a3423", 0.62), "Boot": matte("#5e3828", 0.60), "Sole": matte("#54301f", 0.75),
})


from head_cedric import head
head(F, F.head(scale=0.92))

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.112, 0.098, 0.088), (0.606, 0.110, 0.104, 0.088), (0.675, 0.118, 0.114, 0.092), (0.750, 0.130, 0.122, 0.098), (0.810, 0.120, 0.098, 0.092), (0.850, 0.084, 0.066, 0.072)])
F.cuirass(0.575, 0.842)
V = lambda a: 0.690 + 0.066 * np.clip(np.abs(a) / 58, 0, 1) ** 0.9
F.trunk_band("breast_v", V, -72, 72, "Gold", 0.0230, 0.0080, 0.003, 31)
F.trunk_plate("breast", lambda a: V(a) + 0.002, 0.782, -70, 70, off=0.005, keel=0.005)
F.trunk_plate("belly", 0.625, lambda a: V(a) - 0.012, -36, 36, off=0.007, keel=0.006)
for s in (1, -1):  # side plates over each other, and the golden border of the armhole
    F.trunk_plate("flank", 0.625, lambda a: V(a) - 0.030 - 0.020 * np.clip((np.abs(a) - 30) / 60, 0, 1), *sorted((31 * s, 98 * s)), off=0.0045, nu=11)
    p, n = F.T.on(np.array([0.806, 0.776, 0.744, 0.718, 0.702, 0.698, 0.706]), np.radians(np.array([56, 57, 61, 69, 80, 94, 110]) * s), 0.006)
    F.add("armhole", "torso", "Gold", *sweep(spline(p, np.linspace(0, 1, 15)), bar(0.0135, 0.0065, 0.3), unit(spline(n, np.linspace(0, 1, 15))), crease=42))
F.belt(0.606, w=0.048, size=(0.044, 0.037))

# ---------------------------------------------------------------- cape and scarf
F.cape(mat="Cloak", width=(0.128, 0.200, 0.296), wrap=(62, 88, 99), depth=(0.056, 0.108, 0.196), z=(-0.074, -0.082, -0.092), hem=0.176, top=0.800, folds=5, fold=0.046, wave=0.016, nu=31, nv=9, shade=0.5)
SCARF = scarf(F, [
    cloth_roll(0.098, 0.100, 0.910, front=0.044, back=0.004, r=0.026, z=-0.040, tilt=0.004, turn=10),
    cloth_roll(0.134, 0.126, 0.892, front=0.066, back=0.022, point=0.5, r=0.030, z=-0.038, tilt=-0.006, turn=-14),
    cloth_roll(0.168, 0.140, 0.868, front=0.076, back=0.058, point=0.7, r=0.032, r_back=0.036, z=-0.036, tilt=0.008, turn=16),
    cloth_roll(0.186, 0.154, 0.842, front=0.076, back=0.104, point=0.9, r=0.030, r_front=0.028, r_back=0.034, z=-0.038, tilt=-0.004),
])
c, n = F.on_field(SCARF, -0.084, 0.818)
n = unit(n * [1, 0.4, 1] + v3(0, 0.05, 0.4))
F.gem("clasp", "chest", "Emerald", c + n * 0.007, n, (0.05, 1, 0), 0.0205, 0.0260, 0.0110, "Gold", 0.0100)
wing = []
for x, y in ((-0.180, 0.782), (-0.160, 0.804), (-0.126, 0.817), (-0.084, 0.818), (-0.044, 0.819), (-0.002, 0.806)):
    p, m = F.on_field(SCARF, x, y, way=(x * 3, 0, 1))
    wing.append((p, m))
P, N = (np.array(q) for q in zip(*wing))
P = c + (P - c) * [1, 1, 0.75] + n * 0.007
t = np.linspace(0, 1, 17)
F.add("clasp_bar", "chest", "Gold", *sweep(spline(P, t), half_round(0.025, 0.0105, 6), unit(spline(N * [1, 0.2, 1], t)), scale=np.interp(t, [0, .3, .5, .8, 1], [.12, .85, 1.1, .75, .12])))

c, n = F.on_field(SCARF, 0.100, 0.792, way=(0.22, 0, 1))
F.disc("shoulder_button", "chest", "Gold", c, unit(n * [1, 0.3, 1] + v3(0, 0.1, 0.3)), 0.0255, 0.0140)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    arch_plate(F, "lame", s, [(-0.008, 0.029, 0.070, 0.079), (-0.032, 0.028, 0.080, 0.084), (-0.058, 0.026, 0.090, 0.087)], region="uarm", turn=(-108, 106), nv=4, trim=("Gold", "blr", 0.0200, 0.0068))
    arch_plate(F, "pauldron", s, [(0.064, 0.012, 0.010, 0.050), (0.047, 0.028, 0.048, 0.082), (0.022, 0.034, 0.075, 0.102), (-0.010, 0.031, 0.093, 0.110)], turn=(-112, 108), trim=("Gold", "blr", 0.0120, 0.0062), rivets=[(0.12, 0.74, 0.0110), (0.88, 0.74, 0.0110)])
    F.arm(s, r=(0.040, 0.046, 0.042, 0.034), to=0.66, tris=320)
    F.vambrace(s, r=(0.058, 0.050, 0.041, 0.046), crest=0.040, notch=0.017, trims=(("Gold", 0.0210, 0.0070), ("Gold", 0.0185, 0.0070)), ridge="Gold")
    F.fist(s, "Hand", 1.02)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.114, 0.062, 0.092), r=(0.057, 0.060, 0.059, 0.046))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.462 - 0.026 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) + 0.004 * u, 22, 124, r=(0.138, 0.110), flare=0.24, off=0.014, trim=("Gold", "lb", 0.0165, 0.0064))
    F.tasset("tasset", s, 0.584, lambda u: 0.520 - 0.034 * smoothstep(0.02, 0.42, u) + 0.012 * smoothstep(0.6, 1, u), 17, 120, r=(0.128, 0.102), flare=0.28, off=0.022, trim=("Steel", "lbr", 0.0085, 0.0034), rivets=[(0.17, 0.40, 0.0105)])
    shin(F, s, [(0.330, 0.063, 0.064, 0.066), (0.265, 0.063, 0.062, 0.079), (0.205, 0.058, 0.057, 0.069), (0.158, 0.054, 0.058, 0.060), (0.118, 0.062, 0.070, 0.070)],
         upper=lambda a: 0.318 - 0.068 * np.clip(1 - a / 80, 0, 1) ** 0.9, lower=lambda a: 0.152 - 0.030 * smoothstep(20, 150, a))
    knee(F, s, up=0.060, down=0.076, half=0.064, out=(0.080, 0.108, 0.066))
    shoe(F, s, (1.02, 1.0, 1.04), turn=11, shaft=0.120)
F.tabard(0.588, 0.336, half=(0.045, 0.062), z=([0.60, 0.50, 0.40, 0.30], [0.114, 0.142, 0.153, 0.156]))
F.gem("tabard_gem", "dyn:tabard0", "Gold", (0, 0.404, 0.1595), v3(0, 0.10, 1), v3(0, 1, 0), 0.0300, 0.0440, 0.0140)

# ---------------------------------------------------------------- sword
F.sword(0.52, 0.074, half=0.031, point=0.085)
F.guard(top=(0.086, 0.078, 0.064, 0.030), low=(0.046, 0.052, 0.044, 0.023), gem="Emerald", gem_y=0.067, gem_size=(0.017, 0.021))
F.grip(-0.112, 0.054)
F.ball_pommel(-0.138, 0.024)
F.save()
