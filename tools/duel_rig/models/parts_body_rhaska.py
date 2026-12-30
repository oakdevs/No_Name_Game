"""Rhaska's trousers and boots. Sections in millimetres."""
import numpy as np
from parts import TAG, v3, facing


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for y,c,w,f,b in rows:
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name in ("vamp", "welt", "heel", "tread"):
            G[...,0] = s*.122 + (G[...,0]-s*.122)*.67
            G[...,2] = -.012 + (G[...,2]+.012)*.77
            # Rock the toe and lift the waist of the sole into the instep.
            u = G[...,2]+.012
            arch = np.exp(-((u-.023)/.026)**2)
            G[...,1] *= .84 if name=="vamp" else .72
            if name in ("welt", "vamp"):
                G[...,1] += .018*arch*np.clip((.062-G[...,1])/.032,0,1)
            if name in ("welt","vamp","tread"):
                G[...,1] += .007*np.clip((u-.068)/.055,0,1)**2
            if name == "tread":
                G[0,:,1] -= .012*np.clip((u[0]-.042)/.043,0,1)
            if name == "vamp":
                G[-1,:,1] -= .004
                G[...,1] -= .003*np.clip((u-.060)/.035,0,1)
        if name == "band" and h < 120:
            G[...,1] -= (.004 if h>100 else .012)*z
        if name == "breeches":
            G[4:8,:,1] += .003*np.sin(2*a+.6)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.122
            dz = G[:,:,2]+.012
            angle = .405*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.122+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        G[...,0] += s*np.interp(G[...,1], [.105,.30,.407], [.029,.007,.001])
        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Cloth",[
        (407,86,23,32,-19),(390,88,27,37,-24),(372,91,29,42,-23),
        (339,96,29,46,-20),(317,98,30,47,-21),(300,100,30,40,-25),
        (285,102,30,35,-34),(264,105,32,31,-43),(237,108,34,28,-49),
        (213,111,32,25,-50),(182,116,27,20,-44),(160,117,24,17,-39)],12)
    loft("shaft","boot","Boot",[
        (186,115,31,25,-49),(161,117,29,22,-46),(126,120,23,14,-38),
        (104,122,26,19,-42),(84,122,32,30,-47)],14)
    for h,c,w,f,b in [(182,115,34,28,-52),(159,117,32,25,-49),
                      (108,122,30,23,-47),(85,122,34,44,-49)]:
        loft("band","boot","Gold",[
            (h+7,c,w-6,f-6,b+6),(h+5,c,w,f,b),
            (h-5,c,w,f,b),(h-7,c,w-6,f-6,b+6)],12)

    loft("vamp","boot","Boot",[
        (112,122,26,18,-41),(94,122,34,33,-48),(80,122,41,58,-51),
        (71,122,44,73,-52),(64,122,48,92,-52),(59,122,50,112,-52),
        (51,122,51,123,-52),(40,122,53,130,-51),
        (27,122,54,132,-50)],16,.87)
    loft("welt","foot","Sole",[
        (31,122,54,131,-51),(25,122,57,135,-54),(12,122,57,135,-54)],16,.85,True)
    for name,f,b,w in [("heel",0,-54,42),("tread",134,54,54)]:
        loft(name,"foot","Sole",[(29,122,w-5,f-5,b+4),(12,122,w,f,b),(3,122,w,f-1,b),
                                      (0,122,w-2,f-2,b+2)],16,.79,True)


def grip(F, s):
    """Both gloves close around the same pole, including the support hand."""
    from parts import closed_fist, field_mesh, unit
    _, centre, forearm = F.forearm_frame(s)[:3]
    frame = F.bones["weapon"][1]
    y, z = frame[:, 1], frame[:, 2]
    local = np.stack([-s*np.cross(y, z), y, z], 1)
    wrist = unit((-forearm @ local)*[.6,.45,1])*.052
    size = .71

    def surface(p):
        q = (p-centre) @ local
        field, groove = closed_fist(q/size, wrist, .014/size, False)
        # Reopen the bore after blending the thumb and fingers.
        return np.maximum(size*field, .0141-np.hypot(q[...,0],q[...,2])), groove

    P, N = field_mesh(lambda p: surface(p)[0], centre-.066, centre+.066, .0016, 975)
    tint = 1-surface(P)[1][...,None]*np.array([.48,.58,.54])
    F.add("fist","hand","Glove",P,N,col=tint,side=TAG[s],ao=.9)


def sleeve(F, s):
    """Set the sleeve into the cuirass, tapering beneath both shoulder plates."""
    a = np.arange(12)*np.pi/6
    rows = []
    # Centre, radius, slope across the arm and gathering near the elbow.
    for x,y,z,r,slope,fold in [
            (54,799,-4,18,1.0,0), (78,803,-4,19,.65,0),
            (94,799,-4,13,.48,0), (99,779,-7,12,.46,0),
            (108,757,-11,14,.45,0), (124,736,-15,16,.46,0),
            (137,715,-19,19,.45,0), (150,700,-22,22,.44,1),
            (157,692,-23,21,.44,2), (163,686,-24,23,.44,2),
            (169,678,-25,22,.44,1), (176,670,-26,24,.44,1),
            (193,648,-27,23,.44,0), (202,629,-23,21,.44,0),
            (216,603,-18,18,.44,0)]:
        u = r*np.sin(a)
        rows.append(np.stack([s*(x+u), y+slope*u+fold*np.sin(2*a+.7), z+r*np.cos(a)], -1))
    F.tube("sleeve", "sleeve", "Cloth", np.array(rows)*.001, 64, side=TAG[s])
