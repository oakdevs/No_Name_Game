"""Cloth and articulated hip armour for the castellan. +Z is forward."""
from parts import *


def mantle(F):
    # Radii, crown, front and back heights. The folds pinch into the
    # breastplate's peak and deepen into a hanging chevron behind.
    rows = [
        (.102,.089,.109,.843,.817,.839),
        (.158,.110,.145,.883,.813,.826),
        (.209,.127,.164,.869,.806,.794),
        (.223,.126,.171,.847,.800,.766),
        (.205,.109,.147,.843,.797,.768),
        (.237,.142,.190,.837,.791,.757),
        (.259,.151,.204,.814,.783,.725),
        (.254,.142,.199,.790,.776,.674),
        (.225,.123,.164,.794,.780,.695)]
    a = np.linspace(-np.pi,np.pi,37)
    s,c = np.sin(a),np.cos(a)
    G = []
    for i,(w,f,b,y,front,back) in enumerate(rows):
        v=i/(len(rows)-1)
        h=np.where(c>0, y+(front-y)*c**3, y+(back-y)*(1-abs(s)**1.48)**1.4)
        h += .004*s*np.sin(i*.5) - .019*v*np.maximum(c,0)*abs(s) + .013*v**2*np.sin(2*a)**2*np.maximum(c,0)
        z=np.where(c>0,f,b)*np.sign(c)*abs(c)**.77-.018
        h -= .012*v**2*np.sin(2*a)**2*(c<0)
        G.append(np.stack([w*s,h,z],1))
    F.plate("mantle","chest",G,"Cloak",center=(0,.735,-.02),thick=.006,crease=68,back=True)


def sash(F):
    # Bias cut with two raised folds and a rolled-under bottom edge.
    u=np.linspace(0,1,19)
    a=np.radians(62-171*u)
    top=spline(np.array([.787,.707,.642,.628,.62]),u)
    low=spline(np.array([.722,.619,.531,.486,.515]),u)
    G=[]
    for v,d in [(0,.013),(.08,.024),(.23,.032),(.39,.019),(.45,.014),
                (.56,.028),(.77,.040),(.94,.031),(1,.022)]:
        y=top+(low-top)*v
        p,n=F.T.on(y,a)
        G.append(p+n*(d+.009*np.exp(-((u-.35)/.14)**2)+.015*np.exp(-((u-.69)/.21)**2)+.031*u*v+.005*(1-u))[:,None])
    # The waist and thigh weights both reach 100% hips at .570.
    # Cut the mesh there to give both regions the same boundary vertices.
    P,N=sheet(G,.008,center=(0,.635,0),crease=75,back=False)
    for region,sign in (("torso",1),("tasset",-1)):
        tris=[]
        for tri in np.concatenate([P,N],axis=2):
            poly=[]
            for prev,cur in zip(np.roll(tri,1,axis=0),tri):
                h0,h1=sign*(prev[1]-.570),sign*(cur[1]-.570)
                if h0*h1<0:
                    poly.append(prev+(cur-prev)*(h0/(h0-h1)))
                if h1>=0:
                    poly.append(cur)
            for i in range(2,len(poly)):
                tris.append([poly[0],poly[i-1],poly[i]])
        data=np.array(tris)
        F.add("sash",region,"Cloak",data[:,:,:3],unit(data[:,:,3:]),side="r")


def tassets(F,s):
    # The upper lame straddles the hip blend. The narrower lower
    # lame pivots with the thigh and stops short of the hamstring.
    for lower in (True,False):
        u=np.linspace(0,1,10)
        a=np.radians((42 if lower else 22)+(72 if lower else 104)*u)
        y0=.487+.018*u if lower else .594
        edge=(.410 if lower else .515)-(.051 if lower else .056)*np.sin(u*2.65)+.046*u**4
        G=[]
        for v in np.linspace(0,1,5):
            width=(.169+.010*v if lower else .144+.038*v)+.004*np.sin(v*np.pi)
            depth=(.100-.007*v if lower else .115+.004*v)+.004*np.sin(v*np.pi)
            G.append(np.stack([s*width*np.sin(a)**.90,y0+(edge-y0)*v,depth*np.sign(np.cos(a))*abs(np.cos(a))**.80+.008+.009*lower*v],1))
        F.plate("tasset_low" if lower else "tasset","tasset",G,center=(0,.5,0),
                side=TAG[s],back=True,trim=("Silver","lb",.014,.005),
                rivets=[] if lower else [(.085,.19,.009),(.085,.78,.011)],rivet_mat="Silver")


def lance_hand(F):
    # Subtract the cylinder before meshing so the grip stays open through
    # the palm, including the web between first finger and thumb.
    el,wr,fa=F.forearm_frame(-1)[:3]
    basis=F.bones["weapon"][1]
    wrist=unit((-fa@basis)*[.6,.45,1])*.052
    scale=1.12

    def field(p):
        q=(p-wr)@basis
        d,furrow=closed_fist(q/scale,wrist,.016/scale,False)
        cylinder=np.hypot(q[...,0],q[...,2])-.0171
        return carve(d*scale,cylinder,.002),furrow

    P,N=field_mesh(lambda p:field(p)[0],wr-.086,wr+.086,.0026,1240)
    col=1-field(P)[1][...,None]*np.array([.34,.48,.52])
    F.add("fist","hand","Skin",P,N,np.full((*P.shape[:2],2),.004),col,side="r",ao=.8)


def cape(F):
    # The outer fold turns back around the selvage, leaving space
    # between the return and the calf on a stride.
    u,v=np.meshgrid(np.linspace(-1,1,31),[0,.12,.19,.24,.30,.36,.43,.57,.73,.88,1])
    t=abs(u)
    a=u*(1.20+.52*v)
    width=.143+.157*v**1.13
    flute=np.cos(5*np.pi*u+.43*np.sin(7*u+v*3))
    fold=.036*v**.86*flute
    x=(width+fold)*np.sin(a)/np.sin(1.20+.52*v)
    y=.826-.655*v-.122*(1-t**.96)**1.6*np.sin(np.pi*v)**1.7
    y+=v**2*(.009*flute-.007*np.cos(2*np.pi*u)+.014*(1-t))
    z=-.103-(.071+.122*v+fold)*np.cos(a)+.016*t**3*(1-v)-.022*v*np.sin(np.pi*t)**2
    z-=.032*t**12*v-.020*t**5*np.sin(np.pi*v)
    # Sag between the two shoulder anchors without a stepped centre seam.
    gather=np.interp(v,[0,.12,.19,.24,.30,.36,.43,.57,1],[0,0,.003,-.009,.006,-.010,.005,0,0])*np.exp(-(u/.55)**2)
    z-=gather*smoothstep(0,.32,t)
    G=np.stack([x,y,z],-1)
    tone=1+np.minimum(gather,0)*65-.34*(1-flute)*v**.65
    F.cloth_on_chain("cape","Cloak",G,smoothstep(0,.34,v),.011,("Silver","blr",.031,.005),tone=tone)


def knee_shell(F,s):
    # The wings return around the joint, the point slides under the greave.
    k=F.j("shin_"+TAG[s])
    a=np.linspace(-1,1,15)
    G=[]
    for v,r,depth in [(0,.060,.061),(.22,.067,.078),(.48,.070,.087),(.75,.066,.071),(1,.061,.055)]:
        angle=a*(1.49-.24*v)
        y=(.061-.045*abs(a)**1.5)*(1-v)+(-.084+.066*abs(a))*v
        G.append(k+np.stack([r*np.sin(angle),y,depth*np.cos(angle)+.005*(1-abs(a))*(1-v)],1))
    F.plate("knee_cap","kneecap",G,center=k,side=TAG[s],back=True,
            trim=("Silver","ltr",.013,.005))


def free_hand(F):
    _,wr,fa=F.forearm_frame(1)[:3]
    down=unit(v3(.22,-1,.035))
    palm=unit(np.cross(down,v3(0,0,1)))
    M=np.stack([np.cross(palm,down),palm,down],1)
    wrist=-.052*fa@M
    fingers=[]
    for i,x in enumerate((.039,.013,-.013,-.038)):
        z=(.053,.059,.056,.047)[i]
        r=(.012,.012,.0115,.0105)[i]
        curl=.016+i*.003
        fingers.append(([v3(x*.87,0,z-.016),v3(x,0,z),v3(x,.003,z+.021),
                         v3(x,.010,z+.037),v3(x,curl+.008,z+.044-i*.002)],
                        [r*1.18,r*1.08,r,r*.89,r*.8]))
    def field(p):
        q=(p-wr)@M
        d=box(q,(0,-.002,.026),(.048,.021,.034),.015)
        d=join(d,bone(q,wrist,(0,0,.01),.029,.033),.016)
        thumb=[v3(.019,0,0),v3(.051,.005,.019),v3(.070,.012,.040),v3(.076,.026,.060)]
        d=join(d,chain(q,thumb,[.020,.017,.014,.011],.006),.012)
        near=np.sort(np.stack([chain(q,*f,.004) for f in fingers],-1),-1)
        shade=np.clip(1-(near[...,1]-near[...,0])/.007,0,1)*smoothstep(.04,.06,q[...,2])
        return join(d,near[...,0],.008),shade
    P,N=field_mesh(lambda p:field(p)[0],wr-.126,wr+.126,.0027,1310)
    col=1-field(P)[1][...,None]*np.array([.31,.49,.55])
    F.add("open_hand","hand","Skin",P,N,np.full((*P.shape[:2],2),.004),col,side="l",ao=.8)

def sabaton(F,s):
    tag=TAG[s]
    an,kn=F.j("foot_"+tag),F.j("shin_"+tag)
    ph=np.linspace(0,2*np.pi,20,endpoint=False)
    c=np.cos(ph)
    w=np.arccos(c)
    top=kn[1]+.005-.075*np.clip(1-w/D(80),0,1)
    bottom=an[1]-.007+.028*smoothstep(-.5,.93,c)
    G=[]
    for k in np.linspace(0,1,6):
        y=top+(bottom-top)*k
        f=np.clip((kn[1]+.005-y)/(kn[1]+.005-bottom),0,1)
        r=spline(np.array([.067,.074,.066,.061,.072]),f)
        p=an+(kn-an)*((y-an[1])/(kn[1]-an[1]))[:,None]
        G.append(np.stack([p[:,0]+r*np.sin(ph),y,p[:,2]+c*(r+.003+.004*np.exp(-(w/.18)**2))-.006*f**3],1))
    F.tube("greave","shin","Steel",np.array(G),45,2,[(0,"Silver",.018,.0064),(-1,"Silver",.018,.0072)],side=tag)
    F.boot(s,(1.24,1.10,1.11),shaft=.002,turn=8,shift=-.002,toe=None,tris=400)
    cap=[]
    g=np.linspace(-.04,1.04,13)*np.pi
    for a in np.linspace(0,1,5):
        r=math.cos(a*1.547)**.9
        cap.append(np.stack([-.082*np.cos(g)*r,np.maximum(.042-.020*a+np.sin(g)*.060*r,.037),
                             .045+.045*(1-a)*np.sin(g)+.115*math.sin(a*np.pi/2)],-1))
    P=np.array(cap)@rot((0,1,0),8*s).T+an*[1,0,1]-[0,0,.002]
    F.add("toe_cap","foot","Steel",*sheet(P,.004,crease=60,back=False,center=an*[1,0,1]+[0,.02,.05]),side=tag)
