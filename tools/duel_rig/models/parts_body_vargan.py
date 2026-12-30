"""Vargan's fitted plates and leathers. Sections in mm, Y up and Z forward."""
from parts import *



def rings(F, name, region, mat, side, rows, count=16, **kwargs):
    # height, centre (lateral, forward), half width, front and back radii.
    a = np.arange(count) * (2 * np.pi / count)
    c = np.cos(a)
    G = np.array([np.stack([side*(x+w*np.sin(a)), y+0*a,
                             z+c*np.where(c>0, front, back)], -1)
                  for y,x,z,w,front,back in rows]) * .001
    F.tube(name, region, mat, G, side=TAG[side], **kwargs)
    return G


def glove(F):
    # The glove is a single surface, with a broad thenar pad and staggered knuckles.
    def leather(p):
        q=p*1000
        d=bone(q,(265,537,16),(287,477,31),37,35)
        d=join(d,ball(q,(297,453,37),(35,44,57)),10)
        for i,(z,y,length) in enumerate([(78,435,76),(50,428,82),(22,427,76),(-5,434,64)]):
            x=305-2*(i-1.5)**2
            a=(x-8,y+24,z)
            for j,(k,f,r) in enumerate([(4,0,17),(7,.44,15),(-1-i*2,.79,14),(-13-i*4,1,12)]):
                b=(x+k,y-f*length,z+f*(9-i*4))
                d=join(d,bone(q,a,b,r+1,r),6 if j==0 else 2)
                a=b
        d=join(d,bone(q,(290,472,61),(278,444,96),25,20),11)
        d=join(d,bone(q,(278,444,96),(275,418,117),20,16),5)
        return join(d,bone(q,(275,418,117),(273,400,120),16,13),4)*.001
    F.add('palm','hand','Glove',*field_mesh(leather,(.215,.32,-.05),(.36,.59,.15),.003,1410),side='l')


def lower(F):
    rings(F,'seat','hips','Shirt',1,[(590,0,0,98,80,63),(529,0,0,115,75,55),
          (492,0,0,103,59,55),(463,0,0,78,41,41),(455,0,0,1,1,1)],20)
    for s in (-1,1):
        t=TAG[s]
        # Full breeches break over a gathered knee, narrowing at the popliteal fold.
        rings(F,'breeches','leg','Shirt',s,[
            (548,78,-4,28,39,36),(507,87,-3,38,48,44),(462,97,0,53,67,59),
            (417,100,3,63,83,80),(396,101,5,67,90,90),
            (382,101,6,69,90,93),
            (369,98,8,68,82,89),(351,98,11,61,68,77),
            (334,100,13,59,66,71),(320,102,13,62,68,73),
            (296,104,11,58,63,69),(272,106,6,54,56,60),(251,108,0,46,49,53)],16,crease=43)
        # Separate tassets wrap each thigh. Their lower rims share the thigh's skinning.
        a=np.linspace(-1,1,17)*np.pi/2
        c=np.cos(a)
        u=np.sin(a)
        Q=[]
        for f,x,w,d in [(0,41,64,84),(.24,48,73,97),(.55,58,102,104),(.8,66,112,107),(1,70,123,117)]:
            Q.append(np.stack([s*(x+w*c**.70),602-f*(126+39*c**3+9*u),-4+np.sign(u)*abs(u)**.78*d],-1))
        F.plate('tasset','tasset',np.array(Q)*.001,'Dark',(s*.056,.526,-.005),
                .006,trim=('Gold','lbr',.021,.007),side=t,back=True)
        # Central pendant over the join, fixed to the girdle.
        u=np.linspace(-1,1,11)
        rows=[]
        for f,x,w in [(0,115,45),(.35,171,68),(.7,194,84),(1,199,93)]:
            rows.append(np.stack([s*(x-12*u*u),582-147*f-45*f**3*(1-abs(u)),w*u-5],-1))
        F.plate('hip_panel','hips',np.array(rows)*.001,'Dark',(s*.075,.502,0),
                .005,trim=('Gold','b',.019,.007),back=True)
        shin(F,s)
        # One continuous vamp, with a tall instep and rounded toe.
        start=len(F.M.parts)
        F.boot(s,(1.29,1.16,1.13),turn=0,toe=None,tris=480,shift=0)
        del F.M.parts[start]
        rings(F,'boot','boot','Boot',s,[
            (178,121,-19,49,46,49),(145,125,-19,53,58,57),
            (116,127,-18,58,53,65),(102,128,-12,62,56,75),
            (93,128,0,68,60,92),(83,128,12,74,87,108),
            (70,128,15,77,112,116),(55,128,15,79,119,121),
            (32,128,15,80,120,123),(24,128,15,73,114,117)],20)
    for name,front in [('tabard0',1),('tabard1',-1)]:
        F.tabard(.574,.414 if front>0 else .505,half=(.038,.065) if front>0 else (.026,.027),z=([.36,.42,.48,.53,.574],
                 [.150,.145,.134,.12,.103] if front>0 else [.142,.122,.089,.083,.084]),
                 mat='Dark',trim=('Gold',.020,.006),point=.051 if front>0 else .003,nv=7,chain=name,front=front)


def shin(F,s):
    t=TAG[s]
    a=np.arange(20)*np.pi/10
    c=np.cos(a)
    # Peaked knee and arched ankle opening. Calf mass high and behind the shin.
    top=289+60*np.maximum(0,1-np.minimum(a,2*np.pi-a)/1.48)
    low=85+23*np.maximum(c,0)+13*np.maximum(-c,0)
    G=[]
    for y,x,z,w,f,b in [(top,106,6,74,88,75),(top-22,108,2,77,87,83),
                         (239,111,-4,82,81,99),(211,115,-9,71,76,90),
                         (193,120,-16,68,73,81),(185,123,-18,71,76,84),(low+7,124,-20,80,100,92),
                         (low,127,-21,84,104,96)]:
        G.append(np.stack([s*(x+w*np.sin(a)),y+0*a,z+c*np.where(c>0,f,b)],-1))
    G=np.array(G)*.001
    F.tube('greave','boot','Dark',G,crease=45,inside=2,side=t,
           trims=[(0,'Gold',.023,.008),(-1,'Gold',.019,.008)])
    # The lower rim sits on the shoe while the flared shaft bends at the ankle.
    F.M.parts[-1]['region']='foot'
    # Returned lip closes the opening around the gathered breeches.
    lip=G[0].copy()
    lip[:,0]=s*.106+(lip[:,0]-s*.106)*.57
    lip[:,2]=.006+(lip[:,2]-.006)*.56
    lip[:,1]-=.029
    P=grid_tris(np.stack([G[0],lip]),wrap_u=True)
    P=facing(P,np.broadcast_to(v3(0,1,0),P.shape))
    F.add('lining','shin','Shirt',P,corner_normals(P,60),side=t)
    line=G[[1,2,3,4,5,6],[-5,-4,-3,-2,-2,-2]]
    F.add('inlay','boot','Gold',*sweep(line,bar(.016,.007,.25),
          unit((line-[s*.114,0,-.01])*[1,0,1]),crease=40),side=t)
    F.add('boot_stud','boot','Gold',*dome(G[6,0],(0,0,1),.016,.014,12,3),side=t)
    # Paired feathers with a raised spine. The stem follows the narrowing ankle.
    for path in [
        [(155,163,43,9),(169,176,43,11),(181,210,40,13),
         (194,243,35,20),(204,267,22,23),(209,289,1,18),
         (213,310,-22,9),(215,326,-38,1)],
        [(165,181,41,7),(179,202,36,11),(190,220,25,17),
         (201,231,7,17),(208,242,-12,11),(214,265,-33,1)]]:
        m=np.array(path)*.001
        m[:,0] *= s
        n=unit(v3(.84*s,0,.54))
        across=unit(np.cross(np.gradient(m[:,:3],axis=0),n))
        edge=across*m[:,3:]
        for sign in (-1,1):
            ridge=m[:,:3]+sign*n*np.minimum(.009,m[:,3:]*.65)
            grid=np.stack([m[:,:3]-edge,ridge,m[:,:3]+edge],1)
            P=grid_tris(grid)
            P=facing(P,np.broadcast_to(n*sign,P.shape))
            F.add('ankle_wing','shin','Gold',P,corner_normals(P,32),side=t)


def sleeve(F,s):
    # Cross sections normal to the upper arm. The underarm disappears inside the cuirass.
    t=TAG[s]
    a,b,c=[F.j(k+t) for k in ('uarm_','farm_','hand_')]
    axis=unit(b-a)
    u=unit(np.cross(axis,[0,0,1]))
    v=np.cross(axis,u)
    q=np.arange(16)*np.pi/8
    G=[]
    for f,r,d,fold in [(-.16,17,23,0),(-.08,44,48,0),(.06,56,57,0),
                       (.30,61,64,0),(.53,65,65,1),(.71,61,61,4),
                       (.76,57,58,7),(.81,58,60,6),(.92,53,54,1),
                       (1,51,52,0),(1.15,44,43,0),(1.29,28,30,0)]:
        p=a+f*(b-a) if f<=1 else b+(f-1)*(c-b)
        G.append(p+.001*(np.outer(np.cos(q)*r,u)+np.outer(np.sin(q)*d,v)
                 +np.outer(fold*np.sin(2*q+.3),axis)))
    F.tube('sleeve','sleeve','Shirt',G,side=t,crease=48)


def lance_hand(F):
    # Keep the original grip frame, including the thumb facing the blade.
    origin,R=F.bones['weapon']
    arm=F.forearm_frame(-1)[2]
    wrist=unit((-arm@R)*[.6,.45,1])*.052
    size=1.23

    def field(p):
        q=(p-origin)@R
        distance,crease=closed_fist(q/size,wrist,.017/size,False)
        bore=np.hypot(q[...,0],q[...,2])-.0174
        return carve(size*distance,bore,.002),crease

    P,N=field_mesh(lambda p:field(p)[0],origin-.101,origin+.101,.0025,1650)
    col=1-field(P)[1][...,None]*np.array([.34,.48,.52])
    F.add('fist','hand','Glove',P,N,col=col,side='r',ao=.9)


def right_armour(F):
    # Both shells follow the centre of the sloping arm. The high points of
    # the lower rim sit directly under the arch of the outer plate.
    for outer in (False, True):
        ph=np.linspace(-144,144,19)
        a=np.radians(ph)
        f=np.abs(ph)
        if outer:
            rows=[(162,844,9,12),(171,838,56,60),(179,820,85,88),
                  (183,793,101,102),(186,766,109,111),(187,745,113,113)]
            hem=np.interp(f,[0,48,80,112,144],[748,757,749,711,753])
        else:
            rows=[(178,785,75,77),(187,760,87,90),(193,737,94,96),
                  (201,704,98,99),(209,679,101,101)]
            hem=np.interp(f,[0,48,80,112,144],[678,687,691,678,704])
        G=[]
        for j,(x,y,w,d) in enumerate(rows):
            t=j/(len(rows)-1)
            b=a*(1+.25*max(0,1-t*2)) if outer else a
            G.append(np.stack([-x-w*np.cos(b),y+(hem-rows[-1][1])*t**3,
                               -5+d*np.sin(b)],-1))
        name='pauldron' if outer else 'lame'
        F.plate(name,name,np.array(G)*.001,'Dark',(-.183,.764,-.005),.006,
                side='r',trim=('Gold','b' if outer else 'lbr',.021,.007),
                rivets=[(.82,.72,.012),(.18,.72,.012)])
