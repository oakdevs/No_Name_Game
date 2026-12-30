"""Detached silk sleeves and gathered trousers. Leg sections in millimetres."""
import numpy as np
from parts import TAG, v3, unit, facing, sweep
from parts_dancer import RIDGE, engraved_band


def sleeve(F, s):
    t = TAG[s]
    sh, el, wr = (F.j(k + t) for k in ('uarm_', 'farm_', 'hand_'))
    ua, fa = unit(el-sh), unit(wr-el)
    down = unit(v3(0,-1,0)+fa*fa[1])
    across = np.cross(fa, down)
    def radial(n):
        q = np.arange(n)*2*np.pi/n
        return np.cos(q[:,None])*down + np.sin(q[:,None])*across
    rings = []
    for f,r,sag in [(-.56,23,0),(-.42,24,0),(-.18,27,0),(0,30,0),
                    (.18,35,3),(.34,42,6),(.44,49,12),(.65,64,21)]:
        c = el + f*(wr-el if f>=0 else el-sh)
        # Cut the opening obliquely to show the lining from the front.
        o = radial(18)
        tilt = max(0, (f-.34)/.31)
        rings.append(c + .001*(o*r + down*sag - 18*tilt*o[:,2:]*fa))
    F.tube("silk","sleeve","Pink",rings,inside=0,side=t,
           trims=[(-1,"Gold",.007,.003),(-2,"Gold",.005,.003)])
    # The darker return inside the open bell.
    from parts import grid_tris, corner_normals
    inside = np.array([r-.002*radial(18) for r in rings[-4:]])
    normals = np.broadcast_to(-radial(18),inside.shape)
    P = facing(grid_tris(inside,wrap_u=True),grid_tris(normals,wrap_u=True))
    F.add("lining","sleeve","Inner",P,corner_normals(P,75),side=t)
    o = radial(54)
    u = (.50+.25*np.sin(np.arange(54)[:,None]*np.pi/3))
    line = el + (.44+.21*u)*(wr-el) + (.012+.009*u)*down + (.050+.015*u)*o
    line -= .018*((.10+.21*u)/.31)*o[:,2:]*fa
    F.add("silk_wave","farm","Gold",*sweep(line,RIDGE*[.003,.002],o,closed=True),side=t)
    engraved_band(F,sh+.47*(el-sh),ua,.027,.031,region="sleeve",zigs=8,sides=16,side=t)
    engraved_band(F,el+.78*(wr-el),fa,.022,.026,region="farm",zigs=6,sides=14,side=t)


def leg(F,s):
    tag = TAG[s]
    def loft(name,region,mat,rows,count=14,power=1,close=False):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b in rows:
            y = h+0*x
            if name!="trousers":
                # Shoe patterns were measured around a heel at -25 mm.
                f,b = f-2,b-2
            if name=="trousers" and 125<h<187:
                y += 3*np.sin(2*a+h*.12)
            G.append(np.stack([s*(c+w*x),y,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if region=="foot" or name=="instep":
            dx = s*G[:,:,0]-.110
            dz = G[:,:,2]+.027
            angle = .23
            G[:,:,0] = s*(.110+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.027
        F.tube(name,region,mat,G,48,side=tag)
        if mat=="Skin":
            part = F.M.parts[-1]
            part["uv"] = np.full(part["P"].shape[:2]+(2,),.004,np.float32)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    loft("trousers","leg","Cloth",[
        (552,55,16,14,-20),(515,61,20,31,-36),
        (465,67,28,54,-33),(425,72,32,55,-33),(389,74,34,38,-42),
        (355,80,30,25,-46),(338,83,31,20,-52),(323,85,30,18,-51),
        (310,87,32,15,-56),(284,91,34,13,-66),(255,95,33,12,-67),
        (230,99,30,8,-62),(185,104,24,3,-52),(165,106,22,-1,-51),
        (156,107,26,3,-54),(147,108,23,-1,-51),(138,109,27,2,-56),
        (125,110,21,-4,-50),(117,110,19,-6,-48)])
    loft("anklet","boot","Gold",[
        (129,110,21,-2,-48),(126,110,25,2,-52),(118,110,25,2,-52),
        (115,110,23,0,-50),(112,110,26,3,-53),(104,110,26,3,-53),(101,110,20,-3,-47)])
    loft("instep","boot","Skin",[
        (115,110,19,-4,-46),(87,110,20,-2,-46),(68,110,21,6,-45),
        (46,110,24,40,-43),(26,110,24,62,-39)])
    loft("slipper","foot","Gold",[
        (55,110,10,60,25),(52,110,23,76,16),(43,110,32,93,6),
        (33,110,37,98,-54),(26,110,38,99,-58),(18,110,39,99,-58)],16,.85,True)
    # Raised strap over the ball of the foot.
    a = np.linspace(-np.pi/2,np.pi/2,13)
    x = 35*np.sin(a)
    z = 31-15*np.sin(a)**2
    line = .001*np.stack([s*(110+.974*x+.228*(z+25)),30+28*np.cos(a),
                          -27+.974*(z+25)-.228*x],-1)
    F.add("strap","foot","Gold",*sweep(line,np.array([[-.007,-.002],[-.006,.003],[.005,.004],[.007,-.002]]),
          np.stack([s*np.sin(a),np.cos(a),0*a],-1)),side=tag)
    # A low gold counter cups the back of the heel and dips at the sides.
    a = np.linspace(-2.19,2.19,15)
    edge = []
    for y,r,d,dip in [(64,26,27,29),(58,28,29,26),(37,34,32,9),(24,35,32,0)]:
        x = r*np.sin(a)
        z = -d*np.cos(a)
        edge.append(np.stack([s*(110+x*.974+z*.228), y-dip*np.sin(.66*a)**2,
                              -27+z*.974-x*.228],-1)*.001)
    F.plate("counter","foot",np.array(edge),"Gold",(s*.110,.045,-.027),
            .003,trim=("Gold","t",.004,.002),side=tag,back=True)
    loft("welt","foot","Gold",[(25,110,38,98,-58),(23,110,41,101,-60),
                               (13,110,41,101,-60)],16,.84,True)
    for name,f,b,w in [("heel",-9,-60,32),("tread",101,12,40)]:
        loft(name,"foot","Gold",[(15,110,w,f,b),(2,110,w,f,b),
                                  (0,110,w-2,f-2,b+2)],12,.78,True)


def sabre_hand(F):
    """Close the fingers around the unchanged sabre axis."""
    from parts import field_mesh, closed_fist
    origin, frame = F.bones["weapon"]
    fa = F.forearm_frame(-1)[2]
    wrist = unit((-fa @ frame)*[.60,.45,1])*.050
    def surface(p):
        q = (p-origin) @ frame
        d, groove = closed_fist(q/.74,wrist,.014/.74,False)
        channel = .0136-np.hypot(q[...,0],q[...,2])
        return np.maximum.reduce([.74*d,channel,q[...,1]-.027]), groove
    P,N = field_mesh(lambda p: surface(p)[0],origin-.069,origin+.069,.0017,990)
    col = 1-surface(P)[1][...,None]*[.28,.44,.50]
    F.add("fist","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),col,side="r",ao=.9)
