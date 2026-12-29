"""The Armory Acolyte: gaunt face with goatee, golden thorn crown over a purple hood, wrapped scarf with diamonds, puffed sleeves, long robe, heavy book."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_finery import buckle
from parts_hair import Mane
from parts_magic import open_hand
from parts_man import man
from parts_orc import Orc
from parts_robe import collar, gown_chains, leave_away, mantle, panel
from parts_shroud import border, coat_half, loft, on_grid, puff_sleeve, shroud
from parts_tome import above_hand, loose_hand, open_tome

SKELETON = {
    "hip": (0.066, 0.590, 0.000), "knee": (0.082, 0.340, 0.008), "ankle": (0.098, 0.085, -0.014),
    "shoulder": (0.116, 0.800, -0.012), "elbow": (0.170, 0.684, -0.022), "hand": (0.216, 0.578, 0.014),
    "neck": (0, 0.9395, -0.029), "waist": 0.655,
    "skirt": {"follow": 1.0, "swing": 0.22},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.160, "base": 0.060},
    "chains": gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.630, 0.080, (0.088, 0.082), (0.200, 0.146), z=-0.012, joints=5, bulge=0.004),
}
F = Orc("armory_acolyte", SKELETON, {
    "Skin": painted("armory_acolyte_face.png", 0.60, 0.15, faces=4), "Hair": painted("armory_acolyte_hair.png", 0.52, 0.06), "Beard": matte("#5d3a33", 0.60),
    "Purple": matte("#6c2a86", 0.80, glow=0.04), "Navy": matte("#2a2860", 0.82, glow=0.04), "Dark": matte("#1d0f28", 0.88), "Gold": metal("#d99a26", 0.38, 0.35, glow=0.06),
    "Gem": metal("#ffd21a", 0.22, 0.10, glow=0.30), "Cream": matte("#e2d1ae", 0.78), "Leather": matte("#6b3f2d", 0.58), "Paper": matte("#f3e2c4", 0.80),
})
UP = v3(0, 1, 0)
U = 0.00058  # metres per pixel of the enlarged front view: middle 520, ground 1954


def D2(way, mid=520):
    return [((x - mid) * U, (1954 - y) * U) for x, y in way]


# ---------------------------------------------------------------- head
FACE = ((0.7735, 0.0080), (0.7800, 0.0165), (0.7876, 0.0254), (0.8000, 0.0345), (0.8104, 0.0410), (0.8307, 0.0460), (0.8510, 0.0515), (0.8714, 0.0552), (0.8917, 0.0562), (0.9170, 0.0560), (0.9500, 0.0530))
H = F.head(scale=0.872, **man(FACE, chin=0.006, socket=1.5, ear=0.95, nose={"z": 0.1090, "y": 0.8400, "tip": 0.0070, "bridge": 0.0062, "wing": 0.0080, "wing_x": 0.0090}))
drawn_face(H, "armory_acolyte_face.png", "faces_armory_acolyte.png", marks=(193.7, 340.0, 475.0), outline=FACE, rose=0.08, gain=0.95, warm=1.06, keep=[
    [(-0.030, 0.806), (0.030, 0.806), (0.030, 0.770), (-0.030, 0.770)]], hide=[[(-0.024, 0.93), (0.024, 0.93), (0.0, 0.914)]])
ROWS = [(0.812, 0.098, 0.098, -0.100), (0.845, 0.108, 0.100, -0.112), (0.885, 0.121, 0.100, -0.128), (0.913, 0.128, 0.100, -0.131), (0.939, 0.119, 0.100, -0.1275), (0.970, 0.107, 0.100, -0.116), (1.001, 0.098, 0.100, -0.112), (1.030, 0.091, 0.100, -0.120), (1.059, 0.082, 0.092, -0.124),
        (1.088, 0.062, 0.060, -0.094), (1.106, 0.049, 0.040, -0.080), (1.118, 0.030, 0.014, -0.054), (1.125, 0.000, -0.020, -0.022)]
EDGE = [(0.812, 0.052), (0.845, 0.050), (0.870, 0.030), (0.893, -0.008), (0.924, -0.030), (0.978, -0.038), (1.032, -0.030), (1.052, -0.008), (1.066, 0.024), (1.080, 0.062), (1.100, 0.110)]
hood = loft(ROWS, 1.8)
H.build(2300, hide=lambda c: ((H.place(c)[:, 1] > 1.055) & (hood(H.place(c)) > -0.012)) | ((c[:, 2] < -0.045) & (c[:, 1] > 0.80)))
V1, V2 = ("#1f1620", "#443240", "#7d6072", "#54404f"), ("#1a121b", "#3a2a37", "#6b5062", "#493644")
ribbons(F.picture("armory_acolyte_hair.png"), [V1, V2, V1, V2, V1, V2, V1, V2], shine=0.80, dark=0.70)
H.hair_cap(radii=(0.092, 0.074, 0.098), center=(0, 0.915, -0.022), cut=(0.945, 0.060, 0.80, -0.06), tint=0.50, tris=420, ears=False, uv=(0.06, 0.30))
M = Mane(H, seed=5)
PX = 0.000254  # the enlarged face: middle column 460, pupils in row 570


def X(way, side=1):
    return [((x - 460) * PX * side, 0.879 - (y - 570) * PX, None, z) for x, y, z in way]


C = dict(steps=14, sides=6, root=0.55, belly=0.42, point=1.5)
for w, h, way in (
        # Back to front: the curls low at the neck, the sides, the two waves from the parting.
        (.0230, .019, ((215, 700, .030), (205, 800, .026), (245, 880, .032), (300, 925, .034))),
        (.0270, .022, ((250, 400, .010), (130, 480, -.010), (90, 590, -.020), (125, 690, -.018), (200, 760, -.010), (170, 830, -.004))),
        (.0210, .018, ((120, 660, .022), (190, 740, .034), (205, 810, .036), (160, 838, .038), (108, 798, .040))),
        (.0290, .024, ((180, 430, .040), (70, 530, .028), (30, 600, .026), (80, 660, .034), (150, 640, .042))),
        (.0260, .021, ((160, 520, .052), (92, 600, .044), (105, 685, .046), (195, 695, .056), (264, 734, .062))),
        (.0250, .020, ((235, 560, .066), (195, 610, .060), (185, 665, .056), (240, 690, .060))),
        (.0310, .024, ((330, 290, .060), (230, 350, .062), (190, 440, .060), (100, 520, .054), (35, 530, .040), (34, 462, .034))),
        (.0280, .023, ((424, 372, .088), (365, 290, .090), (300, 330, .092), (275, 430, .080), (190, 510, .070), (110, 555, .058))),
        (.0215, .021, ((424, 378, .090), (380, 320, .096), (320, 350, .098), (298, 420, .088), (262, 480, .078)))):
    M.front(X(way), w, h, **C)
for w, h, way in (
        (.0230, .019, ((700, 700, .030), (712, 800, .026), (690, 870, .032), (630, 925, .034))),
        (.0270, .022, ((670, 400, .010), (790, 480, -.010), (830, 590, -.020), (795, 690, -.018), (720, 760, -.010), (750, 830, -.004))),
        (.0210, .018, ((800, 660, .022), (735, 730, .034), (722, 800, .036), (762, 842, .038), (812, 796, .040))),
        (.0290, .024, ((740, 420, .040), (860, 500, .028), (905, 580, .026), (870, 660, .034), (790, 660, .042))),
        (.0270, .021, ((740, 500, .052), (845, 560, .044), (850, 660, .046), (760, 690, .056), (668, 734, .062))),
        (.0250, .020, ((690, 560, .066), (730, 610, .060), (740, 665, .056), (690, 690, .060))),
        (.0320, .024, ((600, 290, .060), (690, 340, .062), (730, 430, .060), (830, 470, .050), (905, 540, .036), (890, 610, .036))),
        (.0280, .023, ((496, 376, .088), (555, 285, .090), (640, 310, .092), (690, 390, .078), (760, 470, .068), (840, 520, .054))),
        (.0215, .021, ((496, 380, .090), (550, 318, .096), (606, 345, .100), (614, 410, .092), (630, 468, .084)))):
    M.front(X(way), w, h, **C)
M.done()
# Goatee: three tufts on the chin and the long point below it.
for w, h, way in ((0.0145, 0.0130, ((-0.0205, 0.800, 0.066), (-0.0220, 0.782, 0.071), (-0.0130, 0.755, 0.074), (-0.0030, 0.730, 0.076))), (0.0145, 0.0130, ((0.0205, 0.800, 0.066), (0.0220, 0.782, 0.071), (0.0130, 0.755, 0.074), (0.0030, 0.730, 0.076))),
                  (0.0200, 0.0160, ((0.0, 0.803, 0.078), (0.0, 0.782, 0.084), (0.0, 0.752, 0.083), (0.0005, 0.722, 0.080)))):
    P, N = lock([v3(*q) for q in way], w, h, (0, 0.77, 0.02), steps=9, sides=6, root=0.35, belly=0.30, point=1.0)[:2]
    H.add("goatee", "Beard", P, N, ao=0.7)

shape, path = shroud(F, ROWS, EDGE, "Purple", ("Purple", 0.0170, 0.0090), "Dark", power=1.8, solid=1.072, tris=1700,
                     dent=lambda p: 0.007 * np.exp(-((p[..., 1] - 0.905 + 0.25 * np.abs(p[..., 0])) / 0.012) ** 2) * smoothstep(-0.02, -0.07, p[..., 2]) + 0.006 * np.exp(-((p[..., 1] - 1.010 - 0.75 * np.abs(p[..., 0])) / 0.013) ** 2) * smoothstep(-0.02, -0.07, p[..., 2]))

# Crown: angular band that drops to the temples, two horns a side, the great diamond in front.
for s in (1, -1):
    q = np.array([(0.002, 1.0850, 0.0880), (0.040, 1.0800, 0.0760), (0.064, 1.0660, 0.0500), (0.0860, 1.0520, 0.0260), (0.0900, 1.0500, -0.0360)]) * [s, 1, 1]
    n = unit(q * [1, 0, 1] + [0, 0, 0.004])
    F.add("crown", "head", "Gold", *sweep(q, bar(0.0285, 0.0130, 0.30), n, crease=28), ao=0.5)
    for a, b, tip, w in (((0.0520, 1.0730, 0.0640), (0.0580, 1.0960, 0.0600), (0.0450, 1.1290, 0.0520), 0.0190), ((0.0870, 1.0560, 0.0120), (0.0930, 1.0740, 0.0120), (0.0790, 1.0990, 0.0080), 0.0160)):
        g = even(np.array([a, b, tip]) * [s, 1, 1], np.linspace(0, 1, 6))
        F.add("crown_horn", "head", "Gold", *sweep(g, bar(w, w * 0.62, 0.34), unit(g * [1, 0, 1]), scale=[1.15, 0.95, 0.74, 0.50, 0.26, 0.02], crease=28), ao=0.4)
F.gem("crown_gem", "head", "Gem", v3(0, 1.0745, 0.0990), v3(0, 0.06, 1), UP, 0.0180, 0.0330, 0.0140, ao=0.0)
F.gem("crown_gem_back", "head", "Gold", v3(0, 1.0745, 0.0990), v3(0, -0.06, -1), UP, 0.0180, 0.0330, 0.0100, ao=0.3)

# ---------------------------------------------------------------- body
F.trunk([(0.560, 0.088, 0.084, 0.080), (0.655, 0.078, 0.080, 0.070), (0.720, 0.090, 0.088, 0.078), (0.770, 0.098, 0.084, 0.078), (0.815, 0.082, 0.060, 0.064), (0.870, 0.046, 0.042, 0.042)])
F.cuirass(0.640, 0.840, "Purple", rows=8, count=26)
for s in (1, -1):
    y = np.linspace(0.745, 0.672, 5)
    p, n = F.T.on(y, np.arcsin(np.linspace(0.040, 0.034, 5) * s / 0.092), 0.0004)
    F.add("chest_strip", "torso", "Gold", *sweep(p, bar(0.0115, 0.0045, 0.2), n))
F.trunk_band("belt", 0.655, 0, 360, "Leather", 0.0400, 0.0080, 0.006, 26, closed=True)
buckle(F, F.T.on(np.array([0.655]), np.array([0.0]), 0.0190)[0][0], v3(0, 0, 1), (1, 0, 0), (0.0245, 0.0295), "Gold", wire=0.0110, pin=False)

# Pleated skirt of the tunic over the long robe with its golden hem.
for s in (1, -1):
    G = coat_half(F, s, 0.520, 0.078, (0.108, 0.100), (0.206, 0.152), (0, 0), (180.4, 180.4), "gown:robe", "Navy", z=-0.014, hem=lambda a: 0.014 * np.sin(np.radians(a)) ** 2, folds=4, fold=0.024, nu=27, nv=8)
    border(F, G, "gown:robe", "Gold", "b", 0.0400, 0.0060)
    G = coat_half(F, s, 0.650, 0.446, (0.082, 0.082), (0.156, 0.140), (14, 12), (180, 180), "gown:robe", "Purple", z=-0.004, hem=lambda a: 0.036 * np.sin(np.radians(a)) ** 2, folds=0, fold=0, nu=5, nv=6, name="tunic_skirt")
    # Box pleats lie on it like flat boards with a sharp edge.
    for a0, a1 in (((38, 32), (74, 72)), ((112, 114), (146, 150)), ((166, 166), (180, 180))):
        coat_half(F, s, 0.648, 0.443, (0.0845, 0.0845), (0.1660, 0.1500), a0, a1, "gown:robe", "Purple", z=-0.004, hem=lambda a: 0.036 * np.sin(np.radians(a)) ** 2, folds=0, fold=0, nu=5, nv=5, thick=0.007, name="pleat")
front = [(0.646, 0.090), (0.460, 0.125), (0.300, 0.131), (0.144, 0.145)]
panel(F, "tabard_back", "gown:robe", "Leather", [(0.046 + 0.022 * i / 3, y - (0.003 if i == 3 else 0), z - 0.006) for i, (y, z) in enumerate(front)], [(-0.046 - 0.022 * i / 3, y - (0.003 if i == 3 else 0), z - 0.006) for i, (y, z) in enumerate(front)], bulge=0.003, nu=5, nv=8)
Q = panel(F, "tabard", "gown:robe", "Purple", [(0.036 + 0.019 * i / 3, y, z) for i, (y, z) in enumerate(front)], [(-0.036 - 0.019 * i / 3, y, z) for i, (y, z) in enumerate(front)], bulge=0.005, trim=("Gold", "lr", 0.0125, 0.0060), nu=7, nv=9)
on = on_grid(Q, off=0.001)
for y, h in ((0.472, 0.036), (0.376, 0.037), (0.277, 0.039)):
    c, n = on(0.0, y)
    F.gem("tabard_gem", "gown:robe", "Gem", c, n, UP, 0.0250, h, 0.0130, ao=0.0)

# Pouch and loose end of the belt.
n = unit(v3(0.80, 0.05, 0.62))
c, x = v3(0.090, 0.580, 0.064), unit(np.cross(UP, n))
box = lambda name, mat, o, half, soft=0.006, region="robe": F.add(name, region, mat, *(lambda G: (lambda P: (P, corner_normals(P, 40)))(outward(grid_tris(G, wrap_u=True), c + x * o[0] + UP * o[1] + n * o[2])))(
    np.array([[c + x * (o[0] + a * (half[0] - e)) + UP * (o[1] + b * (half[1] - e)) + n * (o[2] + d * half[2]) for a, b in ((-1, -1), (-1, 1), (1, 1), (1, -1))] for d, e in ((-1, half[0]), (-1, soft), (-0.6, 0), (0.6, 0), (1, soft), (1, half[0]))])))
box("pouch", "Leather", (0, -0.006, 0), (0.0420, 0.0460, 0.0220))
box("pouch_flap", "Leather", (0, 0.022, 0.0040), (0.0450, 0.0270, 0.0245))
box("pouch_clasp", "Gold", (0, -0.0060, 0.0290), (0.0130, 0.0125, 0.0060), 0.003)
box("pouch_loop", "Leather", (0, 0.060, -0.0050), (0.0190, 0.0260, 0.0050), 0.002)
c, n, x = v3(-0.054, 0.622, 0.082), unit(v3(-0.42, 0.10, 1)), unit(np.cross(UP, unit(v3(-0.42, 0.10, 1))))
box("belt_end", "Leather", (0, 0, 0), (0.0110, 0.0420, 0.0045), 0.002)
box("belt_tip", "Leather", (0, -0.036, 0.0030), (0.0170, 0.0160, 0.0090), 0.003)

# Collar, scarf with three diamonds.
G = collar(F, [(0.0690, 0.0640, 0.0560, 0.9300, -0.010), (0.0640, 0.0600, 0.0540, 0.8950, -0.010), (0.0600, 0.0620, 0.0560, 0.8480, -0.010)], "Cream", ("Gold", 0.0105, 0.0050), slit=11, deep=0.028, count=31)
F.cloth("collar_lining", "chest", "Leather", np.array([G[0] * [0.95, 1, 0.95] - [0, 0.003, 0], G[-1] * [0.93, 1, 0.93]]), 0.002, 70, (0, 0.88, -0.01))
Q = mantle(F, [(0.074, 0.068, 0.078, 0.876, -0.022, 0.0, 0, -0.012), (0.136, 0.086, 0.114, 0.868, -0.022, 0.004, 0, -0.014), (0.166, 0.110, 0.128, 0.843, -0.040, 0.026, 0, -0.016), (0.178, 0.120, 0.131, 0.818, -0.074, 0.070, 0, -0.016), (0.172, 0.122, 0.124, 0.792, -0.086, 0.098, 0.0, -0.015)],
           "Purple", None, folds=5, depth=0.015, nu=45, fine=17, calm=0.92, name="scarf")
surf = on_grid(Q[:, np.r_[34:44, 0:11]], (0, 0.75, -0.02))
for x, y, w, h in ((-0.0520, 0.831, 0.0190, 0.0235), (0.0600, 0.831, 0.0190, 0.0235), (0.0045, 0.836, 0.0230, 0.0330)):
    c, n = surf(x, y)
    n = unit(n * [1, 0.35, 1])
    F.gem("scarf_gem", "capelet", "Gem", c + n * 0.0065, n, UP, w, h, 0.0140, ao=0.0)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    puff_sleeve(F, s, r=(0.036, 0.043, 0.055, 0.068, 0.062, 0.036), mat="Navy", end=0.26)
    F.limb_wrap(s, el, wr, 0.24, 0.94, (0.0360, 0.0390), "Cream", "farm", folds=0, h=0.0, name="cuff")
    for a, b, r0, h in ((0.20, 0.33, 0.0365, 0.0068), (0.83, 0.97, 0.0388, 0.0062)):
        F.limb_wrap(s, el, wr, a, b, (r0, r0), "Gold", "farm", folds=1, h=h, name="cuff_band")
    # Golden plate on the shoulder, half under the scarf.
    d, a = unit(el - sh), unit(v3(s, 0.30, 0))
    a = unit(a - d * (a @ d))
    b = np.cross(d, a)
    base = sh + d * 0.030 + a * 0.063 + v3(0, 0, -0.012)
    plate = np.array([[base + d * v * 0.048 + b * u * 0.0265 + a * (0.006 * math.sin(math.pi * v) - 0.010 * u * u) for u in np.linspace(-1, 1, 5)] for v in np.linspace(0, 1, 4)])
    F.add("shoulder_tab", "uarm", "Gold", *sheet(plate, 0.009, crease=40, center=sh), side=t, ao=0.6)
open_hand(F, -1, "Skin", 1.0, tris=800, uv=0.004)
loose_hand(F, 1, "Skin", 1.0, tris=800, uv=0.004)

# ---------------------------------------------------------------- legs
F.trousers("Navy", hip_r=(0.078, 0.045, 0.062), r=(0.031, 0.026, 0.029, 0.033), folds=0.0, tris=560, to=0.92)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.285)  # above, the bent knee would come through the robe
for s in (1, -1):
    F.stomper(s, size=(0.56, 0.74, 0.66), mat="Leather", toe="Leather", sole="Leather", rivets=(), tint=(1.0, 0.78), tris=560, top=0.110)
    F.leg_ring("boot_shaft", s, "Leather", ((0.034, 0.108), (0.040, 0.103), (0.043, 0.095), (0.045, 0.084), (0.046, 0.070)), count=18)

# ---------------------------------------------------------------- book
FRAME = [([(0.16, -0.38), (0.86, -0.38)], 0.012), ([(0.86, -0.38), (0.86, 0.38)], 0.012), ([(0.86, 0.38), (0.16, 0.38)], 0.012), ([(0.16, 0.38), (0.16, -0.38)], 0.012)]
B = above_hand(F, 0.086, 0.036)
open_tome(F, B, page=(0.096, 0.150), rise=24, cover="Leather", metal_="Gold", emblem=FRAME + [([(0.51, -0.16), (0.51, 0.18)], 0.045)])
c, X_, Y_, Z_ = B
for s in (1, -1):
    n = unit(Y_ * math.cos(D(12)) - X_ * s * math.sin(D(12)))
    x = np.cross(n, Z_)
    o = c + X_ * s * 0.0470 + Y_ * 0.0665
    F.gem("page_gem", "weapon", "Gem", o, n, Z_, 0.0170, 0.0200, 0.0060, ao=0.0)
    for z in (0.052, -0.052):
        q = np.array([o + x * v + Z_ * z - n * (0.0030 + 0.004 * abs(v) / 0.028) for v in np.linspace(-0.018, 0.018, 5)])
        F.add("page_line", "weapon", "Gold", *sweep(q, bar(0.0130, 0.0040, 0.2), n), ao=0.2)
F.save()
