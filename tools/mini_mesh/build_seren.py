"""Board miniature of Seren, the night ranger: tall lavender ponytail, midnight cloak with silver borders, crescent clasp, moon bow."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7c2a8"), "lip": ("Skin", "#b88077"),
    "hair": ("Hair", "#c6b4dc"), "hair_dark": ("Hair", "#b3a2cb"), "hair_light": ("Hair", "#d7cbf4"), "brow": ("Hair", "#9180ac"),
    "navy": ("Cloth", "#6068a8"), "navy_dark": ("Cloth", "#4a5c9a"), "lining": ("Cloth", "#204284"), "blue": ("Cloth", "#6b95cb"), "leather": ("Cloth", "#b88967"), "leather_dark": ("Cloth", "#9a7054"),
    "feather": ("Cloth", "#77b0ec"), "dark": ("Cloth", "#1a1828"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#9a84d4"),
    "silver": ("Metal", "#e4dce4"), "silver_dark": ("Metal", "#c2bac7"),
}
f = Figure("mini_seren", MATTE, PAINTS, source="tools/mini_mesh/build_seren.py")

boots(f, "leather", "leather_dark", x=0.108, wide=0.072, long=0.096, top=0.116)
with f.both_sides():
    f.rings("boot_leg", ["silver", "leather", "silver", "leather", "silver"], [(0.106, 0.062, 0.066, 0.106, -0.004), (0.122, 0.062, 0.066, 0.106, -0.004), (0.176, 0.064, 0.068, 0.106, -0.004), (0.190, 0.066, 0.070, 0.105, -0.004), (0.226, 0.066, 0.070, 0.104, -0.004), (0.244, 0.070, 0.074, 0.104, -0.004)], n=8)
legs(f, "navy_dark", bottom=0.230, top=0.400, x=0.104, radii=(0.058, 0.074, 0.074))
f.rings("coat", lambda band, side: "silver" if band == 0 else "blue" if band == 1 else "navy_dark" if side % 3 == 0 else "navy", [
    (0.306, 0.146, 0.122), (0.322, 0.144, 0.120), (0.436, 0.108, 0.092), (0.500, 0.102, 0.088), (0.572, 0.120, 0.100), (0.632, 0.112, 0.082), (0.672, 0.060, 0.054),
], n=12, hide="b")
tabard(f, "blue", "silver", 0.436, 0.214, wide=0.046, z=(0.100, 0.150), flare=1.15)
with f.at((0.004, 0.300, 0.152), turned(x=-12, z=20)):
    crescent(f, "silver", 0.025, thick=0.010)
f.rings("belt", "dark", [(0.424, 0.114, 0.098), (0.462, 0.112, 0.096)], n=12)
f.plate("buckle", "silver", [(-0.018, -0.024), (0.018, -0.024), (0.018, 0.024), (-0.018, 0.024)], (0, 0.443, 0.092), (1, 0, 0), (0, 1, 0), 0.020)
with f.both_sides():        # pouches
    f.plate("pouch", "leather", [(-0.034, -0.030), (0.034, -0.030), (0.030, 0.026), (-0.030, 0.026)], (0.084, 0.404, 0.080), (1, 0, -0.60), (0, 1, 0), 0.030, 0.008)
    f.stud("pouch_stud", "silver", (0.102, 0.408, 0.106), (0.6, 0, 1), 0.011, 0.010, n=5)
strap(f, "leather", (0.084, 0.600), (-0.074, 0.476), "coat", 0.016, 0.010, 5)
cloak(f, "navy", "navy_dark", "silver", "lining", [(0.670, 0.090, -0.066, -0.030), (0.540, 0.160, -0.130, -0.066), (0.380, 0.212, -0.178, -0.092), (0.166, 0.266, -0.226, -0.112), (0.142, 0.272, -0.230, -0.114)], wave=0.018, edge=0.08)
drape(f, "capelet", lambda band, i: "silver" if band == 0 else "navy_dark" if (i // 2 + band) % 2 else "navy", [
    (0.556, 0.546, 0.510, 0.194, 0.128, 0.162, -0.008), (0.574, 0.564, 0.528, 0.190, 0.126, 0.158, -0.008), (0.640, 0.640, 0.620, 0.146, 0.108, 0.126, -0.006), (0.676, 0.684, 0.684, 0.090, 0.076, 0.080),
], n=12)
standing_collar(f, "navy", "silver", low=0.654, high=0.738, wide=0.074, deep=0.070)
with f.at((0.002, 0.624, 0.122), turned(x=-20, z=20)):
    crescent(f, "silver", 0.031, thick=0.011)
quiver(f, "leather", "silver", "dark", "feather", (0.140, 0.720, -0.176), (0.34, 1, -0.10), long=0.300, wide=0.046, arrows=5)

def sleeve(elbow, hand, side, axis, out):
    elbow, hand = np.array(elbow), np.array(hand)
    d = hand - elbow
    arm(f, "navy", [(side * 0.108, 0.612, 0.0), elbow, elbow + d * 0.30], [0.046, 0.054, 0.048])
    f.tube("bracer", ["silver", "leather", "silver"], [elbow + d * t for t in (0.10, 0.24, 0.62, 0.76)], [0.056, 0.054, 0.048, 0.050], n=8)
    fist(f, "navy_dark", hand, axis, side, 1.08, out)
hand = np.array([-0.262, 0.520, 0.140])
sleeve((-0.214, 0.500, 0.004), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((0.02, 1, -0.02), (0.35, 0, 1))):
    bow(f, "navy", "leather", "white", up=0.570, down=0.440, deep=0.110, wide=0.026, bands="silver", tips="silver")
sleeve((0.212, 0.486, 0.0), (0.240, 0.380, 0.050), 1, (0, 0.3, 1), (0.3, -1, 0.2))

with in_head(f):
    head(f)
    face(f, "iris", "brow", mouth="line", slant=0.15, frown=0.008, open=0.90)
    hair_cap(f, "hair_dark", grow=0.014, puff=0.006, hairline=0.070, nape=-0.070, crown="hair")
    # straight fringe
    for k, (x, w, low) in enumerate(((-0.092, 0.034, 0.028), (-0.036, 0.036, 0.036), (0.022, 0.036, 0.036), (0.082, 0.036, 0.028))):
        f.tube("fringe", "hair_light" if k % 2 else "hair", [(x * 0.62, 0.176, 0.072), (x * 0.92, 0.132, 0.140), (x, 0.080, 0.160 - abs(x) * 0.28), (x * 1.04, low, 0.160 - abs(x) * 0.28)], [(w * 0.7, 0.014), (w, 0.016), (w, 0.015), (w * 0.90, 0.010)], n=4, hint=(0, 0.3, 1), turn=0.5, hide="a")
    with f.both_sides():        # long locks in front of the shoulders
        f.tube("side_lock", ["hair", "hair_light", "hair", "hair_light"], [(0.118, 0.120, 0.096), (0.150, 0.010, 0.106), (0.136, -0.120, 0.116), (0.150, -0.230, 0.130), (0.122, -0.340, 0.136)], [(0.026, 0.018), (0.034, 0.020), (0.028, 0.018), (0.030, 0.018), 0], n=5, hint=(0.6, 0, 1), hide="a")
    wisps(f, ["hair", "hair_light"], [      # combed up to the ribbon
        (100, 150, 0, 34, 60, 0.066, 1.12, "hair"), (-100, -150, 0, 34, 60, 0.066, 1.12, "hair_light"), (142, 166, -20, 26, 60, 0.066, 1.12, "hair_light"), (-142, -166, -20, 26, 60, 0.066, 1.12, "hair"), (76, 130, 40, 60, 70, 0.056, 1.12, "hair_light"), (-76, -130, 40, 60, 70, 0.056, 1.12, "hair"),
    ])
    f.tube("ribbon", "dark", [(0, 0.176, -0.082), (0, 0.206, -0.104)], [0.062, 0.060], n=8, hint=(0, 0, 1))
    root = np.array([0, 0.200, -0.100])
    for i, (paints, wide, points) in enumerate((
        (("hair_light", "hair", "hair_light", "hair", "hair_light"), 0.074, ((0.000, 0.276, -0.150), (0.010, 0.232, -0.230), (-0.020, 0.080, -0.270), (0.020, -0.110, -0.266), (-0.020, -0.330, -0.240))),
        (("hair", "hair_light", "hair", "hair_light", "hair"), 0.066, ((0.060, 0.262, -0.140), (0.100, 0.200, -0.200), (0.082, 0.040, -0.236), (0.120, -0.120, -0.226), (0.070, -0.270, -0.220))),
        (("hair", "hair_light", "hair", "hair_light", "hair"), 0.066, ((-0.060, 0.262, -0.140), (-0.100, 0.200, -0.200), (-0.120, 0.040, -0.236), (-0.074, -0.120, -0.226), (-0.110, -0.260, -0.220))))):
        f.tube("ponytail", paints, [root, *points], [0.034, wide * 0.84, wide, wide * 1.06, wide * 0.86, 0], n=6, hint=(points[0][0] * 4, 0.6, -1), hide="a")

f.run()
