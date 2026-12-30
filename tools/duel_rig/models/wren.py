"""Wren, the wind mage: short teal hair blown to one side, golden laurel circlet with a diamond, teal cowl over a two-layered ivory mantle, the gale tome."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_finery import circlet, small_leaf
from parts_hair import Mane
from parts_magic import open_hand, star8
from parts_puffs import between, hook, line_cape, traced
from parts_robe import leave_away
from parts_staff import tome
from parts_woman import lady

SCALE = 0.80
SKELETON = {
    "hip": (0.066, 0.555, 0.000), "knee": (0.088, 0.330, 0.008), "ankle": (0.118, 0.106, -0.012),
    "shoulder": (0.108, 0.800, -0.012), "elbow": (0.158, 0.672, -0.022), "hand": (0.230, 0.520, 0.020),
    "neck": (0, 0.900, -0.026), "waist": 0.655,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.095, "base": 0.045},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.020},
    "cape": [(0.096, 0.800, -0.088), (0.146, 0.580, -0.136), (0.248, 0.225, -0.172)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.645, 0.092), (0, 0.51, 0.128), (0, 0.390, 0.136)])},
}
F = Fighter("wren", SKELETON, {
    "Skin": painted("wren_face.png", 0.60, 0.17, faces=4), "Hair": painted("wren_hair.png", 0.55, 0.08),
    "Ivory": matte("#d8cbc5", 0.74), "Cowl": matte("#0d565c", 0.74), "Tabard": matte("#0f767c", 0.66), "Glove": matte("#0f474f", 0.62), "Boot": matte("#136a71", 0.42), "Belt": matte("#0b3a42", 0.58),
    "Gold": GOLD, "Gem": metal("#1fd0cc", 0.12, 0.1, glow=0.28), "Paper": matte("#f0d9b8", 0.80), "Light": matte("#8ff5ea", 0.30, glow=1.0),
})

# ---------------------------------------------------------------- head
from head_wren import head
head(F, F.head(scale=SCALE))

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.092, 0.076, 0.076), (0.560, 0.089, 0.075, 0.074), (0.655, 0.068, 0.062, 0.060), (0.710, 0.075, 0.069, 0.066), (0.765, 0.084, 0.075, 0.072), (0.815, 0.076, 0.056, 0.064), (0.860, 0.048, 0.042, 0.044)])
F.cuirass(0.600, 0.858, "Ivory", rows=8, count=24)
F.trunk_plate("front_panel", 0.655, 0.835, -29, 29, "Tabard", off=0.0035, thick=0.003, nu=9, nv=7)
for s in (1, -1):
    p, n = F.T.on(np.linspace(0.838, 0.655, 9), np.radians(np.full(9, 30.0)) * s, 0.0040)
    F.add("panel_edge", "torso", "Gold", *sweep(p, bar(0.0110, 0.0056, 0.3), n, crease=42))
F.belt(0.656, mat="Belt", w=0.050, buckle=None)
c = F.T.on(np.array([0.655]), np.array([0.0]), 0.0205)[0][0]
F.disc("belt_disc", "torso", "Gold", c + v3(0, 0, 0.002), v3(0, 0, 1), 0.0285, 0.0085, ring="Gold")
F.add("belt_gem", "torso", "Gem", *dome(c + v3(0, 0, 0.0090), v3(0, 0, 1), 0.0190, 0.0100, 14, 3))
F.skirt("skirt", 0.642, 0.468, (0.071, 0.065), (0.128, 0.106), "Ivory", folds=6, fold=0.004, region="robe", nu=31, nv=6, a0=9, a1=351, trim=("Gold", "b", 0.0130, 0.0050), side_drop=-0.026)
for s in (1, -1):  # flaps over it
    F.skirt("flap", 0.644, 0.555, (0.076, 0.070), (0.116, 0.098), "Ivory", folds=2, fold=0.0, region="robe", nu=9, nv=4, a0=22 if s > 0 else -112, a1=112 if s > 0 else -22, trim=("Ivory", "blr", 0.0100, 0.0034), side_drop=-0.010, thick=0.005)
F.tabard(0.652, 0.390, half=(0.0360, 0.0560), z=([.39,.49,.56,.626,.652], [.130,.116,.102,.081,.069]), point=0.046, mat="Tabard", trim=("Gold", 0.0130, 0.0050))

# Two layers of the mantle, open in a V below the clasp.
def layer(name, a0, a1, top, hem, count, rows, trim, seed, drop=0.55):
    """hem: [(degrees from the front, half width, depth, height)]."""
    A = np.concatenate([np.linspace(a0, a1, count)])
    q = np.array(hem, float)
    G = []
    for v in np.linspace(0, 1, rows):
        rx, rz, y = (np.interp(np.abs(A), q[:, 0], q[:, i]) for i in (1, 2, 3))
        f, g = v ** drop, v ** 1.5
        wave = 0.0045 * v * np.sin(np.radians(A) * 11 + seed) * np.clip(np.abs(np.sin(np.radians(A))), 0.2, 1)
        r = lambda o, e: o + (e - o) * f + wave
        G.append(np.stack([r(top[0], rx) * np.sin(np.radians(A)), top[2] + (y - top[2]) * g, r(top[1], rz) * np.cos(np.radians(A)) + top[3]], -1))
    G = np.array(G)
    F.cloth(name, "capelet", "Ivory", G, 0.005, 70, (0, 0.72, -0.02), ("Gold", trim, 0.0130, 0.0052))
    return G


for s in (1, -1):
    a0, a1 = (14, 138) if s > 0 else (-138, -14)
    layer("mantle_low", a0, a1, (0.082, 0.076, 0.836, -0.020), [(14, 0.112, 0.103, 0.778), (40, 0.150, 0.114, 0.742), (70, 0.186, 0.118, 0.708), (95, 0.194, 0.114, 0.696), (138, 0.166, 0.114, 0.690)], 15, 6, "b" + ("l" if s > 0 else "r"), 1.0 * s)
A_ = np.linspace(7, 353, 37)
G = []
hem = np.array([(7, 0.112, 0.108, 0.806), (40, 0.146, 0.116, 0.786), (72, 0.168, 0.118, 0.770), (100, 0.172, 0.116, 0.764), (140, 0.150, 0.118, 0.722), (180, 0.140, 0.122, 0.694)])
near = 180 - np.abs(A_ - 180)
TOP = np.interp(near, [7, 60, 180], [0.822, 0.846, 0.846])
for v in np.linspace(0, 1, 6):
    rx, rz, y = (np.interp(near, hem[:, 0], hem[:, i]) for i in (1, 2, 3))
    wave = 0.0045 * v * np.sin(np.radians(A_) * 9) * np.clip(np.abs(np.sin(np.radians(A_))), 0.25, 1)
    r = lambda o, e: o + (e - o) * v ** 0.55 + wave
    G.append(np.stack([r(0.080, rx) * np.sin(np.radians(A_)), TOP + (y - TOP) * v ** 1.5, r(0.074, rz) * np.cos(np.radians(A_)) - 0.020], -1))
F.cloth("mantle_top", "capelet", "Ivory", np.array(G), 0.005, 70, (0, 0.72, -0.02), ("Gold", "b", 0.0135, 0.0054))

# The cowl: two soft rolls, the lower one hangs down behind as a hood.
th = np.linspace(0, 2 * np.pi, 31)[:-1]
f, b = np.clip(np.cos(th), 0, 1) ** 1.6, np.clip(-np.cos(th), 0, 1) ** 2.0
mix = lambda q: q[0] * f + q[1] * (1 - f - b) + q[2] * b
G = []
# (half width, depth in front, depth behind, height in front, at the sides, behind); behind it falls in three soft folds to a point.
# (half width, depth in front, depth behind, height in front, at the sides, behind, light); behind it falls in three soft folds to a point.
LIGHT = []
for rx, zf, zb, *y, light in ((.028, .034, .026, .806, .806, .806, .55), (.052, .058, .050, .812, .812, .812, .55), (.039, .040, .050, .860, .866, .874, .62), (.052, .061, .062, .873, .893, .896, .86), (.071, .082, .073, .882, .899, .900, 1.12), (.085, .095, .087, .862, .888, .886, 1.04),
                              (.085, .095, .082, .847, .870, .862, .62), (.105, .105, .100, .841, .870, .852, 1.04), (.121, .110, .113, .828, .855, .832, 1.12), (.121, .109, .103, .820, .846, .812, .64), (.127, .110, .122, .812, .838, .792, 1.10), (.121, .107, .114, .807, .831, .772, .68),
                              (.116, .105, .124, .803, .826, .750, 1.0), (.098, .092, .108, .808, .830, .758, .55)):
    LIGHT.append(np.full((len(th), 3), light))
    G.append(np.stack([rx * np.sin(th), mix(y) - .014 * np.clip((mix(y)-.830)/.070,0,1) + 0.0025 * np.sin(4 * th + rx * 60) * (1 - f), np.where(np.cos(th) > 0, zf, zb) * np.cos(th) - 0.022], -1))
# One winding for the whole cloth: the rows inside the neck look at the neck, those outside away from it.
P, last = grid_tris(np.array(G), wrap_u=True), grid_tris(np.array(G[-4:-2]), wrap_u=True)
turned = (np.cross(last[:, 1] - last[:, 0], last[:, 2] - last[:, 0]) * (last.mean(1) - v3(0, 0.83, -0.022))).sum() < 0
if turned:
    P = P[:, ::-1]
F.add("cowl", "capelet", "Cowl", P, corner_normals(P, 80), None, grid_tris(np.array(LIGHT), wrap_u=True)[:, ::-1 if turned else 1])
q = np.linspace(D(75), D(285), 15)
F.add("cowl_edge", "capelet", "Gold", *sweep(np.stack([0.0605 * np.sin(q), 0.8790 + 0.003 * np.clip(-np.cos(q), 0, 1), 0.0630 * np.cos(q) - 0.022], -1), half_round(0.0070, 0.0040, 4), v3(0, 1, 0)))
c, n = v3(0, 0.804, 0.0890), unit(v3(0, 0.30, 1))
F.disc("clasp", "capelet", "Gold", c, n, 0.0265, 0.0095, ring="Gold")
F.add("clasp_gem", "capelet", "Gem", *dome(c + n * 0.0085, n, 0.0180, 0.0105, 14, 3))
# Continuous folds fade into a turned-under hem.
u,v = np.meshgrid(np.linspace(-1,1,31), np.linspace(0,1,9))
a = np.radians(60+24*v)*u
fold = np.cos(5*np.pi*u)*v**1.4
edge = np.abs(u)**8
G = np.stack([(0.098+.078*v+.070*v*v)*np.sin(a)/np.sin(np.radians(60+24*v)) - .024*u*edge*v**4,
              .800-.574*v-.007*v*np.cos(2*np.pi*u)-.009*edge*v**4,
              -.062-.028*v-(.050+.080*v+.004*fold)*np.cos(a)+.012*edge*v],-1)
F.cloth_on_chain("cape","Ivory",G,smoothstep(0,.35,v),.005,("Gold","lbr",.0165,.0052),tone=.93+.07*fold)
line_cape(F, G, "Belt")
for name in sorted({p["name"] for p in F.M.parts if p["region"].startswith("cape") and p["region"] != "capelet"}):  # what lies under the mantle would only come through it
    leave_away(F, name, lambda c: c[:, 1] > 0.748)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Ivory", r=(0.033, 0.036, 0.039, 0.035), wrinkles=0.0034, tris=420, to=0.86)
    F.vambrace(s, r=(0.0480, 0.0465, 0.0450, 0.0445), start=0.24, end=0.82, crest=0.002, notch=0.002, trims=(("Gold", 0.0150, 0.0062), ("Gold", 0.0150, 0.0062)), mat="Ivory", count=18, rows=4)
leave_away(F, "sleeve", lambda c: c[:, 1] > 0.752)
open_hand(F, -1, "Glove", 0.95, tris=900)
F.fist(1, "Glove", 0.92, tris=800, tint=(0.70, 0.72, 0.74))

# ---------------------------------------------------------------- legs
F.trousers("Ivory", hip_r=(0.088, 0.056, 0.072), r=(0.050, 0.047, 0.046, 0.032), folds=0.0042, to=0.32, tris=700)
for s in (1, -1):
    t = TAG[s]
    F.greave(s, top=0.012, bottom=0.020, r=(0.0510, 0.0500, 0.0480, 0.0440, 0.0430), dip=0.048, wide=70, trims=(("Gold", 0.0130, 0.0060), None), keel=0.002, mat="Ivory", count=22, rows=6)
    an, kn = F.j("foot_" + t), F.j("shin_" + t)
    ph = np.linspace(-np.pi, np.pi, 21)[:-1]
    out = np.stack([np.sin(ph), 0 * ph, np.cos(ph)], -1)
    for y, r, w, h in ((0.262 - 0.032 * np.clip(1 - np.abs(ph) / 1.0, 0, 1), 0.0500, 0.0085, 0.0050), (0.132 + 0.008 * np.cos(ph), 0.0490, 0.0230, 0.0105)):
        c = an + (kn - an) * ((y - an[1]) / (kn[1] - an[1]))[:, None]
        F.add("shin_band", "shin", "Gold", *sweep(np.stack([c[:, 0], y, c[:, 2]], -1) + out * [r, 0, r * 1.02], bar(w, h, 0.32, 0.8), out, closed=True, crease=45), side=t)
    F.boot(s, (0.98, 1.02, 0.94), toe="Boot", tris=420, sole="Belt")

# ---------------------------------------------------------------- the light over the right hand, the gale tome in the left
W = F.bones["weapon"][1]
for q, r, d in ((W[:, 0], .050, .0150), (W[:, 2], .044, .0130)):
    star8(F, F.wp((0, 0.095, 0.030)), q, W[:, 1], r, 0.72, d, 0.30, "Light", "weapon", "light", both=True)
B = F.bones["shield"][1]
c, x, y, n = F.sp((-0.062, 0.012, 0.004)), B[:, 0], B[:, 1], B[:, 2]
# Tip the top cover away from the vambrace about the grip.
y, n = unit(y+.29*n), unit(n-.29*y)
# Carry the cover clear of the cuff. Extend the gripping fingers with
# the outer edge while keeping the palm anchored at the wrist.
c += .015*n
glove = next(part for part in F.M.parts if part['name']=='fist')
P = glove['P']
reach = smoothstep(.006,.040,(P-c) @ n + .033)
P += reach[...,None]*(.016*n-.006*x)
glove['N'] = corner_normals(P,70)
w, h, d = 0.158, 0.204, 0.036
tome(F, "tome", "shield", (c, x, y, n), (w, h, d), "Glove", "Paper", "Gold", gem=None)
L = np.array([(-0.06, 1.05), (1.0, 1.05), (1.0, 0.62), (0.80, 0.60), (0.62, 0.40), (0.42, 0.36), (0.40, -0.02), (-0.06, -0.02)]) * 0.046
at_ = lambda u, v, e=0.0: c + x * np.asarray(u, float)[..., None] + y * np.asarray(v, float)[..., None] + n * (d / 2 + e)
for sx in (1, -1):
    for sy in (1, -1):
        for f in (1, -1):
            F.add("tome_corner", "shield", "Gold", *solid(np.stack([-L[:, 0], L[:, 1] - 0.046], -1), 0.0060, (c + x * sx * w / 2 + y * sy * h / 2 + n * f * (d / 2 - 0.0005), x * sx, y * sy, n * f), bevel=0.15))
u, v, k = 0.062, 0.084, 0.013  # frame with hollowed corners
ring = [(sx * (u - a), sy * (v - b_)) for sx, sy, turn in ((-1, 1, 0), (1, 1, 1), (1, -1, 0), (-1, -1, 1)) for a, b_ in (((0, k), (k * .7, k * .7), (k, 0)) if not turn else ((k, 0), (k * .7, k * .7), (0, k)))]
ring = np.array(ring)
F.add("tome_frame", "shield", "Gold", *sweep(at_(ring[:, 0], ring[:, 1], 0.0004), bar(0.0062, 0.0038, 0.3), n, closed=True, crease=40))
for s in (1, -1):
    for y0, y1 in ((0.030, -0.030), (-0.024, -0.082)):
        t = np.linspace(0, 1, 8)
        q = spline(np.array([(0.061 * s, y0), (0.036 * s, y0 - 0.004), (0.014 * s, (y0 + y1) / 2), (0.002 * s, y1)], float), t)
        F.add("tome_arc", "shield", "Gold", *sweep(at_(q[:, 0], q[:, 1], 0.0004), bar(0.0062, 0.0040, 0.3), n, scale=np.linspace(1, 0.55, 8), crease=40))
q = np.array([(0, 0.010), (0, -0.040), (0, -0.080)])
F.add("tome_stem", "shield", "Gold", *sweep(at_(q[:, 0], q[:, 1], 0.0006), bar(0.0120, 0.0060, 0.4), n, scale=np.array([1.2, 0.8, 0.12]), crease=40))
F.gem("tome_gem", "shield", "Gem", at_(0.0, 0.018, 0.0030), n, y, 0.0135, 0.0290, 0.0090, "Gold", 0.0060)
F.save()
