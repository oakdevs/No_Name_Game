"""Board miniature of Sentinel Kael: dark hair with a white forelock, violet plate, blue cloak with a medallion, spear and round shield."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#dcac89"), "lip": ("Skin", "#8e5c31"), "mark": ("Skin", "#ac805f"), "shaved": ("Skin", "#a78477"),
    "hair": ("Hair", "#846c77"), "hair_dark": ("Hair", "#615160"), "white_lock": ("Hair", "#f7e8dc"), "brow": ("Hair", "#401c45"),
    "plate": ("Metal", "#a69eb9"), "plate_dark": ("Metal", "#8d88a7"), "steel": ("Metal", "#e3dcec"), "steel_dark": ("Metal", "#bdb9c7"), "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"), "gem": ("Metal", "#51a2e8"),
    "blue": ("Cloth", "#517cd4"), "blue_dark": ("Cloth", "#386cba"), "lining": ("Cloth", "#1f5192"), "violet": ("Cloth", "#686485"),
    "leather": ("Cloth", "#91706b"), "leather_dark": ("Cloth", "#74555c"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#e8b645"),
}
f = Figure("mini_trial_sentinel", MATTE, PAINTS, source="tools/mini_mesh/build_trial_sentinel.py")

boots(f, "plate_dark", "leather_dark", "plate")
legs(f, "violet", bottom=0.220, top=0.420, x=0.116, radii=(0.062, 0.080, 0.080))
greaves(f, "plate", "plate_dark", "gold")
f.rings("hips", "violet", [(0.350, 0.136, 0.112), (0.446, 0.112, 0.094)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.442, rx=0.116, rz=0.098, wide=0.048, long=0.110, flare=0.42, skip=(0, 4), tip=0.012)
tabard(f, "blue", "gold", 0.440, 0.208, mark="gold")
cuirass(f, "plate", "plate_dark", "gold", wedge=(0.096, 0.604, 0.566))
star(f, "gold", "gold_dark", (0, 0.566, 0.126), (0, 0, 1), 2, 0.044, 0.036, 0.010)
star(f, "gem", "gem", (0, 0.566, 0.132), (0, 0, 1), 2, 0.030, 0.022, 0.018)
belt(f, "leather", "gold", y=0.444, rx=0.124, rz=0.106, high=0.040)
cloak(f, "blue", "blue_dark", "gold", "lining", [(0.690, 0.100, -0.070, -0.030), (0.560, 0.180, -0.140, -0.070), (0.380, 0.224, -0.184, -0.092), (0.176, 0.270, -0.226, -0.112), (0.142, 0.278, -0.232, -0.114)])
pauldron(f, "plate", "gold", 1, at=(0.150, 0.620, 0.0), size=1.0, lames=1)
pauldron(f, "plate", "gold", -1, at=(0.150, 0.620, 0.0), size=1.0, lames=1)
neck(f, "skin", "violet")
cowl(f, "blue", "blue_dark", front=0.610, side=0.662, neck=0.700)
standing_collar(f, "violet", "gold", low=0.676, high=0.746, wide=0.086, deep=0.080)
f.stud("medallion", "gold", (0.082, 0.634, 0.120), (0.25, 0.25, 1), 0.040, 0.012, n=8)
star(f, "gold", "gold_dark", (0.084, 0.636, 0.130), (0.25, 0.25, 1), 4, 0.030, 0.012, 0.012)

hand = np.array([-0.284, 0.500, 0.128])
plated_arm(f, "violet", "plate", "gold", "skin", (-0.250, 0.496, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.2)
with f.at((hand[0], 0, hand[2])):
    pole(f, "leather", "gold", 0.0, 0.930, 0.0175, bands=())
    f.tube("foot", "gold", [(0, 0.0, 0), (0, 0.064, 0), (0, 0.074, 0)], [0.028, 0.026, 0.020], n=6)
    f.tube("socket", "gold", [(0, 0.890, 0), (0, 0.900, 0), (0, 0.956, 0), (0, 0.968, 0)], [0.028, 0.034, 0.030, 0.022], n=6)
    star(f, "gem", "gem", (0, 0.928, 0.028), (0, 0, 1), 2, 0.024, 0.016, 0.012)
    spear_head(f, "steel", "steel_dark", 0.965, 0.220, 0.050, 0.022, low=0.36)
plated_arm(f, "violet", "plate", "gold", "skin", (0.246, 0.488, -0.010), (0.214, 0.416, 0.122), 1, axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1))
with f.at(*shield(f, disc(0.130, 0.140), "blue", "steel", "leather", (0.232, 0.398, 0.156), (0.50, 0.10, 1), shade="blue_dark", border=0.24, grow=1.17)):
    star(f, "gold", "gold_dark", (0, 0, 0), (0, 0, 1), 8, 0.094, 0.030, 0.022)
    for x, y in ((0, 0.122), (0, -0.122), (0.113, 0), (-0.113, 0)):
        f.stud("rivet", "gold", (x, y, -0.012), (0, 0, 1), 0.014, 0.012, n=5)

with in_head(f):
    head(f)
    plain_face(f, "iris", "brow", slant=0.15, frown=0.010, open=0.020, wide=0.031, thick=0.018)
    mouth_line(f, "lip", [(-0.034, -0.088), (-0.012, -0.099), (0.014, -0.099), (0.038, -0.086)])
    with f.both_sides():
        for y in (-0.046, -0.058):
            f.decal("mark", "mark", [(0.092, y), (0.114, y + 0.006), (0.114, y + 0.001), (0.092, y - 0.004)], "head", 0.003)
        f.decal("shaved", "shaved", [(0.112, -0.010), (0.139, -0.010), (0.136, 0.060), (0.108, 0.060)], "head", 0.003)
    f.loft("undercut", "shaved", [skull_ring(y, w, zf, zb, 0.006, True) for y, w, zf, zb in ((-0.060, 0.128, 0.137, 0.108), (0.045, 0.149, 0.137, 0.142), (0.110, 0.136, 0.122, 0.130))], "ab")
    f.loft("hair", "hair_dark", [skull_ring(y, w, zf, zb, 0.014, o) for y, w, zf, zb, o in ((0.066, 0.146, 0.130, 0.138, True), (0.084, 0.143, 0.128, 0.138, False), (0.150, 0.096, 0.084, 0.100, False), (0.186, 0.040, 0.030, 0.044, False))])
    wisps(f, ["hair", "hair_dark"], [
        (20, -24, 84, 44, 6, 0.058, 1.18, "white_lock"), (4, -46, 84, 46, 14, 0.056, 1.34, "white_lock"), (26, 36, 82, 44, 20, 0.052, 1.24, "hair"), (46, 62, 80, 42, 28, 0.056, 1.36, "hair_dark"), (-54, -76, 80, 44, 26, 0.058, 1.44, "hair"),
        (76, 92, 80, 38, 24, 0.060, 1.42, "hair"), (-88, -104, 80, 36, 22, 0.060, 1.40, "hair_dark"), (112, 126, 80, 34, 14, 0.064, 1.36, "hair_dark"), (-122, -134, 80, 34, 14, 0.064, 1.36, "hair"), (148, 156, 80, 30, 8, 0.066, 1.32, "hair"), (180, 180, 80, 30, 4, 0.066, 1.30, "hair_dark"), (-152, -160, 80, 30, 8, 0.066, 1.32, "hair_dark"),
        (50, 70, 88, 66, 54, 0.050, 1.42, "hair"), (-40, -76, 88, 66, 52, 0.050, 1.46, "hair"), (170, 150, 88, 62, 50, 0.054, 1.30, "hair"), (10, 20, 88, 74, 66, 0.046, 1.30, "hair_dark"),
    ])
    f.stud("crown", "hair", (0, 0.196, 0), (0, 1, 0), 0.076, 0.022, n=8)

f.run()
