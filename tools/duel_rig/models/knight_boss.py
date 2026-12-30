"""Captain Vael: black leather armour with silver edges and rubies, red cloak draped over the left shoulder, violet ponytail, burnt cheek, long spear."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls, curl, fit_hair
from parts_finery import star
from parts_poles import diamond_butt, outline_blade, pole
from parts_man import man
from parts_props import *

SCALE, NECK = 0.92, v3(0, 0.905, -0.030)
AT = lambda x, y, z: tuple(NECK + SCALE * (v3(x, y, z) - v3(0, 0.801, -0.042)))  # the head's space in the model's
SKELETON = {
    "hip": (0.086, 0.572, 0.000), "knee": (0.110, 0.330, 0.008), "ankle": (0.138, 0.126, -0.006),
    "shoulder": (0.148, 0.800, -0.012), "neck": tuple(NECK), "waist": 0.606,
    "elbow": (0.216, 0.652, -0.022), "hand": (0.284, 0.492, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.780, "base": 0.560},
    "cape": [(0.118, 0.810, -0.085), (0.175, 0.580, -0.120), (0.285, 0.175, -0.110)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.590, 0.118), (0, 0.45, 0.138), (0, 0.330, 0.146)]),
               "tail0": ("head", 5, [AT(0, 1.055, -0.150), AT(0.036, 0.960, -0.225), AT(0.044, 0.830, -0.232), AT(0.028, 0.680, -0.200)])},
}
F = Fighter("knight_boss", SKELETON, {
    "Skin": painted("knight_boss_face.png", 0.62, faces=4), "Hair": painted("knight_boss_hair.png", 0.52, 0.05),
    "Dark": metal("#34303c", 0.42, 0.35), "Cloth": matte("#25222c", 0.80), "Silver": metal("#cfc3c4", 0.34, 0.75), "Cord": matte("#d9cbc8", 0.55), "Ruby": metal("#d81a16", 0.15, 0.2, glow=0.25), "Gold": GOLD,
    "Cloak": matte("#a81a26", 0.80), "Glove": matte("#2c2934", 0.62), "Boot": matte("#2a2731", 0.50), "Sole": metal("#a89da1", 0.40, 0.5), "Steel": metal("#c6c2cc", 0.22),
})
# ---------------------------------------------------------------- head
FACE = ((0.7745, 0.0060), (0.7800, 0.0170), (0.7850, 0.0240), (0.7900, 0.0300), (0.8000, 0.0420), (0.8100, 0.0505), (0.8200, 0.0560), (0.8300, 0.0588), (0.8400, 0.0608), (0.8600, 0.0625), (0.8800, 0.0635), (0.9000, 0.0640), (0.9200, 0.0610), (0.9400, 0.0540))
H = F.head(scale=SCALE, **man(FACE, width=0.77, ear=1.12, ear_low=0.006, neck=(0.048, 0.044), nose={"y": 0.8420, "z": 0.1010, "tip": 0.0050, "bridge": 0.0040, "wing": 0.0042, "wing_x": 0.0085}))
from head_knight_boss import build_head
build_head(F, H)

# ---------------------------------------------------------------- trunk
F.trunk([(0.545, 0.104, 0.094, 0.086), (0.606, 0.098, 0.092, 0.084), (0.675, 0.108, 0.104, 0.090), (0.750, 0.120, 0.112, 0.096), (0.810, 0.112, 0.090, 0.090), (0.850, 0.080, 0.062, 0.070)])
F.cuirass(0.575, 0.842, "Cloth")
F.trunk_plate("breast", lambda a: 0.694 + 0.020 * np.abs(np.sin(np.radians(a) * 2.6)), 0.815, -76, 76, mat="Dark", off=0.006, keel=0.004, trim=("Silver", "b", 0.0115, 0.0055))
F.trunk_plate("belly", 0.618, lambda a: 0.690 + 0.018 * np.abs(np.sin(np.radians(a) * 2.6)), -62, 62, mat="Dark", off=0.004, keel=0.004)
for s in (1, -1):
    F.trunk_band("belly_line", lambda a: 0.690 - 0.00006 * (np.abs(a) - 58) ** 2 * 0.55, *sorted((14 * s, 58 * s)), "Silver", 0.0085, 0.0050, 0.0085, 13)
F.trunk_band("belt", 0.604, 0, 360, "Dark", 0.044, 0.0085, 0.009, 26, closed=True)
for d in (-1, 1):
    F.trunk_band("belt_edge", 0.604 + d * 0.0205, 0, 360, "Silver", 0.0090, 0.0055, 0.0125, 26, round_=True, closed=True)
F.gem("buckle", "torso", "Ruby", (0, 0.602, 0.116), (0, 0.05, 1), (0, 1, 0), 0.0215, 0.0275, 0.014, setting="Silver", setting_w=0.0130)

# ---------------------------------------------------------------- cloak: cape, drape from the brooch over the left shoulder, folds behind
F.cape(mat="Cloak", width=(0.122, 0.195, 0.292), wrap=(62, 88, 104), depth=(0.050, 0.092, 0.165), z=(-0.070, -0.078, -0.082), hem=0.172, top=0.826, folds=5, fold=0.036, wave=-0.022, nu=27, nv=9)
B = v3(-0.082, 0.800, 0.112)
guides = [[B + (0, 0.014, 0.006), (0.000, 0.826, 0.106), (0.066, 0.868, 0.062), (0.096, 0.884, -0.016), (0.064, 0.872, -0.092)],
          [B + (0, 0.006, 0.010), (0.010, 0.800, 0.124), (0.092, 0.834, 0.098), (0.152, 0.866, -0.012), (0.100, 0.838, -0.118)],
          [B + (0, -0.002, 0.012), (0.016, 0.768, 0.132), (0.112, 0.784, 0.118), (0.214, 0.812, -0.010), (0.136, 0.786, -0.130)],
          [B + (0, -0.009, 0.010), (0.014, 0.738, 0.130), (0.112, 0.728, 0.122), (0.240, 0.742, -0.006), (0.160, 0.726, -0.136)],
          [B + (0, -0.016, 0.006), (0.008, 0.716, 0.122), (0.104, 0.688, 0.112), (0.244, 0.684, -0.004), (0.170, 0.676, -0.134)]]
across = np.array([spline(np.array([tuple(q) for q in g], float), np.linspace(0, 1, 17)) for g in guides])
v = np.linspace(0, 1, 21)
G = np.stack([spline(across[:, j], v) for j in range(17)], 1)
n = surface_normals(G, (0.06, 0.74, -0.01))
fold = np.sin(v * 2 * np.pi * 4.0 + 0.5)[:, None] * np.interp(np.linspace(0, 1, 17), [0, .15, .5, .8, 1], [.002, .0065, .0085, .0080, .005])[None]
G = G + n * fold[..., None]
tone = (0.80 + 0.20 * np.clip(fold / 0.0085 + 0.45, 0, 1))
P, N = sheet(G, 0.006, crease=75, center=(0.06, 0.74, -0.01))
near = np.linalg.norm(P.reshape(-1, 1, 3) - G.reshape(1, -1, 3), axis=-1).argmin(1)
F.add("drape", "capelet", "Cloak", P, N, None, np.repeat(np.broadcast_to(tone, G.shape[:2]).reshape(-1)[near].reshape(P.shape[:2])[..., None], 3, -1))
rows = np.linspace(0, 1, 15)
G = []
for v in rows:  # folds that hang between the shoulders behind
    u = np.linspace(-1, 1, 15)
    ripple = 0.0085 * math.sin(v * 2 * math.pi * 3 + 0.6)
    G.append(np.stack([u * (0.112 + 0.022 * v), 0.866 - 0.130 * v - (0.020 + 0.085 * v) * (1 - u ** 2) + 0.004 * v, -0.082 + 0.030 * smoothstep(0.75, 1, v) - 0.052 * math.sin(math.pi * min(v * .8 + .12, 1)) - 0.030 * (1 - u ** 2) * (0.4 + v) - ripple], -1))
G = np.array(G)
F.cloth("cowl_back", "capelet", "Cloak", G, 0.006, 75, (0, 0.74, 0))
stand_collar(F, 0.822, 0.914, (0.082, 0.088), (0.078, 0.078), -0.026, open_=1.5, open_top=13, mat="Dark", trim=("Silver", 0.0120, 0.0050), notch=0.016)
F.gem("collar_gem", "chest", "Ruby", (0, 0.834, 0.088), (0, 0.22, 1), (0, 1, 0), 0.0150, 0.0185, 0.010, setting="Silver", setting_w=0.0085)
bn = unit(v3(-0.30, 0.18, 1))
bc = B + bn * 0.016
turned_piece(F, "brooch", "capelet", "Dark", [(0.031, -0.008), (0.031, 0.003), (0.0005, 0.003)], bc, bn, 20)
ring(F, "brooch_rim", "capelet", "Silver", bc + bn * 0.004, bn, 0.0310, 0.0052, 5, 20)
star(F, bc + bn * 0.004, bn, v3(0, 1, 0), 0.0290, 0.0320, 0.0080, mat="Silver", region="capelet", pinch=0.34, name="brooch_star")
F.gem("brooch_gem", "capelet", "Ruby", bc + bn * 0.009, bn, v3(0, 1, 0), 0.0125, 0.0165, 0.010)
q = np.linspace(-0.15, np.pi + 0.15, 15)
rope(F, "brooch_rope", "capelet", "Cord", np.stack([bc[0] - 0.006 + 0.0215 * np.cos(q), bc[1] - 0.030 - 0.062 * np.sin(q), bc[2] + 0.004 - 0.004 * np.sin(q)], -1), 0.0078, pitch=0.040, step=0.0080, sides=7)
F.add("shoulder_strap", "chest", "Silver", *sweep(even(np.array([bc + (-0.004, 0.028, -0.006), (-0.092, 0.842, 0.058), (-0.088, 0.852, 0.006)]), np.linspace(0, 1, 7)), bar(0.0140, 0.0060, 0.3), unit(v3(-0.3, 0.8, 0.5)), crease=42))

# ---------------------------------------------------------------- arms
chevron = lambda ph: -0.018 * np.clip(1 - np.abs(np.abs(ph) - 30) / 44, 0, 1)
for s in (1, -1):
    t = TAG[s]
    if s < 0:
        F.shoulder_plate("lame", s, [(0.068, -0.030), (0.086, -0.062), (0.096, -0.096)], (-126, 104), region="lame", nv=4, dip=chevron, mat="Dark", trim=("Silver", "lbr", 0.0170, 0.0070))
        F.shoulder_plate("lame", s, [(0.062, 0.004), (0.082, -0.022), (0.094, -0.054)], (-128, 106), region="pauldron", nv=4, dip=chevron, mat="Dark", trim=("Silver", "lbr", 0.0170, 0.0070))
        F.shoulder_plate("pauldron", s, [(0.001, 0.034), (0.040, 0.030), (0.070, 0.014), (0.086, -0.010)], (-140, 140), closed=True, dip=chevron, mat="Dark", trim=("Silver", "b", 0.0170, 0.0070))
    else:  # the cloak covers this one but for the lowest plate
        F.shoulder_plate("lame", s, [(0.060, -0.066), (0.072, -0.086), (0.082, -0.116)], (-140, 140), region="lame", nv=4, mat="Dark", trim=("Silver", "lbr", 0.0150, 0.0065))
    F.arm(s, "Cloth", r=(0.046, 0.044, 0.040, 0.034), tris=280, to=0.66)
    F.vambrace(s, r=(0.054, 0.045, 0.039, 0.043), start=0.03, crest=0.010, notch=0.0, mat="Dark", trims=(("Silver", 0.0270, 0.0075), ("Silver", 0.0220, 0.0070)))
    F.fist(s, "Glove", 0.98, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- hips and legs
F.trousers("Cloth", hip_r=(0.108, 0.060, 0.090), r=(0.056, 0.066, 0.058, 0.043), tris=700)
for s in (1, -1):
    F.tasset("tasset_low", s, 0.560, lambda u: 0.452 - 0.010 * np.sin(np.pi * u) + 0.030 * (1 - u) ** 2, 22, 152, r=(0.114, 0.100), off=0.012, back=True, mat="Dark", trim=("Silver", "lb", 0.0115, 0.0055))
    F.tasset("tasset", s, 0.586, lambda u: 0.522 - 0.012 * np.sin(np.pi * u) + 0.022 * (1 - u) ** 2, 20, 150, r=(0.114, 0.098), off=0.021, back=True, mat="Dark", trim=("Silver", "lbr", 0.0110, 0.0055))
    F.greave(s, r=(0.060, 0.060, 0.057, 0.052, 0.056), mat="Dark", trims=(("Silver", 0.0190, 0.0065), ("Silver", 0.0250, 0.0090)))
    F.kneecap(s, w=0.056, full=True, mat="Dark", trim=("Silver", 0.0165, 0.0065))
    F.boot(s, (1.20, 1.04, 1.04), toe=None)
    kn, an = F.j("shin_" + TAG[s]), F.j("foot_" + TAG[s])
    f = unit(v3(0.12 * s, 0.05, 1))
    F.gem("knee_gem", "shin", "Ruby", kn + f * 0.0885 + v3(0, 0.000, 0), f, v3(0, 1, 0), 0.0190, 0.0290, 0.012, setting="Silver", setting_w=0.0060, side=TAG[s])
    path = np.array([kn + (an - kn) * w + v3(0.004 * s, 0, d) for w, d in ((0.42, 0.0610), (0.60, 0.0580), (0.78, 0.0555))])
    F.add("shin_line", "shin", "Silver", *sweep(path, bar(0.0090, 0.0060, 0.3), f, crease=42), side=TAG[s])
F.tabard(0.582, 0.354, half=(0.048, 0.056), z=([0.60, 0.50, 0.40, 0.30], [0.110, 0.134, 0.146, 0.149]), mat="Dark", trim=("Silver", 0.0130, 0.0050), gem=None)
F.gem("tabard_gem", "dyn:tabard0", "Ruby", (0, 0.402, 0.147), (0, 0.05, 1), (0, 1, 0), 0.0175, 0.0245, 0.012, setting="Silver", setting_w=0.0080)

# ---------------------------------------------------------------- spear
pole(F, -0.375, 0.470, 0.0145, "Cloth", (-0.345, 0.405, 0.455), "Silver", w=0.020)
outer = [(0.780, 0.0), (0.700, 0.0155), (0.610, 0.0330), (0.552, 0.0480), (0.566, 0.0285), (0.545, 0.0250), (0.520, 0.0330), (0.487, 0.0630), (0.500, 0.0300), (0.478, 0.0170), (0.462, 0.0165)]
inner = [(0.752, 0.0), (0.690, 0.0085), (0.612, 0.0215), (0.576, 0.0290), (0.576, 0.0190), (0.548, 0.0160), (0.520, 0.0200), (0.506, 0.0280), (0.502, 0.0180), (0.480, 0.0100), (0.462, 0.0100)]
ridge = [(y, 0.0) for y in (0.752, 0.690, 0.612, 0.580, 0.566, 0.546, 0.522, 0.508, 0.496, 0.480, 0.462)]
outline_blade(F, "spearhead", outer, inner, ridge, ("Silver", "Dark"), (0.0095, 0.0135))
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
for q in (1, -1):
    F.gem("spear_gem", "weapon", "Ruby", F.wp((0.0125 * q, 0.522, 0)), wx * q, wy, 0.0125, 0.0230, 0.0110, setting="Silver", setting_w=0.0055)
diamond_butt(F, -0.480, -0.370, 0.0270)
F.save()
