"""Tailored cloth, leather and limbs for the Hexer. Dimensions in metres."""
from parts import *
from kit import round_profile, grid_tris, corner_normals


def mantle(F):
    # Control sections at the throat, shoulder and centre back. The upper
    # lip doubles back into shadow before the next expanse of fabric.
    a = np.linspace(-np.pi,np.pi,49)
    x,z = np.sin(a),np.cos(a)
    rows = [
        # width, front, rear, breast height, shoulder height, back height, light
        (78,82,75,778,820,834,.53),
        (92,92,86,786,839,835,.98),
        (106,108,92,785,839,826,1.18),
        (116,110,94,779,826,797,1),
        (121,107,90,771,817,779,.55),
        (133,110,97,775,821,782,.88),
        (147,109,106,775,814,773,1.22),
        (155,111,111,771,796,755,1.13),
        (161,110,108,764,781,724,.85),
        (163,106,103,757,772,705,.53),
        (171,111,113,757,766,701,1),
        (178,116,119,755,755,688,1.25),
        (179,117,118,749,738,667,1.08),
        (181,113,113,744,718,632,.75),
        (182,109,109,740,702,613,.52),
        (187,113,119,738,697,610,.95),
        (191,114,123,735,683,593,1.19),
        (192,112,122,731,665,565,1.04),
        (191,107,116,728,657,552,.79),
        (184,102,107,731,657,554,.53)]
    G=[]
    for i,(w,f,b,h,k,l,tone) in enumerate(rows):
        # A high arm opening runs continuously into the points at the spine.
        k += max(0,i-7)*5.6 - max(0,i-17)*4
        l += max(0,i-9)*2.2
        rear = np.maximum(-z,0)
        front = np.maximum(z,0)
        v = (np.sqrt(x*x+.008)-.089)/.915
        y = np.where(z>0,k+(h-k)*front**2.5-28*x*z+max(0,8-i)*6*x*x*z,
                     l+(k-l)*v**1.08-8*(1-v)*max(0,i-12)/7)
        y += 5*np.sin(2*a+.24*i)*x*x
        # Keep the lower lip on the descending shoulder line.
        y -= (12*x*x*front+10*rear*x*x)*np.clip((i-10)/7,0,1)
        relief = 2*np.sin(i*1.31+.5)-2
        w += relief - max(0,i-10)*.65
        f += relief
        b = 78+2.55*i+relief+4*np.sin(i*1.13)-max(0,i-17)*2
        # Draw the descending corners back in over the blades.
        drop = np.interp(rear,[0,.13,.26,.38,.5,.61,.71,.8,1],
                         [0,.07,.15,.21,.24,.26,.27,.28,.28])
        w = w*(1-drop*np.clip((i-7)/9,0,1))
        G.append(np.stack(((w+4*np.sin(i*.4)**2)*x*(1+.25*z*z),y,
                           np.where(z>0,f,b)*z*(1+.14*x*x)-6),-1)*.001)
    G=np.array(G)
    P,N=sheet(G,.006,back=False,crease=105,center=(0,.72,0))
    index=np.concatenate([np.argmin(((p[:,None]-G.reshape(-1,3))**2).sum(-1),1)
                          for p in np.array_split(P.reshape(-1,3),100)])
    tone=np.array(rows)[:,-1][index//len(a)].reshape(P.shape[:2])
    col=np.repeat(tone[...,None]**2,3,-1)
    # At the spine, let the lowest point hang with the upper cape.
    # Both bindings reduce to pure chest along their common edge.
    middle=(abs(P[...,0]).max(1)<.068)&(P[...,2].max(1)<0)
    share=np.clip((.735-P[...,1])/.245,0,1)*np.clip((.043-abs(P[...,0]))/.036,0,1)
    outer=set(map(tuple,P[~middle].reshape(-1,3)))
    for tri in np.flatnonzero(middle):
        for j,q in enumerate(P[tri]):
            if tuple(q) in outer:
                share[tri,j]=0
    F.add('mantle','cape','Maroon',P[middle],N[middle],col=col[middle],share=share[middle])
    F.add('mantle','capelet','Maroon',P[~middle],N[~middle],col=col[~middle])
    # The loose end turns over the far shoulder, crosses the placket
    # and broadens as it is drawn under the opposite arm.
    u=np.linspace(0,1,29)
    upper=spline([(-143,756,34),(-145,750,70),(-109,739,100),(-51,746,114),
                  (4,775,113),(56,803,88),(93,829,47),(108,827,14),(103,816,-10)],u)
    lower=spline([(-146,740,33),(-143,728,65),(-103,709,96),(-41,711,113),
                  (14,741,115),(70,777,99),(112,801,56),(122,808,19),(115,804,-10)],u)
    flap=np.array([((1-v)*upper+v*lower+[0,0,z])*.001
                  for v,z in [(0,-6),(.04,1),(.24,3),(.70,4),(.95,3),(1,-3)]])
    F.add('turn','capelet','Maroon',*sheet(flap,.011,back=True,crease=85,center=(0,.73,0)))


def sleeve(F,s,el,wr):
    side=TAG[s]
    sh=F.j('uarm_'+side)
    a=np.arange(16)*np.pi/8
    d=unit(wr-el)
    out=unit(v3(s,0,0)-d*s*d[0])
    n=np.outer(np.cos(a),out)+np.outer(np.sin(a),np.cross(d,out))
    rings=[]
    for t,r,fold in [(-1.15,.019,0),(-1,.035,0),(-.76,.037,0),(-.48,.037,0),
                     (-.30,.034,.001),(-.18,.035,.003),(-.11,.039,.002),
                     (-.045,.035,0),(.03,.038,.002),(.11,.041,.002),(.24,.040,0),(.50,.034,0)]:
        m=el+t*(wr-el if t>0 else el-sh)
        rings.append(m+n*(r+fold*np.cos(2*a+.6))[:,None]+np.outer(fold*3*np.sin(a),d))
    F.tube('sleeve','sleeve','Maroon',rings,side=side)
    def band(name,mat,profile):
        F.tube(name,'farm',mat,[el+(wr-el)*u+n*r for u,r in profile],side=side)
    band('cuff','Maroon',[(.16,.045),(.30,.0455),(.62,.041),(.88,.039),(.93,.033)])
    for t,r in ((.14,.0465),(.805,.041)):
        band('cuff_band','Gold',[(t+u,r+v) for u,v in
             [(0,-.007),(0,.001),(.018,.003),(.095,.002),(.113,0),(.113,-.008)]])


def free_hand(F):
    wr=F.j('hand_l')
    from surfaces import field_mesh, chain, join
    # Blend proximal phalanges into the knuckles in one continuous surface.
    def surface(q):
        p=(q-wr)*1000
        palm=chain(p,[( -12,31,-4),(0,0,0),(12,-29,3),(20,-52,6)],
                   [28,29,29,24],4)
        palm=join(palm,chain(p,[(17,-47,-14),(21,-55,9),(19,-49,26)],[21,24,20],3),9)
        for i in range(4):
            z=39-22*i
            h=[130,141,135,117][i]
            x=32-4*i
            path=[(17,-47,z*.75),(x,-76+3*i,z),(x-1,-h+26,z+3-i),
                  (x-11-i,-h+9,z+5-i),(x-24-i,-h+4,z+9-i)]
            palm=join(palm,chain(p,path,[15,12,10.7,10,9.7],3),5)
        thumb=chain(p,[(1,-17,19),(-5,-35,39),(-14,-57,53),(-24,-75,54)],[18,16,14,12],4)
        return join(palm,thumb,8)*.001
    F.add('glove','hand','Glove',*field_mesh(surface,wr+[-.06,-.16,-.06],
          wr+[.06,.068,.08],.0025,1480),side='l')


def legs(F):
    for s in (1,-1):
        side=TAG[s]
        hip,knee,ankle=[F.j(q+'_'+side) for q in ('thigh','shin','foot')]
        a=np.arange(12)*np.pi/6
        rings=[]
        for y,w,d,z in [(580,18,24,0),(539,27,34,0),(484,32,33,-4),(420,32,33,-2),
                        (366,29,32,3),(337,28,30,2),(312,27,29,0),(260,33,36,-6),
                        (226,30,34,-7),(178,27,28,0),(138,24,24,0)]:
            p=hip if y>337 else ankle
            c=knee+(p-knee)*((y*.001-knee[1])/(p[1]-knee[1]))
            c[0]-=s*np.interp(y,[330,450,580],[0,.012,.020])
            rings.append(c+.001*np.stack((w*np.sin(a),0*a,z+d*np.cos(a)),-1))
        F.tube('leg','leg','Lining',rings,side=side)
        boot(F,side,ankle,knee)


def boot(F,side,ankle,knee):
    a=np.arange(24)*np.pi/12
    x,z=np.sin(a),np.cos(a)
    def section(y,w,f,b,p=.92):
        u=np.sign(x)*abs(x)**p
        v=np.sign(z)*abs(z)**p
        return .001*np.stack((w*u*(1+.09*v),y+0*x,(f-b+(f+b)*v)/2),-1)
    angle = np.radians(18 if side=='l' else -18)
    C,S=np.cos(angle),np.sin(angle)
    def turn(q):
        return ankle*[1,0,1]+q@np.array([[C,0,-S],[0,1,0],[S,0,C]])
    def tube(name,mat,G,region='foot'):
        F.tube(name,region,mat,turn(np.asarray(G)) if region=="foot" else G,side=side)
        if name=='sole' and F.M.parts and F.M.parts[-1]['name']==name:
            part=F.M.parts[-1]
            part['col']=np.full_like(part['P'],.65)
    # Turn the toe box down into a welt, with a shallow instep arch.
    def tread(y,w,f,b,k):
        q=section(y,w,f,b)
        # Closely spaced samples at the heel breast.
        q[:,1]+=k*np.array([0,0,0,0,0,0,.008,.015,.016,0,0,0,0,0,0,0,.016,.015,.008,0,0,0,0,0])
        q[[8,16],2]-=k*(q[[8,16],2]+.022)
        q[[9,15],2]-=k*(q[[9,15],2]+.026)
        return q
    sole=[tread(*r) for r in [(31,65,155,69,0),(28,68,158,71,0),
                              (4,68,158,71,1),(0,65,155,68,1)]]
    tube('sole','Glove',sole)
    rim=turn(sole[-1])
    P=grid_tris(np.stack((rim[:13],rim[-np.arange(13)])))
    if np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])[:,1].sum()>0:
        P=P[:,::-1]
    F.add('tread','foot','Glove',P,np.broadcast_to([0,-1,0],P.shape),side=side)
    tube('welt','Gold',[section(y,w,f,b) for y,w,f,b in
         [(36,63,151,66),(34,67,157,70),(28,68,158,71),(26,66,155,68)]])
    leather=np.array([section(*row) for row in [
        (136,46,48,51),(112,53,58,59),(100,56,81,62),(90,58,98,63),
        (86,60,117,64),(80,62,138,65),(70,64,149,66),(53,65,154,67),(31,64,155,67)]])
    tube('vamp','Glove',leather)
    # Trace the join of toe cap and instep along the lasted upper.
    arc=[]
    for u in np.linspace(-5,5,31):
        v=2.6+5.4*(abs(u)/5)**2.1
        i,j=int(v),math.floor(u)
        f=u-j
        P=leather[:,j]*(1-f)+leather[:,j+1]*f
        arc.append(P[i]+(v-i)*(P[min(i+1,8)]-P[i]))
    F.add('toe_seam','foot','Glove',*sweep(turn(np.array(arc)),round_profile(6)*.0023,
           v3(0,0,1),crease=80),side=side)
    G=[]
    for y,w,d in [(214,28,31),(194,36,38),(165,47,47),(140,52,54),
                  (124,57,60),(116,62,65),(107,63,67),(103,60,64),(103,52,53)]:
        c=ankle+(knee-ankle)*((y*.001-ankle[1])/(knee[1]-ankle[1]))
        G.append(c+.001*np.stack((w*x,(7*z+5*np.sin(a*2))*min(1,(224-y)/90),d*z),-1))
    tube('shaft','Glove',G,'boot')


def skirt(F,s):
    # Release the pleats below the belt, keeping volume ahead of the thigh.
    u=np.linspace(0,1,29)
    G=[]
    for v in np.linspace(0,1,12):
        a=np.radians((1+.52*v)*(1-u)+180*u)
        x,z=np.sin(a),np.cos(a)
        tuck=.019*v**.65*(.5-.5*np.cos(8*np.pi*u))
        ease=np.sin(np.pi*v)**.8
        w=.074+.118*v+.015*ease-tuck
        d=.094+.053*v+.004*ease-tuck+.014*v*np.maximum(z,0)
        # Ease across the diagonal from the leading knee to the boot.
        d += .021*np.exp(-((u-.16)/.105)**2)*np.sin(np.pi*v*.78)
        # A pressed crease under the belt opens above the knee.
        d -= .014*np.exp(-((v-.25)/.16)**2)*np.maximum(z,0)**2
        # Lift the embroidered facing out of the first pleat.
        d += (.013*np.exp(-((u-.092)/.058)**2)-.011*np.exp(-(u/.05)**2))*v**.85
        y=.610-.456*v+(.024*x*x+.011*np.maximum(z,0)+.099*np.maximum(0,-z)**1.7)*v**2
        G.append(np.stack((s*w*x*(1+.26*z*z*ease),y,d*z*(1+.34*x*x*ease)),-1))
    G=np.array(G)
    F.cloth('coat','gown:coat','Maroon',G,.004,65,(0,.38,0),('Gold','b',.023,.005))
    # Keep the long valleys readable when the knees spread the front panels.
    for part in F.M.parts[-3:]:
        if part['name'] != 'coat':
            continue
        q=part['P']
        idx=np.argmin(((q[...,None,None,:]-G)**2).sum(-1).reshape(*q.shape[:2],-1),axis=-1)
        v=idx//len(u)/(len(G)-1)
        valley=.5-.5*np.cos(8*np.pi*u[idx%len(u)])
        tone=1-.69*valley**3*np.minimum(v*4,1)
        part['col']=np.repeat(tone[...,None],3,axis=-1)
    return G
