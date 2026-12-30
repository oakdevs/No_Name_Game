"""The Hexer: swept dark violet hair over shaved sides, scar, high collar and long coat with golden flames, wound scarf, burning book."""
from parts import *
from kit import grid_tris, round_profile, corner_normals
from parts_finery import buckle
from surfaces import field_mesh, chain, join, bone
from parts_orc import Orc
from parts_robe import gown_chains
from parts_shroud import border, coat_half, on_grid, sole_line
from parts_tome import flames, open_tome

SKELETON = {
    "hip": (0.068, 0.560, 0.000), "knee": (0.100, 0.330, 0.008), "ankle": (0.128, 0.105, -0.012),
    "shoulder": (0.112, 0.786, -0.012), "elbow": (0.160, 0.666, -0.020), "hand": (0.222, 0.522, 0.020),
    "neck": (0, 0.879, -0.026), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": 0.24},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.170, "base": 0.060},
    "cape": [(0.080, 0.770, -0.085), (0.130, 0.560, -0.135), (0.186, 0.245, -0.192)],
    "chains": gown_chains("coat", (-150, -90, -30, 30, 90, 150), 0.610, 0.170, (0.082, 0.084), (0.186, 0.150), joints=4, bulge=0.004),
}
F = Orc("trial_hexer", SKELETON, {
    "Skin": painted("trial_hexer_face.png", 0.60, 0.15, faces=4), "Hair": painted("trial_hexer_hair.png", 0.50, 0.06), "Shaved": matte("#8c7068", 0.80),
    "Maroon": matte("#641429", 0.80, glow=0.04), "Lining": matte("#390c1a", 0.86), "Gold": metal("#e59a1c", 0.38, 0.35, glow=0.08), "Glove": matte("#4b2f2f", 0.58),
    "Paper": matte("#f0dcbc", 0.80), "Flame": matte("#ff9d10", 0.40, glow=0.95), "Core": matte("#ffe35a", 0.40, glow=1.0),
})
UP = v3(0, 1, 0)

# ---------------------------------------------------------------- head
from head_trial_hexer import build_head
build_head(F, F.head(scale=0.785))

# ---------------------------------------------------------------- body
F.trunk([(0.540, 0.084, 0.082, 0.076), (0.620, 0.076, 0.080, 0.070), (0.690, 0.088, 0.088, 0.076), (0.745, 0.096, 0.086, 0.078), (0.790, 0.082, 0.064, 0.066), (0.840, 0.048, 0.044, 0.044)])
F.cuirass(0.600, 0.830, "Maroon", rows=8, count=26)
F.trunk_band("belt", 0.618, 0, 360, "Glove", 0.0440, 0.0075, 0.006, 26, closed=True)
c = F.T.on(np.array([0.618]), np.array([0.0]), 0.0170)[0][0]
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0285, 0.0350), "Gold", wire=0.0125, pin=False)
chest = lambda x, h: (lambda q: (q[0][0], q[1][0]))(F.T.on(np.array([h]), np.array([math.asin(x / 0.092)]), 0.0008))


def lick(on, way, w, region, name="flame_trim", steps=9, h=0.0052):
    """Golden tongue from a broad foot to a sharp tip."""
    q = np.array([on(x, y) for x, y in even(np.array([(*p, 0.0) for p in way], float), np.linspace(0, 1, steps))[:, :2]])
    F.add(name, region, "Gold", *sweep(q[:, 0], bar(w, h, 0.28), q[:, 1], scale=np.interp(np.linspace(0, 1, steps), [0, 0.25, 0.6, 1], [0.85, 1.0, 0.62, 0.05]), crease=50))


def D2(way, mid=568):  # from the enlarged drawing of the front, seen from its opening
    return [((x - mid) * 0.00055, (1967 - y) * 0.00055) for x, y in way]


for s in (1, -1):
    lick(chest, D2(((568 + 11 * s, 800), (568 + 11 * s, 760), (568 + 11 * s, 720), (568 + 12 * s, 672))), 0.0135, "chest", steps=7)
lick(chest, D2(((556, 760), (536, 730), (540, 706), (530, 690), (512, 678))), 0.0170, "chest")
lick(chest, D2(((550, 772), (532, 757), (518, 736))), 0.0100, "chest", steps=6)
lick(chest, D2(((578, 730), (596, 706), (610, 694), (612, 678))), 0.0170, "chest")
lick(chest, D2(((578, 790), (596, 770), (602, 738))), 0.0100, "chest", steps=6)

# Coat with golden hem, golden edges and flames that lick out from them.
R0, R1 = (0.080, 0.084), (0.186, 0.150)
halves = {}
for s in (1, -1):
    G = coat_half(F, s, 0.606, 0.160, R0, R1, (2.5, 2.0), (180.4, 180.4), "gown:coat", "Maroon", hem=lambda a: 0.026 * np.sin(np.radians(a)) ** 2, folds=6, fold=0.016, nu=29, nv=9, trim=("Gold", "b", 0.0260, 0.0055))
    border(F, G, "gown:coat", "Gold", "l", 0.0110, 0.0052)
    halves[s] = G[:, :12]
for s, ways in ((-1, ((0.0150, ((556, 1090), (534, 1050), (520, 983))), (0.0170, ((556, 1240), (530, 1185), (505, 1174), (487, 1184), (478, 1211))), (0.0270, ((558, 1410), (523, 1375), (498, 1374), (482, 1392), (480, 1424))), (0.0230, ((525, 1382), (498, 1366), (493, 1333), (510, 1284))),
                     (0.0250, ((500, 1640), (538, 1590), (530, 1525), (490, 1476))), (0.0190, ((556, 1480), (548, 1440), (520, 1410))))),
                (1, ((0.0160, ((578, 1010), (572, 960), (598, 905))), (0.0210, ((582, 1050), (612, 1074), (630, 1095), (626, 1130))), (0.0130, ((600, 1085), (622, 1075), (612, 1052))), (0.0230, ((586, 1310), (612, 1296), (635, 1259), (625, 1195))),
                     (0.0260, ((594, 1550), (639, 1528), (662, 1495), (660, 1466), (645, 1435), (650, 1392))), (0.0130, ((630, 1530), (660, 1525), (660, 1546))), (0.0200, ((584, 1640), (592, 1600), (604, 1540)))))):
    for w, way in ways:
        # Project both edges of each curved ribbon onto the folded coat.
        grid = halves[s]
        def relief(x,y):
            row = np.array([[np.interp(y,c[::-1,1],c[::-1,j]) for j in (0,2)]
                            for c in grid.transpose(1,0,2)])
            return np.interp(abs(x),abs(row[:,0]),row[:,1])
        u = np.linspace(0,1,13)
        path = spline(D2(way),u)
        dx,dy = unit(np.gradient(path,axis=0)).T
        half = w*.57*np.interp(u,[0,.25,.56,.82,1],[.97,1,.73,.36,.02])
        strip = []
        for k,h in [(-1,-.002),(-1,.003),(-.88,.004),(0,.0045),(.88,.004),(1,.003),(1,-.002)]:
            xy = path + k*half[:,None]*np.stack((dy,-dx),-1)
            strip.append([(x,y,relief(x,y)+h) for x,y in xy])
        P = grid_tris(np.array(strip))
        if np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])[:,2].sum()<0:
            P = P[:,::-1]
        F.add("flame_trim","gown:coat","Gold",P,corner_normals(P,65))

# Collar, golden edge and curls of flame.
# Sloping rim, cut away below the jaw, with a narrow opening at centre.
a = np.radians(np.linspace(5,355,37))
c = np.cos(a)
G = np.array([np.stack((w*np.sin(a), y - .006*c - .006*np.maximum(c,0)**6,
                       np.where(c>0,front,back)*c-.012),-1)
              for w,front,back,y in [(.080,.073,.029,.877),(.078,.075,.035,.845),(.076,.074,.047,.808)]])
F.cloth("collar", "chest","Maroon",G,.006,70,(0,.85,-.012),("Gold","ltr",.009,.0045))
F.cloth("collar_lining", "chest", "Lining", np.array([G[0] * [0.96, 1, 0.96] - [0, 0.002, 0], G[-1] * [0.94, 1, 0.94]]), 0.002, 70, (0, 0.85, -0.01))
for s in (1, -1):
    on = on_grid(G[:, :10] if s > 0 else G[:, -10:], (0, 0.85, -0.010), off=0.0058)
    for w, way in ((0.0120, ((505, 522), (494, 492), (462, 478), (437, 460), (436, 432), (406, 406))), (0.0110, ((470, 482), (484, 456), (468, 434), (452, 446)))):
        lick(on, [(abs(x) * s, y) for x, y in [(x, 0.815 + (y - 0.795) * 0.68) for x, y in D2(way, 520)]], w, "chest", steps=10, h=0.0045)

# Scarf wound round the shoulders: deep folds that meet where its ends cross, over a long cape.
# Three rolled folds. Interpolate the drop independently at neck,
# shoulder and centre back so the ridges follow the same drape.
a = np.linspace(0,2*np.pi,45)
sn,cs = np.sin(a),np.cos(a)
rear = np.maximum(0,1-np.abs(a-np.pi)/1.65)
front = np.maximum(cs,0)**2
rings = []
for t in np.linspace(0,1,19):
    roll = np.sin(6*np.pi*t-.6)
    radius = .010*roll
    w = np.interp(t,[0,.32,.68,1],[.123,.186,.201,.213])
    # Clear the shoulder cap even in the valley of the upper fold.
    w += .008*np.sin(np.pi*min(1,t/.39))
    h = .828-.150*t - (.043+.110*t)*rear + (.082*t-.019)*front
    depth = np.where(cs>0,.097+.032*t,.114+.040*t-.008*t**8)
    rings.append(np.stack(((w+radius)*sn,h+.003*roll,(depth+radius)*cs-.014),-1))
Q = np.array(rings)
# Carry the shadow of each rolled edge into its recessed row.
P,N = sheet(Q,.006,back=False,crease=95,center=(0,.69,-.015))
row = np.concatenate([np.argmin(np.sum((part[:,None,:]-Q.reshape(-1,3))**2,axis=2),axis=1)
                      for part in np.array_split(P.reshape(-1,3),64)]).reshape(P.shape[:2]) // len(a)
tone = .81 + .39*np.sin(np.pi*row/3-.60)
F.add("scarf","capelet","Maroon",P,N,col=np.repeat(tone[...,None],3,axis=-1))
# Continue the two ends across the breast, placing the upper end over the other.
for sign, height in [(1,.112),(-1,.132)]:
    line = spline(np.array([[sign*x,y,z] for x,y,z in [
        (-.096,.763,-.027),(-.096,.780,.030),(-.090,.780,.078),(-.046,.770,height-.009),
        (.026,.735,height),(.114,.709,.092),(.154,.702,.055),(.169,.702,-.009)]]),np.linspace(0,1,17))
    section = np.array([(.024*np.cos(u),.014*np.sin(u)) for u in np.arange(10)*np.pi/5])
    F.add("scarf_fold","capelet","Maroon",*sweep(line,section,v3(0,0,1),
          scale=np.interp(np.linspace(0,1,17),[0,.17,.83,1],[.08,1,1,.15]),crease=70))
F.cape("Maroon", width=(0.092, 0.147, 0.214), wrap=(60, 66, 68), depth=(0.060, 0.103, 0.150), z=(-0.055, -0.060, -0.062), top=0.775, hem=0.230, wave=0, folds=4, fold=0.020, nu=25, nv=9, trim=("Gold", "b", 0.0260, 0.0055), shade=0.35)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    el, wr = F.j("farm_" + t), F.j("hand_" + t)
    F.arm(s, "Maroon", r=(0.043, 0.041, 0.041, 0.038), wrinkles=0.0036, tris=420, to=0.80)
    F.limb_wrap(s, el, wr, 0.22, 0.90, (0.0450, 0.0420), "Maroon", "farm", folds=0, h=0.0, name="cuff")
    for a, b, r0, r1 in ((0.12, 0.26, 0.0440, 0.0440), (0.78, 0.92, 0.0400, 0.0395)):
        F.limb_wrap(s, el, wr, a, b, (r0, r1), "Gold", "farm", folds=1, h=0.0070, name="cuff_band")
    # Lay the centre of the flame on the outward-facing meridian.
    d = unit(wr-el)
    out = unit(v3(s,0,0)-s*d[0]*d)
    across = s*np.cross(d,out)
    for w, way in ((.030,[(.74,-.12),(.64,.05),(.55,.25),(.42,.01),(.34,.12),(.31,.46)]),
                   (.019,[(.69,.0),(.63,-.35),(.54,-.47),(.47,-.39)]),
                   (.016,[(.72,.04),(.70,.48),(.61,.72),(.51,.77)])):
        u = np.linspace(0,1,13)
        v,a = spline(way,u).T
        a += .34
        n = np.cos(a[:,None])*out+np.sin(a[:,None])*across
        q = el+(wr-el)*v[:,None]+n*.045
        F.add("cuff_flame","farm","Gold",*sweep(q,bar(w,.004,.3),n,
              scale=np.interp(u,[0,.23,.54,.8,1],[.89,1,.72,.44,.025]),crease=60),side=t)
# Knit the thumb into the palm, keeping each finger a separate sweep.
def glove(s):
    wr = F.j("hand_"+TAG[s])
    def local(x,y,z):
        return wr + v3(s*x,y,z)
    def surface(p):
        if s>0:
            d = bone(p,local(-.009,.024,-.005),local(.013,-.048,.007),.027,.034)
            d = join(d,bone(p,local(.013,-.041,-.021),local(.013,-.042,.034),.023,.024),.008)
            thumb = [(-.004,-.008,.019),(-.009,-.037,.061),(-.017,-.085,.085)]
        else:
            d = bone(p,local(0,.004,0),local(.026,-.005,.074),.028,.037)
            thumb = [(-.004,.005,.020),(-.025,.018,.057),(-.016,.026,.085)]
        return join(d,chain(p,[local(*q) for q in thumb],[.018,.015,.012],.004),.008)
    F.add("glove","hand","Glove",*field_mesh(surface,wr+[-.065,-.11,-.06],wr+[.07,.065,.125],.004,460),side=TAG[s])
    for i in range(4 if s>0 else 3):
        if s>0:
            z = .041-.023*i
            length = [.112,.124,.117,.098][i]
            path = [(.011,-.041,z*.78),(.023-.004*i,-.065,z),
                    (.034-.010*i,-length+.021,z+.006-.002*i),(.026-.011*i,-length,z+.011-.002*i)]
        else:
            h = -.044+i*.026
            path = [(.026,h*.55,.059),(.043,h,.091+h*.36),(.041,h,.133+h*.36),
                    (.019,h,.145+h*.36),(-.014+.004*i,h+.002,.144+h*.36)]
        u = np.linspace(0,1,12)
        line = spline([local(*q) for q in path],u)
        radius = (.0115 if s>0 else .012)*np.interp(u,[0,.23,.68,.86,.94,1],[.9,1.1,.95,.94,.78,.23])
        F.add("finger","hand","Glove",*sweep(line,round_profile(7),v3(1,0,0),scale=radius,crease=80),side=TAG[s])
glove(1)
glove(-1)

# ---------------------------------------------------------------- legs
# No trousers: the coat hides the legs, and at a bent knee they came through it. The boot shafts are closed above instead.
for s in (1, -1):
    F.stomper(s, size=(0.78, 0.88, 0.80), mat="Glove", toe="Glove", sole="Glove", rivets=(), tint=(1.0, 0.78), tris=560)
    sole_line(F, s, (0.78, 0.88, 0.80))
    F.leg_ring("boot_shaft", s, "Glove", ((0.002, 0.200), (0.036, 0.190), (0.043, 0.184), (0.050, 0.166), (0.056, 0.150), (0.064, 0.134), (0.063, 0.122), (0.056, 0.114), (0.058, 0.090), (0.062, 0.070)), count=20)

# ---------------------------------------------------------------- book
EMBLEM = [([(0.18, -0.36), (0.34, -0.10), (0.42, 0.12), (0.62, 0.22), (0.84, 0.36)], 0.026), ([(0.38, 0.02), (0.60, 0.00), (0.74, 0.10), (0.80, 0.20)], 0.018), ([(0.26, -0.22), (0.46, -0.22), (0.58, -0.14), (0.60, -0.04)], 0.016)]
spine = F.j("hand_r") + v3(0,.028,.110)
B = (spine, v3(1,0,0), v3(0,.342,-.93969), v3(0,.93969,.342))
open_tome(F, B, page=(0.092, 0.150), rise=17, leaves=1, cover="Maroon", metal_="Gold", emblem=EMBLEM)
FIRE = [(0.0200, [(0.010, 0.012), (0.034, 0.052), (0.072, 0.074), (0.096, 0.112), (0.086, 0.158), (0.062, 0.196)]),
        (0.0130, [(0.050, 0.050), (0.050, 0.092), (0.030, 0.118), (0.004, 0.112), (0.002, 0.092)]),
        (0.0110, [(0.080, 0.062), (0.108, 0.084), (0.128, 0.082), (0.130, 0.110), (0.112, 0.126)])]
fire_frame = (spine+v3(0,.050,-.018),v3(1,0,0),UP,v3(0,0,1))
flames(F, fire_frame, [(w * (1.0 if s > 0 else 0.92), [(x * s*.78, y*.90*(1 if s>0 else .90), .018*s*(i-1)+.026*math.sin(y*32+s)+.26*y) for x, y in way]) for s in (1, -1) for i, (w, way) in enumerate(FIRE)], core="Core", thick=.75,steps=10)
F.save()
