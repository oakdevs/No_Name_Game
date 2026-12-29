"""Board miniature of Wren, the scholar mage: teal curls with a gold laurel, white cloak lined with teal, crystal staff and book."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7c2a7"), "lip": ("Skin", "#a35451"), "tongue": ("Skin", "#d89289"),
    "hair": ("Hair", "#46bdbd"), "hair_dark": ("Hair", "#1f9fa3"), "hair_light": ("Hair", "#7fd3cf"), "brow": ("Hair", "#189ea3"),
    "white_cloth": ("Cloth", "#f7ece1"), "white_dark": ("Cloth", "#dbcfcf"), "teal": ("Cloth", "#1f9f9f"), "teal_dark": ("Cloth", "#149091"), "lining": ("Cloth", "#098387"),
    "page": ("Cloth", "#fbecd8"), "dark": ("Cloth", "#141e24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#1cbabe"),
    "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"), "gem": ("Metal", "#4dd8cb"),
}
f = Figure("mini_wren", {**MATTE, "Crystal": (None, 0.0, 0.2, 0.16)}, {**PAINTS, "ice_light": ("Crystal", "#80f2ea"), "ice": ("Crystal", "#22cccc"), "ice_dark": ("Crystal", "#0c98a8")}, source="tools/mini_mesh/build_wren.py")

boots(f, "teal", "teal_dark", x=0.108, wide=0.072, long=0.096, top=0.108)
legs(f, "white_cloth", bottom=0.210, top=0.400, x=0.104, radii=(0.056, 0.074, 0.074))
with f.both_sides():
    f.rings("greave", lambda band, side: "gold" if band in (0, 3) else "white_dark" if side % 2 else "white_cloth", [(0.092, 0.064, 0.068, 0.106, -0.004), (0.116, 0.062, 0.066, 0.106, -0.004), (0.118, 0.052, 0.056, 0.106, -0.004), (0.214, 0.066, 0.070, 0.104, 0.0), (0.234, 0.068, 0.072, 0.104, 0.0)], n=8, hide="ab")
    for y in (0.190, 0.232):
        f.plate("shin_trim", "gold", [(-0.042, 0.012), (0, -0.018), (0.042, 0.012), (0.0, 0.004)], (0.105, y, 0.060), (1, 0, 0), (0, 1, 0), 0.012)
f.rings("tunic", lambda band, side: "gold" if band == 0 else "white_dark" if side % 3 == 0 else "white_cloth", [
    (0.296, 0.148, 0.122), (0.314, 0.146, 0.120), (0.380, 0.132, 0.110), (0.386, 0.120, 0.100), (0.440, 0.106, 0.090), (0.500, 0.104, 0.088), (0.572, 0.122, 0.100), (0.632, 0.114, 0.082), (0.672, 0.060, 0.054),
], n=12, hide="b")
tabard(f, "teal", "gold", 0.436, 0.210, wide=0.044, z=(0.100, 0.150), flare=1.15)
f.rings("belt", "teal_dark", [(0.424, 0.114, 0.098), (0.466, 0.112, 0.096)], n=12)
f.stud("belt_disc", "gold", (0, 0.445, 0.096), (0, 0, 1), 0.036, 0.016, n=8)
f.stud("belt_gem", "gem", (0, 0.445, 0.106), (0, 0, 1), 0.022, 0.014, n=6)
cloak(f, "white_cloth", "white_dark", "gold", "lining", [(0.680, 0.096, -0.070, -0.030), (0.550, 0.170, -0.134, -0.066), (0.380, 0.220, -0.180, -0.092), (0.176, 0.272, -0.226, -0.112), (0.142, 0.280, -0.232, -0.114)], wave=0.018)
drape(f, "capelet", lambda band, i: "gold" if band == 0 else "white_dark" if (i // 2) % 2 else "white_cloth", [
    (0.566, 0.560, 0.490, 0.186, 0.126, 0.160, -0.008), (0.584, 0.580, 0.512, 0.182, 0.124, 0.156, -0.008), (0.640, 0.648, 0.610, 0.144, 0.106, 0.126, -0.006), (0.680, 0.690, 0.690, 0.090, 0.076, 0.080),
], n=12)
neck(f, "skin", "teal_dark")
cowl(f, "teal", "teal_dark", front=0.622, side=0.664, back=0.556, wide=0.146, near=0.118, far=0.146, neck=0.714)
f.stud("clasp", "gold", (0, 0.636, 0.116), (0, 0.2, 1), 0.034, 0.018, n=8)
f.stud("clasp_gem", "gem", (0, 0.638, 0.128), (0, 0.2, 1), 0.021, 0.014, n=6)

def sleeve(elbow, hand, side):
    elbow, hand = np.array(elbow), np.array(hand)
    d = hand - elbow
    arm(f, "white_cloth", [(side * 0.108, 0.612, 0.0), elbow, elbow + d * 0.50], [0.046, 0.052, 0.044])
    f.tube("cuff", ["gold", "teal"], [elbow + d * t for t in (0.44, 0.58, 0.80)], [0.052, 0.050, 0.040], n=8)
hand = np.array([-0.264, 0.516, 0.136])
sleeve((-0.204, 0.506, 0.004), hand, -1)
fist(f, "teal", hand, (0, 1, 0), -1, 1.10, out=(-0.2, 0, 1))
with f.at((hand[0], 0, hand[2])):
    f.tube("pole", ["gold", "teal_dark"], [(0, 0.0, 0), (0, 0.044, 0), (0, 0.880, 0)], [0.010, 0.0180, 0.0170], n=6, hide="b")
    f.tube("pole_band", "gold", [(0, 0.830, 0), (0, 0.852, 0)], [0.026, 0.026], n=6)
    f.tube("socket", ["gold", "gold_dark", "gold"], [(0, 0.866, 0), (0, 0.890, 0), (0, 0.904, 0), (0, 0.962, 0)], [0.030, 0.032, 0.022, 0.048], n=6)
    with f.both_sides():
        f.stud("claw", "gold", (0.040, 0.950, 0), (0.35, 1, 0), 0.018, 0.060, n=4)
    crystal(f, "ice_light", "ice", "ice_dark", (0, 0.940, 0), high=0.235, wide=0.046)
sleeve((0.196, 0.492, 0.004), (0.140, 0.474, 0.126), 1)
palm(f, "teal", (0.106, 0.466, 0.150), (-0.45, 0.1, 1), (0, 1, 0), 1, 1.10)
book(f, "teal_dark", "gold", "page", (0.080, 0.536, 0.198), (-0.06, 0.62, -0.78), 1.28, 26, gem="gem")

with in_head(f):
    head(f)
    face(f, "iris", "brow", mouth="laugh", slant=0.10, frown=0.000)
    f.decal("tongue", "tongue", [(-0.016, -0.108), (0.016, -0.108), (0.020, -0.100), (-0.020, -0.100)], "head", 0.005)
    tousled(f, ["hair", "hair_light", "hair_dark"], [
        (-6, -30, 78, 34, 14, 0.050, 1.10, "hair"), (8, 20, 78, 38, 20, 0.050, 1.10, "hair_light"), (-42, -62, 78, 22, -8, 0.056, 1.24, "hair_light"), (40, 58, 78, 24, -6, 0.054, 1.22, "hair"), (66, 78, 66, 0, -34, 0.046, 1.16, "hair_light"), (-68, -80, 66, 0, -34, 0.046, 1.16, "hair"),
    ], sides=1.54, curl=16, top=1.42, extra=[(-20, -60, 86, 64, 50, 0.056, 1.66, "hair_light"), (24, 70, 86, 64, 52, 0.054, 1.62, "hair"), (10, -20, 88, 74, 72, 0.050, 1.42, "hair_light")])
    f.loft("circlet", "gold", [[np.array([x * (1 + g), y + 0.020 * (z > 0.10) * (abs(x) < 0.06), z * (1 + g)]) for x, _, z in skull_ring(0.0, 0.170, 0.156, 0.166)] for y, g in ((0.052, 0.0), (0.054, 0.04), (0.070, 0.04), (0.072, 0.0))], "ab")
    star(f, "gold", "gold_dark", (0, 0.092, 0.164), (0, 0.1, 1), 2, 0.050, 0.036, 0.012)
    star(f, "gem", "gem", (0, 0.092, 0.172), (0, 0.1, 1), 2, 0.032, 0.022, 0.018)
    with f.both_sides():
        for x, z, a in ((0.062, 0.166, 24), (0.112, 0.136, 38)):      # laurel leaves
            d = np.array([np.sin(np.radians(a)), np.cos(np.radians(a)), 0.0])
            lock(f, "gold", [np.array([x, 0.070, z]), np.array([x, 0.070, z]) + d * 0.030, np.array([x, 0.070, z]) + d * 0.060 - (0, 0, 0.010)], [0.008, 0.014, 0], 0.6, out=(0.3, 0.2, 1), name="laurel")

f.run()
