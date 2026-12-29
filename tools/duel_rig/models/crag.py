"""Crag: huge berserker with a black topknot and beard, scars and a red stripe over the left eye, studded leather, fur mantle, red cape and sash, double-bladed axe."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts_orc import Orc
from parts import *
from parts_beard import Beard, Traced
from parts_man import man
from parts_props import *
from parts_tufts import fur_cuff, tufts

SKELETON = {
    "hip": (0.094, 0.570, 0.000), "knee": (0.118, 0.330, 0.008), "ankle": (0.152, 0.130, -0.010),
    "shoulder": (0.186, 0.842, -0.014), "neck": (0, 1.012, -0.022), "waist": 0.640,
    "elbow": (0.258, 0.700, -0.030), "hand": (0.306, 0.530, 0.014),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.330, 0.140), "base": (0.090, 0.130)},
    "cape": [(0.150, 0.850, -0.110), (0.200, 0.560, -0.150), (0.285, 0.190, -0.140)],
    "chains": {"tabard0": ("hips", 4, [(0.020, 0.615, 0.150), (0.020, 0.48, 0.172), (0.020, 0.310, 0.180)])},
}
F = Orc("crag", SKELETON, {
    "Skin": painted("crag_face.png", 0.62, faces=4), "Hair": painted("crag_hair.png", 0.50, 0.06), "Fur": painted("crag_fur.png", 0.85, 0.05),
    "Leather": matte("#3f2822", 0.62), "Edge": matte("#6b4130", 0.60), "Red": matte("#a8161f", 0.78), "Cloak": matte("#9c121c", 0.82), "Trousers": matte("#2b201f", 0.84),
    "Boot": matte("#4e2f23", 0.62), "Sole": matte("#2c2526", 0.70), "Steel": metal("#a9a6b2", 0.32, 0.75), "Toe": metal("#6f6d77", 0.46, 0.55), "Blade": metal("#d9d7e2", 0.20), "Dark": metal("#3a383d", 0.46, 0.35), "Wood": matte("#7a4326", 0.62),
    "Ivory": matte("#e8d8b4", 0.45), "Band": matte("#b8702c", 0.60), "Cord": matte("#2a1f1e", 0.7),
})
# ---------------------------------------------------------------- head
FACE = ((0.7730, 0.0200), (0.7780, 0.0340), (0.7900, 0.0510), (0.8000, 0.0590), (0.8200, 0.0670), (0.8400, 0.0690), (0.8600, 0.0700), (0.8800, 0.0705), (0.9000, 0.0700), (0.9200, 0.0660), (0.9400, 0.0580))
H = F.head(scale=0.83, **man(FACE, width=0.84, ear=1.20, ear_low=0.010, socket=1.7, soft=0.45, neck=(0.070, 0.066), nose={"y": 0.8530, "z": 0.1080, "tip": 0.0086, "bridge": 0.0068, "wing": 0.0084, "wing_x": 0.0130}))
drawn_face(H, "crag_face.png", "faces_crag.png", marks=(202, 420, 581), outline=FACE,
           hide=[[(0.0640 * s, 0.960), (0.0640 * s, 0.770), (0.090 * s, 0.770), (0.090 * s, 0.960)] for s in (1, -1)] + [[(-0.07, 0.9430), (-0.02, 0.9420), (0.0, 0.9330), (0.02, 0.9420), (0.07, 0.9430), (0.07, 0.97), (-0.07, 0.97)]],
           keep=[[(0.0225, 0.934), (0.040, 0.934), (0.046, 0.900), (0.057, 0.860), (0.054, 0.812), (0.046, 0.812), (0.034, 0.868), (0.027, 0.905)], [(-0.052, 0.930), (-0.046, 0.937), (-0.024, 0.937), (-0.026, 0.922), (-0.040, 0.900), (-0.048, 0.900)],
                 [(-0.062, 0.862), (-0.050, 0.870), (-0.032, 0.868), (-0.046, 0.840), (-0.054, 0.814), (-0.058, 0.828)], [(-0.050, 0.914), (-0.050, 0.922), (0.026, 0.922), (0.026, 0.914)]])


# The skull below hair that is combed back tightly: flat on top, narrower at the crown and behind.
skull = H.field


def tight(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    t = np.maximum(0, (y - 0.935) / 0.035)
    return skull(np.stack([x * (1 + 0.09 * smoothstep(0.915, 0.950, y)), y + 0.042 * t ** 2, np.where((z < -0.02) & (y > 0.80), -0.02 + (z + 0.02) * (1 + 0.10 * smoothstep(0.82, 0.86, y)), z)], -1))


H.field = tight
MID = v3(0, 0.900, -0.018)


def snap(x, y, z, h):
    """The point of the skull in the direction of (x, height, forward), h above it; all in centimetres."""
    d = unit(v3(x, y, z) * 0.01 - MID)
    r = np.linspace(0.02, 0.16, 281)
    inside = tight(MID + d * r[:, None]) < 0
    return tuple((MID + d * (r[inside][-1] + h * 0.01)) * 100)


HAIRLINE = ((0, 0.9360), (0.012, 0.9415), (0.026, 0.9460), (0.044, 0.9465), (0.054, 0.9400), (0.062, 0.9250), (0.068, 0.9080))


def scalp(P):
    """Dark ground on the skull from the hairline on."""
    x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
    low = np.interp(x, *zip(*HAIRLINE)) + 0.0010
    k = np.maximum(smoothstep(low, low + 0.004, y), smoothstep(0.030, 0.022, z) * smoothstep(0.895, 0.905, y))
    return 1 - k[..., None] * (1 - v3(0.17, 0.11, 0.09))


H.build(1900, hide=lambda c: (c[:, 1] > 0.957) | (c[:, 1] < 0.790) & (c[:, 2] > 0.030) | (c[:, 2] < -0.050) & (c[:, 1] > 0.82), tint=scalp)
D1, D2 = ("#1a0e0a", "#452b20", "#8a6047", "#5a3a2b"), ("#160c09", "#3b251c", "#785340", "#4e3326")
ribbons(F.picture("crag_hair.png"), [D1, D2, D1, D2, ("#1d110c", "#4c3024", "#946a50", "#62402f"), D1, D2, ("#180e0a", "#2c1b14", "#4a3025", "#38231a")], dark=0.40, shine=0.6)


def ground(p):
    a = np.degrees(np.abs(np.arctan2(p[..., 0], p[..., 2] + 0.018)))
    low = np.where(p[..., 2] > 0.035, np.interp(np.sqrt(p[..., 0] ** 2 + 4e-6), *zip(*HAIRLINE)), np.interp(a, (50, 66, 84, 100, 130, 180), (0.935, 0.912, 0.898, 0.870, 0.815, 0.800)))
    return common(tight(p) - 0.0040, low - p[..., 1], 0.003)


P, N = field_mesh(ground, v3(-0.10, 0.79, -0.14), v3(0.10, 0.99, 0.11), 0.0042, 500)
H.add("hair_cap", "Hair", P, N, np.full(P.shape[:2] + (2,), (0.19, 0.42)), np.full(P.shape, 0.95), ao=0.8)
KNOT = v3(0, 97.8, -3.7)
T = Traced(H, seed=3)
K = dict(point=1.5, root=.70, belly=.45, steps=9, h=.40)
# Back of the head: three layers that fall from the knot, tips turned out.
for y0, y1, z0, xs, w in ((87.5, 78.8, -9.6, (-5.0, -1.8, 1.8, 5.0), 2.1), (92.0, 82.6, -10.6, (-6.2, -3.3, 0, 3.3, 6.2), 2.2), (96.4, 87.0, -8.6, (-6.0, -3.2, 0.2, 3.2, 6.0), 2.4)):
    for x in xs:
        up = [(x * .30, 97.6, -5.6)] if y0 > 95 else []
        q = [snap(x * .9, y0, z0, .5), snap(x, (y0 * 2 + y1) / 3, -11, .6), snap(x * 1.08, (y0 + y1 * 2) / 3, -11, .9)]
        T.lock(up + q + [(x * 1.18, y1, q[-1][2] - 1.0)], w, **K)
S = dict(both=True, shift=1, **{**K, "point": 1.25, "belly": .55, "steps": 8, "h": .45})
# Swept back over the ears, hooked tips.
for way, tip, w, strip in (([(8.0, 86.0, -4.6), (8.6, 82.6, -5.8), (8.9, 80.4, -6.6)], (10.4, 80.3, -7.4), 1.55, 1), ([(8.2, 89.4, -2.4), (8.9, 86.2, -5.0), (9.0, 83.2, -6.0)], (11.0, 83.5, -7.2), 1.75, 0),
                           ([(6.9, 90.2, 3.8), (8.2, 89.8, -1.0), (8.8, 88.0, -4.2), (9.0, 86.0, -5.6)], (11.0, 86.9, -7.0), 1.75, 4), ([(6.4, 91.8, 4.9), (7.6, 92.0, .6), (8.2, 91.2, -3.0), (8.6, 89.7, -5.0)], (10.2, 91.3, -6.4), 1.80, 1),
                           ([(6.2, 93.0, 5.4), (7.0, 94.2, 1.4), (7.2, 94.0, -3.0), (7.4, 92.6, -5.6)], (8.8, 93.8, -7.4), 1.80, 0)):
    T.lock([snap(*q, .10 if i == 0 else .35) for i, q in enumerate(way)] + [tip], w, strip=strip, **{**S, "root": .34, "belly": .42})
# Combed back from the forehead and drawn together in the knot: blunt roots that come out of the skin along the hairline.
C = dict(point=2.2, root=.50, belly=.24, steps=8, h=.36, flat=.6)
for x, y, z, w, strip in ((5.75, 94.0, 6.0, 1.15, 3), (4.75, 94.75, 7.2, 1.10, 0), (3.5, 94.9, 8.3, 1.10, 1), (2.25, 94.65, 8.9, 1.05, 4), (1.10, 94.2, 9.3, 1.00, 0)):
    q = [snap(x + (KNOT[0] - x) * t, y + (KNOT[1] - y) * t ** .8, z + (KNOT[2] - z) * t, h) for t, h in ((.05, -.10), (.16, .42), (.38, .62), (.66, .88))]
    T.lock(q + [(x * .30, 98.2, -1.6), (x * .18, 99.0, -4.2)], w, strip=strip, both=True, shift=1, **C)
T.lock([snap(0, 93.9, 9.3, -.10), snap(0, 95.0, 8.4, .42), snap(0, 96.4, 6.0, .68), snap(0, 97.4, 2.4, .85), (0, 98.3, -1.4), (0, 99.0, -4.2)], 1.05, strip=4, **C)
T.lock([snap(6.9, 91.2, 3.4, .0), snap(7.2, 88.6, 3.2, .3), snap(7.2, 85.8, 3.4, .5), (7.7, 83.4, 3.9), (8.0, 81.0, 4.0)], 1.05, strip=1, both=True, shift=1, point=1.6, root=.45, belly=.40, steps=8, h=.45)
T.done(hide=False)
# Topknot: tips fall to his right, one stands on his left.
Q = dict(root=.62, belly=.36, point=1.3, steps=12, h=.75)
for q, w, strip in (([(1.0, 98.6, -4.0), (3.0, 101.4, -4.6), (3.7, 103.4, -5.0), (1.9, 105.0, -5.2)], 1.35, 1), ([(-.8, 98.8, -5.6), (-1.6, 103.4, -8.4), (-3.6, 104.2, -11.6), (-6.4, 101.2, -13.6)], 1.7, 0), ([(.6, 98.8, -5.6), (1.2, 103.2, -8.8), (.2, 103.6, -12.2), (-1.6, 100.0, -14.6)], 1.7, 2),
                    ([(-1.2, 98.6, -2.8), (-4.2, 101.0, -2.2), (-7.6, 99.8, -2.6), (-9.1, 95.6, -3.2)], 1.45, 3), ([(-.8, 98.8, -3.0), (-3.6, 102.6, -2.2), (-7.4, 102.4, -2.8), (-9.9, 99.0, -3.4)], 1.75, 4), ([(.4, 98.8, -3.4), (.8, 103.4, -2.8), (-2.6, 105.4, -3.4), (-6.8, 104.6, -4.0)], 2.05, 0)):
    T.lock(q, w, strip=strip, center=(0, 0.985, -0.040), **Q)
T.done("topknot", hide=False)
UPK = unit(v3(0, 0.88, -0.47))
for k, r in ((-0.0010, 0.0330), (0.0080, 0.0310)):
    turned_piece(F, "hair_band", "head", "Band", [(0.0225, -0.0050), (r, -0.0038), (r + 0.0012, 0.0), (r, 0.0038), (0.0225, 0.0050)], H.place(KNOT * 0.01 + UPK * k), UPK, 18)

B = Beard(H, rows=((0.738, 0.010, 0.082), (0.748, 0.034, 0.092), (0.768, 0.060, 0.099), (0.795, 0.077, 0.096), (0.820, 0.078, 0.088), (0.845, 0.0745, 0.080), (0.870, 0.0715, 0.070)), top=((0.0, 0.8440), (0.030, 0.842), (0.048, 0.828), (0.060, 0.838), (0.068, 0.868)), z=0.006)
B.ground(mouth=(0.038, 0.0250, 0.8140), uv=(0.19, 0.42), tint=0.75)
K = dict(both=True, steps=7, point=1.3, root=.55, belly=.40, h=.60)
B.lock([(3.0, 79.0, .0), (3.4, 77.0, .6), (2.9, 75.2, .7), (2.0, 73.8, .4)], 1.60, strip=3, strips2=0, **K)
B.lock([(5.0, 80.4, .0), (5.8, 77.8, .6), (5.6, 75.8, .7), (4.6, 74.2, .3)], 1.75, strip=1, strips2=3, **K)
B.lock([(6.0, 82.0, .0), (7.0, 79.4, .6), (7.2, 77.4, .7), (6.8, 75.6, .3)], 1.60, strip=2, strips2=1, **K)
B.lock([(6.6, 84.4, .0, 4.8), (7.4, 82.0, .5), (7.9, 79.8, .6), (8.1, 78.0, .3, 3.2)], 1.45, strip=0, strips2=1, **K)
B.lock([(1.6, 79.0, .1), (2.0, 77.2, 1.1), (1.7, 75.4, 1.2), (.9, 73.6, .6)], 1.30, strip=0, strips2=2, **K)
B.lock([(4.2, 79.4, .1), (4.6, 77.6, 1.1), (4.1, 76.0, 1.1), (3.2, 74.6, .8)], 1.15, strip=4, strips2=1, **K)
B.lock([(0, 80.6, .1), (0, 78.4, 1.3), (0, 76.0, 1.4), (0, 73.0, .4)], 1.35, strip=4, steps=8, point=1.4, root=.50, h=.6)
B.done()
M = Traced(H, seed=2)
W = dict(both=True, belly=.36, point=1.7, flat=.8, h=.62)
M.lock([(.3, 83.4, 9.8), (2.0, 83.1, 9.6), (3.6, 82.0, 8.8), (4.6, 80.4, 8.1), (5.0, 78.8, 7.9)], .70, strip=2, steps=9, root=.75, normals=(.35, .1, 1), **W)
M.lock([(-.1, 84.0, 9.9), (1.9, 83.9, 9.8), (3.9, 82.8, 8.7), (5.2, 81.0, 7.8), (5.7, 79.0, 7.6)], .95, strip=1, shift=2, steps=10, root=.62, normals=(.4, .1, 1), **W)
M.done("moustache", hide=False)

# ---------------------------------------------------------------- trunk
F.trunk([(0.540, 0.134, 0.124, 0.112), (0.640, 0.132, 0.124, 0.112), (0.710, 0.138, 0.130, 0.116), (0.780, 0.150, 0.136, 0.120), (0.845, 0.146, 0.114, 0.116), (0.895, 0.108, 0.088, 0.096), (0.935, 0.078, 0.070, 0.074)])
F.cuirass(0.600, 0.930, "Leather", rows=10, count=32)


def front(x, y, off=0.0):
    t = np.radians(np.linspace(-89, 89, 179))
    P, n = F.T.on(np.array([y]), np.array([np.interp(x, F.T.at(np.full(179, y), t)[:, 0], t)]), off)
    return P[0], n[0]


def line(name, points, w, h, off, mat="Edge", count=9):
    q = even(np.array([(b, c, 0) for b, c in points], float), np.linspace(0, 1, count))
    P, n = (np.array(z) for z in zip(*[front(x, y, off) for x, y, _ in q]))
    F.add(name, "torso", mat, *sweep(P, bar(w, h, 0.3), n, crease=42))


F.trunk_band("seam", lambda a: 0.700 + 0.00020 * np.abs(a), -95, 95, "Edge", 0.0085, 0.0045, 0.0015, 21)
F.trunk_band("seam", lambda a: 0.764 - 0.00012 * np.abs(a), -95, 95, "Edge", 0.0085, 0.0045, 0.0015, 21)
for s in (1, -1):
    line("seam", [(0.030 * s, 0.768), (0.033 * s, 0.735), (0.036 * s, 0.702)], 0.0080, 0.0045, 0.0015, count=5)
    line("seam", [(0.126 * s, 0.802), (0.090 * s, 0.784), (0.034 * s, 0.764)], 0.0080, 0.0045, 0.0015, count=7)
    line("seam", [(0.024 * s, 0.700), (0.024 * s, 0.680)], 0.0080, 0.0045, 0.0015, count=3)
    for x, y in ((0.080, 0.808), (0.080, 0.735)):
        c, n = front(x * s, y, 0.001)
        F.pyramid("stud", "torso", "Steel", c, n, 0.0150, 0.0180, 0.0120)
# Red shirt: a crossed V over the leather.
F.trunk_plate("shirt", lambda a: 0.786 + 0.0021 * np.abs(a - 12), 0.915, -58, 58, mat="Red", off=0.0050, nu=17, nv=5, region="chest", thick=0.005)
F.trunk_plate("shirt", lambda a: 0.752 + 0.0030 * np.abs(a + 14), lambda a: 0.840 + 0.0016 * np.clip(a + 14, 0, 80), -46, 56, mat="Red", off=0.0100, nu=15, nv=4, region="chest", thick=0.006)
# Necklace with three teeth.
F.trunk_band("cord", lambda a: 0.858 + 0.00050 * np.abs(a), -62, 62, "Cord", 0.0130, 0.0120, 0.0160, 21, region="chest", round_=True)
for a, ln, r in ((0, 0.068, 0.0125), (20, 0.046, 0.0100), (-20, 0.046, 0.0100)):
    c, n = (z[0] for z in F.T.on(np.array([0.858 + 0.0005 * abs(a)]), np.radians([float(a)]), 0.022))
    F.tooth("tooth", "chest", [c + v3(0, 0.004, 0), c + v3(0, -ln * 0.5, 0.006), c + v3(0, -ln, 0.001)], r)
    ring(F, "tooth_ring", "chest", "Cord", c + v3(0, -0.002, 0), v3(0, 1, 0), r * 1.08, 0.0032, 5, 12)
stand_collar(F, 0.895, 1.000, (0.106, 0.098), (0.090, 0.084), -0.020, open_=2.5, open_top=6, mat="Leather", trim=("Edge", 0.0140, 0.0060), notch=0.014, thick=0.009)
for deg in (26, -26, 70, -70):
    q = D(deg)
    n = unit(v3(math.sin(q), 0.12, math.cos(q)))
    F.pyramid("collar_stud", "chest", "Steel", v3(0.1010 * math.sin(q), 0.944, 0.0935 * math.cos(q) - 0.020) + n * 0.002, n, 0.0125, 0.0150, 0.0100)

# ---------------------------------------------------------------- sash
for i, (y, tilt, off) in enumerate(((0.676, 0.006, 0.004), (0.652, -0.005, 0.008), (0.627, 0.004, 0.005))):
    F.trunk_band("sash", lambda a, y=y, t=tilt: y + t * np.sin(np.radians(a)), -180, 180, "Red", 0.0370, 0.0150, off, 30, closed=True, round_=True)
KN = v3(0.058, 0.652, 0.142)
F.add("sash_knot", "torso", "Red", *field_mesh(lambda p: join(ball(p, KN, (0.030, 0.034, 0.020)), ball(p, KN + v3(0.004, 0.024, -0.004), (0.026, 0.020, 0.018)), 0.004) - 0.0018 * np.sin((p[..., 0] - KN[0]) * 380 + (p[..., 1] - KN[1]) * 120), KN - 0.050, KN + 0.050, 0.0055, 260))


def end(name, x0, x1, w0, w1, y0, y1, z, jag, mat="Red", region="dyn:tabard0", nv=8, thick=0.006, bow=0.006):
    """Torn end of the sash: from x0 at the belt to x1 at the hem. z: (heights, distance in front); jag: drop of the hem across it."""
    v, u = np.linspace(0, 1, nv), np.linspace(-1, 1, len(jag))
    G = np.array([np.stack([x0 + (x1 - x0) * t + u * (w0 + (w1 - w0) * t), y0 + (y1 - y0) * t - np.array(jag) * smoothstep(0.6, 1, t), np.interp(y0 + (y1 - y0) * t, *z) - 0.010 * u ** 2 + bow * np.sin(u * 4 + 5 * t) * t], -1) for t in v])
    F.cloth(name, region, mat, G, thick, 60, (0, (y0 + y1) / 2, 0))


Z = ([0.28, 0.40, 0.50, 0.58, 0.66], [0.186, 0.186, 0.176, 0.160, 0.142])
end("sash_end", 0.024, -0.016, 0.026, 0.034, 0.640, 0.372, Z, (0.000, 0.012, 0.030, 0.010, -0.010))
end("sash_end", 0.050, 0.044, 0.026, 0.038, 0.640, 0.318, (Z[0], [q + 0.010 for q in Z[1]]), (0.034, 0.010, 0.016, -0.010, -0.016))
end("sash_flap", 0.066, 0.084, 0.018, 0.022, 0.650, 0.560, ([0.52, 0.66], [0.178, 0.152]), (0.030, 0.018, 0.000), region="torso", nv=5)

# ---------------------------------------------------------------- hips: three tiers of leather
for s in (1, -1):
    for i, (y0, y1, r, off, a0) in enumerate(((0.580, 0.382, (0.138, 0.128), 0.010, 17), (0.600, 0.470, (0.136, 0.126), 0.020, 19), (0.622, 0.556, (0.134, 0.124), 0.026, 22))):
        T_ = F.tasset("flap", s, y0, lambda u, y1=y1: y1 + 0.016 * u, a0, 138, r=r, off=off, flare=0.38, nu=11, nv=4, mat="Leather", trim=("Edge", "lbr", 0.0150, 0.0060))
        nn = surface_normals(T_, (0, (y0 + y1) / 2, 0))
        for j in ((2, 5, 8) if i < 2 else ()):
            c, n = at(T_, j / 10, 0.72), nn[2, j]
            F.pyramid("flap_stud", "tasset", "Steel", c + n * 0.003, n, 0.0150, 0.0190, 0.0125, side=TAG[s])
        if i == 2:
            c, n = at(T_, 0.16, 0.55), nn[2, 2]
            F.add("flap_rivet", "tasset", "Steel", *dome(c + n * 0.002, n, 0.0060, 0.0045, 8, 2), side=TAG[s])

# ---------------------------------------------------------------- cape and fur
F.cape(mat="Cloak", width=(0.150, 0.205, 0.292), wrap=(64, 86, 100), depth=(0.055, 0.105, 0.165), z=(-0.085, -0.086, -0.092), hem=0.186, top=0.870, folds=6, fold=0.042, wave=-0.018, nu=29, nv=8)
T1, T2 = ("#5e442e", "#9a7655", "#d0ab84", "#b58f69"), ("#533b27", "#8a6849", "#c09b74", "#a6815d")
ribbons(F.picture("crag_fur.png"), [T1, T2, T1, ("#664b34", "#a4805e", "#dab792", "#c09b75"), T2, T1, T2, T1], dark=0.40, shine=0.65, at_=(0.45, 0.72))
KEYS = [(17, (0.070, 0.962, 0.074), (0.088, 0.842, 0.134)), (42, (0.094, 0.982, 0.050), (0.158, 0.806, 0.150)), (68, (0.102, 0.996, 0.010), (0.250, 0.812, 0.094)), (95, (0.104, 1.000, -0.034), (0.286, 0.832, -0.014)),
        (135, (0.078, 1.002, -0.086), (0.212, 0.800, -0.146)), (180, (0.0, 1.000, -0.108), (0.0, 0.770, -0.186))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
tufts(F, "fur", KEYS, ((0.56, 0.52, 27), (0.32, 0.54, 25), (0.08, 0.52, 22), (-0.12, 0.42, 17)), w=0.0310, thick=0.34, lean=20, longest=(180, 1.45, 24), base=0.78, steps=6, bulge=0.036, lift=0.018)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fw = unit(el - sh), v3(0, 0, 1)
    L, ot = np.linalg.norm(el - sh), unit(v3(s, 0, 0) - unit(el - sh) * (v3(s, 0, 0) @ unit(el - sh)))

    def arm(p, sh=sh, el=el, wr=wr, ua=ua, L=L, ot=ot):
        """Deltoid over biceps and triceps, each with a soft furrow between."""
        d = bone(p, sh + ua * 0.02, el + (wr - el) * 0.26, 0.058, 0.056)
        d = join(d, ball(p, sh + ua * L * 0.66 + fw * 0.026 + ot * 0.004, (0.046, 0.058, 0.046)), 0.010)
        d = join(d, ball(p, sh + ua * L * 0.60 - fw * 0.026 + ot * 0.012, (0.046, 0.066, 0.046)), 0.010)
        return join(d, ball(p, sh + ua * 0.012 + ot * 0.010, (0.078, 0.080, 0.076)), 0.007)
    P, N = field_mesh(arm, np.minimum(sh, el) - 0.10, np.maximum(sh, el) + 0.10, 0.0055, 520)
    F.add("arm", "sleeve", "Skin", P, N, np.full(P.shape[:2] + (2,), 0.004), side=t)
    V = F.vambrace(s, r=(0.075, 0.070, 0.062, 0.058), start=0.10, end=0.82, crest=0.0, notch=0.0, mat="Leather", trims=(("Edge", 0.0170, 0.0065), ("Edge", 0.0170, 0.0065)), rows=5)
    el, wr, fa, out, side = F.forearm_frame(s)
    W_ = np.concatenate([V, V[:, :1]], 1)

    def spot(deg, k):
        p = at(W_, (deg % 360) / 360, k)
        return p, unit(p - el - fa * ((p - el) @ fa))
    pts = [spot(a, 0.52) for a in np.arange(0, 360, 18)]
    F.add("cuff_line", "farm", "Edge", *sweep(np.array([p + n * 0.001 for p, n in pts]), bar(0.0130, 0.0060, 0.3), np.array([n for _, n in pts]), closed=True, crease=45), side=t)
    for k, first, h in ((0.29, 0, 0.0190), (0.76, 36, 0.0150)):
        for i in range(5):
            p, n = spot(first + 72 * i, k)
            F.pyramid("cuff_stud", "farm", "Steel", p + n * 0.001, n, h * 0.85, h, 0.0130, up=fa, side=t)
    F.fist(s, "Skin", 1.26, grip=0.0165, uv=0.004, **({} if s < 0 else {"second": True}))

# ---------------------------------------------------------------- legs
F.trousers("Trousers", hip_r=(0.126, 0.064, 0.112), r=(0.070, 0.070, 0.084, 0.072), tris=620, puff=0.014, to=0.44, folds=0.0050)
for s in (1, -1):
    t = TAG[s]
    F.boot(s, (1.46, 1.16, 1.10), toe="Toe", shaft=0.070, tris=380)
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    c = an + (kn - an) * (0.205 - an[1]) / (kn[1] - an[1])
    fur_cuff(F, "boot_fur", c, 0.262, 0.166, 0.078, 0.104, rows=((0.42, 0.62, 12), (0.06, 0.62, 11), (-0.14, 0.40, 8)), w=0.0265, thick=0.30, region="shin", side=t)
    m = rot((0, 1, 0), 7.0 * s)
    for a in (-52, -18, 18, 52):
        d = v3(math.sin(D(a)) * 0.090, 0.052, 0.074 + 0.075 * math.cos(D(a))) @ m.T + an * v3(1, 0, 1)
        F.add("toe_rivet", "foot", "Steel", *dome(d, unit(v3(math.sin(D(a)), 0.35, math.cos(D(a))) @ m.T), 0.0075, 0.0055, 8, 2), side=t)

# ---------------------------------------------------------------- double-bladed axe
F.lathe("shaft", "Wood", [(0.0185, y) for y in np.linspace(-0.410, 0.330, 7)], 12)
F.lathe("butt", "Dark", [(0.0004, -0.456), (0.0255, -0.455), (0.0275, -0.448), (0.0235, -0.412), (0.0185, -0.410)], 12)
for y in (-0.375, -0.185, 0.030):
    F.lathe("shaft_ring", "Dark", [(0.0180, y - 0.0165), (0.0232, y - 0.0150), (0.0232, y + 0.0150), (0.0180, y + 0.0165)], 14)
F.lathe("spike", "Dark", [(0.0185, 0.322), (0.0260, 0.326), (0.0230, 0.345), (0.0135, 0.375), (0.0003, 0.420)], 10, crease=25)
F.block("axe_block", "Dark", 0.136, 0.290, -0.033, 0.033, 0.0265, 0.007, chamfer=0.30)
EDGE = [(0.352, 0.100), (0.312, 0.140), (0.262, 0.163), (0.213, 0.169), (0.164, 0.163), (0.114, 0.140), (0.074, 0.100)]
INNER = [(0.3510, 0.0990), (0.303, 0.122), (0.258, 0.138), (0.213, 0.143), (0.168, 0.138), (0.123, 0.122), (0.0750, 0.0990)]
NECK = [(0.3500, 0.0980), (0.296, 0.084), (0.270, 0.031), (0.213, 0.024), (0.156, 0.031), (0.130, 0.084), (0.0760, 0.0980)]
for k in (1, -1):
    F.crescent(EDGE, INNER, NECK, thick=(0.0150, 0.0110, 0.0085, 0.0003), mats=("Dark", "Blade"), rows=19, side=k)
wx, wy = F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1]
for k in (1, -1):
    for y in (0.250, 0.176):
        F.pyramid("axe_stud", "weapon", "Steel", F.wp((0.0262 * k, y, 0.0)), wx * k, 0.0150, 0.0180, 0.0110, up=wy)
F.save()
