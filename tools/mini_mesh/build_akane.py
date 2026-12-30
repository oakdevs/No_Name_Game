"""Board miniature of Akane, the shrine guardian: rose hair with camellias, white kimono, red hakama, staff with two bells."""
from kit import *
from bodice import bodice, sleeve

PAINTS = {
    "skin_shadow": ("Skin", "#b06752"),
    "skin": ("Skin", "#efad83"), "lip": ("Skin", "#b85058"),
    "hair": ("Hair", "#c45760"), "hair_dark": ("Hair", "#902a3f"), "hair_light": ("Hair", "#ec9294"),
    "white": ("Cloth", "#ffffff"), "cream": ("Cloth", "#f4eadb"), "cream_dark": ("Cloth", "#dccdb8"), "leaf_print": ("Cloth", "#cdb48e"),
    "red": ("Cloth", "#c03c40"), "red_dark": ("Cloth", "#a63640"), "wood": ("Cloth", "#9a6a48"), "leaf": ("Cloth", "#6a7a44"), "dark": ("Cloth", "#2a181c"), "iris": ("Cloth", "#c8443c"),
    "gold": ("Metal", "#eec66c"), "bell": ("Metal", "#dcb87c"),
}
f = Figure("mini_shrine_guardian", MATTE, PAINTS, source="tools/mini_mesh/build_akane.py")

feet(f, "cream", "red_dark", x=0.105, top=0.125, wide=0.062)
with f.both_sides():
    f.rings("sandal", "red_dark", [(0.0, 0.070, 0.096, 0.105, 0.022), (0.030, 0.070, 0.096, 0.105, 0.022)], n=8, square=0.75)
    f.plate("thong", "red", [(-0.050, -0.012), (0.050, -0.012), (0.044, 0.010), (-0.044, 0.010)], (0.105, 0.064, 0.082), (1, 0, 0), (0, 0.75, -0.66), 0.014)
f.rings("hakama", lambda band, side: "red" if side % 2 else "red_dark", [
    (0.112, 0.208, 0.180), (0.250, 0.176, 0.152), (0.380, 0.134, 0.114), (0.480, 0.098, 0.084),
], n=16, fold=[0.05, 0.045, 0.03, 0.0], hide="b")
# white jacket ends below the sash, open in front
f.rings("jacket_hem", lambda band, side: "red" if side == 2 else "cream" if side % 2 else "cream_dark", [(0.318, 0.186, 0.158, 0, -0.012), (0.400, 0.146, 0.124, 0, -0.008), (0.470, 0.106, 0.090)], n=12, hide="ab")
# Red binding continues into the diagonal white lapel over the obi.
bodice(f, (530, 104, 90), "cream", "cream_dark", "red", [
    (0, 565, 124), (16, 576, 143), (60, 598, 152), (102, 612, 121),
    (124, 596, 62), (108, 593, -22), (74, 598, -65), (40, 605, -77), (0, 614, -82),
], depth=0.98)
stripe(f, "red", [(0.002, 0.562), (-0.015, 0.551), (-0.031, 0.543)], "bodice", 0.005)
with f.both_sides():
    stripe(f, "leaf_print", [(0.024, 0.545), (0.043, 0.557), (0.061, 0.568), (0.092, 0.584)], "bodice", 0.004, 0.006)
f.rings("obi", ["gold", "red_dark", "red", "gold"], [(0.450, 0.114, 0.098), (0.464, 0.113, 0.097), (0.500, 0.110, 0.096), (0.538, 0.113, 0.107), (0.552, 0.115, 0.119)], n=12, hide="ab")
with f.both_sides():           # rope bow
    f.tube("bow", "gold", [(0.004, 0.508, 0.116), (0.034, 0.536, 0.112), (0.066, 0.522, 0.104), (0.060, 0.494, 0.106), (0.006, 0.500, 0.116)], [0.010] * 5, n=4, hide="ab")
f.stud("bow_knot", "gold", (0, 0.504, 0.100), (0, 0, 1), 0.024, 0.036)
for x in (-0.022, 0.022):
    tassel(f, "gold", "bell", (x, 0.492, 0.122), 0.110, 0.019)

# right hand on the staff
grip = np.array([-0.250, 0.520, 0.145])
sleeve(f, (-0.100, 0.622, 0.0), (-0.182, 0.535, 0.010), (-0.206, 0.520, 0.050), "cream", "red")
bell_sleeve(f, "cream", "red", (-0.190, 0.528, 0.015), (-0.234, 0.520, 0.108), 0.050, 0.068, 0.200, "cream_dark")
fist(f, "skin", grip, (0, 1, 0), -1, 1.0, out=(-0.2, 0, 1))
with f.at((grip[0], 0, grip[2])):
    f.tube("staff", "wood", [(0, 0, 0), (0, 0.980, 0), (0, 1.030, 0), (0, 1.052, 0)], [0.0165, 0.0165, 0.025, 0.010], n=6)
    f.tube("rope", "red", [(0, 0.936, 0), (0, 0.994, 0)], [0.025, 0.025], n=6)
    f.tube("rope", "red", [(-0.015, 0.975, 0.014), (-0.052, 0.985, 0.014), (-0.070, 0.945, 0.014), (-0.068, 0.900, 0.014)], [0.010] * 4, n=4)
    f.tube("rope", "red", [(0.016, 0.965, 0.020), (0.026, 0.920, 0.034), (0.026, 0.880, 0.040)], [0.010] * 3, n=4)
    for x, y, z in ((-0.068, 0.850, 0.016), (0.026, 0.828, 0.052)):
        f.rings("bell", ["bell", "bell", "gold", "bell", "bell"], [(y - 0.050, 0.014, 0.014, x, z), (y - 0.032, 0.040, 0.040, x, z), (y - 0.006, 0.050, 0.050, x, z), (y + 0.006, 0.050, 0.050, x, z), (y + 0.034, 0.036, 0.036, x, z), (y + 0.056, 0.012, 0.012, x, z)], n=7)
        f.plate("bell_slit", "dark", [(-0.006, -0.026), (0.006, -0.026), (0.006, 0.0), (-0.006, 0.0)], (x, y - 0.008, z + 0.036), (1, 0, 0), (0, 1, 0.35), 0.014)
    tassel(f, "red", "gold", (-0.066, 0.800, 0.014), 0.120, 0.021)
# left arm hangs down
sleeve(f, (0.100, 0.622, 0.0), (0.180, 0.520, 0.0), (0.196, 0.480, 0.012), "cream", "red")
bell_sleeve(f, "cream", "red", (0.186, 0.505, 0.002), (0.222, 0.400, 0.066), 0.052, 0.072, 0.110, "cream_dark")
fist(f, "skin", (0.232, 0.362, 0.082), (0, 0.4, 1), 1, 0.92, out=(0.3, -1, 0.2))
for side in (-1, 1):
    knot(f, "gold", (side * 0.154, 0.588, 0.049), (side * 0.5, 0.3, 1), 0.021)

with in_head(f):
    head(f)
    face(f, "iris", "hair_dark", slant=0.14, open=0.90, frown=0.006)
    hair_cap(f, "hair_dark", grow=0.014, puff=0.020, hairline=0.092, crown="hair")
    strands(f, ["hair", "hair_light"], [
        (-4, -10, 8, 0.050, 0.02), (-26, -34, 2, 0.050, 0.03), (18, 14, 6, 0.050, 0.02), (38, 38, 4, 0.050, 0.03), (-54, -64, -14, 0.056, 0.06), (58, 66, -14, 0.056, 0.06), (-80, -86, -36, 0.058, 0.14), (82, 86, -36, 0.058, 0.14),
        (114, 114, -26, 0.072, 0.18), (152, 150, -30, 0.074, 0.14), (198, 196, -30, 0.074, 0.14), (242, 238, -26, 0.072, 0.18),
    ], size=(0.204, 0.220, 0.180))
    for side in (-1, 1):
        spot = np.array([side * 0.158, 0.086, 0.120])
        out = unit((side * 0.75, 0.25, 0.8))
        for a in (-0.5, 0.5, 1.6):
            d = unit((side * np.cos(a), np.sin(a) + 0.2, -0.3))
            lock(f, "leaf", [spot + d * 0.020, spot + d * 0.056, spot + d * 0.096], [0.012, 0.022, 0], 0.4, out=out, name="leaf")
        flower(f, "white", "gold", spot + out * 0.012, out, 0.054, 5)
        knot(f, "red", (side * 0.172, 0.006, 0.112), out, 0.030, 4)
        tassel(f, "red", "gold", (side * 0.180, -0.020, 0.116), 0.110, 0.021)
waves(f, ["hair", "hair_light", "hair", "hair_light", "hair"], [
    ((-0.150, 0.880, -0.070), (-0.215, 0.360, -0.130), 0.084, 1), ((-0.070, 0.880, -0.130), (-0.115, 0.290, -0.220), 0.080, -1), ((0.010, 0.880, -0.140), (0.010, 0.250, -0.240), 0.084, 1),
    ((0.080, 0.880, -0.130), (0.125, 0.300, -0.215), 0.080, 1), ((0.150, 0.880, -0.070), (0.215, 0.370, -0.130), 0.084, -1),
], swing=0.032, count=6)
f.rings("mane", "hair_dark", [(0.400, 0.110, 0.030, 0, -0.160), (0.600, 0.140, 0.045, 0, -0.120), (0.800, 0.130, 0.060, 0, -0.085)], n=8, hide="b")
with f.both_sides():
    lock(f, "hair_light", [(0.132, 0.800, 0.080), (0.122, 0.690, 0.108), (0.104, 0.600, 0.120), (0.112, 0.500, 0.126)], [0.022, 0.028, 0.022, 0], 0.7, out=(0.4, 0, 1))

f.run()
