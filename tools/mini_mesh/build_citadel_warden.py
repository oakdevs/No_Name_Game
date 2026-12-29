"""Board miniature of the citadel warden: silver-violet braids, white fur, violet plate, war hammer and a tall shield."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7bea3"), "lip": ("Skin", "#b0786b"), "crease": ("Skin", "#c69e80"),
    "hair": ("Hair", "#cfbed4"), "hair_dark": ("Hair", "#b8a7be"), "hair_light": ("Hair", "#e4d4e8"), "brow": ("Hair", "#918096"),
    "plate": ("Metal", "#a7a3b4"), "plate_dark": ("Metal", "#9591a3"), "steel": ("Metal", "#a7a3ac"), "steel_dark": ("Metal", "#84848d"), "gold": ("Metal", "#f4c25f"), "gold_dark": ("Metal", "#d8a830"),
    "fur": ("Cloth", "#f7e4d3"), "fur_dark": ("Cloth", "#d8cbba"), "blue": ("Cloth", "#5564ac"), "blue_dark": ("Cloth", "#24589b"), "lining": ("Cloth", "#204284"), "navy": ("Cloth", "#4a5885"),
    "leather": ("Cloth", "#916c70"), "leather_dark": ("Cloth", "#745160"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#e0b545"),
}
f = Figure("mini_citadel_warden", MATTE, PAINTS, source="tools/mini_mesh/build_citadel_warden.py")

boots(f, "leather", "leather_dark", "plate", x=0.126, wide=0.084)
legs(f, "navy", bottom=0.210, top=0.410, x=0.122, radii=(0.066, 0.084, 0.084))
greaves(f, "plate", "plate_dark", "gold", x=0.124, wide=0.076, top=0.244, knee=0.252)
f.rings("hips", "navy", [(0.340, 0.146, 0.118), (0.440, 0.122, 0.100)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.440, rx=0.124, rz=0.102, wide=0.054, long=0.108, flare=0.44, skip=(0, 4), tip=0.012)
tabard(f, "blue", "gold", 0.436, 0.196, wide=0.056)
cuirass(f, "plate", "plate_dark", rows=((0.430, 0.126, 0.104), (0.500, 0.130, 0.110), (0.575, 0.158, 0.124), (0.632, 0.146, 0.104), (0.676, 0.082, 0.068)))
for y in (0.452, 0.508, 0.562):      # pointed bands down the breastplate
    for sx in (-1, 1):
        f.decal("band", "gold", [(0, y - 0.016), (sx * 0.074, y + 0.014), (sx * 0.074, y + 0.028), (0, y)], "chest", 0.009)
cloak(f, "blue", "blue_dark", "gold", "lining", [(0.690, 0.100, -0.070, -0.030), (0.560, 0.186, -0.142, -0.070), (0.380, 0.234, -0.186, -0.092), (0.166, 0.282, -0.230, -0.112), (0.130, 0.290, -0.236, -0.114)])
pauldron(f, "plate", "gold", 1, at=(0.158, 0.608, 0.0), size=1.04, lames=0)
pauldron(f, "plate", "gold", -1, at=(0.158, 0.608, 0.0), size=1.04, lames=0)
neck(f, "skin")
standing_collar(f, "navy", "gold", low=0.650, high=0.722, wide=0.076, deep=0.076)
f.rings("fur_shell", "fur_dark", [(0.606, 0.186, 0.110, 0, -0.034), (0.664, 0.160, 0.090, 0, -0.026), (0.704, 0.090, 0.064, 0, -0.012)], n=12, hide="ab")
for i, a in enumerate((62, 86, 110, 134, 157, 180, 203, 226, 250, 274, 298)):      # fur around the shoulders, open in front
    s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
    top = np.array([s * 0.116, 0.716, c * 0.086 - 0.014])
    mid = np.array([s * 0.226, 0.664, c * 0.136 - 0.034])
    low = mid + (s * 0.034, -0.080 - 0.040 * max(0, -c) ** 3, c * 0.026)
    lock(f, "fur" if i % 2 else "fur_dark", [top, mid, low], [0.036, 0.060, 0], 0.60, out=(s, 0.7, c), name="fur")

hand = np.array([-0.292, 0.500, 0.128])
plated_arm(f, "navy", "plate", "gold", "skin", (-0.258, 0.490, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.25, thick=1.04)
with f.at(hand, aimed((-0.04, 1, 0.0), (0.3, 0, 1))):
    pole(f, "leather_dark", "gold", -0.200, 0.300, 0.018, bands=(0.268,))
    f.tube("butt", "gold", [(0, -0.224, 0), (0, -0.190, 0), (0, -0.166, 0)], [0.022, 0.030, 0.024], n=6)
    with f.at((0, 0.352, 0)):
        f.box("hammer", "steel", (0, 0, 0), (0.050, 0.044, 0.046))
        f.plate("hammer_face", "steel_dark", [(-0.030, 0), (0, -0.026), (0.030, 0), (0, 0.026)], (0, 0, 0.044), (1, 0, 0), (0, 1, 0), 0.008)
        with f.both_sides():
            f.tube("hammer_cap", "gold", [(0.044, 0, 0), (0.062, 0, 0), (0.084, 0, 0), (0.096, 0, 0)], [(0.058, 0.056), (0.066, 0.064), (0.066, 0.064), (0.050, 0.048)], n=8, hide="a")
plated_arm(f, "navy", "plate", "gold", "skin", (0.252, 0.478, -0.010), (0.216, 0.402, 0.124), 1, axis=(1, 0.2, -0.4), out=(0.2, 0.2, 1), thick=1.04)
with f.at(*shield(f, ((-0.116, 0.096), (0.0, 0.174), (0.116, 0.096), (0.112, -0.030), (0.0, -0.206), (-0.112, -0.030)), "plate", "gold", "leather_dark", (0.236, 0.394, 0.158), (0.50, 0.08, 1), shade="plate_dark", border=0.17, grow=1.17)):
    star(f, "gold", "gold_dark", (0, 0.010, 0), (0, 0, 1), 4, 0.082, 0.022, 0.024, tall=1.55)

with in_head(f):
    head(f)
    face(f, "iris", "brow", lip="lip", mouth="smile", slant=0.13, frown=0.006, open=0.84)
    with f.both_sides():
        f.decal("crease", "crease", [(0.040, -0.074), (0.045, -0.076), (0.056, -0.100), (0.051, -0.100)], "head", 0.003)
        f.decal("crease", "crease", [(0.090, -0.036), (0.112, -0.044), (0.112, -0.049), (0.092, -0.042)], "head", 0.003)
    hair_cap(f, "hair_dark", grow=0.014, puff=0.014, hairline=0.112, nape=-0.080)
    def roll(points, wide, paint):
        """Soft roll of hair with rounded ends."""
        f.tube("roll", paint, points, [wide * 0.40, wide, wide, wide * 0.45], n=5, hint=(0, 0.4, 1))
    with f.both_sides():        # rolled back from the forehead
        roll([(0.010, 0.082, 0.138), (0.056, 0.128, 0.136), (0.078, 0.184, 0.080), (0.060, 0.216, 0.000)], 0.036, "hair_light")
        roll([(0.056, 0.080, 0.134), (0.112, 0.098, 0.110), (0.140, 0.140, 0.040), (0.120, 0.170, -0.040)], 0.038, "hair")
        roll([(0.112, 0.062, 0.112), (0.152, 0.054, 0.070), (0.176, 0.070, -0.010), (0.160, 0.090, -0.090)], 0.040, "hair_light")
        roll([(0.128, -0.010, 0.096), (0.156, -0.010, 0.056), (0.170, 0.004, -0.020), (0.156, 0.016, -0.090)], 0.036, "hair")
    # the great knot of braids behind
    f.rings("knot_core", "hair_dark", [(-0.080, 0.070, 0.060, 0, -0.140), (0.000, 0.136, 0.108, 0, -0.160), (0.090, 0.150, 0.118, 0, -0.156), (0.180, 0.100, 0.092, 0, -0.110), (0.222, 0.040, 0.034, 0, -0.080)], n=8)
    for k, (y, w, z) in enumerate(((0.176, 0.070, -0.196), (0.098, 0.090, -0.252), (0.018, 0.086, -0.248), (-0.056, 0.062, -0.204))):
        way = 1 if k % 2 else -1
        roll([(-w - 0.040, y + 0.030 * way, z + 0.060), (-w * 0.45, y + 0.020 * way, z - 0.004), (w * 0.45, y - 0.020 * way, z - 0.004), (w + 0.040, y - 0.030 * way, z + 0.060)], 0.046, "hair" if k % 2 else "hair_light")
    earrings(f, "gold", y=-0.080, size=0.022)
# two braids over the chest
for sx in (-1, 1):
    x, z = 0.096, 0.118
    for k, y in enumerate((0.738, 0.692, 0.646, 0.600)):
        f.gem("plait", "hair" if k % 2 else "hair_light", (sx * (x + 0.004 * k), y, z + 0.010 * min(k, 2)), (sx * (0.25 if k % 2 else -0.25), 1, 0), 0.036, 0.062, n=5)
    f.rings("braid_ring", "gold", [(0.546, 0.024, 0.024, sx * (x + 0.014), z + 0.022), (0.578, 0.024, 0.024, sx * (x + 0.014), z + 0.022)], n=6)
    f.gem("braid_end", "hair", (sx * (x + 0.014), 0.530, z + 0.022), (0, 1, 0), 0.026, 0.070, n=5)

f.run()
