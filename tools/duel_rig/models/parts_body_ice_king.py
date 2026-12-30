"""Body pieces specific to the Ice King's duel rig."""
from parts import *
from parts_ice import prismatic_ice


def mantle(F):
    # Twin trains. Spread the gathered folds over the shoulder blades,
    # keep the outer fold behind the trailing calf.
    u,v = np.meshgrid(np.linspace(0,1,19), np.r_[np.linspace(0,.90,10),.965,1])
    def curve(*values):
        return spline(np.array(values),v.ravel()).reshape(v.shape)
    angle = u * 1.29
    gap = .045*v**1.4
    width = curve(.180,.212,.254,.337,.385)
    x = gap + (width-gap)*np.sin(angle)/np.sin(1.29)
    back = curve(.134,.190,.224,.267,.345)
    depth = curve(.057,.039,.048,.096,.142)
    phase = 2*np.pi*(2.55*u+.09*np.sin(4*u+3*v))
    fold = np.cos(phase) + .22*np.cos(2*phase)
    billow = (.009+.022*v)*fold
    x -= billow*np.sin(angle)
    z = -back + depth*(1-np.cos(angle)) + billow*np.cos(angle)
    # Keep the outer edge clear of the pommel and rear heel.
    edge = smoothstep(.67,1,u)
    x += edge*(width-x)
    lip = curve(-.093,-.142,-.142,-.158,-.187)
    z += edge*(lip-z)
    y = .859 - .714*v - .032*u**2*(1-v) + v**3*(.022*u+.008*fold)
    for s in (-1,1):
        G = np.stack([s*x,y,z],-1)
        # Cut the silver facing from the same grid as the cloth. The two
        # materials share every stitch, even through the trough of a fold.
        P,N = sheet(G,.009,crease=75,center=(0,.45,.10))
        near = np.linalg.norm(P.reshape(-1,1,3)-G.reshape(1,-1,3),axis=-1).argmin(1)
        row,col = np.unravel_index(near.reshape(P.shape[:2]),u.shape)
        edge = (row.min(1)>=len(v)-2) | (col.max(1)<=1) | (col.min(1)>=u.shape[1]-2)
        share = smoothstep(0,.32,v[row,col])
        tone = np.repeat((.85-.14*fold[row,col])[...,None],3,-1)
        for mask,mat in [(edge,"Silver"),(~edge,"Cloak")]:
            F.add("cape","cape",mat,P[mask],N[mask],col=tone[mask],share=share[mask])


def shoulders(F,s):
    t = TAG[s]
    F.shoulder_plate("lame",s,[(.078,-.014),(.091,-.062),(.100,-.097)],
                     (-52,42),region="pauldron",center=(.034,0,.009),lean=(.035,.99,.03),nv=4,nu=13,
                     dip=lambda ph:-.012*(ph/75)**2, squash=1.05,
                     mat="Plate",trim=("Silver","b",.018,.008))
    F.shoulder_plate("pauldron",s,[(.006,.076),(.068,.064),(.110,.021),(.135,-.017)],
                     (-80,35),nu=17,nv=6,center=(.016,0,0),lean=(.13,1,0),
                     mat="Plate",squash=1.08,closed=True,
                     dip=lambda ph: -.054*(np.abs(ph)/80)**2-.023*np.maximum(ph/35,0)**3,
                     trim=("Silver","b",.023,.009),thick=.009)
    for foot,peak,w,d in [
        ((.253,.875,.030),(.296,.973,-.009),.037,.035),
        ((.281,.861,-.046),(.332,.933,-.088),.025,.027)]:
        prismatic_ice(F,"shoulder_spike","pauldron",np.array(foot)*[s,1,1],
                      np.array(peak)*[s,1,1],v3(.25*s,0,1),w,d,.26,
                      bed=v3(-.48*s,0,-.42 if foot[2]>0 else .56),side=t)
    F.shoulder_plate("elbow_lame",s,[(.068,-.096),(.078,-.134),(.083,-.153)],
                     (-102,102),region="uarm",nu=10,nv=3,mat="Plate")


def sabaton(F,s):
    t = TAG[s]
    ankle = F.j("foot_"+t)
    a = np.linspace(0,2*np.pi,16,endpoint=False)
    def ring(y,r,heel,toe,power=.78):
        c = np.cos(a)
        k = np.sign(c)*abs(c)**power
        return np.stack([ankle[0] + np.sign(np.sin(a))*abs(np.sin(a))**power*r*(1+.10*c),
                         y+0*a, ankle[2]+(toe-heel)*.5+(toe+heel)*.5*k],-1)
    def shell(name,mat,rows,region="foot"):
        F.tube(name,region,mat,[ring(*q) for q in rows],crease=39,side=t)
    shell("sole","Sole",[(.041,0,0,0),(.041,.089,.096,.157),(.034,.092,.099,.160),
                         (.008,.092,.099,.160),(0,.087,.094,.155),(0,0,0,0)])
    # Form the cap from transverse arches. Sweep the centre of the
    # rear edge up the instep and carry its sides down to the sole.
    rows = [(-.092,.008,.040),(-.077,.053,.106),(-.040,.077,.166),
            (.008,.082,.193),(.040,.084,.105),(.046,.086,.110),
            (.090,.082,.116),(.124,.069,.108),(.146,.048,.092),
            (.154,.025,.073),(.157,.002,.040)]
    theta = np.linspace(-np.pi/2,np.pi/2,13)
    G = []
    for i,(z,r,h) in enumerate(rows):
        rise = np.cos(theta)
        bias = [0,0,0,.004,-.023,-.023,-.003,.002,.002,0,0][i]
        G.append(np.stack([ankle[0]+r*np.sin(theta),
                           .035+(h-.035)*rise**.80,
                           ankle[2]+z-bias*rise**1.6],-1))
    for patch,mat in [(G[:5],"Plate"),(G[4:],"Silver")]:
        P = grid_tris(np.array(patch))
        P = facing(P,P-ankle-[0,-.102,0])
        F.add("boot","foot" if mat=="Silver" else "boot",mat,P,corner_normals(P,58),side=t)
    shell("boot_band","Silver",[(.190,.072,.065,.090),(.185,.080,.070,.096),
                                 (.159,.082,.079,.093),(.154,.072,.070,.083)],"shin")


def king_fist(F,s):
    """Keep the palm broad, with a clear channel for the original grip."""
    el,hand,axis = F.forearm_frame(s)[:3]
    along,down = F.bones["weapon"][1][:,1:].T
    frame = np.stack([-s*np.cross(along,down),along,down],1)
    if s>0:
        # Roll the empty fist inward so the thumb crosses the visible fingers.
        a = np.radians(33)
        frame = frame @ np.array([[np.cos(a),-np.sin(a),0],
                                  [np.sin(a),np.cos(a),0],[0,0,1]])
        a = np.radians(-23)
        frame = frame @ np.array([[1,0,0],[0,np.cos(a),-np.sin(a)],
                                  [0,np.sin(a),np.cos(a)]])
    wrist = unit((-axis @ frame)*[.6,.45,1])*.052
    scale = np.array([1.46,1.24 if s<0 else 1.45,1.54])

    def field(p):
        local = (p-hand) @ frame
        q = (local+[0,.023 if s<0 else -.006,-.009])/scale
        if s>0:
            # Broad metacarpals taper into four bent proximal phalanges.
            palm = join(box(q,(-.013,0,-.016),(.025,.036,.023),.012),
                        bone(q,wrist,(0,0,-.017),.027,.027),.012)
            fingers = []
            for y,h,r in ((.029,.025,.010),(.009,.028,.0106),
                          (-.011,.026,.010),(-.030,.021,.0095)):
                fingers.append(chain(q,[v3(-.023,y,-.009),v3(-.028,y,h*.65),
                                v3(-.017,y,h),v3(.014,y,h),v3(.024,y,.002),
                                v3(.014,y,-.009)],[r*1.12,r,r,r,r*.95,r*.83],.003))
            f,g = np.sort(np.stack(fingers),axis=0)[:2]
            d = join(palm,f,.004)
            groove = (1-smoothstep(.001,.008,g-f))*smoothstep(-.018,.002,q[...,2])
            thumb = chain(q,[v3(.003,.026,-.032),v3(.018,.041,-.014),
                             v3(.021,.043,.012),v3(.009,.030,.035),
                             v3(-.014,.009,.041)],[.018,.016,.014,.013,.011],.005)
            crease = 1-smoothstep(.001,.008,abs(thumb-d))
            return join(d,thumb,.001),np.maximum(crease,groove*(thumb>d))
        d,shade = closed_fist(q,wrist,.013,full=True)
        # Continue the separations between the proximal knuckles over
        # the back of the hand, fading out before the wrist.
        gap = np.min(abs(q[...,1,None]-[.0178,-.001,-.0195]),axis=-1)
        groove = (1-smoothstep(.0003,.0042,gap))*smoothstep(-.010,.014,q[...,2])
        groove *= 1-smoothstep(-.015,.002,q[...,0])
        d += .0024*groove
        shade = np.maximum(shade,groove*.80)
        # The ferrule flares under the guard. Leave the fingers in contact
        # with the wrap without filling the shaft's centre.
        radius = .0147+.0055*smoothstep(.021,.034,local[...,1])
        bore = radius-np.hypot(local[...,0],local[...,2])
        return np.maximum(d*1.15,bore),shade

    P,N = field_mesh(lambda p:field(p)[0],hand-.120,hand+.120,.0025,1550 if s>0 else 1310)
    col = 1-field(P)[1][...,None]*np.array([.85,.84,.71])
    F.add("fist","hand","Skin",P,N,np.full(P.shape[:2]+(2,),.004),col,side=TAG[s],ao=.9)
