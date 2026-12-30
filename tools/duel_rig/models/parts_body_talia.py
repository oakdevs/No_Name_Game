"""Talia's linen coat, gathered sleeves, breeches and studded boots. Sections in mm."""
from parts import TAG, v3, unit, facing, at, dome
import numpy as np


def sleeve(F, s):
    """Linen gathered just above the bracer, inset at the armhole."""
    tag = TAG[s]
    a = np.arange(16)*np.pi/8
    G = []
    for h, x, z, r, fold in [
            (794, 82, -9, 12, 0), (777, 92, -11, 17, 0),
            (751, 105, -16, 21, 0), (721, 119, -22, 26, 0),
            (708, 127, -23, 28, 2), (699, 131, -24, 26, 3),
            (688, 136, -25, 32, 4), (676, 142, -29, 31, 2),
            (666, 147, -30, 35, 1), (652, 153, -28, 32, 0),
            (637, 164, -25, 29, 0), (612, 177, -18, 20, 0)]:
        G.append(np.stack([s*(x+r*np.sin(a)), h+.38*r*np.sin(a)+fold*np.sin(2*a+.6),
                           z+r*np.cos(a)],-1))
    G = np.array(G)*.001
    # Ease out the fabric over the deltoid where the mantle lifts.
    G[:,:,0] += s*.003*np.clip(1-abs(G[:,:,1]-.742)/.055,0,1)
    F.tube("sleeve","sleeve","Cream",G,65,side=tag)
    # Gold binding just below the cowl.
    cuff = np.array([.3*G[2]+.7*G[3], .75*G[3]+.25*G[4]])
    middle = cuff.mean(1,keepdims=True)
    inside = middle + .97*(cuff-middle)
    binding = np.concatenate([inside[:1], middle+1.07*(cuff-middle), inside[1:]])
    F.tube("binding", "sleeve", "Gold", binding, 65, side=tag)


def coat(F,s):
    # The two tails open independently from the waist.
    side=TAG[s]
    G=[]
    for h,w,f,b,gap in [(655,62,61,47,3),(611,78,67,62,4),(571,99,76,76,5),
                         (533,110,82,82,6),(485,119,88,81,7),(427,132,96,86,8),
                         (365,142,103,94,9),(306,155,111,104,9)]:
        a=np.radians(np.linspace(gap,179,17))
        x,z=np.sin(a),np.cos(a)
        # Shallow sweep around the calf, continuous across the side seam.
        rise = (5*x*x + 8*(1-z)/2)*((655-h)/349)**3
        # Cut higher only over the path of the folded shin.
        lift = np.clip((-z-.44)/.30,0,1)
        rise += 48*((655-h)/349)**4 * lift**2*(3-2*lift)
        # Broader return at the rear keeps the low side outside the calf.
        flank = np.clip((655-h)/260,0,1)*np.clip(-z*3,0,1)
        depth = np.where(z>0, f, b)*np.sign(z)*abs(z)**(.76-.31*flank)
        G.append(np.stack([s*w*x**(.82-.28*flank), h+rise, depth], -1))
    G=np.array(G)*.001
    F.plate("coat","tasset",G,"Cream",(0,.5,0),.003,side=side,back=True)
    def panel(name,mat,u,v,off,trim=None):
        P=np.array([[at(G,i,j) for i in u] for j in v])
        n=unit(P*[1,0,1])
        F.plate(name,"tasset",P+n*off,mat,(0,.5,0),.002,side=side,trim=trim)
        return P+n*off,n
    panel("hem","Cloak",np.linspace(.0625,1,16),[.86,.88,.995],.003,("Gold","tb",.012,.004))
    P,n=panel("flap","Cream",np.linspace(.08,.45,8),[.02,.16,.31],.006,("Gold","lbr",.008,.003))
    F.add("button","tasset","Gold",*dome(P[-1,2]+v3(0,.016,.007),n[-1,2],.010,.006,8,2),side=side)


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
        if name in ("cuff","band"):
            G[:,:,1] += .16*G[:,:,2]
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

        trims = [(2, "Leather", .003, .0016)] if name == "vamp" else []
        F.tube(name,region,mat,G,48,side=tag,trims=trims)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Breeches",[
        (573,44,32,32,-39),(546,48,39,42,-42),(524,55,42,48,-45),(506,59,46,54,-46),
        (484,62,49,65,-49),(450,66,46,62,-42),(406,72,39,53,-29),
        (380,76,35,48,-24),(365,78,36,49,-28),(352,79,35,46,-29),
        (342,80,34,40,-29),(331,82,40,43,-40),(322,82,36,33,-39),(310,84,43,42,-51),(300,85,41,39,-52),
        (281,86,48,49,-58),(263,87,44,39,-59),(250,88,33,24,-47)])
    loft("shaft","boot","Boot",[
        (264,87,37,29,-50),(238,89,39,36,-50),(192,93,35,31,-50),
        (144,97,32,26,-47),(105,100,33,26,-47),(83,100,32,29,-46)])
    loft("cuff","shin","Leather",[
        (195,93,33,26,-46),(191,93,45,41,-61),(126,99,49,45,-65),(122,99,33,25,-48)])
    for h,c,w in [(191,93,48),(132,98,52)]:
        loft("band","shin","Gold",[(h+3,c,w-6,w-13,-w-5),(h+1,c,w,w+1,-w-13),
            (h-10,c,w,w+1,-w-13),(h-12,c,w-6,w-13,-w-5)],16)
    for d in (v3(.60*s,0,1),v3(s,0,-.24),v3(-.75*s,0,.8)):
        n=unit(d)
        F.add("stud","shin","Gold",*dome(v3(.096*s,.157+.008*n[2],-.010)+n*.046,n,.010,.008,10,2),side=tag)
    loft("vamp","boot","Boot",[
        (139,100,39,36,-51),(115,100,44,48,-57),(102,100,47,65,-58),
        (95,100,51,83,-58),(91,100,55,104,-58),(86,100,58,120,-58),
        (78,100,61,131,-58),(66,100,62,141,-58),(49,100,62,146,-58),
        (32,100,61,145,-56)],20,.95)
    loft("welt","foot","Leather",[
        (39,100,61,144,-57),(34,100,64,148,-60),(12,100,64,148,-60)],20,.85,True)
    for name,f,b,w in [("heel",10,-60,48),("tread",148,17,63)]:
        loft(name,"foot","Leather",[(16,100,w,f,b),(8,100,w,f,b),
                                      (3,100,w,f, b+12 if name=="tread" else b),
                                      (0,100,w-2,f-2,b+(19 if name=="tread" else 2))],16,.79,True)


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
            # Flare the channel where the wood begins to curve.
            radius = .0162 + .002*np.clip((abs(q[...,1])-.018)/.018, 0, 1)
            field = np.maximum(field, radius-np.hypot(q[...,0], q[...,2]))
        return field, np.maximum(groove,crease)
    P,N = field_mesh(lambda p: surface(p)[0],centre-.067,centre+.067,.0016,1350 if held else 740)
    tint = 1-surface(P)[1][...,None]*np.array([.80,.84,.86])
    F.add("fist","hand","Glove",P,N,col=tint,side=TAG[s],ao=.9)


def settle_braid(F):
    # Seat the existing hanging chain against the scarf. The tie and brush
    # rotate together, tapering the adjustment away above the last crossings.
    pivot = v3(.051, .830, .122)
    for part in F.M.parts:
        if part['region'] != 'dyn:hairbraid0':
            continue
        P, N = part['P'], part['N']
        weight = np.clip((P[..., 2] - .049) / .052, 0, 1)
        weight = weight**2 * (3 - 2*weight)
        a = np.radians(24) * weight
        c, s = np.cos(a), np.sin(a)
        P -= pivot
        for q in (P, N):
            y, z = q[..., 1], q[..., 2]
            q[..., 1], q[..., 2] = c*y - s*z, s*y + c*z
        P += pivot
        P[..., 1] -= .015 * weight
