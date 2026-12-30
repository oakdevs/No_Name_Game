"""Board miniature of Brother Oswin, the war monk: huge, bald, brown habit over a chain shirt, iron-bound mace staff with prayer beads."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#e5b494"), "skin_dark": ("Skin", "#cb987c"), "lip": ("Skin", "#c29177"),
    "habit": ("Cloth", "#a77e69"), "habit_dark": ("Cloth", "#99705f"), "habit_deep": ("Cloth", "#825646"),
    "rope": ("Cloth", "#dac1a5"), "rope_dark": ("Cloth", "#c9ae8c"), "boot": ("Cloth", "#93766d"), "sole": ("Cloth", "#7c6764"), "brow": ("Hair", "#35221a"),
    "wood": ("Cloth", "#c39265"), "bead": ("Cloth", "#cc9460"), "dark": ("Cloth", "#1f1512"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#a3744d"),
    "mail": ("Metal", "#aca8ae"), "mail_dark": ("Metal", "#98989c"), "steel": ("Metal", "#beb9ba"), "steel_dark": ("Metal", "#9a959a"),
}
f = Figure("mini_war_monk", MATTE, PAINTS, source="tools/mini_mesh/build_oswin.py")

feet(f, "boot", "sole", x=0.142, z=0.060, long=0.112, wide=0.092, top=0.092, shaft=(0.070, 0.074))
f.rings("habit", lambda band, side: "habit" if side % 2 else "habit_dark", [
    (0.096, 0.292, 0.262), (0.115, 0.296, 0.266), (0.300, 0.262, 0.242), (0.490, 0.220, 0.208), (0.610, 0.232, 0.212), (0.700, 0.212, 0.180), (0.770, 0.150, 0.130),
], n=14, hide="b", fold=[0.02, 0.02, 0.012, 0, 0, 0, 0])
f.rings("mail", lambda band, side: "mail" if (side + band) % 2 else "mail_dark", [(0.640, 0.150, 0.186), (0.680, 0.150, 0.176), (0.720, 0.144, 0.164), (0.764, 0.132, 0.150), (0.800, 0.120, 0.134)], n=16, hide="ab")
drape(f, "cowl", lambda band, side: ("habit" if band < 2 else "habit_deep") if side % 2 else ("habit_dark" if band < 2 else "habit_deep"), [
    (0.590, 0.700, 0.610, 0.262, 0.216, 0.226), (0.642, 0.780, 0.730, 0.248, 0.208, 0.226), (0.664, 0.850, 0.860, 0.182, 0.194, 0.176), (0.660, 0.820, 0.830, 0.146, 0.180, 0.140),
], n=14)
f.rings("rope", ["rope_dark", "rope", "rope_dark"], [(0.472, 0.222, 0.213), (0.482, 0.234, 0.223), (0.506, 0.234, 0.223), (0.516, 0.224, 0.213)], n=14)
f.gem("rope_knot", "rope", (0, 0.590, 0.232), (0, 1, 0), 0.046, 0.084, n=7)
for sx in (-1, 1):
    f.tube("cord", "rope", [(sx * 0.012, 0.592, 0.224), (sx * 0.070, 0.606, 0.204), (sx * 0.120, 0.610, 0.180)], [0.013, 0.012, 0.010], n=5, hide="ab")
for x, low in ((-0.024, 0.310), (0.028, 0.350)):
    f.tube("cord", ["rope", "rope", "rope_dark", "rope"], [(x * 0.3, 0.580, 0.232), (x * 0.8, 0.490, 0.232), (x, low + 0.050, 0.246), (x, low + 0.036, 0.248), (x, low, 0.254)], [0.018, 0.018, 0.019, 0.026, 0.028], n=5, hide="a")

def sleeve(shoulder, elbow, cuff):
    shoulder, elbow, cuff = (np.asarray(p, float) for p in (shoulder, elbow, cuff))
    d = unit(cuff - elbow)
    f.tube("sleeve", lambda band, side: "habit_deep" if band > 2 else "habit" if side % 2 else "habit_dark", [shoulder, shoulder * 0.4 + elbow * 0.6, elbow, cuff, cuff + d * 0.002], [0.080, 0.090, 0.092, 0.084, 0.050], n=8, hint=(0, 0.2, 1), hide="ab")
sleeve((-0.180, 0.720, 0.0), (-0.272, 0.580, 0.0), (-0.292, 0.470, 0.036))
arm(f, "skin", [(-0.290, 0.490, 0.030), (-0.298, 0.430, 0.056)], [0.050, 0.044])
fist(f, "skin", (-0.300, 0.402, 0.070), (0, 0.5, 1), -1, 1.50, out=(-0.2, -1, 0.4))
hand = np.array([0.270, 0.620, 0.238])
sleeve((0.180, 0.720, 0.0), (0.290, 0.600, 0.040), (0.290, 0.602, 0.150))
arm(f, "skin", [(0.290, 0.602, 0.130), hand - (0, 0, 0.040)], [0.048, 0.044])
fist(f, "skin", hand, (0, 1, 0), 1, 1.50, out=(0.1, 0, 1))
with f.at((hand[0], 0, hand[2])):
    f.tube("staff", "wood", [(0, 0, 0), (0, 0.985, 0)], [0.022, 0.022], n=6, hide="b")
    for y in (0.052, 0.360, 0.770, 0.890):
        f.tube("band", "steel", [(0, y - 0.022, 0), (0, y + 0.022, 0)], [0.031, 0.031], n=6)
    f.rings("mace", lambda band, side: ("steel" if side % 2 else "steel_dark") if 1 < band < 5 else "steel", [
        (0.950, 0.030, 0.030), (0.962, 0.040, 0.040), (0.984, 0.040, 0.040), (1.030, 0.086, 0.086), (1.072, 0.090, 0.090), (1.118, 0.050, 0.050), (1.124, 0.040, 0.040), (1.142, 0.042, 0.042), (1.150, 0.028, 0.028), (1.200, 0.0, 0.0),
    ], n=8)
    for x, y in ((0.034, 0.880), (0.062, 0.834), (0.070, 0.780), (0.062, 0.726), (0.036, 0.682)):
        f.rings("bead", "bead", [(y - 0.026, 0.012, 0.012, x, 0.030), (y - 0.010, 0.027, 0.027, x, 0.030), (y + 0.010, 0.027, 0.027, x, 0.030), (y + 0.026, 0.012, 0.012, x, 0.030)], n=6)

JAW = ((-0.164, 0.086, 0.114, 0.020), (-0.124, 0.140, 0.136, 0.080), (-0.050, 0.152, 0.139, 0.122), (0.030, 0.142, 0.137, 0.140), (0.084, 0.130, 0.124, 0.132), (0.126, 0.100, 0.086, 0.104))
with f.at((0.0, 0.955, 0.020), turned(x=-13), 1.18):
    bald_head(f, "skin", JAW, top=0.150, ears=False, nose=False)
    f.loft("nose", "skin", [[np.array(p) for p in ring] for ring in (
        ((-0.012, 0.010, 0.134), (0.012, 0.010, 0.134), (0.0, 0.010, 0.140)), ((-0.020, -0.036, 0.134), (0.020, -0.036, 0.134), (0.0, -0.034, 0.170)), ((-0.026, -0.052, 0.134), (0.026, -0.052, 0.134), (0.0, -0.056, 0.162)))])
    with f.both_sides():
        f.tube("ear", "skin", [(0.140, -0.034, 0.004), (0.166, -0.030, 0.0), (0.190, -0.026, -0.006)], [(0.026, 0.040), (0.034, 0.056), (0.022, 0.040)], n=8, hint=(0, 1, 0.1), hide="a")
        f.stud("ear_fold", "skin_dark", (0.170, -0.026, 0.030), (0.5, 0, 1), 0.022, 0.006, n=5)
        f.decal("crease", "skin_dark", [(0.044, -0.062), (0.050, -0.066), (0.070, -0.090), (0.062, -0.088)], "head", 0.003)
        f.decal("crow_foot", "skin_dark", [(0.092, -0.022), (0.112, -0.030), (0.112, -0.034), (0.092, -0.026)], "head", 0.003)
    for y, w in ((0.076, 0.050), (0.092, 0.040)):
        f.decal("wrinkle", "skin_dark", [(-w, y), (0, y - 0.005), (w, y), (w, y + 0.004), (0, y), (-w, y + 0.004)], "head", 0.003)
    plain_face(f, "iris", "brow", slant=0.02, frown=0.006, open=0.021, wide=0.028, x=0.050, thick=0.017)
    smile = [(-0.062, -0.078), (-0.036, -0.092), (0.0, -0.097), (0.036, -0.092), (0.062, -0.078)]
    for (x0, y0), (x1, y1) in zip(smile, smile[1:]):
        f.decal("mouth", "skin_dark", [(x0, y0 - 0.004), (x1, y1 - 0.004), (x1, y1 + 0.004), (x0, y0 + 0.004)], "head", 0.006)
    f.decal("chin", "skin_dark", [(-0.024, -0.122), (0.024, -0.122), (0.018, -0.127), (-0.018, -0.127)], "head", 0.003)

f.run()
