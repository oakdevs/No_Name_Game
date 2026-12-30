"""Ice King in layered midnight plate with a crown of ice."""
from kit import *

paints  =  {
    "skin": ("Skin", "#b2a8cf"), "lip": ("Skin", "#332946"), "crack": ("Skin", "#53486b"),
    "hair": ("Hair", "#fff1ed"), "pearl": ("Hair", "#dfdaef"), "shadow": ("Hair", "#bdb6d1"),
    "dark": ("Cloth", "#18162c"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#28cbff"),
    "cape": ("Cloth", "#383866"), "fold": ("Cloth", "#2a2953"),
    "plate": ("Metal", "#414272"), "deep": ("Metal", "#262647"), "silver": ("Metal", "#e1dceb"),
    "frost": ("Ice", "#e5faff"), "blue": ("Ice", "#6acbff"), "azure": ("Ice", "#2881bf"),
}
f  =  Figure("mini_ice_king", {**MATTE, "Ice":(None, 0.12, 0.26, 0.1)}, paints, max_height=1.10, source="tools/mini_mesh/build_ice_king.py")

boots(f, "plate", "deep", "silver")
legs(f, "dark", bottom=0.215, x=0.118, radii=(0.06, 0.073, 0.082))
greaves(f, "plate", "deep", "silver")
cloak(f, "cape", "fold", "silver", "deep", [(0.65, 0.14, -0.10, -0.025), (0.49, 0.205, -0.158, -0.07), (0.155, 0.285, -0.249, -0.107), (0.126, 0.29, -0.255, -0.11)], wave=0.023, folds=6)
f.rings("coat", ["silver", "plate", "deep"], [(0.302, 0.191, 0.15), (0.32, 0.188, 0.147), (0.392, 0.156, 0.126), (0.46, 0.128, 0.105)], hide="b")
tabard(f, "plate", "silver", 0.427, 0.234, wide=0.06, z=(0.117, 0.174))
cuirass(f, "plate", "deep", "silver")
belt(f, "deep", y=0.445, rx=0.138, rz=0.118, high=0.063)
standing_collar(f, "deep", "silver", low=0.63, high=0.724, wide=0.104, deep=0.092)

def jewel(y, z, r):
    star(f, "silver", "silver", (0, y, z), (0, 0, 1), 2, r*1.36, r, 0.021)
    star(f, "blue", "azure", (0, y, z+0.013), (0, 0, 1), 2, r, r*0.70, 0.027)
f.stud("mount", "silver", (0, 0.45, 0.111), (0, 0, 1), 0.039, 0.049, n=4)
jewel(0.45, 0.144, 0.039)
jewel(0.579, 0.118, 0.049)
jewel(0.294, 0.181, 0.027)

def ice(at, axis, h, w):
    crystal(f, "frost", "blue", "azure", at, axis, h, w, waist=0.24)

for s in (-1, 1):
    lock(f, "silver", [(0, 0.589, 0.12), (s*0.052, 0.64, 0.103), (s*0.103, 0.654, 0.051)], [0.012, 0.011, 0.009], 0.7, out=(0, 0.5, 1))
    pauldron(f, "plate", "silver", s, size=1.13, lames=1)
    ice((s*0.207, 0.663, 0.054), (s*0.55, 1, 0), 0.152, 0.042)
    ice((s*0.236, 0.635, 0.055), (s*0.8, 1, 0.1), 0.105, 0.033)


hand = (-0.262, 0.502, 0.169)
axis = (0.17, 1, -0.22)
plated_arm(f, "deep", "plate", "silver", "skin", (-0.237, 0.47, 0.012), hand, -1, axis=axis)
with f.at(hand, aimed(axis, (0.34, 0, 1))):
    f.rings("handle", ["deep", "silver"], [(-0.072, 0.017, 0.017), (0.062, 0.017, 0.017), (0.089, 0.026, 0.026)], n=6)
    f.gem("pommel", "blue", (0, 0.09, 0), (0, 1, 0), 0.032, 0.08)
    with f.both_sides():
        lock(f, "silver", [(0, -0.061, 0), (0.067, -0.07, 0), (0.114, -0.041, 0)], [0.023, 0.02, 0], 0.84, out=(0, 0, 1))
    star(f, "azure", "blue", (0, -0.062, 0.018), (0, 0, 1), 2, 0.043, 0.03, 0.019)
    f.rings("blade", lambda b, i: ("frost", "blue", "azure", "frost", "blue", "azure")[i],
            [(-0.067, 0.04, 0.015), (-0.112, 0.068, 0.023), (-0.395, 0.052, 0.02), (-0.478, 0, 0)], n=6, turn=0)
arm(f, "deep", [(0.137, 0.621, 0), (0.245, 0.467, 0), (0.257, 0.483, 0.061)], [0.064, 0.057, 0.044])
arm(f, ["silver", "plate", "silver"], [(0.245, 0.47, 0.003), (0.253, 0.48, 0.038), (0.274, 0.498, 0.132), (0.28, 0.505, 0.157)], [0.072, 0.069, 0.05, 0.057], hide="")
palm(f, "skin", (0.29, 0.516, 0.187), (0.36, 0.18, 1), size=1.28)

with f.at((0, 0.819, 0.019), turned(-11, -6), 0.86):
    jaw  =  [(-0.158, 0.049, 0.114, 0.01), (-0.118, 0.097, 0.132, 0.07)]
    f.loft("head", "skin", [skull_ring(*row) for row in jaw + list(SKULL[2:])], "b")
    f.stud("bridge", "skin", (0, -0.038, 0.134), (0, -0.26, 1), 0.021, 0.031, n=4)
    plain_face(f, "iris", "dark", slant=0.27, frown=0.013, open=0.019, wide=0.036, round=0.016, thick=0.019)
    mouth_line(f, "lip", [(-0.041, -0.098), (-0.016, -0.085), (0.016, -0.085), (0.041, -0.098)], 0.005)
    with f.both_sides():
        stripe(f, "crack", [(0.103, -0.022), (0.081, -0.042), (0.091, -0.06), (0.066, -0.073), (0.059, -0.112)], "head", 0.0038)
        stripe(f, "crack", [(0.014, -0.108), (0.022, -0.122), (0.012, -0.155)], "head", 0.003)
    hair_cap(f, "pearl", hairline=0.094, top=0.18)
    f.rings("mane", "shadow", [(-0.41, 0.093, 0.058, 0, -0.228), (-0.241, 0.19, 0.104, 0, -0.177), (-0.05, 0.191, 0.126, 0, -0.097), (0.101, 0.126, 0.102, 0, -0.045)], hide="b")
    # Offset the bends so the locks overlap across the back.
    for i, a in enumerate(np.linspace(-1.45, 1.45, 9)):
        s, c = np.sin(a), np.cos(a)
        lock(f, ["hair", "pearl"][i%2], [(s*0.12, 0.102, -c*0.122), (s*0.196, 0.004, -c*0.195-0.036),
             (s*0.209+0.036, -0.119-0.026*(i%3), -0.137-c*0.16), (s*0.184-0.032, -0.24-0.035*(i%3), -0.218-c*(0.154+0.022*(i%2))),
             (s*0.132+0.027, -0.37-0.019*(i%2), -0.285-c*(0.105+0.024*(i%2))), (s*0.138+0.056, -0.351-0.142*c-0.032*(i%2), -0.327-c*0.076)],
             [0.044, 0.083, 0.086, 0.076, 0.057, 0], 0.75, out=(s, 0, -c), n=4)
    with f.both_sides():
        lock(f, "hair", [(0.103, 0.099, 0.1), (0.15, 0.005, 0.106), (0.225, -0.043, 0.072), (0.268, -0.144, 0.055)], [0.033, 0.054, 0.047, 0], 0.66, out=(0.5, 0, 1))
        lock(f, "pearl", [(0.14, 0.037, 0.061), (0.201, -0.086, 0.068), (0.143, -0.192, 0.135), (0.123, -0.271, 0.15), (0.146, -0.326, 0.153)], [0.042, 0.066, 0.058, 0.043, 0], 0.75, out=(0.5, 0, 1), n=5)
        lock(f, "hair", [(0.11, 0.09, 0.12), (0.13, -0.017, 0.119), (0.112, -0.124, 0.135), (0.145, -0.192, 0.157)], [0.024, 0.029, 0.025, 0], 0.55, out=(0, 0, 1))
    f.rings("diadem", ["deep", "plate"], [(0.072, 0.192, 0.181), (0.102, 0.194, 0.184), (0.116, 0.19, 0.18)], n=12, hide="ab")
    for i in range(12):
        s, c = np.sin(i*np.pi/6), np.cos(i*np.pi/6)
        ice((s*0.162, 0.102, c*0.158), (0.28*s, 1, 0.18*c), [0.195, 0.155, 0.121, 0.106, 0.092, 0.085, 0.09][min(i, 12-i)], 0.048 if i==0 else 0.037)
        if i%2==0 or i in (1, 11):
            f.gem("diamond", "blue", (s*0.188, 0.093, c*0.181), (0, 1, 0), 0.028, 0.083, n=4)
f.run()
