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
from head_ishiro import build_head
build_head(F, F.head(scale=0.98))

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
