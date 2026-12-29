"""Akane, the shrine guardian: rose-red waves with camellias and red cords, cream kimono with printed leaves, sash with a golden cord, red pleated skirt, staff with two bells."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_finery import small_leaf
from parts_hair import Mane
from parts_magic import open_hand
from parts_robe import gown_chains, leave_away
from parts_shrine import OnChain, basis, bell, camellia, cord, cord_knot, kimono_sleeve, pleats, print_branch, print_flower, rope, tabi_foot, tassel
from parts_witch import on_grid
from parts_woman import lady

SKELETON = {
    "hip": (0.070, 0.575, 0.000), "knee": (0.096, 0.335, 0.006), "ankle": (0.124, 0.105, -0.016),
    "shoulder": (0.106, 0.798, -0.014), "elbow": (0.168, 0.664, -0.022), "hand": (0.240, 0.514, 0.020),
    "neck": (0, 0.910, -0.028), "waist": 0.660,
    "skirt": {"follow": 1.0, "swing": 0.24},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.560, "base": 0.440},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.620, 0.145, (0.094, 0.084), (0.214, 0.176), joints=4, bulge=0.006),
               "sleevel0": ("farm_l", 3, [(0.222, 0.560, -0.030), (0.212, 0.455, -0.050), (0.200, 0.350, -0.060)]),
               "sleever0": ("farm_r", 3, [(-0.222, 0.560, -0.030), (-0.212, 0.455, -0.050), (-0.200, 0.350, -0.060)]),
               "hair0": ("head", 5, [(0.060, 0.960, -0.150), (0.090, 0.840, -0.195), (0.075, 0.690, -0.200)]),
               "hair1": ("head", 5, [(0.000, 0.940, -0.170), (0.000, 0.800, -0.215), (0.000, 0.580, -0.175)]),
               "hair2": ("head", 5, [(-0.060, 0.960, -0.150), (-0.090, 0.840, -0.195), (-0.075, 0.690, -0.200)]),
               "hair3": ("head", 5, [(0.070, 0.950, 0.000), (0.100, 0.845, -0.005), (0.160, 0.730, -0.040)]),
               "hair4": ("head", 5, [(-0.070, 0.950, 0.005), (-0.070, 0.830, 0.045), (-0.078, 0.700, 0.075)])},
}
F = Fighter("akane", SKELETON, {
    "Skin": painted("akane_face.png", 0.60, 0.17, faces=4), "Hair": painted("akane_hair.png", 0.80, 0.06),
    "Cream": matte("#e6cbb2", 0.82, glow=0.04), "Print": matte("#c19c7c", 0.86), "Red": matte("#a8111c", 0.76, glow=0.04), "Obi": matte("#86101a", 0.78),
    "Cord": matte("#cf1d18", 0.60, glow=0.05), "Yellow": matte("#eaa118", 0.52, glow=0.05), "Ochre": matte("#d27d1e", 0.70),
    "Gold": GOLD, "Leaf": matte("#5f5526", 0.70), "Petal": matte("#efd3b8", 0.72, glow=0.05), "Wood": matte("#8a4a2f", 0.60), "Dark": matte("#2a0c0c", 0.85),
})

# ---------------------------------------------------------------- head
def head(F):
    """Face, hair and everything worn on the head. Nothing below the neck reads anything from here."""
    # Outline of the drawn face: height, half width.
    FACE = ((0.7735, 0.0085), (0.7800, 0.0190), (0.7850, 0.0250), (0.7900, 0.0305), (0.8000, 0.0405), (0.8100, 0.0500), (0.8200, 0.0560), (0.8300, 0.0600), (0.8450, 0.0635), (0.8600, 0.0660), (0.8800, 0.0685), (0.9000, 0.0685), (0.9200, 0.0660), (0.9500, 0.0590))
    H = F.head(scale=0.80, **lady(FACE))
    SIDES = [[(-0.10, 0.96), (-0.040, 0.96), (-0.046, 0.935), (-0.049, 0.912), (-0.0525, 0.8950), (-0.0570, 0.8990), (-0.0590, 0.9080), (-0.0630, 0.9000), (-0.0650, 0.8940), (-0.10, 0.8940)],
             [(0.10, 0.96), (0.036, 0.96), (0.036, 0.944), (0.0480, 0.921), (0.0600, 0.9060), (0.0665, 0.8975), (0.068, 0.8940), (0.10, 0.8940)],
             [(-0.10, 0.8845), (-0.0690, 0.8845), (-0.0660, 0.871), (-0.0620, 0.858), (-0.0520, 0.8460), (-0.0530, 0.8440), (-0.0590, 0.8430), (-0.0495, 0.8325), (-0.0500, 0.8300), (-0.10, 0.8300)],
             [(0.10, 0.8860), (0.0690, 0.8860), (0.0640, 0.877), (0.0625, 0.866), (0.0635, 0.860), (0.0600, 0.856), (0.0510, 0.8460), (0.0515, 0.8430), (0.0570, 0.8430), (0.0500, 0.8320), (0.0505, 0.8290), (0.10, 0.8290)]]
    drawn_face(H, "akane_face.png", "faces_akane.png", marks=(197, 389, 510), outline=FACE, gain=0.95, warm=1.10, rose=0.30, hide={
        "normal": SIDES + [[(-0.038, 0.96), (-0.0350, 0.930), (-0.0315, 0.913), (-0.0270, 0.9030), (-0.0195, 0.8870), (-0.0150, 0.8850), (-0.0165, 0.8905), (-0.0205, 0.9000), (-0.0215, 0.9100), (-0.0120, 0.8930), (-0.0035, 0.8800),
                            (0.0110, 0.8580), (0.0135, 0.8590), (0.0090, 0.8780), (0.0100, 0.8850), (0.0140, 0.8960), (0.0140, 0.8880), (0.0160, 0.8880), (0.0240, 0.9020), (0.0320, 0.9170), (0.0365, 0.935), (0.0365, 0.96)]],
        "hurt": SIDES + [[(-0.0095, 0.96), (-0.0095, 0.920), (-0.0145, 0.9085), (-0.0185, 0.9055), (-0.0120, 0.891), (-0.0035, 0.879), (0.0100, 0.8655), (0.0125, 0.8675), (0.0080, 0.880), (0.0080, 0.900), (0.0085, 0.912), (0.0070, 0.926), (0.0070, 0.96)],
                         [(-0.0300, 0.8990), (-0.0190, 0.9030), (-0.0145, 0.8890), (-0.0180, 0.8880)], [(0.0240, 0.9010), (0.0175, 0.9050), (0.0092, 0.8905), (0.0115, 0.8890)],
                         [(-0.040, 0.96), (-0.0365, 0.930), (-0.0305, 0.9145), (-0.0220, 0.9185), (-0.0140, 0.9255), (-0.0140, 0.96)], [(0.0115, 0.96), (0.0115, 0.9250), (0.0165, 0.9205), (0.0240, 0.9160), (0.0300, 0.920), (0.0365, 0.935), (0.0365, 0.96)]]})
    H.build(2150, hide=lambda c: (c[:, 1] > 0.955 - 0.30 * np.maximum(0.05 - c[:, 2], 0)) | ((c[:, 2] < -0.040) & (c[:, 1] > 0.80)) | ((c[:, 2] < 0.005) & (np.abs(c[:, 0]) > 0.070) & (c[:, 1] > 0.83)))
    W1, W2 = ("#4c0c14", "#b63a42", "#f07c78", "#ac343f"), ("#420911", "#a23038", "#dc6664", "#962934")
    ribbons(F.picture("akane_hair.png"), [W1, W2, W1, W2, W1, W2, W1, W2], shine=0.85, dark=0.50)
    H.hair_cap(ears=False, tris=520, tint=0.8, uv=(0.06, 0.30), cut=(0.955, 0.070, 0.76, 0.65), radii=(0.102, 0.108, 0.110), center=(0, 0.918, -0.026))
    M = Mane(H, seed=9)

    # The fringe and the rolls behind it, traced from the drawn face.
    C = dict(steps=13, sides=5, root=0.62, belly=0.42, point=1.9)
    for w, way in ((.0300, ((.004, 1.000, .006), (-.004, .972, .019), (-.004, .935, .021), (.001, .895, .018), (.0125, .860, .013))),
                   (.0200, ((-.006, 1.000, .006), (-.024, .970, .017), (-.030, .935, .017), (-.026, .908, .013), (-.0155, .886, .008))),
                   (.0170, ((.012, 1.000, .006), (.026, .970, .017), (.031, .935, .016), (.026, .910, .012), (.0140, .888, .008))),
                   (.0170, ((-.010, 1.002, .008), (-.042, .980, .016), (-.055, .945, .015), (-.056, .918, .011), (-.0535, .896, .007))),
                   (.0260, ((-.012, 1.006, .010), (-.052, .992, .018), (-.074, .952, .018), (-.080, .912, .015), (-.088, .880, .016))),
                   (.0270, ((.018, 1.006, .010), (.048, .986, .018), (.062, .945, .017), (.076, .908, .014), (.090, .882, .014))),
                   (.0130, ((-.076, .905, .013), (-.079, .880, .012), (-.069, .858, .009), (-.052, .844, .006))),
                   (.0145, ((-.084, .895, .012), (-.084, .866, .012), (-.070, .845, .009), (-.050, .831, .005))),
                   (.0130, ((.076, .905, .013), (.078, .880, .012), (.069, .858, .009), (.052, .844, .006))),
                   (.0145, ((.084, .895, .012), (.084, .866, .012), (.070, .845, .009), (.050, .830, .005)))):
        M.front(way, w, w * 0.66, **C)
    R_ = dict(steps=15, sides=6, root=0.60, belly=0.45, point=3.0)
    for w, way in ((.0340, ((.010, 1.000, None, .072), (-.022, 1.026, None, .068), (-.062, 1.024, None, .046), (-.092, .995, None, .016), (-.108, .955, None, -.020), (-.110, .915, None, -.050))),
                   (.0420, ((.018, 1.012, None, .056), (-.006, 1.052, None, .042), (-.050, 1.058, None, .014), (-.088, 1.026, None, -.024), (-.106, .980, None, -.062), (-.112, .925, None, -.090))),
                   (.0320, ((.012, 1.000, None, .072), (.034, 1.020, None, .066), (.066, 1.012, None, .046), (.092, .985, None, .014), (.106, .945, None, -.022), (.108, .910, None, -.050))),
                   (.0400, ((.022, 1.010, None, .056), (.044, 1.036, None, .040), (.078, 1.022, None, .008), (.100, .985, None, -.034), (.110, .930, None, -.074)))):
        M.front(way, w, w * 0.72, normals=None, **R_)

    # Behind: strands traced from the back view; the depth comes from the side view.
    Y = [0.37, 0.44, 0.50, 0.56, 0.65, 0.70, 0.78, 0.85, 0.92, 0.97, 1.02, 1.055]
    DEEP = [0.250, 0.258, 0.275, 0.285, 0.300, 0.300, 0.265, 0.258, 0.262, 0.215, 0.165, 0.090]
    WIDE = [0.150, 0.150, 0.150, 0.180, 0.230, 0.230, 0.180, 0.150, 0.140, 0.130, 0.120, 0.110]


    def rear(x, y, lift=0.0):
        """x to the right in the back view, height, further out by lift."""
        w, d = np.interp(y, Y, WIDE), np.interp(y, Y, DEEP)
        return v3(-x, y, -d * math.sqrt(max(0.05, 1 - (x / w) ** 2)) - lift + 0.018)


    B = dict(sides=6, root=0.60, belly=0.42, point=1.7)
    long_ = dict(fall=(0.88, 0.62))
    for w, step, ch, way in (
            (.0600, 15, None, (v3(-.004, 1.030, .030), (.004, 1.058, .010), (.020, 1.000, .008), (.040, .940, .002), (.040, .890, -.006), (.026, .850, -.012))),
            (.0560, 15, None, (v3(-.040, 1.020, .024), (.046, 1.040, .006), (.076, .990, .006), (.078, .930, .004), (.054, .885, -.004), (.040, .845, -.012))),
            (.0480, 17, "hair2", (v3(-.088, .985, -.030), (.096, .985, .000), (.106, .930, .006), (.100, .885, .006), (.074, .840, .004), (.036, .800, .002), (.008, .765, .000))),
            (.0720, 21, "hair1", (v3(.022, 1.030, .028), (-.026, 1.055, .012), (-.054, 1.000, .014), (-.046, .955, .014), (-.002, .910, .014), (.042, .862, .014), (.046, .812, .012), (.026, .762, .008), (-.002, .706, -.002))),
            (.0580, 20, "hair1", (v3(.070, 1.000, -.010), (-.078, 1.005, .004), (-.100, .940, .008), (-.092, .882, .010), (-.052, .840, .010), (-.008, .802, .008), (.004, .755, .004), (-.010, .700, -.004))),
            (.0420, 14, None, ((-.044, 1.020, -.004), (-.076, .965, -.002), (-.062, .915, -.002), (-.030, .875, -.002), (-.004, .835, -.006))),
            (.0600, 29, "hair1", ((-.062, .850, -.010), (-.078, .800, -.002), (-.098, .748, .006), (-.100, .700, .010), (-.078, .655, .014), (-.032, .622, .016), (-.006, .582, .014), (-.028, .540, .010), (-.046, .500, .006), (-.030, .464, .008), (.008, .438, .010), (.024, .410, .006), (.006, .384, .004), (-.036, .378, .010))),
            (.0520, 22, "hair1", ((.064, .840, -.010), (.082, .785, -.002), (.106, .732, .006), (.108, .688, .010), (.080, .650, .012), (.046, .614, .010), (.036, .574, .008), (.054, .534, .006), (.056, .500, .006), (.020, .468, .004))),
            (.0400, 13, "hair1", ((.044, .800, -.008), (.054, .740, .002), (.034, .695, .004), (.012, .655, .000), (.004, .600, -.008))),
            (.0400, 13, "hair1", ((-.030, .800, -.010), (-.046, .745, .000), (-.034, .700, .004), (-.006, .665, .002), (.012, .620, -.006))),
            (.0420, 16, "hair2", ((.060, .760, -.012), (.120, .710, -.012), (.132, .655, -.010), (.092, .600, -.010), (.060, .545, -.008), (.070, .500, -.006))),
            (.0420, 16, "hair0", ((-.060, .760, -.012), (-.124, .700, -.012), (-.126, .640, -.010), (-.080, .580, -.010), (-.062, .530, -.008), (-.080, .500, -.006)))):
        M.raw([q if isinstance(q, np.ndarray) else rear(*q) for q in way], w, w * 0.62, chain=ch, steps=step, **B, **long_)
    # The big waves that sweep back from the flowers, traced from the side view: (to the side, depth, height).
    for s in (1, -1):
        ch = "hair0" if s > 0 else "hair2"
        for w, step, way in (
                (.0500, 14, ((.072, .020, .995), (.088, -.050, 1.020), (.086, -.115, 1.008), (.070, -.170, .965), (.052, -.200, .905))),
                (.0480, 15, ((.098, .010, .960), (.112, -.060, .975), (.112, -.130, .955), (.092, -.192, .905), (.066, -.215, .840))),
                (.0460, 18, ((.100, .000, .915), (.118, -.060, .922), (.126, -.125, .900), (.118, -.180, .850), (.096, -.208, .795), (.084, -.236, .752), (.062, -.240, .705))),
                (.0460, 25, ((.100, .000, .880), (.120, -.055, .874), (.138, -.108, .838), (.154, -.146, .786), (.164, -.196, .752), (.156, -.250, .722), (.134, -.268, .668), (.112, -.242, .616), (.100, -.240, .570), (.092, -.268, .536))),
                (.0440, 27, ((.094, .004, .850), (.112, -.040, .815), (.140, -.070, .768), (.176, -.122, .738), (.198, -.186, .714), (.192, -.234, .666), (.158, -.222, .608), (.132, -.204, .566), (.124, -.226, .522), (.122, -.262, .494))),
                (.0460, 31, ((.090, .016, .870), (.092, -.008, .815), (.098, -.014, .768), (.130, -.040, .728), (.188, -.098, .708), (.224, -.164, .674), (.222, -.196, .618), (.182, -.170, .568), (.152, -.172, .532), (.154, -.212, .496), (.172, -.222, .450), (.176, -.194, .412)))):
            M.raw([v3(x * s, y, z) for x, z, y in way], w, w * 0.60, chain=ch, steps=step, **B, **long_)
    # In front: the long lock on her right down to the sash, a shorter one on her left that turns out over the shoulder.
    S = dict(sides=6, root=0.62, belly=0.36, point=1.8, fall=(0.86, 0.70))
    M.raw([v3(*q) for q in ((-.092, .905, .020), (-.086, .850, .030), (-.076, .800, .040), (-.062, .750, .062), (-.080, .698, .096), (-.108, .652, .108), (-.102, .608, .112), (-.082, .575, .116), (-.084, .548, .118), (-.108, .532, .118))], .0310, .0210, chain="hair4", steps=23, normals=v3(-0.25, 0, 1), **S)
    M.raw([v3(*q) for q in ((-.100, .890, .008), (-.100, .830, .014), (-.088, .780, .026), (-.092, .730, .042), (-.112, .690, .052), (-.128, .650, .052), (-.122, .610, .050))], .0300, .0190, chain="hair4", steps=15, normals=v3(-0.45, 0, 1), **S)
    M.raw([v3(*q) for q in ((.090, .905, .018), (.080, .850, .024), (.070, .800, .026), (.070, .758, .026), (.100, .722, .014), (.156, .700, -.014), (.204, .668, -.040), (.216, .628, -.060), (.200, .590, -.072))], .0320, .0210, chain="hair3", steps=21, normals=v3(0.35, 0.3, 1), **S)
    M.body([(0.985, 0.096, 0.110), (0.920, 0.106, 0.160), (0.840, 0.104, 0.165), (0.750, 0.104, 0.205), (0.690, 0.050, 0.210)], chain="hair1", arc=(88, 272), tint=0.55, count=11, fall=(0.88, 0.62))
    M.done()

    # Camellias, knotted cords and tassels at both temples.
    K = dict(region="head", ao=0.5)
    for s in (1, -1):
        c, n = v3(0.111 * s, 0.945, 0.034), unit(v3(0.84 * s, 0.12, 0.86))
        x, y, n = basis(n)
        x = x if x[0] * s > 0 else -x  # outwards and to the back
        for g, ln in ((92, .062), (46, .066), (4, .064)):
            d = x * math.cos(D(g)) + y * math.sin(D(g))
            small_leaf(F, H.place(c + d * 0.026 + n * 0.006), d + n * 0.12, n, ln * 0.8, 0.0190 * 0.8, 0.0060, "Leaf", name="leaf", **K)
        camellia(F, H.place(c + n * 0.006), n, 0.0450 * 0.8, turn=12 * s, **K)
        k = c + v3(0.004 * s, -0.067, 0.004)
        cord_knot(F, H.place(k + n * 0.006), n, 0.0420 * 0.8, 0.0058 * 0.8, out=s if x @ np.cross(basis(n)[1], n) * s > 0 else -s, **K)
        cord(F, "knot_cord", mat="Cord", path=[H.place(k + n * 0.006), H.place(k + n * 0.008 - v3(0, 0.022, 0)), H.place(k + n * 0.006 - v3(0, 0.042, 0))], r=0.0050, n=n, steps=4, **K)
        tassel(F, H.place(k + n * 0.006 - v3(0, 0.036, 0)), v3(0, -1, 0), 0.080 * 0.8, 0.0255 * 0.8, "Cord", front=n, **K)


head(F)

# ---------------------------------------------------------------- body
F.trunk([(0.560, 0.112, 0.098, 0.096), (0.610, 0.099, 0.090, 0.086), (0.670, 0.084, 0.078, 0.074), (0.740, 0.083, 0.078, 0.070), (0.785, 0.092, 0.084, 0.077), (0.830, 0.082, 0.060, 0.066), (0.868, 0.050, 0.040, 0.046)])
F.cuirass(0.730, 0.868, "Cream", rows=8, count=28)
g = np.radians(np.linspace(-44, 44, 9))  # the skin above the crossing of the bands
G = np.array([F.T.on(np.full(9, y), g * w, 0.0016)[0] for y, w in ((0.868, 1.0), (0.850, 0.76), (0.832, 0.42), (0.814, 0.04))])
P = facing(grid_tris(G), np.broadcast_to(v3(0, 0, 1), grid_tris(G).shape))
F.add("neck_skin", "chest", "Skin", P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), 0.004), np.repeat((0.95 - 0.42 * smoothstep(P[..., 1].min(), P[..., 1].max(), P[..., 1]))[..., None], 3, -1), ao=0.6)
on_trunk = lambda off: lambda q: F.T.on(np.asarray(q, float)[:, 1], np.radians(np.asarray(q, float)[:, 0]), off)
# Neckline: two red bands from the nape that cross on the chest, her left one on top.
for s, off, end in ((-1, 0.0022, ((40, .866), (24, .848), (8, .828), (-6, .812))), (1, 0.0050, ((40, .866), (24, .848), (6, .826), (-10, .803), (-26, .778), (-38, .755), (-46, .738)))):
    q = np.array([(178, .884), (120, .884), (80, .878)] + list(end), float)
    q[:, 0] *= s
    q = spline(q, np.linspace(0, 1, 9 + len(end) * 2))
    p, n = F.T.on(np.minimum(q[:, 1], 0.868), np.radians(q[:, 0]), off)
    p[:, 1] = q[:, 1]
    n = unit(n + v3(0, 0.15, 0))
    F.add("neckband", "chest", "Red", *sweep(p, bar(0.0150, 0.0060, 0.3), n))
    # The cream edge of the cloth below it.
    d = unit(np.gradient(p, axis=0))
    low = np.cross(n, d) * -s
    low = low * np.where((low[:, 1] > 0)[:, None], -1, 1)
    F.add("neckcloth", "chest", "Cream", *sweep(p + low * 0.0165 - n * 0.001, bar(0.0200, 0.0052, 0.3), n))
q = spline(np.array([(58, .842), (34, .800), (8, .762), (-6, .740)], float), np.linspace(0, 1, 9))
p, n = on_trunk(0.0008)(q)
F.add("seam", "chest", "Print", *sweep(p, half_round(0.0030, 0.0014, 2), n))
print_branch(F, on_trunk(0.0014), [(30, .742), (36, .775), (44, .805), (52, .830)], leaves=7, size=0.0250, w=0.0070, region="chest")
print_branch(F, on_trunk(0.0014), [(-62, .760), (-52, .785), (-44, .812)], leaves=5, size=0.0220, w=0.0064, region="chest")

# Sash: red with printed blossoms between two golden borders, a golden cord round it with a bow and two tassels.
OBI = [(0.746, 0.010), (0.722, 0.0110), (0.676, 0.0135), (0.632, 0.0110), (0.606, 0.0095)]
a = np.linspace(0, 2 * np.pi, 28, endpoint=False)
F.tube("obi", "torso", "Obi", [F.T.on(np.full(28, y), a, o)[0] for y, o in OBI])
F.trunk_band("obi_edge", 0.742, 0, 360, "Yellow", 0.0150, 0.0070, 0.0095, 24, closed=True)
F.trunk_band("obi_edge", 0.612, 0, 360, "Yellow", 0.0160, 0.0070, 0.0095, 24, closed=True)
F.trunk_band("obi_fold", 0.655, 0, 360, "Obi", 0.0060, 0.0034, 0.0118, 28, closed=True, round_=True)
for g, y, r in ((0, .722, .0165), (44, .722, .015), (-44, .722, .015), (84, .720, .014), (-84, .720, .014), (22, .637, .0165), (-22, .637, .0165), (62, .637, .016), (-62, .637, .016), (104, .640, .015), (-104, .640, .015),
                (142, .716, .015), (-142, .716, .015), (148, .636, .0175), (-148, .636, .0175), (180, .716, .015)):
    p, n = on_trunk(0.0135)([(g, y)])
    print_flower(F, p[0], n[0], r, turn=g * 3)
q = np.radians(np.linspace(0, 360, 29))
p, n = F.T.on(np.full(29, 0.682), q, 0.0165)
rope(F, "cord", "torso", "Yellow", p, 0.0088, n, pitch=6.0, closed=True)
c = F.T.on(np.array([0.684]), np.array([0.0]), 0.024)[0][0] + v3(0.006, 0, 0)
for s in (1, -1):
    rope(F, "bow", "torso", "Yellow", [c + v3(x * s, y, z) for x, y, z in ((.004, .003, .004), (.024, .023, .010), (.048, .022, .004), (.058, .002, -.006), (.048, -.017, .000), (.024, -.015, .008), (.004, -.004, .008))], 0.0096, v3(0, 0, 1), pitch=5.2)
F.add("bow_knot", "torso", "Yellow", *sweep([c + v3(0, y, z) for y, z in ((.020, .000), (.017, .013), (.007, .018), (-.007, .018), (-.017, .013), (-.020, .000))], half_round(0.0190, 0.0070, 4), [unit(v3(0, y, .6)) for y in (1.2, .7, .2, -.2, -.7, -1.2)]))
for x in (-0.027, 0.029):  # the ends hang down in front of the skirt and move with it
    rope(F, "bow_end", "torso", "Yellow", [c + v3(x * .3, -.012, .006), c + v3(x * .85, -.032, .010), c + v3(x, -.054, .009)], 0.0084, v3(0, 0, 1), pitch=5.2)
    tassel(F, c + v3(x * 1.02, -.050, .009), unit(v3(x * 0.5, -1, 0.12)), 0.092, 0.0250, "Yellow", "Yellow", "gown:skirt", name="bow_tassel", folds=8, cap_ln=0.27)

# ---------------------------------------------------------------- skirt and the short coat over it
cone = lambda y, d=0.0: tuple(np.array(r0) + (np.array(r1) - r0) * np.clip((0.620 - np.asarray(y)) / 0.482, 0, 1) ** 0.90 + d for r0, r1 in ((0.090, 0.212), (0.080, 0.174)))
pleats(F, "skirt", "gown:skirt", "Red", 0.620, 0.138, (0.090, 0.080), (0.212, 0.174), count=18, turn=-8, rows=7)


def coat(name, a0, a1, hem, off, nu, trim, nv=5):
    """Cloth below the sash from angle a0 to a1. hem(degrees): its height; off: distance from the skirt at the top and the hem."""
    g = np.linspace(a0, a1, nu)
    low = hem((g + 180) % 360 - 180)
    G = []
    for v in np.linspace(0, 1, nv):
        y = 0.622 + (low - 0.622) * v
        rx, rz = cone(y, off[0] + (off[1] - off[0]) * v)
        w = 0.0035 * v * np.cos(np.radians(g) * 7)
        G.append(np.stack([(rx + w) * np.sin(np.radians(g)), y, (rz + w) * np.cos(np.radians(g))], -1))
    G = np.array(G)
    F.cloth(name, "gown:skirt", "Cream", G, 0.005, 75, (0, 0.5, 0), trim)
    return on_grid(G, (0, 0.5, 0), 0.0014)


for s in (1, -1):
    # The flap opens towards the hem: its front edge runs outwards.
    q = np.linspace(0, 1, 7)
    G = []
    for v in np.linspace(0, 1, 5):
        y = 0.622 - 0.208 * v
        rx, rz = cone(y, 0.007 + 0.006 * v)
        ang = np.radians(13 + 7 * v + (49 - 7 * v) * q) * s
        G.append(np.stack([rx * np.sin(ang), 0 * ang + y + 0.010 * q * v, rz * np.cos(ang)], -1))
    F.cloth("flap", "gown:skirt", "Cream", np.array(G), 0.005, 75, (0, 0.5, 0), None)
hem = lambda g: np.interp(np.abs(g), [0, 32, 60, 100, 145, 180], [0.470, 0.470, 0.440, 0.424, 0.424, 0.452])
on = coat("coat", 32, 328, hem, (0.013, 0.021), 33, ("Red", "lbr", 0.0120, 0.0046))
u = lambda g: ((g % 360) - 32) / 296
for s in (1, -1):
    print_branch(F, on, [(u(48 * s), .84), (u(54 * s), .60), (u(46 * s), .36)], leaves=6, size=0.0300, w=0.0085, region="gown:skirt")
    print_branch(F, on, [(u(78 * s), .86), (u(90 * s), .60), (u(82 * s), .30)], leaves=7, size=0.0300, w=0.0085, region="gown:skirt")
    print_branch(F, on, [(u(122 * s), .84), (u(140 * s), .70), (u(160 * s), .42), (u(166 * s), .18)], leaves=10, size=0.0330, w=0.0092, region="gown:skirt")
p, n = on(np.stack([np.full(5, 0.5), np.linspace(0.02, 0.94, 5)], 1))
F.add("seam", "gown:skirt", "Print", *sweep(p, half_round(0.0030, 0.0012, 2), n))

# ---------------------------------------------------------------- arms
MOUTH = ((0, .050, -.020), (55, .054, -.034), (110, .078, -.026), (160, .124, .006), (205, .142, .072), (240, .128, .108), (280, .074, .052), (320, .054, .004))
for s in (1, -1):
    t = TAG[s]
    F.arm(s, "Cream", r=(0.049, 0.045, 0.030, 0.026), wrinkles=0.0014, tris=380, to=0.10)
    F.arm(s, "Skin", r=(0.028, 0.027, 0.026, 0.023), wrinkles=0, tris=140, to=0.90, uv=0.004)
    on = kimono_sleeve(F, s, mouth=MOUTH, chain="sleeve%s0" % t, r=0.046, nu=24, rows=9)
    sh, el = F.j("uarm_" + t), F.j("farm_" + t)
    ua = unit(el - sh)
    fr = unit(v3(0, 0, 1) - ua * ua[2])
    ot = np.cross(ua, fr) * (1 if np.cross(ua, fr)[0] * s > 0 else -1)
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    o = fr * np.cos(a) + ot * np.sin(a)
    ln = np.linalg.norm(el - sh)
    ring_ = lambda name, m, v, r, w, h, tilt=0.10: F.add(name, "uarm", m, *sweep(sh + ua * ln * v + o * r + ua * (np.sin(a) * tilt * r), half_round(w, h, 3), o, closed=True, crease=70), side=t)
    ring_("sleeve_roll", "Cream", 0.42, 0.0480, 0.0330, 0.0110)
    ring_("sleeve_line", "Red", 0.57, 0.0500, 0.0135, 0.0066)
    ring_("sleeve_line", "Red", 0.84, 0.0545, 0.0135, 0.0066)
    ring_("sleeve_under", "Cream", 0.70, 0.0490, 0.0360, 0.0040)
    p = sh + ua * ln * 0.76 + (ot * 0.80 + fr * 0.60) * 0.0585
    n = unit(ot * 0.80 + fr * 0.60)
    X, Yy, n = basis(n)
    for i in range(5):  # little golden cord blossom
        d = Yy * math.cos(D(72 * i)) + X * math.sin(D(72 * i))
        F.add("sleeve_flower", "uarm", "Yellow", *dome(p + d * 0.0125, n, 0.0082, 0.0062, 7, 2), side=t)
    F.add("sleeve_flower", "uarm", "Yellow", *dome(p + n * 0.002, n, 0.0050, 0.0070, 6, 2), side=t)
    E = OnChain(F, "sleeve%s0" % t, on.share, t)
    # The red line down the outside, branches in front of it and behind it.
    p, n = on(np.stack([np.interp(np.linspace(0, 1, 11), [0, .5, 1], [44, 4, -34]), np.linspace(0.08, 0.97, 11)], 1), 0.0005)
    E.add("sleeve_seam", None, "Red", *sweep(p, bar(0.0105, 0.0030, 0.3), n))
    print_branch(E, on, [(62, .92), (52, .72), (62, .42)], leaves=9, size=0.0250, w=0.0074, region=None, sink=0.08)
    print_branch(E, on, [(150, .93), (122, .72), (104, .40)], leaves=8, size=0.0290, w=0.0080, region=None, sink=0.08)
    print_branch(E, on, [(212, .92), (186, .76), (170, .48)], leaves=8, size=0.0290, w=0.0074, region=None, sink=0.12)
    print_branch(E, on, [(268, .92), (284, .76), (300, .60)], leaves=6, size=0.0280, w=0.0080, region=None, sink=0.10)
# The left hand is open, the right one holds the staff.
keep = F.bones["weapon"]
el, wr, fa = F.forearm_frame(1)[:3]
z = fa
y = unit(v3(-0.75, 0.1, 0.65) - z * (v3(-0.75, 0.1, 0.65) @ z))
F.bones["weapon"] = (wr, np.stack([np.cross(y, z), y, z], 1))
open_hand(F, 1, "Skin", 0.94, tris=700)
F.bones["weapon"] = keep
F.fist(-1, "Skin", 0.90, grip=0.0150, uv=0.004, tris=800, tint=(0.72, 0.56, 0.50))

# ---------------------------------------------------------------- staff
F.lathe("staff", "Wood", [(0.0005, -0.506), (0.0120, -0.503), (0.0185, -0.492), (0.0185, -0.474), (0.0150, -0.468), (0.0148, -0.2), (0.0150, 0.0), (0.0148, 0.25), (0.0150, 0.492), (0.0205, 0.500), (0.0245, 0.522), (0.0225, 0.530), (0.0005, 0.562)], 10, crease=34)
W = F.bones["weapon"][1]
wx, wy, wz = W[:, 0], W[:, 1], W[:, 2]
q = np.linspace(0, 2 * np.pi, 13)[:, None]
for h in (0.468, 0.480):
    F.add("bell_cord", "weapon", "Cord", *sweep((F.wp(v3(0, h, 0)) + (wx * np.cos(q) + wz * np.sin(q)) * 0.0180)[:-1], round_profile(4) * 0.0062, (wx * np.cos(q) + wz * np.sin(q))[:-1], closed=True, crease=80))
for s in (1, -1):
    # Bells hang on both sides of the shaft, a little towards its edge.
    c = F.wp(v3(0.0400 * s, 0.372, -0.012))
    rope(F, "bell_cord", "weapon", "Cord", [F.wp(v3(0.012 * s, 0.476, -0.016)), F.wp(v3(0.027 * s, 0.452, -0.020)), F.wp(v3(0.038 * s, 0.418, -0.013))], 0.0058, wx, pitch=5.5)
    bell(F, "bell", c, -wy, -wz, 0.0310)
    tassel(F, F.wp(v3(0.0400 * s, 0.342, -0.012)), -wy, 0.092, 0.0185, "Cord", front=-wz, region="weapon", name="bell_tassel")

# ---------------------------------------------------------------- legs
F.trousers("Red", hip_r=(0.070, 0.045, 0.058), r=(0.034, 0.034, 0.038, 0.044), puff=0.0, tris=420, to=0.62)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.400)  # hidden by the skirt
for s in (1, -1):
    tabi_foot(F, s)
for q in F.M.parts:
    if q.get("name", "") in ("coat", "flap", "sleeve"):
        q["extra"]["ao"] = 0.5  # pale cloth: the baked shade of the dress next to it is enough
F.save()
