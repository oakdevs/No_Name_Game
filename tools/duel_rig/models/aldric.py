"""Aldric, the knight of the sun: white plate with gold arcs, blue enamel with suns, golden hair with a winged circlet, lance and
sun shield. He rides (horse_aldric.py), so his cape ends above the croup."""
from beast import Rider
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_hair import Mane
from parts_woman import lady

SWORD = globals().get("SWORD", False)  # set by aldric_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.090, 0.572, 0.000), "knee": (0.108, 0.330, 0.008), "ankle": (0.128, 0.126, -0.006),
    "shoulder": (0.152, 0.805, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow_r": (-0.214, 0.655, -0.022), "hand_r": (-0.278, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.208, 0.652, -0.030), "hand": (0.236, 0.655, 0.145),         # shield and reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.68},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.085, "held": 0.02},
    "cape": [(0.120, 0.812, -0.085), (0.160, 0.630, -0.115), (0.203, 0.440, -0.115)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.48, 0.136), (0, 0.375, 0.143)])},
}
# Everything of cloth, leather and enamel shares one material; see beast.Rider.
TINTS = {"Cloak": "#1e2d84", "Enamel": "#23348c", "Shirt": "#1f2a50", "Leather": "#6e422c", "Glove": "#6c4636", "Boot": "#6f4532", "Sole": "#4f2f22", "Ivory": "#efe4d8"}


F = Rider("aldric", SKELETON, {
    "Skin": painted("aldric_face.png", 0.62, faces=4), "Hair": painted("aldric_hair.png", 0.50, 0.08),
    "Steel": metal("#cbc4d0"), "Gold": GOLD, "Sapphire": metal("#1859ce", 0.14, 0.2, glow=0.28)},
    TINTS)
SKIN = "#fcb57c"

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width. The face picture is the drawing itself (face_drawn.py).
FACE = ((0.7745, 0.0110), (0.7760, 0.0140), (0.7843, 0.0275), (0.7920, 0.0390), (0.7998, 0.0490), (0.8062, 0.0560), (0.8127, 0.0600), (0.8256, 0.0637), (0.8385, 0.0662), (0.8643, 0.0684), (0.8790, 0.0692), (0.9000, 0.0692), (0.9200, 0.0680), (0.9500, 0.0625))
H = F.head(scale=1.04, **lady(FACE, width=0.84, nose={"y": 0.8395, "z": 0.1010, "tip": 0.0056, "bridge": 0.0042}, neck=(0.049, 0.043), soft=0.65))
drawn_face(H, "aldric_face.png", "faces_aldric.png", marks=(195, 421, 554), outline=FACE, hide=[
    [(-0.024, 0.965), (-0.024, 0.921), (0.000, 0.8955), (0.024, 0.921), (0.024, 0.965)],  # gem
    [(-0.10, 0.965), (-0.10, 0.9200), (0.10, 0.9200), (0.10, 0.965)],  # circlet
    [(-0.075, 0.930), (-0.075, 0.9105), (-0.044, 0.9105), (-0.044, 0.930)], [(0.075, 0.930), (0.075, 0.9105), (0.044, 0.9105), (0.044, 0.930)],  # its studs
    [(0.036, 0.965), (0.0385, 0.8975), (0.0480, 0.8990), (0.0560, 0.9080), (0.075, 0.915), (0.066, 0.965)],  # the strand over the brow
    [(-0.10, 0.965), (-0.050, 0.925), (-0.0560, 0.9085), (-0.0640, 0.9030), (-0.0655, 0.884), (-0.0615, 0.861), (-0.0515, 0.839), (-0.0540, 0.834), (-0.10, 0.834)],
    [(0.10, 0.965), (0.050, 0.925), (0.0560, 0.9085), (0.0640, 0.9030), (0.0665, 0.884), (0.0630, 0.862), (0.0575, 0.841), (0.0600, 0.834), (0.10, 0.834)]])
H.build(tris=2260, hide=lambda c: c[:, 1] > 0.968 - 0.28 * (0.05 - c[:, 2]))
G1, G2 = ("#6e3a0c", "#c07a22", "#ffd07a", "#d9942f"), ("#5f310a", "#b06c1c", "#f7c066", "#c98527")
ribbons(F.picture("aldric_hair.png"), [G1, G2, G1, G2, G1, G2, G1, G2], shine=0.75, dark=0.5)
H.hair_cap(tint=0.85, uv=(0.06, 0.12), cut=(0.957, 0.062, 0.76, 0.62), radii=(0.106, 0.114, 0.112), center=(0, 0.921, -0.026))
M = Mane(H, seed=8)


def seen(way, w, h=None, near=0.0, **k):
    """One strand by its place in the drawing: (column, row, distance forward), the columns and rows of the face sheet enlarged three times."""
    pts = np.array([v3((x - 585) * 0.000258, 0.879 + (693 - y) * 0.000258, z) for x, y, z in way])
    if near:  # lies on the forehead, over the circlet, instead of standing out before it
        o = np.abs(pts[:, 0]) < 0.074
        skin = reach(H.field, pts[o] * [1, 1, 0], np.broadcast_to(v3(0, 0, 1), (o.sum(), 3)))[0][:, 2]
        pts[o, 2] = np.minimum(pts[o, 2], skin + near + 0.014 * smoothstep(0.942, 0.972, pts[o, 1]))
    M.raw(pts, w, h or w * 0.62, **{**dict(steps=13, sides=6, root=0.55, belly=0.45, point=2.6), **k})


# Nape and back: layers that fall from the crown and swing outwards at the ends.
for az, y in ((104, .806), (130, .794), (156, .788), (180, .786), (204, .788), (230, .794), (256, .806)):
    M.flow([(az, .905, .092), (az, .862, .106), (az, .826, .104), (az + (4 if az > 180 else -4), y - .008, .116)], .029, steps=7, sides=5, root=.8, point=2.4)
for i, (az, y, r) in enumerate(((98, .826, .120), (118, .815, .119), (141, .808, .125), (167, .803, .128), (193, .803, .128), (219, .808, .125), (242, .815, .119), (262, .826, .120))):
    s = -1 if i % 2 else 1
    M.swoop((az * .5 + 90 + 14 * s, 64, .002), (az + 7 * s, y, r), .008, bow=.010 * s, w=.031, h=.018, steps=10, sides=5, point=2.4)
for i, (az, y, r) in enumerate(((122, .850, .116), (146, .846, .132), (167, .852, .143), (195, .843, .143), (216, .852, .132), (239, .850, .116))):
    s = -1 if i % 2 else 1
    M.swoop((az * .6 + 72 - 16 * s, 76, .002), (az + 7 * s, y, r), .013, bow=.014 * s, w=.031, h=.018, steps=10, sides=5, point=2.2)
# The two sides of the drawing, from behind forwards.
for side in (1, -1):
    X = (lambda x: x) if side > 0 else (lambda x: 1170 - x)
    q = lambda *w: [(X(x), y, z) for x, y, z in w]
    L_ = dict(steps=11, sides=5)
    seen(q((800, 210, -.040), (940, 330, -.045), (1000, 540, -.045), (1060, 740, -.040), (1085, 880, -.035), (1045, 975, -.030)), .023, **L_)
    seen(q((790, 215, -.020), (930, 340, -.012), (990, 520, -.005), (1060, 640, .000), (1122, 760, .000)) if side > 0 else q((790, 215, -.020), (925, 350, -.012), (985, 520, -.005), (1070, 640, .000), (1128, 745, .000), (1112, 825, .004)), .019, **L_)
    seen(q((775, 235, .010), (905, 370, .018), (950, 560, .024), (1040, 730, .024), (1082, 850, .022), (1035, 948, .022)), .021, **L_)
    seen(q((750, 250, .020), (875, 420, .028), (905, 640, .034), (985, 800, .032), (1005, 910, .028), (945, 1012, .026)), .020, **L_)
    seen(q((740, 270, .030), (860, 440, .042), (882, 660, .046), (925, 840, .036), (910, 960, .026), (840, 1046, .020)), .018, **L_)
# Over the forehead: on his left the high wave with a second one below it, on his right three flat ones.
seen([(510, 300, .030), (505, 185, .036), (585, 112, .030), (720, 110, .014), (850, 215, -.004), (945, 350, -.014)], .0230, .017, root=.5, belly=.40, near=0.013, steps=14)
seen([(528, 375, .074), (532, 285, .084), (620, 215, .086), (760, 255, .076), (875, 350, .060), (955, 455, .048)], .0200, .015, root=.5, belly=.42, near=0.013, steps=14)
seen([(545, 372, .088), (600, 268, .102), (705, 245, .104), (812, 340, .094), (872, 500, .081), (878, 660, .074), (860, 765, .072), (822, 838, .0735)], .0140, .010, root=.5, near=0.013, steps=15)
seen([(640, 262, .104), (715, 285, .110), (768, 390, .108), (786, 500, .103), (752, 606, .0965)], .0085, .006, near=0.013, steps=11, sides=5, point=1.9)
seen([(505, 260, .036), (450, 205, .040), (320, 215, .032), (215, 330, .014), (170, 440, .004)], .0190, .014, near=0.013, steps=12)
seen([(515, 335, .066), (455, 262, .078), (330, 288, .074), (240, 400, .058), (210, 490, .046)], .0175, .012, near=0.013, steps=12)
seen([(526, 400, .086), (470, 318, .100), (385, 320, .100), (318, 405, .091), (290, 520, .083), (286, 640, .076), (315, 750, .0725), (374, 838, .0745)], .0125, .009, root=.5, near=0.013, steps=15)
seen([(498, 205, .030), (420, 134, .034), (300, 152, .030), (212, 268, .026)], .0085, .006, near=0.013, steps=10, sides=5, point=1.7)  # the loose strand
M.done()
BAND = 0.9296
H.band(BAND, 0.0035, 0.0095, 0.0065, "Gold", arc=(-60, 60), count=19)
H.gem("circlet_gem", "Sapphire", 0, BAND, 0.0148, 0.0235, 0.0090, off=0.0075, setting_w=0.0056)
for s in (1, -1):
    p = [v3(0.0605 * s, BAND, 0.0885)]
    c, nn = H.place(p[0]), unit(v3(0.45 * s, 0, 0.9))
    F.disc("circlet_stud", "head", "Sapphire", c, nn, 0.0118, 0.0090, ring="Gold")
    # Wing: three feathers beside the stud, the lowest one longest.
    a = p[0] * [s, 1, 1]
    for ln, w in ((((.100, .9130, .066), (.1190, .9240, .050), (.1300, .9430, .040)), .0100), (((.098, .9215, .070), (.1180, .9400, .054), (.1260, .9640, .044)), .0100), (((.082, .9280, .074), (.0980, .9420, .066), (.1040, .9560, .060)), .0085)):
        path = H.place(spline(np.array([a, *ln]) * [s, 1, 1], np.linspace(0, 1, 9)))
        F.add("circlet_wing", "head", "Ivory", *sweep(path, half_round(1.0, 0.42, 5, 0.42), unit(v3(s * 0.45, 0.1, 0.9)), scale=w * np.interp(np.linspace(0, 1, 9), [0, .3, .7, 1], [.70, 1.15, .85, .06]) * 1.35, crease=60), ao=0.6)

# ---------------------------------------------------------------- trunk
F.trunk([(0.558, 0.102, 0.090, 0.082), (0.620, 0.100, 0.092, 0.082), (0.690, 0.110, 0.104, 0.088), (0.762, 0.122, 0.114, 0.094), (0.822, 0.112, 0.092, 0.088), (0.862, 0.076, 0.060, 0.066)])
F.cuirass(0.590, 0.854)
arch = lambda y, k: (lambda a: y - k * (np.abs(a) / 62) ** 2)
F.trunk_plate("breast_low", lambda a: 0.664 - 0.030 * (np.abs(a) / 62) ** 2, arch(0.728, 0.034), -78, 78, off=0.005, keel=0.004)
F.trunk_plate("breast", arch(0.724, 0.034), arch(0.778, 0.030), -76, 76, off=0.009, keel=0.004)
F.trunk_plate("breast_high", arch(0.772, 0.030), 0.826, -72, 72, off=0.005, keel=0.003)
for y, k, off in ((0.665, 0.030, 0.005), (0.726, 0.034, 0.010), (0.777, 0.030, 0.009)):
    F.trunk_band("breast_arc", arch(y, k), -78, 78, "Gold", 0.0125, 0.0055, off, 27)
for s in (1, -1):  # seams of the waist
    p, n = F.T.on(np.linspace(0.600, 0.652, 6), np.radians(np.linspace(18, 40, 6)) * s, 0.0055)
    F.add("seam", "torso", "Gold", *sweep(p, half_round(0.0042, 0.0022, 4), n))
F.belt(0.606, w=0.040, size=(0.034, 0.030))

# ---------------------------------------------------------------- cape, hood folds, collar
# The hem rises behind: it lies on the croup and hangs down beside it.
hem = np.broadcast_to(0.545 - 0.105 * smoothstep(0.35, 0.95, np.abs(np.linspace(-1, 1, 26))), (9, 26))
F.cape(width=(0.122, 0.166, 0.206), wrap=(60, 80, 92), depth=(0.050, 0.095, 0.140), z=(-0.072, -0.078, -0.085), hem=hem, top=0.818, folds=5, fold=0.034, wave=0.014, trim=("Gold", "blr", 0.0165, 0.0050), nv=9, nu=26)


def open_front(p, d):  # the hood leaves collar and breast free
    return carve(d, ball(p, (0, 0.830, 0.105), (0.088, 0.100, 0.125)), 0.014)


cowl = F.cowl([
    cloth_roll(0.098, 0.084, 0.856, front=0.004, back=0.002, r=0.018, z=-0.036),
    cloth_roll(0.126, 0.104, 0.842, front=0.010, back=0.030, point=0.5, r=0.020, r_back=0.024, z=-0.038, tilt=-0.004, turn=-10),
    cloth_roll(0.134, 0.120, 0.826, front=0.006, back=0.074, point=0.9, r=0.016, r_back=0.026, z=-0.040, tilt=-0.004),
], base=(0.112, 0.026, 0.066), base_y=0.832, extra=open_front, tris=1260)
# White scarf plate and the high collar, open before the throat.
for a0, a1, trim in ((-118, 118, ("Gold", "b", 0.0100, 0.0050)), (118, 242, None)):  # no border under the hood
    a = np.radians(np.linspace(a0, a1, 27 if trim else 9))
    G = np.array([np.stack([np.sin(a) * rx, 0 * a + y - 0.020 * np.cos(a) * k, np.cos(a) * rz - 0.026], -1) for rx, rz, y, k in ((0.066, 0.068, 0.880, 0.4), (0.084, 0.088, 0.862, 0.9), (0.106, 0.112, 0.836, 1.2))[:3 if trim else 2]])
    F.plate("gorget", "chest", G, "Steel", (0, 0.84, -0.03), 0.004, trim)
for name, a0, a1, mat in (("collar_blue", 38, 322, "Enamel"), ("collar_l", 9, 37, "Steel"), ("collar_r", 323, 351, "Steel")):
    a = np.radians(np.linspace(a0, a1, 31 if mat == "Enamel" else 6))
    G = np.array([np.stack([np.sin(a) * r, y - 0.012 * np.cos(a) * (1 - t) - 0.006 * np.cos(a) * t, np.cos(a) * (r + 0.004) - 0.030], -1) for r, y, t in ((0.079, 0.912, 1), (0.073, 0.892, 0.5), (0.070, 0.874, 0))])
    F.plate(name, "chest", G, mat, (0, 0.88, -0.03), 0.005, ("Gold", "tblr" if mat != "Enamel" else "t", 0.0070, 0.0040), back=True)
c, n = F.T.on(np.array([0.816]), np.array([0.0]), 0.018)
n = unit(n[0] + v3(0, 0.15, 0))
F.disc("clasp", "chest", "Enamel", c[0], n, 0.0240, 0.0060, ring="Gold")
x, y = v3(1, 0, 0), np.cross(n, v3(1, 0, 0))
F.sun("clasp_sun", lambda q: (c[0] + n * 0.0085 + x * q[:, :1] + y * q[:, 1:], np.broadcast_to(n, (len(q), 3))), 0.0165, height=0.003, region="chest")

# ---------------------------------------------------------------- arms
point = lambda q: -0.020 * np.exp(-(q / 34) ** 2)
for s in (1, -1):
    F.shoulder_plate("lame", s, [(0.064, 0.004), (0.080, -0.030), (0.090, -0.062)], (-126, 126), region="lame", nv=4, dip=point, trim=("Gold", "lbr", 0.0115, 0.0052), rivets=[(0.14, 0.66, 0.0062), (0.86, 0.66, 0.0062)])
    F.shoulder_plate("pauldron", s, [(0.001, 0.050), (0.046, 0.043), (0.078, 0.018), (0.093, -0.018)], (-134, 134), mat="Enamel", closed=True, dip=point, trim=("Gold", "b", 0.0130, 0.0058), rivets=[(0.13, 0.74, 0.0070), (0.87, 0.74, 0.0070)])
    ax, out, fwd = F.shoulder_frame(s)
    c0 = F.j("uarm_" + TAG[s]) + v3(0.012 * s, 0, 0)

    def dome_(q, s=s, ax=ax, out=out, fwd=fwd, c0=c0):  # on the cap, outwards and a little up
        r0 = unit(out * 0.86 + ax * 0.42 + fwd * 0.24)
        sx = unit(fwd - r0 * (fwd @ r0))
        d = unit(r0 + sx * (q[:, :1] / 0.082) + np.cross(r0, sx) * -s * (q[:, 1:] / 0.082))
        h, w = d @ ax, np.sqrt(np.maximum(1 - (d @ ax) ** 2, 0))
        prof = spline(np.array([(0.001, 0.050), (0.046, 0.043), (0.078, 0.018), (0.093, -0.018), (0.098, -0.060)]), np.linspace(0, 1, 90))
        ang = np.arctan2(prof[:, 1], prof[:, 0])[::-1]
        rad = np.interp(np.arctan2(h, w), ang, np.hypot(prof[:, 0], prof[:, 1])[::-1])
        return c0 + d * (rad + 0.0040)[:, None], d
    F.sun("pauldron_sun", dome_, 0.040, region="pauldron", side=TAG[s])
    F.arm(s, r=(0.044, 0.040, 0.035, 0.030), to=0.62, tris=300)
    F.vambrace(s, r=(0.054, 0.043, 0.039, 0.045), ridge="Gold")
    F.fist(s, "Glove", 0.96, tris=860)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.108, 0.060, 0.090), r=(0.054, 0.063, 0.056, 0.043))
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.476 - 0.018 * np.sin(np.pi * u), 26, 120, r=(0.114, 0.100), off=0.012, trim=("Gold", "lb", 0.0120, 0.0052), rivets=[(0.22, 0.72, 0.0085)])
    F.tasset("tasset", s, 0.588, lambda u: 0.520 - 0.020 * np.sin(np.pi * u) + 0.012 * u, 22, 112, r=(0.114, 0.098), off=0.021, trim=("Gold", "b", 0.0085, 0.0042), rivets=[(0.24, 0.36, 0.0085)])
    F.greave(s, r=(0.059, 0.058, 0.055, 0.052, 0.058))
    F.kneecap(s, w=0.056)
    F.boot(s, (1.08, 1.0, 1.00))
F.tabard(0.586, 0.375, half=(0.040, 0.050), z=([0.60, 0.50, 0.40, 0.30], [0.110, 0.133, 0.144, 0.147]), mat="Enamel", nv=8)
F.sun("tabard0_sun", lambda q: (v3(0, 0.455, 0.1445) + np.concatenate([q, 0 * q[:, :1]], 1), np.broadcast_to(v3(0, 0.08, 1), (len(q), 3))), 0.032, region="dyn:tabard0", height=0.004)

# ---------------------------------------------------------------- lance or sword
if SWORD:  # blessed blade: broad white steel, golden wings at the guard, a sapphire
    F.sword(0.600, 0.078, half=0.0310, point=0.085)
    F.guard(top=(0.092, 0.080, 0.066, 0.040), low=(0.052, 0.056, 0.042, 0.020), gem="Sapphire", gem_y=0.068, gem_size=(0.018, 0.024))
    F.grip(-0.100, 0.054, mat="Enamel", rows=8)
    F.ball_pommel(-0.126, 0.024)
else:
    F.lathe("shaft", "Enamel", [(0.0150, -0.345), (0.0150, -0.1), (0.0150, 0.225)], 10)
    F.lathe("pommel", "Gold", [(0.0005, -0.402), (0.013, -0.396), (0.0225, -0.376), (0.0200, -0.360), (0.0150, -0.348), (0.0205, -0.345), (0.0205, -0.330), (0.0145, -0.328)], 14)
    for y in (-0.235, 0.110):
        F.lathe("shaft_ring", "Gold", [(0.0145, y - 0.012), (0.0205, y - 0.010), (0.0205, y + 0.010), (0.0145, y + 0.012)], 12)
    F.lathe("cone_foot", "Gold", [(0.0145, 0.178), (0.0245, 0.182), (0.0245, 0.194), (0.0180, 0.204), (0.0230, 0.226), (0.0480, 0.240), (0.0520, 0.246), (0.0520, 0.258), (0.0440, 0.262)], 18)
    F.lathe("cone", "Enamel", [(0.0450, 0.258), (0.0390, 0.320), (0.0290, 0.450), (0.0170, 0.640)], 18, crease=60)
    F.lathe("socket", "Gold", [(0.0150, 0.626), (0.0215, 0.630), (0.0215, 0.644), (0.0175, 0.650), (0.0240, 0.672), (0.0255, 0.680), (0.0100, 0.683)], 14)
    F.lathe("spearhead", "Steel", [(0.0240, 0.678), (0.0150, 0.742), (0.0004, 0.840)], 8, crease=20)
    for k in range(2):
        g = math.pi * k + math.pi / 2

        def cone(q, g=g):
            y_ = 0.362 + q[:, 1]
            r_ = np.interp(y_, [0.258, 0.320, 0.450, 0.640], [0.045, 0.039, 0.029, 0.017])
            t = g + q[:, 0] / r_
            d = np.stack([np.sin(t), 0 * t, np.cos(t)], -1)
            o, W = F.bones["weapon"]
            return F.wp(d * (r_ + 0.0030)[:, None] + v3(0, 1, 0) * y_[:, None]), d @ W.T
        F.sun("cone_sun", cone, 0.036, region="weapon", height=0.003)

# ---------------------------------------------------------------- shield
right = [(0.0, 0.205), (0.052, 0.180), (0.108, 0.150), (0.128, 0.138), (0.134, 0.120), (0.134, 0.050), (0.126, -0.010), (0.096, -0.090), (0.048, -0.180), (0.0, -0.255)]
on = F.heater_shield(right, 0.085, mat="Enamel", curve_=1.3, line=0)
z_ = F.bones["shield"][1][:, 2]
F.sun("shield_sun", lambda q: (on(q + [0, -0.012], 0.0015), np.broadcast_to(z_, (len(q), 3))), 0.098, height=0.010, core=0.36, region="shield")
F.save()
