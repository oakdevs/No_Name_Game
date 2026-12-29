"""Cedric, the oathkeeper: plate with gold trim, green cowl and cape, bare hands, a broad sword."""
from face import hatch, paint_face, scar, stubble
from hair_paint import columns
from parts import *

SKELETON = {
    "hip": (0.100, 0.555, 0.000), "knee": (0.130, 0.322, 0.008), "ankle": (0.155, 0.118, -0.006),
    "shoulder": (0.187, 0.788, -0.012), "elbow": (0.264, 0.657, -0.022), "hand": (0.322, 0.503, 0.022),
    "neck": (0, 0.906, -0.033), "waist": 0.590,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.52, "base": 0.10},
    "cape": [(0.128, 0.790, -0.085), (0.190, 0.560, -0.120), (0.300, 0.165, -0.100)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.585, 0.128), (0, 0.44, 0.146), (0, 0.336, 0.150)])},
}
F = Fighter("cedric", SKELETON, {
    "Skin": painted("cedric_face.png", 0.62, faces=4), "Hair": painted("cedric_hair.png", 0.55, 0.06),
    "Steel": metal("#c1becd"), "Gold": GOLD, "Emerald": metal("#088467", 0.16, 0.2, glow=0.18),
    "Cloak": matte("#27422b", 0.86), "Shirt": matte("#232c4c", 0.82), "Tabard": matte("#2a3a86", 0.80, side_colour=True),
    "Leather": matte("#5e3a26", 0.62), "Boot": matte("#5e3a28", 0.60), "Sole": matte("#4a2c1e", 0.75),
})
SKIN = "#e09c58"

# ---------------------------------------------------------------- head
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

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.112, 0.098, 0.088), (0.606, 0.112, 0.102, 0.088), (0.675, 0.119, 0.112, 0.092), (0.750, 0.130, 0.122, 0.098), (0.810, 0.120, 0.098, 0.092), (0.850, 0.084, 0.066, 0.072)])
F.cuirass(0.575, 0.842)
F.trunk_band("breast_v", lambda a: 0.688 + 0.062 * np.clip(np.abs(a) / 58, 0, 1) ** 0.9 + 0.010 * (np.abs(a) > 50), -76, 76, "Gold", 0.021, 0.0075, 0.001, 33)
F.trunk_plate("breast", lambda a: 0.690 + 0.062 * np.clip(np.abs(a) / 58, 0, 1) ** 0.9, 0.815, -72, 72, off=0.004, keel=0.004)
F.trunk_plate("belly", 0.625, lambda a: 0.678 + 0.050 * np.clip(np.abs(a) / 58, 0, 1), -60, 60, off=0.006, keel=0.005)
for s in (1, -1):  # seams of the side plates
    p, n = F.T.on(np.linspace(0.632, 0.725, 7), np.radians(np.linspace(34, 62, 7)) * s, 0.0065)
    F.add("seam", "torso", "Steel", *sweep(p, half_round(0.0040, 0.0022, 4), n))
F.belt(0.608, w=0.044, size=(0.043, 0.034))

# ---------------------------------------------------------------- cape and cowl
F.cape(mat="Cloak", width=(0.128, 0.205, 0.300), wrap=(62, 88, 104), depth=(0.050, 0.098, 0.180), z=(-0.070, -0.076, -0.080), hem=0.172, top=0.800, folds=5, fold=0.042, wave=0.020)
cowl = F.cowl([
    cloth_roll(0.093, 0.086, 0.890, front=0.026, back=0.004, r=0.021, z=-0.032, tilt=0.006, turn=10),
    cloth_roll(0.134, 0.114, 0.872, front=0.046, back=0.014, r=0.025, z=-0.030, tilt=-0.010, turn=-20),
    cloth_roll(0.170, 0.134, 0.850, front=0.066, back=0.050, point=0.7, r=0.026, r_back=0.030, z=-0.026, tilt=0.010, turn=20),
    cloth_roll(0.186, 0.140, 0.818, front=0.058, back=0.098, point=0.9, r=0.023, r_front=0.024, r_back=0.028, z=-0.032, tilt=-0.006),
], base=(0.150, 0.036, 0.075), base_y=0.835)
c, n = F.on_field(cowl, -0.080, 0.806)
F.gem("clasp", "chest", "Emerald", c + n * 0.010, n, (0.05, 1, 0), 0.0185, 0.0235, 0.0100, "Gold", 0.0095)
wing = []
for x, y in ((-0.160, 0.764), (-0.144, 0.788), (-0.118, 0.803), (-0.088, 0.806), (-0.050, 0.808), (-0.010, 0.794)):
    p, m = F.on_field(cowl, x, y, way=(x * 3, 0, 1))
    wing.append((p + m * 0.005, m))
P, N = zip(*wing)
F.add("clasp_bar", "chest", "Gold", *sweep(spline(np.array(P), np.linspace(0, 1, 17)), half_round(0.025, 0.0105, 6), unit(spline(np.array(N), np.linspace(0, 1, 17))), scale=np.interp(np.linspace(0, 1, 17), [0, .3, .5, .8, 1], [.12, .85, 1.1, .75, .12])))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.068, 0.000), (0.080, -0.030), (0.087, -0.062)], (-132, 132), region="lame", nv=4, trim=("Gold", "lbr", 0.0135, 0.0055), rivets=[(0.90, 0.36, 0.0062)])
    F.shoulder_plate("pauldron", s, [(0.001, 0.047), (0.046, 0.041), (0.076, 0.018), (0.090, -0.016)], (-138, 138), closed=True, trim=("Gold", "b", 0.0135, 0.0058), rivets=[(0.12, 0.72, 0.0065)])
    ax, out, fwd = F.shoulder_frame(s)
    front = F.j("uarm_" + TAG[s]) + ax * 0.018 + unit(fwd * 1.0 + out * 0.10) * 0.074
    F.disc("shoulder_clasp", "pauldron", "Gold", front, unit(fwd + out * 0.15 + ax * 0.25), 0.0185, 0.010, side=TAG[s])
    F.arm(s, r=(0.046, 0.043, 0.041, 0.034), to=0.66)
    F.vambrace(s, ridge="Gold")
    F.fist(s, "Skin", 0.98, uv=0.004)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt")
for s in (1, -1):
    F.tasset("tasset_low", s, 0.580, lambda u: 0.474 - 0.030 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) - 0.006 * u, 22, 134, off=0.012, trim=("Gold", "lb", 0.0135, 0.0055))
    F.tasset("tasset", s, 0.588, lambda u: 0.512 - 0.030 * u * (1 - u) * 4 + 0.018 * u, 16, 98, off=0.022, trim=("Steel", "lbr", 0.008, 0.003), rivets=[(0.26, 0.34, 0.0095)])
    F.greave(s)
    F.kneecap(s)
    F.boot(s, (1.18, 1.0, 1.02))
F.tabard(0.588, 0.338, half=(0.045, 0.062), z=([0.60, 0.50, 0.40, 0.30], [0.112, 0.140, 0.151, 0.154]), gem=("Gold", 0.408, 0.030, 0.042))

# ---------------------------------------------------------------- sword
F.sword(0.52, 0.074, half=0.028, point=0.085)
F.guard(top=(0.084, 0.074, 0.062, 0.040), low=(0.050, 0.054, 0.040, 0.018), gem="Emerald", gem_y=0.067, gem_size=(0.017, 0.021))
F.grip(-0.112, 0.054)
F.ball_pommel(-0.138, 0.024)
F.save()
