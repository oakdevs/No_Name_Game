"""Board miniature of Maren, the mage: great plum curls with a silver circlet, violet robe with gold borders, crystal staff and book."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f4be9f"), "lip": ("Skin", "#bd7c7b"),
    "hair": ("Hair", "#9f649a"), "hair_dark": ("Hair", "#894a85"), "hair_light": ("Hair", "#b074a8"), "brow": ("Hair", "#7c3878"),
    "robe": ("Cloth", "#8c68ac"), "robe_dark": ("Cloth", "#785196"), "purple": ("Cloth", "#b078d4"), "purple_dark": ("Cloth", "#9d64be"),
    "leather": ("Cloth", "#a37c6b"), "leather_dark": ("Cloth", "#89645c"), "pole": ("Cloth", "#84707c"), "page": ("Cloth", "#fbecd4"), "dark": ("Cloth", "#201828"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#b47cd8"),
    "gold": ("Metal", "#f4c25f"), "silver": ("Metal", "#dbd8dd"), "gem": ("Metal", "#b867e1"), "gem_light": ("Metal", "#d3a3f7"),
}
f = Figure("mini_maren", {**MATTE, "Crystal": (None, 0.0, 0.2, 0.16)}, {**PAINTS, "ice_light": ("Crystal", "#7ce8fa"), "ice": ("Crystal", "#22c2e6"), "ice_dark": ("Crystal", "#0e90c4")}, source="tools/mini_mesh/build_maren.py")

boots(f, "leather", "leather_dark", x=0.108, wide=0.072, long=0.096, top=0.120)
with f.both_sides():
    f.rings("boot_leg", ["leather", "leather", "leather_dark"], [(0.110, 0.060, 0.064, 0.106, -0.004), (0.150, 0.066, 0.070, 0.106, -0.004), (0.196, 0.060, 0.064, 0.104, -0.004), (0.230, 0.060, 0.064, 0.102, -0.004)], n=8, hide="ab")
f.rings("robe", lambda band, side: "gold" if band == 0 else "robe_dark" if side % 2 else "robe", [
    (0.178, 0.204, 0.176), (0.200, 0.200, 0.172), (0.320, 0.160, 0.138), (0.440, 0.108, 0.092), (0.500, 0.102, 0.088), (0.570, 0.122, 0.102), (0.632, 0.114, 0.082), (0.672, 0.062, 0.056),
], n=14, fold=[0.03, 0.03, 0.02, 0, 0, 0, 0, 0], hide="b")
for sx in (-1, 1):      # gold borders of the open skirt
    stripe(f, "gold", [(sx * 0.094, 0.200, 0.008), (sx * 0.080, 0.320, 0.008), (sx * 0.052, 0.440, 0.007)], "robe", lift=0.006)
tabard(f, "purple", "gold", 0.436, 0.214, wide=0.042, z=(0.100, 0.176), flare=1.25)
belt(f, "leather", "gold", y=0.448, rx=0.116, rz=0.100, high=0.040)
cloak(f, "robe", "robe_dark", "purple", "robe_dark", [(0.660, 0.090, -0.066, -0.030), (0.540, 0.150, -0.124, -0.066), (0.380, 0.206, -0.180, -0.096), (0.178, 0.266, -0.232, -0.116)], hem=False, edge=0.16, wave=0.016)
cape(f, "gold", [(0.180, 0.266, -0.234, -0.118), (0.156, 0.272, -0.238, -0.120)], cols=6, thick=0.018, wave=0.0, name="hem")
drape(f, "capelet", lambda band, i: "purple" if band == 0 else "robe_dark" if (i // 2 + band) % 2 else "robe", [
    (0.540, 0.560, 0.430, 0.186, 0.128, 0.164, -0.008), (0.562, 0.582, 0.456, 0.182, 0.126, 0.160, -0.008), (0.630, 0.640, 0.580, 0.142, 0.106, 0.122, -0.004), (0.672, 0.682, 0.676, 0.094, 0.080, 0.080),
], n=12)
standing_collar(f, "robe", "gold", low=0.650, high=0.738, wide=0.072, deep=0.068)
f.stud("clasp", "silver", (0, 0.616, 0.116), (0, 0.3, 1), 0.034, 0.016, n=8)
f.stud("clasp_gem", "gem", (0, 0.618, 0.128), (0, 0.3, 1), 0.022, 0.014, n=6)

hand = np.array([-0.264, 0.520, 0.136])
arm(f, "robe", [(-0.106, 0.616, 0.0), (-0.196, 0.520, 0.002), (-0.212, 0.506, 0.040)], [0.046, 0.050, 0.048])
bell_sleeve(f, "robe", "gold", (-0.200, 0.516, 0.008), (-0.246, 0.516, 0.098), 0.050, 0.062, 0.050, "robe_dark")
fist(f, "skin", hand, (0, 1, 0), -1, 1.05, out=(-0.2, 0, 1))
with f.at((hand[0], 0, hand[2])):
    pole(f, "pole", "pole", 0.0, 0.900, 0.0175)
    f.tube("socket", ["silver", "silver", "silver"], [(0, 0.880, 0), (0, 0.906, 0), (0, 0.912, 0), (0, 0.944, 0)], [0.032, 0.034, 0.024, 0.030], n=6)
    with f.both_sides():
        f.plate("claw", "silver", [(0.010, 0.930), (0.036, 0.934), (0.070, 1.010), (0.030, 0.980)], (0, 0, -0.012), (1, 0, 0), (0, 1, 0), 0.024, hide="")
    crystal(f, "ice_light", "ice", "ice_dark", (0, 0.940, 0), high=0.235, wide=0.050)
# left hand carries the open book
arm(f, "robe", [(0.106, 0.616, 0.0), (0.190, 0.500, 0.002), (0.176, 0.480, 0.050)], [0.046, 0.050, 0.048])
bell_sleeve(f, "robe", "gold", (0.190, 0.504, 0.006), (0.156, 0.474, 0.098), 0.050, 0.062, 0.050, "robe_dark")
palm(f, "skin", (0.128, 0.470, 0.150), (-0.35, 0.1, 1), (0, 1, 0), 1, 1.05)
book(f, "leather_dark", "gold", "page", (0.110, 0.536, 0.196), (-0.10, 0.62, -0.78), 1.22, 26, gem="gem")

with in_head(f):
    head(f)
    face(f, "iris", "brow", mouth="line", slant=0.15, frown=0.008, open=0.92)
    hair_cap(f, "hair_dark", grow=0.014, puff=0.016, hairline=0.104)
    wisps(f, ["hair", "hair_light"], [      # high waves back from the forehead
        (8, 34, 34, 62, 88, 0.056, 1.24, "hair_light"), (-8, -34, 34, 62, 88, 0.056, 1.24, "hair"), (38, 66, 28, 54, 76, 0.058, 1.30, "hair"), (-38, -66, 28, 54, 76, 0.058, 1.30, "hair_light"),
        (0, 180, 60, 80, 70, 0.060, 1.20, "hair"), (110, 140, 50, 60, 50, 0.064, 1.26, "hair_light"), (-110, -140, 50, 60, 50, 0.064, 1.26, "hair"),
    ], size=(0.178, 0.204, 0.172), thick=0.60)
    f.loft("circlet", "silver", [[np.array([x * (1 + g), y + 0.026 * (z > 0.10) * (abs(x) < 0.06), z * (1 + g)]) for x, _, z in skull_ring(0.0, 0.158, 0.146, 0.150)] for y, g in ((0.058, 0.0), (0.060, 0.045), (0.078, 0.045), (0.080, 0.0))], "ab")
    star(f, "gem", "gem_light", (0, 0.092, 0.158), (0, 0.1, 1), 2, 0.042, 0.026, 0.022)
    # curls beside the face and down the back, over one dark mass
    f.loft("hair_mass", "hair_dark", [[np.array([w * x, y, z0 + d * z]) for x, z in ((0.96, 0.75), (1.0, 0.1), (0.62, -0.9), (0.0, -1.1), (-0.62, -0.9), (-1.0, 0.1), (-0.96, 0.75), (0.0, 0.30))]
        for y, w, z0, d in ((0.120, 0.130, -0.050, 0.110), (0.000, 0.172, -0.066, 0.124), (-0.130, 0.200, -0.100, 0.120), (-0.260, 0.190, -0.136, 0.104), (-0.380, 0.110, -0.164, 0.070))])
    waves(f, ["hair", "hair_light"], [((0.140, 0.050, 0.064), (0.220, -0.310, 0.086), 0.070, 1), ((-0.140, 0.050, 0.064), (-0.220, -0.310, 0.086), 0.070, -1)], swing=0.026, count=5)
    waves(f, ["hair_light", "hair", "hair", "hair_light", "hair", "hair_light", "hair"], [
        ((0.156, 0.080, -0.010), (0.262, -0.310, -0.050), 0.080, 1), ((-0.156, 0.080, -0.010), (-0.262, -0.310, -0.050), 0.080, -1),
        ((0.000, 0.130, -0.150), (0.000, -0.440, -0.262), 0.092, 1), ((0.090, 0.120, -0.120), (0.110, -0.400, -0.236), 0.084, -1), ((-0.090, 0.120, -0.120), (-0.110, -0.400, -0.236), 0.084, 1),
        ((0.140, 0.100, -0.070), (0.210, -0.370, -0.160), 0.080, 1), ((-0.140, 0.100, -0.070), (-0.210, -0.370, -0.160), 0.080, -1),
    ], swing=0.026, count=6)

f.run()
