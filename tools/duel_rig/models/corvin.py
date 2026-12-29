"""Corvin, the thief: red hood slipped to one side, black spikes with a rose streak, teal scarf, dark coat with gold edges, two curved daggers."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_curls import Curls
from parts_layers import fold_layer
from parts_man import man
from parts_props import *
from parts_shroud import loft

SKELETON = {
    "hip": (0.066, 0.545, 0.000), "knee": (0.088, 0.322, 0.008), "ankle": (0.124, 0.122, -0.010),
    "shoulder": (0.122, 0.745, -0.012), "neck": (0, 0.873, -0.030), "waist": 0.626,
    "elbow": (0.176, 0.626, -0.024), "hand": (0.248, 0.468, 0.022),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.295, -0.020), "base": (0.055, 0.020)},
    "weapon_l": {"hand": "l", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.295, -0.020), "base": (0.055, 0.020)},
}
F = Fighter("corvin", SKELETON, {
    "Skin": painted("corvin_face.png", 0.62, faces=4), "Hair": painted("corvin_hair.png", 0.66, 0.03),
    "Hood": matte("#93301f", 0.88), "Scarf": matte("#11676a", 0.82), "Coat": matte("#3a282a", 0.80), "Patch": matte("#d98c4e", 0.80), "Thread": matte("#e8a458", 0.7),
    "Leather": matte("#573530", 0.60), "Glove": matte("#5a342b", 0.64), "Boot": matte("#5c3a33", 0.58), "Sole": matte("#4c2f2a", 0.72),
    "Gold": GOLD, "Steel": metal("#c9c8dc", 0.24),
})
# ---------------------------------------------------------------- head
K = 0.00088  # metres of the head's space for one pixel of the first drawn face, whose nose stands in column 210, the pupils in row 419
P_ = lambda *q: [((u - 210) * K, 0.879 - (v - 419) * K) for u, v in q]
FACE = ((0.7760, 0.0050), (0.7813, 0.0125), (0.7900, 0.0235), (0.7990, 0.0355), (0.8077, 0.0460), (0.8165, 0.0545), (0.8253, 0.0615), (0.8430, 0.0695), (0.8605, 0.0745), (0.8780, 0.0765), (0.8960, 0.0770), (0.9130, 0.0765), (0.9400, 0.0720))


def build_face():
    """Skin, ears and neck with the four drawn faces."""
    H = F.head(scale=0.87, **man(FACE, width=0.86, ear=1.02, ear_low=0.006, socket=1.1, soft=0.80, under=0.72, neck=(0.044, 0.040), nose={"y": 0.8440, "z": 0.1040, "tip": 0.0050, "bridge": 0.0036, "wing": 0.0036, "wing_x": 0.0068}))
    # Where the drawn hair covers each of the four faces; the brows stay.
    SIDES = [P_((100, 380), (146, 380), (134, 400), (128, 420), (132, 445), (144, 475), (100, 475)), P_((290, 360), (299, 385), (296, 445), (320, 445), (320, 360))]
    LOCK = P_((198, 400), (224, 400), (222, 452), (212, 440))
    HAIR = {"normal": [P_((120, 300), (300, 300), (300, 368), (284, 372), (222, 402), (206, 412), (198, 412), (150, 378), (120, 372)), LOCK, *SIDES],
            "effort": [P_((120, 300), (300, 300), (300, 360), (282, 364), (222, 404), (206, 416), (198, 412), (160, 378), (140, 388), (120, 390)), LOCK, *SIDES],
            "hurt": [P_((120, 300), (300, 300), (300, 360), (285, 360), (236, 358), (229, 366), (225, 396), (212, 428), (203, 412), (188, 384), (184, 368), (160, 378), (136, 396), (120, 398)), P_((100, 396), (134, 396), (128, 420), (132, 445), (144, 475), (100, 475)), P_((296, 360), (298, 445), (320, 445), (320, 360))],
            "closed": [P_((120, 300), (300, 300), (300, 366), (284, 366), (230, 385), (227, 404), (221, 446), (212, 440), (200, 415), (188, 398), (184, 380), (160, 368), (145, 382), (120, 390)), P_((100, 390), (134, 398), (128, 414), (128, 440), (144, 475), (100, 475)), P_((297, 360), (298, 445), (320, 445), (320, 360))]}
    drawn_face(H, "corvin_face.png", "faces_corvin.png", marks=(210, 419, 536), outline=FACE, rose=0.25,
               hide=HAIR,
               keep=[P_((140, 442), (170, 440), (170, 454), (140, 454)), P_((250, 442), (284, 438), (284, 452), (250, 454))])
    H.build(2700, hide=lambda c: (c[:, 1] > 0.962) | (c[:, 2] < -0.040) & (c[:, 1] > 0.83))
    return H


# ---------------------------------------------------------------- hair: every spike traced from the first drawn face, its depth from the side view
def build_hair(H):
    B1, B2, B3, SH = ("#0b0709", "#20171a", "#48393f", "#1a1215"), ("#0a0608", "#1b1316", "#463840", "#171013"), ("#0c080a", "#261b1f", "#54434a", "#241a1e"), ("#1d1416", "#33272a", "#4a3a3c", "#2c2123")
    ROSE = "#b8837a"
    ribbons(F.picture("corvin_hair.png"), [B1, B2, B3, B1, B2, B3, (ROSE,) * 4, SH], shine=0.55, dark=0.55)
    H.hair_cap(radii=(0.101, 0.110, 0.110), cut=(0.9450, 0.030, 0.62, 0.78), uv=(0.94, 0.45))
    C = Curls(H, seed=5, pixel=K, middle=210, eyes=413.3)
    SPIKE = dict(root=0.70, belly=0.40, point=1.35, steps=11, sides=6)
    # The fan to his right, from the top down. The tips stay behind the eye, so that it is free when the duel looks at this side.
    C.front([(225, 232, -.010), (180, 200, .040), (118, 192, .095), (62, 212, .135), (31, 250, .150)], .0205, lean=.3, strip=2, **SPIKE)
    C.front([(240, 250, -.010), (170, 238, .050), (100, 258, .110), (42, 300, .140), (10, 346, .150)], .0250, lean=.4, strip=5, **SPIKE)
    C.front([(235, 262, -.020), (160, 280, .030), (90, 312, .070), (45, 362, .080), (28, 415, .070)], .0270, lean=.6, strip=0, **SPIKE)
    C.front([(230, 270, -.030), (150, 300, .000), (92, 345, .020), (68, 398, .010), (77, 452, -.006)], .0270, lean=.9, strip=3, **SPIKE)
    C.front([(225, 290, .020), (155, 325, .058), (120, 370, .058), (114, 418, .046), (139, 468, .044)], .0215, lean=.7, strip=1, **SPIKE)
    # Fringe.
    C.front([(262, 262, .010), (190, 262, .082), (140, 295, .108), (103, 345, .098), (82, 400, .064)], .0290, lean=.4, strip=2, **SPIKE)
    C.front([(272, 270, .020), (212, 278, .092), (170, 315, .112), (145, 360, .100), (132, 402, .078)], .0270, lean=.2, strip=0, **SPIKE)
    C.front([(280, 282, .030), (235, 296, .098), (205, 340, .114), (197, 392, .117), (219, 445, .112)], .0190, strip=4, **SPIKE)
    C.front([(288, 286, .030), (262, 302, .090), (242, 335, .106), (230, 370, .108), (224, 405, .103)], .0160, strip=2, **SPIKE)
    C.front([(292, 290, .030), (276, 306, .078), (262, 326, .088), (253, 352, .092)], .0170, lean=-.3, strip=1, **SPIKE)
    # His right temple below the fan, down to the ear.
    for way, w, strip in (([(-.058, 1.000, .002), (-.090, .962, .010), (-.097, .912, .006), (-.091, .862, .000)], .0260, 1), ([(-.050, .998, .044), (-.082, .960, .046), (-.089, .918, .038), (-.084, .882, .030)], .0215, 4)):
        C.add([v3(*p) for p in way], w, w * .45, strip=strip, center=(0, .915, -.018), steps=9, root=.8, belly=.45, point=1.6)
    top = list(C.items)
    # Under the edge of the hood, so that no gap opens between hood and fan.
    for x, w in ((-.066, .030), (-.030, .030), (.010, .030)):
        C.add([v3(x * .8, 1.030, -.050), v3(x, 1.036, -.010), v3(x * 1.15, 1.012, .040), v3(x * 1.3, .975, .064)], w, w * .5, strip=0, center=(0, .915, -.018), steps=7, root=.9, belly=.5, point=2.0, open_=True)
    C.done()
    # The rose zigzag is dyed into the hair: its outline from the drawing, laid on whatever spike is there.
    cell = 0.0012
    gx, gy = np.arange(-0.13, 0.05, cell), np.arange(0.93, 1.05, cell)
    deep = np.full((len(gy), len(gx)), -1.0)
    bary = np.array([(i / 14, j / 14) for i in range(15) for j in range(15 - i)])
    for Q in (t[0] for t in top):
        S = (Q[:, None, 0] + bary[None, :, :1] * (Q[:, None, 1] - Q[:, None, 0]) + bary[None, :, 1:] * (Q[:, None, 2] - Q[:, None, 0])).reshape(-1, 3)
        ix, iy = np.rint((S[:, 0] - gx[0]) / cell).astype(int), np.rint((S[:, 1] - gy[0]) / cell).astype(int)
        ok = (ix >= 0) & (ix < len(gx)) & (iy >= 0) & (iy < len(gy))
        np.maximum.at(deep, (iy[ok], ix[ok]), S[ok, 2])
    for _ in range(3):  # neighbours fill the last gaps and lift it over the edges
        deep = np.max([np.roll(deep, (i, j), (0, 1)) for i in (-1, 0, 1) for j in (-1, 0, 1)], 0)
    for _ in range(4):
        deep = np.mean([np.roll(deep, (i, j), (0, 1)) for i in (-1, 0, 1) for j in (-1, 0, 1)], 0)
    BOLT = np.array(P_((173, 252), (140, 272), (122, 297), (103, 328), (134, 306), (182, 287), (165, 327), (203, 303), (240, 273), (198, 287), (216, 261), (157, 280)))
    tris = [(0, 1, 11), (1, 2, 11), (2, 3, 4), (2, 4, 11), (4, 5, 11), (5, 9, 11), (9, 10, 11), (5, 6, 7), (5, 7, 9), (7, 8, 9)]
    T = BOLT[np.array(tris)]
    for _ in range(2):
        m = (T + np.roll(T, -1, 1)) / 2
        T = np.concatenate([np.stack([T[:, 0], m[:, 0], m[:, 2]], 1), np.stack([m[:, 0], T[:, 1], m[:, 1]], 1), np.stack([m[:, 2], m[:, 1], T[:, 2]], 1), m])
    ix, iy = np.rint((T[..., 0] - gx[0]) / cell).astype(int), np.rint((T[..., 1] - gy[0]) / cell).astype(int)
    T = np.concatenate([T, (deep[iy, ix] + 0.0012)[..., None]], -1)
    flip = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 2] < 0
    T[flip] = T[flip][:, ::-1]
    H.add("streak", "Hair", T, corner_normals(T, 85), np.broadcast_to([6.5 / 8, 0.45], T.shape[:2] + (2,)), ao=0.2)
    # Shaven temple on his left with its pointed end before the ear: (forward, height) of its outline from the side view.
    SHAVEN = np.array([(0.040, 1.000), (0.042, 0.951), (0.041, 0.927), (0.027, 0.911), (0.022, 0.869), (0.008, 0.857), (0.000, 0.876), (-0.012, 0.899), (-0.090, 0.899), (-0.090, 1.000)])

    def temple(p):
        q = p[..., [2, 1]]
        a, e = SHAVEN, np.roll(SHAVEN, -1, 0) - SHAVEN
        w = q[..., None, :] - a
        d = np.linalg.norm(w - e * np.clip((w * e).sum(-1) / (e * e).sum(-1), 0, 1)[..., None], axis=-1).min(-1)
        c = np.roll(a, -1, 0)
        cross = ((a[:, 1] > q[..., None, 1]) != (c[:, 1] > q[..., None, 1])) & (q[..., None, 0] < a[:, 0] + (q[..., None, 1] - a[:, 1]) * (c[:, 0] - a[:, 0]) / (c[:, 1] - a[:, 1] + 1e-12))
        d = np.where(cross.sum(-1) % 2 == 1, -d, d)
        s = H.field(p)
        return np.maximum(np.maximum(s - 0.0024, -s - 0.004), np.maximum(d, 0.030 - p[..., 0]))

    P, N = field_mesh(temple, (0.025, 0.850, -0.095), (0.110, 1.005, 0.060), 0.0026, 520)
    H.add("temple", "Hair", P, N, np.stack([7.15 / 8 + 0.35 * (P[..., 2] + 0.09), 0.25 + 3.0 * (0.98 - P[..., 1])], -1).clip([7.05 / 8, 0.02], [7.95 / 8, 0.98]), ao=0.3)


# ---------------------------------------------------------------- hood
class Hood(LooseHood):
    """Close hood after the drawn outline: rows of (height, half width, front, back) from the front, side and back view."""

    ROWS = ((0.735, 0.078, 0.030, -0.150), (0.762, 0.104, 0.000, -0.196), (0.793, 0.146, -0.028, -0.218), (0.812, 0.147, -0.033, -0.216), (0.845, 0.137, -0.022, -0.203), (0.879, 0.127, -0.006, -0.188), (0.920, 0.123, 0.010, -0.186), (0.955, 0.124, 0.030, -0.187),
            (0.993, 0.121, 0.052, -0.183), (1.020, 0.113, 0.058, -0.174))
    CROWN = ((0, 1.000, -0.058), (0.119, 0.100, 0.120))
    PEAK = (((0.045, 1.000, -0.105), 0.072), ((0.088, 0.975, -0.182), 0.046), ((0.112, 0.925, -0.228), 0.024), ((0.120, 0.872, -0.250), 0.004))

    def __init__(self, H, mat, edge, thick=0.009):
        self.H, self.mat, self.c, self.low = H, mat, v3(0, 0.945, -0.060), 0.738
        body = loft(self.ROWS, 2.0)
        y, e = np.array(sorted(edge), float).T

        def shape(p, grow=0.0):
            d = join(body(p, grow), ball(p, self.CROWN[0], np.array(self.CROWN[1]) + grow), 0.022)
            back = smoothstep(-0.06, -0.12, p[..., 2])
            x = np.abs(p[..., 0])
            # Two folds that hang in a V behind, and the angular bag at the bottom.
            for low, rise, depth in ((0.896, 0.72, 0.0030), (0.823, 0.80, 0.0025)):
                h = p[..., 1] - (low + rise * x)
                d = d + depth * back * smoothstep(0.006, -0.006, h) * smoothstep(-0.060, -0.012, h)
            for (a, ra), (b, rb) in zip(self.PEAK, self.PEAK[1:]):
                d = join(d, bone(p, a, b, ra + grow, max(rb + grow, 0.002)), 0.030)
            return d

        def f(p):
            d = np.maximum(shape(p), -shape(p, -thick))
            # On his right the fan of hair pushes the edge back.
            line = np.interp(p[..., 1], y, e) + 0.18 * np.minimum(p[..., 0], 0) * smoothstep(0.975, 1.030, p[..., 1])
            return np.maximum(common(d, p[..., 2] - line, 0.004), self.low - p[..., 1])
        self.shape, self.f = shape, f

    def tone(self, P):
        x, y, back = np.abs(P[..., 0]), P[..., 1], smoothstep(-0.05, -0.12, P[..., 2])
        t = np.ones(y.shape)
        for low, rise, k in ((0.896, 0.72, 0.26), (0.823, 0.80, 0.16)):
            h = y - (low + rise * x)
            t = t * (1 - k * back * smoothstep(0.003, -0.003, h) * smoothstep(-0.085, -0.030, h))
        under = 0.800 - 0.036 * smoothstep(0.09, 0.0, x) * back - y
        return t * (1 - 0.42 * smoothstep(-0.003, 0.006, under))

    def build(self, tris=3400, tint=(0.34, 0.27, 0.27)):
        P, N = field_mesh(self.f, (-0.175, self.low - 0.01, -0.275), (0.175, 1.115, 0.080), 0.0046, tris)
        inside = self.shape(P) < -0.0045
        self.H.add("hood", self.mat, P, N, col=np.where(inside[..., None], np.array(tint), self.tone(P)[..., None]), ao=0.8)


def build_hood(H):
    """Raised hood with patch, stitches and the strap with the lock picks."""
    hood = Hood(H, "Hood", edge=[(1.110, .052), (1.082, .048), (1.030, .028), (0.993, .008), (0.9235, -.028), (0.868, -.045), (0.812, -.052), (0.784, -.038), (0.735, .010)])
    hood.build()
    top = hood.spot((.066, .118, -.050), up=(0, .4, 1))
    hood.patch(top, [(-.036, -.032), (.032, -.038), (.036, .028), (-.030, .034)], "Patch")
    stitches(F, "stitch", "head", lambda x, y: tuple(H.place(q) if i == 0 else q for i, q in enumerate(top(x, y))), [(-.022, .034, 80), (.012, .032, 95), (.038, -.004, 5)], r=.0036, length=.028)
    for d in ((0.125, -.100, -.055), (-0.125, -.100, -.055)):
        at_ = hood.spot(d)
        stitches(F, "stitch", "head", lambda x, y: tuple(H.place(q) if i == 0 else q for i, q in enumerate(at_(x, y))), [(0, 0, 12), (-.012, .001, 88), (.012, .003, 96)], r=.0042, length=.042)
    # Strap with lock picks at the left temple: it begins on the hair and runs back over the hood.
    way = spline(np.array([(.066, .978, .054), (.092, .962, .016), (.117, .945, -.026), (.129, .932, -.066)]), np.linspace(0, 1, 9))
    out = unit((way - v3(0, 0.945, -0.060)) * [1, 0.1, 1])
    for i in range(3, 9):  # behind the edge it lies on the cloth
        q, n = hood.on(unit(way[i] - hood.c)[None], 0.0045)
        way[i] = way[i] + (q[0] - way[i]) * min(1, (i - 2) / 2)
    H.add("pick_strap", "Leather", *sweep(way, bar(.036, .010, .3), out, crease=40))
    for i in (1, 7):
        H.add("strap_stud", "Gold", *dome(way[i] + out[i] * .009, out[i], .0092, .0066, 10, 2))
    for i, high in ((3, 1.12), (4, 1.0), (5, 0.92)):
        n, along = out[i], unit(way[i + 1] - way[i - 1])
        up = unit(np.cross(along, n))
        up = up if up[1] > 0 else -up
        up = unit(up - n * 0.10)
        o = way[i] + n * .013 + up * .012
        H.add("pick_foot", "Steel", *sweep(np.array([o, o + up * .024 * high]), round_profile(7) * [.0074, .0062], n, crease=40))
        r = 0.0058
        m = o + up * (.052 * high + r)
        hook = [m + (along * math.sin(t) * -1 - up * math.cos(t)) * r for t in np.radians([-20, 60, 130, 200, 260])]
        H.add("pick", "Steel", *sweep(np.array([o + up * .022 * high, o + up * .040 * high, *hook]), round_profile(6) * .0036, n, crease=60))


H = build_face()
build_hair(H)
build_hood(H)

# ---------------------------------------------------------------- coat
F.trunk([(0.520, 0.092, 0.078, 0.080), (0.626, 0.086, 0.070, 0.076), (0.700, 0.098, 0.073, 0.082), (0.750, 0.104, 0.074, 0.080), (0.800, 0.082, 0.060, 0.068), (0.850, 0.050, 0.048, 0.050)])
F.cuirass(0.585, 0.842, "Coat")
F.trunk_band("coat_seam", 0.690, -1.5, 1.5, "Leather", 0.10, 0.003, 0.002, 3)
F.belt(0.626, w=0.042, off=0.007, size=(0.034, 0.028))
for s in (1, -1):
    p, n = F.T.on(np.array([0.626]), np.array([D(42 * s)]), 0.0145)
    F.add("belt_stud", "torso", "Gold", *dome(p[0], n[0], 0.0068, 0.0045, 9, 2))
    F.trunk_plate("lapel", lambda a: 0.710 + 0.044 * np.interp(np.abs(a), [32, 50, 78], [1, 0, 1]), 0.772, *sorted((32 * s, 78 * s)), mat="Coat", off=0.007, nu=14, nv=4, trim=("Gold", "b", 0.0100, 0.0042))
S = F.skirt("coat", 0.612, 0.482, (0.091, 0.075), (0.134, 0.100), "Coat", folds=10, fold=0.006, a0=17, a1=343, trim=("Gold", "blr", 0.0165, 0.0052), nu=41, nv=7, side_drop=-0.022, point=0.040)
F.add("coat_tab", "robe", "Leather", *sheet(S[:6, 18:20] + unit(S[:6, 18:20] * [1, 0, 1]) * 0.004, 0.004, center=(0, 0.55, 0)))
p = v3(0.086, 0.556, 0.058)
F.add("flap_stud", "robe", "Gold", *dome(p, (0.75, 0.12, 0.62), 0.0095, 0.0070, 10, 2))
stand_collar(F, 0.835, 0.882, (0.056, 0.054), (0.060, 0.058), -0.028, open_=22, mat="Coat", trim=("Gold", 0.0085, 0.0040), notch=0.006)

# ---------------------------------------------------------------- shoulder cape, scarf
G = open_mantle(F, "mantle", "Hood", (0.084, 0.076, 0.078, 0.834), (0.198, 0.106, 0.146, 0.758, 0.718, 0.630), z=-0.028, open_=(27, 42), round_=0.45, folds=7, fold=0.005, trim=None)
open_mantle(F, "mantle_fold", "Hood", (0.082, 0.074, 0.078, 0.842), (0.166, 0.098, 0.146, 0.796, 0.784, 0.732), z=-0.028, open_=(34, 54), round_=0.45, folds=5, fold=0.004, nu=33, nv=6, trim=None)
for i in (0, -1):
    p = G[5][i] + (G[5][1 if i == 0 else -2] - G[5][i]) * 0.9
    n = unit(p - v3(0, 0.74, -0.03))
    F.disc("mantle_button", "capelet", "Gold", p + n * 0.004, n, 0.0145, 0.008)
fold_layer(F, "scarf_low", "chest", "Scarf", (0.068, 0.830, 0.788, 0.812, 0.088, 0.070), (0.094, 0.812, 0.760, 0.806, 0.124, 0.090), 0.006, 0.008, 36, z=-0.020, square=1.0, front=(1.2, 1.35))
fold_layer(F, "scarf_top", "chest", "Scarf", (0.060, 0.866, 0.836, 0.850, 0.066, 0.064), (0.086, 0.846, 0.802, 0.822, 0.125, 0.088), 0.006, 0.008, 36, start=(0.052, 0.834, 0.812, 0.830, 0.052, 0.054), z=-0.020, square=1.0, front=(1.2, 1.35))
F.add("scarf_end", "chest", "Scarf", *strand(np.array([(0.004, 0.785, 0.076), (-0.006, 0.750, 0.092), (-0.024, 0.712, 0.090), (-0.044, 0.668, 0.084)]), 0.032, 0.012, np.array([0.0, 0, 1]), steps=8, belly=0.2, sharp=0.8)[:2])

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Coat", r=(0.044, 0.041, 0.037, 0.031), to=0.66)
    F.vambrace(s, r=(0.046, 0.041, 0.037, 0.039), start=0.004, crest=0.0, notch=0.0, mat="Leather", trims=(("Gold", 0.0115, 0.0045), ("Gold", 0.0165, 0.0062)))
    el, wr, fa = F.forearm_frame(s)[:3]
    L_ = np.linalg.norm(wr - el)
    for k, r in ((0.24, 0.0475), (0.44, 0.0450)):
        c = strap(F, "arm_strap", "farm", "Leather", el, wr, (el + fa * L_ * k)[1], r, w=0.027, h=0.0065, count=18, side=t)
        n = unit(v3(s * 0.75, 0, 0.55) - fa * (v3(s * 0.75, 0, 0.55) @ fa))
        F.add("arm_stud", "farm", "Gold", *dome(c + n * (r + 0.006), n, 0.0122, 0.0085, 10, 2), side=t)

# ---------------------------------------------------------------- daggers


def dagger(s):
    F.fist(s, "Glove", 0.96, grip=0.0145)
    F.grip(-0.085, 0.042, 0.0138, "Leather", pitch=0.017)
    F.ball_pommel(-0.098, 0.0190)
    bent_guard(F, 0.044, y=0.050, droop=0.020, r=0.0120)
    curved_blade(F, [(0.050, -0.028), (0.115, 0.000), (0.185, 0.006), (0.250, -0.006), (0.300, -0.030)], [0.050, 0.060, 0.053, 0.034, 0.0], thick=0.0085)


dagger(-1)
with other_hand(F, 1, (0, 0.10, 1), (0, -1, 0)):
    dagger(1)

# ---------------------------------------------------------------- legs
F.trousers("Coat", hip_r=(0.086, 0.058, 0.078), r=(0.052, 0.060, 0.056, 0.046), puff=0.003, folds=0.0020)
for s in (1, -1):
    t = TAG[s]
    hi, kn, an = F.j("thigh_" + t), F.j("shin_" + t), F.j("foot_" + t)
    c = strap(F, "thigh_strap", "leg", "Leather", hi, kn, 0.420, 0.0675, w=0.026, h=0.0065, count=20, side=t)
    F.boot_cuff(s, 0.292, 0.222, 0.063, 0.057, name="sock", mat="Leather", thick=0.007)
    F.boot_cuff(s, 0.228, 0.158, 0.081, 0.079, mat="Boot", thick=0.010)
    F.boot(s, (1.24, 1.28, 1.14), toe=None, shaft=0.030)
    m = an + (kn - an) * (0.193 - an[1]) / (kn[1] - an[1])
    n = unit(v3(s * 0.45, 0, 1))
    F.add("cuff_stud", "shin", "Gold", *dome(m + n * 0.082, n, 0.0135, 0.0085, 12, 3), side=t)
    n = unit(v3(s * 0.55, 0, 1))
    if s == 1:
        pouch(F, "pouch", "leg", c + n * 0.063 + v3(0, 0.012, 0), n, (0.040, 0.056, 0.030), side=t)
    else:
        x = unit(np.cross(UP, n))
        F.add("thigh_buckle", "leg", "Gold", *sweep(np.array([c + n * 0.0750 + x * a * 0.016 + UP * b * 0.0190 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]), bar(0.0085, 0.0065, 0.3), n, closed=True, crease=38), side=t)
F.save()
