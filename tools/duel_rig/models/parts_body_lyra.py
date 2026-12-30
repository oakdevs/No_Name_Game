"""Lyra's split coat, breeches and walking boots. Sections are in millimetres."""
import numpy as np
from parts import TAG, v3, unit, facing, at
from parts_finery import buckle


def sleeve(F, s):
    """Linen gathered just above the bracer, inset at the armhole."""
    tag = TAG[s]
    a = np.arange(16)*np.pi/8
    G = []
    for h, x, z, r, fold in [
            (794, 82, -9, 12, 0), (777, 92, -11, 17, 0),
            (751, 105, -16, 21, 0), (721, 119, -22, 26, 0),
            (708, 127, -23, 28, 2), (699, 131, -24, 26, 3),
            (688, 136, -25, 32, 4), (676, 142, -26, 31, 2),
            (666, 147, -26, 35, 1), (652, 153, -24, 32, 0),
            (637, 159, -22, 25, 0), (612, 169, -16, 20, 0)]:
        G.append(np.stack([s*(x+r*np.sin(a)), h+.38*r*np.sin(a)+fold*np.sin(2*a+.6),
                           z+r*np.cos(a)],-1))
    G = np.array(G)*.001
    # Ease out the fabric over the deltoid where the mantle lifts.
    G[:,:,0] += s*.003*np.clip(1-abs(G[:,:,1]-.742)/.055,0,1)
    F.tube("sleeve","sleeve","Shirt",G,65,side=tag)


def coat(F, s):
    a = np.linspace(0, .43, 6)
    lining = []
    for v in np.linspace(0, 1, 5):
        width = .061+.039*v
        depth = .061+.015*v
        lining.append(np.stack([s*width*np.sin(a), .626-.109*v+0*a,
                                depth*np.cos(a)-.002*v*np.cos(10*a)], -1))
    F.plate("shirt", "tasset", np.array(lining), "Trousers", (0,.56,0),
            .003, side=TAG[s], back=True)

    # Split all the way up to the belt. Each tail travels with its own thigh.
    rows = []
    for y, w, front, rear, slit, rise in [
            (622, 66, 63, 57, 6, 0), (600, 81, 69, 66, 9, 0),
            (568, 106, 77, 82, 12, 4), (533, 117, 85, 80, 15, 14),
            (502, 123, 93, 77, 18, 27)]:
        a = np.radians(np.linspace(slit, 178, 14))
        x, z = np.sin(a), np.cos(a)
        rows.append(np.stack([s*w*x**.80, y+rise*x*x,
                              np.where(z>0, front, rear)*np.sign(z)*abs(z)**.73], -1))
    G = np.array(rows)*.001
    F.plate("coat", "tasset", G, "Tunic", (0,.56,0), .004,
            trim=("Lining","lb",.009,.003), side=TAG[s], back=True)
    pocket = np.array([[at(G,u,v) for u in np.linspace(.16,.40,5)] for v in (.23,.49,.76)])
    pocket += unit(pocket*[1,0,1])*.004
    F.plate("pocket","tasset",pocket,"Tunic",(0,.56,0),.003,
            trim=("Tan","b",.004,.002),side=TAG[s])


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
        if name == "turnover":
            # V opening over the front of the shin.
            G[-2:,0,1] += .051
        if name == "breeches":
            G[8:11,:,1] += .004*np.sin(2*a+.6)
            for j in range(11,len(G)):
                G[j,:,1] += .005*np.sin(2*a+.8*j)
        if name == "vamp":
            # Domed toe box blending into the instep.
            G[2:7,:,1] += .012*(1-x*x)[None,:]*np.maximum(z,0)[None,:]
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .31*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        trims = [(-1,"Tan",.005,.002)] if name in ("turnover","gaiter") else []
        F.tube(name,region,mat,G,48,side=tag,trims=trims)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Trousers",[
        (573,44,32,32,-39),(546,48,39,42,-42),(524,55,42,48,-45),(506,59,46,54,-46),
        (484,62,49,64,-47),(450,66,46,62,-42),(406,72,39,53,-29),
        (380,76,35,48,-24),(365,78,36,49,-28),(352,79,35,46,-29),
        (342,80,34,40,-29),(331,82,39,40,-40),(322,82,36,33,-39),(310,84,42,38,-50),(300,85,40,34,-48),
        (281,86,36,29,-53),(260,87,34,27,-51)])
    loft("shaft","boot","Boot",[
        (288,86,39,34,-56),(250,88,39,33,-58),(218,91,37,30,-54),
        (180,94,34,28,-50),(139,97,35,29,-50),(103,100,35,27,-49),
        (83,100,33,30,-47)])
    loft("turnover","shin","Boot",[
        (285,86,34,27,-50),(298,85,44,39,-60),(291,85,46,42,-63),
        (236,89,57,48,-69,5),(237,89,49,40,-62,5)])
    loft("calf_band","shin","Leather",[
        (211,92,35,27,-50),(210,92,39,32,-56),(184,94,37,30,-53),(183,94,32,25,-48)])
    n=unit(v3(.55*s,0,1))
    buckle(F,v3(.113*s,.197,.026),n,v3(0,1,0),(.015,.017),wire=.006,region="shin",side=tag)
    loft("gaiter","boot","Boot",[
        (135,97,30,22,-44),(130,98,36,30,-51),(112,99,40,44,-54,25),
        (110,99,35,39,-49,25)])
    loft("vamp","boot","Boot",[
        (116,100,30,23,-44),(94,100,34,33,-48),(80,100,41,58,-51),
        (78,100,44,79,-52),(76,100,49,103,-52),(71,100,52,119,-52),
        (62,100,54,128,-52),(49,100,55,133,-51),
        (28,100,54,132,-50)],20,.87)
    loft("welt","foot","Leather",[
        (35,100,54,131,-51),(32,100,57,136,-54),(18,100,57,136,-54)],18,.85,True)
    for name,f,b,w in [("heel",5,-54,42),("tread",136,30,56)]:
        loft(name,"foot","Leather",[(20,100,w,f,b),(3,100,w,f,b),
                                      (0,100,w-2,f-2,b+2)],16,.79,True)


def glove_hand(F,s):
    from parts import closed_fist, field_mesh
    _, centre, fa = F.forearm_frame(s)[:3]
    held = s == 1
    if held:
        centre, frame = F.bones["weapon"]
        local = frame * [-1,1,1]
        # Roll the knuckles into view around the unchanged grip axis.
        c, t = np.cos(.40), np.sin(.40)
        local = local @ np.array([[c,0,-t],[0,1,0],[t,0,c]])
    else:
        y = unit(v3(0,.15,1)-fa*(v3(0,.15,1)@fa))
        x = np.cross(y,fa)
        local = np.stack([x*.6+y*.8,y*.6-x*.8,fa],1)
    wrist = unit((-fa @ local)*[.6,.45,1])*.052
    scale = .84
    def surface(p):
        q = (p-centre)@local
        r = q/scale
        # Wider finger spacing and deeper flexion creases at the knuckles.
        r[...,1] /= 1.08
        field, groove = closed_fist(r,wrist,.014/scale,not held)
        dist = np.min(abs(r[...,1,None]-np.array([-.0195,-.001,.0178])),axis=-1)
        crease = np.clip(1-dist/.004,0,1)*np.clip((r[...,2]+.012)/.025,0,1)
        field = scale*field + .0035*crease
        if held:
            field = np.maximum(field,.0139-np.hypot(q[...,0],q[...,2]))
        return field, np.maximum(groove,crease)
    P,N = field_mesh(lambda p: surface(p)[0],centre-.067,centre+.067,.0016,1150 if held else 942)
    tint = 1-surface(P)[1][...,None]*np.array([.80,.84,.86])
    F.add("fist","hand","Leather",P,N,col=tint,side=TAG[s],ao=.9)
