"""Crag: huge berserker with a black topknot and beard, scars and a red stripe over the left eye, studded leather, fur mantle, red cape and sash, double-bladed axe."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts_orc import Orc
from parts import *
from parts_beard import Beard, Traced
from parts_man import man
from parts_props import *
import parts_body_crag as body

SKELETON = {
    "hip": (0.085, 0.571, -0.006), "knee": (0.121, 0.321, 0.020), "ankle": (0.143, 0.122, -0.009),
    "shoulder": (0.181, 0.866, 0.001), "neck": (0, 1.006, 0.006), "waist": 0.640,
    "elbow": (0.259, 0.721, -0.041), "hand": (0.306, 0.506, 0.030),
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": (0.330, 0.140), "base": (0.090, 0.130)},
    "cape": [(0.157, 0.877, -0.110), (0.251, 0.560, -0.110), (0.300, 0.208, -0.060)],
    "chains": {"tabard0": ("hips", 4, [(0.020, 0.615, 0.150), (0.020, 0.48, 0.172), (0.020, 0.310, 0.180)])},
}
F = Orc("crag", SKELETON, {
    "Skin": painted("crag_face.png", 0.62, faces=4), "Hair": painted("crag_hair.png", 0.50, 0.06), "Fur": painted("crag_fur.png", 0.85, 0.05),
    "Leather": matte("#502e24", 0.62), "Edge": matte("#814e35", 0.60), "Red": matte("#c2212b", 0.78), "Cloak": matte("#ad1823", 0.82), "Trousers": matte("#2b201f", 0.84),
    "Boot": matte("#4e2f23", 0.62), "Sole": matte("#2c2526", 0.70), "Steel": metal("#a9a6b2", 0.32, 0.75), "Toe": metal("#6f6d77", 0.46, 0.55), "Blade": metal("#d9d7e2", 0.20), "Dark": metal("#3a383d", 0.46, 0.35), "Wood": matte("#7a4326", 0.62),
    "Ivory": matte("#e8d8b4", 0.45), "Band": matte("#b8702c", 0.60), "Cord": matte("#2a1f1e", 0.7),
})
# ---------------------------------------------------------------- head
from head_crag import build_head
build_head(F, F.head(scale=0.83))

# ---------------------------------------------------------------- trunk
F.trunk([
    (.540, .136, .123, .116), (.635, .134, .135, .107),
    (.702, .142, .141, .112), (.745, .155, .145, .126),
    (.804, .175, .160, .139), (.844, .181, .158, .141),
    (.880, .172, .135, .131), (.916, .135, .098, .116),
    (.956, .088, .078, .087)], power=2.22)
F.cuirass(.599, .953, "Leather", rows=13, count=28)


def front(x, y, off=0.0):
    t = np.radians(np.linspace(-89, 89, 179))
    P, n = F.T.on(np.array([y]), np.array([np.interp(x, F.T.at(np.full(179, y), t)[:, 0], t)]), off)
    return P[0], n[0]


def line(name, points, w, h, off, mat="Edge", count=9):
    q = even(np.array([(b, c, 0) for b, c in points], float), np.linspace(0, 1, count))
    P, n = (np.array(z) for z in zip(*[front(x, y, off) for x, y, _ in q]))
    F.add(name, "torso", mat, *sweep(P, bar(w, h, 0.3), n, crease=42))


F.trunk_plate("breast", .681, lambda a: .789-.00006*a*a, -16,16,
              mat="Leather", off=.009, keel=.004, nu=7,nv=4,
              trim=("Edge","tlr",.008,.004))
for s in (1,-1):
    line("seam",[(.043*s,.781),(.100*s,.753),(.155*s,.721)],.010,.006,.003,count=8)
    line("seam",[(.066*s,.830),(.119*s,.805),(.164*s,.759)],.008,.005,.002,count=6)
    for x,y in ((.094,.779),(.085,.714)):
        c, n = front(x * s, y, 0.001)
        F.pyramid("stud", "torso", "Steel", c, n, 0.019, 0.021, 0.016)
# Red shirt: a crossed V over the leather.
F.trunk_plate("shirt", lambda a: 0.805 + 0.0016 * np.abs(a - 6), 0.915, -58, 58, mat="Red", off=0.0050, nu=17, nv=5, region="chest", thick=0.005)
F.trunk_plate("shirt", lambda a: 0.787 + 0.0022 * np.abs(a + 6), lambda a: 0.929 + 0.00012 * a, -46, 56, mat="Red", off=0.0100, nu=15, nv=4, region="chest", thick=0.006)
# Necklace with three teeth.
F.trunk_band("cord", lambda a: 0.872 + 0.00055 * np.abs(a), -62, 62, "Cord", 0.0160, 0.0150, 0.0220, 21, region="chest", round_=True)
for a, ln, r in ((0, 0.071, 0.0150), (20, 0.049, 0.0110), (-20, 0.049, 0.0110)):
    c, n = (z[0] for z in F.T.on(np.array([0.872 + 0.00055 * abs(a)]), np.radians([float(a)]), 0.023))
    F.tooth("tooth", "chest", [c + v3(0, 0.007, 0), c + v3(0, -ln * 0.5, 0.026), c + v3(0, -ln, 0.030)], r, steps=6)
    ring(F, "tooth_ring", "chest", "Edge", c + v3(0, -0.002, 0), v3(0, 1, 0), r * 1.08, 0.0032, 4, 8)
body.collar(F)
body.sash(F)


def end(name, x0, x1, w0, w1, y0, y1, z, jag, mat="Red", region="dyn:tabard0", nv=8, thick=0.010, bow=0.007):
    """Torn end of the sash: from x0 at the belt to x1 at the hem. z: (heights, distance in front); jag: drop of the hem across it."""
    v, u = np.linspace(0, 1, nv), np.linspace(-1, 1, len(jag))
    G = np.array([np.stack([x0 + (x1 - x0) * t + u * (w0 + (w1 - w0) * t), y0 + (y1 - y0) * t - np.array(jag) * smoothstep(0.6, 1, t), np.interp(y0 + (y1 - y0) * t, *z) - 0.012 * u ** 2 + bow * np.cos(u * 4 + 2 * t) * t], -1) for t in v])
    F.cloth(name, region, mat, G, thick, 60, (0, (y0 + y1) / 2, 0))


Z = ([0.28, 0.40, 0.50, 0.58, 0.66], [0.150, 0.181, 0.185, 0.181, 0.177])
end("sash_end", 0.009, -0.026, 0.030, 0.050, 0.640, 0.403, Z, (0.000, 0.012, 0.030, 0.010, -0.010))
end("sash_end", 0.044, 0.036, 0.024, 0.044, 0.640, 0.329, (Z[0], [q - 0.019 for q in Z[1]]), (0.034, 0.010, 0.016, -0.010, -0.016))
for sign in (1, -1):
    body.panels(F, sign)

body.cape(F)
T1, T2 = ("#5e442e", "#9a7655", "#d0ab84", "#b58f69"), ("#533b27", "#8a6849", "#c09b74", "#a6815d")
ribbons(F.picture("crag_fur.png"), [T1, T2, T1, ("#664b34", "#a4805e", "#dab792", "#c09b75"), T2, T1, T2, T1], dark=0.40, shine=0.65, at_=(0.45, 0.72))
body.mantle(F)

for s in (1, -1):
    t = TAG[s]
    body.arm(F, s)
    V = F.vambrace(s, r=(0.064, 0.067, 0.061, 0.049), start=0.19, end=0.737, count=16, crest=0.0, notch=0.0, mat="Leather", trims=(("Edge", 0.0170, 0.0065), ("Edge", 0.0170, 0.0065)), rows=5)
    el, wr, fa, out, side = F.forearm_frame(s)
    W_ = np.concatenate([V, V[:, :1]], 1)

    def spot(deg, k):
        p = at(W_, (deg % 360) / 360, k)
        return p, unit(p - el - fa * ((p - el) @ fa))
    pts = [spot(a, 0.52) for a in np.arange(0, 360, 22.5)]
    F.add("cuff_line", "farm", "Edge", *sweep(np.array([p + n * 0.001 for p, n in pts]), bar(0.0130, 0.0060, 0.3), np.array([n for _, n in pts]), closed=True, crease=45), side=t)
    for k, first, h in ((0.29, 0, 0.0220), (0.76, 36, 0.0180)):
        for i in range(5):
            p, n = spot(first + 72 * i, k)
            F.pyramid("cuff_stud", "farm", "Steel", p + n * 0.001, n, h * 0.85, h, 0.0130, up=fa, side=t)
    if s < 0:
        body.axe_hand(F)
    else:
        body.free_hand(F)
    body.boot(F, s)
body.breeches(F)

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
