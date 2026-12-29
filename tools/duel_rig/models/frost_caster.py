"""The Rime Acolyte: elf with white locks and a diamond on the brow, deep blue hood with a white border, white mantle with ice crystals, long robe, spell book."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_hair import Mane
from parts_magic import open_hand, rhomb_drop
from parts_orc import Orc
from parts_robe import bell_sleeve, collar, gown_chains, leave_away, panel
from parts_shroud import coat_half, loft, on_grid, shroud
from parts_tome import above_hand, loose_hand, open_tome
from parts_woman import lady

ROBE0, ROBE1, ROBE_Y, ROBE_Z = (0.090, 0.086), (0.2120, 0.1400), (0.650, 0.104), -0.010  # the skirt: half width and depth at the waist and at the hem
SKELETON = {
    "hip": (0.066, 0.590, 0.000), "knee": (0.084, 0.340, 0.008), "ankle": (0.102, 0.085, -0.010),
    "shoulder": (0.112, 0.787, -0.012), "elbow": (0.170, 0.684, -0.020), "hand": (0.218, 0.576, 0.014),
    "neck": (0, 0.917, -0.028), "waist": 0.655,
    "skirt": {"follow": 1.0, "swing": 0.22},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.160, "base": 0.060},
    "chains": gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.630, 0.104, ROBE0, ROBE1, z=ROBE_Z, joints=5, bulge=0.004),
}
F = Orc("frost_caster", SKELETON, {
    "Skin": painted("frost_caster_face.png", 0.60, 0.15, faces=4), "Hair": painted("frost_caster_hair.png", 0.55, 0.10),
    "Navy": matte("#1a2b82", 0.82, glow=0.03), "Sky": matte("#668bdc", 0.76, glow=0.02), "White": matte("#d3cad4", 0.80, glow=0.0), "Dark": matte("#0b1238", 0.90),
    "Ice": metal("#6aaef2", 0.16, 0.05, glow=0.12), "Pearl": metal("#f1f4fa", 0.24, 0.05, glow=0.12), "Silver": metal("#a9a6b2", 0.30, 0.40),
    "Boot": matte("#203399", 0.55), "Paper": matte("#f3ecec", 0.80),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
FACE = ((0.7755, 0.0080), (0.7800, 0.0190), (0.7863, 0.0295), (0.7933, 0.0375), (0.8020, 0.0460), (0.8106, 0.0520), (0.8280, 0.0580), (0.8450, 0.0610), (0.8625, 0.0630), (0.8800, 0.0640), (0.9000, 0.0640), (0.9200, 0.0620), (0.9500, 0.0560))
H = F.head(scale=0.81, **lady(FACE, ear=0, socket=1.2))
drawn_face(H, "frost_caster_face.png", "faces_frost_caster.png", marks=(200.3, 361.0, 480.0), outline=FACE, rose=0.12, gain=0.84, hide=[
    [(-0.026, 0.970), (0.026, 0.970), (0.022, 0.940), (0.0, 0.897), (-0.022, 0.940)],
    [(-0.075, 0.872), (-0.060, 0.872), (-0.056, 0.853), (-0.045, 0.836), (-0.075, 0.830)], [(0.075, 0.872), (0.061, 0.872), (0.057, 0.858), (0.049, 0.840), (0.075, 0.836)]])
ROWS = [(0.790, 0.090, 0.095, -0.100), (0.812, 0.114, 0.095, -0.122), (0.839, 0.138, 0.095, -0.134), (0.860, 0.148, 0.095, -0.138), (0.884, 0.151, 0.095, -0.144), (0.914, 0.145, 0.095, -0.158), (0.937, 0.134, 0.095, -0.161), (0.972, 0.121, 0.095, -0.152),
        (1.007, 0.112, 0.095, -0.133), (1.030, 0.101, 0.095, -0.121), (1.053, 0.087, 0.092, -0.107), (1.0765, 0.069, 0.084, -0.087), (1.092, 0.054, 0.060, -0.066), (1.103, 0.034, 0.026, -0.044), (1.108, 0.022, 0.008, -0.034)]
EDGE = [(0.790, 0.050), (0.836, 0.014), (0.846, -0.006), (0.860, -0.021), (0.884, -0.030), (0.914, -0.030), (0.937, -0.026), (0.960, -0.020), (0.984, -0.010), (1.007, 0.006), (1.030, 0.028), (1.050, 0.050), (1.066, 0.070), (1.078, 0.092), (1.100, 0.120)]
WIDEST = [(0.79, -0.070), (0.84, -0.080), (0.96, -0.088), (1.00, -0.070), (1.05, -0.040), (1.10, -0.030)]
hood = loft(ROWS, 1.9, WIDEST)
H.build(2300, hide=lambda c: ((H.place(c)[:, 1] > 1.050) & (hood(H.place(c)) > -0.012)) | ((c[:, 2] < -0.050) & (c[:, 1] > 0.80)))
H.pointed_ears(length=0.154, half=0.0275, way=(0.92, 0.20, -0.24), root=(0.062, 0.856, 0.004), inner=(0.86, 0.62, 0.56))
for s in (1, -1):  # closed points
    axis = unit(v3(0.92 * s, 0.20, -0.24))
    front = unit(v3(0.25 * s, 0, 1) - axis * (v3(0.25 * s, 0, 1) @ axis))
    up = np.cross(front, axis) * s
    k = np.linspace(0.90, 1.10, 6)
    q = v3(0.062 * s, 0.856, 0.004) + axis * 0.154 * k[:, None] + up * 0.154 * 0.11 * np.sin(np.pi * np.minimum(k, 1.05) / 2)[:, None] - front * 0.0050
    P, N = sweep(q, round_profile(8) * [0.0080, 0.0050], np.broadcast_to(front, q.shape), scale=[0.96, 0.84, 0.66, 0.46, 0.26, 0.02], crease=80)
    H.add("ear_tip", "Skin", P, N, np.full(P.shape[:2] + (2,), 0.004), ao=0.5)
V1, V2 = ("#7d7484", "#b5aab6", "#f4eef2", "#cbc0ca"), ("#6e6677", "#a398a6", "#e8dfe6", "#b9aeb9")
ribbons(F.picture("frost_caster_hair.png"), [V1, V2, V1, V2, V1, V2, V1, V2], shine=0.85, dark=0.75)
H.hair_cap(radii=(0.102, 0.090, 0.108), center=(0, 0.914, -0.022), cut=(0.950, 0.064, 0.78, 0.50), tint=0.55, tris=460, ears=False, uv=(0.06, 0.30))
M = Mane(H, seed=8)
X = lambda way: [((x - 200.3) * 0.000866, 0.879 - (y - 361) * 0.000866, None, z) for x, y, z in way]  # from the drawn face
C = dict(steps=14, sides=6, root=0.45, belly=0.45, point=1.6)
for w, h, way in (
        # Back to front: wisps behind the ears, the long tips, the hanging tips at the temples, the two great waves from the parting.
        (.0110, .009, ((110, 390, .012), (100, 420, .010), (92, 440, .012), (76, 452, .016))), (.0110, .009, ((292, 390, .012), (302, 420, .010), (308, 436, .012), (322, 450, .016))),
        (.0230, .016, ((150, 285, .050), (116, 312, .030), (104, 345, .010), (101, 385, -.006))), (.0230, .016, ((250, 285, .050), (285, 312, .030), (297, 345, .010), (300, 385, -.006))),  # the temples
        (.0200, .015, ((130, 300, -.010), (108, 350, -.034), (106, 420, -.040), (100, 470, -.036))), (.0200, .015, ((270, 300, -.010), (293, 350, -.034), (295, 420, -.040), (301, 470, -.036))),  # behind the ears
        (.0070, .006, ((116, 415, .044), (112, 435, .044), (108, 448, .046), (103, 456, .050))),
        (.0150, .012, ((116, 350, .040), (110, 405, .030), (120, 455, .030), (122, 494, .036))), (.0125, .011, ((285, 350, .040), (282, 405, .030), (274, 450, .034), (277, 482, .040))),
        (.0130, .011, ((286, 340, .030), (290, 390, .020), (298, 420, .016), (313, 432, .012))),
        (.0140, .011, ((128, 310, .056), (112, 345, .040), (102, 372, .022), (82, 389, .004))), (.0140, .011, ((275, 310, .056), (292, 345, .040), (301, 372, .022), (316, 389, .004))),
        (.0145, .012, ((136, 322, .060), (118, 355, .050), (120, 386, .046), (144, 407, .052))), (.0130, .011, ((267, 325, .060), (283, 355, .050), (280, 384, .046), (261, 403, .052))),
        (.0240, .018, ((186, 272, .084), (150, 283, .088), (118, 312, .070), (92, 337, .046), (64, 329, .026))), (.0235, .018, ((215, 272, .084), (252, 283, .088), (284, 308, .070), (304, 330, .046), (315, 346, .026))),
        (.0150, .013, ((182, 282, .086), (160, 297, .090), (138, 322, .082), (112, 340, .070))), (.0140, .013, ((220, 282, .086), (240, 296, .090), (262, 322, .082), (286, 336, .070)))):
    M.front(X(way), w, h, **C)
M.done()

folds = lambda p: sum(k * np.exp(-((p[..., 1] - y + a * np.abs(p[..., 0]) ** 1.5) / w) ** 2) for y, a, w, k in ((0.868, -2.4, 0.013, 0.010), (0.962, -1.6, 0.013, 0.008), (1.040, -2.2, 0.012, 0.006))) * smoothstep(-0.05, -0.10, p[..., 2]) * smoothstep(0.105, 0.060, np.abs(p[..., 0])) + 0.03 * smoothstep(1.107, 1.114, p[..., 1])
shroud(F, ROWS, EDGE, "Navy", ("White", 0.0270, 0.0080), "Dark", power=1.9, widest=WIDEST, solid=1.076, tris=1900, dent=folds)
# The tail of the hood curls over behind.
TAIL = [v3(0.004, 1.062, -0.020), v3(-0.018, 1.080, -0.058), v3(-0.030, 1.072, -0.098), v3(-0.032, 1.046, -0.124), v3(-0.030, 1.018, -0.132)]
tail = lambda p: chain(p, TAIL, [0.030, 0.036, 0.034, 0.027, 0.014], 0.012)
P, N = field_mesh(tail, (-0.09, 0.98, -0.18), (0.06, 1.13, 0.03), 0.0055, 520)
keep = hood(P.mean(1)) > -0.010
F.add("hood_tail", "head", "Navy", P[keep], N[keep], ao=0.8)

F.gem("brow_gem", "head", "Ice", v3(0, 1.0300, 0.0830), v3(0, 0.26, 1), UP, 0.0185, 0.0330, 0.0130, ao=0.0)
F.gem("brow_gem_back", "head", "Ice", v3(0, 1.0300, 0.0830), v3(0, -0.26, -1), UP, 0.0185, 0.0330, 0.0060, ao=0.3)
for s in (1, -1):
    rhomb_drop(F, v3(0.0900 * s, 0.9500, -0.0360), v3(0.35 * s, 0, 1), size=(0.0120, 0.0225), gem="Ice", mat="Silver", beads=(0.0080, 0.0055, 0.0036), tail=0, wire=0.0012, name="ear_drop", ao=0.1)

# ---------------------------------------------------------------- body
F.trunk([(0.560, 0.088, 0.084, 0.080), (0.655, 0.080, 0.080, 0.070), (0.720, 0.090, 0.086, 0.078), (0.770, 0.098, 0.082, 0.078), (0.815, 0.082, 0.060, 0.064), (0.870, 0.046, 0.042, 0.042)])
F.cuirass(0.640, 0.840, "Navy", rows=8, count=26)
F.trunk_plate("chest_white", 0.690, 0.775, -26, 26, "White", off=0.005, bulge=0, nu=7, nv=4, thick=0.004)
for y, w, off in ((0.6640, 0.0360, 0.005), (0.6960, 0.0340, 0.007)):
    F.trunk_band("sash", y, 0, 360, "Sky", w, 0.0090, off, 28, closed=True)

# Long robe: a sky blue stripe and a white hem lie on it, peplum above.
def on_robe(G, v0, v1, mat, lift, name, nv=2, **k):
    """A band of other cloth on the skirt between two shares of its length."""
    n = surface_normals(G, (0, 0.40, ROBE_Z))
    u = np.linspace(0, 1, G.shape[1])
    Q = np.array([[at(G, a, v) + unit(at(n, a, v)) * lift for a in u] for v in np.linspace(v0, v1, nv)])
    F.cloth(name, "gown:robe", mat, Q, 0.005, 60, (0, 0.40, ROBE_Z), None, **k)
    return Q


share = lambda y: (ROBE_Y[0] - y) / (ROBE_Y[0] - ROBE_Y[1])
for s in (1, -1):
    G = coat_half(F, s, *ROBE_Y, ROBE0, ROBE1, (0, 0), (180.4, 180.4), "gown:robe", "Navy", z=ROBE_Z, folds=4, fold=0.012, nu=25, nv=10)
    S = on_robe(G, share(0.2440), share(0.2130), "Sky", 0.0035, "robe_stripe")
    on_robe(G, share(0.1780), share(0.1640), "Sky", 0.0035, "robe_line")
    W = on_robe(G, share(0.1720), 1.004, "White", 0.0075, "robe_hem", 3)
    c, n = on_grid(S, (0, 0.40, ROBE_Z), 0.001)(0.121 * s, 0.2285)
    F.gem("robe_gem", "gown:robe", "Pearl", c, n, UP, 0.0215, 0.0265, 0.0110, ao=0.0)
    coat_half(F, s, 0.664, 0.5700, (0.0965, 0.0940), (0.1290, 0.1100), (18, 17), (180.4, 180.4), "gown:robe", "Sky", z=-0.004, folds=0, fold=0, nu=13, nv=5, thick=0.007, name="peplum")
    # White ribbons that hang at the side.
    for a0, a1, y1, w in ((58, 66, 0.392, 0.0135), (118, 122, 0.400, 0.0135)):
        L, R = [], []
        for v in np.linspace(0, 1, 5):
            y, a = 0.640 + (y1 - 0.640) * v, D(a0 + (a1 - a0) * v)
            f = share(y)
            out = np.interp(y, [0.40, 0.56, 0.60, 0.64], [0.012, 0.031, 0.029, 0.019])
            r = [ROBE0[i] + (ROBE1[i] - ROBE0[i]) * f + out for i in (0, 1)]
            p, t = v3(s * r[0] * math.sin(a), y, r[1] * math.cos(a) + ROBE_Z), unit(v3(s * r[0] * math.cos(a), 0, -r[1] * math.sin(a)))
            L.append(p - t * w * (0.8 + 0.3 * v) + UP * (0.012 if v == 1 else 0)), R.append(p + t * w * (0.8 + 0.3 * v))
        panel(F, "ribbon", "gown:robe", "White", L, R, nu=3, nv=7, thick=0.006)
F.gem("robe_gem", "gown:robe", "Pearl", v3(0, 0.2285, ROBE_Z - ROBE0[1] - (ROBE1[1] - ROBE0[1]) * share(0.2285) - 0.004), v3(0, 0.1, -1), UP, 0.0215, 0.0265, 0.0110, ao=0.0)

front = [(0.712, 0.1000), (0.640, 0.1040), (0.560, 0.1180), (0.420, 0.1270), (0.282, 0.1390)]
wide = [0.0400, 0.0420, 0.0460, 0.0570, 0.0670]
Q = panel(F, "tabard", "gown:robe", "Sky", [(w, y, z) for w, (y, z) in zip(wide, front)], [(-w, y, z) for w, (y, z) in zip(wide, front)], bulge=0.004, trim=("White", "lbr", 0.0215, 0.0055), nu=7, nv=12, point=0.101)
on = on_grid(Q, off=0.001)
for y in (0.622, 0.499, 0.385, 0.289):
    c, n = on(0.0, y)
    F.gem("tabard_gem", "gown:robe", "Pearl", c, n, UP, 0.0190, 0.0285, 0.0120, ao=0.0)
c, n = on(0.0, 0.6985)
F.add("tabard_top", "gown:robe", "Navy", *sweep(np.array([c + v3(-0.0225, 0, 0.0005), c + v3(0.0225, 0, 0.0005)]), bar(0.0230, 0.0040, 0.2), n))

# Collar with its yoke, mantle with an open front, stones and ice.
collar(F, [(0.0410, 0.0430, 0.0370, 0.8890, -0.002), (0.0425, 0.0450, 0.0385, 0.8600, -0.002), (0.0540, 0.0530, 0.0470, 0.8430, -0.002), (0.0740, 0.0670, 0.0580, 0.8290, -0.002), (0.0800, 0.0800, 0.0620, 0.7950, -0.002)], "White", None, slit=1.2, count=31)
HW, YS = (0.0600, 0.1080, 0.1440, 0.1660, 0.1800, 0.1860), (0.8500, 0.8460, 0.8290, 0.8040, 0.7760, 0.7590)
FRONT, BACK = (0.0800, 0.0860, 0.0920, 0.0960, 0.0980, 0.0990), (0.0560, 0.0700, 0.0820, 0.0920, 0.0990, 0.1040)
YF, YP, YB = (0.8000, 0.7950, 0.7890, 0.7830, 0.7770, 0.7700), (0.8300, 0.8190, 0.8000, 0.7780, 0.7550, 0.7330), (0.8470, 0.8300, 0.7980, 0.7580, 0.7120, 0.6600)
G = []
for v in np.linspace(0, 5, 11):
    x, ys, f, b, y0, yp, yb = (np.interp(v, range(6), q) for q in (HW, YS, FRONT, BACK, YF, YP, YB))
    a = np.radians(np.linspace(0, 360, 45))
    sn, cs = np.sin(a), np.cos(a)
    q = np.abs(sn) ** 0.95
    y = np.where(cs > 0, np.interp(q, [0, 0.42, 1], [y0, yp, ys]), yb + (ys - yb) * q)
    G.append(np.stack([x * np.sign(sn) * q, y, np.where(cs > 0, f, b) * np.sign(cs) * np.abs(cs) ** 0.95 - 0.004], -1))
G = np.array(G)
F.cloth("mantle", "capelet", "White", G, 0.007, 60, (0, 0.72, 0), ("Sky", "b", 0.0230, 0.0045))
part = G[0][np.r_[34:44, 0:11]]
out = unit(part * [1, 0, 1] + [0, 0.045, 0.02])
F.add("mantle_line", "capelet", "Sky", *sweep(part + out * 0.002 + v3(0, 0.001, 0), bar(0.0130, 0.0080, 0.3), out, crease=50))
F.add("hood_fold", "capelet", "Navy", *sweep(part * [0.94, 1, 0.95] + v3(0, 0.0130, 0), bar(0.0180, 0.0100, 0.4), out, crease=60))
on = on_grid(G[:, np.r_[32:44, 0:13]], (0, 0.72, 0), 0.001)
for x in (0.0800, -0.0800):
    c, n = on(x, 0.7800)
    F.gem("mantle_gem", "capelet", "Ice", c, n, UP, 0.0125, 0.0160, 0.0080, ao=0.0)
F.gem("brooch", "capelet", "Ice", v3(0, 0.7890, 0.0960), v3(0, 0.15, 1), UP, 0.0170, 0.0215, 0.0130, ao=0.0)
F.gem("chest_gem", "chest", "Ice", v3(0, 0.7420, 0.1000), v3(0, 0.05, 1), UP, 0.0150, 0.0205, 0.0120, setting="Silver", setting_w=0.0060, ao=0.0)


def crystal(foot, tip, w, high=0.60, turn=0.0):
    """Six-sided column of ice that widens to its shoulder and ends in a point."""
    foot, tip = v3(*foot), v3(*tip)
    d = unit(tip - foot)
    x = unit(np.cross(d, v3(0, 0, 1)))
    z = np.cross(x, d)
    q = np.linspace(0, 2 * np.pi, 6, endpoint=False) + turn
    R = np.array([foot + d * np.linalg.norm(tip - foot) * t + (x * np.cos(q)[:, None] + z * np.sin(q)[:, None]) * w * k for t, k in ((0, 0.55), (high, 1.0), (1, 0.03))])
    P = facing(grid_tris(R, wrap_u=True), grid_tris(R - (foot + tip) / 2, wrap_u=True))
    F.add("shoulder_ice", "capelet", "Ice", P, corner_normals(P, 8), ao=0.15)


crystal((0.0580, 0.8060, 0.0560), (0.0700, 0.8760, 0.0460), 0.0180, 0.56, 0.3)
crystal((0.0800, 0.8120, 0.0260), (0.1190, 0.9200, 0.0050), 0.0235, 0.66, 0.1)
crystal((0.1100, 0.8240, 0.0020), (0.1480, 0.8900, -0.0080), 0.0145, 0.50, 0.2)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    bell_sleeve(F, s, r=(0.037, 0.043, 0.047, 0.055), mat="Navy", inner="Dark", to=0.88, sag=0.006, wrinkles=0.0010, cuff=("White", 0.0360, 0.0080), band=("Sky", 0.0190, 0.0045, 0.0360))
    F.limb_wrap(s, F.j("farm_" + TAG[s]), F.j("hand_" + TAG[s]), 0.45, 1.02, (0.0300, 0.0275), "White", "farm", folds=0, h=0.0, name="glove_cuff")
open_hand(F, -1, "White", 1.0, tris=800, tint=(0.80, 0.78, 0.86))
loose_hand(F, 1, "White", 1.0, tris=800, tint=(0.80, 0.78, 0.86))

# ---------------------------------------------------------------- legs
F.trousers("Navy", hip_r=(0.078, 0.045, 0.062), r=(0.031, 0.026, 0.029, 0.033), folds=0.0, tris=560, to=0.92)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.285)  # above, the bent knee would come through the robe
for s in (1, -1):
    F.stomper(s, size=(0.64, 0.80, 0.74), mat="Boot", toe="Boot", sole="Boot", rivets=(), tint=(1.0, 0.86), tris=600, top=0.105)
    F.leg_ring("boot_shaft", s, "Boot", ((0.036, 0.112), (0.042, 0.107), (0.045, 0.098), (0.048, 0.086), (0.049, 0.070)), count=18)

# ---------------------------------------------------------------- book
FRAME = [([(0.14, -0.40), (0.88, -0.40)], 0.010), ([(0.88, -0.40), (0.88, 0.40)], 0.010), ([(0.88, 0.40), (0.14, 0.40)], 0.010), ([(0.14, 0.40), (0.14, -0.40)], 0.010)]
B = above_hand(F, 0.086, 0.036)
open_tome(F, B, page=(0.096, 0.150), rise=24, cover="White", metal_="Sky", emblem=FRAME, ink="Sky", corner=0.024)
c, X_, Y_, Z_ = B
r = D(24)
for s in (1, -1):  # the stone on each cover
    n = -(Y_ * math.cos(r) - X_ * s * math.sin(r))
    F.gem("cover_gem", "weapon", "Ice", c + X_ * s * (0.012 + 0.054 * math.cos(r)) + Y_ * 0.054 * math.sin(r) + n * 0.0005, n, Z_, 0.0220, 0.0340, 0.0070, setting="Silver", setting_w=0.0045, ao=0.0)
    for z in (0.060, -0.060):
        F.gem("cover_gem", "weapon", "Ice", c + X_ * s * (0.012 + 0.054 * math.cos(r)) + Y_ * 0.054 * math.sin(r) + Z_ * z + n * 0.0040, n, Z_, 0.0090, 0.0125, 0.0045, ao=0.0)
F.save()
