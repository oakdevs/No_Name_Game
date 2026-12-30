"""The Veil Queen: crescent crown over dark violet rolls of hair, gauze from both temples, high collar, robe in curved layers, an open star book."""
from parts import *
from parts_finery import star
from parts_magic import open_hand
from parts_robe import bell_sleeve, gown_chains, leave_away, mantle
from parts_tome import above_hand, open_tome
from parts_veil import star_pages
from parts_body_veil_queen import leg, drape_head, gown, relaxed_hand

SKELETON = {
    "hip": (0.051, 0.580, -0.006), "knee": (0.066, 0.335, 0.008), "ankle": (0.083, 0.105, -0.012),
    "shoulder": (0.090, 0.798, -0.003), "elbow": (0.141, 0.660, -0.010), "hand": (0.210, 0.536, 0.024),
    "neck": (0, 0.918, -0.009), "waist": 0.676,
    "skirt": {"follow": 1.0, "swing": 1.0},
    # The book floats over the open right hand: the palm looks along +Y, the fingers point along +Z.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.150, "base": 0.060},
    "chains": {**gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.640, 0.120, (0.065, 0.060), (0.161, 0.125), z=-0.010, joints=4, bulge=0.012),
               "hair0": ("head", 5, [(0.070, 0.965, -0.120), (0.105, 0.830, -0.185), (0.060, 0.640, -0.200)]),
               "hair1": ("head", 5, [(0.000, 0.965, -0.150), (0.000, 0.820, -0.200), (0.000, 0.590, -0.200)]),
               "hair2": ("head", 5, [(-0.080, 0.965, -0.110), (-0.125, 0.830, -0.170), (-0.070, 0.640, -0.190)]),
               "hair3": ("head", 5, [(-0.105, 0.990, -0.030), (-0.180, 0.900, -0.040), (-0.185, 0.760, -0.050)]),
               "hairveil0": ("head", 5, [(0.094, 0.985, 0.016), (0.154, 0.830, -0.040), (0.214, 0.660, -0.096)]),
               "hairveil1": ("head", 5, [(-0.094, 0.985, 0.016), (-0.154, 0.830, -0.040), (-0.214, 0.660, -0.096)])},
}
F = Fighter("veil_queen", SKELETON, {
    "Skin": painted("veil_queen_face.png", 0.60, 0.17, faces=4), "Hair": painted("veil_queen_hair.png", 0.60, 0.08), "Veil": painted("veil_queen_veil.png", 0.60, 0.10),
    "Robe": matte("#4b2355", 0.80, glow=0.03), "Panel": matte("#371840", 0.80), "Violet": matte("#6a2c71", 0.76, glow=0.03), "Glove": matte("#43214b", 0.62),
    "Gold": metal("#edbd94", 0.38, 0.30, glow=0.08), "Amethyst": metal("#c038cf", 0.14, 0.2, glow=0.35), "Paper": matte("#eed9e2", 0.80), "Ink": matte("#8a4fc4", 0.60, glow=0.10),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
from head_veil_queen import build_head
# The veil guides use absolute coordinates. Place the entire original
# assembly in one similarity transform so the pins still meet the silk.
H = F.head(scale=.86)
H.origin = v3(0, .9115, -.028)
build_head(F, H)
for piece in F.M.parts:
    piece["P"] = (piece["P"] - H.origin) * .826 + F.j("head")

drape_head(F)

# ---------------------------------------------------------------- body
# The front rolls out under the clasp and returns to the narrow sash.
F.trunk([(.600,.088,.074,.086), (.662,.061,.056,.056),
         (.701,.044,.050,.043), (.721,.052,.062,.049),
         (.750,.073,.087,.059), (.770,.076,.093,.063),
         (.791,.077,.086,.066), (.819,.074,.061,.062),
         (.852,.042,.043,.045)], power=2.12)
F.cuirass(0.681, 0.850, "Robe", rows=9, count=28)
p, n = F.T.on(np.linspace(0.797, 0.708, 7), np.zeros(7), 0.0006)
F.add("piping", "torso", "Gold", *sweep(p, bar(0.0095, 0.0050, 0.3), n))
for y in (0.771, 0.749, 0.729):  # three pairs of bars that point down to the piping
    for s in (1, -1):
        a = np.array([1.5, 9.0, 16.0]) * s
        p, n = F.T.on(np.array([y - .010, y - .002, y + .006]), np.radians(a), 0.0010)
        F.add("bar", "torso", "Gold", *sweep(p, bar(0.0078, 0.0044, 0.3), n))
for s in (1, -1):
    p, n = F.T.on(np.array([0.778]), np.radians([34.0 * s]), 0.0008)
    F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0056, 0.0044, 8, 2))
F.trunk_band("sash", 0.702, 0, 360, "Violet", 0.022, 0.005, 0.002, 28, closed=True)
# Inner collar with a stone, the mantle, the high collar that stands open to the front, the clasp.
a = np.radians(np.linspace(-180, 180, 29))
dip = np.clip(1 - np.abs(np.degrees(a)) / 46, 0, 1)
COL = np.array([np.stack([x * np.sin(a), y - t * dip, np.where(np.cos(a) > 0, f, b) * np.cos(a) + z], -1) for x, f, b, y, t, z in ((.041,.047,.044,.906,.012,-.009), (.039,.045,.042,.883,.007,-.009), (.044,.054,.050,.852,0,-.008), (.062,.079,.062,.814,0,-.008))])
F.cloth("collar", "chest", "Robe", COL, 0.005, 70, (0, .86, -.02), ("Gold", "t", 0.0085, 0.0046))
F.gem("collar_gem", "chest", "Amethyst", (0, 0.861, 0.047), (0, .50, 1), UP, .0125, .0215, .0090, "Gold", .0026)
ROWS = [(.050,.060,.058,.865,-.018,0,0,-.008),
        (.096,.081,.076,.849,-.020,.005,.004,-.008),
        (.125,.096,.088,.827,.006,.018,.010,-.008),
        (.148,.102,.096,.823,.000,.067,.018,-.008),
        (.166,.108,.110,.802,.015,.095,.018,-.008)]
mantle(F, ROWS, "Robe", ("Gold", .013, .004), depth=.005, folds=5, nu=33, calm=.9, fine=9)
# Bias-cut hem sloping from the clasp toward the back.
for piece in F.M.parts:
    if piece["name"].startswith("mantle"):
        x,y,z = piece["P"].transpose(2,0,1)
        y += .019*np.clip(z/.055,0,1)*np.clip((.85-y)/.04,0,1)*np.clip(abs(x)/.08,0,1)
        y += .015*np.clip((abs(x)-.085)/.045,0,1)
        y -= .009*np.clip((abs(x)-.075)/.055,0,1)*np.clip((.848-y)/.042,0,1)
        piece["N"] = corner_normals(piece["P"],75)
G = []
for v in np.linspace(0, 1, 5):  # stands up beside the neck; its front edges run down to the clasp
    a = np.radians(np.linspace(1, -1, 25) * (180 - (32 - 13 * v)) + 180)
    fr = np.clip(np.cos(a), 0, 1) ** 1.5
    rx, rz = .089 - .029 * v ** .8, np.where(np.cos(a) > 0, .102, .061 + .0040 * v)
    G.append(np.stack([rx * np.sin(a), .923 - .0280 * fr - (.084 + .0150 * fr) * v, rz * np.cos(a) - .009], -1))
F.cloth("high_collar", "chest", "Panel", np.array(G), 0.003, 70, (0, .87, -.024), ("Gold", "ltr", 0.009, 0.006))
c, n = v3(0, .828, .095), unit(v3(0, .22, 1))
F.add("clasp_bed", "capelet", "Panel", *dome(c - n * .004, n, .0250, .0080, 18, 2))
x = np.cross(UP, n)
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)[:, None]
F.add("clasp_ring", "capelet", "Gold", *sweep(c + (x * np.cos(a) + np.cross(n, x) * np.sin(a)) * .0235 + n * .001, round_profile(6) * [.0046, .0056], n, closed=True, crease=70))
star(F, c + n * .0035, n, UP, .0165, .0195, .0060, region="capelet", pinch=.26, name="clasp_star")

# ---------------------------------------------------------------- robe in layers
gown(F)

# ---------------------------------------------------------------- arms, hands, book
for s in (1, -1):
    bell_sleeve(F, s, r=(0.030, 0.024, 0.025, 0.020), to=0.87, sag=0.001, cuff=("Gold", 0.017, 0.004), inner="Panel", tris=520)

# Seat the sleeve cap under the mantle, including the raised shoulder.
for piece in F.M.parts:
    if piece["name"] == "sleeve":
        y = piece["P"][...,1]
        y -= .38*np.maximum(y-.780,0)
        piece["N"] = corner_normals(piece["P"],65)

# The standard bell lining flares to 30 mm inside the forearm.
# The wrist fills the cuff here, so keep only its narrow inner lip.
leave_away(F, "sleeve_lining", lambda c: c[:, 1] > .590)
open_hand(F, -1, "Glove", .72, tris=760, uv=.004, tint=(.62, .58, .66))
relaxed_hand(F)
PAGE = (.096, .150)
book = above_hand(F, .090, .040)
open_tome(F, book, page=PAGE, rise=20, stack=.026, cover="Glove", paper="Paper", metal_="Gold", corner=.030, leaves=1)
star_pages(F, book, PAGE, 20, .026)
F.gem("tome_gem", "weapon", "Amethyst", book[0] - book[3] * (PAGE[1] / 2 + .0095) + book[2] * .004, -book[3], book[2], .0115, .0185, .0080, "Gold", .0050)

# ---------------------------------------------------------------- legs
for s in (1, -1):
    leg(F, s)
leave_away(F, "breeches", lambda c: c[:, 1] > .400)
F.save()
