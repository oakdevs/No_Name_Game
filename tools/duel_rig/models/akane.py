"""Akane, the shrine guardian: rose-red waves with camellias and red cords, cream kimono with printed leaves, sash with a golden cord, red pleated skirt, staff with two bells."""
from parts import *
from parts_magic import open_hand
from parts_robe import gown_chains, leave_away
from parts_shrine import OnChain, basis, bell, pleats, print_branch, print_flower, rope, tassel
from parts_body_akane import back_fall, curved_hem, tabi_foot, grip, kimono_sleeve, leggings
from parts_witch import on_grid

SKELETON = {
    "hip": (0.054, 0.570, 0.012), "knee": (0.079, 0.350, 0.010), "ankle": (0.099, 0.102, -0.012),
    "shoulder": (0.091, 0.793, -0.004), "elbow": (0.151, 0.668, -0.023), "hand": (0.220, 0.520, 0.000),
    "neck": (0, 0.908, -0.026), "waist": 0.660,
    "skirt": {"follow": 1.0, "swing": 0.58},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.560, "base": 0.440},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.620, 0.145, (0.077, 0.064), (0.196, 0.157), joints=4, bulge=0.006),
               "sleevel0": ("farm_l", 3, [(0.205, 0.560, -0.030), (0.212, 0.455, -0.050), (0.200, 0.350, -0.060)]),
               "sleever0": ("farm_r", 3, [(-0.205, 0.560, -0.030), (-0.167, 0.455, -0.065), (-0.170, 0.374, -0.075)]),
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
head(F, F.head(scale=0.770))
# Seat the head lower on the throat. The lapel curl stays on the chest.
for part in F.M.parts:
    if part["region"] == "head" or part["region"].startswith("dyn:hair"):
        part["P"][...,1] -= .016
back_fall(F)

# ---------------------------------------------------------------- body
F.trunk([
    (.560,.086,.068,.070), (.604,.074,.064,.055), (.640,.061,.055,.043),
    (.672,.056,.055,.036), (.698,.058,.057,.038), (.729,.064,.063,.046),
    (.746,.069,.071,.054), (.765,.077,.083,.061), (.784,.081,.086,.063),
    (.805,.086,.073,.065), (.835,.081,.054,.059), (.854,.057,.037,.052), (.868,.035,.023,.048)
], power=2.12)
F.cuirass(0.730, 0.868, "Cream", rows=12, count=22)
# Continue the neck surface into the V using the same five vertices
# across the throat. Smooth the join before binding the two pieces.
neck = next(mesh for mesh in F.M.parts if mesh["name"] == "neck")
verts = neck["P"]
ring = np.unique(verts[np.isclose(verts[...,1],.867)], axis=0)
ring = ring[ring[:,2] > .010]
ring = ring[np.argsort(ring[:,0])]
keep = ~((verts[...,1].min(1) < .85) & (verts[...,2].min(1) > .010) & (abs(verts[...,0]).max(1) < .031))
for key in ("P","uv"):
    neck[key] = neck[key][keep]
g = np.radians(np.linspace(-1,1,5))
G = [ring] + [F.T.on(np.full(5,y),g*w,.0016)[0]
              for y,w in ((.854,30),(.843,22),(.832,14),(.814,1))]
P = grid_tris(np.array(G),True)
N = corner_normals(np.concatenate([neck["P"],P]),80)
neck["N"] = N[:-len(P)]
F.add("neck_skin","neck","Skin",P,N[-len(P):],np.full(P.shape[:2]+(2,),.004),ao=.38)
on_trunk = lambda off: lambda q: F.T.on(np.asarray(q, float)[:, 1], np.radians(np.asarray(q, float)[:, 0]), off)
# Neckline: two red bands from the nape that cross on the chest, her left one on top.
for s, off, end in ((-1, 0.0022, ((46, .864), (24, .848), (8, .828), (-6, .812))), (1, 0.0050, ((46, .864), (24, .848), (6, .826), (-10, .803), (-26, .778), (-38, .755), (-46, .738)))):
    q = np.array([(178, .875), (125, .875), (88, .873), (62, .870)] + list(end), float)
    q[:, 0] *= s
    q = spline(q, np.linspace(0, 1, 9 + len(end) * 2))
    p, n = F.T.on(np.minimum(q[:, 1], 0.868), np.radians(q[:, 0]), off)
    p[:, 1] = q[:, 1]
    p[:, 2] -= .008*smoothstep(.856,.875,q[:,1])
    p[:, 0] *= 1-.12*smoothstep(.849,.875,q[:,1])
    # Ease the bend where the lapel turns from the neck onto the chest.
    for _ in range(2):
        p[1:-1] = .25*(p[:-2]+2*p[1:-1]+p[2:])
    n = unit(n + v3(0, 0.15, 0))
    if s > 0:
        p[:,2] += .004*np.exp(-((p[:,1]-.804)/.022)**2)
    F.add("neckband", "chest", "Red", *sweep(p, bar(0.0130, 0.0040, 0.3), n))
    # The cream edge of the cloth below it.
    d = unit(np.gradient(p, axis=0))
    low = np.cross(n, d) * -s
    low = low * np.where((low[:, 1] > 0)[:, None], -1, 1)
    F.add("neckcloth", "chest", "Cream", *sweep(p + low * 0.0150 - n * 0.002, bar(0.0200, 0.0052, 0.3), n))
q = spline(np.array([(58, .842), (34, .800), (8, .762), (-6, .740)], float), np.linspace(0, 1, 9))
p, n = on_trunk(0.0008)(q)
F.add("seam", "chest", "Print", *sweep(p, half_round(0.0030, 0.0014, 2), n))
print_branch(F, on_trunk(0.0014), [(30, .742), (36, .775), (44, .805), (52, .830)], leaves=7, size=0.0250, w=0.0070, region="chest")
print_branch(F, on_trunk(0.0014), [(-62, .760), (-52, .785), (-44, .812)], leaves=5, size=0.0220, w=0.0064, region="chest")

# Sash: red with printed blossoms between two golden borders, a golden cord round it with a bow and two tassels.
OBI = [(0.746, 0.010), (0.722, 0.0110), (0.676, 0.0110), (0.632, 0.0110), (0.606, 0.0095)]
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
c = F.T.on(np.array([0.684]), np.array([0.0]), 0.020)[0][0] + v3(0.002, 0, 0)
for s in (1, -1):
    rope(F, "bow", "torso", "Yellow", [c + v3(x * s, y, z) for x, y, z in ((.004, .003, .004), (.024, .023, .001), (.048, .022, -.012), (.058, .002, -.023), (.048, -.017, -.012), (.024, -.015, .001), (.004, -.004, .008))], 0.0096, v3(0, 0, 1), pitch=5.2)
F.add("bow_knot", "torso", "Yellow", *sweep([c + v3(0, y, z) for y, z in ((.020, .000), (.017, .013), (.007, .018), (-.007, .018), (-.017, .013), (-.020, .000))], half_round(0.0190, 0.0070, 4), [unit(v3(0, y, .6)) for y in (1.2, .7, .2, -.2, -.7, -1.2)]))
for x in (-0.027, 0.029):  # the ends hang down in front of the skirt and move with it
    rope(F, "bow_end", "torso", "Yellow", [c + v3(x * .3, -.012, .006), c + v3(x * .85, -.032, .020), c + v3(x, -.054, .021)], 0.0084, v3(0, 0, 1), pitch=5.2)
    tassel(F, c + v3(x * 1.02, -.050, .021), unit(v3(x * 0.5, -1, 0.22)), 0.086, 0.0240, "Yellow", "Yellow", "gown:skirt", name="bow_tassel", folds=8, cap_ln=0.27)

# ---------------------------------------------------------------- skirt and the short coat over it
cone = lambda y, d=0.0: tuple(np.array(r0) + (np.array(r1) - r0) * np.clip((0.620 - np.asarray(y)) / 0.482, 0, 1) ** 0.90 + d for r0, r1 in ((0.073, 0.196), (0.061, 0.155)))
pleats(F, "skirt", "gown:skirt", "Red", 0.620, 0.138, (0.073, 0.061), (0.196, 0.155), count=16, turn=-8, rows=9)
curved_hem(F)
# The coat replaces the hidden upper panels. Leave the centre pleat
# and a seam allowance under each flap as the skirt bends over a knee.
leave_away(F, "skirt", lambda c: (c[:,1] > .500) & (abs(c[:,0]) > .023) & (c[:,2] > .012))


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
        rx, rz = cone(y, 0.007 + 0.008 * v)
        slit = 7 + 13 * v**4
        ang = np.radians(slit + (62 - slit) * q) * s
        G.append(np.stack([rx * np.sin(ang), 0 * ang + y + 0.010 * q * v, rz * np.cos(ang)], -1))
    F.cloth("flap", "gown:skirt", "Cream", np.array(G), 0.005, 75, (0, 0.5, 0), None)
hem = lambda g: np.interp(np.abs(g), [0, 32, 60, 100, 145, 180], [0.470, 0.470, 0.440, 0.424, 0.424, 0.452])
on = coat("coat", 32, 328, hem, (0.012, 0.020), 33, ("Red", "lbr", 0.0120, 0.0046))
u = lambda g: ((g % 360) - 32) / 296
for s in (1, -1):
    print_branch(F, on, [(u(48 * s), .84), (u(54 * s), .60), (u(46 * s), .36)], leaves=6, size=0.0300, w=0.0085, region="gown:skirt")
    print_branch(F, on, [(u(78 * s), .86), (u(90 * s), .60), (u(82 * s), .30)], leaves=7, size=0.0300, w=0.0085, region="gown:skirt")
    print_branch(F, on, [(u(122 * s), .84), (u(140 * s), .70), (u(160 * s), .42), (u(166 * s), .18)], leaves=10, size=0.0330, w=0.0092, region="gown:skirt")
p, n = on(np.stack([np.full(5, 0.5), np.linspace(0.02, 0.94, 5)], 1))
F.add("seam", "gown:skirt", "Print", *sweep(p, half_round(0.0030, 0.0012, 2), n))

# ---------------------------------------------------------------- arms
MOUTH = ((0, .050, -.024), (55, .047, -.030), (110, .066, -.018),
         (160, .110, .010), (205, .130, .092), (240, .096, .143),
         (280, .056, .036), (320, .044, .004))
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cream", r=(0.041, 0.033, 0.026, 0.021), wrinkles=0.0014, tris=350, to=0.10)
    # Carry the entire rounded cap on the upper arm through elevation.
    cap = F.M.parts[-1]
    cap["region"] = "uarm"
    x,y,z = cap["P"].transpose(2,0,1)
    y += smoothstep(.784,.826,y)*np.clip(.020-.46*(abs(x)-.053),-.009,.023)
    cap["N"] = corner_normals(cap["P"],90)
    F.arm(s, "Skin", r=(0.023, 0.022, 0.021, 0.018), wrinkles=0, tris=140, to=0.77 if s == -1 else 0.90, uv=0.004)
    on = kimono_sleeve(F, s, mouth=MOUTH, chain="sleeve%s0" % t, r=0.036, nu=24, rows=8)
    sh, el = F.j("uarm_" + t), F.j("farm_" + t)
    ua = unit(el - sh)
    fr = unit(v3(0, 0, 1) - ua * ua[2])
    ot = np.cross(ua, fr) * (1 if np.cross(ua, fr)[0] * s > 0 else -1)
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    o = fr * np.cos(a) + ot * np.sin(a)
    ln = np.linalg.norm(el - sh)
    ring_ = lambda name, m, v, r, w, h, tilt=0.10: F.add(name, "uarm", m, *sweep(sh + ua * ln * v + o * r + ua * (np.sin(a) * tilt * r), half_round(w, h, 3), o, closed=True, crease=70), side=t)
    ring_("sleeve_roll", "Cream", 0.42, 0.0380, 0.0290, 0.0110)
    ring_("sleeve_line", "Red", 0.57, 0.0400, 0.0120, 0.0066)
    ring_("sleeve_line", "Red", 0.84, 0.0440, 0.0120, 0.0066)
    ring_("sleeve_under", "Cream", 0.70, 0.0390, 0.0350, 0.0040)
    p = sh + ua * ln * 0.76 + (ot * 0.80 + fr * 0.60) * 0.0460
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
open_hand(F, 1, "Skin", 0.79, tris=700)
F.bones["weapon"] = keep
grip(F)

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
for s in (1, -1):
    leggings(F, s)
    tabi_foot(F, s)
for q in F.M.parts:
    if q.get("name", "") in ("coat", "flap", "sleeve"):
        q["extra"]["ao"] = 0.5  # pale cloth: the baked shade of the dress next to it is enough
F.save()
