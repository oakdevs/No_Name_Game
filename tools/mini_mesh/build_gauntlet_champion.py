"""Board miniature of the Gauntlet Champion: bald, black beard, broad grin, golden mask with laurel, black plate, red cloak, spiked gauntlet, spear."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#bd8d6b"), "scar": ("Skin", "#d4a38d"), "lip": ("Skin", "#814d42"),
    "hair": ("Hair", "#615c68"), "hair_light": ("Hair", "#847c84"), "brow": ("Hair", "#381c49"),
    "plate": ("Metal", "#9d959e"), "plate_dark": ("Metal", "#847f88"), "steel": ("Metal", "#ececf0"), "steel_dark": ("Metal", "#b8b4ba"), "gold": ("Metal", "#fbc35b"), "gold_dark": ("Metal", "#d4a830"),
    "red": ("Cloth", "#d0515f"), "red_dark": ("Cloth", "#b51251"), "lining": ("Cloth", "#961f4d"), "black": ("Cloth", "#7b737c"), "leather": ("Cloth", "#84706b"), "wood": ("Cloth", "#a3785c"),
    "sole": ("Cloth", "#645c68"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#9a785b"),
}
f = Figure("mini_gauntlet_champion", MATTE, PAINTS, source="tools/mini_mesh/build_gauntlet_champion.py")

boots(f, "plate", "sole", x=0.128, wide=0.084)
with f.both_sides():
    f.loft("toe_rim", "gold", [[np.array([0.128 + x, y, z]) for x, y, z in ((-w, y, 0.050), (-w * 0.55, y, d), (w * 0.55, y, d), (w, y, 0.050))] for y, w, d in ((0.030, 0.0845, 0.129), (0.050, 0.082, 0.126))], "ab")
legs(f, "black", bottom=0.220, top=0.425, x=0.124, radii=(0.068, 0.086, 0.086))
greaves(f, "plate", "plate_dark", "gold", x=0.126, wide=0.077)
f.rings("hips", "black", [(0.350, 0.146, 0.118), (0.452, 0.124, 0.102)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.446, rx=0.126, rz=0.104, wide=0.054, long=0.114, flare=0.42, skip=(0, 4), tip=0.012)
tabard(f, "red", "gold", 0.440, 0.200)
cuirass(f, "plate", "plate_dark", rows=((0.440, 0.128, 0.104), (0.505, 0.134, 0.112), (0.585, 0.168, 0.128), (0.645, 0.156, 0.108), (0.690, 0.086, 0.070)))
belt(f, "leather", "gold", y=0.450, rx=0.134, rz=0.112, high=0.042)
strap(f, "red", (-0.124, 0.640), (0.118, 0.500), "chest", 0.050, 0.018, 6)
strap(f, "red_dark", (-0.110, 0.612), (0.104, 0.482), "chest", 0.012, 0.024, 6)
cloak(f, "red", "red_dark", "gold", "lining", [(0.700, 0.112, -0.116, -0.060), (0.570, 0.200, -0.158, -0.074), (0.390, 0.242, -0.188, -0.092), (0.162, 0.290, -0.232, -0.112), (0.124, 0.298, -0.238, -0.114)], edge=0.07)
pauldron(f, "plate", "gold", 1, at=(0.168, 0.626, 0.0), size=1.14, lames=2)
neck(f, "skin", "black", high=0.748)
# the cloak lies over the right shoulder, held by the medal
f.loft("wrap", lambda band, side: "red" if (band + side // 2) % 2 else "red_dark", [
    [np.array([-0.012 + wide * np.cos(a), y + (0.095 * np.cos(a) if np.cos(a) < 0 else 0.030 * np.cos(a)) * drop, depth * np.sin(a) - 0.008]) for a in 2 * np.pi * (np.arange(12) + 0.5) / 12]
    for y, wide, depth, drop in ((0.624, 0.232, 0.144, 1.5), (0.664, 0.222, 0.140, 1.1), (0.676, 0.176, 0.122, 0.7), (0.712, 0.140, 0.108, 0.3), (0.706, 0.090, 0.080, 0.0))
], "ab")
standing_collar(f, "black", "gold", low=0.690, high=0.754, wide=0.092, deep=0.084)
f.stud("medal", "gold", (-0.084, 0.612, 0.134), (-0.25, 0.2, 1), 0.044, 0.014, n=9)
f.stud("medal_heart", "gold_dark", (-0.087, 0.614, 0.146), (-0.25, 0.2, 1), 0.030, 0.006, n=8)
star(f, "gold", "gold", (-0.088, 0.615, 0.150), (-0.25, 0.2, 1), 4, 0.022, 0.010, 0.010)

hand = np.array([-0.292, 0.506, 0.128])
plated_arm(f, "black", "plate", "gold", "black", (-0.262, 0.500, -0.004), hand, -1, shoulder=(0.156, 0.616, 0.0), out=(-0.2, 0, 1), grip=1.32, thick=1.10)
with f.at(hand, aimed((0.0, 1, 0.0), (0.3, 0, 1))):
    pole(f, "wood", "gold", -0.470, 0.440, 0.019, bands=(0.404,))
    f.gem("pole_foot", "gold", (0, -0.470, 0), (0, 1, 0), 0.034, 0.066, n=6)
    f.tube("socket", "gold", [(0, 0.424, 0), (0, 0.448, 0), (0, 0.470, 0)], [0.030, 0.034, 0.024], n=6)
    spear_head(f, "steel", "steel_dark", 0.462, long=0.226, wide=0.046, thick=0.022)
elbow, low = np.array([0.272, 0.484, -0.004]), np.array([0.304, 0.368, 0.050])
plated_arm(f, "black", "plate", "gold", "black", elbow, low, 1, shoulder=(0.156, 0.616, 0.0), axis=(0, 0.3, 1), out=(0.3, -1, 0.2), grip=1.36, thick=1.20)
for t, side, forward in ((0.24, 1.0, 0.45), (0.24, 0.5, 1.0), (0.54, 1.0, 0.30), (0.54, 0.45, 1.0)):
    d = unit((side, 0.10, forward))
    f.stud("spike", "gold", elbow + (low - elbow) * t + d * 0.058, d, 0.022, 0.046, n=4)

with f.at((0.0, 0.880, 0.012), turned(x=-10), 0.98):
    bald_head(f, "skin", nose=False)
    f.stud("nose", "skin", (0, -0.044, 0.133), (0, 0.10, 1), 0.021, 0.022, n=4)
    plain_face(f, "iris", "brow", slant=0.16, frown=0.014, open=0.019, wide=0.030, thick=0.019)
    f.decal("scar", "scar", [(-0.106, -0.028), (-0.100, -0.020), (-0.052, -0.052), (-0.056, -0.060)], "head", 0.009)
    beard(f, "hair", "hair", ((-0.080, 0.132, 0.134, 0.070), (-0.112, 0.124, 0.141, 0.060), (-0.150, 0.096, 0.146, 0.056), (-0.186, 0.044, 0.132, 0.080)))
    with f.both_sides():
        lock(f, "hair", [(0.142, 0.010, 0.050), (0.138, -0.050, 0.078), (0.110, -0.110, 0.112)], [0.014, 0.030, 0.010], 0.6, name="sideburn")
        lock(f, "hair", [(0.0, -0.066, 0.144), (0.034, -0.068, 0.146), (0.068, -0.084, 0.136)], [0.010, 0.013, 0.004], 0.7, out=(0, 0.3, 1), name="moustache")
    f.plate("mouth", "lip", [(-0.056, 0.012), (-0.040, -0.026), (0.040, -0.026), (0.056, 0.012)], (0, -0.096, 0.139), (1, 0, 0), (0, 1, 0), 0.007)
    f.plate("teeth", "white", [(-0.050, 0.008), (-0.036, -0.020), (0.036, -0.020), (0.050, 0.008)], (0, -0.096, 0.143), (1, 0, 0), (0, 1, 0), 0.006)
    # golden mask pushed up on the forehead, laurel at the sides
    f.loft("band", "gold", [skull_ring(y, w, zf, zb, g) for y, w, zf, zb, g in ((0.052, 0.147, 0.136, 0.140, 0.006), (0.058, 0.147, 0.136, 0.140, 0.014), (0.098, 0.137, 0.125, 0.132, 0.016), (0.104, 0.136, 0.124, 0.132, 0.004))], "ab")
    f.loft("mask", lambda band, side: "gold" if side % 2 == 0 else "gold_dark", [[np.array(p) for p in ring] for ring in (
        ((-0.106, 0.066, 0.118), (-0.050, 0.040, 0.156), (0.0, 0.060, 0.166), (0.050, 0.040, 0.156), (0.106, 0.066, 0.118)),
        ((-0.104, 0.118, 0.104), (-0.054, 0.120, 0.142), (0.0, 0.124, 0.156), (0.054, 0.120, 0.142), (0.104, 0.118, 0.104)),
        ((-0.070, 0.176, 0.056), (-0.036, 0.196, 0.084), (0.0, 0.218, 0.092), (0.036, 0.196, 0.084), (0.070, 0.176, 0.056)),
    )])
    with f.both_sides():
        f.plate("mask_eye", "dark", [(-0.036, -0.004), (-0.012, -0.022), (0.030, -0.006), (0.036, 0.020), (-0.004, 0.022)], (0.054, 0.104, 0.130), (1, 0.10, -0.30), (0, 1, -0.16), 0.022)
        f.stud("laurel_knot", "gold", (0.150, 0.080, 0.040), (1, 0, 0.3), 0.024, 0.014, n=6)
        for k, (az, y, lean) in enumerate(((48, 0.126, 0.5), (66, 0.108, 0.9), (76, 0.146, 0.4), (90, 0.112, 0.9), (102, 0.148, 0.4), (116, 0.112, 0.9))):
            s, c = np.sin(np.radians(az)), np.cos(np.radians(az))      # two rows of leaves close to the skull, tips up and back
            r = 1.0 - max(0.0, y - 0.105) * 2.6
            f.gem("laurel", "gold" if k % 2 else "gold_dark", (0.154 * s * r, y, 0.146 * c * r), (c * lean - s * 0.35, 1, -s * lean - c * 0.35), 0.026, 0.070, n=4, waist=0.42)

f.run()
