"""Malakor, the dark mage: tall pointed hood, face as dark as night with glowing eyes, white beard in the wind, hands of bone, open book."""
from face_drawn import drawn_face
from hair_paint import columns
from parts import *
from parts_bones import bone_hand, wrist_ring
from parts_finery import buckle, open_diamonds
from parts_man import man
from parts_orc import Orc
from parts_robe import bell_sleeve, gown_chains, leave_away, mantle, panel
from parts_shroud import border, coat_half, loft, on_grid, shroud, strokes_on
from parts_tome import above_hand, open_tome

SKELETON = {
    "hip": (0.072, 0.500, 0.000), "knee": (0.108, 0.295, 0.010), "ankle": (0.132, 0.095, -0.010),
    "shoulder": (0.122, 0.752, -0.014), "elbow": (0.180, 0.630, -0.022), "hand": (0.236, 0.508, 0.020),
    "neck": (0, 0.814, -0.029), "waist": 0.590,
    "skirt": {"follow": 1.0, "swing": 0.22},
    # The book floats over the open right hand: the palm looks along +Y, the fingers point along +Z.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.150, "base": 0.060},
    "chains": {**gown_chains("coat", (-150, -90, -30, 30, 90, 150), 0.560, 0.185, (0.092, 0.088), (0.215, 0.165), joints=4, bulge=0.004),
               "hairbeard0": ("head", 3, [(-0.005, 0.796, 0.078), (-0.050, 0.765, 0.098), (-0.092, 0.742, 0.106)])},
}
F = Orc("malakor", SKELETON, {
    "Skin": painted("malakor_face.png", 0.55, 0.26, faces=4), "Hair": painted("malakor_hair.png", 0.60, 0.10),
    "Purple": matte("#311549", 0.80, glow=0.04), "Violet": matte("#8c22b8", 0.55, glow=0.08), "Dark": matte("#1b0f29", 0.86), "Belt": matte("#43294a", 0.60),
    "Silver": metal("#cbb8cb", 0.36, 0.55), "Boot": matte("#432c49", 0.56), "Band": matte("#927496", 0.60), "Bone": matte("#dccbd6", 0.58),
    "Orb": metal("#8a35ff", 0.10, 0.1, glow=0.70), "Paper": matte("#f0dfcf", 0.80),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
FACE = ((0.7735, 0.0100), (0.7802, 0.0240), (0.7900, 0.0330), (0.8000, 0.0405), (0.8150, 0.0485), (0.8375, 0.0575), (0.8580, 0.0620), (0.8790, 0.0640), (0.9000, 0.0640), (0.9200, 0.0630), (0.9500, 0.0580))
H = F.head(scale=0.88, **man(FACE, chin=0.004, socket=1.7, ear=0.70))
drawn_face(H, "malakor_face.png", "faces_malakor.png", marks=(195.5, 333.5, 449.0), outline=FACE, rose=0.0, gain=0.80, warm=1.0, flat=0.45, hide=[
    [(0.0575, 0.93), (0.0575, 0.86), (0.10, 0.86), (0.10, 0.93)], [(-0.0575, 0.93), (-0.0575, 0.86), (-0.10, 0.86), (-0.10, 0.93)]], keep=[
    [(-0.036, 0.848), (0.036, 0.848), (0.046, 0.826), (0.044, 0.800), (0.030, 0.778), (-0.034, 0.778), (-0.046, 0.800), (-0.046, 0.826)]])
body_ = loft([(0.846, 0.127, 0.114, -0.117), (0.880, 0.105, 0.116, -0.100), (0.912, 0.088, 0.114, -0.0965), (0.949, 0.074, 0.098, -0.100), (0.975, 0.058, 0.060, -0.103), (1.004, 0.043, 0.000, -0.108), (1.053, 0.001, -0.124, -0.129)], 1.62)
H.build(2300, hide=lambda c: ((H.place(c)[:, 1] > 0.945) & (body_(H.place(c)) > -0.014)) | ((c[:, 2] < -0.045) & (c[:, 1] > 0.80)))
W1, W2 = ("#8f7f96", "#d9cbdc", "#fbf5fb", "#c3b2c8"), ("#85758d", "#cbbccf", "#f1e8f2", "#b5a4bb")
columns(F.picture("malakor_hair.png"), [W1, W2, W1, W2, W1, W2, W1, W2], contrast=0.25, lines=6)
L = Locks(seed=4)
K = dict(center=(0, 0.80, 0.02), steps=11, sides=6, root=0.42, belly=0.34, point=1.4)
for w, h, way in ((0.0155, 0.0130, ((-0.010, 0.806, 0.074), (-0.030, 0.786, 0.088), (-0.060, 0.775, 0.100), (-0.082, 0.785, 0.106), (-0.102, 0.780, 0.108))),
                  (0.0190, 0.0150, ((-0.002, 0.805, 0.078), (-0.024, 0.772, 0.096), (-0.056, 0.757, 0.110), (-0.088, 0.758, 0.116), (-0.118, 0.737, 0.118))),
                  (0.0200, 0.0150, ((0.004, 0.805, 0.080), (-0.008, 0.768, 0.099), (-0.034, 0.744, 0.114), (-0.055, 0.728, 0.120), (-0.064, 0.698, 0.121))),
                  (0.0190, 0.0140, ((0.010, 0.806, 0.079), (0.010, 0.778, 0.095), (0.002, 0.758, 0.105), (0.006, 0.745, 0.110), (0.016, 0.728, 0.111))),
                  (0.0150, 0.0120, ((0.018, 0.805, 0.074), (0.026, 0.782, 0.087), (0.024, 0.768, 0.095), (0.030, 0.758, 0.098), (0.041, 0.748, 0.099))),
                  (0.0140, 0.0110, ((0.024, 0.806, 0.066), (0.034, 0.790, 0.076), (0.036, 0.777, 0.082), (0.044, 0.764, 0.085))),
                  (0.0140, 0.0110, ((-0.024, 0.806, 0.066), (-0.040, 0.793, 0.078), (-0.056, 0.792, 0.088), (-0.074, 0.800, 0.094)))):
    way = [(way[0][0], way[0][1] - 0.010, way[0][2] + 0.002), *way[1:]]  # below the lower row of teeth
    L.add([v3(*q) for q in way], w, h, **K)
H.locks(L, name="beard", region="dyn:hairbeard0", swing=0.9, start=0.35, hide=False)

# Hood: half width, front and back of its outline at every height; EDGE is the line of the opening from the side.
ROWS = [(0.730, 0.092, 0.100, -0.085), (0.770, 0.104, 0.100, -0.095), (0.798, 0.126, 0.104, -0.114), (0.817, 0.132, 0.110, -0.121), (0.846, 0.127, 0.114, -0.117), (0.880, 0.105, 0.116, -0.100), (0.912, 0.088, 0.114, -0.0965),
        (0.949, 0.074, 0.098, -0.100), (0.975, 0.058, 0.060, -0.103), (1.004, 0.043, 0.000, -0.108), (1.029, 0.023, -0.059, -0.117), (1.053, 0.001, -0.124, -0.129)]
EDGE = [(0.730, 0.090), (0.765, 0.054), (0.800, 0.022), (0.835, 0.002), (0.860, 0.006), (0.890, 0.028), (0.915, 0.054), (0.935, 0.080), (0.952, 0.098), (0.975, 0.120)]
dent = lambda p: 0.007 * np.exp(-((p[..., 1] - 0.800 + 0.30 * np.abs(p[..., 0]) - 0.02) / 0.012) ** 2) * smoothstep(-0.02, -0.07, p[..., 2]) + 0.006 * np.exp(-((p[..., 1] - 0.905 - 0.55 * np.abs(p[..., 0])) / 0.012) ** 2) * smoothstep(-0.02, -0.07, p[..., 2])
shape, path = shroud(F, ROWS, EDGE, "Purple", ("Violet", 0.0190, 0.0070), "Dark", power=1.62, tris=1900, dent=dent)
top = path[len(path) // 2]
F.gem("hood_gem", "head", "Violet", top + v3(0, 0.004, 0.0080), v3(0, 0.25, 1), UP, 0.0185, 0.0290, 0.0120, ao=0.2)

# ---------------------------------------------------------------- body
F.trunk([(0.480, 0.094, 0.086, 0.082), (0.570, 0.090, 0.086, 0.078), (0.640, 0.098, 0.090, 0.080), (0.700, 0.102, 0.088, 0.080), (0.760, 0.086, 0.066, 0.070), (0.810, 0.050, 0.046, 0.046)])
F.cuirass(0.560, 0.800, "Purple", rows=8, count=26)
for s in (1, -1):
    y = np.linspace(0.705, 0.596, 6)
    p, n = F.T.on(y, np.arcsin(np.clip(0.047 * s / 0.098, -1, 1)) * np.ones(6), 0.0004)
    F.add("strip", "torso", "Band", *sweep(p, bar(0.0125, 0.0045, 0.2), n))


def chevron(on, y, half, drop, region, w=0.0125):
    q = [on(x, y - drop * (1 - abs(x) / half)) for x in np.linspace(-half, half, 9)]
    F.add("chevron", region, "Silver", *sweep(np.array([a for a, _ in q]), bar(w, 0.0060, 0.22), np.array([b for _, b in q]), crease=30))


chest = lambda x, h: (lambda q: (q[0][0], q[1][0]))(F.T.on(np.array([h]), np.array([math.asin(x / 0.100)]), 0.0010))
for y in (0.676, 0.636):
    chevron(chest, y, 0.0400, 0.0240, "torso")
F.trunk_band("belt", 0.574, 0, 360, "Belt", 0.050, 0.0080, 0.008, 26, closed=True)
for d in (-1, 1):
    F.trunk_band("belt_edge", 0.574 + d * 0.0225, 0, 360, "Band", 0.0070, 0.0030, 0.0155, 26, round_=True, closed=True)
c = F.T.on(np.array([0.572]), np.array([0.0]), 0.0190)[0][0]
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0310, 0.0335), "Silver", wire=0.0135)

# Coat: two halves with silver edges, a panel in front and behind, short flaps over the hips, tails at the sides.
R0, R1 = (0.094, 0.090), (0.214, 0.166)
hem = lambda a: 0.062 * np.sin(np.radians(a)) ** 2
z_f = lambda y: np.interp(y, [0.20, 0.40, 0.56], [0.158, 0.127, 0.091])
Q = panel(F, "front_panel", "gown:coat", "Purple", [(0.052, 0.560, 0.080), (0.056, 0.400, 0.118), (0.062, 0.260, 0.142)], [(-0.052, 0.560, 0.080), (-0.056, 0.400, 0.118), (-0.062, 0.260, 0.142)], bulge=0.008, trim=("Silver", "b", 0.0165, 0.0055), nu=9, nv=8, point=0.050)
on = on_grid(Q, off=0.001)
for y in (0.514, 0.474):
    chevron(on, y, 0.0410, 0.0260, "gown:coat")
c, n = on(0.0, 0.302)
open_diamonds(F, c + UP * 0.043 + n * 0.001, n, 1, 0.0190, 0.0420, wire=0.0062, mat="Silver", region="gown:coat")
F.gem("panel_stone", "gown:coat", "Violet", c, n, UP, 0.0070, 0.0150, 0.0040)
Q = panel(F, "back_panel", "gown:coat", "Purple", [(-0.044, 0.560, -0.080), (-0.052, 0.400, -0.118), (-0.072, 0.236, -0.150)], [(0.044, 0.560, -0.080), (0.052, 0.400, -0.118), (0.072, 0.236, -0.150)], bulge=0.008, trim=("Silver", "b", 0.0165, 0.0055), nu=9, nv=8, point=0.050)
on = on_grid(Q, off=0.001)
c, n = on(0.0, 0.274)
open_diamonds(F, c + UP * 0.043 + n * 0.001, n, 1, 0.0215, 0.0390, wire=0.0062, mat="Silver", region="gown:coat")
F.gem("panel_stone", "gown:coat", "Violet", c, n, UP, 0.0080, 0.0150, 0.0040)
open_diamonds(F, on(0.0, 0.372)[0] + n * 0.001, n, 1, 0.0125, 0.0260, wire=0.0055, mat="Silver", region="gown:coat")
for s in (1, -1):
    coat_half(F, s, 0.500, 0.215, (0.088, 0.078), (0.176, 0.120), (0, 0), (180.4, 180.4), "gown:coat", "Dark", folds=4, fold=0.012, nu=15, nv=5, name="underskirt")
    G = coat_half(F, s, 0.565, 0.176, R0, R1, (32, 19), (150, 158), "gown:coat", "Purple", hem=hem, folds=5, fold=0.012, nu=21, nv=8)
    border(F, G, "gown:coat", "Violet", "b", 0.0190, 0.0050)
    border(F, G, "gown:coat", "Silver", "lr", 0.0135, 0.0062)
    for front in (1, -1):
        on = on_grid(G[:, :10] if front > 0 else G[:, 11:], off=0.001)
        e = lambda y: np.interp(y, [0.176, 0.565], [0.0700, 0.0500])
        strokes_on(F, on, [[(s * (e(y) + o), y) for o, y in line] for line in (((0.012, 0.334), (0.036, 0.300), (0.026, 0.280), (0.030, 0.252)), ((0.030, 0.262), (0.066, 0.232), (0.040, 0.214)), ((0.020, 0.240), (0.044, 0.236)))], 0.0105, 0.0052, "Silver", "gown:coat")
    # The leather and the flap over the hip.
    P = coat_half(F, s, 0.556, 0.500, (0.100, 0.096), (0.122, 0.112), (34, 48), (146, 134), "robe", "Belt", hem=lambda a: 0.030 - 0.045 * np.sin(np.radians(a)) ** 2, folds=0, fold=0, nu=11, nv=4, trim=("Band", "b", 0.0080, 0.0035), name="hip_leather")
    P = coat_half(F, s, 0.550, 0.430, (0.100, 0.096), (0.158, 0.134), (38, 40), (142, 140), "gown:coat", "Purple", hem=lambda a: -0.062 * np.clip((np.sin(np.radians(a)) - 0.64) / 0.36, 0, 1) ** 0.8, folds=0, fold=0, nu=13, nv=6, trim=("Violet", "lbr", 0.0120, 0.0048), name="hip_flap", start=1.5)
    P = coat_half(F, s, 0.555, 0.166, (0.104, 0.103), (0.258, 0.212), (92, 88), (150, 146), "gown:coat", "Purple", folds=2, fold=0.010, nu=11, nv=7, trim=("Violet", "lbr", 0.0200, 0.0055), name="tail")

# Mantle in two layers with a silver brooch.
lower_ = [(0.085, 0.086, 0.080, 0.792, 0, 0, 0, -0.020), (0.150, 0.108, 0.108, 0.768, 0, 0, 0, -0.020), (0.206, 0.124, 0.126, 0.718, 0.010, 0, 0, -0.018), (0.240, 0.136, 0.126, 0.640, 0.052, 0.010, 0.0, -0.016)]
mantle(F, lower_, "Purple", ("Violet", 0.0210, 0.0058), folds=5, depth=0.009, nu=37, fine=9, calm=0.8)
upper = [(0.088, 0.094, 0.088, 0.806, 0, 0, 0, -0.020), (0.150, 0.118, 0.118, 0.784, 0, 0, 0, -0.020), (0.182, 0.128, 0.144, 0.752, -0.004, 0.050, 0, -0.018), (0.199, 0.131, 0.160, 0.712, -0.002, 0.128, -0.022, -0.016)]
Q = mantle(F, upper, "Purple", ("Violet", 0.0190, 0.0058), folds=4, depth=0.011, nu=37, fine=13, calm=0.9, name="mantle_top")
on = on_grid(Q[:, np.r_[27:36, 0:10]], (0, 0.72, -0.02), off=0.0015)
for s in (1, -1):  # the border of the hood runs on to the brooch
    strokes_on(F, on, [[(s * 0.090, 0.783), (s * 0.066, 0.764), (s * 0.044, 0.744), (s * 0.026, 0.728)]], 0.0170, 0.0060, "Violet", "capelet", name="hood_trim", ends=0.9)
c, n = v3(0, 0.712, 0.128), unit(v3(0, 0.12, 1))
F.gem("brooch", "capelet", "Dark", c, n, UP, 0.0330, 0.0300, 0.0110, "Silver", 0.0140)
F.add("brooch_orb", "capelet", "Orb", *dome(c + n * 0.003, n, 0.0165, 0.0165, 14, 5))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    bell_sleeve(F, s, r=(0.043, 0.055, 0.071, 0.088), mat="Purple", inner="Dark", to=0.72, sag=0.044, cuff=("Violet", 0.0300, 0.0070), tris=620)
    F.arm(s, "Dark", r=(0.030, 0.029, 0.027, 0.024), wrinkles=0, tris=150, to=0.92)
    wrist_ring(F, s, 0.92, r=0.0310, w=0.0200)
bone_hand(F, -1, "open", scale=1.08)
bone_hand(F, 1, "loose", scale=1.08)

# ---------------------------------------------------------------- legs
F.trousers("Dark", hip_r=(0.086, 0.050, 0.072), r=(0.046, 0.050, 0.060, 0.072), folds=0.002, tris=620, to=0.62)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.255)
for s in (1, -1):
    F.stomper(s, size=(0.73, 0.80, 0.72), mat="Boot", toe="Boot", sole="Boot", rivets=(), tint=(0.98, 0.80), tris=560)
    F.leg_ring("boot_shaft", s, "Boot", ((0.044, 0.190), (0.050, 0.170), (0.049, 0.130), (0.054, 0.098), (0.057, 0.070)), count=18)
    F.leg_ring("boot_band", s, "Band", ((0.046, 0.1660), (0.0570, 0.1670), (0.0590, 0.1580), (0.0560, 0.1500), (0.046, 0.1500)), count=22, notch=-0.012, low=(0.10, 0.12), width=1.6)
    F.leg_ring("boot_band", s, "Band", ((0.050, 0.1130), (0.0610, 0.1140), (0.0640, 0.1050), (0.0620, 0.0960), (0.050, 0.0960)), count=22, notch=-0.030, low=(0.0, 0.01), width=1.5)

# ---------------------------------------------------------------- book
open_tome(F, above_hand(F, 0.092, 0.040), page=(0.092, 0.150), rise=20, cover="Purple", metal_="Silver", emblem=[([(0.18, 0.0), (0.52, 0.34)], 0.020), ([(0.86, 0.0), (0.52, 0.34)], 0.020), ([(0.18, 0.0), (0.52, -0.34)], 0.020), ([(0.86, 0.0), (0.52, -0.34)], 0.020), ([(0.52, -0.15), (0.52, 0.17)], 0.036)])
F.save()
