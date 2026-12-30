"""The sentinel's folded scarf, leg harness and footwear."""
from parts import *


def bordered_cape(F):
    # Turn the cloth outward along both selvages. The binding occupies the
    # last grid interval on both faces, sharing the cloth's vertices and weights.
    u, v = np.meshgrid(np.linspace(-1, 1, 29), np.linspace(0, 1, 10))
    w, depth, z = (spline(np.array(q), v.ravel()).reshape(v.shape) for q in
                   ((.118,.179,.285), (.071,.106,.164), (-.066,-.089,-.084)))
    angle = u*np.radians(80+10*v)
    phase = 3*(u+1) + .10*np.sin(2.2*v+3*u)
    ridge = np.sqrt(np.sin(np.pi*phase)**2+.012)
    folds = (.15+.85*smoothstep(.02,.9,v))*(ridge-.62)*.023
    folds *= 1-smoothstep(.66,.94,abs(u))
    folds *= 1-.8*smoothstep(.72,1,v)
    x = (w+folds)*np.sin(angle)/np.sin(np.radians(80+10*v))
    y = .836-.663*v+.010*v**3*np.cos(angle)**3-.005*v**2*np.sin(angle)**2
    G = np.stack([x,y,z-(depth+folds)*np.cos(angle)],-1)
    for side, edge, near in [(-1,0,1),(1,-1,-2)]:
        G[:,near,0] = side*(w[:,0]-.002)
        G[:,edge,0] = side*(w[:,0]+.001)
        G[:,near,2] = G[:,edge,2]-.023
    G = np.concatenate([G[:-1], .34*G[-2:-1]+.66*G[-1:], G[-1:]])
    # Roll the lower binding forward across the back.
    G[-1,:,2] += .012*np.cos(angle[-1])**2
    P,N = sheet(G,.006,crease=55,center=(0,.45,.10))
    rows,cols = np.array(G.shape[:2])-1
    i,j = np.indices((rows,cols))
    edge = (i==rows-1)|(j==0)|(j==cols-1)
    # sheet orders the two faces by triangle half, then the bevel by loop.
    loop = np.r_[np.zeros(cols,bool),np.ones(2*rows+cols,bool)]
    gold = np.r_[np.tile(edge.ravel(),4), np.tile(np.tile(loop,3),2)]
    for mask,name,mat in [(gold,"cape_trim","Gold"),(~gold,"cape","Cloak")]:
        share = smoothstep(0,.35,(.836-P[mask,...,1])/.659)
        F.add(name,"cape",mat,P[mask],N[mask],share=share)


def mantle(F):
    # One continuous pleated sheet from the clasp over each shoulder.
    # Inner and outer edges meet behind the neck at the centre of the cowl.
    stations = np.array([
        [0,.871,-.119, 0,.700,-.169],
        [-.068,.880,-.100, -.102,.755,-.143],
        [-.102,.894,-.060, -.163,.826,-.117],
        [-.108,.893,.008, -.202,.864,.004],
        [-.085,.863,.063, -.171,.765,.092],
        [-.053,.849,.084, -.114,.759,.112],
        [0,.842,.101, 0,.798,.136],
        [.049,.848,.094, .055,.812,.115],
        [.090,.863,.079, .107,.824,.089],
        [.108,.891,.031, .195,.865,.041],
        [.106,.892,-.029, .200,.864,-.033],
        [.093,.878,-.065, .148,.815,-.129],
        [.056,.880,-.112, .089,.740,-.148],
        [0,.871,-.119, 0,.700,-.169]])
    path = spline(np.vstack([stations[-2],stations,stations[1]]),np.linspace(1/15,14/15,37))
    inner,outer = path[:,:3],path[:,3:]
    mid = (inner+outer)*.5
    tangent = np.roll(mid,-1,axis=0)-np.roll(mid,1,axis=0)
    normal = -unit(np.cross(tangent,outer-inner))
    # Ease cloth over the crowns and round the back of both pauldrons.
    rows = [inner*(1-t)+outer*t+normal*h for t,h in
            [(0,-.006),(.07,.011),(.20,.018),(.36,.014),(.49,.001),
             (.57,.011),(.73,.021),(.88,.017),(.97,.006),(1,-.008)]]
    for row in rows:
        x,y,z = row.T
        shoulder = smoothstep(.08,.146,abs(x))
        y += .008*shoulder*smoothstep(.085,.024,abs(z))
        z += np.sign(z)*.017*shoulder*smoothstep(.025,.078,abs(z))
        z -= .020*smoothstep(.04,.09,x)*smoothstep(.04,.085,z)
    F.plate("scarf","capelet",rows,"Cloak",(0,.80,0),.007,crease=60)


def legs(F):
    F.trousers("Cloth", hip_r=(.113,.062,.090), r=(.061,.062,.052,.037),
               folds=.0025, puff=.001, tris=1100, to=.44)
    # The shared trouser field mirrors one leg. Fit the second to its own joints.
    for part in F.M.parts:
        if part['name'].startswith('trousers'):
            p = part['P']
            p[...,2] -= smoothstep(0,.050,-p[...,0])*np.interp(p[...,1],[.129,.328,.565],[.010,.034,0])
    for s in (1,-1):
        hip_plates(F, s)
        greave(F, s)
        poleyn(F, s)
        first = len(F.M.parts)
        F.boot(s, (1.24,1.12,1.06), turn=2, shift=.005, shaft=.017, toe="Plate", tris=400)
        an = F.j("foot_"+TAG[s])
        # Compress the leather inside the greave, leaving the heel and instep full.
        for part in F.M.parts[first:]:
            if part["name"] == "boot":
                p = part["P"]
                tuck = smoothstep(.094, .147, p[...,1])
                for k in (0, 2):
                    p[...,k] += (an[k]-p[...,k]) * .24 * tuck
                # Raise the instep continuously to the cuff.
                fwd = p[...,2]-an[2]
                p[...,1] += .016*smoothstep(.036,.093,p[...,1])*smoothstep(.128,.068,fwd)*smoothstep(-.03,.04,fwd)*(1-tuck)
                # Taper the leather under the metal toe, starting under the seam.
                under = smoothstep(.046,.080,fwd)
                p[...,1] -= .016*under*smoothstep(.038,.100,p[...,1])
                p[...,0] += (an[0]-p[...,0])*.16*under
                part["N"] = corner_normals(p,65)
            if part["name"] == "toe_cap":
                p = part["P"]
                p[...,2] -= .033*smoothstep(.159,.08,p[...,2]-an[2])
                p[...,1] += .008*smoothstep(.04,.103,p[...,1])
                part["N"] = corner_normals(p,55)
        # Bind the domed toe to the vamp with a raised brass seam.
        a = np.linspace(0, np.pi, 15)
        m = rot((0,1,0), 2*s)
        edge = np.stack([-.080*np.cos(a), .037+.079*np.sin(a), .048+.019*np.sin(a)], -1)
        normals = np.stack([-np.cos(a), np.sin(a), .06+0*a], -1)
        F.add("toe_band","foot","Gold",*sweep(edge@m.T+an*[1,0,1],bar(.017,.008,.25),normals@m.T),side=TAG[s])


        # Turn all layers about the ankle together, after fitting the seam.
        turn = rot((0,1,0),s*16)
        for part in F.M.parts[first:]:
            p = part["P"]-an
            if part["name"].startswith("sole"):
                p[...,0] *= 1.17
            part["P"] = p@turn.T+an
            part["N"] = part["N"]@turn.T


def hip_plates(F, s):
    t = TAG[s]
    hip, knee = F.j("thigh_"+t), F.j("shin_"+t)
    u = np.linspace(0,1,13)
    for upper in (False,True):
        start = .602 if upper else .548
        bottom = np.interp(u,[0,.28,.62,1],[.516,.525,.507,.517] if upper else [.485,.468,.447,.461])
        rows = []
        for v in np.linspace(0,1,5):
            y = start + (bottom-start)*v
            f = (hip[1]-y)/(hip[1]-knee[1])
            # Morph the belt ellipse into separate convex shells round each thigh.
            b = (1.0 if not upper else v)
            a = np.radians(25+107*u)
            d = np.radians(-24+157*u)
            r = (.081 if upper else .075)+.004*v
            x = (1-b)*.111*np.sin(a)+b*(s*(hip[0]+f*(knee[0]-hip[0]))+r*np.sin(d))
            z = (1-b)*.110*np.cos(a)+b*(hip[2]+f*(knee[2]-hip[2])+(r+.012)*np.cos(d))
            rows.append(np.stack([s*x,y,z],-1))
        F.plate("tasset" if upper else "tasset_low","tasset",rows,"Dark",hip,.006,
                trim=("Gold","lb",.015,.006),rivets=[(.22,.54,.010)] if upper else [],side=t)


def greave(F,s):
    t=TAG[s]
    kn,an=F.j("shin_"+t),F.j("foot_"+t)
    a=np.linspace(-np.pi,np.pi,20,endpoint=False)
    c=np.cos(a)
    top=kn[1]+.008-.076*np.maximum(1-abs(a)/1.29,0)
    bottom=an[1]+.004+.017*c
    rows=[]
    for v in np.linspace(0,1,9):
        y=top+(bottom-top)*v
        f=(kn[1]-y)/(kn[1]-an[1])
        r=np.interp(f,[-.05,.16,.34,.56,.79,1.1],[.062,.065,.068,.059,.052,.060])
        x=kn[0]+f*(an[0]-kn[0])
        z=kn[2]+f*(an[2]-kn[2])-.016*np.sin(np.pi*f)
        rows.append(np.stack([x+r*np.sin(a),y,z+(r+.002)*c+.006*np.maximum(c,0)**9],-1))
    F.tube("greave","shin","Plate",np.array(rows),48,2,[(0,"Gold",.022,.007),(-1,"Gold",.023,.007)],side=t)


def poleyn(F,s):
    t=TAG[s]
    kn=F.j("shin_"+t)
    half=np.array([(0,.068,.074),(.025,.056,.069),(.047,.040,.057),(.061,.022,.046),
                   (.065,0,.038),(.057,-.022,.037),(.040,-.042,.044),(.019,-.056,.051),(0,-.068,.054)])
    edge=np.concatenate([half,half[-2:0:-1]*[-1,1,1]])
    def ring(scale,depth):
        return kn+edge*[scale,scale,scale]+[0,0,.095*(1-scale)+depth]
    def shell(name,mat,rows,crease):
        grid=np.array(rows)
        p=outward(grid_tris(grid,wrap_u=True),kn)
        F.add(name,"kneecap",mat,p,corner_normals(p,crease),side=t)
    shell("knee_rim","Gold",[ring(.91,-.036),ring(1,-.006),ring(.98,.002),ring(.81,.003),ring(.77,-.003)],38)
    shell("knee_cap","Plate",[ring(.82,-.003),ring(.68,.003),ring(0,.002)],23)


def sword_hand(F):
    """Carve the channel for the hilt while forming the palm and curled fingers."""
    _, wrist, axis = F.forearm_frame(-1)[:3]
    frame = F.bones["weapon"][1]
    cuff = unit((-axis @ frame)*[.6,.45,1])*.052
    def field(p):
        q = (p-wrist) @ frame
        d = join(bone(q,cuff,(-.015,0,-.019),.031,.036),
                 ball(q,(-.024,0,-.013),(.019,.047,.034)),.012)
        d = join(d,ball(q,(-.006,.025,-.029),(.025,.022,.027)),.010)
        digits = []
        for y,r,l in [(.029,.012,.031),(.008,.012,.034),(-.013,.0118,.031),(-.033,.0106,.026)]:
            points = [(-.031,y*.88,-.023),(-.041,y,.007),(-.027,y,l),
                      (.014,y,l),(.028,y,.006),(.020,y,-.014)]
            digits.append(chain(q,np.array(points),np.array([1.14,1.11,1.03,1,.96,.85])*r,.005))
        fingers = np.minimum.reduce(digits)
        d = join(d,fingers,.003)
        a,b = np.moveaxis(np.sort(np.stack(digits,-1),-1)[...,:2],-1,0)
        shade = smoothstep(.012,0,b-a)*smoothstep(.008,0,a-d)
        thumb = chain(q,np.array([(-.006,.030,-.036),(.018,.044,-.021),(.030,.048,.007),
                                   (.015,.047,.033),(-.014,.041,.044),(-.038,.031,.028)]),
                      [.019,.017,.016,.015,.014,.011],.005)
        shade = np.maximum(shade,smoothstep(.007,0,abs(d-thumb)))
        d = join(d,thumb,.003)
        bore = .0142 - np.hypot(q[...,0], q[...,2])
        return common(d,bore,.0015), shade

    P,N = field_mesh(lambda p: field(p)[0], wrist-.094, wrist+.094, .002, 2010)
    col = 1-field(P)[1][...,None]*np.array([.62,.74,.79])
    F.add("fist","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),col,side="r",ao=.9)
