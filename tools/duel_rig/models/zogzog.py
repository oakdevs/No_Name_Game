"""Zogzog, the goblin shaman: crimson cap pulled over one eye, big nose, fur collar, bone necklace, purple tunic, staff of bones."""
from face_drawn import drawn_face
from parts_charms import bead, bone_shaft, horned_crystal, small_skull, soft_leaf, spike, tooth
from parts_fur import collar as fur_collar, strokes
from parts_goblin import *
from parts_orc import *
from parts_props import wide_sleeve
from parts_robe import mantle

SKELETON = {
    "hip": (0.086, 0.290, 0.000), "knee": (0.116, 0.186, 0.008), "ankle": (0.126, 0.080, -0.008),
    "shoulder": (0.146, 0.545, -0.012), "elbow": (0.206, 0.450, -0.024), "hand": (0.262, 0.356, 0.020),
    "neck": (0, 0.655, -0.045), "waist": 0.400,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.440, "base": 0.340},
    "chains": {"tabard0": ("hips", 4, [(0, 0.370, 0.140), (0, 0.285, 0.154), (0, 0.200, 0.160)]), "tabard1": ("hips", 4, [(0, 0.370, -0.128), (0, 0.285, -0.156), (0, 0.200, -0.172)])},
}
F = Orc("zogzog", SKELETON, {
    "Skin": painted("zogzog_face.png", 0.55, 0.10, faces=4), "EarIn": matte("#d98a58", 0.70), "Red": matte("#b31a30", 0.74, glow=0.04), "Purple": matte("#4e2449", 0.80, glow=0.04),
    "Fur": painted("zogzog_fur.png", 0.85, 0.05), "Bone": matte("#ecd3a8", 0.55), "Leaf": matte("#4f9423", 0.60, side_colour=False), "Bead": metal("#e3140f", 0.18, 0.05),
    "Leather": matte("#6e3a22", 0.58), "Gold": GOLD, "Steel": metal("#aca2a4", 0.34, 0.72), "Dark": matte("#3a2120", 0.74), "Crystal": matte("#b4ff1e", 0.20, glow=0.95),
})

# ---------------------------------------------------------------- head
FACE = ((0.7735, 0.0080), (0.7802, 0.0235), (0.7878, 0.0360), (0.7970, 0.0465), (0.8122, 0.0546), (0.8275, 0.0605), (0.8427, 0.0637), (0.8580, 0.0645), (0.8790, 0.0635), (0.8960, 0.0615), (0.9200, 0.0590), (0.9500, 0.0540))
S, DEEP = 1.55, 0.76


def nose(q):
    p = mirror(q)
    d = join(ball(p, (0, 0.8605, 0.0800), (0.0185, 0.0172, 0.0205)), bone(p, (0, 0.872, 0.052), (0, 0.8605, 0.076), 0.012, 0.015), 0.008)
    return join(d, ball(p, (0.0165, 0.8565, 0.0700), (0.0088, 0.0092, 0.0110)), 0.0045)


def shallow(f):  # the head is flat from front to back
    return lambda q: f(np.asarray(q, float) / [1, 1, DEEP]) * 0.9


k = lady(FACE, width=0.72, ear=0, socket=0.9, lips=0.8, neck=(0.036, 0.034), nose={"tip": 0.0030, "z": 0.090})
base, (calm, share) = shallow(k["field"]), k["soft"]
warts = [(0.0505, 0.8285, 0.0046), (-0.0500, 0.8265, 0.0040)]
k["field"] = lambda q: join(base(q), nose(q), 0.006)
k["soft"] = (lambda q: join(shallow(calm)(q), nose(q), 0.008), share)
H = F.head(scale=S, **k)
H.origin = v3(0, 0.6740, -0.0750)
drawn_face(H, "zogzog_face.png", "faces_zogzog.png", marks=(199.4, 372.4, 507.6), outline=FACE, rose=0.0, gain=0.93, warm=1.04, hide=[
    [(-0.100, 0.975), (0.056, 0.975), (0.056, 0.9040), (0.0400, 0.9010), (0.0080, 0.8850), (-0.0165, 0.8690), (-0.0275, 0.8550), (-0.100, 0.795)],
    [(0.0470, 0.975), (0.0560, 0.8960), (0.0610, 0.8790), (0.0630, 0.8500), (0.0610, 0.8330), (0.100, 0.830), (0.100, 0.975)]])
tone_skin(F.picture("zogzog_face.png"), (0.82, 0.93, 0.95))
# Cap, in metres of the model: lower edge by the angle round the head, body, floppy end, second small tip.
AZ = np.array([-180, -150, -120, -95, -72, -52, -34, -16, 0, 20, 45, 70, 95, 120, 150, 180.0])
EDGE = np.array([0.690, 0.698, 0.694, 0.676, 0.666, 0.694, 0.736, 0.774, 0.804, 0.829, 0.834, 0.826, 0.800, 0.745, 0.702, 0.690])
lower = lambda p: np.interp(np.degrees(np.arctan2(p[..., 0], p[..., 2] + 0.030)), AZ, EDGE)


def cap(p, grow=0.0):
    d = ball(p, (0.0, 0.800, -0.026), (0.116 + grow, 0.128, 0.142 + grow))
    d = join(d, ball(p, (-0.050, 0.745, 0.026), (0.096 + grow, 0.100, 0.096 + grow)), 0.040)
    d = join(d, ball(p, (0.030, 0.842, 0.020), (0.092 + grow, 0.078, 0.104 + grow)), 0.030)
    d = join(d, chain(p, [v3(-0.012, 0.852, -0.038), v3(0.042, 0.912, -0.066), v3(0.100, 0.944, -0.105), v3(0.140, 0.930, -0.145), v3(0.164, 0.884, -0.180)], [0.100, 0.074, 0.042, 0.023, 0.003], 0.012), 0.034)
    d = join(d, chain(p, [v3(0.070, 0.880, -0.050), v3(0.108, 0.872, -0.056), v3(0.134, 0.826, -0.060)], [0.044, 0.024, 0.003], 0.006), 0.014)
    # The cloth lies in rolls that follow the edge.
    h = p[..., 1] - lower(p)
    d = d - 0.0055 * np.sin((h - 0.010) * 2 * np.pi / 0.046) * smoothstep(0.012, 0.034, h) * smoothstep(0.150, 0.080, h)
    return d


hat = lambda p: np.maximum(cap(p), (lower(p) - p[..., 1]) * 0.8)
P, N = field_mesh(hat, (-0.185, 0.650, -0.215), (0.185, 1.000, 0.165), 0.0044, 2700)
c = P.mean(1)
hidden = (H.field(H.local(c)) < -0.016) & (lower(c) - c[:, 1] > -0.0015) & (N[:, :, 1].mean(1) < -0.6)
F.add("cap", "head", "Red", P[~hidden], N[~hidden], ao=0.8)


under = lambda c: (H.place(c)[:, 1] > lower(H.place(c)) + 0.024) | ((c[:, 2] < -0.040) & (c[:, 1] > 0.86))
H.build(2100, hide=under)
for x, y, r in warts:
    p, n = H.ring(np.array([y]), np.array([math.atan2(x, 0.045)]))
    F.add("wart", "head", "Skin", H.place(p[0]) + dome(v3(0, 0, 0), n[0], r * S, r * S * 0.55, 10, 3)[0], dome(v3(0, 0, 0), n[0], r, r * 0.55, 10, 3)[1], np.full((60, 3, 2), 0.004)[:len(dome(v3(0, 0, 0), n[0], r, r, 10, 3)[0])], ao=0.1)
goblin_ears(H, length=0.108, half=0.034, way=(0.95, 0.10, -0.20), root=(0.056, 0.858, -0.020), curl=-0.004)

def on(az, y):  # model's space
    p, n = reach(cap, v3(0, y, -0.03)[None], v3(math.sin(D(az)), 0, math.cos(D(az)))[None])
    return p[0], n[0]


# Patch with coarse thread.
c, n = on(27, 0.905)
u = np.cross(UP, n)
up = np.cross(n, u)
turn = rot(n, -8)
X, Y = turn @ unit(u), turn @ unit(up)
rows = []
for j in np.linspace(1, -1, 7):
    q = np.array([c - n * 0.040 + X * i * (0.0325 - 0.0045 * j * j) + Y * j * (0.0310 - 0.0045 * i * i) for i in np.linspace(-1, 1, 7)])
    p, m = reach(cap, q, np.broadcast_to(n, q.shape).copy())
    rows.append(p + m * 0.0050)
G = np.array(rows)
F.add("patch", "head", "Leaf", *sheet(G, 0.0060, center=c - n * 0.05, crease=50), ao=0.5)
for k_ in range(10):
    a = 2 * np.pi * (k_ + 0.3) / 10
    d = X * math.cos(a) + Y * math.sin(a)
    r = 0.0310 / max(abs(math.cos(a)), abs(math.sin(a))) ** 0.75
    q = np.array([c - n * 0.040 + d * r * f for f in (0.72, 1.24)])
    p, m = reach(cap, q, np.broadcast_to(n, q.shape).copy())
    a_, b_ = p[0] + m[0] * 0.0050, p[1]
    mid = (a_ + b_) / 2 + n * 0.0060
    F.add("stitch", "head", "Bone", *sweep(spline(np.array([a_ - n * 0.003, a_ + n * 0.0030, mid, b_ + n * 0.0030, b_ - n * 0.003]), np.linspace(0, 1, 7)), round_profile(6) * 0.0026, n, crease=80), ao=0.4)

# Leaves and bead at the right, earrings on both sides.
p, n = on(-76, 0.818)
bead(F, p + n * 0.008, 0.0160, "Bone", "head", sides=14, rows=8)
soft_leaf(F, p + v3(-0.002, 0.010, 0.0), v3(-0.04, 1, 0.0), v3(-0.25, 0, 1), 0.112, 0.0190, "Leaf", "head", turn=-0.16)
soft_leaf(F, p + v3(0.010, 0.008, 0.004), v3(0.42, 1, 0.0), v3(-0.15, 0, 1), 0.060, 0.0115, "Leaf", "head", turn=0.10)
e = v3(0.1210, 0.826, 0.002)
bead(F, e, 0.0132, "Bead", "head")
spike(F, e - v3(0, 0.0160, 0), e - v3(-0.001, 0.0680, 0), 0.0082, name="tube")
bead(F, e - v3(0, 0.0165, 0), 0.0050, "Gold", "head", sides=8, rows=5)
bead(F, e - v3(0, 0.0830, 0), 0.0132, "Bead", "head")
bead(F, e - v3(0, 0.1000, 0), 0.0052, "Gold", "head", sides=8, rows=5)
spike(F, e - v3(0, 0.1060, 0), e - v3(0, 0.1590, 0), 0.0135, ao=0.2)
e = v3(-0.1560, 0.728, 0.004)
bead(F, e, 0.0110, "Bead", "head")
bead(F, e - v3(0, 0.0145, 0), 0.0050, "Gold", "head", sides=8, rows=5)
spike(F, e - v3(0, 0.0200, 0), e - v3(0, 0.0700, 0), 0.0135, ao=0.2)
# Dark hair between face and cap.
P, N = lock([H.place(q) for q in (v3(0.059, 0.912, 0.024), v3(0.0640, 0.886, 0.020), v3(0.0670, 0.852, 0.014), v3(0.0650, 0.822, 0.010))], 0.021, 0.012, center=tuple(H.place(v3(0, 0.86, -0.02))), steps=8, root=0.8, belly=0.4, point=1.6)[:2]
F.add("side_hair", "head", "Dark", P, N, ao=0.6)

# ---------------------------------------------------------------- body
F.trunk([(0.290, 0.150, 0.126, 0.120), (0.360, 0.150, 0.132, 0.120), (0.410, 0.146, 0.132, 0.117), (0.470, 0.140, 0.132, 0.113), (0.530, 0.128, 0.120, 0.104), (0.580, 0.104, 0.098, 0.088), (0.625, 0.070, 0.070, 0.070)])
F.cuirass(0.345, 0.620, "Purple", rows=10, count=28)
F.belt(0.400, "Leather", w=0.044, off=0.005, size=(0.052, 0.033))
for x in (0.034, 0.066, 0.086):
    p, n = F.T.on(np.array([0.400]), np.array([math.atan2(x, 0.128)]), 0.0142)
    F.add("belt_hole", "torso", "Dark", *dome(p[0], n[0], 0.0042, 0.0010, 8, 2))
for s in (1, -1):
    F.skirt("skirt", 0.384, 0.268, (0.149, 0.132), (0.204, 0.168), "Purple", folds=0, fold=0.0, region="robe", nu=15, nv=5, a0=27 if s > 0 else -153, a1=153 if s > 0 else -27, trim=("Red", "lbr", 0.0165, 0.0055), side_drop=-0.006)
F.tabard(0.384, 0.222, half=(0.058, 0.072), z=([0.200, 0.285, 0.384], [0.166, 0.158, 0.140]), point=0.024, mat="Purple", trim=("Red", 0.0175, 0.0055))
F.tabard(0.384, 0.222, half=(0.056, 0.072), z=([0.200, 0.285, 0.384], [0.178, 0.162, 0.128]), point=0.024, mat="Purple", trim=("Red", 0.0175, 0.0055), chain="tabard1", front=-1)

# Short mantle, open wide in front.
mantle(F, [(0.080, 0.080, 0.078, 0.630, 0, 0, 0, -0.012), (0.168, 0.110, 0.108, 0.600, 0, 0, 0, -0.014), (0.232, 0.130, 0.134, 0.552, 0, 0.004, 0, -0.018), (0.262, 0.150, 0.152, 0.476, 0, 0.032, -0.020, -0.022)],
       "Purple", ("Red", 0.0185, 0.0055), open_=48, folds=0, depth=0.0, nu=37, fine=6)

# Neck cloth: two folds that meet in a point.
a = np.radians(np.linspace(-180, 180, 37))
near = np.clip(1 - np.abs(np.degrees(a)) / 75, 0, 1)
G = []
for v in (0, 0.07, 0.20, 0.36, 0.46, 0.60, 0.80, 1):
    top = 0.688 - 0.042 * near ** 1.2
    low_ = 0.610 - 0.062 * near ** 1.1
    out = np.interp(v, [0, 0.07, 0.20, 0.36, 0.46, 0.60, 0.80, 1], [-0.005, 0.004, 0.006, 0.0, 0.004, 0.012, 0.012, 0.0])
    y = top + (low_ - top) * v
    rx, rf, rb = 0.092 + 0.010 * v + out, 0.122 + 0.002 * v + out, 0.082 + 0.012 * v + out
    G.append(np.stack([rx * np.sin(a), y, np.where(np.cos(a) > 0, rf, rb) * np.cos(a) * (1 + 0.02 * near ** 6) - 0.014], -1))
F.cloth("neckcloth", "chest", "Red", np.array(G), 0.006, 60, (0, 0.62, -0.02))

# Fur over the shoulders.
strokes(F.picture("zogzog_fur.png"), root="#74503a", body="#a88062", light="#c39c7c", tip="#d8b797", contrast=0.12, hairs=2200)
HALF = [(30, (0.066, 0.612, 0.112), (0.084, 0.552, 0.128)), (52, (0.086, 0.655, 0.080), (0.166, 0.566, 0.104)), (90, (0.094, 0.680, -0.018), (0.236, 0.580, -0.026)), (132, (0.074, 0.688, -0.070), (0.200, 0.578, -0.140))]
KEYS = HALF + [(180, (0.0, 0.690, -0.090), (0.0, 0.572, -0.180))] + [(360 - g, tuple(np.array(p) * [-1, 1, 1]), tuple(np.array(q) * [-1, 1, 1])) for g, p, q in HALF[::-1]]
fur_collar(F, "fur", KEYS, [(0.28, 1.12, 11, 1.0), (0.02, 0.90, 9, 1.0), (-0.14, 0.58, 7, 0.85)], bulge=0.050, thick=0.036, lean=14, seed=4, front=0.75, region="capelet", jitter=0.16, longest=(180, 0.14, 24), shadow=0.17, split=0.50, blunt=1.10, across=6, along=7, uneven=0.18)

# Necklace.
n = v3(0, 0.10, 1)
small_skull(F, v3(0, 0.531, 0.139), v3(0, -0.05, 1), 0.060)
for s in (1, -1):
    at_s = lambda x, y, z: v3(x * s, y, z)
    bead(F, at_s(0.063, 0.592, 0.126), 0.0098, "Leather", sides=10, rows=6)
    bead(F, at_s(0.048, 0.571, 0.135), 0.0112, "Bead")
    bead(F, at_s(0.0305, 0.555, 0.139), 0.0100, "Leaf")
    for x, y, z in ((0.0555, 0.582, 0.131), (0.0395, 0.562, 0.138), (0.0400, 0.549, 0.138)):
        bead(F, at_s(x, y, z), 0.0048, "Gold", sides=8, rows=5)
    tooth(F, at_s(0.066, 0.588, 0.130), at_s(0.094, 0.534, 0.128), 0.0140)
    tooth(F, at_s(0.0440, 0.557, 0.138), at_s(0.0570, 0.490, 0.140), 0.0128)
    bead(F, at_s(0.0915, 0.531, 0.130), 0.0042, "Gold", sides=8, rows=5)
    soft_leaf(F, at_s(0.0915, 0.529, 0.131), v3(0.02 * s, -1, 0.06), v3(0.25 * s, 0.05, 1), 0.072, 0.0165, "EarIn" if s > 0 else "Leaf", "chest", steps=8, tone=(1.1, 0.92, 0.55) if s > 0 else None)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    wide_sleeve(F, s, r=(0.052, 0.062, 0.075), end=0.42, mat="Purple", hem=("Red", 0.0190, 0.0060), fold=0.0025, lead=0.03, rows=8, count=20, sag=0.016)
    F.arm(s, "Skin", r=(0.040, 0.038, 0.037, 0.032), wrinkles=0, tris=300, to=0.92, uv=0.004)
    F.fist(s, "Skin", 1.10, tris=700, uv=0.004, tint=(0.70, 0.72, 0.60), second=s > 0)

# ---------------------------------------------------------------- legs
F.trousers("Purple", hip_r=(0.146, 0.060, 0.114), r=(0.074, 0.082, 0.076, 0.050), puff=0.004, folds=0.003, tris=900)
for s in (1, -1):
    F.stomper(s, size=(0.86, 0.86, 0.85), mat="Leather", toe="Leather", sole="Leather", rivets=(), tint=(0.96, 0.62), tris=620)
    F.leg_ring("boot_shaft", s, "Leather", ((0.060, 0.120), (0.066, 0.104), (0.070, 0.084), (0.074, 0.066)), count=20)
    F.leg_ring("boot_cuff", s, "Leather", ((0.066, 0.1690), (0.0800, 0.1705), (0.0850, 0.1660), (0.0860, 0.1400), (0.0850, 0.1130), (0.0800, 0.1080), (0.066, 0.1090)), count=26)
    t = TAG[s]
    an, kn = F.j("foot_" + t), F.j("shin_" + t)
    m = rot((0, 1, 0), 9 * s)
    for i in range(8):
        g = D(45 * i + 10)
        d = m @ v3(math.sin(g), 0, math.cos(g))
        c = an + (kn - an) * ((0.140 - an[1]) / (kn[1] - an[1]))
        F.add("stud", "shin", "Steel", *dome(c + d * 0.0865, d, 0.0115, 0.0085, 10, 3), side=t)

# ---------------------------------------------------------------- staff
U = 0.00083
y = lambda px: (560 - px) * U
bone_shaft(F, y(990), y(396), [y(q) for q in (828, 718, 612, 505)], r=0.0148, knob=0.0225)
F.lathe("staff_wood", "Leather", [(0.0140, y(398)), (0.0150, y(380)), (0.0142, y(345)), (0.0158, y(300)), (0.0170, y(262)), (0.0190, y(236)), (0.0150, y(222))], 10, crease=70)
for a, b in ((330, 300), (300, 268)):
    F.lathe("staff_wrap", "Red", [(0.0150, y(a)), (0.0235, y(a - 4)), (0.0250, y((a + b) / 2)), (0.0235, y(b + 4)), (0.0150, y(b))], 14, crease=70)
horned_crystal(F, y(236), [(0.004, 0.0), (0.026, 0.022), (0.052, 0.058), (0.058, 0.092), (0.044, 0.116), (0.026, 0.122)], gem=(0.0325, 0.040, 0.108, 0.178), wood="Leather")
W = F.bones["weapon"][1]
soft_leaf(F, F.wp((0.004, y(262), 0.018)), W @ v3(0, 0.05, 1), W @ v3(0.2, 1, 0), 0.070, 0.0120, "Leaf", "weapon", bend=-0.55)
F.save()
