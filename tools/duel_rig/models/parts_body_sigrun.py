"""Sigrun's split surcoat, fitted trousers, plated boots and spear grips."""
import numpy as np
from parts import TAG, v3, unit, facing


def coat(F, s):
    rows = []
    for y, w, front, rear in [(670,54,44,45), (606,76,56,62), (577,91,68,74),
                              (546,102,75,81), (506,111,76,75), (480,116,74,68)]:
        a = np.radians(np.linspace(26,181,15))
        x,z = np.sin(a), np.cos(a)
        rows.append(np.stack([s*w*np.sign(x)*abs(x)**.83, y+0*x,
                              np.where(z>0, front, rear)*np.sign(z)*abs(z)**.70], -1))
    F.plate("coat", "tasset", np.array(rows)*.001, "Purple", (0,.55,0), .004,
            trim=("Purple","b",.006,.002), side=TAG[s], back=True)


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b,*dip in rows:
            y = h - (dip[0]*abs(x)**4 if dip else 0)
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "vamp":
            # Round the toe across its width as well as along the instep.
            G[3:7,:,1] -= .006*np.abs(x)**2
        if name in ("vamp", "welt"):
            # Curve the sole up from the ball of the foot to the heel.
            rise = np.clip((.043-G[:,:,2])/.045, 0, 1)
            G[:,:,1] += .014*rise*rise*(3-2*rise)*np.clip((.045-G[:,:,1])/.026,0,1)
        if name == "breeches":
            G[8:11,:,1] += .004*np.sin(2*a+.6)
            for j in range(11,len(G)):
                G[j,:,1] += .005*np.sin(2*a+.8*j)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .145*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Purple",[
        (573,44,32,32,-39),(546,48,35,29,-38),(524,55,39,30,-40),(506,59,43,42,-46),
        (484,62,46,55,-46),(450,66,45,58,-41),(406,72,39,53,-29),
        (380,76,35,48,-24),(365,78,36,49,-26),(352,79,35,47,-27),
        (342,80,34,41,-28),(331,82,35,38,-34),(322,82,36,35,-39),(310,84,38,34,-46),(300,85,39,33,-51),
        (281,86,39,30,-56),(253,88,37,26,-54),(211,91,31,20,-46),
        (175,94,27,16,-40),(142,97,26,16,-39)])
    loft("boot_shaft","boot","Steel",[
        (158,96,31,22,-45),(124,98,29,20,-42),(96,100,30,22,-43),(81,100,31,30,-45)])
    loft("turnover","shin","Steel",[
        (157,95,25,14,-39),(164,95,37,27,-53),(159,95,40,30,-55),
        (117,98,37,28,-52),(114,98,34,24,-48),(116,98,27,18,-41)])
    loft("gaiter","boot","Silver",[
        (93,100,29,25,-43),(89,100,34,31,-47),(80,100,34,35,-48,3),
        (78,100,30,30,-44,3)])
    loft("vamp","boot","Steel",[
        (96,100,27,20,-41),(81,100,30,31,-44),(66,100,30,39,-47),
        (53,100,31,53,-48),(44,100,32,71,-48),(38,100,33,81,-48),
        (25,100,33,85,-47),(17,100,33,85,-46)],20,.91)
    loft("welt","foot","Sole",[
        (18,100,33,85,-48),(15,100,34,87,-49),(9,100,34,87,-49)],20,.90,True)
    for name,f,b,w,h in [("heel",-5,-49,27,26),("tread",87,16,33,13)]:
        loft(name,"foot","Sole",[(h,100,w,f,b),(3,100,w,f,b),
                                      (0,100,w-2,f-2,b+2)],16,.86,True)


def gauntlet(F, s):
    from parts import closed_fist, field_mesh
    _, centre, fa = F.forearm_frame(s)[:3]
    local = F.bones["weapon"][1] * [-s,1,1]
    wrist = unit((-fa @ local)*[.6,.45,1])*.052
    scale = .76
    def surface(p):
        q = (p-centre)@local
        r = q/scale
        # Wider finger spacing and deeper flexion creases at the knuckles.
        r[...,1] /= 1.08
        field, groove = closed_fist(r,wrist,.014/scale,False)
        dist = np.min(abs(r[...,1,None]-np.array([-.0195,-.001,.0178])),axis=-1)
        crease = np.clip(1-dist/.004,0,1)*np.clip((r[...,2]+.012)/.025,0,1)
        field = scale*field + .0026*crease
        field = np.maximum(field,.0139-np.hypot(q[...,0],q[...,2]))
        return field, np.maximum(groove,crease)
    P,N = field_mesh(lambda p: surface(p)[0],centre-.067,centre+.067,.0016,820)
    P = clear_grip(P, centre, local)
    tint = 1-surface(P)[1][...,None]*np.array([.80,.84,.86])
    F.add("fist","hand","Steel",P,N,col=tint,side=TAG[s],ao=.9)


def clear_grip(P, centre, local):
    """Keep the chords of the simplified finger mesh outside the 14 mm shaft."""
    vertices,ix=np.unique(P.reshape(-1,3),axis=0,return_inverse=True)
    q=(vertices-centre)@local
    edge=ix.reshape(-1,3)
    i,j=edge.ravel(),np.roll(edge,-1,axis=1).ravel()
    for _ in range(2):
        r=q[:,::2]
        a=r[i]
        d=r[j]-a
        t=np.clip(-(a*d).sum(1)/((d*d).sum(1)+1e-14),0,1)
        dist=np.linalg.norm(a+d*t[:,None],axis=1)
        factor=np.ones(len(q))
        for ids in (i,j):
            np.maximum.at(factor,ids,.01404 / np.maximum(dist, 1e-8))
        r*=factor[:,None]
    return (centre+q@local.T)[ix].reshape(P.shape)
