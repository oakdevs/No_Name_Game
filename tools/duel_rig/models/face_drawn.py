"""The face picture taken straight from the drawn sheet with the four expressions (drawn/faces_<id>.png).

    drawn_face(H, "maren_face.png", "faces_maren.png", marks=(214, 387.5, 514), outline=OUTLINE, hide=[...])

The sheet holds the same head four times side by side: normal, effort, hurt, closed. marks: pixel column of the middle of the
face, pixel row of the pupils and of the lowest point of the chin, all in the first head. These two rows land on EYE and CHIN of
the head's space, and every pixel of the drawing on the spot of the skin that lies behind it when one looks at the head from the
front. So eyes, brows, nose and mouth sit where they were drawn, whatever the shape of the head.

Hair and jewellery at the forehead and along the edge of the face are recognised by their colour and replaced by the skin around
them; `hide` adds polygons (x to the fighter's left, height) for strands further inside, roomy, with their shadow. A hidden spot
takes the other half of the face if that one is free; `mirror` are polygons that always do, for a brow that is half covered.
Shape and paint should agree: give lady() the same outline.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import face

EYE, CHIN = 0.879, 0.776
FINE = 0.0004  # metres per pixel while working


def _rgb(c):
    return np.array(face.rgb(c), float) / 255


def gaussian(a, q):
    """Soft copy of the first two axes, q pixels wide."""
    r = int(q * 3 + 1)
    k = np.exp(-np.linspace(-r, r, 2 * r + 1) ** 2 / (2 * q * q))
    k /= k.sum()
    for ax in (0, 1):
        n = a.shape[ax]
        pad = [(r, r) if i == ax else (0, 0) for i in range(a.ndim)]
        b = np.pad(a, pad, mode="edge")
        size = n + 2 * r
        f = np.fft.irfft(np.fft.rfft(b, size, axis=ax) * np.fft.rfft(k, size).reshape([-1 if i == ax else 1 for i in range(a.ndim)]), size, axis=ax)
        a = np.take(f, range(2 * r, 2 * r + n), axis=ax)
    return a


def shrink(m, n):
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(2 * n + 1))) > 127


def pick(a, row, col):
    """Values of a picture between its pixels."""
    row, col = np.clip(row, 0, a.shape[0] - 1.001), np.clip(col, 0, a.shape[1] - 1.001)
    i, j = row.astype(int), col.astype(int)
    u, v = row - i, col - j
    if a.ndim > 2:
        u, v = u[..., None], v[..., None]
    return (a[i, j] * (1 - v) + a[i, j + 1] * v) * (1 - u) + (a[i + 1, j] * (1 - v) + a[i + 1, j + 1] * v) * u


def _shift(a, b, reach=8):
    """How far picture b is moved against a (upper half of the head, where nothing changes with the expression)."""
    a, b = (np.asarray(q.convert("L"), float) for q in (a, b))
    best, way = None, (0, 0)
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            e = np.abs(a[reach:-reach:2, reach:-reach:2] - b[reach + dy:b.shape[0] - reach + dy:2, reach + dx:b.shape[1] - reach + dx:2]).mean()
            if best is None or e < best:
                best, way = e, (dx, dy)
    return way


def drawn_face(H, path, sheet, marks, outline, skin=None, hide=(), mirror=(), flat=0.8, gain=1.0, warm=1.06, crisp=0.35, hold=0.62, rose=0.42, width=1024, only=None, keep=(), spread=(), own=(), rows=141, cheek=(0.040, 0.848)):
    """outline: (height, half width) of the drawn face. skin: plain colour of neck, ears and hands, by default that of the drawn cheeks.
    flat: how much of the drawn shading is taken out, because the duel lights the head as well. gain, warm: brighter, more colourful.
    rose: blush on cheeks and nose. hold: 0 looks right only from the front, 1 is wrapped round the head like a label.
    hide, only, mirror: polygons for all four faces; only={"hurt": [...]} more for one of them; mirror={"hurt": [...]} for that one alone.
    keep: polygons with more to take over from the drawing (scar, burn, deep folds), also at the edge of the face.
    spread: (side 1 or -1, lower height, upper height, metres): such a mark goes on round the edge of the face for so many metres.
    hide may also be a dict: {"normal": [...], "hurt": [...]}; a face without a list of its own takes that of "normal".
    own: polygons of what only one half has, such as a beauty mark; the other half does not borrow it.
    rows: heights at which the head is measured; more of them where thick brows overhang, or their edge turns to steps.
    cheek: where the plain skin is read, (x, height); elsewhere for a face with paint or a mask over the cheeks."""
    here = os.path.dirname(os.path.abspath(__file__))
    img = Image.open(os.path.join(here, "drawn", sheet)).convert("RGB")
    cell = img.width // 4
    cx, ey, cy = marks
    s = (EYE - CHIN) / (cy - ey)
    # Work on a grid of the front view.
    X = np.arange(-0.100, 0.1001, FINE)
    Y = np.arange(0.965, 0.7599, -FINE)
    gx, gy = np.meshgrid(X, Y)
    out_y, out_w = np.array(sorted(outline)).T
    inside = np.abs(gx) < np.interp(gy, out_y, out_w, left=0) - 0.0030 + 0.0065 * ((gy > 0.872) & (gy < 0.899))

    def area(poly):
        m = Image.new("L", (len(X), len(Y)), 0)
        ImageDraw.Draw(m).polygon([((x - X[0]) / FINE, (Y[0] - y) / FINE) for x, y in poly], fill=255)
        return np.asarray(m) > 127

    edge = np.interp(gy, out_y, out_w, left=0)
    # Only here may the colour decide; eyes, brows and mouth lie further inside.
    doubt = (gy > 0.9290) | ((np.abs(gx) > edge - 0.0035) & ((gy < 0.872) | (gy > 0.899))) | ((np.abs(gx) > edge - 0.010) & ((gy < 0.866) | (gy > 0.897)))
    # The parts of the drawing that are taken over: eyes with brows, nose, mouth with chin, the freckled band below the eyes.
    marks_ = np.zeros(gx.shape)
    for x, y, rx, ry in ((0.040, 0.895, 0.040, 0.034), (0.0, 0.860, 0.024, 0.040), (0.0, 0.8150, 0.040, 0.030), (0.026, 0.858, 0.036, 0.020)):
        d = np.sqrt(((np.abs(gx) - x) / rx) ** 2 + ((gy - y) / ry) ** 2)
        marks_ = 1 - (1 - marks_) * (1 - np.clip((1.10 - d) / 0.35, 0, 1))
    marks_ = marks_ * np.clip((edge - 0.004 - np.abs(gx)) / 0.012, 0, 1)
    for poly in keep:
        m = area(poly)
        doubt &= ~m
        marks_ = np.maximum(marks_, gaussian(m.astype(float), 4.0))
    first = img.crop((0, 0, cell, int(ey)))
    fronts = []
    base = None
    for i, name in enumerate(face.FACES):
        one = img.crop((i * cell, 0, (i + 1) * cell, img.height))
        dx, dy = _shift(first, one.crop((0, 0, cell, int(ey)))) if i else (0, 0)
        k = FINE / s
        c = one.transform((len(X), len(Y)), Image.AFFINE, (k, 0, cx + dx + X[0] / s, 0, k, ey + dy - (Y[0] - EYE) / s), Image.BICUBIC)
        c = np.asarray(c, float) / 255
        if crisp:
            c = (c + crisp * (c - gaussian(c, 2.2))).clip(0, 1)
        if base is None:
            near = (np.abs(np.abs(gx) - cheek[0]) < 0.012) & (np.abs(gy - cheek[1]) < 0.010)
            base = np.median(c[near], 0)
        r = np.log(np.maximum(c, 0.02) / base)
        lum = r.mean(-1)
        tone = np.abs(r - lum[..., None]).max(-1)
        skin_ = (tone < 0.20) & (lum > -0.55) & (lum < 0.30)
        lone = np.zeros(gx.shape, bool)
        for poly in own:
            lone |= area(poly)
        gone, other = np.zeros(gx.shape, bool), np.zeros(gx.shape, bool)
        for poly in (*(hide.get(name, hide["normal"]) if isinstance(hide, dict) else hide), *((only or {}).get(name, ()))):
            gone |= area(poly)
        for poly in mirror.get(name, ()) if isinstance(mirror, dict) else mirror:
            other |= area(poly)
        good = (skin_ | ~doubt) & inside & ~gone
        good = shrink(good, 3)
        w0 = gaussian(shrink(good & ~other, 4).astype(float), 3.0)
        # The other half helps out where this one is covered.
        swap, m = c[:, ::-1], (good & ~lone)[:, ::-1]
        w1 = gaussian(shrink(m, 4).astype(float), 3.0) * (1 - w0)
        rest = 1 - w0 - w1
        # Skin without features, blurred, for everything that is hidden on both sides.
        plain = (good & (tone < 0.12) & (np.abs(lum) < 0.22)).astype(float)
        plain = plain + plain[:, ::-1]
        q = 0.010 / FINE
        pair = (c * good[..., None] + swap * m[..., None]) / np.maximum(good.astype(float) + m, 1)[..., None]
        soft = (gaussian(pair * plain[..., None], q) + 0.02 * base) / (gaussian(plain, q) + 0.02)[..., None]
        # Clean skin everywhere but at eyes, brows, nose and mouth: the duel has a light of its own.
        have = np.clip(w0 + w1, 0, 1) * marks_
        shown = np.where(rest[..., None] < 0.98, (c * w0[..., None] + swap * w1[..., None]) / np.maximum(1 - rest, 0.02)[..., None], base)
        ink = np.clip((-0.50 - np.log(np.maximum(shown, 0.02) / base).mean(-1)) / 0.35, 0, 1) * np.clip((edge + 0.0005 - np.abs(gx)) / 0.002, 0, 1) * (gy > 0.86) * (gy < 0.93)
        have = np.maximum(have, ink * np.clip(w0 + w1, 0, 1))
        shown = shown * (base / np.maximum(soft, 0.05)) ** flat
        blush_ = 1 - rose * (np.exp(-(((np.abs(gx) - 0.046) / 0.017) ** 2 + ((gy - 0.852) / 0.013) ** 2)) + 0.6 * np.exp(-((gx / 0.009) ** 2 + ((gy - 0.845) / 0.008) ** 2)))[..., None] * np.array([0.02, 0.26, 0.26])
        fronts.append((base + (shown - base) * have[..., None]) * blush_)
    base = base if skin is None else _rgb(skin)
    # Onto the label: from every spot of the picture to the skin behind it.
    h = int(round((face.HI - face.LO) * width / (2 * face.U)))
    # Where the head turns away the drawing goes on along the skin instead of being pulled out over the side.
    u, y = np.linspace(-face.U, face.U, 421), np.linspace(face.HI, face.LO, rows)
    uu, yy = np.meshgrid(u, y)
    turn = np.clip(uu / face.AROUND, -np.pi / 2, np.pi / 2)
    p, _ = H.ring(yy, turn)
    step = np.diff(p, axis=1)
    way = np.linalg.norm(step[..., [0, 2]], axis=-1)
    flatten = np.cumsum(np.maximum(step[..., 0], way * hold * (np.abs(uu[:, 1:]) > 0.03)), 1)
    flatten = np.concatenate([np.zeros((len(y), 1)), flatten], 1)
    p[..., 0] = flatten - flatten[:, [210]] + p[:, [210], 0]
    zoom = [np.linspace(0, len(y) - 1, h)[:, None] + np.zeros((1, width)), np.zeros((h, 1)) + np.linspace(0, len(u) - 1, width)[None]]
    px, py = (pick(p[..., k], *zoom) for k in (0, 1))
    for way_, y0, y1, reach in spread:
        rim_ = np.interp(py, out_y, out_w) - 0.0075
        over = px * way_ - rim_
        px = np.where((py > y0) & (py < y1) & (over > 0) & (over < reach), way_ * (rim_ - over * 0.35), px)
    side = np.abs(pick(turn, *zoom))
    fade = np.clip((1.50 - side) / 0.30, 0, 1)
    done = []
    for c in fronts:
        spot = [(Y[0] - py) / FINE, (px - X[0]) / FINE]
        c = pick(c, *spot)
        c = c * fade[..., None] + base * (1 - fade[..., None])
        grey = c.mean(-1, keepdims=True)
        c = ((grey + (c - grey) * warm) * gain).clip(0, 1)
        q = Image.fromarray((c * 255).astype(np.uint8))
        ImageDraw.Draw(q).rectangle([0, 0, 16, 16], fill=tuple(int(v) for v in ((base.mean() + (base - base.mean()) * warm) * gain).clip(0, 1) * 255))
        done.append(q)
    face.side_by_side(done, H.F.picture(path))
    return base
