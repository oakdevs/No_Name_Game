"""Vargan: grey-skinned dragoon with ram's horns and a dark mane, black plate with gold, red plume on his left shoulder, winged helmet on the hip, winged lance."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bald import FrontSkin
from parts_curls import Curls
from parts_man import man
from parts_poles import outline_blade
from parts_props import *
from parts_wings import emblem, ram_horn, tufts, wing

SKELETON = {
    "hip": (0.096, 0.545, 0.000), "knee": (0.114, 0.312, 0.008), "ankle": (0.138, 0.124, -0.006),
    "shoulder": (0.164, 0.792, -0.012), "neck": (0, 0.930, -0.036), "waist": 0.600,
    "elbow": (0.232, 0.645, -0.022), "hand": (0.298, 0.472, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.820, "base": 0.500},
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.120), (0, 0.46, 0.140), (0, 0.360, 0.150)]),
               "tabard1": ("hips", 4, [(0, 0.560, -0.112), (0, 0.46, -0.136), (0, 0.360, -0.148)]),
               "helm0": ("hips", 2, [(0, 0.600, -0.130), (0, 0.500, -0.160)])},
}
F = Fighter("vargan", SKELETON, {
    "Skin": painted("vargan_face.png", 0.62, faces=4), "Hair": painted("vargan_hair.png", 0.50, 0.06),
    "Dark": metal("#4c3c47", 0.40, 0.35), "Gold": GOLD, "Steel": metal("#c9c2cc"), "Visor": metal("#75687a", 0.40, 0.40), "Black": matte("#17121a", 0.8),
    "Horn": matte("#a37a6c", 0.55), "HornLine": matte("#5d4038", 0.60), "Scale": metal("#b9afbc", 0.50, 0.12), "Shirt": matte("#3b303c", 0.80), "Glove": matte("#5b4d5a", 0.70), "Boot": matte("#574955", 0.55), "Sole": matte("#463a45", 0.70), "Wood": matte("#4a3d4a", 0.50),
})
# ---------------------------------------------------------------- head
from head_vargan import build_head
build_head(F, F.head())

# ---------------------------------------------------------------- trunk
F.trunk([(0.500, 0.116, 0.104, 0.092), (0.590, 0.106, 0.100, 0.088), (0.665, 0.120, 0.112, 0.094), (0.735, 0.138, 0.124, 0.102), (0.795, 0.128, 0.104, 0.096), (0.845, 0.090, 0.070, 0.076)])
F.cuirass(0.570, 0.838, "Dark")


def on(a, y, off=0.0):
    return F.T.on(np.asarray(y, float), np.radians(np.asarray(a, float)), off)


F.trunk_band("breast_edge", lambda a: 0.664 + 0.010 * np.sin(np.clip(np.abs(a) / 52, 0, 1) * np.pi) - 0.028 * np.clip(1 - np.abs(a) / 24, 0, 1), -52, 52, "Gold", 0.0190, 0.0068, off=0.004, n=29)
for s in (1, -1):
    a, y = np.array([50, 56, 58, 52, 47]) * s, np.array([0.660, 0.690, 0.730, 0.770, 0.812])
    p, n = on(a, y, 0.004)
    F.add("breast_edge", "torso", "Gold", *sweep(p, bar(0.0165, 0.0068, 0.3), n, crease=42))
    for x0, x1 in ((22, 26),):
        p, n = on([x0 * s, x1 * s], [0.650, 0.606], 0.003)
        F.add("belly_line", "torso", "Gold", *sweep(p, bar(0.0095, 0.0050, 0.3), n, crease=42))
F.trunk_band("neck_edge", lambda a: np.where(np.abs(a) < 90, 0.782 + 0.058 * np.clip(np.abs(a) / 60, 0, 1), 0.840 - 0.024 * np.clip(1 - (180 - np.abs(a)) / 40, 0, 1)), -180, 180, "Gold", 0.0180, 0.0075, off=0.006, n=45, closed=True)
F.trunk_band("belt", lambda a: 0.606 - 0.040 * np.clip(1.6 - np.abs(a) / 20, 0, 1), -180, 180, "Gold", 0.0220, 0.0080, off=0.010, n=49, closed=True)
SHAPE = [(221, 419), (228, 407), (238, 398), (252, 393), (269, 392), (262, 402), (253, 425), (264, 415), (279, 407), (303, 405), (300, 424), (301, 447), (310, 424), (322, 404), (338, 388), (360, 370), (342, 373), (322, 380), (302, 387), (290, 387), (286, 380), (290, 370), (277, 367), (260, 371), (244, 380), (231, 396)]
emblem(F, lambda q: F.T.on((965 - q[:, 1]) * 0.0013, np.arcsin(np.clip((q[:, 0] - 298) * 0.00142 / 0.128, -1, 1)), 0.0025), SHAPE, thick=0.0062)
# ---------------------------------------------------------------- collars
stand_collar(F, 0.796, 0.868, (0.084, 0.080), (0.072, 0.068), -0.026, open_=0.5, open_top=0.5, mat="Dark", trim=None)
q = np.radians(np.linspace(-62, 62, 13))
F.add("inner_edge", "chest", "Gold", *sweep(np.stack([0.0735 * np.sin(q), 0 * q + 0.865, 0.0695 * np.cos(q) - 0.026], -1), bar(0.0150, 0.0070, 0.3), np.stack([np.sin(q), 0 * q, np.cos(q)], -1), crease=42))
F.add("inner_edge", "chest", "Gold", *sweep(np.array([(0, 0.862, 0.0455), (0, 0.826, 0.0520), (0, 0.798, 0.0600)]), bar(0.0145, 0.0070, 0.3), (0, 0, 1), crease=42))
for y, z, r in ((0.848, 0.0480, 0.0125), (0.812, 0.0590, 0.0135)):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0, y, z), (0, 0.1, 1), r, r * 0.9, 12, 3))
for s in (1, -1):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0.034 * s, 0.828, 0.0470), (0.45 * s, 0.1, 1), 0.0062, 0.0055, 8, 2))
stand_collar(F, 0.808, 0.914, (0.092, 0.092), (0.118, 0.110), -0.030, open_=48, open_top=38, mat="Dark", trim=("Gold", 0.0170, 0.0068), notch=0.014, back_up=-0.022)
stand_collar(F, 0.802, 0.868, (0.102, 0.098), (0.134, 0.120), -0.032, open_=58, open_top=56, mat="Dark", trim=("Gold", 0.0140, 0.0062), notch=0.0, back_up=-0.004, name="collar_low")

# ---------------------------------------------------------------- arms
F.shoulder_plate("lame", -1, [(0.070, -0.004), (0.090, -0.036), (0.103, -0.074)], (-136, 136), region="lame", nv=4, mat="Dark", trim=("Gold", "lbr", 0.0185, 0.0062))
F.shoulder_plate("pauldron", -1, [(0.001, 0.046), (0.048, 0.040), (0.082, 0.016), (0.098, -0.026)], (-140, 140), closed=True, mat="Dark", dip=lambda a: -0.022 * np.clip(1 - np.abs(a - 62) / 40, 0, 1) - 0.022 * np.clip(1 - np.abs(a + 62) / 40, 0, 1), trim=("Gold", "b", 0.0185, 0.0068), rivets=[(0.70, 0.56, 0.0115), (0.30, 0.56, 0.0115)])
F.shoulder_plate("pauldron", 1, [(0.001, 0.030), (0.044, 0.024), (0.074, 0.002), (0.087, -0.034)], (-140, 140), closed=True, mat="Dark", trim=("Gold", "b", 0.0165, 0.0062))
# The plume lies on the shoulder: thick locks side by side on a rounded ground, from the clasp in front over the top and down behind.
c, form = F.j("uarm_l") + v3(0.008, -0.022, 0), v3(0.102, 0.090, 0.112)
root = unit(v3(-0.30, -0.30, 1))
high = unit(v3(0, 1, 0) - root * root[1])
out = np.cross(high, root)
out = out * np.sign(out[0])
ways = []
for i, (turn, far) in enumerate(((-20, 146), (6, 158), (32, 164), (58, 158), (82, 140))):
    d = high * math.cos(D(turn)) + out * math.sin(D(turn))
    path = []
    for t in (0.0, 0.25, 0.5, 0.75, 1.0):
        q = D(8 + (far - 8) * t)
        p = c + (root * math.cos(q) + d * math.sin(q)) * form * (0.93 + 0.07 * math.sin(math.pi * t))
        path.append(p + v3(0, -0.058 * t ** 2.4 * (0.45 + 0.55 * turn / 82), 0))
    ways.append((path, 0.0350, tuple(c)))
tufts(F, "plume", "pauldron", ways, side="l", steps=11, thick=0.62, point=3.0)
boss = c + root * form * 1.12 + v3(0, 0, 0.012)
bn = unit(v3(0.04, -0.02, 1))
turned_piece(F, "clasp", "pauldron", "Gold", [(0.0240, -0.012), (0.0255, 0.002), (0.0225, 0.0065), (0.0175, 0.0065), (0.0165, 0.0125), (0.0095, 0.0175), (0.0004, 0.0190)], boss, bn, 16, side="l")
wing(F, boss + bn * 0.008 + v3(0.012, 0.004, 0), unit(v3(0.40, 0.12, 1)), (0.90, 0.46, -0.3), [(0.098, 0.0140, 0), (0.082, 0.0130, -26), (0.060, 0.0120, -52)], region="pauldron", side="l", thick=0.0070)
for s in (1, -1):
    F.arm(s, r=(0.052, 0.054, 0.047, 0.036), to=0.66, tris=300)
    F.vambrace(s, r=(0.064, 0.050, 0.043, 0.049), crest=0.040, mat="Dark", trims=(("Gold", 0.0200, 0.0070), ("Gold", 0.0190, 0.0072)), ridge="Gold")
    F.fist(s, "Glove", 1.08, tris=980, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.114, 0.062, 0.094), r=(0.064, 0.074, 0.066, 0.050), tris=700)
for s in (1, -1):
    F.tasset("tasset", s, 0.596, lambda u: 0.476 - 0.026 * np.sin(np.pi * u), 17, 163, r=(0.110, 0.096), flare=0.54, off=0.015, back=True, mat="Dark", nu=17, nv=5, trim=("Gold", "lbr", 0.0185, 0.0064))
    F.greave(s, top=-0.010, dip=-0.052, wide=62, r=(0.076, 0.070, 0.060, 0.056, 0.064), mat="Dark", trims=(("Gold", 0.0190, 0.0068), ("Gold", 0.0200, 0.0080)), keel=0.006)
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    out = lambda a, y, r: v3(an[0] + (kn[0] - an[0]) * (y - an[1]) / (kn[1] - an[1]) + math.sin(D(a)) * r * s, y, an[2] + (kn[2] - an[2]) * (y - an[1]) / (kn[1] - an[1]) + math.cos(D(a)) * r)
    F.add("boot_stud", "shin", "Gold", *dome(out(0, 0.170, 0.0640), (0, 0, 1), 0.0155, 0.0140, 12, 3), side=t)
    wing(F, out(50, 0.160, 0.0640), unit(v3(math.sin(D(62)) * s, 0.10, math.cos(D(62)))), (0.34 * s, 1, -0.30), [(0.190, 0.0230, 0), (0.130, 0.0210, -15 * s)], region="shin", side=t, thick=0.0090, bend=0.06, steps=8)
    F.add("boot_line", "shin", "Gold", *sweep(np.array([out(-34, 0.160, 0.0600), out(-38, 0.215, 0.0640), out(-46, 0.262, 0.0720)]), bar(0.0125, 0.0070, 0.3), unit(v3(math.sin(D(-38)) * s, 0, math.cos(D(-38)))), crease=42), side=t)
    F.boot(s, (1.30, 1.04, 1.06), toe="Boot")
F.tabard(0.590, 0.372, half=(0.038, 0.062), z=([0.59, 0.50, 0.44, 0.36], [0.108, 0.136, 0.150, 0.158]), mat="Dark", trim=("Gold", 0.0170, 0.0060), gem=None, point=0.040, nv=8)
F.tabard(0.590, 0.372, half=(0.038, 0.062), z=([0.59, 0.50, 0.44, 0.36], [0.100, 0.128, 0.142, 0.150]), mat="Dark", trim=("Gold", 0.0170, 0.0060), gem=None, point=0.040, nv=8, chain="tabard1", front=-1)

# ---------------------------------------------------------------- the helmet on his hip, its face to the back
O, lean = v3(0, 0.538, -0.176), rot((1, 0, 0), -10)
h = lambda x, y, z: O + lean @ v3(-x, y, -z) * 1.26
hd = lambda x, y, z: lean @ v3(-x, y, -z)
add_ = F.add


def hung(name, region, mat, P, N, uv=None, col=None, **k):
    """Everything on this chain hangs as one stiff piece."""
    if region == "dyn:helm0":
        k["share"] = np.full(np.shape(P)[:2], 0.35)
    add_(name, region, mat, P, N, uv, col, **k)


F.add = hung


def hang(name, mat, P, N, uv=None):
    F.add(name, "dyn:helm0", mat, P, N, uv)


shell = [(0.0400, -0.062), (0.0480, -0.040), (0.0500, -0.010), (0.0480, 0.012), (0.0400, 0.032), (0.0260, 0.046), (0.0140, 0.051)]
a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
G = np.array([[h(r * math.sin(b), y, r * 1.02 * math.cos(b)) for b in a] for r, y in shell])
P = outward(grid_tris(G, wrap_u=True), h(0, -0.01, 0))
hang("helm", "Dark", P, corner_normals(P, 45))
az = np.linspace(-66, 66, 13)
low = -0.034 - 0.030 * np.clip(1 - np.abs(az) / 60, 0, 1)
up = 0.004 + 0.014 * np.cos(np.radians(az) * 1.2)
G = np.array([[h((0.0545 + 0.004 * math.exp(-(b / 12) ** 2)) * math.sin(D(b)), u + (l - u) * v, (0.0565 + 0.007 * math.exp(-(b / 14) ** 2)) * math.cos(D(b))) for b, u, l in zip(az, up, low)] for v in np.linspace(0, 1, 4)])
P, N = sheet(G, 0.004, crease=40, center=h(0, -0.01, 0), back=False)
hang("visor", "Visor", P, N)
edge = np.concatenate([G[0], G[1:-1, -1], G[-1, ::-1], G[1:-1, 0][::-1]])
hang("visor_edge", "Gold", *sweep(edge, bar(0.0130, 0.0075, 0.3), unit(edge - h(0, -0.01, 0)), closed=True, crease=50))
for b in (-34, -13, 13, 34):
    n = hd(math.sin(D(b)), 0, math.cos(D(b)))
    p = np.array([h(0.0592 * math.sin(D(b)), y, 0.0625 * math.cos(D(b))) for y in (0.002, -0.032 + 0.006 * (abs(b) > 20))])
    hang("slot", "Black", *sweep(p, bar(0.0068, 0.0040, 0.2), n, crease=30))
turned_piece(F, "helm_ring", "dyn:helm0", "Gold", [(0.0200, -0.010), (0.0270, -0.008), (0.0270, 0.010), (0.0190, 0.012)], h(0, 0.053, 0), hd(0, 1, 0), 14)
for s in (1, -1):
    p = h(0.0545 * s, -0.010, 0.020)
    hang("helm_boss", "Gold", *dome(p, hd(0.90 * s, 0, 0.45), 0.0175, 0.0135, 12, 3))
    wing(F, p + hd(0.002 * s, 0.006, 0), hd(0.35 * s, 0, 1), hd(0.30 * s, 1, 0), [(0.084, 0.0140, 0), (0.064, 0.0130, 24 * s), (0.044, 0.0120, 48 * s)], region="dyn:helm0", name="helm_wing", both=True)
ways = []
for i, (f, z) in enumerate(((-88, .010), (-60, .026), (-34, -.010), (-8, .028), (18, .000), (44, .024), (72, .006), (-20, -.030), (30, -.032))):
    q = D(f)
    x, y = math.sin(q), math.cos(q)
    ways.append(([h(0, 0.054, 0), h(x * 0.032, 0.066 + y * 0.036, z * 0.7), h(x * 0.054 + 0.012, 0.080 + y * 0.056, z), h(x * 0.046 + 0.042, 0.076 + y * 0.052, z), h(0.050 + x * 0.034, 0.058 + y * 0.034, z * 0.8)], 0.0265, tuple(h(0.014, 0.076, 0))))
ways.append(([h(0.004, 0.056, 0), h(0.040, 0.088, 0.012), h(0.076, 0.076, 0.012), h(0.082, 0.030, 0.006), h(0.068, -0.004, 0)], 0.0270, tuple(h(0.02, 0.03, 0))))
tufts(F, "helm_plume", "dyn:helm0", ways, steps=9, thick=0.62, point=3.0)

F.add = add_

# ---------------------------------------------------------------- winged lance
F.lathe("shaft", "Wood", [(0.0165, y) for y in np.linspace(-0.360, 0.560, 5)], 12)
for y, w in ((0.553, 0.012), (0.477, 0.013), (0.402, 0.013)):
    F.lathe("shaft_ring", "Gold", [(0.0165, y - w), (0.0245, y - w * 0.92), (0.0245, y + w * 0.92), (0.0165, y + w)], 12, crease=35)
F.lathe("butt", "Gold", [(0.0004, -0.500), (0.0250, -0.388), (0.0300, -0.380), (0.0300, -0.366), (0.0165, -0.358)], 10, crease=30)
edge = [(0.820, 0.0), (0.765, 0.0120), (0.710, 0.0245), (0.668, 0.0350), (0.638, 0.0440), (0.604, 0.0270), (0.560, 0.0200)]
line = [(0.790, 0.0), (0.750, 0.0050), (0.705, 0.0105), (0.665, 0.0150), (0.640, 0.0180), (0.604, 0.0130), (0.560, 0.0100)]
outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Steel", "Steel"), (0.0110, 0.0170))
wx, wy, wz = (F.bones["weapon"][1][:, i] for i in range(3))
for s in (1, -1):
    wing(F, F.wp((0, 0.490, 0.018 * s)), wx, wy * 0.8 + wz * s * 0.50, [(0.084, 0.0165, 0), (0.066, 0.0150, -20 * s), (0.048, 0.0130, -40 * s)], region="weapon", name="lance_wing", both=True, thick=0.0060)
F.save()
