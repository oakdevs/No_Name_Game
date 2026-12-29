"""Orcs: the broad body, the heavy-jawed head with its own painted face, tusks, fur shawls, spikes, studs, painted marks.

    F = Orc("armory_reaver", orc_table(...), PALETTE)
    H = F.orc_head({"jaw": 0.104}, up=0.045, ahead=0.035)
    H.paint_orc("armory_reaver_face.png", skin=..., eyes=..., brows=..., mouth=...)

The orc head has its own space, that of the raider: chin 0.785, mouth 0.873, eyes 0.939, brows 0.957, skull top 1.035.
`up` and `ahead` move it against the "neck" joint: an orc's head sits in front of the shoulders, not on them.
"""
import face as face_paint
from face import FACES, Label, deep, express, mix, oval, paint_brow, paint_eye, paint_mouth, side_by_side
from paint import both, curve
from parts import *  # noqa: F401,F403
from parts_head import ANCHOR, Head

UP = v3(0, 1, 0)

ORC = {
    "jaw": 0.104,       # half width of the lower jaw
    "jaw_y": 0.838,     # its middle
    "jaw_h": 0.054,     # half its height
    "jaw_out": 0.137,   # how far it stands out in front
    "face": 0.084,      # half width at the cheeks
    "temple": 0.096,    # half width of the skull
    "crown": 1.036,     # top of the skull
    "lip": 1.0,         # thickness of the lower lip
    "lip_w": 0.076,     # half width of the mouth
    "lip_drop": 0.030,  # how much lower its corners are
    "nose": 1.0,
    "brow": 1.0,
    "chin": 1.0,
    "round_ear": 0.0,   # size of round ears, 0 for pointed ones (Head.pointed_ears)
    "neck": (0.078, 0.070),
}


def orc_table(shoulder=(0.200, 0.750, -0.012), elbow=(0.262, 0.600, -0.030), hand=(0.300, 0.432, 0.012), neck=(0, 0.805, 0.0), waist=0.530,
              hip=(0.100, 0.470, 0.0), knee=(0.124, 0.285, 0.008), ankle=(0.140, 0.115, 0.0), tip=(0.38, 0.13), base=(0.10, 0.125), held=0.0, **more):
    """Skeleton table of an orc with a two-handed weapon in hanging hands (see ../skeleton.py)."""
    return {"hip": hip, "knee": knee, "ankle": ankle, "shoulder": shoulder, "elbow": elbow, "hand": hand, "neck": neck, "waist": waist,
            "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": tip, "base": base, "held": held}, **more}


def orc_field(shape):
    a = {**ORC, **shape}
    J, W, T, y = a["jaw"], a["face"], a["temple"], a["jaw_y"]
    k, w, drop, out, n = a["lip"], a["lip_w"], a["lip_drop"], a["jaw_out"], a["nose"]
    top = a["crown"]

    def ear(p):
        s = a["round_ear"]
        m = rot((0, 0, 1), -14) @ rot((0, 1, 0), 30)
        c = v3(T + 0.012, 0.925, -0.028)
        e = (turned(p, c, m) - c) / s
        inner = ball(e, (0.0095, 0.004, 0.0045), (0.0085, 0.0215, 0.0135))
        d = carve(ball(e, (0, 0, 0), (0.0100, 0.0325, 0.0225)), inner, 0.004)
        d = join(d, ball(e, (0.0030, -0.007, 0.0105), (0.0048, 0.0075, 0.0055)), 0.004)
        return d * s, np.clip(-inner / 0.0030 + 0.5, 0, 1)

    def f(q):
        p = mirror(q)
        mid = (top + 0.862) / 2
        d = ball(p, (0, mid, -0.004), (T, top - mid, 0.104))
        d = join(d, ball(p, (0, 0.914, 0.012), (W, 0.060, 0.084)), 0.030)
        # The jaw: wider than the brow, and it stands out in front.
        d = join(d, ball(p, (0, y, out - 0.092), (J, a["jaw_h"], 0.092)), 0.026)
        d = join(d, ball(p, (J * 0.58, y, out - 0.092), (J * 0.445, a["jaw_h"] * 0.86, 0.066)), 0.022)
        d = join(d, ball(p, (0, y - 0.010, out - 0.044), (J * 0.62, a["jaw_h"] * 0.68 * a["chin"], 0.050)), 0.026)
        # Upper lip, flat and high.
        d = join(d, ball(p, (0, 0.893, 0.070), (0.056, 0.030, 0.044)), 0.018)
        # Sockets below a strong brow.
        d = carve(d, ball(p, (0.043, 0.939, 0.132), (0.031, 0.0145, 0.036)), 0.014)
        b = 0.0095 * a["brow"]
        d = join(d, chain(p, [v3(0.010, 0.9520, 0.097), v3(0.042, 0.9590, 0.092), v3(0.074, 0.9600, 0.066)], [b, b * 1.08, b * 0.7], 0.004), 0.012)
        # Broad nose.
        d = join(d, chain(p, [v3(0, 0.944, 0.094), v3(0, 0.9205, 0.106 + 0.006 * n)], [0.0110 * n, 0.0165 * n], 0.004), 0.012)
        d = join(d, ball(p, (0.0185 * n, 0.9130, 0.1000 + 0.004 * n), (0.0125 * n, 0.0105 * n, 0.0135 * n)), 0.007)
        d = carve(d, ball(p, (0.0125 * n, 0.9035, 0.1130 + 0.004 * n), (0.0060 * n, 0.0045, 0.0075)), 0.004)
        # Cheekbones.
        d = join(d, ball(p, (W * 0.77, 0.918, 0.056), (0.025, 0.018, 0.032)), 0.018)
        # Lower lip pushed up over the upper one, its corners far down.
        z = out - 0.013
        lip = [v3(0, 0.8690, z), v3(w * 0.40, 0.8690 - drop * 0.10, z - 0.004), v3(w * 0.78, 0.8690 - drop * 0.52, z - 0.024), v3(w, 0.8690 - drop, z - 0.050)]
        d = join(d, chain(p, lip, [0.0118 * k, 0.0118 * k, 0.0108 * k, 0.0060 * k], 0.004), 0.009)
        gap = [v3(0, 0.8835, z + 0.010), v3(w * 0.42, 0.8835 - drop * 0.10, z + 0.005), v3(w * 0.82, 0.8830 - drop * 0.52, z - 0.018), v3(w * 1.06, 0.8800 - drop * 1.0, z - 0.046)]
        d = carve(d, chain(p, gap, [0.0040, 0.0040, 0.0042, 0.0026], 0.003), 0.004)
        if a["round_ear"]:
            d = join(d, ear(p)[0], 0.006)
        r0, r1 = a["neck"]
        return join(d, chain(p, [v3(0, 0.690, -0.030), v3(0, 0.830, 0.004)], [r0, r1]), 0.020)
    f.ear = ear
    return f


def crease(f, P, N, h=0.006, strength=0.55):
    """Darkens the furrows of a field's mesh: where the surface is hollow, a step outwards does not lead away from it."""
    return 1 - strength * np.clip(1.15 - f(P + N * h) / h, 0, 1)[..., None] * v3(0.85, 0.95, 1.0)


class OnFace:
    """Lets the painters of face.py draw in front projection: x and y as seen from the front, whatever the depth of the face there."""

    def __init__(self, label, field, white=None):
        self.white = white
        self.c, self.skin = label, label.skin
        self.x, self.y = np.linspace(-0.112, 0.112, 97), np.linspace(0.74, 1.03, 117)
        X, Y = np.meshgrid(self.x, self.y)
        p, _ = reach(field, np.stack([X * 0.9, Y, 0 * X], -1), np.stack([X * 0.1 / 0.12, 0 * X, 0 * X + 1], -1), 0.25)
        self.U = face_paint.AROUND * np.arctan2(p[..., 0], p[..., 2] + 0.012)
        for i in range(len(self.y)):  # the ray lands a little off its x: read the way round back at the asked place
            o = np.argsort(p[i, :, 0])
            self.U[i] = np.interp(self.x, p[i, o, 0], self.U[i, o])

    def on(self, p):
        p = np.asarray(p, float)
        i = np.clip((p[:, 1] - self.y[0]) / (self.y[1] - self.y[0]), 0, len(self.y) - 1.001)
        j = np.clip((p[:, 0] - self.x[0]) / (self.x[1] - self.x[0]), 0, len(self.x) - 1.001)
        a, b = i.astype(int), j.astype(int)
        f, g = i - a, j - b
        U = self.U
        return np.stack([(U[a, b] * (1 - g) + U[a, b + 1] * g) * (1 - f) + (U[a + 1, b] * (1 - g) + U[a + 1, b + 1] * g) * f, p[:, 1]], 1)

    @staticmethod
    def fine(p, step=0.004):
        p = np.asarray(p, float)
        if len(p) > 30:
            return p
        out = []
        for a, b in zip(p, np.roll(p, -1, 0)):
            n = max(1, int(np.linalg.norm(b - a) / step))
            out.append(a + (b - a) * np.linspace(0, 1, n, endpoint=False)[:, None])
        return np.concatenate(out)

    def paint(self, color, poly, strength=1.0, blur=0.0, inside=None):
        color = self.white if self.white and color == "#f6f4f2" else color
        self.c.paint(color, self.on(self.fine(poly)), strength, blur, None if inside is None else self.on(self.fine(inside)))

    def line(self, color, points, widths, strength=1.0, blur=0.0, inside=None):
        self.paint(color, face_paint.stroke(points, widths), strength, blur, inside)


def round_mouth(o, spec, skin):
    """Bared or open mouth with single teeth instead of a band. spec as in face.paint_mouth, and teeth: (above, below), how many;
    fangs: their numbers from the fighter's right that are pointed, above and below; gum: colour behind the teeth."""
    w, h, y, k = spec["width"] / 2, spec["height"], spec["y"], spec.get("corner", 0.0)
    line, shade, shut = spec.get("line", "#2a1208"), deep(skin, 0.50), spec["kind"] == "clench"
    if shut:
        top = [(-w, y - h * 0.16 + k), (-w * 0.82, y + h * 0.34 + k * 0.5), (-w * 0.40, y + h * 0.49), (0, y + h * 0.44), (w * 0.40, y + h * 0.49), (w * 0.82, y + h * 0.34 + k * 0.5), (w, y - h * 0.16 + k)]
        low = [top[-1], (w * 0.90, y - h * 0.47), (w * 0.45, y - h * 0.50), (0, y - h * 0.46), (-w * 0.45, y - h * 0.50), (-w * 0.90, y - h * 0.47), top[0]]
    else:
        top = [(-w * 0.80, y + h * 0.16 + k), (-w * 0.50, y + h * 0.44), (0, y + h * 0.50), (w * 0.50, y + h * 0.44), (w * 0.80, y + h * 0.16 + k)]
        low = [top[-1], (w, y - h * 0.26), (w * 0.86, y - h * 0.46), (w * 0.45, y - h * 0.50), (0, y - h * 0.47), (-w * 0.45, y - h * 0.50), (-w * 0.86, y - h * 0.46), (-w, y - h * 0.26), top[0]]
    a, b = curve(top, 90), curve(low, 120)
    hole = np.concatenate([a, b])
    o.paint(shade, (hole - [0, y]) * [1.12, 1.24] + [0, y], 0.55, 0.0018)
    o.paint(spec.get("gum", "#7c2f28") if shut else "#3a0b0c", hole)
    if not shut:
        o.paint("#b9443f", oval((0, y - h * 0.40), w * 0.74, h * 0.34), 1, 0.0005, hole)
        o.paint("#df746a", oval((0, y - h * 0.26), w * 0.52, h * 0.15), 0.8, 0.0018, hole)
        o.line("#8a2c30", [(0, y - h * 0.12), (0, y - h * 0.46)], [0.0004, 0.0013], 0.6, 0.0005, hole)
    b = b[np.argsort(b[:, 0])]
    fangs = spec.get("fangs", ((), ()))
    seam = lambda x: y - h * (0.02 + 0.10 * (x / w) ** 2) + k * (x / w) ** 2
    for row, count in enumerate(spec["teeth"]):
        reach_ = w * (0.96 if shut else 0.76 if row == 0 else 0.88)
        e = np.linspace(-1, 1, count + 1)
        e = np.sign(e) * np.abs(e) ** 0.90 * reach_  # those in front are the widest
        for i in range(count):
            x0, x1 = e[i], e[i + 1]
            x, half = (x0 + x1) / 2, (x1 - x0) / 2 * 0.94
            edge = np.interp(x, a[:, 0], a[:, 1]) if row == 0 else np.interp(x, b[:, 0], b[:, 1])
            end = (seam(x) + (0.0003 if row == 0 else -0.0003)) if shut else edge + (-1 if row == 0 else 1) * h * (0.24 if row == 0 else 0.17)
            root = edge + (0.0010 if row == 0 else -0.0010) if shut else edge + (0.003 if row == 0 else -0.003)
            point = i in fangs[row]
            if point and not shut:
                end += (end - edge) * 0.5
            t = np.linspace(-np.pi / 2, np.pi / 2, 13)
            n = 0.95 if point else 0.42
            tip = np.stack([np.sign(np.sin(t)) * np.abs(np.sin(t)) ** n * half, np.cos(t) ** (1.0 if point else n)], 1)
            deep_ = abs(end - root)
            r = min(half * 1.1, deep_ * 0.45) if not point else deep_ * 0.9
            d = np.sign(end - root)
            outline = [(x + u, end - d * r * (1 - v)) for u, v in tip]
            back = [(x + u, root + d * r * 0.8 * (1 - v)) for u, v in tip[::-1]] if shut else [(x + half, root), (x - half, root)]
            shape = np.array(outline + back)
            o.paint("#a98f78", (shape - [x, 0]) * [1.10, 1] + [x, 0], 0.75, 0.0003, hole)
            o.paint("#f4e6cb", shape, 1, 0.0001, hole)
            o.paint("#fffaf0", oval((x - half * 0.15, (root * 0.45 + end * 0.55)), half * 0.50, deep_ * 0.24), 0.75, 0.0008, shape)
    o.line(line, top, [0.0008] + [0.0020] * (len(top) - 2) + [0.0008])
    o.line(line, low, [0.0008] + [0.0016] * (len(low) - 2) + [0.0008], 0.9)


def orc_face(path, field, skin, eyes, brows=None, mouth=None, under=(), extras=(), raw=(), faces=None, lines=1.0, lip=0.030, wide=0.076, white="#f3e6cc", width=1024):
    """The picture with the four faces. under/extras: painters below and above eyes and mouth, in front projection; raw: painters that
    use the label itself (way round the head, height), for the sides of the skull. lines: strength of folds and wrinkles."""
    out, front = [], None
    dark, pale = deep(skin, 0.52), mix(skin, "#fff6c8", 0.22)
    deeper = deep(skin, 0.78)
    for name in FACES:
        look = express(name, eyes, brows, mouth)
        own = (faces or {}).get(name, {})
        for k, v in own.items():
            if k != "extras":
                look[k] = {**(look[k] or {}), **v} if isinstance(v, dict) else v
        c = Label(skin, width)
        for f in raw:
            f(c)
        if front is None:
            front = OnFace(c, field, white)
        front.c = c
        o = front
        # Under the brows, below the chin, beside the nose.
        o.paint(dark, [(-0.105, 0.770), (0.105, 0.770), (0.104, 0.800), (0.062, 0.800), (0.0, 0.7965), (-0.062, 0.800), (-0.104, 0.800)], 0.55, 0.007)
        tense = name in ("effort", "hurt")
        for s in (1, -1):
            o.paint(dark, both(oval((0.043, 0.945), 0.031, 0.016), s), 0.62, 0.005)
            o.paint(pale, both(oval((0.066, 0.914), 0.016, 0.009), s), 0.50, 0.006)
            o.line(dark, both([(0.026, 0.927), (0.043, 0.912), (0.053, 0.893), (0.056, 0.876)], s), [0.0006, 0.0044, 0.0040, 0.0006], 0.72 * lines, 0.0014)
            o.line(deeper, both([(0.028, 0.924), (0.042, 0.9105), (0.051, 0.893)], s), [0.0003, 0.0016, 0.0003], 0.70 * lines, 0.0004)
            o.line(deeper, both([(0.026, 0.9285), (0.042, 0.9235), (0.060, 0.9285)], s), [0.0002, 0.0015, 0.0002], 0.55 * lines, 0.0004)
            if tense:
                o.line(deeper, both([(0.060, 0.914), (0.071, 0.899), (0.074, 0.880)], s), [0.0002, 0.0020, 0.0002], 0.65, 0.0005)
            # Nostrils and the dark corner of the mouth.
            o.paint(deep(skin, 0.95), both(oval((0.0135, 0.9055), 0.0060, 0.0036), s), 0.95, 0.0007)
            o.line(dark, both([(wide * 0.98, 0.8690 - lip * 0.95), (wide * 1.13, 0.8800 - lip * 0.6), (wide * 1.12, 0.900 - lip * 0.4)], s), [0.0030, 0.0026, 0.0006], 0.28, 0.0022)
            # Shadow under the rolled lip, dimple in the chin.
            o.line(dark, both([(0.0, 0.8485), (0.034, 0.8460), (0.062, 0.8330)], s), [0.0070, 0.0065, 0.0008], 0.42, 0.0028)
        o.paint(dark, oval((0, 0.8990), 0.026, 0.0040), 0.45, 0.002)
        o.line(dark, [(0.0, 0.832), (0.0005, 0.822), (0.0, 0.811)], [0.0006, 0.0026, 0.0006], 0.6, 0.0008)
        o.line(pale, [(-0.045, 0.8640), (0.0, 0.8705), (0.045, 0.8640)], [0.002, 0.0065, 0.002], 0.55, 0.0026)
        for f in under:
            f(o)
        # The line between the lips.
        y0 = 0.8800
        way = [(-wide * 0.93, y0 - lip * 0.82), (-wide * 0.76, y0 - lip * 0.46), (-wide * 0.42, y0 - lip * 0.08), (0, y0), (wide * 0.42, y0 - lip * 0.08), (wide * 0.76, y0 - lip * 0.46), (wide * 0.93, y0 - lip * 0.82)]
        o.line(dark, way, [0.004, 0.011, 0.011, 0.011, 0.011, 0.011, 0.004], 0.65, 0.0028)
        o.line(deep(skin, 1.0), way, [0.0008, 0.0044, 0.0042, 0.0040, 0.0042, 0.0044, 0.0008], 1, 0.0002)
        for s in (1, -1):
            paint_eye(o, s, look["eyes"], skin)
            if look["brows"]:
                paint_brow(o, s, look["brows"], skin)
                if look["brows"].get("frown"):
                    a = np.array(look["brows"]["points"][0])
                    o.line(deeper, both([(0.0040, a[1] + 0.014), (0.0068, a[1] + 0.005), (0.0062, a[1] - 0.004)], s), [0.0002, 0.0020, 0.0004], look["brows"]["frown"], 0.0004)
        if look["mouth"].get("teeth") is not None and look["mouth"].get("kind") in ("clench", "cry"):
            round_mouth(o, look["mouth"], skin)
        elif tense or look["mouth"].get("kind", "line") != "line":
            paint_mouth(o, look["mouth"], skin)
        for f in (*extras, *own.get("extras", ())):
            f(o)
        out.append(c.picture())
    side_by_side(out, path)


class OrcHead(Head):
    """Head in the raider's space (see the top of this file)."""

    def __init__(self, F, shape=None, up=0.045, ahead=0.035, scale=1.0):
        self.a = {**ORC, **(shape or {})}
        super().__init__(F, {"ear": 0, "width": 1.0}, scale, orc_field(self.a))
        middle = v3(0, 0.900, 0)  # scale grows the head round this point
        self.origin = middle + scale * (ANCHOR - middle) + v3(0, up, ahead)
        self.skull = (v3(0, 0.950, -0.004), v3(self.a["temple"], self.a["crown"] - 0.950, 0.104))

    def point(self, az, el, h=0.0, about=None):
        return super().point(az, el, h, about or self.skull)

    def build(self, tris=3000, hide=None, tint=None):
        f = self.field
        P, N = field_mesh(f, (-0.155, 0.700, -0.135), (0.155, 1.065, 0.185), 0.0030, tris, relax=3)
        c = P.mean(1)
        low = (c[:, 1] < 0.800) & (c[:, 2] < 0.035)
        gone = hide(c) if hide else np.zeros(len(c), bool)
        uv, col = self.label(P), np.ones(P.shape)
        if self.a["round_ear"]:
            hollow = f.ear(mirror(P))[1] * (np.abs(P[..., 0]) > self.a["temple"] * 0.98)
            col = 1 - hollow[..., None] * v3(0.42, 0.40, 0.45)
            uv[(np.abs(c[:, 0]) > self.a["temple"] + 0.002) & (c[:, 1] > 0.885) & (c[:, 2] < 0.012)] = 0.004
        if tint:
            col = col * tint(P)
        col = col * crease(f, P, N, 0.0065, 0.50)
        for name, sel, ao in (("neck", low & ~gone, 0.9), ("head", ~low & ~gone, 0.55)):
            self.add(name, self.skin, P[sel], N[sel], uv[sel], col[sel], ao=ao)

    def paint_orc(self, picture, **k):
        orc_face(self.F.picture(picture), self.field, lip=self.a["lip_drop"], wide=self.a["lip_w"], **k)

    def shaved(self, inside, mat="Hair", strip=7, strips=8, off=0.0012, tris=700, tint=1.0):
        """Shaved hair: a skin over the skull where inside(points) > 0 (metres to the edge), with the last column of the hair picture."""
        f = lambda p: np.maximum(self.field(p) - off, -inside(p))
        P, N = field_mesh(f, (-0.12, 0.84, -0.13), (0.12, 1.05, 0.12), 0.0034, tris * 2)
        keep = (self.field(P.mean(1)) > off * 0.2) & (inside(P.mean(1)) > -0.002)
        P, N = P[keep], N[keep]
        a = np.arctan2(P[..., 0], -P[..., 2]) / np.pi
        t = (a[..., :1] * 6) % 1 * 0.8 + (a - a[..., :1]) * 6
        uv = np.stack([(strip + 0.1 + np.clip(t, 0, 0.98) * 0.8) / strips, np.clip((1.03 - P[..., 1]) / 0.15, 0.02, 0.98)], -1)
        self.add("shaved", mat, P, N, uv, np.full(P.shape, tint), ao=0.8)

    def tusk(self, points, r, broken=None, sides=8, steps=8, name="tusk", mat="Ivory"):
        """Tooth along a curve, thickest a little above its root. broken: share of the length where it is snapped off."""
        t = np.linspace(0, broken or 1, steps)
        c = spline(np.array(points, float), t)
        w = r * np.interp(t, [0, 0.30, 0.75, 1], [0.86, 1.0, 0.56, 0.04])
        P, N = sweep(c, round_profile(sides), scale=np.stack([w, w], 1), crease=80 if not broken else 40)
        low = np.linalg.norm(P - c[0], axis=-1) / max(np.linalg.norm(c[-1] - c[0]), 1e-6)
        shade = 0.72 + 0.28 * smoothstep(0.0, 0.55, low)
        self.add(name, mat, P, N, col=np.stack([shade, shade ** 1.25, shade ** 1.6], -1), ao=0.4)

    def tusks(self, points, r, sides=(1, -1), **k):
        for s in sides:
            self.tusk([(x * s, y, z) for x, y, z in points], r, **k)

    def ring(self, y, a, off=0.0, z=-0.004):
        return super().ring(y, a, off, z)

    def hoop(self, c, r, w, axis=(1, 0, 0), mat="Steel", name="earring", arc=(0, 360), count=16, swell=0.4):
        """Ring through ear or nose, thickest at the bottom. arc: degrees from the top."""
        full = arc[1] - arc[0] >= 360
        a = np.radians(np.linspace(arc[0], arc[1], count, endpoint=not full))
        n = unit(axis)
        x = unit(np.cross(UP, n))
        path = np.asarray(c, float) + (x * np.sin(a)[:, None] + UP * np.cos(a)[:, None]) * r
        fat = w * (1 + swell * (1 - np.cos(a)) / 2)
        self.add(name, mat, *sweep(path, round_profile(7), n, closed=full, scale=fat, crease=80), ao=0.5)


def turned_box(q, c, deg, half):
    """Rounded eye hole, turned in the plane of the face."""
    return box(q, c, half, min(half) * 0.6, rot((0, 0, 1), deg))


# ---------------------------------------------------------------- flat shapes on curved ground

def triangles(outline):
    """Cuts a flat polygon (k, 2) into triangles, whatever its shape."""
    K = np.asarray(outline, float)
    cross = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    if sum(K[i - 1][0] * K[i][1] - K[i][0] * K[i - 1][1] for i in range(len(K))) < 0:
        K = K[::-1]
    ix, out = list(range(len(K))), []
    while len(ix) > 3:
        best = None
        for n, i in enumerate(ix):
            a, b, c = K[ix[n - 1]], K[i], K[ix[(n + 1) % len(ix)]]
            if cross(a, b, c) <= 1e-14:
                continue
            if any(cross(a, b, K[j]) >= -1e-14 and cross(b, c, K[j]) >= -1e-14 and cross(c, a, K[j]) >= -1e-14 for j in ix if j not in (ix[n - 1], i, ix[(n + 1) % len(ix)])):
                continue
            sides = [np.linalg.norm(b - a), np.linalg.norm(c - b), np.linalg.norm(a - c)]
            q = cross(a, b, c) / max(sides) ** 2
            if best is None or q > best[0]:
                best = (q, n)
        if best is None:
            break
        n = best[1]
        out.append((K[ix[n - 1]], K[ix[n]], K[ix[(n + 1) % len(ix)]]))
        ix.pop(n)
    out.append(tuple(K[i] for i in ix[:3]))
    return np.array(out)


def split(T, size, on):
    """Halves every edge until none is longer than `size` metres on the ground on()."""
    T = np.asarray(T, float)
    while True:
        p = on(T.reshape(-1, 2), 0.0)[0].reshape(-1, 3, 3)
        if np.linalg.norm(p - np.roll(p, 1, 1), axis=-1).max() <= size or len(T) > 3000:
            break
        a, b, c = T[:, 0], T[:, 1], T[:, 2]
        d, e, f = (a + b) / 2, (b + c) / 2, (c + a) / 2
        T = np.concatenate([np.stack(q, 1) for q in ((a, d, f), (d, b, e), (f, e, c), (d, e, f))])
    return T


class Orc(Fighter):
    def add(self, name, region, mat, P, N, uv=None, col=None, **k):
        """col may be one number: a darker or lighter shade of the material. share too: how far a hanging chain moves the piece."""
        if "share" in k and np.ndim(k["share"]) == 0:
            k["share"] = np.full(np.shape(P)[:2], float(k["share"]))
        super().add(name, region, mat, P, N, uv, np.full(np.shape(P), col) if np.ndim(col) == 0 and col is not None else col, **k)

    def orc_head(self, shape=None, **k):
        return OrcHead(self, shape, **k)

    # ------------------------------------------------------------ skin

    def bare_trunk(self, y0, y1, mat="Skin", bulge=None, rows=12, count=30, region="torso", uv=0.004):
        """The naked (or shirted) body as one smooth surface. bulge(y, a): metres on top of the trunk's rings, for chest and belly."""
        a = np.linspace(0, 2 * np.pi, count, endpoint=False)
        Y, A = np.meshgrid(np.linspace(y1, y0, rows), a, indexing="ij")
        G = self.T.on(Y, A, bulge(Y, A) if bulge else 0.0)[0]
        mid = v3(0, 0, self.T.z)
        P = facing(grid_tris(G, wrap_u=True), grid_tris((G - mid) * [1, 0, 1], wrap_u=True))
        self.add("trunk", region, mat, P, corner_normals(P, 80), np.full(P.shape[:2] + (2,), uv) if mat == "Skin" else None)
        self.bulge = bulge
        self.ground = (np.linspace(y1, y0, rows), np.concatenate([G, G[:, :1]], 1))

    def on_mesh(self, y, a, off=0.0):
        """Points on the triangles of bare_trunk() themselves, so that paint lies flat on them."""
        rows, G = self.ground
        i = np.clip((rows[0] - y) / (rows[0] - rows[-1]) * (len(rows) - 1), 0, len(rows) - 1.001)
        j = (np.asarray(a) % (2 * np.pi)) / (2 * np.pi) * (G.shape[1] - 1)
        m, n = i.astype(int), np.minimum(j.astype(int), G.shape[1] - 2)
        f, g = (i - m)[:, None], (j - n)[:, None]
        p = (G[m, n] * (1 - g) + G[m, n + 1] * g) * (1 - f) + (G[m + 1, n] * (1 - g) + G[m + 1, n + 1] * g) * f
        nn = self.skin_at(y, a)[1]
        return p + nn * off, nn

    def skin_at(self, y, a, off=0.0):
        """Like Trunk.on, on top of the bulge of bare_trunk()."""
        y, a = np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float))
        return self.T.on(y, a, off + (self.bulge(y, a) if getattr(self, "bulge", None) else 0.0))

    def big_fist(self, s, scale=1.0, grip=0.022, mat="Skin", tris=1150, uv=0.004):
        """Heavy fist of four fat fingers. The other hand closes round the same shaft."""
        el, wr, fa = self.forearm_frame(s)[:3]
        y, z = self.bones["weapon"][1][:, 1], self.bones["weapon"][1][:, 2]
        H = np.stack([np.cross(y, z) * -s, y, z], 1)
        b = unit((-fa @ H) * [1, 0.35, 1]) * 0.046
        own = self.table["weapon"].get("hand", "r") == TAG[s]
        P, N = field_mesh(lambda p: big_fist((p - wr) @ H / scale, b, grip / scale, not own) * scale, wr - 0.112 * scale, wr + 0.112 * scale, 0.0030 * scale, tris)
        f = lambda p: big_fist((p - wr) @ H / scale, b, grip / scale, not own) * scale
        self.add("fist", "hand", mat, P, N, np.full(P.shape[:2] + (2,), uv) if mat == "Skin" else None, crease(f, P, N, 0.0065, 0.75), side=TAG[s], ao=0.9)

    def bare_arm(self, s, r=(0.076, 0.062, 0.064, 0.050), mat="Skin", tris=520, to=0.86, muscle=0.010, uv=0.004, wrinkles=0.0, top=None):
        """Thick arm with deltoid and biceps. r: shoulder, elbow, forearm, wrist. top: (share of the upper arm, material, uv or None) of what
        covers the shoulder itself: a short sleeve, or the fur that lies on it."""
        t = TAG[s]
        sh, el, wr = self.j("uarm_" + t), self.j("farm_" + t), self.j("hand_" + t)
        ua, L = unit(el - sh), np.linalg.norm(el - sh)

        def f(p):
            d = join(ball(p, sh - ua * 0.004, r[0] * 1.06), bone(p, sh + ua * 0.02, el, r[0] * 0.94, r[1]), 0.03)
            d = join(d, ball(p, sh + ua * L * 0.60 + v3(0, 0, muscle), (r[1] + muscle * 0.2,) * 3), 0.03)
            d = join(d, chain(p, [el, el + (wr - el) * 0.38, el + (wr - el) * to], [r[1] * 0.96, r[2], r[3]], 0.02), 0.022)
            if wrinkles:
                h = (p - sh) @ ua
                k = np.clip(1 - np.abs(h - L * 0.70) / (L * 0.42), 0, 1)
                d = d - wrinkles * k * np.sin((h + 0.30 * (p[..., 2] - sh[2])) * 2 * np.pi / 0.030)
            return d
        pad = max(r) + 0.025
        P, N = field_mesh(f, np.minimum(np.minimum(sh, el), wr) - pad, np.maximum(np.maximum(sh, el), wr) + pad, 0.0055, tris)
        if top:
            high = ((P.mean(1) - sh) @ ua < L * top[0]) & (np.linalg.norm(P.mean(1) - sh, axis=1) < L * 0.8)
            self.add("arm_top", "sleeve", top[1], P[high], N[high], None if top[2] is None else np.full(P[high].shape[:2] + (2,), top[2]), side=t)
            P, N = P[~high], N[~high]
        self.add("arm", "sleeve", mat, P, N, np.full(P.shape[:2] + (2,), uv) if mat == "Skin" else None, side=t)
        return f

    def limb_wrap(self, s, a, b, y0, y1, r, mat, region, folds=3, h=0.005, tilt=0.0, count=20, name="wrap", crease=75, phase=0.6):
        """Cloth or leather wound round a limb from joint a to joint b, between the shares y0 and y1 of its length. r: radii at both ends.
        tilt: metres by which it hangs askew; phase 0: lowest on the inner or outer side."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = unit(b - a)
        x = unit(np.cross(d, v3(0, 0, 1)))
        z = np.cross(x, d)
        q = np.linspace(0, 2 * np.pi, count, endpoint=False)
        way = x * np.cos(q)[:, None] + z * np.sin(q)[:, None]
        rows = [(0.0, -0.006), (0.0, h * 0.4)]
        for i in range(folds):
            rows += [((i + 0.22) / folds, h), ((i + 0.78) / folds, h)] + ([((i + 1.0) / folds, h * 0.25)] if i < folds - 1 else [])
        rows += [(1.0, h * 0.4), (1.0, -0.006)]
        G = []
        for t, o in rows:
            c = a + (b - a) * (y0 + (y1 - y0) * t)
            G.append(c + way * (r[0] + (r[1] - r[0]) * t + o) + d * (tilt * np.cos(q + phase))[:, None])
        P = outward(grid_tris(np.array(G), wrap_u=True), a + (b - a) * (y0 + y1) / 2)
        self.add(name, region, mat, P, corner_normals(P, crease), side=TAG[s])

    # ------------------------------------------------------------ studs, spikes, painted marks

    def pyramid(self, name, region, mat, c, n, w, h, depth, up=UP, **k):
        """Four-sided stud, pointed above and below."""
        self.gem(name, region, mat, np.asarray(c, float) - unit(n) * 0.002, n, up, w, h, depth + 0.002, **k)

    def spike(self, name, region, c, n, r, length, mat="Steel", foot=0.35, sides=10, base=None, **k):
        """Round spike with a slightly hollow side. base: (material, factor) of a ring at its foot."""
        n = unit(n)
        c = np.asarray(c, float) - n * r * foot
        x = unit(np.cross(n, v3(0, 0, 1) if abs(n[2]) < 0.9 else v3(1, 0, 0)))
        y = np.cross(n, x)
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        ring = x * np.cos(a)[:, None] + y * np.sin(a)[:, None]
        ln = length + r * foot
        G = np.array([c + n * ln * t + ring * r * q for t, q in ((0, 1.0), (0.30, 0.66), (0.65, 0.31), (1.0, 0.008))])
        P = outward(grid_tris(G, wrap_u=True), c)
        self.add(name, region, mat, P, corner_normals(P, 60), **k)
        if base:
            m, q = base
            G = np.array([c + n * h + ring * r * g for h, g in ((0, q * 1.10), (r * (foot + 0.10), q * 1.10), (r * (foot + 0.26), q), (r * (foot + 0.26), 0.7))])
            P = outward(grid_tris(G, wrap_u=True), c)
            self.add(name + "_foot", region, m, P, corner_normals(P, 40), **k)

    def mark(self, name, region, mat, outline, on, size=0.022, lift=0.0016, **k):
        """Painted sign: a flat outline laid on a surface. on(points (n, 2), off) -> (points, normals)."""
        T = split(triangles(outline), size, on)
        p, n = on(T.reshape(-1, 2), lift)
        P, N = np.array(p.reshape(-1, 3, 3)), np.array(n.reshape(-1, 3, 3))
        turn = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * N.mean(1)).sum(1) < 0
        P[turn], N[turn] = P[turn][:, ::-1], N[turn][:, ::-1]
        self.add(name, region, mat, P, N, **k)

    def tooth(self, name, region, points, r, mat="Ivory", sides=8, steps=8, **k):
        """Fang of a necklace: thickest above its middle, pointed at the last point."""
        t = np.linspace(0, 1, steps)
        w = r * np.interp(t, [0, 0.12, 0.38, 0.72, 1], [0.45, 0.80, 1.0, 0.62, 0.03])
        P, N = sweep(spline(np.array(points, float), t), round_profile(sides), scale=np.stack([w, w], 1), crease=80)
        self.add(name, region, mat, P, N, **k)

    def on_trunk(self, q, off=0.0):
        """Ground for mark(): (degrees round the body, height)."""
        return self.on_mesh(q[:, 1], np.radians(q[:, 0]), off)

    def on_front(self, q, off=0.0):
        """Ground for mark(): x and height as seen from the front."""
        lo, hi = np.full(len(q), -np.pi / 2), np.full(len(q), np.pi / 2)
        for _ in range(24):
            mid = (lo + hi) / 2
            left = self.skin_at(q[:, 1], mid)[0][:, 0] < q[:, 0]
            lo, hi = np.where(left, mid, lo), np.where(left, hi, mid)
        return self.on_mesh(q[:, 1], (lo + hi) / 2, off)

    def slab(self, name, region, mat, outline, on, thick=0.014, size=0.05, back="Leather", border=None, runs=None, **k):
        """Plate of any outline on a curved ground, with an edge and a raised border. border: (material, width, height);
        runs: [(first, last)] corners the border runs between, None for all round."""
        K = np.asarray(outline, float)
        T = split(triangles(K), size, on)
        p, n = on(T.reshape(-1, 2), 0.0)
        P, N = np.array(p.reshape(-1, 3, 3)), np.array(n.reshape(-1, 3, 3))
        P1 = facing(P, N)
        self.add(name, region, mat, P1, corner_normals(P1, 30), **k)
        P2 = facing(P - N * thick, -N)
        self.add(name + "_back", region, back, P2, corner_normals(P2, 30), **k)
        o, m = on(K, 0.0)
        P = grid_tris(np.stack([o, o - m * thick]), wrap_u=True)
        c = o.mean(0) - m.mean(0) * thick / 2
        ref = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        if (ref * (P.mean(1) - c)).sum() < 0:
            P = P[:, ::-1]
        self.add(name + "_edge", region, border[0] if border else mat, P, corner_normals(P, 40), **k)
        if border:
            b, w, h = border
            for run in runs or [None]:
                ix = np.arange(len(K)) if run is None else np.arange(run[0], run[1] + 1) % len(K)
                path, nn = on(K[ix], 0.0)
                rough = unit(p.mean(0) - path)
                # inwards is to the same side of the line everywhere: decide on the whole outline
                q = np.concatenate([o, o[:1]])
                side = np.cross(m, unit(np.diff(q, axis=0)))
                flat = K - np.roll(K, 1, 0)
                area = (np.roll(K, 1, 0)[:, 0] * K[:, 1] - K[:, 0] * np.roll(K, 1, 0)[:, 1]).sum()
                into = side + np.roll(side, 1, 0)
                test = on(K + np.stack([-(flat + np.roll(flat, -1, 0))[:, 1], (flat + np.roll(flat, -1, 0))[:, 0]], 1) * 0.02 * np.sign(area), 0.0)[0] - o
                into = np.where((into * test).sum(-1, keepdims=True) < 0, -into, into)[ix]
                self.add(name + "_border", region, b, *rim(path, mitred(path, nn, into, run is None), nn, w, h, closed=run is None, sink=thick), **k)

    def sash(self, name, pts, mat, w=0.040, h=0.0075, n=18, off=0.002, region="torso", edge=True, crease=40, **k):
        """Leather strap over the trunk through points (degrees round the body, height). Returns points and normals."""
        q = spline(np.array(pts, float), np.linspace(0, 1, n))
        p, nn = self.skin_at(q[:, 1], np.radians(q[:, 0]), off)
        e = min(0.004, w * 0.12)
        prof = np.array([[w / 2, -0.005], [w / 2, h], [w / 2 - e, h * 1.25], [w / 2 - 2 * e, h * 0.85], [-w / 2 + 2 * e, h * 0.85], [-w / 2 + e, h * 1.25], [-w / 2, h], [-w / 2, -0.005]]) if edge else bar(w, h, 0.3)
        self.add(name, region, mat, *sweep(p, prof, nn, crease=crease), **k)
        return p, nn

    def loop(self, name, region, mat, c, n, up, size, wire=0.0085, h=0.0075, pin=True, **k):
        """Square buckle at c. size: half width, half height."""
        c, n = np.asarray(c, float), unit(n)
        y = unit(np.asarray(up, float) - n * (np.asarray(up, float) @ n))
        x = np.cross(y, n)
        r = min(size) * 0.28
        path = [c + x * (cx * (size[0] - r) + r * math.cos(g)) + y * (cy * (size[1] - r) + r * math.sin(g))
                for cx, cy in ((-1, -1), (1, -1), (1, 1), (-1, 1)) for q in (-0.6, 0, 0.6) for g in [math.atan2(cy, cx) + q]]
        self.add(name, region, mat, *sweep(np.array(path), bar(wire, h, 0.32, 0.8), n, closed=True, crease=38), **k)
        if pin:
            self.add(name + "_pin", region, mat, *sweep(np.array([c - x * size[0] + n * h * 0.8, c - x * size[0] * 0.1 + n * h * 1.3, c + x * size[0] * 0.95 + n * h * 0.9]), half_round(wire * 0.8, wire * 0.45), n), **k)

    # ------------------------------------------------------------ fur

    def shawl(self, name, keys, rows, bulge=0.030, region="chest", mat="Fur", arc=None, seed=4, base=True, size=0.036, lift=0.40, jitter=0.16, strips=8, drop=0.34, flare=0.35, lean=0.0, point=1.75, curl=0.0):
        """Fur that lies round the neck and over the shoulders in rows of big pointed tufts.

        keys: [(degrees from the front, inner point, outer point)] round the body, growing; all the way round if the last is the
        first + 360. lean: degrees by which the tips sweep to the back, most at the sides. curl: share of the tuft by which every tip bends sideways. rows: (share of the way from the inner line to the hem where the tuft starts, where its tip ends, tufts all round,
        half width of a tuft); the lowest row first, so that each covers the roots of the one below.
        """
        K = np.array([k[0] for k in keys], float)
        A, B = np.array([k[1] for k in keys], float), np.array([k[2] for k in keys], float)
        full = abs(K[-1] - K[0] - 360) < 1e-6
        rng = np.random.default_rng(seed)
        lo, hi = arc or (K[0], K[-1])

        def pick(V, a):
            a = np.asarray(a, float)
            if full:
                a = K[0] + (a - K[0]) % 360
            t = np.interp(np.clip(a, K[0], K[-1]), K, np.arange(len(K))) / (len(K) - 1)
            return spline(V, np.ravel(t)).reshape(np.shape(a) + (3,))

        def on(a, v):
            a, v = np.broadcast_arrays(np.asarray(a, float), np.asarray(v, float))
            p, q = pick(A, a), pick(B, a)
            out = unit((q - p) * [1, 0.0, 1] + 1e-6)
            m = (p + q) / 2 + out * bulge * 0.55 + UP * bulge
            w = np.clip(v, 0, 1)[..., None]
            r = (1 - w) ** 2 * p + 2 * w * (1 - w) * m + w ** 2 * q
            return r + np.maximum(v - 1, 0)[..., None] * (q - m) * 2

        def normal(a, v):
            n = unit(np.cross(on(a + 2.0, v) - on(a - 2.0, v), on(a, v + 0.02) - on(a, np.maximum(v - 0.02, 0))))
            p = on(a, v)
            ref = unit(p * [1, 0, 1] + 1e-6) * 0.6 + UP * 0.8
            return np.where((n * ref).sum(-1, keepdims=True) < 0, -n, n)

        self.shawl_at = lambda a, v, off=0.0: (on(a, v) + normal(np.asarray(a, float), np.asarray(v, float)) * off, normal(np.asarray(a, float), np.asarray(v, float)))
        L = Locks(strips, seed)
        for v0, v1, count, w in rows:
            step = (hi - lo) / count
            shift = rng.uniform(0, 1)
            for i in range(count if full else count):
                a = lo + step * (i + (shift if full else 0.5)) + rng.uniform(-0.14, 0.14) * step
                turn = rng.uniform(-0.35, 0.35) * step + lean * math.sin(D(a)) * (0.55 + 0.45 * math.cos(D(a)))
                end = v1 + rng.uniform(-jitter, jitter) * (v1 - v0)
                k = np.array([0.0, 0.30, 0.68, 1.0])
                turn = turn + curl * step * k ** 2 * (1 if a % 360 < 180 else -1)
                p, n = on(a + turn * k, v0 + (end - v0) * k), normal(a + turn * k, np.minimum(v0 + (end - v0) * k, 1.0))
                q = w * rng.uniform(0.86, 1.16)
                p = p + n * (np.array([-0.10, lift, lift * 0.95, flare]) * q)[:, None]
                L.add(p, q, q * drop, normals=n.mean(0), steps=7, sides=5, root=0.60, belly=0.40, point=point, open_=True)
        P, N, uv, _ = L.arrays()
        self.add(name, region, mat, P, N, uv, ao=0.8)
        if base:
            a = np.linspace(lo, hi, 27)
            G = np.array([on(a, 0 * a + v) for v in (0.0, 0.20, 0.36, 0.48, 0.58)])
            P, N = sheet(G, 0.012, center=v3(0, G[..., 1].min() - 0.05, 0), crease=80)
            self.add(name + "_base", region, mat, P, N, np.full(P.shape[:2] + (2,), [0.06, 0.22]), ao=0.9)

    # ------------------------------------------------------------ turned pieces, plates in weapon space, skulls

    def spin(self, name, region, mat, rows, c, axis, sides=20, crease=40, squash=1.0, **k):
        """Lathe work round any axis: rows of (radius, height along it from c). Returns (x, y): the directions across the axis."""
        a, q = unit(axis), np.linspace(0, 2 * np.pi, sides, endpoint=False)
        x = unit(np.cross(a, v3(0, 0, 1) if abs(a[2]) < 0.9 else v3(1, 0, 0)))
        z = np.cross(x, a)
        c = np.asarray(c, float)
        G = np.array([c + a * h + (x * np.cos(q)[:, None] + z * np.sin(q)[:, None] * squash) * r for r, h in rows])
        mid = np.broadcast_to(np.array([c + a * h for _, h in rows])[:, None], G.shape)
        slope = np.gradient(np.array(rows, float), axis=0)
        out = unit(G - mid) * slope[:, 1][:, None, None] - a * slope[:, 0][:, None, None]
        if slope[:, 1].sum() < 0:
            out = -out
        P = facing(grid_tris(G, wrap_u=True), grid_tris(out, wrap_u=True))
        self.add(name, region, mat, P, corner_normals(P, crease), **k)
        return x, z

    def flat_blade(self, name, mat, outline, x, border=None, runs=None, walls=True):
        """Axe cheek of any outline in weapon space, (height, towards the edge) points, 2x thick. border: (material, width, height) as in slab()."""
        K = np.asarray(outline, float)
        T = triangles(K)
        W = self.bones["weapon"][1]
        for s in (1, -1):
            p = self.wp(np.concatenate([np.full(T.shape[:2] + (1,), x * s), T], -1))
            N = np.broadcast_to(W[:, 0] * s, p.shape)
            self.add(name, "weapon", mat, facing(p, N), N)
            if border:
                m, w, h = border
                flat = np.sign((np.roll(K, 1, 0)[:, 0] * K[:, 1] - K[:, 0] * np.roll(K, 1, 0)[:, 1]).sum())
                d = unit(np.roll(K, -1, 0) - np.roll(K, 1, 0))
                into = np.column_stack([np.zeros(len(K)), -d[:, 1] * flat, d[:, 0] * flat]) @ W.T
                for run in runs or [None]:
                    ix = np.arange(len(K)) if run is None else np.arange(run[0], run[1] + 1) % len(K)
                    path = self.wp(np.column_stack([np.full(len(ix), x * s), K[ix]]))
                    nn = np.broadcast_to(W[:, 0] * s, path.shape)
                    self.add(name + "_border", "weapon", m, *rim(path, mitred(path, nn, into[ix], run is None), nn, w, h, closed=run is None, sink=x, crease=30))
        if walls:
            G = self.wp(np.array([np.column_stack([np.full(len(K), q), K]) for q in (x, -x)]))
            P = grid_tris(G, wrap_u=True)
            c = self.wp(np.array([[0, *K.mean(0)]]))[0]
            if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * (P.mean(1) - c)).sum() < 0:
                P = P[:, ::-1]
            self.add(name + "_wall", "weapon", mat, P, corner_normals(P, 40))

    def neck_bevel(self, name, mat, line, x, w=0.0085, h=0.0030, side=1):
        """Raised edge along the inner outline of an axe blade, on both faces."""
        W = self.bones["weapon"][1]
        for q in (1, -1):
            path = self.wp(np.column_stack([np.full(len(line), x * q), np.asarray(line, float) * [1, side]]))
            self.add(name, "weapon", mat, *sweep(path, half_round(w, h, 3), np.broadcast_to(W[:, 0] * q, path.shape), crease=60))

    def skull(self, name, region, mat, dark, c, n, h=0.13, tris=700, **k):
        """Grim skull as a buckle or ornament. c: its middle on the ground, n: outwards, h: height."""
        n = unit(n)
        y = unit(UP - n * n[1])
        M_ = np.stack([np.cross(y, n), y, n], 1)
        c, q_ = np.asarray(c, float), h / 0.13

        def f(p):
            q = mirror((p - c) @ M_ / q_)
            d = ball(q, (0, 0.016, 0.004), (0.054, 0.048, 0.044))
            d = join(d, ball(q, (0.030, -0.008, 0.012), (0.024, 0.018, 0.026)), 0.012)
            d = join(d, box(q, (0, -0.040, 0.012), (0.030, 0.024, 0.024), 0.010), 0.014)
            d = join(d, bone(q, v3(0.006, 0.010, 0.046), v3(0.042, 0.024, 0.032), 0.0085), 0.008)  # angry brow
            d = carve(d, turned_box(q, (0.0235, -0.001, 0.046), 24, (0.0150, 0.0105, 0.018)), 0.004)
            d = carve(d, ball(q, (0.004, -0.020, 0.044), (0.0050, 0.0085, 0.014)), 0.003)
            for x in (0.0, 0.0125, 0.0245):
                d = carve(d, box(q, (x, -0.054, 0.040), (0.0016, 0.013, 0.012), 0.001), 0.002)
            return np.maximum(d, -q[..., 2] - 0.002) * q_

        r = 0.075 * q_
        P, N = field_mesh(f, c - r, c + r, 0.0034 * q_, tris)
        q = mirror((P - c) @ M_ / q_)
        eye = np.minimum(turned_box(q, (0.0235, -0.001, 0.046), 24, (0.0150, 0.0105, 0.030)), ball(q, (0.004, -0.020, 0.044), (0.0050, 0.0085, 0.030)))
        shade = 1 - 0.80 * np.clip(0.5 - eye / 0.004, 0, 1) * (q[..., 2] < 0.0465)
        self.add(name, region, mat, P, N, col=shade[..., None] * crease(f, P, N, 0.006, 0.55), ao=0.6, **k)

    def on_limb(self, f, a, b):
        """Ground for mark() on an arm or leg with the field f: (degrees from its outer side towards the front, share of the way a to b)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = unit(b - a)
        side = math.copysign(1, a[0])
        x = unit(v3(side, 0, 0) - d * d[0] * side)
        z = np.cross(d, x)
        z = z if z[2] > 0 else -z

        def on(q, off=0.0):
            t = np.radians(q[:, 0])
            p, n = reach(f, a + (b - a) * q[:, 1:2], x * np.cos(t)[:, None] + z * np.sin(t)[:, None], 0.16)
            return p + n * off, n
        return on

    # ------------------------------------------------------------ legs

    def waist(self, y0, y1, mat, off=0.004, rows=4, count=28):
        """Cloth round the trunk below the belt, so that no skin shows between belt and trousers."""
        a = np.linspace(0, 2 * np.pi, count, endpoint=False)
        self.tube("waist", "torso", mat, [self.T.on(np.full(count, y), a, off)[0] for y in np.linspace(y1, y0, rows)])

    def leg_ring(self, name, s, mat, prof, notch=0.0, low=None, region="shin", count=24, width=0.17, crease_=55, shift=0.0, deep=1.03, turn=9.0, col=None):
        """Ring round the lower leg from (radius, height) points, top to bottom: folded cuffs, boot tops, steel bands. notch: cut in front,
        for heights below low."""
        an, m = self.j("foot_" + TAG[s]), rot((0, 1, 0), turn * s)
        kn = self.j("shin_" + TAG[s])
        ph = np.linspace(0, 2 * np.pi, count, endpoint=False)
        cut = notch * np.clip(1 - np.abs(np.angle(np.exp(1j * ph))) / width, 0, 1)
        G = []
        for r, y in prof:
            c = an + (kn - an) * np.clip((y - an[1]) / (kn[1] - an[1]), 0, 1)
            k = smoothstep(low[0], low[1], y) if low else 0
            G.append(c * [1, 0, 1] + np.stack([np.sin(ph) * r * 0.97, y + cut * k, np.cos(ph) * r * deep + shift], -1) @ m.T)
        P = outward(grid_tris(np.array(G), wrap_u=True), np.array(G).mean((0, 1)))
        self.add(name, region, mat, P, corner_normals(P, crease_), side=TAG[s], col=col)
        return np.array(G)

    def stomper(self, s, size=(1.0, 1.0, 1.0), turn=9.0, mat="Boot", toe="Steel", sole="Sole", shift=-0.010, top=0.150, tris=560, rivets=(30, 100, 150), rivet_mat="Steel", strap=True, tint=(0.74, 0.60), instep=None):
        """Heavy boot with a big round toe cap on a thick sole. size: 1 = 0.21 wide, 0.114 high at the toe, 0.29 long.
        tint: how dark toe cap and sole are against their material.
        instep: (material, width, height, stud material) of a steel band over the foot."""
        t = TAG[s]
        ground = self.j("foot_" + t) * v3(1, 0, 1) + v3(0, 0, shift)
        m, k = rot((0, 1, 0), turn * s), np.array(size, float)
        place = lambda p: (np.asarray(p, float) * k) @ m.T + ground

        def boot(p):
            q = ((p - ground) @ m) / k * v3(0.89, 1, 1)
            d = join(bone(q, (0, 0.070, -0.052), (0, 0.066, 0.070), 0.066, 0.066), bone(q, (0, 0.074, -0.014), (0, top, -0.004), 0.072, 0.074), 0.035)
            d = join(d, ball(q, (0, 0.050, 0.088), (0.068, 0.046, 0.050)), 0.02)
            if strap:
                e = np.abs(q[..., 2] * 0.80 + q[..., 1] * 0.62 - 0.128)
                d = d - 0.0034 * smoothstep(0.017, 0.012, e) * (q[..., 1] > 0.05)
            return common(d, 0.034 - q[..., 1], 0.006) * k.min()

        P, N = field_mesh(boot, ground + v3(-0.120, 0.01, -0.150) * k, ground + v3(0.120, top + 0.085, 0.200) * k, 0.0060, tris)
        self.add("boot", "boot", mat, P, N, col=crease(boot, P, N, 0.007, 0.45), side=t)
        if instep:
            g = np.radians(np.linspace(-112, 112, 13))
            c = place((0, 0.066, 0.030))
            way = np.stack([np.sin(g), 0.80 * np.cos(g), 0.42 * np.cos(g)], 1) @ m.T
            p, n = reach(boot, np.broadcast_to(c, way.shape), unit(way), 0.2)
            self.add("instep", "boot", instep[0], *sweep(p, bar(instep[1], instep[2], 0.3), n, crease=42), side=t, col=tint[0])
            for i in (2, 10):
                self.add("instep_stud", "boot", instep[3], *dome(p[i] + n[i] * instep[2] * 0.9, n[i], 0.0100, 0.0075, 8, 2), side=t)
        cap = []
        for a in np.linspace(0, 1, 6):
            g = np.linspace(-0.10, 1.10, 13) * np.pi
            r = math.cos(a * math.pi / 2 * 0.985) ** 0.9
            cap.append(np.stack([-0.0940 * np.cos(g) * r, np.maximum(0.050 - 0.014 * a + np.sin(g) * 0.0680 * r, 0.040), 0.086 + 0.014 * (1 - a) * np.sin(g) + 0.078 * math.sin(a * math.pi / 2)], -1))
        cap = np.array(cap)
        if toe:
            self.add("toe_cap", "foot", toe, *sheet(place(cap), 0.005, crease=60, back=False, center=place((0, 0.03, 0.08))), side=t, col=tint[0])
            self.add("toe_seam", "foot", toe, *sweep(place(cap[0]), half_round(0.0100, 0.0045, 4), unit(cap[0] * v3(1, 1, 0) - v3(0, 0.04, 0)) @ m.T, crease=60), side=t, col=tint[0])
            for deg in rivets:
                g = (deg / 180 + 0.10) / 1.20
                q0 = at(cap, 1 - g if s > 0 else g, 0.13)
                n = unit((q0 - v3(0, 0.040, 0.070)) * v3(1, 1, 0.8))
                self.add("toe_rivet", "foot", rivet_mat, *dome(place(q0), n @ m.T, 0.0085, 0.0060, 8, 2), side=t)
        a = np.linspace(0, 2 * np.pi, 22, endpoint=False)
        ca = np.cos(a)
        out = np.stack([np.sin(a) * np.interp(ca, [-1, -0.2, 0.5, 1], [0.084, 0.088, 0.104, 0.098]), np.where(ca > 0, 0.156, 0.140) * np.sign(ca) * np.abs(ca) ** 0.68 + 0.020], 1)
        rows = np.array([[out[:, 0] * q, 0 * a + y, 0.020 + (out[:, 1] - 0.020) * q] for q, y in ((0.0, 0.0), (0.95, 0.0), (0.985, 0.005), (1.0, 0.012), (1.0, 0.038), (0.975, 0.045), (0.86, 0.048))]).transpose(0, 2, 1)
        P = outward(grid_tris(place(rows), wrap_u=True), place((0, 0.020, 0.02)))
        self.add("sole", "foot", sole, P, corner_normals(P, 42), side=t, col=tint[1])
