"""Amara's pleated gown, bell sleeves and gold-soled boots."""
import numpy as np
from parts import TAG, v3, unit, facing, grid_tris, corner_normals, at


def drape(F):
    # Fit the hanging ends of the existing locks to the smaller back.
    # Leave the scalp, temples and all vertices above the shoulders alone.
    for part in F.M.parts:
        if not part["region"].startswith("dyn:hair"):
            continue
        P = part["P"]
        x,h,z = P.transpose(2,0,1)
        t = np.clip((.845-h)/.195,0,1)
        t = t*t*(3-2*t)
        outer = part["region"] in ("dyn:hair3","dyn:hair4")
        side = part["region"] in ("dyn:hair0","dyn:hair2")
        h -= t*(.123 if outer else .105 if side else .064)
        x *= 1+t*(.04 if outer else .18)
        radius = np.interp(h,[.50,.56,.60,.66,.69,.78],[.104,.094,.078,.056,.054,.066])
        width = np.interp(h,[.50,.56,.60,.66,.69,.78],[.124,.111,.097,.067,.065,.08])
        surface = radius*np.sqrt(np.maximum(.32,1-(x/width)**2))+.005
        # Preserve the full crests while seating the inner strands.
        crest = np.clip((-z-.123)/.055,0,1)
        turn = np.sin((h-.590)*43)
        reach = -z-t*(.035-.019*crest+.006*turn if not outer else .020)
        # Tuck the last turn against the skirt and clear the elbows.
        reach -= .031*np.clip((.605-h)/.055,0,1)
        reach += .026*np.clip((abs(x)-.075)/.027,0,1)*np.clip(1-abs(h-.676)/.080,0,1)
        z[:] = -reach-t*.010*np.logaddexp(0,(surface-reach)/.010)
        if not outer:
            x *= 1 + .36*np.sin(np.pi*np.clip((.845-h)/.30,0,1))
            z -= .038*t + .016*t*np.cos(43*(h-.675))
            if not side and part["name"] == "wave":
                # Carry the central lock around the hip, turning the last
                # few sections back up independently of their height.
                u = part["uv"][...,1]
                h -= np.interp(u,[.72,.86,.92,.96,.995],[0,.035,.035,.022,.003])
                z -= np.interp(u,[.68,.75,.81,.88,.93,.98,.995],
                               [0,.014,.009,-.021,-.006,.029,.036])
        if t.any():
            N = corner_normals(P,125)
            part["N"][t>0] = N[t>0]


def leg(F,s):
    tag = TAG[s]
    # Height, distance from centre, half width, front and back coordinates.
    # The knee leads the shin. The calf peaks well above the ankle.
    def loft(name,region,mat,rows,count=16,power=1):
        a = np.arange(count)*2*np.pi/count
        x,z = [np.sign(q)*abs(q)**power for q in (np.sin(a),np.cos(a))]
        G = []
        for h,c,w,f,b,*dip in rows:
            y = h - (dip[0]*abs(x)**4 if dip else 0)
            G.append(np.stack([s*(c+w*x),y+0*x,(f+b+(f-b)*z)/2],-1))
        G = np.array(G)*.001
        if region in ("boot","foot"):
            # Turn from the ankle, leaving the shaft centred over the heel.
            dx = s*G[:,:,0]-.100
            dz = G[:,:,2]+.012
            angle = .235*np.clip((.15-G[:,:,1])/.07,0,1)
            G[:,:,0] = s*(.100+dx*np.cos(angle)+dz*np.sin(angle))
            G[:,:,2] = dz*np.cos(angle)-dx*np.sin(angle)-.012

        F.tube(name,region,mat,G,48,side=tag)
    # The gown conceals the upper thigh.
    loft("hose","leg","Dark",[
        (402,59,23,39,-16),(380,62,22,38,-15),(350,68,22,36,-13),
        (322,74,23,30,-22),(281,81,26,23,-41),(244,89,26,22,-40),
        (191,94,29,22,-44),(152,96,27,20,-42)],10)
    loft("shaft","boot","Boot",[
        (195,94,32,26,-48),(157,96,32,26,-47),(129,98,34,30,-49),
        (108,100,36,38,-51),(90,100,37,53,-51)])
    loft("vamp","boot","Boot",[
        (117,100,33,32,-46),(101,100,37,43,-51),(91,100,40,55,-52),
        (81,100,44,73,-53),(74,100,48,96,-53),(68,100,51,112,-53),
        (61,100,53,124,-52),(51,100,54,131,-51),(40,100,54,134,-50),
        (31,100,51,133,-48)],20,.88)
    # Cross sections along the sole. The underside rolls up from the
    # ball of the foot and returns vertically to the front of the heel.
    sole = []
    for z,w,b in [(-55,0,2),(-52,23,0),(-45,38,0),(-31,47,0),
                  (-12,52,0),(-3,54,0),(-1,54,2),(0,54,19),(4,54,20),
                  (17,56,17),(31,57,10),(45,57,3),(55,56,0),(80,56,0),
                  (100,52,0),(117,45,0),(130,32,0),(137,15,1),(139,0,3)]:
        ring = []
        for dx,h in [(-w+1,b),(-w,b+2),(-w,29),(1-w,32),(w-1,32),
                     (w,29),(w,b+2),(w-1,b)]:
            c,u = np.cos(.235),np.sin(.235)
            dx = np.clip(dx,-w,w)
            if h >= 29:
                h += np.interp(z,[-55,0,20,55,139],[7,7,5,0,0])
            ring.append([s*(100+dx*c+(z+12)*u),h,(z+12)*c-dx*u-12])
        sole.append(ring)
    G = .001*np.array(sole)
    P = grid_tris(G,wrap_u=True)
    if s == 1:
        P = P[:,::-1]
    F.add("welt","foot","Gold",P,corner_normals(P,49),side=tag)


def gown(F):
    # Heights, half widths, front and rear reach, panel half width and pleat depth in mm.
    rows = np.array([
        (669,59,56,47,19,0), (646,73,62,58,22,1),
        (603,94,71,75,28,2), (558,108,77,90,34,3),
        (505,120,91,103,41,5), (455,128,113,115,50,9),
        (405,134,131,127,57,13), (355,141,145,134,64,17),
        (320,148,152,140,69,19), (285,156,162,147,73,21),
        (218,174,180,156,82,24), (166,193,187,164,89,26),
        (162,196,190,167,90,26), (121,207,196,179,98,28),
        (118,205,194,177,98,28)],float)*.001
    skirt, bib = [], []
    for h,w,f,b,p,d in rows:
        a0 = np.arcsin(p/w)
        # Six box pleats, folded back beneath their raised lips.
        u = np.linspace(0,6,61)
        phase = u % 1
        lip = np.interp(phase,[0,.125,.25,.5,.75,.875,1],[0,.02,.55,1,.55,.02,0])
        roll = np.interp(phase,[0,.125,.25,.375,.625,.75,.875,1],
                         [0,.12,-.10,-.07,.07,.10,-.12,0])
        a = a0 + (2*np.pi-2*a0)*(u + roll*d/.028)/6
        lift = np.clip((.40-h)/.24,0,1)**2
        rise = lift*(.017*lip - .006*np.cos(2*a) + .005*np.sin(3*a))
        x = (w+1.25*d*lip)*np.sin(a)
        exponent = 1-.40*np.clip((.355-h)/.14,0,1)
        z = (np.where(np.cos(a)>0,f,b)+d*lip)*np.sign(np.cos(a))*abs(np.cos(a))**exponent
        # The weight of the tome presses one fold in at the left hip.
        tuck = np.clip(1-abs(h-.455)/.12,0,1)*np.clip((x-.065)/.035,0,1)
        x -= .018*tuck*np.clip((z+.048)/.055,0,1)*np.clip((.103-z)/.026,0,1)
        skirt.append(np.stack([x, h+rise, z],1))
        # Join the front to the exact same vertices as the side pleats.
        x = np.r_[-p, np.linspace(-p+.013,p-.013,9), p]
        z = f*(1-(x/w)**2)**(.5*exponent)
        bib.append(np.stack([x,h+np.linspace(rise[-1],rise[0],len(x))-.010*lift*(1-(x/p)**2),z],1))

    def strip(name,G,mat):
        P = grid_tris(G,flip=True)
        F.add(name,"gown:robe",mat,P,corner_normals(P,65))

    S,Q = np.array(skirt),np.array(bib)
    strip("robe",S[:12],"Robe")
    strip("panel",Q[:12,1:-1],"Panel")
    for edge in [Q[:12,:2],Q[:12,-2:]]:
        strip("panel_trim",edge,"Gold")
    strip("hem",S[11:],"Gold")
    strip("hem",Q[11:],"Gold")

    # A continuous inner face up to the waist, with the gold return at the hem.
    shell = np.concatenate([S[:,:-1],Q[:,:-1]],axis=1)
    inside = shell - .002*unit(shell*[1,0,1])
    inside[-1,:,1] += .002
    for name,mat,rings in [("lining_skirt","Dark",inside[:12]),
                           ("hem_inside","Gold",np.concatenate([inside[11:],shell[-1:]]))]:
        P = grid_tris(rings,wrap_u=True)
        F.add(name,"gown:robe",mat,P,corner_normals(P,65))

    def on(x,y):
        v = np.interp(-y,-rows[:,0],np.arange(len(rows)))
        p = np.interp(-y,-rows[:,0],rows[:,4])
        u = np.interp(x,[-p,.013-p,p-.013,p],[0,1,9,10])
        return at(Q,u/10,v/(len(rows)-1)),unit(v3(0,.4 if y>.39 else .27,1))
    return on


def sleeve(F,s):
    tag = TAG[s]
    sh,el,wr = [F.j(n+tag) for n in ("uarm_","farm_","hand_")]
    a = np.arange(20)*np.pi/10
    # Bias the opening towards the hand and lengthen its underside.
    def ring(c,r,drop=0):
        return c + np.stack([s*r*.88*np.sin(a),drop*np.sin(a),r*np.cos(a)],1)
    G = [ring(sh+v3(-s*.016,.028,0),.008),
         ring(sh+v3(-s*.009,.023,0),.022),ring(sh,.032,.006)]
    for t,r in [(.22,.033),(.54,.033),(.72,.042),(.80,.048),(.87,.041),(.92,.050),(1,.043)]:
        G.append(ring(sh+(el-sh)*t,r,.012))
    for t,r,d in [(.13,.042,.015),(.35,.048,.023),(.68,.059,.033),(.89,.066,.040)]:
        G.append(ring(el+(wr-el)*t-v3(s*.010*t,0,.012*t),r,d))
    G=np.array(G)
    if s == 1:
        # Gather the book sleeve behind the binding, exposing the wrist.
        for row,t in zip(G[-4:],(.13,.35,.68,.89)):
            row[:,1] += (-.023+.058*np.cos(a)+.034*np.maximum(0,np.cos(a)))*t
            row[:,2] -= t*(.077+.021*np.cos(a))
            row[:,0] += .006*t
    else:
        for row,t,r in zip(G[-4:],(.13,.35,.68,.89),(.048,.057,.073,.083)):
            row[:] = ring(el+(wr-el)*t-v3(.004*t,.022*t,.046*t),r,.044*t)
            row[:,1] += t*(.060*np.cos(a)+.014)
            row[:,0] -= .033*t*np.maximum(0,-np.sin(a))
    F.tube("sleeve","sleeve","Robe",G,65,side=tag)
    out = unit((G[-1]-G[-1].mean(0))*[1,0,1])
    edge = G[-1]+out*.003
    # A band measured along the cloth stays wide at the high lip.
    up = unit(G[-2]-G[-1])
    length = np.linalg.norm(G[-2]-G[-1],axis=1,keepdims=True)
    width = .033 if s==-1 else .024
    band = G[-1]+up*np.minimum(width,length)
    band += unit(G[-3]-G[-2])*np.maximum(0,width-length)
    F.tube("cuff","farm","Gold",[band+out*.001,
           band-.003*up+out*.004,edge,edge-.007*out],side=tag)
    mid = el+.68*(wr-el)+v3(-.010,.012,-.062) if s==1 else el+.56*(wr-el)
    lining = np.array([edge-.007*out, G[-2]-.005*out,ring(mid+v3(0,.011,0),.019,.005)])
    # Only the exposed forearm is needed below the lined bell.
    # The fist meets the arm behind the book. Section planes turn with the wrist.
    end = wr + v3(-.014,.010,-.036) if s==1 else wr+v3(.014,.024,-.010)
    axis = unit(end-mid)
    lateral = unit(np.cross(axis,v3(0,0,1)))
    radial = np.sin(a[:,None])*lateral + np.cos(a[:,None])*np.cross(axis,lateral)
    wrist = end*.68 + mid*.32
    F.tube("forearm","farm","Skin",[mid-.013*axis+.021*radial, mid+.021*radial,
           wrist+.019*radial,end+.017*radial],side=tag,uv=np.full((6*len(a),3,2),.004))
    P = grid_tris(lining,wrap_u=True)
    P = facing(P,grid_tris(np.broadcast_to(-out,lining.shape),wrap_u=True))
    F.add("lining","farm","Panel",P,corner_normals(P),side=tag)
