"""Board miniature of Ishiro, the blade master: white topknot and long moustache, one blind eye, grey-green travelling coat, long curved sword."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#e7ba9a"), "skin_dark": ("Skin", "#d39e79"), "scar": ("Skin", "#dda49b"),
    "hair": ("Hair", "#cdc4c4"), "hair_mid": ("Hair", "#bfb5b5"), "hair_dark": ("Hair", "#b3a9a9"),
    "coat": ("Cloth", "#a8a4a0"), "coat_dark": ("Cloth", "#a2a29c"), "coat_light": ("Cloth", "#b3b3a9"), "robe": ("Cloth", "#919181"), "robe_dark": ("Cloth", "#7a7872"),
    "trim": ("Cloth", "#c7b9a2"), "sash": ("Cloth", "#b0a38b"), "sash_dark": ("Cloth", "#ad9c87"), "boot": ("Cloth", "#a59a94"), "sole": ("Cloth", "#8d7d83"), "wrap": ("Cloth", "#925a5a"),
    "dark": ("Cloth", "#241d1c"), "white": ("Cloth", "#ffffff"), "blind": ("Cloth", "#e7e0e0"), "iris": ("Cloth", "#a3805f"),
    "gold": ("Metal", "#d6b671"), "steel": ("Metal", "#e4d8d4"), "steel_dark": ("Metal", "#a6a2a6"),
}
f = Figure("mini_blade_master", MATTE, PAINTS, source="tools/mini_mesh/build_ishiro.py")

feet(f, "boot", "sole", x=0.118, z=0.020, long=0.094, wide=0.074, top=0.080, shaft=(0.050, 0.054))
with f.both_sides():
    f.rings("boot_leg", "sole", [(0.070, 0.050, 0.054, 0.115, -0.004), (0.180, 0.064, 0.068, 0.112, -0.004)], n=8, hide="ab")
# inner robe with its bordered hem, long coat open in front
drape(f, "robe", lambda band, side: "trim" if band == 0 else "robe" if side % 2 else "robe_dark", [
    (0.156, 0.156, 0.156, 0.128, 0.112, 0.100), (0.182, 0.182, 0.182, 0.126, 0.111, 0.100), (0.440, 0.440, 0.440, 0.106, 0.098, 0.090), (0.560, 0.560, 0.560, 0.112, 0.094, 0.084), (0.640, 0.640, 0.640, 0.080, 0.062, 0.060),
], n=12, hide="ab")
def coat_ring(y, wide, near, far, gap):
    """Open ring: from the front edge on the left around the back to the front edge on the right, and back inside."""
    angles = np.radians(np.linspace(gap, 360 - gap, 11))
    outer = [np.array([wide * np.sin(a), y, (near if np.cos(a) > 0 else far) * np.cos(a)]) for a in angles]
    return outer + [p * (0.93, 1, 0.93) for p in outer[::-1]]
f.loft("coat", lambda band, side: "trim" if band == 0 else "coat_dark" if side > 10 else "coat_light" if side in (0, 9) else "coat" if side % 2 else "coat_dark", [
    coat_ring(0.132, 0.226, 0.150, 0.158, 34), coat_ring(0.166, 0.220, 0.146, 0.154, 34), coat_ring(0.320, 0.172, 0.132, 0.126, 36), coat_ring(0.480, 0.136, 0.116, 0.100, 40), coat_ring(0.600, 0.150, 0.108, 0.096, 40), coat_ring(0.660, 0.100, 0.076, 0.072, 40),
], "ab")
f.plate("lapel", "trim", [(0.052, 0.082), (0.070, 0.064), (-0.036, -0.046), (-0.052, -0.026)], (0.006, 0.572, 0.088), (1, 0, 0), (0, 1, -0.18), 0.012)
f.plate("lapel", "trim", [(-0.058, 0.082), (-0.040, 0.090), (0.012, 0.030), (0.000, 0.016)], (0.000, 0.572, 0.084), (1, 0, 0), (0, 1, -0.18), 0.012)
f.rings("sash", ["sash", "sash_dark", "sash"], [(0.418, 0.114, 0.100, 0, 0.012), (0.452, 0.112, 0.098, 0, 0.012), (0.456, 0.110, 0.096, 0, 0.012), (0.490, 0.110, 0.092, 0, 0.014)], n=12)
f.gem("sash_knot", "sash", (0.010, 0.448, 0.122), (0.3, 1, 0), 0.036, 0.070, n=6)
sash(f, "sash", [(-0.006, 0.436, 0.118), (-0.018, 0.360, 0.130), (-0.030, 0.276, 0.136)], [0.018, 0.024, 0.030])
sash(f, "sash_dark", [(0.026, 0.436, 0.118), (0.036, 0.360, 0.130), (0.046, 0.290, 0.134)], [0.016, 0.024, 0.030])

# shoulder cape with a border, standing collar
f.loft("mantle", lambda band, side: "trim" if band == 0 or side in (20, 21) else "coat_light" if side in (0, 9) else "coat" if side % 2 else "coat_dark", [
    coat_ring(0.546, 0.226, 0.142, 0.156, 36), coat_ring(0.570, 0.218, 0.140, 0.150, 36), coat_ring(0.640, 0.156, 0.116, 0.114, 34), coat_ring(0.690, 0.094, 0.080, 0.076, 34),
], "ab")
for sx in (-1, 1):
    f.stud("mantle_stud", "gold", (sx * 0.122, 0.612, 0.112), (sx * 0.5, 0.4, 1), 0.018, 0.016)
collar = lambda y, wide, near, far, gap: [np.array([wide * np.sin(a) * s, y + 0.010 * (np.cos(a) < 0), (near if np.cos(a) > 0 else far) * np.cos(a) * s]) for s, turn in ((1, 1), (0.86, -1)) for a in np.radians(np.linspace(gap, 360 - gap, 9))[::turn]]
f.loft("collar", ["coat", "trim"], [collar(0.656, 0.084, 0.070, 0.074, 52), collar(0.716, 0.118, 0.096, 0.104, 48), collar(0.736, 0.124, 0.102, 0.110, 48)], "a")

# left arm hangs down, right hand holds the sword upright
def sleeve(shoulder, elbow, cuff):
    shoulder, elbow, cuff = (np.asarray(p, float) for p in (shoulder, elbow, cuff))
    f.tube("sleeve", ["coat", "coat_dark", "robe", "robe_dark"], [shoulder, elbow, cuff, cuff + unit(cuff - elbow) * 0.028, cuff + unit(cuff - elbow) * 0.030], [0.052, 0.064, 0.076, 0.078, 0.044], n=8, hint=(0, 0.2, 1), hide="ab")
sleeve((0.120, 0.620, 0.0), (0.204, 0.506, 0.0), (0.228, 0.420, 0.030))
arm(f, "skin", [(0.224, 0.440, 0.022), (0.238, 0.376, 0.048)], [0.034, 0.032])
fist(f, "skin", (0.240, 0.354, 0.058), (0, 0.5, 1), 1, 1.10, out=(0.2, -1, 0.4))
hand = np.array([-0.262, 0.470, 0.150])
sleeve((-0.120, 0.620, 0.0), (-0.214, 0.500, 0.010), (-0.240, 0.462, 0.086))
arm(f, "skin", [(-0.236, 0.470, 0.070), hand - (0, 0, 0.030)], [0.034, 0.034])
up = unit((-0.05, 1, 0.02))
fist(f, "skin", hand, up, -1, 1.12, out=(-0.2, 0, 1))
with f.at(hand, aimed(up, (-1, 0, 0.55))):
    f.tube("grip", ["wrap", "dark", "wrap", "dark", "wrap", "wrap"], [(0, y, 0) for y in (-0.150, -0.116, -0.108, -0.074, -0.066, -0.034, 0.066)], [0.018] * 7, n=6, hide="ab")
    f.rings("pommel", "gold", [(-0.176, 0.018, 0.018), (-0.166, 0.023, 0.023), (-0.144, 0.022, 0.022)], n=6)
    f.rings("guard", "gold", [(0.058, 0.036, 0.044), (0.068, 0.044, 0.052), (0.082, 0.036, 0.044)], n=8)
    curved_blade(f, "steel", "steel", [(0.078, -0.004, 0.022, 0.009), (0.260, 0.008, 0.024, 0.010), (0.440, 0.010, 0.024, 0.010), (0.580, -0.004, 0.021, 0.009), (0.700, -0.044, 0.0, 0.0)])
    curved_blade(f, "steel_dark", "steel_dark", [(0.078, -0.024, 0.007, 0.011), (0.260, -0.013, 0.007, 0.012), (0.440, -0.012, 0.007, 0.012), (0.580, -0.024, 0.006, 0.010), (0.694, -0.046, 0.0, 0.0)], name="blade_back")

with f.at((0.0, 0.830, 0.012), turned(x=-13), 1.04):
    head(f, ears=False)
    with f.both_sides():
        f.gem("ear", "skin", (0.152, -0.026, 0.004), (0.35, 1, -0.2), 0.026, 0.092, n=4)
        f.decal("cheek", "skin_dark", [(0.066, -0.052), (0.096, -0.040), (0.082, -0.070), (0.060, -0.098)], "head", 0.003)
    for y, w in ((0.052, 0.040), (0.066, 0.032)):
        f.decal("wrinkle", "skin_dark", [(-w, y), (0, y - 0.004), (w, y), (w, y + 0.004), (0, y), (-w, y + 0.004)], "head", 0.003)
    plain_face(f, "iris", "hair", slant=0.14, frown=0.008, open=0.019, thick=0.008, round=0.011)
    f.decal("mouth", "skin_dark", [(-0.020, -0.097), (0.020, -0.097), (0.018, -0.090), (-0.018, -0.090)], "head", 0.003)
    f.decal("blind_eye", "blind", [(-0.026, -0.016), (-0.038, -0.030), (-0.070, -0.028), (-0.084, -0.010), (-0.082, 0.004), (-0.028, -0.003)], "head", 0.0105)
    f.decal("scar", "scar", [(-0.046, -0.066), (-0.052, -0.066), (-0.082, 0.070), (-0.072, 0.070)], "head", 0.012)
    with f.both_sides():        # bushy brows, long moustache
        lock(f, "hair", [(0.020, 0.012, 0.140), (0.060, 0.036, 0.146), (0.108, 0.030, 0.126)], [0.008, 0.015, 0], 0.7, out=(0, 0, 1), name="brow_tuft")
        lock(f, "hair", [(0.004, -0.060, 0.142), (0.036, -0.066, 0.152), (0.064, -0.110, 0.146), (0.072, -0.190, 0.132), (0.060, -0.300, 0.120)], [0.012, 0.020, 0.019, 0.015, 0], 0.65, out=(0, 0.2, 1), n=5, name="moustache")
    hair_cap(f, "hair", grow=0.014, hairline=0.128, puff=0.016)
    strands(f, ["hair", "hair_mid"], [
        (0, 180, 44, 0.050, 0.0), (28, 150, 30, 0.052, 0.0), (-28, -150, 30, 0.052, 0.0), (60, 126, 6, 0.052, 0.04), (-60, -126, 6, 0.052, 0.04),
        (74, 96, -30, 0.048, 0.16), (-74, -96, -30, 0.048, 0.16), (110, 120, -28, 0.056, 0.10), (-110, -120, -28, 0.056, 0.10), (150, 155, -36, 0.060, 0.02), (-150, -155, -36, 0.060, 0.02),
    ], size=(0.176, 0.200, 0.176), start=62)
    for sx in (-1, 1):          # swept back from the brow, loose tufts
        lock(f, "hair", [(sx * 0.004, 0.070, 0.146), (sx * 0.030, 0.140, 0.130), (sx * 0.024, 0.200, 0.020)], [0, 0.044, 0.034], 0.7, out=(0, 1, 1), name="sweep")
        lock(f, "hair", [(sx * 0.090, 0.066, 0.128), (sx * 0.092, 0.134, 0.106), (sx * 0.060, 0.198, 0.0)], [0, 0.048, 0.036], 0.5, out=(sx, 1, 1), name="sweep")
        lock(f, "hair", [(sx * 0.090, 0.140, 0.040), (sx * 0.156, 0.166, 0.030), (sx * 0.196, 0.120, 0.024)], [0.030, 0.030, 0], 0.45, out=(0, 1, 0.4), name="tuft")
    f.tube("ring", "sash", [(0, 0.176, -0.036), (0, 0.222, -0.066)], [0.052, 0.054], n=8, hint=(0, 0, 1))
    f.rings("topknot", lambda band, side: "hair" if side % 3 else "hair_mid", [(0.206, 0.046, 0.044, 0, -0.056), (0.240, 0.092, 0.084, 0, -0.072), (0.290, 0.096, 0.086, 0, -0.090), (0.324, 0.070, 0.062, 0, -0.100), (0.342, 0.028, 0.024, 0, -0.104)], n=10, fold=[0, 0.07, 0.09, 0.09, 0], hide="a")
    f.tube("ribbon", "sash", [(0.010, 0.190, -0.100), (0.030, 0.110, -0.196), (0.036, 0.000, -0.226), (0.046, -0.090, -0.236)], [(0.014, 0.008), (0.026, 0.008), (0.034, 0.008), (0.030, 0.006)], n=4, hint=(0, 0.3, 1))
    f.tube("ribbon", "sash_dark", [(-0.010, 0.190, -0.100), (-0.026, 0.110, -0.190), (-0.046, 0.020, -0.212), (-0.060, -0.040, -0.216)], [(0.014, 0.008), (0.026, 0.008), (0.034, 0.008), (0.030, 0.006)], n=4, hint=(0, 0.3, 1))

f.run()
