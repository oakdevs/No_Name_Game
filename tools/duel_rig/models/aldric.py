"""Aldric, the knight of the sun: white plate with gold arcs, blue enamel with suns, golden hair with a winged circlet, lance and
sun shield. He rides (horse_aldric.py), with the train draped over the croup."""
from beast import Rider
from head_aldric import build_head
from parts import *
from parts_body_aldric import riding_cape, hip_plates, sabaton_guard, breeches, upper_guard, poleyn, riding_boot, mantle, sun_cap, front_cloth

SWORD = globals().get("SWORD", False)  # set by aldric_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.082, 0.577, -0.009), "knee": (0.099, 0.344, 0.026), "ankle": (0.112, 0.114, -0.018),
    "shoulder": (0.140, 0.817, -0.016), "neck": (0, 0.905, -0.017), "waist": 0.606,
    "elbow_r": (-0.199, 0.648, -0.008), "hand_r": (-0.278, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.198, 0.660, -0.009), "hand": (0.236, 0.664, 0.166),         # shield and reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.68},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.085, "held": 0.02},
    "cape": [(0.127, .822, -.069), (.154,.727,-.078), (.18,.625,-.087),
             (.208,.488,-.098), (.24,.345,-.107), (.271,.195,-.118)],
    "chains": {"tabard0": ("hips", 4, [(0, .612, .056), (0, .608, .070), (0, .597, .090), (0, .556, .114)])},
}
# Everything of cloth, leather and enamel shares one material; see beast.Rider.
TINTS = {"Cloak": "#1e2d84", "Enamel": "#23348c", "Shirt": "#1f2a50", "Leather": "#6e422c", "Glove": "#6c4636", "Boot": "#6f4532", "Sole": "#4f2f22", "Ivory": "#efe4d8"}


F = Rider("aldric", SKELETON, {
    "Skin": painted("aldric_face.png", 0.62, faces=4), "Hair": painted("aldric_hair.png", 0.50, 0.08),
    "Steel": metal("#cbc4d0"), "Gold": GOLD, "Sapphire": metal("#1859ce", 0.14, 0.2, glow=0.28)},
    TINTS)
SKIN = "#fcb57c"

# ---------------------------------------------------------------- head
build_head(F, F.head(scale=0.98))

# ---------------------------------------------------------------- trunk
F.trunk([(0.558, 0.106, 0.089, 0.095), (0.620, 0.082, 0.078, 0.076), (0.690, 0.099, 0.100, 0.089), (0.762, 0.128, 0.121, 0.098), (0.822, 0.119, 0.090, 0.098), (0.862, 0.076, 0.060, 0.066)])
F.cuirass(0.590, 0.854)
arch = lambda y, k: (lambda a: y - k * (np.abs(a) / 62) ** 2)
F.trunk_plate("breast_low", lambda a: 0.699 - 0.036 * (np.abs(a) / 62) ** 2, arch(0.744, 0.029), -78, 78, off=0.005, keel=0.004)
F.trunk_plate("breast", arch(0.740, 0.029), arch(0.778, 0.030), -76, 76, off=0.009, keel=0.004)
F.trunk_plate("breast_high", arch(0.772, 0.030), 0.826, -72, 72, off=0.005, keel=0.003)
for y, k, off in ((0.700, 0.036, 0.005), (0.742, 0.029, 0.010), (0.777, 0.030, 0.009)):
    F.trunk_band("breast_arc", arch(y, k), -78, 78, "Gold", 0.0095, 0.0045, off, 21)
for s in (1, -1):  # seams of the waist
    p, n = F.T.on(np.linspace(0.600, 0.684, 6), np.radians(np.linspace(18, 40, 6)) * s, 0.0055)
    F.add("seam", "torso", "Gold", *sweep(p, half_round(0.0042, 0.0022, 4), n))
F.belt(0.617, w=0.040, size=(0.034, 0.030))

# ---------------------------------------------------------------- cape, hood folds, collar
riding_cape(F)


mantle(F)
# White scarf plate and the high collar, open before the throat.
for a0, a1, trim in ((-118, 118, ("Gold", "b", 0.0100, 0.0050)), (118, 242, None)):  # no border under the hood
    a = np.radians(np.linspace(a0, a1, 27 if trim else 9))
    G = np.array([np.stack([np.sin(a) * rx, 0 * a + y - 0.020 * np.maximum(np.cos(a),0) * k, np.cos(a) * rz - 0.007], -1) for rx, rz, y, k in ((0.066, 0.068, 0.880, 0.4), (0.084, 0.088, 0.862, 0.9), (0.106, 0.112, 0.836, 1.2))[:3 if trim else 2]])
    F.plate("gorget", "chest", G, "Steel", (0, 0.84, -0.03), 0.004, trim)
for name, a0, a1, mat in (("collar_blue", 38, 322, "Enamel"), ("collar_l", 9, 37, "Steel"), ("collar_r", 323, 351, "Steel")):
    a = np.radians(np.linspace(a0, a1, 25 if mat == "Enamel" else 6))
    G = np.array([np.stack([np.sin(a) * r, y - 0.012 * np.cos(a) * (1 - t) - 0.011 * np.cos(a) * t, np.cos(a) * (r + 0.004) - 0.007], -1) for r, y, t in ((0.074, 0.904, 1), (0.070, 0.888, 0.5), (0.068, 0.866, 0))])
    F.plate(name, "chest", G, mat, (0, 0.88, -0.03), 0.005, ("Gold", "tblr" if mat != "Enamel" else "t", 0.0070, 0.0040), back=True)
c, n = F.T.on(np.array([0.815]), np.array([0.0]), 0.006)
n = unit(n[0] + v3(0, 0.15, 0))
F.disc("clasp", "chest", "Enamel", c[0], n, 0.0240, 0.0060, ring="Gold")
x, y = v3(1, 0, 0), np.cross(n, v3(1, 0, 0))
F.sun("clasp_sun", lambda q: (c[0] + n * 0.0085 + x * q[:, :1] + y * q[:, 1:], np.broadcast_to(n, (len(q), 3))), 0.0165, height=0.003, region="chest")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    upper_guard(F, s)
    sun_cap(F, s)
    F.arm(s, r=(0.043, 0.040, 0.037, 0.031), to=0.62, tris=300)
    F.vambrace(s, r=(0.044, 0.041, 0.034, 0.039), ridge="Gold", count=16, start=.11)
    F.fist(s, "Glove", 0.96, tris=785)

# ---------------------------------------------------------------- hips and legs
breeches(F)
for s in (1, -1):
    hip_plates(F,s)
    sabaton_guard(F, s)
    poleyn(F, s)
    riding_boot(F,s)
front_cloth(F)
# ---------------------------------------------------------------- lance or sword
if SWORD:  # blessed blade: broad white steel, golden wings at the guard, a sapphire
    F.sword(0.600, 0.078, half=0.0310, point=0.085)
    F.guard(top=(0.092, 0.080, 0.066, 0.040), low=(0.052, 0.056, 0.042, 0.020), gem="Sapphire", gem_y=0.068, gem_size=(0.018, 0.024))
    F.grip(-0.100, 0.054, mat="Enamel", rows=8)
    F.ball_pommel(-0.126, 0.024)
else:
    F.lathe("shaft", "Enamel", [(0.0150, -0.345), (0.0150, -0.1), (0.0150, 0.225)], 10)
    F.lathe("pommel", "Gold", [(0.0005, -0.402), (0.013, -0.396), (0.0225, -0.376), (0.0200, -0.360), (0.0150, -0.348), (0.0205, -0.345), (0.0205, -0.330), (0.0145, -0.328)], 14)
    for y in (-0.235, 0.110):
        F.lathe("shaft_ring", "Gold", [(0.0145, y - 0.012), (0.0205, y - 0.010), (0.0205, y + 0.010), (0.0145, y + 0.012)], 12)
    F.lathe("cone_foot", "Gold", [(0.0145, 0.178), (0.0245, 0.182), (0.0245, 0.194), (0.0180, 0.204), (0.0230, 0.226), (0.0480, 0.240), (0.0520, 0.246), (0.0520, 0.258), (0.0440, 0.262)], 18)
    F.lathe("cone", "Enamel", [(0.0450, 0.258), (0.0390, 0.320), (0.0290, 0.450), (0.0170, 0.640)], 18, crease=60)
    F.lathe("socket", "Gold", [(0.0150, 0.626), (0.0215, 0.630), (0.0215, 0.644), (0.0175, 0.650), (0.0240, 0.672), (0.0255, 0.680), (0.0100, 0.683)], 14)
    F.lathe("spearhead", "Steel", [(0.0240, 0.678), (0.0150, 0.742), (0.0004, 0.840)], 8, crease=20)
    for k in range(2):
        g = math.pi * k + math.pi / 2

        def cone(q, g=g):
            y_ = 0.362 + q[:, 1]
            r_ = np.interp(y_, [0.258, 0.320, 0.450, 0.640], [0.045, 0.039, 0.029, 0.017])
            t = g + q[:, 0] / r_
            d = np.stack([np.sin(t), 0 * t, np.cos(t)], -1)
            o, W = F.bones["weapon"]
            return F.wp(d * (r_ + 0.0030)[:, None] + v3(0, 1, 0) * y_[:, None]), d @ W.T
        F.sun("cone_sun", cone, 0.036, region="weapon", height=0.003)

# ---------------------------------------------------------------- shield
right = [(0.0, 0.205), (0.052, 0.180), (0.108, 0.150), (0.128, 0.138), (0.134, 0.120), (0.134, 0.050), (0.126, -0.010), (0.096, -0.090), (0.048, -0.180), (0.0, -0.255)]
on = F.heater_shield(right, 0.085, mat="Enamel", curve_=1.3, line=0)
z_ = F.bones["shield"][1][:, 2]
F.sun("shield_sun", lambda q: (on(q + [0, -0.012], 0.0015), np.broadcast_to(z_, (len(q), 3))), 0.098, height=0.010, core=0.36, region="shield")
F.save()
