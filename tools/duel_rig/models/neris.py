"""Neris, the witch: tilted hat with raven's skull and herbs, sage-grey hair in two coils, green coat with golden leaves, lantern with a green flame."""
from parts import *
from parts_dancer import bare_arm
from parts_bodice import bodice, drop_sleeve
from parts_magic import open_hand
from parts_robe import bell_sleeve, collar, gown_chains, leave_away
from parts_witch import hanging_lantern, on_grid, ruffle, sprig
from parts_body_neris import depth_factor, section, petticoat, leg, back_waves, ring_hand

SKELETON = {
    "hip": (0.050, 0.560, -0.006), "knee": (0.081, 0.330, 0.011), "ankle": (0.107, 0.105, -0.012),
    "shoulder": (0.084, 0.806, -0.010), "elbow": (0.146, 0.649, -0.012), "hand": (.223,.547,.018), "hand_r": (-.218,.519,.015),
    "neck": (0, 0.921, -0.012), "waist": 0.660,
    "skirt": {"follow": 1.0, "swing": 0.40},
    # The lantern hangs from the right fist by a chain of its own; the weapon's axis runs along the ring in the fist.
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.060, "base": -0.060},
    "chains": {**gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.672, 0.122, (0.047, 0.040), (0.160, 0.165), joints=4, bulge=0.008),
               "lantern0": ("hand_r", 3, [(-0.218, 0.519, 0.015), (-0.218, 0.383, 0.015), (-0.218, 0.193, 0.015)]),
               "hair0": ("head", 5, [(0.050, 0.865, -0.120), (0.040, 0.765, -0.099), (0.012, 0.636, -0.076)]),
               "hair2": ("head", 5, [(-0.050, 0.865, -0.120), (-0.040, 0.765, -0.099), (-0.012, 0.636, -0.076)]),
               "hair3": ("head", 5, [(0.054, 0.875, 0.015), (0.074, 0.780, 0.085), (0.062, 0.655, 0.085)]),
               "hair4": ("head", 5, [(-0.054, 0.875, 0.015), (-0.074, 0.780, 0.085), (-0.062, 0.655, 0.085)])},
}
F = Fighter("neris", SKELETON, {
    "Skin": painted("neris_face.png", 0.60, 0.17, faces=4), "Hair": painted("neris_hair.png", 0.55, 0.08),
    "Green": matte("#2b3526", 0.80), "Dark": matte("#1f271f", 0.84), "Mauve": matte("#7a4f55", 0.82), "Lace": matte("#3b2929", 0.86),
    "Gold": GOLD, "Amber": metal("#ee7806", 0.14, 0.2, glow=0.30), "Boot": matte("#4e2e25", 0.56),
    "Bone": matte("#eccdb6", 0.66), "Leaf": matte("#8a8a22", 0.72, side_colour=False), "Petal": matte("#fbefe0", 0.75), "Lavender": matte("#8f6fa3", 0.75),
    "Thread": matte("#d9952a", 0.55),
    "Flame": matte("#7dff1c", 0.40, glow=1.0),
})

# ---------------------------------------------------------------- head
from head_neris import head_neris
# The profile builder mixes world and head coordinates. Size the complete
# assembly uniformly, including the hat, earrings and free locks.
head_neris(F, F.head(scale=0.80))
pivot = np.array(SKELETON["neck"])
for piece in F.M.parts:
    piece["P"] = pivot + .895 * (piece["P"] - pivot)

    # Fit the free lengths to the back, keeping their roots at the cuffs.
    X,Y,Z = piece["P"].transpose(2,0,1)
    if piece["region"] in ("dyn:hair3","dyn:hair4"):
        X *= 1-.18*smoothstep(.72,.60,Y)
        Z -= .056*smoothstep(.71,.59,Y)
        Y += .072*smoothstep(.820,.585,Y)

back_waves(F)

# Height, half width, front and rear of the fitted bodice.
F.trunk([(.585,.078,.062,.069), (.625,.065,.059,.061),
         (.696,.047,.050,.048), (.722,.054,.058,.050),
         (.757,.070,.079,.058), (.784,.075,.078,.063),
         (.812,.076,.055,.062), (.858,.042,.038,.046)], power=2.1)
bodice(F, "Green", .595, .856,
       [(0,.740),(10,.748),(28,.765),(45,.773),(62,.775),(85,.767),(150,.78),(180,.79)],
       .766, .026, .058, "Lace", .010, lace=True)
for s in (1,-1):
    p,m = F.T.on(np.linspace(.754,.666,13),np.radians(np.linspace(23,15,13))*s,.001)
    F.add("bodice_seam", "torso", "Gold", *sweep(p,half_round(.004,.002,3),m))
    p,m = F.T.on(np.linspace(.825,.774,12),np.radians(np.linspace(8,55,12))*s,.001)
    F.add("lace_strap","torso","Lace",*sweep(p,half_round(.006,.002,4),m))


def clasp(c, n, w=0.0160, h=0.0095, region="torso", flat=True):
    """Oval amber in a golden setting with a curl at each end."""
    n = unit(n)
    x = unit(np.cross(v3(0, 1, 0), n))
    y = np.cross(n, x)
    a = np.linspace(0, 2 * np.pi, 10, endpoint=False)[:, None]
    F.add("clasp_frame", region, "Gold", *sweep(c + x * np.cos(a) * w + y * np.sin(a) * h + n * 0.002, round_profile(4) * 0.0032, n, closed=True, crease=80))
    G = np.array([c + (x * np.cos(a) * w + y * np.sin(a) * h) * q + n * z for q, z in ((0.96, 0.001), (0.62, 0.0062), (0.01, 0.0082))])
    P = facing(grid_tris(G, wrap_u=True), np.broadcast_to(n, grid_tris(G, wrap_u=True).shape))
    F.add("clasp", region, "Amber", P, corner_normals(P, 60))
    for s in (1, -1):
        for u, r in ((1.42, 0.0044), (1.86, 0.0030)) if flat else ((1.42, 0.0036),):
            F.add("clasp_curl", region, "Gold", *dome(c + x * s * w * u, n, r, r * 0.8, 7, 2))
        if not flat:
            F.add("clasp_curl", region, "Gold", *dome(c + y * s * h * 1.40, n, 0.0036, 0.0030, 7, 2))


for y in (0.720, 0.682):
    p, m = F.T.on(np.array([y]), np.array([0.0]), 0.0075)
    clasp(p[0], m[0])
top = np.sin(np.radians(np.linspace(6, 354, 37)) * 13) * 0.0042
R = collar(F, [(.043,.044,.043,.882,-.009), (.039,.040,.041,.857,-.009),
               (.044,.048,.043,.839,-.008), (.050,.059,.055,.828,-.007)],
           "Lace", trim=None, slit=1.5, count=23)
p = R[0]
F.add("collar_lace", "chest", "Lace", *sweep(p + v3(0, 1, 0) * (np.abs(np.sin(np.linspace(0, 11 * np.pi, 23))) * 0.008)[:, None], round_profile(4) * [0.0055, 0.0040], unit(p - v3(0, 0.873, -0.024)), crease=80))
clasp(v3(0, 0.824, 0.0565), v3(0, 0.42, 1), 0.0110, 0.0145, "chest", flat=False)

# ---------------------------------------------------------------- skirts, from inside to outside

G = petticoat(F)
on = on_grid(G, (0, 0.45, 0))
u = lambda a: (a % 360) / 360


def front(q, G=G):
    """The seam of the skirt lies in the middle of the front: straight down on the ridge."""
    p = np.array([at(G, 0.0, b) for _, b in q])
    return np.stack([0 * p[:, 0], p[:, 1], p[:, 2] + 0.002], 1), np.broadcast_to(unit(v3(0, 0.28, 1)), p.shape).copy()


sprig(F, front, [(0, .969), (0, .920), (0, .868)], leaves=5, size=0.0350, w=0.0095, region="gown:skirt", spread=40, mat="Thread")
for a in (42, 128, 232, 318):
    s = 1 if a < 180 else -1
    sprig(F, on, [(u(a - 12 * s), .959), (u(a), .943), (u(a + 11 * s), .904)], leaves=5, size=0.0280, w=0.0080, region="gown:skirt", mat="Thread")
# Coat: open in front, its hem falls in a step to the longer back.
A = np.linspace(7, 353, 33)
AA = (A + 180) % 360 - 180
low = np.interp(np.abs(AA), [0, 8, 44, 62, 90, 140, 180], [0.527, 0.527, 0.487, 0.410, 0.365, 0.290, 0.267])
low = np.where(abs(AA)>90, .267+.098*(1+np.cos(np.radians(AA))), low)
G = []
for v in np.linspace(0, 1, 6):
    y = 0.673 + (low - 0.673) * v
    rx, rz = section(y, 0.006 + 0.023 * v)
    w = 0.006 * v * np.cos(np.radians(AA) * 8)
    open_ = np.radians(AA + np.sign(AA) * np.where(np.abs(AA) < 30, 8 * v * (1 - np.abs(AA) / 30), 0))
    G.append(np.stack([(rx + w) * np.sin(open_), y, (rz + w) * depth_factor(open_,y)], -1))
G = np.array(G)
F.cloth("coat", "gown:skirt", "Green", G, 0.005, 75, (0, 0.45, 0), ("Gold", "lbr", 0.0105, 0.0048))
on = on_grid(G, (0, 0.45, 0))
for s in (1, -1):
    k = lambda x: x if s > 0 else 1 - x
    sprig(F, on, [(k(.052), .18), (k(.046), .55), (k(.058), .84)], leaves=8, size=0.0234, w=0.0064, region="gown:skirt", tip=False, mat="Thread")
    sprig(F, on, [(k(.060), .86), (k(.105), .84), (k(.150), .76)], leaves=5, size=0.0222, w=0.0064, region="gown:skirt", mat="Thread")
    sprig(F, on, [(k(.190), .84), (k(.250), .86), (k(.300), .74)], leaves=5, size=0.0247, w=0.0069, region="gown:skirt", mat="Thread")
    sprig(F, on, [(k(.350), .84), (k(.410), .86), (k(.450), .70)], leaves=5, size=0.0250, w=0.0072, region="gown:skirt", mat="Thread")

# Shoulder cape with a golden hem over a mauve ruffle.
# The cape hangs from the chest with the outer arc lifting partway
# with each arm. Continue the sloping border across the back.
G = []
for v,(width,front_depth,back_depth,h) in enumerate([
        (.052,.054,.058,.855),(.085,.064,.069,.851),(.110,.069,.073,.845),
        (.128,.071,.074,.825),(.140,.072,.078,.795),(.146,.071,.080,.779),
        (.150,.069,.081,.769)]):
    t = v/6
    a = np.radians(np.linspace(52+20*min(3*t,1),308-20*min(3*t,1),25))
    c = np.cos(a)
    side = np.sin(a)

    y = h - .052*(1-t)**.7*side**2 + t*t*(.028*c - .008*c*c)
    fold = .0025*np.sin(3*np.pi*t+2*c)*np.sin(np.pi*t)
    G.append(np.stack([(width+fold)*side,y,
                       (np.where(c>0,front_depth,back_depth)+fold)*c-.009],-1))
G = np.array(G)
F.cloth("mantle","capelet","Green",G,.005,80,(0,.735,-.009),("Gold","lbr",.010,.004))
on = on_grid(G, (0, 0.72, -0.012))
for s in (1, -1):
    k = lambda x: x if s > 0 else 1 - x
    sprig(F, on, [(k(.025), .80), (k(.090), .86), (k(.150), .78)], leaves=5, size=0.019, w=0.005, spread=38, mat="Thread")
    sprig(F, on, [(k(.340), .80), (k(.260), .86), (k(.185), .78)], leaves=5, size=0.020, w=0.005, spread=38, mat="Thread")
def frill(a):
    c = np.cos(np.radians(a))
    return ((.140+0*c,.066-.012*c,.783+.025*c-.008*c*c),
            (.159+0*c,.075-.012*c,.737+.028*c-.008*c*c))

ruffle(F, "ruffle_top", "capelet", "Mauve", 72, 288, frill,
       waves=12, depth=.005, drop=.003, nu=37, nv=3, center=(0,.74,-.008))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    bell_sleeve(F, s, mat="Green", r=(0.026, 0.025, 0.031, 0.041), to=0.76, sag=0.012, cuff=("Gold", 0.010, 0.004), inner="Lace", lining=.065, tris=302)
    F.arm(s, "Skin", r=(0.012, 0.013, 0.017, 0.016), wrinkles=0, tris=140, to=0.90, uv=0.004)
    el, wr, fa, out, side = F.forearm_frame(s)
    a = np.linspace(0, 2 * np.pi, 15, endpoint=False)[:, None]
    o = out * np.cos(a) + side * np.sin(a)
    F.add("wrist_lace", "farm", "Lace", *sweep(el + (wr - el) * 0.80 + o * 0.0210 + fa * np.cos(a * 5) * 0.003, round_profile(5) * [0.0090, 0.0050], o, closed=True, crease=80), side=TAG[s])
    # A branch of golden leaves on the outside of the sleeve.
    L = np.linalg.norm(wr - el) * 0.76
    down = unit(v3(0, -1, 0) + fa * fa[1])

    def on(q, el=el, fa=fa, out=out, side=side, L=L, down=down):
        g, h = np.radians(q[:, 0] + (48 if side[2] > 0 else -48)), q[:, 1] * L  # a little to the front
        o = out * np.cos(g)[:, None] + side * np.sin(g)[:, None]
        r = np.interp(h, [0, L * 0.5, L], [0.023, 0.031, 0.041]) + 0.0025
        return el + fa * h[:, None] + down * (0.012 * smoothstep(0, L, h))[:, None] + o * r[:, None], o
    for g in (1, -1):
        sprig(F, on, [(4 * g, .78), (42 * g, .82), (66 * g, .62)], leaves=5, size=0.0210, w=0.0060, region="farm", side=TAG[s], mat="Thread", sink=0.16)
    sprig(F, on, [(0, .84), (3, .50), (-4, .14)], leaves=5, size=0.0210, w=0.0060, region="farm", side=TAG[s], mat="Thread", sink=0.16)
# Terminate the inner arm inside the bell, and the green sleeve
# inside the shoulder, clear of the flexing top of the mantle.
for part in F.M.parts:
    if part["name"]=="sleeve" and part["mat"]=="Skin":
        part["name"]="inner_arm"
leave_away(F,"inner_arm",lambda p:p[:,1]>.660)
for s in (1,-1):
    bare_arm(F,s,r=(.025,.015,.013,.011),neck=(.037,.820,-.008),slope=(.022,.016),to=.13,tris=232)
    drop_sleeve(F,s,'Green','Gold',.042,.027)

# The left hand is open, the right one holds the ring of the lantern.
keep = F.bones["weapon"], F.table["weapon"]
el, wr, fa = F.forearm_frame(1)[:3]
z = unit(fa + v3(-.42,0,0))
y = unit(v3(-0.75, 0.1, 0.65) - z * (v3(-0.75, 0.1, 0.65) @ z))
F.bones["weapon"] = (wr, np.stack([np.cross(y, z), y, z], 1))
open_hand(F, 1, "Skin", 0.69, tris=498, nails="Dark")
F.bones["weapon"] = keep[0]
ring_hand(F)
hanging_lantern(F, F.j("hand_r") + v3(0, 0.0, 0.0), axis=(1, 0, 0))

# ---------------------------------------------------------------- legs
for s in (1, -1):
    leg(F, s)
F.save()
