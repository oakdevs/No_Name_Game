"""Torgal's hyena: big ears, dark muzzle, brown mane that stands up, chevron stripes, heavy paws. Stands beside him, carries nobody.

    <blender python> tools/duel_rig/models/hyena.py -- /tmp/hyena.npz
    python tools/duel_rig/build_mounts.py hyena --detail=/tmp/hyena.npz

Metres, +Y up, looks to +Z, z = 0 between the paws. 0.61 to the ears, 0.38 at the withers, 0.34 from nose to tail root. The joints have
the names of horse.py, so what bends a horse's legs, neck, mane, tail, ears and jaw finds the same bones here.
The stripes are traced from the drawn side view (torgal_hyena_sheet.png), eyes and forehead from the drawn front view.
hyena_guard.json holds the guard stance: degrees about X, Y, Z for every bone that turns, and how far the body moves from its rest.
"""
from PIL import Image, ImageDraw, ImageFilter

from beast import *  # noqa: F401,F403
from beast import Beast, SWATCH, SWATCHES
from hair_paint import ribbons

PX = 0.00092  # metres for one pixel of the drawn sheet
MID, SOLE = 790.0, 830.0  # column of z = 0 and row of the ground in the side view
FRONT = 233.5  # column of the nose in the front view, which is drawn a little larger
ZOOM = 0.955


def at(x, px, py):
    """Point from the side view."""
    return v3(x, (SOLE - py) * PX, (MID - px) * PX)


def seen(p):
    """(column, row) in the side view and in the left half of the front view."""
    sx, sy = MID - p[..., 2] / PX, SOLE - p[..., 1] / PX
    return (sx, sy), (FRONT - np.abs(p[..., 0]) / PX / ZOOM, 186 + (sy - 171) / ZOOM)


JOINTS = [
    ("root", None, (0, 0, 0)),
    ("body", "root", (0, 0.300, -0.020)),
    ("chest", "body", (0, 0.312, 0.070)),
    ("neck_0", "chest", (0, 0.360, 0.100)), ("neck_1", "neck_0", (0, 0.408, 0.132)),
    ("head", "neck_1", (0, 0.446, 0.168)),
    ("jaw", "head", (0, 0.402, 0.222)), ("bite", "head", (0, 0.384, 0.300)), ("ear_l", "head", (0.066, 0.478, 0.166)),
    ("hips", "body", (0, 0.312, -0.105)),
    ("tail_0", "hips", (0, 0.356, -0.160)), ("tail_1", "tail_0", (0, 0.318, -0.212)), ("tail_2", "tail_1", (0, 0.232, -0.238)), ("tail_3", "tail_2", (0, 0.150, -0.238)),
    ("mane_0", "chest", (0, 0.402, -0.005)), ("mane_1", "neck_0", (0, 0.450, 0.060)), ("mane_2", "neck_1", (0, 0.500, 0.110)), ("mane_3", "head", (0, 0.520, 0.190)),
    ("fscap_l", "chest", (0.066, 0.345, 0.095)), ("fhum_l", "fscap_l", (0.070, 0.258, 0.128)), ("farm_l", "fhum_l", (0.071, 0.196, 0.084)),
    ("fcan_l", "farm_l", (0.070, 0.104, 0.099)), ("fpas_l", "fcan_l", (0.070, 0.052, 0.104)), ("fhoof_l", "fpas_l", (0.070, 0.022, 0.142)),
    ("hfem_l", "hips", (0.070, 0.300, -0.136)), ("hshin_l", "hfem_l", (0.078, 0.190, -0.106)), ("hcan_l", "hshin_l", (0.072, 0.128, -0.178)),
    ("hpas_l", "hcan_l", (0.070, 0.052, -0.168)), ("hhoof_l", "hpas_l", (0.070, 0.022, -0.128)),
]
TAN, BROWN = "#dba268", "#54302a"
PLAIN = [TAN, BROWN, "#2b2a2e", "#8a5230", "#5a3021", "#7d2f2c", "#f2ead6", "#c98f57"]  # coat, stripes, nose, inner ear, its depth, gums, teeth, belly


# ---------------------------------------------------------------- shape

def trunk(p):
    d = ball(p, at(0, 690, 500), (0.078, 0.104, 0.092))
    d = join(d, ball(p, at(0, 628, 518), (0.058, 0.084, 0.052)), 0.045)
    d = join(d, chain(p, [at(0, 735, 508), at(0, 805, 512), at(0, 880, 510)], [0.099, 0.090, 0.083], 0.03), 0.04)
    d = join(d, chain(p, [at(0, 745, 432), at(0, 850, 446)], [0.032, 0.030]), 0.05)
    return join(d, ball(p, at(0, 945, 500), (0.088, 0.071, 0.060)), 0.05)


def neck(p):
    return chain(p * [1.14, 1, 1], [at(0, 712, 445), at(0, 665, 405), at(0, 618, 356)], [0.090, 0.080, 0.071], 0.03)


def skull(p):
    m = mirror(p)
    d = ball(m, at(0, 566, 330), (0.080, 0.066, 0.064))
    d = join(d, ball(m, at(0.050, 592, 372), (0.043, 0.047, 0.046)), 0.022)  # cheek
    d = join(d, chain(m, [at(0.062, 612, 372), at(0.078, 634, 380)], [0.028, 0.010]), 0.020)  # tuft of the cheek
    # Upper jaw: broad, flat bridge.
    q = m * [0.80, 1, 1]
    d = join(d, chain(q, [at(0, 535, 366), at(0, 492, 376), at(0, 458, 389)], [0.050, 0.0385, 0.0300], 0.012), 0.024)
    d = join(d, chain(m, [at(0.020, 487, 336), at(0.052, 512, 316), at(0.070, 540, 312)], [0.011, 0.012, 0.009]), 0.014)  # brow
    return carve(d, ball(m, at(0.052, 503, 350), (0.018, 0.014, 0.012)), 0.012)


def under(p):  # lower jaw
    q = p * [0.80, 1, 1]
    return chain(q, [at(0, 560, 392), at(0, 520, 408), at(0, 478, 416)], [0.034, 0.0265, 0.0190], 0.008)


LIP = np.array([(426, 424), (444, 419), (456, 417), (480, 416.5), (505, 409), (522, 408)], float)
LIP_Z, LIP_Y = (MID - LIP[::-1, 0]) * PX, (SOLE - LIP[::-1, 1]) * PX
CORNER = LIP_Z[0]
SHUT = 0.0034  # so far the lower jaw is lifted after it has been cut off


def closed(p):
    return join(skull(p), under(p), 0.010)


def slit(p):
    """The mouth goes right through, so the jaw can open."""
    y = np.interp(p[..., 2], LIP_Z, LIP_Y)
    return np.maximum(np.abs(p[..., 1] - y) - 0.0017, CORNER - p[..., 2])


def head(p):
    return np.maximum(closed(p), -slit(p))


def foreleg(p):
    d = ball(turned(p, at(0.068, 686, 515), rot((1, 0, 0), -10)), at(0.068, 686, 515), (0.047, 0.088, 0.060))
    d = join(d, chain(p, [at(0.071, 690, 590), at(0.071, 692, 640), at(0.070, 687, 700), at(0.070, 682, 750)], [0.043, 0.038, 0.0300, 0.0290], 0.015), 0.030)
    return join(d, bone(p, at(0.070, 678, 770), at(0.070, 668, 790), 0.034, 0.036), 0.016)


def hindleg(p):
    d = ball(turned(p, at(0.070, 942, 545), rot((1, 0, 0), 8)), at(0.070, 942, 545), (0.047, 0.098, 0.064))
    d = join(d, chain(p, [at(0.074, 928, 610), at(0.073, 952, 655), at(0.071, 976, 688)], [0.052, 0.040, 0.0330], 0.015), 0.030)
    d = join(d, chain(p, [at(0.071, 976, 690), at(0.070, 970, 755)], [0.0325, 0.0285]), 0.014)
    return join(d, bone(p, at(0.070, 968, 772), at(0.070, 960, 790), 0.034, 0.036), 0.016)


def paw(p, x, z):
    """Heavy paw with four round toes; z: where the heel ends."""
    q = p - v3(x, 0, z)
    d = ball(q, (0, 0.030, 0.034), (0.043, 0.040, 0.036))
    for dx, reach_, r in ((0.0125, 0.079, 1.0), (-0.0125, 0.079, 1.0), (0.0350, 0.068, 0.94), (-0.0350, 0.068, 0.94)):
        toe = ball(q, (dx, 0.024, reach_ - 0.014), (0.0142 * r, 0.0315 * r, 0.0390 * r))
        d = join(d, toe, 0.0022)
    return common(d, -p[..., 1], 0.006)


# ---------------------------------------------------------------- pictures

def smooth_(pts, n=6):
    """Rounds a traced outline a little."""
    p = np.array(pts, float)
    for _ in range(2):
        q = np.roll(p, -1, 0)
        p = np.stack([p * 0.88 + q * 0.12, p * 0.12 + q * 0.88], 1).reshape(-1, 2)
    return [tuple(v) for v in p]


STRIPES = [
    [(544, 298), (560, 301), (578, 310), (595, 325), (610, 352), (590, 342), (570, 332), (555, 318)], [(548, 346), (570, 353), (590, 365), (597, 375), (597, 385), (588, 408), (578, 385), (565, 365)],
    [(676, 321), (702, 344), (663, 398), (627, 442), (640, 385), (648, 362), (655, 350)], [(731, 373), (757, 400), (700, 460), (647, 510), (662, 465), (668, 452)],
    [(820, 400), (858, 405), (858, 418), (802, 442), (775, 490), (731, 539), (728, 503), (772, 424)], [(906, 408), (941, 420), (941, 433), (858, 480), (838, 515), (797, 560), (815, 500), (828, 461)],
    [(941, 477), (1012, 516), (1012, 561), (941, 517), (877, 560), (889, 508)], [(941, 562), (1004, 602), (1004, 642), (941, 605), (894, 650), (868, 617)],
    [(687, 565), (748, 610), (738, 655), (684, 608), (650, 635), (636, 600)]]
SOCKS = [[(540, 713), (655, 720), (690, 724), (716, 736), (745, 748), (745, 850), (540, 850)], [(800, 742), (935, 750), (975, 756), (1003, 768), (1030, 778), (1030, 850), (800, 850)]]
MUZZLE = [(410, 350), (440, 340), (478, 330), (483, 322), (492, 322), (497, 338), (500, 352), (515, 360), (530, 370), (540, 380), (550, 395), (554, 410), (553, 421), (552, 445), (410, 445)]
BRIDGE = [(186, 293), (190, 292), (200, 299), (215, 316), (233.5, 342), (243, 342), (243, 420), (200, 420), (203, 376), (207, 372), (206, 360), (211, 352), (211, 342), (203, 325), (187, 303)]


def hexed(c):
    return tuple(int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))


def side_mask(scale=4):
    """What the drawn side view shows, stripes only: (picture, left column, upper row)."""
    x0, y0, x1, y1 = 400, 150, 1060, 860
    im = Image.new("L", ((x1 - x0) * scale, (y1 - y0) * scale), 0)
    d = ImageDraw.Draw(im)
    put = lambda poly: d.polygon([((x - x0) * scale, (y - y0) * scale) for x, y in poly], fill=255)
    for q in STRIPES:
        put(smooth_(q))
    for q in (*SOCKS, MUZZLE):
        put(q)
    im = im.filter(ImageFilter.GaussianBlur(scale * 0.25))
    return np.asarray(im, float) / 255, x0, y0, scale


def look(mask, x, y):
    m, x0, y0, s = mask
    return bilinear(m, (x - x0) * s, (y - y0) * s)


def bilinear(m, x, y):
    h, w = m.shape[:2]
    x, y = np.clip(x, 0, w - 1.001), np.clip(y, 0, h - 1.001)
    i, j = x.astype(int), y.astype(int)
    a, b = x - i, y - j
    if m.ndim == 3:
        a, b = a[..., None], b[..., None]
    return m[j, i] * (1 - a) * (1 - b) + m[j, i + 1] * a * (1 - b) + m[j + 1, i] * (1 - a) * b + m[j + 1, i + 1] * a * b


def front_picture(mood, scale=10):
    """Left half of the drawn front view, forehead and eye: colours with alpha."""
    x0, y0, x1, y1 = 120, 270, 250, 440
    im = Image.new("RGBA", ((x1 - x0) * scale, (y1 - y0) * scale), (*hexed(BROWN), 0))
    d = ImageDraw.Draw(im)
    T = lambda poly: [((x - x0) * scale, (y - y0) * scale) for x, y in poly]
    put = lambda poly, c: d.polygon(T(poly), fill=(*hexed(c), 255))
    disc = lambda x, y, rx, ry, c: d.ellipse([(x - rx - x0) * scale, (y - ry - y0) * scale, (x + rx - x0) * scale, (y + ry - y0) * scale], fill=(*hexed(c), 255))
    put(smooth_(BRIDGE), BROWN)
    dark = "#2a1512"
    if mood in ("normal", "effort"):
        low = 0 if mood == "normal" else 3.0
        put(smooth_([(157, 340), (165, 344), (190, 350 + low * 0.4), (205, 361 + low), (207, 370), (200, 376), (187, 378), (175, 375), (165, 364)]), dark)
        eye = Image.new("RGBA", im.size, (0, 0, 0, 0))
        e = ImageDraw.Draw(eye)
        circle = lambda x, y, rx, ry, c: e.ellipse([(x - rx - x0) * scale, (y - ry - y0) * scale, (x + rx - x0) * scale, (y + ry - y0) * scale], fill=(*hexed(c), 255))
        e.rectangle([0, 0, *im.size], fill=(*hexed("#f3dcae"), 255))
        circle(189, 360, 13.5, 13.5, "#8a4a10")
        circle(189, 360, 12, 12.2, "#f0a01c")
        circle(190, 366, 9, 6, "#ffc04a")
        circle(188.5, 357, 6.2, 8.4, "#1d0f0c")
        circle(181.5, 354, 2.9, 2.9, "#ffffff")
        hole = Image.new("L", im.size, 0)
        ImageDraw.Draw(hole).polygon(T(smooth_([(166.5, 345 + low * 0.5), (180, 348 + low * 0.8), (199, 358 + low), (200, 370), (190, 373.5), (178, 370), (169.5, 359)])), fill=255)
        im.paste(eye, (0, 0), hole)
        d = ImageDraw.Draw(im)
        put(smooth_([(150, 335 - low * 0.6), (157, 329 - low * 0.6), (165, 328 - low * 0.4), (212, 354 + low), (206, 363 + low), (190, 351 + low), (166, 345 + low * 0.3), (158, 343)]), "#33191a")
        if mood == "effort":  # folds over the nose
            for k in (0, 9):
                d.line(T([(212, 372 + k), (222, 368 + k), (233.5, 371 + k), (243, 371 + k)]), fill=(*hexed("#371c18"), 255), width=int(2.2 * scale), joint="curve")
    else:
        d.polygon(T(smooth_([(160, 342), (190, 350), (206, 362), (205, 374), (187, 378), (168, 368)])), fill=(*hexed("#a8713f" if mood == "closed" else "#b47c48"), 255))
        if mood == "closed":
            d.line(T([(160, 358), (168, 367), (180, 373), (193, 374), (206, 370)]), fill=(*hexed(dark), 255), width=int(4.2 * scale), joint="curve")
            put(smooth_([(150, 336), (157, 330), (166, 329), (210, 349), (206, 357), (166, 341)]), "#33191a")
        else:
            for line in ([(162, 350), (180, 358), (205, 366)], [(205, 366), (184, 370), (166, 374)]):
                d.line(T(line), fill=(*hexed(dark), 255), width=int(4.4 * scale), joint="curve")
            put(smooth_([(150, 330), (158, 326), (170, 330), (212, 352), (208, 361), (172, 342)]), "#33191a")
    return np.asarray(im, float), x0, y0, scale


LO, HI, AXIS = 0.350, 0.540, 0.170  # the picture of the head: heights, and z of the upright line it is wound around
EYE = (0.0400, 0.4330, 0.2640, 15)  # middle of the eye and the angle it is painted from
BEND = 0.55  # more room for what lies in front


def head_uv(P):
    a = np.arctan2(np.abs(P[..., 0]), P[..., 2] - AXIS)
    v = (HI - P[..., 1]) / (HI - LO)
    return np.stack([np.clip((a / np.pi) ** BEND, 0.004, 0.996), np.clip(SWATCH + 0.01 + v * (1 - SWATCH - 0.01), SWATCH + 0.01, 0.996)], -1)


BOX = (-0.225, 0.262, 0.0, 0.520)  # z and y the picture of the body covers


def body_uv(P):
    z0, z1, y0, y1 = BOX
    return np.stack([np.clip((P[..., 2] - z0) / (z1 - z0), 0.003, 0.997), np.clip(SWATCH + 0.01 + (y1 - P[..., 1]) / (y1 - y0) * (1 - SWATCH - 0.01), SWATCH + 0.01, 0.997)], -1)


def belly(x, y):
    """Darker coat below: share 0..1 at these spots of the side view."""
    low = smoothstep(552, 566, y + 0.06 * (x - 740)) * smoothstep(728, 738, x) * smoothstep(872, 862, x)
    throat = smoothstep(664, 610, x + 0.9 * np.maximum(0, 470 - y)) * smoothstep(420, 440, y) * smoothstep(720, 640, y)
    return np.maximum(low * smoothstep(705, 690, y), 0.55 * throat)


def paint(B, coat, face_):
    mask = side_mask()
    tan, brown, deep = (np.array(hexed(c), float) for c in (TAN, BROWN, PLAIN[7]))
    fine = 2
    # Body: the side view itself.
    w, h = 1024, 1024
    u, v = np.meshgrid((np.arange(w * fine) + 0.5) / w / fine, (np.arange(h * fine) + 0.5) / h / fine)
    z = BOX[0] + u * (BOX[1] - BOX[0])
    y = BOX[3] - (v - SWATCH - 0.01) / (1 - SWATCH - 0.01) * (BOX[3] - BOX[2])
    px, py = MID - z / PX, SOLE - y / PX
    ink = look(mask, px, py)[..., None]
    c = tan + (deep - tan) * belly(px, py)[..., None]
    c = c * (1.03 - 0.10 * smoothstep(0.30, 0.10, y))[..., None]
    img = c * (1 - ink) + brown * (1.06 - 0.16 * smoothstep(0.20, 0.0, y))[..., None] * ink
    img = np.asarray(Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)).copy()
    save_picture(img, coat, 1)
    # Head: every spot of the picture is looked up on the skin.
    w, h = 384, 512
    u, v = np.meshgrid((np.arange(w * fine) + 0.5) / w / fine, (np.arange(h * fine) + 0.5) / h / fine)
    small = 6
    us, vs = u[small // 2::small, small // 2::small], v[small // 2::small, small // 2::small]
    a = np.pi * us ** (1 / BEND)
    yy = HI - (vs - SWATCH - 0.01) / (1 - SWATCH - 0.01) * (HI - LO)
    way = np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
    far = np.linspace(0.0, 0.200, 220)
    start = np.stack([0 * a, yy, 0 * a + AXIS], -1)
    skin = lambda p: join(closed(p), neck(p), 0.03)
    d = np.stack([skin((start + way * r)) for r in far], -1)
    inside = d < 0
    last = np.where(inside.any(-1), len(far) - 1 - inside[..., ::-1].argmax(-1), 0)
    r0 = far[last]
    d0 = np.take_along_axis(d, last[..., None], -1)[..., 0]
    d1 = np.take_along_axis(d, np.minimum(last + 1, len(far) - 1)[..., None], -1)[..., 0]
    r0 = r0 + np.where(inside.any(-1) & (d1 > d0), -d0 / np.maximum(d1 - d0, 1e-6), 0) * (far[1] - far[0])
    P = start + way * r0[..., None]
    gx, gy = (u * w * fine - small // 2 - 0.5) / small, (v * h * fine - small // 2 - 0.5) / small
    P = bilinear(P, gx, gy)
    (sx, sy), (fx, fy) = seen(P)
    a = np.pi * u ** (1 / BEND)
    ahead = smoothstep(1.62, 1.45, a)
    slant = D(EYE[3])
    eye = 188 - ((np.abs(P[..., 0]) - EYE[0]) * math.cos(slant) - (P[..., 2] - EYE[2]) * math.sin(slant)) / PX / ZOOM
    share = smoothstep(214, 200, fx) * smoothstep(326, 336, fy)
    fx = fx + (eye - fx) * share
    ink = look(mask, sx, sy)[..., None]
    base = tan + (deep - tan) * (0.55 * smoothstep(400, 432, sy) * smoothstep(545, 575, sx))[..., None]
    base = base * (1 - ink) + brown * (0.86 + 0.26 * smoothstep(425, 350, sy))[..., None] * ink
    faces = []
    for mood in ("normal", "effort", "hurt", "closed"):
        f = front_picture(mood)
        q = bilinear(f[0], (fx - f[1]) * f[3], (fy - f[2]) * f[3])
        ok = (fx > f[1]) & (fy > f[2]) & (fy < f[2] + 160)
        k = (q[..., 3] / 255 * ahead * ok)[..., None]
        c = base * (1 - k) + q[..., :3] * k
        faces.append(np.asarray(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)))
    save_picture(np.concatenate(faces, 1).copy(), face_, 4)


def save_picture(img, path, fields):
    from beast import paint_swatches
    Image.fromarray(paint_swatches(img, PLAIN, fields)).save(path, optimize=True)


# ---------------------------------------------------------------- the animal

B = Beast("hyena", JOINTS, {"Coat": painted("hyena_coat.png", 0.80, 0.05), "Face": painted("hyena_face.png", 0.70, 0.06, faces=4), "Hair": painted("hyena_hair.png", 0.70, 0.05), "Nose": matte("#2b2a2e", 0.38)})


def spine(p):
    z = p[:, 2]
    f, h = smoothstep(-0.010, 0.085, z), smoothstep(-0.030, -0.120, z)
    return np.stack([h, 1 - f - h, f], 1)


def jaws(p):
    y = np.interp(p[:, 2], LIP_Z, LIP_Y)
    f = smoothstep(0.0012, -0.0012, p[:, 1] - y) * smoothstep(CORNER - 0.030, CORNER + 0.004, p[:, 2])
    return np.stack([1 - f, f], 1)


B.limb("trunk", trunk, ["hips", "body", "chest"], blend=0.04, lead=spine)
B.limb("neck", neck, ["chest", "neck_0", "neck_1", "head"], (0.035, 0.030, 0.028), blend=0.045)
B.limb("head", head, ["head", "jaw"], blend=0.022, lead=jaws)
B.limb("foreleg", foreleg, ["fscap_l", "fhum_l", "farm_l", "fcan_l", "fpas_l"], (0.045, 0.036, 0.022, 0.016), "l", 0.024)
B.limb("hindleg", hindleg, ["hfem_l", "hshin_l", "hcan_l", "hpas_l"], (0.042, 0.024, 0.016), "l", 0.024)
whole = B.field()
paint(B, B.picture("hyena_coat.png"), B.picture("hyena_face.png"))
cut = lambda p: p[..., 2] - (0.138 + (0.497 - p[..., 1]) * 0.516)  # the head begins in front of this plane

# Head
P, N = field_mesh(whole, (-0.125, 0.345, 0.115), (0.125, 0.540, 0.350), 0.0025, 4200, relax=2)
c = P.mean(1)
k = (cut(c) > -0.006) & ((c[:, 1] > 0.352) & ~((c[:, 1] < 0.372) & (c[:, 2] < 0.206)))
P, N = P[k], N[k]
c = P.mean(1)
gum = (np.abs(c[:, 1] - np.interp(c[:, 2], LIP_Z, LIP_Y)) < 0.0034) & (closed(c) < -0.0022) & (c[:, 2] > CORNER - 0.006)
B.add("head", "skin", "Face", P[~gum], N[~gum], head_uv(P[~gum]), ao=0.75)
B.add("gums", "skin", "Face", P[gum], N[gum], plain=5, ao=0.2)
for part in B.M.parts[-2:]:  # after the weights are known, so that the lips do not stick together
    jaw = np.where(part["J"] == B.names.index("jaw"), part["W"], 0).sum(-1).reshape(part["P"].shape[:-1])
    part["P"] = (part["P"] + v3(0, SHUT, 0) * jaw[..., None]).astype(part["P"].dtype)
# Teeth: they lie inside the closed mouth and show when it opens.
for s in (1, -1):
    for x, px, n, w in ((0.0150, 463, 0.0070, 0.0050), (0.0215, 477, 0.0055, 0.0040), (0.0240, 488, 0.0060, 0.0045), (0.0260, 500, 0.0060, 0.0045), (0.0060, 459, 0.0040, 0.0034)):
        z = (MID - px) * PX
        y = np.interp(z, LIP_Z, LIP_Y)
        for bone_, way, dx, dz, m in (("head", -1, 0.0, 0.0, n), ("jaw", 1, -0.0035, -0.0085, n * 0.85)):
            q = np.array([(x + dx) * s, y - way * 0.0060, z + dz])
            ring = [q + v3(math.sin(g) * w * 0.75, 0, math.cos(g) * w) for g in np.linspace(0, 2 * np.pi, 6)[:-1]]
            tip = q + v3(0, way * (m + 0.004), -0.002)
            T = np.array([[ring[i], ring[(i + 1) % 5], tip] for i in range(5)])
            T = outward(T, q)
            T = T + v3(0, SHUT, 0) * (bone_ == "jaw")
            B.add("tooth", bone_, "Face", T, corner_normals(T, 60), plain=6, ao=0.0)
# Nose
nose = at(0, 441, 378)
P, N = field_mesh(lambda p: join(ball(p, nose, (0.0255, 0.0190, 0.0155)), ball(p, nose - v3(0, 0.010, 0.001), (0.0135, 0.0130, 0.0115)), 0.006), nose - 0.045, nose + 0.045, 0.0024, 240)
holes = [ball(mirror(P), nose + v3(0.0135, -0.0045, 0.0115), (0.0062, 0.0046, 0.0060))]
B.add("nose", "head", "Nose", P, N, None, np.repeat((0.35 + 0.65 * smoothstep(-0.001, 0.002, holes[0]))[..., None], 3, -1), ao=0.4)

# Body and legs
P, N = field_mesh(whole, (-0.150, 0.050, -0.225), (0.150, 0.540, 0.250), 0.0052, 6600, relax=2)
c = P.mean(1)
k = (cut(c) < 0.013) & (c[:, 1] > 0.056)
P, N = P[k], N[k]
uv, c = body_uv(P), P.mean(1)
uv[(np.abs(c[:, 0]) < 0.036) & (c[:, 1] < 0.262) & (c[:, 1] > 0.15) & (c[:, 2] > 0.0)] = B.swatch(0, (1, 3))[0]  # the stripe of the arm does not run on under the breast
B.add("body", "skin", "Coat", P, N, uv, ao=0.8)
for heel, bones, tag in ((0.076, ("fpas_l", "fhoof_l"), "fore"), (-0.194, ("hpas_l", "hhoof_l"), "hind")):
    P, N = field_mesh(lambda p: paw(p, 0.070, heel), (0.012, -0.006, heel - 0.012), (0.128, 0.080, heel + 0.115), 0.0030, 700)
    for s in (1, -1):
        a = (P, N) if s > 0 else flipped(P, N)
        ia, ib = (B.names.index(b if s > 0 else b.replace("_l", "_r")) for b in bones)

        def rule(p, ia=ia, ib=ib):
            out = np.zeros((len(p), len(B.names)))
            f = smoothstep(heel + 0.040, heel + 0.066, p[:, 2])
            out[:, ia], out[:, ib] = 1 - f, f
            return out
        q = mirror(a[0]) - v3(0.070, 0, heel)
        gap = np.min([np.abs(q[..., 0] - x) for x in (0, 0.0238, -0.0238)], 0)
        tone = 1 - 0.42 * smoothstep(0.0042, 0.0010, gap) * smoothstep(0.040, 0.060, q[..., 2])
        B.add("paw_" + tag, "skin", "Coat", *a, plain=1, col=np.repeat(tone[..., None], 3, -1), rule=rule, ao=0.7)

# Ears: deep shells that look forward and a little outwards.
for s in (1, -1):
    e = np.linspace(0, 1, 12)
    half = np.interp(e, [0, 0.12, 0.30, 0.48, 0.66, 0.82, 0.93, 1], [0.60, 0.84, 1.0, 0.98, 0.80, 0.52, 0.27, 0.04]) * 0.0410
    low, high = at(0.066, 606, 318) * [s, 1, 1], at(0.083, 580, 172) * [s, 1, 1]
    axis = unit(high - low)
    ahead = unit(v3(0.88 * s, 0.05, 1.0) - axis * (v3(0.88 * s, 0.05, 1.0) @ axis))
    wide = np.cross(axis, ahead)
    line = low + (high - low) * e[:, None] + v3(s, 0, 0) * (0.012 * np.sin(np.pi * e))[:, None]
    u = np.linspace(-1, 1, 9)
    cup = half * 0.80
    G = line[:, None] + wide * (u[None] * half[:, None])[..., None] - ahead * ((1 - np.abs(u[None]) ** 2.2) * cup[:, None])[..., None]
    P, N = sheet(G, 0.0085, center=G.mean((0, 1)) - ahead * 0.06, crease=75)
    B.add("ear", "ear_l" if s > 0 else "ear_r", "Coat", P, N, plain=0, ao=0.6)
    w = np.linspace(-0.74, 0.74, 7)
    K = (e > 0.02) & (e < 0.94)
    Q = line[K][:, None] + wide * (w[None] * half[K][:, None])[..., None] - ahead * ((1 - np.abs(w[None]) ** 2.2) * cup[K][:, None])[..., None] + ahead * 0.0016
    T = grid_tris(Q)
    T = facing(T, np.broadcast_to(ahead, T.shape))
    depth = np.clip(((T - low) @ axis) / np.linalg.norm(high - low), 0, 1)
    B.add("ear_in", "ear_l" if s > 0 else "ear_r", "Coat", T, corner_normals(T, 80), None, np.repeat((0.62 + 0.46 * depth)[..., None], 3, -1), plain=3, ao=0.5)

# ---------------------------------------------------------------- mane and tail
M1, M2, M3 = ("#321713", "#54302a", "#77473c", "#4c2923"), ("#2c1411", "#4b2a25", "#6b4036", "#442520"), ("#38 1b16".replace(" ", ""), "#5c362f", "#835144", "#542f28")
ribbons(B.picture("hyena_hair.png"), [M1, M2, M3, M1, M2, M3, M2, M1], dark=0.40, shine=0.42)


def tuft(name, way, w, h, normal, foot, end, strip, rule=None, **k):
    """A pointed bundle of hair whose root moves with one bone and whose end follows another."""
    way = np.array(way, float)
    k = {"steps": 9, "sides": 6, "root": 0.55, "belly": 0.42, "point": 1.9, "flat": 0.9, **k}
    if np.ndim(normal) == 2 and len(normal) > 1:
        g = np.linspace(0, 1, len(normal))
        normal = unit(np.stack([np.interp(np.linspace(0, 1, k["steps"]), g, np.asarray(normal)[:, i]) for i in range(3)], 1))
    P, N, uv, t = lock(way, w, h, normals=normal, strip=strip, **k)
    a, b = way[0], way[-1] - way[0]
    ia, ib = B.names.index(foot), B.names.index(end)

    def lead(p):
        f = smoothstep(0.10, 0.70, ((p - a) @ b) / (b @ b))
        out = np.zeros((len(p), len(B.names)))
        out[:, ia] += 1 - f
        out[:, ib] += f
        return out
    B.add(name, "skin", "Hair", P, N, uv, rule=rule or lead, ao=0.6)


UP = v3(0, 1, 0)
# Crest: from the brow back to the withers, each tuft lies over the next one. (root), (belly), (tip) in the side view, width, bones.
for i, (a, b, c, w, h, bones) in enumerate((
        ((520, 300), (513, 240), (552, 176), 0.022, 0.020, ("head", "mane_3")), ((556, 268), (560, 205), (592, 164), 0.026, 0.024, ("head", "mane_3")),
        ((590, 285), (606, 210), (653, 163), 0.032, 0.026, ("head", "mane_3")), ((620, 296), (668, 214), (730, 189), 0.037, 0.030, ("neck_1", "mane_2")),
        ((650, 306), (722, 246), (803, 252), 0.041, 0.034, ("neck_1", "mane_2")), ((690, 330), (762, 294), (846, 320), 0.043, 0.034, ("neck_0", "mane_1")),
        ((728, 362), (792, 344), (874, 377), 0.041, 0.030, ("neck_0", "mane_1")), ((764, 396), (818, 386), (874, 418), 0.034, 0.022, ("chest", "mane_0")))):
    way = spline(np.array([at(0, *a), at(0, *b), at(0, *c)]), np.linspace(0, 1, 7))
    d = unit(at(0, *c) - at(0, *a))
    n = unit(UP * 0.9 + v3(0, 0, -0.1) - d * (0.9 * d[1] - 0.1 * d[2])) if i > 2 else unit(np.cross(d, v3(1, 0, 0)))
    tuft("mane", way, w * 1.08, h, n, *bones, strip=i % 8, **({"root": 0.10, "belly": 0.55} if i == 0 else {"point": 1.45, "belly": 0.46}))
    if i in (1, 2, 4, 6):  # a smaller one on each side fills the crest and shows from the front and from behind
        for s in (1, -1):
            q = way * 0.86 + way[0] * 0.14 + np.linspace(0, 1, 7)[:, None] * v3(0.034 * s, -0.012, 0.004) + v3(0.012 * s, -0.004, 0)
            tuft("mane_side", q, w * 0.66, h * 0.80, unit(n + v3(0.55 * s, 0, 0)), *bones, strip=(i * 3 + (s > 0)) % 8, steps=8, sides=5, point=1.45)
tail = B.chained(["hips", "tail_0", "tail_1", "tail_2", "tail_3"])
way = spline(np.array([at(0, 950, 446), at(0, 1000, 478), at(0, 1034, 545), at(0, 1040, 625), at(0, 1041, 720)]), np.linspace(0, 1, 13))
back = unit(np.stack([0 * way[:, 0], np.gradient(way[:, 2]), -np.gradient(way[:, 1])], 1) * -1)
back = np.where(back[:, 2:3] > 0, -back, back)
tuft("tail", way, 0.049, 0.036, back, "hips", "tail_3", 0, rule=tail, steps=15, sides=8, root=0.34, belly=0.52, point=1.9)
for s in (1, -1):
    q = way[1:9] + np.linspace(0, 1, 8)[:, None] * v3(0.030 * s, 0.004, -0.026) + v3(0.004 * s, 0.004, -0.006)
    tuft("tail_side", q, 0.024, 0.018, unit(np.array([(0.6 * s, 0.35, -1)])), "hips", "tail_2", 2 + (s > 0), rule=tail, steps=9, sides=5, root=0.35, belly=0.55)
q = way[2:11] + np.linspace(0, 1, 9)[:, None] * v3(0, 0.0, -0.030) + v3(0, 0.002, -0.014)
tuft("tail_top", q, 0.030, 0.018, v3(0, 0.3, -1), "hips", "tail_2", 4, rule=tail, steps=9, sides=5, root=0.4, belly=0.55)
B.save()
