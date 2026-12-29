"""Thrain, the ironbreaker: dwarf with a horned helmet, braided beard, red cape, axe-hammer and round shield.

The head is one function, `head`, with bones of its own (`HEAD_CHAINS`), and nothing below it depends on it: exchange both as a whole.
Body and weapon follow the drawn side view first."""
from face import freckles, wrinkles
from hair_paint import columns
from parts import *
from parts_harness import arch_plate, knee, shin, shoe
from parts_scarf import scarf, swags

UP = 0.050  # how much higher the head sits than when its numbers were written
HEAD_CHAINS = {
    "hairbraid0": ("head", 3, [(0.040, 0.615 + UP, 0.150), (0.040, 0.545 + UP, 0.160), (0.038, 0.470 + UP, 0.158)]),
    "hairbraid1": ("head", 3, [(-0.040, 0.615 + UP, 0.150), (-0.040, 0.545 + UP, 0.160), (-0.038, 0.470 + UP, 0.158)]),
    "hairplume0": ("head", 5, [(0, 0.862 + UP, -0.105), (0, 0.835 + UP, -0.190), (0, 0.730 + UP, -0.220), (0, 0.620 + UP, -0.240)]),
}
SKELETON = {
    "hip": (0.080, 0.430, 0.000), "knee": (0.112, 0.222, 0.010), "ankle": (0.130, 0.094, -0.012),
    "shoulder": (0.152, 0.596, -0.028), "neck": (0, 0.705 + UP, -0.028), "waist": 0.418,
    "elbow": (0.240, 0.490, -0.048), "hand": (0.250, 0.445, 0.124),       # the shield arm rests bent
    "elbow_r": (-0.243, 0.490, -0.044), "hand_r": (-0.284, 0.303, 0.012),  # the other one hangs
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.455, 0.066), "base": (0.200, 0.074), "held": 0.150},
    "shield": {"hand": "l", "out": (0.12, 0, 1), "face": 0.078, "held": -0.015},
    "cape": [(0.130, 0.690, -0.085), (0.170, 0.520, -0.130), (0.225, 0.310, -0.145), (0.280, 0.120, -0.150)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.418, 0.146), (0, 0.340, 0.164), (0, 0.255, 0.170)]), **HEAD_CHAINS},
}
F = Fighter("thrain", SKELETON, {
    "Skin": painted("thrain_face.png", 0.60, faces=4), "Hair": painted("thrain_hair.png", 0.58, 0.10),
    "Steel": metal("#8f919f"), "Dark": metal("#6c6e7c", 0.32), "Gold": GOLD, "Ruby": metal("#c9121a", 0.15, 0.2, glow=0.22),
    "Blade": metal("#d5d6e2", 0.20), "Ivory": matte("#f0d9a8", 0.45), "Cloak": matte("#8f111c", 0.84), "Plume": matte("#c22c22", 0.70),
    "Shirt": matte("#232b44", 0.84), "Leather": matte("#5b3320", 0.62), "Boot": matte("#5f3825", 0.62),
})


def head(F):
    """Face, beard with braids, helmet with horns and plume."""
    SKIN = "#f09a6a"
    H = F.head(shape={"round": 0.8, "crown": 0.066, "jaw": 0.062, "chin": 0.024, "long": 0.010, "brow": 1.5, "ear": 0,
                      "nose": {"bridge": 0.0085, "tip": 0.0185, "y": 0.8625, "z": 0.1150, "wing": 0.0105, "wing_x": 0.0155},
                      "mouth": (0.043, 0.036, 0.8150), "neck": (0.055, 0.050)}, scale=1.10)
    H.paint("thrain_face.png", skin=SKIN,
            eyes=dict(shape="stern", x=0.0190, y=0.8765, width=0.037, height=0.0150, r=0.0088, iris=("#6a3606", "#c47a12", "#ffd257"), lid=0.0040, under=0.8, crow=0.6),
            brows=dict(points=[(0.0105, 0.8935), (0.028, 0.8995), (0.050, 0.9110), (0.076, 0.9060)], width=[0.0080, 0.0150, 0.0145, 0.0025], color="#c04a0c", hairs="#ff9236", frown=0.8),
            mouth=dict(kind="line", y=0.8190, width=0.056, corner=-0.0020), blush=0.42, nose=dict(y=0.8500, width=0.034),
            faces={"effort": {"mouth": dict(y=0.8125, width=0.086, height=0.029, folds=False)}, "hurt": {"mouth": dict(y=0.8085, width=0.086, height=0.050, folds=False)}},
            extras=[wrinkles([(0.024, 0.858), (0.046, 0.850), (0.056, 0.834)]), freckles(30, spread=0.075, y=0.866)])
    # Helmet and beard cover most of the skin.
    H.build(3000, hide=lambda c: (c[:, 1] > 0.944) | (c[:, 2] < -0.020) & (c[:, 1] > 0.83) | (c[:, 1] < 0.780) & (c[:, 2] > -0.050))
    O1, O2 = ("#8a2606", "#d9560f", "#ff9236", "#a8360a"), ("#7a2005", "#cc4a0c", "#f58228", "#9a2e08")
    columns(F.picture("thrain_hair.png"), [O1, O2, O1, O2, O1, O2, O1, O2])

    # Beard: a solid body and locks over it, from the ears down to the point between the braids.
    BEARD = ((0, 0.762, 0.034), (0.112, 0.092, 0.084))
    H.beard_body(BEARD, y=0.8155, mouth=(0.050, 0.032))
    L = Locks(seed=8)

    def curl(w, *way, **k):
        H.lay(L, w, *way, about=BEARD, open_=True, **k)

    for s in (1, -1):
        for az, w, end, out in ((98, .022, -38, .022), (78, .024, -54, .010), (57, .024, -68, .004), (36, .023, -80, .012)):  # lowest row, shorter to the sides
            curl(w, (az * s, 8, .000), ((az - 4) * s, end * .30, .018), ((az - 12) * s, end * .66, .012), ((az - 26) * s, end, out))
        for az, w, end, out in ((104, .023, -12, .040), (84, .025, -26, .026), (63, .025, -40, .018), (43, .022, -52, .014)):
            curl(w, (az * s, 38, .000), ((az + 3) * s, 12, .020), ((az - 2) * s, 12 + (end - 12) * .5, .022), ((az - 14) * s, end, out))
        for az, w, out in ((98, .023, .046), (76, .022, .034), (57, .018, .024)):
            curl(w, (az * s, 62, .000), ((az + 4) * s, 40, .016), ((az + 6) * s, 14, .022), ((az + 2) * s, -8, out))
        # Down from the lower lip into the braids.
        curl(.024, (24 * s, 24, -.004), (29 * s, -2, .018), (25 * s, -36, .020), (20 * s, -62, .022), root=0.7)
        curl(.017, (12 * s, 22, -.006), (15 * s, 0, .016), (15 * s, -32, .022), (20 * s, -58, .026))
        # Curls that spring out from under the helmet.
        for z, y, out, up in ((0.018, 0.808, 0.154, 0.004), (-0.020, 0.804, 0.160, 0.012), (-0.056, 0.800, 0.146, 0.006)):
            L.add([(0.080 * s, y + 0.034, z + 0.012), (0.106 * s, y + 0.008, z + 0.004), (0.128 * s, y - 0.018, z - 0.012), ((out - 0.010) * s, y - 0.022 + up * 0.4, z - 0.032), (out * s, y - 0.014 + up, z - 0.054)], 0.031, 0.015, center=(0, y - 0.03, z))
    curl(.027, (0, 22, -.006), (1, -2, .020), (0, -38, .030), (0, -66, .022), root=0.6)
    for s in (1, -1):  # sideburns close the gap between the cheek and the helmet
        for z, w in ((0.040, 0.017), (0.018, 0.020)):
            L.add([(0.074 * s, 0.926, z), (0.086 * s, 0.900, z + 0.004), (0.092 * s, 0.862, z + 0.006), (0.100 * s, 0.822, z + 0.002)], w * 1.25, 0.013, center=(0, 0.88, z))
    for az in (118, 142, 166, 190, 214, 240):  # hair at the neck
        a = D(az)
        d = v3(math.sin(a), 0, math.cos(a))
        L.add([d * 0.088 + v3(0, 0.845, -0.012), d * 0.106 + v3(0, 0.812, -0.012), d * 0.118 + v3(0, 0.790, -0.012), d * 0.148 + v3(0.012, 0.782, -0.012)], 0.026, 0.016, center=(0, 0.80, -0.012))
    H.locks(L)
    H.moustache(strip=0, y=0.8465, reach_=0.112, w=0.0185, z=0.112, lift=0.020, drop=0.013, back=0.052, curl=0.008)
    for i, s in ((0, 1), (1, -1)):
        path = H.local([(0.036 * s, 0.640 + UP, 0.150), (0.041 * s, 0.596 + UP, 0.160), (0.039 * s, 0.556 + UP, 0.163)])
        H.braid(path, 0.0275, region=f"dyn:hairbraid{i}", count=4, taper=0.80, tail=0.062, ring=("Gold", 0.036, 0.90))

    # ---------------------------------------------------------------- helmet
    surf = H.helmet(0.992, 0.933, 0.852, radii=(0.108, 0.109), z=-0.006, mat="Dark", band=("Gold", 0.027, 0.0075), rivets=14,
                    guard=dict(open=66, corner=112, length=(0.066, 0.034), flare=0.020, back=False, trim=("Steel", 0.007, 0.003)), ridge=("Dark", 0.012, 0.004))
    p, n = surf(0, 0.20)
    F.gem("helmet_gem", "head", "Ruby", H.place(p + n * 0.003), unit(n + v3(0, 0.38, 0)), (0, 1, 0), 0.0205, 0.0285, 0.0125, "Gold", 0.0080)
    for s in (1, -1):
        H.horn([(0.092 * s, 0.918, -0.030), (0.134 * s, 0.930, -0.036), (0.160 * s, 0.968, -0.036), (0.146 * s, 1.008, -0.030), (0.104 * s, 1.040, -0.022)], 0.0290, socket=("Gold", 0.026, 1.0))
    # Plume: a tail of thick strands from the crown.
    T = Locks(seed=2)
    for x, mid, end, w in ((0.000, (0.004, 0.930, -0.196), (0.012, 0.712, -0.176), .037), (0.016, (0.026, 0.912, -0.176), (0.052, 0.762, -0.214), .031), (-0.016, (-0.028, 0.912, -0.180), (-0.046, 0.736, -0.160), .032),
                           (0.010, (0.012, 0.956, -0.208), (0.034, 0.806, -0.284), .028)):
        # Down, forwards, and out again at the tip: a lazy S.
        m, end = np.array(mid), np.array(end)
        T.add([(x * 0.3, 0.968, -0.040), (x * 0.8, 0.987, -0.110), m, (m + end) / 2 + [-x * 0.4, 0.006, 0.010], m * 0.22 + end * 0.78 + [x * 0.5, -0.006, 0.020], end], w, w * 0.62, normals=(0, 0.35, -1), steps=11, root=0.42, belly=0.45, point=1.8, flat=0.5)
    H.locks(T, "Plume", "plume", "dyn:hairplume0", swing=0.95, start=0.12, hide=False)
    P, N = dome(H.place((0, 0.978, -0.052)), (0, 1, -0.45), 0.026, 0.022, 12, 3)
    F.add("plume_knot", "head", "Plume", P, N)


head(F)

# ---------------------------------------------------------------- trunk
F.trunk([(0.370, 0.132, 0.126, 0.108), (0.440, 0.146, 0.146, 0.114), (0.505, 0.150, 0.152, 0.116), (0.580, 0.144, 0.138, 0.112), (0.645, 0.120, 0.108, 0.100), (0.695, 0.080, 0.070, 0.072)], power=2.2)
F.cuirass(0.405, 0.685, "Steel")
F.trunk_plate("breast", lambda a: 0.500 + 0.014 * (np.abs(a) / 62) ** 2, 0.625, -64, 64, off=0.007, keel=0.005, rivets=[(0.20, 0.80, 0.0135), (0.80, 0.80, 0.0135)], trim=("Dark", "b", 0.007, 0.003))
F.trunk_plate("belly", 0.455, 0.496, -68, 68, off=0.005, keel=0.004)
F.belt(0.441, w=0.045, size=(0.048, 0.038))

# ---------------------------------------------------------------- cape, mantle over the shoulders, folds that hang between them behind
F.cape(mat="Cloak", width=(0.130, 0.200, 0.284), wrap=(62, 86, 96), depth=(0.062, 0.096, 0.128), z=(-0.082, -0.108, -0.128), top=0.700, hem=0.130, folds=4, fold=0.034, wave=-0.010, nu=25, nv=8, trim=("Gold", "b", 0.030, 0.0055), shade=0.36)
F.capelet((0.088, 0.735, 0.084, -0.030), (0.286, 0.583, 0.156, 0.136, -0.022, 0.046, -0.050), bulge=(0.050, 0.040, 0.040), folds=2.4, depth=0.009, nu=28, nv=8, trim=("Cloak", 0.0170, 0.0060))
scarf(F, [cloth_roll(0.104, 0.098, 0.734, front=0.030, back=0.018, r=0.024, z=-0.040, count=24)], sides=6, under=False)
swags(F, [(0.122, 0.722, 0.690, -0.080, -0.158, 0.014, 0.024), (0.142, 0.712, 0.652, -0.080, -0.172, 0.014, 0.027), (0.158, 0.700, 0.606, -0.080, -0.180, 0.014, 0.029), (0.170, 0.684, 0.556, -0.084, -0.180, 0.013, 0.028)])
F.disc("clasp", "chest", "Gold", (0.112, 0.600, 0.138), (0.42, 0.14, 1), 0.034, 0.016)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    arch_plate(F, "pauldron", s, [(0.136, 0.084, 0.062, 0.108), (0.106, 0.074, 0.108, 0.119), (0.060, 0.054, 0.144, 0.123)], turn=(-94, 92), center=(0, 0, -0.004), trim=("Gold", "tblr", 0.0180, 0.0070), rivets=[(0.80, 0.56, 0.0110), (0.20, 0.56, 0.0110)])
    F.arm(s, r=(0.060, 0.064, 0.058, 0.046), wrinkles=0.0038, tris=300, to=0.74)
    F.vambrace(s, r=(0.080, 0.077, 0.069, 0.071), start=-0.02, end=0.70, crest=0.040, notch=0.0, trims=(("Gold", 0.0300, 0.0075), ("Gold", 0.0230, 0.0070)))
    el, wr, fa, out, side = F.forearm_frame(s)
    way = unit(v3(s, 0, 0) - fa * fa[0] * s)  # straight outwards, where the side view shows the stud
    F.disc("elbow_disc", "farm", "Gold", el - fa * 0.026 + way * 0.087, way, 0.0265, 0.014, side=TAG[s])
    F.fist(s, "Leather", 1.18, grip=0.0195, tris=860)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.132, 0.062, 0.112), r=(0.064, 0.064, 0.061, 0.052), tris=700)
for s in (1, -1):
    F.tasset("tasset_low", s, 0.380, lambda u: 0.312 - 0.028 * np.sin(np.pi * np.clip(u * 1.1, 0, 1)), 24, 126, r=(0.166, 0.132), flare=0.22, off=0.016, trim=("Gold", "lb", 0.0170, 0.0066))
    F.tasset("tasset", s, 0.424, lambda u: 0.364 - 0.028 * np.sin(np.pi * np.clip(u * 1.1, 0, 1)), 20, 124, r=(0.154, 0.128), flare=0.30, off=0.020, trim=("Gold", "lb", 0.0170, 0.0066), rivets=[(0.17, 0.40, 0.0105)])
    shin(F, s, [(0.245, 0.074, 0.066, 0.084), (0.185, 0.073, 0.066, 0.094), (0.138, 0.068, 0.069, 0.081), (0.095, 0.076, 0.088, 0.092)],
         upper=lambda a: 0.238 - 0.052 * np.clip(1 - a / 60, 0, 1), lower=lambda a: 0.146 - 0.040 * smoothstep(15, 150, a), trims=(("Gold", 0.0240, 0.0072), ("Gold", 0.0250, 0.0080)))
    knee(F, s, up=0.066, down=0.050, high=0.012, half=0.078, round_=68, out=(0.090, 0.106, 0.070), trim=("Gold", 0.0140, 0.0066), count=24)
    shoe(F, s, (1.26, 1.02, 1.10), sole="Leather", turn=10, shaft=0.105, cap=((0.106, 0.100), (0.048, 0.030)))
# Plate in front that hangs from the belt.
v = np.linspace(0, 1, 7)
u = np.linspace(-1, 1, 9)
G = np.array([np.stack([u * (0.046 + 0.016 * a), 0.420 - 0.122 * a - 0.036 * (1 - np.abs(u)) * smoothstep(0.5, 1, a), 0.152 + 0.024 * a - 0.014 * u ** 2], -1) for a in v])
F.plate("front_plate", "dyn:tabard0", G, "Dark", (0, 0.3, 0), 0.006, ("Gold", "lbr", 0.0145, 0.0060), rivets=[(0.24, 0.70, 0.0105), (0.5, 0.80, 0.0105), (0.76, 0.70, 0.0105)])

# ---------------------------------------------------------------- axe-hammer and shield
EDGE = [(0.4575, 0.066), (0.422, 0.113), (0.368, 0.144), (0.322, 0.1525), (0.278, 0.145), (0.234, 0.117), (0.196, 0.074)]
BACK = [(0.4565, 0.066), (0.412, 0.096), (0.366, 0.115), (0.322, 0.120), (0.280, 0.115), (0.240, 0.099), (0.197, 0.074)]
NECK = [(0.4560, 0.065), (0.402, 0.079), (0.362, 0.088), (0.322, 0.091), (0.283, 0.087), (0.247, 0.081), (0.198, 0.073)]
F.crescent(EDGE, BACK, NECK, thick=(0.0170, 0.0135, 0.0100, 0.0003), mats=("Gold", "Blade"))
F.block("axe_neck", "Dark", 0.276, 0.368, 0.010, 0.092, 0.0215, 0.007)
F.block("hammer", "Dark", 0.264, 0.373, -0.094, 0.004, 0.0385, 0.011)
F.block("axe_band", "Gold", 0.258, 0.380, -0.020, 0.020, 0.0425, 0.004)
for s in (1, -1):
    for z, x in ((0.050, 0.0222), (-0.054, 0.0392)):
        P, N = sweep(F.wp([(x * s, 0.319 + b * 0.021, z + a * 0.0075) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]), half_round(0.0045, 0.0022, 4), F.bones["weapon"][1][:, 0] * s, closed=True, crease=30)
        F.add("axe_slot", "weapon", "Steel", P, N)
F.lathe("ferrule", "Gold", [(0.0215, 0.222), (0.0265, 0.226), (0.0265, 0.240), (0.0325, 0.244), (0.0325, 0.258), (0.020, 0.262)], 14)
F.grip(-0.152, 0.226, 0.0205, pitch=0.030, groove=0.0024)
F.ball_pommel(-0.180, 0.034)
F.round_shield(0.175, 0.078, 0.022, "Dark", ("Gold", 0.021, 0.0085), ring=("Gold", 0.110, 0.0100), boss=("Gold", 0.056, 0.036), studs=[(0.1365, 10, 0.0115, 0), (0.084, 2, 0.0086, 90)])
F.save()
