"""Board miniature of Watchman Fenn: broad iron hat with gold rivets, brown curls, half a smile, teal cloak, light plate, long bow and arrow."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f0bea3"), "stubble": ("Skin", "#d3ac91"), "lip": ("Skin", "#a77467"),
    "hair": ("Hair", "#a37c64"), "hair_dark": ("Hair", "#896451"), "hair_light": ("Hair", "#bd957b"), "brow": ("Hair", "#744e42"),
    "plate": ("Metal", "#cac6cf"), "plate_dark": ("Metal", "#afacb5"), "steel": ("Metal", "#ebe8ec"), "gold": ("Metal", "#f4c25f"),
    "teal": ("Cloth", "#11a299"), "teal_dark": ("Cloth", "#02948c"), "lining": ("Cloth", "#057b77"), "navy": ("Cloth", "#646c80"), "leather": ("Cloth", "#9a7867"), "leather_dark": ("Cloth", "#81645b"),
    "wood": ("Cloth", "#bd9167"), "wrap": ("Cloth", "#1baca3"), "cream": ("Cloth", "#f7ecd8"), "dark": ("Cloth", "#1e1a22"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#74b591"), "gem": ("Metal", "#4ac6b5"),
}
f = Figure("mini_wall_archer", MATTE, PAINTS, source="tools/mini_mesh/build_wall_archer.py")

boots(f, "leather", "leather_dark", x=0.112, wide=0.074, long=0.098)
legs(f, "navy", bottom=0.220, top=0.410, x=0.110, radii=(0.058, 0.074, 0.076))
greaves(f, "plate", "plate_dark", "gold", x=0.112, wide=0.066)
f.rings("hips", "navy", [(0.340, 0.132, 0.108), (0.446, 0.106, 0.090)], n=10, hide="ab")
tassets(f, "plate", "gold", count=8, y=0.440, rx=0.110, rz=0.094, wide=0.046, long=0.110, flare=0.62, skip=(0, 4), tip=0.004)
tabard(f, "navy", "gold", 0.440, 0.206, wide=0.046, z=(0.102, 0.136))
cuirass(f, "plate", "plate_dark", rows=((0.436, 0.108, 0.092), (0.500, 0.112, 0.098), (0.570, 0.136, 0.110), (0.626, 0.126, 0.092), (0.668, 0.072, 0.062)))
f.rings("belt", "gold", [(0.430, 0.114, 0.098), (0.450, 0.113, 0.097)], n=12)
strap(f, "leather", (0.092, 0.604), (-0.092, 0.462), "chest", 0.018, 0.012, 5)
buckle(f, "gold", "leather", (-0.034, 0.514, 0.106), (0.026, 0.024), (0.80, 0.60, 0), (-0.60, 0.80, 0))
cloak(f, "teal", "teal_dark", "gold", "lining", [(0.676, 0.094, -0.066, -0.030), (0.548, 0.172, -0.134, -0.066), (0.380, 0.222, -0.180, -0.092), (0.160, 0.272, -0.226, -0.112), (0.128, 0.278, -0.231, -0.114)], edge=0.07)
pauldron(f, "plate", "gold", 1, at=(0.142, 0.606, 0.0), size=0.94, lames=1)
pauldron(f, "plate", "gold", -1, at=(0.142, 0.606, 0.0), size=0.94, lames=1)
f.rings("mail", "plate_dark", [(0.640, 0.094, 0.080), (0.692, 0.074, 0.070), (0.722, 0.066, 0.062)], n=9, hide="ab")
neck(f, "skin", high=0.740)
cowl(f, "teal", "teal_dark", front=0.592, side=0.648, back=0.520, wide=0.178, near=0.130, neck=0.690)
f.stud("brooch", "gold", (0, 0.622, 0.112), (0, 0.2, 1), 0.040, 0.016, n=4)
star(f, "gem", "gem", (0, 0.624, 0.126), (0, 0.2, 1), 2, 0.026, 0.018, 0.012)
quiver(f, "teal", "gold", "wood", "cream", (-0.146, 0.676, -0.176), (-0.40, 1, -0.10), long=0.300, wide=0.050, arrows=5)

hand = np.array([-0.290, 0.496, 0.138])
plated_arm(f, "navy", "plate", "gold", "leather_dark", (-0.232, 0.478, 0.0), hand, -1, shoulder=(0.132, 0.598, 0.0), out=(-0.2, 0, 1), grip=1.18, thick=0.92)
with f.at(hand, aimed((-0.16, 1, 0.02), (0.35, 0, 1))):
    bow(f, "wood", "wrap", "white", up=0.500, down=0.370, deep=0.112, wide=0.026, bands="wrap")
hand = np.array([0.252, 0.440, 0.148])
plated_arm(f, "navy", "plate", "gold", "leather_dark", (0.236, 0.460, 0.0), hand, 1, shoulder=(0.132, 0.598, 0.0), out=(0.2, 0, 1), grip=1.18, thick=0.92)
with f.at(hand, aimed((0.05, 1, 0.04), (0, 0, 1))):
    f.tube("arrow", "wood", [(0, -0.210, 0), (0, 0.180, 0)], [0.009, 0.009], n=5, hide="ab")
    spear_head(f, "steel", "plate_dark", 0.170, long=0.090, wide=0.028, thick=0.018)
    for k in range(2):
        with f.at((0, -0.170, 0), turned(y=90 * k + 45)):
            f.plate("fletching", "cream", [(-0.030, -0.050), (0, -0.030), (0.030, -0.050), (0.030, 0.034), (0, 0.054), (-0.030, 0.034)], (0, 0, -0.003), (1, 0, 0), (0, 1, 0), 0.006)

with in_head(f):
    head(f, ears=False)
    plain_face(f, "iris", "brow", slant=0.12, frown=0.010, open=0.019, wide=0.030, y=-0.014, thick=0.015)
    f.decal("stubble", "stubble", [(-0.034, -0.142), (0.034, -0.142), (0.052, -0.112), (-0.052, -0.112)], "head", 0.002)
    f.decal("mouth", "lip", [(-0.040, -0.086), (-0.014, -0.108), (0.022, -0.106), (0.054, -0.070), (0.020, -0.082), (-0.014, -0.086)], "head", 0.004)
    f.decal("teeth", "white", [(-0.030, -0.089), (0.020, -0.086), (0.044, -0.077), (0.020, -0.099), (-0.012, -0.101)], "head", 0.006)
    hair_cap(f, "hair_dark", grow=0.010, puff=0.004, hairline=0.080, nape=-0.060)
    wisps(f, ["hair", "hair_light"], [
        (8, -16, 50, 26, 10, 0.044, 1.10, "hair"), (30, 44, 50, 26, 4, 0.046, 1.14, "hair_light"), (-28, -48, 50, 24, 2, 0.046, 1.14, "hair"),
        (62, 70, 40, 0, -34, 0.046, 1.24, "hair"), (-62, -70, 40, 0, -34, 0.046, 1.24, "hair_light"), (86, 98, 36, -8, -30, 0.054, 1.42, "hair_light"), (-86, -98, 36, -8, -30, 0.054, 1.42, "hair"),
        (112, 122, 30, -14, -34, 0.056, 1.40, "hair"), (-112, -122, 30, -14, -34, 0.056, 1.40, "hair_light"), (142, 148, 30, -18, -40, 0.060, 1.32, "hair_light"), (-142, -148, 30, -18, -40, 0.060, 1.32, "hair"), (180, 176, 30, -20, -44, 0.062, 1.30, "hair"),
    ])
    # iron hat, tipped back a little
    with f.at((0, 0.092, -0.006), turned(x=-7)):
        f.rings("hat", lambda band, side: "plate_dark" if band == 0 else "steel" if band == 1 and side % 2 else "plate" if side % 2 else "plate_dark", [
            (-0.012, 0.150, 0.152), (-0.040, 0.252, 0.250), (-0.030, 0.254, 0.252), (0.030, 0.164, 0.164), (0.090, 0.138, 0.138), (0.140, 0.082, 0.082), (0.160, 0.030, 0.030)], n=14, hide="a")
        studs_around(f, "gold", 0.040, 0.158, 0.158, 10, radius=0.015, height=0.014, turn=0.0)
        f.stud("hat_knob", "gold", (0, 0.154, 0), (0, 1, 0), 0.036, 0.030, n=7)

f.run()
