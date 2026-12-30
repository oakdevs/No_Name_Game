"""Malakor, the dark mage: tall pointed hood, face as dark as night with glowing eyes, white beard in the wind, hands of bone, open book."""
from face_drawn import drawn_face
from hair_paint import columns
from parts import *
from parts_bones import bone_hand, wrist_ring
from parts_finery import buckle, open_diamonds
from parts_man import man
from parts_orc import Orc
from parts_robe import bell_sleeve, gown_chains, leave_away, mantle, panel
from parts_shroud import border, coat_half, loft, on_grid, shroud, strokes_on
from parts_tome import above_hand, open_tome

SKELETON = {
    "hip": (0.072, 0.500, 0.000), "knee": (0.108, 0.295, 0.010), "ankle": (0.132, 0.095, -0.010),
    "shoulder": (0.122, 0.752, -0.014), "elbow": (0.180, 0.630, -0.022), "hand": (0.236, 0.508, 0.020),
    "neck": (0, 0.814, -0.029), "waist": 0.590,
    "skirt": {"follow": 1.0, "swing": 0.22},
    # The book floats over the open right hand: the palm looks along +Y, the fingers point along +Z.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.150, "base": 0.060},
    "chains": {**gown_chains("coat", (-150, -90, -30, 30, 90, 150), 0.560, 0.185, (0.092, 0.088), (0.215, 0.165), joints=4, bulge=0.004),
               "hairbeard0": ("head", 3, [(-0.005, 0.796, 0.078), (-0.050, 0.765, 0.098), (-0.092, 0.742, 0.106)])},
}
F = Orc("malakor", SKELETON, {
    "Skin": painted("malakor_face.png", 0.55, 0.26, faces=4), "Hair": painted("malakor_hair.png", 0.60, 0.10),
    "Purple": matte("#311549", 0.80, glow=0.04), "Violet": matte("#8c22b8", 0.55, glow=0.08), "Dark": matte("#1b0f29", 0.86), "Belt": matte("#43294a", 0.60),
    "Silver": metal("#cbb8cb", 0.36, 0.55), "Boot": matte("#432c49", 0.56), "Band": matte("#927496", 0.60), "Bone": matte("#dccbd6", 0.58),
    "Orb": metal("#8a35ff", 0.10, 0.1, glow=0.70), "Paper": matte("#f0dfcf", 0.80),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
from head_malakor import build_head
build_head(F, F.head(scale=0.88))

# ---------------------------------------------------------------- body
F.trunk([(0.480, 0.094, 0.086, 0.082), (0.570, 0.090, 0.086, 0.078), (0.640, 0.098, 0.090, 0.080), (0.700, 0.102, 0.088, 0.080), (0.760, 0.086, 0.066, 0.070), (0.810, 0.050, 0.046, 0.046)])
F.cuirass(0.560, 0.800, "Purple", rows=8, count=26)
for s in (1, -1):
    y = np.linspace(0.705, 0.596, 6)
    p, n = F.T.on(y, np.arcsin(np.clip(0.047 * s / 0.098, -1, 1)) * np.ones(6), 0.0004)
    F.add("strip", "torso", "Band", *sweep(p, bar(0.0125, 0.0045, 0.2), n))


def chevron(on, y, half, drop, region, w=0.0125):
    q = [on(x, y - drop * (1 - abs(x) / half)) for x in np.linspace(-half, half, 9)]
    F.add("chevron", region, "Silver", *sweep(np.array([a for a, _ in q]), bar(w, 0.0060, 0.22), np.array([b for _, b in q]), crease=30))


chest = lambda x, h: (lambda q: (q[0][0], q[1][0]))(F.T.on(np.array([h]), np.array([math.asin(x / 0.100)]), 0.0010))
for y in (0.676, 0.636):
    chevron(chest, y, 0.0400, 0.0240, "torso")
F.trunk_band("belt", 0.574, 0, 360, "Belt", 0.050, 0.0080, 0.008, 26, closed=True)
for d in (-1, 1):
    F.trunk_band("belt_edge", 0.574 + d * 0.0225, 0, 360, "Band", 0.0070, 0.0030, 0.0155, 26, round_=True, closed=True)
c = F.T.on(np.array([0.572]), np.array([0.0]), 0.0190)[0][0]
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0310, 0.0335), "Silver", wire=0.0135)

# Coat: two halves with silver edges, a panel in front and behind, short flaps over the hips, tails at the sides.
R0, R1 = (0.094, 0.090), (0.214, 0.166)
hem = lambda a: 0.062 * np.sin(np.radians(a)) ** 2
z_f = lambda y: np.interp(y, [0.20, 0.40, 0.56], [0.158, 0.127, 0.091])
Q = panel(F, "front_panel", "gown:coat", "Purple", [(0.052, 0.560, 0.080), (0.056, 0.400, 0.118), (0.062, 0.260, 0.142)], [(-0.052, 0.560, 0.080), (-0.056, 0.400, 0.118), (-0.062, 0.260, 0.142)], bulge=0.008, trim=("Silver", "b", 0.0165, 0.0055), nu=9, nv=8, point=0.050)
on = on_grid(Q, off=0.001)
for y in (0.514, 0.474):
    chevron(on, y, 0.0410, 0.0260, "gown:coat")
c, n = on(0.0, 0.302)
open_diamonds(F, c + UP * 0.043 + n * 0.001, n, 1, 0.0190, 0.0420, wire=0.0062, mat="Silver", region="gown:coat")
F.gem("panel_stone", "gown:coat", "Violet", c, n, UP, 0.0070, 0.0150, 0.0040)
Q = panel(F, "back_panel", "gown:coat", "Purple", [(-0.044, 0.560, -0.080), (-0.052, 0.400, -0.118), (-0.072, 0.260, -0.150)], [(0.044, 0.560, -0.080), (0.052, 0.400, -0.118), (0.072, 0.260, -0.150)], bulge=0.008, trim=("Silver", "b", 0.0165, 0.0055), nu=9, nv=8, point=0.050)
on = on_grid(Q, off=0.001)
c, n = on(0.0, 0.274)
open_diamonds(F, c + UP * 0.043 + n * 0.001, n, 1, 0.0215, 0.0390, wire=0.0062, mat="Silver", region="gown:coat")
F.gem("panel_stone", "gown:coat", "Violet", c, n, UP, 0.0080, 0.0150, 0.0040)
open_diamonds(F, on(0.0, 0.372)[0] + n * 0.001, n, 1, 0.0125, 0.0260, wire=0.0055, mat="Silver", region="gown:coat")
for s in (1, -1):
    coat_half(F, s, 0.500, 0.149, (0.088, 0.078), (0.176, 0.120), (0, 0), (180.4, 180.4), "gown:coat", "Dark", folds=4, fold=0.012, nu=15, nv=5, name="underskirt")
    G = coat_half(F, s, 0.565, 0.176, R0, R1, (32, 19), (150, 158), "gown:coat", "Purple", hem=hem, folds=5, fold=0.012, nu=21, nv=8)
    border(F, G, "gown:coat", "Violet", "b", 0.0190, 0.0050)
    border(F, G, "gown:coat", "Silver", "lr", 0.0135, 0.0062)
    for front in (1, -1):
        on = on_grid(G[:, :10] if front > 0 else G[:, 11:], off=0.001)
        e = lambda y: np.interp(y, [0.176, 0.565], [0.0700, 0.0500])
        strokes_on(F, on, [[(s * (e(y) + o), y) for o, y in line] for line in (((0.012, 0.334), (0.036, 0.300), (0.026, 0.280), (0.030, 0.252)), ((0.030, 0.262), (0.066, 0.232), (0.040, 0.214)), ((0.020, 0.240), (0.044, 0.236)))], 0.0105, 0.0052, "Silver", "gown:coat")
    # The leather and the flap over the hip.
    P = coat_half(F, s, 0.556, 0.500, (0.100, 0.096), (0.122, 0.112), (34, 48), (146, 134), "robe", "Belt", hem=lambda a: 0.030 - 0.045 * np.sin(np.radians(a)) ** 2, folds=0, fold=0, nu=11, nv=4, trim=("Band", "b", 0.0080, 0.0035), name="hip_leather")
    P = coat_half(F, s, 0.550, 0.430, (0.100, 0.096), (0.158, 0.134), (38, 40), (142, 140), "gown:coat", "Purple", hem=lambda a: -0.062 * np.clip((np.sin(np.radians(a)) - 0.64) / 0.36, 0, 1) ** 0.8, folds=0, fold=0, nu=13, nv=6, trim=("Violet", "lbr", 0.0120, 0.0048), name="hip_flap", start=1.5)
    P = coat_half(F, s, 0.555, 0.184, (0.104, 0.103), (0.258, 0.212), (92, 80), (150, 146), "gown:coat", "Purple", hem=lambda a: .060*np.cos(np.clip((a-85)/64,0,1)*np.pi/2)**2, folds=2, fold=0.008, nu=11, nv=7, trim=("Violet", "lbr", 0.0200, 0.0055), name="tail")

# Each ridge wraps from the clasp over the shoulder to a point on the spine.
# Half-width, front and back depth, front/shoulder/back height, fold shade.
folds = np.array([
    (68,60,65,790,791,785,.45),
    (103,91,89,764,804,773,.75),
    (125,101,100,753,813,754,1.55),
    (133,104,103,748,811,748,1.2),
    (137,98,96,744,801,740,.32),
    (153,109,112,738,803,721,1.22),
    (162,112,119,735,798,709,1.68),
    (166,109,116,731,791,702,.94),
    (168,102,110,728,784,696,.28),
    (182,114,130,724,782,674,1.1),
    (193,120,137,720,774,660,1.72),
    (196,118,135,717,767,652,.87),
    (197,107,128,713,757,645,.29),
    (205,115,144,710,748,622,.55),
    (215,121,145,706,734,605,.94),
    (224,125,149,703,722,588,1.13),
    (230,126,152,701,714,576,.9)])
a = np.linspace(0, 2*np.pi, 37)
u, v = np.sin(a), np.cos(a)
Q = []
for width, front, back, yf, ys, yb, tone in folds:
    rear = 1 - np.abs(a-np.pi)/(np.pi/2)
    y = ys + (yb-ys)*np.maximum(rear,0)**1.32 + (yf-ys)*np.maximum(-rear,0)**2.2
    drop = np.clip((width-140)/90,0,1)
    y -= drop*(15*u**2+16*np.sin(2*a)**2*(v>0))
    y -= 5*np.abs(np.sin(2*a))**2*(v>0)
    Q.append(np.stack([width*u, y, np.where(v>0,front,back)*v-14*u**2],-1)*.001)
Q = np.array(Q)
F.cloth("mantle", "capelet", "Purple", Q, .004, 64, (0,.665,-.014), ("Violet","b",.020,.005))
cloth = F.M.parts[-3]
# Sample shade on the same rings on both sides of the cloth.
P = cloth["P"]
shade = np.stack([np.min(np.linalg.norm(P[...,None,:]-ring,axis=-1),axis=-1) for ring in Q]).argmin(0)
cloth["col"] = np.ones_like(P)*folds[shade,-1,None]**1.7 * [1.4,.9,1.26]
# The lower return hangs over the sleeve and folds under the back point.
skirt = []
for t in np.linspace(0,1,3):
    hem = Q[-1].copy()
    hem[:,0] *= .89 + .14*t
    hem[:,2] *= .91 + .04*t - .21*t*np.minimum(v,0)**2
    hem[:,1] += .025 - (.017 + .063*u**4)*t + .055*t*np.minimum(v,0)**4
    skirt.append(hem)
F.cloth("mantle_return","capelet","Purple",skirt,.004,65,(0,.64,-.014),None)
for s in (1,-1):
    path = np.array([[s*x,y,z] for x,y,z in [
        (.085,.796,.042),(.074,.781,.074),(.059,.762,.101),
        (.044,.746,.116),(.023,.729,.118)]])
    F.add("hood_trim","capelet","Violet",*sweep(path,round_profile(8)*.0075))
c, n = v3(0,.712,.130), unit(v3(0,.31,1))
F.gem("brooch","capelet","Dark",c,n,UP,.033,.030,.009,"Silver",.013)
frame = F.M.parts[-1]
frame["col"] = np.ones_like(frame["P"])*np.clip(.74+frame["N"][...,1:2]*1.4-frame["N"][...,0:1]*.75,.24,1.9)
P,N = dome(c+n*.005,n,.015,.015,16,6)
# Colour the convex stone across its surface. The luminous core sits under the glaze.
F.add("brooch_orb","capelet","Orb",P,N)
P,N = dome(c+n*.005,n,.0167,.018,20,8)
l = np.clip(.52+33*(P[...,1:2]-.716)-9*P[...,0:1],0,1)
tone = (.07+1.24*l)*[.56,.055,1.55] + np.maximum(0,l-.61)*[.68,.29,0]
F.add("orb_glaze","capelet","Paper",P,N,col=tone,ao=.06)
F.add("glint","capelet","Paper",*dome(c+n*.022+v3(-.005,.004,0),n,.004,.0025,10,2),col=1.6)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    bell_sleeve(F, s, r=(0.043, 0.055, 0.071, 0.088), mat="Purple", inner="Dark", to=0.72, sag=0.044, cuff=("Violet", 0.0300, 0.0070), tris=620)
    F.arm(s, "Dark", r=(0.030, 0.029, 0.027, 0.024), wrinkles=0, tris=150, to=0.92)
    wrist_ring(F, s, 0.92, r=0.0310, w=0.0200)
bone_hand(F, -1, "open", scale=1.08)
bone_hand(F, 1, "loose", scale=1.08)

# ---------------------------------------------------------------- legs
F.trousers("Dark", hip_r=(0.086, 0.050, 0.072), r=(0.046, 0.050, 0.060, 0.072), folds=0.002, tris=620, to=0.62)
leave_away(F, "trousers", lambda c: c[:, 1] > 0.255)
for s in (1, -1):
    F.stomper(s, size=(0.73, 0.80, 0.72), mat="Boot", toe="Boot", sole="Boot", rivets=(), tint=(0.98, 0.80), tris=560)
    F.leg_ring("boot_shaft", s, "Boot", ((0.044, 0.190), (0.050, 0.170), (0.049, 0.130), (0.054, 0.098), (0.057, 0.070)), count=18)
    F.leg_ring("boot_band", s, "Band", ((0.046, 0.1660), (0.0570, 0.1670), (0.0590, 0.1580), (0.0560, 0.1500), (0.046, 0.1500)), count=22, notch=-0.012, low=(0.10, 0.12), width=1.6)
    F.leg_ring("boot_band", s, "Band", ((0.050, 0.1130), (0.0610, 0.1140), (0.0640, 0.1050), (0.0620, 0.0960), (0.050, 0.0960)), count=22, notch=-0.030, low=(0.0, 0.01), width=1.5)

# ---------------------------------------------------------------- book
open_tome(F, above_hand(F, 0.092, 0.040), page=(0.092, 0.150), rise=20, cover="Purple", metal_="Silver", emblem=[([(0.18, 0.0), (0.52, 0.34)], 0.020), ([(0.86, 0.0), (0.52, 0.34)], 0.020), ([(0.18, 0.0), (0.52, -0.34)], 0.020), ([(0.86, 0.0), (0.52, -0.34)], 0.020), ([(0.52, -0.15), (0.52, 0.17)], 0.036)])
F.save()
