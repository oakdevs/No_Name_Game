"""Armory Reaver: green orc with a spiked headband, a shoulder plate like an axe blade, fur collar and a long axe."""
from parts_body_armory_reaver import upper_arm, drape, breeches, axe_hand, loose_hand, hip_leaves, reaver_boot
from parts_orc import *
from parts_tufts import tufts

SKELETON = orc_table(shoulder=(0.212, 0.766, -0.021), elbow=(0.262, 0.614, -0.038), hand=(0.314, 0.421, 0.003),
                     hip=(0.094, 0.498, -0.013), knee=(0.116, 0.303, 0.024), ankle=(0.140, 0.151, -0.012),
                     neck=(0, 0.830, 0.014), waist=0.545, tip=(0.385, 0.132), base=(0.100, 0.122),
                     chains={"tabard0": ("hips", 4, [(0, 0.535, 0.178), (0, 0.400, 0.186), (0, 0.225, 0.186)])})
F = Orc("armory_reaver", SKELETON, {
    "Skin": painted("armory_reaver_face.png", 0.58, 0.05, faces=4), "Hair": painted("armory_reaver_hair.png", 0.66, 0.06), "Fur": painted("armory_reaver_fur.png", 0.85, 0.05),
    "Steel": metal("#aca2a4", 0.36, 0.72), "Iron": metal("#625a5b", 0.48, 0.55), "Gold": GOLD, "Red": matte("#a03c26", 0.60), "Cloth": matte("#a51f1c", 0.75), "Cream": matte("#d9bc92", 0.76),
    "Leather": matte("#6e3c28", 0.62), "Dark": matte("#38221b", 0.74), "Ivory": matte("#efdcb4", 0.42), "Wood": matte("#6b3a24", 0.64),
})
SKIN = "#8d922d"

# ---------------------------------------------------------------- head
from head_armory_reaver import head
head(F, F.orc_head(up=0.042, ahead=0.002, scale=0.956))

# ---------------------------------------------------------------- trunk
F.trunk([(0.480, 0.144, 0.144, 0.128), (0.560, 0.156, 0.158, 0.141),
         (0.597, 0.169, 0.171, 0.147), (0.624, 0.178, 0.177, 0.154),
         (0.689, 0.185, 0.179, 0.158), (0.737, 0.193, 0.166, 0.165),
         (0.790, 0.187, 0.150, 0.150), (0.840, 0.151, 0.131, 0.112),
         (0.897, 0.094, 0.114, 0.050)], power=2.15)


def chest(y, a):
    w = np.abs(np.angle(np.exp(1j * a)))
    pec = 0.013 * np.exp(-((w - 0.50) / 0.40) ** 2 - ((y - 0.708) / 0.042) ** 2)
    fold = 0.010 * np.exp(-((y - 0.630 - 0.010 * np.cos(3*w))/0.012)**2)
    return pec + .007*np.exp(-((y-.606)/.013)**2) - fold - 0.006 * np.exp(-(w / 0.10) ** 2 - ((y - 0.70) / 0.05) ** 2) - 0.004 * np.exp(-((np.pi - w) / 0.12) ** 2) + 0.006 * np.exp(-((w - 2.4) / 0.35) ** 2 - ((y - 0.72) / 0.06) ** 2)


F.waist(0.480, 0.560, "Dark")
F.bare_trunk(0.540, 0.892, bulge=chest, rows=18, count=34)
F.mark("bolt", "torso", "Cream", [(-.039,.665),(-.030,.728),(.009,.739),
       (.1023,.6491),(.0675,.6407),(.1023,.5908),(.026,.6491),(.0584,.6589),
       (.001,.707)], F.on_front, size=.033, lift=.0025)
# Red strap across the chest, buckled at the left collar bone; a dark one runs down from it to the belt.
F.sash("sling", [(-112, 0.700), (-80, 0.712), (-48, 0.724), (-16, 0.745), (12, 0.766), (36, 0.792), (58, 0.822)], "Red", w=0.066, h=0.012, n=24, off=0.004)
F.sash("sling_drop", [(-26, 0.795), (-26, 0.740), (-27, 0.680), (-29, 0.634), (-31, 0.606), (-32, 0.581)], "Dark", w=0.040, h=0.0075, n=17, off=0.009)
for a, y in ((-50, 0.724), (2, 0.757)):
    p, n = F.skin_at(np.array([y]), np.array([D(a)]), 0.016)
    F.pyramid("sling_stud", "torso", "Steel", p[0], n[0], 0.0165, 0.0195, 0.0125)
p, n = F.skin_at(np.array([0.776]), np.array([D(25)]), 0.021)
F.loop("sling_buckle", "torso", "Gold", p[0], n[0], (-0.30, 1, 0), (0.034, 0.028), 0.0100, 0.0080)
# The back: two straps cross under the fur.
for s in (1, -1):
    F.sash("cross", [(118 * s, 0.795), (150 * s, 0.735), (180 * s, 0.675), (212 * s, 0.620), (242 * s, 0.575)], "Dark", w=0.040, n=16, off=0.002 + 0.004 * (s > 0))
p, n = F.skin_at(np.array([0.675]), np.array([D(180)]), 0.012)
F.add("cross_stud", "torso", "Steel", *dome(p[0], n[0], 0.0165, 0.0110, 12, 3))
F.belt(0.561, "Dark", w=0.058, off=0.006, buckle=None)
p, n = F.T.on(np.array([0.560, 0.566]), np.array([D(-30), D(4)]), 0.020)
F.loop("belt_buckle", "torso", "Gold", p[0], n[0], UP, (0.040, 0.034), 0.0125, 0.0095)
F.pyramid("belt_stud", "torso", "Steel", p[1], n[1], 0.0270, 0.0330, 0.0190)

# ---------------------------------------------------------------- fur collar
KEYS = [(9, (0.022, 0.802, 0.136), (0.022, 0.784, 0.172)), (38, (0.072, 0.812, 0.116), (0.133, 0.805, 0.134)), (66, (0.092, 0.848, 0.066), (0.190, 0.841, 0.102)), (95, (0.100, 0.880, 0.002), (0.219, 0.870, -0.013)),
        (135, (0.076, 0.905, -0.062), (0.206, 0.816, -0.145)), (180, (0.0, 0.910, -0.074), (0.0, 0.758, -0.159))]
KEYS += [(360 - a, tuple(v3(*p) * [-1, 1, 1]), tuple(v3(*q) * [-1, 1, 1])) for a, p, q in KEYS[-2::-1]]
KEYS[0], KEYS[1] = (9, (0.030, 0.800, 0.134), (0.020, 0.793, 0.170)), (38, (0.080, 0.812, 0.119), (0.142, 0.843, 0.116))  # room for the buckle on the left
tufts(F, "collar_fur", KEYS[2:-2], ((0.23, 0.86, 14), (-0.05, 0.78, 13)), w=0.049, bulge=0.032, thick=0.44, lift=0.014, lean=16, longest=(180, 1.16, 28), base=0.98, steps=6, point=1.2, hook=0.35, jitter=0.09, seed=6, region="chest")

# Sweep the locks down toward the centreline, keeping both strap ends clear.
from parts_curls import curl
for side in (-1,1):
    for row in (0,1):
        for i in range(4):
            t = (i + .39*row)/4.5
            path = []
            for j in (0,.38,.72,1):
                a = t + .49*(1-j)
                x = .003 + .185*a
                y = .778 + .085*a + .032*row + .006*np.sin(j*np.pi)
                z = .185 - .112*a*a - .021*row - .015*(1-j)**2
                if side>0:
                    y += .022*np.sin(min(1,a)*np.pi) + .005
                path.append((side*x,y,z))
            P,N,uv,_ = curl(path,.028+.007*t,.016,normals=(side*t,.42,1),
                            strip=(i+3*row)%8,steps=6,sides=5,point=1.7,open_=False)
            F.add("ruff","chest","Fur",P,N,uv,np.full(P.shape,.94+.06*row))

# Fold the hide back into the chest underneath the last row of locks.
from parts_tufts import pelt_surface
pelt = pelt_surface(KEYS,.032)
edge = pelt(np.linspace(9,351,37),.98)
lining = np.stack([edge,edge*[.97,1,.96]-[0,.030,0],edge*[.68,1,.71]-[0,.074,0]])
P = outward(grid_tris(lining),(0,.84,0))
F.add("collar_return","chest","Fur",P,corner_normals(P,70),
      np.full(P.shape[:2]+(2,),(.0625,.14)),np.full(P.shape,.68))

# ---------------------------------------------------------------- shoulders
# Right: a red dome with a dark band, two spikes and a cream sign.
G = F.shoulder_plate("pad", -1, [(0.004, 0.130), (0.088, 0.106), (0.122, 0.048), (0.131, -0.010)], (-104, 104), center=(0.014, 0.016, 0.016), lean=(0.42, 0.90, 0.02), mat="Red", closed=True, thick=0.012, nu=21, nv=7, back=True)
ax, out, fwd = F.shoulder_frame(-1, (0.42, 0.90, 0.02))
c0 = F.j("uarm_r") + v3(-0.014, 0.016, 0.016)
F.plate("pad_band", "pauldron", G[-3:] + unit(G[-3:] - c0) * 0.006, "Iron", c0, 0.012, None, side="r")
for a in (-62, -22, 20, 60):
    p = at(G[-3:], (a + 104) / 208, 0.5)
    F.add("pad_rivet", "pauldron", "Steel", *dome(p + unit(p - c0) * 0.006, unit(p - c0), 0.0105, 0.0072, 10, 2), side="r")
for d, r, ln in ((out * 0.30 + ax * 0.95 + fwd * 0.10, 0.0230, 0.087), (out * 0.84 + ax * 0.62 - fwd * 0.42, 0.0255, 0.080)):
    d = unit(d)
    F.spike("pad_spike", "pauldron", c0 + d * 0.122, unit(d + v3(-0.10, 0.45, -0.15)), r, ln, side="r")


def on_pad(q, off=0.0):  # degrees round the pad, share from the top
    p = np.array([at(G, (a + 104) / 208, v) for a, v in q])
    return p + unit(p - c0) * off, unit(p - c0)


F.pyramid("pad_side", "pauldron", "Steel", *[k[0] for k in on_pad(np.array([(-10, 0.58)]), 0.002)], 0.014, 0.016, 0.014, side="r")
for mat, up, shape in (("Cream", 0.0024, [(24, 0.52), (36, 0.38), (50, 0.52), (36, 0.68)]), ("Cream", 0.0024, [(36, 0.42), (46, 0.50), (76, 0.20), (58, 0.26)]), ("Cream", 0.0024, [(26, 0.55), (32, 0.44), (14, 0.36)]), ("Red", 0.0044, [(31, 0.52), (36, 0.46), (42, 0.52), (36, 0.59)])):
    F.mark("pad_sign", "pauldron", mat, shape, on_pad, size=0.02, lift=up, side="r")

# Left: a red dome under a plate shaped like an axe blade.
F.shoulder_plate("pad", 1, [(0.004, 0.131), (0.085, 0.101), (0.114, 0.046), (0.116, -0.026)], (-112, 112), center=(-0.026, 0.024, -0.047), lean=(0.42, 0.90, 0.02), mat="Red", closed=True, thick=0.012, nu=19, nv=6, back=True)

def on_blade(q, off=0.0):
    # Convex, swept back over the deltoid. The high crest curls toward the neck.
    u, y = q.T
    t = (u - 0.175) / 0.16
    rise = np.maximum(y - 0.795, 0)
    x = 0.156 + 0.655*u + 0.070*(1-t*t) - rise**1.5*(2.52 - 1.24*t)
    z = 0.211 - 1.145*u - 0.022*t*t
    n = unit(np.stack([1.145+0.275*t, (1.145+0.275*t)*1.5*np.sqrt(rise)*(2.52-1.24*t),
                       0.655-0.875*t+7.75*rise**1.5], -1))
    return np.stack([x, y, z], -1) + n*off, n


BLADE = [(0.136, 0.838), (0.145, 0.888), (0.178, 0.938), (0.232, 0.971), (0.262, 0.980), (0.298, 0.944), (0.326, 0.896), (0.316, 0.862), (0.322, 0.790), (0.322, 0.708), (0.262, 0.690), (0.196, 0.634), (0.150, 0.664), (0.086, 0.704), (0.028, 0.722), (0.046, 0.792), (0.090, 0.812)]
F.slab("blade_pad", "pauldron", "Red", BLADE, on_blade, thick=0.034, size=0.092, back="Red", border=("Iron", 0.027, 0.0085), runs=[(0, 12)], side="l")
for u, y, w in ((0.236, 0.880, 0.024), (0.222, 0.788, 0.027)):
    p, n = on_blade(np.array([(u, y)]))
    F.pyramid("blade_stud", "pauldron", "Steel", p[0], n[0], w, w * 1.1, 0.019, side="l")
    if y > 0.85:
        F.pyramid("blade_stud", "pauldron", "Steel", p[0] - n[0] * 0.034, -n[0], w, w * 1.1, 0.019, side="l")
F.mark("blade_sign", "pauldron", "Cream", [(0.112, 0.797), (0.150, 0.758), (0.112, 0.715), (0.076, 0.758)], on_blade, size=0.05, lift=0.0020, side="l")
q = np.array([(0.033, 0.792), (0.080, 0.812), (0.130, 0.824), (0.176, 0.820)])
p, n = on_blade(spline(q, np.linspace(0, 1, 9)), 0.008)
F.add("blade_strap", "pauldron", "Iron", *sweep(p, bar(0.038, 0.010, 0.25, 1.0), n, crease=40), side="l")
for u in (0.060, 0.142):
    p, n = on_blade(np.array([(u, 0.825 - 0.185 * abs(u - 0.142) - 0.002)]), 0.015)
    F.add("blade_rivet", "pauldron", "Steel", *dome(p[0], n[0], 0.0100, 0.0070, 10, 2), side="l")

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
    upper_arm(F, s, sh, el)
    F.limb_wrap(s, sh, el, (-0.120 if s < 0 else 0.235), 0.48, (0.100 if s < 0 else 0.090, 0.092), "Leather", "uarm", count=16, folds=2, h=0.006, name="sleeve_wrap")
    F.limb_wrap(s, el, wr, 0.10, 0.295, (0.077, 0.080), "Cream", "farm", count=18, folds=2, h=0.006, tilt=0.004)
    F.vambrace(s, r=(0.083, 0.082, 0.073, 0.071), count=18, start=0.27, end=0.755, crest=0.0, notch=0.0, trims=(("Dark", 0.018, 0.0090), ("Dark", 0.020, 0.0100)), mat="Red")
    _, _, fa, o, side = F.forearm_frame(s)
    L_ = np.linalg.norm(wr - el)
    for g, kind in ((-20, 1), (30, 1), (78, 0), (-72, 0), (130, 1), (-125, 1)):
        d = o * math.cos(D(g)) + side * math.sin(D(g))
        p = el + fa * L_ * 0.51 + d * 0.079
        if kind:
            F.pyramid("bracer_stud", "farm", "Steel", p, d, 0.018, 0.020, 0.014, up=-fa, side=TAG[s])
        else:
            F.add("bracer_rivet", "farm", "Steel", *dome(p, d, 0.0135, 0.0100, 10, 3), side=TAG[s])
    if s < 0:
        axe_hand(F, wr, fa)
    else:
        loose_hand(F, wr)

# ---------------------------------------------------------------- hips and legs
breeches(F)
for s in (1, -1):
    hip_leaves(F, s)
    reaver_boot(F, s)

# Red cloth in front.
v, u = np.linspace(0, 1, 9), np.linspace(-1, 1, 7)
y = 0.532 - 0.326 * v**0.72
zz = np.interp(v, [0, 0.3, 1], [0.180, 0.201, 0.183])
G = np.array([np.stack([u * (0.056 + 0.003 * a), 0 * u + b, c - 0.005 * u ** 2 + 0.005 * np.cos(u * 5 + a) * a], -1) for a, b, c in zip(v, y, zz)])
F.cloth("tabard", "dyn:tabard0", "Cloth", G[:-1], 0.008, 60, (0, 0.38, 0))
F.cloth("tabard_hem", "dyn:tabard0", "Cream", np.array([G[-2] * 1.0 + v3(0, 0.004, 0.0015), G[-1] + v3(0, 0, 0.0015)]), 0.011, 60, (0, 0.38, 0))


def on_cloth(q, off=0.0):
    p = np.array([at(G, (a + 1) / 2, ((0.532 - b) / 0.326)**(1/0.72)) for a, b in q])
    return p + v3(0, 0, off), np.broadcast_to(v3(0, 0, 1), p.shape)


F.mark("tabard_sign", "dyn:tabard0", "Cream", [(-0.30, 0.330), (0.86, 0.330), (0.86, 0.284), (-0.30, 0.284)], on_cloth, size=0.02, lift=0.0030)
F.mark("tabard_sign", "dyn:tabard0", "Dark", [(-0.08, 0.313), (0.64, 0.313), (0.64, 0.301), (-0.08, 0.301)], on_cloth, size=0.02, lift=0.0048)
F.pyramid("tabard_stud", "dyn:tabard0", "Steel", on_cloth(np.array([(0.0, 0.482)]))[0][0], (0, 0, 1), 0.034, 0.041, 0.020)

drape(F)

# ---------------------------------------------------------------- axe
F.lathe("haft", "Wood", [(0.0215, -0.378), (0.0215, -0.15), (0.0215, 0.05), (0.0215, 0.200)], 12)
F.lathe("butt", "Iron", [(0.0004, -0.480), (0.0330, -0.480), (0.0355, -0.472), (0.0355, -0.438), (0.0300, -0.430), (0.0275, -0.380), (0.0215, -0.374)], 14)
W = F.bones["weapon"][1]
for d in range(4):
    n = W @ v3(math.cos(D(90 * d)), 0, math.sin(D(90 * d)))
    F.pyramid("butt_stud", "weapon", "Steel", F.wp((0, -0.455, 0)) + n * 0.0345, n, 0.013, 0.015, 0.009, up=W[:, 1])
yy = np.linspace(0.066, 0.152, 13)
F.lathe("wrap", "Cream", [(0.0210, 0.064)] + [(0.0245 + 0.0024 * abs(math.sin(math.pi * (q - 0.066) / 0.0215)), q) for q in yy] + [(0.0210, 0.154)], 12, crease=70)
EDGE = [(0.4200, 0.107), (0.356, 0.142), (0.269, 0.160), (0.187, 0.152), (0.128, 0.130), (0.068, 0.092)]
BACK = [(0.4190, 0.106), (0.350, 0.116), (0.269, 0.120), (0.200, 0.110), (0.142, 0.096), (0.069, 0.0915)]
NECK = [(0.4185, 0.1055), (0.345, 0.062), (0.318, 0.028), (0.268, 0.026), (0.212, 0.028), (0.156, 0.074), (0.0690, 0.0914)]
F.crescent(EDGE, BACK, NECK, thick=(0.0150, 0.0125, 0.0085, 0.0003), mats=("Red", "Steel"), rows=19)
F.block("axe_body", "Red", 0.222, 0.312, -0.050, 0.062, 0.0265, 0.007)
F.block("axe_cap", "Iron", 0.306, 0.366, -0.034, 0.034, 0.0320, 0.007, chamfer=0.3)
F.block("axe_poll", "Iron", 0.214, 0.316, -0.102, -0.052, 0.0310, 0.012)
F.block("axe_foot", "Iron", 0.188, 0.236, -0.036, 0.064, 0.0310, 0.006)
for s in (1, -1):
    n = W[:, 0] * s
    for y, z in ((0.212, -0.006), (0.212, 0.044)):
        F.add("axe_rivet", "weapon", "Steel", *dome(F.wp((0.0305 * s, y, z)), n, 0.0100, 0.0068, 10, 2))
    F.add("axe_rivet", "weapon", "Steel", *dome(F.wp((0.0305 * s, 0.265, -0.076)), n, 0.0085, 0.0060, 10, 2))
    on = lambda q, off=0.0, s=s: (F.wp(np.stack([np.full(len(q), (0.0290 + off) * s), q[:, 0], q[:, 1]], 1)) - W[:, 0] * s * np.interp(q[:, 1], [0.03, 0.085, 0.12], [0.0, 0.0150, 0.0170])[:, None], np.broadcast_to(W[:, 0] * s, (len(q), 3)))
    F.pyramid("axe_stud", "weapon", "Steel", on(np.array([(0.306, 0.040)]))[0][0], n, 0.0165, 0.0195, 0.0110, up=W[:, 1])
    F.pyramid("axe_stud", "weapon", "Steel", on(np.array([(0.332, 0.098)]))[0][0], n, 0.0125, 0.0145, 0.0090, up=W[:, 1])
    c = np.array([0.262, 0.084])
    F.mark("axe_sign", "weapon", "Cream", [c + (0.044, 0), c + (0, 0.031), c + (-0.044, 0), c + (0, -0.031)], on, size=0.1, lift=0.0005)
    F.mark("axe_sign", "weapon", "Red", [c + (0.020, 0), c + (0, 0.014), c + (-0.020, 0), c + (0, -0.014)], on, size=0.1, lift=0.0022)
F.save()
