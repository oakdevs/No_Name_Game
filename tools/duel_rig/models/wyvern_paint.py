"""Pictures of the wyverns (wyvern.py): the hide with its scales, belly plates and wing skin, and the four faces.

The hide is one picture for the whole body. Upper half: neck, trunk and tail unrolled, from the skull (left) to the tip of the
tail (right), the belly on the upper edge, the ridge of the back on the lower one; both sides of the animal share it. Lower half: hind leg
(from top to toes, the outside in the middle) and the skin of the wing.
The faces are the drawn head from the side (drawn/head_wyvern.png), tinted for each animal.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from beast import SWATCH, SWATCHES, paint_swatches
from face_drawn import gaussian
from kit import smoothstep
from paint import curve, stroke

HERE = os.path.dirname(os.path.abspath(__file__))
SPINE, HIND, SKIN = (0.0, 0.0, 1.0, 0.49), (0.25, 0.51, 0.48, 1.0), (0.50, 0.51, 1.0, 1.0)
LEAF = (0.2330, 0.52, 0.2470, 0.56)  # one single scale, for the raised ones
TAIL = 0.60  # from here on the scales are bigger for the thickness of the body
BELLY = 62.0  # degrees from the middle of the belly to the first scales


def rgb(c):
    return np.array([int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)], float) if isinstance(c, str) else np.asarray(c, float)


def mix(a, b, t):
    return rgb(a) * (1 - t) + rgb(b) * t


def _t(c):
    return tuple(int(np.clip(q, 0, 255)) for q in c)


class Sheet:
    def __init__(self, size, colors, over=2, seed=4):
        self.n, self.c, self.rng, self.over = size * over, colors, np.random.default_rng(seed), over
        self.img = Image.new("RGB", (self.n, self.n), _t(rgb(colors["scale"])))
        self.d = ImageDraw.Draw(self.img)

    def px(self, rect, p):
        p = np.asarray(p, float)
        return [((rect[0] + (rect[2] - rect[0]) * u) * self.n, (rect[1] + (rect[3] - rect[1]) * v) * self.n) for u, v in p]

    def scale(self, rect, c, way, side, tone=0.0):
        """One pointed scale. c: middle of its root, way: to its tip, side: half its width, all in the field `rect`."""
        c, way, side = (np.asarray(q, float) for q in (c, way, side))
        half = [(0.0, 0.80), (0.22, 1.0), (0.50, 0.90), (0.76, 0.52), (1.0, 0.0)]

        def leaf(k, t0=0.0, t1=1.0, shift=0.0, only=0):
            a = [c + way * (t0 + (t1 - t0) * t) + side * (w * k + shift) for t, w in half] if only >= 0 else [c + way * (t0 + (t1 - t0) * t) + side * 0 for t, w in half]
            b = [c + way * (t0 + (t1 - t0) * t) - side * (w * k - shift) for t, w in half] if only <= 0 else [c + way * (t0 + (t1 - t0) * t) for t, w in half]
            return self.px(rect, a + b[::-1])
        s, dark, light = self.c["scale"], self.c["dark"], self.c["light"]
        j = tone + self.rng.uniform(-0.07, 0.07)
        body = mix(s, light if j > 0 else dark, abs(j))
        self.d.polygon(leaf(1.12, -0.02, 1.07), fill=_t(mix(dark, s, 0.16)))
        self.d.polygon(leaf(1.0), fill=_t(mix(body, dark, 0.34)))
        self.d.polygon(leaf(0.84, 0.03, 0.92), fill=_t(body))
        self.d.polygon(leaf(0.74, 0.14, 0.86, only=1), fill=_t(mix(body, light, 0.42)))
        self.d.polygon(leaf(0.44, 0.24, 0.72, only=1), fill=_t(mix(body, light, 0.72)))

    def rows(self, rect, stations, count, a0, a1, length=1.75, closed=False, tone=None):
        """Overlapping scales. stations: places along the limb (0..1); count: scales across; the last rows are painted first."""
        st = list(stations)
        for i in range(len(st) - 2, -1, -1):
            step = st[i + 1] - st[i]
            w = (a1 - a0) / count
            for k in range(count + 1):
                a = a0 + (k + (0.5 if i % 2 else 0.0)) * w
                if a > a1 + w * 0.51:
                    continue
                self.leafed(rect, st[i], step * length, a, w * 0.56, tone(st[i], a) if tone else 0.0)

    def leafed(self, rect, s, ln, a, w, tone):
        if rect is SPINE:
            self.scale(rect, (s, a), (ln, 0), (0, w), tone)
        else:
            self.scale(rect, (a, s), (0, ln), (w, 0), tone)

    def save(self, path):
        n = self.n // self.over
        self.img.filter(ImageFilter.GaussianBlur(self.over * 0.35)).resize((n, n), Image.LANCZOS).save(path, optimize=True)
        print(path)


def hide(path, colors, radius, leg, wing, size=2048):
    """colors: scale, dark, light, belly, belly_dark, skin, skin_dark, skin_light. radius(s): thickness of the body along the spine as a share of
    its length. leg: thickness of a leg as a share of its length. wing: function (points in the wing's field 0..1) of rays, see below."""
    S = Sheet(size, colors)
    b0 = BELLY / 180
    # Rows get narrower with the body.
    st, s = [-0.01], -0.01
    while s < 1.02:
        s += max((0.42 if s < TAIL else 0.66) * radius(np.clip(s, 0, 1)), 0.0070)
        st.append(s)
    cut = next(i for i, s in enumerate(st) if s >= TAIL)
    S.rows(SPINE, st[cut - 1:], 4, b0 + 0.03, 1.0, 1.9, tone=lambda s, a: 0.25 * (a - 0.62))
    S.rows(SPINE, st[:cut + 1], 6, b0 + 0.03, 1.0, 1.9, tone=lambda s, a: 0.25 * (a - 0.62))
    # Belly plates, each with a lit upper edge and a shadow below, bent to a V.
    x0, y0 = 0.0, 0.0
    plates, s = [], -0.01
    while s < 1.0:
        plates.append(s)
        s += max(0.52 * radius(np.clip(s, 0, 1)), 0.0110)
    plates.append(1.02)
    v = np.linspace(0, 1, 12)
    edge = b0 * (1.0 + 0.0 * v)
    for i in range(len(plates) - 2, -1, -1):
        a, b = plates[i], plates[i + 1]
        w = b - a
        bend = lambda q, k: q + w * 0.62 * (1 - v) ** 1.3 * k
        for lo, hi, c in ((a - w, b + w * 0.10, mix(colors["belly_dark"], "#2a1a10", 0.25)), (a - w, b, colors["belly"]), (a - w, a + w * 0.42, mix(colors["belly"], colors["belly_dark"], 0.55)), (a + w * 0.72, b - w * 0.10, mix(colors["belly"], "#ffffff", 0.16))):
            pts = np.concatenate([np.stack([bend(lo, 1), v * b0], 1), np.stack([bend(hi, 1), v * b0], 1)[::-1]])
            S.d.polygon(S.px(SPINE, pts), fill=_t(rgb(c)))
    # The first scales reach over the plates.
    for i in range(len(st) - 2, -1, -1):
        S.leafed(SPINE, st[i], (st[i + 1] - st[i]) * 1.9, b0 + 0.012, 0.042, -0.05)
    S.rows(HIND, np.arange(-0.04, 1.06, 0.74 * leg), 7, 0.0, 1.0, 1.65, tone=lambda s, a: 0.25 * (1 - abs(2 * a - 1)) - 0.15 * s)
    x0, y0, x1, y1 = (q * S.n for q in LEAF)
    S.d.rectangle([x0 - 6, y0 - 6, x1 + 6, y1 + 6], fill=_t(mix(colors["dark"], colors["scale"], 0.25)))
    S.scale(LEAF, (0.5, -0.02), (0, 1.00), (0.485, 0))
    # Skin of the wing: soft folds that run out from the wrist.
    n = S.n
    x = (np.arange(int(n * SKIN[0]), n) / n - SKIN[0]) / (SKIN[2] - SKIN[0])
    y = (np.arange(int(n * SKIN[1]), n) / n - SKIN[1]) / (SKIN[3] - SKIN[1])
    gx, gy = np.meshgrid(x[::2], y[::2])
    shade, light = wing(gx, gy)
    c = rgb(colors["skin"]) * np.ones(gx.shape + (1,))
    c = c + (rgb(colors["skin_dark"]) - c) * np.clip(shade, 0, 1)[..., None]
    c = c + (rgb(colors["skin_light"]) - c) * np.clip(light, 0, 1)[..., None]
    im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((len(x), len(y)), Image.BILINEAR)
    S.img.paste(im, (int(n * SKIN[0]), int(n * SKIN[1])))
    S.save(path)


# ---------------------------------------------------------------- the four faces

PX = 0.001325  # metres per pixel of the drawn head
EYE_PX, EYE = (630, 211), np.array([0.5930, 0.9550])  # pixel of the eye; its place (z, y) on the model


def tint(img, colors):
    """Turns the green and the cream of the drawing into other colours, light and shadow stay."""
    a = np.asarray(img, float)
    if "head_scale" not in colors:
        return a
    lum = a @ [0.30, 0.59, 0.11]
    green = smoothstep(4, 34, a[..., 1] - a[..., 0])[..., None]
    k = lum[..., None] / 136.0
    g = rgb(colors["head_scale"]) * k + (255 - rgb(colors["head_scale"])) * np.clip(k - 1.25, 0, 1) * 0.35
    b = rgb(colors["head_belly"]) * lum[..., None] / 204.0
    return np.clip(g * green + b * (1 - green), 0, 255)


def faces(path, colors, swatches, lo, hi, size=1024):
    """lo, hi: (z, y) corners of the picture on the model."""
    src = Image.open(os.path.join(HERE, "drawn", "head_wyvern.png")).convert("RGB")
    span = hi - lo
    H = int(size * span[1] / span[0])
    z = lo[0] + (np.arange(size) + 0.5) / size * span[0]
    y = hi[1] - (np.arange(H) + 0.5) / H * span[1]
    gz, gy = np.meshgrid(z, y)
    col, row = EYE_PX[0] - (gz - EYE[0]) / PX, EYE_PX[1] - (gy - EYE[1]) / PX
    img = np.asarray(src, float)
    i, j = np.clip(row, 0, img.shape[0] - 1.01), np.clip(col, 0, img.shape[1] - 1.01)
    i0, j0 = i.astype(int), j.astype(int)
    u, v = (i - i0)[..., None], (j - j0)[..., None]
    a = (img[i0, j0] * (1 - v) + img[i0, j0 + 1] * v) * (1 - u) + (img[i0 + 1, j0] * (1 - v) + img[i0 + 1, j0 + 1] * v) * u
    # What is not skin (background, horns, spikes, neck) takes the colour of the skin around it.
    lum = a.mean(-1)
    green = (a[..., 1] - a[..., 0] > 14) & (a[..., 1] - a[..., 2] > 20)
    cream = (a[..., 0] - a[..., 2] > 45) & (lum > 120) & (row > 228) & (col < 712)
    eye = np.hypot((col - 630) / 22, (row - 211) / 15) < 1
    dark = (lum < 75) & (col < 735) & (col > 512)
    good = (green | cream | eye | dark) & (col < 742)
    m = Image.fromarray((good * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MinFilter(15))
    jaw_ = cream & (np.asarray(Image.fromarray((good * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(5))) > 127)
    good = (np.asarray(m) > 127) | eye | jaw_
    fill, known = a * good[..., None], good.astype(float)
    out_, have = fill.copy(), known.copy()
    for q in (3, 8, 20, 50, 120):
        w = gaussian(known, q)
        near = gaussian(fill, q) / np.maximum(w, 1e-6)[..., None]
        take = np.clip(w / 0.08, 0, 1) * (1 - have)
        out_, have = out_ + near * take[..., None], have + take
    a = out_ / np.maximum(have, 1e-6)[..., None]
    clear = a
    a = tint(a, colors)
    e = np.clip((1.12 - np.hypot((col - 630) / 18, (row - 212) / 12)) / 0.18, 0, 1)[..., None]  # the eyes stay amber
    a = a * (1 - e) + clear * e
    out = []
    for face in ("normal", "effort", "hurt", "closed"):
        im = Image.fromarray(a.astype(np.uint8)).resize((size * 2, H * 2), Image.BICUBIC)
        d = ImageDraw.Draw(im)
        q = lambda pts: [((p[0] - lo[0]) / span[0] * size * 2, (hi[1] - p[1]) / span[1] * H * 2) for p in np.asarray(pts, float)]
        E = lambda x, y_: EYE + np.array([-x, -y_]) * PX  # pixels of the drawing from the eye
        skin = _t(mix(colors.get("head_scale", colors["scale"]), colors["dark"], 0.10))
        low, lid = _t(mix(colors["dark"], "#0c0a08", 0.55)), _t(mix(colors.get("head_scale", colors["scale"]), colors["light"], 0.45))
        if face == "effort":  # the brow comes down
            d.polygon(q([E(-27, -9), E(-6, -1), E(16, -11), E(24, -24), E(-10, -20)]), fill=lid)
            d.polygon(q(stroke([E(-26, -4), E(-6, 1), E(18, -10)], [0.002, 0.0058, 0.002])), fill=low)
        elif face in ("hurt", "closed"):
            a_ = np.linspace(0, 2 * np.pi, 40)
            d.polygon(q([E(-1 + 25 * np.cos(t), 1 + 17 * np.sin(t)) for t in a_]), fill=skin)
            d.polygon(q([E(-2 + 21 * np.cos(t), -4 + 11 * np.sin(t)) for t in a_]), fill=lid)
            sag = 9 if face == "closed" else -5
            d.polygon(q(stroke([E(-24, 2), E(-10, 3 + sag * 0.8), E(6, 3 + sag), E(21, 0)], [0.002, 0.0062, 0.0062, 0.002])), fill=low)
            if face == "hurt":
                for dy in (-9, 11):
                    d.polygon(q(stroke([E(-21, 1 + dy * 0.9), E(-6, dy * 0.75 - 3), E(12, dy)], [0.0008, 0.0036, 0.0008])), fill=low)
        out.append(np.array(im.resize((size, H), Image.LANCZOS)))
    pic = np.concatenate(out, 1)
    paint_swatches(pic, swatches, 4)
    Image.fromarray(pic).save(path, optimize=True)
    print(path, pic.shape)
