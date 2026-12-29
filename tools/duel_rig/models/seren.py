"""Seren, the night ranger: silver-violet hair with a straight fringe, a high ponytail in waves, navy mantle and cape with silver hems under a moon clasp, recurved bow with silver horns."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import strap
from parts_fringe import core, fringe, over_skull
from parts_hair import Mane
from parts_locks import PARTED, Traced
from parts_magic import crescent
from parts_props import turned_piece
from parts_robe import collar, mantle
from parts_witch import on_grid
from parts_woman import lady

S, NECK = 0.75, v3(0, 0.912, -0.030)
LIMB = [(0.0, 0.0), (0.075, 0.003), (0.160, 0.021), (0.240, 0.000), (0.300, -0.036), (0.352, -0.073)]
SKELETON = {
    "hip": (0.064, 0.555, 0.000), "knee": (0.088, 0.348, 0.008), "ankle": (0.120, 0.102, -0.012),
    "shoulder": (0.108, 0.800, -0.012), "elbow": (0.170, 0.674, -0.022), "hand": (0.234, 0.522, 0.020),
    "neck": tuple(NECK), "waist": 0.645,
    "weapon": bow_table(LIMB, -0.077),
    "cape": [(0.084, 0.800, -0.078), (0.128, 0.580, -0.128), (0.240, 0.205, -0.160)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.632, 0.082), (0, 0.51, 0.104), (0, 0.380, 0.112)]),
               "tail0": ("head", 6, [(0.004, 1.040, -0.130), (0.010, 0.920, -0.165), (0.010, 0.790, -0.185), (0.006, 0.640, -0.180)]),
               "hair3": ("head", 5, [(0.060, 0.905, 0.045), (0.072, 0.820, 0.108), (0.068, 0.700, 0.120)]),
               "hair4": ("head", 5, [(-0.060, 0.905, 0.045), (-0.072, 0.820, 0.108), (-0.068, 0.700, 0.120)])},
}
F = Fighter("seren", SKELETON, {
    "Skin": painted("seren_face.png", 0.60, 0.17, faces=4), "Hair": painted("seren_hair.png", 0.52, 0.10),
    "Cloak": matte("#232e60", 0.82), "Tunic": matte("#212746", 0.80), "Blue": matte("#3b5a7e", 0.80), "Dark": matte("#23232f", 0.62),
    "Silver": metal("#cbc4d2", 0.34, 0.45), "Leather": matte("#7d4b2d", 0.60), "Boot": matte("#734429", 0.58), "Sole": matte("#54331f", 0.72),
    "Wood": matte("#262a4a", 0.42), "String": matte("#ece8f2", 0.7), "Fletch": matte("#5c94e2", 0.72),
})

# ---------------------------------------------------------------- head

def head(F):
    """Face, hair and everything on the head. Nothing below the neck uses anything from here; the hair chains stand in SKELETON,
    the materials Skin and Hair in the palette."""
    # Outline of the drawn face: height, half width.
    FACE = ((0.7735, 0.0090), (0.7800, 0.0190), (0.7900, 0.0340), (0.8000, 0.0475), (0.8100, 0.0565), (0.8200, 0.0632), (0.8300, 0.0678), (0.8450, 0.0725), (0.8600, 0.0755), (0.8800, 0.0780), (0.9000, 0.0785), (0.9200, 0.0765), (0.9500, 0.0700))
    H = F.head(scale=S, **lady(FACE, width=0.86, ear=1.15, ear_low=0.002, ear_turn=30, ear_from=0.082))
    drawn_face(H, "seren_face.png", "faces_seren.png", marks=(200, 394, 521), outline=FACE, gain=0.95, warm=1.12, rose=0.30, hide=[
        [(-0.10, 0.975), (-0.10, 0.9150), (-0.036, 0.9145), (-0.030, 0.9095), (0.030, 0.9095), (0.036, 0.9145), (0.10, 0.9150), (0.10, 0.975)],
        [(-0.10, 0.893), (-0.0795, 0.893), (-0.0740, 0.858), (-0.054, 0.829), (-0.10, 0.829)],
        [(0.10, 0.893), (0.0790, 0.893), (0.0740, 0.858), (0.054, 0.829), (0.10, 0.829)]],
               keep=[[(s * 0.056, 0.886), (s * 0.0805, 0.894), (s * 0.0805, 0.903), (s * 0.056, 0.900)] for s in (1, -1)])
    H.build(2200, hide=lambda c: (c[:, 1] > 0.965 - 0.30 * np.maximum(0.05 - c[:, 2], 0)) | ((c[:, 2] < -0.050) & (c[:, 1] > 0.74)))
    C1, C2 = ("#6f6490", "#a69ac6", "#e8e1f8", "#bdb1d6"), ("#645985", "#998cb9", "#dad1ee", "#b0a3cb")
    ribbons(F.picture("seren_hair.png"), [C1, C2, C1, C2, C1, C2, C1, C2], shine=0.70, dark=0.62)
    H.hair_cap(tint=0.85, uv=(0.06, 0.35), cut=(0.958, 0.070, 0.76, 0.65), radii=(0.102, 0.108, 0.110), center=(0, 0.920, -0.026))
    M = Mane(H, seed=4)
    B = lambda *q: H.local(v3(*q))  # a point of the body in the head's space
    TIE, UPW = v3(0, 1.008, -0.104), unit(v3(0, 0.66, -0.75))

    # Combed back and up to the tie, from the parting, the temples, over the ears and from the nape.
    C0 = v3(0, 0.918, -0.026)
    for az, el, w in ((180, -38, .034), (148, -36, .034), (-148, -36, .034), (120, -30, .034), (-120, -30, .034), (98, -14, .034), (-98, -14, .034), (72, -2, .034), (-72, -2, .034), (60, 16, .032), (-60, 16, .032), (46, 38, .032), (-46, 38, .032), (22, 60, .026), (-22, 60, .026), (0, 64, .022)):
        a = H.point(az, el, -.002)
        u, v = unit(a - C0), unit(TIE - C0)
        ang = math.acos(float(np.clip(u @ v, -1, 1)))
        side = unit(np.cross(UPW, v3(1, 0, 0)))
        pts = []
        for t in np.linspace(0, 1, 7):
            d = (u * math.sin((1 - t) * ang) + v * math.sin(t * ang)) / math.sin(ang)
            sk = H.point(math.degrees(math.atan2(d[0], d[2])), math.degrees(math.asin(np.clip(d[1], -1, 1))), 0.0)
            pts.append(C0 + d * (np.linalg.norm(sk - C0) + 0.009 * math.sin(math.pi * min(1, 0.15 + t)) + 0.003 * t))
        M.raw(pts, w * 1.10, w * 0.36, steps=9, sides=5, root=0.85, belly=0.40, point=4.0, normals=unit(np.array([spline(np.array(pts), [q])[0] for q in np.linspace(0, 1, 9)]) - C0))

    # The fringe: broad strands from the parting that end straight above the brows.
    fringe(H, (0.0, 1.020, .008), [(-.0680, .9142, .0165, 0), (-.0385, .9120, .0148, 1), (-.0080, .9100, .0172, 2), (.0235, .9115, .0160, 3), (.0500, .9132, .0120, 0), (.0725, .9145, .0120, 1)], bulge=0.0042, notch=0.15)
    F1 = dict(steps=14, sides=5, root=0.45, belly=0.40, point=1.8)
    for s in (1, -1):
        # Beside the cheek to a point at the jaw, then the long lock down to the chest, a thin loose one outside.
        M.front(((.004 * s, 1.022, .006), (.046 * s, 1.004, .014), (.078 * s, .965, .016), (.0880 * s, .920, .012), (.0850 * s, .875, .010), (.0725 * s, .846, .008), (.0560 * s, .829, .005)), .0145, .0085, normals=v3(0.6 * s, 0.1, 1), **F1)
        way = [over_skull(H, .002 * s, 1.021, .006), over_skull(H, .040 * s, 1.006, .015), over_skull(H, .070 * s, .974, .020), v3(.0920 * s, .930, .034), v3(.0975 * s, .890, .030), v3(.0915 * s, .852, .036)]
        way += [B(.0575 * s, .895, .058), B(.0580 * s, .860, .092), B(.0720 * s, .820, .104), B(.0790 * s, .786, .111), B(.0680 * s, .748, .112), B(.0600 * s, .718, .113), B(.0720 * s, .696, .117)]
        NW = even(np.array([(.1 * s, 1, .5), (.7 * s, .5, .6), (.9 * s, .1, .5), (.8 * s, .1, .6), (.6 * s, .1, .8), (.45 * s, .1, 1), (.45 * s, .1, 1)]), np.linspace(0, 1, 22) ** .88)
        M.raw(way, .0270, .0165, chain="hair3" if s > 0 else "hair4", fall=(B(0, .905, 0)[1], B(0, .820, 0)[1]), steps=22, sides=6, root=0.40, belly=0.45, point=2.2, normals=unit(NW))
        M.raw([H.point(q * s, e, o) for q, e, o in ((40, 52, .004), (56, 32, .008), (66, 14, .009), (72, -2, .008), (75, -16, .005), (76, -28, .001))], .0235, .0100, steps=10, sides=5, root=0.5, belly=0.45, point=2.4, normals=v3(1 * s, 0.1, 0.6))
        M.raw([v3(.080 * s, .985, .010), v3(.108 * s, .935, .016), v3(.130 * s, .885, .018), v3(.134 * s, .850, .018), v3(.124 * s, .824, .018), v3(.110 * s, .813, .020)], .0062, .0050, steps=12, sides=4, root=0.5, belly=0.4, point=1.8, normals=v3(0.3 * s, 0, 1))
        M.raw([v3(.082 * s, .930, -.040), v3(.106 * s, .870, -.040), v3(.104 * s, .820, -.030), B(.080 * s, .880, -.030), B(.098 * s, .855, -.020)], .0130, .0085, steps=11, sides=5, root=0.4, belly=0.4, point=1.8, normals=v3(1 * s, 0, 0.3))
    M.done()

    # The band round the ponytail.
    a = np.linspace(0, 2 * np.pi, 18, endpoint=False)[:, None]
    X_, Y_ = v3(1, 0, 0), np.cross(UPW, v3(1, 0, 0))
    o = X_ * np.cos(a) + Y_ * np.sin(a)
    H.add("tie", "Dark", *sweep(TIE + UPW * 0.004 + o * 0.0480, half_round(0.0300, 0.0085, 5), o, closed=True, crease=70), ao=0.6)

    # Ponytail, traced from the drawings of her back and her left side: (across, down, half width, lift) in pixels of those pictures.
    FALL = (B(0, 1.010, 0)[1], B(0, .840, 0)[1])
    R0 = TIE + UPW * 0.004
    KX, KY = .00060, (1.122 - .640) / 700


    def behind(X, Y, lift):
        """Where the back of the ponytail lies at a spot of the picture, in the body's space, and which way is out."""
        def at_(X, Y):
            x, y = -(X - 214) * KX, 1.122 - (Y - 75) * KY
            mid = -.004 - .010 * math.sin((1.0 - y) / .30 * 2 * np.pi)
            back = np.interp(y, [.64, .70, .76, .84, .90, .97, 1.04, 1.09, 1.125], [.178, .196, .212, .214, .200, .198, .188, .164, .118])
            back += .010 * math.sin((.985 - y) / .155 * 2 * np.pi) * float(np.clip((1.03 - y) / .08, 0, 1))
            wide, deep = np.interp(y, [.64, .72, .85, 1.0, 1.10], [.095, .112, .122, .116, .098]), .080
            return v3(x, y, -(back - deep) - deep * math.sqrt(max(0.0, 1 - min(1.0, abs(x - mid) / wide) ** 2)))
        p = at_(X, Y)
        n = unit(np.cross(at_(X - 6, Y) - at_(X + 6, Y), at_(X, Y - 6) - at_(X, Y + 6)))
        n = n if n[2] < 0 else -n
        return B(*(p + n * lift)), n


    L = Traced(H)
    core(H, [((0, 1.035, -.126), .044), ((0, 1.046, -.158), .054), ((.004, .985, -.182), .052), (tuple(B(.006, .960, -.142)), .052), (tuple(B(.006, .880, -.146)), .054), (tuple(B(.004, .800, -.150)), .046), (tuple(B(.000, .730, -.160)), .026)], tris=280, uv=(0.06, 0.30), tint=0.90, chain="tail0", fall=FALL)


    def tail(way, strip, tint=1.0, steps=20, thick=0.27, from_tie=True, **k):
        q = [behind(X, Y, o) for X, Y, w, o in way]
        pts, nor, w = [c[0] for c in q], [c[1] for c in q], [c[2] * KX / S for c in way]
        if from_tie:
            pts, nor, w = [R0] + pts, [unit(UPW + nor[0])] + nor, [w[0] * .7] + w
        L.lock(pts, w, thick, nor, strip, tint, steps, chain="tail0", fall=FALL, section=PARTED, wander=.34 if strip % 2 else -.30, **k)


    # Below, then the loose braid of broad locks, last the one that swings through all of it and ends in the point.
    tail(((272, 74, 34, .004), (308, 140, 48, .007), (296, 225, 54, .008), (318, 310, 56, .009), (346, 400, 54, .010), (312, 485, 52, .011), (322, 560, 46, .010), (296, 640, 32, .008), (262, 712, 3, .006)), 2, .93, 20)
    tail(((182, 76, 34, .004), (124, 140, 48, .007), (134, 230, 56, .008), (126, 325, 62, .009), (116, 415, 62, .010), (150, 495, 56, .012), (228, 550, 50, .014), (286, 610, 40, .012), (268, 685, 22, .009), (226, 735, 3, .006)), 0, .95, 22)
    tail(((226, 66, 34, .004), (180, 120, 56, .014), (172, 200, 62, .018), (216, 275, 62, .021), (276, 345, 62, .023), (286, 415, 60, .024), (232, 475, 60, .024), (180, 545, 56, .022), (200, 620, 52, .018), (258, 680, 34, .011), (236, 745, 20, .008), (178, 772, 3, .006)), 1, 1.0, 28)
    # Seen from the side: two waves on each flank, from the drawing (back from the ear, down).
    for s in (1, -1):
        for strip, tint, out, turn, way in ((3, .88, .054, -.1, ((278, 150, 34), (282, 270, 44), (262, 375, 46), (312, 465, 46), (318, 555, 38), (345, 630, 20), (370, 680, 3))),
                                      (0, .95, .058, -.55, ((312, 110, 38), (362, 180, 42), (408, 280, 42), (372, 360, 42), (430, 432, 40), (388, 510, 38), (404, 580, 26), (398, 628, 3))),
                                      (2, 1.0, .074, -.25, ((300, 120, 36), (338, 225, 48), (392, 325, 52), (346, 412, 52), (404, 500, 48), (376, 585, 38), (340, 668, 20), (322, 712, 3)))):
            p = [R0] + [B(-.004 + out * s * float(np.interp(Y, [100, 180, 480, 700], [.7, 1, .95, .55])), 1.122 - (Y - 50) * KY, -.030 - (X - 195) * .00070) for X, Y, w in way]
            L.lock(p, [way[0][2] * .7 * KX / S] + [c[2] * KX / S for c in way], .30, unit([v3(.5 * s, .8, -.5)] + [v3(1.0 * s, .05, turn)] * len(way)), strip, tint, 20, chain="tail0", fall=FALL, section=PARTED, wander=.32 * s if strip == 2 else -.28 * s)
        # The full puffs beside the band, seen from the front.
        for w, tint, way in ((.034, 1.0, ((-.022, 1.052, -.104), (-.052, 1.092, -.110), (-.092, 1.076, -.128), (-.108, 1.024, -.146), (-.098, .965, -.162), (-.070, .905, -.170))),
                             (.032, .90, ((-.034, 1.032, -.098), (-.076, 1.050, -.100), (-.104, 1.010, -.112), (-.106, .960, -.128), (-.084, .905, -.146)))):
            g = 1.0 if s < 0 else .93
            p = np.array([R0 * .5 + v3(-way[0][0] * s, *way[0][1:]) * .5] + [v3(-x * s * g, y - (.004 if s > 0 else 0), z) for x, y, z in way])
            L.lock(p, w, .46, unit(p - v3(0, 1.000, -.150)), 1 if s > 0 else 3, tint, 13, root=.45, chain="tail0", fall=FALL, section=PARTED, wander=.15)
    M.raw([v3(-.030, 1.075, -.118), v3(-.018, 1.112, -.122), v3(.010, 1.124, -.128), v3(.034, 1.110, -.134), v3(.040, 1.075, -.140)], .0120, .0100, chain="tail0", fall=FALL, steps=11, sides=6, root=0.8, belly=0.4, point=3.0, normals=v3(0, 0.3, 1))
    M.done("tail")
    L.done("tail")


head(F)

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.092, 0.074, 0.076), (0.560, 0.090, 0.074, 0.074), (0.640, 0.066, 0.060, 0.058), (0.705, 0.075, 0.071, 0.066), (0.760, 0.085, 0.077, 0.074), (0.815, 0.078, 0.058, 0.066), (0.860, 0.047, 0.042, 0.044)])
F.cuirass(0.590, 0.858, "Tunic", rows=8, count=24)
for s in (1, -1):
    p, n = F.T.on(np.linspace(0.790, 0.664, 8), np.radians(np.interp(np.linspace(0, 1, 8), [0, .5, 1], [40, 37, 32])) * s, 0.0006)
    F.add("seam", "torso", "Silver", *sweep(p, half_round(0.0036, 0.0020, 3), n))
F.belt(0.646, mat="Dark", w=0.040, off=0.010, buckle=None)
c = F.T.on(np.array([0.646]), np.array([0.0]), 0.0190)[0][0]
F.add("buckle", "torso", "Silver", *sweep(np.array([c + v3(0, 0.0245, 0), c, c - v3(0, 0.0245, 0)]), bar(0.0185, 0.0080, 0.35, 0.8), v3(0, 0, 1), crease=38))
collar(F, [(0.057, 0.058, 0.053, 0.886, -0.024), (0.052, 0.054, 0.050, 0.870, -0.022), (0.054, 0.057, 0.051, 0.856, -0.020), (0.062, 0.066, 0.058, 0.834, -0.018)], "Cloak", slit=13, trim=("Silver", 0.0085, 0.0045))
a, y = np.linspace(46, -70, 11), np.linspace(0.806, 0.640, 11)
p, n = F.T.on(y, np.radians(a), 0.0055)
strap(F, p, n, 0.024, 0.0060, "Leather")

# Blue skirt in two halves, tabard with a moon, two flaps of leather on each hip.
F.skirt("shirt", 0.622, 0.520, (0.066, 0.058), (0.090, 0.080), "Tunic", folds=6, fold=0.004, region="robe", nu=9, nv=3, a0=-40, a1=40)
for s in (1, -1):
    F.skirt("skirt", 0.630, 0.506, (0.072, 0.066), (0.126, 0.094), "Blue", folds=4, fold=0.005, region="robe", nu=14, nv=5, a0=20 if s > 0 else -176, a1=176 if s > 0 else -20, trim=("Silver", "lb" if s > 0 else "br", 0.0095, 0.0042), side_drop=-0.012)
    FR_ = dict(r=(0.074, 0.067), flare=0.44, region=None)
    g = F.tasset("flap", s, 0.622, lambda u: 0.566 + 0.010 * np.cos(u * np.pi), 34, 84, r=(0.074, 0.067), flare=0.44, off=0.0125, nu=8, nv=4, belly=0.004, mat="Leather", trim=("Boot", "lbr", 0.0060, 0.0024))
    h = F.tasset("flap", s, 0.654, lambda u: 0.606 + 0.004 * np.cos(u * np.pi), 34, 76, r=(0.070, 0.063), flare=0.44, off=0.0185, nu=8, nv=4, belly=0.004, mat="Leather", trim=("Boot", "lbr", 0.0060, 0.0024))
    for q, u, v in ((g, .40, .74), (h, .40, .66)):
        m = surface_normals(q, (0, 0.58, 0))
        F.add("flap_stud", "tasset", "Silver", *dome(at(q, u, v) + at(m, u, v) * 0.001, at(m, u, v), 0.0080, 0.0066, 10, 3), side=TAG[s])
ZT = ([0.64, 0.56, 0.48, 0.36], [0.0765, 0.0900, 0.0965, 0.0985])
F.tabard(0.630, 0.425, half=(0.035, 0.054), z=ZT, point=0.050, mat="Blue", trim=("Silver", 0.0105, 0.0046), nv=8)
crescent(F, v3(0.004, 0.484, 0.1010), v3(0, 0.05, 1), v3(0, 1, 0), 0.0295, turn=72, depth=0.0070, hollow=0.80, shift=0.42, mat="Silver", region="dyn:tabard0")

# Mantle with silver hem, a second silver line that runs from the clasp over the shoulders, the long cape.
ROWS = [(0.064, 0.064, 0.060, 0.866, -0.012, 0.0, 0.0, -0.018), (0.106, 0.092, 0.090, 0.855, -0.012, 0.0, 0.0, -0.018), (0.150, 0.106, 0.114, 0.826, 0.004, 0.010, 0.000, -0.016), (0.182, 0.106, 0.124, 0.774, 0.030, 0.024, 0.004, -0.014), (0.190, 0.102, 0.128, 0.732, 0.064, 0.030, 0.004, -0.012)]
G = mantle(F, ROWS, "Cloak", ("Silver", 0.0125, 0.0050), open_=2, depth=0.0100, folds=3.6, nu=35, calm=0.8, fine=10)
on = on_grid(G, (0, 0.78, -0.014))
u = np.linspace(0.0, 1.0, 30)
v = np.interp(np.minimum(u, 1 - u) * 2, [0, .16, .42, .60, 1.0], [.46, .40, .27, .30, .36])
p, n = on(np.stack([u, v], -1))
F.add("mantle_line", "capelet", "Silver", *sweep(p + n * 0.0015, half_round(0.0100, 0.0050, 4), n))
c, nn = v3(0, 0.8270, 0.0960), unit(v3(0, 0.25, 1))
crescent(F, c, nn, v3(0, 1, 0), 0.0265, turn=78, depth=0.0085, hollow=0.72, shift=0.44, mat="Silver", region="capelet", name="clasp", back=True)
F.add("clasp_bed", "capelet", "Cloak", *dome(c - nn * 0.008, nn, 0.0210, 0.0075, 12, 2))
F.cape("Cloak", width=(0.084, 0.130, 0.244), wrap=(58, 70, 82), depth=(0.046, 0.078, 0.124), z=(-0.052, -0.070, -0.080), hem=0.205, top=0.792, folds=5, fold=0.030, wave=-0.004, trim=("Silver", "lbr", 0.0165, 0.0046), nu=29, shade=0.40)

# ---------------------------------------------------------------- arms
def limb_ring(name, region, a, b, y, r, w, h, side, mat="Silver", squash=1.0):
    """Metal ring round a limb at the share y of the way from a to b."""
    d = unit(b - a)
    x = unit(np.cross(d, v3(0, 0, 1)))
    o = np.stack([x * math.cos(q) + np.cross(d, x) * math.sin(q) for q in np.linspace(0, 2 * np.pi, 15, endpoint=False)])
    F.add(name, region, mat, *sweep(a + (b - a) * y + o * r, bar(w, h, 0.35), o, closed=True, crease=60), side=side)


for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Tunic", r=(0.038, 0.044, 0.041, 0.030), wrinkles=0.0042, tris=360, to=0.55)
    F.vambrace(s, r=(0.0470, 0.0430, 0.0380, 0.0345), start=0.17, end=0.80, crest=0.0, notch=0.0, trims=(("Silver", 0.0140, 0.0066), ("Silver", 0.0135, 0.0062)), mat="Leather", count=20, rows=4)
    el, wr = F.j("farm_" + t), F.j("hand_" + t)
    for k, r in ((.40, .0425), (.63, .0382)):
        limb_ring("vambrace_ring", "farm", el, wr, k, r, 0.0090, 0.0052, t)
    F.fist(s, "Tunic", 0.93, tint=(0.62, 0.64, 0.74), tris=720)

# ---------------------------------------------------------------- legs
F.trousers("Tunic", hip_r=(0.086, 0.056, 0.070), r=(0.052, 0.050, 0.047, 0.036), folds=0.0052, tris=820)
for s in (1, -1):
    t = TAG[s]
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    F.boot(s, (0.99, 1.02, 0.96), toe=None, shaft=0.0, tris=460)
    R = (0.0525, 0.0500, 0.0435, 0.0390, 0.0375, 0.0395)
    F.greave(s, top=-0.018, dip=0.0, bottom=0.004, r=R, mat="Boot", trims=(("Silver", 0.0170, 0.0070), None), keel=0.0, rows=7, count=20)
    for y in (0.264, 0.200, 0.138):
        f = (kn[1] - 0.018 - y) / (kn[1] - 0.018 - an[1] - 0.004)
        limb_ring("boot_ring", "shin", an, kn, (y - an[1]) / (kn[1] - an[1]), float(spline(np.array(R), [f])[0]) + 0.0020, 0.0140, 0.0072, t)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(-0.030, 0.630, -0.158), v3(-0.146, 0.846, -0.134)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h) in enumerate(((-.018, .012, .100), (.006, .017, .112), (.022, -.002, .098), (-.010, -.008, .118), (.010, -.015, .106))):
        w = unit(d + x * u * 7 + y * v * 7)
        arrow(add, mouth + x * u + y * v + w * h, -w, x + y * 0.3 * i, h + 0.030, shaft_=("Wood", 0.0042), fletch=(("Fletch", 20), ("Fletch", 140), ("Fletch", 260)), size=(0.060, 0.0150), head=None, ring=None, back=-0.004, sides=4)


n, x, d = quiver(F, low, high, (0.0330, 0.0385), "Tunic", trim="Silver", bands=(0.02, 1.0), arrows=(shafts,), out=(-0.45, 0, -1), inside="Dark")
L = np.linalg.norm(high - low)
rq = lambda v: 0.0330 + 0.0055 * v
shell = lambda g, v, up: low + d * v * L + (n * math.cos(g) * 0.92 + x * math.sin(g)) * (rq(v) + up)
g_ = np.linspace(0, 2 * np.pi, 18, endpoint=False)
band = np.array([shell(g, .80 + .035 * math.sin(g), 0.0004) for g in g_])
F.add("quiver_strap", "chest", "Leather", *sweep(band, bar(0.0230, 0.0050, 0.3), unit(band - (low + d * .80 * L)), closed=True, crease=45))
Q = np.array([[shell(g, v0 + (v1 - v0) * k - (0.10 * (1 - abs(g) / .62) * k ** 3), 0.0035) for g in np.linspace(-.62, .62, 7)] for v0, v1 in ((.70, .24),) for k in np.linspace(0, 1, 6)])
F.plate("quiver_panel", "chest", Q, "Blue", low + d * .5 * L, 0.0035, trim=("Silver", "lbr", 0.0060, 0.0028))
crescent(F, shell(0, .50, 0.0045), n, d, 0.0150, turn=60, depth=0.0040, hollow=0.78, shift=0.42, mat="Silver", region="chest", name="quiver_moon", rows=11)
bow(F, LIMB, w=(0.0125, 0.0130, 0.0075), d=(0.0130, 0.0150, 0.0080), grip_="Leather", rings=None, tips=None, string=(-0.077, 0.0017), grip_y=(-0.052, 0.052), steps=15, string_mat="String")
line = spline(np.array(LIMB, float), np.linspace(0, 1, 60))
W = F.bones["weapon"][1]


def sleeve_on_limb(name, y0, y1, grow, region, rows=3):
    """Silver sleeve round the limb between two heights, on both ends of the bow."""
    for s in (1, -1):
        t = np.linspace(y0, y1, rows)
        z = np.interp(t, line[:, 0], line[:, 1])
        k = np.interp(t, line[:, 0], np.linspace(0, 1, 60))
        w = np.stack([np.interp(k, [0, .5, 1], q) for q in ((0.0125, 0.0130, 0.0075), (0.0130, 0.0150, 0.0080))], 1)
        g = np.array(grow)[:, None] if np.ndim(grow) else grow
        a = np.linspace(0, 2 * np.pi, 10, endpoint=False)
        F.add(name, region, "Silver", *sweep(F.wp(np.column_stack([0 * t, t * s, z])), np.stack([np.cos(a), np.sin(a)], 1), W[:, 2], scale=w * g, crease=50))


for y in (0.055, 0.074):
    sleeve_on_limb("bow_ring", y, y + 0.012, 1.24, "bow", 2)
sleeve_on_limb("bow_fitting", 0.196, 0.207, 1.30, "bow", 2)
sleeve_on_limb("bow_fitting", 0.205, 0.236, (1.20, 1.14, 0.90), "bow")
for s in (1, -1):  # horns that curl over at both ends
    q = spline(np.array([(0.326, -0.054), (0.352, -0.0745), (0.374, -0.0860), (0.394, -0.0850), (0.404, -0.0720), (0.402, -0.0620)]), np.linspace(0, 1, 9))
    F.add("bow_horn", "bow", "Silver", *sweep(F.wp(np.column_stack([0 * q[:, 0], q[:, 0] * s, q[:, 1]])), round_profile(8), W[:, 0], scale=np.interp(np.linspace(0, 1, 9), [0, .15, .45, 1], [0.0098, 0.0115, 0.0100, 0.0006]), crease=70))
F.save()
