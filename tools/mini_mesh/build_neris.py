"""Board miniature of Neris, the witch: tilted green hat with a bird skull, looped hair, lantern with a green flame."""
from kit import *
from bodice import bodice, sleeve

PAINTS = {
    "skin_shadow": ("Skin", "#bc807b"),
    "skin": ("Skin", "#f3d6c4"), "lip": ("Skin", "#b8656a"),
    "hair": ("Hair", "#afc4c1"), "hair_dark": ("Hair", "#869f9f"), "hair_light": ("Hair", "#d6e2dd"),
    "green": ("Cloth", "#405232"), "green_dark": ("Cloth", "#203b30"), "olive": ("Cloth", "#a9a644"), "lace": ("Cloth", "#684650"), "black": ("Cloth", "#372432"), "dark": ("Cloth", "#1c2024"),
    "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#5cc046"), "bone": ("Cloth", "#f1e8d0"), "leaf": ("Cloth", "#8ab84a"), "lavender": ("Cloth", "#a583d6"),
    "gold": ("Metal", "#ecca78"), "amber": ("Metal", "#ffb648"),
}
f = Figure("mini_neris", {**MATTE, "Flame": ("#5dff3c", 0.0, 0.4, 0.8)}, PAINTS, source="tools/mini_mesh/build_neris.py")

feet(f, "black", "black", x=0.100, top=0.135)
with f.both_sides():
    f.plate("shoe_strap", "gold", [(-0.040, -0.012), (0.040, -0.012), (0.046, 0.012), (-0.046, 0.012)], (0.100, 0.062, 0.076), (1, 0, 0), (0, 0.75, -0.66), 0.012)
f.rings("gown", lambda band, side: "olive" if band == 0 else "green_dark" if side % 2 else "green", [
    (0.108, 0.212, 0.190), (0.152, 0.206, 0.184), (0.250, 0.180, 0.158), (0.340, 0.150, 0.130),
], n=12, fold=[0.03, 0.03, 0.02, 0.0], hide="b")
f.decal("sprig", "gold", [(-0.004, 0.158), (0.004, 0.158), (0.009, 0.205), (0, 0.236), (-0.009, 0.205)], "gown")
with f.both_sides():
    f.decal("sprig", "gold", [(0.003, 0.166), (0.030, 0.192), (0.032, 0.206), (0.012, 0.188)], "gown", 0.005)
f.rings("ruffle", ["lace", "black"], [(0.232, 0.194, 0.172), (0.275, 0.178, 0.156), (0.330, 0.140, 0.122)], n=12, fold=[0.05, 0.03, 0.0], hide="ab")
# overskirt, open in front
f.rings("overskirt", lambda band, side: "olive" if band == 0 else "green" if side % 2 else "green_dark", [
    (0.290, 0.188, 0.164), (0.325, 0.174, 0.150), (0.420, 0.124, 0.106), (0.500, 0.086, 0.074),
], n=12, hide="ab")
f.decal("opening", "green_dark", [(-0.040, 0.292), (0.040, 0.292), (0.040, 0.325), (-0.040, 0.325)], "overskirt", 0.006)
f.decal("opening", "green_dark", [(-0.040, 0.325), (0.040, 0.325), (0.012, 0.420), (-0.012, 0.420)], "overskirt", 0.006)
for sx in (-1, 1):
    stripe(f, "olive", [(sx * 0.043, 0.293), (sx * 0.041, 0.325), (sx * 0.015, 0.420), (sx * 0.006, 0.498)], "overskirt", 0.006, 0.008)
# Dark scalloped lace along the dipped velvet bodice.
rim = bodice(f, (490, 86, 74), "green", "green_dark", "black", [
    (0, 571, 137), (13, 584, 152), (56, 604, 158), (102, 612, 124),
    (121, 601, 62), (108, 593, -20), (74, 591, -65), (40, 587, -77), (0, 583, -82),
], trim=14)
with f.both_sides():
    for a, b in zip(rim[:4], rim[1:5]):
        for t in (0.25, 0.75):
            p = (1-t)*a + t*b
            f.gem("lace", "lace", p, (0, 1, -0.5), 0.009, 0.018, n=5)
    stripe(f, "black", [(0.010, 0.669), (0.042, 0.653), (0.068, 0.637), (0.086, 0.624), (0.096, 0.607)], "bodice", 0.005, 0.008)
    stripe(f, "olive", [(0.018, 0.500), (0.030, 0.542), (0.035, 0.553), (0.045, 0.570), (0.055, 0.586)], "bodice", 0.005)
f.rings("collar", "black", [(0.663, 0.060, 0.056), (0.712, 0.060, 0.056), (0.730, 0.074, 0.070)], n=10, fold=[0, 0, 0.06], hide="ab")
for y, z, s in ((0.670, 0.066, 1.1), (0.562, 0.145, 0.8), (0.514, 0.091, 0.8)):
    f.gem("clasp", "gold", (0, y, z), (0, 1, 0) if s > 1 else (1, 0, 0), 0.020 * s, 0.066 * s, n=6)
    f.stud("clasp_gem", "amber", (0, y, z + 0.013 * s), (0, 0.1, 1), 0.014 * s, 0.014, n=5)

lamp_hand = np.array([-0.250, 0.556, 0.140])
sleeve(f, (-0.098, 0.620, 0.0), (-0.178, 0.530, 0.010), (-0.200, 0.515, 0.050), "green", "black")
bell_sleeve(f, "green", "olive", (-0.186, 0.520, 0.015), (-0.232, 0.540, 0.102), 0.048, 0.064, 0.150, "black")
fist(f, "skin", lamp_hand, (1, 0, 0.15), -1, 0.98, out=(0, 0.2, 1))
with f.at(lamp_hand + (-0.004, -0.152, 0.004), turned(y=15)):
    f.tube("lamp_ring", "gold", [(-0.030, 0.100, 0), (-0.036, 0.130, 0), (0, 0.160, 0), (0.036, 0.130, 0), (0.030, 0.100, 0)], [0.008] * 5, n=4)
    f.rings("lamp_roof", "gold", [(0.044, 0.070, 0.070), (0.056, 0.070, 0.070), (0.082, 0.040, 0.040), (0.112, 0.014, 0.014)], n=6)
    f.rings("lamp_inside", "green_dark", [(-0.062, 0.040, 0.040), (0.046, 0.040, 0.040)], n=6, hide="ab")
    for k in range(6):         # a flame in every pane
        a = np.pi * k / 3 + np.pi / 6 + np.pi / 6
        with f.at((0.0365 * np.cos(a), -0.060, 0.0365 * np.sin(a)), turned(y=90 - np.degrees(a))):
            f.plate("flame", "Flame", [(-0.012, 0), (0.012, 0), (0.019, 0.026), (0.010, 0.052), (0.002, 0.092), (-0.009, 0.056), (-0.019, 0.030)], (0, 0, 0), (1, 0, 0), (0, 1, 0), 0.004)
    f.rings("lamp_base", "gold", [(-0.126, 0.0, 0.0), (-0.100, 0.030, 0.030), (-0.086, 0.068, 0.068), (-0.062, 0.066, 0.066)], n=6)
    for k in range(6):
        a = 2 * np.pi * (k + 0.5) / 6
        x, z = 0.050 * np.cos(a), 0.050 * np.sin(a)
        f.tube("lamp_post", "gold", [(x, -0.064, z), (x, 0.048, z)], [0.0085, 0.0085], n=4, hide="ab")
sleeve(f, (0.098, 0.620, 0.0), (0.172, 0.520, 0.0), (0.190, 0.470, 0.012), "green", "black")
bell_sleeve(f, "green", "olive", (0.180, 0.500, 0.002), (0.216, 0.395, 0.040), 0.050, 0.066, 0.020, "black")
fist(f, "skin", (0.224, 0.350, 0.050), (0, 0.3, 1), 1, 0.90, out=(0.3, -1, 0.2))

with in_head(f):
    head(f, ears=False)
    face(f, "iris", "hair_dark", open=0.74, slant=0.16, frown=0.007)
    f.decal("mole", "dark", oval(0.076, -0.058, 0.0045, 0.0045, 5), "head", 0.003)
    hair_cap(f, "hair_dark", grow=0.014, top=0.170)
    strands(f, ["hair", "hair_light"], [
        (-38, -50, -2, 0.044), (-14, -20, 12, 0.042), (12, 10, 8, 0.042), (38, 44, 4, 0.042),
    ], size=(0.174, 0.176, 0.166), start=42)
    strands(f, ["hair_light", "hair"], [
        (-68, -78, -42, 0.050, 0.12), (68, 78, -44, 0.050, 0.12), (115, 115, -36, 0.060), (155, 155, -40, 0.062), (205, 205, -40, 0.062), (245, 245, -36, 0.060),
    ], size=(0.174, 0.176, 0.166), start=4)
    # the hat leans to her left and back, so that the face stays visible from above
    with f.at((0, 0.092, -0.016), turned(x=-15, z=-11)):
        f.rings("brim", ["black", "gold", "green", "green"], [
            (0.000, 0.150, 0.150), (-0.012, 0.284, 0.262, 0, -0.010), (0.006, 0.290, 0.268, 0, -0.010), (0.022, 0.196, 0.186), (0.052, 0.140, 0.140),
        ], n=12, hide="ab")
        f.rings("hat", ["black", "green", "green_dark", "green", "green_dark"], [
            (0.044, 0.146, 0.146), (0.082, 0.132, 0.132), (0.166, 0.100, 0.098, 0.002, -0.010), (0.236, 0.062, 0.058, 0.040, -0.030), (0.236, 0.040, 0.044, 0.110, -0.044), (0.140, 0.0, 0.0, 0.150, -0.050),
        ], n=9, hide="a")
        with f.at((0.040, 0.088, 0.150), turned(x=-30, y=12, z=-20), 1.12):
            # bird skull: round brain case, big sockets, long beak
            f.tube("skull", "bone", [(0, 0.052, 0.002), (0, 0.040, 0.010), (0, 0.010, 0.014), (0, -0.018, 0.012), (0, -0.036, 0.010), (0, -0.084, 0.018)], [0.018, 0.040, 0.044, 0.030, 0.016, 0], n=7, hint=(0, 0, 1))
            for x in (-0.019, 0.019):
                f.stud("socket", "dark", (x, 0.008, 0.050), (x * 16, 0.05, 1), 0.0145, 0.003, n=6)
            for angle, paint, long, wide in ((-62, "leaf", 0.110, 0.020), (-88, "leaf", 0.100, 0.018), (-118, "leaf", 0.085, 0.018), (62, "lavender", 0.100, 0.014), (84, "leaf", 0.110, 0.018), (108, "leaf", 0.095, 0.016), (-40, "bone", 0.120, 0.011), (-52, "bone", 0.135, 0.011)):
                d = np.array([np.sin(np.radians(angle)), np.cos(np.radians(angle)), -0.15])
                lock(f, paint, [d * 0.020, d * long * 0.6 + (0, 0, 0.014), d * long], [wide * 0.6, wide, 0 if paint != "bone" else wide * 1.3], 0.5, out=(0, 0, 1), name="herb")
            for x, y in ((-0.062, -0.024), (-0.040, -0.048)):
                flower(f, "white", "gold", (x, y, 0.014), (0, 0, 1), 0.017, 4)
        f.tube("hat_chain", "gold", [(0.120, 0.030, 0.170), (0.180, -0.004, 0.196), (0.205, -0.034, 0.176)], [0.005] * 3, n=4)
        f.gem("hat_drop", "amber", (0.205, -0.060, 0.170), (0, 1, 0), 0.018, 0.064, n=4)
    for sx in (-1, 1):
        f.gem("earring", "amber", (sx * 0.150, -0.112, 0.074), (0, 1, 0), 0.020, 0.076, n=4)
# two looped bunches held by gold rings
with f.both_sides():
    f.tube("ring", "gold", [(0.118, 0.752, -0.066), (0.144, 0.738, -0.070)], [0.050, 0.050], n=6, hint=(0, 0, 1))
    f.tube("bunch", ["hair", "hair_light", "hair", "hair_dark"], [(0.130, 0.748, -0.068), (0.200, 0.755, -0.075), (0.252, 0.690, -0.080), (0.216, 0.612, -0.082), (0.148, 0.600, -0.080)], [0.034, 0.050, 0.058, 0.054, 0.030], n=6, hint=(0, 0, 1), hide="a")
    lock(f, "hair", [(0.176, 0.610, -0.080), (0.226, 0.540, -0.085), (0.190, 0.470, -0.100), (0.226, 0.400, -0.105)], [0.036, 0.048, 0.034, 0], 0.8, out=(0.3, 0, -1), n=5)

f.run()
