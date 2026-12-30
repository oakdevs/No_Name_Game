"""Cut and fitted cloth for the mounted knight. Coordinates are in skeleton space."""
from parts import *


def binding(F, name, region, G, center, edges, width, **kw):
    # Flat braid with a turned outer edge. Match the underlying row spacing
    # so each span bends with the panel it borders.
    n = surface_normals(G, center)
    for path, inward, nn, closed in edge_path(G, n, edges):
        outer = path + nn * .002
        strip = np.array([outer - nn * .007, outer, outer + inward * width + nn * .001])
        P = grid_tris(strip)
        F.add(name, region, "Gold", P, corner_normals(P, 45), **kw)


def mantle(F):
    # The central pleats go over the cantle, the returns fall at either flank.
    u = np.linspace(-1, 1, 23)
    a = abs(u)
    rows = []
    for t in np.linspace(0, 1, 15):
        width = .098 + .197*t**1.13 + .022*np.sin(t*np.pi)**2
        x = width * np.sin(u * 1.32) / np.sin(1.32)
        y = .834 - t*(.660 - .040*a**2 + .017*a**6)
        depth = .121 + .117*t**1.42 - .034*smoothstep(.70,1,t)**2
        fold = (.009+.020*t)*np.cos(5*np.pi*u+.45*t+np.pi)*np.sin(np.pi*t*.78+.28)
        z = -depth + (.022 + .086*t**1.7 + .068*t + .026*np.sin(np.pi*t)**2)*a**2.7 + fold
        rows.append(np.stack([x,y,z],1))
    G = np.array(rows)
    c = (0,.54,.1)
    F.plate("cape", "cape", G[:,2:-2], "Cloak", c, .005, back=True)
    for wing in (G[:,:3], G[:,-3:]):
        F.plate("lining", "cape", wing, "Ivory", c, .005, back=True)
    binding(F,"hem","cape",G,c,"blr",.017)
    binding(F,"facings","cape",G[:,2:-2],c,"lr",.009)


def skirts(F, s):
    # A single continuous surface for the three articulated lames and
    # their cloth extension. Shared boundaries bend with identical weights.
    side = TAG[s]
    u = np.linspace(0,1,13)
    c = (s*.09,.505,0)
    rows, mats = [], []
    def row(y, lift, mat):
        y = np.broadcast_to(y,u.shape)
        f = smoothstep(.651,.546,y)
        h = smoothstep(.58,.38,y)
        r = .077 + lift + .016*h + .005*np.sin(5*np.pi*u+.4)*h
        a = np.radians(-23+163*u)
        b = np.radians(20+116*u)
        x = .09+.013*h+r*np.sin(a)
        z = .018*h+(r+.007)*np.cos(a)
        x = (1-f)*(.113+lift)*np.sin(b)+f*x
        z = (1-f)*(.097+lift)*np.cos(b)+f*z
        rows.append(np.stack([s*x,y,z],1))
        mats.append(mat)

    row(.643,0,None)
    for i,y in enumerate([.580,.526,.470]):
        hem = y + .014*u - .014*np.exp(-((u-.27)/.18)**2)
        row((rows[-1][:,1]+hem)/2,.009,"Steel")
        row(hem+.009,.015,"Steel")
        row(hem+.008,.018,"Gold")
        row(hem,.019,"Gold")
        row(hem+.001,0,"Gold")
    low = .390+.006*u+.025*u**4-.009*np.exp(-((u-.23)/.18)**2)
    for t in (.33,.67,1):
        row(hem*(1-t)+low*t,0,"Cloak")
    G = np.array(rows)
    # One softly bevelled perimeter. Assign the visible bands by row,
    # the return face and underside use the cloth swatch.
    P,N = sheet(G,.005,center=c,back=True,crease=48)
    labels = np.full(len(P),"Cloak",dtype="U5")
    labels[:2*(len(u)-1)*(len(rows)-1)] = np.tile(np.repeat(mats[1:],len(u)-1),2)
    for mat in ("Steel","Cloak","Gold"):
        keep = labels == mat
        F.add("skirt","tasset",mat,P[keep],N[keep],side=side)
    binding(F,"skirt_edge","tasset",G,c,"br",.010,side=side)
    # Wrap the inside thigh as well. The inset begins under the hip
    # plates and turns under the visible skirt without a loose gold end.
    edge = G[[10,15,16,17,18],0]
    inner = []
    for x,y,z in edge:
        angle = np.linspace(-.40,-3.87,10)
        rad = .076 + .002*smoothstep(.55,.38,y)
        t = np.linspace(0,1,10)
        q = np.stack([s*(.097+rad*np.sin(angle)),y+.046*t**3+.012*np.sin(t*np.pi),
                      .016+rad*np.cos(angle)],1)
        q[0] = (x,y,z)
        inner.append(q)
    F.plate("skirt_inner","tasset",np.array(inner),"Cloak",c,.004,side=side)


def apron(F):
    u = np.linspace(-1,1,11)
    G = []
    for t in np.linspace(0,1,10):
        y = .64 - (.321-.061*abs(u))*t
        z = .114 + .016*smoothstep(.65,.436,y) - .006*u*u
        z += .009*np.cos(2*np.pi*u+1.1*t)*np.sin(np.pi*t)**2
        G.append(np.stack([u*(.042+.013*t),y,z],1))
    G = np.array(G)
    F.plate("tabard","dyn:tabard0",G,"Ivory",(0,.47,0),.005,back=True)
    binding(F,"tabard_edge","dyn:tabard0",G,(0,.47,0),"blr",.010)


def apron_fold(F):
    # Let the point turn down over the lap. The braid and the embroidery
    # share the same falloff as the underlying cloth.
    for part in F.M.parts:
        if part["region"] == "dyn:tabard0":
            y = part["P"][...,1]
            part["share"] = 1-.16*np.clip((.413-y)/.088,0,1)**2


def scarf(F):
    # Three continuous folds. Increase the drop from one fold to the
    # next behind the neck and turn the last one under against the cape.
    a = np.linspace(0,2*np.pi,23,endpoint=False)
    c = np.cos(a)
    G = []
    for t,r in [(0,.064),(.12,.094),(.35,.112),(.65,.117),(.95,.106),
                (1.15,.125),(1.5,.137),(1.85,.131),(2,.12),
                (2.2,.139),(2.5,.147),(2.85,.138),(3,.116),(3.1,.078)]:
        y = .895 - .024*t - np.maximum(c,0)**3*(.042+.005*t)
        y -= np.maximum(-c,0)**2.5*(.007+.026*t)
        G.append(np.stack([np.sin(a)*r,y,c*(r+.008)-.012],1))
    F.tube("scarf","chest","Cloak",G,65)


def tuck_lames(F,s,lean):
    # Curve the ends back to the sleeve so their cuts stay under the cap.
    axis,out,front = F.shoulder_frame(s,lean)
    c = F.j("uarm_"+TAG[s]) + v3(.012*s,0,0)
    for part in F.M.parts:
        if not part["name"].startswith("lame") or part["extra"]["side"] != TAG[s]:
            continue
        P = part["P"]
        end = smoothstep(.043,-.017,(P-c)@out)
        P -= ((P-c)@front * end*.24)[...,None]*front
        P += (.009*end)[...,None]*axis
        part["N"] = corner_normals(P,50)


def shoulder_rim(F,s):
    a = np.linspace(-1.44,1.44,13)
    G = []
    for w,r in [(-.012,.078),(-.007,.101),(.006,.098),(.013,.073)]:
        G.append(np.stack([s*(.113+w+.006*np.cos(a)),.798+.89*r*np.cos(a),-.004+r*np.sin(a)],1))
    P = outward(grid_tris(np.array(G)),(s*.11,.81,0))
    F.add("shoulder_rim","pauldron_"+TAG[s],"Gold",P,corner_normals(P,50),side=TAG[s])


def leg_plate(F,s):
    side = TAG[s]
    k, ankle = F.j("shin_"+side), F.j("foot_"+side)
    # Wrap the diamond round the knee, with a raised central arris.
    # Both the gold frame and the V below ride rigidly on the greave.
    u = np.linspace(-1,1,13)
    a = 1.84*u
    peak = 1-abs(u)
    def arc(r,y):
        return k + np.stack([(r-.017*smoothstep(.55,1,u*s))*np.sin(a),y,.008+r*np.cos(a)+.008*peak**3 - .021*(y/.075)**2],1)
    G = np.array([arc(.069+.012*(1-abs(v)),.004+v*(.005+.066*peak)) for v in (-1,-.50,0,.50,1)])
    F.plate("poleyn","shin",G,"Steel",k,.007,side=side)
    for sgn in (-1,1):
        band = np.array([arc(r,.004+sgn*(.004+h*peak+d)) for r,h,d in
                         [(.063,.066,.005),(.072,.066,.005),(.074,.057,-.002),(.071,.054,-.003)]])
        P = outward(grid_tris(band),k)
        F.add("poleyn_border","shin","Gold",P,corner_normals(P,45),side=side)
    # The outer wing of the poleyn presents a full lozenge in profile.
    # The facets meet on a high ridge over the hinge.
    outline = np.array([[.047,.065,.042],[.056,.037,.002],
                        [.064,.002,-.034],[.060,-.033,-.008],
                        [.046,-.069,.033],[.058,-.034,.066],
                        [.043,.001,.092],[.054,.034,.073]])*[s,1,1]
    # Cant the wing back so that flexion brings its apex upright.
    y,z = outline[:,1].copy(),outline[:,2]-.032
    outline[:,1] = .94*y+.342*z
    outline[:,2] = .032+.94*z-.342*y
    outline[:,0] += s*.009
    crown = np.array([.092*s,0,.032])
    def wing(t,off):
        return k + (1-t)*crown + t*outline + [s*off,0,0]
    for mat,rows in [("Steel",[(.0001,0),(.47,.003),(.92,0)]),
                     ("Gold",[(.80,0),(.83,.006),(1,.004),(1,-.007)])]:
        grid = np.array([wing(t,b) for t,b in rows])
        P = outward(grid_tris(grid,wrap_u=True),k)
        F.add("knee_wing","shin",mat,P,corner_normals(P,30),side=side)
    # Continuous steel beneath both overlapping edges.
    a = np.linspace(-np.pi,np.pi,16,endpoint=False)
    front = np.maximum(0,1-abs(a)/1.8)
    def ring(y,r):
        y = np.broadcast_to(y,a.shape)
        c = ankle + np.outer((y-ankle[1])/(k[1]-ankle[1]),k-ankle)
        return c + np.stack([r*np.sin(a),0*a,(r+.005)*np.cos(a)],1)
    v = .294-.068*front
    cuff = .091+.033*front+.006*np.maximum(-np.cos(a),0)
    F.tube("greave","shin","Steel",np.array([
        ring(.354-.037*np.maximum(-np.cos(a),0),.054),
        ring(v+.016,.059),ring(v,.064),ring(.206,.059),ring(.158,.043),
        ring(cuff+.019,.049),ring(cuff,.058)]),48,side=side)
    for name,y,r in [("chevron",v,.064),("cuff",cuff,.058)]:
        F.tube(name,"shin","Gold",np.array([ring(y+h,r+dr) for h,dr in
               [(.018,-.006),(.015,.002),(-.002,.006),(-.005,-.007)]]),48,side=side)
    # Instep shell, arching from one side of the sole to the other.
    a = np.linspace(-1,1,11)*1.63
    G = np.array([ankle + np.stack([r*np.sin(a),-.081+h*np.cos(a)+.009*(np.abs(np.sin(a))**3),
                  z+.026*np.cos(a)],1) for z,h,r in
                  [(-.038,.088,.052),(-.010,.087,.058),(.027,.075,.058),(.031,.076,.061),(.037,.073,.061),(.039,.061,.052)]])
    F.plate("instep","foot",G,"Steel",ankle+[0,-.08,0],.004,side=side)


def gauntlet(F):
    # Local Y follows the weapon. Four bent steel fingers close around
    # the shaft, narrowing on either side of each knuckle.
    wr = F.j("hand_r")
    el = F.j("farm_r")
    axis = unit(wr-el)
    F.add("wrist","farm","Shirt",*sweep([wr-axis*t for t in (.071,.047,.035,.031)],
          round_profile(10),unit(np.cross(axis,v3(1,0,0))),
          scale=np.array([.029,.027,.021,.012])),side="r")
    H = F.bones["weapon"][1]
    def hand(q):
        return wr + np.asarray(q) @ H.T
    def palm(p):
        q = (p-wr) @ H
        return join(box(q,(-.024,0,-.015),(.011,.034,.013),.009),
                    bone(q,(-.016,0,-.019),(-.009,-.010,-.064),.028,.025),.012)
    F.add("palm","hand","Steel",*field_mesh(palm,wr-.093,wr+.093,.003,236),side="r")
    for y,r in [(.030,.0096),(.010,.0096),(-.010,.0096),(-.029,.009)]:
        path = [(-.030,-.004),(-.031,.013),(-.025,.021),(-.021,.023),
                (-.014,.024),(.005,.025),(.009,.024),(.014,.022),
                (.024,.012),(.025,-.001),(.017,-.016)]
        pts = hand([(x,y,z) for x,z in path])
        F.add("digit","hand","Steel",*sweep(pts,round_profile(7)*[1,1],H[:,1],
              scale=r*np.array([1,1.05,1,.73,.98,1,.76,1,.98,.90,.72]),crease=65),side="r")
    pts = hand([(-.012,.020,-.034),(.011,.036,-.026),(.025,.045,-.009),
                (.024,.047,.007),(.014,.047,.021),(-.006,.045,.024)])
    F.add("thumb","hand","Steel",*sweep(pts,round_profile(8),H[:,1],
          scale=np.array([.019,.016,.014,.012,.012,.009]),crease=65),side="r")


def elbow(F,s,guard):
    # Second overlapping lip on the elbow end of the forearm guard.
    el, wr, axis, out, across = F.forearm_frame(s)
    radial = unit(guard[0] - el - np.outer((guard[0]-el)@axis,axis))
    G = np.array([guard[0]+r*radial+v*axis for r,v in
                  [(-.010,-.021),(.000,-.013),(.006,.004),(.004,.012)]])
    F.tube("elbow","farm","Steel",G,55,side=TAG[s])
    P = outward(grid_tris(G[2:],wrap_u=True),el)
    # Slightly proud of the steel lip
    P += .0015*unit(P-el)
    F.add("elbow_band","farm","Gold",P,corner_normals(P,50),side=TAG[s])


def breeches(F):
    # The front of the hip is completely enclosed by the fauld. Omit the
    # hidden patch that would double back under it in deep flexion. Taper
    # the portion inside the greave to leave room behind the bent knee.
    F.trousers("Shirt", hip_r=(.094,.060,.067), r=(.028,.045,.043,.034),
               to=.36, tris=850)
    for part in F.M.parts:
        if part["name"] != "trousers":
            continue
        p = part["P"]
        x,y,z = p.mean(1).T
        covered = (abs(x)>.034) & (y>.498) & (y<.606) & (z>.012)
        for key in ("P","N","uv","col"):
            if part[key] is not None:
                part[key] = part[key][~covered]


def sleeve(F, s):
    # End the sleeve inside the cap, clear of the rotating crown.
    tag = TAG[s]
    sh, el, wr = (F.j(name + tag) for name in ("uarm_", "farm_", "hand_"))
    axis = unit(el - sh)
    length = np.linalg.norm(el - sh)
    start = sh + .069 * axis
    end = el + (wr - el) * .62
    def field(p):
        d = join(bone(p,start,el,.035,.043),bone(p,el,end,.036,.030),.02)
        h = (p-sh) @ axis
        k = np.clip(1 - np.abs(h/length-.74)/.38,0,1)
        return d - .003*k*np.sin((h+.35*(p[...,2]-sh[2])+.012*np.sin(p[...,2]*90))*2*np.pi/.023)
    bounds = np.array([start,el,end])
    F.add("sleeve","sleeve","Shirt",*field_mesh(field,bounds.min(0)-.065,bounds.max(0)+.065,.0048,300),side=tag)
