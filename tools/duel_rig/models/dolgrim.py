"""Dolgrim, the siege engineer: dwarf with a flat cap and a lens, black beard in two copper clasps, studded purple coat, quiver with bolts and a rule, crossbow with a windlass."""
import os

from face_drawn import drawn_face, gaussian
from hair_paint import ribbons
from parts import *
from parts_beard import Traced
from parts_bow import arrow, quiver
from parts_crossbow import brick, crossbow_table, siege_crossbow
from parts_curls import curl
from parts_finery import buckle, strap
from parts_man import man
from parts_props import ring, stand_collar, turned_piece

S = 1.70
NECK = v3(0, 0.569, -0.100)
W = lambda *p: tuple(NECK + (v3(*p) - v3(0, 0.801, -0.042)) * S)
SKELETON = {
    "skirt": {"follow": 1.0},
    "hip": (0.088, 0.330, 0.000), "knee": (0.120, 0.205, 0.012), "ankle": (0.138, 0.088, -0.014),
    "shoulder": (0.150, 0.535, -0.010), "elbow": (0.232, 0.425, -0.020), "hand": (0.272, 0.272, 0.030),
    "neck": tuple(NECK), "waist": 0.390,
    "weapon": crossbow_table(0.452, 0.330, 0.155),
    "chains": {f"hairbraid{i}": ("head", 3, [W(0.048 * s, 0.742, 0.118), W(0.048 * s, 0.700, 0.124), W(0.048 * s, 0.630, 0.116)]) for i, s in ((0, 1), (1, -1))},
}
F = Fighter("dolgrim", SKELETON, {
    "Skin": painted("dolgrim_face.png", 0.60, faces=4), "Hair": painted("dolgrim_hair.png", 0.62, 0.08), "Beard": painted("dolgrim_beard.png", 0.78, 0.12), "BeardFront": painted("dolgrim_mass.png", 0.60),
    "Coat": matte("#5a4a58", 0.80), "Under": matte("#4a3c48", 0.82), "Hem": matte("#b89c8c", 0.80), "Cap": matte("#645a28", 0.88), "CapDark": matte("#524a1f", 0.88), "Sign": matte("#c89a56", 0.84), "Dark": matte("#2b2327", 0.8),
    "Leather": matte("#7a4328", 0.62), "Glove": matte("#6d3b27", 0.64), "Boot": matte("#6c3c28", 0.60), "Sole": matte("#3a2b2c", 0.72), "Trousers": matte("#3c2a25", 0.84),
    "Gold": metal("#eda22c", 0.34, 0.35), "Copper": metal("#e0763a", 0.30, 0.50), "Iron": metal("#8d858f", 0.42, 0.55), "Rivet": metal("#b9b0b8", 0.32, 0.60), "Glass": matte("#9aa0b4", 0.14), "Shine": matte("#e6e4ee", 0.2),
    "Wood": matte("#a85f2c", 0.55), "Rail": matte("#bf7236", 0.52), "Wrap": matte("#4a2c24", 0.66), "Rope": matte("#dca658", 0.80), "Rule": matte("#e0a23a", 0.50),
})
PX = 0.103 / 147  # one pixel of the drawn face in the head's space
hx, hy = (lambda c: (c - 192) * PX), (lambda r: 0.879 - (r - 306) * PX)

# ---------------------------------------------------------------- head
FACE = ((0.7730, 0.0200), (0.7780, 0.0340), (0.7900, 0.0510), (0.8000, 0.0590), (0.8200, 0.0670), (0.8400, 0.0690), (0.8600, 0.0690), (0.8800, 0.0690), (0.9000, 0.0680), (0.9200, 0.0650), (0.9400, 0.0580))
H = F.head(scale=S, **man(FACE, width=0.84, ear=0, socket=1.6, soft=0.45, neck=(0.052, 0.050), nose={"y": 0.8540, "z": 0.1190, "tip": 0.0170, "bridge": 0.0090, "wing": 0.0115, "wing_x": 0.0165}))
# The beard begins right under the lip: the chin itself is part of it, and the open mouths are painted on it.
CHIN = lambda f: lambda p: join(f(p), ball(p, (0, 0.7820, 0.0740), (0.0500, 0.0300, 0.0440)), 0.012)


def band_y(x, z):
    """Height of the cap's lower edge: it leans to the right ear and to the nape."""
    return 0.914 + 0.14 * x + 0.24 * z


EAR, EAR_M = v3(0.0810, 0.8600, 0.0140), rot((0, 0, 1), -8) @ rot((0, 1, 0), -34)


def ear(p):
    """Big round ear that stands off the head."""
    e = (mirror(p) - EAR) @ EAR_M
    d = carve(ball(e, (0, 0, 0), (0.0100, 0.0245, 0.0185)), ball(e, (0.0105, 0.002, 0.001), (0.0085, 0.0165, 0.0115)), 0.004)
    return join(d, ball(e, (0.0045, -0.004, 0.0095), (0.0050, 0.0070, 0.0050)), 0.004)


G1, G2 = ("#5e545c", "#8f8590", "#d2c8d0", "#b9aeb8"), ("#534a52", "#7f7580", "#c2b7c0", "#a89da8")
# Dark plum as drawn, a little warmer: the light of the duel is blue.
D1, D2, D3 = ("#1f1718", "#443739", "#7e696e", "#4d3f42"), ("#1a1213", "#3a2e2f", "#69575a", "#433537"), ("#231a1b", "#4c3e41", "#8a757a", "#574749")
# Cap: a soft puffy crown over a leather band, a stiff peak, a lens on a hinge.
UP_ = unit(v3(-0.14, 1, -0.26))
CAP_C = v3(0.004, 0.945, 0.009)
RX, RZ, CZ = 0.0880, 0.0850, 0.0130  # the leather band: half width, half depth, middle


def crown(p):
    q = p - CAP_C
    w = 0.0030 * np.sin(q[..., 0] * 62 + q[..., 2] * 25 + 0.6) + 0.0024 * np.sin(q[..., 2] * 78 - q[..., 0] * 34)
    d = join(ball(p, CAP_C + v3(-0.004, 0.002, -0.002), (0.1070, 0.0400, 0.0960)), ball(p, CAP_C + v3(0.002, 0.018, 0.004), (0.080, 0.040, 0.074)), 0.022)
    d = join(d, ball(p, CAP_C + v3(-0.070, -0.022, -0.010), (0.044, 0.030, 0.060)), 0.022)
    return common(d - w, band_y(p[..., 0], p[..., 2]) + 0.004 + 0.009 * smoothstep(0.0, 0.06, p[..., 2]) - p[..., 1], 0.010)


def on_cap(x, y, off=0.0):
    p, n = reach(crown, v3(x, y, -0.008)[None], v3(0, 0, 1)[None], 0.2)
    return p[0] + n[0] * off, n[0]


# The bright zigzag on the crown, pixel by pixel from the drawn face.
SIGN = np.array([(hx(c), hy(r)) for c, r in ((107, 198), (131, 166), (152, 150), (142, 165), (170, 158), (211, 147), (189, 160), (212, 160), (241, 165), (205, 174), (164, 183), (175, 170), (149, 179), (157, 169), (130, 180))])


def lay_on(outline, mat, name, off, step=0.007):
    """Flat patch laid on the crown: outline and a grid of points inside it as triangles, every corner put on the cloth."""
    from mathutils import Vector
    from mathutils.geometry import delaunay_2d_cdt
    n = len(outline)
    edge = np.concatenate([outline + (np.roll(outline, -1, 0) - outline) * t for t in (0.0, 0.34, 0.67)]).reshape(3, n, 2).transpose(1, 0, 2).reshape(-1, 2)
    lo, hi = outline.min(0), outline.max(0)
    g = np.stack(np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step)), -1).reshape(-1, 2)
    k = np.zeros(len(g), bool)
    for (ax, ay), (bx, by) in zip(outline, np.roll(outline, -1, 0)):
        if ay != by:
            k ^= ((ay > g[:, 1]) != (by > g[:, 1])) & (g[:, 0] < (bx - ax) * (g[:, 1] - ay) / (by - ay) + ax)
    g = g[k]
    g = g[np.linalg.norm(g[:, None] - edge[None], axis=-1).min(1) > step * 0.45]
    v, _, faces, *_ = delaunay_2d_cdt([Vector(q) for q in np.concatenate([edge, g])], [], [list(range(len(edge)))], 1, 1e-6)
    v = np.array([tuple(q) for q in v])
    p, m = reach(crown, np.column_stack([v, np.full(len(v), CAP_C[2])]), np.tile(v3(0, 0, 1), (len(v), 1)), 0.2)
    f = np.array([list(q) for q in faces])
    P, N = (p + m * off)[f], m[f]
    turned = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * N.mean(1)).sum(-1) < 0
    P[turned], N[turned] = P[turned][:, ::-1], N[turned][:, ::-1]
    H.add(name, mat, P, N, ao=0.2)


def on_band(deg, off=0.0, up=0.006):
    t = D(deg)
    p = v3(RX * math.sin(t), 0, RZ * math.cos(t) + CZ)
    p[1] = band_y(p[0], p[2])
    n = unit(v3(math.sin(t), 0, math.cos(t)))
    return p + UP_ * up + n * off, n


LENS, LN = v3(hx(293), hy(168), 0.082), unit(v3(0.42, 0.05, 1))


def ground(p):
    a_ = np.degrees(np.abs(np.arctan2(p[..., 0], p[..., 2] + 0.018)))
    low = np.interp(a_, (44, 52, 62, 84, 100, 112, 130, 180), (0.970, 0.905, 0.892, 0.890, 0.872, 0.850, 0.846, 0.846))
    return common(common(H.field(p) - 0.0050, low - p[..., 1], 0.004), p[..., 1] - band_y(p[..., 0], p[..., 2]) + 0.002, 0.004)


def nape(*way):
    """Points on the back of the head: (degrees from its middle, height in centimetres, above the skin)."""
    g = []
    for a_, y, h in way:
        p, n = reach(H.field, v3(0, y * 0.01, -0.010)[None], v3(math.sin(D(a_)), 0, -math.cos(D(a_)))[None], 0.16)
        g.append(tuple((p[0] + unit(n[0] * [1, 0.3, 1]) * h * 0.01) * 100))
    return g


# Beard: one mass from the cheeks and the lip, creased in the middle, parted only low down into two tails in copper clasps.
LOBE = [(0.0520, 0.8300, 0.0500), (0.0450, 0.7950, 0.0830), (0.0430, 0.7620, 0.1050), (0.0478, 0.7330, 0.1165)]
RAD = [0.0400, 0.0470, 0.0450, 0.0275]


def mouth(p):
    """How far a point lies outside the opening for the painted mouths, seen from ahead."""
    x, y = np.maximum(np.abs(p[..., 0]) - 0.0300, 0), np.maximum(np.abs(p[..., 1] - 0.8060) - 0.0150, 0)
    return np.hypot(x, y) - 0.0160


def lift(m):
    """The beard rises from the chin without an edge."""
    return np.where(m < 0, m, 0.5 * m + 1.5 * m * m / (np.abs(m) + 0.020))


def beard(p):
    q = mirror(p)
    d = chain(q, [v3(*c) for c in LOBE], RAD, 0.012)
    d = join(d, ball(q, (0.062, 0.838, 0.036), (0.024, 0.030, 0.040)), 0.02)
    return np.where(p[..., 2] > 0.03, common(d, H.field(p) - lift(mouth(p)), 0.004), d)


def mass_picture(path, size=(576, 512), frame=(72, 392, 312, 552)):
    """The drawn beard as it is seen from ahead, without moustache, clasps and coat: those spots take the colour next to them."""
    from PIL import Image, ImageDraw
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "drawn", "faces_dolgrim.png")
    c = np.asarray(Image.open(here).convert("RGB").crop(frame).resize(size, Image.BICUBIC), float)
    k = size[0] / (frame[2] - frame[0]), size[1] / (frame[3] - frame[1])
    half = [(192, 404), (162, 405), (140, 407), (114, 415), (92, 430), (80, 446), (77, 470), (78, 488), (84, 506), (94, 522), (102, 520), (112, 516), (164, 516), (176, 516), (190, 498)]
    m = Image.new("L", size, 0)
    for side in (1, -1):
        ImageDraw.Draw(m).polygon([((192 + (x - 192) * side - frame[0]) * k[0], (y - frame[1]) * k[1]) for x, y in half], fill=255)
    m = np.asarray(m, float) / 255
    out, have = c * m[..., None], m.copy()
    for r_ in (4, 10, 24, 60, 160):
        w = gaussian(m, r_)
        f = np.stack([gaussian(c[..., i] * m, r_) for i in range(3)], -1) / np.maximum(w, 1e-6)[..., None]
        a_ = np.clip(w / 0.02, 0, 1) * (1 - have)
        out, have = out + f * a_[..., None], have + a_
    out = out / np.maximum(have, 1e-3)[..., None]
    spot = lambda x, y: np.stack([(192 + x / PX - frame[0]) / (frame[2] - frame[0]), (306 + (0.879 - y) / PX - frame[1]) / (frame[3] - frame[1])], -1)
    # The painted chin has gone through drawn_face(): the same tone here, or its edge would show.
    gx, gy = np.meshgrid(np.linspace(-0.030, 0.030, 25), np.linspace(0.778, 0.800, 12))
    g = np.stack([gx, gy, 0 * gx], -1)
    g[..., 2] = reach(H.field, np.stack([gx, gy, 0 * gx + 0.02], -1), np.broadcast_to(v3(0, 0, 1), g.shape), 0.2)[0][..., 2]
    face_ = np.asarray(Image.open(F.picture("dolgrim_face.png")).convert("RGB"), float)
    face_ = face_[:, :face_.shape[1] // 4]
    uv = H.label(g)
    there = face_[(uv[..., 1] * (face_.shape[0] - 1)).astype(int), (uv[..., 0] * (face_.shape[1] - 1)).astype(int)]
    here = spot(gx, gy)
    here = out[(here[..., 1] * (size[1] - 1)).astype(int), (here[..., 0] * (size[0] - 1)).astype(int)]
    tone = np.median(there.reshape(-1, 3), 0) / np.median(here.reshape(-1, 3), 0)
    print("tone of the chin against the drawing", tone.round(3))
    Image.fromarray((out * tone).clip(0, 255).astype(np.uint8)).save(F.picture(path), optimize=True)
    return spot


def around(P):
    """Sideways place in the drawing: as seen from ahead in front, then on round the lobe and back again behind it."""
    L_, R_ = np.array(LOBE)[::-1], np.array(RAD)[::-1]
    cx, cz, rr = (np.interp(P[..., 1], L_[:, 1], q) for q in (L_[:, 0], L_[:, 2], R_))
    x = np.abs(P[..., 0])
    t = np.arctan2(x - cx, P[..., 2] - cz)
    e = D(50)
    u = np.where(t < e, x, np.maximum(x, cx + rr * np.sin(e)) * 0 + cx + rr * np.sin(e) + rr * np.cos(e) * (t - e))
    u = np.where(u > 0.078, 0.156 - u, u)
    return np.clip(u, 0.004, 0.078) * np.where(P.mean(-2, keepdims=True)[..., 0] < 0, -1, 1)


both = lambda p: np.minimum(beard(p), H.field(p))
DEEP = np.linspace(0.19, -0.02, 211)


def lay(*way):
    """Points over beard and cheek as seen from ahead: (sideways, height, above it) in centimetres; a fourth number is the
    distance forward itself. Beyond the edge of the beard the lock goes on at the depth of the edge."""
    g, last = [], 0.05
    for x, y, h, *z in way:
        p = np.column_stack([np.full(len(DEEP), x * 0.01), np.full(len(DEEP), y * 0.01), DEEP])
        on = both(p) < 0
        if z:
            last = z[0] * 0.01
        elif on.any():
            last = DEEP[int(np.argmax(on))] + h * 0.01
        else:
            last -= 0.012
        g.append((x, y, last * 100))
    return g


def flank(*way):
    """Points on the side of the beard: (forward, height, above it) in centimetres."""
    g = []
    for z, y, h in way:
        p, n = reach(both, v3(0, y * 0.01, z * 0.01)[None], v3(1, 0, 0)[None], 0.16)
        g.append(tuple((p[0] + n[0] * h * 0.01) * 100))
    return g


def face():
    """Skin with the four painted faces, and the ears."""
    H.field = CHIN(H.field)
    if H.soft:
        H.soft = (CHIN(H.soft[0]), H.soft[1])
    drawn_face(H, "dolgrim_face.png", "faces_dolgrim.png", marks=(192, 306, 453), outline=((0.7550, 0.0700), (0.8000, 0.0700), *FACE[4:]), cheek=(0.030, 0.866),
               hide=[[(-0.09, 0.9180), (0.09, 0.9180), (0.09, 0.97), (-0.09, 0.97)]] + [[(0.0545 * s, 0.960), (0.0530 * s, 0.868), (0.0470 * s, 0.838), (0.0200 * s, 0.846), (0.0180 * s, 0.832), (0.0500 * s, 0.822), (0.0680 * s, 0.806), (0.0680 * s, 0.750), (0.090 * s, 0.750), (0.090 * s, 0.960)] for s in (1, -1)],
               keep=[[(0.030 * s, 0.868), (0.050 * s, 0.868), (0.050 * s, 0.856), (0.030 * s, 0.856)] for s in (1, -1)] + [[(-0.047, 0.826), (0.047, 0.826), (0.062, 0.806), (0.062, 0.758), (-0.062, 0.758), (-0.062, 0.806)]])
    # The back of the skull lies closer than usual, the cap sits low on it.
    skull = H.field
    H.field = lambda p: skull(np.stack([p[..., 0], p[..., 1], np.where((p[..., 2] < -0.02) & (p[..., 1] > 0.80), -0.02 + (p[..., 2] + 0.02) * (1 + 0.72 * smoothstep(0.81, 0.87, p[..., 1])), p[..., 2])], -1))
    H.build(1700, hide=lambda c: (c[:, 1] > band_y(c[:, 0], c[:, 2]) - np.where(c[:, 2] < -0.02, 0.012, 0.001)) | (c[:, 1] < 0.760) & (c[:, 2] > 0.010) | (c[:, 1] < 0.802) & (c[:, 2] < 0.0) | (c[:, 2] < -0.045) & (c[:, 1] > 0.82))
    for s in (1, -1):
        P, N = field_mesh(ear, EAR * [s, 1, 1] - 0.032, EAR * [s, 1, 1] + 0.032, 0.0030, 260)
        e = (mirror(P) - EAR) @ EAR_M
        deep = np.clip(-ball(e, (0.0105, 0.002, 0.001), (0.0085, 0.0165, 0.0115)) / 0.003 + 0.5, 0, 1)
        H.add("ear", "Skin", P, N, np.full(P.shape[:2] + (2,), 0.004), 1 - deep[..., None] * v3(0.22, 0.42, 0.46), ao=0.4)
    ribbons(F.picture("dolgrim_hair.png"), [G1, G2, G1, D1, D2, D3, D1, D2], dark=0.42, shine=0.60)
    ribbons(F.picture("dolgrim_beard.png"), [D1, D2, D3, D1, D3, D2, D1, D3], dark=0.45, shine=0.55, at_=(0.34, 0.62))


def cap():
    """Cap with band, peak, zigzag, plates and the lens."""
    P, N = field_mesh(crown, CAP_C - 0.125, CAP_C + 0.125, 0.0060, 1150)
    H.add("cap", "Cap", P, N, ao=0.8)
    a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    base = np.stack([RX * np.sin(a), 0 * a, RZ * np.cos(a) + CZ], -1)
    base[:, 1] = band_y(base[:, 0], base[:, 2])
    out = unit(base * [1, 0, 1] - v3(0, 0, CZ))
    F.add("cap_band", "head", "Leather", *sweep(H.place(base + UP_ * 0.006), bar(0.0245 * S, 0.0060 * S, 0.3), out, closed=True, crease=42))
    q = np.radians(np.linspace(-84, 84, 21))
    rows = []
    for t in np.linspace(0, 1, 5):
        r = 0.034 * t * np.cos(q * 1.02) ** 0.6
        g = np.stack([(RX + r) * np.sin(q) * (1 + 0.04 * t), 0 * q, (RZ + r) * np.cos(q) + CZ], -1)
        g[:, 1] = band_y(base[0, 0] + g[:, 0], np.minimum(g[:, 2], 0.092)) - 0.001 - 0.020 * t ** 1.4 - 0.006 * t * np.sin(q) ** 2
        rows.append(g)
    F.plate("cap_peak", "head", H.place(np.array(rows)), "Cap", tuple(H.place((0, 0.86, 0))), 0.0085, trim=("CapDark", "b", 0.0080, 0.0055), back=True)
    lay_on(SIGN, "Sign", "cap_sign", 0.0024)
    for deg, ln in ((-44, 0.0200), (28, 0.0170), (62, 0.0170), (150, 0), (-150, 0)):
        p, n = on_band(deg, 0.0040)
        if ln:
            t = unit(np.cross(UP_, n))
            brick(F, "band_plate", "head", "Gold", H.place(p), (ln * S * 0.98, 0.0135 * S * 0.8, 0.0040 * S), 0.004, np.stack([t, np.cross(n, t), n], 1))
            for k in (0.5, -0.5):
                F.add("band_rivet", "head", "Gold", *dome(H.place(p + t * ln * k + n * 0.0035), n, 0.0085, 0.0070, 10, 2))
        else:
            F.add("band_rivet", "head", "Gold", *dome(H.place(p), n, 0.0120, 0.0090, 10, 3))
    p, n = on_band(40, 0.010, 0.016)
    F.add("lens_arm", "head", "Gold", *sweep(H.place(np.array([p, p + v3(0.004, 0.012, 0.006), LENS - v3(0.020, 0.022, 0.016)])), bar(0.020, 0.012, 0.3), n, crease=42))
    turned_piece(F, "lens_hinge", "head", "Gold", [(0.0005, -0.016), (0.0110, -0.0155), (0.0125, -0.012), (0.0125, 0.012), (0.0110, 0.0155), (0.0005, 0.016)], H.place(LENS + v3(-0.0230, -0.0270, -0.016)), unit(np.cross(n, UP_)), 10)
    r = 0.0325 * S
    ring(F, "lens_ring", "head", "Gold", H.place(LENS), LN, r * 0.88, r * 0.155, 8, 26)
    for s in (1, -1):
        F.add("lens_glass", "head", "Glass", *dome(H.place(LENS) + LN * 0.0075 * s, LN * s, r * 0.77, 0.0030, 20, 2))
    lx = unit(np.cross(v3(0, 1, 0), LN))
    ly = np.cross(LN, lx)
    d = unit(lx + ly * 0.9)
    for off, w in ((0.0, 0.0085), (0.016, 0.0040)):
        m = H.place(LENS) + LN * 0.0112 + np.cross(LN, d) * off
        h = math.sqrt((r * 0.70) ** 2 - off ** 2)
        F.add("lens_shine", "head", "Shine", *sweep(np.array([m - d * h, m + d * h]), bar(w, 0.0012, 0.3), LN, crease=40))


def hair():
    """Grey hair at the temples and the fringe at the nape."""
    P, N = field_mesh(ground, v3(-0.10, 0.79, -0.15), v3(0.10, 0.99, 0.11), 0.0055, 420)
    H.add("hair_cap", "Hair", P, N, np.full(P.shape[:2] + (2,), (0.5 / 8, 0.30)), np.full(P.shape, 0.75), ao=0.8)
    T = Traced(H, seed=4)
    K = dict(point=1.35, root=.45, belly=.45, steps=9, h=.50)
    for way, w, strip in (([(5.6, 91.6, 5.6), (7.1, 90.2, 3.4), (8.6, 89.0, 1.6), (11.1, 89.3, .2)], 1.45, 0), ([(6.6, 90.6, 3.2), (8.2, 89.0, .2), (9.6, 87.0, -1.6), (11.6, 87.2, -3.0)], 1.55, 1), ([(5.5, 91.6, 6.6), (6.7, 90.0, 5.4), (7.3, 88.9, 4.6), (7.3, 87.9, 4.2)], 1.25, 2)):
        T.lock(way, w, strip=strip, both=True, **K)
    # One short thick fringe in layers, combed to both sides from the middle.
    N_ = dict(point=1.7, root=.55, belly=.42, steps=9, h=.42)
    for way, w, strip, both_ in ((((66, 85.4, .2), (80, 84.0, .8), (92, 83.4, 1.1), (101, 83.8, 1.6)), 1.5, 4, True), (((60, 86.8, .3), (76, 85.4, 1.0), (90, 84.7, 1.4), (101, 85.1, 2.0)), 1.6, 1, True),
                                 (((12, 87.4, .4), (25, 85.9, .8), (37, 84.6, .8), (48, 83.5, .6)), 1.9, 1, False), (((-1, 87.4, .4), (-5, 86.0, .8), (-12, 84.7, .8), (-19, 83.6, .6)), 1.9, 0, False),
                                 (((-24, 87.4, .4), (-34, 85.9, .8), (-46, 84.6, .8), (-57, 83.6, .6)), 1.9, 1, False), (((46, 87.4, .4), (56, 86.0, .8), (66, 84.8, .8), (76, 83.9, .6)), 1.8, 0, False),
                                 (((64, 88.2, .5), (79, 87.0, 1.2), (93, 86.6, 1.7), (102, 87.3, 2.4)), 1.6, 2, True), (((28, 89.4, .5), (48, 88.2, 1.2), (66, 87.4, 1.4), (82, 87.6, 1.7)), 1.75, 1, False), (((-22, 89.4, .5), (-41, 88.2, 1.2), (-60, 87.4, 1.4), (-77, 87.7, 1.7)), 1.75, 0, False),
                                 (((5, 89.5, .5), (21, 88.0, 1.4), (41, 86.4, 1.6), (61, 85.6, 1.4)), 1.95, 0, False), (((-3, 89.5, .5), (-13, 88.2, 1.4), (-27, 87.0, 1.6), (-43, 86.6, 1.5)), 1.95, 2, False), (((50, 89.8, .5), (68, 89.0, 1.2), (84, 88.9, 1.7), (97, 89.7, 2.4)), 1.55, 0, True)):
        for s in (1, -1) if both_ else (1,):
            T.lock(nape(*[(q[0] * s, q[1], q[2]) for q in way]), w, strip=strip, **N_)
    T.done(hide=False)


def beard_and_moustache():
    """The mass of the beard, tufts at the side, moustache."""
    spot = mass_picture("dolgrim_mass.png")
    P, N = field_mesh(beard, (-0.105, 0.700, -0.035), (0.105, 0.885, 0.165), 0.0045, 2050)
    P, N = (q[H.field(P.mean(1)) > -0.005] for q in (P, N))
    H.add("beard_body", "BeardFront", P, N, np.clip(spot(around(P), P[..., 1]), 0.004, 0.996), ao=0.15)
    M = Traced(H, seed=2)
    B_ = dict(both=True, flat=.7, steps=10, h=.42)
    # Dark tufts at the side: they make the jagged outline below the ears.
    for way, w, st in (([(7.4, 86.2, .4), (9.0, 84.2, -.3), (10.2, 83.6, -1.0), (11.1, 84.8, -1.6)], 1.6, 0), ([(7.6, 84.2, 1.4), (9.0, 82.2, .8), (10.0, 81.6, .3), (10.7, 82.5, -.1)], 1.6, 3), ([(7.6, 82.4, 2.4), (8.8, 80.5, 2.0), (9.6, 79.9, 1.6), (10.2, 80.7, 1.3)], 1.5, 1), ([(7.2, 80.6, 3.4), (8.2, 78.8, 3.2), (8.8, 78.0, 3.0), (9.3, 78.5, 2.8)], 1.4, 4)):
        M.lock(way, w, strip=st, shift=2, root=.5, belly=.4, point=1.5, normals=(.75, .2, .65), **B_)
    M.lock(flank((4.2, 85.6, .0), (4.5, 84.2, .4), (4.2, 82.4, .5), (3.2, 80.4, .3)), 1.35, strip=3, shift=2, root=.05, belly=.42, point=1.7, normals=(1, .15, .25), **B_)
    M.lock(flank((6.2, 85.2, .0), (6.7, 83.6, .4), (6.4, 81.6, .6), (5.5, 79.2, .3)), 1.40, strip=0, shift=4, root=.05, belly=.42, point=1.7, normals=(1, .15, .45), **B_)
    # Moustache and cheek: locks with pointed ends that lie over the beard and over each other.
    M.lock(lay((5.5, 87.0, .2), (6.6, 85.9, .5), (7.9, 84.5, .6), (9.0, 83.1, .3)), 1.10, strip=1, shift=2, root=.05, belly=.42, point=1.6, normals=(.6, .3, .8), **B_)
    M.lock(lay((4.8, 86.2, .2), (6.0, 85.1, .6), (7.6, 83.5, .9), (8.9, 81.9, .7), (9.5, 80.6, .3)), 1.45, strip=4, shift=3, root=.05, belly=.42, point=1.7, normals=(.5, .3, .9), **B_)
    M.lock(lay((.5, 83.6, 0, 9.9), (2.2, 83.0, 0, 11.0), (4.2, 81.8, 0, 12.0), (6.0, 80.2, 0, 12.7), (7.4, 78.2, 0, 12.2)), 1.10, strip=1, shift=4, root=.55, belly=.42, point=1.5, normals=(.25, .1, 1), **B_)
    M.lock(lay((.4, 84.0, 0, 9.6), (2.3, 84.1, 0, 10.5), (4.4, 83.6, 0, 10.9), (6.6, 82.2, 0, 11.1), (8.1, 80.4, 0, 10.9), (9.0, 78.6, 0, 10.2)), 1.45, strip=7, shift=2, root=.50, belly=.42, point=1.7, normals=(.35, .3, .95), **B_)
    M.lock(lay((.8, 83.8, 0, 10.4), (2.8, 83.4, 0, 11.5), (4.9, 82.2, 0, 12.1), (6.7, 80.5, 0, 12.3), (8.1, 78.3, 0, 11.6)), 1.20, strip=0, shift=3, root=.50, belly=.42, point=1.6, normals=(.3, .2, 1), **B_)
    M.items = [(P, N, np.stack([uv[..., 0], 0.20 + 0.78 * uv[..., 1]], -1), t) for P, N, uv, t in M.items]  # no dark roots
    M.done("moustache", mat="Beard", hide=False)


def tails():
    """Copper clasps and the two tails, on the chains hairbraid0 and hairbraid1."""
    for i, s in ((0, 1), (1, -1)):
        reg = f"dyn:hairbraid{i}"
        c = v3(0.0480 * s, 0.7130, 0.1190)
        ax = unit(v3(0, 1, -0.10))
        R_ = 0.0255
        turned_piece(F, "clasp", reg, "Copper", [(R_ * 1.52, -0.0320), (R_ * 1.70, -0.0300), (R_ * 1.70, -0.0190), (R_ * 1.58, -0.0165), (R_ * 1.58, 0.0165), (R_ * 1.70, 0.0190), (R_ * 1.70, 0.0300), (R_ * 1.52, 0.0320)], H.place(c), ax, 20)
        for k in (-34, 34):
            n = v3(math.sin(D(k)), 0, math.cos(D(k)))
            F.add("clasp_rivet", reg, "Copper", *dome(H.place(c) + n * R_ * 1.56, n, 0.0105, 0.0085, 10, 2))
        tail = lambda p, c=c: join(ball(p, c + v3(0, -0.036, -0.001), (0.0285, 0.0300, 0.0270)), bone(p, c + v3(0, -0.045, -0.001), c + v3(0.004, -0.082, -0.004), 0.0190, 0.0015), 0.016)
        P, N = field_mesh(tail, c + v3(-0.036, -0.092, -0.036), c + v3(0.036, 0.0, 0.036), 0.0050, 170)
        H.add("tail_body", "Beard", P, N, np.full(P.shape[:2] + (2,), (4.5 / 8, 0.40)), np.full(P.shape, 0.8), region=reg, ao=0.6)
        items = []
        for j, az in enumerate((-105, -58, -14, 30, 76, 120, 180)):
            n = v3(math.sin(D(az)), 0, math.cos(D(az)))
            way = [c + n * 0.0190 + v3(0, -0.012, 0), c + n * 0.0290 + v3(0, -0.032, 0), c + n * 0.0220 + v3(0.001, -0.056, -0.001), c + n * 0.0030 + v3(0.004, -0.086, -0.004)]
            items.append(curl(way, 0.0150, 0.0060, center=c + v3(0, -0.04, 0), strip=3 + (j * 2 + i) % 5, strips=8, steps=8, sides=5, root=0.55, belly=0.42, point=2.0, flat=0.4))
        P, N, uv, _ = (np.concatenate([q_[k] for q_ in items]) for k in range(4))
        H.add("tail", "Beard", P, N, uv, region=reg, ao=0.5)


def head():
    """Everything above the collar. The rest of the figure needs nothing from here."""
    face()
    cap()
    hair()
    beard_and_moustache()
    tails()


head()

# ---------------------------------------------------------------- coat
LEVELS = [(0.330, 0.170, 0.150, 0.140), (0.392, 0.160, 0.140, 0.130), (0.460, 0.166, 0.142, 0.134), (0.525, 0.162, 0.124, 0.130), (0.575, 0.132, 0.096, 0.112), (0.615, 0.090, 0.070, 0.080)]
F.trunk(LEVELS, power=2.2)
F.cuirass(0.360, 0.610, "Coat", rows=8, count=30)
for s in (1, -1):
    F.skirt("coat", 0.398, 0.165, (0.163, 0.143), (0.2137, 0.186), "Coat", folds=5, fold=0.0050, a0=17 if s > 0 else -170, a1=170 if s > 0 else -17, trim=("Hem", "lbr", 0.0290, 0.0075), nu=23, nv=6, thick=0.007)
F.skirt("under", 0.392, 0.178, (0.152, 0.132), (0.186, 0.160), "Under", folds=3, fold=0.002, a0=-34, a1=34, nu=9, nv=4)
F.skirt("under", 0.392, 0.190, (0.152, 0.132), (0.180, 0.150), "Dark", folds=3, fold=0.002, a0=150, a1=210, nu=7, nv=3)


def wall(x, y, back=False, off=0.0):
    """Point and normal of the coat at x and height, front or back."""
    def size(q):
        k = np.clip((0.398 - q) / 0.233, 0, 1)
        L_ = np.array(LEVELS)
        a_, f_, b_ = (np.interp(q, L_[:, 0], L_[:, j]) for j in (1, 2, 3))
        return (a_, b_ if back else f_) if q > 0.398 else (0.165 + 0.049 * k, 0.145 + 0.042 * k)
    a_, b_ = size(y)
    z = b_ * max(0.0, 1 - (abs(x) / a_) ** 2.2) ** (1 / 2.2)
    n = unit(v3(x / a_ ** 2, 0.12 if y < 0.40 else 0.0, z / b_ ** 2))
    p = v3(x, y, z) + n * off
    return (p * [1, 1, -1], n * [1, 1, -1]) if back else (p, n)


for y, m, h in ((0.420, "Iron", 0.0165), (0.348, "Iron", 0.0165), (0.268, "Iron", 0.0180)):
    p, n = wall(0.0, y, off=0.004)
    brick(F, "coat_clasp", "torso" if y > 0.40 else "robe", m, p + v3(0, 0, -0.002), (0.0460, h, 0.0065), 0.004)
    for s in (1, -1):
        F.add("coat_rivet", "torso" if y > 0.40 else "robe", "Rivet", *dome(p + v3(0.030 * s, 0, 0.004), v3(0, 0, 1), 0.0125, 0.0085, 10, 3))
for y0, y1, reg in ((0.505, 0.400, "torso"), (0.395, 0.182, "robe")):
    pts = [wall(0, y, off=0.003 if y > 0.398 else -0.008) for y in np.linspace(y0, y1, 6)]
    F.add("coat_strip", reg, "Hem", *sweep(np.array([p for p, _ in pts]), bar(0.0200, 0.0050, 0.3), v3(0, 0, 1), crease=42))
F.trunk_band("belt", 0.396, 14, 346, "Leather", 0.0320, 0.0080, 0.0070, 30)
for back in (False, True):
    for x in ((-0.182, -0.112, 0.112, 0.182) if not back else (-0.165, -0.095, 0.095, 0.165)):
        p, n = wall(x, 0.218, back, 0.005)
        F.add("hem_rivet", "robe", "Rivet", *dome(p, n, 0.0125, 0.0090, 10, 3))
for x in (0.042, -0.012):
    p, n = wall(x, 0.485, True, 0.002)
    F.add("back_rivet", "torso", "Rivet", *dome(p, n, 0.0120, 0.0085, 10, 3))
stand_collar(F, 0.520, 0.618, (0.150, 0.112), (0.205, 0.150), -0.020, open_=38, open_top=58, mat="Coat", trim=("Hem", 0.0200, 0.0080), notch=0.050, back_up=0.042, thick=0.010)

# ---------------------------------------------------------------- strap, quiver, rule
for back, way in ((False, ((0.140, 0.560), (0.100, 0.490), (0.055, 0.440), (0.006, 0.398), (-0.075, 0.322), (-0.160, 0.236))), (True, ((0.140, 0.560), (0.090, 0.490), (0.020, 0.420), (-0.040, 0.350), (-0.080, 0.285)))):
    for part, reg in ((way[:4 if not back else 3], "torso"), (way[3 if not back else 2:], "robe")):
        pts = [wall(x, y, back, 0.013 if y > 0.40 else 0.016) for x, y in part]
        strap(F, [p for p, _ in pts], [n for _, n in pts], 0.034, 0.0085, "Leather", region=reg)
p, n = wall(0.006, 0.398, off=0.030)
buckle(F, p, n, unit(v3(0.72, 0.70, 0)), (0.0310, 0.0310), wire=0.0135, ao=0.25)
p, n = wall(0.020, 0.420, True, 0.020)
buckle(F, p, n, unit(v3(0.72, 0.70, 0)), (0.0300, 0.0300), wire=0.0125)
LOW, HIGH = v3(-0.112, 0.440, -0.190), v3(-0.182, 0.590, -0.200)


def bolts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for u, v, h in ((-0.022, 0.006, 0.030), (0.000, -0.016, 0.046), (0.024, 0.004, 0.036)):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 3)
        arrow(add, o - w * 0.030, w, x, h + 0.030, shaft_=("Leather", 0.0085), fletch=(), ring=None, head=("Rivet", 0.062, 0.0185), sides=6)


quiver(F, LOW, HIGH, (0.0390, 0.0520), "Leather", trim="Leather", bands=(0.82, 1.0), arrows=(bolts,), out=(-0.3, 0, -1), inside="Dark")
d = unit(HIGH - LOW)
n = unit(v3(-0.2, 0, -1) - d * (v3(-0.2, 0, -1) @ d))
R3 = np.stack([np.cross(d, n), d, n], 1)
c = HIGH + v3(0.040, 0.070, -0.004)
brick(F, "rule", "chest", "Rule", c, (0.0190, 0.1050, 0.0075), 0.003, R3)
for sd in (1, -1):
    for i in range(7):
        k = 0.0150 if i % 3 == 0 else 0.0090
        brick(F, "rule_mark", "chest", "Leather", c + R3 @ v3(0.0165 - k * 0.5, -0.030 + i * 0.0160, 0.0078 * sd), (k * 0.5, 0.0014, 0.0008), 0.0003, R3)
    F.add("rule_rivet", "chest", "Leather", *dome(c + R3 @ v3(0, 0.088, 0.0074 * sd), n * sd, 0.0060, 0.0030, 8, 2))
brick(F, "rule_end", "chest", "Gold", c + d * 0.098, (0.0205, 0.0100, 0.0090), 0.003, R3)

# ---------------------------------------------------------------- arms: two wide tiers with pale hems
for s in (1, -1):
    t = TAG[s]
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)

    def tier(name, reg, rows, trim=0.0230):
        G = []
        for c_, dr, r_, q_ in rows:
            d_ = unit(v3(*dr) * [s, 1, 1])
            x_ = unit(np.cross(d_, v3(0, 0, 1)))
            z_ = np.cross(x_, d_)
            g = np.linspace(0, 2 * np.pi, 24, endpoint=False)
            G.append(v3(*c_) * [s, 1, 1] + (x_ * np.cos(g)[:, None] + z_ * np.sin(g)[:, None] * q_) * r_)
        G = np.array(G)
        F.tube(name, reg, "Coat", G, inside=0, trims=((-1, "Hem", trim, 0.0085),), side=t)
        F.tube(name + "_in", reg, "Dark", np.array([G[-1], G[-1] * 0.3 + G[-1].mean(0) * 0.7 + (G[-2].mean(0) - G[-1].mean(0)) * 0.3]) * 1.0, side=t)
        ax_ = G.mean(1)
        for a_ in (-62, -8, 48) if name == "shoulder_cape" else (-70, -22, 26, 74):
            f_ = unit(v3(s, 0.25, 0) * math.cos(D(a_)) + v3(0, 0, 1) * math.sin(D(a_)))
            m_ = ax_[-2] * 0.62 + ax_[-1] * 0.38
            ring_ = G[-2] * 0.62 + G[-1] * 0.38
            k_ = np.argmax(unit(ring_ - m_) @ f_)
            nn = unit(ring_[k_] - m_)
            F.add(name + "_rivet", reg, "Rivet", *dome(ring_[k_] + nn * 0.002, nn, 0.0125, 0.0090, 10, 3), side=t)

    tier("shoulder_cape", "pauldron", [((0.096, 0.572, -0.012), (1, -0.35, 0), 0.034, 1.3), ((0.118, 0.560, -0.012), (1, -0.55, 0), 0.055, 1.28), ((0.146, 0.535, -0.012), (0.9, -0.8, 0), 0.074, 1.18), ((0.168, 0.503, -0.012), (0.7, -1, 0), 0.082, 1.14), ((0.184, 0.468, -0.012), (0.55, -1, 0), 0.086, 1.14)])
    tier("cuff", "farm", [((0.200, 0.470, -0.016), (0.62, -1, 0), 0.056, 1.10), ((0.212, 0.446, -0.018), (0.5, -1, 0), 0.066, 1.12), ((0.228, 0.405, -0.014), (0.42, -1, 0.08), 0.074, 1.14), ((0.244, 0.352, -0.004), (0.35, -1, 0.18), 0.080, 1.14)])
    F.arm(s, "Coat", r=(0.060, 0.056, 0.046, 0.042), tris=240, to=0.60)
    F.fist(s, "Glove", 1.42, grip=0.0190, tris=960, second=s > 0)
    F.vambrace(s, r=(0.050, 0.050, 0.048, 0.040), start=0.40, end=0.92, crest=0.0, notch=0.0, trims=(), mat="Glove", count=16, rows=3)

# ---------------------------------------------------------------- legs
# Thin below the coat, or the thighs come through its sides in the wide stance; only what shows under the hem is full.
F.trousers("Trousers", hip_r=(0.095, 0.050, 0.075), r=(0.034, 0.024, 0.030, 0.063), tris=560, to=0.60, folds=0.0040)
for s in (1, -1):
    # Short boots with a round toe on a thick flat sole.
    t = TAG[s]
    o = F.j("foot_" + t) * v3(1, 0, 1) + v3(0, 0, 0.012)
    m = rot((0, 1, 0), 6 * s)

    def boot(p):
        q = (p - o) @ m
        d = join(ball(q, (0, 0.046, 0.058), (0.0900, 0.0660, 0.0800)), ball(q, (0, 0.046, -0.050), (0.0820, 0.0640, 0.0720)), 0.030)
        d = join(d, bone(q, (0, 0.06, -0.030), (0, 0.118, -0.028), 0.0790, 0.0760), 0.012)
        e = np.abs(q[..., 2] - 0.030 - 0.9 * (0.105 - q[..., 1]))
        d = d - 0.0030 * smoothstep(0.010, 0.004, np.abs(q[..., 1] - 0.122)) + 0.0022 * np.exp(-(e / 0.005) ** 2) * (q[..., 1] > 0.05)
        return common(common(d, 0.030 - q[..., 1], 0.004), q[..., 1] - 0.134, 0.006)

    F.add("boot", "boot", "Boot", *field_mesh(boot, o + v3(-0.125, 0.026, -0.150), o + v3(0.125, 0.145, 0.165), 0.0058, 640), side=t)
    a = np.linspace(0, 2 * np.pi, 26, endpoint=False)
    line = np.stack([0.0980 * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.72, 0 * a, 0.1340 * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.80 + 0.004], 1)
    P = outward(grid_tris(np.array([line * [k, 1, k] + v3(0, y, 0) for k, y in ((0.0, 0.0), (0.97, 0.0), (1.0, 0.004), (1.0, 0.033), (0.97, 0.038), (0.6, 0.038))]) @ m.T + o, wrap_u=True), o + v3(0, 0.019, 0))
    P = P[np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-10]
    F.add("sole", "foot", "Sole", P, corner_normals(P, 45), side=t)
siege_crossbow(F)
F.save()
