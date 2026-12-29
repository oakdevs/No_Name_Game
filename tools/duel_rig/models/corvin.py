"""Corvin, the thief: red hood slipped to one side, black spikes with a rose streak, teal scarf, dark coat with gold edges, two curved daggers."""
from face import hatch, paint_face
from hair_paint import columns
from parts import *
from parts_props import *

SKELETON = {
    "hip": (0.066, 0.545, 0.000), "knee": (0.088, 0.322, 0.008), "ankle": (0.124, 0.122, -0.010),
    "shoulder": (0.122, 0.745, -0.012), "neck": (0, 0.873, -0.030), "waist": 0.626,
    "elbow": (0.176, 0.626, -0.024), "hand": (0.248, 0.468, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.295, -0.020), "base": (0.055, 0.020)},
    "weapon_l": {"hand": "l", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.295, -0.020), "base": (0.055, 0.020)},
}
F = Fighter("corvin", SKELETON, {
    "Skin": painted("corvin_face.png", 0.62, faces=4), "Hair": painted("corvin_hair.png", 0.66, 0.03),
    "Hood": matte("#93301f", 0.88), "Scarf": matte("#11676a", 0.82), "Coat": matte("#3a282a", 0.80), "Patch": matte("#d98c4e", 0.80), "Thread": matte("#e8a458", 0.7),
    "Leather": matte("#573530", 0.60), "Glove": matte("#5a342b", 0.64), "Boot": matte("#5c3a33", 0.58), "Sole": matte("#4c2f2a", 0.72),
    "Gold": GOLD, "Steel": metal("#c9c8dc", 0.24),
})
SKIN = "#f0a878"

# ---------------------------------------------------------------- head
H = F.head(shape={"width": 0.90, "jaw": 0.047, "jaw_y": 0.834, "chin": 0.011, "long": 0.002, "nose": {"bridge": 0.0042, "tip": 0.0048, "wing": 0.0036}}, scale=0.87)
H.paint("corvin_face.png", skin=SKIN,
        eyes=dict(shape="sharp", y=0.8790, width=0.044, height=0.0195, iris=("#1c5a12", "#5cb02c", "#b4ec7c"), lid=0.0048),
        brows=dict(points=[(0.0095, 0.8960), (0.026, 0.9045), (0.048, 0.9160), (0.068, 0.9150)], width=[0.0045, 0.0095, 0.0085, 0.0015], color="#1e1418", frown=0.5),
        mouth=dict(kind="line", y=0.8190, width=0.040, corner=0.0036), blush=0.22,
        extras=[hatch((0.050, 0.8590), count=4, size=0.008, gap=0.0050)])
H.build(hide=lambda c: (c[:, 1] > 0.955) | (c[:, 2] < -0.045) & (c[:, 1] > 0.82))
K1, K2, SH = ("#0c080a", "#1b1317", "#3a2d33", "#161013"), ("#0a0708", "#171013", "#32272c", "#140e11"), ("#2a1e20", "#4a383a", "#5e4a4a", "#3e2e30")
ROSE = "#b98679"
columns(F.picture("corvin_hair.png"), [K1, K2, K1, K2, (*K1, ROSE), (*K2, ROSE), K2, SH])
H.hair_cap(tint=1.0, cut=(0.958, 0.066, 0.76, 0.65), uv=(0.94, 0.45))
L = Locks(seed=5)


def spike(w, *path, strip=(0, 1, 2, 3), h=0.55, steps=8):
    L.add([v3(*p) for p in path], w * 1.36, w * h * 1.25, center=SKULL, strip=strip, steps=steps, root=0.70, belly=0.36, point=1.05)


SKULL = v3(0, 0.915, -0.018)
# Fan of spikes from the parting on his left to his right and to the front: first the back ones.
spike(.034, (.030, 1.022, -.010), (-.045, 1.065, .030), (-.120, 1.078, .070), (-.182, 1.040, .098))
spike(.036, (.030, 1.022, .000), (-.060, 1.042, .040), (-.135, 1.025, .078), (-.200, .955, .100))
spike(.034, (.000, 1.015, .010), (-.080, 1.010, .055), (-.140, .965, .085), (-.186, .880, .098))
spike(.032, (-.040, 1.005, -.010), (-.105, .985, .030), (-.135, .930, .050), (-.146, .845, .060))
spike(.028, (-.060, .985, -.020), (-.112, .945, .010), (-.120, .890, .030), (-.112, .815, .045))
# Fringe over forehead and right eye.
spike(.030, (.020, 1.018, .020), (-.045, 1.010, .092), (-.095, .950, .118), (-.112, .858, .118))
spike(.027, (.020, 1.015, .025), (-.030, .995, .105), (-.062, .940, .124), (-.078, .872, .112))
spike(.027, (.030, 1.015, .025), (-.005, .990, .108), (-.022, .940, .126), (-.012, .876, .122))
spike(.024, (.040, 1.010, .025), (.030, .982, .104), (.022, .945, .118), (.020, .900, .112))
spike(.022, (.045, 1.005, .020), (.058, .970, .088), (.066, .940, .092), (.060, .912, .092))
# The two that carry the streak lie on top.
spike(.036, (.045, 1.030, .000), (-.010, 1.045, .070), (-.075, 1.008, .118), (-.150, .915, .138), strip=4)
spike(.033, (.045, 1.026, .010), (.010, 1.030, .088), (-.040, .985, .130), (-.092, .900, .140), strip=2)
spike(.026, (.040, 1.034, -.010), (-.010, 1.078, .035), (-.070, 1.098, .070), (-.135, 1.086, .098))
H.locks(L)

# ---------------------------------------------------------------- hood
hood = LooseHood(H, "Hood", edge=[(1.14, .058), (1.06, .060), (1.005, .046), (0.965, -.010), (0.93, -.042), (0.875, -.050), (0.835, -.040), (0.80, -.020), (0.765, .004), (0.72, .014)],
                 center=(.012, .955, -.044), radii=(.140, .143, .134), skirt=((.90, .142), (.812, .178), (.715, .120)),
                 peak=[((.050, .985, -.110), .070), ((.105, .955, -.182), .040), ((.146, .885, -.212), .007)], slant=-0.10)
hood.build()
top = hood.spot((.066, .126, -.030), up=(0, .4, 1))
hood.patch(top, [(-.034, -.030), (.030, -.036), (.034, .026), (-.028, .032)], "Patch")
stitches(F, "stitch", "head", lambda x, y: tuple(H.place(q) if i == 0 else q for i, q in enumerate(top(x, y))), [(-.020, .032, 80), (.012, .030, 95), (.035, -.004, 5)], r=.0034, length=.026)
for d in ((1, -.62, -.34), (-1, -.62, -.34)):
    at_ = hood.spot(d)
    stitches(F, "stitch", "head", lambda x, y: tuple(H.place(q) if i == 0 else q for i, q in enumerate(at_(x, y))), [(0, 0, 12), (-.011, .001, 88), (.011, .003, 96)], r=.0040, length=.036)
# Strap with lock picks at the left temple.
way = spline(np.array([(.050, 1.000, .090), (.094, .976, .052), (.132, .950, .000), (.150, .934, -.052)]), np.linspace(0, 1, 9))
way, out = hood.on(unit(way - hood.c), 0.0035)
H.add("pick_strap", "Leather", *sweep(way, bar(.038, .009, .3), out, crease=40))
for i in (1, 7):
    H.add("strap_stud", "Gold", *dome(way[i] + out[i] * .009, out[i], .0088, .0062, 10, 2))
for i, bend in ((3, 1), (4, -1), (5, 1)):
    n, along = out[i], unit(way[i + 1] - way[i - 1])
    up = unit(np.cross(along, n))
    up = up if up[1] > 0 else -up
    o = way[i] + n * .012 + up * .012
    H.add("pick_foot", "Steel", *sweep(np.array([o, o + up * .024]), round_profile(6) * [.0066, .0050], n, crease=40))
    H.add("pick", "Steel", *sweep(np.array([o + up * .022, o + up * .048, o + up * .062 + along * .001 * bend, o + up * .070 - along * .006 * bend, o + up * .066 - along * .013 * bend]), round_profile(6) * .0034, n, crease=60))

# ---------------------------------------------------------------- coat
F.trunk([(0.520, 0.092, 0.086, 0.080), (0.626, 0.086, 0.084, 0.076), (0.700, 0.098, 0.094, 0.082), (0.750, 0.104, 0.088, 0.080), (0.800, 0.082, 0.066, 0.068), (0.850, 0.050, 0.048, 0.050)])
F.cuirass(0.585, 0.842, "Coat")
F.trunk_band("coat_seam", 0.690, -1.5, 1.5, "Leather", 0.10, 0.003, 0.002, 3)
F.belt(0.626, w=0.042, off=0.007, size=(0.034, 0.028))
for s in (1, -1):
    p, n = F.T.on(np.array([0.626]), np.array([D(42 * s)]), 0.0145)
    F.add("belt_stud", "torso", "Gold", *dome(p[0], n[0], 0.0068, 0.0045, 9, 2))
    F.trunk_plate("lapel", lambda a, s=s: 0.706 + 0.034 * np.clip((np.abs(a) - 30) / 34, 0, 1), 0.778, *sorted((28 * s, 64 * s)), mat="Coat", off=0.007, nu=7, nv=4, trim=("Gold", "lbr", 0.0095, 0.0042))
F.skirt("coat", 0.612, 0.478, (0.091, 0.087), (0.134, 0.118), "Coat", folds=10, fold=0.006, a0=17, a1=343, trim=("Gold", "blr", 0.0165, 0.0052), nu=41, nv=7, side_drop=-0.030)
p = v3(0.062, 0.540, 0.096)
F.add("flap_stud", "robe", "Gold", *dome(p, (0.5, 0.1, 0.86), 0.0095, 0.0070, 10, 2))
stand_collar(F, 0.835, 0.882, (0.056, 0.054), (0.060, 0.058), -0.028, open_=22, mat="Coat", trim=("Gold", 0.0085, 0.0040), notch=0.006)

# ---------------------------------------------------------------- shoulder cape, scarf
G = open_mantle(F, "mantle", "Hood", (0.082, 0.082, 0.078, 0.836), (0.204, 0.112, 0.140, 0.752, 0.700, 0.652), z=-0.028, open_=(30, 42), folds=11, fold=0.009, trim=None)
for i in (0, -1):
    p = G[3][i] + (G[3][1 if i == 0 else -2] - G[3][i]) * 0.9
    n = unit(p - v3(0, 0.74, -0.03))
    F.disc("mantle_button", "capelet", "Gold", p + n * 0.004, n, 0.0145, 0.008)
F.cowl([
    v_roll(0.076, 0.078, 0.858, front=0.040, back=0.006, r=0.017, z=-0.022, wide=(85, 80)),
    v_roll(0.088, 0.096, 0.840, front=0.056, back=0.016, r=0.018, r_front=0.017, z=-0.020, wide=(85, 80)),
    v_roll(0.084, 0.106, 0.820, front=0.068, back=0.020, r=0.016, r_front=0.015, z=-0.020, wide=(85, 80)),
], base=None, mat="Scarf", tris=1700, name="scarf")
F.add("scarf_end", "chest", "Scarf", *strand(np.array([(0.006, 0.778, 0.084), (-0.006, 0.745, 0.098), (-0.024, 0.712, 0.106), (-0.044, 0.668, 0.106)]), 0.032, 0.012, np.array([0.0, 0, 1]), steps=8, belly=0.2, sharp=0.8)[:2])

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Coat", r=(0.044, 0.041, 0.037, 0.031), to=0.66)
    F.vambrace(s, r=(0.046, 0.041, 0.037, 0.039), start=0.004, crest=0.0, notch=0.0, mat="Leather", trims=(("Gold", 0.0115, 0.0045), ("Gold", 0.0165, 0.0062)))
    el, wr, fa = F.forearm_frame(s)[:3]
    L_ = np.linalg.norm(wr - el)
    for k, r in ((0.24, 0.0475), (0.44, 0.0450)):
        c = strap(F, "arm_strap", "farm", "Leather", el, wr, (el + fa * L_ * k)[1], r, w=0.027, h=0.0065, count=18, side=t)
        n = unit(v3(s * 0.75, 0, 0.55) - fa * (v3(s * 0.75, 0, 0.55) @ fa))
        F.add("arm_stud", "farm", "Gold", *dome(c + n * (r + 0.006), n, 0.0122, 0.0085, 10, 2), side=t)

# ---------------------------------------------------------------- daggers


def dagger(s):
    F.fist(s, "Glove", 0.96, grip=0.0145)
    F.grip(-0.085, 0.042, 0.0138, "Leather", pitch=0.017)
    F.ball_pommel(-0.098, 0.0190)
    bent_guard(F, 0.044, y=0.050, droop=0.020, r=0.0120)
    curved_blade(F, [(0.050, -0.028), (0.115, 0.000), (0.185, 0.006), (0.250, -0.006), (0.300, -0.030)], [0.050, 0.060, 0.053, 0.034, 0.0], thick=0.0085)


dagger(-1)
with other_hand(F, 1, (0, 0.10, 1), (0, -1, 0)):
    dagger(1)

# ---------------------------------------------------------------- legs
F.trousers("Coat", hip_r=(0.086, 0.058, 0.078), r=(0.052, 0.060, 0.056, 0.046), puff=0.003, folds=0.0020)
for s in (1, -1):
    t = TAG[s]
    hi, kn, an = F.j("thigh_" + t), F.j("shin_" + t), F.j("foot_" + t)
    c = strap(F, "thigh_strap", "leg", "Leather", hi, kn, 0.420, 0.0675, w=0.026, h=0.0065, count=20, side=t)
    F.boot_cuff(s, 0.292, 0.222, 0.063, 0.057, name="sock", mat="Leather", thick=0.007)
    F.boot_cuff(s, 0.228, 0.158, 0.081, 0.079, mat="Boot", thick=0.010)
    F.boot(s, (1.24, 1.28, 1.14), toe=None, shaft=0.030)
    m = an + (kn - an) * (0.193 - an[1]) / (kn[1] - an[1])
    n = unit(v3(s * 0.45, 0, 1))
    F.add("cuff_stud", "shin", "Gold", *dome(m + n * 0.082, n, 0.0135, 0.0085, 12, 3), side=t)
    n = unit(v3(s * 0.55, 0, 1))
    if s == 1:
        pouch(F, "pouch", "leg", c + n * 0.063 + v3(0, 0.012, 0), n, (0.040, 0.056, 0.030), side=t)
    else:
        x = unit(np.cross(UP, n))
        F.add("thigh_buckle", "leg", "Gold", *sweep(np.array([c + n * 0.0750 + x * a * 0.016 + UP * b * 0.0190 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]), bar(0.0085, 0.0065, 0.3), n, closed=True, crease=38), side=t)
F.save()
