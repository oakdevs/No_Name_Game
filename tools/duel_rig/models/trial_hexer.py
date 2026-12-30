"""The Hexer: swept dark violet hair over shaved sides, scar, high collar and long coat with golden flames, wound scarf, burning book."""
from parts import *
from kit import grid_tris, round_profile, corner_normals
from parts_finery import buckle
from surfaces import field_mesh, chain, join, bone
from parts_orc import Orc
from parts_robe import gown_chains
from parts_shroud import border, on_grid
from parts_tome import flames, open_tome

SKELETON = {
    "hip": (.059,.567,-.004), "knee": (.082,.337,.013), "ankle": (.110,.103,-.010),
    "shoulder": (.111,.792,-.004), "elbow": (.148,.653,-.018), "hand": (.212,.519,-.007),
    "hand_r": (-.222,.522,.020), "elbow_r": (-.148,.653,-.011),
    "neck": (0,.867,-.016), "waist": 0.640,
    "skirt": {"follow": 1.0, "swing": .55},
    "weapon": {"hand": "r", "way": (0, 0.10, 1), "edge": (0, -1, 0), "tip": 0.170, "base": 0.060},
    "cape": [(0.080, 0.770, -0.085), (0.180, 0.485, -0.045), (0.229, 0.179, -0.061)],
    "chains": gown_chains("coat", (-150, -90, -30, 30, 90, 150), 0.610, 0.170, (0.082, 0.084), (0.192, 0.147), joints=4, bulge=0.004),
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
from parts_body_trial_hexer import mantle, legs, sleeve, free_hand, skirt
F.trunk([(.560,.076,.089,.072),(.606,.069,.090,.067),(.626,.068,.088,.066),
         (.641,.074,.095,.072),(.655,.073,.092,.072),(.706,.095,.101,.082),
         (.748,.103,.096,.088),(.783,.100,.080,.076),(.840,.047,.047,.045)])
F.cuirass(.597,.840,"Maroon",rows=13,count=24)
F.trunk_band("belt", 0.618, 0, 360, "Glove", 0.0390, 0.0095, 0.008, 26, closed=True)
c = F.T.on(np.array([0.618]), np.array([0.0]), 0.0170)[0][0]
buckle(F, c, v3(0, 0, 1), (1, 0, 0), (0.0285, 0.0350), "Gold", wire=0.0125, pin=False)
chest = lambda x, h: (lambda q: (q[0][0], q[1][0]))(F.T.on(np.array([.638+(h-.638)*1.39]), np.array([math.asin(x / 0.092)]), 0.002))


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
halves = {}
for s in (1, -1):
    G = skirt(F,s)
    border(F, G, "gown:coat", "Gold", "l", 0.0110, 0.0052)
    halves[s] = G[:, :12]
# Hooked embroidery, in millimetres from the centre seam. Each branch
# starts inside either the facing or a wider tongue of the same motif.
for s, ways in (
    (-1,[(16,[(6,479),(17,495),(21,519),(29,540)]),
         (19,[(7,395),(19,431),(35,446),(46,438),(49,422)]),
         (24,[(6,308),(17,330),(35,338),(49,327),(52,306)]),
         (18,[(36,335),(47,353),(43,374),(36,387)]),
         (19,[(6,264),(14,287),(22,303),(39,310)]),
         (23,[(44,174),(16,193),(13,221),(27,244),(42,253)])]),
    (1,[(16,[(7,517),(12,542),(10,561),(18,581)]),
        (20,[(7,500),(24,494),(36,478),(35,458)]),
        (12,[(24,491),(30,507),(25,518)]),
        (24,[(7,357),(30,368),(41,389),(35,410),(33,424)]),
        (23,[(7,222),(29,241),(45,250),(51,269),(42,293),(44,314)]),
        (14,[(42,248),(58,243),(62,225)]),
        (18,[(7,178),(20,198),(22,225),(16,248)])])):
    grid = halves[s]
    def relief(x,y):
        row = np.array([[np.interp(y,c[::-1,1],c[::-1,j]) for j in (0,2)]
                        for c in grid.transpose(1,0,2)])
        return np.interp(abs(x),abs(row[:,0]),row[:,1])
    for width, way in ways:
        w = width*.001
        u = np.linspace(0,1,12)
        path = spline(np.array(way)*[.001*s,.001],u)
        # Extend the curls over the turn of the first pleat.
        path[:,0] *= 1+.35*np.clip((.54-path[:,1])/.23,0,1)
        dx,dy = unit(np.gradient(path,axis=0)).T
        half = w*.49*np.interp(u,[0,.25,.56,.82,1],[.97,1,.73,.36,.02])
        strip = []
        for k,h in [(-1,-.002),(-1,.006),(0,.009),(1,.006),(1,-.002)]:
            xy = path + k*half[:,None]*np.stack((dy,-dx),-1)
            strip.append([(x,y,relief(x,y)+h) for x,y in xy])
        P = grid_tris(np.array(strip))
        if np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])[:,2].sum()<0:
            P = P[:,::-1]
        F.add("flame_trim","gown:coat","Gold",P,corner_normals(P,65))

# Collar, golden edge and curls of flame.
# Sloping rim, cut away below the jaw, with a narrow opening at centre.
a = np.radians(np.linspace(6,354,31))
c = np.cos(a)
G = np.array([np.stack((w*np.sin(a), y - .016*c - .019*np.maximum(c,0)**4,
                       np.where(c>0,front,back)*c-.006),-1)
              for w,front,back,y in [(.082,.093,.067,.890),(.077,.088,.063,.846),(.073,.083,.067,.804)]])
F.cloth("collar","chest","Maroon",G,.006,70,(0,.85,-.006),("Gold","ltr",.010,.0045))
for s in (1, -1):
    on = on_grid(G[:, :10] if s > 0 else G[:, -10:], (0, 0.85, -0.010), off=0.0058)
    for w, way in ((0.0120, ((505, 522), (494, 492), (462, 478), (437, 460), (436, 432), (406, 406))), (0.0110, ((470, 482), (484, 456), (468, 434), (452, 446)))):
        lick(on, [(abs(x) * s, y) for x, y in [(x, 0.815 + (y - 0.795) * 0.68) for x, y in D2(way, 520)]], w, "chest", steps=10, h=0.0045)

mantle(F)
F.cape("Maroon", width=(0.074, 0.167, 0.206, 0.229), wrap=(77, 131, 123, 88), depth=(0.040, 0.080, 0.118, 0.124), z=(-0.051, -0.054, -0.051), tuck=.40, top=0.740, hem=0.179, wave=0, folds=4, fold=0.011, nu=25, nv=9, trim=("Gold", "b", 0.0230, 0.0040), shade=0.48)

# ---------------------------------------------------------------- arms
for s in (1, -1):
    t = TAG[s]
    el, wr = F.j("farm_" + t), F.j("hand_" + t)
    sleeve(F,s,el,wr)
    # Lay the centre of the flame on the outward-facing meridian.
    d = unit(wr-el)
    out = unit(v3(s,0,0)-s*d[0]*d)
    across = s*np.cross(d,out)
    for w, way in ((.024,[(.77,-.25),(.66,-.03),(.53,.09),(.42,.00),(.33,-.19),(.31,-.39)]),
                   (.018,[(.65,-.02),(.64,.35),(.59,.56),(.45,.74)]),
                   (.014,[(.58,.03),(.54,-.21),(.57,-.43),(.67,-.62)])):
        u = np.linspace(0,1,13)
        v,a = spline(way,u).T
        a += .09
        n = np.cos(a[:,None])*out+np.sin(a[:,None])*across
        q = el+(wr-el)*v[:,None]+n*(.049-.011*v[:,None])
        F.add("cuff_flame","farm","Gold",*sweep(q,bar(w,.004,.3),n,
              scale=np.interp(u,[0,.23,.54,.8,1],[.89,1,.72,.44,.025]),crease=60),side=t)
# Keep the original book grip and wrist frame.
def book_glove(s):
    wr = F.j("hand_"+TAG[s])
    def local(x,y,z):
        return wr + v3(s*x,y,z)
    def surface(p):
        d = bone(p,local(0,.004,0),local(.026,-.005,.074),.028,.037)
        thumb = [(-.004,.005,.020),(-.025,.018,.057),(-.016,.026,.085)]
        return join(d,chain(p,[local(*q) for q in thumb],[.018,.015,.012],.004),.008)
    F.add("glove","hand","Glove",*field_mesh(surface,wr+[-.065,-.11,-.06],wr+[.07,.065,.125],.004,460),side=TAG[s])
    for i in range(3):
        h = -.044+i*.026
        path = [(.026,h*.55,.059),(.043,h,.091+h*.36),(.041,h,.133+h*.36),
                (.019,h,.145+h*.36),(-.014+.004*i,h+.002,.144+h*.36)]
        u = np.r_[np.linspace(0,.8,10),.87,.93,.975,1]
        line = spline([local(*q) for q in path],u)
        radius = .012*np.interp(u,[0,.23,.68,.87,.93,.975,1],[.9,1.1,.95,.94,.85,.61,.16])
        F.add("finger","hand","Glove",*sweep(line,round_profile(8),v3(0,1,0),scale=radius,crease=80),side=TAG[s])
free_hand(F)
book_glove(-1)

# ---------------------------------------------------------------- legs
legs(F)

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
