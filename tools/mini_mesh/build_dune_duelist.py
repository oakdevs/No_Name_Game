"""Dune duelist with a feathered turban, scimitar and sun shield."""
from kit import *

paints = {
    "skin": ("Skin", "#c97a4e"), "nose": ("Skin", "#da8753"), "lip": ("Skin", "#411d21"),
    "hair": ("Hair", "#3c3035"), "grey": ("Hair", "#635058"),
    "white": ("Cloth", "#fff7e9"), "cream": ("Cloth", "#ffeacd"), "sand": ("Cloth", "#dcbb97"),
    "teal": ("Cloth", "#137b88"), "deep": ("Cloth", "#0a5268"), "dark": ("Cloth", "#211727"),
    "boot": ("Cloth", "#804329"), "sole": ("Cloth", "#48242a"), "pants": ("Cloth", "#ffeacd"),
    "gold": ("Metal", "#ffc755"), "brass": ("Metal", "#ca802e"), "blue": ("Metal", "#1799ae"),
    "steel": ("Metal", "#fff6ee"), "iron": ("Metal", "#b4abb6"),
}
f = Figure("mini_dune_duelist", MATTE, paints, 1.10, "tools/mini_mesh/build_dune_duelist.py")


def brooch(x, y, z, r):
    f.plate("setting", "gold", [(0, r), (0.78*r, 0), (0, -r), (-0.78*r, 0)], (x, y, z-0.014), (1, 0, 0), (0, 1, 0), 0.026)
    star(f, "blue", "deep", (x, y, z+0.012), (0, 0, 1), 2, r*0.74, r*0.54, 0.018)


def stride():
    for s in (-1, 1):
        with f.at((s*0.119, 0, s*0.056), turned(y=s*12)):
            f.rings("boot", ["sole", "boot", "boot"], [(0, 0.079, 0.11, 0, 0.024), (0.028, 0.079, 0.11, 0, 0.024), (0.074, 0.074, 0.087, 0, 0.017), (0.13, 0.058, 0.062)], n=6, square=0.77, hide="b")
            f.rings("cuff", ["gold", "boot", "gold"], [(0.103, 0.072, 0.075), (0.119, 0.073, 0.076), (0.182, 0.082, 0.082), (0.197, 0.085, 0.09)], n=6)
            star(f, "gold", "brass", (0, 0.179, 0.079), (0, 0, 1), 2, 0.034, 0.025, 0.018)
        f.rings("trousers", "pants", [(0.16, 0.057, 0.06, s*0.119, s*0.056), (0.25, 0.093, 0.094, s*0.116, s*0.05+0.016), (0.31, 0.092, 0.091, s*0.104, s*0.03), (0.41, 0.076, 0.08, s*0.069, 0)], n=6, hide="ab")


stride()

cloak(f, "teal", "deep", "gold", "deep", [(0.655, 0.127, -0.093, -0.013), (0.53, 0.178, -0.163, -0.075), (0.306, 0.232, -0.239, -0.114), (0.236, 0.26, -0.277, -0.133), (0.209, 0.269, -0.287, -0.14)], folds=6, wave=0.023)
f.rings("coat", ["gold", "cream", "cream"], [(0.286, 0.198, 0.165), (0.306, 0.197, 0.166), (0.352, 0.162, 0.133), (0.447, 0.119, 0.095)], 12, fold=0.035, hide="b")
tabard(f, "teal", "gold", 0.43, 0.267, 0.039, tip=0.015, z=(0.119, 0.181))
with f.both_sides():
    with f.at((0.061, 0.433, 0.11), turned(y=22, z=9)):
        tabard(f, "cream", "gold", 0, -0.179, 0.054, tip=0.018, z=(0, 0.072), rim=0.008)
cuirass(f, "boot", "sole", "gold")
with f.both_sides():
    strap(f, "gold", (0.119, 0.622), (0.04, 0.445), "chest", 0.009, 0.014, 4)
belt(f, "gold", y=0.447, rx=0.142, rz=0.118, high=0.066)
belt(f, "boot", y=0.447, rx=0.145, rz=0.121, high=0.041)
brooch(0, 0.447, 0.124, 0.053)
brooch(0, 0.558, 0.13, 0.043)
neck(f, "cream", high=0.76)
standing_collar(f, "cream", "sand", low=0.632, high=0.728)
for s in (-1, 1):
    pauldron(f, "boot", "gold", s, (0.158, 0.606, 0), 0.96, 0)
cowl(f, "teal", "deep", front=0.579, wide=0.198, side=0.643, neck=0.684, near=0.161, far=0.185)
f.tube("shawl", "cream", [(-0.168, 0.65, 0), (-0.124, 0.65, 0.098), (-0.078, 0.639, 0.134), (0.011, 0.605, 0.146)], [0.045, 0.042, 0.032, 0], 6, hint=(0, 1, 0), hide="a")
brooch(0, 0.668, 0.109, 0.035)

# Gathered linen sleeves end at gold-edged bracers.
hand = (-0.278, 0.495, 0.165)
axis = (-0.05, 1, 0.16)
for s, elbow, grip, direction in [(-1, (-0.258, 0.466, 0.005), hand, axis), (1, (0.248, 0.47, -0.013), (0.212, 0.426, 0.151), (1, 0.2, -0.45))]:
    e = np.array(elbow)
    d = np.array(grip)-e
    arm(f, "cream", [(s*0.154, 0.604, 0), (s*0.207, 0.531, 0), e, e+d*0.24], [0.052, 0.068, 0.074, 0.055], 6)
    f.tube("bracer", ["gold", "boot", "gold"], [e+t*d for t in (0.135, 0.265, 0.678, 0.8)], [0.071, 0.068, 0.05, 0.054], 6)
    fist(f, "skin", grip, direction, s, 1.26)
with f.at(hand, aimed(axis, (0.28, 0, 1))):
    pole(f, "boot", "gold", -0.105, 0.079, 0.021)
    with f.both_sides():
        f.gem("finial", "gold", (0.095, 0.078, 0), (0, 1, 0), 0.022, 0.065, 4)
    f.loft("guard", "gold", [[(-w, y, -0.022), (-w, y, 0.022), (w, y, 0.022), (w, y, -0.022)] for y, w in [(0.055, 0.09), (0.086, 0.113), (0.094, 0.076)]])
    brooch(0, 0.077, 0.03, 0.041)
    with f.at(turn=turned(y=90)):
        curved_blade(f, "steel", "iron", [(0.091, 0, 0.035, 0.016), (0.191, -0.039, 0.051, 0.017), (0.319, -0.06, 0.061, 0.018), (0.432, -0.033, 0.056, 0.016), (0.51, 0.022, 0.032, 0.012), (0.588, 0.126, 0, 0)])
with f.at(*shield(f, disc(0.158, 0.158, 12), "teal", "gold", "boot", (0.242, 0.426, 0.194), (0.5, 0.135, 1), 0.135)):
    f.tube("sun_ring", ["gold", "gold"], [(0, 0, -0.008), (0, 0, 0.007), (0, 0, 0.009)], [0.101, 0.101, 0.076], 12, hide="a")
    for a in range(0, 360, 45):
        with f.at(turn=turned(z=a)):
            star(f, "gold", "brass", (0, 0.128, -0.011), (0, 0, 1), 2, 0.033, 0.023, 0.021)
    brooch(0, 0, 0.016, 0.067)

with f.at((0, 0.829, 0.042), turned(x=-11, y=4), (1.12, 1.025, 1.035)):
    head(f)
    plain_face(f, "boot", "hair", wide=0.035, open=0.02, slant=0.2, frown=0.014, thick=0.021)
    f.tube("nose", "nose", [(0, 0.005, 0.131), (0, -0.044, 0.158), (0, -0.057, 0.145)], [0.012, 0.023, 0.018], 5, hint=(0, 0, 1), hide="a")
    mouth_line(f, "lip", [(-0.033, -0.102), (0, -0.094), (0.033, -0.102)], 0.006)
    with f.both_sides():
        lock(f, ["hair", "grey", "hair"], [(0, -0.058, 0.146), (0.042, -0.071, 0.154), (0.107, -0.08, 0.137), (0.163, -0.049, 0.101)], [0.012, 0.022, 0.016, 0], 0.65, out=(0.3, 0.1, 1))
        f.tube("hook", "gold", [(0.137, -0.036, 0.03), (0.138, -0.063, 0.076)], [0.009, 0.008], 4, hide="ab")
        f.gem("earring", "gold", (0.138, -0.091, 0.076), (0, 1, 0), 0.025, 0.08, 5)
    lock(f, "grey", [(0, -0.121, 0.12), (0, -0.152, 0.139), (0.006, -0.199, 0.143)], [0.019, 0.031, 0], 0.72, out=(0, 0, 1))
    # Overlapping cloth tails fall to the shoulders.
    for a in (77, 108, 145, 180, 215, 252, 283):
        with f.at(turn=turned(y=a)):
            lock(f, ["cream", "sand", "cream"], [(0, 0.084, 0.115), (0.005, -0.012, 0.155), (0.006, -0.129, 0.191), (0.028, -0.244-0.045*(a==180), 0.193)], [0.063, 0.076, 0.083, 0], 0.52, out=(0, 0, 1))
    f.rings("turban", ["sand", "cream", "cream", "cream"], [(0.045, 0.171, 0.163), (0.119, 0.193, 0.182), (0.168, 0.167, 0.158), (0.197, 0.116, 0.113), (0.214, 0.064, 0.059)], 10, hide="a")
    for s in (-1, 1):
        with f.at((0, 0.117, 0), turned(z=s*16)):
            f.rings("wrap", ["sand", "cream", "cream"], [(-0.032, 0.172, 0.159), (-0.024, 0.19, 0.179), (0.013, 0.193, 0.188), (0.043, 0.134, 0.125)], 10, hide="a")
    f.rings("diadem", ["gold", "brass", "gold"], [(0.052, 0.188, 0.179), (0.062, 0.194, 0.187), (0.099, 0.195, 0.187), (0.108, 0.19, 0.18)], 12, hide="ab")
    for a in range(0, 360, 45):
        with f.at(turn=turned(y=a)):
            brooch(0, 0.081, 0.181, 0.062 if a==0 else 0.038)
    studs_around(f, "gold", 0.081, 0.185, 0.179, 8, 0.012, 0.012)
    for paint, reach, high, w in [("teal", 0.214, 0.258, 0.04), ("cream", 0.335, 0.245, 0.053)]:
        lock(f, paint, [(0.123, 0.084, 0.055), (0.194, 0.156, 0.055), (reach-0.039, high-0.054, 0.033), (reach, high, 0.018)], [0.013, w, w*0.65, 0], 0.45, out=(0, 0, 1))
    lock(f, "sand", [(0.145, 0.102, 0.069), (0.196, 0.15, 0.08), (0.287, 0.186, 0.049), (0.335, 0.245, 0.018)], [0.007, 0.008, 0.005, 0], out=(0, 0, 1))
    for a in (134, 180, 226):
        with f.at(turn=turned(y=a)):
            lock(f, "cream", [(0, 0.066, 0.146), (0.009, -0.026, 0.174), (0.014, -0.166, 0.208)], [0.084, 0.101, 0], 0.3, out=(0, 0, 1))
f.run()
