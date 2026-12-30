"""Board miniature of the Highland Chieftain: mane of red hair, beard in two braids, blue war paint, wolf pelt with its head on the shoulder, leather, crescent axe."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#ecb59a"), "lip": ("Skin", "#a36c5f"), "war_paint": ("Skin", "#518ccb"),
    "hair": ("Hair", "#d4814d"), "hair_dark": ("Hair", "#b56422"), "hair_light": ("Hair", "#e89a67"), "brow": ("Hair", "#a35c18"),
    "fur": ("Cloth", "#b8b0b9"), "fur_dark": ("Cloth", "#a29da3"), "fur_light": ("Cloth", "#cac2c7"), "leather": ("Cloth", "#917467"), "leather_dark": ("Cloth", "#7d6054"), "coat": ("Cloth", "#856c5f"), "trousers": ("Cloth", "#746464"),
    "boot": ("Cloth", "#a38073"), "sole": ("Cloth", "#85645f"), "dark": ("Cloth", "#1e1a22"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#68a3d8"),
    "steel": ("Metal", "#d7d3d8"), "iron": ("Metal", "#848088"), "gold": ("Metal", "#f4c25f"),
}
f = Figure("mini_highland_chieftain", MATTE, PAINTS, source="tools/mini_mesh/build_highland_chieftain.py")

boots(f, "boot", "sole", x=0.130, wide=0.088, long=0.110, top=0.130, shaft=(0.066, 0.070))
with f.both_sides():
    f.rings("boot_leg", ["boot", "leather", "boot"], [(0.118, 0.066, 0.070, 0.128, -0.004), (0.160, 0.078, 0.082, 0.126, -0.002), (0.204, 0.082, 0.086, 0.125, -0.002), (0.222, 0.076, 0.080, 0.125, -0.002)], n=8, hide="a")
    for a in (-0.6, 0.5):
        f.stud("cuff_stud", "gold", (0.126 + 0.080 * np.sin(a), 0.182, 0.080 * np.cos(a)), (np.sin(a), 0, np.cos(a)), 0.014, 0.012, n=5)
legs(f, "trousers", bottom=0.200, top=0.350, x=0.122, radii=(0.074, 0.086, 0.080))
f.rings("coat", lambda band, side: "gold" if band == 0 else "leather" if side % 2 else "coat", [
    (0.300, 0.200, 0.156), (0.320, 0.197, 0.153), (0.392, 0.172, 0.136), (0.448, 0.146, 0.118), (0.510, 0.150, 0.124), (0.575, 0.168, 0.132), (0.640, 0.160, 0.112), (0.690, 0.084, 0.070)], n=12, hide="b")
for x in (-0.026, 0.026):
    stripe(f, "gold", [(x * 1.3, 0.300, 0.007), (x * 1.25, 0.320, 0.007), (x * 1.1, 0.392, 0.006), (x, 0.430, 0.006)], "coat", lift=0.006)
belt(f, "leather", "gold", y=0.446, rx=0.156, rz=0.130, high=0.050)
strap(f, "leather_dark", (-0.112, 0.620), (0.108, 0.480), "coat", 0.022, 0.012, 5)
strap(f, "leather_dark", (0.112, 0.620), (-0.108, 0.480), "coat", 0.022, 0.012, 5)
f.stud("clasp", "gold", (0, 0.556, 0.140), (0, 0.1, 1), 0.040, 0.016, n=8)
f.rings("collar", ["leather_dark", "gold"], [(0.670, 0.090, 0.080), (0.712, 0.092, 0.084, 0, -0.006), (0.726, 0.096, 0.088, 0, -0.006)], n=10, hide="ab")
fur_mantle(f, "fur", "fur_dark", wide=0.212, first=30, counts=(12, 8), drop=0.086, back=0.080)

# wolf head lying over the left shoulder, muzzle outwards and down
with f.at((0.214, 0.640, 0.070), turned(x=26, y=52), 1.0):
    ring = lambda z, w, hi, lo: [np.array(p) for p in ((0, hi, z), (w, hi * 0.35 + lo * 0.05, z), (w * 0.72, lo, z), (-w * 0.72, lo, z), (-w, hi * 0.35 + lo * 0.05, z))]
    f.loft("wolf", lambda band, side: ("fur", "fur_light", "fur_light", "fur_light")[band] if side in (0, 4) else "fur" if band else "fur_dark", [ring(-0.070, 0.050, 0.052, -0.040), ring(-0.010, 0.066, 0.064, -0.040), ring(0.034, 0.048, 0.044, -0.032), ring(0.060, 0.030, 0.022, -0.026), ring(0.118, 0.022, 0.010, -0.022)])
    f.stud("wolf_nose", "dark", (0, 0.004, 0.114), (0, 0.4, 1), 0.017, 0.012, n=5)
    with f.both_sides():
        f.stud("wolf_ear", "fur_dark", (0.040, 0.052, -0.030), (0.45, 1, -0.4), 0.026, 0.056, n=4)
        f.gem("wolf_eye", "dark", (0.034, 0.030, 0.038), (1, 0.5, -0.5), 0.008, 0.036, n=4)
        f.stud("wolf_fang", "white", (0.018, -0.020, 0.094), (0.1, -1, 0.1), 0.010, 0.034, n=4)

def sleeve(elbow, hand, side, axis, out):
    elbow, hand, shoulder = np.array(elbow), np.array(hand), np.array([side * 0.166, 0.600, 0.0])
    d = hand - elbow
    arm(f, "leather_dark", [shoulder, elbow, elbow + d * 0.40], [0.062, 0.068, 0.058])
    f.tube("bracer", ["gold", "leather", "gold"], [elbow + d * t for t in (0.10, 0.22, 0.62, 0.74)], [0.072, 0.070, 0.064, 0.066], n=8)
    f.stud("bracer_stud", "gold", elbow + d * 0.44 + (side * 0.046, 0.0, 0.046), (side, 0, 1), 0.014, 0.014, n=5)
    fist(f, "skin", hand, axis, side, 1.36, out)
hand = np.array([-0.262, 0.500, 0.138])
sleeve((-0.258, 0.486, -0.006), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((-0.02, 1, 0.0), (0.25, 0, 1))):
    f.tube("shaft", ["leather", "leather_dark", "leather", "leather_dark"], [(0, -0.250, 0), (0, -0.170, 0), (0, 0.040, 0), (0, 0.130, 0), (0, 0.300, 0)], [0.021, 0.022, 0.022, 0.022, 0.022], n=6)
    f.gem("foot", "gold", (0, -0.264, 0), (0, 1, 0), 0.038, 0.076, n=6)
    f.tube("axe_eye", "gold", [(0, 0.270, 0), (0, 0.350, 0)], [0.038, 0.038], n=6)
    # crescent: iron cheek with a gold knot, bright edge with two horns
    f.loft("cheek", "iron", [[np.array(p) for p in ((x, hi, 0.0), (x, (hi + lo) / 2, t), (x, lo, 0.0), (x, (hi + lo) / 2, -t))] for x, hi, lo, t in ((-0.020, 0.334, 0.286, 0.026), (-0.064, 0.386, 0.234, 0.018), (-0.100, 0.440, 0.190, 0.012))])
    f.tube("axe_edge", "steel", [(-0.046, 0.500, 0), (-0.086, 0.446, 0), (-0.112, 0.372, 0), (-0.118, 0.310, 0), (-0.112, 0.248, 0), (-0.086, 0.176, 0), (-0.046, 0.126, 0)], [(0, 0), (0.022, 0.011), (0.030, 0.014), (0.033, 0.015), (0.030, 0.014), (0.022, 0.011), (0, 0)], n=4, hint=(0, 0, 1), turn=0.0)
    for s in (1, -1):
        with f.at((-0.060, 0.310, 0.017 * s), turned(y=0 if s > 0 else 180)):
            star(f, "gold", "gold", (0, 0, 0), (0, 0, 1), 3, 0.036, 0.013, 0.008)
sleeve((0.274, 0.466, -0.006), (0.300, 0.352, 0.050), 1, (0, 0.3, 1), (0.3, -1, 0.2))

with f.at((0.0, 0.876, 0.014), turned(x=-10), 0.98):
    head(f)
    f.stud("nose", "skin", (0, -0.042, 0.133), (0, 0.10, 1), 0.020, 0.024, n=4)
    plain_face(f, "iris", "brow", slant=0.14, frown=0.018, open=0.019, wide=0.030, thick=0.021)
    for x0, y0, x1, y1, w in ((0.040, 0.034, 0.084, 0.090, 0.008), (0.070, -0.040, 0.122, -0.006, 0.007), (0.070, -0.064, 0.124, -0.034, 0.007)):
        f.decal("war_paint", "war_paint", [(x0, y0 - w), (x1, y1 - w), (x1, y1 + w), (x0, y0 + w)], "head", 0.0045)
    beard(f, "hair", "hair_dark", ((-0.100, 0.124, 0.142, 0.060), (-0.146, 0.114, 0.156, 0.050), (-0.196, 0.066, 0.150, 0.064), (-0.244, 0.020, 0.126, 0.096)))
    with f.both_sides():
        lock(f, "hair", [(0.138, 0.016, 0.056), (0.134, -0.060, 0.086), (0.096, -0.130, 0.124)], [0.018, 0.034, 0.010], 0.6, name="sideburn")
        lock(f, "hair_light", [(0.002, -0.066, 0.146), (0.046, -0.076, 0.152), (0.090, -0.112, 0.142)], [0.014, 0.024, 0], 0.7, out=(0, 0.3, 1), name="moustache")
        braid(f, "hair", "hair_dark", "gold", [(0.070, -0.130, 0.140), (0.078, -0.180, 0.158), (0.080, -0.230, 0.166), (0.080, -0.276, 0.164)], wide=0.030, tip=0.070)
    lock(f, "hair_light", [(0, -0.120, 0.150), (0, -0.176, 0.166), (0, -0.244, 0.142)], [0.022, 0.040, 0], 0.6, name="beard_lock")
    mouth_line(f, "lip", [(-0.022, -0.098), (0.022, -0.098)], thick=0.006, lift=0.012)
    # mane: swept up from the forehead, falling over the shoulders
    hair_cap(f, "hair_dark", grow=0.016, puff=0.016, hairline=0.092, nape=-0.100)
    items = [
        (-22, -46, 24, 54, 50, 0.056, 1.40, "hair"), (20, 40, 24, 54, 52, 0.056, 1.42, "hair"), (0, -8, 24, 58, 68, 0.058, 1.38, "hair_light"), (42, 72, 24, 40, 30, 0.056, 1.50, "hair_light"), (-42, -72, 24, 40, 30, 0.056, 1.50, "hair"),
    ]
    for k, a in enumerate((72, 98, 124, 150)):
        for s in (1, -1):
            items.append((s * a, s * (a + 12), 50, 8, 6 - 10 * (k % 2), 0.066, 1.66 - 0.10 * (k % 2), ["hair", "hair_light" if k % 2 else "hair", "hair"]))
            items.append((s * (a - 4), s * (a + 6), 24, -20, -42, 0.066, 1.46, "hair_dark" if k % 2 else "hair"))
    wisps(f, ["hair"], items)
    wisps(f, ["hair"], [(150, 144, 30, -34, -60, 0.078, 1.66, "hair_light"), (-150, -144, 30, -34, -60, 0.078, 1.66, "hair"), (180, 184, 40, -30, -62, 0.086, 1.80, ["hair_light", "hair", "hair_dark"]), (166, 172, 60, 24, 0, 0.076, 1.46, "hair_light"), (-162, -170, 60, 20, -6, 0.076, 1.44, "hair")])
    f.stud("crown", "hair", (0, 0.198, -0.006), (0, 1, 0), 0.080, 0.026, n=8)

f.run()
