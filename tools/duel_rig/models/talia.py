"""Talia, the scout: raised olive hood with a golden edge over dark hair and a braid, thick cowl, shoulder guard, cream tunic, bow and quiver."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import buckle, star
from parts_hair import Mane, plait
from parts_hood import EDGE, hood
from parts_robe import leave_away
from parts_woman import lady

LIMB = [(0.0, 0.0), (0.070, -0.006), (0.180, -0.030), (0.270, -0.050), (0.350, -0.062), (0.395, -0.084)]
SKELETON = {
    "hip": (0.066, 0.555, 0.000), "knee": (0.088, 0.335, 0.008), "ankle": (0.112, 0.102, -0.012),
    "shoulder": (0.108, 0.800, -0.012), "elbow": (0.168, 0.684, -0.022), "hand": (0.236, 0.535, 0.020),
    "neck": (0, 0.911, -0.030), "waist": 0.655,
    "skirt": {"follow": 1.0, "swing": 0.30},
    "weapon": bow_table(LIMB, -0.088),
    "cape": [(0.085, 0.780, -0.100), (0.130, 0.570, -0.145), (0.215, 0.217, -0.178)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.650, 0.082), (0, 0.52, 0.104), (0, 0.380, 0.112)]),
               "hairbraid0": ("chest", 4, [(0.052, 0.905, 0.030), (0.062, 0.840, 0.092), (0.060, 0.730, 0.128)])},
}
F = Fighter("talia", SKELETON, {
    "Skin": painted("talia_face.png", 0.60, 0.17, faces=4), "Hair": painted("talia_hair.png", 0.58, 0.10),
    "Cloak": matte("#565a1c", 0.84), "Cream": matte("#d3b390", 0.82), "Breeches": matte("#3a2820", 0.85),
    "Leather": matte("#573226", 0.60), "Boot": matte("#6a3f2c", 0.58), "Glove": matte("#593526", 0.62),
    "Gold": GOLD, "Wood": matte("#87481f", 0.50), "Fletch": matte("#ecdcc0", 0.8),
})
SKIN = "#e4925c"

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width.
FACE = ((0.7735, 0.0090), (0.7800, 0.0270), (0.7900, 0.0410), (0.8000, 0.0500), (0.8100, 0.0570), (0.8200, 0.0620), (0.8300, 0.0655), (0.8450, 0.0695), (0.8600, 0.0715), (0.8800, 0.0725), (0.9000, 0.0715), (0.9200, 0.0690), (0.9500, 0.0620))
H = F.head(scale=0.80, **lady(FACE))
# The fringe across the forehead; it moves up in the hurt face.
FRINGE = [(-0.10, 0.960), (0.050, 0.960), (0.032, 0.925), (0.012, 0.902), (-0.011, 0.890), (-0.0125, 0.900), (-0.020, 0.9075), (-0.056, 0.9130), (-0.068, 0.916), (-0.10, 0.930)]
drawn_face(H, "talia_face.png", "faces_talia.png", marks=(192, 357, 476), outline=FACE, hide=[
    [(-0.09, 0.930), (-0.069, 0.920), (-0.0765, 0.890), (-0.0715, 0.860), (-0.058, 0.838), (-0.09, 0.838)],
    [(0.09, 0.960), (0.043, 0.955), (0.0690, 0.912), (0.0755, 0.888), (0.0705, 0.860), (0.058, 0.840), (0.09, 0.843)]], rose=0.30, only={**{q: [FRINGE] for q in ("normal", "effort", "closed")}, "hurt": [
    [(-0.10, 0.960), (0.055, 0.960), (0.030, 0.933), (0.010, 0.9285), (0.000, 0.916), (-0.010, 0.9050), (-0.020, 0.9280), (-0.050, 0.922), (-0.10, 0.918)],
    [(0.09, 0.930), (0.058, 0.930), (0.0685, 0.912), (0.0690, 0.870), (0.09, 0.860)]]}, mirror={"hurt": [[(-0.10, 0.960), (-0.002, 0.960), (-0.002, 0.872), (-0.10, 0.872)]]})
H.build(2300, hide=lambda c: (c[:, 1] > 0.960 - 0.30 * (0.05 - c[:, 2])) | (c[:, 2] < -0.050))
D1, D2 = ("#24120c", "#4c2e22", "#8a6250", "#5a382a"), ("#1e0f0a", "#3f251b", "#765141", "#4a2d22")
ribbons(F.picture("talia_hair.png"), [D1, D2, D1, D2, D1, D2, D1, D2], shine=0.6)
H.hair_cap(tint=0.8, uv=(0.06, 0.30), cut=(0.955, 0.066, 0.76, 0.65), radii=(0.092, 0.104, 0.100), center=(0, 0.915, -0.026))
M = Mane(H, seed=8)
R = lambda *w: [H.point(*q) for q in w]
Z = dict(steps=11, sides=5, root=0.55, belly=0.42, point=2.0)
# Parting on her left; the fringe is swept to her right in long pointed strands, one falls between the brows.
Z = dict(steps=11, sides=5, root=0.45, belly=0.45, point=1.7)
for w, way in ((.0130, ((.036, .966, .002), (.026, .948, .016), (.010, .922, .018), (-.012, .896, .012))),
               (.0165, ((.033, .970, .002), (.008, .956, .018), (-.024, .932, .020), (-.058, .911, .016))),
               (.0200, ((.031, .976, .002), (-.010, .972, .020), (-.056, .948, .022), (-.100, .926, None, .040))),
               (.0220, ((.030, .982, .002), (-.020, .988, .020), (-.068, .962, .020), (-.096, .915, None, .030), (-.110, .880, None, .030))),
               (.0135, ((-.058, .945, .004), (-.079, .908, .012), (-.079, .872, .012), (-.061, .841, .006))),
               (.0135, ((.038, .966, .002), (.054, .940, .014), (.071, .905, .014), (.080, .870, .010), (.062, .840, .006))),
               (.0175, ((.037, .974, .002), (.066, .955, .016), (.092, .910, None, .032), (.100, .870, None, .034), (.092, .840, None, .040))),
               (.0200, ((.035, .982, .002), (.070, .975, .016), (.098, .930, None, .010), (.106, .880, None, .010))),
               (.0230, ((-.076, .930, None, .010), (-.098, .880, None, .016), (-.100, .830, None, .020), (-.082, .785, None, .030))),
               (.0170, ((-.080, .900, None, -.010), (-.108, .860, None, -.006), (-.112, .815, None, .000), (-.100, .780, None, .010))),
               (.0170, ((.080, .900, None, -.012), (.106, .860, None, -.010), (.108, .820, None, -.006), (.098, .785, None, .002))),
               (.0210, ((.078, .930, None, .010), (.096, .880, None, .010), (.096, .830, None, .012), (.082, .795, None, .020)))):
    M.front(way, w, w * 0.62, **Z)
M.done()
B = lambda *q: H.local(v3(*q))
M.raw([H.point(110, -24, .004), B(0.060, 0.905, -0.010), B(0.060, 0.888, 0.045), B(0.060, 0.862, 0.088)], 0.023, 0.020, steps=9, sides=6, root=0.6, point=5.0)
M.done("braid_root", hide=False)
plait(H, [B(0.057, 0.892, 0.060), B(0.060, 0.862, 0.100), B(0.061, 0.830, 0.122), B(0.060, 0.800, 0.133)], 0.0345, count=4, region="dyn:hairbraid0", fall=(H.local(v3(0, 0.880, 0))[1], H.local(v3(0, 0.830, 0))[1]),
      taper=0.80, tie=("Gold", 0.026), tail=0.092, tail_w=1.0, curl=(0.004, 0.0, 0.006), steps=7, sides=6)
hood(H, "Cloak", inside="Breeches", edge=EDGE, brow=((0, 0.956, 0.036), (0.088, 0.104, 0.098)), skull=((0, 0.866, -0.050), (0.144, 0.168, 0.140)), low=(0.700, 0.120, 0.116))

# ---------------------------------------------------------------- body
F.trunk([(0.520, 0.092, 0.074, 0.076), (0.590, 0.088, 0.072, 0.072), (0.655, 0.069, 0.061, 0.059), (0.715, 0.078, 0.074, 0.067), (0.770, 0.088, 0.079, 0.074), (0.820, 0.080, 0.058, 0.066), (0.860, 0.048, 0.042, 0.044)])
F.cuirass(0.610, 0.850, "Cream", rows=8, count=28)
y = np.linspace(0.785, 0.660, 7)
a = np.interp(y, [0.660, 0.700, 0.785], [15, 17, 44])
Q = np.array([F.T.on(np.full(7, b), np.radians(np.linspace(-w, w, 7)), 0.0016)[0] for b, w in zip(y, a)])
F.plate("front", "torso", Q, "Cloak", (0, 0.72, 0), 0.002, trim=("Gold", "lr", 0.0095, 0.0034))
F.belt(0.662, w=0.038, buckle=None)
c = F.T.on(np.array([0.662]), np.array([0.0]), 0.0225)[0][0]
buckle(F, c, v3(0, 0, 1), v3(1, 0, 0), (0.0290, 0.0345), wire=0.0110)
# Skirt: plain strips in front, the longer sides with a green and golden hem, two short flaps with studs on top.
for s in (1, -1):
    sweep_ = lambda a, b: dict(a0=a if s > 0 else -b, a1=b if s > 0 else -a)
    F.skirt("skirt_in", 0.655, 0.330, (0.070, 0.062), (0.135, 0.106), "Cream", folds=3, fold=0.004, nu=6, nv=6, flare=0.8, **sweep_(14, 46))
    G = F.skirt("skirt", 0.655, 0.330, (0.074, 0.067), (0.158, 0.124), "Cream", folds=5, fold=0.006, nu=15, nv=7, flare=0.8, side_drop=0.004, **sweep_(30, 179))
    n = surface_normals(G, (0, 0.5, 0))
    band = lambda v, w, h, m, nm, k=6: F.add(nm, "robe", m, *sweep(np.array([at(G, u, v) for u in np.linspace(0, 1, 17)]), bar(w, h, 0.25), np.array([at(n, u, v) for u in np.linspace(0, 1, 17)])))
    band(0.905, 0.036, 0.0040, "Cloak", "hem_band")
    band(0.845, 0.011, 0.0060, "Gold", "hem_line")
    band(0.980, 0.014, 0.0068, "Gold", "hem_line")
    f = F.skirt("flap", 0.652, 0.545, (0.078, 0.070), (0.118, 0.098), "Cream", folds=2, fold=0.002, nu=9, nv=4, trim=("Gold", "lbr", 0.0095, 0.0040), side_drop=0.004, **sweep_(20, 84))
    p, q = at(f, 0.50, 0.62), at(surface_normals(f, (0, 0.5, 0)), 0.50, 0.62)
    F.add("flap_stud", "robe", "Gold", *dome(p + q * 0.002, q, 0.0105, 0.0070, 10, 2))
G = F.tabard(0.655, 0.402, half=(0.028, 0.042), z=([0.66, 0.52, 0.38], [0.074, 0.114, 0.124]), point=0.032, mat="Cloak", trim=("Gold", 0.0105, 0.0046))
star(F, v3(0, 0.455, np.interp(0.448, [0.38, 0.52, 0.66], [0.124, 0.114, 0.081]) + 0.013), v3(0, 0.1, 1), v3(0, 1, 0), 0.0290, 0.0410, 0.0135, region="dyn:tabard0")

# ---------------------------------------------------------------- cape and cowl
F.cape("Cloak", width=(0.088, 0.142, 0.218), wrap=(60, 72, 82), depth=(0.046, 0.072, 0.112), z=(-0.066, -0.076, -0.090), hem=0.214, top=0.785, folds=5, fold=0.028, wave=0.008, trim=("Gold", "lbr", 0.0215, 0.0052), nu=29, shade=0.45)
cowl = F.cowl([
    NECK := cloth_roll(0.086, 0.086, 0.888, front=0.040, back=0.004, r=0.018, z=-0.034, tilt=0.004, turn=-8, count=30),
    cloth_roll(0.122, 0.110, 0.866, front=0.046, back=0.014, r=0.021, z=-0.034, tilt=-0.008, turn=16, count=30),
    cloth_roll(0.150, 0.122, 0.838, front=0.054, back=0.032, side=0.006, r=0.022, z=-0.034, tilt=0.006, turn=-14, count=30),
    cloth_roll(0.166, 0.128, 0.808, front=0.056, back=0.050, side=0.014, point=0.4, r=0.021, z=-0.034, tilt=-0.006, turn=10, count=30),
    cloth_roll(0.172, 0.124, 0.782, front=0.054, back=0.062, side=0.018, point=0.5, r=0.016, z=-0.036, tilt=0.004, turn=-6, count=30),
], base=(0.150, 0.044, 0.078), base_y=0.822, tris=2700)

path, r = NECK
i = np.nonzero(path[:, 2] > -0.050)[0]
i = i[np.argsort(np.arctan2(path[i, 0], path[i, 2] + 0.034))]
n = unit((path[i] - [0, 0, -0.034]) * [1, 0, 1])
F.add("cowl_line", "chest", "Gold", *sweep(path[i] + v3(0, 1, 0) * r[i][:, None] * 0.80 - n * r[i][:, None] * 0.45, half_round(0.0100, 0.0052, 4), unit(v3(0, 1, 0) - n * 0.4)))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Cream", r=(0.036, 0.042, 0.041, 0.034), wrinkles=0.0030, tris=400, to=0.55)
    F.vambrace(s, r=(0.0430, 0.0445, 0.0465, 0.0485), start=0.38, end=0.80, crest=0.0, notch=0.0, trims=(("Gold", 0.0150, 0.0050), ("Gold", 0.0175, 0.0060)), mat="Cloak", count=18, rows=3)
    F.vambrace(s, r=(0.030, 0.031, 0.031, 0.032), start=0.70, end=0.93, crest=0.0, notch=0.0, trims=(None, ("Glove", 0.0085, 0.0040)), mat="Glove", count=14, rows=3)
    F.fist(s, "Glove", 0.93, tint=(0.72, 0.66, 0.62), tris=860)
F.shoulder_plate("pauldron", -1, [(0.001, 0.070), (0.042, 0.062), (0.070, 0.036), (0.084, 0.002)], (-180, 180), closed=True, trim=("Gold", "b", 0.0135, 0.0060), nu=20, nv=6, mat="Leather", center=(0.014, 0.024, 0.0))
ax, out, fwd = F.shoulder_frame(-1)
for v in (1, -1):
    p = F.j("uarm_r") + v3(-0.014, 0.022, 0) + ax * 0.034 + unit(fwd * v + out * 0.05) * 0.0740
    F.add("pauldron_stud", "pauldron", "Gold", *dome(p, unit(p - F.j("uarm_r")), 0.0100, 0.0070, 10, 2), side="r")

leave_away(F, "sleeve", lambda c: (c[:, 1] > 0.780) & (np.abs(c[:, 0]) < 0.160))  # inside the cowl
# ---------------------------------------------------------------- legs
F.trousers("Breeches", hip_r=(0.086, 0.056, 0.070), r=(0.036, 0.035, 0.036, 0.039), folds=0.0, tris=900, to=0.80)
leave_away(F, "trousers", lambda c: (c[:, 1] > 0.400) & (np.abs(c[:, 0]) > 0.048))  # hidden by the tunic
for s in (1, -1):
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    G = np.array([np.stack([c[0] + np.sin(ph) * r, 0 * ph + y + 0.003 * np.sin(3 * ph), c[2] + np.cos(ph) * r], -1) for y, r in ((0.318, 0.043), (0.302, 0.054), (0.280, 0.058), (0.258, 0.055), (0.244, 0.043)) for c in [an + (kn - an) * (y - an[1]) / (kn[1] - an[1])]])
    F.tube("puff", "shin", "Breeches", G, 75, side=t)
    F.boot(s, (1.04, 1.02, 0.94), toe=None, shaft=-0.010, tris=480, sole="Leather")
    F.boot_cuff(s, 0.198, 0.118, 0.0490, 0.0545, mat="Leather", trim=[(1, "Gold", 0.0135, 0.0060)])
    F.boot_cuff(s, 0.142, 0.127, 0.0575, 0.0590, mat="Gold", thick=0.004, name="cuff_band")
    m = an + (kn - an) * (0.166 - an[1]) / (kn[1] - an[1])
    for d in (v3(0.62 * s, 0, 1), v3(1.0 * s, 0, -0.25), v3(-0.75 * s, 0, 0.8)):
        d = unit(d)
        F.add("cuff_stud", "shin", "Gold", *dome(m + d * 0.0515, d, 0.0120, 0.0072, 10, 2), side=t)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.026, 0.640, -0.158), v3(-0.098, 0.872, -0.184)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h) in enumerate(((-.018, .004, .122), (.004, .014, .132), (.020, -.008, .118))):
        w = unit(d + x * u * 5 + y * v * 5)
        arrow(add, mouth + x * u + y * v + w * h, -w, x + y * 0.4 * i, h + 0.030, fletch=(("Fletch", 20), ("Fletch", 140), ("Fletch", 260)), size=(0.056, 0.0165), head=None, ring=None, back=0.016, sides=5)


quiver(F, low, high, (0.0330, 0.0365), "Leather", bands=(0.0, 0.76, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Breeches")
bow(F, LIMB, w=(0.0120, 0.0120, 0.0065), d=(0.0125, 0.0110, 0.0060), string=(-0.088, 0.0017), grip_y=(-0.062, 0.062), rings=None, tips=None, string_mat="Fletch", steps=14)
F.save()
