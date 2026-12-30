"""Board miniature of Samira, the sun dancer: beaded ponytail, sun in the hair, spiked fan and short curved sword."""
from kit import *
from bodice import bodice

PAINTS = {
    "skin_shadow": ("Skin", "#87352b"),
    "skin": ("Skin", "#be6542"), "lip": ("Skin", "#c24a68"),
    "hair": ("Hair", "#492047"), "hair_dark": ("Hair", "#2e182e"), "hair_light": ("Hair", "#85497b"),
    "magenta": ("Cloth", "#d02b76"), "magenta_dark": ("Cloth", "#951752"), "pink": ("Cloth", "#ef8cba"), "pink_dark": ("Cloth", "#d470a2"), "dark": ("Cloth", "#24161f"),
    "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#f2ae20"), "ruby": ("Metal", "#ff5a9a"),
    "gold": ("Metal", "#f6cc66"), "gold_dark": ("Metal", "#dcaa50"), "steel": ("Metal", "#dcdde6"), "steel_dark": ("Metal", "#a8a6b4"),
}
f = Figure("mini_samira", MATTE, PAINTS, source="tools/mini_mesh/build_samira.py")

feet(f, "gold", "gold_dark", x=0.105, top=0.118)
with f.both_sides():
    f.rings("trousers", lambda band, side: "magenta" if side % 2 else "magenta_dark", [
        (0.104, 0.052, 0.054, 0.102, -0.004), (0.180, 0.096, 0.098, 0.100, 0.0), (0.270, 0.092, 0.094, 0.088, 0.0), (0.380, 0.070, 0.080, 0.060, 0.0),
    ], n=9, hide="b")
f.rings("tunic", lambda band, side: "gold" if band == 0 else "magenta" if side % 2 else "magenta_dark", [
    (0.262, 0.198, 0.168), (0.290, 0.188, 0.160), (0.400, 0.126, 0.108), (0.490, 0.090, 0.078),
], n=12, hide="ab")
for back in (False, True):    # pointed panel with a gold border, in front and behind
    z = -1 if back else 1
    turn = turned(y=180 if back else 0)
    with f.at(turn=turn):
        f.plate("panel", "gold", [(-0.034, 0.0), (0.034, 0.0), (0.054, -0.205), (0, -0.262), (-0.054, -0.205)], (0, 0.478, 0.086), (1, 0, 0), (0, 1, -0.37), 0.012)
        f.plate("panel_cloth", "magenta", [(-0.022, -0.010), (0.022, -0.010), (0.040, -0.198), (0, -0.240), (-0.040, -0.198)], (0, 0.478, 0.090), (1, 0, 0), (0, 1, -0.37), 0.014)
# The front of the halter rises into a pair of gold straps. The back is low.
bodice(f, (480, 90, 78), "magenta", "magenta_dark", "gold", [
    (0, 558, 111), (16, 565, 136), (66, 605, 153), (96, 625, 117),
    (120, 584, 53), (102, 560, -23), (70, 559, -63), (38, 559, -77), (0, 559, -83),
], trim=9, depth=0.97)
with f.both_sides():
    stripe(f, "gold", [(0.036, 0.669), (0.064, 0.650), (0.087, 0.635), (0.095, 0.626), (0.097, 0.619)], "bodice", 0.006, 0.009)
    f.decal("scroll", "gold", [(0.056, 0.555), (0.064, 0.577), (0.090, 0.582), (0.077, 0.568)], "bodice", 0.010)
    f.gem("pendant", "ruby", (0.022, 0.663, 0.088), (0, 1, -1.3), 0.009, 0.036, n=4)
f.rings("collar", ["gold", "magenta", "gold"], [(0.663, 0.061, 0.056), (0.675, 0.061, 0.056), (0.712, 0.060, 0.056), (0.728, 0.064, 0.060)], n=8, hide="ab")
belt(f, "gold", y=0.490, rx=0.101, rz=0.093, high=0.040)
f.tube("sun_disc", "gold", [(0, 0.492, 0.080), (0, 0.492, 0.108), (0, 0.492, 0.116)], [0.032, 0.032, 0.020], n=8, hide="a")
for k in range(8):
    a = 2 * np.pi * k / 8
    d = np.array([np.cos(a), np.sin(a), 0])
    f.tube("sun_ray", "gold", [np.array([0, 0.492, 0.094]) + d * 0.026, np.array([0, 0.492, 0.096]) + d * 0.062], [(0.013, 0.008), 0], n=4, hint=(0, 0, 1), turn=0.0, hide="a")
for a in (38, 62, 118, 142, 0, 180, 215, 245, 295, 325):       # coins
    c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
    f.stud("coin", "gold", (0.102 * c, 0.454, 0.089 * s), (c, 0.25, s), 0.018, 0.012, n=5)

def limbs(side, shoulder, elbow, wrist, hand, axis, out):
    """Bare arm with armlet, veil and bracelet."""
    shoulder, elbow, wrist = (np.asarray(p, float) for p in (shoulder, elbow, wrist))
    arm(f, "skin", [shoulder, elbow, wrist], [0.038, 0.034, 0.028])
    d = elbow - shoulder
    f.tube("armlet", "gold", [shoulder + d * 0.46, shoulder + d * 0.72], [0.049, 0.049], n=8)
    bell_sleeve(f, "pink", "pink_dark", shoulder + d * 0.70, elbow + (wrist - elbow) * 0.62, 0.050, 0.060, 0.170, "pink_dark")
    f.tube("bracelet", "gold", [wrist - (wrist - elbow) * 0.24, wrist], [0.040, 0.040], n=7)
    fist(f, "skin", hand, axis, side, 0.95, out=out)

# short curved sword, point down
sword_hand = np.array([-0.262, 0.398, 0.100])
limbs(-1, (-0.098, 0.626, 0.0), (-0.190, 0.520, 0.005), (-0.246, 0.434, 0.070), sword_hand, (-0.15, -1, 0.35), (-0.4, 0, 1))
with f.at(sword_hand, aimed((-0.15, -1, 0.35), (-1, 0.2, 0.2))):
    f.tube("grip", "gold_dark", [(0, -0.052, 0), (0, 0.040, 0)], [0.013, 0.013], n=5, hide="b")
    f.rings("guard", "gold", [(0.034, 0.030, 0.034), (0.044, 0.044, 0.050), (0.062, 0.036, 0.040)], n=8)
    f.gem("guard_gem", "ruby", (-0.036, 0.056, 0), (0, 1, 0), 0.015, 0.050, n=4)
    rings = []
    for y, z, w in ((0.055, 0.0, 0.026), (0.140, 0.006, 0.030), (0.220, 0.024, 0.036), (0.285, 0.056, 0.032), (0.345, 0.106, 0.0)):
        rings.append([np.array(p) for p in ((0, y, z + w), (-0.010 * (w > 0), y, z), (0, y, z - w), (0.010 * (w > 0), y, z))])
    f.loft("blade", lambda band, side: "steel" if side in (0, 3) else "steel_dark", rings, "a")

# open fan, held up; the gold ribs end in spikes
fan_hand = np.array([0.206, 0.588, 0.158])
limbs(1, (0.098, 0.626, 0.0), (0.196, 0.505, 0.030), (0.212, 0.556, 0.122), fan_hand, (0.10, 1, 0.0), (0.2, 0, 1))
with f.at(fan_hand, turned(x=-8, y=10, z=-8)):
    count, low, high = 7, -62, 62
    ray = [np.array([np.sin(np.radians(a)), np.cos(np.radians(a)), 0.0]) for a in np.linspace(low, high, count + 1)]
    for k in range(count):
        a, b = ray[k], ray[k + 1]
        for name, paint, r0, r1, t in (("fan", "magenta" if k % 2 else "magenta_dark", 0.040, 0.152, 0.004), ("fan_rim", "gold", 0.150, 0.172, 0.006)):
            f.loft(name, paint, [[p + (0, 0, z) for p in (a * r0, b * r0, b * r1, a * r1)] for z in (-t, t)])
    for d in ray:
        f.tube("rib", "gold", [d * 0.020, d * 0.150, d * 0.208], [(0.005, 0.011), (0.011, 0.012), 0], n=4, hint=(0, 0, 1), turn=0.0, hide="a")
    f.stud("fan_pin", "gold", (0, 0.024, 0.020), (0, 0, 1), 0.018, 0.012)

with in_head(f):
    head(f)
    face(f, "iris", "hair_dark", mouth="grin", slant=0.12, frown=0.004)
    hair_cap(f, "hair_dark", grow=0.014, puff=0.018, hairline=0.092, crown="hair")
    strands(f, ["hair", "hair_light", "hair"], [
        (-6, -30, 14, 0.064, 0.04), (2, 4, 25, 0.050, 0.0), (-46, -62, -4, 0.064, 0.12), (-74, -82, -40, 0.050, 0.10), (18, 32, 16, 0.062, 0.04), (52, 64, 0, 0.064, 0.10), (78, 84, -40, 0.050, 0.10),
        (112, 112, -20, 0.070, 0.06), (152, 152, -28, 0.070, 0.02), (208, 208, -28, 0.070, 0.02), (248, 248, -20, 0.070, 0.06),
    ], size=(0.200, 0.212, 0.180))
    temples(f, "hair_light", low=-0.120)
    f.tube("ring", "gold", [(-0.010, 0.176, -0.030), (-0.012, 0.214, -0.040)], [0.070, 0.066], n=9, hint=(0, 0, 1))
    f.rings("bun", ["hair_dark", "hair", "hair_light", "hair"], [(0.206, 0.060, 0.060, -0.012, -0.040), (0.232, 0.092, 0.090, -0.014, -0.046), (0.276, 0.094, 0.092, -0.014, -0.050), (0.318, 0.066, 0.064, -0.014, -0.054), (0.342, 0.0, 0.0, -0.014, -0.056)], n=8, hide="a")
    for sx in (-1, 1):
        f.tube("hoop", "gold", [(sx * 0.158, -0.112, 0.056), (sx * 0.166, -0.112, 0.070)], [0.036, 0.036], n=8, hint=(0, 1, 0))
        f.gem("hoop_gem", "ruby", (sx * 0.164, -0.112, 0.072), (0, 1, 0), 0.015, 0.052, n=4)
    with f.at((0.142, 0.106, 0.166), turned(x=-14, y=30)):
        f.tube("sun_disc", "gold", [(0, 0, -0.010), (0, 0, 0.012), (0, 0, 0.022)], [0.034, 0.034, 0.020], n=8, hide="a")
        for k in range(8):
            a = 2 * np.pi * (k + 0.5) / 8
            d = np.array([np.cos(a), np.sin(a), 0])
            f.tube("sun_ray", "gold", [d * 0.028, d * 0.056, d * 0.088], [(0.012, 0.008), (0.013, 0.008), 0], n=4, hint=(0, 0, 1), turn=0.0, hide="a")
# ponytail of beads, swung to her right
path = [np.array(p) for p in ((-0.050, 0.830, -0.170), (-0.110, 0.720, -0.195), (-0.160, 0.605, -0.190), (-0.185, 0.490, -0.180), (-0.170, 0.375, -0.185), (-0.215, 0.270, -0.175))]
for k in range(len(path) - 1):
    a, b = path[k], path[k + 1]
    r = 0.074 - 0.006 * k
    if k < len(path) - 2:
        f.tube("bead", ["hair", "hair_light", "hair_dark"], [a, a + (b - a) * 0.30, a + (b - a) * 0.72, b], [r * 0.55, r, r * 0.96, r * 0.52], n=7, hint=(0, 0, 1), hide="ab")
        f.tube("ring", "gold", [b - (b - a) * 0.12, b + (b - a) * 0.12], [r * 0.72, r * 0.72], n=6, hint=(0, 0, 1))
    else:
        lock(f, "hair", [a, a + (b - a) * 0.40, a + (b - a) * 0.75 + (0.012, 0, 0), b], [r * 0.6, r * 0.95, r * 0.5, 0], 0.9, out=(0, 0, -1), n=6)

f.run()
