"""Cedric, the oathkeeper: plate with gold trim, green scarf and cape, bare hands, a broad sword.

The head is one function, `head`, that nothing below it depends on: exchange it as a whole. Body and weapon follow the drawn side view first."""
from face import hatch, scar, stubble
from hair_paint import columns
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


def head(F):
    """Face, hair and neck. Uses the materials Skin and Hair only."""
    SKIN = "#e09c58"
    H = F.head(shape={"width": 0.90, "jaw": 0.057, "jaw_y": 0.833, "chin": 0.024, "brow": 1.25, "socket": 1.1, "cheek": 1.05}, scale=0.92)
    H.paint("cedric_face.png", skin=SKIN,
            eyes=dict(shape="stern", y=0.8765, width=0.040, height=0.0155, iris=("#6e3f08", "#e0a01c", "#ffe486"), lid=0.0046),
            brows=dict(points=[(0.0085, 0.8935), (0.024, 0.9010), (0.046, 0.9125), (0.0665, 0.9095)], width=[0.0070, 0.0135, 0.0115, 0.0015], color="#241f30", frown=0.8),
            mouth=dict(kind="line", width=0.044, corner=-0.0042), blush=0.16,
            extras=[stubble("#80502e", 0.26, 1700), hatch((0.056, 0.861)), scar([(-0.066, 0.872), (-0.054, 0.858), (-0.040, 0.842)]), scar([(-0.050, 0.868), (-0.057, 0.850)], 0.0016)])
    H.build(hide=lambda c: c[:, 1] > 0.965 - 0.25 * (0.05 - c[:, 2]))
    D1, D2 = ("#0f0a10", "#2c222c", "#54434e", "#1b141c"), ("#0c080d", "#251c26", "#483a46", "#171118")
    columns(F.picture("cedric_hair.png"), [D1, D2, D1, D2, D1, D2, D1 + ("#a46c50",), D2 + ("#a46c50",)])
    H.hair_cap(tint=0.8, cut=(0.966, 0.062, 0.76, 0.65))
    L = Locks(seed=4)

    def lock_(w, *way, strip=(0, 1, 2, 3, 4, 5), **k):
        H.lay(L, w * 0.95, *[(a, b, c * 0.84) for a, b, c in way], strip=strip, **k)

    STREAK = (6, 7)
    # Nape, then upwards, every row over the roots of the one below. The rows lean and end at different heights.
    for az, w, out in ((112, .021, .014), (135, .023, .024), (157, .024, .012), (178, .025, .022), (201, .024, .012), (222, .023, .026), (243, .020, .014)):
        lock_(w, (az, 4, .004), (az + 2, -16, .022), (az + 6, -38, .016), (az + 10, -60, out))
    for az, lean, low, out in ((100, -4, -20, .062), (124, 8, -34, .050), (147, -10, -24, .064), (170, 10, -38, .044), (194, -6, -25, .062), (217, 10, -36, .050), (238, 4, -22, .066), (260, 6, -14, .070)):
        lock_(.030, (az - lean, 34, .008), (az, 13, .038), (az + lean * .4, -8, .044), (az + lean * 1.5, low, out))
    for az, lean, low, out in ((84, 14, 0, .076), (110, 12, -10, .070), (137, -8, 4, .092), (163, 12, -12, .072), (190, -12, 2, .090), (215, 10, -9, .074), (242, -8, 6, .096), (270, -10, 2, .088)):
        lock_(.033, (az - lean * 1.3, 62, .014), (az, 40, .050), (az + lean * .6, 16, .060), (az + lean * 1.6, low, out))
    for az, lean, low, out in ((58, 24, 28, .088), (102, 16, 14, .098), (140, 16, 30, .106), (176, -14, 16, .100), (214, -16, 32, .110), (250, -14, 18, .104)):
        lock_(.034, (190, 80, .012), (az - lean, 66, .056), (az, 44, .074), (az + lean, low, out))
    # Sides: over the ears, and the short strands before them.
    for s in (1, -1):
        lock_(.016, (74 * s, 24, .004), (76 * s, 6, .016), (78 * s, -10, .010), (72 * s, -28, .006))
        lock_(.025, (60 * s, 38, .006), (78 * s, 24, .036), (96 * s, 8, .040), (116 * s, -12, .056))
        lock_(.022, (54 * s, 34, .004), (68 * s, 20, .032), (82 * s, 4, .034), (88 * s, -15, .048))
    # Fringe on the left: rises from the hair line and falls to the brow. The first row covers the edge of the ground.
    lock_(.026, (14, 45, .000), (32, 45, .030), (54, 28, .036), (68, 4, .034), (64, -12, .028))
    lock_(.024, (8, 46, .000), (22, 43, .030), (38, 27, .032), (47, 5, .020))
    lock_(.019, (2, 47, .000), (10, 41, .030), (19, 27, .030), (30, 11, .016))
    lock_(.019, (-2, 47, .000), (-9, 41, .032), (-16, 25, .032), (-10, 6, .018))
    lock_(.022, (-6, 46, .000), (-20, 43, .034), (-36, 27, .036), (-42, 3, .028))
    lock_(.024, (-12, 45, .000), (-32, 43, .036), (-52, 26, .040), (-64, 2, .042))
    lock_(.028, (10, 60, .010), (34, 54, .050), (60, 34, .054), (76, 8, .056))
    # Swept over to the right, long strands with fair streaks.
    lock_(.024, (4, 55, .010), (-18, 46, .050), (-38, 28, .050), (-46, 4, .042))
    lock_(.029, (6, 60, .012), (-26, 52, .060), (-54, 34, .064), (-78, 8, .070), strip=STREAK)
    lock_(.030, (8, 66, .014), (-32, 62, .072), (-66, 44, .078), (-86, 28, .100), (-90, 28, .125), strip=STREAK)
    lock_(.030, (10, 72, .014), (-36, 74, .078), (-80, 56, .088), (-100, 44, .112), (-104, 45, .136), strip=(2, 6))
    lock_(.028, (12, 68, .014), (26, 64, .064), (54, 46, .066), (80, 22, .078))
    lock_(.028, (16, 74, .014), (48, 70, .070), (76, 50, .076), (96, 34, .100))
    lock_(.028, (150, 86, .010), (4, 82, .070), (-16, 64, .084), (-46, 54, .108), strip=STREAK)
    lock_(.028, (175, 84, .010), (40, 80, .070), (30, 62, .080), (8, 50, .092))
    H.locks(L)


head(F)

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
