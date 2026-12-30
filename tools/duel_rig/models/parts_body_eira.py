"""Articulated faulds and sabatons for Eira. Section tables in mm."""
import numpy as np
from parts import TAG, v3, facing, unit, rim, grid_tris, corner_normals, sweep, half_round


def armour_skirt(F, s):
    # Three lames on each thigh, dipping at the outer edge.
    for i,(end,drop,flare,arc) in enumerate([(558,54,0,145),(588,19,6,130),(608,6,12,113)]):
        a = np.radians(np.linspace(32,arc,10))
        x,z = np.sin(a),np.cos(a)
        rows = []
        for v in np.linspace(0,1,5-i):
            y = 652 - (652-end+drop*x*x)*v
            r = np.interp(y,[520,555,590,652],[126,115,94,67])+flare
            depth = np.interp(y,[520,555,590,652],[85,80,71,59])+flare*.7
            rows.append(np.stack([s*r*x**.82,y,depth*np.sign(z)*abs(z)**.78],-1))
        F.plate("tasset","tasset",np.array(rows)*.001,"Steel",(0,.57,0),.004,
                trim=("Gold","b",.011,.005) if not i else ("Steel","lbr",.004,.002),
                rivets=((.19,.60,.0075),) if i else (),side=TAG[s])


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b in rows:
            y = h
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "anklet":
            G[:,:,1] += .014*z + .005*np.cos(2*a)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .235*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        if name != "vamp":
            F.tube(name,region,mat,G,48,side=tag)
        else:
            # Use both neighbours on each meridian to keep the reflection
            # independent of the diagonal chosen for each quad.
            around = np.roll(G,-1,axis=1)-np.roll(G,1,axis=1)
            steps = unit(np.diff(G,axis=0))
            along = np.concatenate([steps[:1],steps[1:]+steps[:-1],steps[-1:]])
            normals = unit(s*np.cross(along,around))
            F.add(name,region,mat,grid_tris(G,flip=s>0,wrap_u=True),
                  grid_tris(normals,flip=s>0,wrap_u=True),side=tag)

            # Cut the curved seam through the actual vamp triangles. Work in
            # the boot's forward direction so left and right turn together.
            P = grid_tris(G,wrap_u=True).reshape(-1,3,3)
            A = P.reshape(-1,3)
            B = np.roll(P,1,axis=1).reshape(-1,3)
            def offset(q):
                forward = (s*q[:,0]-.100)*np.sin(.235)+(q[:,2]+.012)*np.cos(.235)
                return forward-.055-12*(q[:,1]-.028)**2
            da,db = offset(A),offset(B)
            k = (da>0)!=(db>0)
            pts = A[k]+(B[k]-A[k])*(da[k]/(da[k]-db[k]))[:,None]
            pts = np.unique(pts.round(6),axis=0)
            across = (s*pts[:,0]-.100)*np.cos(.235)-(pts[:,2]+.012)*np.sin(.235)
            pts = pts[np.argsort(np.arctan2(across,pts[:,1]-.026))]
            length = np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
            arc = np.stack([np.interp(np.linspace(0,length[-1],17),length,q) for q in pts.T],-1)
            n = unit(arc-[s*.113,.033,.045])
            F.add("toe_seam","boot","Dark",*sweep(arc+n*.00045,half_round(.004,.0023,4),n),side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Cloth",[
        (574,42,34,40,-42),(540,51,37,46,-46),(503,58,44,57,-51),
        (472,63,46,62,-48),(427,70,41,55,-34),(401,74,38,50,-30),
        (391,75,41,52,-34),(379,76,38,48,-30),(360,78,34,45,-25),
        (336,80,35,43,-32),(305,83,32,36,-39),(275,85,30,31,-39)],14)
    greave(F,s)
    poleyn(F,s)
    loft("anklet","boot","Gold",[
        (132,98,33,26,-48),(130,98,39,33,-54),(112,99,41,37,-56),
        (110,99,35,31,-50)],14)
    loft("vamp","boot","Steel",[
        (136,100,33,24,-46),(113,100,35,35,-48),(99,100,37,49,-50),
        (87,100,40,66,-51),(79,100,43,84,-52),(74,100,46,103,-52),
        (65,100,49,120,-52),(50,100,51,131,-51),(27,100,51,133,-50)],22,.90)
    loft("welt","foot","Dark",[
        (32,100,51,132,-51),(30,100,53,136,-54),(15,100,53,136,-54)],16,.84,True)
    for name,f,b,w in [("heel",6,-54,40),("tread",136,29,53)]:
        loft(name,"foot","Dark",[(17,100,w,f,b),(2,100,w,f,b),
                                 (0,100,w-2,f-2,b+2)],12,.79,True)


def glove(F,s):
    from parts import closed_fist, field_mesh
    _, centre, fa = F.forearm_frame(s)[:3]
    local = F.bones["weapon"][1]*[-s,1,1]
    wrist = unit((-fa @ local)*[.6,.45,1])*.052
    scale = .83
    def surface(p):
        q = (p-centre)@local
        r = q/scale
        r[...,1] /= 1.06
        field, groove = closed_fist(r,wrist,.0145/scale,False)
        dist = np.min(abs(r[...,1,None]-np.array([-.0195,-.001,.0178])),axis=-1)
        crease = np.clip(1-dist/.004,0,1)*np.clip((r[...,2]+.012)/.025,0,1)
        field = scale*field + .0026*crease
        return np.maximum(field,.0144-np.hypot(q[...,0],q[...,2])), np.maximum(groove,crease)
    P,N = field_mesh(lambda p: surface(p)[0],centre-.071,centre+.071,.0018,995)
    tint = 1-surface(P)[1][...,None]*np.array([.80,.84,.86])
    F.add("fist","hand","Cloth",P,N,col=tint,side=TAG[s],ao=.9)

def poleyn(F,s):
    # Deep side wings wrap toward the pivot. The top and bottom taper
    # back against the cloth while the central ridge stands clear.
    kn = F.j("shin_"+TAG[s])
    half = np.array([(0,60,40),(16,50,41),(32,36,34),(41,21,21),
                     (43,7,15),(41,-9,17),(31,-26,30),(17,-42,39),(0,-54,42)])
    edge = np.vstack([half,half[-2:0:-1]*[-1,1,1]])
    rings = []
    for k in (1,.81,.52,.26,.008):
        x,y,z = edge.T
        rings.append(np.stack([x*k,y*k,66+(z-66)*k**1.55-abs(x)*k*(1-k)*.35],-1))
    G = kn + np.array(rings)*.001
    ahead = unit(G-kn+[0,0,.008])
    P = facing(grid_tris(G,wrap_u=True),grid_tris(ahead,wrap_u=True))
    F.add("knee_cap","kneecap","Steel",P,corner_normals(P,26),side=TAG[s])
    along = unit(np.roll(G[0],-1,0)-np.roll(G[0],1,0))
    n = unit(np.cross(G[1]-G[0],along))
    inward = unit(np.cross(along,n))
    F.add("knee_cap_trim","kneecap","Gold",*rim(G[0],inward,n,.011,.005,closed=True,sink=.008),side=TAG[s])

def greave(F,s):
    # The lower leg bows out behind the shin near the knee and
    # straightens into the ankle. The V seats the knee plate.
    a = np.arange(20)*np.pi/10
    w = np.abs(np.angle(np.exp(1j*a)))
    top = 344 - 57*np.clip(1-w/1.36,0,1)
    rows = []
    levels = [106,146,180,211,246,272,298,324,344]
    for v in np.linspace(0,1,9):
        y = top*(1-v)+106*v
        c = 100-22*(y-102)/254
        r = np.interp(y,levels,[36,32,32,35,41,46,47,44,39])
        front = np.interp(y,levels,[28,24,26,29,34,39,45,48,48])
        rear = np.interp(y,levels,[-50,-47,-46,-49,-54,-58,-55,-46,-36])
        z = (front+rear+(front-rear)*np.cos(a))/2 + 2*np.exp(-(w/.18)**2)
        rows.append(np.stack([s*(c+r*np.sin(a)),y,z],-1))
    F.tube("greave","shin","Steel",np.array(rows)*.001,45,2,
           [(0,"Gold",.014,.005)],side=TAG[s])


def trailing_waves(F):
    # Lower layer over the cape, using the existing silver strands and pivots.
    from parts_curls import curl
    paths = [
        [(45,942,-98),(64,892,-145),(44,829,-178),(62,776,-180),(45,746,-169),(45,721,-165),(64,717,-187),(71,728,-195)],
        [(-45,946,-108),(-68,880,-151),(-45,841,-176),(-64,796,-184),(-85,767,-159),(-76,742,-141),(-53,750,-145)],
        [(14,914,-139),(7,865,-177),(29,818,-189),(17,774,-191),(-10,737,-182),(-4,707,-166),(21,702,-173),(29,710,-179)],
        [(-64,921,-111),(-82,867,-135),(-69,828,-168),(-87,803,-172),(-108,791,-158),(-111,801,-149)]]
    for i,path in enumerate(paths):
        P,N,uv,_ = curl(np.array(path)*.001,.031,.019,normals=(0,.2,-1),
                        strip=i,strips=4,steps=16,sides=4,root=.66,belly=.42,point=1.6)
        F.add("cascade","dyn:hair"+str(i%2),"Hair",P,N,uv,np.full_like(P,.90),
              share=np.clip((1.01-P[...,1])/.115,0,1),ao=.28)
