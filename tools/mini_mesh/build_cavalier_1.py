"""Board miniature of the Outrider: open helmet with a great blue plume, brown curls, grin, blue scarf, lance with pennant, grey horse with a black mane."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7c2a7"), "lip": ("Skin", "#a77467"),
    "hair": ("Hair", "#a3745c"), "hair_light": ("Hair", "#bd8d6f"), "hair_dark": ("Hair", "#895c45"), "brow": ("Hair", "#74462d"),
    "coat": ("Hair", "#b0abb0"), "coat_dark": ("Hair", "#9d959e"), "mane": ("Hair", "#706877"), "mane_light": ("Hair", "#848089"), "muzzle": ("Hair", "#918995"),
    "plate": ("Metal", "#cecad0"), "plate_dark": ("Metal", "#b0acb5"), "steel": ("Metal", "#ebe8ec"), "gold": ("Metal", "#fbc35f"),
    "blue": ("Cloth", "#5180cf"), "blue_dark": ("Cloth", "#386cb1"), "blue_light": ("Cloth", "#7b99e1"), "navy": ("Cloth", "#4a6089"), "red": ("Cloth", "#c75864"), "leather": ("Cloth", "#9e7c6b"), "leather_dark": ("Cloth", "#85685f"),
    "wood": ("Cloth", "#af886b"), "hoof": ("Cloth", "#807b80"), "dark": ("Cloth", "#1e1a24"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#5f9ee8"),
}
f = Figure("mini_cavalier_1", MATTE, PAINTS, source="tools/mini_mesh/build_cavalier_1.py")

horse(f, "coat", "coat_dark", "mane", "hoof", "muzzle", "dark", "mane_light")
side_cloth(f, "red", "gold", -0.270, -0.070, 0.426, 0.262)
# breast band with a round boss
f.loft("breast_band", ["gold", "red", "gold"], [[np.array(p) for p in ((x, y + 0.030, 0.050), (x * 0.94, y + 0.010, 0.160), (0.068, y - 0.012, 0.232), (-0.068, y - 0.012, 0.232), (-x * 0.94, y + 0.010, 0.160), (-x, y + 0.030, 0.050))] for x, y in ((0.134, 0.312), (0.136, 0.326), (0.136, 0.374), (0.134, 0.388))], "ab")
f.stud("boss", "gold", (0, 0.338, 0.226), (0, 0, 1), 0.046, 0.022, n=8)
with f.at(*HORSE_HEAD):        # bridle
    f.loft("noseband", "leather", [[np.array(p) for p in ((0.040, 0.040, z), (0.052, -0.006, z), (0.034, -0.054, z), (-0.034, -0.054, z), (-0.052, -0.006, z), (-0.040, 0.040, z))] for z in (0.074, 0.090)])
    with f.both_sides():
        f.tube("cheek_strap", "leather", [(0.052, -0.006, 0.080), (0.063, 0.000, 0.0), (0.050, 0.054, -0.030)], [0.009] * 3, n=4, hint=(1, 0, 0))
        f.stud("ring", "gold", (0.050, -0.012, 0.082), (1, 0, 0), 0.016, 0.010, n=6)
f.tube("rein", "leather", [(0.060, 0.560, 0.350), (0.116, 0.450, 0.260), (0.142, 0.500, 0.150), (0.124, 0.590, 0.094)], [0.0085] * 4, n=4, hint=(0, 1, 0))

with in_saddle(f):
    f.rings("saddle", "leather", [(0.330, 0.150, 0.130), (0.372, 0.142, 0.140), (0.398, 0.100, 0.110)], n=9, hide="a")
    f.plate("cantle", "leather_dark", [(-0.100, 0), (0.100, 0), (0.076, 0.056), (-0.076, 0.056)], (0, 0.374, -0.120), (-1, 0, 0), (0, 1, -0.2), 0.026)
    riding_legs(f, "navy", "plate", "gold", "leather", "plate")
    tassets(f, "plate", "gold", count=8, y=0.442, rx=0.120, rz=0.100, wide=0.050, long=0.100, flare=0.85, skip=(0, 1, 7), tip=0.004)
    cuirass(f, "plate", "plate_dark", rows=((0.400, 0.126, 0.106), (0.450, 0.112, 0.094), (0.575, 0.150, 0.120), (0.632, 0.138, 0.102), (0.676, 0.080, 0.068)), n=10)
    f.rings("belt", "leather", [(0.430, 0.120, 0.102), (0.460, 0.120, 0.102)], n=10)
    strap(f, "blue", (0.092, 0.612), (-0.096, 0.472), "chest", 0.022, 0.012, 5)
    for s in (1, -1):
        pauldron(f, "plate", "gold", s, at=(0.156, 0.618, 0.0), size=1.08, lames=0)
        f.stud("pauldron_gem", "blue", (s * 0.202, 0.676, 0.050), (s * 0.5, 0.65, 0.57), 0.036, 0.012, n=7)
    neck(f, "skin")
    cowl(f, "blue", "blue_dark", front=0.584, side=0.646, back=0.520, wide=0.176, near=0.134, neck=0.692)
    standing_collar(f, "navy", "gold", low=0.680, high=0.744, wide=0.082, deep=0.076)
    f.tube("ring_brooch", "gold", [(0.030 * np.sin(a), 0.616 + 0.030 * np.cos(a), 0.132) for a in np.linspace(0, 2 * np.pi, 7)], [0.011] * 7, n=3, hint=(0, 0, 1), hide="ab")

    hand = np.array([-0.286, 0.520, 0.120])
    plated_arm(f, "navy", "plate", "gold", "leather_dark", (-0.254, 0.500, -0.004), hand, -1, out=(-0.2, 0, 1), grip=1.24, thick=1.02)
    with f.at(hand, aimed((0.0, 1, 0.0), (0.3, 0, 1))):
        pole(f, "wood", "gold", -0.340, 0.420, 0.019, bands=(0.404,))
        spear_head(f, "steel", "plate_dark", 0.416, long=0.230, wide=0.046, thick=0.024)
        # pennant of two tails, blown back and outwards
        for y, tip, low in ((0.390, -0.128, 0.200), (0.366, -0.070, 0.120)):
            f.loft("pennant", ["blue", "blue_light"], [[np.array(p) for p in ring] for ring in (((-0.014, y, 0.006), (-0.014, y - 0.060, 0.006), (-0.014, y - 0.060, -0.006), (-0.014, y, -0.006)), ((tip * 0.55, y - 0.040, -0.026), (tip * 0.45, y - 0.110, -0.026), (tip * 0.45, y - 0.110, -0.038), (tip * 0.55, y - 0.040, -0.038)), ((tip, low, -0.060),) * 4)])
    plated_arm(f, "navy", "plate", "gold", "leather_dark", (0.252, 0.486, 0.010), (0.140, 0.516, 0.170), 1, axis=(0, 1, 0.3), out=(-0.3, 0, 1), grip=1.20, thick=1.02)

    with f.at((0.0, 0.860, 0.012), turned(x=-9), 1.0):
        head(f, ears=False)
        plain_face(f, "iris", "brow", slant=0.13, frown=0.012, open=0.022, wide=0.031, thick=0.015)
        grin(f, "lip", y=-0.084, wide=0.040, deep=0.022)
        wisps(f, ["hair", "hair_light"], [
            (0, 28, 26, 22, 6, 0.040, 1.08, "hair_light"), (-4, -30, 26, 22, 8, 0.040, 1.08, "hair"), (50, 56, 20, 4, -20, 0.044, 1.12, "hair"), (-50, -56, 20, 4, -20, 0.044, 1.12, "hair_light"),
            (70, 78, 10, -20, -36, 0.046, 1.32, "hair_light"), (-70, -78, 10, -20, -36, 0.046, 1.32, "hair"), (110, 118, 0, -24, -36, 0.058, 1.38, "hair"), (-110, -118, 0, -24, -36, 0.058, 1.38, "hair_light"), (150, 156, 0, -26, -38, 0.062, 1.34, "hair_light"), (-150, -156, 0, -26, -38, 0.062, 1.34, "hair"),
        ])
        # helmet: open face, cheek plates, golden brow ridge
        f.loft("helmet", lambda band, side: "plate_dark" if (side + band) % 2 else "plate", [skull_ring(y, w, zf, zb, 0.030, o) for y, w, zf, zb, o in (
            (-0.066, 0.128, 0.137, 0.100, True), (0.030, 0.146, 0.137, 0.140, True), (0.076, 0.144, 0.134, 0.138, False), (0.150, 0.116, 0.100, 0.114, False), (0.200, 0.050, 0.044, 0.052, False))])
        f.loft("brow_ridge", "gold", [[p * (1.05, 1, 1.05) + (0, lift * (p[2] > 0.09), 0) for p in skull_ring(y, w, zf, zb, 0.030)] for y, w, zf, zb, lift in ((0.066, 0.146, 0.136, 0.106, 0.014), (0.094, 0.140, 0.130, 0.104, 0.022))])
        with f.both_sides():
            f.stud("helmet_stud", "gold", (0.176, 0.0, 0.040), (1, 0, 0.2), 0.022, 0.014, n=6)
        f.tube("plume_holder", "gold", [(0, 0.196, 0), (0, 0.232, 0)], [0.034, 0.028], n=6)
        for i, (x, high, back, low, paint) in enumerate(((0.0, 0.308, -0.300, 0.060, "blue"), (0.050, 0.288, -0.276, 0.110, "blue_light"), (-0.050, 0.288, -0.276, 0.100, "blue_dark"), (0.074, 0.256, -0.230, -0.010, "blue"), (-0.074, 0.256, -0.230, -0.030, "blue_light"))):
            f.tube("plume", paint, [(0, 0.214, 0.0), (x * 0.7, high, -0.040), (x * 1.25, high * 0.92, back * 0.62), (x * 1.5, low + 0.090, back), (x * 1.3, low, back * 0.96)], [(0.018, 0.018), (0.040, 0.026), (0.052, 0.030), (0.040, 0.024), 0], n=5, hint=(0, 0.6, -0.6), hide="a")

f.run()
