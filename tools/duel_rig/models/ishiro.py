"""Ishiro, the blade master: old, blind on one side, white hair in a bun with ribbons, hanging moustache, open grey coat, katana and scabbard."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_blades import katana, scabbard
from parts_curls import Curls, fit_hair
from parts_man import man
from parts_props import *
from parts_robe import gown_chains, leave_away

SKELETON = {
    "hip": (0.068, 0.500, 0.000), "knee": (0.094, 0.300, 0.008), "ankle": (0.126, 0.118, -0.012),
    "shoulder": (0.118, 0.690, -0.012), "neck": (0, 0.808, -0.024), "waist": 0.560,
    "elbow": (0.176, 0.572, -0.022), "hand": (0.232, 0.440, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.530, -0.047), "base": (0.070, 0.010)},
    # The scabbard, held near its mouth: +Y points to the mouth, it runs out behind him.
    "skirt": {"follow": 0.97, "swing": 0.36},
    "weapon_l": {"hand": "l", "way": (0, -0.42, 0.9), "edge": (0, 1, 0), "tip": 0.050, "base": -0.460},
    "chains": {"sash0": ("hips", 3, [(0, 0.520, 0.112), (0, 0.430, 0.128), (0, 0.330, 0.140)]),
               "ribbon0": ("head", 4, [(0, 1.000, -0.142), (0, 0.900, -0.182), (0, 0.770, -0.205)]),
               **gown_chains("coat", (-150, -90, -32, 32, 90, 150), 0.556, 0.185, (0.118, 0.100), (0.222, 0.140), z=-0.020)},
}
F = Fighter("ishiro", SKELETON, {
    "Skin": painted("ishiro_face.png", 0.62, faces=4), "Hair": painted("ishiro_hair.png", 0.60, 0.04),
    "Coat": matte("#6b6b5b", 0.84), "Trim": matte("#cdb491", 0.80), "Under": matte("#3a3432", 0.84), "Sash": matte("#6f6026", 0.80),
    "Boot": matte("#463b38", 0.62), "Sole": matte("#352c2a", 0.75), "Gold": GOLD, "Steel": metal("#cfd0dc", 0.22), "Wrap": matte("#6b1f24", 0.70), "Lacquer": matte("#17141a", 0.30),
})
# ---------------------------------------------------------------- head
FACE = ((0.7745, 0.0100), (0.7780, 0.0200), (0.7890, 0.0335), (0.8010, 0.0510), (0.8130, 0.0560), (0.8255, 0.0598), (0.8436, 0.0630), (0.8618, 0.0665), (0.8800, 0.0705), (0.8980, 0.0705), (0.9160, 0.0680), (0.9430, 0.0560))
H = F.head(scale=0.98, **man(FACE, width=0.82, ear=1.20, ear_low=0.016, socket=1.7, soft=0.45, nose={"tip": 0.0078, "bridge": 0.0054, "wing": 0.0062, "wing_x": 0.0110}))
drawn_face(H, "ishiro_face.png", "faces_ishiro.png", marks=(211, 400, 560), outline=FACE,
           hide=[[(0.028 * s, 0.815), (0.030 * s, 0.836), (0.046 * s, 0.834), (0.066 * s, 0.800), (0.066 * s, 0.770), (0.034 * s, 0.770), (0.035 * s, 0.800)] for s in (1, -1)]
           + [[(0.0590 * s, 0.892), (0.080 * s, 0.892), (0.080 * s, 0.850), (0.0600 * s, 0.850)] for s in (1, -1)],
           keep=[[(-0.056, 0.935), (-0.044, 0.935), (-0.022, 0.880), (-0.026, 0.850), (-0.046, 0.826), (-0.050, 0.835), (-0.040, 0.875)], [(-0.046, 0.900), (-0.046, 0.928), (0.046, 0.928), (0.046, 0.900)]]
           + [[(0.030 * s, 0.866), (0.057 * s, 0.872), (0.056 * s, 0.846), (0.040 * s, 0.846)] for s in (1, -1)])
H.build(2700, hide=lambda c: (c[:, 1] > 0.949) | (c[:, 2] < -0.030) & (c[:, 1] > 0.86))
fit_hair(H, 0.859, 0.005, 0.94, 0.96)
W1, W2, SH = ("#968a90", "#d6cacf", "#f3eaec", "#e2d7da"), ("#8c8087", "#cbbfc5", "#e9dfe2", "#d6cace"), ("#7a6f77", "#b2a6ad", "#d0c5ca", "#bbafb5")
ribbons(F.picture("ishiro_hair.png"), [W1, W2, W1, W2, W1, W2, ("#d8cbd0", "#e2d7da", "#f3eaec", "#e8dee1"), SH], dark=0.35)
H.hair_cap(tint=0.92, radii=(0.108, 0.112, 0.114), cut=(0.948, 0.070, 0.72, 0.69), tris=460, uv=(0.94, 0.42))
C = Curls(H, seed=3, pixel=0.00075, middle=211, eyes=400, sheet=(0.0012, ((657, 770, 865), (.108, -.012, -.138)), ((60, 115, 175, 240, 330), (1.066, 1.022, .962, .884, .790))))
FAT = dict(point=2.5, root=.40, belly=.42, h=.72, steps=9)
# Nape and sides: fat locks combed back and up to the bun, the lowest first.
C.side([(802, 316, .004), (826, 296, .016), (850, 250, .026), (842, 190, .026)], .0190, strip=1, **FAT)
C.side([(796, 284, .004), (818, 270, .018), (850, 232, .032), (852, 175, .030)], .0190, strip=0, **FAT)
C.side([(780, 244, .004), (804, 240, .018), (832, 226, .034), (856, 170, .032)], .0195, strip=3, **FAT)
C.side([(728, 214, .002), (772, 205, .022), (824, 196, .037), (850, 146, .032)], .0205, strip=2, **FAT)
C.side([(718, 184, .006), (756, 172, .026), (806, 166, .037), (842, 130, .031)], .0190, strip=1, **FAT)
C.side([(702, 170, .010), (738, 146, .034), (790, 138, .040), (832, 118, .030)], .0180, strip=0, **FAT)
for x, strip in ((0.040, 1), (-0.040, 2), (0.0, 0)):  # behind, from the neck up
    C.add([v3(x, .800, -.088), v3(x * 1.3, .865, -.136), v3(x * .9, .940, -.142), v3(x * .4, 1.000, -.110)], .026, .019, strip=strip, center=(0, .915, -.018), steps=8, root=.7, point=3.0, open_=True)
# Front: the point in the middle, the two swoops with free tips, a lock below each.
for s in (1, -1):
    X = lambda u: 210 + (u - 210) * s
    C.front([(X(218), 262, .062), (X(262), 282, .080), (X(312), 308, .058), (X(346), 350, .020), (X(352), 412, -.012)], .0185, lean=.9, strip=3, steps=10, h=.75)
    C.front([(X(206), 240, .046), (X(256), 220, .072), (X(318), 224, .064), (X(360), 254, .054), (X(386), 316, .050)], .0200, lean=.2, strip=2 if s > 0 else 0, steps=11, h=.75, point=1.8)
for x, strip in ((.034, 1), (-.034, 0), (0, 3)):  # over the top to the band
    C.add([v3(x * 1.1, .985, .062), v3(x * 1.2, 1.026, .020), v3(x, 1.040, -.040), v3(x * .5, 1.030, -.090)], .024, .016, strip=strip, center=(0, .915, -.018), steps=8, root=.7, point=3.0, open_=True)
C.front([(209, 190, .010), (209, 222, .062), (210, 268, .092), (209, 318, .094)], .0270, strip=4, steps=10, h=.62, point=2.0, belly=.55)
for s in (1, -1):  # temples, in front of the ears
    C.add([H.unfit(s * a, b, c) for a, b, c in ((0.052, 0.940, .066), (0.0690, 0.912, .044), (0.0735, 0.880, .032), (0.0690, 0.856, .034), (0.0635, 0.838, .042))], .0125, .0070, normals=(s * .8, 0, .6), strip=2, steps=9, root=.7, belly=.35, point=1.8)
C.done()

# Bun: fat lobes that grow out of the band.
TIE, AX = v3(0, 1.024, -0.098), unit(v3(0, 0.62, -0.78))
lobes = [((a, b - 0.012, c), (d * .94, e * .94, f * .94)) for (a, b, c), (d, e, f) in [((0, 1.090, -0.150), (0.050, 0.058, 0.060)), ((0.052, 1.064, -0.145), (0.043, 0.054, 0.056)), ((-0.052, 1.064, -0.145), (0.043, 0.054, 0.056)),
         ((0.032, 1.022, -0.150), (0.034, 0.034, 0.040)), ((-0.032, 1.022, -0.150), (0.034, 0.034, 0.040)), ((0, 1.068, -0.176), (0.046, 0.062, 0.046))]]


def bun(p):
    d = None
    for c, r in lobes:
        q = ball(p, c, r)
        d = q if d is None else join(d, q, 0.0035)
    return d


P, N = field_mesh(bun, (-0.10, 0.97, -0.24), (0.10, 1.16, -0.06), 0.0050, 1300)
near = np.sort(np.stack([ball(P, c, r) for c, r in lobes], -1), -1)
crease = np.clip((near[..., 1] - near[..., 0]) / 0.010, 0, 1)
H.add("bun", "Hair", P, N, np.full(P.shape[:2] + (2,), (0.06, 0.50)), np.repeat((0.74 + 0.26 * crease)[..., None], 3, -1), ao=0.8)
x = v3(1, 0, 0)
y = np.cross(AX, x)
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)[:, None]
o = x * np.cos(a) + y * np.sin(a)
H.add("bun_band", "Sash", *sweep(TIE + o * 0.0430, bar(0.026, 0.0065, 0.35), o, closed=True, crease=45), ao=0.8)
for s in (1, -1):
    L = [H.place(v3(*q)) for q in ((0.004 * s, 0.996, -0.140), (0.016 * s, 0.945, -0.166), (0.026 * s, 0.870, -0.186), (0.030 * s, 0.775 - 0.012 * s, -0.198))]
    way, w = even(np.array(L), np.linspace(0, 1, 8)), np.interp(np.linspace(0, 1, 8), [0, 0.3, 1], [0.009, 0.018, 0.026])
    G = np.array([[p + v3(q * b, -0.030 * max(0, -q * s) * (i == 7), -0.004 * (1 - q * q)) for q in (-1, 0, 1)] for i, (p, b) in enumerate(zip(way, w))])
    F.cloth("ribbon", "dyn:ribbon0", "Sash", G, 0.0045, 60, (0, 0.9, 0))

# Moustache: from the nose out and down to the chest.
T = Locks(seed=2)
for s in (1, -1):
    T.add([(v[0] * s / .859, .884 + (v[1] - .879) / .859, v[2]) for v in ((-0.005, 0.8355, 0.0975), (0.014, 0.8355, 0.0970), (0.038, 0.8210, 0.0820), (0.0500, 0.7900, 0.0740), (0.0520, 0.7500, 0.0800), (0.0430, 0.6800, 0.0880))], 0.0128, 0.0090, normals=(0.35 * s, 0.1, 1), strip=6, steps=15, sides=6, root=0.80, belly=0.26, point=1.25, flat=0.7)
H.locks(T, name="moustache", hide=False)

# ---------------------------------------------------------------- body: dark wrapped tunic, sash
F.trunk([(0.440, 0.100, 0.084, 0.088), (0.540, 0.098, 0.082, 0.084), (0.630, 0.108, 0.088, 0.090), (0.700, 0.104, 0.076, 0.086), (0.750, 0.074, 0.056, 0.066), (0.790, 0.050, 0.046, 0.050)])
F.cuirass(0.430, 0.785, "Under", rows=8, count=26)


def line(name, points, w, h, off, mat, count=12):
    """Band over the chest along (x, y) points."""
    q = even(np.array([(a, b, 0) for a, b in points], float), np.linspace(0, 1, count))
    t = np.radians(np.linspace(-89, 89, 179))
    ang = np.array([np.interp(p[0], F.T.at(np.full(179, p[1]), t)[:, 0], t) for p in q])
    p, n = F.T.on(q[:, 1], ang, off)
    F.add(name, "chest", mat, *sweep(p, bar(w, h, 0.3), n, crease=42))


for s, off in ((-1, 0.004), (1, 0.009)):  # his left side lies on top
    line("lapel", [(0.052 * s, 0.775), (0.022 * s, 0.722), (-0.024 * s, 0.666), (-0.058 * s, 0.632)], 0.042, 0.0045, off, "Under")
    line("lapel_edge", [(0.040 * s, 0.783), (0.005 * s, 0.728), (-0.040 * s, 0.682), (-0.060 * s, 0.663)] if s < 0 else [(0.066 * s, 0.765), (0.038 * s, 0.706), (-0.014 * s, 0.640), (-0.056 * s, 0.600)], 0.0165, 0.0060, off + 0.001, "Trim")
line("neck_edge", [(0.040, 0.785), (0.020, 0.750), (-0.004, 0.722)], 0.0165, 0.0060, 0.012, "Trim", 7)
line("neck_edge", [(-0.040, 0.785), (-0.020, 0.750), (0.004, 0.722)], 0.0165, 0.0060, 0.010, "Trim", 7)
for y, w, off in ((0.518, 0.036, 0.008), (0.553, 0.038, 0.009)):
    F.trunk_band("sash", lambda a, y=y: y + 0.006 * np.sin(np.radians(a) * 2 + y * 40), -43, 43, "Sash", w, 0.0100, off, 15, round_=True)
P, N = field_mesh(lambda p: join(box(p, (0, 0.534, 0.106), (0.024, 0.021, 0.014), 0.012), ball(p, (0.004, 0.536, 0.116), (0.022, 0.018, 0.014)), 0.008), (-0.04, 0.49, 0.08), (0.04, 0.58, 0.15), 0.0045, 260)
F.add("sash_knot", "torso", "Sash", P, N)
for s, low, x1 in ((-1, 0.345, -0.034), (1, 0.352, 0.040)):
    rows = np.linspace(0, 1, 7)
    G = np.array([[(x1 * v ** 0.8 + 0.004 * s + q * (0.012 + 0.017 * v ** 0.7), 0.520 + (low - 0.520) * v - 0.016 * q * s * v ** 4, 0.108 + 0.030 * v ** 0.8 + 0.004 * s - 0.004 * q * q) for q in (-1, -0.3, 0.3, 1)] for v in rows])
    F.cloth("sash_end", "dyn:sash0", "Sash", G, 0.006, 50, (0, 0.45, 0))

# ---------------------------------------------------------------- tunic skirt and coat
F.skirt("tunic", 0.540, 0.215, (0.096, 0.082), (0.158, 0.112), "Under", folds=5, fold=0.010, a0=-64, a1=64, region="gown:coat", trim=("Trim", "b", 0.0230, 0.0050), nu=17, nv=7)
line_ = np.array([(-0.012, 0.500, 0.092), (-0.013, 0.400, 0.106), (-0.014, 0.300, 0.115), (-0.015, 0.222, 0.121)])
F.add("tunic_edge", "gown:coat", "Trim", *sweep(even(line_, np.linspace(0, 1, 8)), bar(0.0180, 0.0060, 0.3), v3(0, 0.1, 1), crease=42))
q = np.linspace(0, 1, 31)
G = []
for v in np.linspace(0, 1, 13):
    y = 0.752 - 0.567 * v
    rx, f, b = (np.interp(y, [0.185, 0.36, 0.54, 0.64, 0.70, 0.752], c) for c in ([0.226, 0.168, 0.119, 0.124, 0.118, 0.088], [0.134, 0.124, 0.119, 0.116, 0.100, 0.070], [0.180, 0.136, 0.100, 0.106, 0.102, 0.082]))
    edge = math.asin(np.interp(y, [0.185, 0.54, 0.752], [0.084, 0.064, 0.058]) / rx)
    a = edge + (2 * np.pi - 2 * edge) * q
    wave = 0.020 * smoothstep(0.62, 0.24, y) * (1.6 * np.sqrt(np.sin(a * 3.5 + 0.35) ** 2 + 0.02) - 1.0) * (0.55 + 0.45 * np.clip(-np.cos(a), 0, 1))
    k = (np.abs(np.sin(a)) ** 2.2 + np.abs(np.cos(a)) ** 2.2) ** (-1 / 2.2)
    G.append(np.stack([(rx + wave) * k * np.sin(a), y - 0.012 * v * np.cos(a), (np.where(np.cos(a) > 0, f, b) + wave) * k * np.cos(a) - 0.012], -1))
G = np.array(G)
up = 5  # rows that sit on the trunk, the others hang
F.cloth("coat_top", "torso", "Coat", G[:up + 1], 0.006, 75, (0, 0.62, 0), ("Trim", "lr", 0.0320, 0.0050))
F.cloth("coat", "gown:coat", "Coat", G[up:], 0.006, 75, (0, 0.36, 0), ("Trim", "lbr", 0.0400, 0.0050))

# ---------------------------------------------------------------- shoulder pieces and collar
back = np.array([[((0.074 + 0.066 * v ** 0.7) * math.sin(a), 0.768 - 0.142 * v ** 1.25 - 0.012 * v * math.cos(a - math.pi) ** 4, -0.020 + (0.070 + 0.058 * v ** 0.7) * math.cos(a)) for a in np.radians(np.linspace(112, 248, 13))] for v in np.linspace(0, 1, 6)])
F.cloth("coat_yoke", "capelet", "Coat", back, 0.006, 75, (0, 0.68, -0.02), ("Trim", "b", 0.0230, 0.0050))
for s in (1, -1):
    G = []
    for v in np.linspace(0, 1, 7):
        w = math.sin(math.pi / 2 * v) ** 0.80
        a = np.radians(np.linspace(36, 148, 15))
        rx, rf, rb = 0.080 + 0.124 * w, 0.070 + 0.060 * w, 0.074 + 0.066 * w
        low = 0.642 + 0.012 * np.cos(a) ** 2
        G.append(np.stack([s * rx * np.sin(a), 0.770 + (low - 0.770) * v ** 1.55, np.where(np.cos(a) > 0, rf, rb) * np.cos(a) - 0.018], -1))
    G = np.array(G)
    F.cloth("shoulder_cloth", "capelet", "Coat", G, 0.007, 75, (0, 0.67, -0.018), ("Trim", "lbr", 0.0230, 0.0055))
    for j in (2, 12):
        p = G[4][j]
        n = unit(p - v3(0.02 * s, 0.63, -0.018))
        F.disc("coat_button", "capelet", "Gold", p + n * 0.003, n, 0.0150, 0.0090)
stand_collar(F, 0.750, 0.806, (0.076, 0.066), (0.092, 0.080), -0.022, open_=36, mat="Coat", trim=("Trim", 0.0150, 0.0050), notch=0.022, thick=0.007)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Under", r=(0.046, 0.044, 0.042, 0.040), to=0.76, tris=420)
    el, wr, fa = F.forearm_frame(s)[:3]
    c = el + (wr - el) * 0.72
    x = unit(np.cross(fa, v3(0, 0, 1)))
    o = x * np.cos(a := np.linspace(0, 2 * np.pi, 16, endpoint=False))[:, None] + np.cross(fa, x) * np.sin(a)[:, None]
    F.add("under_cuff", "farm", "Under", *sweep(c + o * 0.0400, bar(0.026, 0.0080, 0.4), o, closed=True, crease=45), side=t)
    wide_sleeve(F, s, r=(0.052, 0.060, 0.070), end=0.42, mat="Coat", hem=("Trim", 0.0250, 0.0070), fold=0.003, lead=0.0, sag=0.012, count=20)
    F.fist(s, "Skin", 1.02, grip=0.0150, uv=0.004, tint=(0.80, 0.62, 0.52))

# ---------------------------------------------------------------- legs
F.trousers("Under", hip_r=(0.094, 0.055, 0.080), r=(0.050, 0.052, 0.050, 0.046), tris=900, puff=0.010, to=0.70)
leave_away(F, "trousers", lambda c: (c[:, 1] > 0.264) | (c[:, 1] < 0.150))
for s in (1, -1):
    F.boot_cuff(s, 0.166, 0.122, 0.060, 0.057, thick=0.010, count=18)
    F.boot(s, (1.28, 1.16, 1.02), toe=None, shaft=0.020)

# ---------------------------------------------------------------- katana and scabbard
katana(F)
with other_hand(F, 1, (0, -0.42, 0.9), (0, 1, 0)):
    scabbard(F)
F.save()
