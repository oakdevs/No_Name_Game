"""Cloth and articulated harness for Aldric. Coordinates are in metres, +Z forward."""
from parts import *


def riding_cape(F):
    # The spine of the train lifts over the cantle. The two heavy returns
    # hang beside the horse, with less of the chains' pitch at the selvedge.
    u = np.linspace(-1, 1, 43)
    a = 1.56 * u
    def pleat(v, t):
        return np.cos(6*np.pi*v - 1.15*np.sin(np.pi*v) + .34*np.sin(4*t+3*v))

    rows = []
    for t in np.linspace(0, 1, 11):
        w = .134 + .148*t
        depth = .066 + .087*t
        wave = pleat(u,t)
        fold = (.012 + .027*t)*(wave+.55)
        x = (w + fold)*np.sin(a)
        y = .822 - t*(.633 - .020*u**2) - t**4*(.010*np.cos(4*np.pi*u+.3)+.006*np.cos(2*np.pi*u))
        z = -.070 - .039*t - (depth+fold)*np.cos(a)
        rows.append(np.stack([x,y,z], -1))
    G = np.array(rows)
    start = len(F.M.parts)
    F.add("cape", "cape", "Cloak", *sheet(G,.005,center=(0,.5,0)))
    for path, inward, n, closed in edge_path(G,surface_normals(G,(0,.5,0)),"lbr"):
        # Fold the binding over the cut edge.
        bands = np.array([path + n*h + inward*b for b,h in
                          [(.018,.003),(.001,.003),(-.002,0),(-.002,-.006),(.020,-.007)]])
        P = grid_tris(bands)
        if np.sum(np.cross(P[0,1]-P[0,0], P[0,2]-P[0,0])*n[0]) < 0:
            P = P[:,::-1]
        F.add("cape_binding","cape","Gold",P,corner_normals(P,55))
    for p in F.M.parts[start:]:
        # Follow the cloth coordinates through the pleats. Radius alone
        # would lift each valley away from its neighbouring crests.
        idx = np.argmin(np.sum((p["P"][...,None,:]-G.reshape(-1,3))**2,axis=-1),axis=-1)
        v = u[idx % len(u)]
        t = (idx // len(u))/(len(G)-1)
        p["share"] = 1 - .96*smoothstep(.17,1.06,abs(v))
        if p["name"] == "cape":
            light = .66 + .34*pleat(v,t)
            p["col"] = np.repeat(light[...,None],3,axis=2)


def hip_plates(F,s):
    # Each lame wraps the same thigh as the breeches beneath it.
    side = TAG[s]
    hip, knee = F.j("thigh_"+side), F.j("shin_"+side)
    for upper in [False, True]:
        u = np.linspace(0,1,13)
        rows = []
        for t in np.linspace(0,1,4):
            top = .600 if upper else .555
            bottom = (.510 if upper else .445) - .022*np.sin(np.pi*u) + .023*u
            y = top + (bottom-top)*t
            f = smoothstep(.606,.555,y)
            a = np.radians(-33 + 176*u + 5*t)
            ctr = hip + (knee-hip)*((hip[1]-y)/(hip[1]-knee[1]))[:,None]
            r = (.081 if upper else .072) + .006*t
            x = (1-f)*(.040+.073*np.sin(1.96*u)) + f*(s*ctr[:,0]+r*np.sin(a)-.014*np.maximum(np.sin(a),0)**2)
            z = (1-f)*(.099*np.cos(2.28*u)) + f*(ctr[:,2]+r*np.cos(a)) + (.006 if upper else .001)
            rows.append(np.stack([s*x,y,z],-1))
        F.plate("tasset" if upper else "tasset_low","tasset",rows,center=hip,side=side,
                trim=("Gold","lb",.010 if upper else .014,.0045),rivets=[(.19,.44,.008)])


def sabaton_guard(F, s):
    """A high calf, fitted ankle and arched lip over the instep."""
    side = TAG[s]
    kn, an = F.j("shin_"+side), F.j("foot_"+side)
    a = np.arange(16)*np.pi/8
    front = np.cos(a)
    point = np.maximum(0, 1 - np.minimum(a,2*np.pi-a)/1.43)
    top = kn[1] - .009 - .074*point
    bottom = an[1] - .010 + .018*point + .023*np.maximum(front,0)**2 + .003*np.minimum(front,0)**2
    rows = []
    for t in [0,.15,.32,.50,.68,.84,.935,1]:
        y = top + t*(bottom-top)
        h = (kn[1]-y)/(kn[1]-an[1])
        r = spline([.054,.065,.060,.047,.046,.055],np.minimum(h,1)) + .006*t**9 + .008*t**6*np.maximum(-front,0)
        x = kn[0] + h*(an[0]-kn[0]) + np.sin(a)*r
        z = kn[2] + h*(an[2]-kn[2]) - .014*np.sin(h*np.pi)
        z += front*(r+.005+.005*point+.003*t)
        rows.append(np.stack([x,y,z],-1))
    F.tube("greave","boot","Steel",np.array(rows),50,2,
           [(0,"Gold",.019,.006),(-1,"Gold",.017,.007)],side=side)


def riding_boot(F,s):
    start = len(F.M.parts)
    F.boot(s,(1.06,1.12,1.07),turn=4,tris=160,toe=None)
    # Keep the heel and sole. Cut the vamp, two bands and toe on shared lasts.
    F.M.parts[start:] = [p for p in F.M.parts[start:] if p["name"] != "boot"]
    ankle = F.j("foot_"+TAG[s])
    g = np.linspace(-np.pi/2,np.pi/2,13)
    def section(z,w,h,slant=0):
        arch = np.cos(g)**.79
        P = np.stack([w*np.sin(g),.032+(h-.032)*arch,z+slant*arch],-1)
        return P @ rot((0,1,0),4*s).T + ankle*[1,0,1]
    rows = [section(*p) for p in [
        (-.087,.022,.054),(-.073,.046,.099),(-.052,.056,.144,.026),
        (-.010,.057,.160,.021),(.012,.058,.145,.022),
        (.034,.061,.124,.021),(.058,.063,.112,.017),
        (.081,.065,.106,.011),(.111,.059,.098,.004),
        (.139,.044,.081),(.153,.025,.062),(.158,.003,.036)]]
    for name,mat,grid in [("boot","Boot",rows[:8]),("toe_cap","Steel",rows[7:])]:
        P = outward(grid_tris(np.array(grid)),ankle*[1,0,1])
        F.add(name,"boot",mat,P,corner_normals(P,68),side=TAG[s])
    heel = rows[0]
    fan = np.stack([np.broadcast_to(heel.mean(0),heel.shape),heel,np.roll(heel,-1,axis=0)],1)
    P = outward(fan,ankle*[1,0,1])
    F.add("heel_back","boot","Boot",P,corner_normals(P,65),side=TAG[s])
    for i in (5,6):
        n = unit(np.stack([np.sin(g),np.cos(g),.48*np.cos(g)],-1))
        F.add("strap","boot","Leather",*sweep(rows[i],half_round(.009,.004,4),n),side=TAG[s])


def breeches(F):
    """Ease the knitted hip and thigh into the narrowing waist and knee openings."""
    start = len(F.M.parts)
    F.trousers("Shirt", hip_r=(.106,.063,.084), r=(.056,.062,.050,.038),
               folds=.0035, tris=1050, to=.42)
    hip, knee = F.j("thigh_l"), F.j("shin_l")
    for part in F.M.parts[start:]:
        P = part["P"]
        x,y,z = P.transpose(2,0,1)
        at = (hip[1]-y)/(hip[1]-knee[1])
        cx = hip[0]+at*(knee[0]-hip[0])
        cz = hip[2]+at*(knee[2]-hip[2])
        # Pull the seat in only at the sides, preserving the continuous crotch.
        dx, dz = abs(x)-cx, z-cz
        radius = np.interp(y,[.29,.33,.393,.44,.54,.575],[.047,.051,.053,.063,.064,.059])
        reduce = smoothstep(.29,.33,y)*smoothstep(.016,.052,abs(x))
        scale = 1 - reduce*np.maximum(0, 1-radius/np.maximum(np.hypot(dx,dz),.001))
        x[:] = np.sign(x)*(cx+dx*scale - .016*smoothstep(.355,.43,y)*smoothstep(.008,.050,dx))
        z[:] = cz+dz*scale
        waist = smoothstep(.546,.61,y)
        x *= 1 - waist*.28
        z *= 1 - waist*.14
        y -= .52*np.maximum(y-.595,0)
        part["N"] = corner_normals(P,75)


def upper_guard(F, s):
    """Nested white lame under the blue cap. The bottom follows the upper arm."""
    side = TAG[s]
    root = F.j("uarm_"+side)
    axis = unit(F.j("farm_"+side)-root)
    angle = np.linspace(-125,125,15)
    a = np.radians(angle)
    rows = []
    for t,r in [(0,.061),(.37,.062),(.72,.064),(1,.074)]:
        c = root + (.026+.090*t)*axis
        drop = .017*np.maximum(1-np.abs(angle)/48,0)**1.4
        y = c[1] - .007*np.cos(a) - drop*t
        rows.append(np.stack([c[0]+s*r*np.cos(a),y,c[2]+r*np.sin(a)],-1))
    F.plate("lame","uarm",rows,center=root+.065*axis,side=side,
            trim=("Gold","lbr",.012,.005),rivets=[(.15,.72,.007),(.85,.72,.007)])


def poleyn(F, s):
    # Continue the shield-shaped face back into the padded knee. The second
    # vertex of each leading grid triangle lies on the outer rim even when
    # facing() has reversed its winding.
    side = TAG[s]
    first = len(F.M.parts)
    F.kneecap(s, w=.054, up=.058, down=.063, out=.075, full=True, count=20)
    if len(F.M.parts) == first:
        return
    rim = F.M.parts[first]["P"][:20, 1]
    kn = F.j("shin_"+side)
    inset = kn + (rim-kn)*[.88,.88,.27]
    base = kn + (rim-kn)*[.64,.63,.04]
    P = outward(grid_tris(np.array([rim,inset,base]), wrap_u=True), kn+[0,0,.036])
    F.add("knee_return","kneecap","Steel",P,corner_normals(P,50),side=side)


def mantle(F):
    # The transverse folds converge on the spine, then fan over the cape.
    u = np.linspace(-1,1,21)
    rows = []
    for h,drop,depth in [( .881,.006,.069),(.878,.029,.137),(.869,.054,.160),(.865,.062,.176),
                         (.85,.070,.156),(.851,.089,.173),(.849,.111,.189),(.841,.122,.199),(.831,.134,.159),(.821,.15,.124)]:
        y = h-drop*(1-abs(u)**1.35)
        z = -.009-depth*np.sqrt(1-.98*u*u)
        rows.append(np.stack([.143*u,y,z],-1))
    F.add("cowl","chest","Cloak",*sheet(np.array(rows),.009,center=(0,.79,0)))


def sun_cap(F,s):
    side = TAG[s]
    first = len(F.M.parts)
    lean = (.106,.994,0)
    profile = [(.001,.059),(.047,.048),(.077,.023),(.092,-.023)]
    def point(a):
        return -.049*np.maximum(1-abs(a-41)/69,0)**2
    F.shoulder_plate("pauldron",s,profile,(-109,161),region="uarm",lean=lean,
                     center=(.018,0,0),mat="Enamel",closed=True,dip=point,
                     trim=("Gold","b",.012,.005),nu=19)
    ax,out,fwd = F.shoulder_frame(s,lean)
    center = F.j("uarm_"+side)+v3(.018*s,0,0)
    normal = .755*out+.656*fwd
    across = .755*fwd-.656*out
    def surface(x,y):
        r = np.interp(y,[-.065,-.022,.002,.023,.038,.048,.059],[.093,.092,.085,.077,.063,.047,.001])
        angle = x/.087
        radial = np.cos(angle)[:,None]*normal+np.sin(angle)[:,None]*across
        n = unit(radial+np.clip((y+.028)*11,0,1.5)[:,None]*ax)
        return center + r[:,None]*radial+y[:,None]*ax,n
    def sun(q):
        p,n = surface(1.18*q[:,0],q[:,1]-.004)
        return p+.004*n,n
    F.sun("pauldron_sun",sun,.045,core=.365,region="uarm",side=side)
    g = np.linspace(-1.60,1.60,15)
    p,n = surface(.102*np.sin(g),-.014+.060*np.cos(g))
    F.add("arch","uarm","Gold",*sweep(p+.002*n,half_round(.005,.003,4),n),side=side)
    p,n = surface(.128*np.sin(g),-.010+.064*np.cos(g))
    F.add("roll","uarm","Cloak",*sweep(p+.008*n,round_profile(7)*.018,n,crease=75),side=side)


    # Set the plates for the flexed riding arm.
    R = rot((1,0,0),12)
    for part in F.M.parts[first:]:
        part["P"] = (part["P"]-center) @ R.T + center
        part["N"] = part["N"] @ R.T


def front_cloth(F):
    y = [.30,.39,.49,.55,.598]
    z = [.139,.147,.141,.124,.103]
    F.tabard(.598,.394,half=(.041,.055),z=(y,z),mat="Enamel",nv=9)
    def face(q):
        h = .45+q[:,1]
        u = q[:,0]/(.041+.014*(.598-h)/.204)
        depth = np.interp(h,y,z)-.010*u*u+.0015*np.cos(6*u)*(.598-h)/.204
        return np.stack([q[:,0],h,depth+.0025],-1),unit(np.stack([.36*u,0*u+.11,0*u+1],-1))
    F.sun("tabard_emblem",face,.038,region="dyn:tabard0",height=.002)
