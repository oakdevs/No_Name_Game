"""Faye, the archer: two big hair puffs under an orange band with a turquoise plume, golden crescent collar, teal tunic and cape, ochre tabard, bow and quiver."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import ball_mesh, buckle, circlet, hoops, star, strap
from parts_hair import Mane
from parts_puffs import between, hook, line_cape, plume, puff, traced
from parts_robe import collar
from parts_woman import lady

LIMB = [(0.0, 0.0), (0.050, 0.000), (0.100, 0.014), (0.180, 0.032), (0.240, 0.029), (0.310, 0.000), (0.362, -0.040), (0.392, -0.074)]
SKELETON = {
    "hip": (0.066, 0.555, 0.000), "knee": (0.090, 0.340, 0.008), "ankle": (0.124, 0.102, -0.012),
    "shoulder": (0.114, 0.800, -0.012), "elbow": (0.180, 0.678, -0.022), "hand": (0.244, 0.522, 0.020),
    "neck": (0, 0.916, -0.030), "waist": 0.637,
    "weapon": bow_table(LIMB, -0.080),
    "cape": [(0.092, 0.800, -0.080), (0.140, 0.580, -0.132), (0.270, 0.190, -0.170)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.630, 0.096), (0, 0.50, 0.130), (0, 0.355, 0.138)])},
}
F = Fighter("faye", SKELETON, {
    "Skin": painted("faye_face.png", 0.60, 0.17, faces=4), "Hair": painted("faye_hair.png", 0.74, 0.07),
    "Teal": matte("#10626a", 0.72), "Lining": matte("#5c691a", 0.80), "Tabard": matte("#dc7f20", 0.62), "Trousers": matte("#432923", 0.78), "Leather": matte("#6e3c26", 0.56), "Boot": matte("#5e3728", 0.60),
    "Gold": GOLD, "Turquoise": matte("#1cb8b4", 0.36, glow=0.06), "Red": matte("#c4242a", 0.72), "Yellow": matte("#f0b02c", 0.72), "String": matte("#ecdcc0", 0.8),
})

# ---------------------------------------------------------------- head
from head_faye import head
head(F, F.head(scale=0.84))

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.096, 0.080, 0.078), (0.560, 0.092, 0.078, 0.076), (0.637, 0.071, 0.064, 0.062), (0.700, 0.078, 0.074, 0.068), (0.760, 0.088, 0.080, 0.074), (0.815, 0.080, 0.058, 0.066), (0.860, 0.050, 0.044, 0.046)])
F.cuirass(0.590, 0.858, "Teal", rows=8, count=24)
for y in (0.7510, 0.7220):  # golden chevrons
    a = np.array([-32, -16, 0, 16, 32.0])
    p, n = F.T.on(y + 0.026 * np.abs(a) / 32, np.radians(a), 0.0014)
    F.add("chevron", "torso", "Gold", *sweep(p, half_round(0.0078, 0.0044, 5), n, crease=50))
p, n = F.T.on(np.linspace(0.775, 0.660, 6), np.zeros(6), 0.0004)
F.add("seam", "torso", "Teal", *sweep(p, half_round(0.0040, 0.0018, 4), n))
F.trunk_band("belt_upper", 0.6830, -180, 180, "Leather", 0.0200, 0.0070, 0.0050, 25, closed=True)
F.belt(0.640, w=0.040, buckle=None)
c = F.T.on(np.array([0.640]), np.array([0.0]), 0.0215)[0][0]
F.disc("belt_disc", "torso", "Gold", c + v3(0, 0, 0.003), v3(0, 0, 1), 0.0275, 0.0075, ring="Gold")
F.add("belt_boss", "torso", "Gold", *dome(c + v3(0, 0, 0.0085), v3(0, 0, 1), 0.0170, 0.0060, 14, 3))
collar(F, [(0.0530, 0.0550, 0.0500, 0.8900, -0.026), (0.0500, 0.0530, 0.0480, 0.8740, -0.024), (0.0540, 0.0590, 0.0520, 0.8560, -0.021), (0.0600, 0.0680, 0.0580, 0.8360, -0.017)], "Teal", slit=13, deep=0.012, count=25, trim=("Gold", 0.0090, 0.0046))
# The crescent: a ring that lies on the shoulders, broad and low in front, with a turquoise stone.
q = np.linspace(0, 2 * np.pi, 33)[:-1]
f = (1 + np.cos(q)) / 2
p = np.stack([0.0750 * np.sin(q), 0.8830 - 0.0840 * f ** 1.15, -0.022 + np.where(np.cos(q) > 0, 0.0900, 0.0560) * np.cos(q)], -1)
out = unit(np.stack([np.sin(q), 0.34 + 0 * q, np.cos(q)], -1))
F.add("crescent_collar", "capelet", "Gold", *sweep(p, bar(0.0260, 0.0145, 0.42, 0.8), out, closed=True, scale=np.interp(f, [0, 0.4, 0.9, 1], [0.55, 0.80, 1.10, 1.12]), crease=40), ao=0.6)
c, n = p[0] + out[0] * 0.006, unit(v3(0, 0.45, 1))
F.disc("clasp", "capelet", "Gold", c, n, 0.0250, 0.0100, ring="Gold")
F.add("clasp_gem", "capelet", "Turquoise", *dome(c + n * 0.0085, n, 0.0180, 0.0100, 14, 3))
# Strap from the right shoulder to the left hip, with a diamond-shaped buckle.
a, y = np.interp(np.arange(13), [0,3,5,7,12], [-57,-32,-4,29,100]), np.linspace(0.805, 0.570, 13)
p, n = F.T.on(y, np.radians(a), 0.0062)
p[7:] += n[7:] * np.array([0.004, 0.010, 0.0125, 0.0125, 0.0125, 0.0125])[:, None]
strap(F, p, n, 0.0250, 0.0062, "Leather", edge="Trousers")
i = 5
buckle(F, (p[i] + p[i + 1]) / 2 + n[i] * 0.005, n[i], v3(0, 1, 0) * 0 + unit(p[i + 1] - p[i - 1]), (0.0190, 0.0190), wire=0.0095, pin=False)
# Tunic skirt in two tiers with golden hems, the tabard over its opening.
F.skirt("skirt", 0.630, 0.468, (0.074, 0.067), (0.138, 0.114), "Teal", folds=5, fold=0.005, region="robe", nu=27, nv=5, a0=9, a1=351, trim=("Gold", "b", 0.0135, 0.0050), side_drop=-0.026)
F.skirt("skirt", 0.632, 0.518, (0.077, 0.070), (0.128, 0.107), "Teal", folds=5, fold=0.004, region="robe", nu=27, nv=4, a0=9, a1=351, trim=("Gold", "b", 0.0150, 0.0052), side_drop=-0.022)
F.tabard(0.642, 0.384, half=(0.0400, 0.0680), z=([0.34, 0.47, 0.52, 0.612, 0.642], [0.130, 0.124, 0.118, 0.081, 0.065]), point=0.046, mat="Tabard", trim=("Gold", 0.0130, 0.0048))
# Cape with an olive lining, the folds of a lowered hood at its top.
Q = np.array([[v3(math.sin(b) * w * (1 - 0.16 * abs(b / D(104)) ** 4), y - 0.004 - 0.034 * abs(b / D(104)) ** 4 - drop * math.cos(b / 2) ** 2, -0.020 - math.cos(b) * d) for b in np.linspace(D(-104), D(104), 15)] for y, w, d, drop in ((0.874, 0.082, 0.070, 0.000), (0.878, 0.106, 0.096, 0.010), (0.866, 0.128, 0.118, 0.030), (0.846, 0.130, 0.124, 0.054), (0.832, 0.122, 0.118, 0.066), (0.832, 0.108, 0.098, 0.060))])
F.plate("hood_down", "capelet", Q, "Teal", (0, 0.80, 0), 0.004)
G = F.cape("Teal", width=(0.092, 0.142, 0.268), wrap=(60, 70, 84), depth=(0.050, 0.082, 0.134), z=(-0.056, -0.072, -0.088), hem=0.190, top=0.800, folds=6, fold=0.034, wave=-0.006, trim=("Gold", "b", 0.0160, 0.0052), nu=27, shade=0.45)
line_cape(F, G, "Lining")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Teal", r=(0.035, 0.040, 0.043, 0.034), wrinkles=0.0038, tris=380, to=0.60)
    dip = lambda ph, a=0.014: -a * np.clip(1 - np.abs(ph - 52) / 40, 0, 1)
    F.shoulder_plate("shoulder_cap", s, [(0.001, 0.052), (0.040, 0.046), (0.072, 0.020), (0.096, -0.026)], (-128, 122), mat="Leather", closed=True, squash=0.82, nu=17, dip=dip, trim=("Gold", "b", 0.0130, 0.0058), rivets=((0.24, 0.66, 0.0075), (0.74, 0.66, 0.0075)))
    F.vambrace(s, r=(0.0510, 0.0490, 0.0470, 0.0460), start=0.05, end=0.80, crest=0.006, notch=0.004, trims=(("Gold", 0.0160, 0.0062), ("Gold", 0.0160, 0.0062)), mat="Teal", count=20, rows=4)
    # Fingers wrap the bow along its local Y axis. Carry the knuckle
    # shapes around the outer edge so they separate in both elevations.
    el, wr, fa = F.forearm_frame(s)[:3]
    if s == 1:
        Y, Z = F.bones["weapon"][1][:, 1], F.bones["weapon"][1][:, 2]
    else:
        Y = unit(v3(.94, -.34, .1))
        Z = unit(fa-Y*(fa @ Y))
    X = np.cross(Y,Z)
    basis = np.stack([X,Y,Z])
    def glove(name, points, radii, normal=None):
        path = wr + np.array(points) @ basis * .001
        P,N = sweep(path, round_profile(7)*.001, normal, scale=radii, crease=85)
        across = abs(N @ Y)
        shade = 1-.64*across**4 if name=="finger" else np.ones_like(across)
        F.add(name,"hand","Boot",P,N,col=np.broadcast_to(shade[...,None],P.shape),side=TAG[s],ao=.85)
    wrist = -fa @ basis.T * 53
    glove("palm",[wrist, wrist*.52+[-7,0,-6],[-17,0,-15],[-22,0,0],[-24,0,13],[-24,0,20]],
          [(24,23),(28,25),(36,21),(39,16),(37,14),(31,8)],X)
    if s < 0:
        glove("palm",[(0,-34,0),(0,-25,0),(0,25,0),(0,34,0)],[12,19,19,12],X)
    for i,y in enumerate([30,10,-10,-29]):
        r = [10.7,11,10.6,9.6][i]
        z = [25,27,26,22][i]
        glove("finger",[(-27,y,3),(-27,y,17),(-21,y,z),(-6,y,z+2),
                        (12,y,z),(22,y,17),(26,y,4),(21,y,-8),(14,y,-13),(10,y,-14)],
              np.array([.76,1,1.02,1.01,1,1.02,1.01,.98,.76,.23])*r,Y)
    glove("thumb",[(-12,19,-21),(3,30,-27),(19,38,-18),(29,38,-2),
                   (37,33,14),(39,27,22),(35,18,30),(29,15,33),(26,14,33)],
          [19,17,15,14,13,12,11,8,3])

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.090, 0.058, 0.074), r=(0.052, 0.050, 0.047, 0.040), folds=0.0040, tris=760)
for s in (1, -1):
    t = TAG[s]
    F.boot(s, (1.02, 1.02, 0.97), toe=None, tris=440, sole="Trousers")
    F.boot_cuff(s, 0.199, 0.112, 0.0390, 0.0440, name="boot_shaft")
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    mid = an + (kn - an) * 0.62
    R_ = np.stack([np.sin(ph), 0 * ph, np.cos(ph) * 1.04], -1)
    low = lambda a: 0.198 + 0.013 * np.cos(2 * a)
    G = np.array([mid * [1, 0, 1] + R_ * r + v3(0, 1, 0) * (y if np.ndim(y) == 0 else y[:, None]) for r, y in ((0.0430, 0.300), (0.0525, 0.300), (0.0545, 0.250), (0.0565, low(ph)), (0.0460, low(ph)))])
    F.tube("boot_cuff", "shin", "Teal", G, 50, side=t)
    for r, y in ((0.0535, np.full(18, 0.296)), (0.0575, low(ph) + 0.004)):
        F.add("boot_cuff_trim", "shin", "Gold", *sweep(mid * [1, 0, 1] + R_ * r + np.stack([0 * ph, y, 0 * ph], -1), bar(0.0165, 0.0080, 0.32, 0.8), R_, closed=True, crease=45), side=t)
    # Golden plate on the instep, laid on the leather of the boot.
    boot = np.concatenate([p["P"].reshape(-1, 3) for p in F.M.parts if p["name"] == "boot" and p["extra"].get("side") == t])
    o, turn = an * v3(1, 0, 1), rot((0, 1, 0), 7.0 * s)
    q = (boot - o) @ turn
    top = q[(q[:, 1] > 0.045) & (np.abs(q[:, 0]) < 0.05) & (q[:, 2] > 0.045) & (q[:, 2] < 0.118)]
    basis = lambda x, z: np.stack([1 + 0 * x, x, x * x, z, z * z, z * x * x, z ** 3], -1)
    fit = np.linalg.lstsq(basis(top[:, 0], top[:, 2]), top[:, 1], rcond=None)[0]
    rows = []
    for v in np.linspace(0, 1, 3):
        row = []
        for u in np.linspace(-1, 1, 7):
            x = 0.0400 * u * (1 - 0.35 * v)
            z = 0.082 + 0.020 * v - (0.012 + 0.018 * (1 - v)) * u * u
            row.append(v3(x, float(basis(np.array(x), np.array(z)) @ fit) + 0.0035, z))
        rows.append(row)
    F.plate("toe_plate", "foot", np.array(rows) @ turn.T + o, "Gold", tuple(o + v3(0, -0.05, 0.08)), 0.004, side=t)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(0.072, 0.575, -0.186), v3(-0.112, 0.848, -0.156)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h, m) in enumerate(((-.022, .008, .092, "Yellow"), (.004, .014, .116, "Red"), (.024, .002, .096, "Yellow"), (-.008, -.012, .108, "Turquoise"), (.013, -.014, .104, "Turquoise"))):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 9 + y * v * 7)
        arrow(add, o + w * h, -w, x + y * 0.3 * i, h + 0.030, fletch=((m, 20), (m, 140), (m, 260)), size=(0.068, 0.0190), head=None, ring=None, back=-0.010, sides=4, shaft_=("Leather", 0.0042))


quiver(F, low, high, (0.0360, 0.0400), "Leather", bands=(0.02, 0.17, 0.84, 1.0), arrows=(shafts,), out=(-0.1, 0, -1), inside="Trousers")
bow(F, LIMB, w=(0.0150, 0.0150, 0.0085), d=(0.0145, 0.0140, 0.0080), grip_="Turquoise", rings="Turquoise", grip_y=(-0.052, 0.052), tips=None, string=(-0.080, 0.0017), steps=15, mat="Leather")
for s in (1, -1):
    F.add("bow_ball", "bow", "Gold", *ball_mesh(F.wp((0, 0.398 * s, -0.080)), 0.0165, 12, 8))
    d = unit(v3(0, 0.030 * s, -0.034))
    e = v3(0, 0.392 * s, -0.074) - d * 0.014
    F.add("bow_collar", "bow", "Gold", *sweep([F.wp(e - d * 0.006), F.wp(e + d * 0.006)], round_profile(10) * 0.0125, F.bones["weapon"][1][:, 0]))
plume(lambda n, m, P, N, **k: F.add("bow_" + n, "bow", m, P, N, **k), F.wp((0, 0.352, -0.040)), F.wp((0, 0.232, -0.012)), F.bones["weapon"][1][:, 0], 0.0165, ("Turquoise", "Turquoise"), steps=9, veins=3, quill=0.0022, ao=0.4)
F.save()
