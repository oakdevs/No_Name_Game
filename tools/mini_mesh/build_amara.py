"""Board miniature of Amara, the sorceress: heavy wine-red curls, purple gown, star crystal and closed book."""
from kit import *
from bodice import bodice, sleeve

PAINTS = {
    "skin_shadow": ("Skin", "#985230"),
    "skin": ("Skin", "#d88351"), "lip": ("Skin", "#a04a52"),
    "hair": ("Hair", "#862b58"), "hair_dark": ("Hair", "#541639"), "hair_light": ("Hair", "#c05179"),
    "violet": ("Cloth", "#803b91"), "violet_dark": ("Cloth", "#582568"), "dark": ("Cloth", "#2c1636"),
    "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#9a5ae0"), "paper": ("Cloth", "#f3e6c8"),
    "gold": ("Metal", "#f4cc68"),
}
f = Figure("mini_amara", {**MATTE, "Star": ("#a868f0", 0.0, 0.25, 0.22)}, PAINTS, source="tools/mini_mesh/build_amara.py")

feet(f, "violet_dark", "gold", x=0.110)
f.rings("gown", lambda band, side: "gold" if band == 0 else "violet" if side % 2 else "violet_dark", [
    (0.092, 0.248, 0.212, 0, -0.005), (0.150, 0.226, 0.196, 0, -0.005), (0.320, 0.160, 0.142), (0.420, 0.120, 0.102), (0.500, 0.088, 0.076),
], n=12, hide="b")
for sx in (-1, 1):
    stripe(f, "gold", [(sx * 0.054, 0.150), (sx * 0.037, 0.320), (sx * 0.026, 0.420), (sx * 0.018, 0.500)], "gown", 0.007)
with f.both_sides():      # arch above the hem
    f.decal("arch", "gold", [(0.003, 0.152), (0.012, 0.152), (0.046, 0.186), (0.046, 0.198), (0.020, 0.186)], "gown")
for outline in ([(0, 0.262), (0.009, 0.293), (0, 0.330), (-0.009, 0.293)], [(-0.026, 0.296), (0, 0.287), (0.026, 0.296), (0, 0.305)]):
    f.decal("gown_star", "gold", outline, "gown", 0.007)
moon = [(np.cos(a) * 0.024, np.sin(a) * 0.024) for a in np.radians(np.linspace(87, 327, 8))] + [(0.009 + np.cos(a) * 0.016, 0.0045 + np.sin(a) * 0.016) for a in np.radians(np.linspace(302, 112, 6))]
f.emblem("gown_moon", "gold", [(x, 0.226 + y) for x, y in moon], "gown")
# Gold bound sweetheart neckline above a star-embroidered panel.
bodice(f, (490, 88, 76), "violet", "violet_dark", "gold", [
    (0, 577, 134), (12, 590, 149), (58, 609, 157), (103, 602, 131),
    (124, 591, 63), (109, 593, -23), (75, 596, -66), (42, 596, -78), (0, 596, -85),
])
with f.both_sides():
    stripe(f, "gold", [(0.036, 0.505), (0.047, 0.540), (0.058, 0.555), (0.069, 0.566), (0.085, 0.590)], "bodice", 0.004, 0.008)
    f.decal("leaf", "gold", [(0.029, 0.564), (0.038, 0.581), (0.061, 0.589), (0.052, 0.575)], "bodice", 0.007)
for axis, h in (((0, 1, 0), 0.043), ((1, 0, 0), 0.041), ((1, 1, 0), 0.030), ((-1, 1, 0), 0.030)):
    f.gem("bodice_star", "gold", (0, 0.558, 0.132), axis, 0.010, h, n=4)
f.rings("collar", ["gold", "violet_dark", "gold"], [(0.661, 0.066, 0.084), (0.671, 0.062, 0.071), (0.714, 0.062, 0.058), (0.728, 0.066, 0.062)], n=10, hide="ab")
for axis, h in (((0, 1, -0.3), 0.056), ((1, 0, 0), 0.045)):
    f.gem("collar_star", "gold", (0, 0.687, 0.073), axis, 0.012, h, n=4)
belt(f, "gold", y=0.500, rx=0.102, rz=0.095, high=0.030)
for axis, tall in (((0, 1, 0), 0.086), ((1, 0, 0), 0.104), ((1, 1, 0), 0.070), ((-1, 1, 0), 0.070)):
    f.gem("belt_star", "gold", (0, 0.500, 0.102), axis, 0.017, tall, n=4)

# the star floats above the open right hand
sleeve(f, (-0.100, 0.622, 0.0), (-0.175, 0.545, 0.010), (-0.200, 0.530, 0.050), "violet", "gold")
bell_sleeve(f, "violet", "gold", (-0.184, 0.532, 0.015), (-0.228, 0.590, 0.110), 0.046, 0.066, 0.190, "violet_dark")
arm(f, "skin", [(-0.212, 0.565, 0.080), (-0.240, 0.612, 0.134)], [0.026, 0.024], n=6)
palm(f, "skin", (-0.250, 0.630, 0.160), (-0.45, 0.10, 0.75), side=-1)
with f.at((-0.272, 0.752, 0.185), turned(y=-18)):
    for axis, tall, thick in (((0, 1, 0), 0.200, 0.030), ((1, 0, 0), 0.170, 0.030), ((1, 1, 0), 0.142, 0.026), ((-1, 1, 0), 0.142, 0.026)):
        f.gem("star", "Star", (0, 0, 0), axis, thick, tall, n=4)

# closed book under the left arm
sleeve(f, (0.100, 0.622, 0.0), (0.178, 0.520, -0.005), (0.196, 0.480, 0.030), "violet", "gold")
bell_sleeve(f, "violet", "gold", (0.186, 0.505, -0.005), (0.206, 0.420, 0.085), 0.048, 0.066, 0.130, "violet_dark")
fist(f, "skin", (0.204, 0.392, 0.112), (0.1, 0.3, 1), 1, 0.92, out=(0.4, -1, 0))
with f.at((0.166, 0.480, 0.140), turned(x=-6, y=24, z=8)):
    f.box("book", "violet_dark", (0, 0, 0), (0.054, 0.090, 0.024))
    f.box("pages", "paper", (-0.004, 0.004, 0), (0.054, 0.090, 0.017))
    for x, y in ((0.040, 0.076), (0.040, -0.076), (-0.040, 0.076)):
        f.box("corner", "gold", (x, y, 0), (0.017, 0.017, 0.027))
    f.gem("book_star", "gold", (0, 0, 0.022), (0, 1, 0), 0.016, 0.076, n=4)
    f.gem("book_star", "gold", (0, 0, 0.022), (1, 0, 0), 0.016, 0.062, n=4)

with in_head(f):
    head(f)
    face(f, "iris", "hair_dark", open=0.74, slant=0.12)
    hair_cap(f, "hair_dark", grow=0.016, puff=0.022, hairline=0.092, crown="hair")
    strands(f, ["hair", "hair_light", "hair"], [
        (-10, -30, 14, 0.066, 0.02), (2, 6, 27, 0.050, 0.0), (-46, -62, -4, 0.068, 0.10), (-72, -84, -30, 0.066, 0.20), (16, 28, 20, 0.064, 0.02), (50, 60, 0, 0.068, 0.08), (74, 84, -30, 0.066, 0.20),
        (112, 112, -26, 0.074, 0.16), (152, 150, -30, 0.076, 0.12), (196, 194, -30, 0.076, 0.12), (240, 238, -26, 0.074, 0.16),
    ], size=(0.222, 0.234, 0.186))
    temples(f, "hair_light", wide=0.032)
    for sx in (-1, 1):
        f.gem("earring", "gold", (sx * 0.150, -0.110, 0.078), (0, 1, 0), 0.020, 0.080, n=4)
        f.gem("earring_gem", "iris", (sx * 0.152, -0.110, 0.090), (0, 1, 0), 0.012, 0.046, n=4)
    with f.at((0.186, 0.102, 0.150), turned(y=36, z=140)):
        crescent(f, "gold", 0.062, 0.018)
    f.gem("moon_drop", "iris", (0.212, -0.010, 0.128), (0, 1, 0), 0.015, 0.066, n=4)
# curls that reach below the hips
waves(f, ["hair", "hair_light", "hair", "hair_light", "hair"], [
    ((-0.150, 0.880, -0.070), (-0.220, 0.270, -0.110), 0.086, 1), ((-0.070, 0.880, -0.130), (-0.115, 0.200, -0.215), 0.080, -1), ((0.010, 0.880, -0.140), (0.020, 0.150, -0.245), 0.084, 1),
    ((0.080, 0.880, -0.130), (0.130, 0.210, -0.210), 0.080, 1), ((0.150, 0.880, -0.070), (0.230, 0.280, -0.100), 0.086, -1),
], swing=0.036, count=7)
f.rings("mane", "hair_dark", [(0.300, 0.100, 0.030, 0, -0.170), (0.560, 0.140, 0.045, 0, -0.130), (0.800, 0.130, 0.060, 0, -0.085)], n=8, hide="b")

f.run()
