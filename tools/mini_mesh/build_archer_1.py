"""Board miniature of the Border Marksman, a goblin archer: brown cap with horn and patch, long nose, orange scarf, leather vest, bow and arrow."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#b4be70"), "skin_dark": ("Skin", "#9ea763"), "ear": ("Skin", "#dcac9b"), "lip": ("Skin", "#741226"),
    "cap": ("Cloth", "#9e7468"), "cap_dark": ("Cloth", "#89645c"), "patch": ("Cloth", "#d87c5b"), "stitch": ("Cloth", "#f3d8ba"), "horn": ("Cloth", "#f4a45f"),
    "orange": ("Cloth", "#e18151"), "orange_dark": ("Cloth", "#c67045"), "vest": ("Cloth", "#a7816b"), "vest_dark": ("Cloth", "#95705f"), "violet": ("Cloth", "#846c91"), "trousers": ("Cloth", "#896c67"),
    "leather": ("Cloth", "#a37863"), "sole": ("Cloth", "#846054"), "wood": ("Cloth", "#b4855f"), "brow": ("Cloth", "#402042"), "dark": ("Cloth", "#1e1a22"), "white": ("Cloth", "#fff6e4"), "iris": ("Cloth", "#e8b554"),
    "steel": ("Metal", "#e3dce0"), "gold": ("Metal", "#f4c25f"),
}
f = Figure("mini_archer_1", MATTE, PAINTS, source="tools/mini_mesh/build_archer_1.py")

boots(f, "leather", "sole", x=0.116, wide=0.080, long=0.108, top=0.120, shaft=(0.058, 0.062))
with f.both_sides():
    f.rings("boot_leg", "leather", [(0.108, 0.058, 0.062, 0.114, -0.002), (0.168, 0.062, 0.066, 0.113, -0.002)], n=8, hide="ab")
    f.rings("boot_cuff", "leather", [(0.156, 0.070, 0.074, 0.113, -0.002), (0.210, 0.080, 0.084, 0.112, -0.002), (0.208, 0.056, 0.060, 0.112, -0.002)], n=8, hide="a")
    f.stud("cuff_stud", "steel", (0.130, 0.184, 0.074), (0.3, 0.1, 1), 0.016, 0.012, n=5)
legs(f, "trousers", bottom=0.196, top=0.390, x=0.106, radii=(0.058, 0.070, 0.072))
f.rings("coat", lambda band, side: "orange" if band == 0 else "vest" if side % 2 else "vest_dark", [
    (0.292, 0.188, 0.138), (0.318, 0.182, 0.133), (0.420, 0.120, 0.095), (0.500, 0.112, 0.092), (0.570, 0.124, 0.098), (0.620, 0.112, 0.082), (0.650, 0.060, 0.054)], n=12, hide="b")
with f.both_sides():
    f.plate("flap", "orange", [(-0.052, -0.106), (0.036, -0.092), (0.030, 0.0), (-0.034, 0.0)], (0.084, 0.412, 0.086), (0.86, 0, -0.50), (-0.10, 1, -0.22), 0.012)
belt(f, "leather", "steel", y=0.424, rx=0.120, rz=0.100, high=0.042)
stripe(f, "vest_dark", [(0, 0.450, 0.018), (0, 0.500, 0.018), (0, 0.570, 0.018)], "coat", lift=0.004)
for y in (0.466, 0.504, 0.542):
    f.stud("button", "white", f.surface_points([(0, y)], "coat")[0] + (0, 0, 0.002), (0, 0, 1), 0.016, 0.014, n=6)
# scarf over the shoulders and around the neck
drape(f, "mantle", lambda band, side: "orange" if (side // 2 + band) % 2 else "orange_dark", [
    (0.540, 0.560, 0.470, 0.176, 0.132, 0.140, -0.006), (0.600, 0.624, 0.580, 0.158, 0.120, 0.126, -0.006), (0.640, 0.664, 0.650, 0.110, 0.096, 0.090), (0.664, 0.680, 0.676, 0.120, 0.106, 0.096), (0.706, 0.716, 0.716, 0.104, 0.094, 0.086), (0.700, 0.708, 0.708, 0.070, 0.064, 0.060)], n=12)
quiver(f, "leather", "vest_dark", "wood", "orange", (-0.150, 0.676, -0.150), (-0.42, 1, -0.10), long=0.330, wide=0.052, arrows=5)
for t in (0.08, 0.14, 0.20):
    d = unit((-0.42, 1, -0.10))
    f.plate("stitch", "stitch", [(-0.022, -0.005), (0.022, -0.005), (0.022, 0.005), (-0.022, 0.005)], np.array((-0.150, 0.676, -0.150)) - d * t + (0, -0.004, -0.050), (-1, -0.3, 0), (-0.3, 1, 0), 0.008)

def limb(elbow, hand, side, axis, out):
    elbow, hand, shoulder = np.array(elbow), np.array(hand), np.array([side * 0.118, 0.592, 0.0])
    d = hand - elbow
    arm(f, "violet", [shoulder, elbow, elbow + d * 0.30], [0.046, 0.058, 0.050])
    f.tube("bracer", ["vest_dark", "leather", "vest_dark"], [elbow + d * t for t in (0.10, 0.24, 0.62, 0.76)], [0.056, 0.057, 0.050, 0.052], n=8)
    f.stud("bracer_stud", "steel", elbow + d * 0.44 + (side * 0.034, 0.010, 0.036), (side, 0.2, 1), 0.013, 0.012, n=5)
    fist(f, "skin", hand, axis, side, 1.22, out)
hand = np.array([-0.288, 0.496, 0.138])
limb((-0.220, 0.474, 0.0), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((-0.12, 1, 0.0), (0.35, 0, 1))):
    bow(f, "wood", "orange", "white", up=0.560, down=0.370, deep=0.110, wide=0.028)
hand = np.array([0.246, 0.440, 0.150])
limb((0.224, 0.456, 0.0), hand, 1, (0, 1, 0), (0.2, 0, 1))
with f.at(hand, aimed((0.05, 1, 0.04), (0, 0, 1))):
    f.tube("arrow", "wood", [(0, -0.210, 0), (0, 0.170, 0)], [0.009, 0.009], n=5, hide="ab")
    spear_head(f, "steel", "steel", 0.160, long=0.090, wide=0.028, thick=0.018)
    for k in range(2):
        with f.at((0, -0.170, 0), turned(y=90 * k + 45)):
            f.plate("fletching", "orange", [(-0.030, -0.050), (0, -0.030), (0.030, -0.050), (0.030, 0.034), (0, 0.054), (-0.030, 0.034)], (0, 0, -0.003), (1, 0, 0), (0, 1, 0), 0.006)

with f.at((0.0, 0.838, 0.018), turned(x=-11), 1.02):
    bald_head(f, "skin", GOBLIN, top=0.150, ears=False, nose=False)
    big_ears(f, "skin", "ear", long=0.316, rise=0.070, tall=1.05)
    spike_nose(f, "skin", "skin_dark", long=0.120, drop=0.106, wide=0.030)
    plain_face(f, "iris", "brow", slant=0.22, frown=0.016, open=0.022, wide=0.031, x=0.054, y=0.002, thick=0.016, round=0.0120)
    for s in (-1, 1):
        f.decal("grin", "lip", [(0, -0.094), (s * 0.034, -0.090), (s * 0.078, -0.062), (s * 0.052, -0.100), (s * 0.024, -0.114), (0, -0.116)], "head", 0.004)
        for x, y in ((0.018, -0.094), (0.042, -0.088)):
            f.decal("fang", "white", [(s * (x - 0.009), y + 0.001), (s * x, y - 0.015), (s * (x + 0.009), y + 0.004)], "head", 0.007)
        f.tube("earring", "gold", [(s * 0.158, -0.060, 0.022), (s * 0.170, -0.086, 0.040), (s * 0.160, -0.112, 0.026), (s * 0.154, -0.086, 0.004), (s * 0.158, -0.060, 0.0219)], [0.0075] * 5, n=4, hint=(1, 0, 0), hide="ab")
    f.stud("wart", "skin_dark", (-0.090, -0.030, 0.118), (-0.5, 0, 1), 0.009, 0.007, n=5)
    f.stud("wart", "skin_dark", (-0.104, -0.044, 0.108), (-0.6, 0, 1), 0.007, 0.006, n=5)
    # cap with bent tip, horn at the right, stitched patch at the left
    f.loft("cap", lambda band, side: "cap_dark" if band == 0 or (side + band) % 3 == 0 else "cap", [
        [np.array([w * np.sin(a) + cx, y + dy * np.cos(a), d * np.cos(a) + cz]) for a in 2 * np.pi * (np.arange(10) + 0.5) / 10] for y, w, d, cx, cz, dy in (
            (0.040, 0.138, 0.146, 0.0, 0.0, 0.016), (0.032, 0.158, 0.164, 0.0, -0.002, 0.018), (0.092, 0.157, 0.158, 0.0, -0.004, 0.012), (0.156, 0.128, 0.122, 0.0, -0.010, 0.0), (0.206, 0.076, 0.074, 0.008, -0.016, 0.0))], "a")
    f.tube("cap_tip", ["cap", "cap_dark", "cap"], [(0.008, 0.196, -0.016), (0.012, 0.246, -0.024), (0.058, 0.280, -0.034), (0.112, 0.268, -0.040)], [(0.074, 0.070), (0.044, 0.042), (0.026, 0.024), 0], n=7, hint=(0, 0, 1), hide="a")
    f.tube("horn", "horn", [(-0.120, 0.120, 0.060), (-0.156, 0.168, 0.064), (-0.150, 0.232, 0.060)], [0.034, 0.026, 0], n=6, hint=(0, 0, 1))
    with f.at((0.056, 0.122, 0.128), turned(x=-20, y=22, z=4)):
        f.plate("patch", "patch", [(-0.036, -0.030), (0.036, -0.032), (0.034, 0.030), (-0.034, 0.032)], (0, 0, -0.004), (1, 0, 0), (0, 1, 0), 0.012)
        for x in (-0.022, 0.0, 0.022):
            for y in (-0.032, 0.032):
                f.plate("stitch", "stitch", [(x - 0.004, y - 0.014), (x + 0.004, y - 0.014), (x + 0.004, y + 0.014), (x - 0.004, y + 0.014)], (0, 0, 0.004), (1, 0, 0), (0, 1, 0), 0.008)

f.run()
