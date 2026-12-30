"""Board miniature of Rhaska, the dragoness: black horns, red mane, lacquered scale armour, halberd in the right hand."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#b86743"), "lip": ("Skin", "#a04238"), "scale": ("Skin", "#8a6a60"),
    "hair": ("Hair", "#b61c25"), "hair_dark": ("Hair", "#690d1b"), "hair_light": ("Hair", "#ff4c32"),
    "black": ("Lacquer", "#2d223b"), "black_light": ("Lacquer", "#493453"), "black_dark": ("Lacquer", "#22182b"), "horn": ("Lacquer", "#281733"), "horn_light": ("Lacquer", "#522b4a"),
    "red": ("Cloth", "#ed1835"), "red_dark": ("Cloth", "#990c2b"), "dark": ("Cloth", "#221a20"),
    "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#ffc414"), "ruby": ("Metal", "#ff4a38"),
    "gold": ("Metal", "#ffbe49"), "steel": ("Metal", "#d4d4de"),
}
f = Figure("mini_halberdier", {**MATTE, "Lacquer": (None, 0.15, 0.48, 0.0)}, PAINTS, source="tools/mini_mesh/build_rhaska.py")

# armoured boots
feet(f, "black", "black_dark", x=0.114, toe="gold", top=0.130, wide=0.066)
with f.both_sides():
    f.rings("greave", ["black_light", "gold", "black_light"], [(0.112, 0.058, 0.062, 0.110, -0.006), (0.220, 0.072, 0.076, 0.106, -0.004), (0.242, 0.074, 0.078, 0.106, -0.004), (0.262, 0.060, 0.064, 0.104, -0.002)], n=6, hide="a")
    f.plate("ankle", "gold", [(-0.058, 0.018), (0, -0.014), (0.058, 0.018), (0.052, 0.034), (0, 0.006), (-0.052, 0.034)][2:] + [(-0.058, 0.018), (0, -0.014)], (0.112, 0.118, 0.046), (1, 0, 0), (0, 1, -0.2), 0.020)
    f.stud("knee", "gold", (0.108, 0.236, 0.062), (0.1, 0.2, 1), 0.034, 0.034, n=4)
with f.both_sides():
    f.rings("leg", "black_dark", [(0.250, 0.062, 0.066, 0.104, 0.0), (0.340, 0.070, 0.076, 0.090, 0.0)], n=6, hide="ab")
# skirt and cuirass of lacquered hoops
tiers(f, "skirt", ["black", "black_light"], [(0.262, 0.186, 0.160), (0.325, 0.164, 0.140), (0.385, 0.142, 0.120), (0.440, 0.120, 0.102), (0.500, 0.100, 0.088)], lip=0.012, n=10, hide="b")
f.rings("skirt_hem", "gold", [(0.256, 0.201, 0.175), (0.274, 0.197, 0.171)], n=10, square=0.92, hide="ab")
tiers(f, "cuirass", ["black", "black_light"], [(0.496, 0.094, 0.086), (0.540, 0.102, 0.092), (0.584, 0.122, 0.096), (0.626, 0.120, 0.086), (0.660, 0.084, 0.064)], lip=0.008, n=8)
for x in (-0.036, 0.036):       # red lacing
    for y in (0.296, 0.356, 0.413, 0.470, 0.518, 0.562, 0.604):
        f.stud("lacing", "red", f.surface_points([(x, y)], "skirt" if y < 0.49 else "cuirass")[0], (x * 2, 0, 1), 0.009, 0.010, n=4)
with f.both_sides():           # gold corner plates and red sashes at the hips
    f.decal("corner", "gold", [(0.050, 0.268), (0.098, 0.268), (0.090, 0.318), (0.078, 0.318), (0.074, 0.286)], "skirt", 0.008)
    sash(f, "red", [(0.108, 0.500, 0.076), (0.146, 0.390, 0.118), (0.180, 0.270, 0.152), (0.186, 0.200, 0.150)], [0.018, 0.030, 0.038, 0.032], 0.012, tip=0.030)

belt(f, "gold", y=0.498, rx=0.112, rz=0.098, high=0.022)
f.rings("gorget", ["black", "gold"], [(0.650, 0.070, 0.062), (0.712, 0.070, 0.066), (0.732, 0.074, 0.070)], n=10, hide="ab")
f.gem("gorget_dragon", "gold", (0, 0.690, 0.064), (0, 1, 0), 0.018, 0.034, n=4)
stripe(f, "red", [(-0.070, 0.632), (0.070, 0.632)], "cuirass", 0.008, 0.010)
for x, y, z, low in ((-0.056, 0.628, 0.108, 0.100), (0.056, 0.628, 0.108, 0.100), (-0.058, 0.462, 0.122, 0.100), (0.058, 0.462, 0.122, 0.100)):
    if y > 0.5:
        knot(f, "gold", (x, y, z), (x * 2, 0.15, 1), 0.022)
    else:
        f.stud("rosette", "gold", (x, y, z - 0.006), (x * 2, 0.15, 1), 0.026, 0.020, n=8)
    f.rings("tassel", ["red", "gold"], [(y-low,.021,.020,x,z+.023),
            (y-.031,.012,.012,x,z+.011),(y-.015,.015,.015,x,z+.007)], n=4, hide="b")

pauldron(f, "black", "gold", -1, at=(0.132, 0.650, -0.004), size=1.12, lames=1)
pauldron(f, "black", "gold", 1, at=(0.132, 0.650, -0.004), size=1.12, lames=1)
with f.both_sides():
    # Flared wing with a raised red stone.
    f.loft("wing", ["gold","black"], [
        [(x,y,z) for x,y in outline] for z,outline in [
        (-.033,[(.097,.647),(.222,.615),(.271,.738),(.168,.689)]),
        (.080,[(.093,.646),(.223,.610),(.275,.740),(.162,.702)]),
        (.096,[(.110,.650),(.211,.628),(.254,.715),(.164,.688)])]],"a")
    f.gem("ruby", "ruby", (.175,.662,.102), (0,1,0), .019,.060,n=4)
def forearm(elbow, wrist, side):
    elbow, wrist = np.asarray(elbow, float), np.asarray(wrist, float)
    d = wrist - elbow
    f.tube("vambrace", ["gold", "black_light", "gold"], [elbow - d * 0.05, elbow + d * 0.12, elbow + d * 0.86, wrist], [0.052, 0.056, 0.045, 0.047], n=5, hide="ab")
# The portrait holds the halberd in the left hand, but from the board camera the shaft would then cross the
# body and hide the blade; so both arms change sides, as on the concept sheet.
with f.swapped():
    arm(f, "black_dark", [(-0.110, 0.620, 0.0), (-0.218, 0.520, 0.000), (-0.232, 0.480, 0.010)], [0.046, 0.046, 0.044])
    forearm((-0.226, 0.500, 0.000), (-0.256, 0.390, 0.062), -1)
    fist(f, "black", (-0.262, 0.360, 0.080), (0, 0.4, 1), -1, 1.0, out=(-0.4, -1, 0.2))
    grip = np.array([0.256, 0.520, 0.140])
    arm(f, "black_dark", [(0.110, 0.620, 0.0), (0.216, 0.530, 0.010), (0.226, 0.510, 0.030)], [0.046, 0.046, 0.044])
    forearm((0.220, 0.520, 0.012), (0.250, 0.520, 0.110), 1)
    fist(f, "black", grip, (0, 1, 0), 1, 1.05, out=(0.3, 0, 1))
    with f.at((grip[0], 0, grip[2])):
        pole(f, "black_dark", "gold", 0.0, 1.030, 0.0165, bands=(0.640, 0.830))
        f.tube("wrap", "red", [(0, 0.665, 0), (0, 0.715, 0)], [0.022, 0.022], n=6)
        f.gem("spear", "gold", (0, 1.075, 0), (0, 1, 0), 0.030, 0.210, n=4, waist=0.32)
        with f.at((0, 0.895, 0), turned(y=-35)):   # turned, so that the board camera sees the face of the axe
            with f.at((-0.012, 0, 0), turned(y=180)):
                crescent(f, "gold", 0.142, 0.015, 98, "axe")
            for z in (-1, 1):
                f.loft("axe_inlay", "black", [[np.array([x, y, z * d]) for x, y in ((0.012, -0.030), (0.052, -0.074), (0.092, -0.040), (0.098, 0.030), (0.058, 0.084), (0.012, 0.036))] for d in (0.0, 0.019)], "a")
                f.loft("dragon", "gold", [[(x,y,z*d) for x,y in
                    ((.025,.023),(.044,.049),(.075,.030),(.085,.004),(.071,-.021),(.054,.013))]
                    for d in (.017,.023)], "a")
            f.gem("beak", "gold", (-0.012, 0, 0), (-1, 0.1, 0), 0.020, 0.090, n=4, waist=0.2)

with in_head(f):
    head(f)
    face(f, "iris", "hair_dark", mouth="line", slant=0.16, frown=0.010, open=0.85)
    with f.both_sides():       # scales on cheeks and temples
        for x, y in ((0.094, -0.040), (0.108, -0.022), (0.110, -0.052), (0.094, -0.066), (0.122, -0.036), (0.079, -0.080)):
            f.decal("scale", "scale", [(x, y - 0.012), (x + 0.0085, y), (x, y + 0.010), (x - 0.0085, y)], "head", 0.003)
    hair_cap(f, "hair_dark", grow=0.014, puff=0.020, hairline=0.092, crown="hair")
    strands(f, ["hair", "hair_light", "hair"], [
        (-8, -28, 12, 0.062, 0.02), (-46, -62, -4, 0.064, 0.14), (-74, -86, -30, 0.066, 0.34), (16, 30, 12, 0.060, 0.02), (50, 62, -4, 0.064, 0.14), (76, 86, -30, 0.066, 0.34),
        (112, 114, -24, 0.072, 0.30), (152, 150, -30, 0.074, 0.20), (196, 196, -30, 0.074, 0.20), (240, 238, -24, 0.072, 0.30),
    ], size=(0.206, 0.218, 0.182))
    temples(f, "hair_light")
    with f.both_sides():
        f.tube("horn_base", "gold", [(0.122, 0.150, 0.016), (0.146, 0.178, 0.008)], [0.072, 0.068], n=6, hint=(0, 0, 1))
        f.tube("horn", ["horn", "horn_light", "horn", "horn_light", "horn"], [(0.112, 0.140, 0.018), (0.158, 0.188, 0.000), (0.207, 0.240, -0.010), (0.202, 0.292, -0.004), (0.164, 0.324, 0.016), (0.055, 0.344, 0.044)],
               [0.060, 0.064, 0.057, 0.045, 0.026, 0], n=6, hint=(0, 0, 1), hide="a")
        f.gem("earring", "gold", (0.150, -0.108, 0.074), (0, 1, 0), 0.018, 0.076, n=4)
        f.gem("earring_gem", "ruby", (0.152, -0.112, 0.084), (0, 1, 0), 0.012, 0.050, n=4)
waves(f, ["hair", "hair_light", "hair", "hair_light", "hair"], [
    ((-0.150, 0.880, -0.070), (-0.239, 0.457, -0.130), 0.086, 1), ((-0.070, 0.880, -0.130), (-0.140, 0.540, -0.166), 0.082, -1), ((0.010, 0.880, -0.140), (0.010, 0.583, -0.154), 0.086, 1),
    ((0.080, 0.880, -0.130), (0.150, 0.543, -0.162), 0.082, 1), ((0.150, 0.880, -0.070), (0.236, 0.460, -0.130), 0.086, -1),
], swing=0.027, count=6, n=4)

# The plate courses run from the belt down the root and taper
# into the scales. Curl the tip up on the side opposite the halberd.
path = [(0,.449,-.090), (.008,.413,-.165), (.036,.354,-.232),
        (.105,.278,-.293), (.179,.206,-.322), (.253,.174,-.309),
        (.324,.185,-.276), (.364,.234,-.243), (.369,.294,-.222)]
radii = [.077,.082,.074,.061,.052,.045,.039,.031,.026]
f.tube("tail", ["black","black","black","black_light","black","black_light","black","black_light"],
       path, radii, n=6, hint=(0,1,0), hide="ab")
for j in range(1,4):
    p=np.array(path[j])
    v=unit(np.array(path[j+1])-path[j-1])
    f.tube("tail_lip", "gold", [p-v*.012,p], [radii[j]+.006,radii[j]+.005],
           n=6,hint=(0,1,0),hide="ab")
for i in (4,5,6):
    p=np.array(path[i])
    f.stud("spine","red",p+(0,radii[i]*.76,0),(.66,1,-.25),.021,.060,n=4)
f.tube("barb_cuff","gold",[path[-1],(.367,.312,-.218)],[.031,.030],n=6,hide="a")
f.tube("barb", ["gold", "gold", "ruby"],
       [(.369,.304,-.220), (.360,.333,-.213), (.356,.344,-.212), (.318,.427,-.202)],
       [.019, .039, .034, 0], n=5, hint=(0,0,1), hide="a")
f.run()
