"""Board miniature of Corvin, the rogue: patched rust-coloured hood with lockpicks, black hair, teal scarf, two curved daggers."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f9bc97"), "lip": ("Skin", "#91604d"),
    "hair": ("Hair", "#5a6178"), "hair_dark": ("Hair", "#340f5f"), "hair_light": ("Hair", "#b4a3a3"),
    "rust": ("Cloth", "#cc715f"), "rust_dark": ("Cloth", "#c26855"), "rust_deep": ("Cloth", "#a73445"), "patch": ("Cloth", "#e7af83"), "thread": ("Cloth", "#f4ce9d"),
    "teal": ("Cloth", "#30979e"), "teal_dark": ("Cloth", "#23888f"),
    "leather": ("Cloth", "#a78685"), "leather_dark": ("Cloth", "#937676"), "trousers": ("Cloth", "#7f6a78"), "dark": ("Cloth", "#1f1a20"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#84b977"),
    "gold": ("Metal", "#eeb665"), "steel": ("Metal", "#e4d7d8"), "steel_dark": ("Metal", "#c0bcc0"),
}
f = Figure("mini_rogue", MATTE, PAINTS, source="tools/mini_mesh/build_corvin.py")

feet(f, "leather", "leather_dark", x=0.122, z=0.026, long=0.098, wide=0.080, top=0.096, shaft=(0.054, 0.058))
legs(f, "trousers", bottom=0.140, top=0.400, x=0.108, radii=(0.052, 0.070, 0.074))
with f.both_sides():
    f.rings("boot_leg", "leather_dark", [(0.080, 0.052, 0.056, 0.114, -0.002), (0.112, 0.052, 0.056, 0.112, -0.002)], n=8, hide="ab")
    f.rings("boot_cuff", "leather", [(0.104, 0.068, 0.072, 0.112, -0.002), (0.158, 0.070, 0.074, 0.110, -0.002)], n=8)
    f.stud("cuff_stud", "gold", (0.112, 0.132, 0.066), (0, 0.1, 1), 0.015, 0.014, n=6)
    f.rings("thigh_strap", "leather", [(0.222, 0.072, 0.078, 0.104, 0.0), (0.246, 0.074, 0.080, 0.100, 0.0)], n=8)
f.plate("thigh_buckle", "gold", [(-0.020, -0.018), (0.020, -0.018), (0.020, 0.018), (-0.020, 0.018)], (-0.100, 0.234, 0.072), (1, 0, 0), (0, 1, 0), 0.016)
f.box("pouch", "leather", (0.140, 0.262, 0.070), (0.036, 0.038, 0.026))
f.plate("pouch_flap", "leather_dark", [(-0.040, 0.0), (0, -0.030), (0.040, 0.0), (0.040, 0.026), (-0.040, 0.026)], (0.140, 0.282, 0.094), (1, 0, 0), (0, 1, 0), 0.012)
f.stud("pouch_stud", "gold", (0.140, 0.268, 0.104), (0, 0, 1), 0.012, 0.012, n=5)

# leather coat
drape(f, "coat", lambda band, side: "gold" if band == 0 else "leather" if side % 2 else "leather_dark", [
    (0.330, 0.318, 0.258, 0.158, 0.106, 0.128), (0.346, 0.334, 0.276, 0.156, 0.105, 0.126), (0.440, 0.440, 0.440, 0.120, 0.096, 0.096),
    (0.500, 0.500, 0.500, 0.118, 0.098, 0.096), (0.590, 0.590, 0.590, 0.130, 0.098, 0.090), (0.636, 0.636, 0.636, 0.104, 0.080, 0.076), (0.668, 0.668, 0.668, 0.056, 0.052, 0.050),
], hide="b")
for name, paint, lift, points in (
    ("flap", "gold", 0.0, [(-0.128, 0.452), (-0.020, 0.452), (-0.080, 0.268), (-0.158, 0.300)]),
    ("flap", "leather", 0.006, [(-0.124, 0.452), (-0.036, 0.452), (-0.086, 0.290), (-0.150, 0.314)]),
    ("flap", "gold", 0.0, [(0.040, 0.452), (0.128, 0.452), (0.158, 0.330), (0.070, 0.322)]),
    ("flap", "leather", 0.006, [(0.056, 0.452), (0.124, 0.452), (0.150, 0.344), (0.080, 0.338)]),
):
    f.plate(name, paint, points, (0, 0, 0.100 + lift), (1, 0, 0), (0, 1, 0), 0.012)
belt(f, "leather", y=0.458, rx=0.128, rz=0.106, high=0.040)
for paint, half, z in (("gold", 0.036, 0.100), ("leather_dark", 0.020, 0.112)):
    f.plate("buckle", paint, [(-half, -half * 0.9), (half, -half * 0.9), (half, half * 0.9), (-half, half * 0.9)], (0.006, 0.458, z), (1, 0, 0), (0, 1, 0), 0.016)
f.stud("belt_stud", "gold", (-0.062, 0.452, 0.098), (-0.4, 0, 1), 0.012, 0.012, n=5)

# arms with padded bracers, and a curved dagger in each fist
with f.both_sides():
    arm(f, "leather_dark", [(0.110, 0.622, 0.0), (0.188, 0.530, -0.004), (0.216, 0.480, 0.004)], [0.050, 0.060, 0.050])
    f.tube("bracer", ["gold", "leather", "leather", "leather_dark", "leather", "leather"], [
        (0.196, 0.516, -0.002), (0.200, 0.502, 0.0), (0.207, 0.484, 0.002), (0.216, 0.456, 0.008), (0.218, 0.450, 0.010), (0.222, 0.430, 0.016), (0.226, 0.400, 0.028),
    ], [0.064, 0.065, 0.062, 0.062, 0.054, 0.060, 0.050], n=7, hint=(0, 0.2, 1))
    f.stud("bracer_stud", "gold", (0.216, 0.478, 0.060), (0.1, 0, 1), 0.012, 0.012, n=5)
    f.stud("bracer_stud", "gold", (0.224, 0.432, 0.068), (0.1, 0, 1), 0.012, 0.012, n=5)
    grip, down = np.array([0.232, 0.362, 0.066]), unit((0.30, -1, 0.42))
    fist(f, "leather", grip, down, 1, 1.12, out=(0.3, 0.3, 1))
    with f.at(grip, aimed(down, (1, 0.3, 0.2))):
        f.tube("grip", "leather_dark", [(0, -0.062, 0), (0, 0.040, 0)], [0.016, 0.014], n=5, hide="b")
        f.rings("guard", "gold", [(0.040, 0.034, 0.040), (0.050, 0.044, 0.054), (0.064, 0.036, 0.042)], n=8)
        curved_blade(f, "steel", "steel_dark", [(0.060, 0.0, 0.026, 0.010), (0.120, 0.012, 0.032, 0.012), (0.180, 0.008, 0.026, 0.010), (0.262, -0.040, 0.0, 0.0)])

# short mantle with a torn edge, teal scarf
drape(f, "mantle", lambda band, side: "rust" if side % 2 else "rust_dark", [
    (0.560, 0.482, 0.425, 0.292, 0.150, 0.225), (0.612, 0.592, 0.560, 0.222, 0.126, 0.160), (0.668, 0.660, 0.660, 0.110, 0.080, 0.092), (0.700, 0.700, 0.700, 0.070, 0.060, 0.066),
], n=14, zigzag=0.022)
f.stud("mantle_stud", "gold", (-0.110, 0.622, 0.112), (-0.4, 0.4, 1), 0.017, 0.015)
f.stud("mantle_stud", "gold", (0.110, 0.622, 0.112), (0.4, 0.4, 1), 0.017, 0.015)
drape(f, "scarf", ["teal_dark", "teal", "teal", "teal_dark"], [
    (0.548, 0.656, 0.660, 0.130, 0.138, 0.090), (0.580, 0.672, 0.676, 0.142, 0.160, 0.100), (0.640, 0.704, 0.700, 0.138, 0.150, 0.100), (0.682, 0.722, 0.716, 0.114, 0.120, 0.090), (0.676, 0.710, 0.708, 0.080, 0.084, 0.066),
], n=10)
f.plate("scarf_end", "teal", [(-0.030, 0.0), (0.030, 0.006), (0.004, -0.050), (-0.040, -0.092)], (-0.002, 0.580, 0.140), (1, 0, 0), (0, 1, -0.05), 0.014)

HEAD_AT = f.at((0.0, 0.838, 0.016), turned(x=-13), 1.02)
with HEAD_AT:
    head(f, ears=False)
    f.gem("ear", "skin", (0.146, -0.022, 0.030), (0.35, 1, -0.2), 0.020, 0.074, n=4)
    plain_face(f, "iris", "hair_dark", slant=0.16, frown=0.008, open=0.024)
    f.decal("mouth", "lip", [(-0.026, -0.093), (0.010, -0.098), (0.036, -0.084), (0.040, -0.076), (0.010, -0.090), (-0.026, -0.087)], "head", 0.003)
    f.decal("shaved", "hair_light", [(0.092, 0.006), (0.132, 0.000), (0.132, 0.036), (0.092, 0.036)], "head", 0.003)
    f.decal("shaved", "hair_light", [(0.092, 0.041), (0.128, 0.041), (0.118, 0.074), (0.092, 0.074)], "head", 0.003)
    # hood: open in front, wide over the shoulders, slipped back from the right temple
    def ring(y, wide, front, back, inner, shift=0.0):
        half = [(0.60 * wide, inner), (0.97 * wide, front), (wide * 1.02, -0.030), (0.74 * wide, -0.74 * back), (0.28 * wide, -back)]
        return [np.array([x + shift, y, z]) for x, z in half] + [np.array([-x + shift, y, z]) for x, z in half[::-1]]
    f.loft("hood", lambda band, side: "rust_deep" if side == 9 and band < 3 or band == 0 else "patch" if band == 4 and side in (1, 2, 3) else "rust", [
        ring(-0.206, 0.158, 0.050, 0.130, 0.000), ring(-0.130, 0.214, 0.092, 0.180, 0.010), ring(-0.020, 0.196, 0.104, 0.196, 0.030, 0.008), ring(0.080, 0.182, 0.108, 0.206, 0.060, 0.018),
        ring(0.160, 0.146, 0.080, 0.190, 0.074, 0.030), ring(0.216, 0.066, 0.020, 0.130, 0.030, 0.034),
    ])
    f.tube("hood_tip", ["rust", "rust_dark", "rust"], [(0.010, 0.120, -0.120), (0.010, 0.080, -0.200), (0.014, 0.010, -0.250), (0.018, -0.070, -0.262)], [(0.120, 0.100), (0.088, 0.070), (0.044, 0.036), 0], n=6, hide="a")
    # stitches along the patch, lockpicks behind a strap
    for p, out in (((0.168, 0.160, 0.030), (1, 0.6, 0.4)), ((0.166, 0.160, -0.080), (1, 0.6, -0.5)), ((0.110, 0.160, -0.160), (0.4, 0.6, -1)), ((0.060, 0.160, -0.186), (0, 0.6, -1))):
        f.tube("stitch", "thread", [np.array(p) - (0, 0.022, 0), np.array(p) + (0, 0.020, 0) - unit(out) * 0.006], [0.007, 0.007], n=4, hint=out)
    for y in (-0.10, -0.075, -0.05):
        f.stud("stitch", "thread", (0.200, y, 0.088), (1, 0, 0.9), 0.012, 0.010, n=4)
    band = [np.array(p) for p in ((0.074, 0.112, 0.140), (0.134, 0.086, 0.128), (0.192, 0.052, 0.090))]
    f.tube("hatband", "leather_dark", band, [(0.012, 0.028)] * 3, n=4, hint=(0.2, 1, 0), turn=0.5)
    for p, x in ((band[0] * 0.75 + band[1] * 0.25, 0.0), (band[1] * 0.35 + band[2] * 0.65, 0.0)):
        f.stud("band_stud", "gold", p + (0.006, 0, 0.010), (0.4, 0.1, 1), 0.014, 0.014, n=5)
    for t in (0.25, 0.55, 0.85):
        p = band[0] + (band[2] - band[0]) * t + (0.004, 0.010, 0.012)
        f.tube("pick", "steel", [p, p + (0.006, 0.066, -0.004), p + (0.024, 0.076, 0.0)], [0.008, 0.007, 0.007], n=4)
    strands(f, ["hair", "hair_dark"], [
        (16, 30, 16, 0.052, 0.02), (4, 8, -4, 0.050, 0.00), (-14, -14, 6, 0.056, 0.10), (-30, -36, -8, 0.056, 0.16), (-48, -58, -24, 0.056, 0.26), (-62, -80, -14, 0.058, 0.34), (-70, -92, 12, 0.056, 0.42),
        (-60, -84, 36, 0.056, 0.34), (-40, -60, 24, 0.058, 0.16),
    ], size=(0.186, 0.216, 0.172), centre=(-0.012, -0.006, 0.0), start=70)
    lock(f, "hair_light", [(-0.052, 0.176, 0.132), (-0.080, 0.142, 0.168), (-0.090, 0.104, 0.186)], [0.016, 0.030, 0], 0.3, out=(-0.2, 0.4, 1), name="shine")
    lock(f, "hair_light", [(-0.094, 0.166, 0.118), (-0.116, 0.136, 0.144), (-0.126, 0.108, 0.158)], [0.012, 0.022, 0], 0.3, out=(-0.4, 0.4, 1), name="shine")

f.run()
