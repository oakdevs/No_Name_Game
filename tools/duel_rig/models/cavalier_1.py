"""The outrider: silver helmet with golden brow and a big blue plume, chestnut curls, blue scarf, plain ash lance with ribbons.
He rides (horse_cavalier.py), without shield or cape; the left hand holds the reins."""
from beast import Rider
from parts import *

AT = lambda x, y, z: (0.713 * x, 0.906 + 0.713 * (y - 0.801), -0.007 + 0.713 * (z + 0.030))
PLUME = [(-0.004, 1.046, -0.040), (-0.030, 1.105, -0.080), (-0.085, 1.070, -0.150), (-0.118, 0.975, -0.190), (-0.124, 0.880, -0.195)]
SWORD = globals().get("SWORD", False)  # set by cavalier_1_sword.py, the same rider with another weapon
SKELETON = {
    "hip": (0.073, 0.569, -0.003), "knee": (0.092, 0.339, 0.017), "ankle": (0.111, 0.120, -0.013),
    "shoulder": (0.139, 0.803, -0.020), "neck": (0, 0.906, -0.007), "waist": 0.606,
    "elbow_r": (-0.207, 0.655, -0.034), "hand_r": (-0.278, 0.490, 0.022),   # hangs, the lance points forwards
    "elbow": (0.202, 0.653, -0.040), "hand": (0.236, 0.655, 0.145),         # reins
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.60 if SWORD else 0.84, "base": 0.10 if SWORD else 0.68},
    "chains": {"tabard0": ("hips", 4, [(0, 0.595, 0.118), (0, 0.48, 0.136), (0, 0.375, 0.143)]),
               "hairplume0": ("head", 5, [AT(*p) for p in PLUME])},
}
TINTS = {"Cloak": "#22398f", "Enamel": "#2c49a6", "Navy": "#1d2752", "Shirt": "#1c2344", "Leather": "#6d4032", "Glove": "#5c3427", "Boot": "#6d4032", "Sole": "#4b2c22", "Wood": "#7d4a2c"}

F = Rider("cavalier_1", SKELETON, {
    "Skin": painted("cavalier_1_face.png", 0.62, faces=4), "Hair": painted("cavalier_1_hair.png", 0.50, 0.08),
    "Steel": metal("#c1c0db"), "Gold": GOLD, "Sapphire": metal("#1c44c4", 0.14, 0.2, glow=0.25)},
    TINTS)

# ---------------------------------------------------------------- head
from head_cavalier_1 import build_head
H = F.head(scale=0.713)
build_head(F, H)
# Narrow only the separate cylinder below the portrait.
for part in F.M.parts:
    if part["name"] == "neck":
        part["P"][:,:,0] *= .79
        part["P"][:,:,2] = -.014 + .84*(part["P"][:,:,2]+.014)
        part["N"] = unit(part["N"] / [.79,1,.84])

# ---------------------------------------------------------------- trunk
F.trunk([(.557,.107,.088,.092),(.609,.100,.089,.091),(.666,.096,.092,.088),
         (.725,.112,.104,.096),(.767,.125,.110,.100),(.816,.118,.093,.096),
         (.857,.071,.065,.076)],power=2.18)
F.cuirass(0.590, 0.854,count=24)
arch = lambda y, k: (lambda a: y - k * (np.abs(a) / 62) ** 2)
F.trunk_plate("belly", 0.614, arch(0.690, 0.012), -80, 80, off=0.004, keel=0.004)
F.trunk_plate("breast", arch(0.684, 0.010), 0.828, -78, 78, off=0.009, keel=0.004)
for s in (1, -1):  # crossed golden lines
    F.trunk_band("cross", lambda a, s=s: 0.744 + 0.050 * (s * a) / 70, -70, 70, "Gold", 0.0085, 0.0040, 0.0125, 18)
# Blue strap from the left shoulder to the right hip, round the back again.
# Sink the strap ends into the cuirass under the belt and shoulder.
angle = np.linspace(-69, 64, 26)
height = .717 + .00148*angle + .000004*np.maximum(angle,0)**2
offset = .018 * smoothstep(.615,.664,height) * smoothstep(.830,.797,height)
path, normal = F.T.on(height, np.radians(angle), 0)
F.add("strap","torso","Enamel",*sweep(path+normal*offset[:,None],bar(.031,.0055,.3),normal,crease=42))
F.trunk_band("strap_back", lambda a: .838 - .0021*(a-134), 134, 239, "Enamel", .030, .0055, .006, 16)
p, n = F.T.on(np.array([.7516]), np.radians([22.]), .025)
F.disc("strap_clasp", "torso", "Gold", p[0], n[0], 0.0205, 0.0120)
F.belt(0.623, w=0.043, size=(0.034, 0.030))


# ---------------------------------------------------------------- scarf and collar
# Cross-section of three folds. The cloth turns under itself at each
# valley and runs down from the nape to the ring over the breastplate.
a = np.linspace(-np.pi,np.pi,32,endpoint=False)
sn, cs = np.sin(a), np.cos(a)
front = np.maximum(cs,0)**1.75
back = np.maximum(-cs,0)
folds = []
for width,depth,y,drop in [
    (.048,.061,.864,.006),(.064,.079,.877,.019),(.078,.092,.886,.031),
    (.088,.103,.882,.037),(.093,.110,.874,.043),(.092,.111,.865,.042),
    (.087,.106,.861,.041),(.102,.117,.863,.042),(.111,.123,.855,.043),
    (.112,.124,.846,.043),(.106,.119,.840,.042),(.100,.114,.838,.042),
    (.118,.125,.839,.043),(.126,.130,.830,.043),(.125,.129,.822,.043),
    (.114,.122,.815,.042),(.087,.095,.813,.041),(.052,.067,.828,.029)]:
    sag = (.008 + (.886-y)*.47)*back**2
    h = y - drop*front - sag - .004*sn
    folds.append(np.stack([width*sn,h,depth*cs*(1-.13*back)],1))
P = grid_tris(np.array(folds),flip=True,wrap_u=True,wrap_v=True)
F.add("cowl","chest","Cloak",P,corner_normals(P,66))
for name, a0, a1 in (("collar_l", 9, 178), ("collar_r", 182, 351)):
    a = np.radians(np.linspace(a0, a1, 13))
    G = np.array([np.stack([np.sin(a) * r, y - (.006+.012*t) * np.cos(a), np.cos(a) * (r + 0.004) - 0.012], -1) for r, y, t in ((0.054, 0.907, 1), (0.053, 0.876, 0.5), (0.055, 0.840, 0))])
    F.plate(name, "chest", G, "Navy", (0, 0.88, -0.03), 0.005, ("Gold", "tl" if a0 < 90 else "tr", 0.0085, 0.0045), back=True)
hit = v3(0,.815,.124)
n = unit(v3(0, 0.12, 1))
a = np.linspace(0, 2 * np.pi, 20, endpoint=False)[:, None]
F.add("scarf_ring", "chest", "Gold", *sweep(np.asarray(hit) + n * 0.006 + (v3(1, 0, 0) * np.cos(a) + np.cross(n, v3(1, 0, 0)) * np.sin(a)) * 0.0215, round_profile(6) * 0.0062, n, closed=True, crease=80))

# ---------------------------------------------------------------- arms
point = lambda q: -.012*np.cos(np.radians(q))**2 - .016*np.sin(np.radians(q))**2
PROFILE = [(.001,.067),(.042,.056),(.070,.029),(.082,-.011)]
for s in (1, -1):
    lean = (.19,.98,.02)
    F.shoulder_plate("under_lame",s,[(.047,-.066),(.050,-.094)],(-117,117),
                     region="uarm",lean=(-.24,.97,.09),center=(.021,0,-.004),nu=12,nv=3,dip=point)
    F.shoulder_plate("lame",s,[(.046,-.012),(.052,-.036),(.066,-.064)],(-122,122),
                     region="uarm",lean=(-.09,1,.04),center=(.026,0,-.002),nv=4,nu=15,dip=point,
                     trim=("Gold","lbr",.010,.0045))
    shell = F.shoulder_plate("pauldron",s,PROFILE,(-134,134),region="uarm",lean=lean,nu=17,
                     center=(.008,0,0),closed=True,
                     dip=lambda q: point(q)-.008*np.cos(np.radians(q)),
                     trim=("Gold","b",.010,.005),
                     rivets=[(.155,.84,.010),(.845,.84,.010)])
    ax, out, fwd = F.shoulder_frame(s,lean)
    c0 = F.j("uarm_" + TAG[s]) + v3(0.008 * s, 0, 0)
    prof = spline(np.array(PROFILE + [(0.098, -0.060)]), np.linspace(0, 1, 90))

    def cap(d, off):  # on the shoulder cap in a direction
        h, w = d @ ax, np.sqrt(np.maximum(1 - (d @ ax) ** 2, 0))
        return c0 + d * (np.interp(np.arctan2(h, w), np.arctan2(prof[:, 1], prof[:, 0])[::-1], np.hypot(prof[:, 0], prof[:, 1])[::-1]) + off)[:, None]
    normals = surface_normals(shell,c0-ax*.02)
    uv = [(.5+.345*t,.355+.485*abs(t)**2) for t in np.linspace(-1,1,19)]
    d = np.array([at(normals,u,v) for u,v in uv])
    arc = np.array([at(shell,u,v) for u,v in uv])
    F.add("pauldron_line","uarm","Gold",*sweep(arc+.001*d,half_round(.009,.0045,4),d,crease=60),side=TAG[s])
    n = unit(out * .80 + ax * .24 + fwd * .585)
    x = unit(fwd - n * (fwd @ n))
    y = np.cross(n, x)
    a = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    oval = lambda k, off: cap(unit(n + (x * np.cos(a) * 0.0195 + y * np.sin(a) * 0.013) * k / 0.050), off)
    G = np.array([oval(k, 0.0015 + 0.0085 * math.sqrt(1 - k * k)) for k in (1.0, 0.85, 0.6, 0.3, 0.001)])
    P = outward(grid_tris(G, wrap_u=True), c0)
    F.add("pauldron_gem", "uarm", "Sapphire", P, corner_normals(P, 70), side=TAG[s])
    F.add("pauldron_frame", "uarm", "Leather", *sweep(oval(1.06, 0.0020), round_profile(5) * 0.0036, n, closed=True, crease=80), side=TAG[s])
    F.arm(s, r=(0.030, 0.039, 0.035, 0.028), to=0.62, tris=320)
    F.vambrace(s, r=(0.051, 0.047, 0.034, 0.040), ridge="Gold", count=16, end=.735, crest=.024)
    F.fist(s, "Glove", 1.00, tris=850)

# ---------------------------------------------------------------- hips and legs
from parts_body_cavalier_1 import lower_body
lower_body(F)

# ---------------------------------------------------------------- lance or sword
if SWORD:  # a trooper's long blade
    F.sword(0.600, 0.070, half=0.0270, point=0.080)
    F.guard(span=0.098)
    F.grip(-0.096, 0.050, rows=8)
    F.ball_pommel(-0.120, 0.0225)
else:
    F.lathe("shaft", "Wood", [(0.0150, -0.345), (0.0150, -0.05), (0.0150, 0.225), (0.0145, 0.600)], 10)
    F.lathe("pommel", "Gold", [(0.0005, -0.408), (0.013, -0.403), (0.0225, -0.384), (0.0215, -0.368), (0.0150, -0.356), (0.0210, -0.352), (0.0210, -0.334), (0.0145, -0.330)], 14)
    F.lathe("ribbon_knot", "Cloak", [(0.0140, 0.570), (0.0190, 0.573), (0.0190, 0.594), (0.0140, 0.598)], 12)
    F.lathe("socket", "Gold", [(0.0140, 0.596), (0.0215, 0.600), (0.0215, 0.612), (0.0185, 0.616), (0.0185, 0.630), (0.0225, 0.634), (0.0225, 0.648), (0.0120, 0.652)], 14)
    F.lathe("spearhead", "Steel", [(0.0100, 0.640), (0.0120, 0.662), (0.0330, 0.702), (0.0200, 0.765), (0.0004, 0.840)], 4, crease=20)
    for ln, w, bend, ph in ((0.225, 0.040, 0.060, 0.0), (0.170, 0.036, 0.100, 2.0)):  # two ribbons, blown back along the shaft, broad side to the picture
        s_ = np.linspace(0, 1, 8)
        path = np.stack([0.012 * np.sin(s_ * 6 + ph) * s_, 0.584 - ln * s_, -(0.014 + bend * np.sin(s_ * 1.8) + 0.010 * np.sin(s_ * 7 + ph) * s_)], 1)
        way = np.gradient(path, axis=0)
        across = unit(np.cross(way, v3(1, 0, 0)))
        half_w = w / 2 * np.array([.5, .8, .95, 1.05, 1.15, 1.2, 1.25, 1.25])
        G = np.array([path + across * (half_w * q)[:, None] + way / np.linalg.norm(way, axis=1, keepdims=True) * (0.018 * q * (s_ > 0.9))[:, None] for q in (-1, 0, 1)])
        F.add("ribbon", "weapon", "Cloak", *sheet(F.wp(G), 0.0035, crease=70, center=F.wp((0.5, 0.4, 0))))

F.save()
