"""Sentinel Kael: young knight with a white lock in dark hair and yellow eyes, blue scarf and cape with a star brooch, dark plate with golden lines, sword with a dark fuller, silver and blue star shield."""
from parts import *
from parts_body_trial_sentinel import mantle, legs, sword_hand, bordered_cape
from parts_cloth import diamond
from parts_finery import star
from parts_poles import outline_blade
from parts_props import *

NECK = (0, 0.945, -0.011)
SKELETON = {
    "hip": (0.077, 0.565, -0.009), "knee": (0.108, 0.328, 0.036), "knee_r": (-0.108, 0.328, 0.002), "ankle": (0.124, 0.129, -0.010), "ankle_r": (-0.124, 0.129, -0.020),
    "shoulder": (0.148, 0.828, -0.013), "neck": NECK, "waist": 0.600,
    "elbow": (0.217, 0.648, -0.044), "hand": (0.254, 0.590, 0.120),
    "elbow_r": (-0.212, 0.650, -0.041), "hand_r": (-0.274, 0.484, 0.028),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.530, "base": 0.100},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.080, "held": -0.010},
    "cape": [(0.126, 0.829, -0.080), (0.175, 0.550, -0.089), (0.285, 0.180, -0.084)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.605, 0.116), (0, 0.514, 0.131), (0, 0.413, 0.141)])},
}
F = Fighter("trial_sentinel", SKELETON, {
    "Skin": painted("trial_sentinel_face.png", 0.62, faces=4), "Hair": painted("trial_sentinel_hair.png", 0.50, 0.06),
    "Dark": metal("#575268", 0.40, 0.45), "Plate": metal("#85819a", 0.42, 0.60), "Cloth": matte("#2a2735", 0.82), "Gold": GOLD, "Gem": metal("#1f6fe0", 0.12, 0.25, glow=0.22),
    "Cloak": matte("#1b2f9c", 0.78), "Leather": matte("#4a2e26", 0.60), "Boot": matte("#3d3843", 0.55), "Sole": matte("#3a2f35", 0.70), "Grip": matte("#332f42", 0.60),
    "Blade": metal("#d6d4df", 0.22), "Silver": metal("#b9b7c4", 0.30), "Field": matte("#1d34a8", 0.50),
})
# ---------------------------------------------------------------- head
from head_trial_sentinel import build_head
build_head(F, F.head(scale=0.93))

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.116, 0.104, 0.096), (0.620, 0.096, 0.097, 0.089), (0.680, 0.110, 0.108, 0.098), (0.750, 0.127, 0.118, 0.105), (0.810, 0.134, 0.107, 0.108), (0.860, 0.100, 0.080, 0.090), (0.900, 0.072, 0.066, 0.070)])
F.cuirass(0.580, 0.895, "Dark", rows=10, count=32)


def front(x, y, off=0.0):
    t = np.radians(np.linspace(-89, 89, 179))
    P, n = F.T.on(np.array([y]), np.array([np.interp(x, F.T.at(np.full(179, y), t)[:, 0], t)]), off)
    return P[0], n[0]


def line(name, points, w, h, off, mat="Gold", count=9):
    q = even(np.array([(b, c, 0) for b, c in points], float), np.linspace(0, 1, count))
    P, n = (np.array(z) for z in zip(*[front(x, y, off) for x, y, _ in q]))
    F.add(name, "torso", mat, *sweep(P, bar(w, h, 0.3), n, crease=42))


F.trunk_plate("breast", 0.700, 0.840, -86, 86, mat="Dark", off=0.007, keel=0.004, trim=None)
for s in (1, -1):
    line("breast_line", [(0.018 * s, 0.752), (0.050 * s, 0.756), (0.084 * s, 0.774), (0.106 * s, 0.792)], 0.0165, 0.0085, 0.010)
    line("breast_line", [(0.092 * s, 0.776), (0.082 * s, 0.744), (0.062 * s, 0.712), (0.064 * s, 0.680), (0.072 * s, 0.646)], 0.0145, 0.0080, 0.009, count=11)
c, n = front(0, 0.752, 0.010)
F.gem("breast_gem", "torso", "Gem", c, n, v3(0, 1, 0), 0.0235, 0.0310, 0.014, setting="Gold", setting_w=0.0110)
F.belt(0.614, "Leather", w=0.050, off=0.010, buckle="Gold", size=(0.036, 0.034), pin=False)
stand_collar(F, 0.848, 0.935, (0.092, 0.119), (0.084, 0.086), -0.013, open_=1, open_top=22, mat="Dark", trim=("Gold", 0.0155, 0.0065), notch=0.011, back_up=0.014, thick=0.008)
F.trunk_plate("throat", 0.845, 0.903, -21, 21, mat="Cloth", off=0.003, nu=9, nv=3, region="chest")

# ---------------------------------------------------------------- scarf, brooch, cape
mantle(F)
bn = unit(v3(0.42, 0.24, 1))
bc = v3(0.092, 0.845, 0.109)
by = unit(v3(0, 1, 0) - bn * bn[1])
turned_piece(F, "brooch", "capelet", "Leather", [(0.0290, -0.012), (0.0290, 0.005), (0.0005, 0.005)], bc, bn, 20)
ring(F, "brooch_rim", "capelet", "Gold", bc + bn * 0.005, bn, 0.0285, 0.0068, 6, 26)
star(F, bc + bn * 0.006, bn, by, 0.0230, 0.0235, 0.0100, mat="Gold", region="capelet", pinch=0.30, name="brooch_star")
bordered_cape(F)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cloth", r=(0.051, 0.047, 0.046, 0.036), to=0.50, tris=420)
    tip = lambda ph: -0.020 * np.clip(1 - np.abs(ph - 58) / 60, 0, 1)
    F.shoulder_plate("lame", s, [(0.060, -0.016), (0.063, -0.063), (0.065, -0.115)], (-117, 117), region="uarm", center=(0.006, 0, 0), lean=(-0.28, 0.95, 0.16), nv=4, dip=tip, nu=19, mat="Dark", trim=("Gold", "b", 0.0175, 0.0075))
    G = F.shoulder_plate("pauldron", s, [(0.001, 0.056), (0.045, 0.045), (0.080, 0.011), (0.092, -0.038)], (-140, 140), closed=True, lean=(0.15, 0.98, 0), dip=tip, nu=19, mat="Dark", trim=("Gold", "b", 0.0205, 0.0085))
    nn = surface_normals(G, tuple(F.j("uarm_" + t)))
    c, n = at(G, 0.71, 0.68), nn[-2, int(0.68 * 18)]
    F.add("shoulder_stud", "pauldron", "Gold", *dome(c + n * 0.003, n, 0.0095, 0.0070, 10, 3), side=t)
    V = F.vambrace(s, r=(0.057, 0.053, 0.044, 0.046), start=0.06, end=0.77, crest=0.030, notch=0.0, mat="Plate", trims=(("Gold", 0.0200, 0.0080), ("Gold", 0.0185, 0.0080)), ridge="Dark", rows=6, count=18)
    # Turn the lining in under the cuff until it meets the wrist.
    wrist = V[-1].mean(0)
    inner = wrist + (V[-1] - wrist) * 0.49
    band = np.array([V[-1], inner, inner + F.forearm_frame(s)[2] * 0.016])
    P = outward(grid_tris(band, wrap_u=True), V[-2].mean(0))
    F.add("cuff_lining", "farm", "Cloth", P, corner_normals(P, 40), side=t)
    if s == 1:
        F.fist(s, "Skin", 1.08, uv=0.004)
    else:
        sword_hand(F)

# ---------------------------------------------------------------- hips and legs
legs(F)
F.tabard(0.600, 0.355, half=(0.034, 0.050), z=([0.30, 0.40, 0.50, 0.555, 0.60], [0.147, 0.141, 0.133, 0.124, 0.109]), point=0.040, mat="Cloak", trim=("Gold", 0.0160, 0.0060), gem=None)
diamond(F, "tabard_star", "dyn:tabard0", "Gold", (0, 0.403, 0.143), (0, 0.07, 1), (0, 1, 0), 0.0260, 0.0400, 0.013)

# ---------------------------------------------------------------- sword
F.grip(-0.066, 0.032, 0.0145, mat="Grip")
F.guard(0.092, top=(0.086, 0.058, 0.050, 0.060), low=(0.020, 0.038, 0.034, 0.018), deep=(0.0185, 0.0140, 0.0080), gem="Gem", gem_y=0.054, gem_size=(0.0140, 0.0200))
for k in (1, -1):  # dark inlay of the wings
    for z in (1, -1):
        F.add("guard_inlay", "weapon", "Dark", *sweep(F.wp([(0.0125 * k, 0.0440, 0.030 * z), (0.0110 * k, 0.0430, 0.050 * z), (0.0088 * k, 0.0400, 0.068 * z), (0.0072 * k, 0.0380, 0.080 * z)]), bar(0.0060, 0.0042, 0.3), F.bones["weapon"][1][:, 0] * k, crease=42))
outer = [(0.530, 0.0), (0.492, 0.0170), (0.455, 0.0330), (0.300, 0.0315), (0.150, 0.0315), (0.056, 0.0330)]
inner = [(0.478, 0.0), (0.464, 0.0075), (0.450, 0.0130), (0.300, 0.0130), (0.150, 0.0130), (0.056, 0.0130)]
outline_blade(F, "blade", outer, inner, [(y, 0.0) for y, _ in inner], ("Blade", "Dark"), (0.0095, 0.0080))
F.lathe("pommel", "Gold", [(0.0004, -0.110), (0.0130, -0.106), (0.0205, -0.094), (0.0225, -0.088), (0.0250, -0.087), (0.0250, -0.070), (0.0215, -0.068), (0.0150, -0.062)], 16)

# ---------------------------------------------------------------- shield
R, OUT, BULGE = 0.170, 0.080, 0.028
F.round_shield(R, OUT, BULGE, "Silver", ("Silver", 0.0180, 0.0080), ring=("Gold", 0.126, 0.0100), boss=None, back="Grip")
S = F.bones["shield"][1]
flat = lambda x, y, up=0.0: F.sp((x, y, OUT + BULGE * (1 - (x * x + y * y) / R ** 2) + up))
a = np.linspace(0, 2 * np.pi, 30, endpoint=False)
G = np.array([[flat(math.sin(b) * q, math.cos(b) * q, 0.0022) for b in a] for q in (0.0005, 0.045, 0.088, 0.125)])
P = facing(grid_tris(G, wrap_u=True), grid_tris(np.broadcast_to(S[:, 2], G.shape), wrap_u=True))
F.add("shield_blue", "shield", "Field", P, corner_normals(P, 60))
c = flat(0, 0, -0.001)
star(F, c + S[:, 2] * 0.0015, S[:, 2], S[:, 1] + S[:, 0], 0.0760, 0.0760, 0.0190, mat="Gold", region="shield", pinch=0.24, name="shield_star")
star(F, c, S[:, 2], S[:, 1], 0.1060, 0.1120, 0.0230, mat="Gold", region="shield", pinch=0.19, name="shield_star")
F.add("shield_boss", "shield", "Gold", *dome(flat(0, 0, 0.004), S[:, 2], 0.0270, 0.0240, 16, 4))
for g in (0, 90, 180, 270):
    F.add("shield_stud", "shield", "Gold", *dome(flat(math.sin(D(g)) * 0.150, math.cos(D(g)) * 0.150, 0.001), S[:, 2], 0.0110, 0.0090, 10, 3))
# At most 13 materials on a fighter: soles and grip share the boots' finish, their own colour goes into the tint of the corners.
full = np.array(F.M.materials["Boot"]["color"][:3])
for part in F.M.parts:
    if part["mat"] in ("Sole", "Grip"):
        tint = np.array(F.M.materials[part["mat"]]["color"][:3]) / full
        part["col"] = (np.ones_like(part["P"]) if part["col"] is None else part["col"]) * tint.astype(np.float32)
        part["mat"] = "Boot"
F.save()
