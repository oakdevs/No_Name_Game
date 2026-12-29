"""Rattlebones: grinning skeleton in a black suit, torn red hood and cape, rusty shoulder plates and bracers, notched sword and round wooden shield."""
from parts import *
from parts_props import *
from parts_poles import outline_blade
from parts_shroud import loft, shroud
from parts_skeleton import gloved_bones, knee, rib_cage, shin, skull, skull_faces, skull_mesh, spine
from parts_tattered import Weathered, ragged, torn, unseen, valleys

SCALE, NECK = 1.03, v3(0, 0.873, -0.040)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (0.080, 0.520, 0.000), "knee": (0.106, 0.330, 0.010), "ankle": (0.128, 0.122, -0.006),
    "shoulder": (0.150, 0.778, -0.012), "neck": tuple(NECK), "waist": 0.560,
    "elbow": (0.232, 0.640, -0.026), "hand": (0.236, 0.580, 0.120),       # the shield arm rests bent
    "elbow_r": (-0.224, 0.640, -0.022), "hand_r": (-0.286, 0.484, 0.022),  # the other one hangs
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.500, "base": 0.120},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.080, "held": -0.010},
    "cape": [(0.120, 0.800, -0.090), (0.178, 0.570, -0.135), (0.270, 0.170, -0.140)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.545, 0.118), (0, 0.42, 0.140), (0, 0.280, 0.148)])},
}
F = Fighter("rattlebones", SKELETON, {
    "Skin": painted("rattlebones_face.png", 0.66, 0.16, faces=4), "Bone": matte("#e6c8a2", 0.62), "Suit": matte("#2b2628", 0.82),
    "Rust": {**painted("rattlebones_metal.png", 0.46, 0.05), "metallic": 0.35}, "Cloak": matte("#9e1720", 0.84), "Leather": matte("#74331f", 0.60),
    "Steel": metal("#bdb2b6", 0.34, 0.6), "Boot": matte("#3b3132", 0.58), "Grip": matte("#4f2c20", 0.66), "Wood": matte("#9a5a34", 0.70), "Lining": matte("#3a0a10", 0.90),
})
Weathered(F, "rattlebones_metal.png", "Rust", swap={"Gold": "Steel"}, steel=("#8c7e84", "#9c5a3e", 0.055), blade=("#cbbfc4", "#ae6440", 0.035), border=("#a58d86", "#9c5a3c", 0.10), cuff=("#7a605c", "#8e5038", 0.05))

# ---------------------------------------------------------------- head
H = F.head(field=skull(), shape={"ear": 0}, scale=SCALE)
OUTLINE = ((0.7775, 0.018), (0.785, 0.034), (0.797, 0.0455), (0.820, 0.0470), (0.845, 0.0520), (0.853, 0.0600), (0.8625, 0.0755), (0.875, 0.0705), (0.885, 0.0685), (0.900, 0.0725), (0.910, 0.0700), (0.930, 0.0610), (0.950, 0.0480), (0.965, 0.0340), (0.975, 0.0180))
skull_faces(H, "rattlebones_face.png", "faces_skeleton.png", marks=(195.5, 354, 493), outline=OUTLINE, body=skull(filled=True), warm=1.5, squeeze={"hurt": (0.842, 0.7600)}, wide={"hurt": 16}, hood=0.955,
            side=dict(sheet="side_skeleton.png", eye=106, chin=198, teeth=(0.051, 0.038), zero=(25, 0.0955),
                      back=((0.7765, 0.078), (0.784, 0.052), (0.790, 0.029), (0.801, 0.017), (0.812, 0.009), (0.852, 0.004), (0.868, -0.004), (0.897, 0.018), (0.953, 0.042), (0.985, 0.080)),
                      front=((0.775, 0.084), (0.785, 0.087), (0.800, 0.084), (0.820, 0.084), (0.840, 0.080), (0.855, 0.078), (0.868, 0.084), (0.878, 0.085), (0.886, 0.096), (0.900, 0.094), (0.930, 0.080), (0.953, 0.062), (0.970, 0.045), (1.000, 0.030))))
skull_mesh(H, 3500, hide=lambda c: (c[:, 2] < -0.040) | (c[:, 1] > 0.985))
turned_piece(F, "neck_core", "neck", "Suit", [(0.034, 0), (0.034, 0.075), (0.040, 0.105), (0.052, 0.135), (0.0005, 0.150)], NECK + v3(0, -0.075, 0.012), (0, 1, 0), 14)
# Hood, traced from front and side view in the head's space.
HOOD = [(1.005, .046, .074, -.050), (1.000, .052, .078, -.056), (.985, .067, .092, -.082), (.970, .079, .098, -.102), (.950, .086, .100, -.122), (.925, .091, .100, -.134), (.900, .097, .100, -.134),
        (.870, .107, .098, -.140), (.840, .121, .096, -.154), (.820, .131, .095, -.160), (.800, .1285, .094, -.156), (.780, .117, .090, -.140), (.760, .102, .085, -.122), (.730, .090, .080, -.108), (.695, .084, .070, -.102)]
EDGE = [(1.040, .130), (.985, .094), (.953, .052), (.925, .033), (.897, .019), (.852, -.008), (.819, -.022), (.796, -.014), (.774, .014), (.751, .042), (.733, .060), (.715, .078), (.690, .090)]
rows = [(AT(0, y, 0)[1], w * SCALE, AT(0, 0, a)[2], AT(0, 0, b)[2]) for y, w, a, b in HOOD]
body = loft(rows, 1.6)


def dent(p):
    """The end that hangs over behind, the crease under it, and the ridge as it falls off to both ends."""
    d = body(p)
    ridge = np.interp((p[..., 2] - NECK[2]) / SCALE - 0.042, [-0.130, -0.085, -0.050, -0.015, 0.015, 0.045, 0.070, 0.095], [0.967, 0.993, 1.010, 1.021, 1.025, 1.020, 1.005, 0.980]) - 0.40 * np.abs(p[..., 0]) / SCALE
    cut = np.maximum(d, (p[..., 1] - NECK[1] - SCALE * (ridge - 0.801)) * 0.75)
    tip = chain(p, [AT(0, 0.962, -0.066), AT(0, 0.944, -0.112), AT(0, 0.917, -0.152)], [0.046, 0.029, 0.007])
    return join(cut, tip, 0.014) - d + 0.012 * np.exp(-((p[..., 1] - AT(0, 0.893, 0)[1] - 0.55 * np.abs(p[..., 0])) / 0.012) ** 2) * smoothstep(-0.02, -0.09, p[..., 2])


_, rim_ = shroud(F, rows, [(AT(0, y, 0)[1], AT(0, 0, z)[2]) for y, z in EDGE], "Cloak", trim=("Cloak", 0.0200, 0.0065), power=1.6, inside="Lining", solid=AT(0, 0.990, 0)[1], thick=0.009, tris=2000, region="neck", dent=dent, points=45)
a, b = rim_[0], rim_[-1]  # where the two edges cross on the chest
F.add("hood_knot", "neck", "Cloak", *sweep(np.array([a + (a - b) * 0.25 + v3(0, 0.006, -0.002), a + v3(0, 0, 0.001), (a + b) / 2 + v3(0, -0.007, 0.004), b + v3(0, 0, 0.001), b + (b - a) * 0.25 + v3(0, 0.006, -0.002)]), bar(0.0200, 0.0155, 0.3, 0.6), v3(0, 0.25, 1), crease=70))

# ---------------------------------------------------------------- trunk
F.trunk([(0.500, 0.096, 0.086, 0.080), (0.560, 0.096, 0.086, 0.080), (0.630, 0.098, 0.092, 0.084), (0.700, 0.108, 0.098, 0.090), (0.760, 0.112, 0.092, 0.090), (0.805, 0.090, 0.068, 0.078), (0.835, 0.060, 0.046, 0.054)])
F.cuirass(0.520, 0.832, "Suit", count=24)
rib_cage(F, 0.776, 0.612, [(0.738, 0.716, 72), (0.700, 0.668, 74), (0.664, 0.626, 66)], breast=(0.0195, 0.0120), plate=(0.0120, 0.0225), collar=(0.768, 0.784, 62))
spine(F, 0.780, 0.590)
turned_piece(F, "neck_ring", "chest", "Rust:steel", [(0.050, -0.017), (0.062, -0.018), (0.066, -0.013), (0.066, 0.013), (0.062, 0.018), (0.050, 0.017), (0.049, -0.002)], (0, 0.832, -0.012), (0, 1, 0.06), 22, crease=38)
for i in range(7):
    a = D(-84 + 28 * i)
    d = v3(math.sin(a), 0, math.cos(a))
    F.add("neck_stud", "chest", "Steel", *dome(v3(0, 0.832 - 0.06 * d[2] * 0.066, -0.012) + d * 0.0655, d, 0.0062, 0.0045, 7, 2))
# Belt in two layers with its big buckle.
F.belt(0.561, w=0.052, off=0.020, buckle="Steel", size=(0.039, 0.036))
for s in (1, -1):
    F.trunk_band("belt_wing", 0.561, *sorted((40 * s, 112 * s)), "Leather", 0.062, 0.0080, 0.026, 11)
    p, n = F.T.on(np.array([0.561]), np.array([D(58) * s]), 0.034)
    F.add("belt_stud", "torso", "Steel", *dome(p[0], n[0], 0.0105, 0.0080, 10, 3))
    p, n = F.T.on(np.array([0.561, 0.561]), np.array([D(27) * s, D(34) * s]), 0.0285)
    for q, m in zip(p, n):
        F.add("belt_hole", "torso", "Suit", *dome(q, m, 0.0036, 0.0010, 7, 1))

# ---------------------------------------------------------------- cape, folds behind, clasp
MID = (0, 0.45, 0.10)
with unseen(F):
    G = F.cape(mat="Cloak", width=(0.118, 0.190, 0.262), wrap=(62, 84, 98), depth=(0.056, 0.092, 0.160), z=(-0.076, -0.088, -0.098), hem=0.128, top=0.806, folds=5, fold=0.044, wave=0.004, nu=45, nv=11)
HEM = [(0, .84), (.03, .97), (.065, .82), (.09, .90), (.13, .80), (.17, .93), (.215, .80), (.25, .94), (.29, .84), (.335, .97), (.375, .82), (.41, .90), (.44, .86), (.50, 1.0), (.545, .84), (.58, .91), (.62, .80), (.665, .96), (.71, .84), (.75, .92), (.79, .79), (.835, .95), (.87, .82), (.91, .92), (.94, .80), (.97, .98), (1, .86)]
G, v = ragged(G, HEM)
torn(F, "cape", "cape", "Cloak", G, MID, slits=[(5, 5, 9, 0.016), (14, 6, 9, 0.014), (28, 5, 9, 0.016), (38, 5, 8, 0.016)], tone=valleys(G, MID, 0.55, 0.009), share=smoothstep(0.0, 0.35, v))
F.cowl([
    v_roll(0.108, 0.098, 0.826, front=0.044, back=0.010, z=-0.030, r=0.019, r_front=0.014, wide=(82, 80)),
    v_roll(0.128, 0.110, 0.804, front=0.040, back=0.044, z=-0.030, r=0.019, r_front=0.013, wide=(78, 85)),
    v_roll(0.118, 0.102, 0.782, front=0.006, back=0.080, z=-0.040, r=0.016, r_front=0.004, wide=(80, 85)),
], base=None, tris=1250)
c, n = v3(0.082, 0.742, 0.094), unit(v3(0.42, 0.10, 1))
x = unit(np.cross(v3(0, 1, 0), n))
y = np.cross(n, x)
F.add("clasp", "chest", "Steel", *solid([(-0.0215, 0.022), (0.0215, 0.022), (0.004, -0.030), (-0.004, -0.030)], 0.0100, (c, x, y, n), 0.18))
F.add("clasp_heart", "chest", "Rust:border", *solid([(-0.0125, 0.014), (0.0125, 0.014), (0.0, -0.018)], 0.0075, (c + n * 0.0075, x, y, n), 0.30, 0.5))

# ---------------------------------------------------------------- arms
corner = lambda ph: -0.016 * np.clip(1 - np.abs(np.abs(ph) - 92) / 40, 0, 1) + 0.006 * np.cos(np.radians(ph))
for s in (1, -1):
    t = TAG[s]
    F.shoulder_plate("lame", s, [(0.062, -0.004), (0.078, -0.034), (0.088, -0.070)], (-118, 118), region="lame", nv=4, nu=17, dip=corner, mat="Rust:steel", trim=("Rust:border", "lbr", 0.0165, 0.0065), rivets=[(0.90, 0.50, 0.0068), (0.10, 0.50, 0.0068)], rivet_mat="Steel")
    F.shoulder_plate("pauldron", s, [(0.001, 0.052), (0.044, 0.045), (0.074, 0.020), (0.088, -0.016)], (-122, 122), closed=True, nu=19, dip=corner, mat="Rust:steel", trim=("Rust:border", "b", 0.0165, 0.0070), rivets=[(0.86, 0.72, 0.0110), (0.14, 0.72, 0.0110)], rivet_mat="Steel")
    F.arm(s, "Suit", r=(0.046, 0.044, 0.040, 0.034), to=0.80, tris=420)
    V = F.vambrace(s, r=(0.058, 0.050, 0.045, 0.050), start=0.02, end=0.72, crest=0.034, notch=0.0, mat="Rust:steel", trims=(("Rust:border", 0.0190, 0.0070), ("Rust:border", 0.0170, 0.0070)))
    el, wr, fa = F.forearm_frame(s)[:3]
    W = np.concatenate([V, V[:, :1]], 1)
    for a, k, r in ((52, 0.22, 0.0100), (-52, 0.22, 0.0100), (18, 0.40, 0.0085)):
        p = at(W, (a % 360) / 360, k)
        n = unit(p - el - fa * ((p - el) @ fa))
        F.add("vambrace_stud", "farm", "Steel", *dome(p + n * 0.001, n, r, r * 0.65, 9, 3), side=t)
    gloved_bones(F, s, scale=1.06, sides=7 if s < 0 else 5)

# ---------------------------------------------------------------- hips and legs
F.trousers("Suit", hip_r=(0.098, 0.060, 0.086), r=(0.056, 0.064, 0.052, 0.046), to=0.70, tris=1050)
with unseen(F):
    G = F.skirt("rags", 0.552, 0.352, (0.112, 0.106), (0.160, 0.146), "Cloak", folds=11, fold=0.030, nu=57, nv=8, flare=0.9)
G, v = ragged(G, [(a, 1.0 - q) for a, q in zip(np.linspace(0, 1, 27), (.30, .05, .34, .10, .42, .20, .46, .12, .40, .05, .30, .10, .34, .02, .34, .10, .30, .05, .40, .12, .46, .20, .42, .10, .34, .05, .30))])
torn(F, "rags", "robe", "Cloak", G, (0, 0.45, 0), tone=valleys(G, (0, 0.45, 0), 0.40, 0.007))
# The long strips in the middle hang free.
with unseen(F):
    G = F.tabard(0.548, 0.270, half=(0.052, 0.068), z=([0.56, 0.50, 0.40, 0.26], [0.118, 0.136, 0.152, 0.156]), point=0.0, trim=None, nv=9)
g = np.linspace(0, 1, 19)
G = np.stack([np.stack([np.interp(g, np.linspace(0, 1, 9), row[:, a]) for a in range(3)], -1) for row in G])
G[..., 2] += 0.0100 * np.cos(g * 2 * np.pi * 3)[None] * np.linspace(0.3, 1, 9)[:, None]
G, v = ragged(G, [(0, .52), (.08, .66), (.16, .88), (.24, .62), (.30, .70), (.36, .58), (.44, .80), (.56, 1.0), (.64, .74), (.70, .82), (.78, .54), (.90, .66), (1, .50)])
torn(F, "rag_strip", "dyn:tabard0", "Cloak", G, (0, 0.42, 0), slits=[(5, 4, 6, 0.0045)], tone=valleys(G, (0, 0.42, 0), 0.55, 0.005))
for s in (1, -1):
    t = TAG[s]
    F.tasset("hip_flap", s, 0.548, lambda u: np.interp(u, [0, 0.25, 0.6, 1], [0.528, 0.490, 0.462, 0.470]), 24, 128, r=(0.116, 0.108), off=0.018, flare=0.42, nu=13, nv=4, mat="Leather", trim=("Leather", "lbr", 0.0130, 0.0055))
    q = D(74) * s
    F.add("flap_stud", "tasset", "Steel", *dome(v3(0.150 * math.sin(q), 0.508, 0.142 * math.cos(q)), unit(v3(math.sin(q), 0.35, math.cos(q))), 0.0110, 0.0085, 10, 3), side=t)
    knee(F, s, w=0.053, up=0.050, down=0.036, out=0.072, lift=0.004)
    shin(F, s, 0.306, 0.188, r=0.0172, out=0.048, gap=0.0175)
    F.boot(s, (1.42, 1.16, 1.06), toe="Rust:cuff", sole="Boot", shaft=0.010, shift=0.006)
    F.boot_cuff(s, 0.200, 0.128, 0.068, 0.073, mat="Rust:cuff", name="boot_band", thick=0.008, trim=((1, "Rust:cuff", 0.0120, 0.0050), (3, "Rust:cuff", 0.0160, 0.0060)))
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    c = an + (kn - an) * (0.164 - an[1]) / (kn[1] - an[1])
    for a in (-100, -50, 0, 50, 100, 150, 200):
        d = v3(math.sin(D(a + 25)), 0, math.cos(D(a + 25)))
        F.add("boot_stud", "shin", "Steel", *dome(c + d * 0.0715, d, 0.0110, 0.0080, 9, 2), side=t)

# ---------------------------------------------------------------- sword
K = 0.00066  # metres per pixel of the drawn sword, the fist round row 785
up = lambda row: (785 - row) * K
right = [(22, 0), (60, 12), (110, 26), (160, 35), (182, 36), (192, 20), (200, 22), (212, 36), (300, 37), (388, 37), (396, 22), (404, 20), (416, 37), (520, 37), (632, 37)]
left = [(r, -min(37, z) if z > 34 or r < 170 else -37) for r, z in right]
line = lambda q, k: [(up(r + (10 if r == 22 else 0)), z * K * k) for r, z in q]
mid = [(up(r + (10 if r == 22 else 0)), 0.0) for r, _ in right]
for side_ in (right, left):
    outline_blade(F, "blade", [(up(r), z * K) for r, z in side_], line(side_, 0.52), mid, ("Rust:blade", "Rust:blade"), (0.0058, 0.0075), both_sides=False)
F.lathe("blade_foot", "Rust:border", [(0.0150, up(640)), (0.0275, up(636)), (0.0275, up(616)), (0.0100, up(612))], 12, squash=0.55)
F.lathe("sword_guard", "Rust:border", [(0.010, up(683)), (0.054, up(682)), (0.0600, up(674)), (0.0600, up(644)), (0.054, up(636)), (0.010, up(635))], 24, crease=38, squash=0.72)
F.grip(up(893), up(680), r=0.0148, mat="Grip", pitch=0.0190)
x_ = F.bones["weapon"][1][:, 0]
F.lathe("pommel_neck", "Rust:border", [(0.010, up(898)), (0.0185, up(896)), (0.0185, up(886)), (0.010, up(882))], 12)
turned_piece(F, "pommel", "weapon", "Rust:border", [(0.0005, -0.0125), (0.0230, -0.0125), (0.0275, -0.0080), (0.0275, 0.0080), (0.0230, 0.0125), (0.0005, 0.0125)], F.wp((0, up(932), 0)), x_, 18, crease=38)
for q in (1, -1):
    F.add("pommel_boss", "weapon", "Steel", *dome(F.wp((0.0115 * q, up(932), 0)), x_ * q, 0.0165, 0.0095, 12, 3))

# ---------------------------------------------------------------- shield
R, FACE, BULGE = 0.158, 0.080, 0.022
F.round_shield(R, FACE, BULGE, "Wood", ("Rust:border", 0.030, 0.0100), boss=None, back="Grip", segments=30)
S = F.bones["shield"][1]
top = lambda x, y, u=0.0: F.sp((x, y, FACE + BULGE * (1 - (x * x + y * y) / R ** 2) + u))
for x in (-0.098, -0.058, -0.019, 0.022, 0.062, 0.100):  # gaps between the boards
    h = math.sqrt((R - 0.014) ** 2 - x * x)
    F.add("shield_gap", "shield", "Grip", *sweep(np.array([top(x + 0.0015 * math.sin(q * 60), q, 0.0002) for q in np.linspace(-h, h, 7)]), bar(0.0038, 0.0012, 0.2), S[:, 2]))
turned_piece(F, "shield_boss_ring", "shield", "Rust:border", [(0.036, 0.004), (0.036, 0.010), (0.056, 0.009), (0.060, 0.005), (0.060, -0.004)], top(0, 0), S[:, 2], 24, crease=38)
F.add("shield_boss", "shield", "Rust:steel", *dome(top(0, 0, 0.004), S[:, 2], 0.0400, 0.0290, 18, 5))
for r, count, size, up_ in ((R - 0.002, 10, 0.0082, 0.0095), (0.0485, 4, 0.0060, 0.0095)):
    for i in range(count):
        a = 2 * math.pi * i / count
        F.add("shield_stud", "shield", "Steel", *dome(top(r * math.sin(a), r * math.cos(a), up_ - 0.001), S[:, 2], size, size * 0.65, 8, 2))
F.save()
