"""Board miniature of the garrison captain: brown hair with grey temples, moustache, red cloak and sash, round sun shield."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7ba9e"), "lip": ("Skin", "#a3705f"),
    "hair": ("Hair", "#ab745b"), "hair_dark": ("Hair", "#89582d"), "hair_light": ("Hair", "#c68d6b"), "grey": ("Hair", "#cac6cc"), "brow": ("Hair", "#650f18"),
    "plate": ("Metal", "#d7d3d8"), "plate_dark": ("Metal", "#b8b5be"), "steel": ("Metal", "#ececf0"), "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"), "ruby": ("Metal", "#dd5c6c"),
    "red": ("Cloth", "#d05163"), "red_dark": ("Cloth", "#b91651"), "lining": ("Cloth", "#9a1f49"), "blue": ("Cloth", "#4a6cb0"), "blue_dark": ("Cloth", "#2e609f"), "navy": ("Cloth", "#435c84"),
    "leather": ("Cloth", "#9a705f"), "leather_dark": ("Cloth", "#815845"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#68a3dd"),
}
f = Figure("mini_garrison_captain", MATTE, PAINTS, source="tools/mini_mesh/build_garrison_captain.py")

boots(f, "leather", "leather_dark", "plate", x=0.124)
legs(f, "navy", bottom=0.220, top=0.420, x=0.120, radii=(0.064, 0.082, 0.082))
greaves(f, "plate", "plate_dark", "gold", x=0.122, wide=0.074)
f.rings("hips", "navy", [(0.350, 0.140, 0.114), (0.446, 0.116, 0.096)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.442, rx=0.120, rz=0.100, wide=0.050, long=0.110, flare=0.42, skip=(0, 4), tip=0.012)
tabard(f, "red", "gold", 0.440, 0.205)
cuirass(f, "plate", "plate_dark", rows=((0.436, 0.120, 0.100), (0.500, 0.126, 0.108), (0.575, 0.158, 0.124), (0.632, 0.146, 0.104), (0.676, 0.082, 0.068)))
strap(f, "red", (-0.092, 0.616), (0.086, 0.480), "chest", 0.022, 0.012, 6)
f.stud("sash_clasp", "gold", (-0.088, 0.600, 0.104), (-0.2, 0.2, 1), 0.026, 0.020, n=8)
f.rings("sash", ["red_dark", "red", "red_dark"], [(0.418, 0.126, 0.106), (0.430, 0.132, 0.112), (0.462, 0.132, 0.112), (0.472, 0.126, 0.106)], n=12)
cloak(f, "red", "red_dark", "gold", "lining", [(0.690, 0.100, -0.070, -0.030), (0.560, 0.186, -0.142, -0.070), (0.380, 0.234, -0.186, -0.092), (0.166, 0.282, -0.230, -0.112), (0.130, 0.290, -0.236, -0.114)])
pauldron(f, "plate", "gold", 1, at=(0.156, 0.620, 0.0), size=1.02, lames=1)
pauldron(f, "plate", "gold", -1, at=(0.156, 0.620, 0.0), size=1.02, lames=1)
neck(f, "skin")
cowl(f, "red", "red_dark", front=0.606, side=0.660, neck=0.698)
standing_collar(f, "navy", "gold", low=0.672, high=0.742, wide=0.086, deep=0.080)
f.stud("medal", "gold", (0, 0.644, 0.118), (0, 0.2, 1), 0.036, 0.014, n=8)
star(f, "gold", "gold_dark", (0, 0.646, 0.128), (0, 0.2, 1), 5, 0.026, 0.012, 0.012)

hand = np.array([-0.290, 0.506, 0.128])
plated_arm(f, "navy", "plate", "gold", "skin", (-0.256, 0.496, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.25, thick=1.04)
with f.at(hand, aimed((-0.16, 1, 0.02), (0.35, 0, 1))):
    sword(f, "steel", "gold", "leather_dark", length=0.450, wide=0.044, thick=0.016, handle=0.104, span=0.088, core="plate_dark")
    with f.both_sides():
        f.gem("guard_end", "gold", (0.084, 0.066, 0.0), (0, 1, 0), 0.020, 0.046, n=5)
    star(f, "ruby", "ruby", (0, 0.064, 0.016), (0, 0, 1), 4, 0.020, 0.018, 0.014)
plated_arm(f, "navy", "plate", "gold", "skin", (0.250, 0.484, -0.010), (0.214, 0.410, 0.122), 1, axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1), thick=1.04)
with f.at(*shield(f, disc(0.128, 0.150), "blue", "gold", "leather_dark", (0.232, 0.392, 0.156), (0.50, 0.10, 1), shade="blue_dark", border=0.18, grow=1.17)):
    star(f, "gold", "gold_dark", (0, 0, 0), (0, 0, 1), 8, 0.100, 0.030, 0.020, tall=1.14)
    star(f, "ruby", "ruby", (0, 0, 0.014), (0, 0, 1), 5, 0.028, 0.024, 0.018)

with in_head(f):
    head(f)
    plain_face(f, "iris", "brow", slant=0.10, frown=0.013, open=0.019, wide=0.030, thick=0.018)
    whiskers(f, "hair_dark", goatee=0.034, wide=0.064, droop=0.020, thick=0.017)
    mouth_line(f, "lip", [(-0.022, -0.100), (0.022, -0.100)])
    # combed back from a parting, grey at the temples
    hair_cap(f, "hair_dark", grow=0.012, puff=0.006, hairline=0.086, nape=-0.060)
    wisps(f, ["hair", "hair_dark"], [
        (10, 6, 70, 34, 14, 0.052, 1.07, "hair"),
        (30, -14, 70, 44, 24, 0.058, 1.20, ["hair", "hair", "hair_light"]), (4, -46, 80, 44, 14, 0.062, 1.26, ["hair", "hair_light", "hair"]), (40, 66, 80, 40, 12, 0.060, 1.30, ["hair_light", "hair", "hair_dark"]),
        (-70, -96, 80, 34, 14, 0.066, 1.42, "hair"), (78, 100, 80, 34, 12, 0.066, 1.42, "hair"), (-112, -128, 80, 30, 2, 0.070, 1.34, "hair_dark"), (112, 128, 80, 30, 2, 0.070, 1.34, "hair_dark"),
        (150, 156, 80, 30, 0, 0.072, 1.30, "hair"), (-150, -156, 80, 30, 0, 0.072, 1.30, "hair"), (180, 180, 84, 40, 14, 0.066, 1.34, ["hair_light", "hair", "hair"]),
        (66, 84, 40, 0, -26, 0.050, 1.12, "grey"), (-66, -84, 40, 0, -26, 0.050, 1.12, "grey"), (84, 104, 26, -10, -30, 0.046, 1.10, "grey"), (-84, -104, 26, -10, -30, 0.046, 1.10, "grey"),
        (140, 140, 14, -20, -42, 0.056, 1.14), (180, 180, 14, -20, -44, 0.058, 1.14), (220, 220, 14, -20, -42, 0.056, 1.14),
    ], size=(0.176, 0.200, 0.172))
    f.stud("crown", "hair", (0, 0.196, 0), (0, 1, 0), 0.076, 0.022, n=8)

f.run()
