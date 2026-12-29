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
from head_frost_caster import build_head
H = F.head(scale=0.81)
build_head(F, H)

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
