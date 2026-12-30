"""Board miniature of Leona, the sword lord: wild green hair with a laurel, brigandine, lion cape, great sword on the shoulder."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#cc804f"), "lip": ("Skin", "#8f3a38"), "freckle": ("Skin", "#bd7d5c"),
    "hair": ("Hair", "#2e3131"), "hair_dark": ("Hair", "#151921"), "hair_light": ("Hair", "#536052"),
    "green": ("Cloth", "#075947"), "green_dark": ("Cloth", "#0a4036"), "cream": ("Cloth", "#fff0cf"), "leather": ("Cloth", "#553831"), "trousers": ("Cloth", "#39263b"), "glove": ("Cloth", "#35252d"), "dark": ("Cloth", "#242028"),
    "amber": ("Cloth", "#ffa60c"), "amber_dark": ("Cloth", "#d27804"), "brown": ("Cloth", "#662623"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#f0b020"),
    "gold": ("Metal", "#ffca55"), "steel": ("Metal", "#dae6fa"), "steel_dark": ("Metal", "#a0a7b6"),
}
f = Figure("mini_sword_lord", MATTE, PAINTS, source="tools/mini_mesh/build_leona.py")

feet(f, "leather", "glove", x=0.112, top=0.150, shaft=(0.060, 0.064))
with f.both_sides():
    f.rings("boot_cuff", "leather", [(0.168, 0.074, 0.078, 0.108, -0.006), (0.212, 0.078, 0.082, 0.108, -0.006)], n=8)
    f.rings("boot_leg", "leather", [(0.140, 0.060, 0.064, 0.108, -0.006), (0.175, 0.062, 0.066, 0.108, -0.006)], n=8, hide="ab")
    buckle(f, "gold", "leather", (0.110, 0.156, 0.050), (0.026, 0.024))
legs(f, "trousers", bottom=0.200, top=0.400, x=0.108, radii=(0.066, 0.076, 0.078))
f.rings("coat", lambda band, side: "gold" if band == 0 else "green_dark" if side % 2 else "green", [
    (0.342, 0.146, 0.118), (0.362, 0.142, 0.114), (0.430, 0.116, 0.096), (0.490, 0.106, 0.090), (0.550, 0.118, 0.096), (0.605, 0.126, 0.094), (0.642, 0.116, 0.078), (0.674, 0.054, 0.048),
], n=12, hide="b")
stripe(f, "gold", [(-0.036, 0.362), (-0.030, 0.430), (-0.028, 0.490)], "coat", 0.005)
stripe(f, "gold", [(0.036, 0.362), (0.030, 0.430), (0.028, 0.490)], "coat", 0.005)
for x in (-0.060, 0.060):
    for y in (0.500, 0.538, 0.576):
        f.stud("rivet", "gold", f.surface_points([(x, y)], "coat")[0], (x * 6, 0, 1), 0.011, 0.012, n=5)
# Central gilt laurel and emerald buckle.
stripe(f, "gold", [(0,.475),(0,.586)], "coat", .005,.008)
with f.both_sides():
    for y in (.485,.516,.547):
        f.decal("leaf","gold",[(.002,y),(.025,y+.014),(.029,y+.029),(.008,y+.020)],"coat",.011)
belt(f, "leather", y=.448, rx=.124, rz=.108, high=.033)
buckle(f,"gold","green",(0,.448,.101),(.026,.026),ex=(1,1,0),ey=(-1,1,0),thick=.014)
# Three close-fitting tassets, each with a turned-under gilt edge.
with f.both_sides():
    for j in range(3):
        shade="steel" if j==1 else "green"
        rows=[]
        for t in (0.,.82,1.):
            a=np.radians(np.linspace(18,140,6))
            v=j+t
            y=.430-.039*j-.057*t-.022*np.sin(a)
            x=.058+(.084+.019*t+.009*j)*np.sin(a)
            z=(.113+.010*t+.005*j)*np.cos(a)
            rows.append(np.stack([x,y,z],-1))
        f.loft("hip_plate",[shade,"gold"],rows,"a")
    f.plate("shin","gold",[(-.029,-.076),(.029,-.076),(.054,.064),(0,.092),(-.054,.064)],
            (.109,.187,.064),(1,0,0),(0,1,0),.016)
    f.plate("shin_face","steel",[(-.021,-.067),(.021,-.067),(.042,.058),(0,.078),(-.042,.058)],
            (.109,.187,.078),(1,0,0),(0,1,0),.010)
    f.stud("greave_stone","green",(.109,.228,.086),(0,0,1),.020,.012,n=4)
f.rings("collar", ["green_dark", "gold"], [(0.655, 0.060, 0.054), (0.714, 0.066, 0.062), (0.730, 0.068, 0.064)], n=10, hide="ab")
f.stud("collar_stud", "gold", (0, 0.690, 0.058), (0, 0, 1), 0.012, 0.010, n=5)

# cape: over the left shoulder in front, down the back with the lion on a brown field
cape(f, lambda band, column: "brown" if column in (2, 3, 4) and 0 < band < 4 else "amber" if column in (0, 2, 4, 6) else "amber_dark", [
    (0.690, 0.080, -0.070, -0.010), (0.610, 0.168, -0.118, -0.045), (0.450, 0.205, -0.160, -0.095), (0.280, 0.226, -0.190, -0.128), (0.206, 0.235, -0.202, -0.132), (0.174, 0.238, -0.208, -0.139),
], cols=7, thick=0.014, wave=0.006)
# rampant lion, traced from the back view of the concept sheet; one high, centred
LION = [
    (0.231, 0.500), (0.183, 0.486), (0.183, 0.404), (0.094, 0.271), (0.015, 0.305), (0.060, 0.356),
    (0.060, 0.449), (-0.091, 0.469), (-0.180, 0.414), (-0.152, 0.188), (-0.067, 0.110), (-0.084, 0.027),
    (-0.221, -0.140), (-0.283, -0.120), (-0.286, -0.058), (-0.217, 0.038), (-0.183, 0.127), (-0.228, 0.240),
    (-0.283, 0.257), (-0.348, 0.209), (-0.348, 0.092), (-0.262, 0.075), (-0.259, 0.137), (-0.303, 0.202),
    (-0.248, 0.223), (-0.211, 0.134), (-0.320, -0.072), (-0.289, -0.161), (-0.221, -0.175), (-0.163, -0.127),
    (-0.128, -0.195), (-0.200, -0.318), (-0.152, -0.421), (-0.084, -0.500), (-0.036, -0.493), (0.009, -0.414),
    (-0.087, -0.404), (-0.111, -0.301), (-0.022, -0.277), (0.005, -0.202), (-0.015, -0.140), (0.074, -0.158),
    (0.063, -0.212), (0.132, -0.260), (0.224, -0.271), (0.300, -0.202), (0.241, -0.137), (0.200, -0.185),
    (0.146, -0.178), (0.125, -0.045), (0.015, -0.021), (0.084, 0.034), (0.163, 0.034), (0.252, 0.099),
    (0.310, 0.082), (0.348, 0.161), (0.296, 0.216), (0.221, 0.147), (0.159, 0.147), (0.094, 0.236),
    (0.149, 0.212), (0.221, 0.339), (0.228, 0.390), (0.276, 0.418),
]
f.emblem("lion", "gold", [(x * 0.257, 0.427 + y * 0.257) for x, y in LION], "cape", 0.009, back=True)
rows = []
for r, y, z in ((0.050, 0.700, 1.0), (0.112, 0.692, 1.0), (0.186, 0.640, 1.0), (0.214, 0.572, 0.92), (0.217, 0.550, 0.92)):
    rows.append([np.array([0.012 + r * np.sin(a), y + (0.030 if abs(np.cos(a)) > 0.8 else 0.0) * (r > 0.1) + 0.62 * r * max(0.0, np.cos(a)) ** 2 * (r > 0.12), r * z * 0.74 * np.cos(a)]) for a in np.radians(np.linspace(-18, 198, 8))])
f.loft("mantle", ["amber", "amber_dark", "amber", "gold"], rows, "ab")
strap(f, "amber", (0.050, 0.650), (-0.092, 0.600), "coat", 0.020, 0.012, 4)
f.stud("clasp", "gold", (0.030, 0.636, 0.122), (0.1, 0.25, 1), 0.030, 0.020, n=8)

# right hand: great sword over the shoulder
grip = np.array([-0.205, 0.545, 0.180])
up = unit((-0.24, 0.84, -0.48))
arm(f, "cream", [(-0.110, 0.622, 0.0), (-0.200, 0.548, 0.000), (-0.214, 0.520, 0.020)], [0.050, 0.060, 0.056])
arm(f, "skin", [(-0.206, 0.535, 0.010), (-0.222, 0.478, 0.050), (-0.214, 0.500, 0.110)], [0.038, 0.038, 0.034])
f.tube("bracer",["gold","green","gold"],[(-.22,.483,.061),(-.22,.489,.076),(-.211,.518,.133),(-.210,.522,.149)],[.049,.051,.043,.042],n=7,hide="ab")
fist(f, "glove", grip, up, -1, 1.0, out=(-0.2, 0.4, 1))
pauldron(f, "steel", "gold", -1, at=(0.128, 0.652, -0.004), size=1.0, lames=2)
with f.at(grip, aimed(up, (0.35, 0.4, 1))):
    sword(f, "steel", "gold", "leather", length=0.560, wide=0.058, thick=0.016, handle=0.150, span=0.092, core="steel_dark")
    f.gem("lion_head", "gold", (0, 0.082, 0.018), (0, 1, 0), 0.036, 0.080, n=7, waist=0.45)
    f.stud("muzzle", "gold", (0, 0.076, 0.046), (0, 0, 1), 0.020, 0.018, n=5)
# left fist on the hip
arm(f, "cream", [(0.110, 0.622, 0.0), (0.205, 0.530, -0.010), (0.216, 0.505, 0.000)], [0.050, 0.058, 0.052], hide="ab")
arm(f, "skin", [(0.206, 0.525, -0.005), (0.236, 0.462, 0.015), (0.200, 0.440, 0.055)], [0.036, 0.038, 0.032])
f.tube("bracer",["gold","green","gold"],[(.225,.454,.031),(.214,.447,.044),(.178,.430,.082),(.166,.425,.092)],[.048,.049,.041,.040],n=7,hide="ab")
fist(f, "glove", (0.150, 0.418, 0.108), (0, 1, 0.3), 1, 0.95, out=(-0.4, 0, 1))

with in_head(f):
    head(f)
    face(f, "iris", "hair_dark", mouth="laugh", slant=0.12, frown=0.009)
    with f.both_sides():
        for x, y in ((0.050, -0.056), (0.066, -0.052), (0.058, -0.066), (0.076, -0.062)):
            f.decal("freckle", "freckle", oval(x, y, 0.0035, 0.0035, 4), "head", 0.003)
    hair_cap(f, "hair_dark", grow=0.014, nape=-0.095, puff=0.016, hairline=0.092, crown="hair")
    strands(f, ["hair", "hair_light", "hair"], [
        (-8, -28, 16, 0.066, 0.04), (2, 8, 25, 0.050, 0.02), (-44, -58, 0, 0.068, 0.12), (-74, -84, -26, 0.070, 0.22), (22, 30, 16, 0.062, 0.05), (48, 58, 2, 0.066, 0.12), (74, 84, -24, 0.070, 0.24),
        (100, 108, -34, 0.076, 0.20), (130, 122, -20, 0.078, 0.30), (160, 152, -36, 0.080, 0.20), (198, 206, -36, 0.080, 0.20), (230, 238, -20, 0.078, 0.30), (260, 252, -34, 0.076, 0.20),
    ], size=(0.224, 0.222, 0.192), bends=(0.0, 0.38, 0.80, 1.0))
    temples(f, "hair_light", low=-0.060)
    for x, z, dx in ((-0.060, 0.010, -0.07), (0.040, -0.030, 0.07), (0.000, 0.050, -0.03), (0.080, 0.020, 0.09)):      # tufts that stand up
        lock(f, "hair_light", [(x, 0.170, z), (x + dx * 0.5, 0.226, z - 0.010), (x + dx * 1.5, 0.238, z - 0.030)], [0.040, 0.030, 0], 0.6, out=(0, 0, 1), name="tuft")
    # laurel on her right temple, braid with a tassel on her left
    for k in range(5):
        base = np.array([-0.176 + 0.020 * k, 0.040 + 0.027 * k, 0.128 + 0.012 * k])
        for way in (-1, 1):
            d = unit((0.62 if way > 0 else -0.52, 0.72 if way < 0 else 0.45, 0.25))
            lock(f, "gold", [base, base + d * 0.030, base + d * 0.058], [0.005, 0.016, 0], 0.45, out=(-0.5, 0.2, 1), name="laurel")
    f.tube("braid", ["hair", "hair_light", "hair", "hair_light", "gold", "gold"], [(0.158, -0.050, 0.070), (0.176, -0.092, 0.080), (0.176, -0.122, 0.084), (0.182, -0.154, 0.088), (0.182, -0.182, 0.092), (0.182, -0.200, 0.092), (0.182, -0.250, 0.094)],
           [0.014, 0.024, 0.016, 0.023, 0.014, 0.016, 0.026], n=5, hint=(0, 0, 1))

f.run()
