"""Cavalier portrait. Dimensions in the 680-square side study (x lateral, y down, d back)."""
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, spline, sweep, frames, round_profile, unit, outward, dome
from parts_profile import Profile


def build_head(F, H):
    scale = H.s*.103/135
    reg = [(0, 0), (680, 430)]
    class Portrait(Profile):
        def add(self,name,points,uv=None,**kwargs):
            if name=='head':
                # Flatten the iris plane before the cheek turns away.
                x,y,d=((points-self.origin)/[scale,-scale,-scale]+[0,380,230]).transpose(2,0,1)
                eye=np.clip((22-abs(y-380))/11,0,1)*np.clip((236-d)/25,0,1)
                d+=eye*np.interp(abs(x),[0,18,32,42,52,62,78],[0,1,6,4,-4,-3,0])
                # Turn the innermost lip strip into profile, retaining its
                # original UV width so the rim stays visible from either side.
                lips=np.clip(np.minimum(y-434,494-y)/12,0,1)*(d<160)
                inner=lips*((abs(x)>2)&(abs(x)<7))
                x*=1-.96*inner
                d+=inner*2.1
                points=self.world(np.stack((x,y,d),-1))
                kwargs['crease']=165
            super().add(name,points,uv,**kwargs)

    p = Portrait(F.M, 'cavalier_1', (239,416,135/121), (380,230), np.array(H.place((0,.879,0)))+[0,41*scale,0],
                scale, (246,171,121), (87,39,19), (reg,reg))
    p.face([
        (226,39,199,199,210,235,265,340),
        (278,94,154,154,170,202,263,388),
        (315,101,143,143,156,193,257,395),
        (340,100,143,143,154,191,252,398),
        (357,99,142,142,156,193,251,397),
        (366,98,144,149,161,201,251,396),
        (373,97,146,153,164,208,250,395),
        (381,96,146,154,165,209,249,393),
        (390,95,143,151,163,206,248,390),
        (400,94,136,147,163,201,246,386),
        (412,92,126,146,161,198,244,381),
        (419,90,118,146,161,197,243,378),
        (423,89,119,146,161,197,242,376),
        (429,87,126,144,161,196,241,371),
        (434,85,136,143,160,195,240,364),
        (439,83,139,142,158,194,238,356),
        (450,80,138,139,154,191,236,342),
        (453,79,139,140,154,190,234,332),
        (458,77,141,142,156,190,232,322),
        (463,75,142,143,155,190,229,308),
        (468,72,143,144,156,191,226,293),
        (476,66,148,149,161,193,222,267),
        (483,59,149,150,162,190,216,250),
        (494,46,148,149,158,181,200,223),
        (504,32,148,149,156,170,184,199),
        (510,23,151,152,156,164,175,187),
        (514,13,157,158,160,164,169,176),
        (515,2,163,164,165,166,168,169)],
        [(373,0),(384,66),(402,80),(425,76),(436,62),(445,55),(470,55),(474,60),
         (490,62),(510,41),(530,22),(539,0)],
        (430,11,6,5), [(350,20),(385,9),(416,8),(429,10),(437,9),(451,17)], (458,32,.6),
        [[(185,345),(294,345),(285,386),(264,395),(246,401),(216,396),(192,386)],
         [(160,360),(201,355),(192,379),(167,392)],
         [(281,351),(330,364),(317,391),(295,378)]])
    # Fade the last few pixels of lateral lid pigment into the temple.
    yy,xx=np.mgrid[:710,:384]
    fade=np.clip((np.abs(xx-192)-69)/10,0,1)*np.clip((30-np.abs(yy-360))/12,0,1)
    for i,tile in enumerate(p.atlas):
        patch=np.asarray(tile.crop((0,0,384,710)),float)
        # Compress the open mouths into the space between nose and chin.
        # Keep a painted vermilion border around the teeth and mouth cavity.
        if i in (1,2):
            from face_drawn import pick
            y=380+(yy-360)*p.ratio
            top,base=(447,472) if i==1 else (444,487)
            sy=np.interp(y,[430,top,base,500],[410 if i==1 else 391,419 if i==1 else 398,450 if i==1 else 460,468])
            sx=192+(xx-192)*(.93 if i==1 else .97)
            mouth=pick(patch,sy,sx)
            normal=np.asarray(p.atlas[0].crop((0,0,384,710)),float)
            nose=np.clip((y-390)/10,0,1)*np.clip((459-y)/15,0,1)*np.clip((23+29*np.clip((y-401)/12,0,1)-abs(xx-192))/7,0,1)
            patch+=(normal-patch)*nose[...,None]
            mask=np.clip((54-abs(xx-192))/8,0,1)*np.clip(np.minimum(y-433,498-y)/8,0,1)
            patch+=(mouth-patch)*mask[...,None]
            rim=np.clip((4.45-abs(xx-191.5))/1.35,0,1)*np.clip(np.minimum(y-top+2,base+2-y)/3,0,1)
            patch+=([202,110,67]-patch)*rim[...,None]
        tile.paste(Image.fromarray(np.uint8(patch+(p.skin-patch)*fade[...,None])))
    p.neck(.055,.054,-.044,.855,.997)
    # Ears are enclosed by the guards. Give their UV island plain skin.
    for tile in p.atlas:
        tile.paste(p.skin,(400,545,620,890))
    p.ears([(353,92,3,270,285),(370,95,11,256,302),(400,94,10,262,299),(428,89,4,273,289)],8)
    p.finish()

    def metal(name, mat, points, crease=65, shade=1):
        F.add(name,'head',mat,points,corner_normals(points,crease),col=np.full_like(points,shade),ao=.62)

    def bead(name,mat,path,r,n=6,shade=1):
        pts,_=sweep(p.world(path),round_profile(n)*r*scale,crease=85)
        metal(name,mat,pts,85,shade)

    # Cap meridians end in a sweeping arch behind the rivet.
    def bell(deg,u):
        a=np.radians(deg)
        low=np.interp(np.abs(deg),[0,40,65,85,97,105,113,121,128,137,150,180],
                      [264,276,301,333,407,375,358,356,363,386,407,415])
        v=u*np.arccos((336-low)/154)
        return np.stack([143*np.sin(a)*np.sin(v),336-154*np.cos(v),
                         288-160*np.cos(a)*np.sin(v)],-1)
    angles=np.array([0,12,24,36,48,60,70,80,90,97,105,113,121,128,137,150,165,180])
    angles=np.r_[-angles[-2:0:-1],angles]
    G=np.array([bell(angles,u) for u in np.linspace(.001,1,8)])
    mid=p.world((0,335,288))
    metal('bell','Steel',outward(grid_tris(p.world(G),wrap_u=True),mid),90,.86)
    for s in (-1,1):
        bead('rolled_arch','Steel',bell(s*angles[8:],1),4)
        bead('rib','Steel',bell(s*12,np.linspace(.04,.88,8)),3)
        bead('rib','Steel',bell(s*165,np.linspace(.05,1,10)),3)
    # Curved cheek pieces continue around the nape. Roll the metal inward
    # at the lower edge and return up the inside of the guard.
    A=np.linspace(-1,1,25)
    def guard(t):
        a=np.abs(A)
        theta=np.radians(180-(90+13*t**2)*a)
        x=(136+12*t)*np.sin(theta)*np.sign(A)-47*t**1.6*a**6*np.sign(A)
        d=282-(141+15*t+17*t**3*(1-a)**2)*np.cos(theta)
        y=(303+10*(1-a))*(1-t)+np.interp(a,[0,.25,.5,.69,.85,1],[461,442,440,448,459,478])*t
        return np.stack([x,y,d],-1)
    g=np.array([guard(t) for t in np.linspace(0,1,6)])
    inset=(g-[0,0,282])*[.946,1,.946]+[0,0,282]
    plate=np.concatenate([g,inset[::-1]])
    metal('guard','Steel',outward(grid_tris(p.world(plate),wrap_v=True),mid),48,.82)
    bead('hem','Gold',g[-1],4,6)
    for j,s in [(0,-1),(-1,1)]:
        bead('cheek_edge','Steel',g[:,j],5)
        c=p.world((s*126,406,308))
        n=unit(np.array([s,.31,.08]))
        for r,h,off,tone in [(21,11,-3,.35),(16,14,6,1)]:
            stud,_=dome(c+n*off*scale,n,r*scale,h*scale,14,3)
            metal('stud','Gold',stud,60,tone)
        a=np.linspace(0,2*np.pi,17)
        bead('bezel','Gold',np.stack([s*(133+4*np.sin(a)),406+18*np.sin(a),308+18*np.cos(a)],1),2.4,5)

    # Gold peak with a recessed channel between the two rounded lips.
    az=np.linspace(-106,106,31)
    a=np.radians(az)
    fall=(1-np.cos(a))/1.276
    arch=np.sin(np.pi*fall)
    def peak(v,off):
        y=273+69*fall-9*arch-26*fall**11-v*(56-26*fall+8*arch)
        x=(149-6*v+off+5*fall)*np.sin(a)
        d=283-(173-34*v+off+11*np.sin(np.pi*v))*np.cos(a)-10*fall**5+12*v*fall**6
        return np.stack([x,y,d],-1)
    sections=[(.04,-30),(0,0),(.07,5),(.2,4),(.54,3),(.6,-6),(.69,-6),(.76,4),(.92,5),(1,-1),(1,-26)]
    peak_grid=np.array([peak(*q) for q in sections])
    visor=outward(grid_tris(p.world(peak_grid),wrap_v=True),mid)
    tones=np.array([.58,1,1,1,.95,.34,.34,.88,1,1,.56])
    shade=grid_tris(np.broadcast_to(tones[:,None,None],peak_grid.shape),wrap_v=True)
    if not np.allclose(visor[0,0],p.world(peak_grid[0,0])):
        shade=shade[:,::-1]
    F.add('visor','head','Gold',visor,corner_normals(visor,44),col=shade,ao=.6)
    for j,s in [(0,-1),(-1,1)]:
        edge=p.world(peak_grid[:,j])
        fan=np.stack([edge,np.roll(edge,1,0),np.broadcast_to(edge.mean(0),edge.shape)],1)
        metal('visor_end','Gold',outward(fan,p.world((0,300,280))))
        c=p.world(peak(.46,0)[j])
        F.add('scroll','head','Gold',*dome(c,[s,0,0],14*scale,12*scale,12,3),ao=.65)
    axis=unit(np.array([0,1,-.32]))
    root=p.world((0,192,322))
    a=np.arange(20)[:,None]*np.pi/10
    ring=np.cos(a)*[1,0,0]+np.sin(a)*np.cross([1,0,0],axis)
    ferrule=np.array([root+scale*(h*axis+r*ring) for h,r in
                      [(-15,48),(7,54),(18,54),(21,48),(23,48),(26,53),(34,52),(38,47),(36,1)]])
    metal('ferrule','Gold',outward(grid_tris(ferrule,wrap_u=True),root),50)

    # Two longitudinal paint strips. The light band follows each curved
    # cross-section, including the back, without a projection seam.
    v,u=np.mgrid[0:256,0:256]/255
    strips=[]
    for color in [(152,75,40),(49,92,210)]:
        light=.33+.64*np.sin(np.pi*u)+.32*np.exp(-((u-.33)/.14)**2)
        light+=.07*np.sin(26*u+np.cos(v*5))+.045*np.sin(54*u-2*v)
        light*=.71+.39*np.sin(v*np.pi)+.13*np.sin(v*2*np.pi)
        strips.append(light[...,None]*color)
    Image.fromarray(np.clip(np.hstack(strips),0,255).astype('uint8')).save(F.picture('cavalier_1_hair.png'))

    def curl(path,w,h,normal,blue=False,steps=12,n=7,tone=1):
        t=np.linspace(0,1,steps)
        c=p.world(spline(path,t))
        _,N,B=frames(c,normal)
        a=np.arange(n)*2*np.pi/n
        env=np.interp(t,[0,.22,.48,.68,.84,1],[.53,.92,1,.81,.46,.006])
        if blue:
            env=np.interp(t,[0,.23,.45,.64,.8,1],[.52,.94,1,.77,.42,.003])
        g=c[:,None]+scale*env[:,None,None]*(B[:,None]*np.cos(a)[None,:,None]*w+
                                           N[:,None]*np.sin(a)[None,:,None]*h)
        if not blue and path[0][1] < 300:
            x,y,d=((g-p.origin)/[scale,-scale,-scale]+[0,380,230]).transpose(2,0,1)
            azimuth=np.arctan2(np.abs(x)/149,(283-d)/169)
            fall=(1-np.cos(azimuth))/1.276
            brim=273+69*fall-9*np.sin(np.pi*fall)-26*fall**11
            fade=np.clip((brim+18-y)/18,0,1)
            shrink=1-fade*np.maximum(0,1-.91/np.hypot(x/149,(283-d)/169))
            g[...,0]*=shrink
            g[...,2]=p.origin[2]+scale*((283-d)*shrink-53)
        if not blue and path[0][1] > 380:
            # Let the lower curls skirt the high standing collar.
            dx=g[:,:,[0,2]]-[0,-.030]
            radius=np.linalg.norm(dx,axis=-1)
            blend=np.clip((.929-g[...,1])/.022,0,1)
            g[:,:,[0,2]]+=dx*(blend*np.maximum(.095/radius-1,0))[...,None]
        uv=np.stack(np.broadcast_arrays(.5*blue+.25+.23*np.cos(a),.02+.96*t[:,None]),-1)
        P=grid_tris(g,wrap_u=True)
        tex=grid_tris(uv,wrap_u=True)
        # The frame is (tangent cross normal, normal); wind towards the exterior.
        if np.dot(np.cross(P[0,1]-P[0,0],P[0,2]-P[0,0]),P[0,0]-c[0])<0:
            P,tex=P[:,::-1],tex[:,::-1]
        dyn={}
        if blue:
            dyn['share']=np.clip((np.linalg.norm(P-root,axis=-1)-.033)/.105,0,1)
        F.add('plume' if blue else 'curl','dyn:hairplume0' if blue else 'head',
              'Hair',P,corner_normals(P,105),tex,np.full_like(P,tone),ao=.54,**dyn)

    # Side-swept forelock and short waves skirting each eyebrow.
    curl([(-8,257,166),(-34,284,136),(-32,310,129),(-12,334,128),(14,343,132),(30,337,135)],24,20,(0,0,1))
    curl([(13,257,169),(32,290,148),(40,315,144),(35,336,140),(21,352,136)],19,18,(0,0,1))
    for s in [-1,1]:
        def wave(path,w,h,normal):
            curl(np.array(path)*[s,1,1],w,h,np.array(normal)*[s,1,1])
        wave([(25,264,178),(57,286,166),(79,314,174),(105,339,204),(128,344,240),(142,336,265),(148,321,275)],26,25,(0,0,1))
        if s==-1:
            wave([(14,262,164),(33,287,143),(45,311,125),(55,334,105),(64,348,126),(71,341,150)],20,18,(0,0,1))
        wave([(67,268,214),(93,296,211),(111,330,193),(119,349,204)],22,18,(1,0,.35))
        wave([(67,262,192),(85,306,195),(94,330,219),(111,348,248),(130,339,279)],28,23,(1,0,.45))
        wave([(88,313,235),(108,358,254),(105,395,249),(91,412,223),(87,416,209),(86,402,202)],21,16,(1,0,.45))
        wave([(96,340,257),(108,392,267),(103,427,248),(91,441,224),(86,440,212),(85,426,206)],18,15,(1,0,.3))
        wave([(71,276,204),(90,308,201),(101,338,206),(118,360,221),(127,379,246)],19,16,(1,0,.5))
        wave([(76,416,306),(85,460,306),(98,497,314),(91,512,305),(81,509,290)],24,20,(1,0,0))
        wave([(87,413,334),(97,468,339),(102,497,356),(118,499,379),(128,488,390)],30,23,(1,0,0))
        wave([(62,418,365),(74,467,371),(79,512,384),(81,531,411),(92,518,431)],29,22,(1,0,0))
        wave([(48,409,365),(76,459,381),(112,473,409),(139,474,441),(156,445,462)],26,24,(1,0,-.5))
        wave([(41,409,363),(46,448,379),(68,455,424),(77,453,451),(87,439,462)],16,15,(1,0,0))
    for i in range(-2,3):
        x=i*34
        d=398-5*i*i
        y=526-5*abs(i)+5*np.cos(i*4)
        curl([(x,396,d-26),(x,456,d-8),(x+4,y-24,d),(x+13,y-3,d+10),(x+34,y+6,d+34)],
             26,21,(0,0,-1),steps=9,n=6,tone=.8)
    # Feather paths from the socket over the crown to the separate points.
    for path,w,h,tone in [
        ([(6,167,329),(37,118,305),(24,79,311),(-12,53,331),(-72,47,348)],21,30,1),
        ([(0,170,330),(-8,102,339),(-47,53,372),(-112,22,411),(-163,28,444)],24,31,1.42),
        ([(0,165,336),(-45,110,371),(-111,70,451),(-189,85,533),(-227,133,586)],28,46,1.37),
        ([(0,164,335),(-62,119,402),(-123,106,471),(-183,137,526),(-213,183,558)],34,40,.79),
        ([(0,168,338),(-65,141,417),(-142,154,519),(-216,191,601),(-252,273,634)],42,47,1.13),
        ([(0,170,340),(-54,156,404),(-102,145,459),(-159,160,512),(-198,200,557)],32,49,1.25),
        ([(0,168,344),(-45,167,441),(-135,213,535),(-224,297,593),(-233,388,604)],42,53,.94),
        ([(0,169,340),(-64,178,436),(-138,238,524),(-186,327,567),(-192,418,554),(-159,481,509)],45,52,.96),
        ([(0,171,340),(-52,183,434),(-105,262,504),(-148,355,517),(-171,412,470)],38,44,.66),
        ([(0,170,342),(-61,180,428),(-103,236,495),(-125,293,519),(-133,349,502)],39,45,1.02),
        ([(0,169,337),(-31,191,410),(-77,254,473),(-127,330,487),(-137,376,454)],29,38,.61)]:
        curl(path,w,h,(1,0,0),True,steps=13,n=8,tone=tone)
