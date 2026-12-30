"""Zogzog's short riding coat, loose hand and turned leather boots."""
import numpy as np
from kit import ball, bone, chain, join, field_mesh, dome, sweep, round_profile
from surfaces import closed_fist, unit
from parts_props import wide_sleeve



def coat(F):
    F.trunk([(.397,.144,.128,.125),(.437,.147,.131,.125),
             (.461,.148,.133,.126),(.487,.155,.149,.128),
             (.532,.154,.151,.132),(.580,.144,.139,.138),
             (.628,.111,.108,.114),(.68,.074,.077,.080)],power=2.15)
    F.cuirass(.406,.66,"Purple",rows=12,count=28)
    F.belt(.437,w=.049,off=.009,size=(.051,.032))
    for x in (.034,.074,.095):
        p,n=F.T.on(np.array([.437]),np.array([np.arctan2(x,.13)]),.018)
        F.add("holes","torso","Dark",*dome(p[0],n[0],.0042,.001,8,2))

    # Continuous underlayer between the belt and the gathered breeches.
    a=np.arange(20)*np.pi/10
    F.tube("seat","hips","Purple",
           [np.stack([w*np.sin(a),0*a+y,b*np.cos(a)],1)
            for y,w,b in [(.42,.132,.112),(.353,.144,.108),(.315,.129,.082),
                          (.294,.085,.05),(.29,.001,.001)]],col=.62)

    # The two chain fields fade to zero where the panels meet on the hips.
    for sign,region in [(1,"dyn:tabard0"),(-1,"dyn:tabard1")]:
        start=len(F.M.parts)
        a=np.linspace(-np.pi/2,np.pi/2,19)
        c=np.cos(a)
        G=[]
        for t in np.linspace(0,1,8):
            x=(.148+.086*t)*np.sin(a)*(1+.36*t*c*c)
            depth=.135+(.066 if sign>0 else .059)*t+.013*np.sin(t*np.pi)
            z=sign*c*(depth+.036*t*np.sin(a)**2+.004*t*np.cos(10*a))
            y=.421-t*(.141+.041*c**3)
            G.append(np.stack([x,y,z],1))
        F.cloth("skirt",region,"Purple",G,.007,70,(0,.34,0),("Red","b",.017,.005))
        u=np.linspace(-1,1,9)
        panel=[]
        for t in np.linspace(0,1,7):
            depth=.151-.017*(1-t)**6+(.066 if sign>0 else .059)*t+.013*np.sin(t*np.pi)
            panel.append(np.stack([u*(.053+.025*t),.423-.186*t-.013*(1-abs(u))*t**3,
                                   sign*(depth-.004*u*u)],1))
        F.cloth("tabard",region,"Purple",panel,.007,70,(0,.34,0),("Red","lbr",.017,.005))
        for part in F.M.parts[start:]:
            x,y,z=part["P"].transpose(2,0,1)
            part["share"]=np.clip(abs(z)/.154,0,1)*np.clip((.42-y)/.058,0,1)
    # Roll the outside down round the sleeve and turn up at the clasp.
    G=[]
    for v,w,f,b,y in [(0,.09,.095,.092,.661),(.25,.181,.138,.125,.621),
                      (.48,.233,.163,.141,.591),(.67,.267,.178,.15,.568),
                      (.82,.277,.167,.154,.546),(.94,.281,.164,.15,.527),
                      (1,.280,.166,.143,.504)]:
        gap=28*v
        a=np.radians(np.linspace(gap,360-gap,45))
        c=np.cos(a)
        x=w*np.sin(a)
        z=np.where(c>0,f,b)*c-.02
        fall=.026*np.exp(-((c-.78)/.19)**2)
        height=y+v**2*(.028*(1-c*c)-fall-.012*np.minimum(c,0)**2)
        G.append(np.stack([x,height,z],1))
    F.cloth("mantle","capelet","Purple",G,.006,80,(0,.52,-.02),("Red","lbr",.018,.005))


def ruff(F):
    # Swept, solid locks with a bowed spine and a broad shoulder before the tip.
    def lock(a,b,c,w,h):
        t=np.linspace(0,1,9)
        v=t[:,None]
        path=((1-v)**2*np.array(a)+2*v*(1-v)*np.array(b)+v*v*np.array(c))*.001
        normal=unit(np.array([b[0],90,b[2]],float))
        radius=np.array([.35,.74,.94,1,.99,.91,.74,.46,.055])
        P,N=sweep(path,round_profile(9),np.tile(normal,(9,1)),
                  scale=radius[:,None]*np.array([w,h])*.001,crease=88)
        k=np.linalg.norm(P[:,:,None]-path,axis=-1).argmin(-1)/8
        uv=np.stack([.5+P[...,0]*1.7,.08+.87*k],-1)
        F.add("fur","capelet","Fur",P,N,uv)
    lock((0,710,-85),(0,675,-223),(0,517,-181),86,44)
    for side in (1,-1):
        for a,b,c,w,h in [
            ((52,694,-76),(153,649,-211),(39,540,-194),64,35),
            ((94,678,-52),(201,654,-178),(104,554,-180),53,33),
            ((98,670,-15),(213,662,-91),(167,559,-147),52,32),
            ((86,650,30),(197,660,1),(227,583,-64),45,33),
            ((72,635,70),(144,656,82),(191,584,-28),42,29),
            ((58,633,93),(116,642,133),(146,559,62),31,24),
            ((8,713,-96),(67,723,-206),(103,625,-199),40,22),
            ((34,706,-84),(99,707,-173),(156,615,-178),48,27),
            ((70,692,-33),(166,704,-91),(211,613,-96),44,27),
            ((62,657,73),(145,705,30),(198,629,-22),39,25)]:
            lock(*[(side*x,y,z) for x,y,z in (a,b,c)],w,h)


def staff_hand(F):
    # Preserve the weapon frame and bore the palm along the actual shaft.
    el,wr,fa=F.forearm_frame(-1)[:3]
    frame=F.bones["weapon"][1]
    wrist=unit((-fa @ frame)*[.6,.45,1])*.052
    scale=1.34

    def shape(p):
        q=(p-wr) @ frame
        d,tone=closed_fist(q/scale,wrist,.016/scale,False)
        # The pair of knuckles 43 mm below the grip is wider than the shaft.
        clearance=np.interp(q[...,1],[-.076,-.061,-.026,-.011,.028,.075],
                            [.018,.0248,.0248,.0185,.0176,.0185])-np.hypot(q[...,0],q[...,2])
        return np.maximum(scale*d,clearance),tone

    p,n=field_mesh(lambda p:shape(p)[0],wr-.109,wr+.109,.0028,1620)
    tint=1-shape(p)[1][...,None]*np.array([.30,.28,.4])
    F.add("fist","hand","Skin",p,n,np.full((*p.shape[:2],2),.004),tint,side="r",ao=.9)


def loose_hand(F):
    # Palm faces the thigh. The fingers bend in two places and fan from
    # the metacarpals, with staggered tips and a low, opposed thumb.
    def flesh(p):
        d=ball(p,(.293,.392,-.017),(.032,.055,.054))
        d=join(d,bone(p,(.264,.435,-.029),(.289,.395,-.018),.035,.033),.014)
        for i,z in enumerate((.027,-.004,-.034,-.061)):
            y=(.295,.278,.280,.301)[i]
            finger=chain(p,[(.302,.368,z),(.319,.338,z+.003),
                            (.317,y+.023,z+.011),(.302,y,z+.017)],
                         [.016,.014,.013,.012],.004)
            d=join(d,finger,.006)
        return join(d,chain(p,[(.279,.405,.006),(.266,.376,.046),
                               (.251,.350,.062),(.242,.345,.073)],
                            [.024,.019,.016,.015],.006),.012)
    p,n=field_mesh(flesh,[.21,.26,-.09],[.35,.48,.10],.003,1750)
    F.add("open_hand","glove","Skin",p,n,np.full((*p.shape[:2],2),.004),side="l")


def boot(F,t):
    x,_,z=F.j("foot_"+t)
    a=np.arange(24)*np.pi/12
    u,v=np.sin(a),np.cos(a)
    def ring(y,w,front,rear,k=1):
        r=z+(front-rear)/2+(front+rear)/2*np.sign(v)*abs(v)**k
        return np.stack([x+w*np.sign(u)*abs(u)**k*(1+.08*v),y+0*v,r],1)
    # Sweep across the instep so the underside rises with both edges.
    # Leave a short vertical breast on the heel.
    first=len(F.M.parts)
    rows=[]
    for d,w,h in [(-.090,.001,0),(-.087,.039,0),(-.074,.066,0),
                  (-.049,.082,0),(-.031,.088,0),(-.027,.088,.015),
                  (-.012,.089,.017),(.033,.092,.015),(.044,.094,.002),
                  (.045,.096,0),(.093,.097,0),(.129,.09,0),
                  (.156,.07,.001),(.171,.043,.002),(.177,.001,.003)]:
        b=min(.004,w*.5)
        rows.append([[x+i,j,z+d] for i,j in [(-w+b,h),(w-b,h),(w,h+.004),
                     (w,.030),(w-b,.035),(-w+b,.035),(-w,.030),(-w,h+.004)]])
    rows.insert(0,[[x,.017,z-.09]]*8)
    rows.append([[x,.019,z+.177]]*8)
    F.tube("sole","foot","Leather",rows,42,side=t,col=.59)
    G=[ring(*q) for q in [(.030,.088,.170,.084,.81),(.052,.09,.171,.083,.82),
        (.075,.087,.164,.081,.84),(.092,.083,.149,.08,.87),
        (.102,.079,.125,.078,.92),(.108,.076,.096,.074),
        (.118,.068,.070,.060),(.129,.052,.055,.041),(.133,.001,.001,.001)]]
    F.tube("vamp","foot","Leather",G,side=t)
    # Raised, arched seam where the toe cap meets the vamp.
    seam=np.array([G[j][i] for j,i in
                   [(0,-5),(1,-5),(2,-5),(3,-4),(4,-3),(4,-2),(4,-1),(4,0),
                    (4,1),(4,2),(4,3),(3,4),(2,5),(1,5),(0,5)]])
    F.add("toe_seam","foot","Leather",
          *sweep(seam,round_profile(6)*.0019,np.array([0,0,1])),side=t,col=.64)
    sign=1 if x>0 else -1
    turn=np.radians(sign*14)
    c,sn=np.cos(turn),np.sin(turn)
    rotation=np.array([[c,0,-sn],[0,1,0],[sn,0,c]])
    for part in F.M.parts[first:]:
        part["P"]=(part["P"]-[x,0,z])@rotation+[x+.011*sign,0,z]
        part["N"]=part["N"]@rotation
    # Rolled lip and copper-coloured leather round the calf.
    def centre(y):
        k=(y-.063)/.137
        return np.array([x*(1-.054*k),y,z+.033*k])
    G=[centre(y)+np.stack([r*u,0*v,r*v],1) for y,r in
       [(.068,.049),(.089,.073),(.101,.074),(.105,.093),(.110,.098),(.161,.095),
        (.173,.091),(.176,.084),(.171,.063)]]
    for g in G:
        g[:,1]+=.013*v**2*np.clip((.17-g[:,1])/.06,0,1)
    F.tube("boot_cuff","shin","Leather",G,55,side=t)
    for g in np.arange(8)*np.pi/4+.24:
        n=np.array([np.sin(g),0,np.cos(g)])
        F.add("stud","shin","Steel",*dome(centre(.139)+.096*n,n,.013,.009,9,2),side=t)


def limbs(F):
    for s,t in [(1,"l"),(-1,"r")]:
        wide_sleeve(F,s,r=(.047,.055,.079),end=.46 if s==1 else .34,
                    mat="Purple",hem=("Red",.020,.006),fold=.003,lead=.027,rows=9,count=20,sag=.013)
        # The opaque sleeve covers the upper arm and inside of the elbow.
        el,wr,fa,out,across=F.forearm_frame(s)
        a=np.arange(14)*np.pi/7
        axis=np.outer(np.cos(a),out)+np.outer(np.sin(a),across)
        G=[el+(wr-el)*k+r*axis for k,r in
           [(.08,.030),(.32,.039),(.53,.040),(.65,.035),(.76,.027),(.79,.006)]]
        F.tube("forearm","farm","Skin",G,side=t)
        part=F.M.parts[-1]
        part["uv"]=np.full((*part["P"].shape[:2],2),.004,np.float32)
        if s==1:
            loose_hand(F)
        else:
            staff_hand(F)
        a=np.arange(18)*np.pi/9
        G=[]
        for y,x,z,w,b in [(.334,.092,-.004,.046,.052),(.30,.102,.005,.061,.063),
                           (.252,.111,.008,.084,.087),(.234,.116,.011,.096,.104),(.214,.119,.013,.102,.115),
                           (.195,.118,.011,.099,.111),(.178,.118,.017,.083,.089),
                           (.163,.119,.016,.069,.07),(.149,.122,.009,.057,.047),
                           (.144,.123,.006,.041,.038)]:
            w*=np.interp(y,[.163,.2,.25],[1,.81,.78])
            b*=np.interp(y,[.163,.20,.25,.334],[1,.87,.72,.9])
            r=1+.024*np.sin(5*a+y*38)
            # Gather the cloth behind the knee above the tilted boot cuff.
            gather=.039*np.maximum(0,-np.cos(a))**.7*np.interp(y,[.149,.178,.22,.27],[0,.85,1,0])
            G.append(np.stack([s*(x+w*r*np.sin(a)),y+.004*np.cos(3*a),z+b*r*np.cos(a)+gather],1))
        F.tube("breeches","leg","Purple",G,side=t,col=.68)
        boot(F,t)
