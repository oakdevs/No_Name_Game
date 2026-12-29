"""Drawing helpers for the painted face pictures. Coordinates are metres on the model, so paint and shape stay in step."""
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter


def curve(points, n=60):
    """Smooth line through the points."""
    P = np.asarray(points, float)
    k = len(P) - 1
    x = np.linspace(0, k, n)
    i = np.minimum(x.astype(int), k - 1)
    f = (x - i)[:, None]
    a, b, c, d = P[np.maximum(i - 1, 0)], P[i], P[i + 1], P[np.minimum(i + 2, k)]
    return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)


def stroke(points, widths):
    """Tapered line as a polygon."""
    c = curve(points)
    w = np.interp(np.linspace(0, 1, len(c)), np.linspace(0, 1, len(widths)), widths)[:, None] / 2
    t = np.gradient(c, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    n = np.stack([-t[:, 1], t[:, 0]], 1)
    return np.concatenate([c + n * w, (c - n * w)[::-1]])


def both(p, s):
    """Points on the other half of the face for s = -1."""
    p = np.asarray(p, float).copy()
    p[..., 0] *= s
    return p


def cut(a, b):
    return ImageChops.multiply(a, b)


class Canvas:
    def __init__(self, lo, hi, skin, size=1024, over=3):
        self.lo, self.hi, self.skin, self.size, self.n = lo, hi, skin, size, size * over
        self.img = Image.new("RGB", (self.n, self.n), skin)

    def mask(self, poly, blur=0.0):
        p = np.asarray(poly, float)
        q = np.stack([(p[..., 0] - self.lo[0]) / (self.hi[0] - self.lo[0]) * self.n, (self.hi[1] - p[..., 1]) / (self.hi[1] - self.lo[1]) * self.n], -1)
        m = Image.new("L", (self.n, self.n), 0)
        ImageDraw.Draw(m).polygon([tuple(k) for k in q], fill=255)
        return m.filter(ImageFilter.GaussianBlur(blur / (self.hi[0] - self.lo[0]) * self.n)) if blur else m

    def oval(self, c, rx, ry, blur=0.0, lean=0.0):
        a = np.linspace(0, 2 * np.pi, 80)
        x, y = np.cos(a) * rx, np.sin(a) * ry
        return self.mask(np.stack([c[0] + x + y * lean, c[1] + y], 1), blur)

    def paint(self, colour, m, strength=1.0):
        self.img.paste(Image.new("RGB", (self.n, self.n), colour), (0, 0), m if strength >= 1 else m.point(lambda v: int(v * strength)))

    def save(self, path):
        """The outermost pixels are plain skin: whatever does not face the front points there."""
        img = self.img.resize((self.size, self.size), Image.LANCZOS)
        ImageDraw.Draw(img).rectangle([0, 0, self.size - 1, self.size - 1], outline=self.skin, width=6)
        img.save(path)
        print(path)
