"""Faye, the archer with twin puffs and a turquoise feather."""
from kit import *

paints  =  {
    "skin": ("Skin", "#c57143"), "lip": ("Skin", "#6a2d24"),
    "hair": ("Hair", "#392124"), "shade": ("Hair", "#25171b"), "warm": ("Hair", "#53302a"),
    "dark": ("Cloth", "#20131a"), "iris": ("Cloth", "#e19322"), "white": ("Cloth", "#fff9ef"),
    "green": ("Cloth", "#126667"), "pine": ("Cloth", "#10474a"), "lining": ("Cloth", "#758638"),
    "boot": ("Cloth", "#633d30"), "sole": ("Cloth", "#40272a"), "hide": ("Cloth", "#965431"),
    "saffron": ("Cloth", "#ed922d"), "red": ("Cloth", "#da4d39"), "jade": ("Cloth", "#22c8bb"),
    "gold": ("Metal", "#ffbf46"), "amber": ("Metal", "#c77520"), "stone": ("Metal", "#17b3ac"),
}
f = Figure("mini_faye", MATTE, paints, max_height=1.10, source="tools/mini_mesh/build_faye.py")


# Boots, tunic and lined travelling cloak
feet(f, "boot", "sole", x=0.1, top=0.14)
legs(f, "sole", x=0.1)
with f.both_sides():
    f.rings("cuff", ["gold", "green", "gold"], [(0.124, 0.071, 0.076, 0.098, 0), (0.14, 0.071, 0.076, 0.098, 0), (0.207, 0.064, 0.069, 0.098, 0), (0.222, 0.065, 0.07, 0.098, 0)], n=7)
cloak(f, "green", "pine", "gold", "lining", [(0.656, 0.13, -0.086, -0.02), (0.47, 0.181, -0.141, -0.061), (0.152, 0.251, -0.222, -0.102), (0.135, 0.255, -0.226, -0.106)], wave=0.019, edge=0.05)
f.rings("tunic", ["gold", "green", "gold", "green", "green", "green", "green"], [
    (0.279, 0.178, 0.144), (0.294, 0.174, 0.14), (0.342, 0.151, 0.127), (0.36, 0.16, 0.132), (0.462, 0.101, 0.091), (0.51, 0.102, 0.091), (0.584, 0.127, 0.108), (0.668, 0.088, 0.067)], n=12, hide="b")
tabard(f, "saffron", "gold", 0.443, 0.234, wide=0.044, flare=1.47, z=(0.101, 0.153))
belt(f, "boot", y=0.445, rx=0.122, rz=0.105, high=0.049)
f.stud("buckle", "gold", (0, 0.45, 0.102), (0, 0, 1), 0.034, 0.039, n=9)
buckle(f, "gold", "boot", (0.013, 0.516, 0.107), half=(0.024, 0.023), ex=(0.74, -0.66, 0), ey=(0.66, 0.74, 0))
strap(f, "hide", (-0.107, 0.618), (0.098, 0.424), "tunic", wide=0.019)
neck(f, "green")
cowl(f, "green", "pine", front=0.609, side=0.646, back=0.484, wide=0.174)
drape(f, "torc", ["amber", "gold", "gold"], [(0.577, 0.66, 0.65, 0.152, 0.147, 0.106), (0.59, 0.672, 0.66, 0.151, 0.16, 0.104), (0.635, 0.694, 0.69, 0.134, 0.147, 0.09), (0.64, 0.687, 0.681, 0.101, 0.102, 0.072)])
f.stud("setting", "gold", (0, 0.605, 0.155), (0, 0.25, 1), 0.039, 0.021, n=8)
f.gem("turquoise", "stone", (0, 0.61, 0.173), (0, 1, 0), 0.027, 0.062, n=7)
for s in (-1, 1):
    pauldron(f, "hide", "gold", s, size=0.86, lames=0)
    f.stud("rivet", "gold", (0.177*s, 0.636, 0.08), (0.25*s, 0.22, 1), 0.014, 0.012)

hand = (-0.31, 0.504, 0.18)
axis = (-0.248, 1, 0.035)
plated_arm(f, "green", "green", "gold", "boot", (-0.234, 0.452, 0.024), hand, -1, axis=axis, thick=0.89)
plated_arm(f, "green", "green", "gold", "boot", (0.227, 0.454, 0.013), (0.129, 0.514, 0.157), 1, axis=(0.49, 0.8, 0.18), thick=0.9)
with f.at(hand, aimed(axis, (0.32, 0, 1))):
    bow(f, "hide", "jade", "gold", up=0.49, down=0.417, deep=0.071, wide=0.022, tips="gold")
f.tube("sling", "boot", [(-0.129, 0.582, -0.046), (-0.139, 0.56, -0.19)], [0.032, 0.036], n=5, hide="ab")
with f.at((-0.192, 0.634, -0.192), aimed((-0.66, 1, 0.035))):
    f.rings("quiver", ["gold", "boot", "gold", "hide", "gold", "sole"], [
        (-0.434, 0.046, 0.046), (-0.411, 0.048, 0.048), (-0.308, 0.051, 0.051), (-0.284, 0.052, 0.052),
        (-0.032, 0.067, 0.067), (0, 0.069, 0.069), (-0.008, 0.054, 0.054)], n=8)
    for x, h, color in [(-0.037, 0.126, "gold"), (0, 0.158, "red"), (0.035, 0.119, "jade")]:
        f.tube("arrow", "hide", [(x, -0.02, 0), (x*1.65, h, 0)], [0.008, 0.007], n=4, hide="ab")
        f.gem("flight", color, (x*1.53, h-0.024, 0), (x*5, 1, 0), 0.026, 0.102, n=4)

def curl(at, r, paint):
    x, y, z = at
    f.rings("curl", paint, [(y-r, 0.0, 0.0, x, z), (y-0.36*r, r, r, x, z),
                           (y+0.49*r, r*0.92, r*0.92, x, z), (y+r, 0, 0, x, z)], n=5, turn=(x+y)*15)

with f.at((0, 0.831, 0.019), turned(-10, 7, -3), 0.9):
    head(f)
    face(f, "iris", "hair", mouth="smile", open=1.04, slant=0.19, frown=0.009, size=1.19)
    hair_cap(f, "hair", grow=0.019, hairline=0.095, puff=0.012)
    f.loft("band", "saffron", [skull_ring(y, 0.18, 0.163, 0.188) for y in (0.056, 0.099)], "ab")
    for x in (-0.075, 0, 0.075):
        star(f, "gold", "gold", (x, 0.078, 0.164), (0, 0, 1), 2, 0.017, 0.015, 0.007)
    # A core and two layers of curls form each puff.
    with f.both_sides():
        curl((0.195, 0.116, -0.056), 0.134, "shade")
        for k in range(8):
            a = k*np.pi/4
            curl((0.207+0.092*np.cos(a), 0.116+0.084*np.sin(a), -0.053), 0.079, ["hair", "shade", "warm"][k%3])
        for s in (-1, 1):
            for x, y, col in [(0.167, 0.14, "warm"), (0.25, 0.106, "hair")]:
                curl((x, y, -0.056+s*0.088), 0.085, col)
        lock(f, "hair", [(0.121, 0.075, 0.11), (0.109, 0.016, 0.12), (0.146, -0.024, 0.108), (0.121, -0.066, 0.122),
                       (0.166, -0.097, 0.113), (0.124, -0.132, 0.132), (0.15, -0.161, 0.135)],
             [0.021, 0.019, 0.021, 0.02, 0.017, 0.014, 0], 0.87, out=(0, 0, 1), n=5)
        f.tube("ear stud", "gold", [(0.147, -0.046, 0.004), (0.15, -0.062, 0.042)], [0.013, 0.012], n=4, hide="ab")
        earrings_pos = (0.16, -0.112, 0.042)
        f.gem("bead", "stone", earrings_pos, (0, 1, 0), 0.016, 0.041, n=5)
    earrings(f, "gold", size=0.026)
    lock(f, "jade", [(-0.106, 0.079, 0.149), (-0.145, 0.161, 0.154), (-0.173, 0.211, 0.132), (-0.205, 0.26, 0.121)],
         [0.011, 0.046, 0.035, 0], 0.35, out=(0, 0, 1), name="feather")
    lock(f, "pine", [(-0.106, 0.08, 0.155), (-0.145, 0.161, 0.171), (-0.173, 0.211, 0.145), (-0.205, 0.26, 0.121)], [0.004, 0.004, 0.003, 0], 0.7, out=(0, 0, 1), name="quill")
    f.stud("pin", "gold", (-0.102, 0.081, 0.159), (0, 0, 1), 0.022, 0.014)
f.run()
