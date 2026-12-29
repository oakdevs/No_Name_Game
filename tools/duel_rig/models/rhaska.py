"""Rhaska, halberdier with dragon's blood: ridged horns with golden edges, crimson mane, scales on her cheeks, laced lamellar in dark plum with gold, halberd with a dragon on its cheek."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_fringe import core, over_skull
from parts_hair import Mane, plait
from parts_locks import Traced, smooth_horn
from parts_lamellar import cone, cord_tassel, curl, four_leaf, lamellar, laces, plate_scales, relief
from parts_magic import rhomb_drop
from parts_poles import pole
from parts_robe import collar, gown_chains, leave_away, panel
from parts_woman import lady

S, NECK = 0.88, v3(0, 0.8850, -0.030)
SKELETON = {
    "hip": (0.092, 0.520, 0.000), "knee": (0.122, 0.292, 0.008), "ankle": (0.146, 0.118, -0.008),
    "shoulder": (0.136, 0.799, -0.007), "elbow": (0.215, 0.630, -0.017), "hand": (0.292, 0.453, 0.026),
    "neck": tuple(NECK), "waist": 0.600,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.700, "base": 0.440},
    "skirt": {"follow": 1.0, "swing": 0.22},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.590, 0.240, (0.104, 0.104), (0.230, 0.190), joints=4),
               "hair0": ("head", 6, [(0.000, 0.980, -0.150), (0.000, 0.780, -0.220), (0.020, 0.560, -0.215)]),
               "hair1": ("head", 5, [(0.090, 0.960, -0.090), (0.140, 0.820, -0.150), (0.100, 0.640, -0.190)]),
               "hair2": ("head", 5, [(-0.090, 0.960, -0.090), (-0.140, 0.820, -0.150), (-0.100, 0.640, -0.190)]),
               "hair3": ("head", 4, [(-0.086, 0.895, 0.020), (-0.088, 0.810, 0.080), (-0.076, 0.700, 0.140)])},
}
F = Fighter("rhaska", SKELETON, {
    "Skin": painted("rhaska_face.png", 0.60, 0.14, faces=4), "Hair": painted("rhaska_hair.png", 0.84, 0.08),
    "Plate": matte("#582f3b", 0.78), "Scale": matte("#865564", 0.74), "Cheek": matte("#b5808e", 0.74), "Horn": matte("#583440", 0.66), "Dark": matte("#351c24", 0.80), "Cloth": matte("#391d24", 0.90),
    "Gold": metal("#efa23c", 0.34, 0.45), "Red": matte("#b0121a", 0.82), "Ruby": metal("#d81a16", 0.15, 0.2, glow=0.25), "Glove": matte("#4b2932", 0.82), "Boot": matte("#573138", 0.76), "Sole": matte("#3c2228", 0.84), "Wood": matte("#4c323e", 0.52),
})
# ---------------------------------------------------------------- head

def head(F):
    """Face, hair and everything on the head. Nothing below the neck uses anything from here; the hair chains stand in SKELETON,
    the materials Skin and Hair, Cheek, Horn and Ruby in the palette."""
    FACE = ((0.7745, 0.0080), (0.7760, 0.0140), (0.7800, 0.0280), (0.7900, 0.0400), (0.8000, 0.0500), (0.8100, 0.0560), (0.8200, 0.0600), (0.8300, 0.0630), (0.8500, 0.0690), (0.8700, 0.0720), (0.8900, 0.0715), (0.9100, 0.0690), (0.9400, 0.0600))
    H = F.head(scale=S, **lady(FACE, width=0.84, ear=1.05, ear_low=0.004, ear_turn=26, neck=(0.050, 0.046)))
    CHEEK = [[(s * a, b) for a, b in ((0.0800, 0.872), (0.0600, 0.872), (0.0480, 0.855), (0.0480, 0.830), (0.0420, 0.805), (0.0400, 0.788), (0.0800, 0.780))] for s in (1, -1)]
    BROW = [(0.022, 0.924), (0.034, 0.941), (0.0415, 0.941), (0.0480, 0.9185), (0.0470, 0.9135), (0.036, 0.915)]
    drawn_face(H, "rhaska_face.png", "faces_rhaska.png", marks=(207, 385, 501), outline=FACE, gain=0.94, warm=1.0, rose=0.10,
               keep=[*CHEEK, BROW], own=[BROW], mirror=[CHEEK[1]],
               hide=[[(-.0500, .960), (-.0500, .9180), (-.0530, .9030), (-.0600, .9010), (-.10, .9010), (-.10, .960)]] + [[(s * a, b) for a, b in ((.0440, .960), (.0440, .942), (.0475, .9190), (.0560, .9135), (.0655, .9115), (.0655, .9050), (.0600, .9010), (.0600, .8965), (.0690, .8890), (.0620, .8815), (.0640, .8735), (.10, .8735), (.10, .960))] for s in (1, -1)] + [[(-0.10, 0.960), (-0.10, 0.918), (-0.052, 0.918), (-0.030, 0.912), (-0.006, 0.884), (0.000, 0.900), (0.004, 0.935), (0.010, 0.960)]] + [[(s * 0.0685, 0.918), (s * 0.0685, 0.876), (s * 0.10, 0.877), (s * 0.10, 0.918)] for s in (1, -1)])
    H.build(1840, hide=lambda c: (c[:, 1] > 0.975) | ((c[:, 1] > 0.955) & (np.abs(c[:, 0]) > 0.045)) | ((c[:, 2] < -0.050) & (c[:, 1] > 0.78)))
    C1, C2 = ("#5a0810", "#a01019", "#d62f2b", "#b8161d"), ("#4a060d", "#8c0d15", "#be2623", "#a11118")
    ribbons(F.picture("rhaska_hair.png"), [C1, C2, C1, C2, C1, C2, C1, C2], shine=0.55, dark=0.50)
    H.hair_cap(tris=260, tint=0.8, uv=(0.06, 0.35), cut=(0.946, 0.066, 0.76, 0.65), radii=(0.102, 0.110, 0.112), center=(0, 0.920, -0.026))
    M = Mane(H, seed=6)
    B = lambda *q: H.local(v3(*q))  # a point of the body in the head's space
    BR = dict(root=0.45, belly=0.42, point=2.4)


    # The mane behind, strand by strand from the drawing of her back: (across, down, half width) in pixels of that picture at twice its size.
    CH = lambda x: "hair0" if abs(x) < 0.060 else "hair1" if x > 0 else "hair2"
    FALL = (B(0, 0.960, 0)[1], B(0, 0.800, 0)[1])
    PX = 0.9536 / 816 / 2


    def behind(X, Y, lift):
        """Where the surface of the mane lies behind a spot of that picture, and which way is out."""
        def at_(X, Y):
            x, y = -(X - 372) * PX, (2000 - Y) * PX
            q = B(0, y, 0)[1]
            back = np.interp(y, [.500, .580, .660, .740, .800, .860, .920, .960], [.150, .186, .222, .234, .226, .206, .186, .166])
            wide, deep = np.interp(y, [.50, .70, .90, .98], [.160, .190, .185, .130]), .125
            z = -(back - deep) - deep * math.sqrt(max(0.0, 1 - min(1.0, abs(x) / wide) ** 2))
            if y > .960:  # over the crown
                k = math.sqrt(max(0.0, 1 - ((q - .915) / .124) ** 2 - (x / S / .128) ** 2))
                z = max(z, B(0, y, 0)[2] * 0 + S * (-.018 + .042 - .132 * k) + NECK[2]) if q > .93 else z
            return v3(x, y, z)
        p = at_(X, Y)
        n = unit(np.cross(at_(X - 6, Y) - at_(X + 6, Y), at_(X, Y - 6) - at_(X, Y + 6)))
        n = n if n[2] < 0 else -n
        n = unit(n + v3(0, .10, 0))
        return B(*(p + n * lift)), n


    L = Traced(H)


    def traced(way, lift, strip, tint=1.0, steps=19, thick=0.52, **k):
        q = [behind(X, Y, lift + (h if len(r) else 0)) for (X, Y, w, *r) in way for h in [r[0] if r else 0]]
        x = -(np.mean([c[0] for c in way]) - 372) * PX
        L.lock([c[0] for c in q], [c[2] * PX / S for c in way], thick, [c[1] for c in q], strip, tint, steps, chain=CH(x), fall=FALL, **k)


    core(H, [((0, .950, -.060), .064), (tuple(B(0, .930, -.090)), .068), (tuple(B(0, .840, -.115)), .074), (tuple(B(0, .750, -.135)), .072), (tuple(B(.004, .660, -.135)), .062), (tuple(B(.000, .585, -.110)), .034)], chain="hair0", fall=FALL, tris=200, uv=(0.06, 0.20), tint=0.40)
    # Below: what shows dark between the strands on top.
    for i, (way, sh) in enumerate(((((300, 200, 24), (290, 330, 38), (330, 470, 42), (320, 620, 44), (350, 760, 44), (300, 900, 42), (330, 1010, 32), (300, 1050, 4)), .58),
                                   (((420, 200, 24), (440, 330, 38), (420, 470, 42), (430, 620, 44), (420, 760, 44), (470, 900, 42), (440, 1010, 32), (470, 1050, 4)), .58),
                                   (((250, 240, 18), (225, 380, 32), (235, 520, 38), (190, 640, 38), (235, 780, 38), (195, 900, 32), (170, 985, 20), (190, 1020, 3)), .62),
                                   (((500, 240, 18), (530, 380, 32), (560, 520, 38), (545, 640, 38), (610, 780, 36), (560, 900, 32), (580, 985, 20), (600, 1025, 3)), .62))):
        traced(way, -.012, i % 4, sh, 11)
    # On top: broad waves, each with its own swing and its own end.
    for i, (lift, way) in enumerate(((.004, ((295, 205, 20), (262, 290, 30), (215, 385, 38), (185, 480, 40), (212, 570, 38), (262, 650, 38), (215, 740, 40), (205, 820, 38), (262, 878, 24), (300, 897, 3))),
                                     (.010, ((318, 182, 22), (308, 270, 32), (355, 350, 38), (362, 430, 42), (282, 520, 46), (238, 610, 46), (288, 700, 44), (318, 780, 42), (262, 865, 42), (228, 945, 40), (268, 1020, 32), (330, 1046, 4))),
                                     (.015, ((348, 172, 24), (362, 260, 34), (428, 345, 38), (462, 420, 42), (402, 510, 46), (356, 600, 46), (398, 690, 46), (438, 770, 44), (372, 860, 48), (322, 940, 48), (392, 1015, 40), (425, 1085, 22), (372, 1122, 3))),
                                     (.011, ((382, 172, 24), (415, 255, 34), (486, 340, 38), (520, 425, 42), (468, 515, 42), (468, 600, 42), (538, 685, 42), (532, 770, 44), (462, 860, 46), (452, 950, 46), (505, 1035, 34), (462, 1105, 18), (418, 1118, 3))),
                                     (.007, ((415, 182, 22), (456, 260, 32), (520, 345, 34), (566, 440, 38), (560, 530, 40), (622, 620, 42), (628, 705, 38), (570, 790, 38), (520, 875, 34), (520, 945, 20), (560, 977, 3))),
                                     (.002, ((440, 200, 18), (490, 300, 26), (548, 400, 32), (625, 510, 34), (655, 610, 34), (610, 715, 36), (592, 800, 34), (612, 890, 30), (582, 965, 20), (592, 1028, 3))))):
        traced(way, lift, (0, 1, 2, 3, 0, 1)[i], 1.0, 26)
    # The thin plait behind her right ear with its ring.
    q = [behind(X, Y, .024)[0] for X, Y in ((478, 300), (505, 350), (535, 395), (552, 425))]
    plait(H, q, 0.0150, 3, region="dyn:hair2", fall=FALL, tie=None, tail=0, taper=.85, front=(-.5, .1, -1), sides=5, steps=4, name="small_plait")
    e = np.linspace(0, 2 * np.pi, 9, endpoint=False)
    d = unit(q[3] - q[2])
    x = unit(np.cross(d, v3(0, 0, 1)))
    o = np.cos(e)[:, None] * x + np.sin(e)[:, None] * np.cross(d, x)
    for k in (.002, .013, .024):
        P, N = sweep(q[3] + d * k + o * .0125, half_round(.0110, .0040, 4), o, closed=True, crease=60)
        H.add("small_ring", "Gold", P, N, region="dyn:hair2", share=smoothstep(*FALL, P[..., 1]))
    traced(((553, 440, 12), (548, 500, 24), (580, 560, 26), (606, 620, 18), (598, 668, 3)), .022, 2, 1.0, 10)
    # The sides, from the drawing of her left side: (back, down, half width, how far out) and the same mirrored.
    def beside(X, Y, out, s):
        return B(out * s, (2000 - Y) * PX, -.017 - (X - 270) * PX)


    for s in (1, -1):
        for i, (tint, way) in enumerate(((.60, ((300, 400, 40, .080), (380, 500, 56, .092), (440, 620, 60, .098), (440, 760, 56, .100), (480, 900, 48, .090), (450, 1010, 30, .078), (480, 1050, 3, .076))),
                                         (1.0, ((250, 480, 26, .086), (330, 545, 36, .108), (440, 535, 38, .126), (530, 590, 40, .140), (510, 680, 40, .136), (560, 770, 38, .134), (600, 850, 28, .140), (570, 905, 16, .136), (600, 925, 3, .136))),
                                         (.95, ((280, 400, 26, .092), (420, 430, 36, .106), (520, 500, 40, .112), (615, 590, 40, .116), (595, 680, 40, .108), (665, 760, 40, .106), (665, 830, 30, .100), (620, 880, 14, .096), (660, 915, 3, .094))),
                                         (1.0, ((290, 540, 24, .094), (390, 600, 38, .112), (480, 690, 42, .118), (465, 790, 42, .110), (540, 870, 42, .108), (590, 960, 34, .104), (530, 1040, 18, .092), (540, 1075, 3, .090))),
                                         (1.0, ((190, 330, 22, .070), (270, 368, 34, .098), (360, 385, 38, .126), (425, 425, 34, .150), (420, 485, 20, .158), (385, 505, 3, .150))),
                                         (.95, ((250, 300, 24, .078), (380, 330, 34, .098), (480, 365, 36, .124), (548, 425, 28, .146), (535, 480, 12, .152), (505, 490, 3, .148))))):
            p = np.array([beside(X, Y, o, s) for X, Y, w, o in way])
            L.lock(p, [c[2] * PX / S for c in way], .50, unit((p - v3(0, 0, -.06)) * [1.6, 0, .35] + v3(0, .02, 0)), (i + (s > 0)) % 4, tint, 10 if i == 0 else 19, chain="hair1" if s > 0 else "hair2", fall=FALL)
    # The crest above the forehead, traced from the drawing of the face: (across, down, half width, off the skull).
    FP = 0.000248


    def crest(way, strip, tint=1.0, steps=16, thick=0.50, **k):
        pts = np.array([over_skull(H, (X - 430) * FP, min(.879 + (495 - Y) * FP, 1.021), o) for X, Y, w, o in way])
        L.lock(pts, [c[2] * FP for c in way], thick, unit(pts - v3(0, .905, -.03)), strip, tint, steps, **k)


    # Dark hair under it down to the hairline, so that no skin shows between the strands.
    xs = np.linspace(-.076, .076, 13)
    line = np.interp(np.abs(xs), [0, .020, .040, .052, .062, .076], [.947, .955, .950, .934, .914, .900])
    G = np.array([[over_skull(H, x, y0 + (1.010 - 5.5 * x * x - y0) * v, .0035 + .003 * v) for x, y0 in zip(xs, line)] for v in np.linspace(0, 1, 5)])
    P = facing(grid_tris(G), np.broadcast_to(unit(grid_tris(G) - v3(0, .905, -.03)), (96, 3, 3)))
    H.add("hairline", "Hair", P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), (0.06, 0.25)), np.full(P.shape, 0.50), ao=0.8)
    for strip, tint, way in ((1, .80, ((455, 20, 46, .012), (330, 10, 56, .016), (232, 80, 58, .016), (186, 200, 56, .015), (150, 330, 52, .014), (92, 430, 46, .014), (10, 505, 28, .015), (-50, 530, 3, .016))),
                             (0, 1.0, ((436, 235, 14, .008), (436, 165, 40, .014), (404, 85, 56, .022), (325, 45, 60, .026), (258, 110, 52, .024), (236, 210, 42, .019), (262, 310, 34, .014), (325, 395, 22, .010), (382, 485, 3, .007))),
                             (2, .95, ((444, 230, 14, .008), (470, 165, 36, .013), (535, 128, 48, .017), (608, 175, 50, .017), (650, 275, 48, .015), (688, 380, 46, .014), (762, 460, 40, .014), (880, 520, 28, .016), (960, 560, 3, .018))),
                             (3, .85, ((450, 60, 44, .010), (560, 40, 56, .013), (660, 110, 58, .013), (735, 230, 54, .012), (790, 350, 46, .012), (850, 450, 36, .012), (930, 500, 3, .016))),
                             (1, 1.0, ((452, 190, 24, .012), (462, 100, 46, .020), (440, 10, 56, .024), (400, -60, 58, .018), (330, -90, 40, .010), (290, -95, 5, .004))),
                             (0, .92, ((462, 200, 22, .010), (500, 105, 44, .017), (505, 15, 54, .019), (490, -60, 56, .015), (440, -92, 40, .008), (400, -96, 5, .003)))):
        crest([(X, Y, w, o * .8) for X, Y, w, o in way], strip, tint, 14)
    L.done("locks")
    for s in (1, -1):  # they swing out behind the cheeks
        M.raw([v3(.074 * s, .960, .046), v3(.088 * s, .920, .034), v3(.112 * s, .890, .020), v3(.146 * s, .872, .008), v3(.164 * s, .848, .000), v3(.150 * s, .818, -.004), v3(.158 * s, .796, -.004)], .0200, .0110, steps=11, sides=5, normals=v3(.45 * s, .35, .8), **BR)
        M.raw([v3(.080 * s, .930, .020), v3(.098 * s, .890, .010), v3(.110 * s, .850, .002), v3(.104 * s, .815, .000), v3(.122 * s, .785, .000), v3(.112 * s, .752, .004)], .0220, .0120, steps=11, sides=5, normals=v3(.6 * s, .1, .8), **BR)
    M.done()


    for s in (1, -1):
        smooth_horn(H, [(x * s, y, z) for x, y, z in ((.074, .950, -.014), (.100, .972, -.056), (.127, 1.013, -.104), (.123, 1.056, -.116), (.088, 1.088, -.090), (.047, 1.102, -.050), (.014, 1.104, -.014))],
                    [.042, .041, .037, .030, .021, .012, .001], inner=(.030 * s, 1.030, -.030))
        G = np.array([H.ring(np.full(7, y), np.radians(np.linspace(37, 77, 7) * s))[0] for y in np.linspace(.888, .796, 6)])
        plate_scales(F, H.place(G), [(.00, .42, .98, 3), (.19, .28, .84, 3), (.38, .36, .92, 3), (.57, .24, .76, 3), (.74, .30, .60, 2)], (.0102, .0185), "head", center=tuple(H.place(v3(0, .87, -.02))), lift=.0032, mat="Cheek", name="cheek_scales", smooth_=True, rim=0.80)
        rhomb_drop(F, H.place(H.point(86 * s, -36, .012)), v3(.45 * s, 0, 1), (.0110, .0225), "Ruby", "Gold", beads=(.0050, .0036), tail=.0026)
    plait(H, [B(-.092, .955, .012), B(-.100, .900, .022), B(-.104, .850, .055), B(-.100, .800, .096), B(-.096, .765, .116)], 0.0200, 4, region="dyn:hair3", fall=(B(0, .930, 0)[1], B(0, .830, 0)[1]), tie=("Gold", .030), tail=.070, taper=.86, front=(-.35, 0, 1), sides=6, steps=5)


head(F)

# ---------------------------------------------------------------- body
F.trunk([(0.500, 0.108, 0.098, 0.092), (0.560, 0.102, 0.098, 0.090), (0.612, 0.097, 0.098, 0.086), (0.690, 0.104, 0.106, 0.092), (0.750, 0.112, 0.104, 0.096), (0.798, 0.100, 0.080, 0.084), (0.822, 0.066, 0.052, 0.080), (0.840, 0.050, 0.042, 0.062)])
ON = lambda a, y, off=0.0: F.T.on(np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float))[0], np.radians(np.broadcast_arrays(np.asarray(a, float), np.asarray(y, float))[0]), off)
F.cuirass(0.560, 0.645, "Dark", rows=3, count=20)
F.cuirass(0.780, 0.822, "Plate", rows=3, count=20)
ROWS = [0.806, 0.783, 0.757, 0.726, 0.695, 0.664, 0.634]
lamellar(F, ON, ROWS, 0, 360, "torso", nu=21, off=0.0015, step=0.0080, gap=0.50, tone=(1.0, 0.90), top=1.0)
laces(F, ON, [(a, y) for y in ROWS[1:-1] for a in (-34, -11, 11, 34)], "torso", off=0.0100)
F.trunk_band("belt", 0.6120, 0, 360, "Dark", 0.050, 0.0085, 0.0095, 20, closed=True)
for y in (0.6345, 0.5895):
    F.trunk_band("belt_edge", y, 10, 350, "Gold", 0.0125, 0.0070, 0.0150, 20, round_=True)
DRAGON = [(267, 642), (283.7, 650), (297.7, 653), (306, 662.3), (313.3, 664), (313.3, 678.3), (308, 681), (299.7, 674), (291.7, 671), (283.7, 671), (280, 674.7), (282, 680.7), (294, 689.7), (307, 689.7), (314, 695), (310, 697), (295, 697), (267.3, 688), (268.3, 674.7), (272, 670), (259.7, 671), (252.7, 677), (242.3, 677.3), (248.7, 670), (237, 665), (250, 658.3), (244, 648), (251.3, 653), (272.7, 651)]
DRAGON = (np.array(DRAGON) - (277, 670)) * [1, -1] / 78.0  # one unit long, looks to the right
for s in (1, -1):  # they face each other
    def on(q, s=s):
        return ON(s * (31 - q[:, 0] * 48), 0.612 + q[:, 1] * 0.075, 0.0185)
    relief(F, "belt_dragon", "torso", "Gold", DRAGON * [0.86, 0.62], on, 0.0035, 0.012)
R_ = [(0.0640, 0.0620, 0.0590, 0.862, -0.022), (0.0610, 0.0590, 0.0570, 0.840, -0.021), (0.0620, 0.0620, 0.0580, 0.818, -0.020), (0.0690, 0.0700, 0.0640, 0.797, -0.018)]
collar(F, R_, "Dark", slit=4, count=23, trim=("Gold", 0.0095, 0.0055))
for s in (1, -1):
    def on(q, s=s):
        a = np.radians(s * (33 - q[:, 0] * 46))
        y = 0.841 + q[:, 1] * 0.052
        g = np.array(sorted([(r[3], r[0], r[1], r[4]) for r in R_])).T
        rx, rz, z = (np.interp(y, g[0], g[i]) for i in (1, 2, 3))
        n = unit(np.stack([np.sin(a), 0 * a, np.cos(a)], -1))
        return np.stack([rx * np.sin(a), y, rz * np.cos(a) + z], -1) + n * 0.0040, n
    relief(F, "collar_dragon", "chest", "Gold", DRAGON * [0.80, 0.60], on, 0.0030, 0.012)

# Skirt of lamellae: side panels, red cloth over the gaps, long aprons in front and behind.
SK = cone([0.600, 0.560, 0.500, 0.440, 0.380, 0.320, 0.240], [0.099, 0.115, 0.146, 0.176, 0.194, 0.209, 0.232], [0.103, 0.113, 0.130, 0.147, 0.160, 0.171, 0.184], [0.092, 0.104, 0.122, 0.142, 0.160, 0.175, 0.196])
GO = "gown:skirt"
q = np.linspace(0, 360, 14)
G = np.array([SK(q, np.full(14, y), -0.010)[0] for y in (0.590, 0.480, 0.380, 0.285)])
F.cloth("skirt_lining", GO, "Dark", G, 0.004, 75, (0, 0.4, 0))
ST = dict(step=0.0130, lip=(0.0080, 0.0045), gap=0.55, tone=(1.0, 0.90), top=1.0)
SIDE = [0.592, 0.548, 0.496, 0.442, 0.388, 0.336]
FRONT = [0.592, 0.534, 0.487, 0.437, 0.384, 0.334, 0.286]
for s in (1, -1):
    a = sorted((26 * s, 154 * s))
    lamellar(F, SK, SIDE, *a, GO, nu=11, **ST)
    G = np.array([SK(np.linspace(*a, 15), np.full(15, y), o)[0] for y, o in ((0.336, 0.0), (0.292, 0.006), (0.246, 0.009))])
    F.plate("skirt_foot", GO, G, "Plate", (0, 0.3, 0), 0.004, trim=("Gold", "b", 0.0170, 0.0060))
    laces(F, SK, [(b * s, y) for y in SIDE[2:] for b in (64, 90, 116)], GO, off=0.0115)
    F.add("skirt_band", GO, "Gold", *(lambda p: sweep(p[0], half_round(0.0130, 0.0065, 4), p[1], crease=60))(SK(np.linspace(34, 146, 13) * s, np.interp(np.linspace(34, 146, 13), [34, 60, 120, 146], [0.572, 0.545, 0.545, 0.572]), 0.0135)))
    for t in (1, -1):  # clouds of gold above the hem
        on = lambda q, s=s, t=t: SK(s * (90 + t * q[:, 0]), q[:, 1], 0.0085)
        curl(F, on, [(1, .284), (8, .276), (17, .279), (23, .292), (20, .307), (12, .307), (10, .297), (15, .293)], 0.0150, 0.0055, region=GO, steps=12)
        curl(F, on, [(19, .280), (27, .273), (34, .280), (35, .293), (30, .299), (26, .292)], 0.0130, 0.0050, region=GO, steps=10)
for f, lift in ((0, 0.0), (180, -0.006)):
    lamellar(F, SK, FRONT, f - 29, f + 29, GO, nu=9, off=0.0125, **ST)
    G = np.array([SK(np.linspace(f - 29, f + 29, 9), np.full(9, y), o)[0] for y, o in ((0.286, 0.0125), (0.262, 0.018), (0.236, 0.021))])
    F.plate("apron_foot", GO, G, "Plate", (0, 0.3, 0), 0.004, trim=("Gold", "b", 0.0170, 0.0065))
    laces(F, SK, [(f + b, y) for y in FRONT[1:] for b in (-20, -7, 7, 20)], GO, off=0.0275)
    for t in (1, -1):
        y = np.linspace(0.350, 0.238, 8)
        p, n = SK(np.full(8, f + 28.0 * t), y, 0.0235)
        F.add("apron_edge", GO, "Gold", *sweep(p, half_round(0.0150, 0.0070, 4), n, crease=60))
        p, n = SK(f + t * np.linspace(27.0, 20.5, 3), np.full(3, 0.347), 0.0245)
        F.add("apron_edge", GO, "Gold", *sweep(p, half_round(0.0120, 0.0065, 4), n, crease=60))
        on = lambda q, f=f, t=t: SK(f + t * q[:, 0], q[:, 1], 0.0225)
        curl(F, on, [(27, .252), (22, .254), (18, .262), (18, .274), (22, .279), (24, .272), (21, .267)], 0.0150, 0.0055, region=GO, steps=12)
        curl(F, on, [(26, .258), (24, .280), (19, .293), (14, .289), (14, .280)], 0.0125, 0.0050, region=GO, steps=10)
        # Red cloth between apron and side.
        G = np.array([SK(f + t * np.linspace(u0, u1, 5), np.full(5, y), o)[0] for y, u0, u1, o in ((0.572, 24, 34, .0140), (0.500, 25, 39, .0190), (0.400, 27, 47, .0185), (0.300, 31, 54, .0185), (0.222, 34, 57, .0190))])
        F.cloth("sash", GO, "Red", G, 0.0045, 60, (0, 0.4, 0))
# Cords with four-leaved clasps and tassels, at the breast and at the waist.
F.add("cord", "chest", "Red", *(lambda p: sweep(p[0], half_round(0.0165, 0.0075, 4), p[1], crease=60))(ON(np.linspace(-70, 70, 17), 0.757 + 0.012 * smoothstep(34, 70, np.abs(np.linspace(-70, 70, 17))), 0.0110)))
F.add("cord", GO, "Red", *(lambda p: sweep(p[0], half_round(0.0165, 0.0075, 4), p[1], crease=60))(SK(np.linspace(-150, 150, 17), np.full(17, 0.5690), 0.0185)))
for s in (1, -1):
    for on, y, a, off, reg, ln in ((ON, 0.759, 31 * s, 0.018, "chest", 0.108), (SK, 0.567, 33 * s, 0.026, GO, 0.122)):
        p, n = (v[0] for v in on(np.array([float(a)]), np.array([y]), off))
        n = unit(n * [0.6, 0.3, 1])
        four_leaf(F, p, n, r=0.0275, region=reg)
        way = unit(v3(0, -1, 0) + n * (0.10 if reg == "chest" else 0.34))
        cord_tassel(F, p - v3(0, 0.022, 0) + n * 0.004, ln, 0.0300, way, reg)

# ---------------------------------------------------------------- shoulders and arms
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cloth", r=(0.043, 0.048, 0.046, 0.034), wrinkles=0.0040, tris=230, to=0.55)
    L = (0.40, 0.92, 0.02)
    low = lambda ph: 0.016 * np.cos(np.radians(ph) * 1.5) - 0.014 * smoothstep(70, 112, np.abs(ph))
    # The lower plate leans outwards with the arm, so that the sleeve stays inside it.
    for name, region, prof, arc, rows in (("lame", "lame", [(0.068, -0.040), (0.082, -0.074), (0.093, -0.108), (0.101, -0.134)], 104, [(.10, .10, .90, 6), (.34, .17, .83, 5), (.56, .12, .88, 5)]),
                                          ("pauldron", "pauldron", [(0.004, 0.074), (0.040, 0.066), (0.074, 0.046), (0.097, 0.014), (0.113, -0.030)], 112, [(.10, .22, .78, 3), (.32, .12, .88, 5), (.54, .16, .84, 6)])):
        G = F.shoulder_plate(name, s, prof, (-arc, arc), region, center=(0.016, -0.018, 0.0), lean=(-0.25, 0.97, 0.02) if name == "lame" else L, dip=(lambda ph: -0.022 * np.cos(np.radians(ph))) if name == "lame" else low, nu=11, nv=5, mat="Scale", trim=("Gold", "lbr", 0.0150, 0.0070), thick=0.005, back=True)
        plate_scales(F, G, rows, (0.0235, 0.036), region, center=F.j("uarm_" + t) - v3(0, .03, 0), side=t, smooth_=True, lift=.0042, tone=(1.0, .92))
    G = F.vambrace(s, r=(0.0580, 0.0540, 0.0480, 0.0440), start=0.02, end=0.80, crest=0.016, notch=0.0, trims=(("Gold", 0.0170, 0.0072), ("Gold", 0.0160, 0.0070)), mat="Glove", count=16, rows=4)
    el, wr, fa, out, side = F.forearm_frame(s)
    ring_ = np.concatenate([G, G[:, :1]], 1)
    n_ = surface_normals(ring_, tuple((el + wr) / 2))

    def on(q, g=ring_, m=n_):
        return np.array([at(g, (u % 1.0), v) for u, v in q]) + np.array([at(m, (u % 1.0), v) for u, v in q]) * 0.0008, np.array([at(m, (u % 1.0), v) for u, v in q])
    for b in (0.0, 0.5):  # two branches of gold, outside and inside
        curl(F, on, [(b - .02, .90), (b + .03, .72), (b + .11, .58), (b + .12, .40), (b + .05, .32), (b + .02, .42), (b + .06, .48)], 0.0150, 0.0060, region="farm", side=t, steps=12)
        curl(F, on, [(b - .02, .80), (b - .10, .66), (b - .13, .46), (b - .08, .30), (b - .03, .36)], 0.0135, 0.0058, region="farm", side=t, steps=10)
    F.fist(s, "Glove", 1.04, tint=(0.62, 0.52, 0.56), tris=530, second=True)

# ---------------------------------------------------------------- legs
F.trousers("Cloth", hip_r=(0.102, 0.058, 0.074), r=(0.050, 0.054, 0.064, 0.066), folds=0.0035, tris=700, puff=0.022, to=0.52)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.430)  # hidden by the skirt
for s in (1, -1):
    t = TAG[s]
    F.boot(s, (1.26, 1.16, 1.02), toe=None, shaft=0.0, tris=250)
    F.greave(s, top=-0.122, dip=0.0, bottom=-0.002, r=(0.0600, 0.0560, 0.0550, 0.0570), mat="Boot", trims=(("Gold", 0.0230, 0.0090), None), keel=0.0, rows=4, count=16)
    kn, an = F.j("shin_" + t), F.j("foot_" + t)
    a = np.linspace(0, 2 * np.pi, 14, endpoint=False)
    o = np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
    F.add("boot_band", "boot", "Gold", *sweep(v3(an[0], 0.122, an[2]) + o * [0.0610, 0, 0.0640] + v3(0, 1, 0) * (0.011 * np.cos(a) - s * -0.006 * np.sin(a))[:, None], bar(0.0220, 0.0085, 0.3), o, closed=True, crease=42), side=t)

# ---------------------------------------------------------------- halberd
K = 0.875  # the whole weapon against the scale of the drawing's grip: longer it would reach the opponent on guard
m = 0.000706 * K
Y = lambda r: 0.700 - (r - 12) * m
Z = lambda c: (1303 - c) * m
pole(F, -0.424, 0.534, 0.0135, "Wood", bands=(0.442, 0.302, 0.188, -0.045, -0.240), band="Gold", sides=9, w=0.015)
F.lathe("butt", "Gold", [(0.0005, -0.455), (0.0100, -0.448), (0.0205, -0.413), (0.0215, -0.404), (0.0160, -0.395), (0.0160, -0.387), (0.0200, -0.383), (0.0200, -0.372), (0.0140, -0.370)], 8, crease=28)
F.lathe("socket", "Gold", [(0.0145, Y(378)), (0.0215, Y(374)), (0.0215, Y(345)), (0.0160, Y(338)), (0.0215, Y(330)), (0.0215, Y(304)), (0.0145, Y(300))], 8, crease=28)
F.lathe("socket", "Gold", [(0.0140, Y(216)), (0.0185, Y(212)), (0.0185, Y(184)), (0.0140, Y(178)), (0.0185, Y(166)), (0.0185, Y(148)), (0.0110, Y(142)), (0.0140, Y(128)), (0.0185, Y(114)), (0.0100, Y(108))], 8, crease=28)
F.spearhead(Y(110), 0.700, 0.0180, 0.0098, "Gold", belly=0.10)
for y in (0.286, 0.172):  # red wraps under the bands
    F.lathe("wrap", "Red", [(0.0140, y - 0.024), (0.0180, y - 0.022), (0.0168, y - 0.012), (0.0184, y - 0.001), (0.0168, y + 0.005), (0.0180, y + 0.009), (0.0140, y + 0.011)], 9)
F.lathe("wrap", "Red", [(0.0140, 0.392), (0.0184, 0.395), (0.0168, 0.405), (0.0186, 0.415), (0.0168, 0.425), (0.0180, 0.433), (0.0140, 0.436)], 9)
pt = lambda *q: [(Y(r), Z(c)) for c, r in q]
EDGE = pt((1240, 66), (1168, 112), (1108, 178), (1072, 250), (1076, 325), (1112, 398), (1200, 472))
BEVEL = pt((1236, 78), (1186, 122), (1138, 184), (1110, 252), (1113, 322), (1140, 388), (1194, 462))
NECK_ = pt((1234, 84), (1204, 122), (1224, 186), (1290, 200), (1290, 312), (1204, 346), (1190, 452))
F.crescent(EDGE, BEVEL, NECK_, thick=(0.0100, 0.0088, 0.0080, 0.0004), mats=("Horn", "Gold"), rows=13)
wx = F.bones["weapon"][1][:, 0]
DR = [(1167.3, 165), (1189.7, 170), (1207.7, 194), (1226.3, 206.7), (1229.7, 203), (1241, 214.3), (1244, 210.3), (1260.3, 228.7), (1272, 229.3), (1276.3, 242.7), (1271.7, 249), (1256, 239), (1241, 238), (1253.7, 249), (1263.3, 251), (1258, 262), (1236.7, 247), (1218.7, 245), (1210, 250.7), (1214, 238), (1204.3, 238), (1189, 248.3), (1185, 258.7), (1188, 271.7), (1202.7, 280.3), (1207.3, 271.7), (1214.7, 267.3), (1214.7, 277.3), (1235.7, 272.3), (1251, 272.3), (1265, 278.3), (1273.7, 292), (1255.7, 281), (1240, 284), (1216, 293), (1196, 306), (1183, 322), (1172, 346), (1160.7, 351), (1148, 346), (1145, 333), (1153.7, 326.7), (1153.7, 336.7), (1167.3, 330.7), (1172.3, 320.7), (1169.3, 303), (1155.3, 289.3), (1139.7, 297), (1130.3, 310.3), (1132, 293.7), (1146, 275.7), (1148.7, 255), (1139.3, 253), (1122.7, 266.7), (1131.3, 246.3), (1147, 237.7), (1166.7, 219), (1149.3, 215), (1136, 221), (1144.3, 210.3), (1167.7, 202), (1190.7, 204), (1179.3, 176), (1157.3, 170)]
for q_ in (1, -1):
    on = lambda q, k=q_: (F.wp(np.column_stack([np.full(len(q), 0.0096 * k), q[:, 0], q[:, 1]])), np.broadcast_to(wx * k, (len(q), 3)))
    relief(F, "axe_dragon", "weapon", "Gold", [(Y(r), Z(c)) for c, r in DR], on, 0.0050, 0.0022)
    for line in (((1238, 78), (1206, 122), (1218, 168), (1246, 190), (1286, 192)), ((1286, 322), (1248, 320), (1212, 344), (1192, 390), (1190, 452))):
        p, n = on(spline(np.array([(Y(r), Z(c)) for c, r in line]), np.linspace(0, 1, 11)))
        F.add("axe_rim", "weapon", "Gold", *sweep(p, half_round(0.0095, 0.0055, 4), n, scale=np.interp(np.linspace(0, 1, 11), [0, .2, 1], [0.5, 1, 1]), crease=60))
F.save()
