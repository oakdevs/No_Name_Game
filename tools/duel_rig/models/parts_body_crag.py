"""Crag's hide armour, anatomy and pelts. Distances in metres except for traced stations."""
from parts import *
from parts_tufts import fur_cuff, tufts


def collar(F):
    a = np.radians(np.linspace(3,357,23))
    def row(y, x, z):
        return np.stack((x*np.sin(a), y-.042*np.cos(a)-.022*np.minimum(np.cos(a),0)**2, .022+z*np.cos(a)), -1)
    grid = np.array([row(1.014,.106,.124), row(.967,.106,.124), row(.919,.117,.126)])
    F.plate("collar","chest",grid,"Leather",(0,.954,0),.011,
            ("Edge","tlr",.013,.005),back=True)
    for i in (1,-2):
        n = unit(grid[1,i]-v3(0,.95,0))
        F.pyramid("collar_stud","chest","Steel",grid[1,i],n,.015,.016,.012)


def sash(F):
    # Cross the two lower folds under the tucked end.
    a = np.linspace(-np.pi,np.pi,24,endpoint=False)
    for y,tilt,off in [(.680,-.009,.014),(.625,-.009,.019),(.651,.016,.028)]:
        h = y + tilt*np.sin(2*a+.23)
        h-=.012*np.maximum(np.cos(a),0)**3
        p,n = F.T.on(h,a,off+.013*np.maximum(np.cos(a),0)**3)
        F.add("sash","hips","Red",*sweep(p,round_profile(7,.69)*.026,n,closed=True))
    u,v = np.meshgrid(np.linspace(-1,1,8),np.linspace(0,1,8))
    x = .045+.019*v+.040*u*(1-.37*v)
    y = .688-.120*v+.022*u*v**3
    z = .159+.036*np.sin(.40+v*2.65)-.009*u*u+.003*np.cos(6*u+v)
    F.cloth("knot","hips","Red",np.stack((x,y,z),-1),.030,65,(0,.65,0))


def panels(F,s):
    # The scales wrap the outside of each thigh, with a gap for the sash.
    for i,(top,low) in enumerate(((.554,.385),(.596,.468),(.635,.559))):
        u,v=np.meshgrid(np.linspace(0,1,10),np.linspace(0,1,5))
        y=top+(low-top+.016*u)*v
        drop=.62-y
        a=np.radians(-10+141*u)
        x=s*(.073+.14*drop+(.095+.11*drop+.012*i-.012*smoothstep(.528,.636,y))*np.sin(a))
        z=(.126+.045*drop+.012*i-.012*smoothstep(.54,.64,y))*np.cos(a)+.008
        g=np.stack([x,y,z],-1)
        c=(0,.50,0)
        F.plate("flap","tasset",g,"Leather",c,.009,("Edge","lbr",.013,.005),side=TAG[s])
        normals=surface_normals(g,c)
        for j in ([2,6] if i<2 else [1]):
            k=.72 if i<2 else .56
            p,n=at(g,j/9,k),unit(at(normals,j/9,k))
            if i==2:
                F.add("rivet","tasset","Steel",*dome(p,n,.006,.004,7,2),side=TAG[s])
            else:
                F.pyramid("stud","tasset","Steel",p,n,.020,.022,.016,side=TAG[s])


def mantle(F):
    keys=[(14,(.106,.920,.052),(.118,.828,.116)),
          (39,(.113,.933,.036),(.162,.820,.110)),
          (65,(.112,.951,-.003),(.254,.826,.089)),
          (95,(.089,.979,-.032),(.280,.838,-.022)),
          (134,(.074,.984,-.075),(.222,.818,-.139)),
          (157,(.040,.988,-.097),(.116,.790,-.167)),
          (180,(0,.988,-.099),(0,.741,-.179))]
    keys += [(360-a,(-x,y,z),(-u,v,w)) for a,(x,y,z),(u,v,w) in keys[-2::-1]]
    # Hand-plotted arcs across the shoulder, then down the back. Each station
    # is a root, a high point and a tip in mm. Mirror across the spine.
    from parts_curls import curl
    paths = [
        ((97,928,63),(130,921,128),(112,852,155)),
        ((108,943,70),(166,914,140),(160,813,147)),
        ((134,938,74),(223,914,132),(232,817,139)),
        ((173,947,50),(270,923,106),(294,842,132)),
        ((195,948,13),(289,929,69),(307,868,117)),
        ((193,955,-9),(286,938,-49),(302,836,-106)),
        ((175,954,-34),(260,916,-109),(275,796,-121)),
        ((118,947,-73),(198,895,-142),(195,787,-140)),
        ((82,923,-98),(138,865,-166),(146,777,-149)),
        ((37,925,-113),(95,855,-171),(66,763,-182)),
        ((11,913,-126),(50,839,-181),(14,727,-171)),
        ((94,942,72),(126,949,133),(97,886,166)),
        ((105,954,57),(170,952,133),(198,876,160)),
        ((115,954,46),(201,953,119),(257,884,123)),
        ((136,954,29),(239,963,87),(302,916,105)),
        ((155,964,0),(260,974,43),(295,943,129)),
        ((132,965,-34),(246,965,-62),(295,918,-142)),
        ((110,953,-69),(216,937,-114),(259,850,-150)),
        ((78,944,-95),(165,914,-154),(184,834,-185)),
        ((41,940,-114),(115,890,-181),(93,802,-192)),
        ((12,943,-120),(69,902,-189),(35,799,-199)),
        ((95,945,61),(145,974,105),(213,937,144)),
        ((98,965,43),(196,983,83),(266,945,112)),
        ((105,968,6),(202,996,28),(275,969,97)),
        ((96,973,-24),(193,995,-40),(273,960,-103)),
        ((89,962,-60),(172,975,-101),(238,917,-137)),
        ((63,952,-89),(132,951,-151),(181,894,-177)),
        ((36,953,-111),(107,937,-166),(138,860,-195)),
        ((10,953,-111),(64,934,-175),(80,868,-209)),
        ((92,966,17),(151,1002,57),(228,1001,95)),
        ((77,967,-17),(141,1007,-18),(232,1013,-45)),
        ((72,967,-53),(120,1000,-76),(175,1022,-105)),
        ((59,951,-91),(99,981,-135),(150,969,-171)),
        ((9,949,-109),(42,960,-166),(27,899,-210))]
    bunch=[]
    for s in (1,-1):
        cap=[]
        for i,path in enumerate(paths):
            p=np.array(path)*[s,1,1]*.001
            normal=unit((p[1]-[s*.11,.839,0])*[.6,.78,1])
            width=.049 if i<29 else .034
            # The outer fan rides on the humerus. Keep the roots beneath the neck ruff.
            outer=i in (2,3,4,5,6,13,14,15,16,17)
            if outer:
                p[0,0]=s*max(.177,abs(p[0,0]))
                p[1,1]+=.012
            (cap if outer else bunch).append(curl(p,width,width*.55,normals=normal,strip=(3*i+s)%8,
                              open_=True,steps=5 if i>=21 else 6,sides=5,root=.42,belly=.47,point=1.7))
        # Cover the moving seam between front and rear fans with a convex sweep.
        for path in [((180,974,12),(273,955,4),(291,878,-12)),
                     ((190,969,7),(281,960,34),(306,887,110)),
                     ((181,966,-12),(283,944,-49),(300,854,-114))]:
            p=np.array(path)*[s,1,1]*.001
            cap.append(curl(p,.065,.031,normals=(s,.8,0),strip=1,
                            steps=5,sides=5,root=.68,belly=.55,point=1.7))
        F.add("pelt","uarm","Fur",*[np.concatenate(q) for q in list(zip(*cap))[:3]],side=TAG[s],ao=.83)
    for y,tip in ((.885,.701),(.938,.786),(.974,.862)):
        p=np.array([(0,y,-.122),(0,(y+tip)/2,-.187),(0,tip,-.182)])
        bunch.append(curl(p,.052,.022,normals=(0,.25,-1),strip=3,open_=True,steps=6,sides=5))
    F.add("pelt","chest","Fur",*[np.concatenate(q) for q in list(zip(*bunch))[:3]],ao=.83)
    tufts(F,"fur",keys,((.36,.35,6),),w=.04,base=.74,bulge=.045,region="chest",steps=4)


def skin(F,name,region,side,fn,lo,hi,cell,count):
    p,n=field_mesh(fn,lo,hi,cell,count)
    F.add(name,region,"Skin",p,n,np.full(p.shape[:2]+(2,),.004),side=side)


def arm(F,s):
    t=TAG[s]
    a,b,c=[F.j(j+"_"+t) for j in ("uarm","farm","hand")]
    down=unit(b-a)
    out=unit(np.cross((0,0,1),down))*s
    front=unit(np.cross(down,out))*s
    axes=np.stack([out,down,front],1)
    def field(p):
        q=(p-a)@axes
        d=chain(p,[a,b,b+(c-b)*.16,b+(c-b)*.72],[.044,.053,.060,.038],.014)
        # Rear head of triceps sits higher than the biceps belly.
        for center,r in [((.016,.094,-.039),(.053,.061,.043)),
                         ((.006,.109,.048),(.060,.055,.050)),
                         ((.022,.005,.016),(.084,.064,.090))]:
            d=join(d,ball(q,center,r),.005)
        return d
    skin(F,"arm","sleeve",t,field,np.minimum(a,c)-.116,np.maximum(a,c)+.116,.005,870)


def free_hand(F):
    wrist=F.j("hand_l")
    def hand(p):
        q=p-wrist
        d=bone(q,(-.013,.066,-.024),(.007,.003,.003),.043,.040)
        d=join(d,ball(q,(.007,-.010,.008),(.036,.049,.060)),.012)
        for i,length in enumerate((.076,.090,.095,.086)):
            z=-.039+.029*i
            d=join(d,chain(q,[(.01,-.031,z),(.006,-.033-.55*length,z+.005+.002*i),
                               (-.017,-.031-length,z+.017+.003*i)],
                           [.015,.0125,.011],.006),.003)
        return join(d,chain(q,[(-.005,.007,.034),(-.029,-.020,.071),
                               (-.045,-.059,.080)],[.025,.020,.014],.007),.008)
    skin(F,"fingers","hand","l",hand,wrist-.145,wrist+.124,.0026,1310)


def breeches(F):
    hip,knee,ankle=[F.j(j+"_l") for j in ("thigh","shin","foot")]
    def field(q):
        p=mirror(q)
        x,y,z=np.moveaxis(p,-1,0)
        d=chain(p,[hip,(hip+knee)/2,knee,knee+.42*(ankle-knee)],
                [.065,.070,.084,.061],.013)
        w=y+.017*np.sin(33*x+18*z)+.010*np.sin(44*z-27*x)
        d-=.011*np.cos(116*w)*np.exp(-((y-.302)/.056)**2)
        return join(d,ball(p,(0,.561,0),(.129,.053,.106)),.026)
    p,n=field_mesh(field,(-.25,.157,-.15),(.25,.66,.16),.0055,1240)
    for s in (1,-1):
        keep=p.mean(1)[:,0]*s>0
        F.add("trousers","leg","Trousers",p[keep],n[keep],side=TAG[s])


def boot(F,s):
    t=TAG[s]
    an=F.j("foot_"+t)
    F.boot(s,(1.24,1.17,1.08),turn=3,toe="Toe",shaft=.067,tris=430)
    c=an*[1,0,1]
    for a in (-56,-23,23,56):
        n=unit(v3(math.sin(D(a)),.32,math.cos(D(a))))
        p=c+v3(.081*math.sin(D(a)),.057,.077+.078*math.cos(D(a)))
        F.add("toe_rivet","foot","Steel",*dome(p,n,.009,.007,7,2),side=t)
    a=np.linspace(.0,np.pi,13)
    lip=c+np.stack([-.082*np.cos(a),.043+.064*np.sin(a),.074+.017*np.sin(a)],-1)@rot((0,1,0),3*s).T
    F.add("welt","foot","Edge",*sweep(lip,round_profile(5)*.005,(0,0,1)),side=t)
    a=np.arange(18)*np.pi/9
    rows=[]
    for y,r in ((.093,.058),(.112,.071),(.123,.074),(.131,.067),(.145,.065),(.182,.076),(.224,.073)):
        rows.append(c+np.stack([r*np.sin(a),y+.009*np.cos(a+.4),r*np.cos(a)],-1))
    F.tube("shaft_fold","boot","Boot",rows,side=t)
    fur_cuff(F,"boot_fur",c,.255,.168,.071,.086,rows=((.31,.64,13),(-.04,.62,12)),
             w=.034,lean=19,hook=-.36,thick=.60,steps=5,base=.73,region="shin",side=t)


def axe_hand(F):
    """Keep the grip frame and thumb placement, clearing the inside of the fist for the haft."""
    _,center,axis=F.forearm_frame(-1)[:3]
    frame=F.bones["weapon"][1]
    wrist=unit((-axis@frame)*[.6,.45,1])*.052

    def grip(p):
        q=(p-center)@frame
        d,shade=closed_fist(q/1.26,wrist,.0165/1.26,False)
        inside=np.linalg.norm(q[...,[0,2]],axis=-1)-.0184
        return carve(d*1.26,inside,.002),shade

    p,n=field_mesh(lambda q:grip(q)[0],center-.103,center+.103,.00265,1160)
    tone=1-grip(p)[1][...,None]*np.array([.34,.48,.52])
    F.add("fist","hand","Skin",p,n,np.full(p.shape[:2]+(2,),.004),tone,side="r",ao=.9)

def cape(F):
    # Transverse sections, from the spine out to the folded return.
    v,u=np.meshgrid([0,.16,.35,.56,.76,.91,.975,1],np.linspace(-1,1,37),indexing="ij")
    a=abs(u)
    def along(values):
        return np.interp(v,[0,.16,.35,.56,.76,.91,.975,1],values)
    span=along([.175,.197,.229,.265,.291,.303,.307,.302])
    back=along([.165,.198,.213,.227,.231,.228,.224,.202])
    lip=along([-.115,-.109,-.092,-.052,-.023,-.021,-.032,-.053])
    ridge=np.cos(np.pi*(a*7.4+.13*np.sin(8*a+4*v)))
    fold=(.006+.020*v)*ridge
    x=span*np.interp(a,np.arange(19)/18,
        [0,.082,.169,.245,.328,.421,.500,.567,.625,.703,.779,.824,.858,.898,.949,.988,1,.975,.926])
    z=-back+(back+lip)*np.interp(a,np.arange(19)/18,
        [0,.004,.014,.020,.03,.04,.06,.074,.09,.11,.14,.19,.24,.32,.43,.61,.89,1,.90])
    x+=fold*np.sin(a*np.pi)*.75
    z-=fold*np.clip(1.3-a,0,1)
    # Gather the middle of the train, roll the hem inward and lift its corners.
    z+=.015*v**2*(1-smoothstep(.12,.47,a))
    y=.882-.690*v+v**3*(.036*a*a+.005*ridge)
    # Lift the return behind the outer edge.
    y+=.030*smoothstep(.975,1,v)
    y+=.008*v**4*np.sin(3*np.pi*a)**2
    # Double back within each pleat, with the tucked part higher than the face.
    turn=smoothstep(.36,1,v)
    x+=turn*np.interp(a,np.arange(19)/18,[0,0,.003,.009,.017,.018,-.003,-.021,-.021,-.012,0,.014,.025,.023,.011,0,0,0,0])
    z+=turn*np.interp(a,np.arange(19)/18,[0,0,0,-.009,-.024,-.023,-.007,-.006,-.004,-.009,-.012,-.018,-.019,.016,.034,.028,.006,0,0])
    y+=turn**3*np.interp(a,np.arange(19)/18,[0,0,0,0,.006,.010,.023,.034,.032,.016,0,0,.004,.021,.028,.019,.009,.006,.009])
    # Round the hem across each pleat without flattening its depth.
    for _ in range(2):
        y[:,1:-1]=.25*(y[:,:-2]+2*y[:,1:-1]+y[:,2:])
    grid=np.stack([np.sign(u)*x,y,z],-1)
    F.cloth_on_chain("cape","Cloak",grid,smoothstep(0,.35,v),.006,None,
                     tone=1-(1-ridge)*(.09+.15*v))
