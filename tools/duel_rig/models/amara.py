"""Amara, the sorceress of the stars: wine-red waves down to the hip, golden crescent, violet robe with a star panel, spell book, a star of light."""
from parts import *
from parts_magic import crescent, open_hand, scroll, spell_book, star8
from parts_robe import bell_sleeve, gown_chains, leave_away, panel

SKELETON = {
    "hip": (0.070, 0.575, 0.000), "knee": (0.092, 0.335, 0.008), "ankle": (0.118, 0.105, -0.012),
    "shoulder": (0.106, 0.800, -0.012), "elbow": (0.164, 0.672, -0.020), "hand": (0.236, 0.530, 0.020),
    "neck": (0, 0.913, -0.028), "waist": 0.665,
    "skirt": {"follow": 1.0, "swing": 0.24},
    # The light floats above the open right hand, the book is held at its edge by the left.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.095, "base": 0.045},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.020},
    "chains": {**gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.640, 0.130, (0.085, 0.076), (0.225, 0.170), joints=4, bulge=0.010),
               "hair0": ("head", 5, [(0.070, 0.965, -0.090), (0.105, 0.800, -0.145), (0.070, 0.580, -0.160)]),
               "hair1": ("head", 5, [(0.000, 0.965, -0.115), (0.000, 0.800, -0.160), (0.000, 0.560, -0.170)]),
               "hair2": ("head", 5, [(-0.070, 0.965, -0.090), (-0.105, 0.800, -0.145), (-0.070, 0.580, -0.160)]),
               "hair3": ("head", 5, [(0.095, 0.950, -0.020), (0.140, 0.860, 0.010), (0.155, 0.740, 0.035)]),
               "hair4": ("head", 5, [(-0.095, 0.950, -0.020), (-0.140, 0.860, 0.010), (-0.155, 0.740, 0.035)])},
}
F = Fighter("amara", SKELETON, {
    "Skin": painted("amara_face.png", 0.60, 0.17, faces=4), "Hair": painted("amara_hair.png", 0.80, 0.07),
    "Robe": matte("#701b68", 0.72, glow=0.05), "Panel": matte("#4d1246", 0.74, glow=0.04), "Dark": matte("#3a1040", 0.85),
    "Gold": GOLD, "Amethyst": metal("#a03cf0", 0.12, 0.2, glow=0.45), "Boot": matte("#5a1a62", 0.60), "Paper": matte("#ecd6b4", 0.8),
    "Light": matte("#c77bff", 0.30, glow=1.0),
})

# ---------------------------------------------------------------- head
from head_amara import head
head(F, F.head(scale=0.80))

# ---------------------------------------------------------------- body
F.trunk([(0.560, 0.110, 0.090, 0.090), (0.625, 0.088, 0.076, 0.074), (0.680, 0.066, 0.060, 0.058), (0.735, 0.080, 0.079, 0.069), (0.782, 0.090, 0.081, 0.076), (0.828, 0.078, 0.056, 0.064), (0.865, 0.046, 0.041, 0.043)])
F.cuirass(0.630, 0.846, "Robe", rows=9, count=28)
p, n = F.T.on(np.linspace(0.826, 0.700, 11), np.zeros(11), 0.0006)
F.add("piping", "torso", "Gold", *sweep(p, half_round(0.0125, 0.0050, 5), n))
for y in (0.691, 0.670):
    F.trunk_band("belt", y, 0, 360, "Gold", 0.0185, 0.0080, 0.006, 26, closed=True)
F.trunk_band("belt_gap", 0.6805, 0, 360, "Dark", 0.008, 0.0060, 0.005, 20, closed=True)
c = F.T.on(np.array([0.681]), np.array([0.0]), 0.0165)[0][0]
star8(F, c + v3(0, 0, 0.002), v3(0, 0, 1), v3(0, 1, 0), 0.0560, 0.70, 0.0040, 0.32, wide=0.86)

# Standing collar: dips in the middle of its upper edge, runs down to a point.
a = np.radians(np.linspace(-180, 180, 41))
near = lambda w: np.clip(1 - np.abs(np.degrees(a)) / w, 0, 1)
COL = np.array([np.stack([x * np.sin(a), y - t * near(34) ** 1.4 - b * near(62) ** 1.2, np.where(np.cos(a) > 0, f, r) * np.cos(a) + z], -1)
                for x, f, r, y, t, b, z in ((0.0530, 0.0540, 0.0510, 0.8860, 0.0100, 0.0, -0.026), (0.0490, 0.0510, 0.0480, 0.8720, 0.0060, 0.0, -0.024), (0.0510, 0.0550, 0.0500, 0.8560, 0.002, 0.006, -0.022), (0.0720, 0.0920, 0.0660, 0.8380, 0.0, 0.0270, -0.019))])
F.cloth("collar", "chest", "Panel", COL, 0.005, 75, (0, 0.86, -0.02))
CN = surface_normals(COL, (0, 0.86, -0.02))
for r, w in ((0, 0.0095), (-1, 0.0110)):
    path, nn = COL[r][:-1], CN[r][:-1]
    F.add("collar_trim", "chest", "Gold", *rim(path, unit(COL[1] - COL[0])[:-1] if r == 0 else unit(COL[-2] - COL[-1])[:-1], nn, w, 0.0050, closed=True, sink=0.006))


def on_collar(q):  # degrees from the front, share of the height
    u, v = (q[:, 0] + 180) / 360, q[:, 1]
    p, n = (np.array([at(g, i, j) for i, j in zip(u, v)]) for g in (COL, CN))
    return p + unit(n) * 0.0004, unit(n)


p, n = on_collar(np.array([[0.0, 0.53]]))
star8(F, p[0], n[0], v3(0, 1, 0), 0.0210, 0.72, 0.0024, 0.32, region="chest", wide=0.9)
for s in (1, -1):
    for path in (((14, .74), (26, .56), (40, .44), (54, .50), (55, .68), (46, .70), (44, .60)), ((22, .36), (34, .30), (40, .42), (33, .52)), ((62, .72), (76, .52), (92, .40), (104, .50), (100, .68), (92, .62)), ((70, .34), (82, .30), (90, .38))):
        scroll(F, on_collar, [(x * s, y) for x, y in path], w=0.0056, h=0.0030, steps=9)

# Robe: one wide bell of deep pleats with a broad golden hem, the panel in front of it.
G = F.skirt("robe", 0.668, 0.122, (0.066, 0.060), (0.228, 0.174), "Robe", folds=11, fold=0.038, flare=0.86, region="gown:robe", trim=("Gold", "b", 0.0420, 0.0052), nu=61, nv=9, z=-0.004)
z_at = lambda y: np.interp(y, [0.110, 0.300, 0.500, 0.660], [0.190, 0.152, 0.108, 0.068])
left, right = ([(x * s, y, z_at(y) - 0.10 * x) for x, y in ((0.0160, 0.662), (0.0360, 0.500), (0.0660, 0.300), (0.1000, 0.124))] for s in (1, -1))
Q = panel(F, "panel", "gown:robe", "Panel", left, right, bulge=0.006, trim=("Gold", "blr", 0.0150, 0.0056), nu=9, nv=10, center=(0, 0.4, 0))
QN = surface_normals(Q, (0, 0.4, 0))
on = lambda x, y: (lambda v: (at(Q, (x / np.interp(v, np.linspace(0, 1, 10), Q[:, 0, 0]) * -0.5 + 0.5), v), unit(at(QN, 0.5, v))))(float(np.interp(-y, -Q[:, 4, 1], np.linspace(0, 1, 10))))
c, n = on(0, 0.445)
star8(F, c + n * 0.0014, n, v3(0, 1, 0), 0.0680, 0.62, 0.0040, 0.30, region="gown:robe", wide=0.72)
c, n = on(-0.002, 0.315)
crescent(F, c + n * 0.0012, n, v3(0, 1, 0), 0.0385, turn=42, depth=0.0062, hollow=0.80, shift=0.40, region="gown:robe", rows=13)
q = np.array([on(x, 0.148) for x in np.linspace(-0.088, 0.088, 9)])
F.add("panel_hem", "gown:robe", "Gold", *sweep(q[:, 0], bar(0.048, 0.0062, 0.14), q[:, 1]))
for s in (1, -1):  # two arcs that meet in the middle above the hem
    q = np.array([on(x * s, y) for x, y in spline(np.array([(0.077, 0.238), (0.048, 0.226), (0.022, 0.200), (0.002, 0.168)]), np.linspace(0, 1, 9))])
    F.add("panel_arc", "gown:robe", "Gold", *sweep(q[:, 0], bar(0.0170, 0.0058, 0.25), q[:, 1], scale=np.linspace(1, 1.25, 9)))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    bell_sleeve(F, s, r=(0.038, 0.045, 0.066, 0.084), to=0.76, sag=0.030, cuff=("Gold", 0.0300, 0.0066), inner="Panel", tris=560)
    F.arm(s, "Skin", r=(0.028, 0.027, 0.026, 0.023), wrinkles=0, tris=140, to=0.90, uv=0.004)
open_hand(F, -1, "Skin", 0.94, tris=900)
F.fist(1, "Skin", 0.90, uv=0.004, tris=800, tint=(0.72, 0.56, 0.50))
star8(F, F.wp((0, 0.095, 0.030)), F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1], 0.050, 0.72, 0.0150, 0.30, "Light", "weapon", "light", both=True)
star8(F, F.wp((0, 0.095, 0.030)), F.bones["weapon"][1][:, 2], F.bones["weapon"][1][:, 1], 0.044, 0.72, 0.0130, 0.30, "Light", "weapon", "light", both=True)
_, S = F.bones["shield"]
spell_book(F, (F.sp((-0.062, 0.012, 0.004)), S[:, 0], S[:, 1], S[:, 2]))

# ---------------------------------------------------------------- legs
F.trousers("Dark", hip_r=(0.070, 0.045, 0.058), r=(0.030, 0.029, 0.034, 0.053), puff=0.0, tris=760, to=0.78)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.400)  # hidden by the robe
for s in (1, -1):
    F.boot(s, (1.18, 1.05, 1.0), toe=None, sole="Gold", tris=480)
    F.boot_cuff(s, 0.200, 0.112, 0.0530, 0.0580, name="boot_shaft")
    F.boot_cuff(s, 0.132, 0.100, 0.0600, 0.0640, name="boot_fold")
F.save()
