"""Board miniature of Talia, the archer: green hood with a gold border, dark braid, cream tunic, long bow, quiver on the back."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#ecb996"), "lip": ("Skin", "#b07467"),
    "hair": ("Hair", "#84645f"), "hair_dark": ("Hair", "#684954"), "hair_light": ("Hair", "#9a786b"), "brow": ("Hair", "#5d0829"),
    "green": ("Cloth", "#9dac67"), "green_dark": ("Cloth", "#85965b"), "lining": ("Cloth", "#477449"), "cream": ("Cloth", "#f3dccb"), "cream_dark": ("Cloth", "#dccbb5"),
    "leather": ("Cloth", "#9a7468"), "leather_dark": ("Cloth", "#81605f"), "wood": ("Cloth", "#bd845b"), "trousers": ("Cloth", "#846868"), "dark": ("Cloth", "#1e1a1c"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#9fbe5f"),
    "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"),
}
f = Figure("mini_talia", MATTE, PAINTS, source="tools/mini_mesh/build_talia.py")

boots(f, "leather", "leather_dark", x=0.112, wide=0.074, long=0.098, top=0.120)
with f.both_sides():
    f.rings("boot_leg", ["gold", "leather", "gold"], [(0.110, 0.066, 0.070, 0.110, -0.004), (0.128, 0.066, 0.070, 0.110, -0.004), (0.176, 0.068, 0.072, 0.108, -0.004), (0.194, 0.070, 0.074, 0.108, -0.004)], n=8)
legs(f, "trousers", bottom=0.180, top=0.320, x=0.106, radii=(0.058, 0.068, 0.066))
f.rings("tunic", lambda band, side: "gold" if band in (0, 2) else "green" if band == 1 else "cream_dark" if side % 2 else "cream", [
    (0.250, 0.176, 0.150), (0.264, 0.174, 0.148), (0.292, 0.168, 0.142), (0.306, 0.166, 0.140), (0.440, 0.112, 0.094), (0.500, 0.106, 0.090), (0.575, 0.126, 0.102), (0.632, 0.116, 0.084), (0.676, 0.060, 0.054),
], n=12, fold=[0.05, 0.05, 0.045, 0.045, 0, 0, 0, 0, 0], hide="b")
with f.both_sides():
    f.plate("flap", "gold", [(0.0, 0.0), (0.066, 0.0), (0.084, -0.064), (0.010, -0.082)], (0.052, 0.436, 0.098), (1, 0, -0.45), (0, 1, -0.42), 0.012)
    f.plate("flap", "cream", [(0.0, 0.0), (0.058, 0.0), (0.072, -0.054), (0.012, -0.068)], (0.054, 0.436, 0.104), (1, 0, -0.45), (0, 1, -0.42), 0.012)
    f.stud("button", "gold", (0.082, 0.402, 0.124), (0.4, 0.2, 1), 0.012, 0.010, n=5)
tabard(f, "green", "gold", 0.436, 0.222, wide=0.044, z=(0.104, 0.164))
star(f, "gold", "gold_dark", (0, 0.290, 0.166), (0, 0.2, 1), 4, 0.028, 0.010, 0.012, tall=1.2)
belt(f, "leather", "gold", y=0.450, rx=0.120, rz=0.102, high=0.044)
cloak(f, "green", "green_dark", "gold", "lining", [(0.680, 0.090, -0.070, -0.030), (0.550, 0.164, -0.130, -0.066), (0.380, 0.210, -0.176, -0.092), (0.170, 0.256, -0.222, -0.112), (0.136, 0.264, -0.228, -0.114)], wave=0.018)
drape(f, "scarf", lambda band, i: "green_dark" if (band + i // 3) % 2 else "green", [      # wound scarf
    (0.536, 0.590, 0.520, 0.172, 0.136, 0.146, -0.008), (0.572, 0.626, 0.570, 0.182, 0.146, 0.152, -0.008), (0.588, 0.638, 0.590, 0.150, 0.120, 0.130, -0.004), (0.624, 0.670, 0.640, 0.156, 0.130, 0.134, -0.004),
    (0.640, 0.682, 0.660, 0.124, 0.104, 0.110), (0.690, 0.712, 0.712, 0.112, 0.102, 0.104), (0.684, 0.704, 0.704, 0.070, 0.064, 0.064),
], n=12)
pauldron(f, "leather", "gold", -1, at=(0.150, 0.624, 0.012), size=1.02, lames=0)
f.stud("pauldron_stud", "gold", (-0.196, 0.654, 0.072), (-0.5, 0.5, 1), 0.016, 0.014, n=5)
quiver(f, "leather", "gold", "leather_dark", "cream", (-0.150, 0.735, -0.180), (-0.42, 1, -0.10), long=0.300, wide=0.046, arrows=4)

def sleeve(elbow, hand, side, axis, out):
    elbow, hand = np.array(elbow), np.array(hand)
    d = hand - elbow
    arm(f, "cream", [(side * 0.120, 0.610, 0.0), elbow, elbow + d * 0.45], [0.048, 0.056, 0.050])
    f.tube("cuff", ["gold", "green", "gold"], [elbow + d * t for t in (0.34, 0.44, 0.66, 0.76)], [0.056, 0.056, 0.054, 0.054], n=8)
    fist(f, "leather", hand, axis, side, 1.12, out)
hand = np.array([-0.262, 0.530, 0.140])
sleeve((-0.222, 0.505, 0.006), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((0.02, 1, -0.02), (0.35, 0, 1))):
    bow(f, "wood", "leather_dark", "cream", up=0.560, down=0.440, deep=0.100, wide=0.025)
sleeve((0.218, 0.490, 0.0), (0.246, 0.384, 0.050), 1, (0, 0.3, 1), (0.3, -1, 0.2))

with in_head(f):
    head(f, ears=False)
    face(f, "iris", "brow", mouth="line", slant=0.15, frown=0.010, open=0.90)
    f.loft("hair", "hair_dark", [skull_ring(y, w, zf, zb, 0.006, o) for y, w, zf, zb, o in ((-0.110, 0.108, 0.13, 0.075, True), (0.045, 0.149, 0.137, 0.142, True), (0.088, 0.142, 0.128, 0.136, False), (0.150, 0.080, 0.070, 0.084, False))])
    wisps(f, ["hair", "hair_light"], [
        (22, -16, 66, 40, 16, 0.050, 1.10, "hair"), (10, -40, 66, 34, 4, 0.050, 1.10, "hair_light"), (30, 40, 66, 36, 10, 0.050, 1.08, "hair"), (48, 60, 60, 14, -22, 0.044, 1.04, "hair_light"), (-48, -60, 60, 12, -26, 0.044, 1.04, "hair"),
    ], size=(0.170, 0.184, 0.170))
    hood(f, "green", "green_dark", "gold", "lining", peak=0.026)
# braid over the left shoulder
for k, (x, y, z) in enumerate(((0.082, 0.716, 0.142), (0.094, 0.676, 0.156), (0.100, 0.634, 0.164), (0.104, 0.594, 0.166))):
    f.gem("plait", "hair_light" if k % 2 else "hair", (x, y, z), (0.30 if k % 2 else -0.30, 1, 0), 0.032, 0.070, n=5)
f.rings("braid_ring", "gold", [(0.548, 0.025, 0.025, 0.106, 0.164), (0.572, 0.025, 0.025, 0.106, 0.164)], n=6)
f.gem("braid_end", "hair", (0.108, 0.528, 0.162), (0.05, 1, 0), 0.030, 0.084, n=5)

f.run()
