"""Painted faces from a description. Used by the fighters built with parts.py; needs only numpy and Pillow.

The picture is wrapped round the head like a label round a tin, so cheeks, jaw and temples get paint as sharp as the
front. Coordinates are those of the head's own space (see parts.Head): y up in metres, u the way round the head in
metres (0 the middle of the face, positive to the fighter's left). Near the front u is almost x.

    paint_face("cedric_face.png", skin="#E09C58",
               eyes=dict(shape="stern", iris=("#7a4a08", "#e8a818", "#ffe27a")),
               brows=dict(points=[(0.010, 0.893), (0.030, 0.902), (0.058, 0.912)], width=[0.006, 0.013, 0.003], color="#241f30"),
               mouth=dict(kind="line", width=0.044, corner=-0.002),
               extras=[stubble("#6B4429"), scar([(0.050, 0.872), (0.036, 0.846)])])

Every feature is painted on both sides unless it says otherwise. `extras` are functions that get the canvas.

The picture holds four faces side by side: normal, effort, hurt, closed (FACES). The other three are derived from the
normal one by express(); `faces` changes what a fighter does differently, for example faces={"hurt": {"mouth": {"height": 0.03}}}.
"""
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from paint import both, curve, stroke

U, LO, HI = 0.21, 0.745, 1.025  # half width and height range of the picture
AROUND = 0.095  # metres of picture per radian


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))
    return tuple(c)


def mix(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(rgb(a), rgb(b)))


def deep(skin, t):
    """Shadow on skin: reddish brown for people, a darker shade of itself for green, blue and grey ones."""
    r, g, b = rgb(skin)
    return mix(skin, "#5a2410" if r > g * 1.12 else (int(r * 0.34), int(g * 0.38), int(b * 0.34)), t)


class Label:
    """Canvas that only touches the pixels under a shape, so hundreds of strokes stay quick."""

    def __init__(self, skin, width=1024, over=3):
        self.skin, self.width, self.scale = rgb(skin), width, width * over / (2 * U)
        self.size = (width * over, int(round((HI - LO) * self.scale)))
        self.img = Image.new("RGB", self.size, self.skin)

    def _mask(self, poly, box, blur):
        p = np.asarray(poly, float)
        q = np.stack([(p[:, 0] + U) * self.scale - box[0], (HI - p[:, 1]) * self.scale - box[1]], -1)
        m = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
        ImageDraw.Draw(m).polygon([tuple(k) for k in q], fill=255)
        return m.filter(ImageFilter.GaussianBlur(blur * self.scale)) if blur else m

    def paint(self, color, poly, strength=1.0, blur=0.0, inside=None):
        """Fills a polygon. `inside`: another polygon that cuts it off."""
        p = np.asarray(inside if inside is not None else poly, float)
        pad = (blur * 3 if inside is None else 0) + 0.001
        lo, hi = p.min(0) - pad, p.max(0) + pad
        box = (max(0, int((lo[0] + U) * self.scale)), max(0, int((HI - hi[1]) * self.scale)),
               min(self.size[0], int((hi[0] + U) * self.scale) + 1), min(self.size[1], int((HI - lo[1]) * self.scale) + 1))
        if box[2] <= box[0] or box[3] <= box[1]:
            return
        m = self._mask(poly, box, blur)
        if inside is not None:
            m = ImageChops.multiply(m, self._mask(inside, box, 0))
        if strength < 1:
            m = m.point(lambda v: int(v * strength))
        self.img.paste(Image.new("RGB", m.size, rgb(color)), box[:2], m)

    def line(self, color, points, widths, strength=1.0, blur=0.0, inside=None):
        self.paint(color, stroke(points, widths), strength, blur, inside)

    def picture(self):
        """The upper left corner is plain skin: neck, ears and hands point there."""
        w = self.width
        img = self.img.resize((w, int(self.size[1] * w / self.size[0])), Image.LANCZOS)
        ImageDraw.Draw(img).rectangle([0, 0, 16, 16], fill=self.skin)
        return img


class OnCanvas:
    """Lets the painters of this file work on a paint.Canvas (front projection), for the fighters that use one."""

    def __init__(self, canvas):
        self.canvas, self.skin = canvas, tuple(canvas.skin)

    def paint(self, color, poly, strength=1.0, blur=0.0, inside=None):
        m = self.canvas.mask(poly, blur)
        self.canvas.paint(rgb(color), m if inside is None else ImageChops.multiply(m, self.canvas.mask(inside)), strength)

    def line(self, color, points, widths, strength=1.0, blur=0.0, inside=None):
        self.paint(color, stroke(points, widths), strength, blur, inside)


def side_by_side(pictures, path):
    w, h = pictures[0].size
    out = Image.new("RGB", (w * len(pictures), h))
    for i, p in enumerate(pictures):
        out.paste(p, (i * w, 0))
    out.save(path, optimize=True)
    print(path)


def oval(c, rx, ry, lean=0.0):
    a = np.linspace(0, 2 * np.pi, 48)
    return np.stack([c[0] + np.cos(a) * rx + np.sin(a) * ry * lean, c[1] + np.sin(a) * ry], 1)


# Lid lines: way across the eye (0 inner corner, 1 outer), heights in units of the eye's height.
EYES = {
    "round": ([(0, 0), (0.13, 0.45), (0.37, 0.88), (0.67, 1.0), (1, 0.66)], [(1, 0.66), (0.91, 0.06), (0.65, -0.27), (0.32, -0.30), (0, 0)]),
    "stern": ([(0, 0), (0.16, 0.42), (0.42, 0.72), (0.70, 0.96), (1, 0.92)], [(1, 0.92), (0.90, 0.18), (0.64, -0.24), (0.32, -0.26), (0, 0)]),
    "sharp": ([(0, 0), (0.18, 0.50), (0.45, 0.86), (0.72, 1.0), (1, 1.05)], [(1, 1.05), (0.88, 0.30), (0.62, -0.12), (0.30, -0.18), (0, 0)]),
    "almond": ([(0, 0), (0.14, 0.46), (0.40, 0.90), (0.72, 0.98), (1, 0.62)], [(1, 0.62), (0.88, 0.16), (0.63, -0.20), (0.30, -0.22), (0, 0)]),
    "glare": ([(0, 0.05), (0.16, 0.30), (0.42, 0.72), (0.72, 1.08), (1, 1.05)], [(1, 1.05), (0.92, 0.10), (0.66, -0.34), (0.32, -0.34), (0, 0.05)]),
    "laugh": ([(0, 0), (0.16, 0.62), (0.42, 1.0), (0.70, 0.86), (1, 0.10)], [(1, 0.10), (0.80, 0.24), (0.52, 0.34), (0.24, 0.22), (0, 0)]),
}


def paint_shut(c, s, spec, skin):
    """Shut eye: "closed" calmly, or "tight" with folds all round."""
    line, tight = spec.get("line", "#3a1a14"), spec["shape"] == "tight"
    x0, y0, w, h = spec.get("x", 0.0165), spec.get("y", 0.878), spec.get("width", 0.040), max(spec.get("height", 0.0165), 0.014)
    k = spec.get("lid", 0.0042)
    dark = deep(skin, 0.45)
    c.paint(dark, both(oval((x0 + w * 0.45, y0 + h * 0.80), w * 0.62, h * 0.62), s), 0.36, 0.0045)
    if tight:
        lid = [(x0 + w * 0.02, y0 - h * 0.02), (x0 + w * 0.30, y0 + h * 0.36), (x0 + w * 0.64, y0 + h * 0.34), (x0 + w * 1.02, y0 - h * 0.12)]
        fold = deep(skin, 0.62)
        for a, b, m, q in (((0.10, 0.62), (0.98, 0.42), 0.95, 0.9), ((0.12, -0.32), (0.94, -0.52), -0.12, 0.75), ((0.30, -0.66), (0.98, -0.88), -0.52, 0.5)):
            c.line(fold, both([(x0 + a[0] * w, y0 + a[1] * h), (x0 + 0.55 * w, y0 + m * h), (x0 + b[0] * w, y0 + b[1] * h)], s), [0.0002, 0.0015, 0.0002], q, 0.0003)
        for dy in (0.0040, -0.0045):
            c.line(fold, both([(x0 + w * 1.10, y0 + dy * 0.5), (x0 + w * 1.10 + 0.010, y0 + dy * 1.9)], s), [0.0013, 0.0002], 0.7, 0.0002)
    else:
        lid = [(x0 + w * 0.02, y0 + h * 0.12), (x0 + w * 0.32, y0 - h * 0.14), (x0 + w * 0.66, y0 - h * 0.12), (x0 + w * 1.02, y0 + h * 0.26)]
        # The lid is a smooth ball that catches the light.
        ball_ = np.concatenate([curve(lid), curve([(x0 + w, y0 + h * 0.3), (x0 + w * 0.70, y0 + h * 0.92), (x0 + w * 0.36, y0 + h * 0.84), (x0, y0 + h * 0.15)])])
        c.paint(mix(skin, "#ffffff", 0.16), both(ball_, s), 0.75, 0.0012)
        c.line(dark, both([(x0 + w * 0.06, y0 + h * 0.52), (x0 + w * 0.36, y0 + h * 0.96), (x0 + w * 0.72, y0 + h * 1.02), (x0 + w, y0 + h * 0.62)], s), [0.0002, 0.0013, 0.0013, 0.0002], 0.75, 0.0002)
        c.line(dark, both([(x0 + w * 0.12, y0 - h * 0.42), (x0 + w * 0.5, y0 - h * 0.60), (x0 + w * 0.9, y0 - h * 0.36)], s), [0.0002, 0.0016, 0.0002], 0.4, 0.0006)
    c.line(line, both(lid, s), [k * 0.25, k * 0.95, k * 1.05, k * 0.3])
    for a in spec.get("lashes", ()):
        p = curve(lid)[int((1 - a) * 59)]
        c.line(line, both([p, (p[0] + 0.0036, p[1] - 0.0040)], s), [0.0016, 0.0002])


def paint_eye(c, s, spec, skin):
    if spec.get("shape") in ("closed", "tight"):
        paint_shut(c, s, spec, skin)
        return
    line = spec.get("line", "#3a1a14")
    x0, y0, w, h = spec.get("x", 0.0165), spec.get("y", 0.878), spec.get("width", 0.040), spec.get("height", 0.0165)
    up, low = ([(x0 + a * w, y0 + b * h) for a, b in part] for part in EYES[spec.get("shape", "round")])
    eye = both(np.concatenate([curve(up), curve(low)]), s)
    dark = deep(skin, 0.45)
    # Soft socket, then the ball.
    c.paint(dark, both(oval((x0 + w * 0.45, y0 + h * 0.85), w * 0.66, h * 0.72), s), 0.42, 0.0045)
    c.paint("#f6f4f2", eye)
    c.paint("#8f93b8", both(np.concatenate([curve(up) + [0, 0.004], (curve(up) - [0, h * 0.26])[::-1]]), s), 0.75, 0.0012, eye)
    r = spec.get("r", 0.0098)
    m = np.array([(x0 + w * spec.get("look", 0.47)) * s, y0 + h * spec.get("rise", 0.36)])
    ring, mid, light = spec.get("iris", ("#0e225c", "#1c68d6", "#68d6ff"))
    c.paint(ring, oval(m, r, r * 1.12), 1, 0.0002, eye)
    c.paint(mid, oval(m, r * 0.84, r * 0.96), 1, 0.0005, eye)
    c.paint(light, oval(m - [0, r * 0.50], r * 0.62, r * 0.44), 1, 0.0011, eye)
    c.paint(ring, oval(m + [0, r * 0.80], r * 0.95, r * 0.46), 0.85, 0.0012, eye)
    c.paint("#0a0608", oval(m, r * 0.38, r * 0.46), 1, 0.0003, eye)
    c.paint("#ffffff", oval(m + [-r * 0.38, r * 0.40], r * 0.26, r * 0.29), 1, 0, eye)
    c.paint(mix(light, "#ffffff", 0.6), oval(m + [r * 0.40, -r * 0.48], r * 0.13, r * 0.14), 1, 0, eye)
    k = spec.get("lid", 0.0042)
    wing = spec.get("wing", 0.004)
    first, last = up[0], up[-1]
    c.line(line, both([(first[0] - 0.0012, first[1] - 0.0012)] + [(a, b + k * 0.22) for a, b in up[1:]] + [(last[0] + wing, last[1] + wing * 0.25)], s), [k * 0.25, k * 0.75, k, k, k * 0.9, k * 0.1])
    c.line(mix(line, skin, 0.35), both([(a, b - 0.0004) for a, b in low[:-1]], s), [k * 0.42, k * 0.32, k * 0.2, k * 0.05], 0.9)
    if spec.get("fold", True):
        c.line(mix(skin, line, 0.55), both([(a, b + h * 0.30 + 0.0010) for a, b in up[1:]], s), [0.0002, 0.0011, 0.0011, 0.0002], 0.8)
    for a in spec.get("lashes", ()):  # share of the way across, for ladies
        p = curve(up)[int(a * 59)]
        c.line(line, both([p, (p[0] + 0.0040, p[1] + 0.0050)], s), [0.0016, 0.0002])
    if spec.get("under"):  # bags and laughing lines below the eye
        c.line(deep(skin, 0.5), both([(x0 + w * 0.10, y0 - h * 0.42), (x0 + w * 0.5, y0 - h * 0.62), (x0 + w * 0.95, y0 - h * 0.30)], s), [0.0002, 0.0014, 0.0002], spec["under"], 0.0004)
    if spec.get("crow"):
        for dy, ln in ((0.006, 0.010), (0.000, 0.011), (-0.006, 0.009)):
            a = np.array([x0 + w + 0.007, y0 + h * 0.4 + dy])
            c.line(deep(skin, 0.5), both([a, a + [ln, dy * 0.6]], s), [0.0012, 0.0002], spec["crow"])


def paint_mouth(c, spec, skin):
    kind, y = spec.get("kind", "line"), spec.get("y", 0.820)
    w, k = spec.get("width", 0.044) / 2, spec.get("corner", 0.0)
    line = spec.get("line", "#4a1c14")
    shade = deep(skin, 0.45)
    if kind == "laugh":
        # Wide open: dark hollow, two rows of teeth, tongue.
        h = spec.get("height", 0.040)
        top = [(-w, y + k), (-w * 0.55, y + k * 0.35), (0, y), (w * 0.55, y + k * 0.35), (w, y + k)]
        low = [(w, y + k), (w * 0.86, y - h * 0.55), (w * 0.45, y - h * 0.94), (0, y - h), (-w * 0.45, y - h * 0.94), (-w * 0.86, y - h * 0.55), (-w, y + k)]
        hole = np.concatenate([curve(top), curve(low)])
        c.paint(shade, (hole - [0, y - h / 2]) * [1.10, 1.14] + [0, y - h / 2], 0.6, 0.002)
        c.paint("#3a0c0c", hole)
        c.paint("#c8504a", oval((0, y - h * 1.02), w * 0.66, h * 0.46), 1, 0.0006, hole)
        c.paint("#e07a70", oval((0, y - h * 0.86), w * 0.44, h * 0.20), 0.8, 0.0020, hole)
        for row, a, b in ((top, 0.0030, h * 0.30), (low[1:-1], -0.0030, -h * 0.20)):
            r = curve(row)
            c.paint("#f8f4ea", np.concatenate([r + [0, a], (r - [0, b])[::-1]]), 1, 0, hole)
            for x in np.linspace(-w, w, 9)[1:-1]:
                i = int(np.argmin(np.abs(r[:, 0] - x)))
                c.line("#b9aa9c", [r[i] + [0, a], r[i] - [0, b]], [0.0007, 0.0007], 0.8, 0, hole)
        c.line(line, list(top), [0.0010, 0.0022, 0.0022, 0.0010])
        c.line(line, list(low), [0.0010, 0.0018, 0.0018, 0.0010], 0.85)
        return
    if kind == "clench":
        # Bared teeth, both rows shut; the corners pull down and out.
        h = spec.get("height", 0.021)
        top = [(-w * 0.94, y - h * 0.10), (-w * 0.80, y + h * 0.30), (-w * 0.38, y + h * 0.46), (0, y + h * 0.36), (w * 0.38, y + h * 0.46), (w * 0.80, y + h * 0.30), (w * 0.94, y - h * 0.10)]
        low = [top[-1], (w, y - h * 0.40), (w * 0.78, y - h * 0.58), (0, y - h * 0.50), (-w * 0.78, y - h * 0.58), (-w, y - h * 0.40), top[0]]
        hole = np.concatenate([curve(top, 90), curve(low, 90)])
        c.paint(shade, (hole - [0, y]) * [1.13, 1.38] + [0, y], 0.55, 0.0018)
        c.paint("#6a2420", hole)
        c.paint("#faf6ee", (hole - [0, y]) * [0.955, 0.86] + [0, y])
        c.paint("#c9c0cc", (hole - [0, y]) * [0.955, 0.86] + [0, y - h * 0.86], 0.6, 0.0014, (hole - [0, y]) * [0.955, 0.86] + [0, y])
        seam = [(-w * 0.95, y - h * 0.22), (-w * 0.5, y - h * 0.02), (0, y - h * 0.05), (w * 0.5, y - h * 0.02), (w * 0.95, y - h * 0.22)]
        c.line("#8f8490", seam, [0.0010, 0.0012, 0.0010], 0.95, 0, hole)
        for x in np.linspace(-w, w, 10)[1:-1]:
            c.line("#a89ea8", [(x * 0.97, y + h * 0.42), (x, y - h * 0.05), (x * 0.98, y - h * 0.52)], [0.0007, 0.0009, 0.0007], 0.75, 0, hole)
        c.line(line, list(top), [0.0010, 0.0022, 0.0020, 0.0020, 0.0022, 0.0010])
        c.line(line, list(low), [0.0010, 0.0018, 0.0014, 0.0014, 0.0018, 0.0010], 0.9)
        if spec.get("folds", True):
            for s in (1, -1):  # the cheeks are pushed up
                c.line(shade, both([(w * 0.62, y + h * 1.25), (w * 1.12, y + h * 0.70), (w * 1.30, y - h * 0.35)], s), [0.0003, 0.0021, 0.0003], 0.8, 0.0006)
        return
    if kind == "cry":
        # A cry: narrow above, wide below, upper teeth, tongue and the rim of the lower teeth.
        h = spec.get("height", 0.036)
        top = [(-w * 0.70, y + h * 0.26), (-w * 0.42, y + h * 0.47), (0, y + h * 0.50), (w * 0.42, y + h * 0.47), (w * 0.70, y + h * 0.26)]
        low = [top[-1], (w * 0.93, y - h * 0.16), (w * 0.95, y - h * 0.42), (w * 0.52, y - h * 0.50), (0, y - h * 0.48), (-w * 0.52, y - h * 0.50), (-w * 0.95, y - h * 0.42), (-w * 0.93, y - h * 0.16), top[0]]
        a, b = curve(top, 90), curve(low, 120)
        hole = np.concatenate([a, b])
        c.paint(shade, (hole - [0, y]) * [1.13, 1.18] + [0, y], 0.55, 0.0018)
        c.paint("#320a0c", hole)
        c.paint("#c14a48", oval((0, y - h * 0.40), w * 0.66, h * 0.36), 1, 0.0005, hole)
        c.paint("#e27a72", oval((0, y - h * 0.24), w * 0.46, h * 0.16), 0.8, 0.0018, hole)
        c.line("#8a2c30", [(0, y - h * 0.10), (0, y - h * 0.44)], [0.0004, 0.0013], 0.6, 0.0005, hole)
        c.paint("#faf6ee", np.concatenate([a + [0, 0.003], np.stack([a[:, 0], np.maximum(a[:, 1] - h * 0.20, y + h * 0.22)], 1)[::-1]]), 1, 0, hole)
        c.paint("#f4eee6", np.concatenate([[(w * 0.90, y - h * 0.36), (w * 0.5, y - h * 0.37), (0, y - h * 0.35), (-w * 0.5, y - h * 0.37), (-w * 0.90, y - h * 0.36)], [(-w * 0.9, y - h), (w * 0.9, y - h)]]), 1, 0, hole)
        for x in np.linspace(-w * 0.70, w * 0.70, 8)[1:-1]:
            c.line("#b9aa9c", [(x, y + h * 0.50), (x, y + h * 0.27)], [0.0007, 0.0007], 0.7, 0, hole)
        c.line(line, list(top), [0.0010, 0.0022, 0.0022, 0.0010])
        c.line(line, list(low), [0.0010, 0.0020, 0.0016, 0.0020, 0.0010], 0.9)
        if spec.get("folds", True):
            for s in (1, -1):
                c.line(shade, both([(w * 0.50, y + h * 0.86), (w * 1.00, y + h * 0.44), (w * 1.24, y - h * 0.20)], s), [0.0003, 0.0020, 0.0003], 0.75, 0.0006)
        return
    if kind == "grin":
        drop = spec.get("height", 0.010)
        top = [(-w * 0.92, y + 0.0030), (-w * 0.45, y + 0.0004), (0, y), (w * 0.5, y + 0.0012), (w, y + 0.0050 + k)]
        low = [top[-1], (w * 0.62, y - drop * 0.45), (0, y - drop), (-w * 0.52, y - drop * 0.62), top[0]]
        shape = np.concatenate([curve(top), curve(low)])
        c.paint("#5c221e", shape)
        c.paint("#faf7f2", (shape - [0, y]) * [0.90, 0.80] + [0, y])
        c.line(line, [(top[0][0] - 0.003, top[0][1] + 0.0022)] + top + [(top[-1][0] + 0.003, top[-1][1] + 0.003)], [0.0004, 0.0018, 0.0016, 0.0016, 0.0018, 0.0004])
        c.line(shade, low, [0.0008, 0.0012, 0.0008])
        under = y - drop
    else:
        mouth = [(-w, y + k), (-w * 0.5, y + k * 0.2 + 0.0006), (0, y - 0.0002), (w * 0.5, y + k * 0.2 + 0.0006), (w, y + k)]
        under = y
        if kind == "lips":
            tint = spec.get("color", "#b0424a")
            full = spec.get("full", 0.0060)
            c.paint(tint, np.concatenate([curve(mouth), curve([(w, y + k), (w * 0.38, y + full * 0.85), (0, y + full * 0.55), (-w * 0.38, y + full * 0.85), (-w, y + k)])]), 0.9, 0.0003)
            c.paint(mix(tint, "#ffffff", 0.12), np.concatenate([curve(mouth), curve([(w, y + k), (w * 0.5, y - full), (0, y - full * 1.25), (-w * 0.5, y - full), (-w, y + k)])]), 0.9, 0.0003)
            c.paint("#ffffff", oval((w * 0.16, y - full * 0.55), w * 0.22, full * 0.18), 0.35, 0.0006)
            under = y - full
        c.line(line, mouth, [0.0004, 0.0022, 0.0018, 0.0022, 0.0004])
        c.line(line, [(-w - 0.001, y + k + 0.0008), (-w + 0.003, y + k - 0.0008)], [0.0006, 0.0018], 0.7)
        c.line(line, [(w + 0.001, y + k + 0.0008), (w - 0.003, y + k - 0.0008)], [0.0006, 0.0018], 0.7)
    c.line(shade, [(-w * 0.42, under - 0.0085), (0, under - 0.0098), (w * 0.42, under - 0.0085)], [0.0004, 0.0034, 0.0004], 0.75, 0.0010)


FACES = ("normal", "effort", "hurt", "closed")


def bend(points, inner, outer, middle=0.0, keep=1.0):
    """Raises the ends of a brow by these heights. keep: how much of its own slope and arch it keeps."""
    p = np.array(points, float)
    t = (p[:, 0] - p[0, 0]) / (p[-1, 0] - p[0, 0])
    p[:, 1] = p[:, 1].mean() + (p[:, 1] - p[:, 1].mean()) * keep + inner + (outer - inner) * t + middle * 4 * t * (1 - t)
    return p


def express(face, eyes, brows=None, mouth=None, blush=0.22):
    """The description of another expression, derived from the normal face."""
    eyes, brows, mouth = dict(eyes), dict(brows or {}), dict(mouth or {})
    wide, y = mouth.get("width", 0.044), mouth.get("y", 0.820)
    if face == "effort":
        eyes.update(shape="glare", height=eyes.get("height", 0.0165) * 1.05, r=eyes.get("r", 0.0098) * 0.86, fold=False)
        if brows:
            brows.update(points=bend(brows["points"], -0.0070, 0.0040), frown=1.0)
        mouth.update(kind="clench", width=wide * 1.36, height=0.024, y=y - 0.001)
        blush *= 1.3
    elif face == "hurt":
        eyes.update(shape="tight")
        if brows:
            brows.update(points=bend(brows["points"], 0.0135, -0.0100, 0.0020, keep=0.15), frown=0.8, pleat=True)
        mouth.update(kind="cry", width=wide * 1.34, height=0.043, y=y - 0.0035)
        blush *= 1.5
    elif face == "closed":
        eyes.update(shape="closed")
        if brows:
            brows.update(points=bend(brows["points"], 0.0010, -0.0010, 0.0020, keep=0.35), frown=0)
        mouth.update(kind="lips" if mouth.get("kind") == "lips" else "line", width=wide, corner=-0.0014)
        blush *= 0.8
    return {"eyes": eyes, "brows": brows or None, "mouth": mouth or None, "blush": blush}


def paint_face(path, skin, eyes, brows=None, mouth=None, extras=(), blush=0.22, nose=None, width=1024, faces=None):
    """Writes the picture with the four FACES side by side, each `width` pixels wide.

    nose: dict(y=tip height, width=...) places the shadows. faces: {face: {"eyes": .., "brows": .., "mouth": .., "blush": ..,
    "extras": more functions}}: changes to what express() makes of the normal face.
    """
    out = []
    for face in FACES:
        look = express(face, eyes, brows, mouth, blush)
        own = (faces or {}).get(face, {})
        for k, v in own.items():
            if k != "extras":
                look[k] = {**(look[k] or {}), **v} if isinstance(v, dict) else v
        out.append(one_face(skin, extras=[*extras, *own.get("extras", ())], nose=nose, width=width, **look))
    side_by_side(out, path)


def paint_brow(c, s, brows, skin):
    pts, widths, color = brows["points"], brows.get("width", [0.005, 0.011, 0.002]), brows.get("color", "#241f30")
    c.line(color, both(pts, s), widths, 1, 0.0002)
    if brows.get("hairs"):  # colour of single strands on a bushy brow
        p = curve(pts, 26)
        w = np.interp(np.linspace(0, 1, 26), np.linspace(0, 1, len(widths)), widths)
        for i in range(1, 24):
            q, r = p[i], p[min(i + 4, 25)]
            up = ((i * 7) % 5 - 2) / 5.0
            c.line(brows["hairs"] if i % 3 else mix(color, "#000000", 0.35), both([q + [0, up * w[i] * 0.8], r + [0, up * w[min(i + 4, 25)] * 0.9 + 0.0008]], s), [0.0003, 0.0013, 0.0002], 0.85)


def one_face(skin, eyes, brows=None, mouth=None, extras=(), blush=0.22, nose=None, width=1024):
    c = Label(skin, width)
    warm, dark = mix(skin, "#d04a30", 0.45), deep(skin, 0.42)
    nose = {"y": 0.846, "width": 0.017, **(nose or {})}
    y, w = nose["y"], nose["width"] / 2
    # Forehead and jaw fall off a little, cheeks and nose are warmer.
    c.paint(dark, [(-0.21, 0.745), (0.21, 0.745), (0.21, 0.772), (0.09, 0.780), (0.0, 0.777), (-0.09, 0.780), (-0.21, 0.772)], 0.55, 0.006)
    for s in (1, -1):
        c.paint(warm, both(oval((0.052, 0.858), 0.019, 0.011), s), blush, 0.007)
        c.paint(dark, both([(0.0035, 0.898), (0.0095, 0.894), (0.0100, 0.868), (w + 0.0050, y + 0.004), (w + 0.001, y - 0.001), (0.0060, 0.868)], s), 0.34, 0.0026)
    c.paint(warm, oval((0, y + 0.004), w * 1.1, 0.008), blush * 1.2, 0.004)
    c.paint(mix(skin, "#ffffff", 0.35), oval((0, y + 0.018), 0.0026, 0.016), 0.35, 0.0018)
    c.line(deep(skin, 0.62), [(-w, y + 0.0014), (-w * 0.38, y - 0.0016), (w * 0.38, y - 0.0016), (w, y + 0.0014)], [0.0008, 0.0026, 0.0026, 0.0008], 0.9, 0.0005)
    for f in extras:
        if getattr(f, "under", False):
            f(c)
    for s in (1, -1):
        paint_eye(c, s, eyes, skin)
        if brows:
            paint_brow(c, s, brows, skin)
            if brows.get("frown"):
                a = np.array(brows["points"][0])
                c.line(deep(skin, 0.6), both([(0.0042, a[1] + 0.016), (0.0066, a[1] + 0.007), (0.0060, a[1] + 0.001)], s), [0.0002, 0.0016, 0.0004], brows["frown"], 0.0003)
            if brows.get("pleat"):  # worry lines above the nose
                a = np.array(brows["points"][0])
                c.line(deep(skin, 0.55), both([(0.001, a[1] + 0.0125), (0.010, a[1] + 0.0135), (0.022, a[1] + 0.0100)], s), [0.0011, 0.0013, 0.0002], 0.6, 0.0003)
    if mouth:
        paint_mouth(c, mouth, skin)
    for f in extras:
        if not getattr(f, "under", False):
            f(c)
    return c.picture()


# ---------------------------------------------------------------- extras

def stubble(color, tone=0.30, count=2600, seed=3, moustache=True, line=None):
    """Short hairs on jaw, chin and upper lip over a darker tone. line: upper border as (u, y) points from the lip outwards."""
    edge = np.array(line or [(0.0, 0.8365), (0.022, 0.8350), (0.034, 0.8260), (0.046, 0.8240), (0.066, 0.8360), (0.096, 0.8560), (0.128, 0.8900)])

    def paint(c):
        rng = np.random.default_rng(seed)
        low = np.array([(0.13, 0.80), (0.09, 0.782), (0.045, 0.775), (0.0, 0.772)])
        for s in (1, -1):
            c.paint(mix(c.skin, color, 0.75), both(np.concatenate([edge, low]), s), tone, 0.0045)
        dark, pale = mix(color, "#000000", 0.15), mix(color, c.skin, 0.35)
        for _ in range(count):
            u = rng.uniform(-0.118, 0.118)
            top = np.interp(abs(u), edge[:, 0], edge[:, 1])
            y = rng.uniform(0.775, top)
            if abs(u) < 0.027 and 0.8135 < y < 0.8255 or abs(u) < 0.009 and 0.800 < y < 0.8255 or y > top - 0.003 * rng.uniform(0, 1.5):
                continue
            if not moustache and abs(u) < 0.03 and y > 0.82:
                continue
            ln, lean = rng.uniform(0.0022, 0.0042), u * 14 + rng.uniform(-0.35, 0.35)
            d = np.array([np.sin(lean * 0.5), -np.cos(lean * 0.5)]) * ln
            c.line(dark if rng.random() < 0.6 else pale, [(u, y), (u + d[0], y + d[1])], [0.0009, 0.0003], 0.8)

    paint.under = True
    return paint


def scar(points, width=0.0030, color="#b03a2c"):
    def paint(c):
        c.line(mix(c.skin, "#7a2a1a", 0.6), points, [0.0004, width * 1.5, 0.0004], 0.5, 0.0008)
        c.line(color, points, [0.0002, width, 0.0002], 0.95)
        p = np.array(points, float)
        c.line(mix(color, "#ffffff", 0.45), p + [0.0006, 0.0004], [0.0001, width * 0.3, 0.0001], 0.9)
    return paint


def hatch(center, count=4, size=0.007, gap=0.0042, color=None, both_sides=True):
    """Short parallel strokes on the cheek."""
    def paint(c):
        for s in (1, -1) if both_sides else (1,):
            for i in range(count):
                x = center[0] + (i - (count - 1) / 2) * gap
                c.line(color or mix(c.skin, "#8a2f1c", 0.75), both([(x + size * 0.45, center[1] + size * 0.4), (x - size * 0.45, center[1] - size * 0.4)], s), [0.0002, 0.0010, 0.0002], 0.75)
    return paint


def stripes(*lines, color="#c01818", width=0.010, sides=(1,)):
    """War paint: every line is a list of points."""
    def paint(c):
        for s in sides:
            for p in lines:
                c.line(color, both(p, s), [width * 0.5, width, width * 0.35], 0.92, 0.0003)
    return paint


def wrinkles(*lines, strength=0.6, width=0.0016):
    """Folds painted on both sides, for age: forehead, nose to mouth."""
    def paint(c):
        for s in (1, -1):
            for p in lines:
                c.line(deep(c.skin, 0.55), both(p, s), [0.0002, width, 0.0002], strength, 0.0004)
    paint.under = True
    return paint


def freckles(count=26, seed=2, spread=0.055, y=0.862, color=None, size=1.0):
    def paint(c):
        rng = np.random.default_rng(seed)
        for _ in range(count):
            p = np.array([rng.normal(0, spread * 0.6), rng.normal(y, 0.007)])
            c.paint(color or mix(c.skin, "#a0481c", 0.6), oval(p, 0.0011 * size, 0.0010 * size), 0.6)
    paint.under = True
    return paint


def patch(color, poly, strength=1.0, blur=0.0, mirrored=True):
    """Any coloured area: undercut hair at the temples, a mask, eye shadow."""
    def paint(c):
        for s in (1, -1) if mirrored else (1,):
            c.paint(color, both(poly, s), strength, blur)
    paint.under = True
    return paint
