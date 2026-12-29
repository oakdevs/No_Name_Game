"""Goblin raider: young, freckled, floppy brown cap, orange scarf and short cape, leather tunic, recurve bow and quiver."""
from face_drawn import drawn_face
from hair_paint import columns
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import buckle
from parts_goblin import *
from parts_orc import *
from parts_robe import collar

LIMB = [(0.0, 0.0), (0.062, -0.003), (0.130, 0.012), (0.200, 0.022), (0.268, 0.000), (0.330, -0.042), (0.388, -0.088)]
SKELETON = {
    "hip": (0.062, 0.480, 0.000), "knee": (0.090, 0.285, 0.010), "ankle": (0.120, 0.100, -0.008),
    "shoulder": (0.112, 0.730, -0.012), "elbow": (0.170, 0.610, -0.022), "hand": (0.218, 0.475, 0.020),
    "neck": (0, 0.869, -0.040), "waist": 0.590,
    "weapon": bow_table(LIMB, -0.084),
    "cape": [(0.080, 0.765, -0.072), (0.110, 0.580, -0.125), (0.160, 0.390, -0.170)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.560, 0.088), (0, 0.455, 0.116), (0, 0.360, 0.122)])},
}
F = Orc("goblin_raider", SKELETON, {
    "Skin": painted("goblin_raider_face.png", 0.60, 0.10, faces=4), "Hair": painted("goblin_raider_hair.png", 0.66, 0.06), "EarIn": matte("#c87a58", 0.70),
    "Hat": matte("#9a6238", 0.86), "Cloth": matte("#d0560f", 0.80), "Leather": matte("#573424", 0.64), "Boot": matte("#6a4028", 0.60), "Beige": matte("#b98a56", 0.82),
    "Trousers": matte("#452a20", 0.80), "Gold": GOLD, "Steel": metal("#aca2a4", 0.34, 0.72), "Dark": matte("#32211b", 0.72), "Wood": matte("#8d4d28", 0.52),
})

# ---------------------------------------------------------------- head
FACE = ((0.7735, 0.0080), (0.7800, 0.0190), (0.7930, 0.0300), (0.8060, 0.0390), (0.8195, 0.0470), (0.8417, 0.0580), (0.8595, 0.0620), (0.8790, 0.0650), (0.9040, 0.0670), (0.9350, 0.0660), (0.9500, 0.0630))
H = goblin_head(F, FACE, scale=1.0, nose=None)
drawn_face(H, "goblin_raider_face.png", "faces_goblin_raider.png", marks=(204, 358, 474), outline=FACE, rose=0.0, gain=0.92, warm=1.05, hide=[
    [(-0.090, 0.970), (0.004, 0.970), (-0.018, 0.936), (-0.045, 0.926), (-0.090, 0.918)],
    [(-0.090, 0.940), (-0.053, 0.930), (-0.058, 0.900), (-0.0625, 0.880), (-0.064, 0.840), (-0.090, 0.840)], [(0.090, 0.940), (0.053, 0.930), (0.058, 0.900), (0.0625, 0.880), (0.064, 0.840), (0.090, 0.840)]])
tone_skin(F.picture("goblin_raider_face.png"), (0.82, 0.96, 0.86))
H.build(2300, hide=lambda c: (c[:, 1] > 0.955 - 0.42 * (0.05 - c[:, 2])))
# The pale drop on the left cheek.
p, n = H.ring(np.array([0.8440]), np.array([D(46)]))
q = dome(v3(0, 0, 0), n[0], 0.0048, 0.0034, 10, 3)
k = 1 + 0.55 * np.clip(q[0][..., 1:2] / 0.0048, 0, 1)
F.add("drop", "head", "Steel", H.place(p[0]) + q[0] * np.concatenate([2 - k, k * 1.25, 2 - k], -1), q[1], None, 1.0)
goblin_ears(H, length=0.158, half=0.036, way=(0.95, 0.26, -0.32), root=(0.070, 0.866, -0.012), curl=0.006)

R1, R2, R3 = ("#1e120d", "#3e271c", "#63422f", "#352118"), ("#1b100c", "#372219", "#553828", "#2e1c14"), ("#22150f", "#46301f", "#6e4c36", "#3b261b")
columns(F.picture("goblin_raider_hair.png"), [R1, R2, R3, R1, R2, R3, R2, R1])
H.hair_cap(radii=(0.090, 0.098, 0.106), center=(0, 0.915, -0.026), cut=(0.950, 0.060, 0.80, 0.55), tint=0.8, ears=False, tris=420)
L = Locks(seed=5)
N_ = dict(center=(0, 0.90, -0.02), steps=8, sides=5, root=0.7, belly=0.40, point=1.5)
# Fringe: combed from her left over the brow to the right, then strands before the ears.
for a, b, c, d, w in (((0.026, 0.962, 0.082), (-0.004, 0.952, 0.097), (-0.038, 0.931, 0.090), (-0.066, 0.898, 0.066), 0.026), ((0.010, 0.964, 0.084), (-0.024, 0.950, 0.094), (-0.056, 0.920, 0.078), (-0.077, 0.876, 0.050), 0.028),
                      ((-0.018, 0.964, 0.082), (-0.050, 0.946, 0.084), (-0.076, 0.910, 0.058), (-0.084, 0.858, 0.034), 0.028), ((-0.046, 0.962, 0.066), (-0.076, 0.930, 0.056), (-0.088, 0.890, 0.036), (-0.080, 0.838, 0.026), 0.026),
                      ((0.030, 0.962, 0.082), (0.050, 0.948, 0.086), (0.070, 0.918, 0.066), (0.078, 0.876, 0.046), 0.026), ((0.046, 0.962, 0.070), (0.076, 0.930, 0.060), (0.088, 0.890, 0.040), (0.074, 0.838, 0.036), 0.026)):
    a, b = v3(*a) * [1, 1, 0.92], v3(*b) * [1, 1, 0.97]
    L.add([a, b, c, d], w, 0.017, **N_)
# Neck: short tufts that turn outwards.
for g, y, out in ((96, 0.842, 0.022), (-96, 0.842, 0.022), (112, 0.820, 0.028), (-112, 0.820, 0.028), (130, 0.806, 0.026), (-130, 0.806, 0.026), (148, 0.796, 0.020), (-148, 0.796, 0.020), (166, 0.792, 0.016), (-166, 0.792, 0.016), (180, 0.800, 0.020), (120, 0.850, 0.030), (-120, 0.850, 0.030), (155, 0.835, 0.026), (-155, 0.835, 0.026)):
    q = lambda r, h, turn=0: v3(math.sin(D(g + turn)) * r * 0.88, h, -0.022 + math.cos(D(g + turn)) * r)
    L.add([q(0.090, 0.912), q(0.106, 0.880), q(0.098, y + 0.022, 3), q(0.092 + out, y, 8)], 0.0270, 0.0170, **N_)
H.locks(L, hide=False)


# Cap: a rolled band, the crown, and the empty end that hangs down behind on the left.
def slope(p):  # height above the lower edge of the cap, which sinks towards the back
    return p[..., 1] - (0.944 + 0.36 * np.minimum(p[..., 2] - 0.095, 0)) - 0.05 * np.abs(p[..., 0])


def crown(p):
    d = ball(p, (0, 0.945, -0.022), (0.115, 0.106, 0.123))
    d = join(d, bone(p, (0.004, 0.985, -0.030), (0.034, 1.012, -0.085), 0.082, 0.062), 0.030)
    d = join(d, chain(p, [v3(0.044, 1.010, -0.084), v3(0.088, 0.992, -0.126), v3(0.112, 0.944, -0.150), v3(0.112, 0.898, -0.150)], [0.052, 0.040, 0.026, 0.008], 0.006), 0.022)
    e = p[..., 1] + 0.30 * p[..., 2] - 0.25 * p[..., 0]
    return d - 0.0045 * np.sin(e * 2 * np.pi / 0.040) * smoothstep(0.985, 1.005, p[..., 1])


def band(p):
    h = slope(p)
    d = ball(p, (0, 0.940, -0.022), (0.124, 0.112, 0.133))
    return np.maximum(d, np.abs(h - 0.024) - 0.0235 + 0.010 * smoothstep(-0.012, 0.004, d))


cap = lambda p: join(np.maximum(crown(p), 0.018 - slope(p)), band(p), 0.0035)
P, N = field_mesh(cap, (-0.142, 0.840, -0.215), (0.168, 1.095, 0.128), 0.0044, 2100)
H.add("cap", "Hat", P, N, ao=0.8)
way = np.array([on_cap(H, cap, 47 + 2 * i, 0.946 + 0.0100 * i, 0.0004)[0] for i in range(6)])
nn = np.array([on_cap(H, cap, 47 + 2 * i, 0.946 + 0.0100 * i)[1] for i in range(6)])
H.add("seam", "Dark", *sweep(way, half_round(0.0022, 0.0012, 3), nn, crease=80), ao=0.3)
for i in (1, 2, 4):
    a, n = on_cap(H, cap, 42 + 2 * i, 0.946 + 0.0100 * i)
    b, _ = on_cap(H, cap, 52 + 2 * i, 0.948 + 0.0100 * i)
    stitch(H, a, b, n, r=0.0016, h=0.0026, mat="Dark")

# ---------------------------------------------------------------- body
F.trunk([(0.470, 0.090, 0.074, 0.076), (0.520, 0.092, 0.076, 0.078), (0.575, 0.088, 0.074, 0.072), (0.650, 0.094, 0.080, 0.074), (0.715, 0.100, 0.080, 0.078), (0.765, 0.088, 0.064, 0.070), (0.805, 0.052, 0.048, 0.050)])
F.bare_trunk(0.470, 0.800, "Leather", rows=9, count=26)
F.sash("lapel", [(66, 0.766), (40, 0.735), (14, 0.690), (-6, 0.650), (-22, 0.600)], "Leather", w=0.030, h=0.0050, n=12, off=0.0015)
F.sash("strap", [(-66, 0.772), (-42, 0.738), (-14, 0.692), (10, 0.650), (34, 0.612), (56, 0.584)], "Boot", w=0.026, h=0.0065, n=16, off=0.0050)
F.sash("strap", [(56, 0.584), (100, 0.600), (150, 0.640)], "Boot", w=0.026, h=0.0065, n=8, off=0.0040)
p, n = F.skin_at(np.array([0.666]), np.array([D(2)]), 0.0120)
buckle(F, p[0], n[0], (1, 1, 0), (0.0270, 0.0270), wire=0.0085)
F.belt(0.572, "Boot", w=0.036, off=0.008, buckle=None)
c = F.T.on(np.array([0.572]), np.array([0.0]), 0.0185)[0][0]
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0250, 0.0270), wire=0.0085)
collar(F, [(0.047, 0.047, 0.046, 0.842, -0.034), (0.049, 0.050, 0.048, 0.820, -0.032), (0.056, 0.058, 0.054, 0.800, -0.026)], "Leather", ("Leather", 0.0080, 0.0040), slit=10, deep=0.012)
# Tunic below the belt: two halves, the forked orange cloth between them.
for s in (1, -1):
    G = F.skirt("skirt", 0.570, 0.412, (0.090, 0.078), (0.128, 0.112), "Leather", folds=3, fold=0.004, region="robe", nu=15, nv=6, a0=17 if s > 0 else -178, a1=178 if s > 0 else -17, trim=("Leather", "lb" if s > 0 else "br", 0.0090, 0.0035))
v, u = np.linspace(0, 1, 8), np.linspace(-1, 1, 9)
low = np.interp(np.abs(u), [0, 0.18, 0.72, 0.90, 1.0], [0.424, 0.414, 0.358, 0.385, 0.415])
G = np.array([np.stack([u * (0.031 + 0.012 * a), 0.566 + (low - 0.566) * a, np.interp(0.566 + (low - 0.566) * a, [0.35, 0.46, 0.57], [0.122, 0.117, 0.089]) - 0.006 * u ** 2], -1) for a in v])
F.cloth("front_cloth", "dyn:tabard0", "Cloth", G, 0.005, 60, (0, 0.45, 0))
# Pouch on the right hip.
c = v3(-0.082, 0.528, 0.092)
out = unit(v3(-0.52, 0, 1))
x = np.cross(UP, out)
ring = lambda y, w, d, k=1.0: [c + UP * y + x * (np.sign(math.sin(b)) * abs(math.sin(b)) ** 0.45 * w * k) + out * (np.sign(math.cos(b)) * abs(math.cos(b)) ** 0.45 * d * k) for b in np.linspace(0, 2 * np.pi, 17)[:-1]]
F.tube("pouch", "tasset", "Boot", np.array([ring(-0.046, 0.0004, 0.0004), ring(-0.046, 0.034, 0.013), ring(-0.038, 0.041, 0.019), ring(0.020, 0.039, 0.019), ring(0.036, 0.035, 0.016), ring(0.040, 0.0004, 0.0004)]), 42, side="r")
flap = np.array([[c + UP * (0.042 - 0.050 * t * (1 - 0.10 * abs(q) ** 3)) + x * q * 0.0420 + out * (0.0215 * smoothstep(-0.05, 0.25, t) + 0.0015) for q in np.linspace(-1, 1, 7)] for t in (0, 0.12, 0.35, 0.7, 1.0)])
F.plate("pouch_flap", "tasset", flap, "Boot", tuple(c), 0.005, trim=("Boot", "lbr", 0.0065, 0.0025), side="r")
F.add("pouch_button", "tasset", "Gold", *dome(c + out * 0.0235 + UP * 0.006, out, 0.0085, 0.0060, 10, 3), side="r")

# ---------------------------------------------------------------- scarf and cape
F.cowl([cloth_roll(0.073, 0.063, 0.826, front=0.030, z=-0.029, r=0.0205, tilt=0.004, turn=10), cloth_roll(0.096, 0.080, 0.802, front=0.040, side=0.006, z=-0.024, r=0.0225, tilt=-0.006, turn=-14),
        cloth_roll(0.120, 0.094, 0.776, front=0.048, back=0.014, side=0.018, z=-0.018, r=0.0240, tilt=0.005, turn=10)], base=(0.112, 0.056, 0.092), mat="Cloth", tris=2800, blend=0.012, cell=0.005)
F.cape("Cloth", width=(0.088, 0.128, 0.176), wrap=(64, 76, 86), depth=(0.046, 0.074, 0.110), z=(-0.066, -0.078, -0.088), hem=0.382, top=0.768, folds=5, fold=0.026, wave=0.010, nu=27, nv=8, shade=0.38)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = (F.j(b + t) for b in ("uarm_", "farm_", "hand_"))
    F.arm(s, "Beige", r=(0.046, 0.040, 0.038, 0.030), wrinkles=0.0034, tris=380, to=0.72)
    G = F.shoulder_plate("cap_sleeve", s, [(0.004, 0.053), (0.036, 0.046), (0.055, 0.020), (0.071, -0.026)], (-180, 180), center=(0.004, 0.002, 0.0), lean=(0.55, 0.83, 0.02), mat="Leather", closed=True, thick=0.006, nu=25, nv=6, back=True, trim=("Leather", "b", 0.0110, 0.0040))
    ax, o, fwd = F.shoulder_frame(s, (0.55, 0.83, 0.02))
    d = unit(o * 0.30 + fwd)
    F.add("sleeve_rivet", "pauldron", "Steel", *dome(sh + v3(0.004 * s, 0.002, 0) + d * 0.0645 - ax * 0.006, d, 0.0080, 0.0060, 9, 2), side=t)
    F.limb_wrap(s, sh, el, 0.86, 1.10, (0.0445, 0.0440), "Boot", "farm", folds=1, h=0.0045, name="elbow_band")
    F.limb_wrap(s, el, wr, 0.14, 0.70, (0.0400, 0.0350), "Beige", "farm", folds=4, h=0.0055, tilt=0.003)
    F.fist(s, "Skin", 0.93, tris=720, uv=0.004, tint=(0.70, 0.72, 0.60))

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.086, 0.060, 0.074), r=(0.054, 0.051, 0.052, 0.044), folds=0.0046, tris=780)
for s in (1, -1):
    F.stomper(s, size=(0.76, 0.82, 0.86), mat="Boot", toe="Boot", sole="Boot", rivets=(), tint=(0.94, 0.78), tris=520)
    F.leg_ring("boot_shaft", s, "Boot", ((0.044, 0.196), (0.050, 0.180), (0.052, 0.150), (0.056, 0.120)), count=18)
    F.leg_ring("boot_wrap", s, "Beige", ((0.046, 0.248), (0.054, 0.249), (0.0585, 0.240), (0.0585, 0.230), (0.0555, 0.226), (0.0595, 0.221), (0.0595, 0.207), (0.0560, 0.203), (0.0600, 0.198), (0.0600, 0.183), (0.0560, 0.177), (0.046, 0.178)), count=20)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.002, 0.632, -0.170), v3(-0.094, 0.812, -0.160)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (a, b, h) in enumerate(((-.019, .006, .088), (.002, .016, .100), (.021, .004, .086), (.000, -.016, .094))):
        w = unit(d + x * a * 6 + y * b * 6)
        arrow(add, mouth + x * a + y * b + w * h, -w, x + y * 0.4 * i, h + 0.030, fletch=(("Cloth", 20), ("Cloth", 140), ("Cloth", 260)), size=(0.050, 0.0175), head=None, ring=None, back=0.012, sides=5)


quiver(F, low, high, (0.0390, 0.0410), "Leather", trim="Boot", bands=(0.0, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Dark")
lacing(F, low, high, (0.0390, 0.0410))
bow(F, LIMB, w=(0.0120, 0.0125, 0.0070), d=(0.0130, 0.0125, 0.0070), string=(-0.084, 0.0017), grip_="Dark", rings=None, tips=None, grip_y=(-0.050, 0.050), string_mat="Dark", steps=16)
for s in (1, -1):
    for i in range(3):
        y = (0.056 + i * 0.0100) * s
        F.lathe("bow_binding", "Beige", [(0.0110, y - 0.0052), (0.0160, y - 0.0036), (0.0165, y), (0.0160, y + 0.0036), (0.0110, y + 0.0052)], 10, crease=70, at_=(0, 0, np.interp(abs(y), [q[0] for q in LIMB], [q[1] for q in LIMB])))
    for i in range(2):
        y = (0.350 + i * 0.0080) * s
        F.lathe("bow_binding", "Beige", [(0.0070, y - 0.0044), (0.0108, y - 0.0030), (0.0108, y + 0.0030), (0.0070, y + 0.0044)], 8, crease=70, at_=(0, 0, np.interp(abs(y), [q[0] for q in LIMB], [q[1] for q in LIMB])), region="bow")
F.save()
