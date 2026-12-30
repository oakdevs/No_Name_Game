"""The paladin: silver plate with golden borders, winged helmet with raised visor, ivory tabard, blue cape, lance with a winged
collar and pennant, heater shield with the sun. He rides (horse_paladin.py), so his cape ends above the croup."""
from beast import Rider
from head_paladin import build_head
from horse import Horse
from parts import *

SWORD = globals().get("SWORD", False)  # set by paladin_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.090, 0.572, 0.000), "knee": (0.108, 0.330, 0.008), "ankle": (0.128, 0.126, -0.006),
    "shoulder": (0.156, 0.805, -0.012), "neck": (0, 0.914, -0.033), "waist": 0.606,
    "elbow_r": (-0.218, 0.655, -0.022), "hand_r": (-0.280, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.212, 0.652, -0.030), "hand": (0.238, 0.655, 0.145),         # shield and reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.62},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.085, "held": 0.02},
    "cape": [(0.120, 0.812, -0.085), (0.160, 0.630, -0.115), (0.203, 0.440, -0.115)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.48, 0.136), (0, 0.345, 0.143)])},
}
TINTS = {"Cloak": "#24419a", "Enamel": "#2549a8", "Navy": "#1f2c5c", "Shirt": "#2d272e", "Leather": "#7a5239", "Ivory": "#efdcc0", "Sole": "#8d8893", "Slot": "#2a2024"}

F = Rider("paladin", SKELETON, {
    "Skin": painted("paladin_face.png", 0.62, faces=4), "Hair": painted("paladin_hair.png", 0.50, 0.08),
    "Steel": metal("#cfccd2"), "Gold": GOLD, "Sapphire": metal("#5f7fb4", 0.14, 0.3, glow=0.15)},
    TINTS)
lily = lambda *a, **k: Horse.lily(F, *a, **k)

# ---------------------------------------------------------------- head
H = F.head(scale=1.04)
build_head(F, H)

# ---------------------------------------------------------------- trunk
F.trunk([(0.558, 0.102, 0.090, 0.082), (0.620, 0.100, 0.092, 0.082), (0.690, 0.110, 0.104, 0.088), (0.762, 0.122, 0.114, 0.094), (0.822, 0.112, 0.092, 0.088), (0.862, 0.076, 0.060, 0.066)])
F.cuirass(0.590, 0.854, mat="Enamel")
F.trunk_plate("vest", 0.606, 0.836, -37, 37, mat="Ivory", off=0.007, nu=9, nv=6, trim=("Gold", "lr", 0.0110, 0.0045))
c, n = F.T.on(np.array([0.758]), np.array([0.0]), 0.0150)
c, n = c[0], unit(n[0])
x, y = v3(1, 0, 0), np.cross(n, v3(1, 0, 0))
F.sun("vest_sun", lambda q: (c + x * q[:, :1] + y * q[:, 1:] * np.sign(y[1]), np.broadcast_to(n, (len(q), 3))), 0.0300, region="torso", height=0.004)
F.add("vest_gem", "torso", "Sapphire", *dome(c + n * 0.004, n, 0.0110, 0.0070, 10, 3))
for s in (1, -1):  # branch of laurel under the sun
    for y0, a0, ln, turn in ((0.690, 5, .030, 40), (0.706, 11, .030, 30), (0.724, 17, .030, 18), (0.744, 21, .028, 8)):
        k = np.linspace(0, 1, 5)
        p, nn = F.T.on(y0 + ln * k * math.cos(D(turn)), np.radians((a0 + k * ln * math.sin(D(turn)) / 0.0019) * s), 0.0140)
        F.add("vest_leaf", "torso", "Gold", *sweep(p, half_round(1.0, 0.45, 4), nn, scale=0.0085 * np.array([.3, .9, 1, .7, .08]), crease=60))
F.belt(0.606, w=0.040, size=(0.034, 0.030))

# ---------------------------------------------------------------- cape, scarf, collar
hem = np.broadcast_to(0.545 - 0.105 * smoothstep(0.35, 0.95, np.abs(np.linspace(-1, 1, 24))), (9, 24))
F.cape(width=(0.122, 0.166, 0.206), wrap=(60, 80, 92), depth=(0.050, 0.095, 0.140), z=(-0.072, -0.078, -0.085), hem=hem, top=0.818, folds=5, fold=0.034, wave=0.014, trim=("Gold", "blr", 0.0165, 0.0050), nv=9, nu=24)


def open_front(p, d):
    return carve(d, ball(p, (0, 0.878, 0.060), (0.060, 0.042, 0.078)), 0.012)


COWL = F.cowl([
    cloth_roll(0.106, 0.108, 0.858, front=0.018, back=0.002, r=0.019, z=-0.026),
    cloth_roll(0.128, 0.134, 0.842, front=0.030, back=0.030, point=0.5, r=0.020, r_back=0.024, z=-0.024, tilt=-0.004, turn=-6),
    cloth_roll(0.134, 0.144, 0.828, front=0.040, back=0.074, point=0.9, r=0.017, r_back=0.026, z=-0.022, tilt=-0.004),
], base=(0.112, 0.026, 0.066), base_y=0.832, extra=open_front, tris=1260)
a = np.radians(np.linspace(-60, 60, 13))
G = np.array([np.stack([np.sin(a) * r, 0 * a + y, np.cos(a) * r - 0.030], -1) for r, y in ((0.066, 0.886), (0.072, 0.866), (0.086, 0.846))])
F.plate("gorget", "chest", G, "Steel", (0, 0.86, -0.03), 0.004)
for name, a0, a1 in (("collar_l", 24, 178), ("collar_r", 182, 336)):
    a = np.radians(np.linspace(a0, a1, 14))
    G = np.array([np.stack([np.sin(a) * r, y - 0.010 * np.cos(a), np.cos(a) * (r + 0.004) - 0.030], -1) for r, y in ((0.087, 0.902), (0.079, 0.878), (0.075, 0.854))])
    F.plate(name, "chest", G, "Navy", (0, 0.88, -0.03), 0.005, ("Gold", "tl" if a0 < 90 else "tr", 0.0085, 0.0045), back=True)

# ---------------------------------------------------------------- arms
point = lambda q: -0.022 * np.exp(-(q / 30) ** 2)
PROFILE = [(0.001, 0.054), (0.050, 0.047), (0.084, 0.020), (0.101, -0.018)]
for s in (1, -1):
    hit, n = F.on_field(COWL, 0.076 * s, 0.812)
    n = unit(unit(n) + v3(0.15 * s, 0.10, 0.8))
    F.disc("clasp", "chest", "Gold", hit + n * 0.0065, n, 0.0245, 0.0130)
    F.shoulder_plate("lame", s, [(0.070, -0.026), (0.086, -0.052), (0.090, -0.084)], (-122, 122), region="lame", nv=4, dip=point, trim=("Gold", "b", 0.0105, 0.0050))
    F.shoulder_plate("lame_top", s, [(0.068, 0.004), (0.086, -0.026), (0.096, -0.054)], (-124, 124), region="lame", nv=4, dip=point, trim=("Gold", "b", 0.0105, 0.0050))
    F.shoulder_plate("pauldron", s, PROFILE, (-134, 134), mat="Steel", closed=True, dip=point, trim=("Gold", "b", 0.0140, 0.0062))
    ax, out, fwd = F.shoulder_frame(s)
    c0 = F.j("uarm_" + TAG[s]) + v3(0.012 * s, 0, 0)
    prof = spline(np.array(PROFILE + [(0.105, -0.060)]), np.linspace(0, 1, 90))

    def cap(d, off):  # on the shoulder cap in a direction
        h, w = d @ ax, np.sqrt(np.maximum(1 - (d @ ax) ** 2, 0))
        return c0 + d * (np.interp(np.arctan2(h, w), np.arctan2(prof[:, 1], prof[:, 0])[::-1], np.hypot(prof[:, 0], prof[:, 1])[::-1]) + off)[:, None]
    n = unit(out * 0.90 + ax * 0.32 + fwd * 0.30)
    x = unit(fwd - n * (fwd @ n))
    y = np.cross(n, x)
    y = y if y @ ax > 0 else -y
    for q in (1, -1):  # emblem: two swept leaves that meet in a point below
        k = np.linspace(0, 1, 7)
        d = unit(n + x * (q * 0.62 * k ** 0.8)[:, None] + y * (-0.26 + 0.62 * k ** 0.7 - 0.10 * k ** 3)[:, None])
        F.add("pauldron_leaf", "pauldron", "Gold", *sweep(cap(d, 0.0022), half_round(1.0, 0.26, 4), d, scale=0.0185 * np.array([.55, .95, 1.1, 1.05, .9, .6, .06]), crease=60), side=TAG[s])
    F.arm(s, r=(0.045, 0.041, 0.036, 0.030), to=0.62, tris=300)
    F.vambrace(s, r=(0.055, 0.044, 0.040, 0.046), ridge="Gold")
    F.fist(s, "Steel", 0.98, tris=820)

# ---------------------------------------------------------------- hips and legs
F.trousers("Shirt", hip_r=(0.108, 0.060, 0.090), r=(0.054, 0.063, 0.056, 0.043), tris=800)
for s in (1, -1):
    F.tasset("tasset_cloth", s, 0.560, lambda u: 0.440 - 0.010 * u, 22, 100, r=(0.112, 0.098), off=0.006, mat="Cloak", trim=("Gold", "lb", 0.0105, 0.0045))
    F.tasset("tasset_low", s, 0.560, lambda u: 0.488 - 0.012 * np.sin(np.pi * u), 34, 124, r=(0.114, 0.100), off=0.013, trim=("Gold", "lb", 0.0095, 0.0048))
    F.tasset("tasset", s, 0.588, lambda u: 0.528 - 0.014 * np.sin(np.pi * u) + 0.012 * u, 26, 116, r=(0.114, 0.098), off=0.022, trim=("Gold", "lb", 0.0095, 0.0045), rivets=[(0.22, 0.36, 0.0080)], rivet_mat="Steel")
    F.greave(s, r=(0.060, 0.060, 0.056, 0.053, 0.060))
    F.kneecap(s, w=0.060, up=0.070, down=0.070)
    F.boot(s, (1.08, 1.0, 1.02), mat="Steel")
F.tabard(0.586, 0.345, half=(0.044, 0.056), z=([0.60, 0.50, 0.40, 0.30], [0.112, 0.137, 0.148, 0.151]), mat="Ivory", nv=9)
lily("tabard0_lily", v3(0, 0.428, 0.1490), v3(0, 0.06, 1), (0, 1, 0), 0.085, region="dyn:tabard0")

# ---------------------------------------------------------------- lance or sword
if SWORD:  # knight's sword with the golden wings of the lance
    F.sword(0.600, 0.078, half=0.0300, point=0.085)
    F.guard(top=(0.088, 0.076, 0.062, 0.040), low=(0.050, 0.054, 0.040, 0.018), gem="Sapphire", gem_y=0.066, gem_size=(0.017, 0.022))
    F.grip(-0.100, 0.054, rows=8)
    F.ball_pommel(-0.126, 0.024)
else:
    F.lathe("shaft", "Leather", [(0.0150, -0.330), (0.0150, -0.05), (0.0150, 0.225), (0.0145, 0.560)], 10)
    F.lathe("pommel", "Gold", [(0.0005, -0.408), (0.013, -0.404), (0.0215, -0.388), (0.0205, -0.372), (0.0140, -0.362), (0.0170, -0.356), (0.0170, -0.318), (0.0200, -0.314), (0.0200, -0.302), (0.0145, -0.298)], 12)
    F.lathe("shaft_ring", "Gold", [(0.0145, 0.300), (0.0195, 0.302), (0.0195, 0.316), (0.0145, 0.318)], 12)
    F.lathe("socket", "Gold", [(0.0140, 0.545), (0.0205, 0.548), (0.0205, 0.560), (0.0170, 0.564), (0.0170, 0.580), (0.0225, 0.586), (0.0225, 0.602), (0.0150, 0.610), (0.0125, 0.650), (0.0010, 0.690)], 12)
    F.spearhead(0.600, 0.840, half=0.030, thick=0.012)
    flat = v3(1, 0, 0)
    for s in (1, -1):  # the winged collar, broad side to the picture
        for pts, w in (([(.012, .590), (.045, .612), (.075, .606), (.098, .578)], .024), ([(.012, .586), (.040, .598), (.062, .592), (.080, .566)], .018), ([(.012, .580), (.032, .586), (.048, .580), (.060, .558)], .014)):
            t = np.linspace(0, 1, 7)
            q = spline(np.array([(0, b, s * a) for a, b in pts]), t)
            F.add("lance_wing", "weapon", "Gold", *sweep(F.wp(q), round_profile(6) * [0.5, 0.22], F.bones["weapon"][1][:, 0], scale=w * np.interp(t, [0, .4, .8, 1], [.6, 1, .7, .05]), crease=70))
    # Pennant, blown back along the shaft.
    s_ = np.linspace(0, 1, 9)
    top = np.stack([0 * s_, 0.540 - 0.270 * s_, -0.012 - 0.030 * np.sin(s_ * 2.4) - 0.028 * s_], 1)
    low = np.stack([0.016 * np.sin(s_ * 5), 0.548 - 0.262 * s_, -0.034 - 0.095 * np.sin(np.pi * np.clip(s_ * 0.9 + 0.12, 0, 1)) - 0.012 * s_], 1)
    G = np.array([top + (low - top) * v for v in np.linspace(0, 1, 4)])
    G[..., 0] += 0.010 * np.sin(np.linspace(0, 1, 4) * 3.0)[:, None] * np.sin(s_ * 5 + 0.6)
    for side_ in (1, -1):
        F.plate("pennant", "weapon", F.wp(G), "Ivory", F.wp((0.6 * side_, 0.4, -0.05)), 0.0018, ("Gold", "bl", 0.0085, 0.0030), crease=70)

# ---------------------------------------------------------------- shield
right = [(0.0, 0.225), (0.050, 0.196), (0.100, 0.176), (0.130, 0.172), (0.137, 0.150), (0.137, 0.050), (0.126, -0.030), (0.096, -0.110), (0.050, -0.190), (0.0, -0.262)]
on_s = F.heater_shield(right, 0.085, mat="Enamel", trim="Steel", curve_=1.3, line=0)
z_ = F.bones["shield"][1][:, 2]
R_ = spline(np.array(right, float), np.linspace(0, 1, 20)) * [0.80, 0.84] + [0, -0.002]
F.add("shield_line", "shield", "Gold", *sweep(on_s(np.concatenate([R_, (R_ * [-1, 1])[-2:0:-1]]), 0.0015), half_round(0.0085, 0.0045, 4), z_, closed=True, crease=60))
F.sun("shield_sun", lambda q: (on_s(q + [0, 0.004], 0.0015), np.broadcast_to(z_, (len(q), 3))), 0.092, height=0.010, core=0.36, region="shield")
F.save()
