"""Boneguard in black armour with a spiked helm and skull shield."""
from kit import *

paints = {
    "bone": ("Skin", "#ffe2bb"), "shade": ("Skin", "#c29572"),
    "plate": ("Metal", "#393440"), "edge": ("Metal", "#68a69e"), "iron": ("Metal", "#595361"),
    "ice": ("Metal", "#aeebe1"), "stone": ("Metal", "#ffeed1"), "silver": ("Metal", "#aaa4ac"),
    "dark": ("Cloth", "#130e1b"), "glove": ("Cloth", "#302835"), "red": ("Cloth", "#c62142"),
    "wine": ("Cloth", "#97142e"), "lining": ("Cloth", "#660e24"),
}
f = Figure("mini_boneguard", MATTE, paints, 1.10, "tools/mini_mesh/build_boneguard.py")


def jewel(x, y, z, r, light="stone", shade="bone"):
    f.plate("setting", "edge", [(0, r), (r*0.88, 0), (0, -r), (-r*0.88, 0)], (x, y, z-0.024), (1, 0, 0), (0, 1, 0), 0.037, 0.005)
    star(f, light, shade, (x, y, z+0.013), (0, 0, 1), 2, r*0.72, r*0.60, 0.028)


for s in (-1, 1):
    with f.at((s*0.123, 0, s*0.056), turned(y=13*s)):
        f.rings("boot", ["dark", "edge", "plate"], [(0, 0.081, 0.11, 0, 0.026), (0.026, 0.082, 0.112, 0, 0.026), (0.065, 0.076, 0.10, 0, 0.022), (0.117, 0.055, 0.06)], 8, square=0.78, hide="b")
        f.rings("greave", ["edge", "plate", "edge"], [(0.09, 0.065, 0.068), (0.107, 0.066, 0.07), (0.224, 0.076, 0.081, 0, 0.008), (0.246, 0.08, 0.085, 0, 0.012)], 8, hide="ab")
        f.rings("thigh", "glove", [(0.22, 0.067, 0.07), (0.32, 0.086, 0.082, -s*0.013), (0.426, 0.076, 0.07, -s*0.035, -s*0.027)], 7, hide="ab")
        f.plate("knee", "edge", [(0, -0.057), (0.057, 0), (0, 0.056), (-0.057, 0)], (0, 0.246, 0.061), (1, 0, 0), (0, 1, 0), 0.029)
        star(f, "plate", "iron", (0, 0.246, 0.091), (0, 0, 1), 2, 0.042, 0.043, 0.021)
        stripe(f, "edge", [(0, 0.101), (0, 0.224)], "greave", 0.009)
f.rings("hips", "plate", [(0.311, 0.17, 0.122), (0.465, 0.119, 0.096)], hide="b")
for y in (0.354, 0.439):
    tassets(f, "plate", "edge", 8, y, 0.125+(0.44-y)*0.36, 0.104+(0.44-y)*0.36, 0.061, 0.1, 0.46, skip=(3, 4, 5))
belt(f, "edge", y=0.445, rx=0.14, rz=0.12)
belt(f, "plate", y=0.445, rx=0.143, rz=0.122, high=0.021)
jewel(0, 0.445, 0.125, 0.042, "silver", "iron")
sash(f, "red", [(-0.035, 0.449, 0.122), (-0.047, 0.343, 0.167), (-0.067, 0.24, 0.19)], 0.032, tip=0.048)
cuirass(f, "plate", "glove", rows=[(0.449, 0.122, 0.099), (0.506, 0.135, 0.117), (0.574, 0.178, 0.133), (0.629, 0.165, 0.108), (0.67, 0.092, 0.079)])
jewel(0, 0.552, 0.125, 0.068)
neck(f, "plate", high=0.772)

# Deep pleats widen towards an uneven, windblown hem.
rings=[]
for r, (y, w, z, bend) in enumerate([(0.66, 0.142, -0.115, 0.08), (0.536, 0.18, -0.17, 0.089), (0.344, 0.216, -0.213, 0.1), (0.182, 0.26, -0.263, 0.112), (0.085, 0.294, -0.31, 0.132)]):
    row = []
    for i, t in enumerate(np.linspace(-1, 1, 13)):
        roll = np.cos(i*np.pi)*(0.006+0.007*r)
        row.append(np.array([w*t-0.002*r*r, y+(0.018*t*t+roll*0.15)*(r/4)**3, z+bend*t*t+roll]))
    rings.append(row+[p+(0, 0, 0.017) for p in reversed(row)])
rings.append(row+row[::-1])
f.loft("cloak", lambda b, i:"lining" if i>=12 else "red" if i%2 else "wine", rings, "ab")
cowl(f, "red", "wine", front=0.606, side=0.655, back=0.457, far=0.199, neck=0.712)
for i in range(2):
    f.tube("hood_fold", "red", [(t*0.145, 0.655-(0.132-0.053*i)*(1-t*t), -0.19+0.118*t*t-0.008*i) for t in np.linspace(-1, 1, 7)], [0.016, 0.024, 0.029, 0.032, 0.029, 0.024, 0.016], 5, hint=(0, 0, -1))
jewel(0, 0.631, 0.122, 0.034, "silver", "iron")
for s in (-1, 1):
    pauldron(f, "plate", "edge", s, (0.173, 0.613, 0), 1.08, 1)
    f.tube("spike", "edge", [(s*0.195, 0.643, 0), (s*0.226, 0.757, 0)], [0.044, 0], 5, hide="a")
hand = (-0.298, 0.508, 0.173)
axis = (-0.052, 1, 0.11)
plated_arm(f, "glove", "plate", "edge", "glove", (-0.26, 0.482, 0.008), hand, -1, axis=axis, grip=1.36)
plated_arm(f, "glove", "plate", "edge", "glove", (0.255, 0.47, -0.01), (0.215, 0.416, 0.153), axis=(1, 0.15, -0.42), grip=1.25)

with f.at(hand, aimed(axis, (0.39, 0, 1))):
    pole(f, "glove", "edge", -0.5, 0.49, 0.021, bands=(-0.173, 0.169, 0.333))
    spear_head(f, "silver", "iron", 0.427, 0.159, 0.045, 0.021, 0.36)
    with f.both_sides():
        f.tube("fluke", "iron", [(0, 0.438, 0), (0.047, 0.403, 0), (0.086, 0.332, 0)], [(0.046, 0.023), (0.031, 0.02), 0], 4, hint=(0, 0, 1), turn=0, hide="a")
    f.rings("socket", ["edge", "plate"], [(0.357, 0.03, 0.03), (0.38, 0.032, 0.032), (0.47, 0.03, 0.03)], 6)
    sash(f, "red", [(0, 0.361, -0.009), (-0.038, 0.32, -0.015), (-0.055, 0.205, -0.043)], 0.037, tip=0.046)
    star(f, "edge", "edge", (-0.044, 0.273, -0.026), (0, 0, 1), 2, 0.026, 0.016, 0.008)
with f.at(*shield(f, HEATER, "plate", "edge", "glove", (0.239, 0.414, 0.195), (0.44, 0.11, 1), 0.126, grow=1.27)):
    for w, h, y in [(0.011, 0.129, -0.009), (0.093, 0.012, 0.046)]:
        f.box("cross", "edge", (0, y, 0), (w, h, 0.009))
    f.plate("badge", "bone", [(-0.045, 0.021), (-0.042, 0.071), (0, 0.102), (0.042, 0.071), (0.045, 0.021), (0, -0.01)], (0, 0, 0.005), (1, 0, 0), (0, 1, 0), 0.016)
    f.box("jaw", "bone", (0, 0.001, 0.015), (0.024, 0.023, 0.007))
    with f.both_sides():
        f.box("hole", "dark", (0.022, 0.048, 0.022), (0.009, 0.013, 0.002))
        f.stud("nail", "silver", (0.078, 0.099, -0.005), (0, 0, 1), 0.011, 0.011, 4)

with f.at((0, 0.841, 0.023), turned(x=-11, y=5)):
    rows = [(-0.163, 0.06, 0.135, 0.015), (-0.138, 0.086, 0.155, 0.048), (-0.075, 0.093, 0.153, 0.065), (-0.04, 0.14, 0.164, 0.094), (0.035, 0.15, 0.16, 0.117), (0.103, 0.129, 0.129, 0.134)]
    f.loft("head", "bone", [skull_ring(*r) for r in rows], "b")
    with f.both_sides():
        f.plate("socket", "dark", [(0.012, 0.003), (0.026, -0.021), (0.069, -0.025), (0.101, -0.004), (0.101, 0.026), (0.081, 0.028)], (0, 0, 0.135), (1, 0, 0), (0, 1, 0), 0.032)
        f.stud("spark", "stone", (0.055, -0.001, 0.167), (0, 0, 1), 0.007, 0.004)
        lock(f, "bone", [(0.002, 0.013, 0.164), (0.067, 0.046, 0.166), (0.128, 0.042, 0.11)], [0.012, 0.023, 0.012], 0.75, out=(0, 0, 1))
        f.decal("nose", "dark", [(0, -0.022), (0.024, -0.06), (0.014, -0.067), (0, -0.054)], "head")
        f.decal("hollow", "dark", [(0.074, -0.05), (0.109, -0.047), (0.068, -0.105)], "head", 0.009)
        f.decal("jawline", "shade", [(0.084, -0.109), (0.045, -0.14), (0.073, -0.114)], "head", 0.005)
    mouth_line(f, "dark", [(-0.066, -0.094), (0, -0.101), (0.066, -0.094)], 0.004, 0.009)
    for i in range(-3, 4):
        x = i*0.019
        f.decal("teeth", "dark", [(x-0.005, -0.075), (x+0.002, -0.094), (x, -0.124), (x-0.003, -0.098)], "head", 0.011)
    # Cheek guards step inward below the cheekbones.
    rings = []
    for y, x, z, w in [(-0.146, 0.082, 0.101, 0.158), (-0.12, 0.083, 0.108, 0.148), (-0.06, 0.082, 0.116, 0.143), (-0.038, 0.121, 0.113, 0.154), (0.069, 0.114, 0.124, 0.173)]:
        half = [(x-0.01, z-0.035), (x, z+0.019), (x+0.026, z+0.019), (w, 0.046), (w, -0.05), (0.74*w, -0.132), (0.29*w, -0.167)]
        rings.append([(a, y, b) for a, b in half]+[(-a, y, b) for a, b in reversed(half)])
    f.loft("helm", lambda b, i:"edge" if b==0 or i in (1, 11) else "dark" if i==13 else "plate", rings, "b")
    f.rings("dome", ["edge", "edge", "plate", "plate", "plate"], [(0.041, 0.186, 0.186), (0.076, 0.186, 0.185), (0.081, 0.177, 0.173), (0.132, 0.146, 0.144), (0.174, 0.081, 0.075), (0.181, 0.038, 0.038)], 12, hide="a")
    jewel(0, 0.071, 0.181, 0.05, "silver", "iron")
    for i in range(6):
        a = i*np.pi/3
        v = np.array([np.sin(a), 0, np.cos(a)])
        p = v*0.114+(0, 0.137, 0)
        f.tube("crown", "edge", [p, p+v*0.091+(0, 0.071, 0)], [0.036, 0], 5, hide="a")
    f.stud("crest", "edge", (0, 0.176, 0), (0, 1, 0), 0.041, 0.083)
f.run()
