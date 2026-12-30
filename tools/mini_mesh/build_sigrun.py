"""Board miniature of Sigrun, the frost lancer: sky-blue ponytail, white fur, banded steel, ice lance in the right hand."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f3cfb6"), "lip": ("Skin", "#bd7d72"), "scar": ("Skin", "#c4886e"),
    "hair": ("Hair", "#9aaee4"), "hair_dark": ("Hair", "#7486c8"), "hair_light": ("Hair", "#bccaf2"),
    "steel": ("Metal", "#c6ccda"), "steel_dark": ("Metal", "#98a1b8"), "silver": ("Metal", "#f0f2f8"),
    "fur": ("Cloth", "#fbf3e4"), "fur_dark": ("Cloth", "#dfd5c6"), "white": ("Cloth", "#ffffff"),
    "royal": ("Cloth", "#4e54b4"), "royal_dark": ("Cloth", "#3a3c8c"), "navy": ("Cloth", "#454a70"), "leather": ("Cloth", "#966a4c"), "pole": ("Cloth", "#3c3c48"), "dark": ("Cloth", "#1e2234"), "iris": ("Cloth", "#5c94dc"),
}
f = Figure("mini_sigrun", {**MATTE, "Ice": (None, 0.0, 0.18, 0.0)}, {**PAINTS, "ice": ("Ice", "#8fdcff"), "ice_light": ("Ice", "#e2f8ff"), "ice_dark": ("Ice", "#58aef0")}, source="tools/mini_mesh/build_sigrun.py")

feet(f, "steel", "steel_dark", x=0.112, top=0.130, wide=0.066)
with f.both_sides():
    f.rings("greave", ["steel_dark", "steel", "steel_dark", "steel", "steel_dark"], [(0.104, 0.068, 0.072, 0.110, -0.006), (0.132, 0.058, 0.062, 0.108, -0.006), (0.206, 0.064, 0.068, 0.106, -0.004), (0.214, 0.078, 0.082, 0.106, -0.004), (0.256, 0.072, 0.076, 0.104, -0.002), (0.268, 0.056, 0.060, 0.104, -0.002)], n=8, hide="a")
    f.stud("knee", "silver", (0.108, 0.238, 0.064), (0.1, 0.25, 1), 0.036, 0.018, n=5)
    f.rings("trousers", "navy", [(0.250, 0.062, 0.066, 0.104, 0.0), (0.310, 0.082, 0.086, 0.100, 0.0), (0.400, 0.072, 0.080, 0.066, 0.0)], n=8, hide="ab")
tassets(f, "steel", "steel_dark", count=8, y=0.444, rx=0.112, rz=0.094, wide=0.048, long=0.112, flare=0.42, skip=(4,), tip=0.004)
f.rings("hips", "navy", [(0.360, 0.128, 0.110), (0.440, 0.104, 0.090)], n=10, hide="b")
tiers(f, "cuirass", ["steel", "steel_dark"], [(0.440, 0.106, 0.090), (0.484, 0.104, 0.090), (0.526, 0.108, 0.093), (0.568, 0.112, 0.096), (0.610, 0.110, 0.090), (0.650, 0.090, 0.066)], lip=0.009)
belt(f, "leather", "silver", y=0.444, rx=0.120, rz=0.104, high=0.036)
strap(f, "leather", (0.078, 0.636), (-0.072, 0.462), "cuirass", 0.018, 0.012, 6)
buckle(f, "silver", "leather", (0.022, 0.572, 0.104), (0.027, 0.025), (0.75, 0.66, 0), (-0.66, 0.75, 0))

# cape lined with fur
cape(f, lambda band, column: "fur" if band == 3 else "royal" if column % 2 else "royal_dark", [
    (0.680, 0.120, -0.080, -0.030), (0.500, 0.185, -0.140, -0.080), (0.300, 0.240, -0.190, -0.108), (0.140, 0.280, -0.232, -0.140), (0.100, 0.288, -0.242, -0.146),
], cols=6, wave=0.014)
# fur collar: a shell with spikes, thicker on her right shoulder
f.rings("fur_shell", ["fur_dark", "fur", "fur"], [(0.560, 0.176, 0.140, -0.022, -0.040), (0.610, 0.180, 0.138, -0.022, -0.036), (0.665, 0.138, 0.104, -0.014, -0.022), (0.700, 0.080, 0.074)], n=12, fold=[0.07, 0.05, 0.03, 0], hide="ab")
for i, a in enumerate((110, 135, 160, 185, 210, 232, 254, 276, 298, 322, 82, 60)):     # clockwise from her back to her right front
    s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
    right = max(0.0, -s)
    r = np.array([0.166 + 0.016 * right, 0, 0.128])
    top = np.array([s * r[0] * 0.80 - 0.018, 0.668, c * r[2] * 0.80 - 0.030])
    mid = np.array([s * (r[0] + 0.020) - 0.022, 0.600, c * (r[2] + 0.016) - 0.036])
    low = mid + (s * 0.030, -0.072 - 0.050 * right, c * 0.022)
    if a > 300 or a < 90:
        low = mid + (s * 0.020, -0.050, c * 0.014)
    lock(f, "fur" if i % 2 else "fur_dark", [top, mid, low], [0.032 + 0.010 * right, 0.046 + 0.014 * right, 0], 0.55, out=(s, 0.35, c), name="fur")
# scarf
f.rings("scarf", ["royal_dark", "royal", "royal_dark", "royal"], [(0.640, 0.084, 0.080, 0, 0.004), (0.662, 0.112, 0.108, 0, 0.010), (0.690, 0.096, 0.092, 0, 0.008), (0.704, 0.104, 0.100, 0, 0.008), (0.738, 0.078, 0.074, 0, 0.004)], n=10, hide="a")
flake = np.array([-0.070, 0.618, 0.136])
f.tube("brooch", "royal", [flake - (0, 0, 0.030), flake - (0, 0, 0.008)], [0.040, 0.040], n=8, hide="a")
for a in (0, 60, 120):
    f.gem("snowflake", "silver", flake, (np.sin(np.radians(a)), np.cos(np.radians(a)), 0.0), 0.013, 0.104, n=4)
f.stud("snowflake_heart", "ice", flake + (0, 0, 0.004), (0, 0, 1), 0.018, 0.018)

pauldron(f, "steel", "royal", 1, at=(0.128, 0.640, 0.004), size=1.0, lames=2)
f.tube("upper_guard", ["steel", "royal"], [(-0.166, 0.590, 0.006), (-0.206, 0.532, 0.010), (-0.212, 0.520, 0.012)], [0.066, 0.068, 0.066], n=8)
def forearm(elbow, wrist):
    elbow, wrist = np.asarray(elbow, float), np.asarray(wrist, float)
    d = wrist - elbow
    f.tube("vambrace", ["steel", "steel_dark", "steel", "steel_dark"], [elbow - d * 0.05, elbow + d * 0.30, elbow + d * 0.34, elbow + d * 0.80, wrist], [0.058, 0.052, 0.046, 0.044, 0.050], n=7)
# The lance changes to the right hand for the same reason as Rhaska's halberd: a clear outline on the board.
with f.swapped():
    arm(f, "navy", [(-0.110, 0.620, 0.0), (-0.214, 0.520, 0.004), (-0.228, 0.480, 0.014)], [0.048, 0.052, 0.046])
    forearm((-0.224, 0.492, 0.004), (-0.248, 0.392, 0.060))
    fist(f, "steel", (-0.254, 0.362, 0.078), (0, 0.4, 1), -1, 1.0, out=(-0.4, -1, 0.2))
    grip = np.array([0.256, 0.530, 0.140])
    arm(f, "navy", [(0.110, 0.620, 0.0), (0.214, 0.530, 0.010), (0.224, 0.515, 0.032)], [0.048, 0.050, 0.046])
    forearm((0.220, 0.525, 0.012), (0.250, 0.528, 0.110))
    fist(f, "steel", grip, (0, 1, 0), 1, 1.05, out=(0.3, 0, 1))
    with f.at((grip[0], 0, grip[2])):
        pole(f, "pole", "steel_dark", 0.0, 0.850, 0.0165)
        f.rings("socket", ["silver", "steel", "silver"], [(0.800, 0.026, 0.026), (0.818, 0.028, 0.028), (0.872, 0.026, 0.026), (0.892, 0.032, 0.032)], n=8)
        f.gem("socket_star", "silver", (0, 0.844, 0.024), (0, 1, 0), 0.010, 0.040, n=4)
        ice = [[np.array([w * np.cos(a), y, w * 0.72 * np.sin(a)]) for a in 2 * np.pi * np.arange(6) / 6] for y, w in ((0.880, 0.020), (0.955, 0.056), (1.040, 0.044), (1.205, 0.0))]
        f.loft("ice", lambda band, side: ("ice_light", "ice", "ice_dark")[(band + side) % 3], ice, "a")

with in_head(f):
    head(f)
    face(f, "iris", "hair_dark", mouth="line", slant=0.14, frown=0.010, open=0.88)
    temples(f, "hair_light", low=-0.110, wide=0.030)
    f.decal("scar", "scar", [(0.036, 0.066), (0.041, 0.068), (0.088, -0.034), (0.085, -0.037)], "head", 0.0095)
    hair_cap(f, "hair_dark", grow=0.014, puff=0.008, hairline=0.092, crown="hair")
    strands(f, ["hair", "hair_light", "hair"], [
        (-8, -34, 10, 0.058, 0.03), (-46, -64, -10, 0.054, 0.12), (-78, -84, -50, 0.040, 0.12), (12, 22, 16, 0.054, 0.03), (40, 56, 2, 0.054, 0.10), (72, 84, -50, 0.040, 0.12),
        (105, 125, 10, 0.066, -0.02), (150, 160, 14, 0.070, -0.02), (210, 200, 14, 0.070, -0.02), (255, 235, 10, 0.066, -0.02),
    ], size=(0.190, 0.212, 0.176))
    with f.both_sides():
        f.gem("earring", "silver", (0.150, -0.108, 0.070), (0, 1, 0), 0.016, 0.076, n=4)
    # high ponytail, blown to her right
    f.tube("ring", ["silver", "steel_dark"], [(-0.020, 0.176, -0.070), (-0.030, 0.206, -0.088), (-0.036, 0.220, -0.096)], [0.058, 0.058, 0.052], n=8, hint=(0, 0, 1))
    root = np.array([-0.034, 0.212, -0.092])
    for i, (bend, tip, wide) in enumerate((((-0.110, 0.292, -0.120), (-0.330, 0.150, -0.150), 0.064), ((-0.090, 0.270, -0.170), (-0.300, 0.020, -0.200), 0.072), ((-0.050, 0.268, -0.200), (-0.220, -0.110, -0.240), 0.076), ((0.010, 0.262, -0.190), (-0.090, -0.200, -0.250), 0.062), ((-0.130, 0.240, -0.120), (-0.290, -0.060, -0.130), 0.062))):
        bend, tip = np.array(bend), np.array(tip)
        points = [root, bend, bend * 0.45 + tip * 0.55 + (-0.040, 0.050, -0.020), tip]
        lock(f, ("hair", "hair_light", "hair", "hair_dark", "hair_light")[i], points, [0.034, wide, wide * 0.92, 0], 0.62, out=(-0.6, 0.5, -0.8), n=5, name="ponytail")

f.run()
