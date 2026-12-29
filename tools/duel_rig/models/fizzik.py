"""Fizzik, the goblin alchemist: brass goggles on the brow, long hooked nose, violet coat with a gold-rimmed collar, bandolier with vials, stained apron, two flasks."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts_finery import buckle
from parts_flask import bottle, cone_flask, goggles, potions, round_flask, stained, tube
from parts_fleece import plain
from parts_goblin import goblin_ears, goblin_head
from parts_magic import open_hand
from parts_orc import Orc
from parts_props import pouch, stand_collar
from parts import *

UP = v3(0, 1, 0)
SKELETON = {
    "hip": (0.060, 0.350, 0.000), "knee": (0.086, 0.222, 0.010), "ankle": (0.112, 0.098, -0.008),
    "shoulder": (0.112, 0.572, -0.010), "elbow": (0.170, 0.470, -0.022), "hand": (0.226, 0.345, 0.020),
    "neck": (0, 0.688, -0.034), "waist": 0.430,
    # The cyan flask stands on the open right hand, where others have their light; the red one hangs in the left hand like a book.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.095, "base": 0.045},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.020},
    "chains": {"tabard0": ("hips", 4, [(0, 0.392, 0.096), (0, 0.300, 0.114), (0, 0.222, 0.124)]),
               "tabard1": ("hips", 4, [(0, 0.400, -0.110), (0, 0.310, -0.128), (0, 0.232, -0.140)])},
}
F = Orc("fizzik", SKELETON, {
    "Skin": painted("fizzik_face.png", 0.60, faces=4), "Hair": painted("fizzik_hair.png", 0.68, 0.05), "Coat": matte("#48265e", 0.82, glow=0.04), "Dark": matte("#2b1838", 0.85),
    "Apron": painted("fizzik_apron.png", 0.72, 0.04), "Strap": matte("#74412f", 0.62), "Boot": matte("#7a4433", 0.58), "Gold": GOLD,
    "Lens": {**matte("#8d5fd0", 0.16), "glow": 0.18}, "Potion": painted("fizzik_potions.png", 0.16, 0.06),
})
stained(F.picture("fizzik_apron.png"), "#a5603f", "#74402d", [(0.24, 0.24, 0.10), (0.78, 0.27, 0.10), (0.60, 0.60, 0.15), (0.34, 0.66, 0.026)])
potions(F.picture("fizzik_potions.png"), [("#057f88", "#38c2bd", 0.70), ("#e02f34", "#ff8078", 0.56), ("#7e3fc4", "#b98aec", 0.80), ("#f39c12", "#ffd06a", 0.80), ("#4fae37", "#a0e27c", 0.80)])

# ---------------------------------------------------------------- head
S = 1.12
FACE = ((0.7700, 0.0080), (0.7800, 0.0300), (0.8000, 0.0500), (0.8200, 0.0650), (0.8400, 0.0730), (0.8600, 0.0780), (0.8800, 0.0820), (0.9000, 0.0820), (0.9400, 0.0800), (0.9700, 0.0760))
H = goblin_head(F, FACE, scale=S, width=1.00, nose=[((0.896, 0.076), 0.0095), ((0.878, 0.097), 0.0135), ((0.861, 0.121), 0.0142), ((0.845, 0.139), 0.0112), ((0.832, 0.1465), 0.0050)])
drawn_face(H, "fizzik_face.png", "faces_fizzik.png", marks=(196, 369, 474), outline=FACE, rose=0.0, gain=0.84, warm=0.97,
           hide=[[(-0.100, 0.975), (0.100, 0.975), (0.100, 0.950), (0.0, 0.952), (-0.100, 0.950)], [(-0.0170, 0.7870), (0.0170, 0.7870), (0.0170, 0.760), (-0.0170, 0.760)],
                 [(0.0780, 0.935), (0.100, 0.935), (0.100, 0.820), (0.0740, 0.820)], [(-0.0780, 0.935), (-0.100, 0.935), (-0.100, 0.820), (-0.0740, 0.820)],
                 [(-0.0110, 0.888), (0.0110, 0.888), (0.0175, 0.856), (0.0160, 0.838), (-0.0160, 0.838), (-0.0175, 0.856)]],
           keep=[[(-0.0750, 0.932), (-0.040, 0.944), (0.040, 0.944), (0.0750, 0.932), (0.0730, 0.870), (0.0560, 0.850), (0.0540, 0.800), (0.030, 0.786), (-0.030, 0.786), (-0.0540, 0.800), (-0.0560, 0.850), (-0.0730, 0.870)]])
H.build(2600)
# The hooked nose hangs before the mouth: its end is plain skin in all four faces, or a grin would run over it.
for q in F.M.parts:
    if q["name"] == "head":
        c = H.local(np.asarray(q["P"], float))
        end = (c[..., 2] > 0.099) & (c[..., 1] < 0.866) & (np.abs(c[..., 0]) < 0.026)
        q["uv"] = np.where(end.any(1)[:, None, None], np.float32(0.004), q["uv"])
goblin_ears(H, length=0.190, half=0.052, way=(0.74, 0.16, -0.60), root=(0.074, 0.856, 0.004), curl=-0.004, inner="Skin")

A1, A2, A3 = ("#4d3a35", "#8a6a5e", "#b8968a", "#8d6d61"), ("#463430", "#7e6056", "#a98679", "#80625a"), ("#54403a", "#957468", "#c5a598", "#987768")
ribbons(F.picture("fizzik_hair.png"), [A1, A2, A3, A1, A2, A3, A2, A1], dark=0.45, shine=0.45)
L = Locks(seed=4)
K = dict(center=(0, 0.92, -0.02), steps=8, sides=5, root=0.75, belly=0.40, point=1.5)
ring = lambda g, r, y, k=0.94, z=-0.020: v3(math.sin(D(g)) * r * k, y, z + math.cos(D(g)) * r)
# Below the strap: three rows of tufts from ear to ear.
for y0, r0, low, rl, angles, w in ((0.880, 0.100, 0.792, 0.102, range(-150, 211, 30), 0.036), (0.915, 0.108, 0.822, 0.119, range(-165, 196, 30), 0.036), (0.945, 0.110, 0.852, 0.126, range(-150, 211, 30), 0.036)):
    for g in angles:
        h = (g + 180) % 360 - 180
        if abs(h) < 122:
            continue
        L.add([ring(h, r0, y0), ring(h, (r0 + rl) / 2 + 0.008, (y0 + low) / 2 + 0.012), ring(h + 4, rl, low + 0.016), ring(h + 9, rl + 0.010, low)], w, 0.018, **K)
for s in (1, -1):  # whiskers before the ears, laid on the skin, and the ends that show below the ears
    for g, y0, low, w in ((84, 0.950, 0.898, 0.024), (74, 0.950, 0.896, 0.022), (80, 0.926, 0.872, 0.024), (71, 0.918, 0.866, 0.020), (78, 0.898, 0.848, 0.021), (71, 0.888, 0.836, 0.017)):
        q = [H.ring(np.array([y0 + (low - y0) * m]), np.array([D(g + 4 * m) * s])) for m in (0, 0.35, 0.72, 1)]
        L.add([p[0] + n[0] * o for (p, n), o in zip(q, (0.0015, 0.0045, 0.0055, 0.0100))], w, 0.0075, normals=q[1][1][0], steps=7, sides=4, root=0.8, belly=0.35, point=1.3)
    L.add([ring(126 * s, 0.089, 0.850, 1.0), ring(126 * s, 0.098, 0.822, 1.0), ring(127 * s, 0.099, 0.790, 1.0), ring(128 * s, 0.106, 0.772, 1.0)], 0.030, 0.012, **K)
# Combed back from the brow over the crown; behind them the skull is bare down to the strap.
for x, g, w in ((0.000, 0.0, 0.036), (0.022, 0.3, 0.036), (-0.022, -0.3, 0.036), (0.044, 0.7, 0.034), (-0.044, -0.7, 0.034), (0.063, 1.0, 0.030), (-0.063, -1.0, 0.030)):
    d = abs(g)
    L.add([(x * 0.80, 0.986 - 0.004 * d, 0.066 - 0.020 * d), (x * 1.02, 1.008 - 0.010 * d, 0.030 - 0.014 * d), (x * 1.12, 1.015 - 0.012 * d, -0.012), (x * 1.16, 1.013 - 0.012 * d, -0.044), (x * 1.05, 1.005 - 0.010 * d, -0.072)], w, 0.020, **{**K, "steps": 10, "belly": 0.5})
H.locks(L, hide=False)
# Goatee
L = Locks(seed=8)
for x0, x1, low, z, w in ((0.010, 0.013, 0.754, 0.102, 0.016), (-0.010, -0.013, 0.754, 0.102, 0.016), (0.005, 0.006, 0.740, 0.108, 0.017), (-0.005, -0.005, 0.741, 0.107, 0.017), (0.0, 0.0, 0.725, 0.114, 0.021)):
    L.add([(x0 * 0.8, 0.791, 0.072), (x0 * 1.15, 0.772, 0.086), (x1, (0.772 + low) / 2, z - 0.002), (x1 * 0.4, low, z + 0.004)], w, 0.015, center=(0, 0.76, 0.06), steps=8, sides=5, root=0.35, belly=0.42, point=1.7)
H.locks(L, name="goatee", hide=False)

# Strap round the head, tilted back; the goggles sit on its front.
a = np.linspace(0, 2 * np.pi, 41)[:-1]
sky = 0.947 + 0.020 * np.cos(a)
P0 = np.array([H.ring(np.array([y]), np.array([g if g < np.pi else g - 2 * np.pi])) for y, g in zip(sky, a)], dtype=object)
line = np.array([np.asarray(q[0], float)[0] for q in P0])
nn = unit(np.array([np.asarray(q[1], float)[0] for q in P0]))
back = np.clip(-np.cos(a), 0, 1) ** 0.5
line = line + nn * (0.0060 + 0.0120 * back)[:, None]
for _ in range(2):
    line = (np.roll(line, 1, 0) + line * 2 + np.roll(line, -1, 0)) / 4
    nn = unit(np.roll(nn, 1, 0) + nn * 2 + np.roll(nn, -1, 0))
tilt = unit(nn * [1, 0.35, 1])
H.add("strap", "Strap", *sweep(line, bar(0.048, 0.0130, 0.30), tilt, closed=True, crease=42), ao=0.8)
for g in (66, -66, 180, 140, -140):
    i = int(round((g % 360) / 9)) % 40
    H.add("strap_stud", "Gold", *dome(line[i] + tilt[i] * 0.0118, tilt[i], 0.0110, 0.0080, 12, 3))
for s in (1, -1):
    goggles(F, H, (0.0480 * s, 0.973, 0.060), (0.30 * s, 0.60, 0.92), r=0.0450, deep=0.040, squash=0.92)
H.add("bridge", "Strap", *sweep(np.array([(x, 0.976 + 0.004 * (1 - abs(x) / 0.02), 0.095) for x in np.linspace(-0.020, 0.020, 5)]), bar(0.026, 0.014, 0.3), v3(0, 0.45, 0.9), crease=42))

# ---------------------------------------------------------------- body
F.trunk([(0.330, 0.100, 0.088, 0.086), (0.390, 0.100, 0.088, 0.088), (0.440, 0.100, 0.086, 0.088), (0.510, 0.102, 0.084, 0.090), (0.560, 0.104, 0.078, 0.088), (0.605, 0.088, 0.062, 0.072), (0.640, 0.054, 0.050, 0.054)])
F.bare_trunk(0.335, 0.632, "Coat", rows=11, count=28)
stand_collar(F, 0.590, 0.664, (0.066, 0.064), (0.092, 0.084), -0.030, open_=2, open_top=24, mat="Coat", trim=("Gold", 0.0100, 0.0042), notch=0.012, back_up=0.004, thick=0.007)


def shoulder_strap(name, front, back, s, w, off, h=0.0065):
    """Over the shoulder in one piece: front and back are (degrees, height) points on the trunk, from the shoulder on."""
    a, na = F.skin_at(np.array([q[1] for q in front]), np.radians([q[0] for q in front]), off)
    b, nb = F.skin_at(np.array([q[1] for q in back]), np.radians([q[0] for q in back]), off)
    top = np.array([(0.092 * s, 0.608, 0.036), (0.096 * s, 0.629, -0.010), (0.092 * s, 0.608, -0.060)]) + v3(0, off, 0)
    nt = unit(np.array([(0.25 * s, 0.75, 0.65), (0.15 * s, 1, 0), (0.25 * s, 0.75, -0.65)]))
    way, n = np.concatenate([a[::-1], top, b]), np.concatenate([na[::-1], nt, nb])
    q = np.linspace(0, 1, 34)
    fine = spline(way, np.linspace(0, 1, 240))
    bend = np.stack([np.interp(np.linspace(0, 1, 240), np.linspace(0, 1, len(n)), n[:, i]) for i in range(3)], 1)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))])
    path, nn_ = (np.stack([np.interp(q, k / k[-1], g[:, i]) for i in range(3)], 1) for g in (fine, bend))
    F.add(name, "torso", "Strap", *sweep(path, bar(w, h, 0.25), unit(nn_), crease=42))


shoulder_strap("strap_b", [(54, 0.572), (30, 0.538), (8, 0.504)], [(130, 0.572), (158, 0.535), (190, 0.485), (236, 0.436)], 1, 0.044, 0.0030)
shoulder_strap("strap_a", [(-50, 0.572), (-36, 0.541), (-10, 0.478), (14, 0.425)], [(-130, 0.572), (-158, 0.535), (-190, 0.485), (-236, 0.434)], -1, 0.044, 0.0055)
bp, bn = F.sash("bandolier", [(56, 0.576), (43, 0.560), (24, 0.530), (0, 0.492), (-26, 0.456), (-54, 0.434)], "Strap", w=0.054, h=0.0085, n=20, off=0.0080)
F.belt(0.408, "Strap", w=0.046, off=0.010, buckle=None)
for g, y, turn in ((-37, 0.541, (1, 1.15, 0)), (-159, 0.543, (-1, 1.15, 0))):
    p, n = F.skin_at(np.array([y]), np.array([D(g)]), 0.0150)
    F.loop("buckle", "torso", "Gold", p[0], n[0], turn, (0.0285, 0.0285), wire=0.0095, h=0.0085, pin=False)
for g, y, o in ((43, 0.562, 0.019), (-46, 0.441, 0.019), (-196, 0.476, 0.0150)):
    p, n = F.skin_at(np.array([y]), np.array([D(g)]), o)
    F.add("stud", "torso", "Gold", *dome(p[0], n[0], 0.0110, 0.0080, 12, 3))
lean = unit(v3(-0.26, 0.96, 0.10))
for x, y, cell in ((-0.010, 0.450, 2), (0.034, 0.462, 3), (0.071, 0.476, 4)):
    g = np.linspace(-0.2, 1.4, 161)
    q = F.skin_at(np.full(161, y), g)[0]
    p, n = F.skin_at(np.array([y]), np.array([np.interp(x, q[:, 0], g)]), 0.0300)
    up = unit(lean - n[0] * (lean @ n[0]) * 0.85)
    bottle(F, "vial", "torso", tube(0.0150, 0.088), p[0] - up * 0.050, up, cell=cell, sides=12, front=n[0])
    F.spin("vial_loop", "torso", "Strap", [(0.0150, -0.0150), (0.0195, -0.0140), (0.0205, 0.0), (0.0195, 0.0140), (0.0150, 0.0150)], p[0], up, sides=12)


def flat(P, x0, x1, y0, y1):
    return np.stack([np.clip((P[..., 0] - x0) / (x1 - x0), 0.02, 0.98), np.clip((y1 - P[..., 1]) / (y1 - y0), 0.02, 0.98)], -1)


v, u = np.linspace(0, 1, 8), np.linspace(-1, 1, 11)
y = 0.396 + (0.224 - 0.396) * v
G = np.array([np.stack([u * (0.068 + 0.046 * a), b - 0.004 * (1 - u ** 2) * a, 0.0985 + 0.030 * a - (0.020 + 0.010 * a) * u ** 2], -1) for a, b in zip(v, y)])
P, N = sheet(G, 0.0070, crease=60, center=(0, 0.30, 0))
F.add("apron", "dyn:tabard0", "Apron", P, N, flat(P, -0.115, 0.115, 0.220, 0.396))
for s in (1, -1):
    F.add("apron_stud", "dyn:tabard0", "Gold", *dome(np.array([0.084 * s, 0.250, 0.1115]), v3(0.35 * s, 0.10, 1), 0.0125, 0.0085, 12, 3))
    a = np.radians(np.linspace(58, 108, 8)) * s
    G = np.array([np.stack([(0.120 + 0.060 * m) * np.sin(a), 0 * a + 0.402 - 0.164 * m, (0.106 + 0.052 * m) * np.cos(a)], -1) for m in np.linspace(0, 1, 6)])
    F.cloth("flap", "tasset", "Apron", G, 0.008, 75, (0, 0.32, 0), side=TAG[s])
    # Bow behind: two loops and two tails.
    e, k = np.linspace(0, 1, 7), np.linspace(-1, 1, 7)
    G = np.array([np.stack([0 * k + s * (0.006 + 0.062 * a), 0.405 + 0.006 * a + k * (0.011 + 0.017 * a ** 0.7) * (1 - 0.35 * a ** 6), -0.114 - 0.016 * np.sin(np.pi * min(a * 1.15, 1)) * (1 - 0.75 * k ** 2) - 0.004 * (1 - k ** 2)], -1) for a in e])
    F.cloth("bow", "robe", "Apron", G, 0.0070, 60, (0, 0.40, 0))
    k = np.linspace(-1, 1, 5)
    G = np.array([np.stack([s * (0.006 + 0.030 * a + k * (0.013 + 0.013 * a)), 0.400 - 0.165 * a + 0.006 * s * k * a, 0 * k - 0.112 - 0.022 * a - 0.004 * (1 - k ** 2) * a], -1) for a in np.linspace(0, 1, 6)])
    F.cloth("bow_tail", "dyn:tabard1", "Apron", G, 0.0075, 60, (0, 0.32, 0))
F.add("bow_knot", "robe", "Apron", *sweep(np.array([(0, 0.421, -0.118), (0, 0.414, -0.1275), (0, 0.404, -0.130), (0, 0.394, -0.1275), (0, 0.387, -0.118)]), bar(0.030, 0.0080, 0.3), unit(np.array([(0, 1, -0.4), (0, 0.6, -1), (0, 0, -1), (0, -0.6, -1), (0, -1, -0.4)], float)), crease=50))
pouch(F, "pouch", "tasset", v3(-0.122, 0.352, -0.040), v3(-1, 0.10, -0.25), size=(0.036, 0.040, 0.026), mat="Strap", side="r")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = (F.j(b + t) for b in ("uarm_", "farm_", "hand_"))
    fa = unit(wr - el)
    F.arm(s, "Coat", r=(0.050, 0.048, 0.044, 0.044), wrinkles=0.0036, tris=560, to=0.42)
    F.spin("sleeve_cuff", "farm", "Coat", [(0.040, 0.002), (0.0570, 0.002), (0.0620, 0.010), (0.0660, 0.070), (0.0660, 0.086)], el, fa, sides=22, side=t)
    F.spin("cuff_rim", "farm", "Gold", [(0.0635, 0.079), (0.0695, 0.081), (0.0708, 0.089), (0.0675, 0.096), (0.0615, 0.0955), (0.0585, 0.088)], el, fa, sides=22, side=t)
    F.spin("cuff_inside", "farm", "Dark", [(0.0605, 0.090), (0.0530, 0.066), (0.0300, 0.060)], el, fa, sides=16, side=t)
    F.spin("wrist", "farm", "Skin", [(0.0310, 0.050), (0.0290, 0.092), (0.0270, 0.138)], el, fa, sides=14, crease=80, side=t)
open_hand(F, -1, "Skin", 1.18, tris=980, tint=(0.70, 0.72, 0.60))
F.fist(1, "Skin", 1.16, grip=0.0175, tris=900, uv=0.004, tint=(0.70, 0.72, 0.60))
W, M = F.bones["weapon"][1], F.bones["shield"][1]
bottle(F, "flask", "weapon", round_flask(0.052), F.wp((0, 0.014, 0.036)), W[:, 1], cell=0, sides=18, front=-W[:, 0])
bottle(F, "red_flask", "shield", cone_flask(0.058, high=2.95), F.sp((0, -0.126, 0)), M[:, 1], cell=1, sides=18, front=M[:, 2])

# ---------------------------------------------------------------- legs
F.trousers("Coat", hip_r=(0.100, 0.062, 0.088), r=(0.054, 0.058, 0.064, 0.050), folds=0.0030, tris=900, puff=0.0, to=0.40)
for s in (1, -1):
    F.leg_ring("breeches", s, "Coat", ((0.058, 0.268), (0.0710, 0.246), (0.0800, 0.216), (0.0780, 0.196), (0.0600, 0.164), (0.0480, 0.152)), count=22)
    F.stomper(s, size=(0.80, 0.88, 0.80), mat="Boot", toe="Boot", sole="Boot", rivets=(), tint=(1.0, 0.82), tris=560, strap=False, top=0.104)
    F.leg_ring("boot_cuff", s, "Boot", ((0.044, 0.164), (0.0620, 0.162), (0.0660, 0.156), (0.0660, 0.116), (0.0620, 0.110), (0.0480, 0.110)), count=22)
plain(F, "Skin", (0.004, 0.004))
plain(F, "Apron", (0.02, 0.96))
F.save()
