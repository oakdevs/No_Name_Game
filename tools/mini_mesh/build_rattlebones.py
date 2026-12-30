"""Board miniature of Rattlebones: skull with glowing eyes under a red hood, ribs over black cloth, torn cloak, notched sword, round wooden shield."""
from kit import *

PAINTS = {
    "bone": ("Skin", "#ecd8be"), "bone_dark": ("Skin", "#cfbe9f"), "crack": ("Skin", "#b4a388"),
    "red": ("Cloth", "#cf425f"), "red_dark": ("Cloth", "#b0114d"), "lining": ("Cloth", "#84112d"), "black": ("Cloth", "#605c64"), "black_light": ("Cloth", "#7b737b"), "leather": ("Cloth", "#9f7863"),
    "wood": ("Cloth", "#b48463"), "wood_dark": ("Cloth", "#9f7058"), "boot": ("Cloth", "#998d8d"), "sole": ("Cloth", "#807377"), "dark": ("Cloth", "#141014"),
    "iron": ("Metal", "#b4b0b4"), "iron_dark": ("Metal", "#9d959e"), "steel": ("Metal", "#ebe0e4"), "rust": ("Metal", "#ca9a7b"),
}
f = Figure("mini_rattlebones", {**MATTE, "Ember": (None, 0.0, 0.4, 0.55)}, {**PAINTS, "ember": ("Ember", "#f05a08")}, source="tools/mini_mesh/build_rattlebones.py")

boots(f, "boot", "sole", x=0.120, wide=0.082, long=0.106)
with f.both_sides():
    f.rings("boot_cuff", "boot", [(0.100, 0.066, 0.070, 0.118, -0.002), (0.150, 0.078, 0.082, 0.117, -0.002)], n=8)
    for a in (-0.5, 0.5):
        f.stud("cuff_stud", "iron", (0.117 + 0.072 * np.sin(a), 0.128, 0.076 * np.cos(a)), (np.sin(a), 0, np.cos(a)), 0.015, 0.012, n=5)
    # black hose with the shin bone and the knee laid on
    f.gem("knee", "bone", (0.110, 0.276, 0.066), (0, 1, -0.05), 0.044, 0.074, n=6)
    f.tube("shin", "bone", [(0.112, 0.150, 0.056), (0.111, 0.200, 0.058), (0.110, 0.256, 0.062)], [(0.026, 0.020), (0.018, 0.018), (0.028, 0.020)], n=6, hide="ab")
legs(f, "black", bottom=0.140, top=0.400, x=0.112, radii=(0.052, 0.064, 0.072))
f.rings("trunk", lambda band, side: "black_light" if side % 3 == 0 else "black", [(0.360, 0.112, 0.090), (0.440, 0.106, 0.088), (0.520, 0.126, 0.100), (0.600, 0.138, 0.102), (0.654, 0.084, 0.066)], n=10, hide="ab")
# torn cloth around the hips
drape(f, "rags", lambda band, side: "red" if side % 2 else "red_dark", [(0.262, 0.300, 0.300, 0.204, 0.152, 0.134), (0.350, 0.356, 0.350, 0.174, 0.136, 0.120), (0.430, 0.430, 0.430, 0.116, 0.098, 0.096)], n=14, zigzag=0.066)
belt(f, "leather", "iron", y=0.440, rx=0.122, rz=0.104, high=0.044)
# breastbone and ribs
f.tube("breastbone", "bone", [(0, 0.476, 0.104), (0, 0.560, 0.116), (0, 0.630, 0.104)], [(0.013, 0.012), (0.018, 0.013), (0.026, 0.013)], n=5)
with f.both_sides():
    for y, wide, thick in ((0.500, 0.078, 0.0095), (0.536, 0.094, 0.011), (0.574, 0.104, 0.012), (0.612, 0.104, 0.012)):
        f.tube("rib", "bone", [(0.008, y, 0.112), (wide * 0.62, y + 0.012, 0.104), (wide, y + 0.002, 0.070)], [(thick, 0.010), (thick, 0.010), (thick * 0.4, 0.005)], n=4, hint=(0, 1, 0))
# cloak with a ragged hem and holes
CLOAK = [[(half * t, y + (0.110 * (1 - c % 2) + 0.030 * (c % 3) if torn else 0.0), zm + (ze - zm) * t * t + (0.012 if c % 2 else -0.012) * bend) for c, t in enumerate(np.linspace(-1, 1, 10))]
         for y, half, zm, ze, torn, bend in ((0.690, 0.100, -0.070, -0.030, 0, 0), (0.560, 0.180, -0.142, -0.070, 0, 0.6), (0.380, 0.226, -0.182, -0.092, 0, 1), (0.250, 0.258, -0.210, -0.104, 0, 1), (0.090, 0.282, -0.234, -0.114, 1, 1))]
rings = [[np.array(p) for p in row] + [np.array(p) + (0, 0, 0.013) for p in row[::-1]] for row in CLOAK]
rings.append([np.array(p) for p in CLOAK[-1]] + [np.array(p) for p in CLOAK[-1][::-1]])
f.loft("cloak", lambda band, side: "lining" if side > 8 else "red_dark" if side % 2 else "red", rings, "ab")
for x, y in ((-0.120, 0.280), (0.126, 0.300)):
    f.decal("hole", "dark", [(x - 0.018, y), (x, y - 0.034), (x + 0.018, y), (x, y + 0.034)], "cloak", 0.004, True)
pauldron(f, "iron", "rust", 1, at=(0.150, 0.612, 0.0), size=1.04, lames=1)
pauldron(f, "iron", "rust", -1, at=(0.150, 0.612, 0.0), size=1.04, lames=1)
f.rings("gorget", ["iron_dark", "iron"], [(0.650, 0.082, 0.072), (0.676, 0.072, 0.064), (0.712, 0.074, 0.066)], n=9, hide="ab")

def limb(elbow, hand, side, axis, out):
    elbow, hand, shoulder = np.array(elbow), np.array(hand), np.array([side * 0.140, 0.600, 0.0])
    d = hand - elbow
    arm(f, "black", [shoulder, elbow, elbow + d * 0.30], [0.044, 0.048, 0.044])
    f.tube("bracer", ["iron_dark", "iron"], [elbow + d * t for t in (0.12, 0.30, 0.74)], [0.058, 0.056, 0.048], n=7)
    fist(f, "bone", hand, axis, side, 1.22, out)
hand = np.array([-0.284, 0.500, 0.132])
limb((-0.246, 0.490, -0.004), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((-0.14, 1, 0.02), (0.35, 0, 1))):
    f.tube("grip", "leather", [(0, -0.056, 0), (0, 0.056, 0)], [0.015, 0.015], n=5, hide="ab")
    f.gem("pommel", "rust", (0, -0.068, 0), (0, 1, 0), 0.028, 0.050, n=6)
    f.box("guard", "wood_dark", (0, 0.064, 0), (0.086, 0.014, 0.018))
    with f.both_sides():       # two halves with a bright and a dark flank, notches in the edge
        f.add("blade", ["steel", "iron", "steel", "iron", "steel", "iron", "steel", "iron", "steel", "iron", "iron", "steel"], [(0, 0.076, 0.015), (0, 0.076, -0.015), (0.044, 0.076, 0), (0.044, 0.300, 0), (0.026, 0.322, 0), (0.042, 0.350, 0), (0.038, 0.440, 0), (0, 0.560, 0)],
              [(0, 2, 3), (2, 1, 3), (0, 3, 4), (3, 1, 4), (0, 4, 5), (4, 1, 5), (0, 5, 6), (5, 1, 6), (0, 6, 7), (6, 1, 7), (0, 1, 2), (1, 0, 7)])
limb((0.240, 0.480, -0.010), (0.206, 0.410, 0.122), 1, (1, 0.2, -0.4), (0.2, 0.2, 1))
place = shield(f, disc(0.140, 0.150), "wood", "iron", "leather", (0.226, 0.392, 0.158), (0.50, 0.10, 1), border=0.20, grow=1.16)
with f.at(*place):
    for x, long, high in ((-0.074, 0.078, 0.010), (-0.030, 0.110, 0.014), (0.030, 0.110, 0.014), (0.074, 0.078, 0.010)):     # gaps between the planks
        f.plate("plank_gap", "wood_dark", [(x - 0.005, -long), (x + 0.005, -long), (x + 0.005, long), (x - 0.005, long)], (0, 0, -0.012), (1, 0, 0), (0, 1, 0), high)
    f.stud("boss", "iron", (0, 0, 0), (0, 0, 1), 0.052, 0.034, n=8)
    for k in range(8):
        a = 2 * np.pi * (k + 0.5) / 8
        f.stud("rivet", "steel", (0.126 * np.sin(a), 0.135 * np.cos(a), -0.010), (0, 0, 1), 0.012, 0.010, n=4)

SKULL_ROWS = ((-0.116, 0.074, 0.122, 0.040), (-0.070, 0.092, 0.126, 0.090), (-0.030, 0.124, 0.130, 0.120), (0.040, 0.140, 0.136, 0.138), (0.100, 0.126, 0.118, 0.128), (0.146, 0.076, 0.066, 0.080))
with f.at((0.0, 0.868, 0.014), turned(x=-10), 1.0):
    bald_head(f, "bone", SKULL_ROWS, top=0.168, ears=False, nose=False)
    with f.both_sides():
        f.decal("socket", "dark", [(0.018, -0.010), (0.030, -0.036), (0.066, -0.034), (0.092, -0.006), (0.090, 0.020), (0.022, 0.000)], "head", 0.003)
        f.stud("ember", "ember", (0.054, -0.008, 0.133), (0, 0, 1), 0.015, 0.010, n=6)
        lock(f, "bone", [(0.010, 0.006, 0.140), (0.058, 0.028, 0.144), (0.112, 0.044, 0.110)], [0.010, 0.017, 0.006], 0.8, out=(0, 0.3, 1), name="brow_ridge")
        f.gem("cheek", "bone", (0.092, -0.050, 0.094), (1, 0.5, -0.8), 0.018, 0.070, n=5)
        f.decal("nose_hole", "dark", [(0.002, -0.052), (0.016, -0.058), (0.002, -0.028)], "head", 0.004)
    f.decal("crack", "crack", [(0.030, 0.060), (0.036, 0.060), (0.050, 0.090), (0.042, 0.092)], "head", 0.003)
    f.box("jaw", "bone_dark", (0, -0.128, 0.076), (0.070, 0.022, 0.046))
    f.plate("gap", "dark", [(-0.066, -0.022), (0.066, -0.022), (0.072, 0.022), (-0.072, 0.022)], (0, -0.098, 0.118), (1, 0, 0), (0, 1, 0), 0.010)
    for y, count in ((-0.088, 5), (-0.112, 5)):
        for k in range(count):
            x = (k - (count - 1) / 2) * 0.025
            f.box("tooth", "bone", (x, y, 0.128 - abs(x) * 0.12), (0.0105, 0.0100, 0.008))
    hood(f, "red", "red_dark", "red_dark", "lining", wide=0.196, top=0.244, low=-0.190, near=0.146, far=-0.196, open_wide=0.158, open_top=0.176, peak=0.030)
    lock(f, "red", [(0, 0.150, -0.130), (0, 0.140, -0.220), (0, 0.060, -0.262)], [0.090, 0.056, 0], 0.7, out=(0, 0.6, -1), name="hood_tip")
drape(f, "hood_foot", lambda band, side: "red" if band == 0 else "red_dark", [(0.590, 0.640, 0.560, 0.150, 0.120, 0.150, -0.010), (0.640, 0.676, 0.640, 0.150, 0.110, 0.144, -0.010), (0.700, 0.716, 0.720, 0.128, 0.098, 0.130, -0.004)], n=12)

f.run()
