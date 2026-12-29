"""The glacier castellan: bald old warden with bushy brows and a long hanging moustache, collar of ice, purple mantle with a clasp and four keys, crystal lance."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bald import EAR, OnSkin, bald
from parts_man import man
from parts_poles import outline_blade
from parts_props import *

SKELETON = {
    "hip": (0.094, 0.552, 0.000), "knee": (0.116, 0.312, 0.008), "ankle": (0.144, 0.124, -0.006),
    "shoulder": (0.164, 0.790, -0.012), "neck": (0, 0.914, -0.030), "waist": 0.600,
    "elbow": (0.232, 0.642, -0.022), "hand": (0.298, 0.468, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.860, "base": 0.500},
    "cape": [(0.126, 0.800, -0.095), (0.180, 0.570, -0.130), (0.285, 0.165, -0.122)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.122), (0, 0.44, 0.142), (0, 0.300, 0.150)]),
               "keys0": ("chest", 3, [(0.098, 0.770, 0.146), (0.098, 0.700, 0.150), (0.098, 0.610, 0.146)])},
}
F = Fighter("glacier_castellan", SKELETON, {
    "Skin": painted("glacier_castellan_face.png", 0.62, faces=4), "Hair": painted("glacier_castellan_hair.png", 0.52, 0.06),
    "Steel": metal("#a5a0b2", 0.32, 0.60), "Silver": metal("#ddd6dc", 0.30, 0.55), "Ice": metal("#4c9fe4", 0.14, 0.25, glow=0.10), "Frost": metal("#c4e8ff", 0.14, 0.25, glow=0.20),
    "White": metal("#f0f4fb", 0.25, 0.30), "Bronze": metal("#a8763e", 0.34, 0.60), "Cloak": matte("#46258a", 0.80), "Shirt": matte("#24284e", 0.82), "Wood": matte("#2a2f66", 0.45),
    "Leather": matte("#4a342e", 0.62), "Boot": matte("#65443a", 0.60), "Sole": matte("#55362c", 0.75),
})
# ---------------------------------------------------------------- head
FACE = ((0.7755, 0.0140), (0.7800, 0.0230), (0.7860, 0.0330), (0.7960, 0.0440), (0.8090, 0.0535), (0.8200, 0.0562), (0.8440, 0.0580), (0.8670, 0.0600), (0.8900, 0.0570), (0.9140, 0.0560), (0.9300, 0.0525), (0.9420, 0.0450))
args, bare = bald(man(FACE, width=0.655, ear=0, socket=1.9, soft=0.42, under=0.55, neck=(0.048, 0.046), nose={"y": 0.8500, "z": 0.1095, "tip": 0.0084, "bridge": 0.0070, "wing": 0.0084, "wing_x": 0.0104}), {**EAR, "ear": 1.10, "width": 0.80}, radii=(0.068, 0.084, 0.112), short=1.55)
H = F.head(scale=1.06, **args)
drawn_face(H, "glacier_castellan_face.png", "faces_glacier_castellan.png", marks=(197, 320, 497), outline=FACE,
           hide=[[(0.0555 * s, 0.940), (0.0560 * s, 0.905), (0.0590 * s, 0.870), (0.0570 * s, 0.835), (0.085 * s, 0.835), (0.085 * s, 0.940)] for s in (1, -1)]
           + [[(0.0330 * s, 0.826), (0.0500 * s, 0.838), (0.0700 * s, 0.820), (0.0700 * s, 0.765), (0.0300 * s, 0.765), (0.0315 * s, 0.800)] for s in (1, -1)],
           keep=[[(0.004 * s, 0.878), (0.004 * s, 0.930), (0.030 * s, 0.932), (0.0640 * s, 0.920), (0.0640 * s, 0.896), (0.030 * s, 0.886)] for s in (1, -1)] + [[(-0.045, 0.912), (-0.045, 0.934), (0.045, 0.934), (0.045, 0.912)]])
H.build(2900, hide=lambda c: (c[:, 1] < 0.850) & (c[:, 1] > 0.80) & (c[:, 2] < -0.050))
V1, V2 = ("#8f8498", "#cfc4d2", "#fff8fb", "#ece2ea"), ("#807489", "#beb2c2", "#f4eaf1", "#dcd1da")
ribbons(F.picture("glacier_castellan_hair.png"), [V1, V2, V1, V2, V1, V2, V1, ("#4a4058", "#74688a", "#a294ac", "#867a94")], dark=0.45)
S = OnSkin(H, bare, pixel=0.00143, middle=1258, ear=(765, -0.006), eyes=221)
L = Locks(seed=5)
K = dict(point=2.1, root=0.30, belly=0.45, steps=9, sides=5)
# Under the locks: dark ground down to the nape.
for u0, u1 in ((1205, 1216), (1226, 1232), (1250, 1250), (1274, 1268), (1311, 1300)):
    S.back(L, [(u0, 214, .002), (u1, 240, .008), (u1, 264, .010), (u1, 286, .004)], .0230, strip=7, open_=True, point=2.6, steps=7)
# Behind: from the edge of the bald crown inwards and down to the middle.
S.back(L, [(1214, 180, .004), (1220, 204, .014), (1238, 234, .018), (1256, 262, .012)], .0185, both=False, strip=0, **K)
S.back(L, [(1302, 180, .004), (1296, 204, .014), (1278, 234, .018), (1260, 262, .012)], .0185, strip=2, **K)
S.back(L, [(1238, 212, .004), (1246, 226, .014), (1254, 246, .018), (1258, 270, .012)], .0150, strip=3, **K)
S.back(L, [(1278, 212, .004), (1270, 226, .014), (1262, 246, .018), (1258, 270, .012)], .0150, strip=1, **K)
for m in (lambda u: u, lambda u: 2516 - u):
    S.back(L, [(m(1202), 192, .008), (m(1204), 220, .024), (m(1218), 246, .024), (m(1240), 274, .014)], .0190, strip=4, **K)
    S.back(L, [(m(1196), 218, .012), (m(1202), 244, .024), (m(1218), 266, .020), (m(1236), 286, .010)], .0170, strip=5, **K)
# Sides: swept back from the temples over the ears, the tips stand off the head.
for u, v in ((772, 200), (786, 200), (800, 208)):
    S.side(L, [(u, v, .002), (u + 6, v + 20, .009), (u + 6, v + 42, .010), (u, v + 60, .004)], .0200, strip=7, open_=True, point=2.6, steps=7)
S.side(L, [(752, 198, .001), (770, 194, .012), (792, 196, .018), (808, 203, .022, .088), (822, 206, .03, .102)], .0170, strip=0, **K)
S.side(L, [(744, 206, .001), (766, 205, .016), (792, 212, .024), (812, 218, .03, .100), (829, 214, .04, .114)], .0200, strip=2, **K)
S.side(L, [(740, 213, .001), (758, 211, .015), (784, 220, .026), (808, 234, .03, .096), (830, 238, .04, .110)], .0200, strip=1, **K)
S.side(L, [(738, 219, .001), (752, 215, .012), (772, 218, .022), (792, 233, .026), (808, 243, .03, .092)], .0150, strip=3, **K)
S.side(L, [(786, 224, .010), (799, 237, .020), (812, 247, .024, .080), (822, 254, .03, .086)], .0190, strip=4, **K)
S.side(L, [(788, 236, .008), (796, 250, .016), (804, 261, .018), (814, 267, .02, .070)], .0175, strip=6, **K)
S.side(L, [(742, 214, .003), (746, 228, .007), (744, 242, .006), (741, 254, .007)], .0085, h=.6, strip=2, **K)
H.locks(L)
# Moustache: two tusks of hair from under the nose to the breast.
T = Locks(seed=2)
for s in (1, -1):
    for q, w, strip in (([(0.0015, 0.8420, 0.0985), (0.0250, 0.8330, 0.1010), (0.0430, 0.8080, 0.0960), (0.0480, 0.7780, 0.0960), (0.0430, 0.7400, 0.1000), (0.0330, 0.6920, 0.1040)], 0.0180, 0),
                        ([(0.0030, 0.8440, 0.1000), (0.0270, 0.8380, 0.1010), (0.0480, 0.8130, 0.0920), (0.0545, 0.7820, 0.0920), (0.0500, 0.7480, 0.0970), (0.0400, 0.7200, 0.1010)], 0.0095, 2),
                        ([(0.0030, 0.8390, 0.1010), (0.0190, 0.8300, 0.1050), (0.0350, 0.8060, 0.1020), (0.0395, 0.7760, 0.1010), (0.0370, 0.7420, 0.1040), (0.0315, 0.7180, 0.1060)], 0.0085, 1)):
        T.add([(x * s, y, z) for x, y, z in q], w, w * 0.80, normals=(0.35 * s, 0.1, 1), strip=strip, steps=14, sides=6, root=0.42, belly=0.40, point=1.5, flat=0.8)
H.locks(T, name="moustache", hide=False)

# ---------------------------------------------------------------- trunk
F.trunk([(0.500, 0.114, 0.106, 0.094), (0.590, 0.106, 0.102, 0.090), (0.665, 0.116, 0.112, 0.094), (0.735, 0.130, 0.122, 0.100), (0.795, 0.122, 0.102, 0.094), (0.840, 0.088, 0.070, 0.074)])
F.cuirass(0.575, 0.830, "Shirt")
F.trunk_plate("breast", lambda a: 0.634 + 0.00020 * np.abs(a), lambda a: 0.754 - 0.00042 * np.abs(a), -58, 58, off=0.008, keel=0.010, trim=("Silver", "tlr", 0.0125, 0.0055))


def snow(c, n, up, h, region, name, w=0.235, first=1.0, deep=0.0090, **k):
    """Star of ice: six ridged leaves, one side light, one side blue, on white ones that stand out as an edge."""
    n = unit(n)
    y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
    for i in range(6):
        d = rot(tuple(n), 60.0 * i) @ y
        x = np.cross(d, n)
        q = h * (first if i == 0 else 1.0)
        for m, g, t in (("White", 1.0, 0.0), ("Ice", 0.70, 0.0030)):
            o, e = c + d * h * 0.03 * (g < 1) + n * t, c + d * q * (1.0 if g == 1 else 0.86) + n * t
            m0 = c + d * q * 0.44 + n * (deep + t)
            for s_, mat in ((1, m), (-1, m if g == 1 else "Frost")):
                j = c + d * q * 0.44 + x * h * w * g * s_ + n * t
                P = np.array([[o, j, m0], [j, e, m0]])
                P = facing(P, np.broadcast_to(n, P.shape))
                F.add(name, region, mat, P, corner_normals(P, 5), **{a_: np.full(P.shape[:2], v_) for a_, v_ in k.items()})


def on(y, a, off=0.0):
    p, n = F.T.on(np.array([float(y)]), np.radians(np.array([float(a)])), off)
    return p[0], n[0]


p, n = on(0.708, -8, 0.0135)
snow(p, n, (0, 1, 0), 0.0560, "torso", "breast_star", first=1.12)

# ---------------------------------------------------------------- mantle, sash, collar of ice
F.cape(mat="Cloak", width=(0.130, 0.198, 0.296), wrap=(62, 88, 104), depth=(0.040, 0.090, 0.165), z=(-0.076, -0.084, -0.090), hem=0.158, top=0.806, folds=5, fold=0.036, wave=-0.020, nu=25, nv=8, trim=("Silver", "blr", 0.0270, 0.0060))
F.cowl([
    cloth_roll(0.132, 0.112, 0.838, front=0.048, back=0.010, r=0.021, z=-0.030),
    cloth_roll(0.180, 0.130, 0.826, front=0.056, back=0.048, r=0.0265, r_front=0.017, z=-0.028, turn=-8),
    cloth_roll(0.222, 0.138, 0.818, front=0.060, back=0.106, point=0.35, r=0.0310, r_front=0.016, r_back=0.029, z=-0.030, turn=-14),
    cloth_roll(0.240, 0.138, 0.796, front=0.048, back=0.144, point=0.45, r=0.0270, r_front=0.012, r_back=0.029, z=-0.034, turn=-18),
], base=(0.172, 0.036, 0.088), base_y=0.812, blend=0.009, tris=1700)
for q, h in ((((52, .748), (24, .730), (-6, .686), (-40, .644), (-84, .610)), .0150), (((54, .730), (28, .706), (0, .658), (-36, .616), (-88, .582)), .0185),
             (((56, .710), (32, .682), (6, .632), (-30, .588), (-92, .554)), .0190), (((58, .690), (36, .658), (12, .608), (-24, .568), (-94, .552)), .0180), (((58, .672), (38, .636), (18, .588), (-18, .552), (-90, .540)), .0150)):
    q = spline(np.array(q, float), np.linspace(0, 1, 15))
    p, n = F.T.on(q[:, 1], np.radians(q[:, 0]), 0.0130 + 0.026 * np.linspace(0, 1, 15) ** 2)
    F.add("sash", "torso", "Cloak", *sweep(p, half_round(0.0400, h, 6), n, scale=np.linspace(0.72, 1.05, 15), crease=70))
stand_collar(F, 0.790, 0.878, (0.074, 0.074), (0.070, 0.068), -0.024, open_=3, open_top=9, mat="Shirt", trim=("Silver", 0.0120, 0.0055), notch=0.012)


def crystal_(name, region, foot, way, out, w, h, deep, mats=("Ice", "Frost")):
    """Flat ice crystal: broad middle face, two bright bevels, slanted tip."""
    way, out = unit(way), unit(out)
    out = unit(out - way * (out @ way))
    x = np.cross(way, out)
    f = lambda a, t, d: foot + x * w * a + way * h * t + out * deep * d
    tip = f(0.10, 1.0, 0.1)
    A, B = [f(-1, 0, 0), f(-1, .72, 0)], [f(-.62, 0, 1), f(-.55, .70, 1)]
    C, E = [f(.62, 0, 1), f(.55, .64, 1)], [f(1, 0, 0), f(1, .68, 0)]
    R = [f(0, 0, -1), f(0, .66, -1)]
    quad = lambda a, b: [[a[0], b[0], b[1]], [a[0], b[1], a[1]]]
    for m, tri in ((mats[0], quad(B, C) + quad(E, R) + quad(R, A)), (mats[1], quad(A, B) + quad(C, E) + [[A[1], B[1], tip], [B[1], C[1], tip], [C[1], E[1], tip], [E[1], R[1], tip], [R[1], A[1], tip]])):
        P = np.array(tri)
        P = facing(P, np.repeat(unit(P.mean(1) - (foot + way * h * 0.4))[:, None], 3, 1))
        F.add(name, region, m, P, corner_normals(P, 5))


for i, a in enumerate(np.linspace(20, 340, 17)):
    q = D(a)
    d = v3(math.sin(q), 0, math.cos(q))
    back = (1 - math.cos(q)) / 2
    foot = v3(0.098 * d[0], 0.792 + 0.024 * back, 0.092 * d[2] - 0.026)
    crystal_("ice_collar", "chest", foot, v3(0, 1, 0) + d * (0.40 + 0.10 * (i % 2)), d, 0.0235, 0.104 + 0.026 * back + 0.014 * (i % 2), 0.0090)

# The clasp with the ring and four keys.
cc, cn = v3(0.098, 0.806, 0.134), unit(v3(0.34, 0.16, 1))
turned_piece(F, "clasp", "chest", "Silver", [(0.0400, -0.014), (0.0400, 0.004), (0.0345, 0.0085), (0.0300, 0.0085), (0.0285, 0.0055), (0.0004, 0.0060)], cc, cn, 8, crease=25)
cx = unit(np.cross(v3(0, 1, 0), cn))
cy = np.cross(cn, cx)
snow(cc + cn * 0.006, cn, cy, 0.0270, "chest", "clasp_star", deep=0.006)
ring(F, "key_ring", "dyn:keys0", "Bronze", cc - cy * 0.066 + cn * 0.004, cn, 0.0330, 0.0062, 6, 18, share=np.full((216, 3), 0.10))
for i, a in enumerate((-15, -5, 6, 16)):
    t = D(a)
    d = unit(-cy * math.cos(t) + cx * math.sin(t))
    b = np.cross(d, cn)
    top = cc - cy * 0.066 + cn * 0.004 + unit(-cy + cx * math.sin(t) * 1.6) * 0.0340
    put = lambda name, P, N: F.add(name, "dyn:keys0", "Bronze", P, N, share=np.clip(0.10 + 1.1 * ((top - P) @ cy) / 0.10, 0.10, 1.0))
    o = np.linspace(0, 2 * np.pi, 10, endpoint=False)
    put("key", *sweep(top + d * 0.010 + (b * np.sin(o)[:, None] + d * np.cos(o)[:, None]) * 0.0095, round_profile(5) * 0.0036, cn, closed=True, crease=70))
    put("key", *sweep(np.array([top + d * 0.018, top + d * 0.024, top + d * 0.030, top + d * 0.092]), round_profile(7), cn, scale=np.array([0.0066, 0.0070, 0.0052, 0.0056]), crease=50))
    for e, ln in ((0.066, 0.0170), (0.082, 0.0200)):
        c = top + d * e
        put("key", *sweep(np.array([c + b * 0.003, c + b * ln]), bar(0.0095, 0.0060, 0.2), cn, crease=30))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.072, -0.010), (0.086, -0.040), (0.094, -0.074)], (-118, 118), region="lame", nv=4, trim=("Silver", "lbr", 0.0130, 0.0055))
    F.shoulder_plate("pauldron", s, [(0.034, 0.006), (0.068, 0.000), (0.089, -0.014), (0.101, -0.042)], (-116, 116), trim=("Silver", "b", 0.0165, 0.0062), rivets=[(0.24, 0.78, 0.0100), (0.76, 0.78, 0.0100)], rivet_mat="Silver")
    F.arm(s, r=(0.046, 0.045, 0.042, 0.034), to=0.66, tris=300)
    F.vambrace(s, r=(0.058, 0.046, 0.041, 0.047), trims=(("Silver", 0.0190, 0.0066), ("Silver", 0.0170, 0.0068)))
    F.fist(s, "Skin", 1.04, uv=0.004, tris=960, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.112, 0.062, 0.094), r=(0.058, 0.067, 0.060, 0.045), tris=760)
for s in (1, -1):
    F.tasset("tasset_low", s, 0.510, lambda u: 0.402 - 0.030 * np.clip(u / 0.40, 0, 1) + 0.014 * u, 26, 150, r=(0.120, 0.104), flare=0.46, off=0.017, back=True, trim=("Silver", "lb", 0.0145, 0.0058))
    F.tasset("tasset", s, 0.590, lambda u: 0.478 - 0.026 * np.clip(u / 0.40, 0, 1) + 0.012 * u, 24, 148, r=(0.116, 0.100), flare=0.42, off=0.024, back=True, trim=("Silver", "lb", 0.0145, 0.0058), rivets=[(0.26, 0.22, 0.0088), (0.26, 0.66, 0.0088)], rivet_mat="Silver")
    F.greave(s, r=(0.064, 0.063, 0.059, 0.055, 0.061), trims=(("Silver", 0.0180, 0.0064), ("Silver", 0.0180, 0.0072)))
    F.kneecap(s, w=0.060, full=True, trim=("Silver", 0.0135, 0.0060))
    F.boot(s, (1.24, 1.02, 1.04))
F.tabard(0.580, 0.300, half=(0.040, 0.066), z=([0.59, 0.50, 0.40, 0.30], [0.112, 0.136, 0.146, 0.150]), mat="Shirt", trim=("Silver", 0.0145, 0.0055), gem=None)
snow(v3(0, 0.396, 0.1545), (0, 0.04, 1), (0, 1, 0), 0.0400, "dyn:tabard0", "tabard_star", first=1.25, deep=0.006, share=0.62)

# ---------------------------------------------------------------- lance of ice
F.lathe("shaft", "Wood", [(0.0160, y) for y in np.linspace(-0.300, 0.400, 5)], 12)
for y in (0.205, -0.140):
    F.lathe("shaft_ring", "Silver", [(0.0160, y - 0.0190), (0.0235, y - 0.0180), (0.0235, y - 0.0090), (0.0205, y - 0.0070), (0.0205, y + 0.0070), (0.0235, y + 0.0090), (0.0235, y + 0.0180), (0.0160, y + 0.0190)], 12)
F.lathe("butt", "Silver", [(0.0004, -0.500), (0.0130, -0.484), (0.0190, -0.468), (0.0170, -0.452), (0.0210, -0.446), (0.0560, -0.392), (0.0590, -0.376), (0.0560, -0.368), (0.0330, -0.340), (0.0240, -0.296), (0.0265, -0.290), (0.0265, -0.262), (0.0160, -0.260)], 8, crease=28)
F.lathe("socket", "Silver", [(0.0160, 0.384), (0.0270, 0.386), (0.0270, 0.412), (0.0220, 0.416), (0.0250, 0.434), (0.0430, 0.462), (0.0700, 0.484), (0.0690, 0.496), (0.0480, 0.514), (0.0420, 0.552), (0.0300, 0.556)], 8, squash=0.55, crease=28)
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
for q in (1, -1):
    F.gem("butt_gem", "weapon", "Ice", F.wp((0.0500 * q, -0.386, 0)), wx * q, wy, 0.0180, 0.0260, 0.0140, "Silver", 0.0055)
    snow(F.wp((0.0285 * q, 0.476, 0)), wx * q, wy, 0.0330, "weapon", "socket_star", deep=0.007)
edge = [(0.860, 0.0), (0.820, 0.0170), (0.780, 0.0335), (0.748, 0.0440), (0.700, 0.0425), (0.620, 0.0375), (0.520, 0.0330)]
line = [(0.830, 0.0), (0.800, 0.0090), (0.770, 0.0175), (0.735, 0.0220), (0.690, 0.0200), (0.620, 0.0190), (0.520, 0.0170)]
outline_blade(F, "blade", edge, line, [(y, 0.0) for y, _ in line], ("Ice", "Frost"), (0.0120, 0.0170))
zf = F.bones["weapon"][1][:, 2]
for s in (1, -1):
    crystal_("shard", "weapon", F.wp((0, 0.520, 0.0340 * s)), wy + zf * s * 0.10, wx, 0.0150, 0.098, 0.0150)
F.save()
