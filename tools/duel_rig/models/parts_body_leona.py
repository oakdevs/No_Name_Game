"""Leona's fitted coat, breeches and boots. Section dimensions in millimetres."""
import numpy as np
from parts import half_round, sweep, TAG, v3, unit, facing, at, dome, surface_normals
from parts_finery import buckle


def skirt(F,s):
    # Each half follows its thigh. The centre opening lies between stud columns.
    for panel in (True, False):
        a=np.radians(np.linspace(0,47,7) if panel else np.linspace(44,180,13))
        x,z=np.sin(a),np.cos(a)
        rows=[]
        for h,w,f,b,drop in [(675,64,58,53,0),(660,68,62,58,1),(642,75,68,62,3),
                             (626,81,75,65,6),(611,87,82,68,10),(598,91,91,69,15)]:
            y=h-(drop if panel else 0)
            rows.append(np.stack([s*w*x**.91, y+0*x,
                                  np.where(z>0,f*.92,b*.94)*np.sign(z)*abs(z)**.78+(4 if panel else 0)],-1))
        G=np.array(rows)*.001
        F.plate("panel" if panel else "coat","tasset",G,"Green",(0,.55,0),.003,
                trim=("Gold","br" if panel else "b",.008,.003),side=TAG[s],back=True)
        if panel:
            N=surface_normals(G,(0,.55,0))
            for v in (.16,.47,.76):
                for u in ((.015,.52) if s==1 else (.52,)):
                    F.add("stud","tasset","Gold",*dome(at(G,u,v),at(N,u,v),.0065,.005,7,2),side=TAG[s])


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b in rows:
            if name in ("vamp","welt","heel","tread"):
                w *= .69
                f *= .78
            if name == "breeches":
                w *= .92
                f,b = .91*f,.91*b
            y = h
            if name == "vamp":
                y = h + max(0,1-abs(h-70)/39)*(3-9*z-4*x*x)
            if name in ("welt","tread","heel"):
                length = (f+b+(f-b)*z)/2
                arch = 11*np.exp(-((length-2)/38)**2)
                y = h + min(1,h/10)*arch + 6*np.maximum(0,(length-78)/32)**2
                if name == "tread":
                    y += 7*np.maximum(0,(63-length)/24)**2
                if name == "heel":
                    y += 3*np.maximum(0,(length+13)/17)**2
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "breeches":
            # Diagonal pinch folds end before the inside of the bent knee.
            for j,depth in [(6,1),(7,4),(8,-1),(9,3),(10,-1),(11,4),(12,0),(18,3),(19,-1),(20,4)]:
                side = np.sin(a)
                fold = np.maximum(0, .5+.5*np.cos(2*a+.65*j))**2
                G[j,:,0] += .001*s*depth*side*(.55+fold)
                G[j,:,1] += .006*side*np.cos(j*1.1)
                G[j,:,2] += .001*depth*np.maximum(0,np.cos(a))*(.42+.7*fold)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .235*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        if name == "breeches":
            from parts import grid_tris, corner_normals
            # Shade the valleys locally, tapering away behind the knee.
            tone = np.ones(G.shape[:2])
            for j in (8,10,19):
                tone[j] -= .43*(.55+.45*np.cos(a))
            tri = grid_tris(G,flip=s>0,wrap_u=True)
            color = grid_tris(np.repeat(tone[...,None],3,axis=2),flip=s>0,wrap_u=True)
            F.add(name,region,mat,tri,corner_normals(tri,62),col=color,side=tag)
        else:
            F.tube(name,region,mat,G,48,side=tag)
        if name == "vamp":
            # Trace the cut across triangle edges, including the diagonals.
            # The seam bows toward the laces at the welt.
            from parts import grid_tris
            tri = grid_tris(G,wrap_u=True)
            def cut(q):
                z = (q[...,2]+.012)*np.cos(.235)+(s*q[...,0]-.100)*np.sin(.235)-.012
                return z-.060-8*(q[...,1]-.024)**2
            d = cut(tri)
            i,j = np.where((d<=0)!=(np.roll(d,-1,axis=1)<=0))
            k = (j+1)%3
            points = tri[i,j]+(tri[i,k]-tri[i,j])*(d[i,j]/(d[i,j]-d[i,k]))[:,None]
            points = np.unique(points.round(7),axis=0)
            offset = points-v3(.117*s,.024,.059)
            order = np.argsort(np.arctan2(offset[:,0],offset[:,1]))
            seam = points[order]
            # Adjacent cuts near a shared vertex can be closer than the
            # seam radius. Collapse these before sweeping the rounded piping.
            groups = np.split(seam,np.flatnonzero(np.linalg.norm(np.diff(seam,axis=0),axis=1)>.001)+1)
            seam = np.array([group.mean(0) for group in groups])
            outward = unit(seam-v3(.117*s,.024,.059))
            F.add("toe_seam","boot","Leather",*sweep(seam,half_round(.0018,.0012,3),outward),side=tag)
        if close or name == "breeches":
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Breeches",[
        (634,34,36,38,-35),(572,44,47,52,-50),(524,49,50,56,-54),(506,56,49,63,-52),
        (484,62,49,65,-49),(450,66,46,62,-42),(406,72,39,53,-29),
        (382,75,36,48,-23),(371,77,35,47,-22),(358,78,34,45,-22),
        (345,80,34,42,-25),(334,81,35,39,-31),(320,83,37,36,-40),(308,84,39,34,-46),(300,85,39,32,-49),
        (281,86,36,29,-53),(257,88,37,29,-55),(226,90,32,23,-52),(198,92,27,19,-45),
        (186,93,29,21,-46),(177,94,26,18,-42),(155,96,26,17,-42)])
    loft("shaft","boot","Boot",[
        (170,94,29,20,-44),(143,96,26,17,-42),(122,98,24,15,-39),
        (106,100,22,15,-38)])
    loft("turnover","shin","Boot",[
        (164,95,21,11,-36),(172,94,32,23,-48),(169,94,34,25,-50),
        (137,97,33,24,-48),(134,97,29,20,-45)])
    loft("strap","boot","Leather",[
        (137,97,25,16,-41),(136,97,29,21,-44),(114,99,28,20,-43),(113,99,24,15,-39)])
    n=unit(v3(.18*s,0,1))
    buckle(F,v3(.105*s,.125,.024),n,v3(0,1,0),(.014,.014),wire=.005,region="boot",side=tag)
    loft("vamp","boot","Boot",[
        (115,100,33,22,-40),(98,100,35,29,-41),(86,100,39,51,-46),
        (74,100,43,71,-49),(66,100,46,92,-50),(63,100,49,111,-50),
        (57,100,51,125,-50),(44,100,52,132,-49),
        (19,100,52,131,-48)],20,1.)
    loft("welt","foot","Sole",[
        (21,100,53,132,-49),(18,100,55,136,-52),(10,100,55,136,-52)],18,.85,True)
    for name,f,b,w in [("heel",4,-52,42),("tread",136,39,54)]:
        loft(name,"foot","Sole",[(12,100,w,f,b),(3,100,w,f,b),
                                      (0,100,w-2,f-2,b+2)],16,.79,True)


def sword_glove(F,s):
    """Cut the clearance for the wrapped hilt after blending thumb and fingers."""
    from parts import closed_fist, field_mesh
    _,centre,axis = F.forearm_frame(s)[:3]
    frame = F.bones["weapon"][1] * [-s,1,1]
    wrist = unit((-axis @ frame)*[.6,.45,1])*.052
    scale = .79
    def surface(points):
        q = (points-centre) @ frame
        field, groove = closed_fist(q/scale,wrist,.0148/scale,False)
        clearance = .0146-np.hypot(q[...,0],q[...,2])
        return np.maximum(field*scale,clearance), groove
    P,N = field_mesh(lambda p: surface(p)[0],centre-.067,centre+.067,.00165,990)
    tint = 1-surface(P)[1][...,None]*np.array([.70,.75,.79])
    F.add("fist","hand","Glove",P,N,col=tint,side=TAG[s],ao=.9)

def lion_field(F, G):
    """UV-map the outside of the cape so the pointed field shares every fold and weight."""
    from PIL import Image, ImageDraw
    target = F.picture("leona_lion.png")
    crest = Image.open(target).convert("RGB")
    # Texture coordinates in millimetres, looking from behind.
    field = Image.new("RGB", (960, 1680), "#5a2c1c")
    field.paste(crest.resize((531,618),Image.Resampling.LANCZOS), (219,297))
    outline = [(758,55),(724,68),(663,77),(612,77),(573,70),
               (550,60),(516,35),(490,13),(468,0)]
    mask = Image.new("L", field.size)
    ImageDraw.Draw(mask).polygon([(480+s*w*3,3*(840-y)) for s in (1,-1)
                                  for y,w in outline[::s]],fill=255)
    Image.composite(field,Image.new("RGB",field.size,"#f29a0c"),mask).save(target)

    if F.only and not "cape".startswith(F.only):
        return
    cape = F.M.parts.pop()
    # sheet emits the outer grid before the lining and rolled edge.
    count = 2*(len(G)-1)*(G.shape[1]-1)
    for mat,sel in (("Lion",slice(count)),("Cloak",slice(count,None))):
        P = cape["P"][sel]
        uv = np.stack([(.16-P[...,0])/.32,(.84-P[...,1])/.56],-1) if mat=="Lion" else None
        F.add("cape","cape",mat,P,cape["N"][sel],uv,cape["col"][sel],share=cape["share"][sel])
