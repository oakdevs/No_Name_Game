"""Scaleblade lower body, in the unscaled joint frame."""
from parts import *


TAIL = [(0,.409,-.087),(0,.358,-.144),(0,.259,-.181),(0,.159,-.211),
        (0,.091,-.252),(0,.056,-.318),(0,.065,-.379),(0,.117,-.404)]


def build_tail(F):
    # Continuous dorsal ridges with a shallow chevron carried by the skin.
    c = spline(np.array(TAIL,float),np.linspace(0,1,200))
    length = np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]
    length /= length[-1]
    up = unit(np.cross([1,0,0],np.gradient(c,axis=0)))
    a = np.arange(18)*np.pi/9
    crest = smoothstep(.05,.8,np.cos(a))
    rows = []
    marks = [.0,.155,.31,.458,.59,.71,.814,.90,1.]
    for start,end in zip(marks,marks[1:]):
        for v,lift in [(0,0),(.42,.016),(.84,.071),(.94,.074)]:
            t = start+(end-start)*v
            f = t + .052*(1-t**3)*np.sin(min(t*12,1)*np.pi/2)*np.maximum(0,1-np.minimum(a,2*np.pi-a)/1.55)
            r = np.interp(f,np.linspace(0,1,9),[.071,.078,.089,.093,.084,.075,.058,.040,.001])
            pick = lambda data: np.stack([np.interp(f,length,x) for x in data.T],1)
            rows.append(pick(c)+(r*(1+lift*crest))[:,None]*(
                np.sin(a)[:,None]*[1,0,0]+.85*np.cos(a)[:,None]*pick(up)))
    rows.append(c[-1]+.0004*(np.sin(a)[:,None]*[1,0,0]+np.cos(a)[:,None]*up[-1]))
    G = np.array(rows)
    for mat,j,k in [('Plates',-3,3),('Hide',3,6),('Belly',6,12),('Hide',12,15)]:
        g = G[:,np.arange(j,k+1)]
        P = facing(grid_tris(g),grid_tris(g-G.mean(1,keepdims=True)))
        f = length[np.linalg.norm(P[:,:,None]-c[::3],axis=-1).argmin(-1)*3]
        F.add("tail","dyn:tail0",mat,P,corner_normals(P,38),
              share=smoothstep(.01,.33,f),col=np.full(P.shape,.68 if mat=='Belly' else 1.))


def legs(F):
    # Bridge the ankle with a half-weight ring between shin and instep.
    levels = [
        (.468,.090,0,.012,.016),(.430,.090,0,.053,.067),
        (.375,.107,.014,.070,.073),(.335,.116,.021,.087,.095),
        (.297,.128,.035,.096,.103),(.266,.134,.039,.100,.108),
        (.241,.138,.041,.101,.110),(.218,.142,.038,.100,.109),
        (.198,.145,.030,.098,.107),(.178,.149,.018,.096,.104),
        (.156,.151,.010,.094,.099)]
    foot = [levels[-1],(.119,.154,.003,.091,.099),
            (.078,.157,.027,.093,.107),
            (.061,.159,.049,.102,.128),(.042,.160,.055,.107,.137),
            (.018,.160,.055,.108,.138),(.005,.160,.055,.105,.135),
            (0,.160,.055,.101,.132),(0,.160,.055,.001,.001)]
    def paw(x,y,z):
        turn = .39*(1-smoothstep(.04,.145,y))
        return np.stack([s*(x + z*np.sin(turn)), y+0*z,
                         z*np.cos(turn)-(x-.16)*np.sin(turn)],-1)
    a = np.arange(20)*np.pi/10
    for s in (1,-1):
        start = len(F.M.parts)
        for name,region,rows in [('haunch','leg',levels),('paw','boot',foot)]:
            G = []
            for y,x,z,w,d in rows:
                c = np.cos(a)
                broad = max(0,1-y/.093)
                G.append(paw(x+w*np.sin(a)*(1+broad*(.22*c*c+.11*c)),y,z+d*c))
            F.tube(name,region,"Hide",G,side=TAG[s])
        upper, lower = F.M.parts[start:]
        normals = corner_normals(np.concatenate([upper["P"],lower["P"]]),60)
        split = len(upper["P"])
        upper["N"], lower["N"] = normals[:split], normals[split:]
        # Three domed nails, splayed from the ball of the foot.
        for j in [-1,0,1]:
            rows=[]
            for y,w,d,z in [(0,.027,.034,.138),(.005,.029,.037,.139),
                            (.026,.028,.036,.138),(.048,.025,.031,.133),
                            (.062,.020,.027,.120),(.070,.011,.020,.113),
                            (.073,.001,.001,.106)]:
                ph=np.arange(12)*np.pi/6
                depth=z+.048+d*1.18*np.cos(ph)-.020*abs(j)
                rows.append(paw(.163+j*(.049+depth*.115)+w*1.10*np.sin(ph),
                                y*1.13,depth))
            F.tube("foot_claw","foot","Ivory",rows,side=TAG[s])


def skirt(F):
    for s in (1,-1):
        for a,b,y in [(18,60,.320),(59,105,.319),(104,146,.348)]:
            u = np.linspace(0,1,9)
            q = np.radians(a + (b-a)*u)*s
            end = y-(.033 if a<20 else .029)*(1-abs(2*u-1))
            G = []
            for v in np.linspace(0,1,7):
                h = .451*(1-v)+end*v
                flare = .015+.43*(.451-h)+.012*np.sin(v*np.pi)
                rear = .017*np.sin(v*np.pi)**1.5 if a>100 else 0
                G.append(np.stack([(.166+flare)*np.sin(q),h,
                                   (.153+flare+rear)*np.cos(q) - (.057*v**1.5*(1-u)**1.55 if a<20 else 0)],-1))
            F.plate("tasset", "robe" if a>100 else "tasset", G, "Bronze",
                    (0,.391,0), side=TAG[s], back=True, trim=("Gold","lbr",.016,.006))
    # A convex apron with turned-back sides and a hanging point. The middle
    # rides ahead of the narrow edges of the two independently lifted plates.
    u = np.linspace(-1,1,9)
    apron = []
    for v in np.linspace(0,1,9):
        w = .055 + .014*v
        y = .444 - .157*v - .036*(1-abs(u))*smoothstep(.52,1,v)
        z = .182 + .033*np.sin(v*np.pi*.90) - (.008+.004*v)*u**2
        apron.append(np.stack([w*u,y,z],-1))
    F.plate("tabard","dyn:tabard0",apron,"Bronze",(0,.33,0),.008,
            trim=("Gold","lbr",.016,.006),back=True)


def spear_grip(F):
    """Shape a heavy hand in the weapon frame, with a bore for the shaft."""
    _, wrist, arm = F.forearm_frame(-1)[:3]
    basis = F.bones["weapon"][1]
    lead, edge = basis[:, 1], basis[:, 2]
    axes = np.stack([np.cross(lead, edge), lead, edge], 1)
    base = unit((-arm @ axes) * [.6,.45,1]) * .052
    scale = 1.82

    def field(p):
        q = (p-wrist) @ axes
        hand, folds = closed_fist(q/scale, base, .017/scale, False)
        bore = .017 - np.hypot(q[...,0], q[...,2])
        return np.maximum(hand*scale, bore), folds

    P,N = field_mesh(lambda p: field(p)[0], wrist-.151, wrist+.151, .0038, 1580)
    color = 1 - field(P)[1][...,None]*np.array([.43,.42,.36])
    F.add("fist", "hand", "Hide", P, N, col=color, side="r", ao=.9)
