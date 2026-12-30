"""Board miniature of Grommash, the orc warlord: iron cap with a spike, tusks, dark red beard in three rings, sand-coloured fur, red cape, great axe."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#caac6f"), "skin_dark": ("Skin", "#b09963"), "scar": ("Skin", "#cfa791"), "lip": ("Skin", "#813f42"), "tusk": ("Skin", "#fbecd4"),
    "hair": ("Hair", "#9f5c51"), "hair_dark": ("Hair", "#852318"), "brow": ("Hair", "#7c231c"),
    "fur": ("Cloth", "#dcbe96"), "fur_dark": ("Cloth", "#c6a780"), "red": ("Cloth", "#be545f"), "red_dark": ("Cloth", "#a81d50"), "lining": ("Cloth", "#8e1549"), "leather": ("Cloth", "#9e7c6b"),
    "trousers": ("Cloth", "#7b7077"), "sole": ("Cloth", "#706870"), "dark": ("Cloth", "#1e1a22"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#e0a354"),
    "iron": ("Metal", "#918991"), "iron_dark": ("Metal", "#807b84"), "steel": ("Metal", "#dfd7dc"), "gold": ("Metal", "#f4c25f"),
}
f = Figure("mini_orc_warlord", MATTE, PAINTS, source="tools/mini_mesh/build_orc_warlord.py")

boots(f, "iron", "sole", x=0.134, wide=0.090, long=0.112, top=0.150, shaft=(0.074, 0.078))
with f.both_sides():
    f.rings("boot_cuff", "gold", [(0.196, 0.082, 0.086, 0.128, -0.002), (0.216, 0.084, 0.088, 0.127, -0.002)], n=8)
    f.rings("boot_leg", "iron_dark", [(0.140, 0.074, 0.078, 0.131, -0.004), (0.200, 0.078, 0.082, 0.128, -0.002)], n=8, hide="ab")
    f.stud("boot_stud", "gold", (0.134, 0.080, 0.092), (0, 0.5, 1), 0.017, 0.014, n=5)
legs(f, "trousers", bottom=0.206, top=0.360, x=0.126, radii=(0.078, 0.088, 0.082))
f.rings("skirt", lambda band, side: "gold" if band == 0 else "red" if side % 2 else "red_dark", [(0.292, 0.196, 0.154), (0.312, 0.193, 0.152), (0.440, 0.150, 0.122)], n=12, hide="b")
tassets(f, "iron", "gold", count=8, y=0.442, rx=0.150, rz=0.124, wide=0.052, long=0.100, flare=0.36, skip=(0, 4), tip=0.004)
tabard(f, "red", "gold", 0.446, 0.206, wide=0.050, z=(0.132, 0.166))
f.rings("chest", lambda band, side: "iron" if side % 3 else "iron_dark", [(0.436, 0.146, 0.120), (0.510, 0.154, 0.128), (0.585, 0.176, 0.136), (0.648, 0.164, 0.116), (0.690, 0.090, 0.076)], n=12, hide="ab")
f.rings("belt", "gold", [(0.440, 0.156, 0.130), (0.464, 0.156, 0.130)], n=12)
studs_around(f, "gold", 0.500, 0.153, 0.127, 5, start=-70, sweep=140)
strap(f, "leather", (-0.090, 0.600), (-0.128, 0.470), "chest", 0.022, 0.014, 4)
buckle(f, "gold", "leather", (-0.112, 0.506, 0.108), (0.026, 0.026), (0.9, 0.24, 0.3), (-0.24, 1, 0))
cloak(f, "red", "red_dark", "gold", "lining", [(0.690, 0.110, -0.080, -0.040), (0.560, 0.200, -0.150, -0.076), (0.380, 0.244, -0.190, -0.094), (0.160, 0.284, -0.230, -0.112), (0.126, 0.290, -0.236, -0.114)], edge=0.07)
fur_mantle(f, "fur", "fur_dark", wide=0.222, deep=0.146, first=20, counts=(14, 10), drop=0.092, back=0.056)
f.stud("clasp", "gold", (-0.080, 0.604, 0.152), (-0.3, 0.2, 1), 0.042, 0.018, n=8)
f.stud("clasp_heart", "iron", (-0.083, 0.607, 0.168), (-0.3, 0.2, 1), 0.018, 0.012, n=6)

def limb(elbow, hand, side, axis, out):
    elbow, hand, shoulder = np.array(elbow), np.array(hand), np.array([side * 0.176, 0.600, 0.0])
    d = hand - elbow
    arm(f, "red", [shoulder, elbow, elbow + d * 0.30], [0.066, 0.074, 0.062])
    f.tube("bracer", ["gold", "iron", "gold"], [elbow + d * t for t in (0.06, 0.20, 0.60, 0.74)], [0.074, 0.072, 0.066, 0.070], n=8)
    f.stud("bracer_stud", "gold", elbow + d * 0.40 + (side * 0.050, 0.0, 0.046), (side, 0, 1), 0.015, 0.014, n=5)
    fist(f, "skin", hand, axis, side, 1.46, out)
hand = np.array([-0.270, 0.500, 0.142])
limb((-0.264, 0.486, -0.006), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((-0.01, 1, 0.0), (0.2, 0, 1))):
    f.tube("shaft", ["red_dark", "red", "red_dark", "red"], [(0, -0.260, 0), (0, -0.170, 0), (0, 0.040, 0), (0, 0.120, 0), (0, 0.270, 0)], [0.023, 0.024, 0.024, 0.024, 0.024], n=6)
    f.gem("foot", "iron", (0, -0.270, 0), (0, 1, 0), 0.040, 0.070, n=6)
    f.tube("axe_eye", ["iron", "gold", "iron"], [(0, 0.196, 0), (0, 0.222, 0), (0, 0.240, 0), (0, 0.262, 0)], [0.036, 0.040, 0.040, 0.034], n=6)
    ax = lambda x, hi, lo, t: [np.array(p) for p in ((x, hi, 0.0), (x, (hi + lo) / 2, t), (x, lo, 0.0), (x, (hi + lo) / 2, -t))]
    f.loft("axe", "iron", [ax(0.036, 0.430, 0.330, 0.010), ax(-0.004, 0.440, 0.252, 0.026), ax(-0.050, 0.470, 0.246, 0.024), ax(-0.088, 0.500, 0.210, 0.016)])
    f.tube("axe_edge", "steel", [(0.020, 0.612, 0), (-0.040, 0.560, 0), (-0.086, 0.480, 0), (-0.106, 0.380, 0), (-0.106, 0.290, 0), (-0.092, 0.200, 0), (-0.062, 0.110, 0)], [(0, 0), (0.022, 0.014), (0.032, 0.017), (0.036, 0.018), (0.034, 0.018), (0.024, 0.014), (0, 0)], n=4, hint=(0, 0, 1), turn=0.0)
limb((0.284, 0.470, -0.006), (0.306, 0.352, 0.050), 1, (0, 0.3, 1), (0.3, -1, 0.2))

ORC = ((-0.164, 0.060, 0.122, 0.010), (-0.122, 0.106, 0.142, 0.070), (-0.050, 0.142, 0.140, 0.118), (0.036, 0.142, 0.137, 0.138), (0.094, 0.126, 0.122, 0.130), (0.130, 0.090, 0.080, 0.090))
with f.at((0.0, 0.862, 0.024), turned(x=-11), 1.02):
    bald_head(f, "skin", ORC, top=0.150, ears=False, nose=False)
    big_ears(f, "skin", "skin_dark", long=0.236, rise=0.070, x=0.130)
    f.loft("nose", ["skin", "skin_dark"], [[np.array(p) for p in r] for r in (((-0.014, 0.010, 0.134), (0.014, 0.010, 0.134), (0.0, 0.014, 0.142)), ((-0.036, -0.046, 0.136), (0.036, -0.046, 0.136), (0.0, -0.026, 0.172)), ((-0.026, -0.060, 0.138), (0.026, -0.060, 0.138), (0.0, -0.058, 0.160)))])
    plain_face(f, "iris", "brow", slant=0.22, frown=0.020, open=0.018, wide=0.031, y=-0.002, thick=0.022)
    f.decal("scar", "scar", [(-0.088, 0.066), (-0.080, 0.068), (-0.062, -0.040), (-0.068, -0.042)], "head", 0.010)
    beard(f, "hair", "hair_dark", ((-0.110, 0.122, 0.132, 0.060), (-0.150, 0.116, 0.150, 0.050), (-0.196, 0.076, 0.150, 0.060), (-0.226, 0.030, 0.132, 0.090)))
    f.plate("mouth", "lip", [(-0.060, -0.022), (-0.050, 0.016), (0.050, 0.016), (0.060, -0.022)], (0, -0.100, 0.144), (1, 0, 0), (0, 1, 0.05), 0.010)
    f.plate("teeth", "tusk", [(-0.032, 0.004), (-0.030, 0.014), (0.030, 0.014), (0.032, 0.004)], (0, -0.100, 0.150), (1, 0, 0), (0, 1, 0.05), 0.008)
    f.plate("jaw", "skin", [(-0.066, -0.020), (0.066, -0.020), (0.052, 0.012), (-0.052, 0.012)], (0, -0.132, 0.142), (1, 0, 0), (0, 1, 0.05), 0.022, 0.006)
    with f.both_sides():
        lock(f, "tusk", [(0.050, -0.128, 0.158), (0.058, -0.094, 0.170), (0.050, -0.050, 0.166)], [0.018, 0.015, 0], 0.9, name="tusk")
        lock(f, "hair", [(0.142, 0.020, 0.040), (0.138, -0.060, 0.080), (0.108, -0.140, 0.112)], [0.014, 0.032, 0.010], 0.6, name="sideburn")
        braid(f, "hair", "hair_dark", "gold", [(0.066, -0.190, 0.128), (0.070, -0.232, 0.144)], wide=0.028, tip=0.056)
        f.tube("earring", "gold", [(0.164, -0.050, 0.024), (0.176, -0.076, 0.044), (0.164, -0.100, 0.030), (0.160, -0.076, 0.006), (0.164, -0.050, 0.0239)], [0.007] * 5, n=4, hint=(1, 0, 0), hide="ab")
    braid(f, "hair", "hair_dark", "gold", [(0.0, -0.206, 0.138), (0.0, -0.262, 0.152)], wide=0.032, tip=0.064)
    for a in (112, 146, 180, 214, 248):
        s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
        lock(f, "hair" if a % 4 else "hair_dark", [(s * 0.140, 0.060, c * 0.132), (s * 0.166, -0.040, c * 0.160), (s * 0.166, -0.140, c * 0.170)], [0.046, 0.050, 0], 0.5, out=(s, 0, c), name="nape")
    # cap: rim with rivets, dome, spike
    f.loft("cap", lambda band, side: "iron" if band < 2 else "iron_dark" if side % 2 else "iron", [skull_ring(y, w, zf, zb, g) for y, w, zf, zb, g in (
        (0.066, 0.142, 0.136, 0.138, 0.004), (0.070, 0.142, 0.136, 0.138, 0.014), (0.110, 0.134, 0.124, 0.132, 0.015), (0.115, 0.128, 0.116, 0.126, 0.004), (0.166, 0.100, 0.088, 0.100, 0.010), (0.200, 0.046, 0.040, 0.046, 0.004))], "a")
    studs_around(f, "gold", 0.090, 0.152, 0.150, 9, cz=-0.002, radius=0.014, height=0.012, start=-90, sweep=180)
    f.stud("spike", "steel", (0, 0.196, 0), (0, 1, 0), 0.036, 0.100, n=6)

f.run()
