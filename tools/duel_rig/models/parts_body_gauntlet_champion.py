"""Champion's parade armour, mantle and left gauntlet."""
from parts import *
from parts_props import turned_piece, stand_collar


def torso(F):
    F.trunk([(.51,.132,.115,.108),(.59,.124,.122,.100),(.65,.136,.128,.103),
             (.724,.154,.141,.116),(.78,.162,.141,.126),(.824,.151,.117,.120),
             (.872,.099,.085,.101)],power=2.2)
    F.cuirass(.563,.866,"Cloth",rows=10)
    F.trunk_plate("breast",.613,lambda a:.778+.00062*abs(a),-83,83,
                  mat="Dark",off=.009,trim=("Gold","t",.019,.007),rivets=[(.76,.24,.008)])
    # Close-set mail. Only the outer faces of the interleaved links show.
    def link(point,n,odd):
        up=v3(0,1,0)
        right=unit(np.cross(up,n))
        lift=np.cross(n,right)
        a=np.arange(6)*np.pi/3
        disk=right*np.cos(a[:,None])+lift*np.sin(a[:,None])
        g=np.array([point+disk*r+n*(h+odd*.0016*np.cos(a[:,None]))
                    for r,h in [(.009,.001),(.006,.005),(.003,.002)]])
        t=grid_tris(g,wrap_u=True)
        t=facing(t,np.broadcast_to(n,t.shape))
        F.add("mail","chest","Mail",t,corner_normals(t,68))
    for i,y in enumerate([.850,.837,.824,.811,.798,.785]):
        for u in np.arange(-30+i%2*3,59-i*5,6):
            q,n=F.T.on(np.array([y]),np.radians([u]),.003)
            link(q[0],n[0],(-1)**i)
    for i,y in enumerate([.878,.865,.852]):
        for u in np.arange(127+i%2*4,236,8):
            n=v3(np.sin(D(u)),0,np.cos(D(u)))
            link(v3(0,y,-.014)+n*.105,n,(-1)**i)
    F.belt(.598,w=.048,off=.012,size=(.037,.029))
    stand_collar(F,.827,.917,(.101,.106),(.108,.103),-.014,open_=2,
                 open_top=3,mat="Cloth",trim=("Gold",.011,.005),notch=.030,back_up=.013)
    # Two rolled folds across the shoulder blades, then hanging flutes.
    u,v=np.meshgrid(np.linspace(-1,1,29),np.r_[np.linspace(0,.24,15),np.linspace(.33,1,6)])
    sag=(1-u*u)**1.5
    a=1.32*u
    groove=(.5-.5*np.cos(np.pi*(5.2*u+.13*np.sin(3*u+2*v))))**1.3
    pleat=(.42-groove)*(.004+.032*smoothstep(.23,.83,v))
    roll=np.sin(np.pi*np.minimum(2,v*(2/.24)))**2
    x=(.150+.104*v+pleat*.28+.009*roll)*np.sin(a)
    y=.896-.690*v-(.043+.090*np.sin(np.pi*v)+.018*np.sin(np.pi*np.minimum(1,v/.30)))*sag
    y+=.019*v**3*sag+.001*v**3*groove
    z=.048+.015*(1-v)+(.075+.062*np.sin(v*1.86)+pleat)*np.cos(a)
    z+=.022*roll*(1-u**4)+.017*sag*(1-v)**4
    z+=.036*np.sin(a)**4*np.sin(np.pi*v)**2
    y+=.012*np.sin(2*np.pi*np.minimum(2,v*(2/.24)))*(1-u**4)
    z+=.029*v**2-.023*smoothstep(.12,.28,v)*smoothstep(.64,.32,v)
    g=np.stack([x,y,-z],-1)
    shade=1-.31*groove*v-.71*(1-u**4)*(1-roll)**2*smoothstep(.32,.22,v)
    F.cloth_on_chain("cape","Cloak",g,smoothstep(.02,.29,v),.008,
                     ("Gold","b",.036,.004),tone=shade)
    # Fan from the medal, with a convex belly and shallow creases.
    u,v=np.meshgrid(np.linspace(0,1,15),np.linspace(0,1,19))
    angle=-51+(131-28*v**2)*u-26*v*np.sin(np.pi*u)
    top=.824-.136*u+.019*np.sin(np.pi*u)
    low=.794-.178*(1-(1-u)**3.7)
    y=top*(1-v)+low*v
    p,n=F.T.on(y,np.radians(angle))
    fold=(.5+.5*np.cos(6*np.pi*v))**2
    fullness=.024+.015*np.sin(np.pi*v)-.010*fold
    g=p+n*(fullness*(1-u**12)*(.70+.30*smoothstep(0,.24,u)))[...,None]
    # Deepen the narrow valleys towards the gathered end.
    t,norm=sheet(g,.007,back=False,crease=78,center=(0,.70,0))
    nearest=np.linalg.norm(t.reshape(-1,1,3)-g.reshape(1,-1,3),axis=-1).argmin(1)
    tone=(1-.52*fold).ravel()[nearest].reshape(t.shape[:2])
    F.add('sash','torso','Cloak',t,norm,col=np.repeat(tone[...,None],3,-1))
    ax,out,fwd=F.shoulder_frame(-1,lean=(.49,.86,0))
    center=F.j("uarm_r")
    a=np.linspace(0,2*np.pi,24,endpoint=False)
    g=[]
    for t in np.linspace(0,1,19):
        r=(.116+.017*abs(np.sin(t*3*np.pi))**.78)*np.sin(t*2.08)
        h=(.095+.017*abs(np.sin(t*3*np.pi))**.78)*np.cos(t*2.08)
        # Lift the folds between the clasp and the outside of the arm.
        arch=.026*np.cos(a)*t-.035*np.sin(a)**2*t
        g.append(center+ax*(h+arch[:,None])+(out*np.cos(a[:,None])+fwd*np.sin(a[:,None]))*r)
    F.tube("mantle","pauldron","Cloak",np.array(g),crease=55,side="r")


def left_hand(F):
    c=F.j("hand_l")
    def glove(name,levels,count=10):
        a=np.arange(count)*2*np.pi/count
        g=np.array([c+np.stack([x+w*np.cos(a),0*a+y,z+d*np.sin(a)],-1)
                    for x,y,z,w,d in levels])
        F.tube(name,"hand","Glove",g,side="l")
    glove("palm",[(-.016,.095,0,.035,.040),(-.007,.055,0,.046,.059),
                  (.004,.014,0,.044,.069),(.006,-.013,0,.039,.067),
                  (.004,-.028,0,.024,.057),(0,-.03,0,.001,.001)],16)
    for i,length in enumerate([.098,.106,.102,.087]):
        z=.051-.034*i
        # Tilt the end rings with the curl so the pad keeps its thickness.
        g=[]
        a=np.arange(10)*np.pi/5
        for x,t,r,bend in [(.010,.10,.017,0),(.014,.33,.017,0),(.013,.55,.016,.16),
                           (.008,.70,.016,.43),(-.001,.82,.016,.68),
                           (-.008,.89,.014,.78),(-.013,.935,.009,.82),(-.016,.96,.001,.85)]:
            g.append(c+np.stack([x+r*np.cos(a)*np.cos(bend),
                     -length*t-r*np.cos(a)*np.sin(bend),z+.003*t*t+r*np.sin(a)],-1))
        F.tube("finger","hand","Glove",g,side="l")
    glove("thumb",[(-.014,.048,.030,.023,.018),(-.022,.020,.056,.025,.022),
                   (-.017,-.012,.082,.024,.022),(-.018,-.050,.100,.022,.020),
                   (-.024,-.072,.098,.018,.017),(-.029,-.081,.092,.012,.012),(-.031,-.085,.089,.001,.001)])
    u=np.linspace(-1,1,13)
    g=np.array([c+np.stack([x-.027*u**2,y+u*.005,d*u],-1)
                for y,x,d in [(.065,.038,.052),(.054,.044,.062),(.019,.055,.071),
                              (-.012,.054,.071),(-.020,.050,.069)]])
    F.plate("hand_plate","hand",g,"Dark",c,thick=.010,side="l",back=True,
            rivets=[(u,.54,.013) for u in (.17,.50,.83)])


def arms(F):
    for s in (1,-1):
        F.shoulder_plate("lame",s,[(.080,.003),(.084,-.044),(.089,-.088)],
                         (-151,151),center=(.026,0,0),region="lame",nv=4,mat="Dark",lean=(.06,1,0),
                         dip=lambda q:-.017*np.sin(np.radians(q))**2+.010*np.cos(np.radians(q)),
                         trim=("Gold","b",.018,.007))
        if s>0:
            F.shoulder_plate("pauldron",s,[(.001,.084),(.055,.071),(.090,.032),(.108,-.034)],
                             (-136,118),closed=True,lean=(.29,.96,0),mat="Dark",
                             dip=lambda q:-.027*np.sin(np.radians(q))**4+.047*np.cos(np.radians(q))+.035*smoothstep(98,116,q),
                             trim=("Gold","br",.024,.009))
        F.arm(s,mat="Cloth",r=(.071,.064,.058,.046),to=.68 if s>0 else .61,tris=400)
        if s<0:
            F.vambrace(s,r=(.075,.067,.056,.053),crest=.015,end=.72,
                       trims=(("Gold",.023,.007),("Gold",.018,.006)),mat="Steel")
            F.fist(s,"Glove",1.08)
            continue
        el,wr,fa=F.forearm_frame(s)[:3]
        out=unit(np.cross((0,0,1),fa))
        across=np.cross(fa,out)
        a=np.linspace(0,2*np.pi,24,endpoint=False)
        g=[]
        for k,r in [(0,.084),(.17,.082),(.36,.076),(.64,.071),(.85,.067),(1,.068)]:
            h=.158*k-(1-k)*(-.007+.022*np.cos(a))
            g.append(el+fa*h[:,None]+r*(out*np.cos(a[:,None])+across*np.sin(a[:,None])))
        g=np.array(g)
        F.tube("vambrace","farm","Dark",g,inside=2,side="l",
               trims=[(0,"Gold",.021,.008),(-1,"Gold",.018,.007)])
        for k in (.34,.68):
            for j in (-4,0,4):
                p=at(np.concatenate([g,g[:,:1]],1),j%24/24,k)
                n=unit(p-el-fa*((p-el)@fa))
                if j:
                    F.add("stud","farm","Gold",*dome(p-n*.002,n,.012,.009,10,2),side="l")
                else:
                    turned_piece(F,"spike","farm","Gold",
                                 [(.023,-.006),(.023,.004),(.021,.009),(.003,.059),(.0005,.061)],
                                 p,unit(n-fa*.12),14,side="l")
        left_hand(F)


def knee_shell(F,kn,tag):
    # The upper return wraps back against the thigh. The lower point
    # overlaps the greave, keeping both rims close through flexion.
    half=spline(np.array([(0,.072),(.037,.056),(.069,.018),
                          (.068,-.015),(.038,-.049),(0,-.070)]),np.linspace(0,1,13))
    line=np.concatenate([half,(half*[-1,1])[-2:0:-1]])
    x,y=(line[None]*np.array([1,.82,.55,.28,.01])[:,None,None]).transpose(2,0,1)
    z=.091*np.sqrt(1-(x/.100)**2)-.047*np.maximum(y/.072,0)**2.5
    z-=.016*np.maximum(-y/.070,0)**1.5
    z+=.020*np.cos(19*y)*(.6+np.maximum(0,1-abs(x)/.067))
    g=kn+np.stack([x,y,z],-1)
    g=np.concatenate([g[:1]-v3(0,0,.021),g])
    ahead=unit(g-kn)
    t=facing(grid_tris(g,wrap_u=True),grid_tris(ahead,wrap_u=True))
    F.add('knee_cap','kneecap','Steel',t,corner_normals(t,40),side=tag)
    tangent=unit(np.roll(g[1],-1,0)-np.roll(g[1],1,0))
    inward=unit(g[2]-g[1])
    n=unit(np.cross(tangent,inward))
    n=np.where((n*ahead[1]).sum(-1,keepdims=True)<0,-n,n)
    F.add('knee_cap_trim','kneecap','Gold',*rim(g[1],inward,n,.014,.006,closed=True,sink=.009),side=tag)


def legs(F):
    F.trousers("Cloth",hip_r=(.124,.052,.099),r=(.050,.069,.050,.032),folds=.001,tris=870)
    for s in (1,-1):
        for upper in (False,True):
            # Flatten the fronts and round the sides over the outer thigh.
            # Keep the inner corners low enough to slip below the sash.
            a=np.radians(np.linspace(17,122,13))
            x,z=np.sin(a),np.cos(a)
            scale=(abs(x)**3.6+abs(z)**3.6)**(-1/3.6)
            g=[]
            for k in np.linspace(0,1,6):
                if upper:
                    y=.579-(.107-.014*x)*k
                    width=.150+.042*k
                    depth=.111+.009*k
                else:
                    y=.502-(.096-.012*x)*k
                    width=.178+.030*k
                    depth=.101+.021*k
                g.append(np.stack([s*width*x*scale,y,depth*z*scale],-1))
            F.plate("tasset","tasset",np.array(g),"Dark",(0,.50,0),side=TAG[s],
                    back=True,trim=("Gold","lb",.017,.006),
                    rivets=[(.20,.49,.010)] if upper else ())
        # The opening rises over the instep and drops behind the heel.
        tag=TAG[s]
        kn,an=F.j("shin_"+tag),F.j("foot_"+tag)
        a=np.linspace(-np.pi,np.pi,20,endpoint=False)
        g=[]
        for t in np.linspace(0,1,6):
            y=(kn[1]-.067*np.maximum(0,1-abs(a)/1.40))*(1-t)+(.119+.066*np.maximum(np.cos(a),0)**1.40-.002*np.maximum(-np.cos(a),0))*t
            r=np.interp(y,[.08,.13,.18,.245,.31],[.081,.077,.070,.078,.079])
            center=an+(kn-an)*((y-an[1])/(kn[1]-an[1]))[:,None]
            g.append(center+np.stack([r*np.sin(a),0*a,(r+.005)*np.cos(a)],-1))
        F.tube("greave","shin","Steel",np.array(g),inside=2,side=tag,
               trims=[(0,"Gold",.025,.007),(-1,"Gold",.024,.007)])
        knee_shell(F,kn,tag)
        # Rounded underplates close the articulation behind the knee and ankle rims.
        for name,joint,region,mat,r in [('poleyn',kn+v3(0,0,.012),'shin','Steel',(.079,.076,.098)),
                                        ('ankle',an,'foot','Boot',(.073,.087,.075))]:
            b=np.linspace(.08,np.pi-.08,7)[:,None]
            g=joint+np.stack([np.sin(b)*np.sin(a),np.cos(b)+0*a,np.sin(b)*np.cos(a)],-1)*r
            F.tube(name,region,mat,g[:,::2] if name=="ankle" else g,side=tag)
        # A turned upper lip covers the fabric edge as the thigh flexes.
        rings=[]
        for h,r in [(.066,.064),(.066,.071),(.060,.074),(.024,.076),(-.006,.070)]:
            rings.append(kn+np.stack([r*np.sin(a)-s*h*.07,0*a+h,r*np.cos(a)-.13*h],-1))
        F.tube('poleyn','thigh','Steel',np.array(rings),side=tag)
        F.boot(s,(1.29,1.23,1.15),turn=3,shift=.022,shaft=.013,toe=None,tris=390)
        # Domed sabaton with a long, slanted return along each side.
        m=rot((0,1,0),3*s)
        origin=an*[1,0,1]+v3(0,0,.022)
        g=[]
        b=np.linspace(0,np.pi,13)
        for t in np.linspace(0,1,7):
            r=np.cos(t*1.545)**.78
            g.append(origin+np.stack([-.086*np.cos(b)*r,.036+.084*np.sin(b)*r,
                         .031+.036*np.sin(b)*(1-t)**2+.129*np.sin(t*1.57)+0*b],-1)@m.T)
        F.add("toe_cap","foot","Silver_",*sheet(np.array(g),.005,crease=65,back=False,
              center=origin+v3(0,.02,.07)),side=tag)
        a=np.linspace(-1.57,1.57,16)
        m=rot((0,1,0),3*s)
        path=an*[1,0,1]+v3(0,.052,.022)+np.stack([.088*np.sin(a),.003*np.cos(a),.031+.132*np.cos(a)],-1)@m.T
        n=np.stack([np.sin(a),0*a,np.cos(a)],-1)@m.T
        F.add("toe_edge","foot","Gold",*sweep(path,bar(.026,.007,.3),n,crease=50),side=tag)
    F.tabard(.578,.364,point=.055,half=(.041,.067),
             z=([.31,.40,.52,.58],[.160,.154,.147,.125]),mat="Cloak",
             trim=("Gold",.018,.006),gem=None)
