"""Krex's fitted leg armour and gathered breeches."""
import numpy as np
from parts import TAG, unit, v3, dome
from parts_dragon import scales


def breeches(F, s):
    # The sloping compression folds reverse direction below the patella.
    a = np.linspace(0, 2*np.pi, 18, endpoint=False)
    rows = []
    for y, x, z, w, depth, tilt in (
        (535, 83,-11,55,66,0), (486,91,-9,65,71,0),
        (444,97,-3,70,75,1), (395,104,8,74,80,2),
        (360,109,19,69,74,6), (339,111,25,74,78,10),
        (318,113,29,81,82,11), (305,114,30,78,81,9),
        (288,116,27,68,71,1), (274,118,19,63,68,-6),
        (263,120,14,67,72,-7), (245,122,8,60,63,-3),
        (224,126,3,55,58,0), (204,128,0,48,48,0)):
        fold = tilt*(np.sin(a+.6)+.36*np.sin(3*a-.8))
        rows.append(np.stack([s*(x+w*np.sin(a)*np.where(np.sin(a)<0,np.interp(y,[280,320,390,535],[1,.73,.36,.46]),1)), y+fold, z+depth*np.cos(a)-np.maximum(0,np.cos(a))*np.interp(y,[330,390,450,505],[0,14,24,8])], -1)*.001)
    F.tube('breeches','leg','Shirt',rows,side=TAG[s])


def hip_plate(F, s):
    # Extend the leading corner down the thigh and tuck its root under the belt.
    def surface(u,v):
        a = np.radians(-26+v*5+u*(203-15*v))
        x = .084+.018*v
        r = .060+.035*np.sin(v*1.68)
        z = -.009+.018*v+.023*np.sin(np.pi*v)*np.clip(1.8-u*3,0,1)
        drop = .150-.013*u-.002*np.sin(u*np.pi)**2
        return np.stack([s*(x+r*np.sin(a)), .561-drop*v,
                         z+(.113+.021*v)*np.cos(a)+(.010+.034*v**.6)*np.clip(1-u*3,0,1)**2],-1)
    G = surface(*np.meshgrid(np.linspace(0,1,17), np.linspace(0,1,7)))
    F.plate('hip_plate','robe',G,'Dark',center=(s*.09,.48,0),back=True,
            trim=('Gold','lbr',.019,.006),side=TAG[s])
    def on(u,v,off):
        p = surface(u,v)
        n = unit(np.cross(surface(u+.001,v)-p, surface(u,v+.001)-p)*-s)
        return p+n*(off+.002),n
    scales(F,on,[(.15,.15,.88,5),(.43,.20,.82,4)],(.033,.049),
           region='robe',side=TAG[s],name='hip_scales',lift=.007)


def marching_boot(F, s):
    """Rounded toe box, raised vamp seam, recessed arch and block heel."""
    from parts import corner_normals, grid_tris, outward
    t = TAG[s]
    kn, an = F.j('shin_'+t), F.j('foot_'+t)
    ground = an*[1,0,1]
    # Cut away the cuff above the flexing instep, keeping the sides long.
    phi = np.arange(20)*np.pi/10
    front = np.cos(phi)
    low = .165+.045*np.maximum(front,0)**2
    def shaft(y,r):
        c = an+(kn-an)*((y-an[1])/(kn[1]-an[1]))[...,None]
        return c + np.stack([r*np.sin(phi),0*phi,r*front],-1)
    cuff = [shaft(.250+(low-.250)*f,r) for f,r in
            [(0,.078),(.28,.076),(.62,.072),(.84,.070),(1,.071)]]
    F.tube('greave','shin','Boot',cuff,45,2,
           [(0,'Boot',.017,.005),(-1,'Gold',.016,.007)],side=t)
    for index in (4,7,13,16):
        n = v3(np.sin(phi[index]),0,front[index])
        F.add('boot_stud','shin','Gold',*dome(shaft(.209+0*phi,.072)[index],n,.014,.011,8,3),side=t)

    a = np.arange(20)*np.pi/10
    sn, cs = np.sin(a), np.cos(a)
    def ring(y, w, heel, toe, exponent=.94):
        z = (toe-heel + (toe+heel)*np.sign(cs)*abs(cs)**exponent)/2
        x = w*np.sign(sn)*abs(sn)**exponent*(1+.065*cs)
        return ground+.001*np.stack([x,y+0*cs,z],axis=-1)
    # The top rings lie inside the calf leather. The lower quarter is rigid.
    rows = [ring(*level) for level in [
        (218,53,32,75,1), (178,62,49,76,1), (154,63,56,68,1),
        (133,65,65,63,1), (116,66,72,67,1), (104,68,74,84,1),
        (97,70,76,119,1), (89,73,76,141,1),
        (72,75,76,155), (47,76,75,160), (26,75,73,159)]]
    for row in rows[:3]:
        row[:,0] -= s*(row[:,1]-.114)*.12
    # The rigid counter meets the shaft behind the ankle pivot.
    F.tube('upper','foot','Boot',[ring(129,54,58,54)]+rows[4:],side=t)
    F.tube('upper','boot','Boot',rows[:4]+[ring(113,61,63,61),ring(94,57,55,58)],side=t)
    # Curve the seam down from the instep to the welt.
    curve = []
    for row in reversed(rows[6:]):
        dist = row[:6,2]-ground[2]+.70*row[:6,1]
        j = np.argmax(dist<.154)
        f = (.154-dist[j-1])/(dist[j]-dist[j-1])
        curve.append((1-f)*row[j-1]+f*row[j])
    col = np.array(rows[4:])[:,0]
    dist = col[:,2]-ground[2]+.70*col[:,1]
    j = np.argmax(dist>.154)
    f = (.154-dist[j-1])/(dist[j]-dist[j-1])
    curve = curve+[(1-f)*col[j-1]+f*col[j]]+[ground+(p-ground)*[-1,1,1] for p in reversed(curve)]
    assert np.min(np.array(curve)[:,1]) > .025
    from parts import sweep, round_profile
    F.add('vamp','foot','Boot',*sweep(np.array(curve),round_profile(6)*.0035),side=t)

    def sole(name,profile,lo,hi):
        rows = []
        for y,k in profile:
            g = ring(y,79*k,81*k,164*k)
            g[:,2] = ground[2]+np.clip(g[:,2]-ground[2],lo,hi)
            if name == 'tread':
                g[:,2] -= .020*(y/21)**2*(g[:,2]-ground[2] < .025)
            rows.append(g)
        c = np.mean(rows,axis=(0,1))
        for i in (0,-1):
            rows.insert(0 if i==0 else len(rows), np.broadcast_to(rows[i].mean(0),rows[i].shape))
        p = outward(grid_tris(np.array(rows),wrap_u=True),c)
        F.add(name,'foot','Sole',p,corner_normals(p,42),side=t)
    sole('welt',[(18,.98),(21,1),(34,1),(38,.975)],-.11,.17)
    sole('heel',[(0,.94),(4,.97),(21,.98)],-.11,-.017)
    sole('tread',[(0,.94),(4,.97),(21,.98)],.024,.17)


def dragon_arm(F, s):
    """Tuck the deltoid inside its shell. Carry the biceps past the bottom rim."""
    from parts import field_mesh, bone, ball, join
    t = TAG[s]
    sh, el, wr = [F.j(k+'_'+t) for k in ('uarm','farm','hand')]
    def field(p):
        upper = bone(p,sh+[0,-.014,0],el,.042,.044)
        belly = ball(p,.40*sh+.60*el+v3(.011*s,0,.006),(.050,.063,.053))
        forearm = bone(p,el,el+.60*(wr-el),.046,.035)
        return join(join(upper,belly,.012),forearm,.018)
    P,N = field_mesh(field,np.min([sh,el,wr],0)-.08,np.max([sh,el,wr],0)+.08,.0045,556)
    F.add('sleeve','sleeve','Skin',P,N,np.full(P.shape[:2]+(2,),.004),side=t)


def grip(F, s):
    """Build the palm and four articulated curls in the grip's own frame."""
    from parts import field_mesh, bone, ball, join, box, sweep, round_profile
    t = TAG[s]
    _, wr, fa = F.forearm_frame(s)[:3]
    axes = F.bones['weapon' if s < 0 else 'shield'][1]
    y, z = axes[:,1], axes[:,2]
    frame = np.stack([-s*np.cross(y,z),y,z],1)
    wrist = (-fa @ frame)*.084
    def palm(p):
        q = (p-wr) @ frame
        d = box(q,(-.033,0,-.020),(.020,.051,.030),.020)
        d = join(d,bone(q,wrist,(-.010,0,-.037),.044,.039),.010)
        return join(d,ball(q,(.004,.035,-.036),(.026,.028,.029)),.009)
    def skin(name,P,N,col=None):
        F.add(name,'glove' if name=='fist' else 'hand','Skin',P,N,np.full(P.shape[:2]+(2,),.004),col,side=t)
    P,N = field_mesh(palm,wr-.14,wr+.14,.004,490)
    # Fit the heel of the palm inside the circular lip.
    along = (P-wr)@fa
    radial = P-wr-along[...,None]*fa
    limit = np.interp(along,[-.065,-.045,-.025],[.041,.054,.090])
    P -= radial*np.maximum(0,1-limit/np.maximum(np.linalg.norm(radial,axis=-1),1e-6))[...,None]
    from parts import corner_normals
    skin('fist',P,corner_normals(P,80))
    def curl(path,radii):
        path = np.array(path)*.001 @ frame.T + wr
        P,N = sweep(path,round_profile(8),y,scale=np.array(radii)*.001,crease=75)
        # Darken the facing sides of the fingers in their narrow creases.
        shade = 1-.39*np.abs(N@y)**4
        skin('finger',P,N,np.repeat(shade[...,None],3,-1))
    for h,k in [(43,1),(14,1.06),(-15,1),(-42,.89)]:
        curl([(-41,h,-30),(-54,h,-6),(-53,h,15*k),(-31,h,33*k),
              (-7,h,41*k),(15,h,36*k),(34,h,23),(39,h,2),(34,h,-12)],
             np.array([14,16,23,15,19,16,16,15,12])*k)
        tip = np.array([(35,h,-7),(43,h,-17),(42,h-1,-28),(29,h-4,-42)])
        F.add('claw','hand','Ivory',*sweep(tip*.001@frame.T+wr,round_profile(6),
              scale=np.array([10,11,8,.4])*k*.001),side=t)
    curl([(0,31,-40),(16,48,-36),(32,52,-24),(42,47,-6),(44,35,9),(39,25,16)],
         [21,21,20,18,15,9])


def mantle(F):
    """One draped surface. Three rounded lips return into tight valleys."""
    u = np.linspace(-1,1,25)
    rows = []
    for i in range(3):
        for f, height in [(0,0),(.28,.011),(.66,.032),(.91,.016)]:
            t = (i+f)/3
            # Keep the fold crests behind the cape until they reach the shoulders.
            x = (.147+.037*t)*np.sin(u*1.42)
            y = .832-.035*t-(.017+.146*t)*(1-abs(u)**1.82)
            z = -.150-.052*t+.047*u**2+.063*u**8-height*(1-.67*u**4)
            rows.append(np.stack([x,y,z],-1))
    rows.append(np.stack([.18*np.sin(u*1.42),.794-.158*(1-abs(u)**1.82),
                          -.168+.044*u**2+.061*u**8],-1))
    F.cloth('cowl','chest','Cloak',rows,.006,48,(0,.75,0))
