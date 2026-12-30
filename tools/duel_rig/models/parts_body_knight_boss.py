"""Vael's mantle, articulated leg armour and relaxed left glove."""
from parts import *


def mantle(F):
    # Cross sections in mm, running from the clasp to the back seam.
    # The warp climbs over the deltoid then drops into the hanging cloak.
    rails = [
        [(-77,814,119), (0,820,110), (69,863,66), (99,875,0), (95,871,-69), (75,849,-118), (50,811,-115)],
        [(-76,807,130), (0,801,132), (94,844,86), (143,872,-6), (142,846,-82), (114,807,-134), (75,778,-138)],
        [(-75,798,134), (0,783,144), (105,804,113), (192,846,-9), (180,812,-91), (143,765,-143), (97,737,-142)],
        [(-73,789,132), (0,766,147), (116,774,116), (233,807,-11), (207,769,-102), (152,749,-140), (101,733,-145)],
        [(-71,780,126), (0,752,146), (119,753,108), (251,775,-15), (223,737,-111), (158,721,-141), (104,713,-141)],
        [(-68,772,119), (0,743,143), (126,740,104), (260,748,-12), (212,704,-103), (164,665,-132), (105,689,-137)]
    ]
    u = np.linspace(0, 1, 21)
    v = np.linspace(0, 1, 17)
    rows = np.array([spline(np.array(r)*.001, u) for r in rails])
    G = np.stack([spline(col, v) for col in rows.transpose(1,0,2)], 1)
    n = surface_normals(G, (.085,.74,-.024))
    phase = v[:,None] + .018*np.sin(6*u)*np.sin(np.pi*v[:,None])
    lift = np.interp(phase, [0,.08,.19,.28,.34,.41,.5,.57,.63,.73,.86,.94,1],
                     [0,6,5,-5,-5,7,10,9,2,-5,6,6,0])
    G += n * (lift*np.interp(u,[0,.17,.5,1],[.00015,.001,.00085,.00055]))[...,None]
    P,N=sheet(G,.008,crease=64,center=(.085,.74,-.024))
    nearest=np.linalg.norm(P.reshape(-1,1,3)-G.reshape(1,-1,3),axis=2).argmin(1)
    tone=np.interp(lift,[-7,0,9],[.25,.69,1.0]).ravel()[nearest].reshape(P.shape[:2])
    F.add("drape","capelet","Cloak",P,N,col=np.repeat(tone[...,None],3,-1),side="l")
    # Horizontal folds between the shoulders open into the long flutes
    # of one continuous cape. The middle hangs lower than the selvedges.
    # Each cross section rolls forward at the sides, then curls back
    # inside. The shoulders support two low loops across the spine.
    G, tones = [], []
    u=np.linspace(-1,1,21)
    bell=1-u*u
    for v in np.r_[np.linspace(0,.36,14),np.linspace(.44,1,7)]:
        spread=smoothstep(.04,.48,v)
        w=.139+.170*v+.033*np.sin(np.pi*v)
        x=w*np.sin(1.38*u)/np.sin(1.38)
        y=.844-.678*v-bell**1.75*(.067+.125*np.sin(5*v))*(1-v)
        flute=np.cos(4*np.pi*u+.5*np.sin(np.pi*u))
        roll=np.cos(14*np.pi*v)
        gather=(1-smoothstep(.19,.34,v))*bell**1.3
        edge=-.099+.029*spread
        z=edge-(.038+.196*v-.003*np.sin(np.pi*v))*np.cos(1.57*u)
        z-=.010*roll*gather+.014*flute*spread*bell
        y-=.014*v*bell-.008*v*u**6
        turn=.012+.035*spread
        lip=np.array([[w-.4*turn,y[-1]+.014*v,edge+.47*turn],
                      [w-turn,y[-1]+.011*v,edge+.25*turn],
                      [w-1.1*turn,y[-1]-.002*v,edge-.72*turn]])
        G.append(np.vstack([lip[::-1]*[-1,1,1],np.stack([x,y,z],-1),lip]))
        tones.append(np.r_[.33,.62,.95,1-.41*(1-roll)*gather-.29*(1-flute)*spread,.95,.62,.33])
    G=np.array(G)
    F.cloth_on_chain("cape","Cloak",G,smoothstep(.69,.45,G[...,1]),.008,None,tone=np.array(tones))


def jewel(F,name,region,c,n,up,w,h,depth,**kw):
    n=unit(n)
    y=unit(np.array(up)-n*np.dot(n,up))
    x=np.cross(y,n)
    diamond=np.array([y*h,x*w,-y*h,-x*w])
    # Bevel both shoulders of the bezel and sink its skirt into the plate.
    def ring(scale,height):
        return np.array(c)+diamond*scale+n*height
    for suffix,mat,rings in [
        ("_frame","Silver",[(1.18,-.013),(1.43,.003),(1.23,.009),(.95,.012),(.88,.007)]),
        ("","Ruby",[(1.02,.009),(.62,.014),(.001,.79*depth)])]:
        P=grid_tris(np.array([ring(r,t) for r,t in rings]),wrap_u=True)
        P=facing(P,P-(np.array(c)-.008*n))
        F.add(name+suffix,region,mat,P,corner_normals(P,24),**kw)


def breeches(F):
    F.trousers("Cloth",hip_r=(.096,.031,.070),r=(.058,.066,.055,.039),tris=1000,folds=.002)
    for part in F.M.parts[-2:]:
        P=part["P"]
        x,y,z=P.transpose(2,0,1)
        # Carry the quadriceps forward below the hip armour.
        fullness=np.interp(y,[.32,.368,.414,.47,.53,.59],[0,.027,.033,.005,.001,0])
        z+=fullness*smoothstep(-.03,.067,z)*smoothstep(.057,.107,abs(x))*smoothstep(.178,.129,abs(x))
        part["N"]=corner_normals(P,60)


def glove(F):
    el, wr, axis = F.forearm_frame(1)[:3]
    root = wr - axis*.027
    down = unit(v3(.32,-1,.07))
    inner = unit(v3(-1,-.32,0))
    def at(x,y,z):
        return root + .001*(down*y+inner*x+v3(0,0,z))
    def field(p):
        d = bone(p, wr-axis*.062,root,.030,.033)
        d = join(d,ball((p-root) @ np.stack([inner,down,[0,0,1]],1),
                        (0,.033,0),(.029,.052,.051)),.015)
        for i,(z,length) in enumerate([(33,115),(11,124),(-11,119),(-33,104)]):
            pts = [at(0,44,z),at(-4,71,z*1.08),at(1,length-17,z*1.1),at(10+i*2,length,z*1.09)]
            d = join(d,chain(p,pts,[.013,.0118,.0106,.0098],.006),.003)
        return join(d,chain(p,[at(7,6,26),at(19,27,46),at(31,52,53),at(41,72,48)],
                            [.021,.017,.014,.011],.009),.011)
    F.add("relaxed","hand","Glove",*field_mesh(field,root-[.086,.154,.08],
          root+[.08,.08,.08],.0028,980),side="l")


def greave(F,s):
    t=TAG[s]
    k,a=F.j("shin_"+t),F.j("foot_"+t)
    ph=np.arange(20)*np.pi/10
    c=np.cos(ph)
    top=k[1]-.005-.071*np.maximum(0,1-np.minimum(ph,2*np.pi-ph)/1.53)
    bottom=.130+.022*c+.006*np.cos(ph*2)
    G=[]
    for v in np.linspace(0,1,8):
        y=top+(bottom-top)*v
        r=np.interp(y,[.095,.125,.157,.195,.248,.276,.33],[.072,.066,.053,.057,.070,.069,.063])
        x=a[0]+(k[0]-a[0])*(y-a[1])/(k[1]-a[1])
        z=np.interp(y,[.10,.17,.25,.32],[.002,.001,-.008,.007])
        G.append(np.stack([x+r*np.sin(ph),y,z+c*(r+.007)+.004*np.maximum(c,0)**10],-1))
    F.tube("greave","shin","Dark",G,50,2,[(0,"Silver",.020,.006),(-1,"Silver",.023,.007)],side=t)
    F.add("shin_line","shin","Silver",*sweep(np.array(G)[1:-1,0],bar(.01,.005,.3),v3(0,0,1),crease=42),side=t)


def sleeve(F):
    sh,el,wr = (F.j(b+"_l") for b in ("uarm","farm","hand"))
    axis=unit(el-sh)
    out=unit(np.cross([0,0,1],axis))
    side=np.cross(axis,out)
    ph=np.arange(16)*np.pi/8
    G=[]
    for u,r in [(.66,.030),(.69,.040),(.72,.044),(.755,.041),(.80,.046),(.85,.050),(.94,.046),(1,.046),(1.17,.043),(1.52,.033)]:
        c=sh+(el-sh)*u if u<1 else el+(wr-el)*(u-1)
        bias=.007*np.sin(ph*2+u*5)*np.sin(np.pi*u)
        G.append(c+r*(np.cos(ph)[:,None]*out+np.sin(ph)[:,None]*side)+axis*bias[:,None])
    F.tube("sleeve","sleeve","Cloth",G,side="l")
    cap=[]
    for u,r in [(-.12,.009),(.05,.032),(.33,.043),(.57,.045),(.69,.038)]:
        cap.append(sh+v3(.017*(1-u),0,0)+(el-sh)*u+r*(np.cos(ph)[:,None]*out+np.sin(ph)[:,None]*side))
    F.tube("mantle_lining","uarm","Cloth",cap,side="l")


def poleyn(F,s):
    # The wings follow the knee round to its sides. A recessed second
    # ring closes the space between the silver lip and the trouser leg.
    tag=TAG[s]
    k=F.j("shin_"+tag)
    ph=np.arange(24)*np.pi/12
    x,y=np.sin(ph),np.cos(ph)
    def ring(r,retreat):
        w=x*r
        h=y*r
        z=.084-.060*w*w-.013*h*h-retreat
        return k+np.stack([.074*w,.068*h*(1-.50*np.abs(w)),z],-1)
    G=np.array([ring(r,0) for r in (1,.79,.5,.25,.005)])
    P=facing(grid_tris(G,wrap_u=True),grid_tris(G-k,wrap_u=True))
    F.add("knee_cap","shin","Dark",P,corner_normals(P,42),side=tag)
    wing=np.array([G[0],ring(.98,.026),ring(.65,.073)])
    P=facing(grid_tris(wing,wrap_u=True),grid_tris(wing-k,wrap_u=True))
    F.add("knee_wing","shin","Dark",P,corner_normals(P,42),side=tag)
    n=unit(np.stack([1.45*x,.93*y,1+0*x],-1))
    F.add("knee_trim","shin","Silver",*rim(G[0],unit(G[1]-G[0]),n,.017,.006,closed=True,sink=.008),side=tag)


def hip_plates(F,s):
    # The rear and front edges turn in around each thigh.
    for upper in (False,True):
        u=np.linspace(0,1,14)
        phi=np.radians(-37+154*u)
        start=.597 if upper else .548
        low=(.493 if upper else .433)+(.076 if upper else .094)*(1-u)**1.6+.063*u**5
        grid=[]
        for v in np.linspace(0,1,5):
            y=start+v*(low-start)
            r=(.089 if upper else .081)+.012*v
            x=.105+r*np.sin(phi)+.012*v
            z=(r+.009+(.011 if upper else .002))*np.cos(phi)+.004+(.040 if upper else .014)*(1-u)**5
            if upper:
                taper=(1-v)**4
                angle=np.radians(22+100*u)
                x=x*(1-taper)+.132*np.sin(angle)*taper
                z=z*(1-taper)+.133*np.cos(angle)*taper
            grid.append(np.stack([x*s,y,z],-1))
        F.plate("tasset" if upper else "tasset_low","tasset",grid,"Dark",(.103*s,.52,0),
                trim=("Silver","b",.013,.005),back=True,side=TAG[s])


def fit_boot(F,s):
    F.boot(s,(1.38,1.20,1.06),turn=3,shift=.009,toe=None,tris=590)
    boot=next(p for p in reversed(F.M.parts) if p["name"]=="boot")
    P=boot["P"]
    a=F.j("foot_"+TAG[s])
    t=smoothstep(.070,.13,P[...,1])
    P[...,0]-=.20*t*(P[...,0]-a[0])
    P[...,2]-=.18*t*(P[...,2]-a[2])
    P[...,2]+=.020*smoothstep(.054,.131,P[...,2])
    boot["N"]=corner_normals(P,55)


def spear_hand(F):
    # Keep the weapon frame and the finger positions. Hollow the glove
    # along the shaft before tessellation so the palm cannot plug the grip.
    _,wr,axis=F.forearm_frame(-1)[:3]
    y,z=F.bones["weapon"][1][:,1],F.bones["weapon"][1][:,2]
    frame=np.stack([np.cross(y,z),y,z],1)
    wrist=unit((-axis@frame)*[.6,.45,1])*.052
    def field(p):
        q=(p-wr)@frame
        d,shade=closed_fist(q/1.13,wrist,.0145/1.13)
        return carve(d*1.13,np.hypot(q[...,0],q[...,2])-.0148,.002),shade
    P,N=field_mesh(lambda p:field(p)[0],wr-.094,wr+.094,.0024,1220)
    F.add("fist","hand","Glove",P,N,col=1-field(P)[1][...,None]*np.array([.34,.48,.52]),
          side="r",ao=.9)
