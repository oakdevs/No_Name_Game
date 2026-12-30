"""Seren, the night ranger: silver-violet hair with a straight fringe, a high ponytail in waves, navy mantle and cape with silver hems under a moon clasp, recurved bow with silver horns."""
from parts import *
from parts_bow import arrow, bow, bow_table, quiver
from parts_finery import strap
from parts_magic import crescent
from parts_robe import collar
from parts_witch import on_grid
from parts_body_seren import sleeve, coat, glove_hand, leg, bracer_bands, drape, cloak

S, NECK = 0.744, v3(0, 0.928, -0.008)
LIMB = [(0.0, 0.0), (0.075, 0.003), (0.160, 0.021), (0.240, 0.000), (0.300, -0.036), (0.352, -0.073)]
SKELETON = {
    "hip": (0.055, 0.543, 0.021), "knee": (0.078, 0.360, 0.012), "ankle": (0.100, 0.102, -0.012),
    "shoulder": (0.091, 0.782, 0.002), "elbow": (0.146, 0.670, -0.028), "hand": (0.211, 0.525, 0.003),
    "neck": tuple(NECK), "waist": 0.640,
    "weapon": bow_table(LIMB, -0.077),
    "cape": [(0.046, 0.792, -0.070), (0.126, 0.580, -0.115), (0.212, 0.205, -0.124)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.632, 0.082), (0, 0.51, 0.104), (0, 0.380, 0.112)]),
               "tail0": ("head", 6, [(0.004, 1.040, -0.130), (0.010, 0.920, -0.165), (0.010, 0.790, -0.185), (0.006, 0.640, -0.180)]),
               "hair3": ("head", 5, [(0.060, 0.905, 0.045), (0.072, 0.820, 0.108), (0.068, 0.700, 0.120)]),
               "hair4": ("head", 5, [(-0.060, 0.905, 0.045), (-0.072, 0.820, 0.108), (-0.068, 0.700, 0.120)])},
}
F = Fighter("seren", SKELETON, {
    "Skin": painted("seren_face.png", 0.60, 0.17, faces=4), "Hair": painted("seren_hair.png", 0.52, 0.10),
    "Cloak": matte("#232e60", 0.82), "Tunic": matte("#212746", 0.80), "Blue": matte("#3b5a7e", 0.80), "Dark": matte("#23232f", 0.62),
    "Silver": metal("#cbc4d2", 0.34, 0.45), "Leather": matte("#7d4b2d", 0.60), "Boot": matte("#734429", 0.58), "Sole": matte("#54331f", 0.72),
    "Wood": matte("#262a4a", 0.42), "String": matte("#ece8f2", 0.7), "Fletch": matte("#5c94e2", 0.72),
})

# ---------------------------------------------------------------- head

from head_seren import head

head(F, F.head(scale=S))
# Lengthen the fall below the tie, keeping the existing locks and their UVs.
for piece in F.M.parts:
    if piece["region"] == "dyn:tail0":
        P = piece["P"]
        t = np.clip((.976-P[...,1])/.226,0,1)
        P[...,1] -= .105*t**1.45
        P[...,2] -= .033*t
        # Broaden the returning locks and turn the tips away from the quiver.
        a = np.clip((.864-P[...,1])/.228,0,1)
        P[...,0] *= 1+.68*a*a
        P[...,0] += a*(.039*np.sin(9*a)-.010)
        # The central lock hooks back underneath the outer wave.
        if P[...,1].min()<.65:
            P[...,0] -= .065*a**8
            P[...,1] += .022*a**12
        P[...,2] -= .012*a*np.sin(10*a)
        piece["N"] = corner_normals(P,115)

# ---------------------------------------------------------------- body
F.trunk([
    (.510,.090,.063,.065), (.560,.086,.066,.071), (.596,.073,.061,.058),
    (.630,.060,.056,.046), (.660,.058,.060,.044), (.688,.062,.061,.050),
    (.717,.068,.073,.056), (.746,.076,.086,.062), (.768,.081,.086,.065),
    (.800,.086,.066,.065), (.831,.077,.049,.059), (.866,.040,.032,.043)
], power=2.15)
F.cuirass(.567, .866, "Tunic", rows=16, count=16)
for s in (1, -1):
    p, n = F.T.on(np.linspace(0.790, 0.681, 8), np.radians(np.interp(np.linspace(0, 1, 8), [0, .5, 1], [40, 37, 32])) * s, 0.0006)
    F.add("seam", "torso", "Silver", *sweep(p, half_round(0.0036, 0.0020, 3), n))
F.belt(0.659, mat="Dark", w=0.035, off=0.007, buckle=None)
c = F.T.on(np.array([0.659]), np.array([0.0]), 0.0190)[0][0]
F.add("buckle", "torso", "Silver", *sweep(np.array([c + v3(0, 0.022, 0), c, c - v3(0, 0.022, 0)]), bar(0.010, 0.007, 0.35, 0.8), v3(0, 0, 1), crease=38))
collar(F, [(.052,.058,.054,.898,-.002), (.050,.055,.051,.879,-.003),
           (.051,.055,.050,.864,.005), (.060,.063,.055,.840,.005)],
       "Cloak", slit=10, deep=.018, count=25, trim=("Silver",.006,.003))
a, y = np.linspace(46, -70, 11), np.linspace(0.806, 0.669, 11)
p, n = F.T.on(y, np.radians(a), 0.0035)
strap(F, p, n, 0.022, 0.0045, "Leather")

# Blue skirt in two halves, tabard with a moon, two flaps of leather on each hip.
for s in (1, -1):
    coat(F, s)
# Round the sides of the panel back around the thighs. The embroidery
# follows the same section, including where the fabric curves away.
u,t = np.meshgrid(np.linspace(-1,1,11),np.linspace(0,1,9))
y = .649-.224*t-.050*(1-abs(u))*smoothstep(.55,1,t)
x = u*(.030+.025*t)
def panel_depth(x,y):
    z = np.interp(y,[.37,.45,.51,.56,.65],[.110,.113,.114,.101,.076])
    return z - (np.sqrt(x*x+.012**2)-.012)*np.interp(y,[.43,.54,.65],[.93,.63,.26])
G = np.stack([x,y,panel_depth(x,y)],-1)
F.cloth("tabard","dyn:tabard0","Blue",G,.004,65,(0,.52,0),("Silver","lbr",.006,.0025))
crescent(F,v3(.003,.480,.115),v3(0,0,1),v3(0,1,0),.030,turn=72,depth=.007,hollow=.79,shift=.42,mat="Silver",region="dyn:tabard0")
moon = F.M.parts[-1]
P = moon["P"]
P[...,2] += panel_depth(P[...,0],P[...,1])-.113
moon["N"] = corner_normals(P,60)

# Mantle with silver hem, a second silver line that runs from the clasp over the shoulders, the long cape.
G = drape(F)
on = on_grid(G, (0, 0.78, -0.014))
u = np.linspace(0.0, 1.0, 30)
v = .56-.10*np.cos(2*np.pi*u)
p, n = on(np.stack([u, v], -1))
F.add("mantle_line", "capelet", "Silver", *sweep(p + n * 0.0015, half_round(0.0060, 0.0028, 4), n))
c, nn = v3(0, 0.832, 0.103), unit(v3(0, 0.42, 1))
crescent(F, c, nn, v3(0, 1, 0), 0.0265, turn=78, depth=0.0075, hollow=0.72, shift=0.44, mat="Silver", region="capelet", name="clasp", back=True)
F.add("clasp_bed", "capelet", "Cloak", *dome(c - nn * 0.019, nn, 0.0240, 0.020, 16, 4))
cloak(F)
# ---------------------------------------------------------------- arms
for s in (1, -1):
    sleeve(F, s)
    F.vambrace(s, r=(.038,.033,.026,.023), start=.005, end=.75, crest=0, notch=0,
               trims=(("Silver",.011,.005),("Silver",.010,.004)), mat="Leather", count=14, rows=4)
    bracer_bands(F,s)
    glove_hand(F,s)
    leg(F,s)

# ---------------------------------------------------------------- quiver and bow
low, high = v3(-0.030, 0.630, -0.158), v3(-0.146, 0.846, -0.134)


def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h) in enumerate(((-.018, .012, .100), (.006, .017, .112), (.022, -.002, .098), (-.010, -.008, .118), (.010, -.015, .106))):
        w = unit(d + x * u * 7 + y * v * 7)
        arrow(add, mouth + x * u + y * v + w * h, -w, x + y * 0.3 * i, h + 0.030, shaft_=("Wood", 0.0042), fletch=(("Fletch", 20), ("Fletch", 140), ("Fletch", 260)), size=(0.060, 0.0150), head=None, ring=None, back=-0.004, sides=4)


n, x, d = quiver(F, low, high, (0.0330, 0.0385), "Tunic", trim="Silver", bands=(0.02, 1.0), arrows=(shafts,), out=(-0.45, 0, -1), inside="Dark")
L = np.linalg.norm(high - low)
rq = lambda v: 0.0330 + 0.0055 * v
shell = lambda g, v, up: low + d * v * L + (n * math.cos(g) * 0.92 + x * math.sin(g)) * (rq(v) + up)
g_ = np.linspace(0, 2 * np.pi, 18, endpoint=False)
band = np.array([shell(g, .80 + .035 * math.sin(g), 0.0004) for g in g_])
F.add("quiver_strap", "chest", "Leather", *sweep(band, bar(0.0230, 0.0050, 0.3), unit(band - (low + d * .80 * L)), closed=True, crease=45))
Q = np.array([[shell(g, v0 + (v1 - v0) * k - (0.10 * (1 - abs(g) / .62) * k ** 3), 0.0035) for g in np.linspace(-.62, .62, 7)] for v0, v1 in ((.70, .24),) for k in np.linspace(0, 1, 6)])
F.plate("quiver_panel", "chest", Q, "Blue", low + d * .5 * L, 0.0035, trim=("Silver", "lbr", 0.0060, 0.0028))
crescent(F, shell(0, .50, 0.0045), n, d, 0.0150, turn=60, depth=0.0040, hollow=0.78, shift=0.42, mat="Silver", region="chest", name="quiver_moon", rows=11)
bow(F, LIMB, w=(0.0125, 0.0130, 0.0075), d=(0.0130, 0.0150, 0.0080), grip_="Leather", rings=None, tips=None, string=(-0.077, 0.0017), grip_y=(-0.052, 0.052), steps=15, string_mat="String")
line = spline(np.array(LIMB, float), np.linspace(0, 1, 60))
W = F.bones["weapon"][1]


def sleeve_on_limb(name, y0, y1, grow, region, rows=3):
    """Silver sleeve round the limb between two heights, on both ends of the bow."""
    for s in (1, -1):
        t = np.linspace(y0, y1, rows)
        z = np.interp(t, line[:, 0], line[:, 1])
        k = np.interp(t, line[:, 0], np.linspace(0, 1, 60))
        w = np.stack([np.interp(k, [0, .5, 1], q) for q in ((0.0125, 0.0130, 0.0075), (0.0130, 0.0150, 0.0080))], 1)
        g = np.array(grow)[:, None] if np.ndim(grow) else grow
        a = np.linspace(0, 2 * np.pi, 10, endpoint=False)
        F.add(name, region, "Silver", *sweep(F.wp(np.column_stack([0 * t, t * s, z])), np.stack([np.cos(a), np.sin(a)], 1), W[:, 2], scale=w * g, crease=50))


for y in (0.055, 0.074):
    sleeve_on_limb("bow_ring", y, y + 0.012, 1.24, "bow", 2)
sleeve_on_limb("bow_fitting", 0.196, 0.207, 1.30, "bow", 2)
sleeve_on_limb("bow_fitting", 0.205, 0.236, (1.20, 1.14, 0.90), "bow")
for s in (1, -1):  # horns that curl over at both ends
    q = spline(np.array([(0.326, -0.054), (0.352, -0.0745), (0.374, -0.0860), (0.394, -0.0850), (0.404, -0.0720), (0.402, -0.0620)]), np.linspace(0, 1, 9))
    F.add("bow_horn", "bow", "Silver", *sweep(F.wp(np.column_stack([0 * q[:, 0], q[:, 0] * s, q[:, 1]])), round_profile(8), W[:, 0], scale=np.interp(np.linspace(0, 1, 9), [0, .15, .45, 1], [0.0098, 0.0115, 0.0100, 0.0006]), crease=70))
F.save()
