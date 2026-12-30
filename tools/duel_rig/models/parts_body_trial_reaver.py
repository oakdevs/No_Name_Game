"""Individual fittings for the Trial Reaver."""
from parts_orc import *


def fit_head(F):
    for piece in F.M.parts:
        p = piece['P']
        if piece['region'] == 'head':
            p[:] = (p - [0, .9, .1]) * .96 + [0, .920, .089]
        elif piece['region'] == 'neck':
            p[..., 0] *= 1.16
            p[..., 2] += .037*smoothstep(.952,.874,p[...,1])


def shoulder(F):
    # Two overlapping lames. Arch the lower rim over the outside of the sleeve.
    lean = (.19,.982,0)
    base = (-.010, .024, .012)
    # The visor-like rim sits clear of the sleeve, with the front and back
    # corners higher against the chest. The bottom follows the deltoid.
    angle = np.radians(np.linspace(-92,92,17))
    arc = np.cos(angle)
    rows = []
    for v, width, depth in [(0,.103,.107),(.33,.106,.109),(.72,.109,.111),(1,.114,.115)]:
        x = .007 + .019*v + width*arc
        y = (.070-.052*arc)*(1-v) + v*(-.035-.035*arc+.011*arc**4)
        rows.append(np.stack([x,y,(depth+.008)*np.sin(angle)+.009],-1))
    low = F.j('uarm_l') + np.array(rows)
    F.plate('low_pad','lame',low,'Dark',center=F.j('uarm_l'),side='l',
            thick=.008, back=True, trim=('Steel','lbr',.012,.004))
    cap = F.shoulder_plate('pad',1,[(.003,.109),(.060,.096),(.110,.059),(.134,.008)],
                           (-119,119),center=base,lean=lean,mat='Dark',closed=True,
                           thick=.010,nu=15,nv=6,back=True,trim=('Steel','b',.014,.004))
    center = F.j('uarm_l') + base
    normals = surface_normals(cap, center)
    for u, length in ((.24,.075),(.50,.096),(.76,.075)):
        n = unit(at(normals,u,.39))
        F.spike('pad_spike','pauldron',at(cap,u,.39),unit(n+UP*1.35),.022,length,
                side='l',sides=9,base=('Steel',1.08))
    for grid in (low,cap):
        normals = surface_normals(grid,center)
        for u in (.15,.85):
            v = .62 if grid is low else .79
            F.add('pad_rivet','lame' if grid is low else 'pauldron','Steel',*dome(at(grid,u,v),unit(at(normals,u,v)),.012,.009,9,2),side='l')
    F.pyramid('pad_point','pauldron','Steel',at(cap,.5,.79),at(normals,.5,.79),.016,.018,.012,side='l')



def panels(F):
    u = np.linspace(-1,1,9)
    for side, chain, hem in [(1,'tabard0',.258),(-1,'tabard1',.314)]:
        grid = []
        for v in [0,.07,.18,.34,.50,.66,.83,1.]:
            y = .55 + (hem-.55)*v
            depth = (.164 + .006*v if side==1 else .155 - .016*smoothstep(.16,.82,v))
            depth -= .016*(1-smoothstep(0,.105,v))
            fold = .008*np.sin(7*u+v)*(.22+.78*v) - .004*u*u
            grid.append(np.stack([u*(.061-(.006 if side==1 else .014)*v), y+.003*v*u*u, side*(depth+fold)],-1))
        F.cloth('tabard','dyn:'+chain,'Cloth',np.array(grid),.015,60,(0,.42,0),None)


def thigh_bands(F, s):
    # Cross at the front of each thigh, returning under the hip plates.
    t = TAG[s]
    hip, knee = F.j('thigh_'+t), F.j('shin_'+t)
    a = np.linspace(0,2*np.pi,22,endpoint=False)
    for sign in (-1,1):
        grid = []
        for offset, bevel in [(-.019,-.014),(-.019,0),(-.016,.002),(.016,.002),(.019,0),(.019,-.014)]:
            y = .331 + offset + sign*.043*np.sin(a)*(.72+.28*np.cos(a)) + .007*np.sin(a*2)
            c = knee + (hip-knee)*((y-knee[1])/(hip[1]-knee[1]))[:,None]
            r = .097 + bevel + sign*.0027 + .001*np.cos(a)
            grid.append(np.stack([c[:,0]+s*(.003+r*np.sin(a)),y,c[:,2]+r*np.cos(a)],-1))
        p = outward(grid_tris(np.array(grid),wrap_u=True),(hip+knee)*.5)
        F.add('thigh_strap','leg','Leather',p,corner_normals(p,48),side=t)


def mount(F):
    # A solid diamond socket under the red stone.
    ring = np.array([(0,.051),(.049,0),(0,-.051),(-.049,0)])
    g = np.array([np.column_stack((ring*k+[0,.565],np.full(4,z)))
                  for k,z in [(.90,.149),(1,.157),(1,.176),(.94,.179)]])
    p = outward(grid_tris(g,wrap_u=True),v3(0,.565,.162))
    F.add('socket','hips','Dark',p,corner_normals(p,36))


def tread(F, s):
    # Sections across the boot, from heel to toe. Lift the waist of the sole.
    t = TAG[s]
    center = F.j('foot_'+t)*[1,0,1]
    rows = []
    for z,w,y in [(-.125,.002,.007),(-.122,.047,.002),(-.111,.074,0),
                  (-.087,.084,0),(-.048,.087,0),(-.045,.087,.019),
                  (-.010,.090,.016),(.004,.092,.001),(.044,.098,0),
                  (.091,.099,0),(.133,.088,0),(.158,.070,.001),
                  (.172,.046,.003),(.178,.002,.008)]:
        rows.append([(w*x,h,z) for x,h in [(-.94,y),(.94,y),(1,y+.006),(1,.042),
                                            (.963,.048),(-.963,.048),(-1,.042),(-1,y+.006)]])
    g = np.array(rows) + center
    g = np.concatenate([g[:1].mean(1,keepdims=True).repeat(8,1),g,g[-1:].mean(1,keepdims=True).repeat(8,1)])
    p = grid_tris(g,wrap_u=True)
    p = outward(p,center)
    F.add('sole','foot','Dark',p,corner_normals(p,48),side=t,col=.77)


def fit_breeches(F):
    # Compress the cloth beneath both leather bands. Leave the knee full.
    for piece in F.M.parts:
        if piece['name'] != 'trousers':
            continue
        q = piece['P']
        side = piece['extra']['side']
        hip, knee = F.j('thigh_'+side), F.j('shin_'+side)
        y = q[...,1]
        axis = knee + (hip-knee)*((y-knee[1])/(hip[1]-knee[1]))[...,None]
        axis[...,0] += .003 if side == 'l' else -.003
        radial = (q-axis)*[1,0,1]
        distance = np.linalg.norm(radial,axis=-1)
        press = smoothstep(.012,.022,np.abs(q[...,0]))*smoothstep(.245,.287,y)*smoothstep(.455,.412,y)
        q -= unit(radial)*(press*np.maximum(distance-.089,0))[...,None]
        # Make space for the doubled cloth in the rear belt seam.
        q[...,2] += (smoothstep(.486,.523,y)*smoothstep(.084,.045,np.abs(q[...,0]))
                     * np.maximum(-.114-q[...,2],0))
        piece['N'] = corner_normals(q,75).astype(np.float32)


def rivet(F, p, n):
    F.add('stud','torso','Steel',*dome(p-n*.002,n,.016,.012,7,2))


def elbow_clearance(F, s):
    # Recess the inside lip of the bracer at the crook of the elbow.
    el, wr, axis = F.forearm_frame(s)[:3]
    toward = F.j('uarm_'+TAG[s])-el
    inside = unit(toward-axis*np.dot(toward,axis))
    for piece in F.M.parts:
        if piece['extra'].get('side') != TAG[s]:
            continue
        if piece['name'] not in ('vambrace','vambrace_trim','bracer_stud'):
            continue
        q = piece['P']
        along = (q-el)@axis
        facing = ((q-el)@inside)/.080
        q += axis*(.025*smoothstep(.32,.96,facing)*smoothstep(.115,.045,along))[...,None]
        if piece['name'] == 'vambrace':
            piece['N'] = corner_normals(q,55).astype(np.float32)


def hip_shell(F, s):
    # Clear the bent thigh at the front and tuck the return beneath the belt.
    a = np.radians(np.linspace(26,152,14))
    forward = smoothstep(-.1,.65,np.cos(a))
    rows = []
    for v, radius in [(0,.188),(.33,.213),(.67,.226),(1,.231)]:
        h = .546 - v*(.090-.026*forward)
        r = radius + v*(.017*forward - .015*np.sin(a)**8)
        # Turn the two free edges back towards the hanging cloth.
        r -= (.4+.6*v)*(.022*smoothstep(.795,.915,np.cos(a)) + .038*smoothstep(.57,.89,-np.cos(a)))
        rows.append(np.stack([s*r*np.sin(a),h,r*np.cos(a)],-1))
    grid = np.array(rows)
    F.plate('flap','hips',grid,'Dark',center=(0,.48,0),side=TAG[s],
            trim=('Leather','lbr',.010,.0045))
    return grid


def wrist(F):
    # Shape the hidden heel of the empty palm inside the steel cuff.
    el, wr, axis = F.forearm_frame(1)[:3]
    for piece in F.M.parts:
        if piece['name'] == 'fist' and piece['extra'].get('side') == 'l':
            q = piece['P']
            along = (q-wr)@axis
            radial = q-wr-along[...,None]*axis
            q -= radial*(.27*smoothstep(-.044,-.075,along))[...,None]
            piece['N'] = corner_normals(q,76).astype(np.float32)


def grip_hand(F, s):
    # Palm and flexed digits in grip space. The y axis runs along the haft.
    t = TAG[s]
    el, wr, fa = F.forearm_frame(s)[:3]
    if s < 0:
        y, z = F.bones['weapon'][1][:,1:].T
    else:
        y = unit(v3(0,.15,1)-fa*(v3(0,.15,1)@fa))
        z = fa
    frame = np.stack([-s*np.cross(y,z),y,z],1)
    size = 1.57 if s<0 else 1.82
    g = .0225/size if s<0 else .010
    def add(P,N,col):
        # The empty hand has the opposite winding in grip space.
        if s > 0:
            P,N = P[:,::-1],N[:,::-1]
            if np.ndim(col):
                col = col[:,::-1]
        F.add('fist','hand','Skin',wr+size*P@frame.T,N@frame.T,
              np.full((*P.shape[:2],2),.004),col,side=t,ao=.9)

    def palm(q):
        d = box(q,(-g-.009,0,-.010),(.013,.036,.025),.011)
        d = join(d,bone(q,(-fa@frame)*.052,(-g*.6,0,-.023),.026,.029),.016)
        if s>0:
            d = join(d,bone(q,(0,-.026,0),(0,.027,0),.014),.005)
        return d
    P,N=field_mesh(palm,v3(-.08,-.08,-.085),v3(.08,.08,.06),.003,320)
    add(P,N,.93)
    o = g+.009
    for h,r,k in [(.0285,.0101,1),(.0095,.0107,1.08),(-.0095,.0104,1.03),(-.028,.0096,.90)]:
        path = np.array([(-o-.004,h,-.010),(-o-.005,h,.005),(-o*.89,h,o*.81*k),
                         (-o*.53,h,o*1.12*k),(o*.48,h,o*1.13*k),(o*.96,h,o*.87*k),
                         (o*1.12,h,.002),(o*.92,h,-o*.43),(o*.57,h,-o*.65),(o*.42,h,-o*.72)])
        P,N=sweep(path,round_profile(8),np.tile([0,1,0],(len(path),1)),
                  scale=r*np.array([.78,1.09,1.11,1.04,1.03,1.04,1,.94,.75,.36]),crease=85)
        groove=smoothstep(.49,.93,np.abs(P[...,1]-h)/r)
        add(P,N,1-groove[...,None]*np.array([.69,.71,.58]))
    path = np.array([(-.005,.023,-.035),(.010,.035,-.026),(.023,.041,-.012),
                     (.032,.038,.004),(.034,.029,.021),(.025,.021,.032),
                     (.012,.014,.035),(.005,.011,.034),(.001,.009,.033)])
    if s<0:
        path[3:,1]=[.046,.047,.046,.045,.044,.044]
    P,N=sweep(path,round_profile(9),scale=[.015,.015,.014,.013,.013,.012,.011,.009,.004],crease=85)
    add(P,N,1.)


def boot_back(F,s):
    # One long leather span crosses the ankle flexion zone. Its lower
    # edge follows the heel and its upper edge follows the calf.
    t=TAG[s]
    an=F.j('foot_'+t)
    a=np.linspace(0,2*np.pi,20,endpoint=False)
    rows=[]
    for y,w,front,back in [(.202,.080,.087,.080),(.155,.087,.087,.095),
                            (.091,.090,.071,.117),(.066,.088,.065,.119),
                            (.043,.080,.056,.105)]:
        z=np.cos(a)*np.where(np.cos(a)>0,front,back)
        x=an[0]-s*max(0,y-an[1])*.14
        rows.append(np.stack([x+w*np.sin(a),np.full_like(a,y),an[2]+z],-1))
    p=outward(grid_tris(np.array(rows),wrap_u=True),an)
    F.add('boot_shaft','boot','Leather',p,corner_normals(p,65),side=t,col=.86)
