"""Board miniature of Aldric on his white horse: golden hair, winged circlet, blue cloak, sun shield, blue lance, sun caparison."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7c6a7"), "lip": ("Skin", "#bd8d7c"),
    "hair": ("Hair", "#e0ba77"), "hair_dark": ("Hair", "#c69f5f"), "hair_light": ("Hair", "#fbd399"), "brow": ("Hair", "#ab885b"), "feather": ("Hair", "#fbf7f0"),
    "coat": ("Hair", "#e0d8d8"), "coat_dark": ("Hair", "#c6bec2"), "mane": ("Hair", "#beb9c2"), "mane_light": ("Hair", "#cfcbd0"), "muzzle": ("Hair", "#d7cfcf"),
    "plate": ("Metal", "#dbd8dc"), "plate_dark": ("Metal", "#bdb9c2"), "steel": ("Metal", "#efecf3"), "gold": ("Metal", "#fbc35f"), "gold_dark": ("Metal", "#d8a830"), "sapphire": ("Metal", "#51a2e8"),
    "blue": ("Cloth", "#5274be"), "blue_dark": ("Cloth", "#3968ac"), "lining": ("Cloth", "#205191"), "leather": ("Cloth", "#9a7867"), "leather_dark": ("Cloth", "#84645c"),
    "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#5f9ee8"),
}
f = Figure("mini_aldric", MATTE, PAINTS, source="tools/mini_mesh/build_aldric.py")

horse(f, "coat", "coat_dark", "mane", "leather_dark", "muzzle", "sapphire", "mane_light", crest=False)
# caparison: flanks with a sun behind the leg, breast cloth, plates down the neck, face guard
side_cloth(f, "blue", "gold", -0.294, -0.100, 0.424, 0.234)
side_cloth(f, "blue", "gold", 0.010, 0.136, 0.420, 0.236, name="front_cloth")
with f.both_sides():
    sun(f, "gold", "gold_dark", (0.144, 0.322, -0.197), (1, 0.06, 0), 0.066, rays=6)
f.plate("bib_rim", "gold", [(-0.082, 0.0), (0.082, 0.0), (0.074, -0.090), (0, -0.166), (-0.074, -0.090)], (0, 0.420, 0.232), (1, 0, 0), (0, 1, -0.06), 0.014)
f.plate("bib", "blue", [(-0.068, -0.012), (0.068, -0.012), (0.061, -0.084), (0, -0.146), (-0.061, -0.084)], (0, 0.420, 0.238), (1, 0, 0), (0, 1, -0.06), 0.014)
sun(f, "gold", "gold_dark", (0, 0.352, 0.262), (0, 0.06, 1), 0.066, rays=6)
a, b = np.array((0, 0.416, 0.144)), np.array((0, 0.622, 0.242))
f.tube("neck_plates", ["gold", "plate", "gold", "plate", "gold", "plate"], [a + (b - a) * t for t in (0.0, 0.08, 0.34, 0.42, 0.68, 0.76, 1.0)],
       [(0.106, 0.132), (0.103, 0.128), (0.089, 0.116), (0.087, 0.114), (0.075, 0.100), (0.073, 0.098), (0.061, 0.082)], n=8, hint=(0, 0.5, 1), hide="ab")
with f.at(*HORSE_HEAD):
    f.plate("chamfron_rim", "gold", [(-0.040, -0.040), (-0.024, 0.088), (0.024, 0.088), (0.040, -0.040)], (0, 0.062, 0.0), (1, 0, 0), (0, -0.20, 1), 0.020)
    f.gem("horse_gem", "sapphire", (0, 0.074, 0.006), (0, -0.2, 1), 0.020, 0.056, n=4)
    f.tube("bridle", "leather", [(0.052, -0.040, 0.088), (0.047, 0.028, 0.092), (-0.047, 0.028, 0.092), (-0.052, -0.040, 0.088)], [0.009] * 4, n=4, hint=(0, 0, 1))

with in_saddle(f):
    f.rings("saddle", "leather", [(0.330, 0.150, 0.130), (0.372, 0.142, 0.140), (0.398, 0.100, 0.110)], n=9, hide="a")
    riding_legs(f, "plate_dark", "plate", "plate_dark", "leather", "plate")
    cuirass(f, "plate", "plate_dark", rows=((0.390, 0.126, 0.106), (0.450, 0.112, 0.094), (0.575, 0.150, 0.120), (0.632, 0.138, 0.102), (0.676, 0.080, 0.068)), n=10)
    f.rings("belt", "gold", [(0.440, 0.120, 0.102), (0.462, 0.120, 0.102)], n=10)
    cloak(f, "blue", "blue_dark", "gold", "lining", [(0.690, 0.110, -0.070, -0.020), (0.560, 0.196, -0.150, -0.060), (0.470, 0.232, -0.204, -0.078), (0.390, 0.262, -0.250, -0.096), (0.352, 0.270, -0.262, -0.100)], edge=0.08)
    for s in (1, -1):
        pauldron(f, "blue", "gold", s, at=(0.156, 0.622, 0.0), size=1.10, lames=0)
        sun(f, "gold", "gold_dark", (s * 0.206, 0.686, 0.054), (s * 0.5, 0.65, 0.57), 0.044, rays=5)
    neck(f, "skin")
    standing_collar(f, "blue", "gold", low=0.660, high=0.746, wide=0.086, deep=0.080)
    f.stud("brooch", "gold", (0, 0.650, 0.100), (0, 0.2, 1), 0.026, 0.016, n=7)

    hand = np.array([-0.282, 0.520, 0.120])
    plated_arm(f, "plate_dark", "plate", "gold", "leather_dark", (-0.250, 0.500, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.24, thick=1.02)
    with f.at(hand, aimed((0.0, 1, 0.0), (0.3, 0, 1))):
        f.tube("lance", ["gold", "blue", "gold"], [(0, -0.300, 0), (0, -0.272, 0), (0, 0.120, 0), (0, 0.150, 0)], [0.021, 0.019, 0.019, 0.028], n=6)
        f.tube("lance_cone", ["gold", "blue", "blue_dark", "gold"], [(0, 0.146, 0), (0, 0.182, 0), (0, 0.300, 0), (0, 0.440, 0), (0, 0.466, 0)], [0.064, 0.056, 0.046, 0.032, 0.034], n=8)
        sun(f, "gold", "gold_dark", (0, 0.290, 0.044), (0, 0.1, 1), 0.040, rays=5)
        spear_head(f, "steel", "plate_dark", 0.462, long=0.200, wide=0.034, thick=0.024)
    plated_arm(f, "plate_dark", "plate", "gold", "leather_dark", (0.250, 0.500, -0.010), (0.246, 0.430, 0.110), 1, axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1), thick=1.02)
    with f.at(*shield(f, HEATER, "blue", "gold", "leather_dark", (0.292, 0.452, 0.110), (1, 0.10, 0.55), shade="blue_dark", border=0.15, grow=1.18)):
        sun(f, "gold", "gold_dark", (0, 0.006, 0), (0, 0, 1), 0.098, rays=8, tall=1.12)

    with f.at((0.0, 0.868, 0.012), turned(x=-9), 1.02):
        head(f, ears=False)
        plain_face(f, "iris", "brow", slant=0.12, frown=0.010, open=0.022, wide=0.032, thick=0.015)
        f.decal("mouth", "lip", [(-0.022, -0.090), (0.0, -0.097), (0.030, -0.086), (0.0, -0.089)], "head", 0.004)
        hair_cap(f, "hair", grow=0.012, puff=0.008, hairline=0.086, nape=-0.080)
        wisps(f, ["hair", "hair_light"], [
            (4, 46, 72, 40, 6, 0.058, 1.22, ["hair_light", "hair_light", "hair"]), (0, -42, 72, 42, 8, 0.058, 1.22, ["hair", "hair_light", "hair_light"]), (-8, 16, 74, 48, 20, 0.046, 1.18, "hair_dark"),
            (38, 62, 72, 32, -22, 0.056, 1.22, "hair"), (-38, -62, 72, 32, -22, 0.056, 1.22, "hair_dark"),
            (70, 84, 70, 14, -26, 0.062, 1.38, ["hair_light", "hair_light", "hair"]), (-70, -84, 70, 14, -26, 0.062, 1.38, ["hair", "hair", "hair_light"]),
            (102, 114, 74, 14, -14, 0.066, 1.58, "hair_light"), (-102, -114, 74, 14, -14, 0.066, 1.58, "hair_light"), (134, 146, 76, 16, -12, 0.070, 1.62, "hair"), (-134, -146, 76, 16, -12, 0.070, 1.62, "hair"),
            (168, 176, 78, 18, -8, 0.072, 1.66, ["hair_light", "hair_light", "hair"]), (-164, -172, 40, -10, -40, 0.068, 1.26, "hair_dark"), (120, 126, 30, -16, -42, 0.062, 1.24, "hair_dark"), (-120, -126, 30, -16, -42, 0.062, 1.24, "hair_dark"),
        ])
        f.stud("crown", "hair", (0, 0.196, 0), (0, 1, 0), 0.076, 0.022, n=8)
        # circlet with stones and small wings
        f.loft("circlet", "gold", [[p * (1.02, 1, 1.02) for p in skull_ring(y, w, zf, zb, 0.026)] for y, w, zf, zb in ((0.060, 0.146, 0.136, 0.110), (0.082, 0.140, 0.130, 0.110))], "ab")
        f.gem("circlet_gem", "sapphire", (0, 0.076, 0.172), (0, 1, 0), 0.022, 0.056, n=4)
        with f.both_sides():
            for k, (y, long) in enumerate(((0.070, 0.090), (0.094, 0.072))):
                lock(f, "feather", [(0.128, y - 0.012, 0.150), (0.192, y + 0.006, 0.128), (0.236 - 0.016 * k, y + 0.044 + 0.030 * k, 0.096 - long * 0.3)], [0.016, 0.030, 0], 0.45, out=(0.35, 0, 1), name="wing")

f.run()
