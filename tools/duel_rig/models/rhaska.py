"""Rhaska, halberdier with dragon's blood: ridged horns with golden edges, crimson mane, scales on her cheeks, laced lamellar in dark plum with gold, halberd with a dragon on its cheek."""
from parts import *
from parts_lamellar import cone, cord_tassel, curl, four_leaf, lamellar, laces, plate_scales, relief
from parts_poles import pole
from parts_robe import collar, gown_chains

from parts_body_rhaska import leg, grip, sleeve

HEAD_BASE = v3(0, .885, -.030)
NECK = v3(0, .873, -.004)
HEAD_SIZE = .78


def place_head(points, chain):
    p = NECK + HEAD_SIZE * (np.asarray(points) - HEAD_BASE)
    # Seat the free lengths against the smaller cuirass, including their guides.
    y = p[..., 1]
    if chain == "hair3":
        p[..., 2] -= np.interp(y, [.70,.76,.81,.85,.88], [.068,.067,.040,.010,0])
        p[..., 0] += -.006*smoothstep(.875, .773, y) + .012*np.exp(-((y-.855)/.032)**2)
        p[..., 2] += .015*smoothstep(.875, .773, y) + .008*np.exp(-((y-.834)/.032)**2)
    elif chain.startswith("hair"):
        bend = smoothstep(.919, .678, y)
        p[..., 2] += (.066 + .41*(-p[..., 2]-.160))*bend
        p[..., 2] += .023*smoothstep(.972,.861,y)*smoothstep(.64,.805,y)*smoothstep(-.088,-.193,p[...,2])
        p[..., 0] *= 1-.37*bend
        # Shape the hanging lengths and guides together below the crown.
        wave = smoothstep(.935,.827,y)
        phase = 44*(y-.790) + 19*p[...,0]
        p[...,2] += wave*(.007 + .013*np.sin(phase)) + .012*smoothstep(.753,.632,y)
        # Reduce the outer bulge without shifting the roots inside the collar.
        p[...,2] += .020*smoothstep(-.091,-.158,p[...,2])*smoothstep(.963,.873,y)*smoothstep(.776,.855,y)
        p[...,0] += wave*.009*np.cos(phase)
        p[...,1] += .083*smoothstep(.802,.568,y)
    if chain.startswith('hair') and chain != 'hair3':
        p[...,0] *= 1+.21*smoothstep(.965,.816,y)
        p[...,1] -= .042*smoothstep(.855,.685,y)
    return p


# Hip-driven tail. Keep the initial bend clear of the rear lamellar apron.
TAIL=[(0,.574,-.034),(-.004,.552,-.123),(-.025,.468,-.206),
      (-.040,.341,-.295),(-.043,.233,-.391),(-.017,.196,-.481),
      (.044,.217,-.542),(.106,.305,-.569),(.139,.425,-.572)]

SKELETON = {
    "hip": (.071, .538, .007), "knee": (.107, .299, .015), "ankle": (.151, .104, -.012),
    "shoulder": (.108, .809, -.010), "elbow": (.194, .648, -.026), "hand": (.282, .476, .010),
    "neck": tuple(NECK), "waist": .613,
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.700, "base": 0.440},
    "skirt": {"follow": 1.0, "swing": 0.34},
    "chains": {"tail0": ("hips",7,TAIL), **gown_chains("skirt", (-150, -90, -30, 30, 90, 150), 0.674, 0.290, (.070, .055), (.182, .130), joints=4),
               "hair0": ("head", 6, [(0.000, 0.980, -0.150), (0.000, 0.780, -0.220), (0.020, 0.560, -0.215)]),
               "hair1": ("head", 5, [(0.090, 0.960, -0.090), (0.140, 0.820, -0.150), (0.100, 0.640, -0.190)]),
               "hair2": ("head", 5, [(-0.090, 0.960, -0.090), (-0.140, 0.820, -0.150), (-0.100, 0.640, -0.190)]),
               "hair3": ("head", 4, [(-0.086, 0.895, 0.020), (-0.088, 0.810, 0.080), (-0.076, 0.700, 0.140)])},
}
for key, (parent, count, points) in SKELETON["chains"].items():
    if key.startswith("hair"):
        SKELETON["chains"][key] = parent, count, place_head(points, key).tolist()

F = Fighter("rhaska", SKELETON, {
    "Skin": painted("rhaska_face.png", 0.60, 0.14, faces=4), "Hair": painted("rhaska_hair.png", 0.84, 0.08),
    "Plate": matte("#281c36", 0.44), "Scale": matte("#514062", 0.41), "Cheek": matte("#b5808e", 0.74), "Horn": matte("#291c32", 0.43), "Dark": matte("#171125", 0.80), "Cloth": matte("#500f26", 0.90),
    "Gold": metal("#ffb64d", 0.34, 0.45), "Red": matte("#ed192e", 0.82), "Garnet": metal("#d81a16", 0.15, 0.2, glow=0.25), "Glove": matte("#312038", 0.82), "Boot": matte("#291b34", 0.76), "Sole": matte("#3c2228", 0.84), "Wood": matte("#2a1631", 0.52),
})
# ---------------------------------------------------------------- head

from head_rhaska import head

# Place the head and its world-space hair guides in the same frame.
H = F.head(scale=.88)
H.origin = HEAD_BASE
head(F, H)
for piece in F.M.parts:
    P = piece["P"]
    if piece["name"] in ("horn","horn_trim","horn_cuff","horn_base"):
        h=smoothstep(.994,1.079,P[...,1])
        P[...,0] += np.sign(P[...,0])*(.020*h+.007*h*h)
        P[...,1] += .032*h*h
        piece["N"]=corner_normals(P,65)
        if piece["name"]=="horn":
            piece["col"]=np.ones_like(P)*[.48,.46,.56]
    piece["P"] = place_head(P, piece["region"].split(":")[-1])
    if piece["region"] == "neck":
        # Centre the lower neck inside the stand collar, keeping its jaw end fixed.
        neck = piece["P"]
        neck[..., 2] -= np.interp(neck[..., 1], [.819, .897, .936], [.014, .009, 0])
        neck[..., 0] *= np.interp(neck[..., 1], [.819, .897, .936], [.87, .96, 1])
        piece["N"] = corner_normals(neck)
    if piece["region"].startswith("dyn:hair"):
        piece["N"] = corner_normals(piece["P"], 70 if piece["mat"] == "Hair" else 42)

# ---------------------------------------------------------------- body
F.trunk([
    (.520,.078,.049,.055), (.610,.071,.047,.053),
    (.659,.067,.048,.050), (.697,.065,.050,.049),
    (.722,.068,.056,.050), (.744,.072,.067,.051),
    (.768,.078,.080,.052), (.787,.082,.084,.053),
    (.805,.089,.073,.056), (.827,.064,.043,.055),
    (.842,.044,.033,.055)])
ON = lambda a, y, off=0.0: F.T.on(np.broadcast_arrays(np.asarray(y, float), np.asarray(a, float))[0], np.radians(np.broadcast_arrays(np.asarray(a, float), np.asarray(y, float))[0]), off)
F.cuirass(0.585, 0.729, "Dark", rows=3, count=20)
F.cuirass(0.810, 0.835, "Plate", rows=3, count=20)
ROWS = [0.827, 0.805, 0.784, 0.763, 0.742, 0.720]
lamellar(F, ON, ROWS, 0, 360, "torso", nu=14, off=0.0015, step=0.0080, gap=0.50, tone=(1.0, 0.90), top=1.0)
laces(F, ON, [(a, y) for y in ROWS[1:-1] for a in (-34, -11, 11, 34)], "torso", off=0.0100)
F.trunk_band("belt", 0.6970, 0, 360, "Dark", 0.050, 0.0065, 0.0065, 20, closed=True)
for y in (0.7195, 0.6745):
    F.trunk_band("belt_edge", y, 10, 350, "Gold", 0.0095, 0.0050, 0.0100, 20, round_=True)
DRAGON = [(267, 642), (283.7, 650), (297.7, 653), (306, 662.3), (313.3, 664), (313.3, 678.3), (308, 681), (299.7, 674), (291.7, 671), (283.7, 671), (280, 674.7), (282, 680.7), (294, 689.7), (307, 689.7), (314, 695), (310, 697), (295, 697), (267.3, 688), (268.3, 674.7), (272, 670), (259.7, 671), (252.7, 677), (242.3, 677.3), (248.7, 670), (237, 665), (250, 658.3), (244, 648), (251.3, 653), (272.7, 651)]
DRAGON = (np.array(DRAGON) - (277, 670)) * [1, -1] / 78.0  # one unit long, looks to the right
for s in (1, -1):  # they face each other
    def on(q, s=s):
        return ON(s * (28 - q[:, 0] * 44), 0.697 + q[:, 1] * 0.075, 0.0135)
    relief(F, "belt_dragon", "torso", "Gold", DRAGON * [0.86, 0.62], on, 0.0035, 0.012)
R_ = [(.040,.051,.046,.865,-.004), (.039,.051,.045,.848,-.006),
      (.043,.051,.048,.827,-.010), (.051,.055,.053,.805,-.010)]
collar(F, R_, "Dark", slit=4, count=23, trim=("Gold", 0.0095, 0.0055))
for s in (1, -1):
    def on(q, s=s):
        a = np.radians(s * (33 - q[:, 0] * 46))
        y = 0.844 + q[:, 1] * 0.052
        g = np.array(sorted([(r[3], r[0], r[1], r[4]) for r in R_])).T
        rx, rz, z = (np.interp(y, g[0], g[i]) for i in (1, 2, 3))
        n = unit(np.stack([np.sin(a), 0 * a, np.cos(a)], -1))
        return np.stack([rx * np.sin(a), y, rz * np.cos(a) + z], -1) + n * 0.0040, n
    relief(F, "collar_dragon", "chest", "Gold", DRAGON * [0.80, 0.60], on, 0.0030, 0.012)

# Skirt of lamellae: side panels, red cloth over the gaps, long aprons in front and behind.
skirt_surface = cone([.600,.560,.500,.440,.380,.320,.240],
          [.065,.075,.089,.104,.124,.150,.178],
          [.046,.050,.052,.057,.068,.088,.107],
          [.048,.054,.060,.070,.088,.109,.131])


def SK(angle, height, off=0.0):
    # Preserve the spacing of the pattern but finish just below the knee.
    points, normals = skirt_surface(angle, height, off)
    points[..., 1] = .687 + (points[..., 1] - .600) * 1.104 + (.054*np.sin(np.radians(angle))**2 - .024)*smoothstep(.45,.23,height)
    normals[..., 1] /= 1.104
    return points, unit(normals)


GO = "gown:skirt"


def hem(name, grid):
    # Share the exact edge ring so gold and plate receive identical skin weights.
    seam = .37*grid[-2] + .63*grid[-1]
    surface = np.array([*grid[:-1], seam, grid[-1]])
    P, N = sheet(surface, .004, center=(0, .3, 0))
    # Assign the bottom course of this single shell to the border material.
    sample = P.mean(axis=1)
    nearest = np.linalg.norm(sample[:, None, ::2] - seam[None, :, ::2], axis=2).argmin(axis=1)
    gold = sample[:, 1] < seam[nearest, 1]
    F.add(name, GO, "Plate", P[~gold], N[~gold])
    F.add(name + "_trim", GO, "Gold", P[gold], N[gold])

# End the lining inside the tasset returns. Nothing spans the rear vent.
q = np.linspace(-155,155,19)
G = np.array([SK(q, np.full_like(q, y), -0.003)[0] for y in (0.590, 0.480, 0.380, 0.285)])
F.cloth("skirt_lining", GO, "Dark", G, 0.004, 75, (0, 0.4, 0))
ST = dict(step=0.0055, lip=(0.0080, 0.0028), gap=0.55, tone=(1.0, 0.90), top=1.0)
SIDE = [0.592, 0.548, 0.496, 0.442, 0.388, 0.336]
FRONT = [0.592, 0.534, 0.487, 0.437, 0.384, 0.334, 0.286]
for s in (1, -1):
    a = sorted((26 * s, 154 * s))
    lamellar(F, SK, SIDE, *a, GO, nu=9, **ST)
    G = np.array([SK(np.linspace(*a, 15), np.full(15, y), o)[0] for y, o in ((0.336, 0.003), (0.292, 0.006), (0.246, 0.009))])
    hem("skirt_foot", G)
    laces(F, SK, [(b * s, y) for y in SIDE[2:] for b in (61, 86, 115)], GO, off=0.0070, h=.014, w=.007)
    F.add("skirt_band", GO, "Gold", *(lambda p: sweep(p[0], half_round(0.0130, 0.0065, 4), p[1], crease=60))(SK(np.linspace(43, 137, 13) * s, np.interp(np.linspace(43, 137, 13), [34, 60, 120, 146], [0.572, 0.545, 0.545, 0.572]), 0.0095)))
    for t in (1, -1):  # clouds of gold above the hem
        on = lambda q, s=s, t=t: SK(s * (90 + t * q[:, 0]), q[:, 1], 0.0085)
        curl(F, on, [(1, .284), (8, .276), (17, .279), (23, .292), (20, .307), (12, .307), (10, .297), (15, .293)], 0.0120, 0.0055, region=GO, steps=5)
        curl(F, on, [(19, .280), (27, .273), (34, .280), (35, .293), (30, .299), (26, .292)], 0.0130, 0.0050, region=GO, steps=5)
for f, lift in ((0, 0.0),):
    # Fold under the belt at the top edge too.
    angles = np.linspace(f - 29, f + 29, 9)
    fold = np.array([SK(angles, y, off)[0] for y, off in
                     ((.592, .010), (.598, -.003))])
    P = grid_tris(fold)
    P = facing(P, np.broadcast_to(v3(0, 1, 0), P.shape))
    F.add("apron_return", GO, "Dark", P, corner_normals(P))
    lamellar(F, SK, FRONT, f - 29, f + 29, GO, nu=7, off=0.0100, **ST)
    G = np.array([SK(np.linspace(f - 29, f + 29, 9), np.full(9, y), o)[0] for y, o in ((0.286, 0.0125), (0.262, 0.018), (0.236, 0.021))])
    hem("apron_foot", G)
    laces(F, SK, [(f + b, y) for y in FRONT[1:] for b in (-17, 0, 17)], GO, off=0.0195, h=.017)
    for t in (1, -1):
        y = np.linspace(0.350, 0.238, 8)
        p, n = SK(np.full(8, f + 28.0 * t), y, 0.0235)
        F.add("apron_edge", GO, "Gold", *sweep(p, half_round(0.0110, 0.0050, 4), n, crease=60))
        p, n = SK(f + t * np.linspace(27.0, 20.5, 3), np.full(3, 0.347), 0.0245)
        F.add("apron_edge", GO, "Gold", *sweep(p, half_round(0.0120, 0.0065, 4), n, crease=60))
        on = lambda q, f=f, t=t: SK(f + t * q[:, 0], q[:, 1], 0.0225)
        curl(F, on, [(27, .252), (22, .254), (18, .262), (18, .274), (22, .279), (24, .272), (21, .267)], 0.0120, 0.0055, region=GO, steps=5)
        curl(F, on, [(26, .258), (24, .280), (19, .293), (14, .289), (14, .280)], 0.0125, 0.0050, region=GO, steps=5)
        # Turn the apron edges back into the lining. At the hip the apron
        # stands proud of the side plate and would otherwise show daylight.
        fold = np.array([SK(f + t*np.array([29., 27.]), y,
                            np.array([.0105, -.004]))[0] for y in FRONT])
        P = grid_tris(fold)
        P = facing(P, np.broadcast_to(v3(t if f==0 else -t, 0, 0), P.shape))
        F.add("apron_return", GO, "Dark", P, corner_normals(P))
        # Red cloth between apron and side.
        G = np.array([SK(f + t * np.linspace(u0, u1, 4), np.full(4, y), o)[0] for y, u0, u1, o in ((0.572, 26, 34, .016), (0.535, 28, 37, .016), (0.500, 28, 38, .018), (0.400, 30, 40, .023), (0.350, 31, 41, .028), (0.300, 32, 43, .030), (0.260, 33, 44, .030), (0.222, 33, 45, .028))])
        F.cloth("sash", GO, "Red", G, 0.0045, 60, (0, 0.4, 0))
# Turn the gold borders back against the separate rear tassets.
for sign in (-1,1):
    h=np.linspace(.593,.246,22)
    p,n=SK(153.0*sign+0*h,h,.012)
    F.add("tasset_gold",GO,"Gold",*sweep(p,half_round(.0105,.005,5),n,crease=56))
    g=np.array([SK(sign*np.linspace(151,158,5),y,np.linspace(.011,-.003,5))[0] for y in h])
    F.cloth("tasset_fold",GO,"Plate",g,.0035,54,(0,.4,0))
    laces(F,SK,[(sign*137,y) for y in SIDE[2:]],GO,off=.007,h=.014,w=.007)


# Cords with four-leaved clasps and tassels, at the breast and at the waist.
F.add("cord", "chest", "Red", *(lambda p: sweep(p[0], half_round(0.0130, 0.0055, 4), p[1], crease=60))(ON(np.linspace(-70, 70, 17), 0.806 + 0.010 * smoothstep(34, 70, np.abs(np.linspace(-70, 70, 17))), 0.0110)))
F.add("cord", GO, "Red", *(lambda p: sweep(p[0], half_round(0.0130, 0.0055, 4), p[1], crease=60))(SK(np.linspace(-150, 150, 17), np.full(17, 0.5690), 0.0205)))
for s in (1, -1):
    for on, y, a, off, reg, ln in ((ON, 0.813, 36 * s, 0.022, "chest", 0.050), (SK, 0.567, 33 * s, 0.027, GO, 0.085)):
        p, n = (v[0] for v in on(np.array([float(a)]), np.array([y]), off))
        n = unit(n * [0.6, 0.3, 1])
        four_leaf(F, p, n, r=0.0185, region=reg)
        way = unit(v3(0, -1, 0) + n * (0.49 if reg == "chest" else 0.12))
        cord_tassel(F, p - v3(0, 0.022, 0) + n * (.011 if reg == "chest" else .010), ln, (.015 if reg=="chest" else .018), way, reg)

# ---------------------------------------------------------------- shoulders and arms
for s in (1, -1):
    t = TAG[s]
    sleeve(F, s)
    # A swept dragon wing with two trailing points, attached to the
    # shoulder joint. Keep its root under the raised scale courses.
    centre = F.j("uarm_"+t)
    for layer in range(2):
        fan = []
        for u,w,h in ((0,.030,.003),(.35,.042,.021),(.73,.031,.026),(1,.002,.067)):
            a = np.linspace(-1,1,5)
            fan.append(centre+np.stack([s*(.009+.088*u-.005*a*a+.007*layer),
                        h-.029*layer-.019*a*a+.006*u, w*a-.015*u-.004*layer],-1))
        F.plate("spine","pauldron",np.array(fan),"Plate",centre-v3(0,.055,0),
                .006,trim=("Gold","lr",.006,.0035),side=t,back=True)
        mid=np.array(fan)[:,3]
        F.add("spine_ridge","pauldron","Scale",*sweep(mid,half_round(.009,.004,4),np.broadcast_to(v3(0,1,0),mid.shape)),side=t)
    F.gem("wing_eye","pauldron","Garnet",centre+v3(s*.037,.008,.043),unit(v3(s*.48,.14,1)),v3(0,1,0),.008,.015,.007,setting="Gold",setting_w=.0035,side=t)
    L = (0.40, 0.92, 0.02)
    low = lambda ph: 0.004 * np.cos(np.radians(ph) * 1.5) - 0.014 * smoothstep(70, 112, np.abs(ph))
    # The lower plate leans outwards with the arm, so that the sleeve stays inside it.
    for name, region, prof, arc, rows in (("lame", "lame", [(0.068, -0.040), (0.082, -0.074), (0.093, -0.108), (0.101, -0.134)], 104, [(.10, .10, .90, 6), (.34, .17, .83, 4), (.56, .12, .88, 5)]),
                                          ("pauldron", "pauldron", [(0.004, 0.074), (0.040, 0.066), (0.074, 0.046), (0.097, 0.014), (0.113, -0.030)], 112, [(.10, .22, .78, 3), (.32, .12, .88, 5), (.54, .16, .84, 5)])):
        G = F.shoulder_plate(name, s, np.array(prof)*[.45 if name == "lame" else .51,.60], (-79, 94 if name=="pauldron" else arc), region, center=(-.008, .002, .007), lean=(-0.26, 0.96, 0.18) if name == "lame" else L, dip=(lambda ph: -0.015 * np.cos(np.radians(ph))) if name == "lame" else low, nu=9, nv=3, mat="Scale", trim=("Gold", "lbr", 0.0100, 0.0045), thick=0.005, back=True)
        plate_scales(F, G, rows, (0.014, 0.023), region, center=F.j("uarm_" + t) - v3(0, .03, 0), side=t, smooth_=True, lift=.0042, tone=(1.0, .92))
    G = F.vambrace(s, r=(0.027, 0.026, 0.022, 0.020), start=0.02, end=0.85, crest=0.016, notch=0.0, trims=(("Gold", 0.0120, 0.0052), ("Gold", 0.0120, 0.0050)), mat="Glove", count=10, rows=4)
    el, wr, fa, out, side = F.forearm_frame(s)
    ring_ = np.concatenate([G, G[:, :1]], 1)
    n_ = surface_normals(ring_, tuple((el + wr) / 2))

    def on(q, g=ring_, m=n_):
        return np.array([at(g, (u % 1.0), v) for u, v in q]) + np.array([at(m, (u % 1.0), v) for u, v in q]) * 0.0008, np.array([at(m, (u % 1.0), v) for u, v in q])
    for b in (0.0, 0.5):  # two branches of gold, outside and inside
        curl(F, on, [(b - .02, .90), (b + .03, .72), (b + .11, .58), (b + .12, .40), (b + .05, .32), (b + .02, .42), (b + .06, .48)], 0.0100, 0.0040, region="farm", side=t, steps=5)
        curl(F, on, [(b - .02, .80), (b - .10, .66), (b - .13, .46), (b - .08, .30), (b - .03, .36)], 0.0090, 0.0040, region="farm", side=t, steps=5)
    grip(F, s)

# ---------------------------------------------------------------- legs
# The old skirt covered the upper leg. Complete the fitted breeches under
# the split armour and match the existing thigh loops at their top seam.
a=np.arange(20)*np.pi/10
g=np.array([np.stack([w*np.sin(a),np.full_like(a,y),z*np.cos(a)],-1)
            for y,w,z in ((.602,.062,.042),(.566,.076,.050),(.526,.082,.053),
                          (.493,.081,.046),(.472,.065,.036),(.460,.040,.021),(.458,.001,.001))])
F.tube("seat","hips","Dark",g,52)
for s in (1, -1):
    leg(F, s)
    a=np.arange(12)*np.pi/6
    g=np.array([np.stack([s*(x+w*np.sin(a)),np.full_like(a,y),
                          (front+back+(front-back)*np.cos(a))*.5],-1)
                for y,x,w,front,back in [
                   (.560,.051,.020,.019,-.024),(.533,.053,.033,.031,-.038),
                   (.496,.057,.039,.039,-.041),(.464,.067,.035,.037,-.035),
                   (.432,.081,.029,.034,-.026),(.407,.087,.023,.032,-.019)]])
    F.tube("upper_breeches","leg","Cloth",g,48,side=TAG[s])
    a=np.linspace(-1,1,5)
    guard=[]
    for y,c,w,z in [(.299,.107,.032,.046),(.266,.116,.034,.037),(.225,.126,.036,.031),(.173,.136,.029,.027)]:
        guard.append(np.stack([s*(c+w*a),y-.019*a*a,z-.038*a*a],-1))
    F.plate("greave","shin",np.array(guard),"Scale",(s*.123,.23,0),.005,
            trim=("Gold","tb",.008,.004),side=TAG[s],back=True)
    F.gem("greave_stone","shin","Garnet",v3(s*.116,.266,.038),v3(0,0,1),v3(0,1,0),.009,.019,.006,setting="Gold",setting_w=.003,side=TAG[s])

# ---------------------------------------------------------------- halberd
K = 0.875  # the whole weapon against the scale of the drawing's grip: longer it would reach the opponent on guard
m = 0.000706 * K
Y = lambda r: 0.700 - (r - 12) * m
Z = lambda c: (1303 - c) * m
pole(F, -0.424, Y(200), 0.0135, "Wood", bands=(0.442, 0.302, 0.188, -0.045, -0.240), band="Gold", sides=9, w=0.015)
F.lathe("butt", "Gold", [(0.0005, -0.455), (0.0100, -0.448), (0.0205, -0.413), (0.0215, -0.404), (0.0160, -0.395), (0.0160, -0.387), (0.0200, -0.383), (0.0200, -0.372), (0.0140, -0.370)], 8, crease=28)
F.lathe("socket", "Gold", [(0.0145, Y(378)), (0.0215, Y(374)), (0.0215, Y(345)), (0.0160, Y(338)), (0.0215, Y(330)), (0.0215, Y(304)), (0.0145, Y(300))], 8, crease=28)
F.lathe("socket", "Gold", [(0.0140, Y(216)), (0.0185, Y(212)), (0.0185, Y(184)), (0.0140, Y(178)), (0.0185, Y(166)), (0.0185, Y(148)), (0.0110, Y(142)), (0.0140, Y(128)), (0.0185, Y(114)), (0.0100, Y(108))], 8, crease=28)
F.spearhead(Y(110), 0.700, 0.0180, 0.0098, "Gold", belly=0.10)
for y in (0.286, 0.172):  # red wraps under the bands
    F.lathe("wrap", "Red", [(0.0140, y - 0.024), (0.0180, y - 0.022), (0.0168, y - 0.012), (0.0184, y - 0.001), (0.0168, y + 0.005), (0.0180, y + 0.009), (0.0140, y + 0.011)], 9)
F.lathe("wrap", "Red", [(0.0140, 0.392), (0.0184, 0.395), (0.0168, 0.405), (0.0186, 0.415), (0.0168, 0.425), (0.0180, 0.433), (0.0140, 0.436)], 9)
pt = lambda *q: [(Y(r), Z(c)) for c, r in q]
EDGE = pt((1240, 66), (1168, 112), (1108, 178), (1072, 250), (1076, 325), (1112, 398), (1200, 472))
BEVEL = pt((1236, 78), (1186, 122), (1138, 184), (1110, 252), (1113, 322), (1140, 388), (1194, 462))
NECK_ = pt((1234, 84), (1204, 122), (1224, 186), (1290, 200), (1290, 312), (1204, 346), (1190, 452))
F.crescent(EDGE, BEVEL, NECK_, thick=(0.0100, 0.0088, 0.0080, 0.0004), mats=("Horn", "Gold"), rows=10)
wx = F.bones["weapon"][1][:, 0]
DR = [(1167.3, 165), (1189.7, 170), (1207.7, 194), (1226.3, 206.7), (1229.7, 203), (1241, 214.3), (1244, 210.3), (1260.3, 228.7), (1272, 229.3), (1276.3, 242.7), (1271.7, 249), (1256, 239), (1241, 238), (1253.7, 249), (1263.3, 251), (1258, 262), (1236.7, 247), (1218.7, 245), (1210, 250.7), (1214, 238), (1204.3, 238), (1189, 248.3), (1185, 258.7), (1188, 271.7), (1202.7, 280.3), (1207.3, 271.7), (1214.7, 267.3), (1214.7, 277.3), (1235.7, 272.3), (1251, 272.3), (1265, 278.3), (1273.7, 292), (1255.7, 281), (1240, 284), (1216, 293), (1196, 306), (1183, 322), (1172, 346), (1160.7, 351), (1148, 346), (1145, 333), (1153.7, 326.7), (1153.7, 336.7), (1167.3, 330.7), (1172.3, 320.7), (1169.3, 303), (1155.3, 289.3), (1139.7, 297), (1130.3, 310.3), (1132, 293.7), (1146, 275.7), (1148.7, 255), (1139.3, 253), (1122.7, 266.7), (1131.3, 246.3), (1147, 237.7), (1166.7, 219), (1149.3, 215), (1136, 221), (1144.3, 210.3), (1167.7, 202), (1190.7, 204), (1179.3, 176), (1157.3, 170)]
for q_ in (1, -1):
    on = lambda q, k=q_: (F.wp(np.column_stack([np.full(len(q), 0.0096 * k), q[:, 0], q[:, 1]])), np.broadcast_to(wx * k, (len(q), 3)))
    relief(F, "axe_dragon", "weapon", "Gold", [(Y(r), Z(c)) for c, r in DR], on, 0.0050, 0.0022)
    for line in (((1238, 78), (1206, 122), (1218, 168), (1246, 190), (1286, 192)), ((1286, 322), (1248, 320), (1212, 344), (1192, 390), (1190, 452))):
        p, n = on(spline(np.array([(Y(r), Z(c)) for c, r in line]), np.linspace(0, 1, 11)))
        F.add("axe_rim", "weapon", "Gold", *sweep(p, half_round(0.0095, 0.0055, 3), n, scale=np.interp(np.linspace(0, 1, 11), [0, .2, 1], [0.5, 1, 1]), crease=60))
# A central garnet and two gold chevrons break up the black breastplate.
for s in (1,-1):
    for offset in (.0,.038):
        a=np.array([0,9,19,30,45,57,72,85])*s
        h=.773-offset+np.array([0,.008,.016,.020,.020,.022,.027,.035])
        p,n=ON(a,h,.013)
        F.add("flame","torso","Gold",*sweep(p,half_round(.006,.003,4),n))
p,n=ON(0,.776,.017)
F.gem("heart","torso","Garnet",p,n,v3(0,1,0),.012,.020,.006,setting="Gold",setting_w=.004)

# Clear the fabric beneath the overlapping lames while preserving the
# original interpolated normals and weights on the rest of each fold.
def seat_tail():
    def cut(part):
        p=part["P"]
        lo,hi=p.min(1),p.max(1)
        active=(hi[:,0]>-.058)&(lo[:,0]<.058)&(hi[:,1]>.500)&(lo[:,1]<.636)&(lo[:,2]<-.015)
        if not active.any():
            return True
        # Split at the port perimeter in barycentric coordinates. New
        # corners carry the original plate's normals, colour and UVs.
        selected=[]
        weights=[]
        for idx in np.where(active)[0]:
            poly=list(np.eye(3))
            for direction,offset in planes:
                dist=p[idx]@direction-offset
                signed=[v@dist for v in poly]
                if min(signed)>=0:
                    continue
                inner,outer=[],[]
                for j,v in enumerate(poly):
                    a,b=signed[j-1],signed[j]
                    if (a<0)!=(b<0):
                        v0=poly[j-1]
                        mid=v0+(v-v0)*(a/(a-b))
                        inner.append(mid)
                        outer.append(mid)
                    (inner if b>=0 else outer).append(v)
                for j in range(1,len(outer)-1):
                    selected.append(idx)
                    weights.append([outer[0],outer[j],outer[j+1]])
                poly=inner
                if len(poly)<3:
                    break
        if selected:
            W=np.asarray(weights)
            src=np.array(selected)
            xyz=W@p[src]
            ok=np.linalg.norm(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]),axis=1)>1.e-10
            W,src=W[ok],src[ok]
        for key in ("P","N","col","uv","share"):
            q=part[key]
            if q is None: continue
            out=q[~active]
            if selected:
                add=np.einsum("ijk,ik...->ij...",W,q[src])
                out=np.concatenate((out,unit(add) if key=="N" else add.astype(q.dtype)))
            part[key]=out
        return bool(len(part["P"]))

    planes=[(v3(0,0,-1),.015),(v3(0,-1,0),-.625),(v3(0,1,0),.52),
            (v3(1,0,0),-.036),(v3(-1,0,0),-.036)]
    F.M.parts[:]=[part for part in F.M.parts if
        part["name"] not in ("skirt_lining","cuirass") or cut(part)]
seat_tail()

def dragon_tail():
    ts=np.linspace(0,1,201)
    c=spline(np.array(TAIL),ts)
    axis=unit(np.gradient(c,axis=0))
    side=np.empty_like(axis)
    side[0]=unit(np.cross(axis[0],v3(0,1,0)))
    for i in range(1,len(axis)):
        side[i]=unit(side[i-1]-axis[i]*np.dot(side[i-1],axis[i]))
    up=unit(np.cross(side,axis))
    def sample(values,t):
        return np.stack([np.interp(t,ts,v) for v in values.T],-1)
    def rad(t):
        return np.interp(t,[0,.11,.25,.44,.64,.76,.86,.94,1],
                         [.031,.038,.047,.040,.028,.021,.016,.009,.0004])
    def skin(t,a,lift=0):
        radius=rad(t)+lift
        return sample(c,t)+radius[...,None]*(np.sin(a)[...,None]*sample(side,t)+
                        np.cos(a)[...,None]*sample(up,t)*1.04)
    def add(name,mat,P,N,tint=1):
        share=smoothstep(-.142,-.345,P[...,2])*.61
        F.add(name,"dyn:tail0",mat,P,N,share=share,col=np.ones_like(P)*tint)
    def panel(name,mat,grid,centre,crease=50,tint=1):
        P=facing(grid_tris(grid),grid_tris(grid-centre))
        add(name,mat,P,corner_normals(P,crease),tint)
    # Three nested, convex lames. Each profile describes the centre ridge
    # and the two swept-back corners (y,z,half-width,side y,side z).
    # The leading row of each lame sits beneath its predecessor.
    courses=[
      [(.681,-.060,.043,.681,-.043),(.654,-.091,.054,.652,-.061),
       (.635,-.118,.062,.634,-.077),(.612,-.147,.065,.609,-.098)],
      [(.634,-.099,.047,.620,-.067),(.614,-.129,.054,.601,-.091),
       (.599,-.163,.058,.582,-.120),(.581,-.201,.060,.558,-.147)],
      [(.598,-.147,.046,.576,-.111),(.577,-.172,.051,.557,-.136),
       (.561,-.209,.056,.535,-.165),(.533,-.256,.055,.499,-.196)]]
    u=np.array([-1,-.974,-.885,-.866,-.63,-.36,-.06,0,.06,.36,.63,.866,.885,.974,1.])
    a=np.abs(u)
    for i,profile in enumerate(courses):
        rows=[]
        for j,(y,z,w,ey,ez) in enumerate(profile):
            # Flat ridgeline facets, a pointed lower edge and turned-down sides.
            offset_x=np.interp(-z,[.06,.14,.20,.243],[0,-.003,-.013,-.024])
            f=.55*a+.45*a*a
            lip=(.006 if i==2 else .013)*(1-a)**3 if j==3 else 0
            rows.append(np.stack([offset_x+w*u,y+(ey-y)*f-lip,z+(ez-z)*f-lip*.53],-1))
        start,mid,near,end=rows
        g=np.array([start,mid,near,.35*near+.65*end,.30*near+.70*end,
                    .06*near+.94*end,end])
        # Give the gold folds a shallow raised bevel and close all four edges.
        normal=unit(np.cross(np.gradient(g,axis=1),np.gradient(g,axis=0)))
        normal*=np.where(normal[...,2:3]>0,-1,1)
        crown=np.maximum(np.array([0,0,0,0,1,1,.26])[:,None],
                         np.array([.26,1,1,0,0,0,0,0,0,0,0,0,1,1,.26])[None,:])
        inner=g-normal*.006
        outer=g+normal*(.0018*crown[...,None])
        front=facing(grid_tris(outer),grid_tris(normal))
        rr,cc=np.indices(outer.shape[:2])
        rc=grid_tris(np.stack((rr,cc,rr*0),-1)).mean(1)
        trim=(rc[:,0]>3)|(rc[:,1]<3)|(rc[:,1]>11)
        for mask,mat in [(~trim,"Plate"),(trim,"Gold")]:
            p=front[mask]
            add("spine_lame",mat,p,corner_normals(p,40),1.10)
        back=facing(grid_tris(inner),-grid_tris(normal))
        add("lame_back","Dark",back,corner_normals(back,48))
        for edge,inside,mat in ((0,1,"Dark"),(-1,-2,"Gold")):
            for grid,base in ((outer,inner),(outer.transpose(1,0,2),inner.transpose(1,0,2))):
                p=grid_tris(np.stack([grid[edge],base[edge]]))
                n=grid[edge]-grid[inside]
                p=facing(p,grid_tris(np.stack([n,n])))
                add("lame_fold",mat if grid is outer else "Gold",p,corner_normals(p,40))

    # Underside in oxblood with deep plum along the flanks.
    for j,k,mat,color in ((-6,6,"Horn",1.15),(6,10,"Red",.40)):
        angles=np.arange(j,k+1)*np.pi/8
        h=np.linspace(0,1,53)[:,None]
        panel("tail_hide",mat,skin(h,angles),sample(c,h),68,color)
    # Staggered scutes. The centre of each point overlaps the next row.
    marks=np.linspace(.252,.873,12)
    for i,(lo,hi) in enumerate(zip(marks,marks[1:])):
        if i==0:
            # One continuous, rolled scale at the joint. Its leading edge
            # turns under the hide, with a single sweep over the next row.
            a=np.linspace(-np.pi,np.pi,33)
            v=np.array([-.095,-.09,-.05,.07,.76,.97,1.,1.012])[:,None]
            t=lo+(hi-lo)*(v+.29*(.5+.5*np.cos(5*a)))
            h=rad(t)*np.array([-.12,.048,.095,.10,.16,.20,.18,-.06])[:,None]
            grid=skin(t,a,h)
            for m,l,r,tint in (("Horn",0,2,.9),("Scale",2,5,.95),("Horn",5,7,1)):
                panel("tail_cuff",m,grid[l:r+1],sample(c,t[l:r+1]),40,tint)
            continue
        for mid,width,mat in ((-1.18,.95,"Scale"),(1.18,.95,"Scale"),(0.,.91,"Plate")):
            u=np.linspace(-1.,1.,7)
            a=mid+width*u
            v=np.array([-.15,.15,.76,.97,1.,1.012])[:,None]
            t=lo+(hi-lo)*(v+.32*(1-u*u))
            h=rad(t)*np.array([-.10,.08,.16,.20,.18,-.06])[:,None]*(1-.34*u*u)
            grid=skin(t,a,h)
            panel("tail_scute",mat,grid[:4],sample(c,t[:4]),55,1.12 if i%2 else .89)
            panel("tail_lip","Gold" if i in (0,4,9,12) else "Horn",
                  grid[3:],sample(c,t[3:]),32)
        if i>0 and i<12:
            t=lo+.52*(hi-lo)
            n=sample(up,t)
            f=sample(axis,t)
            w=sample(side,t)
            r=rad(t)
            centre=sample(c,t)+n*r*1.07
            a=np.arange(8)*np.pi/4
            g=[]
            for y,z,k in ((0.,0.,1.),(.36,.25,.76),(.73,.73,.43),(.97,1.47,.018)):
                g.append(centre+r*(n*y+f*z+k*(np.cos(a)[:,None]*w*.24+np.sin(a)[:,None]*f*.55)))
            g=np.array(g)[:,np.arange(9)%8]
            panel("tail_thorn","Garnet",g,g[:,:8].mean(1,keepdims=True),42,.70)
    # A gold socket and a two-edged, recurved spear point with a ruby core.
    for t in (.845,.871):
        a=np.linspace(0,2*np.pi,17)
        h=t+np.array([-.009,-.006,.006,.009])[:,None]
        g=skin(h,a,np.array([-.001,.006,.006,-.001])[:,None])
        panel("barb_ring","Gold",g,sample(c,h),38)
    root=sample(c,.867)
    f=unit(c[-1]-root)
    w=unit(sample(up,.91))
    n=unit(np.cross(w,f))
    w=unit(np.cross(f,n))
    for s in (-1,1):
        for q in (-1,1):
            g=[]
            for t,r,b in ((-.012,.012,.010),(.004,.041,.012),(.027,.037,.016),
                          (.060,.022,.012),(.100,.009,.006),(.142,.0006,.0004)):
                center=root+f*t+w*(1.8*t*t)
                g.append([center+n*s*b,center+w*q*r*.72+n*s*b*.42,center+w*q*r])
            for j,mat in enumerate(("Garnet","Gold")):
                P=grid_tris(np.array(g)[:,j:j+2])
                P=facing(P,np.broadcast_to(n*s,P.shape))
                add("tail_barb",mat,P,corner_normals(P,33),.82 if j==0 else 1)
dragon_tail()
F.save()
