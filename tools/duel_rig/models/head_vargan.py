"""Vargan in side portrait pixels, with the front registered at the eyes."""
import numpy as np
from PIL import Image
from parts_profile import Profile, HERE
from kit import grid_tris, spline, frames
from hair_paint import ribbons


def build_head(F, H):
    # The two plumes elsewhere on the figure still sample strips 5 and 6.
    D1, D2 = ("#150f17", "#2c202e", "#4c384d", "#745775"), ("#120d14", "#271c29", "#423143", "#604861")
    P1 = ("#3c2a40", "#73537a", "#a681ab", "#8a668f")
    ribbons(F.picture("vargan_hair.png"), [D1, D2, D1, D2, P1, ("#5e1a20", "#a42c33", "#cf484b", "#b93a3e"), ("#521519", "#962730", "#c03f44", "#a83238"), ("#0d080f", "#1e1522", "#32243a", "#281c2d")], dark=0.45)
    for name in ('Horn', 'HornLine', 'Scale'):
        F.M.materials.pop(name, None)
    identity = [(0,0),(429,429)]
    class Portrait(Profile):
        def add(self, name, points, uv=None, **kwargs):
            if name == 'head':
                # Use the actual triangulation for inverse profile projection.
                self.chart = uv*1024
                self.depths = self.zero+(self.origin[2]-points[...,2])/self.scale
            super().add(name,points,uv,**kwargs)

    p = Portrait(F.M, 'vargan', (200,390,.84), (212,205), H.place((0,.879,0)),
                H.s*.00104, (194,152,154), (36,26,38), (identity,identity))
    p.face([
        (105,43,151,151,155,180,215,267),
        (132,61,138,138,143,166,202,280),
        (158,69,132,132,137,156,195,284),
        (175,71,126,126,132,149,190,286),
        (190,72,119,120,129,160,187,285),
        (201,72,113,116,132,161,186,282),
        (206,72,114,123,140,163,186,280),
        (212,72,117,123,140,163,188,276),
        (216,72,116,123,140,163,189,274),
        (222,71,110,123,140,163,191,271),
        (233,69,100,114,131,163,192,267),
        (240,67,94,113,132,167,193,262),
        (244,66,96,112,134,170,194,259),
        (248,65,101,110,135,173,195,256),
        (254,64,108,109,127,165,195,250),
        (260,63,107,108,123,164,195,243),
        (264,63,105,106,120,163,195,237),
        (268,62,109,109,119,162,195,230),
        (271,61,110,111,120,161,195,226),
        (275,61,109,110,120,160,195,219),
        (282,60,113,114,124,157,194,209),
        (288,59,112,113,123,156,190,197),
        (291,56,112,113,122,151,181,188),
        (299,43,111,112,119,137,159,168),
        (305,32,111,112,116,125,143,153),
        (309,24,115,116,119,129,137,144),
        (311,16,120,122,125,132,137,141),
        (312,1,129,129,129,130,130,131)],
        [(318,0),(339,32),(351,59),(364,77),(375,80),(393,74),(399,66),(405,47),(412,42),
         (430,45),(451,54),(463,59),(474,64),(491,45),(503,22),(507,0)],
        (247,9,4,4), [(190,15),(216,6),(239,7),(248,8),(254,10)], (268,23,1.3),
        [[(110,298),(180,298),(158,340),(166,360),(110,340)]])
    from face_drawn import pick
    # Wrap one continuous painting through the socket, including the slit.
    # Distance along the surface changes rapidly at the temple.
    yy,xx = np.mgrid[320:500,:384]
    surface=np.zeros_like(xx,float)
    for uv,d in zip(p.chart,p.depths):
        lo,top=np.maximum(np.floor(uv.min(0)).astype(int),[0,320])
        hi,end=np.minimum(np.ceil(uv.max(0)).astype(int)+1,[384,500])
        if top>=end or lo>=hi:
            continue
        matrix=np.column_stack((uv,np.ones(3)))
        if abs(np.linalg.det(matrix))<1e-7:
            continue
        window=np.s_[top-320:end-320,lo:hi]
        bary=np.stack((xx[window],yy[window],np.ones_like(xx[window])),-1)@np.linalg.inv(matrix)
        inside=bary.min(axis=-1)>-1e-6
        surface[window][inside]=bary[inside]@d
    depth=surface[:62,100:285]
    yy=yy[:62,100:285]
    y=212+(yy-360)*.84
    side=np.asarray(Image.open(HERE/'drawn/profile_vargan.png').convert('RGB'),float)
    pigment=pick(side,y*len(side)/430,depth*len(side)/430)
    slit=np.clip((1.6-np.abs(depth-138.5))/.85,0,1)*np.clip((218-y)/2,0,1)*np.clip((y-205)/2,0,1)
    pigment*=1-.72*slit[...,None]
    limit=np.interp(y,[178,186,194,201,211,221,228],[155,170,179,171,168,156,151])
    weight=np.clip((limit-depth)/5,0,1)*np.clip((y-179)/3,0,1)*np.clip((226-y)/4,0,1)
    weight*=np.clip((depth-113)/5,0,1)
    base=np.asarray(p.atlas[0].crop((100,320,285,382)),float)
    # Fade the old brow outside the newly traced corner.
    outer=np.clip((depth-limit+6)/5,0,1)*np.clip((y-178)/4,0,1)*np.clip((224-y)/5,0,1)
    base=base+(p.skin-base)*outer[...,None]
    p.atlas[0].paste(Image.fromarray(np.uint8(base+(pigment-base)*weight[...,None])),(100,320))
    # Keep the chin pad clear below the lower teeth in the hurt tile.
    y,x=np.mgrid[405:477,:384]
    tile=np.asarray(p.atlas[2],float)
    rise=np.interp(y,[405,424,449,465,477],[0,1,5,0,0])*np.clip((56-np.abs(x-192))/10,0,1)
    p.atlas[2].paste(Image.fromarray(np.uint8(pick(tile,y+rise,x))),(0,405))
    # Draw the mandibular edge on the underside, following the jaw angle.
    # The open mouth has a lower shadow boundary in its own tile.
    y,x=np.mgrid[425:500,:384]
    jaw=surface[105:]
    for i,a in enumerate(p.atlas):
        line=np.interp(jaw,[0,110,121,151,192,197,203,230],[310,304,307,299,287,283,267,263])
        if i==2:
            line+=5*np.clip((190-jaw)/40,0,1)
        delta=212+(y-360)*.84-line
        rgb=np.asarray(a.crop((0,425,384,500)),float)
        shade=1-(.45*np.clip((delta+1)/3,0,1)+.15*np.exp(-(delta/1.35)**2))*np.clip((y-425)/5,0,1)
        a.paste(Image.fromarray(np.uint8(rgb*shade[...,None])),(0,425))
    p.neck(.051,.056,-.016,.845,1.014)

    # A periodic painted chart around each strand, plus a banded horn chart.
    v,u = np.mgrid[:512,:144]
    t = (v-6)/499
    angle = (u-72)*np.pi/66
    for i,base in enumerate([(49,34,51),(37,24,41),(80,55,83),(26,17,29)]):
        wave = np.cos(angle+.16*np.sin(t*5))
        light = .12+.55*wave**2+1.29*np.exp(-((wave-.76)/.18)**2)+.37*np.exp(-((wave-.59)/.05)**2)
        light *= .64+.39*np.sin(t*np.pi)+.13*np.sin(t*8)
        img = Image.fromarray(np.uint8(light[...,None]*base))
        for a in p.atlas:
            a.paste(img,(410+150*i,0))
    y,x = np.mgrid[:240,:600]
    length=(x-6)/587
    light=.72+.32*np.cos((y-120)*np.pi/114)+.11*np.sin(length*9)
    light*=.45+.55*np.clip(length/.095,0,1)
    for ring in (.11,.245,.38,.51,.64,.76,.89):
        delta=length-ring
        light+=.14*np.exp(-((delta+.009)/.006)**2)-.39*np.exp(-(delta/.006)**2)
    for a in p.atlas:
        a.paste(Image.fromarray(np.uint8(light[...,None]*[174,122,105])),(410,540))
        a.paste(p.side.crop((180,190,290,291)),(410,800))
        a.paste(p.side.crop((145,215,200,280)),(550,800))
        a.paste(p.hair,(650,800,700,850))

    def sweep(path, w, depth, normal, strip=0, steps=10, sides=8, horn=False):
        t=np.linspace(0,1,steps)
        c=p.world(spline(np.array(path,float),t))
        _,n,b=frames(c,normal)
        if not horn and len(path)>=4:
            # Keep the broad face of each lock turned out through bends.
            axis=np.array(normal,float)
            if abs(axis[0])>.4 and abs(path[-1][2]-path[0][2])>70:
                axis=np.array([np.sign(axis[0]),0.,0.])
                _,n,b=frames(c,axis)
        a=np.linspace(-np.pi,np.pi,sides+1)
        env=np.interp(t,[0,.22,.48,.73,.88,1],
                      [1,1,.98,.64,.32,0] if horn else [.27,.93,1,.68,.27,0])
        offset=n[:,None]*depth*np.cos(a)[None,:,None]+b[:,None]*w*np.sin(a)[None,:,None]
        if not horn:
            # A narrow end section lets the tip curl without a bulb at the bend.
            env*=np.interp(t,[0,.48,.70,.84,1],[1,1,.87,.61,.35])
        g=c[:,None]+offset*env[:,None,None]*p.scale
        A,T=np.meshgrid(a/np.pi,t)
        uv=np.stack((416+587*T,660+114*A) if horn else
                    (482+150*strip+66*A,6+499*T),-1)
        p.add('horn' if horn else 'lock',grid_tris(g),grid_tris(uv)/1024)
        cap=np.stack((g[0,1:],g[0,:-1],np.broadcast_to(c[0],g[0,1:].shape)),1)
        p.add('base',cap,np.broadcast_to([.42,.65] if horn else [.66,.805],cap.shape[:2]+(2,)))

    # Recess beneath the forelock, taper the occiput into the nape.
    p.volume('mane',[(66,-28,28,194,274),(90,-64,64,164,300),
        (114,-79,79,153,308),(145,-80,80,153,318,12),
        (174,-84,84,147,319,51),(207,-83,83,161,318,71),
        (238,-85,85,184,311,44),(269,-72,72,210,297,28),
        (294,-45,45,227,285,17),(313,-19,19,251,275)],n=16,mode=(675,825))
    # Fill the widow’s peak, keeping its lower tip flush to the forehead.
    p.volume('peak',[(119,-37,37,154,188),(148,-44,44,134,172),
                     (156,-19,19,125,155),(168,-1,1,128,136)],n=14,mode=(675,825))
    # Swept crown. Overlap wide roots along the central part.
    sweep([(-6,160,148),(-27,109,151),(-35,65,164),(-17,30,194),(19,14,236)],28,25,(0,1,1),0,15)
    sweep([(-17,152,147),(-54,122,123),(-77,88,111),(-77,52,134)],25,22,(-1,.2,.5),0,12)
    sweep([(0,155,135),(5,96,175),(32,60,225),(66,54,276),(85,43,303),(95,22,313)],33,24,(0,1,.6),0,15)
    sweep([(4,150,147),(31,88,210),(63,79,255),(106,86,308),(126,79,339),(138,59,350)],25,21,(0,1,.6),1,14)
    sweep([(-2,164,133),(21,113,148),(65,95,203),(87,104,263),(107,124,317),(130,133,356),(146,110,377)],25,27,(.85,.5,.2),2,17)
    sweep([(-1,162,133),(-41,151,115),(-53,164,97),(-47,185,96),(-29,201,107)],14,13,(0,0,1),0,14)
    sweep([(-3,164,136),(-34,157,123),(-42,170,114),(-36,187,112)],9,9,(0,0,1),1)
    sweep([(0,161,136),(-32,115,164),(-63,92,216),(-83,105,272),(-106,125,326),(-131,126,359),(-145,110,377)],27,26,(-1,.5,.2),0,16)
    for s in (-1,1):
        def side(path,*args,**kw):
            sweep([(s*x,y,d) for x,y,d in path],*args,**kw)
        side([(38,170,176),(58,141,188),(88,128,223),(117,132,261),
              (136,142,303),(142,111,322)],26,25,(s,1,.2),steps=21,sides=12,horn=True)
        side([(1,164,139),(29,135,165),(60,159,195),(74,194,192),(72,243,201)],20,18,(s,0,1),3)
        side([(4,160,139),(23,142,149),(45,138,165),(61,152,188)],18,14,(s,.5,1),1,9)
        side([(49,173,162),(65,187,186),(73,205,202),(75,226,212)],12,10,(s,0,1),3,8)
        side([(63,167,194),(85,164,241),(109,175,293),(125,186,335),(145,186,364),(161,167,384)],24,24,(s,.25,0),0,16)
        side([(70,174,190),(108,182,234),(128,193,289),(132,219,324)],18,18,(s,.3,0),2 if s==1 else 0,12)
        side([(72,190,226),(97,207,280),(111,225,319),(125,239,345),(141,239,362),(157,229,374)],22,20,(s,.2,.3),1,12)
        side([(59,215,243),(86,231,276),(106,255,299),(122,280,321),(118,304,316)],24,22,(s,0,.5),0,12)
        side([(49,234,232),(74,261,259),(90,282,272),(86,304,266)],22,20,(s,0,.5),1)
        side([(47,242,218),(69,272,234),(72,296,232),(62,311,214)],16,15,(s,0,.5),0)
        side([(38,245,244),(54,273,255),(57,304,253),(46,329,230)],19,18,(s,0,.5),1)
        side([(50,116,258),(78,159,302),(77,208,314),(98,264,323),(89,308,297)],34,28,(s,0,-1),1,12)
        side([(14,142,293),(44,194,317),(38,243,316),(59,282,297),(53,329,277)],31,25,(s,0,-1),0,12)
        # Ear rim, concha, and rear surface share a single pointed outline.
        rim=np.array([(198,246),(210,225),(224,219),(246,214),(268,212),
                      (254,229),(237,253),(224,265),(211,270),(198,268),(191,258)])
        def relief(name,outline,center,layers,offset,base,slope):
            rings=np.array([center+(outline-center)*r for r,h in layers])
            d,y=rings.transpose(2,0,1)
            x=base+slope*(d-center[0])+np.array(layers)[:,1,None]
            if name=='scale':
                d=d-5*np.clip((196-d)/36,0,1)
            g=np.stack((x*s,y,d),-1)
            uv=(rings+offset)/1024
            p.add(name,grid_tris(p.world(g),s<0,True),grid_tris(uv,s<0,True))
        relief('ear',rim,np.array([219,245]),[(0,-10),(.62,-5),(1,0),(.88,5),(.66,5),(.51,0),(0,-6)],
               [230,610],84,.64)
        for k,poly in enumerate([[(172,224),(187,228),(197,237),(195,251),(184,243)],
                                 [(161,235),(178,238),(193,249),(192,263),(177,256)],
                                 [(155,250),(170,252),(184,260),(179,274),(165,264)]]):
            q=np.array(poly)
            relief('scale',q,q.mean(0),[(0,-16),(1,0),(.88,3),(0,7)],
                   [405,585],67-4*k,.72)
    sweep([(-66,124,278),(-23,122,307),(15,136,336),(38,171,338),(29,211,326)],27,17,(0,0,-1),2,12)
    sweep([(-38,133,308),(-17,179,333),(-26,231,328),(4,283,305),(-10,331,266)],27,19,(0,0,-1),0,12)
    p.finish()
