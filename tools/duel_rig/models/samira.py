"""Samira, the sun dancer: plum curls with a tail of tied tufts, golden suns, a halter top and skirt panels with golden scrolls, sabre."""
from face_drawn import drawn_face
from hair_paint import ribbons
from parts import *
from parts_dancer import RIDGE, bare_arm, clog, coins, engraved_band, halter, hang, print_on, printed_cloth, sabre, sun, tuft
from parts_finery import ball_mesh
from parts_hair import Mane
from parts_magic import open_hand
from parts_robe import bell_sleeve, collar, gown_chains, leave_away, panel
from parts_witch import chain_of
from parts_woman import lady

SKELETON = {
    "hip": (0.070, 0.550, 0.000), "knee": (0.098, 0.335, 0.008), "ankle": (0.118, 0.105, -0.012),
    "shoulder": (0.108, 0.788, -0.012), "elbow": (0.168, 0.658, -0.022), "hand": (0.240, 0.518, 0.020),
    "neck": (0, 0.882, -0.030), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": 0.14},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.500, "base": 0.110},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.600, 0.340, (0.090, 0.080), (0.200, 0.128), joints=3, bulge=0.006),
               "hairtail0": ("head", 7, [(0.000, 1.000, -0.128), (0.000, 0.800, -0.158), (0.000, 0.560, -0.160), (0.000, 0.380, -0.150)]),
               "hair1": ("head", 4, [(-0.085, 0.945, -0.030), (-0.105, 0.865, -0.030), (-0.100, 0.780, -0.020)]),
               "hair2": ("head", 4, [(0.080, 0.945, -0.040), (0.088, 0.880, -0.040), (0.080, 0.810, -0.040)])},
}
F = Fighter("samira", SKELETON, {
    "Skin": painted("samira_face.png", 0.60, 0.17, faces=4), "Hair": painted("samira_hair.png", 0.78, 0.10),
    "Cloth": painted("samira_cloth.png", 0.72, 0.06), "Pink": matte("#d62a60", 0.76, glow=0.05), "Inner": matte("#8a1048", 0.80), "Dark": matte("#520528", 0.85),
    "Gold": GOLD, "Ruby": metal("#e3115c", 0.14, 0.2, glow=0.40), "Steel": metal("#cdc8d6", 0.28), "Leather": matte("#5b2f22", 0.60),
})

# ---------------------------------------------------------------- head
from head_samira import head

head(F, F.head(scale=0.80))

# ---------------------------------------------------------------- body
MAGENTA = "#a60a43"
maps = printed_cloth(F.picture("drawn/cloth_samira.png"), F.picture("samira_cloth.png"), MAGENTA, {
    "top": (-0.095, 0.095, 0.655, 0.800, 24, 24, [[(-0.006, 0.655), (-0.030, 0.695), (-0.066, 0.700), (-0.084, 0.735), (-0.080, 0.765), (-0.054, 0.796), (-0.036, 0.794), (-0.010, 0.745), (-0.001, 0.700), (0.001, 0.700), (0.010, 0.745), (0.036, 0.794), (0.054, 0.796), (0.080, 0.765), (0.084, 0.735), (0.066, 0.700), (0.030, 0.695), (0.006, 0.655)]]),
    "panel": (-0.085, 0.085, 0.240, 0.600, 540, 24, [[(-0.0265, 0.575), (-0.0520, 0.334), (0.000, 0.2790), (0.0520, 0.334), (0.0265, 0.575)]]),
    "flap": (0.030, 0.170, 0.330, 0.560, 24, 420, [[(0.0600, 0.545), (0.0925, 0.3870), (0.160, 0.3730), (0.168, 0.392), (0.150, 0.420), (0.135, 0.470), (0.110, 0.510)]]),
}, middle=303, soles=986, metre=0.00115)
F.trunk([(0.560, 0.106, 0.092, 0.090), (0.610, 0.092, 0.082, 0.078), (0.650, 0.074, 0.069, 0.064), (0.700, 0.081, 0.078, 0.067), (0.750, 0.090, 0.083, 0.073), (0.785, 0.088, 0.073, 0.073), (0.808, 0.070, 0.054, 0.061), (0.826, 0.042, 0.036, 0.040), (0.856, 0.030, 0.026, 0.030)])
F.cuirass(0.700, 0.824, "Skin", rows=8, count=28)
halter(F, front=((0.824, 0.036), (0.812, 0.043), (0.792, 0.058), (0.772, 0.075), (0.752, 0.086)), back=((0.824, 0.036), (0.806, 0.050), (0.778, 0.064), (0.752, 0.080)), rows=7)
print_on(F, "top", maps["top"], where=lambda c: c[:, 2] > 0)
print_on(F, "top_low", maps["top"], where=lambda c: c[:, 2] > 0.012)
G = collar(F, [(0.0395, 0.0425, 0.0405, 0.8560, -0.024), (0.0410, 0.0440, 0.0415, 0.8400, -0.022), (0.0490, 0.0520, 0.0470, 0.8180, -0.019)], "Cloth", trim=("Gold", 0.0085, 0.0046), slit=2.5, count=27, deep=0.013)
F.add("collar_foot", "chest", "Gold", *sweep(G[-1] + unit((G[-1] - G[-1].mean(0)) * [1, 0, 1]) * 0.0010, RIDGE * [0.0056, 0.0056], unit((G[-1] - G[-1].mean(0)) * [1, 0, 1])))
for s in (1, -1):  # a curl on each side of the opening
    m = lambda u, v: (lambda p: p + unit((p - G.mean((0, 1))) * [1, 0, 1]) * 0.0006)(at(G, u, v))
    us = [0.035, 0.075, 0.105, 0.085, 0.060]
    p = np.array([m(u if s > 0 else 1 - u, v) for u, v in zip(us, (0.62, 0.64, 0.40, 0.22, 0.36))])
    F.add("collar_curl", "chest", "Gold", *sweep(spline(p, np.linspace(0, 1, 9)), half_round(0.0042, 0.0026, 3), unit((p.mean(0) - G.mean((0, 1))) * [1, 0, 1])))
for x, y, w, h in ((0.0, 0.7890, 0.0085, 0.0135), (0.0235, 0.8000, 0.0068, 0.0100), (-0.0235, 0.8000, 0.0068, 0.0100)):
    a = np.linspace(-1.2, 1.2, 60)
    p, nn = F.T.on(np.full(60, y), a, 0.0060)
    i = int(np.abs(p[:, 0] - x).argmin())
    F.gem("ruby", "chest", "Ruby", p[i], nn[i], v3(0, 1, 0), w, h, 0.0060, setting="Gold", setting_w=0.0040)
# Belt: two bands, the sun, coins on a chain.
F.trunk_band("belt_ground", 0.6400, 0, 360, "Dark", 0.026, 0.0040, 0.005, 24, closed=True)
for y in (0.6560, 0.6250):
    F.trunk_band("belt", y, 0, 360, "Gold", 0.0098, 0.0075, 0.006, 26, closed=True)
c = F.T.on(np.array([0.6330]), np.array([0.0]), 0.017)[0][0]
sun(F, c, v3(0, 0, 1), v3(0, 1, 0), 0.0265, [(30 * i, .058 if i % 3 == 0 else .052, .0125, 0) for i in range(12)])
for s in (1, -1):
    q = np.radians(np.linspace(20, 165, 40)) * s
    y = 0.6080 - 0.007 * np.abs(np.sin(np.linspace(0, 3 * np.pi, 40)))
    p, nn = F.T.on(y, q, 0.016)
    chain_of(F, p, r=0.0070, region="torso")
    coins(F, p, nn, (0.10, 0.32, 0.72, 0.92))

# ---------------------------------------------------------------- skirt
HEM = lambda q: 0.372 - 0.050 * np.abs(np.sin(q)) ** 2.0
for s in (1, -1):
    q = np.radians(np.linspace(24, 156, 17)) * s
    rows = []
    for v in np.linspace(0, 1, 9):
        wave = 0.007 * v * np.cos(5 * (np.abs(q) - np.pi / 2)) * np.sin(np.linspace(0, np.pi, 17))
        rows.append(np.stack([(0.093 + 0.120 * v ** 0.72 + wave) * np.sin(q), 0.606 + (HEM(q) - 0.606) * v, (0.084 + 0.062 * v ** 0.65 + wave) * np.cos(q)], -1))
    rows = np.array(rows)
    F.cloth("skirt", "gown:skirt", "Cloth", rows, 0.0055, 75, (0, 0.45, 0), ("Gold", "blr", 0.0130, 0.0056))
    nn = surface_normals(rows, (0, 0.45, 0))
    u = np.linspace(0.065, 0.935, 46)  # a fine wave above the hem
    p = np.array([at(rows, a, 0.885 + 0.016 * math.sin(i * 1.45)) for i, a in enumerate(u)])
    F.add("skirt_wave", "gown:skirt", "Gold", *sweep(p, RIDGE * [0.0026, 0.0022], np.array([at(nn, a, 0.885) for a in u]), crease=80))
print_on(F, "skirt", maps["flap"], mirror=True)
for z, nm, low in ((1, "panel", 0.262), (-1, "panel_back", 0.250)):
    ys = np.array([0.612, 0.520, 0.420, low + 0.062])
    xs = np.interp(ys, [0.32, 0.60], [0.0665, 0.0260])
    zs = np.interp(ys, [0.30, 0.45, 0.61], [0.146, 0.129, 0.088]) * (1 if z > 0 else 0.96)
    left, right = ([(x * k, y, w * z) for x, y, w in zip(xs, ys, zs)] for k in (1, -1))
    P_ = panel(F, nm, "gown:skirt", "Cloth", left, right, bulge=0.004, trim=("Gold", "blr", 0.0120, 0.0056), nu=9 if z > 0 else 5, nv=10 if z > 0 else 7, center=(0, 0.42, 0), point=0.062)
    print_on(F, nm, maps["panel"])

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    bare_arm(F, s, r=(0.0400, 0.0290, 0.0300, 0.0250))
    bell_sleeve(F, s, r=(0.0400, 0.0450, 0.0700, 0.0960), mat="Pink", inner="Inner", to=0.76, sag=0.066, cuff=("Gold", 0.0075, 0.0045), band=("Gold", 0.0060, 0.0040, 0.0400), tris=460)
    sh, el, wr = F.j("uarm_" + t), F.j("farm_" + t), F.j("hand_" + t)
    ua, fa = unit(el - sh), unit(wr - el)
    cut = sh + (el - sh) * 0.60
    parts = [p for p in F.M.parts if p["name"] == "sleeve" and p["mat"] == "Pink"]
    keep = ((parts[-1]["P"].mean(1) - cut) @ ua) > 0
    for k in ("P", "N", "uv", "col", "share"):
        if parts[-1][k] is not None:
            parts[-1][k] = parts[-1][k][keep]
    # The gathered top of the sleeve: a clean ring from below the band over the ragged edge of the cut.
    fr = unit(v3(0, 0, 1) - ua * ua[2])
    ot = np.cross(ua, fr)
    q = np.linspace(0, 2 * np.pi, 12, endpoint=False)[:, None]
    F.tube("sleeve_top", "sleeve", "Pink", np.array([sh + (el - sh) * g + (ot * np.sin(q) + fr * np.cos(q)) * r for g, r in ((0.47, 0.0385), (0.585, 0.0405), (0.67, 0.0470), (0.86, 0.0445))]), 75, side=t)
    engraved_band(F, sh + (el - sh) * 0.47, ua, 0.0425, 0.0400, region="sleeve", zigs=8, sides=20, side=t)
    engraved_band(F, el + (wr - el) * 0.84, fa, 0.0315, 0.0290, region="farm", zigs=7, sides=18, side=t)
    # Scrolls between the two borders of the sleeve.
    L, r = np.linalg.norm(wr - el) * 0.76, (0.0440, 0.0700, 0.0960)
    down = unit(v3(0, -1, 0) + fa * fa[1])
    y = np.cross(fa, down)
    a = np.linspace(0, 2 * np.pi, 66, endpoint=False)
    back = 0.0215 + 0.0085 * np.sin(a * 11)
    o = down * np.cos(a)[:, None] + y * np.sin(a)[:, None]
    p = el + fa * (L - back)[:, None] + down * (0.066 * smoothstep(0, L, L - back))[:, None] + o * (np.interp(L - back, [0, L * 0.5, L], r) + 0.0008)[:, None]
    F.add("sleeve_wave", "farm", "Gold", *sweep(p, RIDGE * [0.0032, 0.0028], o, closed=True, crease=80), side=t)
F.fist(-1, "Skin", 0.92, uv=0.004, tris=620, tint=(0.72, 0.56, 0.50))
keep = F.bones["weapon"], F.table["weapon"]
el, wr, fa = F.forearm_frame(1)[:3]
y = unit(v3(-0.75, 0.1, 0.65) - fa * (v3(-0.75, 0.1, 0.65) @ fa))
F.bones["weapon"] = (wr, np.stack([np.cross(y, fa), y, fa], 1))
open_hand(F, 1, "Skin", 0.92, tris=580, nails="Ruby")
F.bones["weapon"] = keep[0]

# ---------------------------------------------------------------- legs
F.trousers("Cloth", hip_r=(0.084, 0.120, 0.066), r=(0.052, 0.046, 0.046, 0.046), folds=0.0, tris=420, puff=0.0, to=0.10)
leave_away(F, "trousers", lambda c: c[:, 1] < 0.395)
for s in (1, -1):
    t = TAG[s]
    hp, kn, an = F.j("thigh_" + t), F.j("shin_" + t), F.j("foot_" + t)
    ph = np.linspace(0, 2 * np.pi, 24, endpoint=False)
    rows = []
    # One soft piece from the thigh to the ankle, so that a bent knee does not break it.
    for b, r in ((0.470, 0.0500), (0.430, 0.0610), (0.395, 0.0725), (0.365, 0.0810), (0.335, 0.0900), (0.305, 0.0980), (0.270, 0.1035), (0.232, 0.0960), (0.196, 0.0720), (0.166, 0.0500)):
        far, k = (an, (b - an[1]) / (kn[1] - an[1])) if b <= kn[1] else (hp, (b - hp[1]) / (kn[1] - hp[1]))
        c = far + (kn - far) * k
        fold = 1 + 0.045 * np.cos(ph * 6 + 0.4 * s) * float(np.interp(b, [0.166, 0.21, 0.30, 0.40], [1.6, 1.3, 0.7, 0]))
        rows.append(np.stack([c[0] + np.sin(ph) * r * fold, 0 * ph + b, c[2] + np.cos(ph) * r * fold], -1))
    F.tube("puff", "leg", "Cloth", np.array(rows), 75, side=t)
    clog(F, s, tris=330)
    F.boot_cuff(s, 0.172, 0.140, 0.0560, 0.0560, mat="Gold", name="anklet", thick=0.008, count=18)
    F.boot_cuff(s, 0.143, 0.114, 0.0590, 0.0600, mat="Gold", name="anklet", thick=0.008, count=18)

# The flaps always cover the outside of the thighs: without it nothing can push through them in a deep lunge.
for nm in ("trousers", "puff"):
    leave_away(F, nm, lambda c: (c[:, 1] > 0.400) & (np.abs(c[:, 0]) > 0.100) & (np.abs(c[:, 0]) > 1.1 * np.abs(c[:, 2])))

sabre(F)
F.save()
