"""Tailoring and footwear for the raider. Ring sections below are in mm."""
import numpy as np
from parts import TAG


def legs(F, s):
    t = TAG[s]

    def rings(rows, n, exponent=1):
        a = np.arange(n) * (2*np.pi/n)
        u, v = np.sin(a), np.cos(a)
        def curve(x):
            return np.sign(x)*abs(x)**exponent
        return np.array([np.stack([s*x + w*curve(u), y + tilt*u*s + rake*v,
                                   z + d*curve(v)], -1)
                         for y,x,z,w,d,tilt,rake in rows])*.001

    # Broad thigh, small patella, bias folds at the back and over the puttee.
    F.tube("breeches","leg","Trousers",rings([
        (471,64,-22,30,26,0,0),(439,68,-18,46,43,0,0),
        (395,74,-4,49,53,0,0),(347,81,10,45,50,2,-2),
        (330,84,19,43,48,4,-5),(317,86,20,47,51,4,-7),
        (301,88,18,45,49,1,-5),(288,89,15,41,43,-2,1),
        (280,90,8,44,49,-5,6),(266,91,0,52,57,-6,9),(255,92,-3,54,58,-5,7),
        (245,93,-4,51,53,-3,5),(238,94,-6,44,44,0,0),
        (218,95,-9,40,39,0,0)],16),side=t)
    wrap=[]
    for y,r,k in [(234,40,0),(239,52,0),(236,57,0),(229,58,0),
                  (219,57,1),(216,54,1),(212,59,1),(199,59,1),
                  (196,56,1),(192,60,1),(179,61,0),(174,58,0),(174,43,0)]:
        wrap.append((y+.20*(239-y),96,(y-235)*.19-7,r,r+2,-5+7*k,-2-3*k))
    F.tube("puttee","shin","Beige",rings(wrap,16),side=t)
    # Rounded quarters pivot inside the shaft, keeping the vamp on the tread.
    def shoe(rows,n=20):
        return rings([(y,100,z,w,d,0,rake) for y,z,w,d,rake in rows],n,.90)
    upper=shoe([
        (24,24,66,119,0),(40,24,67,120,0),(53,23,67,118,0),
        (66,21,66,113,0),(79,17,64,105,0),(89,11,62,95,-1),
        (94,2,61,82,-3),(100,-10,59,68,-4),(111,-18,56,57,-3),
        (125,-22,51,50,0),(138,-22,39,39,0),(147,-22,21,21,0),
        (150,-22,1,1,0)])
    F.tube("upper","foot","Boot",upper,78,side=t)
    shaft=shoe([(55,-22,12,12,0),(66,-22,39,39,0),(83,-22,54,54,0),
                (105,-22,58,58,0),(132,-22,54,55,0),(155,-21,50,51,0),
                (205,-15,49,50,0)])
    F.tube("shaft","shin","Boot",shaft,78,side=t)
    a=np.arange(24)*np.pi/12
    strap=[]
    for height,r in [(79,48),(80,62),(84,66),(90,66),(111,58),(115,54),(115,47)]:
        y=height+40*abs(np.cos(a))**1.32-7*np.cos(a)
        strap.append(np.stack([100*s+r*np.sin(a),y,-22+(r+1-4*abs(np.cos(a)))*np.cos(a)],-1)*.001)
    F.tube("saddle","shin","Boot",strap,66,side=t)
    sole=shoe([(0,24,67,122,0),(4,24,70,125,0),(25,24,70,125,0),
               (31,24,69,124,0),(33,24,64,118,0)],24)
    for row,k in zip(sole,[1,1,.32,.22,.22]):
        row[:,1]+=k*np.interp(row[:,2],[-.06,-.034,-.025,.027,.06,.15],[0,0,.017,.002,0,.003])
    F.tube("sole","foot","Boot",sole,42,side=t)
    # Close the tread from side to side to preserve the recessed arch.
    edge = sole[0]
    faces = []
    for i in range(12):
        if i: faces.append([edge[i], edge[-i], edge[i+1]])
        if i<11: faces.append([edge[i+1], edge[-i], edge[-i-1]])
    P = np.array(faces)
    from kit import corner_normals
    F.add("tread","foot","Boot",P,corner_normals(P),side=t)


def coat(F):
    a = np.arange(16)*np.pi/8
    seat = [np.stack([w*np.sin(a),y+0*a,d*np.cos(a)-16],-1)*.001
            for y,w,d in [(523,84,61),(485,100,72),(452,95,63),(433,68,46),(428,2,2)]]
    F.tube("seat","hips","Trousers",seat)
    # The forward leaf rides the thigh. Its bound edge laps over a
    # deeper rear skirt which takes only a fraction of the leg swing.
    for s in (1,-1):
        for front in (False, True):
            a=np.linspace(.34,1.65,9) if front else np.linspace(1.32,np.pi,10)
            G=[]
            for y,w,d,z in [(568,89,78,-9),(536,102,89,-10),(495,115,100,-10),
                            (454,131,114,-5),(411,139,117,-5)]:
                h=(568-y)/157
                if front:
                    w+=8*h
                    cut=12*np.cos(a)+14*(a/1.65)**5
                else:
                    # Ease across the seat, especially over the trailing femur.
                    d+=23*h*h+32*h*np.sin(a)**2
                    w+=10*h*np.cos(a)**2
                    cut=5*np.cos(a)
                G.append(np.stack([s*w*np.sin(a),y+h*h*cut,z+d*np.cos(a)],-1)*.001)
            F.plate("jerkin","tasset" if front else "robe",G,"Leather",(0,.48,0),.006,
                    back=True,trim=("Boot","lbr" if front else "b",.009,.002),side=TAG[s])
    u=np.linspace(-1,1,11)
    low=np.interp(abs(u),[0,.6,.8,1],[.427,.372,.365,.437])
    G=[]
    for a in np.linspace(0,1,8):
        y=.568+(low-.568)*a
        z=np.interp(y,[.36,.425,.50,.568],[.124,.129,.117,.071])
        G.append(np.stack([u*(.034+.007*np.sin(a*2.4)),y,z-.006*u*u+.002*np.cos(6*u+a)],-1))
    F.cloth("front_cloth","dyn:tabard0","Cloth",G,.006,60,(0,.45,0))

def mantle(F):
    # Three crossing folds over the shoulder caps.
    from kit import grid_tris, corner_normals
    a=np.arange(32)*np.pi/16
    x,z=np.sin(a),np.cos(a)
    rows=[]
    for w,d,y,k in [
        (53,54,813,0),(64,65,844,0),(81,81,855,0),(94,94,851,.1),
        (99,99,841,.25),(97,96,831,.4),(91,90,825,.5),
        (109,105,832,.6),(124,112,827,.8),(130,112,817,1),
        (127,106,809,1.1),(116,101,804,1.2),
        (141,114,810,1.35),(152,119,804,1.55),(156,119,794,1.75),
        (151,114,786,1.9),(136,103,785,2),(104,85,797,2),(53,54,813,0)]:
        shift=.33*np.cos(k*3)
        front=np.maximum(np.cos(a-shift),0)**1.6
        back=np.maximum(-z,0)**1.55
        h=y-(47+4*k)*front-(10+35*k)*back+4*x*np.cos(k*2)+5*k*x*x
        rows.append(np.stack([w*x,h,d*z-5],-1)*.001)
    P=grid_tris(np.array(rows),flip=True,wrap_u=True)
    F.add("cowl","chest","Cloth",P,corner_normals(P,65))

    # Trace one half of the hem from the centre round a return fold.
    # Coordinates are lateral excursion, depth, height and lining shade.
    edge=np.array([(0,221,383,1),(36,219,386,1),(60,210,391,.99),
                   (72,190,395,.85),(74,183,398,.64),(67,167,401,.48),
                   (74,161,407,.46),(90,165,420,.69),(102,181,438,.98),
                   (121,201,450,1),(143,203,453,1),(161,189,451,1),
                   (173,161,446,.99),(178,124,435,.95),(172,90,420,.85),
                   (154,70,408,.62),(148,82,409,.48),(144,104,401,.44)])
    x,d,h,tone=np.concatenate([edge[:0:-1]*[-1,1,1,1],edge]).T
    u,v=np.meshgrid(np.linspace(-1,1,len(x)),np.r_[np.linspace(0,.92,8),.973,1])
    k=v**1.28
    X=88*np.sin(1.38*u)*(1-k)+x*k
    D=(101-54*u*u)*(1-v)+d*v+6*np.sin(v*np.pi)-22*abs(u)**5*np.sin(v*np.pi)
    # Clear the flared back leather through the two inward curls.
    X+=np.sign(u)*np.abs(u)**4*17*np.sin(v*np.pi)
    D+=11*np.exp(-((abs(u)-.35)/.21)**2)*np.sin(v*np.pi)
    Y=773+(h-773)*v+4*u*v*v
    # Turn the last centimetre under so the centre has a rounded profile.
    turn=np.clip((v-.92)/.08,0,1)
    D-=31*turn**3*np.clip(1-abs(u)*1.8,0,1)
    Y+=9*turn**3
    G=np.stack([X,Y,-D],-1)*.001
    F.cloth_on_chain("cape","Cloth",G,np.clip(v/.36,0,1),.005,None,
                     tone=1-(1-tone)*v)


def bow_hand(F):
    """Close the left hand about the original bow axis, leaving room for the grip."""
    from surfaces import closed_fist
    from kit import carve, field_mesh, unit

    _, wrist, forearm = F.forearm_frame(1)[:3]
    frame = F.bones["weapon"][1].copy()
    frame[:,0] *= -1
    root = unit((-forearm @ frame)*[.6,.45,1])*.052

    def shape(points):
        local = (points-wrist) @ frame
        flesh, groove = closed_fist(local/1.06,root,.0145)
        grip = np.hypot(local[...,0],local[...,2])-.013
        return carve(flesh*1.06,grip,.002), groove

    P,N = field_mesh(lambda p: shape(p)[0],wrist-.087,wrist+.087,.0023,1120)
    tint = 1-shape(P)[1][...,None]*np.array([.30,.28,.40])
    F.add("fist","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),tint,side="l",ao=.9)


def free_hand(F):
    from kit import unit, chain, field_mesh, join, bone, ball, smoothstep
    _, wr, fa = F.forearm_frame(-1)[:3]
    # Turn the knuckles slightly towards the viewer in front elevation.
    down=unit(np.array([-.17,-1,.08]))
    across=unit(np.cross(down,[.92,0,-.38]))
    frame=np.stack([across,np.cross(across,down),down],1)
    root=-fa @ frame * .043
    fingers=[]
    for x,h,l,r,c in [(32,55,60,11.5,30),(11,59,65,12,33),
                      (-11,57,61,11.5,37),(-32,50,53,10.7,39)]:
        line=np.array([(x*.84,0,h-20),(x,0,h),(x*1.06,c*.13,h+l*.48),
                       (x*1.08,c*.52,h+l*.84),(x*1.06,c,h+l)])*.001
        fingers.append((line,r*.001*np.array([1.2,1.05,.98,.94,.91])))
    thumb=np.array([(19,1,7),(38,13,29),(54,23,51),(55,31,69)])*.001
    def shape(points):
        q=(points-wr)@frame
        palm=ball(q,(0,0,.036),(.044,.022,.041))
        palm=join(palm,bone(q,root,(0,0,.012),.024,.027),.014)
        palm=join(palm,bone(q,(-.027,0,.048),(.027,0,.050),.016,.018),.009)
        palm=join(palm,chain(q,thumb,[.021,.016,.013,.011],.005),.007)
        gaps=np.sort(np.stack([chain(q,*f,.003) for f in fingers],-1),-1)
        groove=np.clip(1-(gaps[...,1]-gaps[...,0])/.006,0,1)*smoothstep(.042,.070,q[...,2])
        return join(palm,gaps[...,0],.005),groove
    P,N=field_mesh(lambda p:shape(p)[0],wr-[.09,.153,.092],wr+[.094,.072,.092],.002,1640)
    color=1-shape(P)[1][...,None]*np.array([.34,.34,.42])
    F.add("open_hand","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),color,side="r",ao=.8)
