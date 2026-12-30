"""Seren's split coat, armbands and riding boots. Sections are in millimetres."""
import numpy as np
from parts import TAG, v3, unit, facing, at
from parts import dome, surface_normals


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
    F.tube("sleeve","sleeve","Tunic",G,65,side=tag)


def coat(F, s):
    a = np.linspace(0, .70, 8)
    lining = []
    for v in np.linspace(0, 1, 5):
        width = .061+.053*v
        depth = .061+.020*v
        lining.append(np.stack([s*width*np.sin(a), .648-.148*v+0*a,
                                depth*np.cos(a)-.002*v*np.cos(10*a)], -1))
    F.plate("shirt", "tasset", np.array(lining), "Tunic", (0,.56,0),
            .003, side=TAG[s], back=True)

    # Split all the way up to the belt. Each tail travels with its own thigh.
    rows = []
    for y, w, front, rear, slit, rise in [
            (645, 65, 65, 54, 21, 0), (616, 80, 69, 65, 22, 0),
            (577, 108, 77, 82, 22, 4), (533, 121, 85, 80, 21, 9),
            (495, 130, 91, 77, 24, 16)]:
        a = np.radians(np.linspace(slit, 178, 14))
        x, z = np.sin(a), np.cos(a)
        rows.append(np.stack([s*w*x**.80, y+rise*(x*x+1.45*np.minimum(z,0)**2),
                              np.where(z>0, front, rear)*np.sign(z)*abs(z)**.73], -1))
    G = np.array(rows)*.001
    F.plate("coat", "tasset", G, "Blue", (0,.56,0), .004,
            trim=("Silver","lb",.009,.003), side=TAG[s], back=True)
    for v0, v1, offset in [(.23,.64,.005),(.04,.34,.011)]:
        flap = np.array([[at(G,u,v+.07*u) for u in np.linspace(.13,.39,6)]
                         for v in np.linspace(v0,v1,3)])
        flap += unit(flap*[1,0,1])*offset
        F.plate("flap","tasset",flap,"Leather",(0,.56,0),.004,
                trim=("Boot","lbr",.004,.002),side=TAG[s])
        normal = at(surface_normals(flap,(0,.56,0)),.32,.6)
        F.add("stud","tasset","Silver",*dome(at(flap,.32,.6),normal,.006,.005,8,2),side=TAG[s])


def bracer_bands(F,s):
    a,b,d = F.forearm_frame(s)[:3]
    x = unit(np.cross(d,v3(0,0,1)))
    t = np.arange(16)*np.pi/8
    ring = np.outer(np.cos(t),x)+np.outer(np.sin(t),np.cross(d,x))
    for k,r in [(.30,.033),(.55,.027)]:
        F.tube("bracer_band","farm","Silver",np.array([
            a+(b-a)*k+d*h+ring*(r+off) for h,off in
            [(-.005,-.002),(-.004,.003),(.004,.003),(.005,-.002)]]),50,side=TAG[s])


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=12,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b,*dip in rows:
            if name == "tread":
                # Leather sole sweeps up towards the breast of the heel.
                h = h + np.maximum(0,-z)**3 * (16-h*.6)
            y = h - (dip[0]*abs(x)**4 if dip else 0)
            if name in ("gaiter","piping") and dip:
                # The forward arc fits over the broad part of the vamp.
                w = w + 7*np.maximum(0,np.sin(2*a)*np.sign(x))
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if name == "breeches":
            G[8:11,:,1] += .004*np.sin(2*a+.6)
            for j in range(11,len(G)):
                G[j,:,1] += .005*np.sin(2*a+.8*j)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .235*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("breeches","leg","Tunic",[
        (573,44,32,32,-39),(546,48,39,42,-42),(524,55,42,48,-45),(506,59,46,54,-46),
        (484,62,47,61,-47),(450,66,44,59,-41),(406,72,39,53,-29),
        (380,76,35,48,-24),(365,78,36,49,-28),(352,79,35,46,-29),
        (342,80,32,40,-29),(330,82,36,40,-35),(318,82,34,32,-36),
        (303,84,32,28,-42),(280,86,29,23,-44)])
    loft("shaft","boot","Boot",[
        (312,83,37,34,-48),(282,86,37,31,-53),(258,88,38,30,-55),
        (226,90,36,29,-54),(197,92,32,26,-48),(170,95,29,23,-42),
        (143,97,29,24,-42),(120,99,31,26,-46),(90,100,34,36,-49)])
    for h,c,w,f,b in [(309,83,38,35,-49),(250,88,38,30,-55),
                      (191,93,32,26,-48),(135,98,31,26,-46)]:
        loft("boot_band","shin","Silver",[
            (h+y,c,w+r,f+r,b-r) for y,r in [(7,-2),(6,4),(-6,4),(-7,-2)]],12)
    loft("gaiter","boot","Boot",[
        (130,98,30,24,-44),(114,99,34,33,-49),(92,100,53,61,-55,49),
        (87,100,47,55,-50,49)])
    loft("piping","boot","Sole",[
        (95,100,52,61,-55,49),(92,100,55,64,-57,49),
        (88,100,52,60,-54,49)],16)
    loft("vamp","boot","Boot",[
        (116,100,30,23,-44),(98,100,34,42,-48),(89,100,41,61,-51),
        (80,100,44,78,-52),(75,100,48,100,-52),(70,100,50,115,-52),
        (62,100,51,125,-52),(51,100,52,131,-51),(41,100,53,133,-51),
        (28,100,52,132,-50)],20,.87)
    loft("welt","foot","Sole",[
        (35,100,54,131,-51),(32,100,55,136,-54),(18,100,55,136,-54)],18,.85,True)
    for name,f,b,w in [("heel",5,-54,42),("tread",136,-1,54)]:
        loft(name,"foot","Sole",[(20,100,w,f,b),(3,100,w,f,b),
                                      (0,100,w-2,f-2,b+2)],16,.84,True)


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
    scale = .82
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
    P,N = field_mesh(lambda p: surface(p)[0],centre-.067,centre+.067,.0016,1150 if held else 940)
    tint = 1-surface(P)[1][...,None]*np.array([.80,.84,.86])
    F.add("fist","hand","Tunic",P,N,col=tint,side=TAG[s],ao=.9)

def drape(F):
    # Rows run from the collar to the hem. The ridges fan down from the clasp.
    from parts import spline
    rows = [
        (.046,.054,.050,.884),
        (.076,.077,.070,.860),
        (.106,.090,.085,.833),
        (.128,.098,.098,.805),
        (.148,.105,.106,.770),
        (.165,.108,.114,.751)]
    G = []
    a = np.linspace(.012,2*np.pi-.012,33)
    x,z = np.sin(a),np.cos(a)
    front = np.maximum(z,0)
    for t,(w,f,b,h) in zip(np.linspace(0,1,16),spline(np.array(rows),np.linspace(0,1,16))):
        gather = front**3
        roll = .009*np.sin(np.pi*t)**.6*np.sin(6*np.pi*t-.7*x*x)
        roll *= 1-.8*gather
        y = h + (.059*t**1.6-.009)*front**2 - .007*t*x*x - .049*t*np.maximum(-z,0)**2
        # Lift the hem where the upper arm swings through the front quadrant.
        y += .050*x*x*front*t**3
        G.append(np.stack([(w+roll)*x,y+.25*roll,(np.where(z>0,f,b)+roll)*z-.004*t],-1))
    G = np.array(G)
    F.cloth("mantle","capelet","Cloak",G,.005,65,(0,.739,0),("Silver","lbr",.008,.003))
    # Shade fold troughs by row on both surfaces.
    cloth = next(p for p in F.M.parts if p["name"]=="mantle")
    P = cloth["P"]
    near = np.linalg.norm(P.reshape(-1,1,3)-G.reshape(1,-1,3),axis=-1).argmin(1)
    row = near.reshape(P.shape[:2])//len(a)
    light = np.interp(row,[0,2,4,6,7,9,11,12,14,15],[.64,1,.31,.92,1,.28,.90,1,.39,.76])
    cloth["col"] = np.repeat(light[...,None],3,axis=2)
    return G


def cloak(F):
    # Keep the centre behind the hips, bringing the free edges round the calves.
    from parts import smoothstep
    u,t = np.meshgrid(np.linspace(-1,1,33),np.linspace(0,1,11))
    w = .046+.178*t**.69
    angle = u*np.radians(np.interp(t,[0,.30,.55,1],[58,76,97,97]))
    ridge = np.sin(3.5*np.pi*u+.38*np.sin(5*t+3*u))**2
    depth = .037+.122*t+(.061*ridge-.022)*t
    y = .792-.577*t+(-.008-.012*u**4-.009*ridge+.004*np.cos(4*np.pi*u))*t**3
    z = -.050-.012*t-depth*np.cos(angle)
    G = np.stack([(w+.010*t*ridge)*np.sin(angle),y,z],-1)
    F.cloth_on_chain("cape","Cloak",G,smoothstep(0,.35,t),.005,
                     ("Silver","lbr",.013,.004),tone=.42+.58*ridge)

    # Let the edges outside the boots hang below the moving centre.
    for p in F.M.parts:
        if p["region"]=="cape":
            x = np.abs(p["P"][...,0])
            p["share"] *= 1-.50*smoothstep(.126,.234,x)
