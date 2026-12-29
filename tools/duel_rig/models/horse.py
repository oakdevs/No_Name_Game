"""The horse of all mounted fighters: chunky and strong, big head, short thick legs with heavy hooves.

    B = Horse("horse_aldric", COAT, PALETTE)
    B.body(); B.mane(...); B.tail(...); B.saddle(...); ...; B.save()

Metres, +Y up, the horse looks to +Z, z = 0 is under the rider. Height at the withers 0.81, ears 1.15. A variant
(horse_aldric.py, horse_cavalier.py) chooses colours, hair, tack and armour; anatomy and joints are always these.
"""
from PIL import Image, ImageFilter

from beast import *  # noqa: F401,F403
from beast import Beast, SWATCH, SWATCHES, paint_swatches
from face import Label, mix, oval
from hair_paint import columns
from paint import curve

JOINTS = [
    ("root", None, (0, 0, 0)),
    ("body", "root", (0, 0.620, 0.020)),
    ("chest", "body", (0, 0.665, 0.170)),
    ("neck_0", "chest", (0, 0.705, 0.285)), ("neck_1", "neck_0", (0, 0.800, 0.320)), ("neck_2", "neck_1", (0, 0.890, 0.355)),
    ("head", "neck_2", (0, 0.985, 0.412)),
    ("jaw", "head", (0, 0.940, 0.435)), ("ear_l", "head", (0.040, 1.050, 0.428)),
    ("hips", "body", (0, 0.660, -0.110)),
    ("tail_0", "hips", (0, 0.748, -0.285)), ("tail_1", "tail_0", (0, 0.792, -0.350)), ("tail_2", "tail_1", (0, 0.728, -0.430)),
    ("tail_3", "tail_2", (0, 0.585, -0.440)), ("tail_4", "tail_3", (0, 0.455, -0.432)), ("tail_5", "tail_4", (0, 0.335, -0.408)),
    ("mane_0", "neck_0", (0, 0.845, 0.190)), ("mane_1", "neck_1", (0, 0.930, 0.245)), ("mane_2", "neck_2", (0, 1.010, 0.315)), ("mane_3", "head", (0, 1.068, 0.420)),
    # shoulder blade, upper arm, forearm, cannon, hoof
    ("fscap_l", "chest", (0.075, 0.760, 0.180)), ("fhum_l", "fscap_l", (0.098, 0.615, 0.345)), ("farm_l", "fhum_l", (0.096, 0.525, 0.270)),
    ("fcan_l", "farm_l", (0.090, 0.313, 0.312)), ("fpas_l", "fcan_l", (0.089, 0.118, 0.314)), ("fhoof_l", "fpas_l", (0.089, 0.060, 0.345)),
    # thigh, shin, cannon, hoof
    ("hfem_l", "hips", (0.090, 0.680, -0.180)), ("hshin_l", "hfem_l", (0.112, 0.500, -0.120)), ("hcan_l", "hshin_l", (0.100, 0.325, -0.292)),
    ("hpas_l", "hcan_l", (0.097, 0.118, -0.272)), ("hhoof_l", "hpas_l", (0.097, 0.060, -0.242)),
    # tack
    ("saddle", "body", (0, 0.790, 0.0)),
    ("leather_l", "saddle", (0.168, 0.690, 0.030)), ("stirrup_l", "leather_l", (0.232, 0.500, 0.045)),
    ("rein_l_0", "root", (0.066, 0.882, 0.540)), ("rein_l_1", "rein_l_0", (0.108, 0.765, 0.500)), ("rein_l_2", "rein_l_1", (0.142, 0.735, 0.410)),
    ("rein_l_3", "rein_l_2", (0.138, 0.765, 0.320)), ("rein_l_4", "rein_l_3", (0.095, 0.835, 0.235)), ("rein_l_5", "rein_l_4", (0.040, 0.915, 0.180)),
    ("flap_l", "body", (0.165, 0.640, 0.0)), ("bib", "chest", (0, 0.655, 0.470)),
]
# Picture of the head: seen from the side, both sides alike. (z, y) of its lower back and upper front corner.
PIC_LO, PIC_HI = np.array([0.350, 0.775]), np.array([0.650, 1.102])
EYE = np.array([0.489, 0.996])


# ---------------------------------------------------------------- shape

def trunk(p):
    d = ball(p, (0, 0.598, 0.030), (0.176, 0.182, 0.312))
    d = join(d, ball(p, (0, 0.612, 0.270), (0.156, 0.168, 0.196)), 0.06)
    d = join(d, ball(p, (0, 0.622, -0.175), (0.166, 0.152, 0.158)), 0.06)
    d = join(d, chain(p, [v3(0, 0.752, 0.215), v3(0, 0.735, 0.090), v3(0, 0.715, -0.04)], [0.054, 0.050, 0.040]), 0.06)
    # Two breast muscles with a furrow between them.
    m = mirror(p)
    return join(d, ball(m, (0.062, 0.585, 0.385), (0.074, 0.098, 0.092)), 0.030)


def neck(p):
    q = p * [1.18, 1, 1]
    d = chain(q, [v3(0, 0.690, 0.255), v3(0, 0.780, 0.300), v3(0, 0.880, 0.342), v3(0, 0.975, 0.392)], [0.150, 0.129, 0.105, 0.084], 0.03)
    # The crest carries the mane.
    return join(d, chain(p, [v3(0, 0.800, 0.170), v3(0, 0.905, 0.235), v3(0, 0.995, 0.308), v3(0, 1.040, 0.385)], [0.030, 0.030, 0.030, 0.030]), 0.04)


def head(p):
    m = mirror(p)
    d = ball(m, (0, 1.000, 0.432), (0.068, 0.066, 0.068))
    d = join(d, ball(m, (0.031, 0.942, 0.432), (0.046, 0.070, 0.066)), 0.020)  # cheek
    d = join(d, chain(m, [v3(0, 1.018, 0.462), v3(0, 0.962, 0.512), v3(0, 0.905, 0.552)], [0.054, 0.045, 0.046], 0.01), 0.026)
    d = join(d, chain(m, [v3(0.016, 0.905, 0.450), v3(0.012, 0.868, 0.520)], [0.038, 0.030]), 0.026)
    d = join(d, ball(m, (0, 0.888, 0.558), (0.055, 0.050, 0.055)), 0.022)  # muzzle
    d = join(d, ball(m, (0.028, 0.902, 0.580), (0.026, 0.028, 0.030)), 0.014)
    d = join(d, ball(m, (0, 0.846, 0.548), (0.037, 0.025, 0.040)), 0.010)  # chin and lower lip
    # Brow bone, cheekbone and the hollow for the eye.
    d = join(d, chain(m, [v3(0.036, 1.022, 0.505), v3(0.056, 1.026, 0.484), v3(0.062, 1.016, 0.456)], [0.012, 0.014, 0.010]), 0.014)
    d = join(d, chain(m, [v3(0.058, 0.972, 0.450), v3(0.044, 0.955, 0.500), v3(0.030, 0.935, 0.535)], [0.012, 0.011, 0.008]), 0.020)
    d = join(d, ball(m, (0.050, 0.997, 0.482), (0.020, 0.024, 0.026)), 0.010)
    # Nostril and mouth.
    d = carve(d, ball(turned(m, (0.036, 0.905, 0.606), rot((1, 0, 0), 25)), (0.036, 0.905, 0.606), (0.0095, 0.0145, 0.0110)), 0.006)
    lip = chain(m, [v3(0.0, 0.8655, 0.610), v3(0.030, 0.8655, 0.590), v3(0.046, 0.8665, 0.556), v3(0.050, 0.8640, 0.524)], [0.0042, 0.0042, 0.0038, 0.0020])
    return carve(d, lip, 0.006)


def foreleg(p):
    d = ball(turned(p, (0.090, 0.625, 0.265), rot((1, 0, 0), -28)), (0.090, 0.625, 0.265), (0.070, 0.142, 0.098))  # shoulder
    d = join(d, chain(p, [v3(0.098, 0.575, 0.305), v3(0.095, 0.500, 0.292), v3(0.091, 0.400, 0.305), v3(0.090, 0.345, 0.310)], [0.086, 0.077, 0.059, 0.049], 0.02), 0.045)
    d = join(d, ball(p, (0.090, 0.313, 0.320), (0.0545, 0.051, 0.0535)), 0.020)  # knee
    d = join(d, chain(p, [v3(0.090, 0.290, 0.314), v3(0.089, 0.200, 0.312), v3(0.089, 0.140, 0.312)], [0.0455, 0.0405, 0.044]), 0.016)
    d = join(d, ball(p, (0.089, 0.122, 0.306), (0.050, 0.044, 0.051)), 0.020)  # fetlock
    return join(d, chain(p, [v3(0.089, 0.112, 0.314), v3(0.089, 0.062, 0.342)], [0.040, 0.049]), 0.012)


def hindleg(p):
    d = ball(turned(p, (0.095, 0.590, -0.170), rot((1, 0, 0), 14)), (0.095, 0.590, -0.170), (0.084, 0.155, 0.128))  # thigh
    d = join(d, chain(p, [v3(0.108, 0.520, -0.145), v3(0.108, 0.440, -0.190), v3(0.102, 0.365, -0.262)], [0.098, 0.079, 0.054], 0.02), 0.045)
    d = join(d, chain(p, [v3(0.100, 0.352, -0.302), v3(0.100, 0.318, -0.288)], [0.036, 0.050]), 0.018)  # hock with its point
    d = join(d, chain(p, [v3(0.100, 0.305, -0.284), v3(0.098, 0.205, -0.274), v3(0.097, 0.140, -0.272)], [0.048, 0.0425, 0.045]), 0.018)
    d = join(d, ball(p, (0.097, 0.122, -0.280), (0.047, 0.042, 0.049)), 0.020)
    return join(d, chain(p, [v3(0.097, 0.112, -0.272), v3(0.097, 0.062, -0.244)], [0.041, 0.050]), 0.012)


class Horse(Beast):
    def __init__(self, key, colors, palette, seed=5):
        """colors: coat, hoof, leather, dark leather, inner ear, skin of the muzzle, hair ground, stirrup pad (hex, see SWATCHES)."""
        super().__init__(key, JOINTS, palette, seed)
        self.colors = colors
        def back(p):
            z = p[:, 2]
            f, h = smoothstep(0.090, 0.260, z), smoothstep(-0.040, -0.190, z)
            return np.stack([h, 1 - f - h, f], 1)
        self.limb("trunk", trunk, ["hips", "body", "chest"], blend=0.05, lead=back)
        self.limb("neck", neck, ["chest", "neck_0", "neck_1", "neck_2", "head"], (0.045, 0.050, 0.050, 0.045), blend=0.055)
        self.limb("head", head, ["head", "jaw"], blend=0.030, lead=self._jaw)
        self.limb("foreleg", foreleg, ["fscap_l", "fhum_l", "farm_l", "fcan_l", "fpas_l"], (0.060, 0.050, 0.034, 0.026), "l", 0.028)
        self.limb("hindleg", hindleg, ["hfem_l", "hshin_l", "hcan_l", "hpas_l"], (0.060, 0.036, 0.026), "l", 0.028)
        self.whole = self.field()
        self.bare = self.field("trunk", "foreleg", "hindleg")  # without neck and head: what blankets lie on

    @staticmethod
    def _jaw(p):
        """The lower jaw turns below the line of the mouth."""
        line = np.interp(p[:, 2], [0.420, 0.500, 0.522, 0.556, 0.590, 0.62], [0.850, 0.858, 0.864, 0.8665, 0.8655, 0.8655])
        f = smoothstep(0.004, -0.006, p[:, 1] - line) * smoothstep(0.425, 0.500, p[:, 2])
        return np.stack([1 - f, f], 1)

    # ------------------------------------------------------------ skin

    def head_uv(self, P):
        q = (P[..., [2, 1]] - PIC_LO) / (PIC_HI - PIC_LO)
        return np.stack([np.clip(q[..., 0], 0.004, 0.996), np.clip(1 - q[..., 1], SWATCH + 0.012, 0.996)], -1)

    def body(self, tris=(3450, 3050, 700), feather=None, legs=None, dapple=0.0, hidden=None):
        """Skin of the whole horse. feather: tint of long hair over the hooves, None for short hair. hidden: field that is negative where armour covers the skin. legs: tint towards the hooves."""
        f = self.whole
        legs = np.ones(3) if legs is None else np.array(legs, float)

        def shade(P, on_head=False):
            c = np.ones(P.shape)
            low = smoothstep(0.42, 0.16, P[..., 1])
            c = c * (1 - low[..., None] * (1 - legs))
            if dapple:  # round light spots on croup and barrel
                g = np.sin(P[..., 1] * 95 + 3 * np.sin(P[..., 2] * 40)) * np.sin(P[..., 2] * 90 + 3 * np.sin(P[..., 1] * 37))
                c = c * (1 - dapple * (0.5 - 0.5 * g) * smoothstep(0.40, 0.55, P[..., 1]) * smoothstep(0.1, -0.1, P[..., 2]))[..., None]
            return c

        lo, hi = v3(-0.12, 0.79, 0.345), v3(0.12, 1.09, 0.66)
        P, N = field_mesh(f, lo, hi, 0.0028, tris[0], relax=3)
        c = P.mean(1)
        cap = c[:, 2] < 0.356 + 0.35 * np.clip(0.93 - c[:, 1], 0, 1)
        P, N = P[~cap], N[~cap]
        uv = self.head_uv(P)
        uv[c[~cap][:, 2] < 0.366] = self.swatch(0, (1, 3))[0, 0]
        depth = smoothstep(0.004, -0.007, ball(turned(mirror(P), (0.036, 0.905, 0.606), rot((1, 0, 0), 25)), (0.036, 0.905, 0.606), (0.0125, 0.0180, 0.0140)))
        self.add("head", "skin", "Coat", P, N, uv, 1 - depth[..., None] * v3(0.86, 0.90, 0.90), ao=0.8)

        P, N = field_mesh(f, (-0.22, 0.36, -0.36), (0.22, 1.09, 0.50), 0.0060, tris[1], relax=3)
        c = P.mean(1)
        keep = ((c[:, 2] < 0.384 + 0.35 * np.clip(0.93 - c[:, 1], 0, 1)) | (c[:, 1] < 0.812)) & (c[:, 1] > 0.366)
        P, N = P[keep], N[keep]
        c = P.mean(1)
        low = (c[:, 1] < 0.452) & (np.minimum(foreleg(mirror(c)), hindleg(mirror(c))) < trunk(c))
        self.add("body", "skin", "Coat", P[~low], N[~low], self.swatch(0, P[~low].shape[:2]), shade(P[~low]), ao=0.8)
        if hidden:
            k = hidden(P[~low]) < 0
            self.M.parts[-1:] = []
            P, N = P[~low][~k.all(1)], N[~low][~k.all(1)]
            self.add("body", "skin", "Coat", P, N, self.swatch(0, P.shape[:2]), shade(P), ao=0.8)
        for name, g, z in (("foreleg", foreleg, (0.21, 0.43)), ("hindleg", hindleg, (-0.38, -0.02))):
            P, N = field_mesh(self.whole, (0.012, 0.035, z[0]), (0.215, 0.485, z[1]), 0.0046, tris[2], relax=3)
            c = P.mean(1)
            k = (c[:, 1] > 0.042) & (c[:, 1] < 0.481) & (g(c) < trunk(c) + 0.010)
            P, N = P[k], N[k]
            for s in (1, -1):
                a = (P, N) if s > 0 else flipped(P, N)
                self.add(name, "skin", "Coat", *a, self.swatch(0, P.shape[:2]), shade(a[0]), ao=0.8)
        for s in (1, -1):
            self.hoof(s, "fhoof_l", 0.0)
            self.hoof(s, "hhoof_l", 0.0)
            if feather is not None:
                self.feather(s, "fpas_l", "fhoof_l", feather)
                self.feather(s, "hpas_l", "hhoof_l", feather)
            self.ear(s)

    def hoof(self, s, bone, turn):
        c = self.j(bone)
        a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
        rows = []
        for y, rx, rz, z in ((0.074, 0.046, 0.046, -0.002), (0.066, 0.0560, 0.0560, 0.001), (0.034, 0.0635, 0.0650, 0.010), (0.004, 0.0690, 0.0715, 0.018), (0.0, 0.0665, 0.0690, 0.018), (0.003, 0.0004, 0.0004, 0.010)):
            back = np.where(np.cos(a) < 0, 0.86, 1.0)  # flatter behind
            rows.append(np.stack([c[0] + np.sin(a) * rx, 0 * a + y, c[2] + np.cos(a) * rz * back + z], -1))
        G = np.array(rows)
        P = outward(grid_tris(G, wrap_u=True), c * [1, 0.5, 1])
        N = corner_normals(P, 40)
        col = np.repeat((0.80 + 0.32 * smoothstep(0.0, 0.06, P[..., 1]))[..., None], 3, -1)
        if s < 0:
            P, N = flipped(P, N)
        self.add("hoof", bone if s > 0 else bone.replace("_l", "_r"), "Coat", P, N, plain=1, col=np.minimum(col, 1), ao=0.8)

    def feather(self, s, fet, hoof, tint):
        """Long soft hair over the hoof: two bells with grooves and pointed hems, longest behind."""
        a0, a1 = self.j(fet), self.j(hoof)
        both = [fet, hoof] if s > 0 else [fet.replace("_l", "_r"), hoof.replace("_l", "_r")]
        ia, ib = (self.names.index(b) for b in both)

        def rule(p):
            w = np.zeros((len(p), len(self.names)))
            f = 0.75 * smoothstep(0.125, 0.060, p[:, 1])
            w[:, ia], w[:, ib] = 1 - f, f
            return w
        a = np.linspace(0, 2 * np.pi, 32, endpoint=False)
        for tier, (y0, y1, r0, r1, n, turn) in enumerate(((0.118, 0.041, 0.044, 0.0750, 8, 0.3), (0.235, 0.090, 0.033, 0.0670, 7, 0.0))):
            tooth = np.abs(np.sin(n * (a + turn) / 2))  # 0 in the grooves, 1 in the middle of a tuft
            tuft = tooth ** 0.6
            behind = 0.5 - 0.5 * np.cos(a)
            rows, tone = [], []
            for v in (0, 0.36, 0.72, 1.0):
                low = y1 - 0.016 * tuft + 0.010 - 0.012 * behind * (tier == 1)
                y = y0 + (low - y0) * v
                r_ = r0 + (r1 - r0) * (math.sin(v * 1.75) / math.sin(1.75 * 0.9)) * 1.0 + 0.0065 * (tuft - 0.6) * v
                t = np.clip((a0[1] - y) / (a0[1] - a1[1]), 0, 1.1)
                cz = a0[2] + (a1[2] - a0[2]) * t - 0.004
                rows.append(np.stack([a0[0] + np.sin(a) * r_, y, cz + np.cos(a) * r_ * (1 + 0.10 * behind * v)], -1))
                tone.append(1 - 0.22 * v * (1 - tooth) ** 1.5)
            rows.append(rows[-1] * [1, 0, 1] + (v3(a0[0], 0, cz.mean()) - rows[-1] * [1, 0, 1]) * 0.16 + v3(0, 1, 0) * (rows[-1][:, 1] + 0.004)[:, None])
            tone.append(np.full(len(a), 0.6))
            G, T = np.array(rows), np.array(tone)
            quad = grid_tris(np.concatenate([G, T[..., None]], -1), wrap_u=True)
            P, col = quad[..., :3], quad[..., 3]
            ref = np.stack([0 * P[..., 0] + a0[0], P[..., 1], 0 * P[..., 2] + (a0[2] + a1[2]) / 2], -1).mean(1)
            bad = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - ref)).sum(1) < 0
            under = np.repeat(np.arange(4) == 3, 2 * len(a)) if len(bad) == 8 * len(a) else np.zeros(len(bad), bool)
            bad = np.where(under, np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])[:, 1] > 0, bad)
            P[bad], col[bad] = P[bad][:, ::-1], col[bad][:, ::-1]
            N = corner_normals(P, 62)
            if s < 0:
                P, N = flipped(P, N)
                col = col[:, ::-1]
            self.add("feather", "skin", "Coat", P, N, self.swatch(0, P.shape[:2]), np.clip(col[..., None] * np.array(tint, float), 0, 1), rule=rule, ao=0.5)

    def ear(self, s, length=0.098, half=0.027):
        """Cupped forwards, soft tip."""
        root = v3(0.038 * s, 1.040, 0.424)
        axis = unit(v3(0.16 * s, 1.0, 0.10))
        front = unit(v3(0.42 * s, 0.0, 1.0) - axis * (v3(0.42 * s, 0, 1.0) @ axis))
        side = np.cross(axis, front)
        G = []
        for k in np.linspace(0, 1, 7):
            h = half * math.sin(math.pi * min(1, 0.22 + 0.50 * k)) * (1 - k ** 3.2) + 0.0008
            c = root + axis * length * k + front * 0.010 * k ** 2 - side * 0.006 * s * math.sin(math.pi * k)
            u = np.linspace(-1, 1, 7)
            G.append(c + side * (u * h)[:, None] - front * (h * 0.95 * (1 - u ** 2) ** 0.8)[:, None])
        G = np.array(G)
        P, N = sheet(G, 0.0070, center=G.mean((0, 1)) - front * 0.08, crease=75)
        inner = (N @ front).mean(1) > 0.35
        bone = "ear_l" if s > 0 else "ear_r"
        self.add("ear", bone, "Coat", P[~inner], N[~inner], plain=0, ao=0.6)
        self.add("ear", bone, "Coat", P[inner], N[inner], plain=4, ao=0.6)

    # ------------------------------------------------------------ hair

    def crest(self, t):
        """Points on the crest of the neck, 0 withers .. 1 poll, and the way it runs."""
        line = [(0, 0.822, 0.150), (0, 0.900, 0.198), (0, 0.980, 0.262), (0, 1.040, 0.335), (0, 1.072, 0.400)]
        p = spline(np.array(line), t)
        return p, unit(spline(np.array(line), np.clip(t + 0.02, 0, 1)) - spline(np.array(line), np.clip(t - 0.02, 0, 1)))

    def mane(self, length=0.175, width=0.041, rows=8, off=0.008, right=0.65, forelock=True, fringe=(1.0, 0.0), seed=3, swing=0.75, lift=0.0, spike=0.0):
        """Thick locks from the crest to both sides, most of them to the right where the duel looks. off: height above the neck.
        spike: how far the tips stand off (rough mane)."""
        g = np.random.default_rng(seed)
        nodes = np.array([self.j(f"mane_{i}")[1] for i in range(4)])
        base = [self.names.index(b) for b in ("neck_0", "neck_1", "neck_2", "head")]
        free = [self.names.index(f"mane_{i}") for i in range(4)]
        L = Locks(8, seed)
        neck_f = self.field("neck", "trunk", "head")

        def lay(t, s, ln, w, rise, back, strip=None):
            p, way = self.crest(np.array([t]))
            p, way = p[0], way[0]
            out = v3(s, 0, 0)
            up = np.cross(way, out) * s
            up = up if up[1] > 0 else -up
            pts = [p + up * 0.000 - out * 0.010, p + up * (rise * 0.8 + off) + out * 0.016 - way * back * 0.15]
            axis_ = p - up * 0.075
            for k, q in ((0.55, 0.45), (1.0, 1.0)):
                a = D(18 + k * (ln / 0.12) * 62)
                d = up * math.cos(a) + out * math.sin(a) - way * 0.0
                s0, n0 = self.on(neck_f, axis_[None] - way[None] * back * q, d[None], off + rise * (1 - k * 0.55) + (spike + g.uniform(0.010, 0.030) * (k == 1.0)))
                pts.append(s0[0] - v3(0, 1, 0) * 0.012 * k)
            L.add(pts, w, w * 0.50, center=axis_, strip=strip, steps=7, sides=4, root=0.70, belly=0.42, point=1.7, flat=0.3)

        for row, (n, ln, w, rise) in enumerate(((rows + 1, 1.0, 1.0, 0.004), (rows, 0.72, 0.95, 0.014), (rows - 1, 0.40, 0.85, 0.022))):
            for i in range(n):
                t = (i + 0.5 * (row % 2) + g.uniform(-0.12, 0.12)) / n * 0.97 + 0.02
                for s in (-1, 1):
                    if s > 0 and row == 0 and g.random() > 0.8:
                        continue
                    q = ln * (1.0 if s < 0 else 0.62 + right * 0.3) * g.uniform(0.75, 1.25) * np.interp(t, [0, 0.25, 0.8, 1], [0.55, 0.95, 1.0, 0.8])
                    lay(np.clip(t, 0, 1), s, length * q, width * w * g.uniform(0.88, 1.12), rise + lift, 0.075 * g.uniform(0.7, 1.3))
        P, N, uv, t = L.arrays()

        def rule(p, share=None):
            w = np.zeros((len(p), len(self.names)))
            x = np.interp(p[:, 1] + 0.5 * np.abs(p[:, 0]), nodes, np.arange(4))
            i = np.minimum(x.astype(int), 2)
            f = x - i
            c = swing * smoothstep(0.012, 0.085, np.abs(p[:, 0]))
            for k, h in ((0, 1 - f), (1, f)):
                for ids, q in ((base, 1 - c), (free, c)):
                    np.add.at(w, (np.arange(len(p)), np.array(ids)[i + k]), h * q)
            return w
        self.add("mane", "skin", "Mane", P, N, uv, rule=rule, ao=0.75)
        if forelock:
            self.forelock(seed, *fringe)

    def forelock(self, seed=3, scale=1.0, lower=0.0):
        L = Locks(8, seed + 1)
        for x, dx, y, z, w in ((-0.012, -0.030, 1.018, 0.505, 0.016), (0.012, 0.028, 1.022, 0.503, 0.016), (0.0, -0.004, 1.000, 0.520, 0.019), (-0.020, -0.055, 1.045, 0.475, 0.014), (0.020, 0.054, 1.048, 0.473, 0.014)):
            top = v3(x, 1.072, 0.412)
            mid = v3(x + dx * 0.5, 1.088, 0.452 + 0.01)
            end = v3(x + dx, y - lower, z + 0.004)
            L.add([top, mid, (mid * 0.45 + end * 0.55) + v3(0, 0.014, 0.016), end], w * scale, w * scale * 0.55, center=(0, 1.0, 0.43), steps=8, sides=5, root=0.6, belly=0.45, point=1.9, flat=0.35)
        P, N, uv, _ = L.arrays()
        self.add("forelock", "skin", "Mane", P, N, uv, rule=self._forelock, ao=0.75)

    def _forelock(self, p):
        w = np.zeros((len(p), len(self.names)))
        f = 0.5 * smoothstep(0.44, 0.50, p[:, 2])
        w[:, self.names.index("head")], w[:, self.names.index("mane_3")] = 1 - f, f
        return w

    def tail(self, seed=2, width=0.052, count=9):
        """Full tail: long locks round the chain of the tail, wide in the middle, the ends in points."""
        g = np.random.default_rng(seed)
        nodes = np.array([self.j(f"tail_{i}") for i in range(6)])
        path = np.concatenate([nodes, [nodes[-1] + v3(0, -0.075, 0.025)]])
        L = Locks(8, seed)
        for i in range(count + 4):
            a = 2 * np.pi * i / count + g.uniform(-0.2, 0.2)
            core = i >= count
            start, end = (0.03, g.uniform(0.80, 1.0)) if not core else (0.02, 0.92)
            pts = []
            for k in np.linspace(start, end, 7):
                c = spline(path, [k])[0]
                d = unit(spline(path, [min(k + 0.03, 1)])[0] - spline(path, [max(k - 0.03, 0)])[0])
                back = unit(v3(0, 0.35, -1) - d * (v3(0, 0.35, -1) @ d))
                r = 0.055 * np.interp(k, [0, 0.10, 0.45, 0.8, 1], [0.22, 0.60, 1.0, 0.95, 0.50]) * (0.35 if core else 1)
                b = a + 1.5 * (k - 0.5) * (1 if i % 2 else 0.7)
                c = c + v3(0, 0, 0.030 * math.sin(k * 8.5 + 0.4) * k) + v3(0.014 * math.sin(k * 6.5 + i * 0.35) * k, 0, 0)
                pts.append(c + (v3(1, 0, 0) * math.cos(b) * 1.05 + back * math.sin(b)) * r)
            mid = spline(path, [(start + end) / 2])[0]
            L.add(pts, width * g.uniform(0.85, 1.1), width * 0.62, center=mid, steps=13, sides=5, root=0.32, belly=0.50, point=1.6, flat=0.40)
        P, N, uv, _ = L.arrays()
        self.add("tail", "skin", "Mane", P, N, uv, rule=self.chained([f"tail_{i}" for i in range(6)]), ao=0.8, shade="tail")


    # ------------------------------------------------------------ tack and armour

    def lay_on(self, f, pts, off=0.0, steps=10):
        """Moves points onto the surface of f. Returns points `off` above it and the normals."""
        p = np.asarray(pts, float).copy()
        for _ in range(steps):
            g = np.stack([f(p + e) - f(p - e) for e in np.eye(3) * 2e-3], -1) / 4e-3
            p = p - g * np.clip(f(p) / np.maximum((g * g).sum(-1), 0.2), -0.03, 0.03)[..., None]
        n = unit(np.stack([f(p + e) - f(p - e) for e in np.eye(3) * 2e-3], -1))
        return p + n * off, n

    def fixed(self, point, names=None):
        """Rule for something hard that moves as one piece with the skin at a point."""
        w = self.skin(np.asarray(point, float)[None], names)[0]
        return lambda p: np.broadcast_to(w, (len(p), len(w))).copy()

    def bridle(self, off=0.004, w=0.017, mat="Coat", rings="Gold", brow=True):
        """Noseband, cheek straps, throat strap and headpiece with a ring at the bit and one at the temple."""
        f = self.field("head", "neck")
        rule = self.stiff("head")
        c, ax = v3(0, 0.913, 0.520), unit(v3(0, -0.66, 0.75))
        x, y = v3(1, 0, 0), np.cross(ax, v3(1, 0, 0))
        a = np.linspace(0, 2 * np.pi, 26, endpoint=False)[:, None]
        p, n = reach(head, c, x * np.cos(a) + y * np.sin(a))
        self.strap("bridle", p + n * off, n, w, 0.0055, mat, closed=True, rule=rule)
        bit, temple = v3(0.054, 0.893, 0.538), v3(0.066, 1.014, 0.440)
        for s in (1, -1):
            m = v3(s, 1, 1)
            def way(pts, w_, more=0.0):
                q, nn = self.lay_on(f, spline(np.array(pts) * m, np.linspace(0, 1, 12)), off + more)
                self.strap("bridle", q, nn, w_, 0.0055, mat, rule=rule)
            way([bit, (0.060, 0.945, 0.490), temple], w)
            way([temple, (0.068, 0.965, 0.402), (0.055, 0.905, 0.405), (0.026, 0.878, 0.430), (0.0, 0.868, 0.440)], w)
            way([temple, (0.058, 1.045, 0.412), (0.030, 1.068, 0.392), (0.0, 1.075, 0.385)], w)
            if brow:
                way([temple, (0.060, 1.035, 0.480), (0.034, 1.050, 0.496), (0.0, 1.052, 0.500)], w * 0.85)
            for q, R in ((temple, 0.0155), (bit, 0.0165)):
                q, nn = self.lay_on(f, (q * m)[None], off + 0.007)
                self.ring("bit", q[0], nn[0], R, 0.0046, rings, rule=rule)
                if R < 0.016:
                    self.add("bit", "head", rings, *dome(q[0] - nn[0] * 0.006, nn[0], 0.0105, 0.009, 10, 2))

    def chamfron(self, off=0.007, mat="Steel", trim="Gold", gem=None):
        """Plate over forehead and nose, cut out over the eyes."""
        v = np.linspace(0, 1, 13)
        half = np.interp(v, *zip(*[(q, w) for q, w in zip(np.linspace(0, 1, 60), spline(np.array([(0.030, 0, 0), (0.046, 0, 0), (0.057, 0, 0), (0.058, 0, 0), (0.047, 0, 0), (0.040, 0, 0), (0.035, 0, 0), (0.024, 0, 0), (0.002, 0, 0)]), np.linspace(0, 1, 60))[:, 0])]))
        base = np.stack([0 * v, np.interp(v, [0, 0.4, 1], [1.030, 0.985, 0.900]), np.interp(v, [0, 0.4, 1], [0.405, 0.435, 0.500])], 1)
        d = unit(np.stack([0 * v, np.interp(v, [0, 0.4, 1], [1.0, 0.70, 0.70]), np.interp(v, [0, 0.4, 1], [0.62, 0.72, 0.72])], 1))
        u = np.linspace(-1, 1, 11)
        start = base[:, None] + v3(1, 0, 0) * (u[None] * half[:, None])[..., None]
        p, n = reach(head, start, np.broadcast_to(d[:, None], start.shape))
        lift = off + 0.006 * (1 - np.abs(u)) ** 1.0  # keel down the middle
        G = p + n * lift[None, :, None]
        self.plate("chamfron", "head", G, mat, (0, 0.95, 0.43), 0.004, (trim, "tblr", 0.0085, 0.0052), crease=24)
        if gem:
            c, nn = at(G, 0.5, 0.50), at(surface_normals(G, (0, 0.95, 0.43)), 0.5, 0.50)
            self.gem("chamfron_gem", "head", gem[0], c + nn * 0.001, nn, (0, 1, 0), 0.0160, 0.0260, 0.011, trim, 0.0052, **gem[1])

    def crinet(self, cuts=(0.98, 0.83, 0.68, 0.54, 0.41), off=0.010, mat="Steel", trim="Gold", lobe=True, slope=0.16):
        """Overlapping bands round the neck, each hard and carried by the bones under its middle."""
        A = np.array([(0, 0.670, 0.225), (0, 0.780, 0.290), (0, 0.880, 0.335), (0, 0.965, 0.375)])
        f = self.field("neck", "trunk")
        for i in range(len(cuts) - 1):
            top, low = cuts[i] + 0.02, cuts[i + 1] - 0.025
            g = np.linspace(6, 354, 25)
            half = np.minimum(g, 360 - g)
            G = np.empty((4, 25, 3))
            for r in range(4):
                v = r / 3
                k = top + (low - top) * v - slope * (1 - np.cos(np.radians(half))) / 2 - 0.05 * v * np.exp(-((half - 62) / 22) ** 2) * lobe
                c = spline(A, np.clip(k, 0, 1)) + np.minimum(k, 0)[:, None] * (A[1] - A[0]) * 3
                way = unit(A[-1] - A[0])
                back = unit(v3(0, 0.62, -0.78) - way * (v3(0, 0.62, -0.78) @ way))
                dirs = back * np.cos(np.radians(g))[:, None] + v3(1, 0, 0) * np.sin(np.radians(g))[:, None]
                p, n = reach(f, c, dirs)
                G[r] = p + n * (off + 0.006 * v + 0.0015 * (i % 2))
            mid = spline(A, [np.clip((top + low) / 2 - slope / 2, 0, 1)])[0]
            self.plate("crinet", "skin", G, mat, mid, 0.004, (trim, "b", 0.0105, 0.0055), rivets=[(q, 0.74, 0.0075) for q in (0.165, 0.835)] if lobe else (), rule=self.fixed(mid, ("neck",)))

    def saddle(self, plain=2, trim="Gold", deep=3, horn=False):
        """Leather saddle with high pommel and cantle; seat at height 0.79. horn: a knob on the pommel."""
        lobes = (((0, 0.790, 0.114), (0.112, 0.082, 0.024), 10, 1), ((0, 0.792, -0.104), (0.142, 0.086, 0.026), -16, -1))

        def f(p):
            under = trunk(p)
            m = mirror(p)
            d = ball(p, (0.0, 0.752, 0.005), (0.130, 0.040, 0.125))
            for c, r, lean, _ in lobes:
                d = join(d, ball(turned(p, c, rot((1, 0, 0), lean)), c, r), 0.030)
            skirt = common(np.abs(under - 0.028) - 0.010, box(p, (0, 0.790, 0.000), (0.30, 0.095, 0.128), 0.03), 0.012)
            return join(d, skirt, 0.018)
        P, N = field_mesh(f, (-0.22, 0.66, -0.18), (0.22, 0.91, 0.18), 0.0050, 1500, relax=3)
        inside = trunk(P.mean(1)) < 0.012
        P, N = P[~inside], N[~inside]
        self.add("saddle", "saddle", "Coat", P, N, plain=plain, ao=0.9)
        if horn:
            top = v3(0, 0.868, 0.128)
            self.add("saddle_horn", "saddle", "Coat", *sweep(np.array([top - v3(0, 0.03, 0), top + v3(0, 0.012, 0.004), top + v3(0, 0.020, 0.005)]), round_profile(8) * 0.0115, (0, 0, 1), crease=60), plain=plain)
            self.add("saddle_horn", "saddle", "Coat", *dome(top + v3(0, 0.018, 0.005), unit(v3(0, 1, 0.12)), 0.0220, 0.015, 14, 4), plain=plain)
            self.add("saddle_horn", "saddle", "Coat", *dome(top + v3(0, 0.0185, 0.005), unit(v3(0, -1, -0.12)), 0.0220, 0.008, 14, 2), plain=plain)
        # Gold piping along pommel and cantle, on the side of the rider.
        for c, r, lean, way in lobes:
            m = rot((1, 0, 0), lean)
            a = np.radians(np.linspace(-98, 98, 25))
            ring = np.array([v3(math.sin(q) * r[0] * 0.90, math.cos(q) * r[1] * 0.90, 0) for q in a])
            best = max((m, m.T), key=lambda q: -np.abs(ball(turned(np.array(c) + ring / 0.90 @ q.T, c, m), c, r)).sum())
            q, n = self.lay_on(f, np.array(c) + (ring + v3(0, 0, -way * 0.012)) @ best.T, 0.0)
            self.add("saddle_trim", "saddle", trim, *sweep(q, round_profile(5) * 0.0068, n, crease=70))
        for s in (1, -1):
            # Flap under the thigh.
            z = np.linspace(0.098, -0.120, 9)
            G = []
            for v in np.linspace(0, 1, 6):
                y = 0.755 + (0.615 + 0.030 * ((z + 0.01) / 0.11) ** 2 - 0.755) * v
                p, n = reach(self.bare, np.stack([0 * z, y, z], 1), np.broadcast_to(v3(s, 0, 0), (9, 3)))
                G.append(p + v3(s, 0, 0) * 0.026)
            G = np.array(G)
            G[:, :, 0] = s * np.maximum.accumulate(np.abs(G[:, :, 0]), 0)
            self.plate("flap", "saddle", G, "Coat", (0, 0.68, 0), 0.007, ("Coat", "blr", 0.009, 0.0040), crease=70, plain=deep)
            self.stirrup(s, plain)

    def stirrup(self, s, plain=2, mat="Steel"):
        side = "l" if s > 0 else "r"
        top, end = self.j("leather_l") * [s, 1, 1], self.j("stirrup_l") * [s, 1, 1]
        out = v3(s, 0, 0)
        path = np.linspace(top + v3(0.010 * s, 0.035, 0), end + v3(0, 0.012, 0), 7)
        self.strap("leather", path, out, 0.021, 0.006, plain=plain, rule=self.chained([f"leather_{side}", f"stirrup_{side}"]))
        self.buckle("leather", path[2] + out * 0.005, out, (0, 1, 0), 0.0165, 0.0165, region=f"leather_{side}")
        # Iron: an arch across the foot with a flat tread. The foot points to +Z and stands on the tread.
        w, h = 0.043, 0.082
        arch = [v3(q * w * 0.98, -h * (1 - (1 - abs(q) ** 2.6) ** 0.62) if abs(q) < 1 else -h, 0) for q in np.linspace(-1, 1, 15)]
        self.add("stirrup", f"stirrup_{side}", mat, *sweep(np.array(arch) + end, round_profile(6) * [0.0085, 0.0052], np.array([unit(v3(q[0], 0.03 + 0.4 * (q[1] + h), 0)) for q in arch]), crease=60))
        self.add("stirrup", f"stirrup_{side}", mat, *sweep(np.array([v3(-w, -h, 0), v3(0, -h - 0.001, 0), v3(w, -h, 0)]) + end, bar(0.036, 0.007), (0, 1, 0)))

    def blanket(self, mat="Cloth", front=0.185, rear=-0.225, hem=0.450, trim=("Gold", 0.016, 0.0050), sun=None, off=0.013, slope=0.012, point=0.0, lily=None, rows=11):
        """Cloth under the saddle, down both sides. The part below the barrel's widest place swings on the bones flap_l/_r."""
        z = np.linspace(front, rear, rows)
        for s in (1, -1):
            G = []
            for v in np.linspace(0, 1, 11):
                if v < 0.36:  # over the back
                    a = np.radians(np.interp(v, [0, 0.36], [2, 66]))
                    p, n = reach(self.bare, np.stack([0 * z, 0 * z + 0.620, z], 1), np.broadcast_to(v3(s * math.sin(a), math.cos(a), 0), (len(z), 3)))
                    G.append(p + n * off)
                else:
                    y0 = G[3][:, 1]
                    low = hem + slope * np.abs((z - 0.02) / 0.2) ** 2 - point * (1 - np.abs(2 * (z - front) / (rear - front) - 1))
                    y = y0 + (low - y0) * (v - 0.3) / 0.7
                    p, n = reach(self.bare, np.stack([0 * z, np.maximum(y, 0.50), z], 1), np.broadcast_to(v3(s, 0, 0), (len(z), 3)))
                    p = p + v3(s, 0, 0) * off
                    p[:, 1] = y
                    G.append(p)
            G = np.array(G)
            G[:, :, 0] = s * np.maximum.accumulate(np.abs(G[:, :, 0]), 0)
            for _ in range(2):  # hangs straight along the horse
                G[4:, 1:-1, 0] = s * np.maximum(np.abs(G[4:, 1:-1, 0]), (np.abs(G[4:, :-2, 0]) + np.abs(G[4:, 2:, 0])) / 2)
            base, flap = self.names.index("body"), self.names.index("flap_l" if s > 0 else "flap_r")

            def rule(p, base=base, flap=flap):
                w = np.zeros((len(p), len(self.names)))
                k = smoothstep(0.70, 0.52, p[:, 1])
                w[:, base], w[:, flap] = 1 - k, k
                return w
            self.plate("blanket", "body", G, mat, (0, 0.62, 0), 0.007, trim and (trim[0], "blr", trim[1], trim[2]), crease=70, rule=rule)
            if lily:
                n = surface_normals(G, (0, 0.62, 0))
                self.lily("blanket_lily", at(G, *lily[:2]), at(n, *lily[:2]), (0, 1, 0), lily[2], rule=rule)
            if sun:
                n = surface_normals(G, (0, 0.62, 0))
                c, nn = at(G, *sun[:2]), at(n, *sun[:2])
                x, y = v3(0, 0, -s), v3(0, 1, 0)
                x = unit(x - nn * (x @ nn))
                y = np.cross(nn, x) * (1 if np.cross(nn, x)[1] > 0 else -1)
                self.sun("sun", lambda q: (c + x * q[:, :1] + y * q[:, 1:] + nn * 0.0005, np.broadcast_to(nn, (len(q), 3))), sun[2], rule=rule)

    def girth(self, places=(0.120, -0.010), w=0.032, plain=3, off=0.004, buckle=False):
        for z in places:
            a = np.radians(np.linspace(84, 276, 13))
            p, n = reach(trunk, np.stack([0 * a, 0 * a + 0.60, 0 * a + z], 1), np.stack([np.sin(a), np.cos(a), 0 * a], 1))
            self.strap("girth", p + n * off, n, w, 0.005, plain=plain, rule=self.stiff("body"))
            if buckle:
                for i in (3, 9):
                    self.buckle("girth_buckle", p[i] + n[i] * (off + 0.004), n[i], p[i + 1] - p[i - 1], 0.021, w * 0.62, 0.0050, rule=self.stiff("body"))

    def breast(self, plain=2, w=0.034, trim="Gold", buckles=True, y=(0.625, 0.690), mat="Coat", boss=None, down=False, sharp=1.4, until=0.0):
        """Strap from the saddle round the breast. boss: radius of a round medal in the middle; down: a strap from there between the forelegs."""
        f = self.whole
        a = np.linspace(-1, 1, 29)
        z = 0.085 + 0.41 * np.cos(a * 1.57) ** 0.62
        pts = np.stack([0.165 * np.sin(a * 1.571), y[0] + (y[1] - y[0]) * np.abs(a) ** sharp, z], 1)
        p, n = self.lay_on(f, pts, 0.0)
        p = p + n * (0.007 + 0.015 * smoothstep(0.215, 0.180, p[:, 2]) + 0.013 * smoothstep(0.30, 0.38, p[:, 2]))[:, None]
        for part in ([slice(None)] if not until else [np.where(a <= -until)[0], np.where(a >= until)[0]]):
            self.strap("breast", p[part], n[part], w, 0.007, mat, plain=plain if mat == "Coat" else None)
        if trim:
            for d in (1, -1):
                q = p + unit(np.cross(n, np.gradient(p, axis=0))) * d * w * 0.5
                self.add("breast_trim", "skin", trim, *sweep(q + n * 0.004, round_profile(4) * 0.0044, n, crease=95))
        if buckles:
            for i in (6, 22):
                self.buckle("breast_buckle", p[i] + n[i] * 0.007, n[i], p[i + 1] - p[i - 1], 0.021, 0.026, 0.0052, rule=self.fixed(p[i]))
        m = len(p) // 2
        if boss:
            self.disc("breast_boss", "skin", "Gold", p[m] + n[m] * 0.012, n[m], boss, 0.014, rule=self.fixed(p[m]))
        if down:
            q, nn = self.lay_on(f, spline(np.array([p[m] - v3(0, 0.02, 0), (0, 0.500, 0.440), (0, 0.440, 0.330), (0, 0.415, 0.200), (0, 0.415, 0.120)]), np.linspace(0, 1, 13)), 0.005)
            self.strap("breast", q, nn, 0.024, 0.005, plain=2)
        return p, n

    def patch(self, name, G, mat="Coat", plain=6, off=0.0012, center=(0, 0.95, 0.43), **k):
        """Marking of the coat: a thin skin of another colour on a net of points on the surface."""
        n = surface_normals(G, center)
        P, N = grid_tris(G + n * off), grid_tris(n)
        bad = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * N.mean(1)).sum(1) < 0
        P[bad], N[bad] = P[bad][:, ::-1], N[bad][:, ::-1]
        self.add(name, k.pop("region", "head"), mat, P, unit(N), plain=plain, **k)

    def blaze(self, plain=6):
        """White stripe from the forehead to between the nostrils."""
        v = np.linspace(0, 1, 27)
        half = np.interp(v, [0, 0.05, 0.16, 0.34, 0.60, 0.80, 0.93, 1.0], [0.0008, 0.0085, 0.0170, 0.0155, 0.0130, 0.0165, 0.0150, 0.0040])
        base = np.stack([0 * v, np.interp(v, [0, 0.4, 1], [1.022, 0.975, 0.882]), np.interp(v, [0, 0.4, 1], [0.410, 0.435, 0.505])], 1)
        d = unit(np.stack([0 * v, np.interp(v, [0, 0.4, 0.8, 1], [0.95, 0.70, 0.62, 0.05]), np.interp(v, [0, 0.4, 0.8, 1], [0.62, 0.72, 0.85, 1.0])], 1))
        u = np.linspace(-1, 1, 9)
        start = base[:, None] + v3(1, 0, 0) * (u[None] * half[:, None])[..., None]
        G, _ = reach(head, start, np.broadcast_to(d[:, None], start.shape))
        self.patch("blaze", G, plain=plain, ao=0.5, off=0.0026 * np.minimum(1, 4 * (1 - np.abs(u)))[None, :, None])

    def lily(self, name, c, n, up, size, mat="Gold", h=0.0050, **k):
        """Raised fleur-de-lis, `size` from foot to tip."""
        c, n = np.asarray(c, float), unit(n)
        y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
        x = np.cross(y, n)
        leaf = lambda pts, w: self.add(name, k.get("region", "skin"), mat, *sweep(c + (np.array([[a * size, b * size] for a, b in spline(np.array([(*q, 0) for q in pts]), np.linspace(0, 1, 6))[:, :2]]) @ np.stack([x, y])) + n * 0.001, half_round(1.0, h / (w * size), 4), n, scale=w * size * np.array([.12, .85, 1, .85, .50, .05]), crease=60), **{a: b for a, b in k.items() if a != "region"})
        leaf([(0, -0.16), (0, 0.18), (0, 0.55)], 0.20)
        leaf([(0, -0.10), (0, -0.30), (0, -0.50)], 0.13)
        for s in (1, -1):
            leaf([(0.03 * s, -0.16), (0.13 * s, 0.08), (0.28 * s, 0.22), (0.38 * s, 0.06), (0.30 * s, -0.04)], 0.13)
            leaf([(0.03 * s, -0.16), (0.12 * s, -0.24), (0.24 * s, -0.20)], 0.09)
        leaf([(-0.17, -0.135), (0, -0.135), (0.17, -0.135)], 0.075)

    def breastplate(self, mat="Steel", trim="Gold"):
        """Plate before the breast with a winged sun: swept up to the shoulders, pointed below."""
        u = np.linspace(-1, 1, 21)
        G = []
        a = np.radians(66) * u
        for v in np.linspace(0, 1, 8):
            top = 0.708 - 0.032 * (1 - np.abs(u)) ** 1.5 + 0.022 * np.abs(u) ** 2
            low = 0.598 - 0.052 * (1 - np.abs(u) / 0.55).clip(0) + 0.020 * smoothstep(0.55, 1.0, np.abs(u))
            y = top + (low - top) * v
            d = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
            p, n = reach(self.whole, np.stack([0 * u, y, 0 * u + 0.240], 1), d)
            G.append(p + n * 0.012)
        G = np.array(G)
        out = unit((G - v3(0, 0.62, 0.24)) * [1, 0, 1])
        far = np.maximum.accumulate(((G - v3(0, 0, 0.24)) * [1, 0, 1] * out).sum(-1), 0)
        G = v3(0, 0, 0.24) + out * far[..., None] + G * [0, 1, 0]
        rule = self.fixed((0, 0.630, 0.440))
        self.plate("breastplate", "skin", G, mat, (0, 0.62, 0.20), 0.006, (trim, "tblr", 0.0130, 0.0058), rivets=[(0.10, 0.80, 0.0075), (0.90, 0.80, 0.0075)], rule=rule, crease=60)
        N = surface_normals(G, (0, 0.62, 0.20))
        c, n = at(G, 0.5, 0.46), at(N, 0.5, 0.46)
        self.disc("breastplate_sun", "skin", trim, c + n * 0.003, n, 0.0270, 0.014, rule=rule)
        for s in (1, -1):  # wings: five feathers each, the upper one longest
            for i, (ln, rise, w) in enumerate(((0.125, 0.030, 0.0100), (0.112, 0.012, 0.0100), (0.094, -0.004, 0.0095), (0.074, -0.018, 0.0085), (0.052, -0.028, 0.0075))):
                q = np.linspace(0, 1, 8)
                X, Y = 0.5 + s * (0.030 + ln * q) / 0.30, 0.46 - (rise * np.sin(q * 1.75) + 0.008 - 0.007 * i) / 0.112
                path = np.array([at(G, a_, b_) for a_, b_ in zip(X, Y)])
                nn = np.array([at(N, a_, b_) for a_, b_ in zip(X, Y)])
                self.add("breastplate_wing", "skin", trim, *sweep(path + nn * (0.003 + 0.0010 * (5 - i)), half_round(1.0, 0.55, 5), nn, scale=w * np.array([.45, .8, 1, 1.05, 1.0, .85, .55, .06]), crease=60), rule=rule, ao=0.6)
        return G

    def bib(self, mat="Cloth", trim="Gold", sun=0.056, top=0.640, half=0.088, corner=0.500, point=0.392, name="bib", lift=0.018, lily=None):
        """Pointed cloth before the breast, hanging on the bone `bib`."""
        u = np.linspace(-1, 1, 11)
        G = []
        for v in np.linspace(0, 1, 9):
            low = corner + (point - corner) * (1 - np.abs(u)) ** 0.95
            y = top - 0.012 * (1 - np.abs(u)) + (low - top) * v
            p, n = reach(self.whole, np.stack([u * half, np.maximum(y, 0.590), 0 * u + 0.30], 1), np.broadcast_to(v3(0, 0, 1), (11, 3)))
            G.append(np.stack([u * half * (1 + 0.04 * v), y, p[:, 2]], 1))
        G = np.array(G)
        G[:, :, 2] = np.maximum.accumulate(G[:, :, 2], 0) + lift
        G[:, :, 2] = np.maximum(G[:, :, 2], G[:, 5:6, 2] - 0.045 * np.abs(u) ** 1.7)
        self.plate(name, "bib", G, mat, (0, 0.55, 0.2), 0.007, (trim, "tblr", 0.0135, 0.0050), back=True, crease=70)
        if lily:
            self.lily(name + "_lily", at(G, 0.5, lily[0]), at(surface_normals(G, (0, 0.55, 0.2)), 0.5, lily[0]), (0, 1, 0), lily[1], region="bib")
        if sun:
            n = surface_normals(G, (0, 0.55, 0.2))

            def place(q):
                c = np.stack([np.interp(q[:, 0], G[4, :, 0], G[4, :, k]) for k in range(3)], 1)
                c[:, 1] = 0.532 + q[:, 1]
                nn = np.stack([np.interp(q[:, 0], G[4, :, 0], n[4, :, k]) for k in range(3)], 1)
                return c + nn * 0.0035, unit(nn)
            self.sun("sun", place, sun, region="bib")

    def croup(self, mat="Steel", trim="Gold", off=0.012, back=52, side=84):
        """Plate over the hindquarters, arched over the tail."""
        a = np.linspace(-1, 1, 19)
        c = v3(0, 0.620, -0.130)
        G = []
        for v in np.linspace(0, 1, 7):
            t = np.radians(back * (0.72 + 0.28 * np.minimum(1, np.abs(a) / 0.30) ** 2 + 0.10 * np.abs(a)) * v)
            r = np.radians(side) * a * (1 - 0.10 * (1 - v))
            d = np.stack([np.sin(r) * np.cos(t), np.cos(r) * np.cos(t), -np.sin(t)], 1)
            p, n = reach(self.bare, np.broadcast_to(c, d.shape), d)
            G.append(p + n * (off + 0.013 * (1 - smoothstep(0.35, 0.8, v))))
        G = np.array(G)
        self.plate("croup", "hips", G, mat, c, 0.005, (trim, "blr", 0.0125, 0.0058), rivets=[(0.17, 0.70, 0.0085), (0.83, 0.70, 0.0085)], crease=55)

    def reins(self, plain=2, w=0.0125):
        """From the bit to the rider's left hand; the duel bends the chains rein_l_* and rein_r_*."""
        for side in "lr":
            chain_ = [f"rein_{side}_{i}" for i in range(6)]
            P = np.array([self.j(b) for b in chain_])
            path = spline(P, np.linspace(0, 1, 21))
            rule = self.chained(chain_)
            n = unit(path - spline(np.array([v3(0, 0.80, 0.45), v3(0, 0.80, 0.33), v3(0, 0.85, 0.20)]), np.linspace(0, 1, 21)))
            self.strap("rein", path, n, w, 0.0050, plain=plain, rule=rule, shade="rein")


# ---------------------------------------------------------------- picture

def paint_head(path, colors, iris=("#0c1c52", "#1d57c8", "#6fc4ff"), muzzle="#a08c92", brow=None, lash="#2a2028", size=1024):
    """Four pictures of the head from the side: normal, effort, hurt, closed. y down, x forwards."""
    span = PIC_HI - PIC_LO
    fields = []
    for face in ("normal", "effort", "hurt", "closed"):
        over = 2
        W, H = size * over, int(size * over * span[1] / span[0])
        img = Image.new("RGB", (W, H), colors[0])
        k = float(W / span[0])

        def px(poly):
            q = (np.asarray(poly, float) - PIC_LO) * [k, k]
            return [(x, H - y) for x, y in q]

        def fill(color, poly, strength=1.0, blur=0.0, inside=None):
            from PIL import ImageChops, ImageDraw
            m = Image.new("L", (W, H), 0)
            ImageDraw.Draw(m).polygon(px(poly), fill=255)
            if blur:
                m = m.filter(ImageFilter.GaussianBlur(float(blur * k)))
            if inside is not None:
                q = Image.new("L", (W, H), 0)
                ImageDraw.Draw(q).polygon(px(inside), fill=255)
                m = ImageChops.multiply(m, q)
            if strength < 1:
                m = m.point(lambda v: int(v * strength))
            img.paste(Image.new("RGB", (W, H), color if isinstance(color, str) else tuple(color)), (0, 0), m)

        def line(color, points, widths, strength=1.0, blur=0.0, inside=None):
            from paint import stroke
            fill(color, stroke(points, widths), strength, blur, inside)

        coat = colors[0]
        dark = mix(coat, "#2a1c26", 0.55)
        # Muzzle: darker, softer skin with a pink breath round the nostril and along the lips.
        fill(muzzle, oval((0.606, 0.872), 0.052, 0.050), 0.80, 0.016)
        mouth = [(0.514, 0.8585), (0.530, 0.8650), (0.556, 0.8670), (0.592, 0.8655), (0.618, 0.8655)]
        line("#2a1618", mouth, [0.0012, 0.0050, 0.0056, 0.0060, 0.0060], 0.95, 0.0006)
        if face == "hurt":
            line("#2a1618", [(0.502, 0.8500), (0.515, 0.8590), (0.530, 0.8650)], [0.0008, 0.0038, 0.0040], 0.9, 0.0005)
        # Soft shadow of cheek and eye socket.
        line(dark, [(0.462, 0.905), (0.488, 0.930), (0.500, 0.958)], [0.0004, 0.0085, 0.0006], 0.28, 0.0045)
        e, w, h = EYE, 0.0205, 0.0148
        fill(dark, oval(e + [0.0, 0.002], w * 1.35, h * 1.40), 0.50, 0.0060)
        if face in ("normal", "effort"):
            low = 1.0 if face == "effort" else 0.88
            up = [(-1.0, 0.16), (-0.55, 0.86 * low + 0.10), (0.05, 0.92 * low), (0.62, 0.46 * low - 0.04), (1.0, -0.34)]
            dn = [(1.0, -0.28), (0.55, -0.72), (0.0, -0.82), (-0.60, -0.55), (-1.0, 0.10)]
            U_, V_ = curve([e + np.array(q) * [w, h] for q in up]), curve([e + np.array(q) * [w, h] for q in dn])
            eye = np.concatenate([U_, V_])
            fill("#f3eff0", eye)
            m = e + [0.0030, 0.0002]
            fill(iris[0], oval(m, 0.0140, 0.0138), 1, 0.0003, eye)
            fill(iris[1], oval(m - [0, 0.0010], 0.0118, 0.0112), 1, 0.0007, eye)
            fill(iris[2], oval(m - [0, 0.0056], 0.0084, 0.0048), 0.9, 0.0016, eye)
            fill("#07050a", oval(m, 0.0068, 0.0072), 1, 0.0004, eye)
            fill("#ffffff", oval(m + [0.0042, 0.0046], 0.0031, 0.0032), 1, 0.0001, eye)
            fill("#d8ecff", oval(m + [-0.0048, -0.0050], 0.0015, 0.0017), 0.9, 0.0001, eye)
            fill("#1a1420", np.concatenate([U_ + [0, 0.003], (U_ - [0, 0.0040])[::-1]]), 0.45, 0.0010, eye)
            line(lash, [e + np.array(q) * [w, h] + [0, 0.0006] for q in [(-1.10, -0.02), *up[1:4], (1.10, -0.42)]], [0.0014, 0.0052, 0.0058, 0.0046, 0.0008])
            line(lash, [e + np.array(q) * [w, h] for q in dn], [0.0030, 0.0020, 0.0018, 0.0020, 0.0030], 0.85)
            line(mix(dark, "#000000", 0.2), [e + np.array(q) * [w, h] for q in ((-0.95, 0.75 * low + 0.2), (-0.35, 1.30 * low + 0.16), (0.30, 1.30 * low + 0.12), (0.90, 0.60 * low + 0.05))], [0.0004, 0.0024, 0.0024, 0.0004], 0.75, 0.0004)
        else:
            sag = -0.30 if face == "closed" else 0.25
            lid = [e + np.array(q) * [w, h] for q in ((-1.05, 0.0), (-0.45, sag - 0.05), (0.25, sag - 0.08), (1.05, -0.32))]
            fill(mix(coat, "#ffffff", 0.10), oval(e, w * 0.95, h * 0.80), 0.6, 0.0020)
            line(lash, lid, [0.0014, 0.0052, 0.0056, 0.0012])
            line(dark, [q + [0, 0.0105] for q in lid], [0.0004, 0.0024, 0.0024, 0.0004], 0.75, 0.0004)
            if face == "hurt":
                for dy in (0.0060, -0.0060):
                    line(dark, [q + [0, dy] for q in lid], [0.0004, 0.0022, 0.0022, 0.0004], 0.8, 0.0004)
        # Brow: raised inside with wide eyes in the effort, worried when hurt.
        tilt = {"normal": -0.42, "effort": 0.22, "hurt": 0.75, "closed": 0.05}[face]
        bc = brow or mix(coat, "#241820", 0.62)
        b = [e + np.array([x * w, h * (1.52 + 0.22 * (1 - x * x)) + tilt * x * h * 0.55]) for x in (-1.05, -0.4, 0.3, 1.0)]
        line(bc, b, [0.0006, 0.0058, 0.0066, 0.0012], 0.85 if face != "closed" else 0.55, 0.0008)
        img = img.resize((size, H // over), Image.LANCZOS)
        fields.append(np.array(img))
    out = np.concatenate(fields, 1)
    paint_swatches(out, colors, 4)
    Image.fromarray(out).save(path, optimize=True)
    print(path, out.shape)
