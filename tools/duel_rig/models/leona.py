"""Leona, the sword lord: wild dark hair with a golden laurel, studded green cuirass, silver shoulder guard, lion cloak, greatsword."""
from parts import *
from parts_cloak import cape_picture, drape, field_texture, short_sleeve
from parts_finery import buckle, small_leaf
from parts_greatsword import greatsword
from parts_robe import collar, leave_away

SKELETON = {
    "hip": (0.068, 0.555, 0.000), "knee": (0.092, 0.340, 0.006), "ankle": (0.124, 0.105, -0.012),
    "shoulder": (0.114, 0.800, -0.012), "elbow": (0.176, 0.672, -0.022), "hand": (0.246, 0.524, 0.020),
    "neck": (0, 0.911, -0.030), "waist": 0.640,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.560, "base": 0.120},
    "cape": [(0.095, 0.790, -0.085), (0.140, 0.570, -0.130), (0.235, 0.215, -0.165)],
    "chains": {"hairbraid0": ("head", 4, [(0.070, 0.945, 0.005), (0.072, 0.880, 0.040), (0.072, 0.790, 0.090)])},
}
F = Fighter("leona", SKELETON, {
    "Skin": painted("leona_face.png", 0.60, 0.17, faces=4), "Hair": painted("leona_hair.png", 0.55, 0.08),
    "Green": matte("#28301f", 0.72), "Cloak": matte("#f29a0c", 0.80, glow=0.05), "Lion": painted("leona_lion.png", 0.75, 0.10),
    "Steel": metal("#c5c0c9", 0.30), "Gold": GOLD, "Shirt": matte("#ecdcc2", 0.84), "Breeches": matte("#51363a", 0.84),
    "Leather": matte("#5c3a30", 0.60), "Glove": matte("#5a3a36", 0.64), "Boot": matte("#694339", 0.58), "Sole": matte("#5b3a31", 0.72),
})

# ---------------------------------------------------------------- head
from head_leona import build_head

build_head(F, F.head(scale=0.80))

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.110, 0.092, 0.092), (0.560, 0.098, 0.082, 0.082), (0.640, 0.075, 0.066, 0.064), (0.710, 0.084, 0.080, 0.072), (0.765, 0.093, 0.084, 0.080), (0.820, 0.084, 0.060, 0.070), (0.860, 0.050, 0.044, 0.046)])
F.cuirass(0.585, 0.858, "Green", rows=9, count=28)
HALF = ([0.585, 0.640, 0.700, 0.760, 0.800], [50, 47, 46, 45, 48])
y = np.linspace(0.800, 0.585, 10)
Q = np.array([F.T.on(np.full(11, b), np.radians(np.linspace(-w, w, 11)), 0.0050)[0] for b, w in zip(y, np.interp(y, *HALF))])
F.plate("front", "torso", Q, "Green", (0, 0.70, 0), 0.005, trim=("Gold", "lr", 0.0085, 0.0044))
for b in np.linspace(0.780, 0.610, 6):
    for a in (-22, 1, 24):
        p, n = F.T.on(np.array([b]), np.radians([float(a)]), 0.0050)
        F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0070, 0.0056, 7, 2))
for i, b in enumerate((0.644, 0.588)):  # two belts that end at the front
    for s in (1, -1):
        q = np.linspace(48, 182, 11) * s
        p, n = F.T.on(np.full(11, b + 0.004 * i), np.radians(q), 0.0040 + 0.004 * i)
        F.add("side_belt", "torso", "Leather", *sweep(p, bar(0.0290, 0.0068, 0.3), n, crease=42))
    p, n = F.T.on(np.array([b]), np.radians([-66.0]), 0.0105 + 0.004 * i)
    buckle(F, p[0], n[0], np.cross(n[0], v3(0, 1, 0)), (0.0205, 0.0180), wire=0.0072)
    p, n = F.T.on(np.array([b]), np.radians([68.0]), 0.0105 + 0.004 * i)
    F.add("belt_stud", "torso", "Gold", *dome(p[0], n[0], 0.0036, 0.0030, 6, 2))
# Skirt of the tunic: the front panel hangs lower than the sides.
for s in (1, -1):
    F.skirt("skirt", 0.600, 0.506, (0.096, 0.082), (0.136, 0.112), "Green", folds=4, fold=0.003, region="robe", nu=10, nv=4, a0=50 if s > 0 else -181, a1=181 if s > 0 else -50, trim=("Gold", "b", 0.0100, 0.0044))
G = F.skirt("skirt_front", 0.592, 0.468, (0.0935, 0.0835), (0.1200, 0.1220), "Green", folds=0, fold=0.0, region="robe", nu=13, nv=6, a0=-48, a1=48, trim=("Gold", "blr", 0.0100, 0.0044))
n = surface_normals(G, (0, 0.5, 0))
for v in (0.12, 0.42, 0.72):
    for u in (0.27, 0.5, 0.73):
        F.add("stud", "robe", "Gold", *dome(at(G, u, v), at(n, u, v), 0.0070, 0.0056, 7, 2))
collar(F, [(0.055, 0.055, 0.052, 0.875, -0.024), (0.053, 0.054, 0.051, 0.862, -0.022), (0.056, 0.058, 0.053, 0.846, -0.020), (0.064, 0.066, 0.060, 0.826, -0.018)], "Green", slit=2.5, count=25, trim=("Gold", 0.0075, 0.0042))
for s in (1, -1):
    F.add("collar_stud", "chest", "Gold", *dome(v3(0.0165 * s, 0.857, 0.0315), v3(0.25 * s, 0, 1), 0.0050, 0.0042, 8, 2))

# ---------------------------------------------------------------- cloak
G = drape(F, [(-96, (.058, .864), (.112, .836), .006), (-75, (.060, .864), (.112, .838), .010), (-40, (.070, .858), (.104, .824), .010), (0, (.082, .838), (.114, .792), .008), (24, (.100, .815), (.122, .772), .005), (45, (.086, .846), (.138, .738), .016),
              (70, (.080, .860), (.188, .728), .024), (92, (.076, .864), (.206, .718), .026), (125, (.076, .862), (.182, .700), .022), (155, (.076, .856), (.136, .700), .014), (180, (.078, .848), (.130, .694), .016), (215, (.076, .852), (.122, .722), .014), (252, (.074, .864), (.124, .800), .014)],
          folds=3, depth=0.019, nu=42, per=4, hem=0.0060, sway=0.22)
c, nn = v3(0.052, 0.793, 0.0985), unit(v3(0.40, 0.18, 1))
F.disc("clasp", "capelet", "Gold", c, nn, 0.0255, 0.0080, ring="Gold")
for turn, ln in ((0, .030), (42, .026), (-42, .026)):
    small_leaf(F, c + nn * 0.0100 - v3(0, 0.012, 0), rot(nn, turn) @ v3(0, 1, 0), nn, ln, 0.0062)
G = F.cape("Cloak", width=(0.100, 0.165, 0.242), wrap=(60, 74, 84), depth=(0.050, 0.080, 0.132), z=(-0.058, -0.070, -0.084), hem=0.215, top=0.792, folds=5, fold=0.026, wave=0.010, nu=25, shade=0.40)
field_texture(F.picture("drawn/lion_leona.png"), F.picture("leona_lion.png"), "#5a2c1c", [(24, 0), (18, 80), (17, 120), (22, 190), (52, 245), (82, 280), (178, 280), (198, 240), (206, 200), (206, 125), (204, 108), (198, 88), (182, 62), (178, 0)], light=1.02)
cape_picture(F, G, "Lion", [(0.738, 0.080), (0.660, 0.100), (0.550, 0.108), (0.480, 0.103), (0.420, 0.080), (0.360, 0.045), (0.297, 0.0)], (-0.129, 0.119, 0.401, 0.703), off=(0.0030, 0.0062), nu=13)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Skin", r=(0.036, 0.034, 0.034, 0.028), wrinkles=0, tris=220, to=0.72, uv=0.004)
    short_sleeve(F, s, r=(0.040, 0.0480), to=0.80, roll=0.0105)
    F.vambrace(s, r=(0.0445, 0.0415, 0.0360, 0.0340), start=0.34, end=0.88, crest=0.0, notch=0.0, trims=(("Glove", 0.0170, 0.0080), None), mat="Glove", count=20, rows=5)
    F.fist(s, "Glove", 1.0, tint=(0.70, 0.62, 0.60), tris=740, second=True)
# Three silver plates over the right shoulder, the upper one with a branch in relief.
low = F.shoulder_plate("lame", -1, [(0.056, -0.034), (0.066, -0.062), (0.074, -0.092)], (-108, 108), region="lame", nv=4, trim=("Gold", "lbr", 0.0115, 0.0052))
mid = F.shoulder_plate("lame", -1, [(0.058, 0.004), (0.071, -0.026), (0.080, -0.058)], (-114, 114), region="lame", nv=4, trim=("Gold", "lbr", 0.0120, 0.0054))
top = F.shoulder_plate("pauldron", -1, [(0.001, 0.054), (0.042, 0.047), (0.070, 0.022), (0.084, -0.020)], (-128, 128), closed=True, trim=("Gold", "b", 0.0150, 0.0064), rivets=[(0.10, 0.70, 0.0058), (0.90, 0.70, 0.0058)])
for g, reg, v, us in ((top, "pauldron", 0.66, np.linspace(0.30, 0.70, 5)), (mid, "lame", 0.46, np.linspace(0.38, 0.62, 3)), (low, "lame", 0.46, np.linspace(0.40, 0.60, 3))):
    g = np.asarray(g[0] if isinstance(g, tuple) else g)
    n = surface_normals(g, F.j("uarm_r"))
    p = np.array([at(g, u, v) for u in us])
    m = np.array([at(n, u, v) for u in us])
    F.add("relief", reg, "Gold", *sweep(p + m * 0.0006, half_round(0.0040, 0.0030, 4), m), side="r")
    d = unit(np.gradient(p, axis=0))
    k = 1.0 if reg == "pauldron" else 0.74
    for i in range(len(us)):
        for q in (1, -1):
            small_leaf(F, p[i] + m[i] * 0.0014, rot(m[i], 46 * q) @ d[i], m[i], 0.0280 * k, 0.0066 * k, region=reg, name="relief", side="r")
    small_leaf(F, p[-1] + m[-1] * 0.0014, d[-1], m[-1], 0.0280 * k, 0.0066 * k, region=reg, name="relief", side="r")
leave_away(F, "sleeve", lambda c: c[:, 1] > 0.745)  # inside the shirt
leave_away(F, "short_sleeve", lambda c: (c[:, 1] > 0.735) & (c[:, 0] > 0))  # below the cloak

# ---------------------------------------------------------------- legs
F.trousers("Breeches", hip_r=(0.092, 0.058, 0.078), r=(0.058, 0.067, 0.066, 0.060), folds=0.0065, tris=860, puff=0.0, to=0.56)
for s in (1, -1):
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    G = np.array([np.stack([c[0] + np.sin(ph) * r, 0 * ph + b + 0.009 * np.sin(2 * ph + s) * (b > .23) + 0.004 * np.sin(5 * ph), c[2] + np.cos(ph) * r], -1) for b, r in ((0.330, 0.058), (0.304, 0.0690), (0.280, 0.0745), (0.254, 0.0755), (0.222, 0.064)) for c in [an + (kn - an) * (b - an[1]) / (kn[1] - an[1])]])
    F.tube("puff", "shin", "Breeches", G, 75, side=t)
    F.boot(s, (1.30, 1.12, 1.02), toe=None, shaft=0.0, tris=530)
    F.boot_cuff(s, 0.230, 0.166, 0.0765, 0.0790, thick=0.010, name="boot_cuff")
    F.boot_cuff(s, 0.172, 0.112, 0.0610, 0.0620, name="boot_shaft")
    F.boot_cuff(s, 0.114, 0.094, 0.0640, 0.0710, name="boot_fold")
    F.boot_cuff(s, 0.158, 0.130, 0.0650, 0.0655, mat="Leather", name="boot_strap")
    m = an + (kn - an) * (0.142 - an[1]) / (kn[1] - an[1])
    n = unit(v3(0.12 * s, 0, 1))
    buckle(F, m + n * 0.0770, n, v3(0, 1, 0), (0.0265, 0.0235), region="shin", side=t, wire=0.0095)

greatsword(F)
F.save()
