"""Brug's hanging hand, modelled in the plane of the palm."""
from parts import *


def open_hand(F):
    # Millimetres from the hand joint. The last two fingers curl further in.
    root = F.j("hand_l")
    fingers = [
        (48, 19, -118, 29), (13, 20, -137, 39),
        (-22, 19, -130, 44), (-54, 17, -112, 42)
    ]

    def palm(p):
        d = bone(p, (-10, 103, -15), (1, 53, -6), 49, 56)
        d = join(d, ball(p, (4, 4, -3), (54, 68, 76)), 17)
        d = join(d, box(p, (9, -21, -4), (40, 28, 68), 22), 18)
        for z, r, end, bend in fingers:
            q = [(26, -27, z), (25, -65, z-2), (13, end+22, z-4), (23-bend, end, z-6)]
            d = join(d, chain(p, q, [r+4, r, r*.93, r*.84], 6), 4)
        return join(d, chain(p, [(-13,26,35), (-38,4,56), (-54,-31,68), (-51,-66,71)],
                             [35,31,23,19], 10), 10)

    P, N = field_mesh(palm, (-90,-165,-92), (82,158,108), 3.6, 1700)
    F.add("open_hand", "hand", "Skin", root + P*.001, N,
          np.full(P.shape[:2]+(2,), .004), side="l", ao=.9)


def hip_plate(F, s, name, top, low, upper):
    # Wrap each thigh independently. The bottom flares over the trouser fold.
    a = np.linspace(-.06, np.pi+.06, 13)
    rows = []
    for t in (0,.47,1):
        width = .107 + .032*t + .009*upper
        depth = .135 + .006*t + .011*upper
        y = top + t*(low-top-.012*np.cos(a)**4)
        rows.append(np.stack([s*(.087+width*np.sin(a)), y,
                              depth*np.cos(a)+.009+.004*t], -1))
    G = np.array(rows)
    F.plate(name,"tasset",G,"Plate",(.087*s,.395,0),side=TAG[s],
            trim=("Steel","lbr",.016,.0055),thick=.009)
    return G


def grip(F):
    """Four bent fingers wrap the haft. The thumb returns over the index."""
    origin, axes = F.bones["weapon"]
    wrist = unit((-F.forearm_frame(-1)[2] @ axes)*[.6,.45,1])*98

    def shape(p):
        palm = bone(p,wrist,(-19,-9,-38),49,55)
        palm = join(palm,box(p,(-40,-12,-31),(24,63,36),18),13)
        fingers = []
        for y,r,length in [(40,18,45),(5,19,50),(-31,18.5,47),(-64,16,40)]:
            path = [(-49,y,-9),(-43,y,25),(-22,y,length),
                    (15,y-1,length),(41,y-2,22),(41,y-2,-6),(28,y-1,-29)]
            fingers.append(chain(p,path,[r+3,r+1,r,r,r,r-1,r-3],5))
        tip = chain(p,[(-6,35,-56),(31,54,-39),(49,60,-5),
                       (44,53,31),(21,41,58),(-4,34,63)],
                    [30,27,24,22,20,16],7)
        near = np.sort(np.stack(fingers+[tip],-1),axis=-1)
        d = join(palm,near[...,0],5)
        shade = np.clip(1-(near[...,1]-near[...,0])/15,0,1)*smoothstep(-7,3,palm-d)
        return np.maximum(d,24-np.hypot(p[...,0],p[...,2])),shade

    P,N = field_mesh(lambda p: shape(p)[0],(-105,-120,-165),(109,110,100),3.4,2090)
    tint = 1-shape(P)[1][...,None]*[.66,.69,.76]
    F.add("fist","hand","Skin",origin+.001*P@axes.T,N@axes.T,
          np.full(P.shape[:2]+(2,),.004),tint,side="r",ao=.9)


def war_boot(F,s):
    """Turn the whole boot about the ankle. Narrow the counter behind it."""
    start = len(F.M.parts)
    F.stomper(s,turn=0,shift=0,rivets=(42,138),top=.128,mat="Plate",
              toe="Steel",sole="Plate",strap=False,tint=(.72,.72),tris=460)
    c = F.j("foot_"+TAG[s])*[1,0,1]
    m = rot((0,1,0),s*17)
    for part in F.M.parts[start:]:
        # Keep the vamp, toe and band together when the ankle flexes.
        part["region"] = "foot"
        p = part["P"]-c
        if part["name"] == "sole":
            # Cross-sections through heel, arch and forefoot, with a bevel on both edges.
            rows = []
            for z,w,h in [(-.089,.004,0),(-.086,.039,0),(-.073,.064,0),
                          (-.048,.075,0),(-.012,.079,0),(-.008,.079,.019),
                          (.032,.084,.019),(.039,.086,0),(.081,.097,0),
                          (.119,.094,0),(.148,.075,0),(.169,.042,0),(.174,.003,0)]:
                # Skew the arch across the turned sole so the cut stays open in profile.
                shear = s*math.tan(D(17))*np.interp(z,[-.048,-.012,.039,.081],[0,1,1,0])
                rows.append([(w*u,y,z+shear*w*u) for u,y in
                             [(-.92,h),(.92,h),(1,h+.006),(1,.037),
                              (.96,.043),(-.96,.043),(-1,.037),(-1,h+.006)]])
            p = grid_tris(np.array(rows),wrap_u=True)
            # Orient adjacent faces consistently, including the underside of the arch.
            if np.cross(p[0,1]-p[0,0],p[0,2]-p[0,0])[1]>0:
                p = p[:,::-1]
            for row,sign in [(rows[0],-1),(rows[-1],1)]:
                end = np.array([[row[0],row[i],row[i+1]] for i in range(1,7)])
                p = np.concatenate((p,end if sign>0 else end[:,::-1]))
            part["P"] = p@m.T+c
            part["N"] = corner_normals(p,42)@m.T
            part["col"] = np.full_like(p,.66)
            continue
        if part["name"]=="boot":
            boot = p
            p[...,2] -= .30*np.minimum(p[...,2],0)
            part["N"] = unit(part["N"]+np.where(p[...,2:]<0,part["N"]*[0,0,.43],0))
        part["P"] = p@m.T+c
        part["N"] = part["N"]@m.T


    # Cast both edges of the strap onto the actual triangulated vamp.
    # The band curves with the toe rather than continuing up the shin.
    from mathutils.bvhtree import BVHTree
    shell = BVHTree.FromPolygons(boot.reshape(-1,3).tolist(),
                                 np.arange(boot.size//3).reshape(-1,3).tolist(),all_triangles=True)
    rows = []
    for a in np.linspace(-1.67,1.67,15):
        n = unit(v3(math.sin(a),.72*math.cos(a),.69*math.cos(a)))
        def point(w,h):
            origin = v3(0,.066,.024)+w*v3(0,-.78,.63)
            hit = shell.ray_cast(origin+n*.19,-n)[0]
            return c + m @ (np.array(hit)+n*h)
        rows.append([point(w,h) for w,h in bar(.037,.010,.3,.7)])
    P = grid_tris(np.array(rows),wrap_u=True)
    if np.cross(P[0,1]-P[0,0],P[0,2]-P[0,0]) @ (m@v3(0,-.78,.63)) < 0:
        P = P[:,::-1]
    for row in (rows[0],rows[-1]):
        cap = np.array([[row[0],row[i],row[i+1]] for i in range(1,5)])
        if np.cross(cap[0,1]-cap[0,0],cap[0,2]-cap[0,0]) @ (m@v3(0,1,1)) > 0:
            cap = cap[:,::-1]
        P = np.concatenate((P,cap))
    F.add("instep","foot","Steel",P,corner_normals(P,43),side=TAG[s],col=.79)
    for i in (2,-3):
        p = (rows[i][2]+rows[i][3])*.5
        n = unit(p-c-m@v3(0,.066,.024))
        F.add("instep_stud","foot","Steel",*dome(p,n,.011,.008,8,2),side=TAG[s])


def sleeve(F, s):
    """One continuous surface, including the woven stripes and turned hem."""
    tag = TAG[s]
    sh, el, wr = (F.j(b+tag) for b in ("uarm_", "farm_", "hand_"))
    a = np.radians([-180,-155,-130,-105,-80,-56,-41,-22,-12,-3,6,16,25,
                    34,44,62,77,90,104,119,140,160])
    d = unit(el-sh)
    x = unit(v3(s,0,0)-s*d[0]*d)
    z = np.cross(d,x)*s
    ring = np.cos(a)[:,None]*x + np.sin(a)[:,None]*z
    # Roll on the biceps, gathered cloth above the elbow, then into the cuff.
    prof = [(-.39,.008),(-.30,.058),(-.13,.085),(.10,.091),
            (.27,.091),(.51,.095),(.69,.094),(.75,.095),(.78,.086),
            (.80,.080),(.85,.084),(.94,.079),(1,.074),(1.18,.069),(1.45,.055)]
    G = []
    for t,r in prof:
        c = sh+(el-sh)*t if t<=1 else el+(wr-el)*(t-1)
        bend = np.sin(2*a+.3)*.005*np.exp(-((t-.8)/.26)**2)
        G.append(c+ring*r+bend[:,None]*d)
    P = grid_tris(np.array(G),flip=s<0,wrap_u=True)
    N = corner_normals(P,65)
    stripe = np.zeros((len(prof)-1,len(a)),bool)
    stripe[3:7,[7,8,9,11,12,13,16,17]] = True
    red = np.tile(stripe.ravel(),2)
    for sel, mat in [(red,"Red"),(~red,"Shirt")]:
        F.add("arm","sleeve",mat,P[sel],N[sel],side=tag)
