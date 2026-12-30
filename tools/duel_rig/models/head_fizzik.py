"""Fizzik. Coordinates are lateral distance, row and column on a 620 px profile."""
import numpy as np
from PIL import Image
from parts_profile import Profile
from parts import grid_tris, unit, sweep, dome, bar, spline
from kit import frames, corner_normals
from face_drawn import pick

# Not much larger than the old head and over the shoulders like it, or his own flask covers it when he falls.
SIZE, BACK, DOWN = .88, .070, .062


def build_head(F, H):
    k = .000915 * SIZE
    reg = [(0, 0), (620, 430)]
    p = Profile(F.M, 'fizzik', (194,369,1.62), (290,370), H.place((0,.879,-.042))+[0,.030-DOWN,.075-BACK],
                k, (204,174,57), (112,76,65), (reg,reg))
    # The base stays inside the collar. Only the upper rings follow
    # the forward-set jaw. Use the original neck weighting region.
    a=np.arange(24)*np.pi/12
    rings=np.array([np.stack((rx*np.sin(a),y+0*a,z+rz*np.cos(a)),-1)
                    for y,z,rx,rz in [(.755-DOWN,.065-BACK,.055,.071),(.701-DOWN*.6,.038-BACK*.7,.05,.071),
                                      (.666,-.011-BACK*.3,.043,.056),(.638,-.030,.044,.041),
                                      (.606,-.030,.047,.042)]])
    neck=grid_tris(rings,True,True)
    F.add('neck','neck','Skin',neck,corner_normals(neck),np.full(neck.shape[:2]+(2,),.004),ao=.5)
    # Stations along the brow, orbital rim and jaw. Keep the hooked part
    # separate so the expressions can change behind its free end.
    rows = [
        (78,4,335,335,335,336,337,341),
        (87,62,267,270,276,303,340,408),
        (105,100,222,226,242,275,339,448),
        (134,128,193,196,216,259,337,479),
        (170,144,171,174,192,246,326,492),
        (202,149,160,162,177,233,313,496),
        (213,149,155,159,176,236,310,495),
        (225,148,151,152,166,245,303,494),
        (234,147,148,150,164,241,298,493),
        (243,146,147,149,164,236,295,490),
        (253,145,148,153,170,231,293,488),
        (267,143,154,167,182,223,289,483),
        (280,141,158,171,186,224,285,475),
        (290,140,157,171,186,225,285,470),
        (298,139,156,170,184,222,283,464),
        (305,138,155,168,181,218,279,457),
        (318,136,153,158,171,211,269,444),
        (333,131,150,154,168,210,263,427),
        (349,122,146,151,167,207,261,407),
        (362,114,144,150,170,214,266,383),
        (377,105,144,152,178,221,270,353),
        (386,101,143,152,181,224,272,337),
        (391,99,144,154,183,226,273,328),
        (395,97,154,161,184,228,272,321),
        (400,95,152,158,182,229,271,315),
        (405,92,151,158,182,229,270,308),
        (416,87,156,160,183,228,266,294),
        (428,81,156,159,177,216,264,298),
        (445,66,154,157,171,205,241,275),
        (459,48,157,159,169,197,216,241),
        (469,27,166,168,176,188,197,212),
        (472,1,178,178,178,178,179,180)]
    y,w,r,b,m,o,t,h = np.array(rows).T[:,:,None]
    f=np.array([0,.07,.14,.20,.26,.34,.42,.5,.58,.66,.74,.81,.865,.91,.95,.98,1])
    x=w*f
    d=np.array([np.interp(f,[0,.18,.49,.84,.94,.985,1], [R,B,M,O,O+.31*(T-O),O+.64*(T-O),T])
                for _,_,R,B,M,O,T,_ in rows])
    d[:,1:-1]=.6*d[:,1:-1]+.2*(d[:,:-2]+d[:,2:])
    # Leave the bare dome visible between the combed ridges at the back.
    h=h+np.interp(y,[78,105,150,210,245],[0,-16,-28,-27,-8])
    # Rounded orbit with a receding outer canthus and forward iris plane.
    blend=np.clip((49-abs(y-287))/23,0,1)*np.clip((132-x)/30,0,1)*np.clip((x-12)/21,0,1)
    socket=173+.24*(x-38)+.008*(x-38)**2+.006*(y-287)**2
    d+=blend*(socket-d)
    arch=214+.008*(x-77)**2
    d-=11*np.exp(-((y-arch)/16)**2)*np.clip((132-x)/24,0,1)*np.clip((x-12)/17,0,1)
    lip=394-16*(x/72)**3
    d+=np.exp(-((y-lip)/4)**2)*np.clip((82-x)/12,0,1)*4
    d+=np.exp(-((y-386)/23)**2)*np.exp(-((x-68)/13)**2)*6
    a=np.linspace(0,np.pi/2,14)[1:]
    X=np.c_[x,w*np.cos(a)]
    D=np.c_[d,t+(h-t)*np.sin(a)]
    U=np.c_[x,w+115*a]
    def mirror(z):
        return np.c_[-z[:,1:][:,::-1],z]
    G=np.stack((mirror(X),np.broadcast_to(y,mirror(X).shape),np.c_[D[:,1:][:,::-1],D]),-1)
    uv=np.stack((512+mirror(U)*1.33,530+(G[...,1]-120)*1.33),-1)
    uv[...,1]=uv[...,1].clip(530,1020)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)
    # Feather out the painted silhouette inside the sideburns.
    Y,X=np.mgrid[:494,:1024]
    z=120+(Y+.5)/1.33
    lateral=(X+.5-512)/1.33
    u=abs(lateral)
    X=192+lateral/1.62
    Y=360+(z-290)/1.62
    ax=abs(X-192)
    row=Y+9
    edge=np.interp(row,[305,320,338,365,388,410,435,450,470],[63,72,81,84,78,71,63,50,26])
    fade=lambda v: np.clip(v,0,1)
    feather=np.interp(row,[340,375,400,425,450],[10,9,24,15,19])
    alpha=fade((edge-ax)/feather)*fade((row-302)/10)*fade((470-row)/9)
    alpha=alpha*alpha*(3-2*alpha)
    skin=np.array([245,207,54])
    for i,tile in enumerate(p.atlas):
        src=np.asarray(p.sheet.crop((384*i,0,384*i+384,768)),float)
        rgb=pick(src,row,X+2)
        # Suppress the painted outer jaw shadow before the surface turns
        # into the ear, preserving lip corners and expression creases.
        outside=fade((ax-49)/14)*fade((row-388)/12)
        outside+=fade((ax-27)/16)*fade((row-435)/18)
        pigment=skin+(rgb-skin)*(alpha*(1-.86*fade(outside)))[...,None]
        # The rear of the skull has its own unmarked skin.
        def ink(color,mask):
            pigment[:]+=(np.asarray(color)-pigment)*fade(mask)[...,None]
        if i==0:
            # Lid, limbal rim, pupil and reflected light on the orbital surface.
            # Extend the temple point past the front portrait cutout.
            arch=214+.012*(u-84)**2
            t=fade((u-20)/109)
            half=14*np.sin(t*np.pi)**.7*(1.22-.5*t)
            ink(skin,fade((u-8)/11)*fade((54-abs(z-arch))/18)*fade((261-z)/9))
            ink([137,91,21],.65*np.exp(-((z-arch-10)/16)**2)*fade(half/7))
            shade=fade((z-arch+6)/12)
            ink(np.array([111,62,66])-shade[...,None]*[45,29,27],
                (half+.7-abs(z-arch))*fade(half))
            e=(u-69)/36
            v=(z-287+4*e)/29
            radius=np.hypot(e,v)
            ink(skin,fade((1.46-radius)*5)*fade((z-251)/9))
            ink([64,32,28],(1.10-.088*v-radius)*10)
            ink(np.array([255,241,225])-35*radius[...,None]**4,(.98-radius)*13)
            iris=np.hypot((u-55)/14,(z-290)/16)
            ink([60,24,16],(1.06-iris)*14)
            ink(np.stack([184+40*v,88+42*v,20+12*v],-1),(.88-iris)*13)
            ink([25,11,17],(.59-iris)*10)
            ink([255,255,255],(4.8-np.hypot(lateral-np.sign(lateral)*54+6,z-282)))
            seam=z-(394-16*(u/72)**3)
            ink(skin,fade((88-u)/13)*fade((32-abs(seam))/12))
            ink([255,225,85],np.exp(-((seam-6)/4)**2)*fade((74-u)/12))
            ink([64,28,9],(3.6-abs(seam))*fade((74-u)/5))
            ink([113,65,14],(2-abs(u-72+.06*(z-378)**2))*fade((9-abs(z-378))/4))
        if i==1:
            # The effort tile uses the turnaround's open, fanged smile.
            top=385-24*(u/80)**2
            bottom=427-67*(u/80)**3
            ink(skin,fade((92-u)/10)*fade((z-341)/10)*fade((445-z)/9))
            gap=np.minimum(z-top,bottom-z)
            ink([110,56,14],(gap+5)/4)
            ink([62,18,22],gap+2)
            ink([206,75,69],np.minimum(gap,15-np.hypot(u*.36,z-427)))
            ink([255,238,206],np.minimum(gap,26-abs(u-43)*1.75-(z-top)))
            ink([255,227,198],np.minimum(gap,14-abs(u-26)*1.8-(bottom-z)))
        if i in (1,2):
            # Cover the original painted nostrils behind the free hook.
            ink(skin,fade((45-u)/8)*fade((z-319)/8)*fade((362-z)/5))
        if i==2:
            ink([110,57,20],.55*np.exp(-((z-443)/5)**2-(u/37)**2))
        tile.paste(Image.fromarray(np.uint8(np.clip(pigment,0,255))),(0,530))
        tile.paste(p.side.crop((0,0,580,520)),(400,0))
    def loft(name,sections,paint,n=24,tint=1,mat="Skin"):
        a=np.arange(n)*2*np.pi/n
        Y,W,B,E=np.array(sections).T[:,:,None]
        G=np.stack((W*np.sin(a),Y+0*a,(E+B)/2-(E-B)/2*np.cos(a)),-1)
        if name=='mane':
            G=comb(G)
        Q=grid_tris(G,True,True)
        p.add(name,p.world(Q),paint(Q)/1024,mat,tint=tint)

    side=lambda q: np.stack((400+q[...,2],q[...,1]),-1)
    # The nose island follows height and lateral distance so the undersides
    # of both nostrils remain dark when seen from in front.
    yy,xx=np.mgrid[:400,:360]
    nose_x=abs(xx-180)/4
    nose_y=yy/3+265
    crease=nose_y-(374-.77*nose_x)
    color=np.broadcast_to([255.,215.,58.],(400,360,3)).copy()
    color+=np.exp(-(nose_x/10)**2)[...,None]*[0,12,33]
    color-=(np.exp(-((crease-1)/4)**2)*fade((34-nose_x)/6))[...,None]*[114,128,45]
    color-=(np.exp(-((crease+1)/4)**2-((nose_x-25)/7)**2))[...,None]*[53,46,11]
    for tile in p.atlas:
        tile.paste(Image.fromarray(np.uint8(color)),(20,60))
    def nose(q):
        return np.stack((200+4*q[...,0],60+3*(q[...,1]-265)),-1)
    loft('hook',[(278,1,159,167),(287,10,157,181),(294,14,146,185),
         (305,18,130,186),(320,22,114,184),(337,25,103,180),
         (350,24,97,174),(356,22,94,153),(361,17,92,125),
         (368,9,90,113),(374,1,94,101)],
         nose)
    # The wing sits across the joint of the hook and cheek.
    for s in (-1,1):
        a=np.arange(16)*np.pi/8
        t=np.linspace(0,np.pi,9)[:,None]
        G=np.stack((s*(20+12*np.sin(t)*np.sin(a)),
                    348-13*np.cos(t)+5*np.sin(t)*np.cos(a),
                    145-23*np.sin(t)*np.cos(a)),-1)
        Q=grid_tris(G,s>0,True)
        p.add('ala',p.world(Q),nose(Q)/1024)
    # Folded ears. Each station follows the top rim and the lobe in
    # both views. Recess the bowl diagonally toward the back of the head.
    ear=np.array([(108,284,275,381),(127,308,268,390),(148,328,258,397),
                  (168,351,250,396),(188,376,244,386),(208,398,241,372),
                  (229,419,241,352),(250,441,241,329),(266,461,244,313),
                  (280,482,250,302),(292,505,261,296),(301,520,273,293),(305,526,284,290)])
    for s in (-1,1):
        x,d,top,low=ear.T[:,:,None]
        u=np.array([0,.05,.12,.185,.23,.32,.48,.64,.78,.92,1,.92,.72,.47,.21,.06])
        depth=np.array([0,-8,-13,-14,-12,-4,10,14,6,-1,0,10,24,32,25,13])*(low-top)/145
        G=np.stack((s*(x-depth*.57+10*((x-108)/197)**2),top+(low-top)*u,d+depth*.72),-1)
        Q=grid_tris(G,s>0,True)
        tex=side(Q)
        back=(np.arange(len(Q))%len(u))>=10
        tex[back]=[625,192]
        p.add('ear',p.world(Q),tex/1024,tint=np.where(back[:,None,None],1.36,1))
    # Pigment follows each taper, independent of the viewing direction.
    v,u=np.mgrid[:256,:256]/255
    light=.73+.29*np.sin(np.pi*u)+.065*np.cos(4*np.pi*u+v*3)
    light+=.035*np.sin(9*np.pi*u-2*v)+.028*np.cos(34*u+v)
    light*=.82+.22*np.sin(np.pi*v)
    colors=np.array([[151,105,91],[188,134,114],[240,177,148],[98,64,56]])
    Image.fromarray(np.vstack([np.uint8(np.clip(light[...,None]*c,0,255)) for c in colors])).save(F.picture('fizzik_hair.png'))
    def comb(points):
        # Sweep the low ends behind the rotating collar clearance plane.
        end=fade((points[...,1]-344)/74)*fade((467-points[...,2])/87)
        return points+end[...,None]*np.array([0,-7,43])

    def lock(path,width,thick,normal,shade=0,steps=10):
        t=np.linspace(0,1,steps)
        # Keep the lower tier behind the concha until it clears the lobe.
        if path[0][1] in (253,279):
            path=[(x*(1-.21*fade((385-y)/38)*fade((433-d)/50)),y,d) for x,y,d in path]
        line=spline(np.array(path,float),t)
        C=p.world(comb(line) if path[0][1] in (253,279) else line)
        _,N,B=frames(C,normal)
        a=np.arange(8)*np.pi/4
        env=np.interp(t,[0,.18,.42,.66,.85,1],[.4,.94,1,.82,.5,.012])
        G=C[:,None]+k*env[:,None,None]*(B[:,None]*width*np.cos(a)[:,None]+N[:,None]*thick*np.sin(a)[:,None])
        uv=np.stack((np.broadcast_to(.5+.48*np.cos(a),G.shape[:2]),
                     np.broadcast_to((shade+.02+.96*t[:,None])/4,G.shape[:2])),-1)
        Q=grid_tris(G,False,True)
        R=grid_tris(np.broadcast_to(C[:,None],G.shape),False,True)
        rev=(np.cross(Q[:,1]-Q[:,0],Q[:,2]-Q[:,0])*(Q-R).mean(1)).sum()<0
        p.add('lock',grid_tris(G,rev,True),grid_tris(uv,rev,True),'Hair')
    loft('mane',[(235,1,380,381),(247,150,311,504),(290,151,309,498),
         (342,135,316,468),(386,104,327,424),(413,56,346,390),(427,2,359,361)],
         lambda q:np.broadcast_to([512,896],q.shape[:2]+(2,)),mat='Hair')
    for j in range(-4,5):
        f=j/4
        b=abs(f)
        lock([(f*68,134,223+43*b),(f*86,93+36*b*b,272),
              (f*93,82+28*b*b,315),(f*92,91+28*b*b,349),
              (f*95,102+27*b*b,371)],24,15,(f,1,-.18),1,9)
    for s in (-1,1):
        # Arc from the top centre to the strap. Outer ridges overlap
        # the pale crest and taper into the leather edge.
        for j in range(4):
            b=j/3
            lock([(s*(19+43*b),85+33*b,309),
                  (s*(39+52*b),89+34*b,362-6*b),
                  (s*(90+17*b),120+27*b,421-28*b),
                  (s*(114+24*b),169+28*b,472-42*b),
                  (s*(128+14*b),242+3*b,484-50*b)],24,17,(s*.78,.6,-.52),1,12)
        for j in range(4):
            a=(j+.5)*np.pi/8
            q,r=np.sin(a),np.cos(a)
            lock([(s*138*q,253,336+142*r),(s*148*q,301,352+132*r),
                  (s*150*q,345-24*r,395+88*r),(s*145*q,385-15*r,373+81*r),
                  (s*124*q,421-5*r**3,380+43*r)],39,22,(s*q,0,-r),0)
        for j in range(3):
            a=(j+.55)*np.pi/6
            q,r=np.sin(a),np.cos(a)
            lock([(s*138*q,279,353+135*r),(s*154*q,319,356+145*r),
                  (s*103*q,366-12*r,362+134*r),(s*9*q,424+5*r,383+55*r)],
                 35,20,(s*q,0,-r),0,10)
        for path,w in [
            ([(131,218,356),(148,231,332),(151,233,302),(146,234,273)],21),
            ([(135,241,359),(149,257,328),(149,270,294),(142,291,265)],19),
            ([(137,258,340),(151,279,310),(148,303,282),(141,324,262)],17),
            ([(129,274,326),(149,310,299),(149,343,283),(142,371,276)],17)]:
            lock([(s*x,y,d) for x,y,d in path],w,14,(s,0,.25),1)
        lock([(s*13,439,173),(s*20,456,165),(s*21,473,159),(s*19,488,167)],14,13,(0,0,1),2)
    lock([(0,431,163),(0,453,157),(0,475,150),(0,507,163)],22,17,(0,0,1),2)

    strap=np.array([(0,148,254),(72,152,264),(114,154,285),(145,163,316),
                    (157,181,345),(164,214,391),(153,248,438),(119,265,477),
                    (68,271,496),(0,273,501)])
    right=spline(strap,np.linspace(0,1,37))
    C=p.world(np.vstack((right,right[-2:0:-1]*[-1,1,1])))
    N=unit((C-p.world([0,245,340]))*[1,.38,1])
    F.add('strap','head','Strap',*sweep(C,bar(67*k,15*k,.26),N,closed=True,crease=42))
    for i in (16,28,36,44,56):
        F.add('stud','head','Gold',*dome(C[i]+N[i]*15*k,N[i],20*k,13*k,14,3))
    for s in (-1,1):
        # Closed leather seats under the brass barrels.
        n=unit(np.array([.53*s,.92,.72]))
        c=p.world([70*s,132,246])
        lateral=unit(np.cross([0,1,0],n))
        up=np.cross(n,lateral)
        a=np.arange(28)*np.pi/14
        axis=np.cos(a)[:,None]*lateral+.95*np.sin(a)[:,None]*up
        def barrel(name,mat,section,tint):
            G=np.array([c+k*(n*h+axis*r) for h,r in section])
            p.add(name,grid_tris(G,False,True),mat=mat,tint=tint,crease=38)
        barrel('seat','Strap',[(-28,0),(-24,73),(-18,82),(-3,84),(6,81),(7,0)],.55)
        barrel('barrel','Gold',[(4,76),(9,79),(40,79),(46,76),(47,68),(43,65),(25,65)],.78)
        barrel('glass','Lens',[(31,67),(36,48),(39,22),(40,0)],1.18)
        for direction in axis[1::4]:
            F.add('rivet','head','Gold',*dome(c+k*(n*23+direction*79),unit(direction),7*k,5*k,9,2))
    F.add('bridge','head','Strap',*sweep(p.world([[-24,133,223],[0,130,219],[24,133,223]]),
          bar(39*k,22*k,.26),[0,.65,.76],crease=42))
    p.finish()
