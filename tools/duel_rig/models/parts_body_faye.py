"""Faye's tiered tunic, breeches, boots and gloves. Sections in millimetres."""
import numpy as np
from parts import TAG, v3, unit, facing


def coat(F, s):
    # Split under the tabard so each side can follow its own thigh.
    levels = [
                (632,65,60,51,6,0), (605,76,67,63,8,0),
                (571,97,74,76,11,1), (537,111,80,81,14,5),
                (483,124,85,79,14,34), (425,134,91,77,16,38)]
    # Tuck the second tier under the first, continuing the hip curve.
    lower = [(520,113,78,74,15,9), (505,119,80,74,16,11), levels[-1]]
    for name, profile in [("coat_top", levels[:-1]), ("coat", lower)]:
        rows = []
        for h,w,f,b,slit,rise in profile:
            a = np.radians(np.linspace(slit,180,14))
            x,z = np.sin(a), np.cos(a)
            extra = 2 if name == "coat_top" else 0
            rows.append(np.stack([s*(w+extra)*x**.81, h+rise*x**2+19*np.minimum(z,0)**2*(rise>25),
                                  (np.where(z>0,f,b)+extra)*np.sign(z)*abs(z)**.76],-1))
        F.plate(name,"tasset",np.array(rows)*.001,
                "Teal",(0,.56,0),.003,trim=("Gold","b",.015,.0035),side=TAG[s],back=True)


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b,*dip in rows:
            y = h - (dip[0]*x**2 if dip else 0)
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "breeches":
            G[8:11,:,1] += .002*np.sin(2*a+.6)
            for j in range(11,len(G)):
                G[j,:,1] += .002*np.sin(2*a+.8*j)
        G[:,:,0] += s*np.interp(G[:,:,1],[.10,.36,.54],[.017,.008,0])
        if name == "vamp":
            # Dome the leather across the toe and ease it into the instep.
            G[:,:,1] -= np.array([0,0,5,10,13,12,8,3,0])[:,None]*.001*x**2
        if name in ("welt","tread"):
            # The underside rises from the ball to the heel breast.
            lift = np.clip((.089-G[:,:,2])/.078,0,1)
            G[:,:,1] += .012*lift*np.clip((.039-G[:,:,1])/.022,0,1)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.136
            dz = G[:,:,2]+.012
            angle = .313*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.136+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        trims = [(0,"Gold",.012,.004),(-1,"Gold",.014,.005)] if name=="cuff" else []
        F.tube(name,region,mat,G,48,side=tag,trims=trims)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

        return G

    loft("breeches","leg","Trousers",[
        (573,44,32,32,-39),(546,48,39,42,-42),(524,55,42,48,-45),(506,59,46,54,-46),
        (484,62,49,65,-49),(450,66,47,63,-44),(406,72,43,60,-36),
        (380,76,38,53,-28),(365,78,36,51,-27),(352,79,34,46,-28),
        (342,81,33,42,-29),(331,84,35,41,-36),(322,86,38,40,-43),(310,88,41,38,-50),(300,90,42,36,-55),
        (281,92,41,32,-57),(272,93,39,30,-56)])
    loft("shaft","boot","Boot",[
        (288,92,43,38,-61),(250,96,46,37,-67),(218,101,44,34,-66),
        (180,107,38,30,-58),(139,113,36,29,-53),(103,119,39,32,-54),
        (83,119,37,34,-52)])
    cuff = loft("cuff","shin","Teal",[
        (296,91,47,42,-65),(276,93,49,43,-69),
        (242,97,54,46,-73),(224,100,58,50,-76,21)])
    # Turn the top edge inward to meet the trousers.
    rim = cuff[0]
    centre = rim.mean(0)
    F.tube("cuff_return","shin","Teal",[rim,centre+.74*(rim-centre)-v3(0,.006,0)],50,side=tag)
    loft("gaiter","boot","Boot",[
        (148,112,33,25,-48),(142,113,39,34,-56),(112,117,45,51,-60,19),
        (104,117,40,39,-54,19)])
    vamp = loft("vamp","boot","Boot",[
        (127,116,34,27,-49),(118,119,41,49,-58),(108,119,43,66,-61),
        (99,119,47,90,-62),(89,119,52,116,-62),(78,119,57,140,-62),
        (62,119,60,152,-62),(45,119,62,158,-61),
        (29,119,62,158,-60)],20,.87)
    toe = vamp[3:6,[-3,-2,-1,0,1,2,3]].copy()
    toe[0, :, 2] += np.array([.022,.013,.005,0,.005,.013,.022])
    toe[2, :, 2] -= np.array([.013,.009,.002,0,.002,.009,.013])
    toe[:,:,1] += .0025
    F.plate("toe_plate","foot",toe,"Gold",(s*.1,.01,.08),.003,side=tag)
    loft("welt","foot","Leather",[
        (39,119,62,157,-61),(35,119,65,162,-64),(17,119,65,162,-64)],18,.85,True)
    for name,f,b,w in [("heel",13,-64,52),("tread",162,2,64)]:
        loft(name,"foot","Leather",[(29 if name=="heel" else 20,119,w,f,b),(3,119,w,f,b),
                                      (0,119,w-2,f-2,b+2)],16,.79,True)


def glove_hand(F,s):
    from parts import closed_fist, field_mesh
    _, centre, fa = F.forearm_frame(s)[:3]
    held = s == 1
    if held:
        centre, frame = F.bones["weapon"]
        local = frame * [-1,1,1]
    else:
        y = unit(v3(0,.15,1)-fa*(v3(0,.15,1)@fa))
        x = np.cross(y,fa)
        local = np.stack([x*.84-y*.543,y*.84+x*.543,fa],1)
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
        field = scale*field + .0026*crease
        if held:
            field = np.maximum(field,.0164-np.hypot(q[...,0],q[...,2]))
        return field, np.maximum(groove,crease)
    P,N = field_mesh(lambda p: surface(p)[0],centre-.067,centre+.067,.0016,1080 if held else 880)
    if held:
        # Preserve the bore after decimation, including across long facets.
        q = (P-centre) @ local
        r = np.hypot(q[...,0], q[...,2])
        q[..., [0,2]] *= np.maximum(1,.0175/np.maximum(r,.0001))[...,None]
        P = centre + q @ local.T
    tint = 1-surface(P)[1][...,None]*np.array([.80,.84,.86])
    F.add("fist","hand","Boot",P,N,col=tint,side=TAG[s],ao=.9)
