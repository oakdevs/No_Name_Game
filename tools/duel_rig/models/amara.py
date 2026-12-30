"""Amara, the sorceress of the stars: wine-red waves down to the hip, golden crescent, violet robe with a star panel, spell book, a star of light."""
from parts import *
from parts_dancer import bare_arm
from parts_bodice import bodice, drop_sleeve
from parts_magic import crescent, open_hand, scroll, spell_book, star8
from parts_robe import gown_chains
from parts_body_amara import gown, leg, sleeve, drape

SKELETON = {
    "hip": (0.056, 0.558, 0.010), "knee": (0.079, 0.350, 0.012), "ankle": (0.100, 0.102, -0.012),
    "shoulder": (0.090, 0.798, -0.005), "elbow": (0.158, 0.669, -0.048), "hand": (0.258, 0.543, 0.035),
    "elbow_r": (-0.142, 0.666, -0.027), "hand_r": (-0.247, 0.508, 0.034),
    "neck": (0, 0.928, -0.010), "waist": 0.665,
    "skirt": {"follow": 1.0, "swing": 0.32},
    # The light floats above the open right hand, the book is held at its edge by the left.
    "weapon": {"hand": "r", "way": (0.12, 0.97, 0.19), "edge": (-0.55, -0.10, 1), "tip": 0.095, "base": 0.045},
    "shield": {"hand": "l", "out": (0.10, 0, 1), "face": 0.020},
    "chains": {**gown_chains("robe", (-150, -90, -30, 30, 90, 150), 0.640, 0.130, (0.073, 0.062), (0.211, 0.153), joints=4, bulge=0.010),
               "hair0": ("head", 5, [(0.070, 0.965, -0.090), (0.105, 0.800, -0.145), (0.070, 0.580, -0.160)]),
               "hair1": ("head", 5, [(0.000, 0.965, -0.115), (0.000, 0.800, -0.160), (0.000, 0.560, -0.170)]),
               "hair2": ("head", 5, [(-0.070, 0.965, -0.090), (-0.105, 0.800, -0.145), (-0.070, 0.580, -0.160)]),
               "hair3": ("head", 5, [(0.095, 0.950, -0.020), (0.140, 0.860, 0.010), (0.155, 0.740, 0.035)]),
               "hair4": ("head", 5, [(-0.095, 0.950, -0.020), (-0.140, 0.860, 0.010), (-0.155, 0.740, 0.035)])},
}
F = Fighter("amara", SKELETON, {
    "Skin": painted("amara_face.png", 0.60, 0.17, faces=4), "Hair": painted("amara_hair.png", 0.80, 0.07),
    "Robe": matte("#701b68", 0.72, glow=0.05), "Panel": matte("#4d1246", 0.74, glow=0.04), "Dark": matte("#3a1040", 0.85),
    "Gold": GOLD, "Amethyst": metal("#a03cf0", 0.12, 0.2, glow=0.45), "Boot": matte("#5a1a62", 0.60), "Paper": matte("#ecd6b4", 0.8),
    "Light": matte("#c77bff", 0.30, glow=1.0),
})

# ---------------------------------------------------------------- head
from head_amara import head
head(F, F.head(scale=0.744))
drape(F)

# ---------------------------------------------------------------- body
F.trunk([
    (.595,.093,.069,.074), (.635,.074,.063,.061), (.660,.059,.056,.048),
    (.685,.056,.056,.043), (.713,.060,.061,.047), (.738,.065,.067,.053),
    (.758,.072,.081,.058), (.778,.077,.087,.061), (.793,.080,.083,.063),
    (.813,.083,.067,.062), (.828,.079,.051,.056), (.850,.044,.035,.043)
], power=2.12)
bodice(F, "Robe", .630, .851,
       [(0,.759),(10,.769),(21,.777),(36,.782),(55,.780),(75,.771),(115,.775),(180,.790)],
       .776, .027, .058, "Gold", .008)
# Gold scrolls rise from the waistband along the outer seams.
for side in (-1,1):
    for path in ([(34,.699),(44,.720),(50,.743),(45,.760),(33,.763),(27,.754),(30,.745)],
                 [(12,.724),(14,.743),(20,.754),(27,.754)]):
        a,y = spline(np.array(path),np.linspace(0,1,10)).T
        p,n = F.T.on(y, np.radians(a)*side, .001)
        F.add("scroll_front", "torso", "Gold", *sweep(p,half_round(.004,.0025,3),n))
c,n = F.T.on(np.array([.737]), np.zeros(1), .004)
star8(F, c[0], n[0], v3(0,1,0), .018, .74, .004, .32, wide=.84)
# Rolled edges with a continuous, recessed channel.
a = np.arange(32)*np.pi/16
rings = [F.T.at(y, a) + off*np.stack([np.sin(a),0*a,np.cos(a)],1)
         for y,off in [(.701,.001),(.699,.006),(.696,.008),(.686,.008),(.683,.005),
                       (.679,.005),(.676,.008),(.665,.008),(.662,.006),(.661,.001)]]
F.tube("belt","torso","Gold",rings[:5])
F.tube("belt_gap","torso","Dark",rings[4:6])
F.tube("belt","torso","Gold",rings[5:])
c = F.T.on(np.array([0.681]), np.array([0.0]), 0.0115)[0][0]
star8(F, c + v3(0, 0, 0.002), v3(0, 0, 1), v3(0, 1, 0), 0.044, 0.76, 0.010, 0.32, wide=0.86, both=True)

# Standing collar: dips in the middle of its upper edge, runs down to a point.
a = np.radians(np.linspace(-180, 180, 33))
near = lambda w: np.clip(1 - np.abs(np.degrees(a)) / w, 0, 1)
COL = np.array([np.stack([x * np.sin(a), y - t * near(34) ** 1.4 - b * near(62) ** 1.2, np.where(np.cos(a) > 0, f, r) * np.cos(a) + z], -1)
                for x, f, r, y, t, b, z in ((.044, .044, .042, .901, .009, 0, -.002),
                                            (.043, .044, .042, .877, .004, 0, -.002),
                                            (.049, .049, .047, .853, .002, .006, -.002),
                                            (.060, .068, .056, .839, 0, .017, -.002))])
# Raise the nape and cut the front below the chin.
COL[:3,:,1] -= np.array([.012,.007,.002])[:,None]*np.cos(a)
F.cloth("collar", "chest", "Panel", COL, 0.005, 75, (0, 0.86, -0.02))
CN = surface_normals(COL, (0, 0.86, -0.02))
for r, w in ((0, 0.0095), (-1, 0.0110)):
    path, nn = COL[r][:-1], CN[r][:-1]
    F.add("collar_trim", "chest", "Gold", *rim(path, unit(COL[1] - COL[0])[:-1] if r == 0 else unit(COL[-2] - COL[-1])[:-1], nn, w, 0.0050, closed=True, sink=0.006))


def on_collar(q):  # degrees from the front, share of the height
    u, v = (q[:, 0] + 180) / 360, q[:, 1]
    p, n = (np.array([at(g, i, j) for i, j in zip(u, v)]) for g in (COL, CN))
    return p + unit(n) * 0.0004, unit(n)


p, n = on_collar(np.array([[0.0, 0.53]]))
star8(F, p[0], n[0], v3(0, 1, 0), 0.0210, 0.72, 0.0024, 0.32, region="chest", wide=0.9)
for s in (1, -1):
    for path in (((14, .74), (26, .56), (40, .44), (54, .50), (55, .68), (46, .70), (44, .60)), ((22, .36), (34, .30), (40, .42), (33, .52)), ((62, .72), (76, .52), (92, .40), (104, .50), (100, .68), (92, .62)), ((70, .34), (82, .30), (90, .38))):
        scroll(F, on_collar, [(x * s, y) for x, y in path], w=0.0056, h=0.0030, steps=7)

on = gown(F)
c, n = on(0, 0.445)
star8(F, c + n * 0.0032, n, v3(0, 1, 0), 0.0600, 0.68, 0.0090, 0.30, region="gown:robe", wide=0.72, both=True)
c, n = on(-0.002, 0.315)
crescent(F, c + n * 0.0045, n, v3(0, 1, 0), 0.0385, turn=42, depth=0.0062, hollow=0.80, shift=0.40, region="gown:robe", rows=13)
for s in (1, -1):  # two arcs that meet in the middle above the hem
    q = np.array([on(x * s, y) for x, y in spline(np.array([(0.077, 0.238), (0.048, 0.226), (0.022, 0.200), (0.002, 0.161)]), np.linspace(0, 1, 9))])
    F.add("panel_arc", "gown:robe", "Gold", *sweep(q[:, 0], bar(0.0170, 0.0058, 0.25), q[:, 1], scale=np.linspace(1, 1.25, 9)))

# ---------------------------------------------------------------- arms
for s in (1, -1):
    sleeve(F, s)
    bare_arm(F,s,r=(.027,.022,.018,.012),neck=(.042,.817,-.008),slope=(.020,.016),to=.17,tris=244)
    drop_sleeve(F,s,"Robe","Gold",.033,.034)
open_hand(F, -1, "Skin", 0.93, tris=916, curl=.83)
F.fist(1, "Skin", 0.82, uv=0.004, tris=676, tint=(0.72, 0.56, 0.50))
star8(F, F.wp((0, 0.108, 0.054)), F.bones["weapon"][1][:, 0], F.bones["weapon"][1][:, 1], 0.050, 0.72, 0.0150, 0.30, "Light", "weapon", "light", both=True)
star8(F, F.wp((0, 0.108, 0.054)), F.bones["weapon"][1][:, 2], F.bones["weapon"][1][:, 1], 0.044, 0.72, 0.0130, 0.30, "Light", "weapon", "light", both=True)
_, S = F.bones["shield"]
spell_book(F, (F.sp((-0.062, 0.012, 0.004)), S[:, 0], S[:, 1], S[:, 2]))

# ---------------------------------------------------------------- legs
for s in (1, -1):
    leg(F, s)
F.save()
