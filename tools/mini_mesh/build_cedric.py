"""Board miniature of Cedric, the veteran vanguard: black hair with pale streaks, green cloak, winged sword, oval sun shield."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f0b996"), "lip": ("Skin", "#a3705f"), "scar": ("Skin", "#c2806b"), "stubble": ("Skin", "#c69e84"),
    "hair": ("Hair", "#746c7c"), "hair_dark": ("Hair", "#4a495f"), "streak": ("Hair", "#c29f84"), "brow": ("Hair", "#381c42"),
    "plate": ("Metal", "#d3d3d8"), "plate_dark": ("Metal", "#b4b4be"), "steel": ("Metal", "#ececf0"), "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"), "emerald": ("Metal", "#1bb580"),
    "green": ("Cloth", "#689a6f"), "green_dark": ("Cloth", "#4e8963"), "lining": ("Cloth", "#2e7454"), "blue": ("Cloth", "#4a74be"), "blue_dark": ("Cloth", "#3868ac"), "navy": ("Cloth", "#435c84"),
    "leather": ("Cloth", "#9a7463"), "leather_dark": ("Cloth", "#84604d"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#d8b045"),
}
f = Figure("mini_cedric", MATTE, PAINTS, source="tools/mini_mesh/build_cedric.py")

boots(f, "leather", "leather_dark", "plate", x=0.124)
legs(f, "navy", bottom=0.220, top=0.420, x=0.120, radii=(0.064, 0.082, 0.082))
greaves(f, "plate", "plate_dark", "gold", x=0.122, wide=0.074)
f.rings("hips", "navy", [(0.350, 0.140, 0.114), (0.446, 0.116, 0.096)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.442, rx=0.120, rz=0.100, wide=0.050, long=0.106, flare=0.42, skip=(0, 4), tip=0.012)
tabard(f, "blue", "gold", 0.440, 0.205, mark="gold")
cuirass(f, "plate", "plate_dark", "gold", rows=((0.436, 0.120, 0.100), (0.500, 0.126, 0.108), (0.575, 0.158, 0.124), (0.632, 0.146, 0.104), (0.676, 0.082, 0.068)))
belt(f, "leather", "gold", y=0.444, rx=0.128, rz=0.108, high=0.040)
cloak(f, "green", "green_dark", "green_dark", "lining", [(0.690, 0.100, -0.070, -0.030), (0.560, 0.186, -0.142, -0.070), (0.380, 0.234, -0.186, -0.092), (0.128, 0.286, -0.236, -0.114)], hem=False, wave=0.020)
pauldron(f, "plate", "gold", 1, at=(0.156, 0.624, 0.0), size=1.02, lames=1)
pauldron(f, "plate", "gold", -1, at=(0.156, 0.624, 0.0), size=1.02, lames=1)
neck(f, "skin", "navy")
cowl(f, "green", "green_dark", front=0.572, side=0.650, neck=0.722, near=0.142, dip=0.012)
with f.at((-0.050, 0.634, 0.136), turned(x=-20, y=-14, z=8)):      # winged brooch
    with f.both_sides():
        lock(f, "gold", [(0.0, 0.0, 0.0), (0.040, 0.012, 0.004), (0.082, 0.020, -0.014)], [0.012, 0.018, 0], 0.5, out=(0, 0, 1), name="brooch")
    star(f, "emerald", "emerald", (0, 0.004, 0.006), (0, 0, 1), 2, 0.026, 0.020, 0.016)

hand = np.array([-0.290, 0.512, 0.128])
plated_arm(f, "navy", "plate", "gold", "skin", (-0.256, 0.500, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.25, thick=1.04)
with f.at(hand, aimed((-0.16, 1, 0.02), (0.35, 0, 1))):
    sword(f, "steel", "gold", "leather_dark", length=0.450, wide=0.046, thick=0.016, handle=0.104, span=0.070, core="plate_dark")
    for sx in (-1, 1):
        lock(f, "gold", [(sx * 0.030, 0.062, 0.0), (sx * 0.074, 0.056, 0.0), (sx * 0.108, 0.080, 0.0)], [0.020, 0.018, 0], 0.7, out=(0, 0, 1), name="guard_wing")
    star(f, "emerald", "emerald", (0, 0.066, 0.016), (0, 0, 1), 2, 0.026, 0.020, 0.014)
plated_arm(f, "navy", "plate", "gold", "skin", (0.250, 0.486, -0.010), (0.214, 0.414, 0.122), 1, axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1), thick=1.04)
with f.at(*shield(f, disc(0.118, 0.150), "blue", "gold", "leather_dark", (0.232, 0.396, 0.156), (0.50, 0.10, 1), shade="blue_dark", border=0.18, grow=1.17)):
    star(f, "gold", "gold_dark", (0, 0, 0), (0, 0, 1), 8, 0.092, 0.036, 0.024, tall=1.22)

with in_head(f):
    head(f)
    plain_face(f, "iris", "brow", slant=0.12, frown=0.014, open=0.019, wide=0.031, thick=0.019)
    f.decal("stubble", "stubble", [(-0.050, -0.104), (-0.030, -0.132), (0.030, -0.132), (0.050, -0.104)], "head", 0.003)
    mouth_line(f, "lip", [(-0.030, -0.101), (0.0, -0.094), (0.030, -0.101)])
    f.decal("scar", "scar", [(0.062, -0.040), (0.068, -0.042), (0.096, -0.078), (0.092, -0.080)], "head", 0.004)
    f.decal("scar", "scar", [(-0.094, -0.040), (-0.090, -0.036), (-0.066, -0.066), (-0.070, -0.069)], "head", 0.004)
    tousled(f, ["hair", "hair_dark", "hair"], [
        (-8, -34, 82, 40, 20, 0.052, 1.10, ["hair", "streak", "hair"]), (8, 14, 82, 40, 24, 0.052, 1.10, "hair"), (36, 44, 80, 32, 12, 0.056, 1.20, "hair_dark"), (-44, -64, 80, 22, 2, 0.058, 1.36, ["hair", "streak", "hair"]), (60, 72, 78, 18, -4, 0.056, 1.24, "hair"),
    ], size=(0.182, 0.206, 0.180), sides=1.46, extra=[(-24, -60, 88, 66, 44, 0.054, 1.56, ["streak", "streak", "hair"]), (30, 74, 88, 66, 46, 0.054, 1.50, "hair"), (0, 10, 88, 72, 60, 0.050, 1.36, "hair_dark")])

f.run()
