"""Board miniature of Draven, the lantern warden: brown curls with a grey side, goatee, blue cloak, spear with a lantern."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f3ba9e"), "lip": ("Skin", "#9a5145"), "tongue": ("Skin", "#d79184"),
    "hair": ("Hair", "#a3785b"), "hair_dark": ("Hair", "#855c42"), "grey": ("Hair", "#cbc7d0"), "brow": ("Hair", "#744322"),
    "plate": ("Metal", "#d3d3d8"), "plate_dark": ("Metal", "#b4b4be"), "steel": ("Metal", "#ececf0"), "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"),
    "blue": ("Cloth", "#4e7bcb"), "blue_dark": ("Cloth", "#316cb5"), "lining": ("Cloth", "#1f4d91"), "navy": ("Cloth", "#435c84"),
    "leather": ("Cloth", "#9a705f"), "leather_dark": ("Cloth", "#815c49"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#689ee8"),
}
f = Figure("mini_draven", MATTE, {**PAINTS, "flame": ("Cloth", "#fbc763"), "flame_light": ("Cloth", "#ffe8a3"), "gem": ("Metal", "#68b0f4")}, source="tools/mini_mesh/build_draven.py")

boots(f, "leather", "leather_dark", "plate", x=0.120)
legs(f, "navy", bottom=0.220, top=0.420, x=0.116, radii=(0.062, 0.080, 0.080))
greaves(f, "plate", "plate_dark", "gold")
f.rings("hips", "navy", [(0.350, 0.136, 0.112), (0.446, 0.112, 0.094)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.442, rx=0.116, rz=0.098, wide=0.048, long=0.100, flare=0.42, skip=(0, 4), tip=0.012)
tabard(f, "blue", "gold", 0.440, 0.212, mark="gold")
cuirass(f, "plate", "plate_dark")
strap(f, "leather", (0.090, 0.622), (-0.080, 0.470), "chest", 0.017, 0.012, 6)
belt(f, "leather", "gold", y=0.444, rx=0.124, rz=0.106, high=0.040)
cloak(f, "blue", "blue_dark", "gold", "lining", [(0.690, 0.100, -0.070, -0.030), (0.560, 0.180, -0.140, -0.070), (0.380, 0.224, -0.184, -0.092), (0.176, 0.270, -0.226, -0.112), (0.142, 0.278, -0.232, -0.114)])
pauldron(f, "plate", "gold", 1, at=(0.150, 0.616, 0.0), size=0.98, lames=1)
pauldron(f, "plate", "gold", -1, at=(0.150, 0.616, 0.0), size=0.98, lames=1)
neck(f, "skin")
cowl(f, "blue", "blue_dark", front=0.578, side=0.644, neck=0.700, trim="gold")
standing_collar(f, "blue_dark", "gold", low=0.676, high=0.744, wide=0.088, deep=0.082)
f.stud("clasp", "gold", (0, 0.640, 0.122), (0, 0.25, 1), 0.036, 0.018, n=8)
star(f, "gem", "gem", (0, 0.643, 0.132), (0, 0.25, 1), 4, 0.020, 0.018, 0.018)

hand = np.array([-0.284, 0.500, 0.128])
plated_arm(f, "navy", "plate", "gold", "leather", (-0.250, 0.496, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.2)
with f.at((hand[0], 0, hand[2])):
    pole(f, "leather", "gold", 0.0, 0.980, 0.0165, bands=(0.975,))
    spear_head(f, "steel", "plate_dark", 0.982, 0.205, 0.042)
    # the lantern hangs outside, away from the face
    f.tube("hook", "gold", [(0, 0.905, 0.004), (-0.030, 0.926, 0.024), (-0.056, 0.902, 0.040), (-0.058, 0.872, 0.042)], [0.009] * 4, n=4)
    with f.at((-0.058, 0.770, 0.042), None, 1.0):
        f.rings("lamp_roof", "gold", [(0.056, 0.056, 0.056), (0.066, 0.056, 0.056), (0.094, 0.020, 0.020), (0.106, 0.012, 0.012)], n=6)
        f.rings("lamp_glass", lambda band, side: "flame" if side % 2 else "flame_light", [(-0.028, 0.040, 0.040), (0.058, 0.044, 0.044)], n=6, hide="ab")
        f.rings("lamp_base", "gold", [(-0.050, 0.030, 0.030), (-0.040, 0.050, 0.050), (-0.026, 0.050, 0.050)], n=6)
plated_arm(f, "navy", "plate", "gold", "leather", (0.246, 0.488, -0.010), (0.218, 0.420, 0.120), 1, axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1))
with f.at(*shield(f, disc(0.106, 0.120, 10), "blue", "gold", "leather_dark", (0.236, 0.402, 0.150), (0.55, 0.10, 1), shade="blue_dark", border=0.20, grow=1.17)):
    star(f, "gold", "gold_dark", (0, 0, 0), (0, 0, 1), 2, 0.052, 0.026, 0.020)

with in_head(f):
    head(f)
    plain_face(f, "iris", "brow", slant=0.14, frown=0.010, open=0.020, wide=0.031, thick=0.016)
    grin(f, "lip", "lip", y=-0.090, wide=0.034, deep=0.022, tongue="tongue")
    whiskers(f, "hair_dark", goatee=0.028, wide=0.052, droop=-0.004, y=-0.066)
    tousled(f, ["hair", "hair_dark", "hair"], [
        (-10, -36, 82, 36, 14, 0.054, 1.14), (10, 26, 82, 40, 18, 0.052, 1.12), (-46, -66, 80, 20, 0, 0.056, 1.30), (46, 62, 80, 30, 8, 0.056, 1.24, "grey"), (64, 80, 74, 10, -10, 0.056, 1.34, "grey"),
    ], skip=(0,), sides=1.52, extra=[(74, 92, 60, -4, -24, 0.050, 1.26, "grey"), (-30, -70, 88, 64, 44, 0.052, 1.56, "hair"), (24, 64, 88, 66, 48, 0.052, 1.52, "hair_dark"), (0, -16, 88, 74, 66, 0.048, 1.32, "hair")])

f.run()
