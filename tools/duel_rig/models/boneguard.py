"""Boneguard: skeleton knight in black armour with teal edges, spiked helmet round a bare skull, red cloak, three-bladed lance and a long shield with a skull."""
from parts import *
from parts_poles import outline_blade, pole
from parts_props import *
from parts_skeleton import skull, skull_faces, skull_mesh

SCALE, NECK = 0.98, v3(0, 0.900, -0.045)
AT = lambda x, y, z: NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042))  # the head's space in the model's
SKELETON = {
    "hip": (0.086, 0.548, 0.000), "knee": (0.112, 0.318, 0.008), "ankle": (0.134, 0.120, -0.006),
    "shoulder": (0.160, 0.810, -0.014), "neck": tuple(NECK), "waist": 0.600,
    "elbow": (0.244, 0.664, -0.030), "hand": (0.256, 0.600, 0.122),       # the shield arm rests bent
    "elbow_r": (-0.234, 0.664, -0.024), "hand_r": (-0.298, 0.498, 0.024),  # the other one hangs
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.740, "base": 0.570},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.082, "held": 0.000},
    "cape": [(0.122, 0.830, -0.100), (0.180, 0.590, -0.138), (0.262, 0.178, -0.140)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.590, 0.122), (0, 0.45, 0.142), (0, 0.296, 0.152)])},
}
F = Fighter("boneguard", SKELETON, {
    "Skin": painted("boneguard_face.png", 0.66, 0.16, faces=4), "Bone": matte("#ecd9b8", 0.50), "Dark": metal("#2f2d32", 0.50, 0.18), "Cloth": matte("#211f23", 0.80),
    "Teal": metal("#3f918a", 0.36, 0.45), "Silver": metal("#b7b2b8", 0.28, 0.7), "Cloak": matte("#90172a", 0.82), "Glove": matte("#2d2b32", 0.60), "Sole": matte("#26242a", 0.66), "Leather": matte("#7a4a2e", 0.64),
})
add_ = F.add
F.add = lambda name, region, mat, *a, **k: add_(name, region, "Silver" if mat == "Gold" else mat, *a, **k)  # mounts of the shield's handle
# ---------------------------------------------------------------- head
SHAPE = {"width": 0.92, "jaw": 0.90}


def build_skull():
    H = F.head(field=skull(SHAPE), shape={"ear": 0}, scale=SCALE)
    OUTLINE = ((0.7765, 0.018), (0.785, 0.032), (0.800, 0.0425), (0.820, 0.0440), (0.845, 0.0435), (0.850, 0.0450), (0.857, 0.0560), (0.866, 0.0640), (0.885, 0.0640), (0.900, 0.0650), (0.910, 0.0620))
    skull_faces(H, "boneguard_face.png", "faces_boneguard.png", wide={"hurt": 16}, marks=(193, 434, 603), outline=OUTLINE, body=skull(SHAPE, filled=True), warm=1.5, top=0.904,
                side=dict(sheet="side_boneguard.png", eye=59, chin=142, dark=(0.030, 0.046), zero=(31, 0.0955),
                          back=((0.770, 0.052), (0.850, 0.052), (0.874, 0.018), (0.910, 0.018)),
                          front=((0.776, 0.090), (0.800, 0.090), (0.840, 0.088), (0.855, 0.087), (0.868, 0.097), (0.880, 0.090), (0.888, 0.092), (0.905, 0.082))))
    skull_mesh(H, 3300, hide=lambda c: (c[:, 2] < -0.030) | (c[:, 1] > 0.945))
    turned_piece(F, "neck_core", "neck", "Cloth", [(0.040, 0), (0.040, 0.080), (0.048, 0.110), (0.056, 0.140), (0.0005, 0.155)], NECK + v3(0, -0.075, 0.014), (0, 1, 0), 14)
    return H


def spike(name, region, base, tip, r, turn=0.0, **k):
    """Four-sided thorn, sunk a little into what it stands on."""
    base, tip = np.asarray(base, float), np.asarray(tip, float)
    d = unit(tip - base)
    ln = np.linalg.norm(tip - base)
    x = unit(np.cross(v3(0, 0, 1) if abs(d[2]) < 0.9 else v3(0, 1, 0), d))
    y = np.cross(d, x)
    a = np.radians(np.array([0, 90, 180, 270]) + turn)[:, None]
    o = x * np.cos(a) + y * np.sin(a)
    G = np.array([base - d * r * 0.6 + o * r * 1.06, base + d * ln * 0.10 + o * r, tip + o * 0.0004])
    P = facing(grid_tris(G, wrap_u=True), grid_tris(np.broadcast_to(o, G.shape), wrap_u=True))
    F.add(name, region, "Teal", P, corner_normals(P, 25), **k)


def build_helmet(H):
    """Helmet with guard, lining, brow stone and spikes."""
    H.helmet(1.006, 0.927, 0.874, radii=(0.0950, 0.1040), z=-0.006, mat="Dark", band=("Teal", 0.0300, 0.0085), rivets=0, ridge=None, rows=7, count=30)
    # Cheek and neck guard in one piece: its front edge steps back above the cheekbone.
    t_ = np.concatenate([np.linspace(0, 0.10, 4), np.linspace(0.18, 0.82, 11), np.linspace(0.90, 1, 4)])
    G = []
    for v in (0, 0.19, 0.367, 0.506, 0.70, 0.886, 1.0):
        k = 1 - np.abs(2 * t_ - 1)  # 0 at the cheeks, 1 behind
        top, low = 0.930 - 0.050 * k ** 0.7, np.interp(k, [0, 0.25, 0.55, 1], [0.772, 0.796, 0.822, 0.826])
        y = top + (low - top) * v
        edge = np.interp(y, [0.772, 0.849, 0.872, 0.930], [0.0515, 0.0515, 0.0260, 0.0220])
        W, Df, Db = np.interp(y, [0.77, 0.80, 0.84, 0.90, 0.93], [0.0840, 0.0840, 0.0840, 0.0870, 0.0925]), 0.0740, np.interp(y, [0.82, 0.86, 0.90], [0.090, 0.094, 0.100])
        a0 = np.arccos(np.clip((edge + 0.008) / Df, -1, 1))
        a = a0 + (np.pi - a0) * k
        G.append(np.stack([W * np.sin(a) * np.where(t_ < 0.5, -1, 1), y, np.where(np.cos(a) > 0, Df, Db) * np.cos(a) - 0.008], -1))
    G = np.array(G)
    C = v3(0, 0.86, -0.01)
    n = surface_normals(G, C)
    H.add("helmet_guard", "Dark", *sheet(G, 0.006, crease=45, center=C), ao=0.8)
    for part, edges in ((slice(0, 6), "lb"), (slice(-6, None), "rb")):
        for path, inward, nn, closed in edge_path(G[:, part], n[:, part], edges):
            H.add("helmet_guard_trim", "Teal", *rim(path, inward, nn, 0.0150, 0.0075, closed=closed, sink=0.006), ao=0.8)
    # Dark lining between skull and helmet.
    P, N = field_mesh(lambda p: common(ball(p, (0, 0.862, -0.022), (0.0790, 0.104, 0.074)), p[..., 2] - 0.010 + 0.25 * np.maximum(0, 0.85 - p[..., 1]), 0.004), (-0.09, 0.76, -0.115), (0.09, 0.97, 0.03), 0.0060, 260)
    H.add("lining", "Cloth", P, N, ao=0.3)
    F.gem("brow_gem", "head", "Silver", AT(0, 0.9395, 0.1050), unit(v3(0, 0.40, 1)), (0, 1, 0), 0.0190, 0.0265, 0.0170, setting="Teal", setting_w=0.0110)

    spike("helmet_spike", "head", AT(0, 0.985, 0.022), AT(0, 1.064, 0.026), 0.0265)
    for s in (1, -1):
        spike("helmet_spike", "head", AT(0.056 * s, 0.972, -0.040), AT(0.085 * s, 1.012, -0.074), 0.0210)
        spike("helmet_spike", "head", AT(0.078 * s, 0.938, -0.060), AT(0.117 * s, 0.966, -0.104), 0.0190)


build_helmet(build_skull())

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.104, 0.090, 0.086), (0.606, 0.100, 0.087, 0.086), (0.675, 0.110, 0.092, 0.092), (0.750, 0.124, 0.097, 0.100), (0.812, 0.118, 0.084, 0.096), (0.855, 0.084, 0.064, 0.074)])
F.cuirass(0.560, 0.850, "Dark", count=28)
F.trunk_plate("breast", lambda a: 0.702 - 0.016 * np.cos(np.radians(np.abs(a) * 3)), 0.822, -74, 74, mat="Dark", off=0.007, keel=0.003)
F.trunk_plate("belly", 0.640, lambda a: 0.690 - 0.012 * np.cos(np.radians(np.abs(a) * 3)), -58, 58, mat="Dark", off=0.004, keel=0.003)
stand_collar(F, 0.838, 0.888, (0.076, 0.082), (0.066, 0.072), -0.030, open_=1.5, open_top=1.5, mat="Dark", trim=("Teal", 0.0105, 0.0045), notch=0.012)
F.trunk_band("belt", 0.622, 0, 360, "Dark", 0.044, 0.0075, 0.010, 26, closed=True)
for d in (-1, 1):
    F.trunk_band("belt_edge", 0.622 + d * 0.0200, 0, 360, "Teal", 0.0085, 0.0050, 0.0165, 26, round_=True, closed=True)


def diamond(name, region, mat, x, y, off, w, h, deep, frame=0.0, tilt=0.05, **k):
    """Stone on the front of the trunk."""
    p, n = F.T.on(np.array([y]), np.array([np.arctan2(x, 0.105)]), off)
    F.gem(name, region, mat, p[0], unit(n[0] * [1, 0, 1] + v3(0, tilt, 0)), (0, 1, 0), w, h, deep, setting="Teal" if frame else None, setting_w=frame, setting_h=0.0085, **k)


diamond("chest_gem", "torso", "Bone", 0, 0.752, 0.0060, 0.0400, 0.0500, 0.0290, 0.0115, 0.04)
diamond("belt_gem", "torso", "Silver", 0, 0.624, 0.0150, 0.0310, 0.0315, 0.0190, 0.0110, 0.02)
for s in (1, -1):
    diamond("breast_stud", "torso", "Silver", 0.086 * s, 0.784, 0.0080, 0.0130, 0.0165, 0.0100)

# ---------------------------------------------------------------- cloak
F.cape(mat="Cloak", width=(0.124, 0.198, 0.270), wrap=(64, 84, 98), depth=(0.060, 0.100, 0.172), z=(-0.086, -0.092, -0.094), hem=0.176, top=0.836, folds=6, fold=0.030, wave=-0.010, nu=31, nv=9)
F.cowl([
    v_roll(0.106, 0.098, 0.892, front=0.046, back=0.004, z=-0.034, r=0.0205, r_front=0.0165, wide=(100, 70), sharp=(0.9, 1.0)),
    v_roll(0.130, 0.116, 0.876, front=0.054, back=0.042, z=-0.034, r=0.0215, r_front=0.0165, wide=(95, 80), sharp=(0.9, 1.0)),
    v_roll(0.130, 0.114, 0.848, front=0.040, back=0.078, z=-0.044, r=0.0200, r_front=0.0130, wide=(80, 85)),
    v_roll(0.116, 0.104, 0.816, front=0.000, back=0.096, z=-0.052, r=0.0160, r_front=0.0040, wide=(80, 85)),
], base=None, tris=2100, blend=0.009)
F.gem("cowl_gem", "chest", "Silver", (0, 0.824, 0.1060), unit(v3(0, 0.30, 1)), (0, 1, 0), 0.0175, 0.0195, 0.0130, setting="Teal", setting_w=0.0085, setting_h=0.0065)

# ---------------------------------------------------------------- arms
# The rim arches over the arm: highest outside, down to a corner in front and behind, up again towards the chest.
arch = lambda ph: -0.046 * np.clip(np.abs(ph) / 62, 0, 1) ** 1.8 + 0.034 * np.clip((np.abs(ph) - 62) / 76, 0, 1)
flat = lambda ph: -0.016 * np.clip(np.abs(ph) / 70, 0, 1) ** 1.8
LEAN = dict(lean=(0.35, 0.936, 0.0), center=(0.012, 0.0, -0.016))
for s in (1, -1):
    t = TAG[s]
    # The second plate sits on the arm, not on the shoulder: its axis is that of the upper arm.
    F.shoulder_plate("lame", s, [(0.060, -0.010), (0.067, -0.050), (0.068, -0.088)], (-180, 180), region="lame", nv=4, nu=21, dip=flat, mat="Dark", trim=("Teal", "b", 0.0120, 0.0055), lean=(-0.48, 0.87, 0.08), center=(0, 0, -0.004))
    F.shoulder_plate("pauldron", s, [(0.001, 0.056), (0.042, 0.050), (0.076, 0.030), (0.094, 0.003)], (-138, 138), closed=True, nu=25, nv=7, dip=arch, mat="Dark", trim=("Teal", "b", 0.0230, 0.0085), **LEAN)
    sh = F.j("uarm_" + t)
    spike("shoulder_spike", "pauldron", sh + v3(0.030 * s, 0.018, -0.028), sh + v3(0.044 * s, 0.108, -0.030), 0.0290, side=t)
    F.arm(s, "Cloth", r=(0.054, 0.052, 0.046, 0.038), to=0.66, tris=420)
    F.vambrace(s, r=(0.064, 0.054, 0.047, 0.049), start=0.02, end=0.78, crest=0.026, notch=0.0, mat="Dark", trims=(("Teal", 0.0200, 0.0080), ("Teal", 0.0170, 0.0075)))
    F.fist(s, "Glove", 1.04)

# ---------------------------------------------------------------- hips and legs
F.trousers("Cloth", hip_r=(0.110, 0.060, 0.092), r=(0.060, 0.068, 0.060, 0.046))
for s in (1, -1):
    t = TAG[s]
    for name, y0, near, far, off, r in (("tasset_low", 0.505, 0.408, 0.352, 0.030, (0.112, 0.102)), ("tasset_mid", 0.565, 0.478, 0.440, 0.030, (0.110, 0.099)), ("tasset", 0.606, 0.570, 0.530, 0.024, (0.108, 0.096))):
        F.tasset(name, s, y0, lambda u, near=near, far=far: np.interp(u, [0, 0.10, 0.50, 1], [near - 0.004, near, far, near]), 24, 146, r=r, off=off, flare=0.36, nu=13, nv=4, mat="Dark", trim=("Teal", "lb", 0.0115, 0.0055))
    F.greave(s, r=(0.066, 0.064, 0.060, 0.054, 0.058), dip=0.078, top=0.006, mat="Dark", trims=(("Teal", 0.0190, 0.0070), ("Teal", 0.0210, 0.0090)))
    F.kneecap(s, w=0.050, up=0.058, down=0.060, out=0.079, ridge=0.008, full=True, mat="Dark", trim=("Teal", 0.0140, 0.0060))
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    f = unit(v3(0.12 * s, 0.05, 1))
    path = np.array([kn + (an - kn) * w + v3(0.004 * s, 0, d) for w, d in ((0.40, 0.0655), (0.62, 0.0620), (0.86, 0.0580))])
    F.add("shin_line", "shin", "Teal", *sweep(path, bar(0.0110, 0.0060, 0.3), f, crease=42), side=t)
    F.boot(s, (1.30, 1.06, 1.10), toe="Teal", mat="Dark", shift=0.002)
trim = ("Teal", 0.0140, 0.0055)
F.tabard(0.560, 0.296, half=(0.056, 0.072), z=([0.60, 0.50, 0.40, 0.28], [0.105, 0.126, 0.141, 0.149]), point=0.040, mat="Dark", trim=trim)
F.tabard(0.606, 0.442, half=(0.044, 0.064), z=([0.61, 0.56, 0.50, 0.43], [0.108, 0.126, 0.143, 0.153]), point=0.034, mat="Dark", trim=trim, nv=6)
for x, y, z, w, h in ((0.003, 0.478, 0.1500, 0.0115, 0.0170), (0.044, 0.500, 0.1440, 0.0100, 0.0110), (0.003, 0.346, 0.1490, 0.0135, 0.0190), (0.044, 0.374, 0.1440, 0.0100, 0.0110)):
    F.gem("tabard_stud", "dyn:tabard0", "Silver", (x, y, z), (0, 0.05, 1), (0, 1, 0), w, h, 0.0100)
# Red sash with its three tails on his right.
u, vv = np.linspace(-1, 1, 13), np.linspace(0, 1, 9)
G = []
for v in vv:
    y = 0.604 + (np.interp(u, [-1, -.45, -.30, .10, .45, .60, 1], [0.424, 0.388, 0.392, 0.336, 0.384, 0.374, 0.386]) - 0.604) * v
    G.append(np.stack([-0.052 - 0.004 * v + u * (0.026 + 0.018 * v), y, np.interp(y, [0.33, 0.44, 0.52, 0.604], [0.170, 0.164, 0.147, 0.116]) + 0.0065 * np.cos(u * 6.2) * (0.35 + 0.65 * v) - 0.006 * (u < -0.7) * v], -1))
F.cloth("sash", "dyn:tabard0", "Cloak", np.array(G), 0.005, 50, (0, 0.45, 0))

# ---------------------------------------------------------------- lance
K = 0.00125  # metres per pixel of the drawn lance, the hand at row 604
up = lambda row: (604 - row) * K
pole(F, up(935), up(140), 0.0160, "Dark", [up(q) for q in (187, 318, 497, 708, 928)], "Teal", w=0.0240, grow=1.35, sides=12)
P_ = lambda q: [(up(r), z * K) for r, z in q]
outline_blade(F, "lance_head", P_([(12, 0), (40, 9), (70, 17), (92, 24), (108, 15), (150, 14)]), P_([(26, 0), (46, 4), (72, 9), (90, 12), (108, 8), (150, 7)]), P_([(26, 0), (46, 0), (72, 0), (90, 0), (108, 0), (150, 0)]), ("Silver", "Silver"), (0.0100, 0.0135))
outline_blade(F, "lance_wing", P_([(72, 50), (92, 45), (112, 47), (136, 56), (162, 72)]), P_([(76, 47), (94, 37), (112, 34), (136, 42), (157, 66)]), P_([(78, 46), (100, 24), (112, 10), (146, 10), (155, 60)]), ("Silver", "Silver"), (0.0070, 0.0100))
F.lathe("lance_socket", "Silver", [(0.0160, up(168)), (0.0215, up(164)), (0.0215, up(146)), (0.0170, up(140)), (0.0150, up(112))], 12)
F.lathe("lance_butt", "Silver", [(0.0004, up(966)), (0.0150, up(944)), (0.0165, up(938)), (0.0160, up(930))], 10)
# Small pennant right below the head. Only half as long as drawn: in guard the lance passes the face, and the eyes have to stay free.
G = np.array([[F.wp((0.0035 * math.sin(3 * a + 2 * b) + 0.003, up(164 + 12 * b * a + (60 - 19 * (1 - abs(2 * a - 1))) * b), -(0.013 + 0.036 * a))) for a in np.linspace(0, 1, 7)] for b in np.linspace(0, 1, 6)])
w_ = F.bones["weapon"][1]
F.cloth("pennant", "weapon", "Cloak", G, 0.004, 60, tuple(G.mean((0, 1)) - w_[:, 0] * 0.1))
for q in (1, -1):
    F.gem("pennant_gem", "weapon", "Teal", F.wp((0.003 + 0.0045 * q, up(187), -0.0315)), w_[:, 0] * q, w_[:, 1], 0.0090, 0.0135, 0.0040)

# ---------------------------------------------------------------- shield
E = 0.00094  # metres per pixel of the drawn shield, the hand at row 225
FACE = 0.082
sx = lambda x, row: (x * E, (225 - row) * E)
on = F.heater_shield([sx(x, r) for x, r in ((0, 34), (40, 42), (90, 58), (136, 66), (138, 110), (136, 160), (126, 225), (104, 290), (72, 345), (38, 388), (0, 418))], FACE, "Dark", "Teal", curve_=1.0, line=0, back="Cloth", w=0.030)
S = F.bones["shield"][1]
spot = lambda x, row, u=0.0: on(np.array([sx(x, row)]), u)[0]


def plate_(name, mat, pts, deep, u=0.0, bevel=0.16):
    c = np.mean([sx(*p) for p in pts], 0)
    o = on(np.array([c]), u)[0]
    F.add(name, "shield", mat, *solid(np.array([sx(*p) for p in pts]) - c, deep, (o, S[:, 0], S[:, 1], S[:, 2]), bevel))


for s in (1, -1):
    F.add("shield_bar", "shield", "Teal", *sweep(on(np.array([sx(x * s, 160) for x in (34, 62, 88)]), 0.001), bar(0.0280, 0.0080, 0.25), S[:, 2], crease=30))
    plate_("shield_bar", "Teal", [(22 * s, 248), (37 * s, 248), (37 * s, 314), (22 * s, 314)], 0.0075)
    for x, r in ((95, 100), (68, 305)):
        F.gem("shield_stud", "shield", "Silver", spot(x * s, r, 0.001), S[:, 2], S[:, 1], 0.0130, 0.0145, 0.0095)
plate_("shield_bar", "Teal", [(-15, 215), (15, 215), (15, 348), (-15, 348)], 0.0080)
plate_("shield_skull", "Bone", [(0, 95), (44, 122), (44, 163), (21, 186), (21, 218), (-21, 218), (-21, 186), (-44, 163), (-44, 122)], 0.0140)
for s in (1, -1):
    plate_("shield_eye", "Cloth", [(12 * s, 138), (31 * s, 138), (31 * s, 160), (12 * s, 160)], 0.0030, 0.0135, 0.10)
F.save()
