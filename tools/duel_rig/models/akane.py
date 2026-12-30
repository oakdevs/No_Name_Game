"""Akane, the shrine guardian: rose-red waves with camellias and red cords, cream kimono with printed leaves, sash with a golden cord, red pleated skirt, staff with two bells."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_finery import small_leaf
from parts_hair import Mane
from parts_magic import open_hand
from parts_robe import gown_chains, leave_away
from parts_shrine import OnChain, basis, bell, camellia, cord, cord_knot, kimono_sleeve, pleats, print_branch, print_flower, rope, tabi_foot, tassel
from parts_witch import on_grid
from parts_woman import lady

SKELETON = {
    "hip": (0.070, 0.575, 0.000), "knee": (0.096, 0.335, 0.006), "ankle": (0.124, 0.105, -0.016),
    "shoulder": (0.106, 0.798, -0.014), "elbow": (0.168, 0.664, -0.022), "hand": (0.240, 0.514, 0.020),
    "neck": (0, 0.910, -0.028), "waist": 0.660,
    "skirt": {"follow": 1.0, "swing": 0.24},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.560, "base": 0.440},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.620, 0.145, (0.094, 0.084), (0.214, 0.176), joints=4, bulge=0.006),
               "sleevel0": ("farm_l", 3, [(0.222, 0.560, -0.030), (0.212, 0.455, -0.050), (0.200, 0.350, -0.060)]),
               "sleever0": ("farm_r", 3, [(-0.222, 0.560, -0.030), (-0.212, 0.455, -0.050), (-0.200, 0.350, -0.060)]),
               "hair0": ("head", 5, [(0.060, 0.960, -0.150), (0.090, 0.840, -0.195), (0.075, 0.690, -0.200)]),
               "hair1": ("head", 5, [(0.000, 0.940, -0.170), (0.000, 0.800, -0.215), (0.000, 0.580, -0.175)]),
               "hair2": ("head", 5, [(-0.060, 0.960, -0.150), (-0.090, 0.840, -0.195), (-0.075, 0.690, -0.200)]),
               "hair3": ("head", 5, [(0.070, 0.950, 0.000), (0.100, 0.845, -0.005), (0.160, 0.730, -0.040)]),
               "hair4": ("head", 5, [(-0.070, 0.950, 0.005), (-0.070, 0.830, 0.045), (-0.078, 0.700, 0.075)])},
}
F = Fighter("akane", SKELETON, {
    "Skin": painted("akane_face.png", 0.60, 0.17, faces=4), "Hair": painted("akane_hair.png", 0.80, 0.06),
    "Cream": matte("#e6cbb2", 0.82, glow=0.04), "Print": matte("#c19c7c", 0.86), "Red": matte("#a8111c", 0.76, glow=0.04), "Obi": matte("#86101a", 0.78),
    "Cord": matte("#cf1d18", 0.60, glow=0.05), "Yellow": matte("#eaa118", 0.52, glow=0.05), "Ochre": matte("#d27d1e", 0.70),
    "Gold": GOLD, "Leaf": matte("#5f5526", 0.70), "Petal": matte("#efd3b8", 0.72, glow=0.05), "Wood": matte("#8a4a2f", 0.60), "Dark": matte("#2a0c0c", 0.85),
})

# ---------------------------------------------------------------- head
from head_akane import head
head(F, F.head(scale=0.80))

# ---------------------------------------------------------------- body
F.trunk([(0.560, 0.112, 0.098, 0.096), (0.610, 0.099, 0.090, 0.086), (0.670, 0.084, 0.078, 0.074), (0.740, 0.083, 0.078, 0.070), (0.785, 0.092, 0.084, 0.077), (0.830, 0.082, 0.060, 0.066), (0.868, 0.050, 0.040, 0.046)])
F.cuirass(0.730, 0.868, "Cream", rows=8, count=28)
g = np.radians(np.linspace(-44, 44, 9))  # the skin above the crossing of the bands
G = np.array([F.T.on(np.full(9, y), g * w, 0.0016)[0] for y, w in ((0.868, 1.0), (0.850, 0.76), (0.832, 0.42), (0.814, 0.04))])
P = facing(grid_tris(G), np.broadcast_to(v3(0, 0, 1), grid_tris(G).shape))
F.add("neck_skin", "chest", "Skin", P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), 0.004), np.repeat((0.95 - 0.42 * smoothstep(P[..., 1].min(), P[..., 1].max(), P[..., 1]))[..., None], 3, -1), ao=0.6)
on_trunk = lambda off: lambda q: F.T.on(np.asarray(q, float)[:, 1], np.radians(np.asarray(q, float)[:, 0]), off)
# Neckline: two red bands from the nape that cross on the chest, her left one on top.
for s, off, end in ((-1, 0.0022, ((40, .866), (24, .848), (8, .828), (-6, .812))), (1, 0.0050, ((40, .866), (24, .848), (6, .826), (-10, .803), (-26, .778), (-38, .755), (-46, .738)))):
    q = np.array([(178, .884), (120, .884), (80, .878)] + list(end), float)
    q[:, 0] *= s
    q = spline(q, np.linspace(0, 1, 9 + len(end) * 2))
    p, n = F.T.on(np.minimum(q[:, 1], 0.868), np.radians(q[:, 0]), off)
    p[:, 1] = q[:, 1]
    n = unit(n + v3(0, 0.15, 0))
    F.add("neckband", "chest", "Red", *sweep(p, bar(0.0150, 0.0060, 0.3), n))
    # The cream edge of the cloth below it.
    d = unit(np.gradient(p, axis=0))
    low = np.cross(n, d) * -s
    low = low * np.where((low[:, 1] > 0)[:, None], -1, 1)
    F.add("neckcloth", "chest", "Cream", *sweep(p + low * 0.0165 - n * 0.001, bar(0.0200, 0.0052, 0.3), n))
q = spline(np.array([(58, .842), (34, .800), (8, .762), (-6, .740)], float), np.linspace(0, 1, 9))
p, n = on_trunk(0.0008)(q)
F.add("seam", "chest", "Print", *sweep(p, half_round(0.0030, 0.0014, 2), n))
print_branch(F, on_trunk(0.0014), [(30, .742), (36, .775), (44, .805), (52, .830)], leaves=7, size=0.0250, w=0.0070, region="chest")
print_branch(F, on_trunk(0.0014), [(-62, .760), (-52, .785), (-44, .812)], leaves=5, size=0.0220, w=0.0064, region="chest")

# Sash: red with printed blossoms between two golden borders, a golden cord round it with a bow and two tassels.
OBI = [(0.746, 0.010), (0.722, 0.0110), (0.676, 0.0135), (0.632, 0.0110), (0.606, 0.0095)]
a = np.linspace(0, 2 * np.pi, 28, endpoint=False)
F.tube("obi", "torso", "Obi", [F.T.on(np.full(28, y), a, o)[0] for y, o in OBI])
F.trunk_band("obi_edge", 0.742, 0, 360, "Yellow", 0.0150, 0.0070, 0.0095, 24, closed=True)
F.trunk_band("obi_edge", 0.612, 0, 360, "Yellow", 0.0160, 0.0070, 0.0095, 24, closed=True)
F.trunk_band("obi_fold", 0.655, 0, 360, "Obi", 0.0060, 0.0034, 0.0118, 28, closed=True, round_=True)
for g, y, r in ((0, .722, .0165), (44, .722, .015), (-44, .722, .015), (84, .720, .014), (-84, .720, .014), (22, .637, .0165), (-22, .637, .0165), (62, .637, .016), (-62, .637, .016), (104, .640, .015), (-104, .640, .015),
                (142, .716, .015), (-142, .716, .015), (148, .636, .0175), (-148, .636, .0175), (180, .716, .015)):
    p, n = on_trunk(0.0135)([(g, y)])
    print_flower(F, p[0], n[0], r, turn=g * 3)
q = np.radians(np.linspace(0, 360, 29))
p, n = F.T.on(np.full(29, 0.682), q, 0.0165)
rope(F, "cord", "torso", "Yellow", p, 0.0088, n, pitch=6.0, closed=True)
c = F.T.on(np.array([0.684]), np.array([0.0]), 0.024)[0][0] + v3(0.006, 0, 0)
for s in (1, -1):
    rope(F, "bow", "torso", "Yellow", [c + v3(x * s, y, z) for x, y, z in ((.004, .003, .004), (.024, .023, .010), (.048, .022, .004), (.058, .002, -.006), (.048, -.017, .000), (.024, -.015, .008), (.004, -.004, .008))], 0.0096, v3(0, 0, 1), pitch=5.2)
F.add("bow_knot", "torso", "Yellow", *sweep([c + v3(0, y, z) for y, z in ((.020, .000), (.017, .013), (.007, .018), (-.007, .018), (-.017, .013), (-.020, .000))], half_round(0.0190, 0.0070, 4), [unit(v3(0, y, .6)) for y in (1.2, .7, .2, -.2, -.7, -1.2)]))
for x in (-0.027, 0.029):  # the ends hang down in front of the skirt and move with it
    rope(F, "bow_end", "torso", "Yellow", [c + v3(x * .3, -.012, .006), c + v3(x * .85, -.032, .010), c + v3(x, -.054, .009)], 0.0084, v3(0, 0, 1), pitch=5.2)
    tassel(F, c + v3(x * 1.02, -.050, .009), unit(v3(x * 0.5, -1, 0.12)), 0.092, 0.0250, "Yellow", "Yellow", "gown:skirt", name="bow_tassel", folds=8, cap_ln=0.27)

# ---------------------------------------------------------------- skirt and the short coat over it
cone = lambda y, d=0.0: tuple(np.array(r0) + (np.array(r1) - r0) * np.clip((0.620 - np.asarray(y)) / 0.482, 0, 1) ** 0.90 + d for r0, r1 in ((0.090, 0.212), (0.080, 0.174)))
pleats(F, "skirt", "gown:skirt", "Red", 0.620, 0.138, (0.090, 0.080), (0.212, 0.174), count=18, turn=-8, rows=7)


def coat(name, a0, a1, hem, off, nu, trim, nv=5):
    """Cloth below the sash from angle a0 to a1. hem(degrees): its height; off: distance from the skirt at the top and the hem."""
    g = np.linspace(a0, a1, nu)
    low = hem((g + 180) % 360 - 180)
    G = []
    for v in np.linspace(0, 1, nv):
        y = 0.622 + (low - 0.622) * v
        rx, rz = cone(y, off[0] + (off[1] - off[0]) * v)
        w = 0.0035 * v * np.cos(np.radians(g) * 7)
        G.append(np.stack([(rx + w) * np.sin(np.radians(g)), y, (rz + w) * np.cos(np.radians(g))], -1))
    G = np.array(G)
    F.cloth(name, "gown:skirt", "Cream", G, 0.005, 75, (0, 0.5, 0), trim)
    return on_grid(G, (0, 0.5, 0), 0.0014)


for s in (1, -1):
    # The flap opens towards the hem: its front edge runs outwards.
    q = np.linspace(0, 1, 7)
    G = []
    for v in np.linspace(0, 1, 5):
        y = 0.622 - 0.208 * v
        rx, rz = cone(y, 0.007 + 0.006 * v)
        ang = np.radians(13 + 7 * v + (49 - 7 * v) * q) * s
        G.append(np.stack([rx * np.sin(ang), 0 * ang + y + 0.010 * q * v, rz * np.cos(ang)], -1))
    F.cloth("flap", "gown:skirt", "Cream", np.array(G), 0.005, 75, (0, 0.5, 0), None)
hem = lambda g: np.interp(np.abs(g), [0, 32, 60, 100, 145, 180], [0.470, 0.470, 0.440, 0.424, 0.424, 0.452])
on = coat("coat", 32, 328, hem, (0.013, 0.021), 33, ("Red", "lbr", 0.0120, 0.0046))
u = lambda g: ((g % 360) - 32) / 296
for s in (1, -1):
    print_branch(F, on, [(u(48 * s), .84), (u(54 * s), .60), (u(46 * s), .36)], leaves=6, size=0.0300, w=0.0085, region="gown:skirt")
    print_branch(F, on, [(u(78 * s), .86), (u(90 * s), .60), (u(82 * s), .30)], leaves=7, size=0.0300, w=0.0085, region="gown:skirt")
    print_branch(F, on, [(u(122 * s), .84), (u(140 * s), .70), (u(160 * s), .42), (u(166 * s), .18)], leaves=10, size=0.0330, w=0.0092, region="gown:skirt")
p, n = on(np.stack([np.full(5, 0.5), np.linspace(0.02, 0.94, 5)], 1))
F.add("seam", "gown:skirt", "Print", *sweep(p, half_round(0.0030, 0.0012, 2), n))

# ---------------------------------------------------------------- arms
MOUTH = ((0, .050, -.020), (55, .054, -.034), (110, .078, -.026), (160, .124, .006), (205, .142, .072), (240, .128, .108), (280, .074, .052), (320, .054, .004))
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cream", r=(0.049, 0.045, 0.030, 0.026), wrinkles=0.0014, tris=380, to=0.10)
    F.arm(s, "Skin", r=(0.028, 0.027, 0.026, 0.023), wrinkles=0, tris=140, to=0.90, uv=0.004)
    on = kimono_sleeve(F, s, mouth=MOUTH, chain="sleeve%s0" % t, r=0.046, nu=24, rows=9)
    sh, el = F.j("uarm_" + t), F.j("farm_" + t)
    ua = unit(el - sh)
    fr = unit(v3(0, 0, 1) - ua * ua[2])
    ot = np.cross(ua, fr) * (1 if np.cross(ua, fr)[0] * s > 0 else -1)
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    o = fr * np.cos(a) + ot * np.sin(a)
    ln = np.linalg.norm(el - sh)
    ring_ = lambda name, m, v, r, w, h, tilt=0.10: F.add(name, "uarm", m, *sweep(sh + ua * ln * v + o * r + ua * (np.sin(a) * tilt * r), half_round(w, h, 3), o, closed=True, crease=70), side=t)
    ring_("sleeve_roll", "Cream", 0.42, 0.0480, 0.0330, 0.0110)
    ring_("sleeve_line", "Red", 0.57, 0.0500, 0.0135, 0.0066)
    ring_("sleeve_line", "Red", 0.84, 0.0545, 0.0135, 0.0066)
    ring_("sleeve_under", "Cream", 0.70, 0.0490, 0.0360, 0.0040)
    p = sh + ua * ln * 0.76 + (ot * 0.80 + fr * 0.60) * 0.0585
    n = unit(ot * 0.80 + fr * 0.60)
    X, Yy, n = basis(n)
    for i in range(5):  # little golden cord blossom
        d = Yy * math.cos(D(72 * i)) + X * math.sin(D(72 * i))
        F.add("sleeve_flower", "uarm", "Yellow", *dome(p + d * 0.0125, n, 0.0082, 0.0062, 7, 2), side=t)
    F.add("sleeve_flower", "uarm", "Yellow", *dome(p + n * 0.002, n, 0.0050, 0.0070, 6, 2), side=t)
    E = OnChain(F, "sleeve%s0" % t, on.share, t)
    # The red line down the outside, branches in front of it and behind it.
    p, n = on(np.stack([np.interp(np.linspace(0, 1, 11), [0, .5, 1], [44, 4, -34]), np.linspace(0.08, 0.97, 11)], 1), 0.0005)
    E.add("sleeve_seam", None, "Red", *sweep(p, bar(0.0105, 0.0030, 0.3), n))
    print_branch(E, on, [(62, .92), (52, .72), (62, .42)], leaves=9, size=0.0250, w=0.0074, region=None, sink=0.08)
    print_branch(E, on, [(150, .93), (122, .72), (104, .40)], leaves=8, size=0.0290, w=0.0080, region=None, sink=0.08)
    print_branch(E, on, [(212, .92), (186, .76), (170, .48)], leaves=8, size=0.0290, w=0.0074, region=None, sink=0.12)
    print_branch(E, on, [(268, .92), (284, .76), (300, .60)], leaves=6, size=0.0280, w=0.0080, region=None, sink=0.10)
# The left hand is open, the right one holds the staff.
keep = F.bones["weapon"]
el, wr, fa = F.forearm_frame(1)[:3]
z = fa
y = unit(v3(-0.75, 0.1, 0.65) - z * (v3(-0.75, 0.1, 0.65) @ z))
F.bones["weapon"] = (wr, np.stack([np.cross(y, z), y, z], 1))
open_hand(F, 1, "Skin", 0.94, tris=700)
F.bones["weapon"] = keep
F.fist(-1, "Skin", 0.90, grip=0.0150, uv=0.004, tris=800, tint=(0.72, 0.56, 0.50))

# ---------------------------------------------------------------- staff
F.lathe("staff", "Wood", [(0.0005, -0.506), (0.0120, -0.503), (0.0185, -0.492), (0.0185, -0.474), (0.0150, -0.468), (0.0148, -0.2), (0.0150, 0.0), (0.0148, 0.25), (0.0150, 0.492), (0.0205, 0.500), (0.0245, 0.522), (0.0225, 0.530), (0.0005, 0.562)], 10, crease=34)
W = F.bones["weapon"][1]
wx, wy, wz = W[:, 0], W[:, 1], W[:, 2]
q = np.linspace(0, 2 * np.pi, 13)[:, None]
for h in (0.468, 0.480):
    F.add("bell_cord", "weapon", "Cord", *sweep((F.wp(v3(0, h, 0)) + (wx * np.cos(q) + wz * np.sin(q)) * 0.0180)[:-1], round_profile(4) * 0.0062, (wx * np.cos(q) + wz * np.sin(q))[:-1], closed=True, crease=80))
for s in (1, -1):
    # Bells hang on both sides of the shaft, a little towards its edge.
    c = F.wp(v3(0.0400 * s, 0.372, -0.012))
    rope(F, "bell_cord", "weapon", "Cord", [F.wp(v3(0.012 * s, 0.476, -0.016)), F.wp(v3(0.027 * s, 0.452, -0.020)), F.wp(v3(0.038 * s, 0.418, -0.013))], 0.0058, wx, pitch=5.5)
    bell(F, "bell", c, -wy, -wz, 0.0310)
    tassel(F, F.wp(v3(0.0400 * s, 0.342, -0.012)), -wy, 0.092, 0.0185, "Cord", front=-wz, region="weapon", name="bell_tassel")

# ---------------------------------------------------------------- legs
F.trousers("Red", hip_r=(0.070, 0.045, 0.058), r=(0.034, 0.034, 0.038, 0.044), puff=0.0, tris=420, to=0.62)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.400)  # hidden by the skirt
for s in (1, -1):
    tabi_foot(F, s)
for q in F.M.parts:
    if q.get("name", "") in ("coat", "flap", "sleeve"):
        q["extra"]["ao"] = 0.5  # pale cloth: the baked shade of the dress next to it is enough
F.save()
