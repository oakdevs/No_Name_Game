"""Oswin, the war monk: broad and bald, brown robe with a lowered hood, mail at the neck, rope belt, long mace with prayer beads."""
from head_oswin import build_head
from parts import *
from parts_layers import fold_layer
from parts_props import *
from parts_robe import gown_chains
from PIL import Image

SKELETON = {
    "hip": (0.100, 0.445, 0.000), "knee": (0.120, 0.265, 0.008), "ankle": (0.136, 0.105, -0.020),
    "shoulder": (0.162, 0.700, -0.012), "neck": (0, 0.850, -0.012), "waist": 0.470,
    "elbow": (0.240, 0.565, -0.022), "hand": (0.290, 0.428, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.500, 0.075), "base": (0.390, 0.075)},
    "chains": {"cord0": ("chest", 4, [(0, 0.636, 0.222), (0, 0.49, 0.236), (0, 0.330, 0.246)]),
               **gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.470, 0.136, (0.186, 0.194), (0.266, 0.240), z=-0.004)},
}
F = Fighter("oswin", SKELETON, {
    "Skin": painted("oswin_face.png", 0.60, faces=4), "Robe": matte("#5e2b17", 0.86), "Rope": matte("#ecc88e", 0.78),
    "Mail": painted("oswin_mail.png", 0.42), "Steel": metal("#9c9ba8", 0.30), "Dark": metal("#4c4a54", 0.42), "Wood": matte("#9a5526", 0.56),
    "Bead": matte("#a4500f", 0.26), "Boot": matte("#5a342a", 0.60), "Sole": matte("#4a2a22", 0.74),
})

# ---------------------------------------------------------------- head
build_head(F, F.head(scale=1.0))

# ---------------------------------------------------------------- body
F.trunk([(0.360, 0.170, 0.185, 0.170), (0.450, 0.180, 0.188, 0.182), (0.540, 0.198, 0.200, 0.192), (0.630, 0.182, 0.174, 0.174), (0.700, 0.160, 0.136, 0.152), (0.760, 0.122, 0.104, 0.116), (0.810, 0.088, 0.088, 0.088)])
F.cuirass(0.430, 0.748, "Robe", rows=8, count=32)


def mail_picture(path, cols=16, rows=8, px=64):
    """Woven rings on a dark ground, row over row as drawn; the lowest strip is plain steel for the rings with a shape of their own."""
    w, h, n = cols * px, rows * px, 3
    y, x = np.mgrid[0:h, 0:w] / px + 0.5 / px
    high, tone = np.full((h, w), -1.0), np.zeros((h, w))
    for r in range(-1, rows + 1):
        for k in (0, 1):  # neighbours lie one over the other
            for i in range(-1, cols + 1):
                if i % 2 != k:
                    continue
                cx, cy = i + 0.5 + 0.5 * (r % 2), r + 0.5
                dx, dy = x - cx, y - cy
                q = np.hypot(dx / 0.60, dy / 0.74)
                t = (q - 1) * 0.66 / 0.165
                z = np.sqrt(np.clip(1 - t * t, 0, 1)) + 1.3 * dy + 0.25 * dx  # the lower arc lies on top of the next row
                on = (np.abs(t) < 1) & (z > high)
                light = 0.60 + 0.34 * np.sqrt(np.clip(1 - t * t, 0, 1)) + 0.30 * t * dy / 0.74
                edge = np.clip((1 - np.abs(t)) / 0.22, 0, 1)
                high[on], tone[on] = z[on], (light * (0.45 + 0.55 * edge))[on]
    col = np.where((high > -1)[..., None], np.array([168, 166, 176]) * np.clip(tone, 0, 1.25)[..., None], np.array([62, 56, 62]))
    col = np.concatenate([col, np.broadcast_to(np.array([158.0, 156.0, 166.0]), (px, w, 3))])
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).save(path)
    return h / (h + px)


part = mail_picture(F.picture("oswin_mail.png"))
RIM = lambda a: 0.750 + 0.092 * np.abs(np.sin(a / 2)) ** 1.6  # the edge at the neck rises to the sides
a = np.radians(np.linspace(-84, 84, 29))
G, UV = [], []
for t in np.linspace(0, 1, 7):
    q = a * (1 - 0.72 * t)
    y = RIM(q) * (1 - t) + 0.650 * t
    lift = 0.006 + 0.010 * np.clip((y - 0.70) / 0.07, 0, 1)
    G.append(F.T.on(np.minimum(y, 0.805), q, lift)[0] + np.stack([0 * a, y - np.minimum(y, 0.805), 0 * a], 1))
    UV.append(np.stack([0.5 + q / D(168) * 0.98, 0.004 + (0.812 - y) / 0.165 * part * 0.985], 1))
G = np.array(G)
A = grid_tris(np.concatenate([G, np.clip(np.array(UV), 0.002, 0.998)], -1))
P = A[..., :3]
if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - [0, 0.72, 0])).sum() < 0:
    A = A[:, ::-1]
F.add("mail", "chest", "Mail", A[..., :3], corner_normals(A[..., :3], 80), A[..., 3:], ao=0.4)
for k, q in enumerate(np.radians(np.arange(-80, 81, 8.0))):  # chain round the neck
    p = np.array([np.interp(q, a, G[0, :, i]) for i in range(3)])
    n = unit(p * [1, 0, 1])
    t = np.linspace(0, 2 * np.pi, 11, endpoint=False)[:, None]
    ax = unit(n + v3(0, 0.35, 0) + np.cross(UP, n) * 0.45)
    x = unit(np.cross(ax, UP))
    P, N = sweep(p + n * 0.003 - v3(0, 0.002, 0) + (x * np.cos(t) + np.cross(ax, x) * np.sin(t)) * 0.0125, round_profile(5) * 0.0040, ax, closed=True, crease=75)
    F.add("mail_rim", "chest", "Mail", P, N, np.broadcast_to([0.5, 0.985], P.shape[:2] + (2,)))


# The lowered hood: three layers of cloth, each with a crisp edge that runs down to a point behind and to the knot in front.
fold_layer(F, "hood_low", "capelet", "Robe", (0.180, 0.758, 0.662, 0.680, 0.158, 0.176), (0.260, 0.711, 0.650, 0.556, 0.176, 0.194), 0.016)
fold_layer(F, "hood_mid", "capelet", "Robe", (0.152, 0.796, 0.667, 0.745, 0.156, 0.180), (0.220, 0.757, 0.657, 0.630, 0.174, 0.210), 0.015)
fold_layer(F, "hood_top", "capelet", "Robe", (0.130, 0.820, 0.672, 0.846, 0.158, 0.160, 0.7), (0.184, 0.796, 0.664, 0.704, 0.170, 0.214), 0.013, start=(0.112, 0.764, 0.654, 0.765, 0.146, 0.122))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    F.arm(s, "Skin", r=(0.062, 0.058, 0.058, 0.048), wrinkles=0, tris=420, to=0.95, uv=0.004)
    wide_sleeve(F, s, r=(0.074, 0.090, 0.095), end=0.42, mat="Robe", hem=("Robe", 0.024, 0.0080), fold=0.004, lead=0.0, sag=0.016)
    F.fist(s, "Skin", 1.28, grip=0.0190, uv=0.004, tint=(0.84, 0.68, 0.60), tris=1200)

# ---------------------------------------------------------------- robe, ropes
q = np.linspace(0, 2 * np.pi, 97)
pleat = np.clip(np.sin(q * 11) * 1.7, -1, 1) * 0.5  # flat on top, steep at the sides
F.cloth("robe", "gown:robe", "Robe", np.array([np.stack([(0.186 + 0.084 * v + pleat * 0.026 * v ** 0.7) * np.sin(q), 0.470 - (0.334 + 0.010 * np.cos(q)) * v, (0.194 + 0.050 * v + pleat * 0.026 * v ** 0.7) * np.cos(q) - 0.004], -1) for v in np.linspace(0, 1, 9)]), 0.007, 40, (0, 0.3, 0))
q = np.linspace(0, 2 * np.pi, 60, endpoint=False)
rope(F, "belt", "torso", "Rope", F.T.on(0.472 - 0.022 * np.cos(q), q, 0.012)[0], 0.0190, closed=True, pitch=0.105, step=0.0095, sides=8)
for s in (1, -1):
    b = np.radians(np.array([62, 34, 16, 4]) * s)
    rope(F, "cord", "chest", "Rope", F.T.on(np.array([0.672, 0.655, 0.642, 0.634]), b, np.array([-0.032, 0.004, 0.022, 0.018]))[0], 0.0155, pitch=0.085, step=0.0095, sides=8)
knot = v3(0, 0.632, 0.192)
F.add("knot", "chest", "Rope", *dome(knot - v3(0, 0, 0.012), v3(0, 0, 1), 0.032, 0.036, 18, 5), col=None)
for k in range(5):  # strands that wind out of the middle
    t = np.linspace(0, 1, 7)
    th, ph = 0.22 + 1.45 * t, 2 * np.pi * k / 5 + 1.55 * t
    rope(F, "knot", "chest", "Rope", knot + 0.0290 * np.stack([np.sin(th) * np.cos(ph), np.sin(th) * np.sin(ph), 0.95 * np.cos(th)], 1), 0.0128, strands=1, pitch=9.0, step=0.0080, sides=8)
for x, low, lean in ((-0.016, 0.345, -0.012), (0.017, 0.378, 0.016)):
    rope(F, "cord_end", "dyn:cord0", "Rope", [(x * 0.8, 0.622, 0.198), (x + lean * 0.3, 0.55, 0.221), (x + lean * 0.7, 0.45, 0.236), (x + lean, low, 0.248)], 0.0165, pitch=0.085, step=0.0100, sides=8, ends=0.036)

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
