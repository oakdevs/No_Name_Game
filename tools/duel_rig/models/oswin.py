"""Oswin, the war monk: broad and bald, brown robe with a lowered hood, mail at the neck, rope belt, long mace with prayer beads."""
from face import paint_face, wrinkles
from parts import *
from parts_head import human_ear
from parts_props import *
from parts_robe import gown_chains

SKELETON = {
    "hip": (0.100, 0.445, 0.000), "knee": (0.120, 0.265, 0.008), "ankle": (0.136, 0.105, -0.020),
    "shoulder": (0.162, 0.700, -0.012), "neck": (0, 0.850, -0.012), "waist": 0.470,
    "elbow": (0.240, 0.565, -0.022), "hand": (0.290, 0.428, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.500, 0.075), "base": (0.390, 0.075)},
    "chains": {"cord0": ("chest", 4, [(0, 0.636, 0.222), (0, 0.49, 0.236), (0, 0.330, 0.246)]),
               **gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.470, 0.136, (0.186, 0.194), (0.266, 0.240), z=-0.004)},
}
F = Fighter("oswin", SKELETON, {
    "Skin": painted("oswin_face.png", 0.60, faces=4), "Robe": matte("#63351f", 0.86), "Rope": matte("#ecc88e", 0.78),
    "Mail": metal("#a9a9b4", 0.34), "Steel": metal("#9c9ba8", 0.30), "Dark": metal("#4c4a54", 0.42), "Wood": matte("#9a5526", 0.56),
    "Bead": matte("#a4500f", 0.26), "Boot": matte("#5a342a", 0.60), "Sole": matte("#4a2a22", 0.74),
})
SKIN = "#f0986a"

# ---------------------------------------------------------------- head
H = F.head(shape={"width": 1.0, "crown": 0.088, "jaw": 0.090, "jaw_y": 0.822, "chin": 0.046, "long": 0.038, "chin_out": 0.012, "round": 0.9, "brow": 1.5, "ear": 0, "lips": 0.2,
                  "nose": {"bridge": 0.0085, "tip": 0.0150, "y": 0.8610, "z": 0.1120, "wing": 0.0095, "wing_x": 0.0165}, "neck": (0.086, 0.080)}, scale=0.95)
H.paint("oswin_face.png", skin=SKIN,
        eyes=dict(shape="stern", y=0.8790, width=0.041, height=0.0165, iris=("#3a1808", "#8a4a1c", "#d08a48"), lid=0.0042, crow=1.0),
        brows=dict(points=[(0.0100, 0.8990), (0.028, 0.9040), (0.050, 0.9135), (0.071, 0.9050)], width=[0.0130, 0.0170, 0.0145, 0.0030], color="#3a2820", frown=0.8),
        mouth=dict(kind="line", y=0.8255, width=0.088, corner=0.0055), blush=0.30, nose=dict(y=0.8480, width=0.034),
        faces={"effort": {"mouth": dict(y=0.8190, width=0.088, height=0.030, folds=False)}, "hurt": {"mouth": dict(y=0.8130, width=0.100, height=0.050, folds=False)}, "closed": {"mouth": dict(corner=0.0060)}},
        extras=[wrinkles([(0.0, 0.9330), (0.018, 0.9365), (0.036, 0.9340), (0.050, 0.9290)], [(0.0, 0.9490), (0.018, 0.9525), (0.034, 0.9505), (0.046, 0.9460)], [(0.024, 0.852), (0.044, 0.842), (0.055, 0.828)])])
own = H.field
H.field = lambda q: join(own(q), human_ear(mirror(q) - v3(0.0150, -0.010, 0), 1.32, 1.0)[0], 0.007)
H.build(5000)

# ---------------------------------------------------------------- body
F.trunk([(0.360, 0.170, 0.185, 0.170), (0.450, 0.180, 0.188, 0.182), (0.540, 0.198, 0.220, 0.196), (0.630, 0.182, 0.196, 0.186), (0.700, 0.160, 0.152, 0.160), (0.760, 0.122, 0.116, 0.118), (0.810, 0.088, 0.088, 0.088)])
F.cuirass(0.430, 0.800, "Robe", rows=9, count=32)
# Mail in the opening of the robe, on a dark ground.
a = np.radians(np.linspace(-72, 72, 15))
F.add("mail_ground", "chest", "Dark", *sheet(np.array([F.T.on(np.full(15, y), a * k, 0.004)[0] for y, k in ((0.808, 1.0), (0.770, 1.0), (0.730, 0.75), (0.690, 0.45), (0.655, 0.25))]), 0.004, center=(0, 0.72, 0)))


def link(u, v):
    p, n = F.T.on(np.array([v]), np.array([D(u)]), 0.0065 + 0.010 * float(smoothstep(0.77, 0.80, v)))
    return p[0], n[0]


rows = np.linspace(0.790, 0.664, 11)
mail(F, "mail", "chest", "Mail", link, lambda v: np.arange(-1, 1.01, 2 / max(3, round(np.interp(v, [0.66, 0.806], [3, 12])))) * np.interp(v, [0.66, 0.74, 0.806], [10, 44, 74]), rows, r=0.0100, thick=0.0031, count=8)

F.cowl([
    v_roll(0.112, 0.168, 0.822, front=0.138, back=0.010, r=0.024, r_front=0.016, z=0.000, wide=(100, 80)),
    v_roll(0.152, 0.176, 0.800, front=0.122, back=0.068, r=0.030, r_front=0.016, r_back=0.032, z=-0.004, wide=(100, 80)),
    v_roll(0.188, 0.186, 0.764, front=0.092, back=0.118, r=0.031, r_front=0.017, r_back=0.034, z=-0.008, wide=(95, 85)),
    v_roll(0.218, 0.190, 0.722, front=0.052, back=0.138, r=0.028, r_front=0.017, r_back=0.030, z=-0.014, wide=(90, 85)),
], base=None, mat="Robe", region="capelet", tris=4200, blend=0.011)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Skin", r=(0.062, 0.058, 0.058, 0.048), wrinkles=0, tris=420, to=0.95, uv=0.004)
    wide_sleeve(F, s, r=(0.072, 0.080, 0.078), end=0.17, mat="Robe", hem=("Robe", 0.020, 0.0075), fold=0.004, lead=0.0, sag=0.010)
    F.fist(s, "Skin", 1.28, grip=0.0190, uv=0.004, tint=(0.84, 0.68, 0.60), tris=1200)

# ---------------------------------------------------------------- robe, ropes
q = np.linspace(0, 2 * np.pi, 97)
pleat = np.clip(np.sin(q * 11) * 1.7, -1, 1) * 0.5  # flat on top, steep at the sides
F.cloth("robe", "gown:robe", "Robe", np.array([np.stack([(0.186 + 0.084 * v + pleat * 0.026 * v ** 0.7) * np.sin(q), 0.470 - (0.334 + 0.010 * np.cos(q)) * v, (0.194 + 0.050 * v + pleat * 0.026 * v ** 0.7) * np.cos(q) - 0.004], -1) for v in np.linspace(0, 1, 9)]), 0.007, 40, (0, 0.3, 0))
q = np.linspace(0, 2 * np.pi, 60, endpoint=False)
rope(F, "belt", "torso", "Rope", F.T.on(0.472 - 0.022 * np.cos(q), q, 0.012)[0], 0.0190, closed=True, pitch=0.105, step=0.0095, sides=8)
knot = v3(0, 0.638, 0.222)
for s in (1, -1):
    b = np.radians(np.array([62, 34, 16, 4]) * s)
    rope(F, "cord", "chest", "Rope", F.T.on(np.array([0.700, 0.670, 0.650, 0.640]), b, np.array([0.004, 0.018, 0.020, 0.020]))[0], 0.0155, pitch=0.085, step=0.0095, sides=8)
for axis, r in (((0.75, 0.65, 0.15), 0.0205), ((-0.75, 0.65, 0.15), 0.0205), ((0.1, 0.1, 1), 0.0200)):
    rope(F, "knot", "chest", "Rope", [knot + r * (unit(np.cross(axis, (0, 0.2, 1))) * math.cos(t) + unit(np.cross(axis, np.cross(axis, (0, 0.2, 1)))) * math.sin(t)) for t in np.linspace(0, 2 * np.pi, 16, endpoint=False)], 0.0145, closed=True, pitch=0.085, step=0.010, sides=8)
for x, low, lean in ((-0.016, 0.345, -0.012), (0.017, 0.378, 0.016)):
    rope(F, "cord_end", "dyn:cord0", "Rope", [(x * 0.8, 0.622, 0.224), (x + lean * 0.3, 0.55, 0.236), (x + lean * 0.7, 0.45, 0.248), (x + lean, low, 0.256)], 0.0150, pitch=0.085, step=0.0100, sides=8, ends=0.036)

# ---------------------------------------------------------------- legs
F.trousers("Robe", hip_r=(0.108, 0.055, 0.088), r=(0.056, 0.060, 0.060, 0.052), tris=700)
for s in (1, -1):
    F.boot(s, (1.58, 1.34, 1.34), toe=None, shift=-0.006)

# ---------------------------------------------------------------- mace
F.lathe("shaft", "Wood", [(0.0150, -0.284), (0.0195, -0.279), (0.0195, -0.1), (0.0195, 0.1), (0.0195, 0.382)], 12)
for y in (0.312, 0.160, -0.098, -0.235):
    studded_band(F, y, 0.0270, 0.032, studs=8, stud=0.0062)
mace_head(F, 0.450, 0.070, 0.124, flanges=8)
beads(F, "beads", "weapon", "Bead", F.wp(np.array([(0.006, 0.318, 0.034), (0.010, 0.270, 0.056), (0.010, 0.200, 0.066), (0.008, 0.130, 0.060), (0.002, 0.092, 0.040)])), 0.0165)
beads(F, "beads", "weapon", "Bead", F.wp(np.array([(-0.014, 0.300, 0.030), (-0.016, 0.240, 0.036), (-0.016, 0.180, 0.038), (-0.010, 0.115, 0.034)])), 0.0140)
tassel(F, "tassel", "weapon", "Rope", F.wp((0.002, 0.082, 0.042)), F.bones["weapon"][1] @ v3(0, -1, 0.16), 0.082, 0.0205)
F.save()
