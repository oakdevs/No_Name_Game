"""Board miniature of Dolgrim, the siege engineer: soot-black forked beard with copper clips, flat cap with a lens, riveted coat, giant crank crossbow."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#e3b69a"), "skin_dark": ("Skin", "#d29d89"), "lip": ("Skin", "#b08477"),
    "beard": ("Hair", "#696b75"), "beard_light": ("Hair", "#9d9598"), "beard_dark": ("Hair", "#4d295d"), "hair": ("Hair", "#afa6ab"),
    "coat": ("Cloth", "#978f97"), "coat_dark": ("Cloth", "#7c767f"), "hem": ("Cloth", "#b4a9a1"), "cap": ("Cloth", "#999876"), "cap_dark": ("Cloth", "#969173"),
    "leather": ("Cloth", "#ac826c"), "glove": ("Cloth", "#9e7b75"), "boot": ("Cloth", "#987a70"), "sole": ("Cloth", "#866d75"), "wood": ("Cloth", "#b88660"), "string": ("Cloth", "#dcbd94"),
    "dark": ("Cloth", "#1c1618"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#a3784d"),
    "iron": ("Metal", "#b2aaae"), "iron_dark": ("Metal", "#ada7b1"), "gold": ("Metal", "#ebbc7c"), "copper": ("Metal", "#e49f79"), "lens": ("Metal", "#c5cad3"), "steel": ("Metal", "#cec6cb"),
}
f = Figure("mini_siege_engineer", MATTE, PAINTS, source="tools/mini_mesh/build_dolgrim.py")

feet(f, "boot", "sole", x=0.146, z=0.024, long=0.128, wide=0.108, top=0.116, shaft=(0.074, 0.080))
with f.both_sides():
    f.rings("leg", "leather", [(0.090, 0.072, 0.078, 0.140, -0.004), (0.200, 0.084, 0.090, 0.124, 0.0)], n=8, hide="ab")
drape(f, "coat", lambda band, side: "hem" if band == 0 else "coat" if side % 2 else "coat_dark", [
    (0.166, 0.166, 0.166, 0.262, 0.196, 0.206), (0.196, 0.196, 0.196, 0.254, 0.190, 0.200), (0.400, 0.400, 0.400, 0.202, 0.164, 0.164), (0.520, 0.520, 0.520, 0.206, 0.156, 0.156), (0.590, 0.590, 0.590, 0.170, 0.120, 0.130), (0.640, 0.640, 0.640, 0.090, 0.080, 0.090),
], n=14, hide="b")
f.plate("front", "hem", [(-0.078, -0.226), (0.078, -0.226), (0.030, 0.0), (-0.030, 0.0)], (0, 0.396, 0.160), (1, 0, 0), (0, 1, -0.16), 0.010)
f.plate("front", "coat_dark", [(-0.050, -0.224), (0.050, -0.224), (0.018, 0.0), (-0.018, 0.0)], (0, 0.396, 0.164), (1, 0, 0), (0, 1, -0.16), 0.010)
for y, z in ((0.390, 0.176), (0.318, 0.186), (0.240, 0.200)):
    f.plate("clasp", "iron", [(-0.050, -0.016), (0.050, -0.016), (0.050, 0.016), (-0.050, 0.016)], (0, y, z), (1, 0, 0), (0, 1, -0.1), 0.012)
    for x in (-0.034, 0.034):
        f.stud("rivet", "steel", (x, y, z + 0.010), (0, 0, 1), 0.012, 0.010, n=5)
for a in (30, 52, 128, 150, 205, 232, 308, 335):
    c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
    f.stud("rivet", "iron", (0.247 * c, 0.232, (0.186 if s > 0 else 0.194) * s), (c, 0.1, s), 0.018, 0.016, n=5)
f.rings("belt", "leather", [(0.392, 0.212, 0.172), (0.430, 0.212, 0.170)], n=14)
f.rings("collar", ["coat_dark", "iron"], [(0.590, 0.150, 0.112, 0, -0.016), (0.664, 0.172, 0.130, 0, -0.034), (0.682, 0.176, 0.134, 0, -0.036)], n=10, hide="ab")

def limb(side, points):
    shoulder, elbow, wrist, hand = (np.asarray(p, float) for p in points)
    arm(f, "coat", [shoulder, elbow, wrist], [0.078, 0.076, 0.062], n=8)
    d = unit(wrist - elbow)
    f.tube("cuff", ["coat", "iron"], [wrist - d * 0.040, wrist + d * 0.024, wrist + d * 0.042], [0.082, 0.094, 0.096], n=8, hint=(0, 0.2, 1))
    f.stud("rivet", "steel", wrist + (side * 0.030, 0.0, 0.084), (side * 0.3, 0, 1), 0.015, 0.014, n=5)
    f.tube("glove", "glove", [wrist, hand], [0.060, 0.052], n=7)
    pauldron(f, "coat", "iron", side, at=(0.200, 0.560, 0.0), size=1.16, lames=0)
    f.stud("rivet", "steel", (side * 0.226, 0.574, 0.096), (side * 0.3, 0.2, 1), 0.017, 0.016, n=5)
limb(-1, [(-0.170, 0.570, 0.0), (-0.272, 0.450, 0.0), (-0.290, 0.360, 0.024), (-0.292, 0.300, 0.044)])
fist(f, "glove", (-0.292, 0.276, 0.056), (0, 0.4, 1), -1, 1.55, out=(-0.2, -1, 0.4))
grip = np.array([0.236, 0.392, 0.222])
limb(1, [(0.170, 0.570, 0.0), (0.290, 0.440, 0.020), (0.282, 0.394, 0.110), (0.268, 0.392, 0.180)])

# crank crossbow over the left shoulder, stock in the fist
up = unit((0.02, 0.86, -0.56))
fist(f, "glove", grip, up, 1, 1.50, out=(0.1, 0.3, 1))
with f.at(grip, aimed(up, (0.0, 0.5, 1))):
    f.loft("stock", "wood", [[np.array([x, y, z]) for x, z in ((w, t), (-w, t), (-w, -t), (w, -t))] for y, w, t in ((-0.130, 0.020, 0.034), (-0.070, 0.019, 0.026), (0.060, 0.022, 0.026), (0.200, 0.028, 0.032), (0.600, 0.026, 0.030))])
    f.box("stock_cap", "gold", (0, 0.606, 0), (0.034, 0.016, 0.038))
    f.box("lath_block", "iron", (0, 0.500, 0.004), (0.044, 0.034, 0.044))
    for sx in (-1, 1):
        f.tube("lath", ["iron", "iron_dark", "iron"], [(0, 0.516, 0.010), (sx * 0.080, 0.520, 0.010), (sx * 0.138, 0.474, 0.010), (sx * 0.158, 0.400, 0.010)], [(0.017, 0.024), (0.018, 0.024), (0.016, 0.020), (0.014, 0.017)], n=4, hint=(0, 0, 1))
        f.tube("bowstring", "string", [(sx * 0.154, 0.406, 0.018), (0, 0.376, 0.036)], [0.008, 0.008], n=4, hide="ab")
    f.tube("bolt", ["wood", "steel"], [(0, 0.330, 0.044), (0, 0.610, 0.044), (0, 0.614, 0.044)], [0.010, 0.010, 0.024], n=4, hide="a")
    f.tube("bolt_head", "steel", [(0, 0.612, 0.044), (0, 0.680, 0.044)], [0.025, 0], n=4)
    # windlass with a toothed wheel and a crank handle
    f.tube("drum", "string", [(0.020, 0.260, 0.0), (0.062, 0.260, 0.0)], [0.030, 0.030], n=7, hide="ab")
    wheel = [np.array([0.0, np.cos(a) * r, np.sin(a) * r]) for a, r in ((2 * np.pi * k / 16, 0.066 if k % 2 else 0.052) for k in range(16))]
    f.loft("cogwheel", "iron", [[p + (x, 0.260, 0) for p in wheel] for x in (0.056, 0.078)], "a")
    f.tube("crank", "iron_dark", [(0.080, 0.260, 0.0), (0.092, 0.260, 0.0)], [0.026, 0.020], n=6, hide="a")
    f.tube("crank", "iron_dark", [(0.090, 0.268, 0.0), (0.096, 0.180, 0.030)], [0.014, 0.013], n=4)
    f.tube("crank_grip", "wood", [(0.092, 0.182, 0.030), (0.120, 0.182, 0.030)], [0.020, 0.022], n=6)

# quiver with bolts and a measuring rod behind the right shoulder
with f.at((-0.196, 0.470, -0.130), turned(x=-10, z=16)):
    f.rings("quiver", ["leather", "glove", "leather"], [(-0.100, 0.046, 0.042), (0.120, 0.062, 0.056), (0.126, 0.070, 0.064), (0.156, 0.070, 0.064)], n=8)
    for x, z, y in ((-0.036, 0.018, 0.246), (0.006, 0.028, 0.262), (-0.014, -0.024, 0.270)):
        f.tube("bolts", "wood", [(x, 0.150, z), (x, y, z)], [0.010, 0.010], n=4, hide="ab")
        f.tube("bolts", "steel", [(x, y - 0.006, z), (x, y + 0.022, z), (x, y + 0.074, z)], [0.008, 0.024, 0], n=4)
    f.box("ruler", "string", (0.048, 0.250, -0.006), (0.022, 0.190, 0.009))
    f.box("ruler_cap", "gold", (0.048, 0.436, -0.006), (0.026, 0.014, 0.013))
    for y in (0.24, 0.29, 0.34, 0.39):
        f.plate("mark", "wood", [(-0.018, -0.004), (0.004, -0.004), (0.004, 0.004), (-0.018, 0.004)], (0.050, y, 0.003), (1, 0, 0), (0, 1, 0), 0.003)

with f.at((0.0, 0.770, 0.030), turned(x=-16), 1.06):
    head(f, ears=False)
    with f.both_sides():
        f.gem("ear", "skin", (0.156, -0.030, 0.010), (0.3, 1, -0.2), 0.032, 0.100, n=5)
        lock(f, "beard_dark", [(0.012, 0.018, 0.142), (0.060, 0.038, 0.150), (0.114, 0.044, 0.124)], [0.014, 0.022, 0], 0.6, out=(0, 0, 1), name="brow_tuft")
        for az, el in ((112, -8), (138, -14), (164, -18)):
            a, e = np.radians((az, el))
            d = np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)])
            lock(f, "hair", [d * 0.130 + (0, 0.070, 0), d * 0.186 + (0, 0.010, 0), d * 0.214 - (0, 0.064, 0)], [0.050, 0.054, 0], 0.5, name="hair_tuft")
    f.gem("nose", "skin", (0, -0.034, 0.172), (0, 1, 0.12), 0.043, 0.092, n=7, waist=0.36)
    plain_face(f, "iris", "beard_dark", slant=0.10, frown=0.010, open=0.018, wide=0.030, x=0.058, thick=0.018)
    f.loft("hair", "hair", [skull_ring(-0.080, 0.128, 0.130, 0.100, 0.014, True), skull_ring(0.010, 0.146, 0.137, 0.134, 0.016, True), skull_ring(0.080, 0.140, 0.132, 0.136, 0.012, True)])
    # beard: full under the cheeks, forked, with copper clips
    f.decal("lower_lip", "lip", [(-0.026, -0.090), (0.026, -0.090), (0.034, -0.076), (-0.034, -0.076)], "head", 0.006)
    ring = lambda y, w, zf, zb: [np.array([x * w, y, z]) for x, z in ((0.42, zf), (0.86, zf * 0.72 + zb * 0.28), (1.0, zb), (0.6, zb - 0.030), (-0.6, zb - 0.030), (-1.0, zb), (-0.86, zf * 0.72 + zb * 0.28), (-0.42, zf))]
    f.loft("beard", lambda band, side: "beard_light" if side in (0, 6) and band == 1 else "beard" if side % 2 else "beard_dark", [
        ring(-0.076, 0.156, 0.140, 0.020), ring(-0.120, 0.172, 0.174, 0.030), ring(-0.176, 0.160, 0.186, 0.050), ring(-0.226, 0.120, 0.170, 0.070),
    ])
    with f.both_sides():
        lock(f, "beard", [(0.004, -0.062, 0.156), (0.050, -0.072, 0.174), (0.106, -0.092, 0.160), (0.150, -0.150, 0.116)], [0.018, 0.028, 0.026, 0], 0.7, out=(0, 0.3, 1), n=5, name="moustache")
        lock(f, "beard", [(0.128, 0.004, 0.080), (0.158, -0.050, 0.080), (0.176, -0.120, 0.070)], [0.022, 0.030, 0], 0.6, name="sideburn")
        f.tube("fork", ["beard", "beard_light", "beard", "copper", "copper", "beard_dark", "beard", "beard"], [
            (0.052, -0.130, 0.140), (0.064, -0.190, 0.176), (0.068, -0.236, 0.182), (0.070, -0.276, 0.174), (0.070, -0.296, 0.172), (0.070, -0.324, 0.170), (0.070, -0.330, 0.170), (0.072, -0.372, 0.172), (0.072, -0.462, 0.160),
        ], [0.050, 0.068, 0.060, 0.038, 0.040, 0.040, 0.030, 0.042, 0], n=7, hint=(0, 0, 1), hide="a")
        f.stud("clip_stud", "gold", (0.070, -0.302, 0.208), (0, 0, 1), 0.013, 0.012, n=5)
    # flat cap with a peak, band and swivel lens
    f.loft("cap_band", "leather", [skull_ring(0.056, 0.146, 0.138, 0.142, 0.012), skull_ring(0.094, 0.146, 0.136, 0.142, 0.016)])
    f.rings("cap", lambda band, side: "cap" if (side + band) % 3 else "cap_dark", [(0.086, 0.160, 0.150, 0, -0.004), (0.114, 0.186, 0.176, -0.008, -0.030), (0.158, 0.190, 0.178, -0.016, -0.040), (0.206, 0.124, 0.120, -0.020, -0.034), (0.220, 0.0, 0.0, -0.020, -0.024)], n=11, hide="a")
    f.loft("peak", ["cap_dark", "cap"], [[np.array(p) for p in shape] for shape in (
        ((-0.142, 0.054, 0.060), (-0.060, 0.056, 0.130), (0.060, 0.056, 0.130), (0.142, 0.054, 0.060)), ((-0.150, 0.050, 0.104), (-0.070, 0.052, 0.190), (0.070, 0.052, 0.190), (0.150, 0.050, 0.104)), ((-0.142, 0.072, 0.070), (-0.060, 0.080, 0.146), (0.060, 0.080, 0.146), (0.142, 0.072, 0.070)))], "b")
    f.plate("cap_tab", "gold", [(-0.026, -0.016), (0.026, -0.016), (0.026, 0.016), (-0.026, 0.016)], (-0.096, 0.080, 0.128), (1, 0, 0.7), (0, 1, 0), 0.014)
    f.plate("cap_tab", "gold", [(-0.026, -0.016), (0.026, -0.016), (0.026, 0.016), (-0.026, 0.016)], (0.096, 0.080, 0.128), (1, 0, -0.7), (0, 1, 0), 0.014)
    with f.at((0.128, 0.176, 0.154), turned(x=-8, y=22)):
        f.tube("lens_rim", "gold", [(0, 0, -0.012), (0, 0, 0.010), (0, 0, 0.016)], [0.054, 0.064, 0.058], n=10)
        f.plate("lens", "lens", oval(0, 0, 0.044, 0.044, 8), (0, 0, 0.0165), (1, 0, 0), (0, 1, 0), 0.002)
        f.plate("lens_shine", "white", [(-0.030, -0.018), (-0.020, -0.028), (0.028, 0.020), (0.018, 0.030)], (0, 0, 0.0185), (1, 0, 0), (0, 1, 0), 0.003)
        f.tube("lens_arm", "gold", [(-0.014, -0.056, 0.0), (-0.026, -0.096, -0.016)], [0.013, 0.015], n=5)

f.run()
