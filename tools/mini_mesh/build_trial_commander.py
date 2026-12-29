"""Board miniature of Commander Thorne: black plate with gold edges, wild grey hair, green cloak, flanged mace, long shield."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7ba9e"), "lip": ("Skin", "#9a5846"), "crease": ("Skin", "#c28d6f"),
    "hair": ("Hair", "#b4b0b9"), "hair_dark": ("Hair", "#918996"), "hair_light": ("Hair", "#dbd4d8"), "brow": ("Hair", "#615c6c"),
    "plate": ("Metal", "#8d8495"), "plate_dark": ("Metal", "#777084"), "iron": ("Metal", "#918995"), "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d4a830"),
    "green": ("Cloth", "#519a7b"), "green_dark": ("Cloth", "#31896f"), "lining": ("Cloth", "#1f7763"), "black": ("Cloth", "#645c70"), "sole": ("Cloth", "#846c67"),
    "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#b8915b"),
}
f = Figure("mini_trial_commander", {**MATTE, "Glow": (None, 0.1, 0.3, 0.30)}, {**PAINTS, "emerald": ("Glow", "#48c83c"), "emerald_dark": ("Glow", "#2c9c34")}, source="tools/mini_mesh/build_trial_commander.py")

boots(f, "plate", "sole", x=0.128, wide=0.084)
legs(f, "black", bottom=0.220, top=0.425, x=0.124, radii=(0.068, 0.086, 0.086))
greaves(f, "plate", "plate_dark", "gold", x=0.126, wide=0.077)
f.rings("hips", "black", [(0.350, 0.146, 0.118), (0.452, 0.124, 0.102)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.450, rx=0.126, rz=0.104, wide=0.054, long=0.114, flare=0.42, skip=(0, 4), tip=0.018)
tabard(f, "black", "gold", 0.446, 0.204)
star(f, "emerald", "emerald_dark", (0, 0.284, 0.158), (0, 0.1, 1), 2, 0.034, 0.018, 0.016)
cuirass(f, "plate", "plate_dark", "gold", rows=((0.440, 0.128, 0.104), (0.505, 0.134, 0.112), (0.585, 0.168, 0.128), (0.645, 0.156, 0.108), (0.690, 0.086, 0.070)), wedge=(0.100, 0.560, 0.520))
f.rings("belt", "gold", [(0.440, 0.136, 0.112), (0.466, 0.136, 0.112)], n=12)
f.plate("belt_point", "gold", [(-0.050, 0.014), (0, -0.030), (0.050, 0.014), (0.040, 0.030), (-0.040, 0.030)], (0, 0.446, 0.104), (1, 0, 0), (0, 1, 0), 0.018)
cloak(f, "green", "green_dark", "gold", "lining", [(0.700, 0.104, -0.072, -0.030), (0.570, 0.192, -0.144, -0.070), (0.390, 0.238, -0.188, -0.092), (0.168, 0.286, -0.232, -0.112), (0.132, 0.294, -0.238, -0.114)], edge=0.07)
pauldron(f, "plate", "gold", 1, at=(0.166, 0.630, 0.0), size=1.10, lames=2)
with f.at((0.196, 0.690, 0.030)):
    for x, a, long in ((-0.040, 6, 0.056), (0.010, -14, 0.070), (0.050, -40, 0.056)):
        with f.at((x, -0.020 - abs(x) * 0.3, 0), turned(z=a)):
            f.stud("spike", "gold", (0, 0, 0), (0, 1, 0), 0.020, long, n=4)
neck(f, "skin", "black", high=0.748)
# the cloak is thrown over the right shoulder and held by the brooch
f.loft("wrap", lambda band, side: "green" if (band + side // 2) % 2 else "green_dark", [
    [np.array([-0.012 + wide * np.cos(a), y + (0.085 * np.cos(a) if np.cos(a) < 0 else 0.030 * np.cos(a)) * drop, depth * np.sin(a) - 0.008]) for a in 2 * np.pi * (np.arange(12) + 0.5) / 12]
    for y, wide, depth, drop in ((0.628, 0.226, 0.142, 1.5), (0.668, 0.216, 0.138, 1.1), (0.676, 0.172, 0.120, 0.7), (0.712, 0.140, 0.108, 0.3), (0.706, 0.090, 0.080, 0.0))
], "ab")
standing_collar(f, "plate", "gold", low=0.690, high=0.754, wide=0.088, deep=0.082)
f.stud("brooch", "gold", (0.010, 0.640, 0.130), (0, 0.2, 1), 0.044, 0.016, n=8)
star(f, "emerald", "emerald_dark", (0.010, 0.642, 0.140), (0, 0.2, 1), 2, 0.030, 0.022, 0.018)

hand = np.array([-0.292, 0.506, 0.128])
plated_arm(f, "black", "plate", "gold", "skin", (-0.262, 0.500, -0.004), hand, -1, shoulder=(0.156, 0.616, 0.0), out=(-0.2, 0, 1), grip=1.30, thick=1.10)
with f.at(hand, aimed((-0.06, 1, 0.0), (0.3, 0, 1))):
    pole(f, "plate_dark", "gold", -0.170, 0.300, 0.018, bands=(0.268,))
    f.tube("socket", "gold", [(0, 0.290, 0), (0, 0.312, 0), (0, 0.330, 0)], [0.026, 0.036, 0.030], n=8)
    f.rings("mace", lambda band, side: "iron" if side % 2 else "plate_dark", [(0.322, 0.030, 0.030), (0.356, 0.046, 0.046), (0.418, 0.050, 0.050), (0.462, 0.020, 0.020), (0.478, 0.0, 0.0)], n=8, hide="a")
    for k in range(6):
        with f.at((0, 0.392, 0), turned(y=60 * k + 30)):
            f.add("flange", ["iron", "plate_dark", "iron", "plate_dark", "iron", "iron"][:4] + ["iron", "plate_dark"], [(0.014, -0.036, 0.030), (0.0, -0.058, 0.032), (-0.014, -0.036, 0.030), (0.0, 0.056, 0.026), (0.0, 0.002, 0.100)],
                  [(0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0), (0, 1, 3), (1, 2, 3)])
plated_arm(f, "black", "plate", "gold", "skin", (0.262, 0.490, -0.010), (0.218, 0.414, 0.124), 1, shoulder=(0.156, 0.616, 0.0), axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1), thick=1.10)
with f.at(*shield(f, ((-0.106, 0.110), (0.0, 0.178), (0.106, 0.110), (0.102, -0.046), (0.0, -0.216), (-0.102, -0.046)), "plate", "gold", "plate_dark", (0.236, 0.402, 0.160), (0.50, 0.08, 1), shade="plate_dark", border=0.17, grow=1.17)):
    star(f, "gold", "gold_dark", (0, 0.0, 0), (0, 0, 1), 4, 0.078, 0.022, 0.016, tall=1.75)
    star(f, "emerald", "emerald_dark", (0, 0.0, 0.010), (0, 0, 1), 2, 0.040, 0.024, 0.024)

with f.at((0.0, 0.880, 0.012), turned(x=-10), 0.98):
    head(f)
    f.stud("nose", "skin", (0, -0.044, 0.133), (0, 0.10, 1), 0.018, 0.020, n=4)
    plain_face(f, "iris", "brow", slant=0.18, frown=0.018, open=0.017, wide=0.031, thick=0.020)
    f.decal("mouth", "lip", [(-0.040, -0.108), (-0.022, -0.082), (0.022, -0.082), (0.040, -0.108)], "head", 0.004)
    f.decal("teeth", "white", [(-0.032, -0.104), (-0.019, -0.087), (0.019, -0.087), (0.032, -0.104)], "head", 0.006)
    with f.both_sides():
        f.decal("crease", "crease", [(0.030, -0.062), (0.036, -0.062), (0.056, -0.092), (0.051, -0.094)], "head", 0.003)
    f.decal("crease", "crease", [(-0.010, 0.030), (-0.006, 0.030), (-0.006, 0.054), (-0.010, 0.054)], "head", 0.003)
    f.decal("crease", "crease", [(0.006, 0.030), (0.010, 0.030), (0.010, 0.054), (0.006, 0.054)], "head", 0.003)
    tousled(f, ["hair", "hair_light", "hair_dark"], [
        (-14, -40, 70, 44, 22, 0.052, 1.26, "hair"), (14, -8, 74, 46, 20, 0.046, 1.16, "hair_light"), (30, 46, 72, 42, 20, 0.052, 1.30, "hair"), (-50, -70, 72, 30, 8, 0.056, 1.36, "hair_light"), (56, 72, 72, 28, 4, 0.056, 1.36, "hair"),
    ], sides=1.48, curl=4, hairline=0.084, extra=[(-20, -46, 88, 70, 54, 0.050, 1.40, "hair_light"), (22, 50, 88, 70, 54, 0.050, 1.40, "hair_dark")])

f.run()
