"""Grommash, warlord of the orcs: tilted helmet, red beard in three gold rings, great fur shawl, red cape, broad axe."""
from parts_fur import strokes
from parts_orc import *

SKELETON = orc_table(shoulder=(.211, .731, -.027), elbow=(.263, .556, -.035),
                     hand=(.302, .381, .012), neck=(0, .800, .008), waist=.551,
                     hip=(.094, .449, -.005), knee=(.112, .253, .012), ankle=(.121, .100, 0),
                     tip=(0.335, 0.075), base=(0.110, 0.115),
                     cape=[(.128, .773, -.132), (.210, .455, -.105), (.240, .142, -.023)],
                     chains={"tabard0": ("hips", 4, [(0, .451, .216), (0, .312, .252), (0, .162, .172)]), "hair0": ("head", 3, [(0, 0.780, 0.150), (0, 0.730, 0.156), (0, 0.670, 0.156)])})
SKELETON["skirt"] = {"follow": .71}
F = Orc("orc_warlord", SKELETON, {
    "Skin": painted("orc_warlord_face.png", 0.58, 0.05, faces=4), "Hair": painted("orc_warlord_hair.png", 0.60, 0.05), "Fur": painted("orc_warlord_fur.png", 0.85, 0.05),
    "Steel": metal("#a69a9b", 0.38, 0.70), "Plate": metal("#554c51", 0.52, 0.45), "Gold": GOLD, "Cloth": matte("#8e1f1e", 0.76), "Dark": matte("#3a2d2e", 0.78),
    "Strap": matte("#6b3022", 0.62), "Ivory": matte("#efdcb4", 0.42), "Wrap": matte("#7a2a20", 0.72),
})
SKIN = "#bb8339"
BEARD = "#5a2416"

# ---------------------------------------------------------------- head
from head_orc_warlord import build_head
H = F.orc_head(up=.034, ahead=.030)
build_head(F, H)
strokes(F.picture("orc_warlord_fur.png"), root="#a5683f", body="#bd7e4e", light="#d59b69", tip="#e6b888", contrast=0.12, hairs=2200)

# ---------------------------------------------------------------- trunk
F.trunk([(.353,.080,.094,.060), (.382,.134,.141,.107), (.410,.151,.175,.125), (.437,.165,.222,.133), (.468,.174,.228,.139),
         (.512,.181,.223,.144), (.561,.186,.210,.151), (.617,.194,.188,.161),
         (.700,.196,.166,.163), (.760,.182,.140,.148), (.810,.135,.106,.119),
         (.851,.091,.090,.085)], power=2.12)
F.bare_trunk(.353,.851,"Plate",rows=18,count=24)
arch = lambda q: 0.594 - 0.070 * np.abs(np.sin(np.radians(q))) ** 1.2
F.trunk_band("breast_trim", arch, -180, 180, "Gold", 0.0150, 0.0065, off=0.002, n=32, round_=True, closed=True)
F.trunk_band("waist_trim", lambda q: 0.451 + 0.046 * np.abs(np.sin(np.radians(q))) ** 1.5, -180, 180, "Gold", 0.0170, 0.0070, off=0.002, n=32, round_=True, closed=True)
for a in (-62, -21, 21, 62):
    p, n = F.skin_at(np.array([0.504]), np.array([D(a)]), 0.0)
    F.add("breast_rivet", "torso", "Gold", *dome(p[0], n[0], 0.0140, 0.0110, 10, 3))
F.add("belt_plate", "torso", "Gold", *sweep(F.skin_at(np.full(7, 0.449), np.radians(np.linspace(-19, 19, 7)), 0.008)[0], bar(0.028, 0.012, 0.3), F.skin_at(np.full(7, 0.449), np.radians(np.linspace(-19, 19, 7)), 0.0)[1], crease=40))

# ---------------------------------------------------------------- fur shawl, clasp, strap
from parts_body_orc_warlord import mantle, panels, shoulder_locks, hands, cloak
mantle(F)
shoulder_locks(F)
c, n = v3(-.096, .665, .228), unit(v3(-0.36, 0.05, 1))
F.disc("clasp", "torso", "Gold", c, n, 0.046, 0.013)
x = unit(np.cross(UP, n))
for i in range(8):
    d = x * math.cos(i * math.pi / 4) + np.cross(n, x) * math.sin(i * math.pi / 4)
    F.add("clasp_stud", "torso", "Gold", *dome(c + d * 0.036 + n * 0.006, n, 0.0052, 0.0050, 6, 2))
way = np.array([(-.095,.668,.221),(-.109,.600,.201),(-.126,.543,.195),
                (-.144,.445,.213),(-.160,.376,.221),(-.170,.323,.206)])
q = spline(way, np.linspace(0, 1, 11))
nn = np.broadcast_to(unit(v3(-0.55, 0.05, 1)), q.shape)
# A common ring in the hips-only interval joins the chest strap
# to the loose end that travels on the right hip plate.
q[5,1] = .490
profile = np.array([[.020,-.005],[.020,.006],[.017,.008],
                    [-.017,.008],[-.020,.006],[-.020,-.005]])
P, N = sweep(q,profile,nn,crease=42)
upper = P[...,1].mean(axis=1) > .490
F.add("sling_top","torso","Strap",P[upper],N[upper])
F.add("sling","robe","Strap",P[~upper],N[~upper],side="r")
F.loop("sling_buckle", "torso", "Gold", q[4] + nn[0] * 0.004, nn[0], q[3] - q[5], (0.034, 0.031), 0.0125, 0.0095)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sh, el, wr = (F.j(b + TAG[s]) for b in ("uarm_", "farm_", "hand_"))
    F.bare_arm(s, r=(0.078, 0.066, 0.054, 0.042), mat="Cloth", tris=360, to=0.64, wrinkles=0.0035, top=(.45,"Fur",.16))
    F.limb_wrap(s, sh, el, 0.62, 0.84, (0.084, 0.080), "Cloth", "uarm", folds=1, count=16, h=0.006, name="sleeve_hem")
    F.vambrace(s, r=(0.079, 0.075, 0.069, 0.065), start=.040, end=.645, count=16, rows=4, crest=0.0, notch=0.0, trims=(("Gold", 0.0230, 0.0095), ("Gold", 0.0210, 0.0100)), mat="Plate")
    _, _, fa, o, side = F.forearm_frame(s)
    L_ = np.linalg.norm(wr - el)
    for g in range(-150, 180, 60):
        d = o * math.cos(D(g)) + side * math.sin(D(g))
        F.add("bracer_stud", "farm", "Gold", *dome(el + fa * L_ * 0.265 + d * 0.073, d, 0.0135, 0.0105, 9, 2), side=TAG[s])
    hands(F,s,wr,fa)

# ---------------------------------------------------------------- hips and legs
F.trousers("Dark", hip_r=(0.143, 0.057, 0.100), r=(0.058, 0.057, 0.062, 0.060), tris=850, folds=0.002, puff=.002)
for s in (1, -1):
    panels(F, s)
    F.leg_ring("boot_top",s,"Gold",((.076,.207),(.084,.210),(.088,.205),(.088,.188),(.084,.183),(.074,.185)),turn=0,count=16,region="shin")
    cuff = F.M.parts[-1]
    pivot = np.array([s*.115,.196,.007])
    cuff["P"] = (cuff["P"]-pivot) @ rot((1,0,0),-11).T + pivot - [0,0,.004]
    cuff["N"] = corner_normals(cuff["P"],55)
    F.leg_ring("boot_shaft",s,"Plate",((.079,.204),(.081,.179),(.079,.151),(.077,.119),(.076,.084)),turn=15,deep=.90,shift=-.014,count=16,region="boot")
    toe = rot(UP,15*s)[:,2]
    shaft = F.M.parts[-1]
    q = shaft["P"]
    depth = (q-F.j("foot_"+TAG[s])) @ toe
    q -= (.032*smoothstep(.006,.062,depth)*smoothstep(.21,.144,q[...,1]))[...,None]*toe
    shaft["N"] = corner_normals(q,55)
    first = len(F.M.parts)
    F.stomper(s, turn=15, size=(1.075,1.02,1.015), top=.094, shift=.001, tris=344, mat="Plate", toe="Steel", sole="Plate", rivet_mat="Gold", rivets=(28, 152), strap=False, tint=(0.80, 0.80))
    # Leave room for ankle flexion on top of the instep. Shorten the
    # cap from its seam, keeping the rivets on it and its nose on the sole.
    for part in F.M.parts[first:]:
        if part["name"] == "boot":
            part["region"] = "foot"
        if part["name"].startswith("toe_"):
            q = part["P"]
            depth = (q - F.j("foot_"+TAG[s])) @ toe
            q += (.022*smoothstep(.169,.097,depth))[...,None]*toe
            part["N"] = corner_normals(q,60)

u,t=np.meshgrid(np.linspace(-1,1,9),np.linspace(0,1,7))
flap=np.stack([u*(.056+.035*t),.448-.242*t-.034*(1-abs(u))*t**3,
               .241+.020*np.sin(np.pi*t)-.069*t**6-(.009+.002*t)*u**2+.003*t*np.cos(6*u)],-1)
# Turn the lining inwards under the hem. Both faces follow the flap.
for side in (0,-1):
    seam = flap[-3:,side]
    fold = np.array([seam, seam*[.67,1,1]+[0,-.021,-.010],
                     [[seam[0,0]*.45,.244,.166],[seam[1,0]*.32,.232,.081],
                      [seam[2,0]*.29,.203,.069]]])
    F.cloth("tabard_fold","dyn:tabard0","Cloth",fold,.004,65,(0,.26,.14))
F.cloth("tabard","dyn:tabard0","Cloth",flap,.006,65,(0,.3,0),("Gold","lbr",.016,.005))

# ---------------------------------------------------------------- cape
cloak(F)

# ---------------------------------------------------------------- axe (the drawn shaft is lengthened so that both hands find room)
F.grip(-0.440, 0.128, r=0.0240, mat="Wrap", pitch=0.036, sides=10, groove=0.0030, rows=40)
F.lathe("pommel", "Plate", [(0.0004, -0.500), (0.0220, -0.494), (0.0330, -0.480), (0.0360, -0.464), (0.0330, -0.448), (0.0240, -0.436)], 14, squash=0.80)
F.lathe("axe_collar", "Steel", [(0.0230, 0.118), (0.0400, 0.118), (0.0430, 0.124), (0.0400, 0.130), (0.0390, 0.152), (0.0420, 0.158), (0.0400, 0.166), (0.0230, 0.168)], 14)
W = F.bones["weapon"][1]
for s in (1, -1):
    n = W[:, 0] * s
    F.add("pommel_boss", "weapon", "Gold", *dome(F.wp((0.0255 * s, -0.466, 0)), n, 0.0190, 0.0130, 12, 3))
for d in range(6):
    n = W @ v3(math.cos(D(60 * d)), 0, math.sin(D(60 * d)))
    F.add("collar_rivet", "weapon", "Gold", *dome(F.wp((0, 0.141, 0)) + n * 0.0385, n, 0.0085, 0.0065, 8, 2))
k = lambda px, py: (0.392 - (py - 20) * 0.00070, (1345 - px) * 0.00070)
EDGE = [k(*q) for q in ((1450, 22), (1330, 42), (1232, 125), (1178, 235), (1166, 330), (1184, 403))]
BACK = [k(*q) for q in ((1446, 26), (1330, 78), (1262, 155), (1222, 250), (1212, 325), (1187, 398))]
SPINE = [k(*q) for q in ((1440, 32), (1398, 75), (1385, 120), (1402, 158), (1445, 180), (1445, 210), (1402, 238), (1380, 285), (1376, 336), (1300, 336), (1296, 300), (1262, 292), (1222, 325), (1190, 396))]
body = np.concatenate([spline(np.array(BACK), np.linspace(0, 1, 13)), np.array(SPINE)[::-1]])
F.flat_blade("axe", "Plate", body, 0.0125, border=("Steel", 0.0085, 0.0030), runs=[(18, 26)])
F.crescent(EDGE, BACK, [(a + 0.002 * (0.24 - a), b * 0.97 - 0.004) for a, b in BACK], thick=(0.0120, 0.0135, 0.0085, 0.0003), mats=("Steel", "Steel"), rows=17, name="axe_bevel")
F.block("axe_horn", "Steel", k(0, 212)[0], k(0, 178)[0], k(1470, 0)[1], k(1440, 0)[1], 0.0140, 0.003, chamfer=0.10)
F.save()
