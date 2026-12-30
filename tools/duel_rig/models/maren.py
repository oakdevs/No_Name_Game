"""Maren, the sorceress: long violet waves under a silver circlet, indigo robe with a pointed mantle, crystal staff, book at the belt."""
from parts import *
from parts_finery import lens_brooch, open_diamonds
from parts_robe import cape_border, collar, gown_chains, leave_away
from parts_woman import lady
from parts_tome import loose_hand
from parts_body_maren import leg, skirt, grip, sleeve
from parts_staff import crystal_head, ferrule, shaft, tome

SKELETON = {
    "hip": (0.054, 0.555, 0.009), "knee": (0.080, 0.350, 0.013), "ankle": (0.100, 0.102, -0.012),
    "shoulder": (0.092, 0.782, -0.001), "elbow": (0.165, 0.666, -0.042), "hand": (0.242, 0.515, -0.008),
    "elbow_r": (-0.145, 0.665, -0.023), "hand_r": (-0.223, 0.514, -0.005),
    "neck": (0, 0.930, -0.006), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": 0.93},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.480, "base": 0.400},
    "cape": [(0.085, 0.800, -0.085), (0.127, 0.600, -0.076), (0.220, 0.185, -0.080)],
    "chains": {"tabard0": ("hips", 4, [(0, 0.640, 0.067), (0, 0.45, 0.131), (0, 0.290, 0.162)]),
               **gown_chains("flap", (-146, -88, -25, 25, 88, 146), 0.640, 0.235, (0.070, 0.058), (0.188, 0.145), joints=4, bulge=0.012),
               "hair0": ("head", 5, [(0.070, 0.965, -0.100), (0.110, 0.830, -0.160), (0.075, 0.650, -0.180)]),
               "hair1": ("head", 5, [(0.000, 0.965, -0.130), (0.000, 0.820, -0.175), (0.000, 0.640, -0.190)]),
               "hair2": ("head", 5, [(-0.070, 0.965, -0.100), (-0.110, 0.830, -0.160), (-0.075, 0.650, -0.180)]),
               "hair3": ("head", 5, [(0.095, 0.950, -0.020), (0.135, 0.860, 0.030), (0.140, 0.760, 0.060)]),
               "hair4": ("head", 5, [(-0.095, 0.950, -0.020), (-0.150, 0.850, 0.030), (-0.175, 0.745, 0.055)])},
}
F = Fighter("maren", SKELETON, {
    "Skin": painted("maren_face.png", 0.60, 0.17, faces=4), "Hair": painted("maren_hair.png", 0.62, 0.06),
    "Robe": matte("#271b5c", 0.80, side_colour=False), "Violet": matte("#7432b0", 0.70, glow=0.05), "Dark": matte("#2a2038", 0.85),
    "Gold": GOLD, "Silver": metal("#c9c2d2", 0.28), "Amethyst": metal("#9a34f0", 0.14, 0.2, glow=0.35),
    "Leather": matte("#5c3626", 0.60), "Boot": matte("#4c2d23", 0.56), "Sole": matte("#4a2c22", 0.75), "Paper": matte("#f0dcb8", 0.8),
})

# ---------------------------------------------------------------- head
# Outline of the drawn face: height, half width.
FACE = ((0.7735, 0.0080), (0.7800, 0.0265), (0.7900, 0.0400), (0.8000, 0.0480), (0.8100, 0.0545), (0.8200, 0.0590), (0.8300, 0.0625), (0.8450, 0.0665), (0.8600, 0.0690), (0.8800, 0.0710), (0.9000, 0.0705), (0.9200, 0.0680), (0.9500, 0.0600))
H = F.head(scale=0.80, **lady(FACE))
from head_maren import maren
maren(F, H)


# Place the painted head and the flowing hair together about the eye plane.
for part in F.M.parts:
    part["P"][:] = (part["P"] - [0,.9794,.0056])*.94 + [0,.990,.016]

    # Seat the existing hanging waves against the mantle below the nape.
    if part["region"] in ("dyn:hair0", "dyn:hair1", "dyn:hair2", "dyn:hair3", "dyn:hair4"):
        _,y,z = part["P"].transpose(2,0,1)
        fall = (1-smoothstep(.72,.94,y))
        z += fall*(.037 - .19*(z+.16))
        y -= .030*fall

F.trunk([
    (.535,.091,.064,.073), (.572,.086,.064,.070), (.606,.071,.060,.058),
    (.637,.060,.056,.047), (.660,.058,.057,.045), (.688,.061,.061,.051),
    (.716,.067,.071,.056), (.748,.077,.086,.063), (.768,.081,.086,.065),
    (.802,.086,.066,.065), (.832,.077,.049,.059), (.865,.040,.032,.043)
], power=2.15)
F.cuirass(.578, .865, "Robe", rows=15, count=20)
for s in (1, -1):  # violet insets with golden seams
    q = np.linspace(0, 1, 9)
    a, y = np.radians(np.interp(q, [0, 0.5, 1], [44, 34, 25])) * s, np.interp(q, [0, 1], [0.772, 0.672])
    p, n = F.T.on(y, a, 0.0012)
    F.add("inset", "torso", "Violet", *sweep(p, bar(0.013, 0.0022, 0.3), n))
    p, n = F.T.on(y, a - np.radians(7.5) * s, 0.0016)
    F.add("inset_seam", "torso", "Gold", *sweep(p, half_round(0.0055, 0.0034, 4), n))
F.belt(.651, w=.037, off=.004, size=(.031,.025))
collar(F, [(.047,.048,.047,.892,-.010), (.044,.045,.045,.873,-.010),
           (.047,.049,.048,.850,-.009), (.057,.057,.054,.829,-.008)], "Robe", slit=4)

# Fold the mantle up to the clasp and down to a point between the shoulders.
# The hem clears the elbow on its way round to the rear point.
wrap = []
shadow = []
for t in np.linspace(0,1,13):
    a = np.linspace(D(.5+4*t),D(359.5-4*t),37)
    sn,cs = np.sin(a),np.cos(a)
    front = np.maximum(cs,0)
    rear = np.maximum(-cs,0)
    side = abs(sn)
    ridge = np.sin(4*np.pi*t + .75*side)*np.sin(np.pi*t)
    w = np.interp(t,[0,.3,.55,.8,1],[.055,.103,.138,.161,.178])
    x = w*np.sign(sn)*side**.86
    y = .869 - .134*t**1.65 + (.068*t**1.65-.041*(1-t))*front**1.45
    y += t**2*(.012*side**5 - .011*side**4*(1-rear) - .139*rear**11)
    y -= .030*side**2.2*t**1.25 + .023*rear*side*t**2
    z = -.010 + (.053+.055*t)*front**.91 - (.055+.069*t)*rear**.68
    x += .017*sn*side**3*t**2*(1+.42*rear)
    y += .013*t*front*side
    z -= .012*t*side**4
    z += .011*np.sin(4*np.pi*t+.6)*np.sin(np.pi*t)*front**.6*side**.7
    # Round the shoulder, letting two folds fan out from the clasp.
    fall = side**1.6*np.sin(np.pi*t)
    y += fall*(.015 - .034*side**3)
    x -= .009*fall*sn
    crest = np.exp(-((t-.63-.05*side)/.10)**2)
    z += .016*crest*side**.55*front**.48
    y += .009*crest*side*front
    wave = .009*ridge*side**.55
    valley = np.exp(-((t-.76-.05*side)/.075)**2)
    shadow.append(1 - .46*side**.5*np.maximum(0,-ridge) - .39*valley*side**.6)
    wrap.append(np.stack([x+wave*sn*.86, y+wave*.67, z+wave*cs],-1))
F.cloth("mantle","capelet","Robe",np.array(wrap),.006,70,(0,.75,-.008),
        ("Violet","lbr",.017,.004))
# Shade the troughs in the shoulder folds using the same grid as the cloth.
for part in F.M.parts:
    if part["name"] == "mantle":
        grid = np.reshape(wrap,(-1,3))
        idx = np.array([np.argmin(np.sum((grid-q)**2,axis=1)) for q in part["P"].reshape(-1,3)]).reshape(part["P"].shape[:2])
        part["col"] = np.array(shadow).ravel()[idx,None]*np.ones(3)
F.cloth("mantle_low", "cape", "Robe", np.array([np.stack([x * np.sin(a), y - d * np.clip(1 - np.abs(a - np.pi) / 1.55, 0, 1), z * np.cos(a) - 0.016], -1)
        for a in [np.linspace(D(121), D(239), 25)] for x, y, d, z in ((.066,.753,.02,.074), (.073,.706,.062,.090), (.084,.623,.082,.113), (.152,.584,.125,.157))]), 0.005, 75, (0, 0.65, 0), ("Violet", "b", 0.025, 0.0048))
# The lower point is sewn onto the cape. Match its shoulder attachment.
for part in F.M.parts:
    if part["name"].startswith("mantle_low"):
        part["share"] = smoothstep(0, .35, (.795 - part["P"][...,1]) / .612)

c = v3(0, .800,.092)
lens_brooch(F, c, v3(0, 0.20, 1), .019)
open_diamonds(F, c - v3(0, 0.016, 0), v3(0, 0, 1), 3, on=lambda y: tuple(q[0] for q in F.T.on(np.array([y]), np.array([0.0]), 0.0015)))

# Close the back between the hip panels under the long cape.
Gown = skirt(F)
G = F.cape("Robe", width=(.090,.148,.220), wrap=(68,82,88), depth=(.051,.115,.210),
           z=(-.027,-.023,-.023), hem=.183, top=.795, folds=5, fold=.014,
           wave=.005, nu=26, nv=8, shade=.30)
cape_border(F, G, "Violet", "lr", .020, .0045)
# The violet edging starts under the mantle, below the moving armhole.
leave_away(F, "cape_border", lambda c: c[:,1] > .685)
cape_border(F, G, "Gold", "b", .021, .0062)
for s in (1, -1):
    G = Gown[:,np.arange(3,14)*s]
    if s < 0:
        G = G[:,::-1]
    edge = G[:,0 if s>0 else -1]
    normal = unit(edge*[1,0,1])
    F.add("seam","gown:flap","Gold",*sweep(edge,bar(.010,.004,.3),normal))
    # Violet lines that run from the belt round the hips.
    q = np.linspace(0, 1, 12)
    p = np.array([at(G, (0.04 + 0.90 * i) if s > 0 else 1 - (0.04 + 0.90 * i), 0.02 + 0.34 * i ** 0.75) for i in q])
    F.add("hip_line", "gown:flap", "Violet", *sweep(p, bar(0.0165, 0.0060, 0.3), unit(p * [1, 0, 1])), side=TAG[s])
F.tabard(0.640, 0.280, half=(0.029, 0.041), z=([.24,.28,.36,.45,.56,.64], [.178,.174,.161,.144,.105,.078]), point=0.036, mat="Violet", trim=("Gold", 0.0125, 0.0048))
# Stitch the point and its piping onto the same swinging panels.
for part in F.M.parts:
    if part["name"].startswith("tabard"):
        part["region"] = "gown:flap"

for s in (1, -1):
    sleeve(F, s)
    el, wr, fa, out, side = F.forearm_frame(s)
    q = el + (wr - el) * 0.76
    ph = np.linspace(0, 2 * np.pi, 16, endpoint=False)[:, None]
    F.add("wristband", "farm", "Gold", *sweep(q + (out * np.cos(ph) + side * np.sin(ph)) * 0.023, half_round(0.017, 0.0065, 5, foot=0.8), out * np.cos(ph) + side * np.sin(ph), closed=True), side=TAG[s])
    if s < 0:
        grip(F, s)
    else:
        loose_hand(F,s,scale=.79,curl=.38,tris=850)
    leg(F, s)

# ---------------------------------------------------------------- staff and book
shaft(F, -0.500, 0.395, 0.0125, "Leather")
ferrule(F, -0.520, -0.470, 0.0150, cap=True)
mid = crystal_head(F, 0.390, w=0.030, h=0.110)
tome(F, "tome", "tasset", (v3(0.128, 0.560, 0.045), v3(0.35, 0, -1), v3(0.10, 1, 0), v3(1, 0, 0.35)), side="l")
F.add("tome_strap", "tasset", "Leather", *sweep([(0.060, 0.651, 0.034), (0.112, 0.640, 0.041), (0.128, 0.612, 0.045)], bar(0.022, 0.006), v3(1, 0, 0.35)), side="l")
F.save()
