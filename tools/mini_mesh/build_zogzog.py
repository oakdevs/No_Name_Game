"""Board miniature of Zogzog, the goblin shaman: red pointed cap with a green patch, huge grin, bone necklace, violet robe, crystal staff of bone."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#b4cb63"), "skin_dark": ("Skin", "#9ab04d"), "ear": ("Skin", "#e4b091"), "lip": ("Skin", "#8e1145"), "tongue": ("Skin", "#dc8d88"),
    "red": ("Cloth", "#cf4a63"), "red_dark": ("Cloth", "#b01554"), "patch": ("Cloth", "#74b567"), "stitch": ("Cloth", "#e0cb96"), "violet": ("Cloth", "#846096"), "violet_dark": ("Cloth", "#704a85"),
    "fur": ("Cloth", "#f3dcc2"), "fur_dark": ("Cloth", "#d7c2a8"), "bone": ("Cloth", "#f7e4cf"), "leather": ("Cloth", "#a77c5f"), "sole": ("Cloth", "#896451"), "wood": ("Cloth", "#9e745b"),
    "leaf": ("Cloth", "#78b56b"), "orange": ("Cloth", "#e8a76b"), "dark": ("Cloth", "#1e1a22"), "white": ("Cloth", "#fff6e4"), "iris": ("Cloth", "#cbd05f"),
    "gold": ("Metal", "#f4c25f"), "bead": ("Metal", "#dd5c6c"),
}
GLOW = {"crystal": ("Glow", "#9ce020"), "crystal_light": ("Glow", "#dcf860"), "crystal_dark": ("Glow", "#68b41c")}
f = Figure("mini_zogzog", {**MATTE, "Glow": (None, 0.0, 0.3, 0.30)}, {**PAINTS, **GLOW}, source="tools/mini_mesh/build_zogzog.py")

boots(f, "leather", "sole", x=0.126, wide=0.088, long=0.112, top=0.112, shaft=(0.062, 0.066))
with f.both_sides():
    f.rings("boot_cuff", "leather", [(0.104, 0.074, 0.078, 0.122, -0.002), (0.148, 0.080, 0.084, 0.121, -0.002)], n=8)
    for a in (-0.5, 0.6):
        f.stud("cuff_stud", "bone", (0.122 + 0.074 * np.sin(a), 0.128, 0.078 * np.cos(a)), (np.sin(a), 0, np.cos(a)), 0.016, 0.014, n=5)
    f.rings("breeches", lambda band, side: "violet" if side % 2 else "violet_dark", [(0.142, 0.062, 0.066, 0.118, 0.0), (0.176, 0.088, 0.092, 0.114, 0.0), (0.240, 0.090, 0.094, 0.100, 0.0), (0.300, 0.076, 0.088, 0.070, 0.0)], n=8, hide="b")
robe = lambda band, side: "red" if band == 0 else "violet" if side % 2 else "violet_dark"
f.rings("robe", robe, [(0.226, 0.212, 0.160), (0.248, 0.207, 0.156), (0.370, 0.150, 0.119), (0.450, 0.146, 0.118), (0.540, 0.150, 0.116), (0.600, 0.128, 0.094), (0.630, 0.070, 0.062)], n=12, hide="b")
tabard(f, "violet", "red", 0.376, 0.196, wide=0.048, z=(0.112, 0.150), rim=0.012)
belt(f, "leather", "gold", y=0.386, rx=0.150, rz=0.124, high=0.040)
fur_mantle(f, "fur", "fur_dark", y=0.574, wide=0.200, deep=0.136, first=34, counts=(12, 9), drop=0.066, back=0.050, width=0.050)
drape(f, "scarf", ["red_dark", "red", "red", "red_dark"], [(0.560, 0.604, 0.604, 0.112, 0.128, 0.086), (0.604, 0.626, 0.626, 0.120, 0.122, 0.092), (0.634, 0.650, 0.650, 0.104, 0.100, 0.084), (0.664, 0.676, 0.676, 0.112, 0.104, 0.090), (0.656, 0.668, 0.668, 0.080, 0.076, 0.070)], n=10)
# necklace: beads, teeth, a skull, a leaf at each end
for k, a in enumerate(np.linspace(-1.05, 1.05, 7)):
    x, y, z = 0.150 * np.sin(a), 0.592 - 0.064 * np.cos(a), 0.088 + 0.062 * np.cos(a)
    if k == 3:
        f.rings("skull", "bone", [(y - 0.044, 0.018, 0.014, x, z + 0.004), (y - 0.026, 0.020, 0.018, x, z + 0.004), (y - 0.018, 0.031, 0.026, x, z), (y + 0.012, 0.030, 0.026, x, z), (y + 0.026, 0.014, 0.014, x, z)], n=7)
        for s in (-1, 1):
            f.gem("socket", "dark", (x + 0.012 * s, y - 0.006, z + 0.022), (0, 1, 0), 0.0085, 0.018, n=4)
    elif k in (0, 6):
        f.gem("leaf", "leaf" if k == 0 else "orange", (x * 0.92, y - 0.036, z + 0.030), (0.1, -1, 0.1), 0.024, 0.076, n=4, waist=0.4)
    else:
        f.stud("tooth", "bone", (x, y, z + 0.012), (0, -1, 0.15), 0.016, 0.060, n=5)
        f.gem("bead", "bead" if k % 2 else "leaf", (x * 1.10, y + 0.018, z + 0.004), (0, 1, 0), 0.015, 0.028, n=5)

def limb(elbow, hand, side, axis, out):
    elbow, hand, shoulder = np.array(elbow), np.array(hand), np.array([side * 0.136, 0.560, 0.0])
    d = hand - elbow
    f.tube("sleeve", ["violet", "violet", "red", "red"], [shoulder, elbow, elbow + d * 0.34, elbow + d * 0.52, elbow + d * 0.50], [0.056, 0.070, 0.078, 0.082, 0.052], n=8, hint=(0, 0.2, 1), hide="a")
    arm(f, "skin", [elbow + d * 0.40, elbow + d * 0.86], [0.040, 0.036])
    fist(f, "skin", hand, axis, side, 1.44, out)
hand = np.array([-0.272, 0.446, 0.136])
limb((-0.240, 0.436, -0.004), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((-0.02, 1, 0.0), (0.3, 0, 1))):
    for k in range(5):       # bones on top of each other
        y = -0.330 + 0.106 * k
        f.tube("bone_staff", "bone", [(0, y, 0), (0, y + 0.018, 0), (0, y + 0.088, 0), (0, y + 0.106, 0)], [0.026, 0.017, 0.017, 0.026], n=6, hide="" if k in (0, 4) else "ab")
    f.tube("staff_wrap", ["red", "leaf"], [(0, 0.196, 0), (0, 0.250, 0), (0, 0.272, 0)], [0.028, 0.030, 0.030], n=6)
    f.tube("staff_head", "wood", [(0, 0.262, 0), (0, 0.330, 0)], [0.022, 0.030], n=6)
    for s in (-1, 1):
        f.tube("claw", "wood", [(0, 0.310, 0), (s * 0.052, 0.362, 0.010), (s * 0.062, 0.424, 0.0), (s * 0.030, 0.462, -0.006)], [0.026, 0.022, 0.018, 0], n=5, hint=(0, 0, 1))
    crystal(f, "crystal_light", "crystal", "crystal_dark", (0, 0.330, 0), high=0.196, wide=0.040)
limb((0.248, 0.410, -0.002), (0.284, 0.304, 0.052), 1, (0, 0.3, 1), (0.3, -1, 0.2))

with f.at((0.0, 0.808, 0.020), turned(x=-13), 1.10):
    bald_head(f, "skin", GOBLIN, top=0.150, ears=False, nose=False)
    big_ears(f, "skin", "ear", long=0.300, rise=0.050)
    f.loft("nose", ["skin", "skin", "skin_dark"], [[np.array(p) for p in r] for r in (((-0.016, 0.022, 0.130), (0.016, 0.022, 0.130), (0.0, 0.026, 0.142)), ((-0.040, -0.020, 0.130), (0.040, -0.020, 0.130), (0.0, 0.014, 0.186)), ((-0.036, -0.044, 0.150), (0.036, -0.044, 0.150), (0.0, -0.012, 0.218)), ((0, -0.056, 0.176),) * 3)], "a")
    f.gem("nose_tip", "skin", (0, -0.022, 0.184), (0, 1, 0), 0.032, 0.054, n=7)
    # one eye open, the other under the cap
    eye = lambda pts: [(0.058 + x, 0.008 + y + 0.10 * x) for x, y in pts]
    f.decal("eye_white", "white", oval(0.060, 0.012, 0.031, 0.026, 7), "head", 0.003)
    f.decal("iris", "iris", oval(0.056, 0.012, 0.018, 0.019, 7), "head", 0.005)
    f.decal("pupil", "dark", oval(0.056, 0.012, 0.007, 0.012, 5), "head", 0.0065)
    f.decal("lid", "skin_dark", eye([(-0.032, 0.022), (0.036, 0.022), (0.034, 0.034), (-0.030, 0.034)]), "head", 0.008)
    # laugh from ear to ear
    f.plate("mouth", "lip", [(-0.090, 0.028), (-0.066, -0.024), (-0.034, -0.054), (0.034, -0.054), (0.066, -0.024), (0.090, 0.028), (0.0, 0.010)], (0, -0.078, 0.126), (1, 0, 0), (0, 1, 0.08), 0.012)
    f.plate("tongue", "tongue", [(-0.034, -0.046), (0.034, -0.046), (0.024, -0.022), (-0.024, -0.022)], (0, -0.078, 0.137), (1, 0, 0), (0, 1, 0.08), 0.004)
    for x, y, s in ((-0.066, 0.016, -1), (-0.036, 0.008, -1), (0.0, 0.002, -1), (0.036, 0.008, -1), (0.066, 0.016, -1), (-0.030, -0.048, 1), (0.030, -0.048, 1)):
        f.plate("tooth", "white", [(-0.012, 0), (0.012, 0), (0, 0.022 * s)][::s], (x, -0.078 + y, 0.137), (1, 0, 0), (0, 1, 0.08), 0.007)
    # cap: pulled over the right eye, tip bent to the left
    with f.at((0, -0.006, 0), turned(z=19)):
        f.loft("cap", lambda band, side: "red_dark" if band == 0 or (side + band) % 3 == 0 else "red", [
            [np.array([w * np.sin(a) + cx, y + dy * np.cos(a), d * np.cos(a) + cz]) for a in 2 * np.pi * (np.arange(10) + 0.5) / 10] for y, w, d, cx, cz, dy in (
                (0.036, 0.142, 0.152, 0.0, 0.0, 0.010), (0.030, 0.166, 0.174, 0.0, -0.002, 0.010), (0.078, 0.168, 0.168, 0.0, -0.004, 0.008), (0.150, 0.146, 0.136, 0.004, -0.012, 0.0), (0.214, 0.096, 0.090, 0.022, -0.024, 0.0))], "a")
        f.tube("cap_tip", ["red", "red_dark", "red"], [(0.022, 0.204, -0.024), (0.064, 0.254, -0.036), (0.142, 0.262, -0.044), (0.206, 0.190, -0.040)], [(0.096, 0.090), (0.066, 0.062), (0.044, 0.040), 0], n=8, hint=(0, 0, 1), hide="a")
        with f.at((0.050, 0.156, 0.110), turned(x=-32, y=20, z=8)):
            f.plate("patch", "patch", oval(0, 0, 0.044, 0.038, 7), (0, 0, 0), (1, 0, 0), (0, 1, 0), 0.010)
            for a in range(0, 360, 60):
                s, c = np.sin(np.radians(a + 20)), np.cos(np.radians(a + 20))
                f.plate("stitch", "stitch", [(-0.0045, 0.026), (0.0045, 0.026), (0.0045, 0.054), (-0.0045, 0.054)], (0, 0, 0.008), (c, -s, 0), (s, c, 0), 0.006)
    f.gem("cap_leaf", "leaf", (-0.164, 0.128, 0.034), (-0.35, 1, 0.1), 0.030, 0.108, n=4, waist=0.4)
    for s in (-1, 1):
        f.gem("bead", "bead", (s * 0.156, -0.020, 0.066), (0, 1, 0), 0.018, 0.034, n=5)
        f.stud("bone_drop", "bone", (s * 0.158, -0.036, 0.068), (0, -1, 0), 0.015, 0.062, n=5)

f.run()
