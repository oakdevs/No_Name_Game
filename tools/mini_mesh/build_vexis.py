"""Board miniature of Vexis: long silver-violet hair, white fur, wine-red cloak, black armour with gold, winged rune spear, on a small green wyvern."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7cbb0"), "lip": ("Skin", "#b88d84"),
    "hair": ("Hair", "#cabacf"), "hair_dark": ("Hair", "#b4a7be"), "hair_light": ("Hair", "#dbcfdd"), "brow": ("Hair", "#847b84"),
    "fur": ("Cloth", "#efe0dc"), "fur_dark": ("Cloth", "#cfc2c2"), "wine": ("Cloth", "#b8466f"), "wine_dark": ("Cloth", "#9f1f63"), "lining": ("Cloth", "#801149"),
    "plate": ("Metal", "#88808d"), "plate_dark": ("Metal", "#74707b"), "gold": ("Metal", "#fbc35f"), "black": ("Cloth", "#686473"), "boot": ("Cloth", "#807b80"), "leather": ("Cloth", "#9e7c6b"),
    "scale": ("Hair", "#8db56b"), "scale_dark": ("Hair", "#789f5f"), "belly": ("Hair", "#f0d8a7"), "belly_dark": ("Hair", "#e0cb9a"), "horn": ("Hair", "#f7dcb4"), "maw": ("Skin", "#b54d5f"),
    "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#e8ba45"),
}
f = Figure("mini_vexis", {**MATTE, "Rune": (None, 0.0, 0.3, 0.35)}, {**PAINTS, "rune": ("Rune", "#28c4e4")}, source="tools/mini_mesh/build_vexis.py")

# ---- wyvern ----
slab = lambda z, y, w, h, belly=0.62: [np.array(p) for p in ((0, y + h, z), (w * 0.70, y + h * 0.66, z), (w, y - h * 0.10, z), (w * belly, y - h * 0.90, z), (-w * belly, y - h * 0.90, z), (-w, y - h * 0.10, z), (-w * 0.70, y + h * 0.66, z))]
f.loft("body", lambda band, side: ("belly" if band % 2 else "belly_dark") if side == 3 else "scale_dark" if side in (2, 4) else "scale", [slab(*row) for row in (
    (-0.270, 0.310, 0.070, 0.070), (-0.200, 0.314, 0.124, 0.112), (-0.080, 0.296, 0.140, 0.148), (0.040, 0.288, 0.144, 0.160), (0.130, 0.296, 0.132, 0.156), (0.206, 0.330, 0.098, 0.118))], "b")
f.loft("neck", lambda band, side: ("belly_dark" if band % 2 else "belly") if side == 3 else "scale", [[np.array(p) for p in ((0, y + h, z - h * k), (w * 0.8, y + h * 0.55, z - h * 0.5 * k), (w, y - h * 0.2, z + h * 0.2 * k), (w * 0.62, y - h, z + h * k), (-w * 0.62, y - h, z + h * k), (-w, y - h * 0.2, z + h * 0.2 * k), (-w * 0.8, y + h * 0.55, z - h * 0.5 * k))]
    for z, y, w, h, k in ((0.150, 0.310, 0.120, 0.142, 0.2), (0.200, 0.416, 0.092, 0.100, 0.7), (0.222, 0.476, 0.072, 0.074, 0.9))], "ab")
# a wyvern has two legs only; its wings are its arms
with f.both_sides():
    x, z = 0.092, -0.010
    f.rings("leg", ["scale_dark", "scale", "scale"], [(0.044, 0.064, 0.066, x, z), (0.100, 0.054, 0.060, x, z - 0.014), (0.190, 0.084, 0.106, x + 0.004, z - 0.006), (0.310, 0.066, 0.110, x * 0.86, z - 0.030)], n=8, hide="ab")
    f.rings("foot", "scale", [(0.0, 0.080, 0.092, x, z + 0.024), (0.034, 0.079, 0.090, x, z + 0.022), (0.070, 0.060, 0.062, x, z + 0.004)], n=8, hide="b")
    for dx in (-0.054, -0.018, 0.018, 0.054):
        f.stud("claw", "horn", (x + dx, 0.024, z + 0.104 - abs(dx) * 0.5), (dx * 5, -0.12, 1), 0.024, 0.048, n=4)
with f.at((0, 0.500, 0.250), turned(x=6), 1.08):       # head with an open mouth
    top = lambda z, w, hi, lo: [np.array(p) for p in ((0, hi, z), (w, hi * 0.45, z), (w * 0.86, lo, z), (-w * 0.86, lo, z), (-w, hi * 0.45, z))]
    f.loft("snout", lambda band, side: "maw" if side == 2 and band > 1 else "scale", [top(-0.070, 0.050, 0.044, -0.050), top(-0.020, 0.074, 0.062, -0.036), top(0.040, 0.058, 0.046, -0.018), top(0.110, 0.040, 0.030, -0.014), top(0.146, 0.026, 0.014, -0.012)])
    f.loft("jaw", lambda band, side: "maw" if side == 0 else "belly", [[np.array(p) for p in ((-w, hi, z), (w, hi, z), (w * 0.7, lo, z), (-w * 0.7, lo, z))] for z, w, hi, lo in ((-0.040, 0.052, -0.034, -0.076), (0.040, 0.044, -0.064, -0.096), (0.104, 0.026, -0.084, -0.104))])
    with f.both_sides():
        f.gem("wyvern_eye", "iris", (0.058, 0.032, 0.034), (0.2, -0.35, 1), 0.015, 0.044, n=4)
        f.gem("slit", "dark", (0.066, 0.034, 0.038), (0, 1, 0), 0.006, 0.026, n=4)
        f.tube("brow_scale", "scale_dark", [(0.022, 0.044, 0.070), (0.062, 0.060, 0.024), (0.092, 0.080, -0.030)], [0.010, 0.018, 0], n=4, hint=(0, 1, 0))
        f.tube("horn", "horn", [(0.036, 0.046, -0.030), (0.072, 0.094, -0.060), (0.070, 0.146, -0.064), (0.044, 0.180, -0.044)], [0.024, 0.022, 0.014, 0], n=5, hint=(0, 0, 1), hide="a")
        f.stud("cheek_spike", "scale", (0.060, -0.010, -0.036), (1, -0.15, -0.5), 0.030, 0.066, n=4)
        for z in (0.070, 0.118):
            f.stud("fang", "white", (0.036 - (z - 0.07) * 0.3, -0.012, z), (0, -1, 0.1), 0.010, 0.026, n=4)
    f.stud("crest", "scale_dark", (0, 0.046, -0.020), (0, 1, -0.6), 0.028, 0.064, n=4)
# wings: arm from the shoulder to the wrist, one finger down to the ground with the golden claw, one along the back edge
with f.both_sides():
    shoulder, wrist = np.array((0.110, 0.318, 0.030)), np.array((0.216, 0.396, -0.120))
    ground, back = np.array((0.292, 0.050, -0.070)), np.array((0.268, 0.176, -0.290))
    f.tube("wing_arm", "scale", [shoulder, (0.158, 0.372, -0.026), wrist], [0.052, 0.034, 0.028], n=6, hint=(0, 0, 1), hide="a")
    f.tube("wing_finger", "scale", [wrist, (0.286, 0.262, -0.104), ground], [0.028, 0.021, 0.015], n=5, hint=(1, 0, 0))
    f.tube("wing_finger", "scale", [wrist, (0.268, 0.306, -0.246), back], [0.026, 0.018, 0], n=5, hint=(1, 0, 0), hide="a")
    f.tube("wing_claw", "gold", [(0.291, 0.066, -0.072), (0.293, 0.020, -0.056), (0.262, 0.014, -0.006)], [0.018, 0.020, 0], n=5, hint=(1, 0, 0))
    edge = [np.array(p) for p in ((0.120, 0.300, 0.020), (0.196, 0.226, -0.040), (0.246, 0.140, -0.062), ground, (0.272, 0.160, -0.138), (0.268, 0.190, -0.214), back, (0.268, 0.306, -0.246))]
    inner = [p - (0.010, 0, 0) for p in edge]
    n = len(edge)
    f.add("membrane", ["belly" if k in (0, 2, 4, 6) else "belly_dark" for k in range(n - 1)] * 2 + ["belly"] * (n + 1), [wrist, *edge, wrist - (0.010, 0, 0), *inner],
          [*[(0, k + 1, k + 2) for k in range(n - 1)], *[(n + 1, n + 1 + k + 2, n + 1 + k + 1) for k in range(n - 1)], *[(k + 1, n + 1 + k + 1, n + 1 + k + 2, k + 2) for k in range(n - 1)], (0, n + 1, n + 2, 1), (n, n + 1 + n, n + 1, 0)])
spine = [np.array(p) for p in ((0, 0.306, -0.220), (0, 0.262, -0.300), (0, 0.160, -0.344), (0, 0.064, -0.336), (0, 0.032, -0.274), (0, 0.040, -0.206))]
thick = [0.090, 0.064, 0.046, 0.030, 0.020, 0]
f.tube("tail", ["scale", "scale", "scale_dark", "scale", "gold"], spine, thick, n=7, hint=(1, 0, 0), hide="a")
for at, out, size in ((0.55, (0, 0.8, -0.6), 0.036), (1.1, (0, 0.4, -0.9), 0.032), (1.75, (0, 0.1, -1), 0.027), (2.5, (0, -0.1, -1), 0.022)):
    k = int(at); t = at - k; out = np.array(out) / np.linalg.norm(out)
    f.stud("tail_spike", "horn", spine[k] * (1 - t) + spine[k + 1] * t + out * (thick[k] * (1 - t) + thick[k + 1] * t) * 0.80, out, size, size * 1.35, n=4)
f.tube("harness", "leather", [(0.124, 0.410, 0.050), (0.138, 0.340, 0.134), (0.082, 0.316, 0.214), (-0.082, 0.316, 0.214), (-0.138, 0.340, 0.134), (-0.124, 0.410, 0.050)], [(0.012, 0.024)] * 6, n=4, hint=(0, 1, 0), hide="ab")
with f.both_sides():
    buckle(f, "gold", "leather", (0.106, 0.326, 0.198), (0.026, 0.026), (0.70, 0, -0.7), (0, 1, 0.1), 0.026)

# ---- rider ----
with in_saddle(f, -0.010):
    f.rings("saddle", "leather", [(0.310, 0.156, 0.140), (0.372, 0.142, 0.140), (0.398, 0.100, 0.110)], n=9, hide="a")
    riding_legs(f, "black", "plate", "gold", "boot", "plate_dark")
    f.rings("chest", lambda band, side: "gold" if band in (1, 3) else "plate" if side % 2 else "plate_dark", [(0.390, 0.122, 0.102), (0.470, 0.108, 0.092), (0.482, 0.110, 0.094), (0.548, 0.136, 0.110), (0.560, 0.138, 0.110), (0.632, 0.132, 0.098), (0.676, 0.078, 0.066)], n=10, hide="ab")
    cloak(f, "wine", "wine_dark", "gold", "lining", [(0.690, 0.120, -0.070, 0.000), (0.560, 0.222, -0.156, -0.030), (0.440, 0.258, -0.226, -0.070), (0.320, 0.292, -0.274, -0.104), (0.284, 0.300, -0.284, -0.108)], edge=0.07)
    neck(f, "skin")
    standing_collar(f, "plate", "gold", low=0.660, high=0.744, wide=0.080, deep=0.076)
    fur_mantle(f, "fur", "fur_dark", y=0.632, wide=0.206, deep=0.138, first=32, counts=(11,), drop=0.076, back=0.050, width=0.062, n=10)
    # winged clasp
    f.gem("clasp", "rune", (0, 0.590, 0.150), (0, 1, 0), 0.026, 0.074, n=4)
    with f.both_sides():
        for y0, x1, y1 in ((0.592, 0.110, 0.636), (0.578, 0.082, 0.596)):
            lock(f, "gold", [(0.014, y0, 0.148), (x1 * 0.6, y0 + 0.004, 0.156), (x1, y1, 0.140)], [0.013, 0.021, 0], 0.5, out=(0, 0, 1), name="clasp_wing")

    hand = np.array([-0.290, 0.520, 0.120])
    plated_arm(f, "black", "plate", "gold", "boot", (-0.256, 0.500, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.24, thick=1.02)
    with f.at(hand, aimed((0.0, 1, 0.0), (0.3, 0, 1))):
        pole(f, "black", "gold", -0.330, 0.330, 0.019)
        with f.both_sides():
            lock(f, "gold", [(0.010, 0.312, 0), (0.054, 0.330, 0), (0.066, 0.396, 0)], [0.018, 0.024, 0], 0.6, out=(0, 0, 1), name="spear_wing")
        f.gem("spear_gem", "rune", (0, 0.324, 0.020), (0, 1, 0), 0.022, 0.060, n=4)
        spear_head(f, "plate", "plate_dark", 0.330, long=0.350, wide=0.056, thick=0.026, low=0.24)
        for y, s in ((0.424, 0.020), (0.486, 0.013), (0.530, 0.010)):
            f.gem("spear_rune", "rune", (0, y, 0.020 - (y - 0.41) * 0.10), (0, 1, 0), s * 0.8, s * 2.4, n=4)
    plated_arm(f, "black", "plate", "gold", "boot", (0.250, 0.490, 0.010), (0.080, 0.460, 0.180), 1, axis=(1, 0.2, 0), out=(-0.2, 0, 1), grip=1.20, thick=1.02)

    with f.at((0.0, 0.862, 0.012), turned(x=-9), 1.0):
        head(f, ears=False)
        plain_face(f, "iris", "brow", slant=0.18, frown=0.014, open=0.020, wide=0.032, thick=0.015)
        f.decal("mouth", "lip", [(-0.024, -0.092), (0.0, -0.096), (0.028, -0.086), (0.0, -0.089)], "head", 0.004)
        hair_cap(f, "hair", grow=0.012, puff=0.010, hairline=0.084, nape=-0.090)
        wisps(f, ["hair", "hair_light"], [
            (8, 38, 72, 40, 4, 0.056, 1.20, "hair_light"), (4, -34, 72, 42, 12, 0.056, 1.20, ["hair_light", "hair", "hair"]), (-8, 12, 72, 42, 13, 0.058, 1.17, "hair"), (30, 64, 76, 58, 26, 0.054, 1.44, "hair"),
            (-46, -70, 74, 30, -16, 0.058, 1.30, "hair_light"), (66, 78, 70, 20, -24, 0.060, 1.34, "hair"),
            (92, 104, 72, 18, -10, 0.066, 1.56, "hair_light"), (-92, -104, 72, 18, -10, 0.066, 1.56, "hair"), (130, 142, 76, 24, 0, 0.070, 1.56, "hair"), (-130, -142, 76, 24, 0, 0.070, 1.56, "hair_light"),
        ])
        f.stud("crown", "hair_light", (0, 0.196, 0), (0, 1, 0), 0.080, 0.024, n=8)
        # long hair in broad curved locks down the back
        for i, (a, x1, low, wide) in enumerate(((180, 0.0, -0.500, 0.074), (150, 0.090, -0.420, 0.070), (-150, -0.096, -0.440, 0.070), (118, 0.176, -0.300, 0.064), (-118, -0.180, -0.310, 0.064))):
            s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
            sway = 0.030 * (1 if i % 2 else -1)
            f.tube("long_lock", ["hair_light" if i % 2 else "hair", "hair", "hair_light" if i % 2 == 0 else "hair", "hair"], [(s * 0.110, 0.110, c * 0.110), (s * 0.186, 0.000, c * 0.186), (x1 + sway, low * 0.40, -0.216), (x1 - sway, low * 0.74, -0.226), (x1 * 1.15 + sway * 1.6, low, -0.262)], [(0.040, 0.030), (wide, 0.044), (wide * 1.05, 0.044), (wide * 0.74, 0.034), 0], n=5, hint=(s, 0, c), hide="a")

f.run()
