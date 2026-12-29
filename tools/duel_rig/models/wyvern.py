"""The wyvern of all riders of the air: a deep breast, two strong clawed legs, a long tail, and wings for arms.

    B = Wyvern("wyvern_vexis", COLORS, PALETTE)
    B.body(); B.head(); B.horns(...); B.wings(); B.saddle(...); ...; B.save()

Metres, +Y up, it looks to +Z, z = 0 is under the rider. Height at the withers 0.76, seat 0.79, 3.1 from claw to claw.
It has two legs and no more: the wings are its forelegs, and on the ground it leans on their wrists. They grow from the shoulders, close
behind the leg of the rider, for their skin is grown to the flank and no leg could hang through it; the muscle that beats them runs from
there under the boot to the breastbone.
The bones of the paws are called hoof as in the horses, so that whoever asks for the feet of a mount finds them.
A variant (wyvern_vexis.py, wyvern_teal.py) chooses colours, horns, tail and tack; anatomy and joints are always these.

Wings. They rest spread out flat to the sides. Bones carry the arm and three fingers; the skin between them hangs on a net of
points, the bones "skin_<row><column>_l" (see NET). src/ui/duel/duel_wing.gd puts those points where the skin belongs: on the arm, on the
fingers, and between them, where it falls into a fold as soon as the fingers close. Every corner of the skin is a mixture of the
four net points round it, so the skin is always whole, whatever the wing does.
"""
from beast import *  # noqa: F401,F403
from beast import Beast, SWATCH, SWATCHES
from horse import Horse
import wyvern_paint as paint_

WING_Y = 0.650
_w = lambda px, py: v3(0.145 + (px - 130) * 0.00172, WING_Y, -0.072 - (py - 258) * 0.00172)  # from the drawing of the open wing
SHOULDER, ELBOW, WRIST = _w(130, 258), _w(300, 205), _w(502, 122)
FINGERS = [(_w(693, 42), _w(883, 25), _w(972, 48)), (_w(667, 153), _w(843, 223), _w(900, 281)), (_w(586, 240), _w(630, 352), _w(638, 424))]
SPUR = _w(566, 44)
RIBS = (v3(0.108, WING_Y - 0.012, -0.200), v3(0.106, WING_Y - 0.022, -0.360))  # where the skin is grown to the flank

TAIL = [(0, 0.550, -0.400), (0, 0.435, -0.570), (0, 0.345, -0.740), (0, 0.310, -0.920), (0, 0.345, -1.085), (0, 0.450, -1.205), (0, 0.580, -1.225), (0, 0.680, -1.130)]
TIP = v3(0, 0.735, -0.985)

# The net of the skin, in rest. Row a: from the flank along the arm to the wrist, with the hanging edge below it; column 0 is the flank.
# Between the fingers: a wrist point, then middle and end of finger, fold, finger, fold, finger.
def net():
    F = [(q[0], q[1]) for q in FINGERS]
    n = {"a0": SHOULDER * [1, 1, 1] + v3(-0.010, 0, -0.020), "a1": (SHOULDER + ELBOW) / 2, "a2": ELBOW, "a3": (ELBOW + WRIST) / 2, "a4": WRIST}
    n.update({"c0": RIBS[1], "c4": F[2][1], "b4": F[2][0], "b0": RIBS[0]})
    for i in (1, 2, 3):
        n[f"c{i}"] = n["c0"] + (n["c4"] - n["c0"]) * i / 4
        n[f"b{i}"] = (n[f"a{i}"] + n[f"c{i}"]) / 2
    for k, (i, j) in enumerate(((2, 1), (1, 0))):  # folds between fingers 3-2 and 2-1
        n[f"f{k}m"], n[f"f{k}e"] = (F[i][0] + F[j][0]) / 2, (F[i][1] + F[j][1]) / 2
    n["g1m"], n["g1e"], n["g0m"], n["g0e"] = F[1][0], F[1][1], F[0][0], F[0][1]
    return n


NET = net()
JOINTS = [
    ("root", None, (0, 0, 0)),
    ("body", "root", (0, 0.560, 0.000)),
    ("chest", "body", (0, 0.590, 0.150)),
    ("neck_0", "chest", (0, 0.655, 0.285)), ("neck_1", "neck_0", (0, 0.745, 0.350)), ("neck_2", "neck_1", (0, 0.835, 0.390)),
    ("head", "neck_2", (0, 0.930, 0.440)), ("jaw", "head", (0, 0.888, 0.485)),
    ("hips", "body", (0, 0.570, -0.170)),
    *[(f"tail_{i}", f"tail_{i - 1}" if i else "hips", p) for i, p in enumerate(TAIL)],
    # hip, knee, hock, toes
    ("hfem_l", "hips", (0.118, 0.545, -0.325)), ("hshin_l", "hfem_l", (0.180, 0.350, -0.225)), ("hcan_l", "hshin_l", (0.188, 0.205, -0.415)),
    ("hhoof_l", "hcan_l", (0.186, 0.072, -0.355)), ("htoe_l", "hhoof_l", (0.186, 0.042, -0.285)),
    # wing
    ("wing_l", "chest", SHOULDER), ("wfore_l", "wing_l", ELBOW), ("whand_l", "wfore_l", WRIST), ("thumb_l", "wfore_l", WRIST),
    *[(f"finger_l_{i}{k}", "whand_l" if k == 0 else f"finger_l_{i}0", WRIST if k == 0 else FINGERS[i][0]) for i in range(3) for k in range(2)],
    *[(f"skin_{n}_l", "root", p) for n, p in NET.items()],
    # tack
    ("saddle", "body", (0, 0.780, 0.0)),
    ("leather_l", "saddle", (0.178, 0.665, 0.035)), ("stirrup_l", "leather_l", (0.250, 0.495, 0.050)),
    ("rein_l_0", "root", (0.058, 0.890, 0.622)), ("rein_l_1", "rein_l_0", (0.115, 0.790, 0.540)), ("rein_l_2", "rein_l_1", (0.142, 0.765, 0.430)),
    ("rein_l_3", "rein_l_2", (0.135, 0.790, 0.330)), ("rein_l_4", "rein_l_3", (0.090, 0.850, 0.240)), ("rein_l_5", "rein_l_4", (0.040, 0.915, 0.180)),
]
PIC_LO, PIC_HI = np.array([0.395, 0.780]), np.array([0.775, 1.085])
# height of the mouth line (z, y), from the drawing
LIP = np.array([(0.440, 0.898), (0.490, 0.899), (0.530, 0.889), (0.570, 0.881), (0.610, 0.878), (0.650, 0.871), (0.690, 0.866), (0.720, 0.867), (0.750, 0.876), (0.79, 0.880)])


def lip(z):
    return np.interp(z, LIP[:, 0], LIP[:, 1])


# ---------------------------------------------------------------- shape

def trunk(p):
    m = mirror(p)
    d = ball(p, (0, 0.548, 0.090), (0.160, 0.205, 0.235))
    d = join(d, ball(p, (0, 0.480, 0.225), (0.122, 0.158, 0.140)), 0.06)  # breast
    d = join(d, ball(p, (0, 0.560, -0.100), (0.140, 0.160, 0.200)), 0.06)
    d = join(d, ball(p, (0, 0.575, -0.310), (0.142, 0.150, 0.185)), 0.06)
    # The shoulder that carries the wing, and the muscle from there down to the breastbone.
    d = join(d, ball(m, (0.112, 0.630, -0.066), (0.082, 0.080, 0.112)), 0.045)
    return join(d, chain(m, [v3(0.128, 0.600, -0.040), v3(0.126, 0.510, 0.060), v3(0.082, 0.425, 0.170)], [0.066, 0.062, 0.045], 0.02), 0.045)


def neck(p):
    return chain(p * [1.12, 1, 1], [v3(0, 0.610, 0.235), v3(0, 0.700, 0.320), v3(0, 0.790, 0.372), v3(0, 0.870, 0.405), v3(0, 0.935, 0.445)], [0.158, 0.130, 0.112, 0.100, 0.088], 0.02)


def tail(p):
    pts = spline(np.array([(0, 0.560, -0.300), *TAIL, TIP]), np.linspace(0, 1, 19))
    r = np.interp(np.linspace(0, 1, 19), [0, 0.11, 0.22, 0.33, 0.44, 0.56, 0.67, 0.78, 0.89, 1.0], [0.150, 0.128, 0.104, 0.085, 0.070, 0.057, 0.045, 0.034, 0.024, 0.010])
    return chain(p * [1.0, 1, 1], pts, r)


def skull(p):
    m = mirror(p)
    d = ball(m, (0, 0.965, 0.505), (0.074, 0.075, 0.100))
    d = join(d, ball(m, (0.045, 0.930, 0.500), (0.040, 0.045, 0.062)), 0.020)  # cheek
    d = join(d, chain(m, [v3(0, 0.960, 0.560), v3(0, 0.930, 0.640), v3(0, 0.917, 0.700)], [0.060, 0.046, 0.041], 0.01), 0.024)
    d = join(d, ball(m, (0, 0.912, 0.712), (0.040, 0.048, 0.042)), 0.012)  # nose
    d = join(d, chain(m, [v3(0, 0.935, 0.712), v3(0, 0.968, 0.727)], [0.018, 0.004]), 0.014)
    d = join(d, ball(m, (0.027, 0.925, 0.716), (0.017, 0.018, 0.022)), 0.010)
    d = join(d, chain(m, [v3(0.040, 0.905, 0.500), v3(0.034, 0.896, 0.580), v3(0.022, 0.888, 0.660), v3(0.006, 0.884, 0.718)], [0.038, 0.034, 0.031, 0.030], 0.01), 0.014)  # lips
    # brow ridge, hollow of the eye, cheekbone
    d = join(d, chain(m, [v3(0.030, 0.978, 0.645), v3(0.052, 0.985, 0.605), v3(0.066, 0.992, 0.560), v3(0.070, 1.000, 0.510)], [0.008, 0.015, 0.018, 0.012]), 0.012)
    d = carve(d, ball(m, (0.072, 0.956, 0.594), (0.016, 0.014, 0.022)), 0.012)
    d = join(d, chain(m, [v3(0.066, 0.930, 0.555), v3(0.046, 0.922, 0.630), v3(0.036, 0.905, 0.690)], [0.014, 0.010, 0.006]), 0.016)
    return carve(d, ball(m, (0.038, 0.922, 0.729), (0.010, 0.007, 0.011)), 0.005)


def upper(p):
    """The head without the lower jaw."""
    d = skull(p)
    front = smoothstep(0.470, 0.505, p[..., 2])
    return np.maximum(d, (lip(p[..., 2]) - p[..., 1]) * front - (1 - front) * 0.05)


def jaw(p):
    m = mirror(p)
    d = chain(m, [v3(0.030, 0.882, 0.470), v3(0.034, 0.868, 0.540), v3(0.022, 0.858, 0.630), v3(0, 0.854, 0.705)], [0.036, 0.033, 0.029, 0.027], 0.01)
    d = join(d, ball(m, (0, 0.880, 0.600), (0.050, 0.046, 0.130)), 0.012)
    d = join(d, chain(m, [v3(0, 0.842, 0.712), v3(0, 0.815, 0.716)], [0.021, 0.006]), 0.012)  # beard of the chin
    d = join(d, chain(m, [v3(0.018, 0.842, 0.690), v3(0.020, 0.823, 0.688)], [0.012, 0.004]), 0.008)
    return np.maximum(d, p[..., 1] - lip(p[..., 2]) + 0.0006)


def hindleg(p):
    d = ball(turned(p, (0.132, 0.462, -0.282), rot((1, 0, 0), 24)), (0.132, 0.462, -0.282), (0.096, 0.172, 0.128))
    d = join(d, chain(p, [v3(0.146, 0.480, -0.290), v3(0.180, 0.352, -0.242), v3(0.188, 0.222, -0.400)], [0.104, 0.084, 0.052], 0.02), 0.040)
    d = join(d, chain(p, [v3(0.188, 0.218, -0.412), v3(0.187, 0.085, -0.352)], [0.049, 0.048]), 0.022)
    return join(d, paw(p, FOOT, FOOT_SIZE), 0.024)


FOOT, FOOT_SIZE = v3(0.186, 0.054, -0.332), 1.18
TOES = ((-0.050, 0.060, -20), (0.0, 0.082, 0), (0.050, 0.064, 20))


def paw(p, c, k):
    d = ball(p, c + v3(0, 0.004, 0), (0.060 * k, 0.048, 0.066 * k))
    for x, z, a in TOES:
        d = join(d, chain(p, [c + v3(x * 0.55, 0.012, 0.022) * k, c + v3(x, 0.002, z) * k, c + v3(x * 1.12, -0.018, z + 0.026) * k], [0.029, 0.0275, 0.022]), 0.010)
    return np.maximum(d, 0.004 - p[..., 1])


class Wyvern(Horse):
    def __init__(self, key, colors, plain, palette, seed=5):
        """colors: see wyvern_paint.hide. plain: scale, horn, leather, dark leather, mouth, belly, bone of the wing, dark scale, tooth, tongue (SWATCHES)."""
        Beast.__init__(self, key, JOINTS, {"Coat": painted(key + "_head.png", 0.55, 0.06, faces=4), "Hide": painted(key + "_hide.png", 0.58, 0.05), **palette}, seed)
        self.colors, self.plain = colors, plain

        def back(p):
            z = p[:, 2]
            f, h = smoothstep(0.050, 0.230, z), smoothstep(-0.050, -0.220, z)
            return np.stack([h, 1 - f - h, f], 1)
        self.limb("trunk", trunk, ["hips", "body", "chest"], blend=0.05, lead=back)
        self.limb("neck", neck, ["chest", "neck_0", "neck_1", "neck_2", "head"], (0.050, 0.048, 0.045, 0.035), blend=0.050)
        self.limb("tail", tail, ["hips", *[f"tail_{i}" for i in range(8)]], (0.070, 0.070, 0.065, 0.060, 0.055, 0.050, 0.040, 0.035), blend=0.045)
        self.limb("hindleg", hindleg, ["hfem_l", "hshin_l", "hcan_l", "hhoof_l", "htoe_l"], (0.055, 0.036, 0.030, 0.024), "l", 0.030)
        self.whole = self.field()
        self.bare = self.field("trunk", "hindleg")
        self._axis()

    # ------------------------------------------------------------ the picture on the body

    def _axis(self):
        pts = np.array([(0, 0.985, 0.470), (0, 0.900, 0.418), (0, 0.800, 0.372), (0, 0.690, 0.300), (0, 0.585, 0.160), (0, 0.550, 0.000), (0, 0.555, -0.170), (0, 0.545, -0.330), *TAIL[1:], TIP])
        self.A = even_line(pts, 260)
        T = unit(np.gradient(self.A, axis=0))
        self.T, self.U = T, np.stack([0 * T[:, 0], -T[:, 2], T[:, 1]], 1)  # to the back of the animal
        self.length = np.linalg.norm(np.diff(self.A, axis=0), axis=1).sum()
        up = reach(self.field("trunk", "neck", "tail"), self.A[3:-4], self.U[3:-4], far=0.3)[0]
        self.thick = np.interp(np.linspace(0, 1, 260), np.linspace(0, 1, 260)[3:-4], np.linalg.norm(up - self.A[3:-4], axis=1))
        for _ in range(12):
            self.thick[1:-1] = (self.thick[:-2] + 2 * self.thick[1:-1] + self.thick[2:]) / 4
        self.leg = even_line(np.array([(0.105, 0.650, -0.340), (0.118, 0.545, -0.325), (0.180, 0.350, -0.242), (0.188, 0.212, -0.408), (0.187, 0.085, -0.352), (0.186, 0.032, -0.235)]), 90)

    def _near(self, A, p, soft=0.022):
        """Place along the line A (0..1), softened where the line bends, and the vector from there."""
        d2 = ((p[:, None] - A[None]) ** 2).sum(-1)
        d = np.sqrt(d2)
        w = np.exp(-(d - d.min(1, keepdims=True)) / (soft * 0.35))
        w /= w.sum(1, keepdims=True)
        s = w @ np.linspace(0, 1, len(A))
        return s, p - w @ A

    def hide_uv(self, P, region):
        q = P.reshape(-1, 3) * 1.0
        rect = {"spine": paint_.SPINE, "hind": paint_.HIND}[region]
        if region == "spine":
            s, r = self._near(self.A, q * [1, 1, 1])
            i = np.clip((s * 259).astype(int), 0, 259)
            a = np.degrees(np.arctan2(np.abs(q[:, 0]), -(r * self.U[i]).sum(-1))) / 180
            uv = np.stack([s, a], 1)
        else:
            A = self.leg
            m = q * [1, 1, 1]
            m[:, 0] = np.abs(m[:, 0])
            s, r = self._near(A, m, 0.03)
            T = unit(np.gradient(A, axis=0))[np.clip((s * 89).astype(int), 0, 89)]
            x = unit(v3(1, 0, 0) - T * T[:, :1])
            y = np.cross(T, x)
            a = np.arctan2((r * y).sum(-1), (r * x).sum(-1)) / (2 * np.pi)
            uv = np.stack([0.5 + a, s], 1)
            uv = uv.reshape(-1, 3, 2)  # nothing may run once round the leg
            wide = uv[..., 0].max(1) - uv[..., 0].min(1) > 0.5
            uv[wide, :, 0] = np.where(uv[wide, :, 0] < 0.5, np.minimum(uv[wide, :, 0] + 1, 1.0), uv[wide, :, 0])
            uv = uv.reshape(-1, 2)
        uv = np.clip(uv, 0.004, 0.996)
        out = np.stack([rect[0] + (rect[2] - rect[0]) * uv[:, 0], rect[1] + (rect[3] - rect[1]) * uv[:, 1]], 1)
        return out.reshape(P.shape[:2] + (2,))

    def pictures(self):
        if os.environ.get("KEEP_PICTURES"):
            return
        rad = lambda s: float(np.interp(s, np.linspace(0, 1, 260), self.thick)) / self.length
        leg = np.linalg.norm(np.diff(self.leg, axis=0), axis=1).sum()
        lo, hi = self.skin_box()

        def rays(x, y):
            """Folds of the wing: broad shadows that run out from the wrist, and a darker rim along the bones."""
            q = np.stack([lo[0] + (hi[0] - lo[0]) * x, hi[1] - (hi[1] - lo[1]) * y], -1)
            d = q - WRIST[[0, 2]]
            r, a = np.hypot(d[..., 0], d[..., 1]), np.arctan2(d[..., 0], -d[..., 1])
            wave = 0.5 + 0.5 * np.cos(a * 26 + 0.7 * np.sin(a * 9))
            shade = 0.50 * wave ** 5 * smoothstep(0.05, 0.25, r)
            for f in [*[(WRIST, FINGERS[i][0], FINGERS[i][1]) for i in range(3)], (SHOULDER, ELBOW, WRIST)]:
                e = np.full(r.shape, 9.0)
                for u, v in zip(f, f[1:]):
                    u, v = u[[0, 2]], v[[0, 2]]
                    t = np.clip(((q - u) @ (v - u)) / ((v - u) @ (v - u)), 0, 1)
                    e = np.minimum(e, np.linalg.norm(q - u - t[..., None] * (v - u), axis=-1))
                shade = np.maximum(shade, 0.75 * np.exp(-(e / 0.040) ** 2))
            return shade, 0.45 * (1 - wave) ** 3
        paint_.hide(self.picture(self.key + "_hide.png"), self.colors, rad, 0.085 / leg, rays)
        paint_.faces(self.picture(self.key + "_head.png"), self.colors, self.plain, PIC_LO, PIC_HI)

    def head_uv(self, P):
        q = (P[..., [2, 1]] - PIC_LO) / (PIC_HI - PIC_LO)
        # Towards the middle of the back of the nose the picture is stretched; it slides down a little to stay in the scales.
        return np.stack([np.clip(q[..., 0], 0.004, 0.996), np.clip(1 - q[..., 1], SWATCH + 0.012, 0.996)], -1)

    # ------------------------------------------------------------ body

    def body(self, tris=(7600, 2300), hidden=None):
        f = self.whole
        P, N = field_mesh(f, (-0.26, 0.24, -1.29), (0.26, 1.045, 0.56), 0.0066, tris[0], relax=3)
        c = P.mean(1)
        m = mirror(c)
        leg = hindleg(m)
        body_ = np.minimum(np.minimum(trunk(c), neck(c)), tail(c))
        inside = (skull(c) < -0.014) & (c[:, 1] > 0.88)
        keep = ~((c[:, 1] < 0.286) & (leg < body_ + 0.004) & (c[:, 2] > -0.60)) & ~inside & (c[:, 1] > 0.244)
        if hidden is not None:
            keep &= ~((hidden(P) < 0).all(1))
        P, N, c, m = P[keep], N[keep], c[keep], m[keep]
        part = np.argmin(np.stack([body_[keep] - 0.012, hindleg(m)], 1), 1)
        uv = np.zeros(P.shape[:2] + (2,))
        for i, r in enumerate(("spine", "hind")):
            if (part == i).any():
                uv[part == i] = self.hide_uv(P[part == i], r)
        self.add("body", "skin", "Hide", P, N, uv, ao=0.85)
        for name, g, z, n in (("hindleg", hindleg, (-0.54, -0.07), tris[1]),):
            P, N = field_mesh(self.whole, (0.035, -0.004, z[0]), (0.285, 0.340, z[1]), 0.0042, n, relax=3)
            c = P.mean(1)
            k = (c[:, 1] < 0.312) & (g(c) < np.minimum(trunk(c), tail(c)) + 0.004) & (c[:, 0] > 0.04) & ~((c[:, 1] < 0.007) & (N.mean(1)[:, 1] < -0.9) & False)
            P, N = P[k], N[k]
            uv = self.hide_uv(P, "hind")
            for s in (1, -1):
                a = (P, N) if s > 0 else flipped(P, N)
                self.add(name, "skin", "Hide", *a, uv if s > 0 else uv[:, ::-1], ao=0.85)
        for bone_, c, k in (("htoe", FOOT, FOOT_SIZE),):
            for s in (1, -1):
                for x, z, a in TOES:
                    self.claw(f"{bone_}_{TAG[s]}", (c + v3(x * 1.08, -0.012, z + 0.018) * k) * [s, 1, 1], math.radians(a * 0.7 * s), 0.078 * k, 0.0220 * k)
                # the one behind
                bone2 = bone_.replace("toe", "hoof") + "_" + TAG[s]
                self.claw(bone2, (c + v3(0.058, 0.004, -0.022) * k) * [s, 1, 1], math.radians(75 * s), 0.044 * k, 0.014 * k, drop=0.040)

    def horn(self, name, path, r, region="head", rule=None, sides=7, steps=9, plain=1, rings=0, root=None, taper=1.0, flat=1.0, up=(0, 1, 0)):
        """Curved cone, darker at the root and between its rings. path: points from root to tip."""
        t = np.linspace(0, 1, steps)
        c = spline(np.array(path, float), t)
        w = np.maximum(r * (1 - t ** (1.35 * taper)) ** 0.9, r * 0.03)
        n = frames(c, np.broadcast_to(np.asarray(up, float), c.shape))[1]
        b = np.cross(unit(np.gradient(c, axis=0)), n)
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        G = c[:, None] + (b[:, None] * np.cos(a)[None, :, None] + n[:, None] * (np.sin(a) * flat)[None, :, None]) * w[:, None, None]
        tone = 0.62 + 0.46 * smoothstep(0, 0.55, t)
        if rings:
            tone = tone * np.where(np.arange(steps) % 2 == 1, 0.66, 1.0)
        X = grid_tris(np.concatenate([G, np.broadcast_to(tone[:, None, None], G.shape[:2] + (1,))], -1), wrap_u=True)
        P = X[..., :3]
        mid = grid_tris(np.broadcast_to(c[:, None], G.shape), wrap_u=True)
        if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - mid.mean(1))).sum() < 0:
            X = X[:, ::-1]
        self.add(name, region, "Coat", X[..., :3], corner_normals(X[..., :3], 62), plain=plain, col=np.minimum(X[..., 3:], 1.0) * np.ones(3), rule=rule, ao=0.6)

    def claw(self, bone_, c, a, ln, r, drop=0.034):
        d = v3(math.sin(a), 0, math.cos(a))
        end = c + d * ln
        self.horn("claw", [c - d * 0.010 + v3(0, 0.004, 0), c + d * ln * 0.35 + v3(0, 0.010, 0), c + d * ln * 0.75 + v3(0, -0.004, 0), end * [1, 0, 1] + v3(0, max(0.004, c[1] - drop), 0)], r, bone_, steps=6, sides=6, taper=1.3)

    # ------------------------------------------------------------ head

    def head(self, tris=(2100, 700), mouth_tris=0):
        P, N = field_mesh(upper, (-0.12, 0.83, 0.395), (0.12, 1.07, 0.775), 0.0030, tris[0], relax=1)
        c = P.mean(1)
        # The flat palate is dark red.
        n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        flat = (np.abs(c[:, 1] - lip(c[:, 2])) < 0.004) & (unit(n)[:, 1] < -0.80) & (c[:, 2] > 0.50)
        back = (c[:, 2] < 0.440) & (neck(c) < -0.014)
        uv = self.head_uv(P)
        uv[flat] = self.swatch(4, (1, 3))[0, 0]
        top = smoothstep(0.55, 0.95, N[..., 1])[..., None] * 0.10
        self.add("head", "head", "Coat", P[~back], N[~back], uv[~back], (1 - top)[~back] * np.ones(3), ao=0.55)
        P, N = field_mesh(jaw, (-0.10, 0.795, 0.420), (0.10, 0.92, 0.775), 0.0030, tris[1], relax=1)
        c = P.mean(1)
        n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        flat = (np.abs(c[:, 1] - lip(c[:, 2])) < 0.005) & (unit(n)[:, 1] > 0.80)
        uv = self.head_uv(P)
        uv[flat] = self.swatch(4, (1, 3))[0, 0]
        self.add("jaw", "jaw", "Coat", P, N, uv, ao=0.55)
        # Teeth stand in the flesh of the other jaw while the mouth is shut.
        for s in (1, -1):
            for z, ln, r in ((0.733, 0.026, 0.0062), (0.712, 0.030, 0.0072), (0.688, 0.020, 0.0056), (0.660, 0.026, 0.0062), (0.632, 0.018, 0.0052), (0.602, 0.022, 0.0056), (0.572, 0.018, 0.0050)):
                x = self._edge(z) * s
                self.horn("tooth", [(x, lip(z) + 0.004, z), (x, lip(z) - ln * 0.5, z + 0.001), (x * 0.97, lip(z) - ln, z - 0.003)], r, "head", steps=3, sides=5, plain=8)
            for z, ln, r in ((0.722, 0.026, 0.0064), (0.700, 0.017, 0.0050), (0.674, 0.022, 0.0056), (0.646, 0.016, 0.0048), (0.617, 0.019, 0.0050), (0.587, 0.015, 0.0046)):
                x = (self._edge(z) - 0.005) * s
                self.horn("tooth", [(x, lip(z) - 0.004, z), (x, lip(z) + ln * 0.5, z + 0.001), (x * 0.97, lip(z) + ln, z - 0.003)], r, "jaw", steps=3, sides=5, plain=8)
        z = np.linspace(0.520, 0.690, 7)
        G = np.stack([np.stack([np.sin(a) * w * np.ones(1), [lip(q) + 0.001 + h * math.cos(a)], [q]], -1)[0] for q, w, h in zip(z, (0.024, 0.027, 0.027, 0.025, 0.021, 0.014, 0.002), (0.007, 0.010, 0.011, 0.011, 0.010, 0.008, 0.001)) for a in np.radians((-90, -45, 0, 45, 90))]).reshape(7, 5, 3)
        P = facing(grid_tris(G), np.broadcast_to(v3(0, 1, 0), (48, 3, 3)))
        self.add("tongue", "jaw", "Coat", P, corner_normals(P, 70), plain=9, ao=0.3)

    def _edge(self, z):
        p = reach(skull, v3(0, lip(z) + 0.006, z)[None], v3(1, 0, 0)[None], far=0.15)[0]
        return p[0, 0] - 0.0085

    def horns(self, way=((0.052, 1.005, 0.515), (0.080, 1.062, 0.440), (0.105, 1.100, 0.345), (0.108, 1.140, 0.255), (0.078, 1.225, 0.190)), r=0.0385, plain=1, steps=23):
        for s in (1, -1):
            self.horn("horn", np.array(way) * [s, 1, 1], r, steps=steps, sides=9, rings=1, plain=plain, taper=0.72)

    def head_spikes(self, plain=1, size=1.0):
        """Three spikes behind the cheek, each in a collar of scales, and one between the horns."""
        for s in (1, -1):
            for a, b, r in (((0.066, 0.968, 0.480), (0.140, 1.008, 0.372), 0.0165), ((0.070, 0.930, 0.480), (0.150, 0.935, 0.392), 0.0145), ((0.062, 0.893, 0.482), (0.125, 0.862, 0.412), 0.0125)):
                a, b = v3(*a) * [s, 1, 1], v3(*b) * [s, 1, 1]
                b = a + (b - a) * size
                self.horn("spike", [a, a * 0.5 + b * 0.5 + v3(0.006 * s, 0.004, 0), b], r, steps=5, sides=6, plain=plain)
                d = unit(b - a)
                for k in (-1, 0, 1):
                    q = unit(np.cross(d, v3(s, 0.2, 0.3)))
                    self.leaf("ruff", a + q * k * r * 1.15 + v3(0.004 * s, 0, 0.010), d + q * k * 0.35, unit(v3(s, 0.05, 0.35)), 0.054, 0.0175, region="head", plain=0 if k else 6)
        # crown of scales over the brows and between the horns
        for x, z, ln, w, p in ((0, 0.625, 0.060, 0.020, 6), (0.022, 0.598, 0.060, 0.018, 0), (0.044, 0.585, 0.066, 0.018, 6), (0, 0.572, 0.070, 0.024, 0), (0.028, 0.545, 0.074, 0.022, 6), (0.055, 0.545, 0.070, 0.020, 0), (0, 0.515, 0.080, 0.026, 6), (0.036, 0.495, 0.070, 0.024, 0), (0.070, 0.525, 0.075, 0.020, 6)):
            for s in (1, -1) if x else (1,):
                c, n = self.on(skull, v3(x * 0.55 * s, 0.945, z)[None], unit(v3(x * 0.50 * s / 0.055 * 0.8, 1, 0.05))[None], 0.002)
                self.leaf("crown", c[0], v3(0.35 * s * (x > 0) * x / 0.05, 0.22, -1), n[0], ln, w, region="head", plain=p, lift=0.10)

    def leaf(self, name, c, way, n, ln, w, plain=0, lift=0.18, h=None, **k):
        """Raised pointed scale with one rib: eight triangles."""
        c, n = np.asarray(c, float), unit(n)
        way = unit(np.asarray(way, float) - n * (np.asarray(way, float) @ n))
        x = np.cross(way, n)
        h = w * 0.42 if h is None else h
        q = lambda t, u, z: c + way * ln * t + x * u * w + n * (z + lift * ln * t)
        a, m0, m1, b = q(-0.02, 0, 0), q(0.30, 0, h), q(0.66, 0, h * 0.85), q(1, 0, 0.0)
        P = []
        for s in (1, -1):
            e0, e1, e2 = q(0.0, 0.70 * s, -h * 0.5), q(0.34, 1.0 * s, 0), q(0.70, 0.66 * s, 0)
            P += [[a, e0, m0], [e0, e1, m0], [e1, e2, m1], [m0, e1, m1], [e2, b, m1]]
        P = facing(np.array(P), np.broadcast_to(n, (len(P), 3, 3)))
        r = paint_.LEAF
        uv = np.stack([r[0] + (r[2] - r[0]) * (0.5 + 0.5 * ((P - c) @ x) / w / 1.06), r[1] + (r[3] - r[1]) * (0.03 + 0.94 * ((P - c) @ way) / ln)], -1)
        tone = {0: 0.88, 6: 1.0}.get(plain, 0.8)
        self.add(name, k.pop("region", "skin"), "Hide", P, corner_normals(P, 24), uv, tone * np.ones(P.shape), ao=0.5, **k)

    def mane(self, rows=((0.055, 118, 0.066), (0.095, 98, 0.072), (0.095, 134, 0.074), (0.135, 82, 0.076), (0.135, 116, 0.080), (0.135, 152, 0.074), (0.178, 98, 0.084), (0.178, 134, 0.086), (0.225, 82, 0.082), (0.225, 116, 0.090), (0.225, 152, 0.086), (0.272, 100, 0.086), (0.272, 136, 0.086))):
        """Big scales that stand off the neck. rows: (metres from the skull, degrees from the throat, length)."""
        f = self.field("neck", "trunk")
        for i, (s, a, ln) in enumerate(rows):
            k = int(np.clip(s / self.length * 259, 0, 259))
            for sd in (1, -1):
                d = -self.U[k] * math.cos(math.radians(a)) + v3(sd, 0, 0) * math.sin(math.radians(a))
                p, n = self.on(f, self.A[k][None], d[None], 0.001)
                self.leaf("mane", p[0], self.T[k] - v3(sd, 0, 0) * 0.08, n[0], ln, ln * 0.40, plain=(0, 6, 0)[i % 3], lift=0.16, rule=self.fixed(p[0] + self.T[k] * ln * 0.3, ("neck", "trunk")))

    def ridge(self, plain=1, places=None, size=1.2):
        """Spines along nape and tail; none under the saddle."""
        f = self.field("neck", "trunk", "tail")
        L = self.length
        for s, h in places or ((0.045, 0.070), (0.125, 0.080), (0.215, 0.080), *[(0.985 + 0.105 * i - 0.0023 * i * i, 0.066 - 0.0026 * i) for i in range(14)]):
            k = int(np.clip(s / L * 259, 1, 258))
            p, n = self.on(f, self.A[k][None], self.U[k][None], -0.004)
            h = h * size
            t = self.T[k]
            c = p[0]
            up = unit(self.U[k] + t * 0.10)
            b, tip = c + t * h * 0.85, c + up * h * 0.72 + t * h * 1.05
            a = c - t * h * 0.55
            wide = h * 0.24
            m = c + up * h * 0.38
            P = []
            for q in (1, -1):
                e = c + v3(wide * q, -0.004, 0) + t * h * 0.15
                P += [[a, e, m], [e, tip, m], [e, b, tip]]
            P = facing(np.array(P), np.array([[v3(1 if i < 3 else -1, 0.1, 0)] * 3 for i in range(6)]))
            col = 0.68 + 0.40 * smoothstep(0, 0.7, ((P - c) @ up) / (h * 0.72))
            self.add("ridge", "skin", "Coat", P, corner_normals(P, 20), plain=plain, col=np.minimum(col, 1)[..., None] * np.ones(3), ao=0.4, rule=self.fixed(c, ("neck", "trunk", "tail")))

    def tail_tip(self, plain=1, spade=False):
        d = unit(TIP - v3(*TAIL[-1]))
        if not spade:
            self.horn("tail_tip", [TIP - d * 0.045, TIP + d * 0.02, TIP + d * 0.085 + v3(0, 0.010, 0)], 0.0155, "tail_7", steps=5, sides=6, plain=plain)
            return
        n = v3(1, 0, 0)
        up = np.cross(n, d)
        line = np.array([(-0.030, 0.008), (0.010, 0.016), (-0.012, 0.062), (0.060, 0.044), (0.130, 0.018), (0.190, 0.000)])
        for s in (1, -1):
            P = []
            rib = np.array([(-0.030, 0), (0.010, 0), (0.030, 0), (0.060, 0), (0.130, 0), (0.190, 0)])
            for i in range(5):
                q = [TIP + d * a + up * b + n * s * (0.012 * (1 - max(a, 0) / 0.19) if j > 1 else 0) for j, (a, b) in enumerate((line[i], line[i + 1], rib[i], rib[i + 1]))]
                P += [[q[0], q[1], q[2]], [q[1], q[3], q[2]]]
                q = [TIP + d * a - up * b + n * s * (0.012 * (1 - max(a, 0) / 0.19) if j > 1 else 0) for j, (a, b) in enumerate((line[i], line[i + 1], rib[i], rib[i + 1]))]
                P += [[q[0], q[1], q[2]], [q[1], q[3], q[2]]]
            P = facing(np.array(P), np.broadcast_to(n * s, (len(P), 3, 3)))
            self.add("tail_tip", "tail_7", "Coat", P, corner_normals(P, 30), plain=plain, ao=0.3)

    # ------------------------------------------------------------ wings

    @staticmethod
    def skin_box():
        q = np.array(list(NET.values()))[:, [0, 2]]
        return q.min(0) - 0.02, q.max(0) + 0.02

    def wings(self, plain=0, claw=1, spur=True):
        lo, hi = self.skin_box()
        r = paint_.SKIN
        for s in (1, -1):
            side = TAG[s]
            m = v3(s, 1, 1)
            # Arm: thick at the shoulder, knuckles at elbow and wrist.
            arm = np.concatenate([[SHOULDER + (SHOULDER - ELBOW) * 0.10], SHOULDER[None], (SHOULDER + (ELBOW - SHOULDER) * np.array([0.35, 0.70, 0.90])[:, None]), ELBOW[None], (ELBOW + (WRIST - ELBOW) * np.array([0.12, 0.40, 0.72, 0.92])[:, None]), WRIST[None], (WRIST + unit(WRIST - ELBOW) * 0.026)[None]])
            rad = np.array([0.078, 0.074, 0.060, 0.051, 0.053, 0.056, 0.050, 0.041, 0.039, 0.045, 0.048, 0.014])
            names = [self.names.index(b + side) for b in ("wing_", "wfore_", "whand_")]
            chest = self.names.index("chest")

            def rule(p, s=s, names=names):
                w = np.zeros((len(p), len(self.names)))
                q = p * [s, 1, 1]
                e = smoothstep(-0.040, 0.040, (q - ELBOW) @ unit(unit(ELBOW - SHOULDER) + unit(WRIST - ELBOW)))
                h = smoothstep(-0.026, 0.026, (q - WRIST) @ unit(WRIST - ELBOW))
                c = 0.55 * smoothstep(0.030, -0.040, (q - SHOULDER) @ unit(ELBOW - SHOULDER))
                w[:, names[0]], w[:, names[1]], w[:, names[2]], w[:, chest] = (1 - e) * (1 - c), e * (1 - h), e * h, c
                return w
            col = lambda n, tone: np.repeat(np.asarray(tone)[:, None, None], 1, 1)
            self._bone("wing_arm", arm * m, rad, plain, rule, 12)
            # The knuckle it leans on, with the claw of the thumb.
            a, d = np.linspace(0, np.pi, 8), unit(WRIST - ELBOW)
            self._bone("wing_wrist", (WRIST - np.cos(a)[:, None] * d * 0.060) * m, np.maximum(np.sin(a), 0.03) * 0.056, plain, self.stiff(f"thumb_{side}"), 10)
            for i, f in enumerate(FINGERS):
                pts = np.array([WRIST, WRIST + (f[0] - WRIST) * 0.5, f[0] - unit(f[0] - WRIST) * 0.03, f[0], f[0] + unit(f[1] - f[0]) * 0.03, (f[0] + f[1]) / 2, f[1] - unit(f[1] - f[0]) * 0.03, f[1], f[1] + unit(f[2] - f[1]) * 0.014])
                k = (1.0, 0.92, 0.92)[i]
                a, b = (self.names.index(f"finger_{side}_{i}{q}") for q in (0, 1))

                def frule(p, s=s, f=f, a=a, b=b):
                    w = np.zeros((len(p), len(self.names)))
                    t = smoothstep(-0.03, 0.03, (p * [s, 1, 1] - f[0]) @ unit(unit(f[0] - WRIST) + unit(f[1] - f[0])))
                    w[:, a], w[:, b] = 1 - t, t
                    return w
                self._bone("wing_finger", pts * m, np.array([0.026, 0.0185, 0.0175, 0.0215, 0.0165, 0.0140, 0.0145, 0.0185, 0.015]) * k, plain, frule, 8)
                d = f[2] - f[1]
                self.horn("wing_claw", np.array([f[1], f[1] + d * 0.45 + v3(0, 0.010, 0), f[2]]) * m, 0.0165 * k, f"finger_{side}_{i}1", steps=5, sides=6, plain=claw)
            if spur:
                d = SPUR - WRIST
                self.horn("wing_claw", np.array([WRIST + d * 0.10, WRIST + d * 0.60 + v3(-0.012, 0.022, 0.012), SPUR + v3(0, -0.030, 0)]) * m, 0.034, f"thumb_{side}", steps=6, sides=7, plain=claw)
            # Skin. Every patch: its four corners in the net, the number of steps along the hand and outwards.
            soup = {1: [], -1: []}
            deep = {"a": 0.42, "f0": 0.24, "f1": 0.24}

            def edge(name, t):  # how far the skin reaches out between two fingers: a scallop
                return 1 - deep[name] * (4 * t * (1 - t)) ** 0.75

            def patch(corners, u0, u1, name, vs):
                ids = [self.names.index(f"skin_{q}_{side}") for q in corners[0]] + [self.names.index(f"skin_{q}_{side}") for q in corners[1]]
                return ids, u0, u1, name, vs
            cells = []
            for i in range(4):
                cells.append((("a%d" % i, "a%d" % (i + 1)), ("b%d" % i, "b%d" % (i + 1)), ("c%d" % i, "c%d" % (i + 1)), i / 4, (i + 1) / 4, "a"))
            for k, (A, C) in enumerate((("4", "g1"), ("g1", "g0"))):
                am, ae = ("b4", "c4") if A == "4" else ("g1m", "g1e")
                cells.append((("a4", "a4"), (am, f"f{k}m"), (ae, f"f{k}e"), 0.0, 0.5, f"f{k}"))
                cells.append((("a4", "a4"), (f"f{k}m", C + "m"), (f"f{k}e", C + "e"), 0.5, 1.0, f"f{k}"))
            for top, mid, low, u0, u1, name in cells:
                nu, nv = (4, 7) if name == "a" else (4, 8)
                U = np.linspace(u0, u1, nu)
                rows = []
                for t in np.linspace(0, 1, nv):
                    v = t * edge(name, U) * 2  # 0..2 across the two cells
                    rows.append(v)
                V = np.array(rows)
                X = (U[None] - u0) / (u1 - u0) * np.ones(V.shape)
                ids, W, Q = np.zeros(V.shape + (4,), int), np.zeros(V.shape + (4,)), np.zeros(V.shape + (3,))
                # A corner may only use one cell of the net; on the line between two both agree.
                lower = V > 1
                for flag, (r0, r1) in ((False, (top, mid)), (True, (mid, low))):
                    k = lower == flag
                    f = V - flag
                    w = np.stack([(1 - f) * (1 - X), (1 - f) * X, f * (1 - X), f * X], -1)
                    W[k] = w[k]
                    ids[k] = [self.names.index(f"skin_{q}_{side}") for q in (*r0, *r1)]
                    Q[k] = sum(w[..., j:j + 1] * NET[q] for j, q in enumerate((*r0, *r1)))[k]
                full = np.zeros(V.shape + (len(self.names),))
                for j in range(4):
                    np.add.at(full, (*np.indices(V.shape), ids[..., j]), W[..., j])
                Q = Q * m
                uv = (np.abs(Q[..., [0, 2]]) * [1, np.nan]) if False else np.stack([(np.abs(Q[..., 0]) - lo[0]) / (hi[0] - lo[0]), (hi[1] - Q[..., 2]) / (hi[1] - lo[1])], -1)
                uv = np.stack([r[0] + (r[2] - r[0]) * np.clip(uv[..., 0], 0.004, 0.996), r[1] + (r[3] - r[1]) * np.clip(uv[..., 1], 0.004, 0.996)], -1)
                for face in (1, -1):
                    G = Q + v3(0, 0.0022 * face, 0)
                    P, T, W3 = grid_tris(G), grid_tris(uv), grid_tris(full)
                    good = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) > 1e-9
                    P, T, W3 = P[good], T[good], W3[good]
                    bad = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])[:, 1] * face < 0
                    P[bad], T[bad], W3[bad] = P[bad][:, ::-1], T[bad][:, ::-1], W3[bad][:, ::-1]
                    soup[face].append((P, T, W3))
            for face in (1, -1):
                P, T, W3 = (np.concatenate([q[i] for q in soup[face]]) for i in range(3))
                N = np.broadcast_to(v3(0, face, 0), P.shape)
                self.add_weighted("wing_skin", "Hide", P, N, T, W3, 1.0 if face > 0 else 0.90)

    def add_weighted(self, name, mat, P, N, uv, W, tone):
        """Like add(), with the weights of every corner given (triangles, 3, bones)."""
        if self.only and not name.startswith(self.only):
            return
        part = self.M.add(name, "skin", mat, P, N, uv, np.full(P.shape, tone), ao=0.0, shade="wing")
        assert len(part["P"]) == len(P)
        w = W.reshape(-1, W.shape[-1])
        top = np.argsort(-w, 1)[:, :4]
        q = np.take_along_axis(w, top, 1)
        part["J"], part["W"] = top.astype(np.uint8), (q / q.sum(1, keepdims=True)).astype(np.float32)

    def _bone(self, name, path, rad, plain, rule, sides):
        """Tube with a radius of its own at every point, darker below."""
        t, n, b = frames(path, v3(0, 1, 0))
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        G = path[:, None] + (b[:, None] * np.cos(a)[None, :, None] + n[:, None] * np.sin(a)[None, :, None]) * rad[:, None, None]
        G = np.concatenate([G, np.broadcast_to(path[-1:, None], (1, sides, 3))])
        tone = np.broadcast_to(0.86 + 0.14 * np.sin(a), G.shape[:2])
        knob = np.concatenate([np.interp(rad / np.maximum(np.convolve(np.pad(rad, 1, mode="edge"), [0.5, 0, 0.5], "valid"), 1e-6), [0.9, 1.15], [0.92, 1.06]), [0.9]])
        tone = tone * knob[:, None]
        X = grid_tris(np.concatenate([G, tone[..., None]], -1), wrap_u=True)
        mid = grid_tris(np.broadcast_to(np.concatenate([path, path[-1:]])[:, None], G.shape), wrap_u=True)
        P = X[..., :3]
        if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - mid.mean(1))).sum() < 0:
            X = X[:, ::-1]
        self.add(name, "skin", "Coat", X[..., :3], corner_normals(X[..., :3], 70), plain=plain, col=np.minimum(X[..., 3:], 1) * np.ones(3), rule=rule, ao=0.4, shade="wing")

    # ------------------------------------------------------------ tack

    def saddle(self, plain=2, deep=3, trim=None, tris=1700):
        """Leather saddle as drawn: a thick roll in front and a higher one behind. Seat at height 0.79."""
        front, rear = ((0, 0.792, 0.112), (0.092, 0.060, 0.036), 26), ((0, 0.800, -0.114), (0.122, 0.084, 0.034), -20)

        def f(p):
            under = trunk(p)
            d = ball(p, (0.0, 0.742, 0.0), (0.125, 0.044, 0.120))
            for c, r, lean in (front, rear):
                d = join(d, ball(turned(p, c, rot((1, 0, 0), lean)), c, r), 0.026)
            m = mirror(p)
            skirt = common(np.abs(under - 0.024) - 0.010, box(p, (0, 0.770, 0.000), (0.30, 0.125, 0.122), 0.05), 0.012)
            pad = common(np.abs(under - 0.014) - 0.010, box(p, (0, 0.755, 0.010), (0.30, 0.150, 0.158), 0.05), 0.012)
            return join(join(d, skirt, 0.016), pad, 0.003)
        P, N = field_mesh(f, (-0.24, 0.58, -0.20), (0.24, 0.90, 0.20), 0.0052, tris, relax=3)
        inside = trunk(P.mean(1)) < 0.006
        P, N = P[~inside], N[~inside]
        c = P.mean(1)
        low = trunk(c) < 0.0255
        self.add("saddle", "saddle", "Coat", P[~low], N[~low], plain=plain, ao=0.9)
        self.add("saddle", "saddle", "Coat", P[low], N[low], plain=deep, ao=0.9)
        for c, r, lean in (front, rear):  # piping round the rolls
            m = rot((1, 0, 0), lean)
            a = np.radians(np.linspace(-100, 100, 21))
            way = 1 if c[2] > 0 else -1
            ring = np.array([v3(math.sin(q) * r[0] * 0.93, math.cos(q) * r[1] * 0.93, 0) for q in a])
            best = max((m, m.T), key=lambda q: -np.abs(ball(turned(np.array(c) + ring / 0.93 @ q.T, c, m), c, r)).sum())
            q, n = self.lay_on(f, np.array(c) + (ring + v3(0, 0, -way * 0.012)) @ best.T, 0.0)
            self.add("saddle_trim", "saddle", trim or "Coat", *sweep(q, round_profile(5) * 0.0062, n, crease=70), **({} if trim else {"plain": deep}))
        for s in (1, -1):
            for z, y in ((-0.060, 0.690), (-0.086, 0.676)):
                p, n = self.on(f, v3(0, y, z)[None], v3(s, 0.1, 0)[None])
                self.add("stud", "saddle", "Gold", *dome(p[0] - n[0] * 0.001, n[0], 0.0090, 0.007, 8, 2))
            self.stirrup(s, plain, "Gold")

    def stirrup(self, s, plain=2, mat="Gold", w=0.081, up=0.044, h=0.082):
        """Wide iron for a heavy boot. The bone sits `h` over the tread as in the horses, the arch rises over the instep."""
        side = TAG[s]
        top, end = self.j("leather_l") * [s, 1, 1], self.j("stirrup_l") * [s, 1, 1]
        out = v3(s, 0, 0)
        path = np.linspace(top + v3(0.010 * s, 0.035, 0), end + v3(0, up + 0.008, 0), 7)
        self.strap("leather", path, out, 0.023, 0.006, plain=plain, rule=self.chained([f"leather_{side}", f"stirrup_{side}"]))
        self.buckle("leather", path[2] + out * 0.005, out, (0, 1, 0), 0.0175, 0.0175, region=f"leather_{side}")
        arch = np.array([v3(q * w * 0.99, up - (h + up) * (1 - (1 - abs(q) ** 2.4) ** 0.62) if abs(q) < 1 else -h, 0) for q in np.linspace(-1, 1, 17)])
        self.add("stirrup", f"stirrup_{side}", mat, *sweep(arch + end, round_profile(6) * [0.0105, 0.0065], np.array([unit(v3(q[0], 0.03 + 0.4 * (q[1] + h), 0)) for q in arch]), crease=60))
        self.add("stirrup", f"stirrup_{side}", mat, *sweep(np.array([v3(-w, -h, 0), v3(0, -h - 0.001, 0), v3(w, -h, 0)]) + end, bar(0.046, 0.009), (0, 1, 0)))

    def harness(self, plain=2, w=0.036, gem=None):
        """Strap from the saddle down over the shoulder to the breast, with big buckles, and the girth in front of the wings."""
        f = self.whole
        a = np.linspace(-1, 1, 33)
        pts = np.stack([0.165 * np.sin(a * 1.571), 0.545 + 0.175 * np.abs(a) ** 1.35, 0.095 + 0.30 * np.maximum(np.cos(a * 1.571), 0) ** 0.70], 1)
        p, n = self.lay_on(f, pts, 0.0)
        p = p + n * 0.007
        self.strap("breast", p, n, w, 0.0065, plain=plain)
        for d in (1, -1):
            q = p + unit(np.cross(n, np.gradient(p, axis=0))) * d * w * 0.42
            self.add("breast_edge", "skin", "Coat", *sweep(q + n * 0.0050, half_round(0.0060, 0.0030, 4), n, crease=95), plain=3)
        if gem:
            m = len(p) // 2
            self.disc("breast_gem", "skin", "Gold", p[m] + n[m] * 0.006, n[m], 0.050, 0.012, rule=self.fixed(p[m]))
            self.gem("breast_gem", "skin", gem, p[m] + n[m] * 0.014, n[m], (0, 1, 0), 0.026, 0.038, 0.016, "Gold", 0.0075, rule=self.fixed(p[m]))
        else:
            for i in (13, 19):
                self.buckle("breast_buckle", p[i] + n[i] * 0.007, n[i], p[i + 1] - p[i - 1], 0.022, 0.027, 0.0050, rule=self.fixed(p[i]))
        for i in (7, 25):
            self.buckle("breast_buckle", p[i] + n[i] * 0.007, n[i], p[i + 1] - p[i - 1], 0.026, 0.031, 0.0056, rule=self.fixed(p[i]))
        ang = np.radians(np.linspace(62, 298, 23))
        g, nn = reach(trunk, np.stack([0 * ang, 0 * ang + 0.560, 0 * ang + 0.050], 1), np.stack([np.sin(ang), np.cos(ang), 0 * ang], 1))
        self.strap("girth", g + nn * 0.006, nn, w * 1.05, 0.006, plain=3, rule=self.stiff("body"))
        for i in (3, 19):
            self.buckle("girth_buckle", g[i] + nn[i] * 0.011, nn[i], g[i + 1] - g[i - 1], 0.025, 0.030, 0.0056, rule=self.stiff("body"))

    def bridle(self, w=0.0125, h=0.0060, gem=None):
        """Golden mask round the eyes, joined over the nose, with a ring at the corner of the mouth for the reins."""
        rule = self.stiff("head")
        a = np.radians(np.linspace(-118, 118, 21))
        c = v3(0, 0.925, 0.652)
        p, n = reach(skull, np.broadcast_to(c, (21, 3)), np.stack([np.sin(a), np.cos(a), 0.10 * np.cos(a)], 1))
        self.strap("bridle", p + n * 0.003, n, w * 1.15, h, "Gold", rule=rule)
        for s in (1, -1):
            def way(pts, w_, more=0.0, mat="Gold", **k):
                q, nn = self.lay_on(skull, spline(np.array(pts) * [s, 1, 1], np.linspace(0, 1, 13)), 0.003 + more)
                self.strap("bridle", q, nn, w_, h, mat, rule=rule, **k)
            way([(0.036, 0.952, 0.655), (0.052, 0.986, 0.625), (0.068, 0.998, 0.580), (0.076, 0.984, 0.530), (0.078, 0.955, 0.502)], w)
            way([(0.040, 0.925, 0.652), (0.054, 0.932, 0.615), (0.066, 0.930, 0.570), (0.074, 0.938, 0.530), (0.078, 0.955, 0.502)], w)
            q, nn = self.lay_on(skull, (v3(0.050, 0.898, 0.628) * [s, 1, 1])[None], 0.006)
            self.ring("bit", q[0], nn[0], 0.0160, 0.0046, "Gold", rule=rule)
            q, nn = self.lay_on(skull, (v3(0.078, 0.955, 0.500) * [s, 1, 1])[None], 0.006)
            self.add("bridle_stud", "head", "Gold", *dome(q[0] - nn[0] * 0.004, nn[0], 0.0140, 0.0100, 10, 2))

    def grip(self, plain=2):
        """Handle on the front roll, for a rider without reins."""
        a = np.linspace(0, np.pi, 9)
        path = np.stack([0.036 * np.cos(a), 0.842 + 0.040 * np.sin(a) ** 0.8, 0.128 + 0.012 * np.sin(a)], 1)
        self.add("grip", "saddle", "Coat", *sweep(path, round_profile(7) * 0.0095, v3(0, 0, 1), crease=70), plain=plain)


def even_line(points, n):
    fine = spline(np.asarray(points, float), np.linspace(0, 1, 800))
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))])
    return np.stack([np.interp(np.linspace(0, way[-1], n), way, fine[:, i]) for i in range(3)], 1)
