"""The paladin: silver plate with golden borders, winged helmet with raised visor, ivory tabard, blue cape, lance with a winged
collar and pennant, heater shield with the sun. He rides (horse_paladin.py), with a split riding skirt and a long mantle."""
from beast import Rider
from head_paladin import build_head
from horse import Horse
from parts import *
import parts_body_paladin as body

SWORD = globals().get("SWORD", False)  # set by paladin_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.090, 0.590, 0.000), "knee": (0.103, 0.343, 0.027), "ankle": (0.111, 0.119, -0.011),
    "shoulder": (0.146, 0.805, -0.006), "neck": (0, 0.915, -0.012), "waist": 0.650,
    "elbow_r": (-0.207, 0.663, -0.046), "hand_r": (-0.271, 0.496, 0.043),   # hangs, the lance points forwards
    "elbow": (0.212, 0.652, -0.030), "hand": (0.238, 0.655, 0.145),         # shield and reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.62},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.085, "held": 0.02},
    "cape": [(.12,.825,-.107), (.210,.530,-.080), (.295,.193,-.040)],
    "chains": {"tabard0": ("hips", 4, [(0,.659,.114), (0,.648,.116), (0,.625,.122)])},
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
F.trunk([(.56,.111,.093,.094), (.612,.111,.094,.088), (.657,.095,.090,.073),
         (.693,.099,.096,.077), (.758,.120,.120,.090), (.795,.128,.115,.098),
         (.823,.119,.096,.093), (.861,.074,.063,.065)], power=2.12)
F.cuirass(.591,.855,mat="Enamel",count=22,rows=10)
F.trunk_plate("vest",.644,.837,-36,36,mat="Ivory",off=.007,nu=9,nv=8,trim=("Gold","lr",.010,.004))
c, n = F.T.on(np.array([0.755]), np.array([0.0]), 0.0150)
c, n = c[0], unit(n[0])
x, y = v3(1, 0, 0), np.cross(n, v3(1, 0, 0))
F.sun("vest_sun", lambda q: (c + x * q[:, :1] + y * q[:, 1:] * np.sign(y[1]), np.broadcast_to(n, (len(q), 3))), 0.0300, region="torso", height=0.004)
F.add("vest_gem", "torso", "Sapphire", *dome(c + n * 0.004, n, 0.0110, 0.0070, 10, 3))
for s in (1, -1):  # branch of laurel under the sun
    for y0, a0, ln, turn in ((0.690, 5, .030, 40), (0.706, 11, .030, 30), (0.724, 17, .030, 18), (0.744, 21, .028, 8)):
        k = np.linspace(0, 1, 5)
        p, nn = F.T.on(y0 + ln * k * math.cos(D(turn)), np.radians((a0 + k * ln * math.sin(D(turn)) / 0.0019) * s), 0.0140)
        F.add("vest_leaf", "torso", "Gold", *sweep(p, half_round(1.0, 0.45, 4), nn, scale=0.0085 * np.array([.3, .9, 1, .7, .08]), crease=60))
F.belt(0.652, w=0.040, size=(0.034, 0.030))

# ---------------------------------------------------------------- cape, scarf, collar
body.mantle(F)


body.scarf(F)
a = np.radians(np.linspace(-60, 60, 13))
G = np.array([np.stack([np.sin(a) * r, 0 * a + y, np.cos(a) * r - 0.006], -1) for r, y in ((0.074, 0.875), (0.082, 0.86), (0.092, 0.835))])
F.plate("gorget", "chest", G, "Steel", (0, 0.86, -0.03), 0.004)
for name, a0, a1 in (("collar_l", 24, 178), ("collar_r", 182, 336)):
    a = np.radians(np.linspace(a0, a1, 14))
    G = np.array([np.stack([np.sin(a) * r, y - 0.019 * np.cos(a), np.cos(a) * (r + 0.004) - 0.010], -1) for r, y in ((0.085, 0.907), (0.075, 0.871), (0.079, 0.842))])
    F.plate(name, "chest", G, "Cloak", (0, 0.88, -0.03), 0.005, ("Gold", "tl" if a0 < 90 else "tr", 0.0085, 0.0045), back=True)

# ---------------------------------------------------------------- arms
point = lambda q: -.012*np.exp(-(q/32)**2) + .023*(abs(q)/110)**4
PROFILE = [(.001,.066),(.048,.059),(.083,.032),(.101,-.021)]
for s in (1, -1):
    # The crown follows the shoulder. The first sliding lame shares
    # its turn with the upper arm, the last follows the sleeve.
    joint = "pauldron_" + TAG[s]
    lean = (-.24,.96,.18)
    body.shoulder_rim(F,s)
    hit, n = v3(s*.077,.815,.106), unit(v3(.59*s,.06,.81))
    F.disc("clasp", "chest", "Gold", hit + n * 0.0065, n, 0.026, 0.016)
    F.shoulder_plate("lame", s, [(0.063, -0.026), (0.076, -0.065), (0.073, -0.100)], (-99, 99), region="uarm_"+TAG[s], lean=lean, nu=11, nv=3, dip=point, trim=("Gold", "b", 0.0105, 0.0050))
    F.shoulder_plate("lame_top", s, [(0.068, 0.004), (0.084, -0.025), (0.084, -0.063)], (-104, 104), region="lame", lean=lean, nu=11, nv=3, dip=point, trim=("Gold", "b", 0.0105, 0.0050))
    F.shoulder_plate("pauldron", s, PROFILE, (-111, 111), mat="Steel", region=joint, lean=lean, closed=True, nu=17, dip=point, trim=("Gold", "b", 0.0140, 0.0062))
    ax, out, fwd = F.shoulder_frame(s,lean)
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
        F.add("pauldron_leaf", joint, "Gold", *sweep(cap(d, 0.0022), half_round(1.0, 0.26, 4), d, scale=0.0185 * np.array([.55, .95, 1.1, 1.05, .9, .6, .06]), crease=60), side=TAG[s])
    body.tuck_lames(F,s,lean)
    body.sleeve(F,s)
    guard = F.vambrace(s, r=(0.056, 0.048, 0.033, 0.041), count=16, rows=7, end=.69 if s<0 else .79, ridge="Gold")
    body.elbow(F,s,guard)
    if s < 0:
        body.gauntlet(F)
    else:
        F.fist(s, "Steel", 0.98, tris=666)

# ---------------------------------------------------------------- hips and legs
body.breeches(F)
for s in (1,-1):
    body.skirts(F,s)
    body.leg_plate(F,s)
    F.boot(s,(.93,1.04,1.03),mat="Steel",turn=3,shaft=.017,tris=260, seams=False)
body.apron(F)
lily("tabard0_lily",v3(0,.419,.134),v3(0,.04,1),(0,1,0),.107,region="dyn:tabard0")

body.apron_fold(F)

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
