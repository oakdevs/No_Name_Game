"""Neris's gown sections and low walking boots. Leg stations in mm."""
import numpy as np
from parts import TAG, v3, facing, grid_tris, corner_normals


def section(y, ease=0):
    # Ease the back out below the waist, then let the skirt fall straight.
    heights = [.126,.245,.365,.480,.544,.590,.626,.673]
    return (np.interp(y, heights, [.149,.137,.119,.104,.092,.076,.063,.048])+ease,
            np.interp(y, heights, [.163,.152,.117,.080,.075,.065,.058,.048])+ease)


def depth_factor(a,y):
    # Broad folds at the diagonals provide clearance either side of centre.
    return np.cos(a)*(1-.15*np.maximum(np.cos(a),0)*np.clip((.51-y)/.21,0,1))*(1+.40*np.sin(a)**2*np.clip((.51-y)/.22,0,1))


def petticoat(F):
    # Continuous lined skirt. Cluster stations around the knee bend.
    a = np.linspace(0,2*np.pi,49)
    rows = []
    for h in [.670,.592,.514,.448,.395,.342,.287,.232,.180,.126]:
        v = (.670-h)/.544
        y = h+.003*v*np.cos(8*a+.3)
        w,d = section(y)
        pleat = .013*v**1.6*np.cos(8*a)
        rows.append(np.stack([(w+pleat)*np.sin(a), y, (d+pleat)*depth_factor(a,y)],-1))
    G = np.array(rows)
    F.cloth("skirt","gown:skirt","Dark",G,.003,65,(0,.40,0),("Gold","b",.015,.004))
    # Overlapping bias-cut panels. Each return starts under the preceding
    # fold. The leading edge sweeps away from the centre as it descends.
    for sign in (-1,1):
        for i,(start,end,high,low) in enumerate([
                (10,67,.444,.385),(46,109,.338,.293),
                (86,148,.269,.236),(125,181,.222,.206)]):
            rows = []
            u = np.linspace(0,1,8)
            for v in np.linspace(0,1,4):
                angle = start+(end-start)*u+v*(8-2*i)*(1-u)
                y = (.592-.037*i)*(1-v)+v*(high+(low-high)*u**.65)
                w,d = section(y)
                a = np.radians(angle)
                # Keep the upper return beneath the coat, then roll it out.
                opened = np.clip((.365+.098*np.cos(a)-y)/.060,0,1)
                ease = .002 + .009*v + opened*v*(.009-.002*i+.006*u**3-.005*np.sin(2*np.pi*u))
                rows.append(np.stack([sign*(w+ease)*np.sin(a),y,(d+ease)*depth_factor(a,y)],-1))
            P = grid_tris(np.array(rows))
            P = facing(P, P*[1,0,1])
            N = corner_normals(P,75)
            F.add("ruffle","gown:skirt","Mauve",P,N)
            F.add("ruffle","gown:skirt","Mauve",(P-.0015*N)[:,::-1],-N[:,::-1])
    return G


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
        if region == "foot" or name == "vamp":
            G[:,:,0] = s*(.107+.80*(s*G[:,:,0]-.107))
            G[:,:,2] = -.012+.88*(G[:,:,2]+.012)
            G[:,:,1] *= .94
            # A short toe spring and concave waist above the heel.
            toe = np.clip((G[:,:,2]-.076)/.026,0,1)
            arch = np.clip(1-abs(G[:,:,2]-.014)/.034,0,1)
            G[:,:,1] += (.006*toe**2 + .010*arch**2)*np.clip((.066-G[:,:,1])/.038,0,1)
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.107
            dz = G[:,:,2]+.012
            angle = .065*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.107+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        # Bring the lower calf and foot inwards under the skirt.
        G[:,:,0] -= s*.031*np.clip((.33-G[:,:,1])/.22,0,1)
        if region=="leg":
            G[:,:,0] = .72*G[:,:,0] + s*np.interp(G[:,:,1],[.181,.25,.33],[.021,.006,-.006])
            G[:,:,2] *= .73
        F.tube(name,region,mat,G,48,side=tag)
        if close:
            for ring,d in [(G[0],1),(G[-1],-1)]:
                P = np.stack([ring,np.roll(ring,1,0),np.broadcast_to(ring.mean(0),ring.shape)],1)
                N = np.broadcast_to(v3(0,d,0),P.shape)
                F.add(name+"_cap",region,mat,facing(P,N),N,side=tag)

    # The upper thigh is completely enclosed by the gown.
    loft("breeches","leg","Dark",[
        (405,72,29,41,-23),(365,77,29,41,-20),(334,81,26,39,-20),
        (310,83,26,31,-23),(274,87,27,25,-38),(237,91,26,22,-40),
        (181,98,24,19,-39)],10)
    loft("shaft","boot","Boot",[
        (207,95,29,21,-41),(203,95,30,24,-44),(177,99,30,21,-45),
        (157,101,29,20,-44),(139,103,30,22,-45),(121,105,32,23,-47),
        (95,107,29,22,-43),(82,107,28,27,-43)],10)
    loft("fold","boot","Boot",[
        (131,104,29,22,-45),(124,105,33,27,-49),(108,106,35,34,-49,12),
        (106,106,30,31,-45,12)],10)
    loft("vamp","boot","Boot",[
        (116,107,30,23,-44),(94,107,34,33,-48),(80,107,40,47,-51),
        (69,107,43,63,-52),(60,107,47,82,-52),(53,107,49,100,-52),
        (46,107,51,116,-52),(35,107,52,123,-51),
        (20,107,51,125,-50)],16,.87)
    loft("welt","foot","Boot",[
        (25,107,51,124,-51),(22,107,53,128,-54),(13,107,53,128,-54)],16,.85,True)
    for name,f,b,w in [("heel",5,-54,42),("tread",128,34,51)]:
        loft(name,"foot","Boot",[(15,107,w,f,b),(3,107,w,f,b),
                                      (0,107,w-2,f-2,b+2)],16,.79,True)



def back_waves(F):
    # Only the hanging lengths below the two fixed hair rings.
    from parts_hair import strand, smoothstep
    F.M.parts[:] = [p for p in F.M.parts if p["region"] not in ("dyn:hair0","dyn:hair2")]
    for s,chain in [(1,"hair0"),(-1,"hair2")]:
        for i in range(4):
            path = np.array([(45,868,-115),(40,835,-100),(32,803,-91),
                             (42,765,-100),(35,724,-88),(21,694,-78),
                             (23,659,-92),(10,627,-86),(-4,602,-77),
                             (-11,586,-86),(-6,584,-99)],float)
            path[:,0] = s*(path[:,0]+(i-1.5)*np.array([6,12,15,14,12,10,7,5,3,1,0]))
            path[:,0] += [0,0,6,10,-3,-13,-6,10,19,25,29]
            path[:,2] += [0,-10,-6,6][i]
            path[2:8,1] += (i-1.5)*5
            n = 11 if s==1 and i==1 else 8+(i%2)
            P,N,uv,_ = strand(path[:n]*.001,.024,.020,i+2,8,steps=15,sides=5,
                              normals=v3(.2*s,0,-1),belly=.48,point=3.6,flat=.75)
            F.add("hair","dyn:"+chain,"Hair",P,N,uv,ao=.8,share=smoothstep(.855,.735,P[...,1]))


def ring_hand(F):
    """Curve the grip channel around the existing 40 mm lantern ring."""
    from parts import closed_fist, field_mesh, unit
    _, centre, forearm = F.forearm_frame(-1)[:3]
    thumb = v3(0,.10,1)
    y = unit(thumb - forearm * (thumb @ forearm))
    frame = np.stack([np.cross(y,forearm),y,forearm],1)
    wrist = unit((-forearm @ frame)*[.6,.45,1])*.052
    scale = .79

    def field(p):
        q = p-centre
        shape, creases = closed_fist(q @ frame / scale, wrist, .009/scale)
        radial = np.hypot(q[...,1]+.040,q[...,2])-.040
        bore = .0084-np.hypot(q[...,0],radial)
        return np.maximum(shape*scale,bore), creases

    P,N = field_mesh(lambda p: field(p)[0], centre-.069, centre+.069, .0016, 1580)
    color = 1-field(P)[1][...,None]*np.array([.28,.44,.50])
    F.add("fist","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),color,side="r",ao=.9)
