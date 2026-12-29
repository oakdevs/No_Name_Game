"""Board miniature of Rowan, the vanguard: orange hair with gold tips, silver plate, blue cloak, sun shield and sword."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7bea3"), "lip": ("Skin", "#a35445"), "tongue": ("Skin", "#d79184"),
    "hair": ("Hair", "#cf8145"), "hair_dark": ("Hair", "#b46c25"), "hair_light": ("Hair", "#f3b563"), "brow": ("Hair", "#8e4d14"),
    "plate": ("Metal", "#d7d3d8"), "plate_dark": ("Metal", "#b8b5be"), "steel": ("Metal", "#ececf0"), "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"),
    "blue": ("Cloth", "#517cd4"), "blue_dark": ("Cloth", "#346cbe"), "lining": ("Cloth", "#1f5196"), "navy": ("Cloth", "#435c84"),
    "leather": ("Cloth", "#9a7463"), "leather_dark": ("Cloth", "#84604d"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#54a2e8"),
}
f = Figure("mini_rowan", MATTE, PAINTS, source="tools/mini_mesh/build_rowan.py")

boots(f, "leather", "leather_dark", "plate")
legs(f, "navy", bottom=0.220, top=0.420, x=0.116, radii=(0.062, 0.080, 0.080))
greaves(f, "plate", "plate_dark", "gold")
f.rings("hips", "navy", [(0.350, 0.136, 0.112), (0.446, 0.112, 0.094)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.442, rx=0.116, rz=0.098, wide=0.048, long=0.106, flare=0.42, skip=(0, 4), tip=0.012)
tabard(f, "blue", "gold", 0.440, 0.212, mark="gold")
cuirass(f, "plate", "plate_dark", "gold")
belt(f, "leather", "gold", y=0.444, rx=0.124, rz=0.106, high=0.040)
cloak(f, "blue", "blue_dark", "gold", "lining", [(0.690, 0.100, -0.070, -0.030), (0.560, 0.180, -0.140, -0.070), (0.380, 0.224, -0.184, -0.092), (0.176, 0.270, -0.226, -0.112), (0.142, 0.278, -0.232, -0.114)])
pauldron(f, "plate", "gold", 1, at=(0.150, 0.628, 0.0), size=0.98, lames=1)
pauldron(f, "plate", "gold", -1, at=(0.150, 0.628, 0.0), size=0.98, lames=1)
neck(f, "skin", "navy")
cowl(f, "blue", "blue_dark")
with f.both_sides():
    f.stud("clasp", "gold", (0.076, 0.634, 0.126), (0.2, 0.2, 1), 0.030, 0.020, n=8)

hand = np.array([-0.290, 0.512, 0.128])
plated_arm(f, "navy", "plate", "gold", "leather", (-0.252, 0.500, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.2)
with f.at(hand, aimed((-0.16, 1, 0.02), (0.35, 0, 1))):
    sword(f, "steel", "gold", "leather_dark", length=0.430, wide=0.046, thick=0.016, handle=0.104, span=0.080, core="plate_dark")
plated_arm(f, "navy", "plate", "gold", "leather", (0.246, 0.488, -0.010), (0.214, 0.424, 0.126), 1, axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1))
with f.at(*shield(f, HEATER, "blue", "gold", "leather_dark", (0.226, 0.412, 0.158), (0.50, 0.10, 1), shade="blue_dark", grow=1.17)):
    star(f, "gold", "gold_dark", (0, 0, 0), (0, 0, 1), 8, 0.088, 0.026, 0.018, tall=1.25)

with in_head(f):
    head(f)
    plain_face(f, "iris", "brow", slant=0.16, frown=0.012, open=0.027, wide=0.033, round=0.0145, x=0.055)
    grin(f, "lip", "dark", tongue="tongue")
    tousled(f, ["hair", ["hair", "hair", "hair_light"], "hair_dark"], [
        (-4, -30, 80, 34, 12, 0.056, 1.08), (6, 10, 80, 38, 22, 0.050, 1.06), (30, 34, 78, 30, 6, 0.054, 1.12), (-40, -60, 78, 22, -4, 0.060, 1.20), (54, 66, 78, 18, -6, 0.056, 1.20),
    ], extra=[(-30, -70, 88, 66, 40, 0.050, 1.62), (30, 80, 88, 66, 44, 0.050, 1.56)])

f.run()
