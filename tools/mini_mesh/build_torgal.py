"""Board miniature of Torgal, the beast tamer: towering nomad with dreadlocks, white face paint, zigzag hide coat and chain whip, his striped hyena beside him."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#c98f6c"), "skin_dark": ("Skin", "#d4946d"), "lip": ("Skin", "#815142"), "paint": ("Skin", "#f6dfce"),
    "hair": ("Hair", "#b67867"), "hair_dark": ("Hair", "#9a5853"), "hair_light": ("Hair", "#f8ad6b"), "beard": ("Hair", "#935454"), "bone": ("Cloth", "#eed2b1"),
    "hide": ("Cloth", "#e2aa62"), "hide_dark": ("Cloth", "#ac6e6b"), "fur": ("Cloth", "#f4cea6"), "fur_dark": ("Cloth", "#e8c097"), "boot": ("Cloth", "#a67c73"), "sole": ("Cloth", "#97747b"), "leather": ("Cloth", "#a26463"),
    "dark": ("Cloth", "#1c1412"), "white": ("Cloth", "#fff0dc"), "iris": ("Cloth", "#b4895b"), "amber": ("Cloth", "#ffc552"),
    "coat": ("Cloth", "#e8c09c"), "coat_light": ("Cloth", "#f0cbad"), "stripe": ("Cloth", "#a68786"), "muzzle": ("Cloth", "#977b82"), "ear": ("Cloth", "#dab098"),
    "gold": ("Metal", "#f4b968"), "iron": ("Metal", "#b5adb2"), "iron_dark": ("Metal", "#b6adb6"),
}
f = Figure("mini_beast_tamer", MATTE, PAINTS, source="tools/mini_mesh/build_torgal.py")

def link(at, along, side, paint):
    """Chain link: a stretched ring without a hole; every second one is turned on its edge."""
    at, d = np.asarray(at, float), unit(along)
    f.tube("chain", paint, [at - d * 0.034, at, at + d * 0.034], [(0.015, 0.007), (0.027, 0.013), (0.015, 0.007)], n=4, hint=side, turn=0.0, hide="ab")

with f.at((-0.092, 0.0, -0.040), scale=0.95):
    feet(f, "boot", "sole", x=0.126, z=0.024, long=0.112, wide=0.092, top=0.118, shaft=(0.070, 0.074))
    legs(f, "boot", bottom=0.120, top=0.300, x=0.118, radii=(0.066, 0.084, 0.080))
    # hide coat with a ragged fur hem and zigzag bands
    f.rings("coat", lambda band, side: ("fur", "fur", "hide", "hide", "hide", "hide", "hide")[band], [
        (0.196, 0.208, 0.158), (0.226, 0.206, 0.156), (0.246, 0.200, 0.152), (0.400, 0.166, 0.128), (0.520, 0.166, 0.126), (0.610, 0.176, 0.122), (0.680, 0.140, 0.098), (0.730, 0.070, 0.064),
    ], n=16, fold=[0.035, 0, 0, 0, 0, 0, 0, 0], hide="ab")
    def zigzag(paint, low, high, thick, on="coat", steps=6, half=0.168, lift=0.009):
        for back in (False, True):
            xs = np.linspace(-half, half, steps * 2 + 1)
            for i in range(len(xs) - 1):
                ya, yb = (low, high) if i % 2 else (high, low)
                f.decal("zigzag", paint, [(xs[i], ya), (xs[i + 1], yb), (xs[i + 1], yb + thick), (xs[i], ya + thick)], on, lift, back)
    zigzag("hide_dark", 0.256, 0.310, 0.040, steps=4, half=0.172)
    zigzag("fur", 0.304, 0.358, 0.026, steps=4, half=0.158)
    f.plate("front", "fur", [(-0.026, -0.300), (0.026, -0.300), (0.014, 0.170), (-0.014, 0.170)], (0, 0.500, 0.128), (1, 0, 0), (0, 1, -0.10), 0.012)
    for y in (0.570, 0.480):
        f.plate("toggle", "leather", [(-0.066, -0.020), (0.066, -0.020), (0.066, 0.020), (-0.066, 0.020)], (0, y, 0.132), (1, 0, 0), (0, 1, 0), 0.014)
        for x in (-0.046, 0.046):
            f.stud("toggle_stud", "gold", (x, y, 0.145), (0, 0, 1), 0.017, 0.015, n=5)
    drape(f, "mantle", lambda band, side: "fur" if band == 0 or band == 3 else "hide" if side % 2 else "hide_dark", [
        (0.584, 0.560, 0.540, 0.254, 0.146, 0.170), (0.616, 0.600, 0.584, 0.240, 0.140, 0.160), (0.690, 0.686, 0.680, 0.150, 0.110, 0.112), (0.716, 0.736, 0.740, 0.124, 0.100, 0.096), (0.742, 0.770, 0.774, 0.090, 0.082, 0.080),
    ], n=14, zigzag=0.014)

    def limb(side, shoulder, elbow, wrist):
        shoulder, elbow, wrist = (np.asarray(p, float) for p in (shoulder, elbow, wrist))
        mid = (elbow + wrist) / 2
        d = unit(wrist - elbow)
        f.tube("sleeve", lambda band, k: ("hide", "hide_dark", "hide", "hide_dark", "fur")[band] if band != 2 or k % 2 else "fur", [shoulder, shoulder * 0.35 + elbow * 0.65, elbow, mid, wrist - d * 0.030, wrist], [0.070, 0.080, 0.082, 0.080, 0.080, 0.082], n=8, hint=(0, 0.2, 1), hide="a")
    limb(-1, (-0.170, 0.660, 0.0), (-0.226, 0.500, 0.0), (-0.232, 0.408, 0.036))
    arm(f, "skin", [(-0.230, 0.420, 0.030), (-0.234, 0.360, 0.054)], [0.046, 0.042])
    fist(f, "skin", (-0.234, 0.332, 0.066), (0, 0.5, 1), -1, 1.50, out=(-0.2, -1, 0.4))
    hand = np.array([0.166, 0.500, 0.214])
    limb(1, (0.170, 0.660, 0.0), (0.246, 0.520, 0.010), (0.206, 0.500, 0.130))
    axis = unit((0.30, 1, 0.10))
    fist(f, "skin", hand, axis, 1, 1.45, out=(-0.2, 0, 1))
    with f.at(hand, aimed(axis, (0, 0, 1))):        # whip handle, chain looped from its top over the shoulder and down to its foot
        f.tube("handle", ["gold", "leather", "gold"], [(0, -0.110, 0), (0, -0.076, 0), (0, 0.086, 0), (0, 0.126, 0)], [0.026, 0.022, 0.024, 0.030], n=6)
    loop = [np.array(p) for p in ((0.200, 0.640, 0.216), (0.220, 0.690, 0.170), (0.230, 0.725, 0.100), (0.215, 0.740, 0.030), (0.170, 0.730, 0.098), (0.110, 0.700, 0.150), (0.082, 0.630, 0.174), (0.072, 0.550, 0.180), (0.072, 0.470, 0.186), (0.088, 0.400, 0.200), (0.126, 0.372, 0.216))]
    lengths = np.cumsum([0] + [np.linalg.norm(q - p) for p, q in zip(loop, loop[1:])])
    spots = np.linspace(0.02, lengths[-1] - 0.02, 11)
    along = [np.array([np.interp(v, lengths, [p[k] for p in loop]) for k in range(3)]) for v in spots]
    for i, p in enumerate(along):
        link(p, along[min(i + 1, 10)] - along[max(i - 1, 0)], (0, 0, 1) if i % 2 else (1, 0.2, 0.3), "iron_dark" if i % 2 else "iron")

    with f.at((0.0, 0.906, 0.016), turned(x=-15), 1.02):
        head(f, ears=False)
        f.stud("nose", "skin", (0, -0.044, 0.133), (0, 0.10, 1), 0.020, 0.020, n=4)
        plain_face(f, "iris", "dark", slant=0.14, frown=0.010, open=0.019, wide=0.031, thick=0.016, round=0.012)
        f.decal("mouth", "lip", [(-0.026, -0.100), (0.026, -0.100), (0.022, -0.091), (-0.022, -0.091)], "head", 0.004)
        band = ((-0.114, -0.066, -0.034), (-0.082, -0.068, -0.030), (-0.040, -0.064, -0.028), (0.0, -0.060, -0.026), (0.040, -0.064, -0.028), (0.082, -0.068, -0.030), (0.114, -0.066, -0.034))
        for (x0, low0, high0), (x1, low1, high1) in zip(band, band[1:]):
            f.decal("war_paint", "paint", [(x0, low0), (x1, low1), (x1, high1), (x0, high0)], "head", 0.0055)
        f.stud("nose_paint", "paint", (0, -0.036, 0.139), (0, 0.4, 1), 0.017, 0.014, n=4)
        ring = lambda y, w, zf, zb: [np.array([x * w, y, z]) for x, z in ((0.42, zf), (0.86, zf * 0.72 + zb * 0.28), (1.0, zb), (0.6, zb - 0.030), (-0.6, zb - 0.030), (-1.0, zb), (-0.86, zf * 0.72 + zb * 0.28), (-0.42, zf))]
        f.loft("beard", lambda band, side: "beard" if side % 2 else "hair_dark", [ring(-0.108, 0.120, 0.139, 0.060), ring(-0.146, 0.096, 0.140, 0.050), ring(-0.178, 0.050, 0.124, 0.070)])
        with f.both_sides():
            f.gem("ear", "skin", (0.152, -0.026, 0.006), (0.3, 1, -0.2), 0.024, 0.084, n=4)
            lock(f, "beard", [(0.132, -0.016, 0.070), (0.128, -0.070, 0.092), (0.092, -0.140, 0.120)], [0.016, 0.026, 0], 0.5, name="sideburn")
            f.decal("moustache", "beard", [(0.004, -0.074), (0.040, -0.086), (0.056, -0.106), (0.044, -0.104), (0.006, -0.082)], "head", 0.005)
        f.tube("beard_ring", "bone", [(0, -0.176, 0.112), (0, -0.206, 0.116)], [0.024, 0.024], n=7)
        f.gem("beard_tip", "beard", (0, -0.222, 0.118), (0, -1, 0), 0.028, 0.080, n=5, waist=0.3)
        hair_cap(f, "hair_dark", grow=0.018, hairline=0.106, puff=0.030)
        # heavy dreadlocks: (azimuth from, to, length, reach, thickness, bone ring)
        for i, (a0, a1, low, reach, wide, bone) in enumerate((
            (-4, -34, 0.030, 0.196, 0.050, 0), (12, 38, 0.034, 0.192, 0.050, 0), (-44, -72, -0.240, 0.206, 0.036, 1), (-66, -86, -0.330, 0.226, 0.038, 1), (-88, -100, -0.200, 0.250, 0.040, 0), (72, 88, -0.150, 0.210, 0.038, 0), (92, 106, -0.220, 0.236, 0.040, 0),
            (-104, -112, -0.330, 0.250, 0.042, 0), (112, 118, -0.310, 0.244, 0.042, 0), (-134, -134, -0.400, 0.250, 0.044, 0), (136, 136, -0.390, 0.250, 0.044, 0), (-160, -166, -0.440, 0.270, 0.050, 0), (164, 172, -0.450, 0.266, 0.050, 1),
        )):
            p = []
            for k, (t, r) in enumerate(((0.0, 0.26), (0.10, 0.62), (0.36, 0.96), (0.72, 1.06), (1.0, 0.98))):
                a = np.radians(a0 + (a1 - a0) * min(1, t * 1.5) + (7 if (i + k) % 2 else -7) * (k > 1))
                p.append(np.array([np.sin(a) * reach * r, 0.200 + 0.012 * (i % 3) * (k == 1) + (low - 0.200) * t ** 1.15, np.cos(a) * reach * r * 0.94]))
            f.tube("dread", ["hair" if i % 2 else "hair_dark", "hair", "hair_dark" if i % 2 else "hair", "hair"], p, [wide * 0.8, wide, wide * 1.04, wide * 0.78, 0], n=5, hint=(0, 0.2, 1), hide="a")
            if bone:
                q = p[2] + (p[3] - p[2]) * 0.55
                d = unit(p[3] - p[2]) * 0.016
                f.tube("bone_ring", "bone", [q - d, q + d], [wide * 1.18, wide * 1.18], n=7, hint=(0, 0.2, 1))
        lock(f, "hair_light", [(-0.030, 0.196, 0.110), (-0.076, 0.186, 0.142), (-0.066, 0.160, 0.166), (-0.112, 0.130, 0.160)], [0, 0.018, 0.012, 0], 0.4, out=(-0.2, 0.7, 1), name="shine")

# striped hyena at his left side, looking forward
with f.at((0.236, 0.0, 0.044), turned(y=4), 1.02):
    with f.both_sides():
        for z, x, knee, top in ((0.082, 0.048, 0.010, 0.250), (-0.150, 0.046, -0.026, 0.222)):
            f.tube("paw_leg", ["stripe", "coat", "stripe", "coat"], [(x, 0.030, z), (x, 0.090, z + knee * 0.6), (x, 0.120, z + knee * 0.4), (x, 0.144, z + knee * 0.2), (x * 0.92, top, z)], [(0.027, 0.028), (0.029, 0.032), (0.031, 0.037), (0.035, 0.044), (0.040, 0.060)], n=5, hint=(0, 0, 1), hide="ab")
            f.rings("paw", "muzzle", [(0.0, 0.036, 0.050, x, z + 0.012), (0.024, 0.034, 0.046, x, z + 0.010), (0.044, 0.024, 0.026, x, z)], n=6, square=0.8, hide="b")
    with f.at((0, -0.050, 0), turned(), 1.0):
        def body(z, y, w, h, hump=0.0):
            """Slice of the trunk: back, shoulder, flank, belly."""
            half = [(0.0, y + h + hump), (w * 0.80, y + h * 0.60), (w, y - h * 0.10), (w * 0.55, y - h)]
            return [np.array([x, yy, z]) for x, yy in half] + [np.array([-x, yy, z]) for x, yy in half[::-1][:-1]]
        f.loft("hyena", lambda band, side: "stripe" if band in (1, 3, 5, 7) and side not in (2, 3, 4) else "coat" if side not in (3,) else "coat_light", [
            body(-0.200, 0.262, 0.042, 0.050), body(-0.176, 0.268, 0.068, 0.076), body(-0.156, 0.272, 0.076, 0.082), body(-0.110, 0.280, 0.076, 0.084), body(-0.086, 0.284, 0.074, 0.086), body(-0.040, 0.294, 0.074, 0.090), body(-0.014, 0.300, 0.078, 0.092), body(0.036, 0.310, 0.082, 0.098), body(0.062, 0.318, 0.080, 0.096), body(0.110, 0.330, 0.056, 0.070),
        ])
        f.tube("neck", ["coat", "stripe", "coat"], [(0, 0.334, 0.060), (0, 0.384, 0.104), (0, 0.404, 0.118), (0, 0.440, 0.140)], [(0.066, 0.076), (0.056, 0.066), (0.054, 0.062), (0.050, 0.056)], n=7, hint=(0, 1, -0.6), hide="ab")
        f.tube("tail", ["stripe", "muzzle", "muzzle"], [(0, 0.310, -0.196), (0, 0.270, -0.238), (0, 0.180, -0.252), (0, 0.110, -0.240)], [0.020, 0.034, 0.032, 0], n=5, hint=(0, 0, 1), hide="a")
        for z, y, h in ((-0.090, 0.368, 0.040), (-0.044, 0.382, 0.050), (0.004, 0.398, 0.058), (0.048, 0.428, 0.064), (0.080, 0.468, 0.066), (0.100, 0.512, 0.064)):       # mane
            f.tube("mane", "stripe", [(0, y - 0.034, z + 0.030), (0, y, z), (0, y + h * 0.8, z - h * 0.7)], [(0.018, 0.034), (0.020, 0.030), 0], n=4, hint=(0, 0, 1), turn=0.0, hide="a")
        with f.at((0, 0.470, 0.150), turned(x=4), 1.28):       # head
            def slice_(z, y, w, h, brow=0.8):
                return [np.array(p) for p in ((w * brow * 0.6, y + h, z), (w, y + h * 0.2, z), (w * 0.7, y - h, z), (-w * 0.7, y - h, z), (-w, y + h * 0.2, z), (-w * brow * 0.6, y + h, z))]
            f.loft("hyena_head", ["coat", "coat", "coat_light", "muzzle", "muzzle"], [slice_(-0.060, 0.006, 0.040, 0.040), slice_(-0.020, 0.010, 0.064, 0.054), slice_(0.030, 0.002, 0.056, 0.046), slice_(0.056, -0.012, 0.036, 0.032), slice_(0.104, -0.018, 0.028, 0.024), slice_(0.114, -0.018, 0.020, 0.016)], "a")
            f.stud("hyena_nose", "dark", (0, -0.004, 0.110), (0, 0.5, 1), 0.016, 0.010, n=4)
            with f.both_sides():
                f.loft("hyena_ear", lambda band, side: "ear" if side == 0 else "coat", [[np.array(p) for p in ring] for ring in (
                    ((0.018, 0.046, -0.006), (0.058, 0.026, -0.010), (0.040, 0.036, -0.036)), ((0.026, 0.084, 0.000), (0.084, 0.064, -0.004), (0.058, 0.076, -0.028)), ((0.062, 0.110, -0.014),) * 3)], "a")
                eye = [(0.016, 0.012, 0.044), (0.040, 0.026, 0.036), (0.046, 0.014, 0.036), (0.030, 0.006, 0.046)]
                f.gem("hyena_eye", "amber", (0.034, 0.014, 0.041), (1, 0.4, -0.4), 0.015, 0.040, n=4)
                f.tube("hyena_brow", "stripe", [(0.008, 0.026, 0.044), (0.036, 0.036, 0.038), (0.058, 0.044, 0.016)], [(0.007, 0.006), (0.008, 0.007), 0], n=4, hide="a")

f.run()
