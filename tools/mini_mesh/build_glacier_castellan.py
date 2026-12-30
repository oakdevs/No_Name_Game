"""Board miniature of the Glacier Castellan: bald old man with white side hair and a long moustache, collar of ice, violet cloak, keys, ice spear."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f0ba9f"), "crease": ("Skin", "#cf9e84"), "lip": ("Skin", "#b48473"),
    "hair": ("Hair", "#dbd4d8"), "hair_dark": ("Hair", "#bdb5be"), "hair_light": ("Hair", "#f3f0f3"), "brow": ("Hair", "#e4dce0"),
    "plate": ("Metal", "#d3cbd4"), "plate_dark": ("Metal", "#b8b0ba"), "silver": ("Metal", "#e7e0e8"), "gold": ("Metal", "#d8b06b"),
    "violet": ("Cloth", "#915cb0"), "violet_dark": ("Cloth", "#7c429b"), "lining": ("Cloth", "#641185"), "navy": ("Cloth", "#5c5c96"), "shaft": ("Cloth", "#6868a3"),
    "leather": ("Cloth", "#957c6c"), "leather_dark": ("Cloth", "#7c6051"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#68a3d8"),
}
ICE = {"ice": ("Ice", "#6cb8f0"), "ice_light": ("Ice", "#b4e2fc"), "ice_dark": ("Ice", "#3c88d8")}
f = Figure("mini_glacier_castellan", {**MATTE, "Ice": (None, 0.0, 0.25, 0.18)}, {**PAINTS, **ICE}, source="tools/mini_mesh/build_glacier_castellan.py")

boots(f, "leather", "leather_dark", "plate", x=0.124)
legs(f, "navy", bottom=0.220, top=0.420, x=0.120, radii=(0.064, 0.082, 0.082))
greaves(f, "plate", "plate_dark", "silver", x=0.122, wide=0.074)
f.rings("hips", "navy", [(0.350, 0.140, 0.114), (0.446, 0.116, 0.096)], n=10, hide="ab")
tassets(f, "plate", "silver", count=8, y=0.442, rx=0.120, rz=0.100, wide=0.050, long=0.112, flare=0.42, skip=(0, 4), tip=0.012)
tabard(f, "navy", "silver", 0.440, 0.205)
star(f, "ice_light", "ice", (0, 0.284, 0.154), (0, 0.1, 1), 6, 0.034, 0.010, 0.012, short=0.9)
cuirass(f, "plate", "plate_dark", rows=((0.436, 0.120, 0.100), (0.500, 0.126, 0.108), (0.575, 0.158, 0.124), (0.632, 0.146, 0.104), (0.676, 0.082, 0.068)))
f.rings("belt", "plate_dark", [(0.424, 0.128, 0.108), (0.462, 0.126, 0.106)], n=12)
star(f, "ice_light", "ice", (-0.052, 0.560, 0.124), (-0.2, 0.05, 1), 8, 0.056, 0.016, 0.016)
strap(f, "violet", (0.112, 0.630), (-0.112, 0.460), "chest", 0.046, 0.016, 6)
cloak(f, "violet", "violet_dark", "silver", "lining", [(0.690, 0.104, -0.070, -0.030), (0.560, 0.192, -0.142, -0.066), (0.380, 0.240, -0.186, -0.088), (0.160, 0.290, -0.230, -0.108), (0.122, 0.298, -0.236, -0.110)], edge=0.07)
pauldron(f, "plate", "silver", 1, at=(0.156, 0.612, 0.0), size=1.00, lames=1)
pauldron(f, "plate", "silver", -1, at=(0.156, 0.612, 0.0), size=1.00, lames=1)
neck(f, "skin", "navy", high=0.746)
cowl(f, "violet", "violet_dark", front=0.606, side=0.640, back=0.500, wide=0.206, near=0.146, neck=0.692)
# collar of ice: splinters around the neck, open in front
for k in range(11):
    a = np.radians(44 + 272 * k / 10)
    s, c = np.sin(a), np.cos(a)
    long = 0.166 if k % 2 == 0 else 0.124
    f.gem("ice_collar", ("ice_light", "ice", "ice_dark")[k % 3 if k % 2 else 1 - (k // 2) % 2], (s * 0.166, 0.716, c * 0.136 - 0.010), (s * 0.66, 1, c * 0.66), 0.038, long, n=4, waist=0.45)
# brooch with the keys of the keep
f.stud("brooch", "silver", (0.094, 0.634, 0.128), (0.25, 0.2, 1), 0.036, 0.014, n=6)
star(f, "ice_light", "ice", (0.096, 0.637, 0.140), (0.25, 0.2, 1), 4, 0.022, 0.009, 0.010)
f.tube("key_ring", "gold", [(0.096 + 0.026 * np.sin(a), 0.576 + 0.026 * np.cos(a), 0.150) for a in np.linspace(0, 2 * np.pi, 7)], [0.0065] * 7, n=4, hint=(0, 0, 1), hide="ab")
for k, (x, turn) in enumerate(((0.070, -14), (0.096, 0), (0.122, 14))):
    with f.at((x, 0.556, 0.152 + 0.004 * k), turned(z=turn)):
        f.plate("key", "gold", [(-0.006, 0), (-0.006, -0.074), (0.020, -0.074), (0.020, -0.050), (0.007, -0.050), (0.006, 0)], (0, 0, 0), (1, 0, 0), (0, 1, 0), 0.010)

hand = np.array([-0.290, 0.500, 0.128])
plated_arm(f, "navy", "plate", "silver", "skin", (-0.256, 0.490, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.25, thick=1.04)
with f.at(hand, aimed((0.0, 1, 0.0), (0.3, 0, 1))):
    pole(f, "shaft", "silver", -0.480, 0.330, 0.018, bands=(0.300,))
    f.tube("socket", "silver", [(0, 0.318, 0), (0, 0.352, 0), (0, 0.392, 0), (0, 0.412, 0)], [0.024, 0.030, 0.044, 0.030], n=6)
    star(f, "ice_light", "ice", (0, 0.374, 0.034), (0, 0, 1), 4, 0.032, 0.012, 0.012)
    crystal(f, "ice_light", "ice", "ice_dark", (0, 0.400, 0), high=0.290, wide=0.050)
plated_arm(f, "navy", "plate", "silver", "skin", (0.262, 0.474, -0.006), (0.292, 0.362, 0.050), 1, axis=(0, 0.3, 1), out=(0.3, -1, 0.2), grip=1.20, thick=1.04)

with in_head(f):
    bald_head(f, "skin", nose=False)
    f.stud("nose", "skin", (0, -0.040, 0.133), (0, 0.05, 1), 0.020, 0.026, n=4)
    plain_face(f, "iris", "brow", slant=0.14, frown=0.018, open=0.018, wide=0.030, thick=0.022)
    mouth_line(f, "lip", [(-0.022, -0.106), (0.0, -0.100), (0.022, -0.106)])
    with f.both_sides():
        f.decal("crease", "crease", [(0.074, -0.052), (0.080, -0.050), (0.094, -0.092), (0.088, -0.094)], "head", 0.003)
        f.decal("crease", "crease", [(0.010, 0.062), (0.052, 0.074), (0.052, 0.080), (0.010, 0.068)], "head", 0.003)
        lock(f, "brow", [(0.050, 0.030, 0.140), (0.094, 0.050, 0.126), (0.136, 0.044, 0.112)], [0.012, 0.018, 0], 0.7, name="brow_tuft")
        # long moustache down to the chest
        lock(f, "hair_light", [(0.000, -0.066, 0.146), (0.048, -0.078, 0.154), (0.076, -0.150, 0.152), (0.072, -0.236, 0.156), (0.058, -0.318, 0.152)], [0.014, 0.026, 0.024, 0.020, 0], 0.66, out=(0.3, 0, 1), name="moustache")
    f.loft("hair", lambda band, side: "hair_dark" if side % 2 else "hair", [[p * (1.05, 1, 1.05) for p in skull_ring(y, w, zf, zb, 0.010, True)] for y, w, zf, zb in ((-0.106, 0.104, 0.13, 0.080), (-0.040, 0.138, 0.137, 0.120), (0.050, 0.146, 0.137, 0.140), (0.090, 0.136, 0.110, 0.128))], "ab")
    items = []
    for k, a in enumerate((64, 84, 106, 130, 156, 180)):
        for s in ((1, -1) if a < 180 else (1,)):
            items.append((s * a, s * (a + 16), 24, 10 + 6 * (k % 2), 0 + 10 * (k % 2), 0.056, (1.30, 1.46, 1.58, 1.50, 1.58, 1.46)[k], "hair_light" if k % 2 else "hair"))
            items.append((s * a, s * (a + 12), 8, -10, -24, 0.054, 1.46 - 0.06 * (k % 2), "hair" if k % 2 else "hair_dark"))
    wisps(f, ["hair"], items)

f.run()
