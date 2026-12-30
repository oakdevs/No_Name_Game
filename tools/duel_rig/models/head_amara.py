"""Amara. Survey in the 430-square portrait, x lateral, y down, d posterior."""
import numpy as np
from PIL import Image, ImageDraw
from kit import grid_tris, corner_normals, frames, spline, unit, sweep, round_profile
from parts_profile import Profile
from parts_magic import rhomb_drop
from face_drawn import pick, _shift


def head(F, H):
    scale = H.s*.103/92
    identity = [(0,0),(429,429)]
    skin = (240,122,61)
    p = Profile(F.M,'amara',(214.5,353,92/114),(166,165),H.place((0,.879,0)),
                scale,skin,(72,6,32),(identity,identity))
    world = p.world

    # Ridge and four stations across the face. Bring the jaw forward under the ear.
    rows = [
        (57,12,158,158,161,169,181,212),
        (74,46,137,137,141,156,185,246),
        (96,60,124,124,129,149,188,257),
        (116,63,118,118,124,144,188,259),
        (132,62,115,115,121,144,188,255),
        (144,62,114,115,120,143,188,253),
        (151,62,115,117,124,147,188,250),
        (158,62,117,121,130,155,187,248),
        (165,62,117,122,133,157,186,246),
        (171,61,114,120,130,153,186,244),
        (177,60,110,116,124,147,186,240),
        (185,58,104,113,121,143,185,235),
        (191,57,98,111,119,141,184,231),
        (195,56,93,110,118,139,183,227),
        (198,55,93,109,117,138,182,224),
        (201,54,96,108,116,137,181,221),
        (204,53,102,108,116,136,180,218),
        (208,52,106,107,116,135,178,213),
        (212,51,106,107,117,135,175,208),
        (216,50,103,105,117,134,172,201),
        (219,49,104,106,118,134,170,196),
        (222,48,108,109,119,134,168,191),
        (225,47,107,109,119,134,166,187),
        (229,45,107,110,120,134,163,182),
        (233,42,111,113,121,134,160,177),
        (238,38,114,114,120,133,156,171),
        (244,31,113,114,118,130,150,161),
        (249,25,112,113,117,127,142,151),
        (253,18,113,114,117,124,133,140),
        (256,11,116,116,118,122,127,131),
        (258,2,120,120,121,122,123,124)]
    y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
    f = np.array([0,.075,.15,.23,.32,.42,.52,.62,.72,.82,.90,.96,1])
    x = w*f
    d = np.where(f<.5,b+(m-b)*(f/.5)**1.5,
        np.where(f<.84,m+(o-m)*(f-.5)/.34,o+(t-o)*np.maximum(0,(f-.84)/.16)**1.75))
    d += (r-b)*np.exp(-(x/np.interp(y,[150,170,190,198,206,215],[14,9,6,7,6,12]))**2)
    d -= 3.6*np.exp(-((x-8)/4)**2-((y-201)/3)**2)
    d += np.exp(-((y-220)/15)**2)*np.interp(f,[0,.23,.52,.78,1],[0,4,9,4,0])
    d[:,1:-1] = .5*d[:,1:-1]+.25*(d[:,:-2]+d[:,2:])
    a = np.linspace(0,np.pi/2,6)[1:]
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((d,t+(h-t)*np.sin(a)))
    U = np.column_stack((x,w*(1+a)))
    mirror = lambda q,s: np.column_stack((s*q[:,1:][:,::-1],q))
    X,D,U = mirror(X,-1),mirror(D,1),mirror(U,-1)
    Y = y+0*X
    P = world(np.stack((X,Y,D),-1))
    uv = np.stack((192+U/p.ratio,360+(Y-p.sy)/p.ratio),-1)
    tris = grid_tris(P,True)
    # Soften the painted planes without rounding away the profile.
    smooth = P.copy()
    for _ in range(3):
        smooth[1:-1,1:-1] = (2*smooth[1:-1,1:-1]+smooth[:-2,1:-1]+smooth[2:,1:-1]+
                             smooth[1:-1,:-2]+smooth[1:-1,2:])/6
    N = corner_normals(grid_tris(smooth,True),130)
    F.add('head','head','Skin',tris,N,grid_tris(uv,True)/1024,ao=.14)
    p.neck(.031,.029,-.021,.827,.953)

    # Blend into continuous cheek pigment outside the visible features.
    yy,xx = np.mgrid[:560,:384]
    u,v = abs(xx-192),yy-360
    for i,atlas in enumerate(p.atlas):
        src = p.sheet.crop((384*i,0,384*i+384,768))
        top = src.crop((0,0,384,270))
        if not i: first = top
        dx,dy = _shift(first,top) if i else (0,0)
        # Seat each painted nose and upper lip on their own planes.
        row = v.astype(float)
        if i==2:
            row = np.interp(v,[-360,10,45,53,62,98,120],[-360,10,28,37,49,96,120])
        if i==1:
            row = np.interp(v,[-360,45,55,90,115],[-360,45,51,90,115])
        lift = np.clip((u-35)/30,0,1)*np.clip((22-abs(v))/10,0,1)
        rgb = pick(np.asarray(src,float),353+dy+row+6*lift,214.5+dx+xx-192)
        edge = np.interp(v,[-80,-40,-20,-9,4,12,24,42,56,80,103],
                         [26,53,66,75,73,62,49,44,48,44,21])
        alpha = np.clip((edge-u)/np.where((v>-14)&(v<11),6,14),0,1)
        alpha *= np.clip((v+69)/17,0,1)*np.clip((108-v)/14,0,1)
        # Borrow the unobstructed outer eyelid across the centre line.
        right = xx>=192
        borrow = ((~right)&(v<-2))|((~right)&(v<14)&(u>55))
        rgb[borrow] = rgb[:,::-1][borrow]
        # The brow is interrupted by a different curl in each cell.
        # Trace the whole arch so a turn never exposes a cut through it.
        arches = [
            [(-16,0),(-18,4),(-22,5),(-27,5),(-31,4),(-31,2),(-28,0)],
            [(-2,0),(-2,5),(-6,5),(-13,5),(-21,4),(-26,2),(-25,0)],
            [(-41,0),(-36,5),(-31,5),(-27,5),(-24,4),(-22,2),(-20,0)],
            [(-18,0),(-21,4),(-23,5),(-26,5),(-27,4),(-26,2),(-23,0)]]
        arch = spline(np.array(arches[i]),np.clip((u-11)/55,0,1).ravel()).reshape(u.shape+(2,))
        dist = v-arch[...,0]
        radius = arch[...,1]
        clear = np.clip((dist-radius-1)/5,0,1)
        if i==1:
            clear = np.maximum(clear,np.clip((v-1)/4,0,1))
        alpha *= np.clip((np.interp(v,[-16,-10,-6,1,9],[55,66,74,64,56])-u)/8,0,1)
        alpha *= clear
        if i != 1:
            alpha *= np.clip((u-14)/6,0,1) + np.clip((v+1)/8,0,1)*np.clip((20-u)/6,0,1)
        if i==2:
            alpha *= np.clip((v+13)/6,0,1)
        alpha *= np.clip((np.interp(v,[-25,-12,-7,0,10],[60,67,76,71,64])-u)/8,0,1)
        base = np.array([244,139,79])
        paint = base+(rgb-base)*alpha[...,None]
        shade = np.exp(-((dist-5)/7)**2)*np.clip(radius/4,0,1)
        paint *= 1-.19*shade[...,None]
        ink = np.clip((radius-np.abs(dist)+.6)/1.2,0,1)*np.clip(radius,0,1)
        pigment = [65,7,27]+np.exp(-((dist+1.4)/2.7)**2)[...,None]*[55,13,29]
        paint += (pigment-paint)*ink[...,None]
        if i in (0,1):
            # Taper the wing along the receding temple.
            wing = np.interp(u,[43,53,61,70],[-7,-10,-12,-15])
            width = np.interp(u,[43,50,58,70],[0,4,3,0])
            line = np.clip(width-abs(v-wing)+.45,0,1)*np.clip(width,0,1)
            erase = np.clip((u-54)/6,0,1)*np.clip((v+23)/5,0,1)*np.clip((9-v)/6,0,1)
            paint += (base-paint)*erase[...,None]
            paint += ([19,2,14]-paint)*line[...,None]
        atlas.paste(Image.fromarray(np.uint8(np.clip(paint,0,255))))
        ImageDraw.Draw(atlas).rectangle((0,0,22,22),skin)
        atlas.paste(p.side.crop((180,100,400,300)),(400,545))
    p.ears([(170,59,3,198,205),(174,62,6,190,214),(181,63,8,184,218),
            (190,64,9,183,217),(199,64,8,185,212),(207,63,7,187,205),
            (212,62,4,191,198)],12)

    # Seamless circumferential paint. The filaments travel along each curl.
    V,A = np.mgrid[:768,:768]/768
    theta = 2*np.pi*A + .12*np.sin(11*V)
    streak = .50-.50*np.cos(2*theta-.45)
    silk = (.55+.45*np.cos(8*np.pi*V+theta))
    g = (.015+.44*streak+.67*streak**3*silk+
         .052*np.sin(33*theta+5*V)+.018*np.sin(86*theta-13*V))
    color = [42,1,20]+g[...,None]*[145,34,80]+np.maximum(0,g-.7)[...,None]*[80,94,85]
    Image.fromarray(np.uint8(np.clip(color,0,255))).save(F.picture('amara_hair.png'))

    def wave(path,steps,normal,chain=None,s=1,gain=1,sides=8,depth=1):
        # Orient the broad axis of each (x, y, d, radius) section
        # across the flow as seen by the designated portrait.
        t = np.linspace(0,1,steps)
        q = spline(np.array(path,float),t)
        # Below the portrait, fit the fall to the back of the full-length sheet.
        q[:,1] -= .32*np.maximum(0,q[:,1]-380)
        # Ease the longest ends back toward the spine below the shoulders.
        fan = np.clip((q[:,1]-160)/200,0,1)
        q[:,0] *= 1+.065*fan
        q[:,3] *= 1+.09*fan
        q[:,2] -= 19*np.clip((q[:,1]-410)/185,0,1)
        c = world(q[:,:3]*[s,1,1])
        r = np.maximum(q[:,3],.15)[:,None,None]*scale
        _,n,b = frames(c,np.array(normal)*[s,1,1])
        # Broad waves turn faster than the radius of a tube. Ease their
        # section normals toward horizontal to prevent the inside folding.
        if chain:
            blend = np.interp(t,[0,.21,.33,.86,.94],[0,0,.57,.57,0])[:,None]
            b = unit(b*(1-blend)+unit(b*[1,0,1])*blend)
            n = unit(n*(1-blend)+unit(n*[1,0,1])*blend)
        a = np.linspace(0,2*np.pi,sides+1)
        R = c[:,None]+r*(np.cos(a)[:,None]*b[:,None]+depth*np.sin(a)[:,None]*n[:,None])
        # Press the waves under the setting, including the clearance
        # for the hinged pendant. Smoothly release above and below it.
        lateral,row,back = ((R-p.origin)/[scale,-scale,-scale]+[0,p.sy,p.zero]).transpose(2,0,1)
        seat = np.clip((row-25)/40,0,1)*np.clip((246-row)/40,0,1)
        seat *= np.clip((lateral-15)/42,0,1)*np.clip((back-129)/45,0,1)
        inset = np.logaddexp(0,(lateral-96-.82*(back-220))/5)*5*seat
        R -= inset[...,None]*scale*np.array([.58,0,.52])
        for _ in range(4 if chain else 2):
            R[1:-1] = .25*(R[:-2]+2*R[1:-1]+R[2:])
        uv = np.stack(np.meshgrid(a/(2*np.pi),.005+.99*t),-1)
        Q = grid_tris(R)
        ref = grid_tris(np.broadcast_to(c[:,None],R.shape))
        flip = (np.cross(Q[:,1]-Q[:,0],Q[:,2]-Q[:,0])*(Q.mean(1)-ref.mean(1))).sum()<0
        p.add('wave',grid_tris(R,flip),grid_tris(uv,flip),'Hair',gain,chain,125)

    p.volume('underhair',[(54,-29,29,178,240),(72,-55,55,160,270),
        (104,-66,66,151,289,26),(144,-75,75,167,298,49),
        (189,-76,76,215,302,26),(245,-73,73,240,309,30),
        (320,-79,79,284,331),(425,-82,82,298,345),(510,-38,38,307,322)],
        18,chain='hair1',mode=(850,800))
    for atlas in p.atlas:
        ImageDraw.Draw(atlas).rectangle((820,760,900,850),(63,5,29))

    front = (0,0,1)
    side = (1,0,0)
    wave([(3,110,129,1),(-6,86,125,17),(-32,65,128,25),(-55,79,121,24),
          (-76,104,123,24),
          (-89,124,161,23),(-88,132,194,18),(-78,151,213,12),(-83,181,235,0)],31,(-.55,0,1),sides=10)
    wave([(1,106,153,10),(-10,53,166,29),(-46,44,168,30),(-86,78,167,30),
          (-109,97,190,25),(-109,120,220,20),(-97,145,245,0)],29,(-.6,0,1),sides=10)
    wave([(1,108,129,3),(23,88,140,25),(55,103,165,26),(75,131,189,24),
          (88,140,207,19),(92,146,225,13),(94,160,249,0)],20,(.55,0,1))
    wave([(2,103,126,8),(17,70,160,30),(57,63,206,37),(86,79,233,33),
          (93,111,270,31),(115,141,311,23),(129,171,331,0)],29,(.6,0,1),sides=10)
    wave([(-12,66,159,16),(-35,41,198,29),(-49,62,249,33),(-74,109,269,32),
          (-99,139,292,23),(-104,176,314,0)],24,(-1,0,0),sides=10)
    wave([(1,109,127,1),(-2,96,125,10),(-9,78,136,17),(-16,69,157,12),
          (-22,70,173,0)],16,front,sides=7)
    for s,ch,outer in [(1,'hair0','hair3'),(-1,'hair2','hair4')]:
        if s==1:
            wave([(0,86,140,6),(29,91,129,8),(34,110,120,6),(25,126,116,5),
                  (14,137,115,4),(9,150,119,2),(12,159,133,0)],16,front,sides=6)
        wave([(73,122,169,6),(77,149,184,12),(70,172,184,10),(60,188,166,7),
              (60,202,165,4),(61,212,179,0)],20,(.9,0,.7),s=s,sides=7)
        wave([(52,100,177,10),(78,125,199,19),(94,160,223,20),
              (92,200,237,23),(119,237,254,25),(116,268,256,23),
              (95,306,269,17),(102,337,276,10),(122,353,270,0)],
             33,(.48,0,1),outer,s,.94,8)
        # The roll over the temple flows behind the pendant and then
        # returns, well clear of the raised collar.
        wave([(16,105,144,7),(56,113,177,22),(77,135,197,27),(87,130,234,32),
              (91,161,247,31),(93,203,253,33),(108,235,287,36),
              (123,268,294,37),(118,307,273,34),(104,339,281,31),
              (117,376,294,24),(134,413,308,17),(125,444,292,8),(102,445,284,0)],
             53,(1,0,.28),outer,s,1,10,1.08)
        wave([(25,98,151,12),(54,90,199,32),(79,110,253,38),(109,143,285,37),
              (126,147,324,41),(128,181,356,40),(114,232,303,33),
              (106,284,321,37),(118,342,374,39),(126,380,349,35),
              (99,429,302,30),(88,475,343,24),(111,502,358,12),(127,481,349,0)],
              54,(1,0,-.5),ch,s,.90,10,1.04)
        wave([(8,84,149,15),(31,60,209,35),(52,84,270,41),(72,137,297,41),
              (89,158,331,43),(65,201,317,41),(85,242,356,42),
              (98,272,373,43),(71,325,329,38),(96,383,383,42),
              (102,425,382,38),(48,477,325,36),(65,539,390,30),
              (84,583,383,25),(63,625,337,14),(34,606,337,0)],
              56,(.45,0,-1),ch,s,.91,10)
        wave([(3,64,184,15),(13,51,242,33),(35,75,284,36),(29,129,315,39),
              (14,190,326,39),(42,249,348,43),(33,275,366,39),
              (9,335,320,37),(40,414,354,41),(43,466,390,39),
              (20,535,372,39),(35,597,352,36),(46,653,377,28),
              (24,694,392,18),(4,689,405,0)],47,(0,0,-1),ch,s,.8,10)
    wave([(-33,49,181,10),(-8,53,239,33),(19,84,297,35),(-19,151,332,39),
          (32,220,313,38),(-32,249,356,41),(-44,294,340,39),(19,365,315,40),
          (48,428,392,41),(-30,504,334,39),(-54,559,367,37),(9,616,401,38),
          (38,676,366,33),(-14,731,325,30),(-29,792,344,24),(-8,817,374,17),
          (14,809,398,9),(18,784,410,0)],65,(0,0,-1),'hair1',gain=1,sides=9)

    # A convex crescent with a painted filigree face and gold edges.
    outside = [(212,69),(230,69),(245,76),(256,88),(261,105),(258,121),
               (248,135),(232,144),(213,145),(197,138),(186,127),(180,112)]
    inside = [(212,69),(222,72),(231,80),(236,90),(236,100),(232,109),
              (227,116),(218,121),(207,123),(196,122),(187,118),(180,112)]
    k = np.linspace(0,1,28)
    l = np.linspace(0,1,5)[:,None,None]
    chart = spline(inside,k)*(1-l)+spline(outside,k)*l
    d,y = chart.transpose(2,0,1)
    normal = unit(np.array([1.,0,.82]))
    plate = world(np.stack((102+.82*(d-220),y,d),-1))
    top = plate+normal*scale*(4+3*np.sin(np.pi*l))
    high = Image.open(F.picture('drawn/profile_amara.png')).convert('RGB')
    for atlas in p.atlas:
        atlas.paste(high.crop((410,140,650,370)),(420,40))
    uv = (chart*1024/430+[10,-100])/1024
    T = grid_tris(top)
    flip = (np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])@normal).sum()<0
    p.add('filigree',grid_tris(top,flip),grid_tris(uv,flip))
    p.add('moon_back',grid_tris(plate-normal*.006,not flip),mat='Gold')
    for j in [0,-1]:
        edge = np.stack([top[j],plate[j]-normal*.006])
        p.add('moon_edge',grid_tris(edge,flip if j==0 else not flip),mat='Gold')
    drops_start = len(F.M.parts)
    c = world((116,144,236))
    for i in range(2):
        a = np.linspace(0,2*np.pi,10,endpoint=False)[:,None]
        ring = c+scale*((9*i+5+5*np.cos(a))*[0,-1,0]+5*np.sin(a)*np.cross([0,1,0],normal))
        F.add('moon_ring','head','Gold',*sweep(ring,round_profile(5)*.00135,normal,closed=True),ao=.3)
    rhomb_drop(F,c-[0,18*scale,0],normal,size=(.0115,.0175),wire=.0028,beads=(),tail=0,ao=.3)
    for s in (-1,1):
        rhomb_drop(F,world((69*s,202,191)),(s,0,1),size=(.011,.018),
                   beads=(.0055,.0027),tail=.0037,ao=.3)
    # Alternate the four cut planes around each apex. Keep the same gem
    # material and split the upper facet at the midpoint of each edge.
    for atlas in p.atlas:
        ImageDraw.Draw(atlas).rectangle((750,540,790,580),(255,226,255))
    for part in F.M.parts[drops_start:]:
        if part['name']=='long_drop' and part['mat']=='Amethyst':
            tint = np.array([[1,.94,1],[.65,.36,.85],[.32,.15,.58],[.52,.22,.74],
                             [.86,.57,1],[1,1,1],[.48,.23,.77],[.64,.4,.85]])
            part['col'] = np.repeat(tint[:,None,:],3,axis=1).astype(np.float32)
            # A short glint across the cut, using a reserved atlas swatch.
            center = np.unique(part['P'].reshape(-1,3),axis=0,return_counts=True)
            apex = center[0][center[1].argmax()]
            tri = part['P'][5]
            mid = tri.mean(0)
            point = apex*.73 + mid*.27 + .00018*part['N'][5,0]
            spans = (tri-point)*.48
            glint = point+spans[None]
            p.add('flash',glint,np.broadcast_to(np.array([770,560])/1024,(1,3,2)))
    p.finish()
