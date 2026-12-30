"""Board miniature of Bram, the axe fighter: orange crest and beard, fur mantle, dark quilted coat with blue edges, broad axe."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f7bea3"), "scalp": ("Skin", "#dcb196"), "scar": ("Skin", "#d78d84"), "lip": ("Skin", "#9a5145"),
    "hair": ("Hair", "#e18945"), "hair_dark": ("Hair", "#c27029"), "hair_light": ("Hair", "#f7a363"), "brow": ("Hair", "#a86026"),
    "fur": ("Cloth", "#e0b98d"), "fur_dark": ("Cloth", "#caa37b"), "coat": ("Cloth", "#847b89"), "coat_dark": ("Cloth", "#70647c"), "trousers": ("Cloth", "#7f7384"),
    "blue": ("Cloth", "#6b8de8"), "leather": ("Cloth", "#a37c67"), "leather_dark": ("Cloth", "#8d645b"), "wood": ("Cloth", "#cb8d54"), "dark": ("Cloth", "#1e1a22"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#68a2dd"),
    "steel": ("Metal", "#b8b4be"), "edge": ("Metal", "#ececf3"), "gold": ("Metal", "#f4c25f"),
}
f = Figure("mini_bram", MATTE, PAINTS, source="tools/mini_mesh/build_bram.py")

boots(f, "leather", "leather_dark", x=0.130, wide=0.088, long=0.112, top=0.130, shaft=(0.066, 0.070))
with f.both_sides():
    f.rings("boot_leg", "leather", [(0.118, 0.066, 0.070, 0.128, -0.004), (0.180, 0.070, 0.074, 0.126, -0.004)], n=8, hide="ab")
    f.rings("boot_cuff", "leather", [(0.166, 0.080, 0.084, 0.126, -0.002), (0.216, 0.088, 0.092, 0.125, -0.002), (0.214, 0.066, 0.070, 0.125, -0.002)], n=8, hide="a")
    f.stud("cuff_stud", "gold", (0.168, 0.192, 0.066), (0.5, 0.1, 1), 0.017, 0.014, n=6)
legs(f, "trousers", bottom=0.200, top=0.350, x=0.122, radii=(0.074, 0.086, 0.080))
quilt = lambda band, side: "blue" if band == 0 else "coat" if (band + side) % 2 else "coat_dark"
f.rings("coat", quilt, [(0.316, 0.200, 0.156), (0.336, 0.197, 0.153), (0.392, 0.174, 0.136), (0.448, 0.146, 0.118), (0.510, 0.150, 0.124), (0.575, 0.168, 0.132), (0.640, 0.160, 0.112), (0.690, 0.084, 0.070)], n=14, hide="b")
stripe(f, "blue", [(-0.012, 0.316, 0.012), (-0.010, 0.336, 0.011), (-0.004, 0.392, 0.009), (0.0, 0.448, 0.008), (0.0, 0.510, 0.008), (0.0, 0.575, 0.008), (0.0, 0.640, 0.008)], "coat", lift=0.006)
stripe(f, "blue", [(0.014, 0.316, 0.012), (0.010, 0.336, 0.011), (0.004, 0.392, 0.009)], "coat", lift=0.006)
belt(f, "leather", "gold", y=0.444, rx=0.156, rz=0.130, high=0.046)
f.rings("collar", ["coat_dark", "blue"], [(0.670, 0.090, 0.080), (0.712, 0.092, 0.084, 0, -0.006), (0.728, 0.096, 0.088, 0, -0.006)], n=10, hide="ab")
# fur mantle: a shell with two rows of pointed tufts, open in front
f.rings("fur_shell", ["fur_dark", "fur", "fur_dark"], [(0.570, 0.206, 0.136, 0, -0.030), (0.634, 0.196, 0.126, 0, -0.026), (0.690, 0.140, 0.100, 0, -0.014), (0.712, 0.092, 0.080, 0, -0.008)], n=12, fold=[0.05, 0.03, 0.02, 0], hide="ab")
for row, (y, r, drop, count, first) in enumerate(((0.640, 0.0, 0.082, 13, 24), (0.692, -0.050, 0.070, 11, 38))):
    for i in range(count):
        a = np.radians(first + (360 - 2 * first) * i / (count - 1))
        s, c = np.sin(a), np.cos(a)
        top = np.array([s * (0.150 + r), y + 0.030, c * (0.104 + r * 0.5) - 0.024])
        mid = np.array([s * (0.212 + r), y - 0.020, c * (0.142 + r * 0.5) - 0.030])
        low = mid + (s * 0.022, -drop - 0.040 * max(0.0, -c) ** 3 * (row == 0), c * 0.018)
        lock(f, "fur" if (i + row) % 2 else "fur_dark", [top, mid, low], [0.034, 0.052, 0], 0.55, out=(s, 0.6, c), name="fur")

def sleeve(elbow, hand, side, axis, out):
    elbow, hand, shoulder = np.array(elbow), np.array(hand), np.array([side * 0.166, 0.600, 0.0])
    d, u = hand - elbow, elbow - shoulder
    arm(f, "coat", [shoulder, elbow, elbow + d * 0.40], [0.062, 0.068, 0.058])
    f.tube("band", "blue", [shoulder + u * 0.42, shoulder + u * 0.58], [0.072, 0.074], n=8)
    f.tube("bracer", ["leather", "leather_dark", "leather"], [elbow + d * t for t in (0.26, 0.38, 0.62, 0.76)], [0.070, 0.066, 0.064, 0.068], n=8)
    f.stud("bracer_stud", "gold", elbow + d * 0.50 + (side * 0.052, 0.0, 0.040), (side, 0, 0.7), 0.014, 0.014, n=5)
    fist(f, "leather", hand, axis, side, 1.36, out)
hand = np.array([-0.276, 0.500, 0.138])
sleeve((-0.264, 0.486, -0.006), hand, -1, (0, 1, 0), (-0.2, 0, 1))
with f.at(hand, aimed((0.02, 1, 0.0), (0.2, 0, 1))):
    f.tube("shaft", ["leather_dark", "wood", "leather_dark", "wood"], [(0, -0.250, 0), (0, -0.170, 0), (0, 0.090, 0), (0, 0.116, 0), (0, 0.360, 0)], [0.021, 0.023, 0.023, 0.023, 0.022], n=6)
    f.tube("axe_eye", "steel", [(0, 0.210, 0), (0, 0.326, 0)], [0.036, 0.036], n=6)
    f.loft("axe", ["steel", "edge"], [[np.array(p) for p in ((x, hi, 0.0), (x, (hi + lo) / 2, t), (x, lo, 0.0), (x, (hi + lo) / 2, -t))] for x, hi, lo, t in ((-0.020, 0.316, 0.222, 0.028), (-0.076, 0.350, 0.166, 0.022), (-0.124, 0.418, 0.092, 0.002))])
sleeve((0.270, 0.470, -0.006), (0.296, 0.356, 0.050), 1, (0, 0.3, 1), (0.3, -1, 0.2))

with f.at((0.0, 0.872, 0.014), turned(x=-9), 0.98):
    bald_head(f, "skin")
    f.stud("nose", "skin", (0, -0.042, 0.133), (0, 0.10, 1), 0.020, 0.024, n=4)
    plain_face(f, "iris", "brow", slant=0.12, frown=0.012, open=0.019, wide=0.030, thick=0.019)
    f.decal("scar", "scar", [(0.040, 0.080), (0.049, 0.082), (0.098, -0.062), (0.092, -0.066)], "head", 0.0100)
    f.loft("scalp", "scalp", [skull_ring(y, w, zf, zb, 0.004, True) for y, w, zf, zb in ((-0.060, 0.128, 0.137, 0.108), (0.045, 0.149, 0.137, 0.142), (0.120, 0.128, 0.114, 0.122))], "ab")
    # beard and moustache around a broad grin
    ring = lambda y, w, zf, zb: [np.array([x * w, y, z]) for x, z in ((0.42, zf), (0.86, zf * 0.72 + zb * 0.28), (1.0, zb), (0.6, zb - 0.030), (-0.6, zb - 0.030), (-1.0, zb), (-0.86, zf * 0.72 + zb * 0.28), (-0.42, zf))]
    f.loft("beard", lambda band, side: "hair" if side % 2 else "hair_dark", [ring(-0.104, 0.124, 0.142, 0.060), ring(-0.150, 0.118, 0.156, 0.050), ring(-0.204, 0.076, 0.146, 0.064), ring(-0.250, 0.022, 0.122, 0.096)])
    with f.both_sides():
        lock(f, "hair", [(0.134, 0.012, 0.050), (0.132, -0.060, 0.084), (0.092, -0.130, 0.124)], [0.018, 0.034, 0.010], 0.6, name="sideburn")
        lock(f, "hair_light", [(0.092, -0.096, 0.112), (0.090, -0.166, 0.122), (0.056, -0.238, 0.130)], [0.020, 0.036, 0], 0.6, name="beard_lock")
        lock(f, "hair_light", [(0.002, -0.066, 0.146), (0.042, -0.070, 0.150), (0.092, -0.056, 0.124)], [0.012, 0.018, 0], 0.7, out=(0, 0.3, 1), name="moustache")
    lock(f, "hair_light", [(0, -0.128, 0.150), (0, -0.190, 0.164), (0, -0.264, 0.136)], [0.024, 0.044, 0], 0.6, name="beard_lock")
    f.plate("mouth", "lip", [(-0.056, 0.010), (-0.040, -0.024), (0.040, -0.024), (0.056, 0.010)], (0, -0.090, 0.140), (1, 0, 0), (0, 1, 0), 0.008)
    f.plate("teeth", "white", [(-0.048, 0.006), (-0.036, -0.018), (0.036, -0.018), (0.048, 0.006)], (0, -0.090, 0.146), (1, 0, 0), (0, 1, 0), 0.006)
    # crest swept back
    f.loft("hair", "hair_dark", [skull_ring(y, w, zf, zb, 0.010) for y, w, zf, zb in ((0.096, 0.112, 0.122, 0.132), (0.150, 0.088, 0.080, 0.110), (0.196, 0.040, 0.040, 0.060))], "a")
    for x0, x1, high, back, paint in ((-0.092, -0.176, 0.190, -0.040, "hair_dark"), (-0.060, -0.128, 0.236, -0.090, "hair"), (-0.020, -0.052, 0.252, -0.130, "hair_light"), (0.024, 0.036, 0.262, -0.100, "hair"), (0.058, 0.130, 0.236, -0.110, "hair"), (0.090, 0.182, 0.186, -0.050, "hair_dark")):
        lock(f, paint, [(x0 * 0.9, 0.076, 0.126), (x0 * 1.10, 0.160, 0.158 - abs(x0) * 0.4), ((x0 + x1) / 2, high, 0.050), (x1, high - 0.004, back)], [0.018, 0.046, 0.046, 0], 0.62, out=(x0 * 3, 0.8, 0.6), name="crest")
    for x0, x1, high, paint in ((-0.060, -0.080, 0.190, "hair_dark"), (0.0, 0.0, 0.214, "hair"), (0.060, 0.080, 0.190, "hair_dark"), (-0.030, -0.030, 0.150, "hair"), (0.034, 0.030, 0.150, "hair_light")):
        lock(f, paint, [(x0, high, 0.010), (x0 * 1.1, high + 0.010, -0.080), (x1, high - 0.050, -0.170), (x1 * 1.1, high - 0.100, -0.212)], [0.030, 0.046, 0.040, 0], 0.62, out=(0, 0.8, -0.6), name="crest")

f.run()
