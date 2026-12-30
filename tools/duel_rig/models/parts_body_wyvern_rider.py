"""Split riding armour and a long mantle for the teal wyvern rider."""
import numpy as np
from parts import TAG, smoothstep, rot, sweep, half_round, corner_normals



def mantle(F):
    # A shallow yoke, then long valleys opening gradually below the scapulae.
    u, v = np.meshgrid(np.linspace(-1, 1, 29), np.linspace(0, 1, 12))
    a = u * 1.31
    breadth = .163 + .109*v - .021*np.sin(np.pi*v)
    x = breadth*np.sin(a)/np.sin(1.31)
    folds = np.cos(5*np.pi*u + .45*np.sin(6*u + 3*v) + .6*v)
    gather = np.cos(12*v + 3*u**2) * np.exp(-((v-.18)/.21)**2)
    y = .832 - .651*v + v*(.023*u**2 - .004*folds)
    edge = -.070 - .038*v
    z = edge - (.068 + .065*v)*(np.cos(a)-np.cos(1.31))/(1-np.cos(1.31))
    z -= (.008+.018*v)*folds*(1-u**4) + .011*gather
    G = np.stack([x,y,z], -1)
    F.cloth_on_chain("cape", "Cloak", G, smoothstep(.0,.25,v), .005,
                     ("Gold","blr",.020,.003), tone=.84+.16*folds)


def skirts(F,s):
    # Put the pivot of each lower shield over the corresponding leg.
    for upper in (False,True):
        u,v = np.meshgrid(np.linspace(0,1,9),np.linspace(0,1,4))
        angle = np.radians(-28 + 151*u)
        tip = 1 - abs(u-.59)/.59
        low = .554-.043*tip if upper else .483-.064*tip
        top = .594+.017*np.sin(2*angle)-.016*tip**2 if upper else .550-.027*tip
        y = top + (low-top)*v
        f = (.61-y)/.19
        r = .074+.016*f + (.014 if upper else 0)
        x = .079 + .013*f + r*np.sin(angle)
        z = (.077 + .014*f + (.014 if upper else 0))*np.cos(angle) + .006
        x -= (.038*(1-v)+.004*v if upper else .020*(1-v))*np.maximum(np.sin(angle),0)
        x += (.012 if upper else .017)*v*(1-u)**3
        F.plate("hip_shield" if upper else "thigh_shield","thigh",np.stack([s*x,y,z],-1),
                center=(s*.08,.52,0),side=TAG[s],thick=.006,back=True,
                trim=("Gold","tlbr" if upper else "lbr",.012,.004),
                rivets=[(.38,.45,.010)] if upper else [])


def fit_breeches(F):
    # Taper the seat into the belt and cut the cloth closer behind the poleyn.
    for mesh in F.M.parts:
        if mesh["region"] != "leg":
            continue
        P = mesh["P"]
        x,y,z = P.transpose(2,0,1)
        h = smoothstep(.51,.61,y)
        x *= 1-.21*h
        x -= np.sign(x)*.019*smoothstep(.092,.16,abs(x))*np.exp(-((y-.49)/.087)**4)
        z *= 1-.28*h
        z -= .025*smoothstep(.025,.082,z)*np.exp(-((y-.395)/.055)**2)
        z -= .020*smoothstep(.02,.07,z)*np.exp(-((y-.51)/.063)**2)
        mesh["N"] = corner_normals(P)


def sabaton(F,s):
    # Edge of the articulated toe plate, on the boot's own axis.
    a = np.linspace(.02, np.pi-.02, 12)
    n = np.stack([-np.cos(a),np.sin(a),0*a],-1)
    curve = np.stack([-.073*np.cos(a),.042+.061*np.sin(a),.071+.016*np.sin(a)],-1)
    m = rot((0,1,0),s*6)
    o = F.j("foot_"+TAG[s])*[1,0,1]
    F.add("toe_band","foot","Gold",*sweep(o+curve@m.T,half_round(.012,.004,4),n@m.T),side=TAG[s])


def limbs(F):
    F.trousers("Shirt", tris=1100, hip_r=(.129,.060,.087), r=(.068,.074,.055,.036),
               folds=.004, puff=.002)
    fit_breeches(F)
    # The back seam stays on the saddle while the two legs swing out.
    a = np.linspace(0,2*np.pi,14,endpoint=False)
    rings = [(.635,.092,.071),(.594,.100,.084),(.551,.112,.082),
             (.514,.096,.079),(.493,.062,.056),(.490,.002,.002)]
    seat = np.array([np.stack([w*np.sin(a),y+0*a,d*np.cos(a)-.012],-1)
                     for y,w,d in rings])
    F.tube("seat","hips","Shirt",seat)
    for s in (1,-1):
        F.shoulder_plate("pauldron",s,[(.010,.035),(.057,.026),(.089,-.010),(.101,-.056)],
                         (-111,111),region="lame",lean=(.21,1,0),closed=True,nu=15,nv=5,squash=1.05,
                         dip=lambda a:-.010*np.sin(np.radians(a)),
                         trim=("Gold","b",.013,.005),rivets=[(.30,.79,.011),(.70,.79,.011)])
        F.shoulder_plate("drape",s,[(.004,.065),(.061,.057),(.098,.032),(.118,-.009)],
                         (-165,165),lean=(.27,1,0),mat="Cloak",closed=True,nu=17,nv=5,squash=1.08,
                         dip=lambda a:.030*np.sin(np.radians(a)) + .009*np.cos(np.radians(a)),trim=("Gold","b",.013,.005))
        F.arm(s,r=(.050,.046,.040,.029),wrinkles=.004,to=.72,tris=340)
        F.vambrace(s,r=(.057,.046,.038,.046),ridge="Gold",count=16,crest=.043,notch=.002,
                   end=.84 if s==1 else .75)
        if s==1:
            F.fist(s,"Glove",1.02,grip=.007,tris=760)
        else:
            F.fist(s,"Glove",.98,tris=690)
        skirts(F,s)
        start = len(F.M.parts)
        F.greave(s,r=(.060,.069,.055,.049,.062),count=18,rows=7,back=.019,dip=.081)
        for piece in F.M.parts[start:]:
            P = piece["P"]
            x,y,z = P.transpose(2,0,1)
            y += smoothstep(.22,.15,y) * (.012*np.cos((x-.11*s)*46) + .06*z)
            piece["N"] = corner_normals(P,45)
        poleyn(F,s)
        sabaton(F,s)
        start = len(F.M.parts)
        F.boot(s,(1.10,1.10,1.0),turn=6,shaft=.019)
        for part in F.M.parts[start:]:
            if part["name"] == "boot":
                P = part["P"]
                offset = P-F.j("foot_"+TAG[s])
                P += offset*[.13,0,.13]*smoothstep(.065,.122,P[...,1,None])
                part["N"] = corner_normals(P)
    F.tabard(.612,.476,half=(.029,.039),point=.029,
             z=([.41,.50,.59,.62],[.133,.128,.119,.106]),mat="Shirt",nv=6,
             trim=("Gold",.012,.004))


def poleyn(F,s):
    # A diamond shield with returned side edges and a sharp central arris.
    knee = F.j("shin_"+TAG[s])
    u,v = np.meshgrid(np.linspace(-1,1,9),[0,.20,.46,.70,1])
    x = .052*u*(1-.13*v**3) + s*.006*v**2
    y = (.048-.026*abs(u))*(1-v) - (.083-.044*abs(u))*v
    z = .072-.035*u**2-.013*(2*v-1)**2-.009*(1-v)**4*(1-u**2) + .006*(1-abs(u)) + .012*u**2*(1-v)**3
    # Return the sides of the poleyn into the padded knee, including in flexion.
    for edge in (0,-1):
        g = np.stack([x[:,edge],y[:,edge],z[:,edge]],-1)
        wall = np.array([g,g*[1.02,1,.56],g*[.85,.92,.08]])
        F.plate("knee_side","kneecap",knee+wall,center=knee,
                side=TAG[s],thick=.005)
    F.plate("knee_cap","kneecap",knee+np.stack([x,y,z],-1),center=knee,
            side=TAG[s],trim=("Gold","t",.012,.005),crease=25,thick=.009,back=True)


def ruff(F):
    # The crown grows across the shoulder. Its short inner locks turn up
    # beside the collar, the outer ones turn back over the hanging row.
    from kit import round_profile
    locks = [
        ((62,863,54),(89,957,44),(142,969,-56),28),
        ((67,868,47),(136,982,75),(208,948,-32),33),
        ((76,865,59),(160,949,121),(237,866,48),33),
        ((105,861,94),(194,905,142),(227,810,51),34),
        ((80,887,15),(178,988,22),(257,901,-42),37),
        ((86,878,-12),(192,975,-64),(242,856,-123),37),
        ((72,880,-52),(154,968,-122),(178,856,-165),35)]
    t = np.linspace(0,1,6)[:,None]
    for side in (-1,1):
        for a,b,c,w in locks:
            a,b,c = np.array([a,b,c])*[side*.001,.001,.001]
            path = (1-t)**2*a + 2*t*(1-t)*b + t*t*c
            radii = np.array([.36,.85,1,.87,.51,.018])*w*.001
            P,N = sweep(path,round_profile(7,.82),(0,1,0),scale=radii,crease=79,cap=False)
            along = np.clip(((P-a)@(c-a))/np.dot(c-a,c-a),0,1)
            uv = np.stack([.45+P[...,2]*2,.04+.91*along],-1)
            F.add("fur_crown","chest","Fur",P,N,uv,ao=.7)
