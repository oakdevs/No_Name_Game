"""Maren's robe and legs. Section measurements in millimetres."""
import numpy as np
from parts import TAG, v3, facing

def skirt(F):
    # One continuous shell, including the return across the back. Each
    # radial column blends between adjacent gown chains through the knee.
    a = np.arange(40)*np.pi/20
    x,z = np.sin(a),np.cos(a)
    rows = []
    for h,w,f,b in [(644,63,58,49),(619,72,66,59),(583,92,76,78),
                    (545,110,87,87),(506,121,104,94),(446,136,121,105),
                    (390,149,133,114),(350,158,140,121),(308,167,147,130),
                    (258,178,155,139),(207,188,163,148)]:
        t = (644-h)/437
        fold = (np.cos(10*a)*4-1)*t
        # Broaden the quarter sections without widening the frontal outline.
        zq = z*(1+.41*x*x*min(1,t*4))
        rows.append(np.stack([(w+fold)*x,h+0*x,(np.where(z>0,f,b)+fold)*zq],-1))
    grid = np.array(rows)*.001
    F.tube("flap","gown:flap","Robe",grid,75,inside=len(grid),
           trims=[(-1,"Gold",.013,.004)])
    p = next(p for p in F.M.parts if p["name"]=="flap")
    p["col"] = np.ones_like(p["P"])
    p["col"][len(p["P"])//2:] *= .19
    return grid


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b,*dip in rows:
            if region == "leg":
                slim = np.interp(h,[151,195,235,340,490,569],[1,.86,.72,.75,.8,.95])
                w *= slim
                f,b = [(f+b)/2+(v-(f+b)/2)*slim for v in (f,b)]
            y = h - (dip[0]*abs(x)**4 if dip else 0)
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .265*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("trousers","leg","Dark",[
        (569,51,27,21,-31),(546,53,32,26,-33),(523,56,35,33,-38),(500,59,39,47,-41),(474,62,43,56,-42),
        (413,71,36,52,-28),(360,79,31,46,-22),(337,81,31,39,-26),
        (302,84,37,36,-43),(260,87,41,35,-53),(223,91,39,31,-51),
        (202,94,46,39,-62),(191,94,44,35,-57),(173,95,34,28,-48),(151,96,30,21,-42)],12)
    loft("shaft","boot","Boot",[
        (174,95,33,26,-48),(136,97,34,27,-49),(87,100,34,31,-48)],12)
    loft("turnover","boot","Boot",[
        (167,95,29,24,-41),(178,95,42,33,-56),(171,95,51,45,-67,4),(160,96,50,43,-66,5),
        (137,98,44,36,-57,7),(123,99,49,44,-62,9),(119,99,53,49,-67,9),(113,99,49,45,-63,9),
        (116,99,33,25,-46)],14)
    loft("vamp","boot","Boot",[
        (116,100,30,23,-44),(94,100,34,33,-48),(85,100,41,58,-51),
        (82,100,44,82,-52),(76,100,49,114,-52),(68,100,52,129,-52),
        (56,100,54,142,-52),(43,100,55,148,-51),
        (28,100,54,148,-50)],16,.96)
    loft("welt","foot","Sole",[
        (35,100,54,147,-51),(32,100,57,152,-54),(18,100,57,152,-54)],14,.85,True)
    for name,f,b,w in [("heel",5,-54,42),("tread",152,30,56)]:
        loft(name,"foot","Sole",[(20,100,w,f,b),(3,100,w,f,b),
                                      (0,100,w-2,f-2,b+2)],12,.79,True)


def grip(F, s):
    """Cut the staff channel after the thumb and fingertips have blended."""
    from parts import closed_fist, field_mesh, unit
    _, centre, arm = F.forearm_frame(s)[:3]
    _, frame = F.bones["weapon"]
    local = frame * [-s,1,1]
    wrist = unit((-arm @ local)*[.6,.45,1])*.052

    def hand(p):
        q = (p-centre) @ local
        field, groove = closed_fist(q/.80, wrist, .016, False)
        return np.maximum(.80*field, .0137-np.hypot(q[...,0],q[...,2])), groove

    P,N = field_mesh(lambda p: hand(p)[0],centre-.067,centre+.067,.0018,1000)
    tint = 1-hand(P)[1][...,None]*np.array([.45,.57,.62])
    F.add("fist","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),tint,side=TAG[s],ao=.9)


def sleeve(F, s):
    """Close armhole, flared bell and a dark facing turned inside the cuff."""
    from parts import unit, rim, grid_tris, corner_normals
    tag = TAG[s]
    sh = F.j("uarm_" + tag)
    el, wr, fa, out, across = F.forearm_frame(s)
    ua = unit(el-sh)
    a = np.arange(20)*np.pi/10
    def ring(c, axis, r):
        x = unit(out-axis*(out@axis))
        y = np.cross(axis,x)
        return c+r*(np.cos(a)[:,None]*x+np.sin(a)[:,None]*y)
    rows = [ring(sh+t*(el-sh), ua, r) for t,r in
            [(-.09,.012),(.11,.016),(.31,.018),(.56,.023),(.81,.030)]]
    rows.append(ring(el,unit(ua+fa),.036))
    for t,r in [(.10,.038),(.19,.040),(.38,.045),(.54,.050),(.64,.055)]:
        rows.append(ring(el+t*(wr-el),fa,r))
    F.tube("sleeve","sleeve","Robe",rows,65,side=tag)
    c = rows[-1].mean(0)
    n = unit(rows[-1]-c)
    F.add("cuff","farm","Gold",*rim(c+n*.0555,np.broadcast_to(-fa,n.shape),n,
          .020,.005,.003,closed=True,sink=.006),side=tag)
    lining = np.array([c+n*.052,c-fa*.036+n*.043,c-fa*.078+n*.018])
    P = facing(grid_tris(lining,wrap_u=True),
               grid_tris(np.broadcast_to(-n,lining.shape),wrap_u=True))
    F.add("sleeve_lining","farm","Dark",P,corner_normals(P),side=tag)
    arm = [ring(el+t*(wr-el),fa,r) for t,r in
           [(.14,.022),(.54,.021),(.76,.019),(.875,.017)]]
    P = facing(grid_tris(np.array(arm),wrap_u=True),
               grid_tris(np.broadcast_to(n,np.shape(arm)),wrap_u=True))
    F.add("forearm","farm","Skin",P,corner_normals(P),np.full(P.shape[:2]+(2,),.004),side=tag)
