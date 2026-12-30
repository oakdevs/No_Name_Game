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
        (158,62,117,122,132,154,187,248),
        (165,62,117,122,132,155,186,246),
        (171,61,114,121,132,155,186,244),
        (177,60,110,117,128,151,186,240),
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
    w *= np.interp(y,[185,210,230,247,258],[1,.96,.90,.85,1])
    x = w*f
    d = np.where(f<.5,b+(m-b)*(f/.5)**1.5,
        np.where(f<.84,m+(o-m)*(f-.5)/.34,o+(t-o)*np.maximum(0,(f-.84)/.16)**1.75))
    d += (r-b)*np.exp(-(x/np.interp(y,[150,170,190,198,206,215],[14,9,6,7,6,12]))**2)
    d -= 3.8*np.exp(-((x-27)/13)**2-((y-165)/11)**2)
    d -= 3.6*np.exp(-((x-8)/4)**2-((y-201)/3)**2)
    d += np.exp(-((y-220)/15)**2)*np.interp(f,[0,.23,.52,.78,1],[0,5,14,5,0])
    d[:,1:-1] = .5*d[:,1:-1]+.25*(d[:,:-2]+d[:,2:])
    a = np.linspace(0,np.pi/2,6)[1:]
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((d,t+(h-t)*np.sin(a)))
    U = np.column_stack((x,w*(1+a)))
    mirror = lambda q,s: np.column_stack((s*q[:,1:][:,::-1],q))
    X,D,U = mirror(X,-1),mirror(D,1),mirror(U,-1)
    X *= 1-.22*np.clip((145-y)/27,0,1)*np.clip((D-141)/32,0,1)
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
        rgb = pick(np.asarray(src,float),353+dy+row+1.5*lift,214.5+dx+xx-192)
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
            [(-14,0),(-19,4),(-23,5),(-27,5),(-31,4),(-31,2),(-28,0)],
            [(-8,0),(-10,4),(-13,4),(-18,4),(-23,4),(-26,2),(-25,0)],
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
            # Ink the aperture independently of the arch. Leave white at
            # the far corner and keep the iris vertical on the socket.
            def layer(col, mask):
                paint[:] += (col-paint)*np.clip(mask,0,1)[...,None]
            lid = np.interp(u,[16,23,31,42,51,58,68],[5,-1,-4,-5,-5,-6,-12])
            lid += (i==1)*np.interp(u,[16,32,56],[3,2,0])
            low = np.interp(u,[16,26,41,52,59],[6,6.5,6,3,-6])
            eye = np.minimum(v-lid,low-v)
            iris = np.hypot((u-37)*.98,v+2)
            mask = np.minimum(np.minimum(u-15,60-u),eye)
            wipe = np.minimum.reduce([u-9,78-u,v-lid+8,12-v])/4
            if i==1:
                wipe = np.maximum(wipe,np.minimum.reduce([29-u,v+10,14-v])/5)
            layer(base,wipe)
            layer([56,9,25],mask+1.7)
            layer(np.array([235,202,202])-np.clip(4-v+lid,0,5)[...,None]*[16,20,17],mask+.5)
            layer([43,2,33],np.minimum(mask+.6,11.6-iris))
            violet = [124,5,143]+np.clip((v+4)/9,0,1)[...,None]*[130,91,104]
            layer(violet,np.minimum(mask+.5,10-iris))
            layer([41,1,43],np.minimum(mask+.5,4.1-np.hypot(u-37,v+2)))
            layer([255,210,255],np.minimum(mask,2.25-np.hypot(u-41,v+1)))
            width = np.interp(u,[16,29,44,54,68],[0,4,5.2,6.5,0])
            layer([19,2,14],np.minimum(v-lid+width+.7,lid+1.8-v)*np.clip(width,0,1))
        if i in (0,3):
            # Red lower lip and fine smile line turned up at both corners.
            clean = np.clip((v-51)/7,0,1)*np.clip((u-16)/6,0,1)
            paint += (base-paint)*clean[...,None]
            lip = np.interp(u,[0,6,14,22,30],[70,70,70,68,65])
            bottom = np.interp(u,[0,6,14,22,30],[82,82,78,71,66])
            fill = np.clip(np.minimum(v-lip,bottom-v)+.5,0,1)*np.clip(26-u,0,1)
            red = [159,9,45]+np.exp(-((v-77)/3)**2-(u/10)**2)[...,None]*[92,69,64]
            paint += (red-paint)*fill[...,None]
            line = np.clip(1.8-abs(v-lip),0,1)*np.clip(27-u,0,1)
            paint += ([61,1,21]-paint)*line[...,None]
        hairline = np.clip((u-58)/15,0,1)*np.clip((-v-41)/17,0,1)
        paint += ([68,3,30]-paint)*hairline[...,None]
        atlas.paste(Image.fromarray(np.uint8(np.clip(paint,0,255))))
        ImageDraw.Draw(atlas).rectangle((0,0,22,22),skin)
        atlas.paste(p.side.crop((180,100,400,300)),(400,545))
    p.ears([(170,59,3,198,205),(174,62,6,190,214),(181,63,8,184,218),
            (190,64,9,183,217),(199,64,8,185,212),(207,63,7,187,205),
            (212,62,4,191,198)],12)

    # Broad pigment bands follow the lock. Offset the highlight on each bend.
    F.M.materials['Hair']['roughness'] = 1.
    V,A = np.mgrid[:768,:1024]
    V = V/768
    angle = 2*np.pi*A/1024 + .065*np.sin(11*V) + .04*np.cos(18*V)
    # Offset groups of strokes along the flow, with quieter secondary reflections.
    bloom = (.5+.5*np.cos(7*np.pi*V+.9*np.cos(angle)))**2
    ridge = (.5-.5*np.cos(2*angle+.32))**1.6
    ridge += .36*np.cos(angle-.2)**8
    grain = sum(np.cos(k*angle+.6*np.sin(k*.3+10*V)+k*k) for k in
                (17,23,29,36,51,67,81,97,112,135,157))
    g = ridge*(.42+.46*bloom+.046*grain)+.1*np.sin(7*angle)*ridge
    g += .12*np.sin(3*angle+1)**4+.012*grain
    color = [49,1,24]+g[...,None]*[148,32,80]+(bloom*ridge**3)[...,None]*[30,42,38]
    Image.fromarray(np.uint8(np.clip(color,0,255))).save(F.picture('amara_hair.png'))

    def wave(path,steps,normal,chain=None,s=1,gain=1,sides=8,depth=1,ear_curl=False):
        # Orient the broad axis of each (x, y, d, radius) section
        # across the flow as seen by the designated portrait.
        t = np.linspace(0,1,steps)
        q = spline(np.array(path,float),t)
        c = world(q[:,:3]*[s,1,1])
        r = np.maximum(q[:,3],.15)[:,None,None]*scale
        _,n,b = frames(c,np.array(normal)*[s,1,1])
        if chain:
            # Keep a fixed viewing axis for each layer. Turn the section in
            # the portrait plane so a change in depth cannot roll the paint.
            n = np.broadcast_to(unit(np.array(normal,float)*[s,1,1]),c.shape)
            b = unit(np.cross(np.gradient(c,axis=0),n))
            blend = np.interp(t,[0,.18,.82,.96],[0,.12,.12,0])[:,None]
            b = unit(b*(1-blend)+unit(b*[1,0,1])*blend)
        a = np.linspace(0,2*np.pi,sides+1)
        R = c[:,None]+r*(np.cos(a)[:,None]*b[:,None]+depth*np.sin(a)[:,None]*n[:,None])
        # Press the waves under the setting, including the clearance
        # for the hinged pendant. Smoothly release above and below it.
        lateral,row,back = ((R-p.origin)/[scale,-scale,-scale]+[0,p.sy,p.zero]).transpose(2,0,1)
        seat = np.clip((row-25)/40,0,1)*np.clip((246-row)/40,0,1)
        seat *= np.clip((lateral-10)/30,0,1)*np.clip((back-140)/34,0,1)
        if ear_curl:
            seat *= np.clip((167-row)/24,0,1)*np.clip((back-154)/24,0,1)
        # Under the anterior horn taper the scalp and lay the temple
        # strands along the setting. Release them below its lower edge.
        seat *= 1-.8*np.clip((row-136)/24,0,1)*np.clip((210-back)/30,0,1)
        inset = np.logaddexp(0,(lateral-72-.85*(back-220)-.42*np.maximum(0,211-back))/5)*5*seat
        R -= inset[...,None]*scale*np.array([.98,0,.05])
        if chain:
            # Follow the collar, shoulders and skirt, easing the inside
            # surface onto the clearance envelope before smoothing.
            center = np.interp(row,[218,254,308,347,450,507,550,600,660],
                               [185,266,277,257,257,269,269,287,304])
            edge = np.interp(row,[218,263,306,352,450,600],[192,211,229,244,244,261])
            limit = center+(edge-center)*np.clip((abs(lateral)-25)/66,0,1)
            R[...,2] -= scale*6*np.logaddexp(0,(limit-back)/6)*np.clip((row-213)/27,0,1)
        for _ in range(5 if chain else 3):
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
        12,chain='hair1',mode=(850,800))
    for atlas in p.atlas:
        ImageDraw.Draw(atlas).rectangle((820,760,900,850),(63,5,29))

    front = (0,0,1)
    # The raised rolls turn out of the part, forward, then down the far cheek.
    wave([(0,108,136,3),(-9,74,118,19),(-30,61,105,24),(-54,86,104,25),
          (-65,119,108,22),(-85,128,151,19),(-86,166,185,15),
          (-77,186,173,10),(-59,196,165,6),(-52,212,175,0)],37,(-.42,0,1),sides=10)
    wave([(-2,96,145,8),(-10,51,143,26),(-39,51,143,30),(-73,66,145,27),
          (-84,105,154,24),(-106,120,190,25),(-117,120,216,16),(-122,99,227,0)],32,(-.65,0,1),sides=10)
    wave([(1,105,141,4),(26,88,138,23),(50,105,159,28),(62,138,184,24),
          (76,151,210,20),(91,144,229,11),(94,155,249,0)],23,(.55,0,1))
    wave([(2,104,135,4),(14,72,138,24),(43,52,185,30),(73,66,237,32),
          (82,99,282,33),(102,131,307,24),(120,172,341,0)],29,(.6,0,1),sides=10)
    wave([(-8,87,148,8),(-18,36,167,31),(-41,40,202,30),(-67,65,249,32),
          (-85,110,274,29),(-103,161,306,0)],26,(-1,0,0),sides=10)
    wave([(-16,70,101,6),(-31,91,89,9),(-48,119,100,7),(-64,141,116,5),
          (-73,149,148,0)],16,front,sides=6)
    # Inner rolls cover the scalp behind the free ends of the forelocks.
    for sign in [-1,1]:
        wave([(21,76,144,9),(47,82,157,26),(57,99,174,26),
              (53,122,183,23),(61,142,198,17),(58,155,217,0)],
             16,(1,0,.25),s=sign,sides=8,ear_curl=True)
    # Tuck the root of the roll into the hairline over each temple.
    for s in [-1,1]:
        wave([(6,96,134,5),(34,92,143,18),(55,117,158,20),(65,146,183,19),
              (72,152,216,16),(64,141,243,0)],20,(1,0,.15),s=s,sides=9,ear_curl=True)
    for s,ch,outer in [(1,'hair0','hair3'),(-1,'hair2','hair4')]:
        if s==1:
            wave([(0,88,134,5),(24,98,126,9),(33,108,116,8),(25,123,110,6),
                  (17,136,107,5),(21,146,110,3),(35,153,124,0)],18,front,sides=6)
        wave([(65,126,180,4),(72,150,188,10),(70,169,181,9),(60,188,166,7),
              (60,202,165,4),(61,212,179,0)],20,(.9,0,.7),s=s,sides=7,ear_curl=True)
        # Three nested side sweeps. The foremost wave turns clear of
        # the collar and ends in a reverse curl at the shoulder.
        wave([(58,126,193,5),(75,171,215,23),(100,210,222,34),
              (125,230,266,38),(133,268,293,40),(106,312,253,40),
              (109,344,246,36),(137,372,286,34),(119,399,282,22),
              (101,408,253,11),(97,392,236,0)],47,(1,0,0),outer,s,1,10,.76)
        wave([(33,96,158,7),(57,115,207,26),(84,148,256,35),
              (104,166,290,38),(118,195,337,39),(112,230,315,38),
              (85,255,293,38),(102,293,345,38),(120,325,321,39),
              (115,359,307,38),(95,404,275,36),(116,450,308,34),
              (127,479,313,20),(116,470,285,0)],53,(1,0,0),outer,s,.96,10,.84)
        wave([(16,86,146,7),(53,82,204,24),(79,91,249,31),
              (91,124,289,32),(87,147,333,31),(76,181,300,36),
              (79,211,310,39),(78,258,366,41),(84,286,379,41),
              (85,323,333,38),(78,360,296,39),(85,402,345,39),
              (87,434,363,40),(62,480,311,36),(68,512,347,32),
              (94,520,370,14),(102,501,361,0)],55,(1,0,0),ch,s,.94,10,.86)
        # Distinct phases distribute the turns across the back.
        shift = 10*s
        wave([(7,73,168,12),(38,48,230,31),(57,71,276,36),(44,108,307,36),
              (83,150+shift,317,39),(52,210+shift,320,42),(111,264+shift,389,44),
              (59,332+shift,331,43),(125,384+shift,351,42),(90,438+shift,386,42),
              (45,487+shift,322,40),(77,518+shift,332,38),(63,554+shift,367,25),
              (34,571+shift,362,14),(23,555+shift,354,0)],
              54,(0,0,-1),ch,s,1,10,.9)
    wave([(-41,47,207,13),(-12,43,259,32),(26,78,306,37),(26,115,338,38),
          (-28,165,348,41),(-24,201,351,42),(21,244,393,42),(29,282,421,42),
          (-21,342,358,41),(-18,375,352,42),(30,417,406,41),(26,461,396,39),
          (-19,511,344,37),(-25,552,362,35),(11,593,398,30),(19,622,382,25),
          (-6,644,345,14),(-31,627,327,0)],69,(0,0,-1),'hair1',gain=.80,sides=10,depth=.82)

    # A convex crescent with a painted filigree face and gold edges.
    outside = [(212,69),(230,69),(245,76),(256,88),(261,105),(258,121),
               (248,135),(232,144),(213,145),(197,138),(186,127),(180,112)]
    inside = [(212,69),(222,72),(231,80),(236,90),(236,100),(232,109),
              (227,116),(218,121),(207,123),(196,122),(187,118),(180,112)]
    k = np.linspace(0,1,28)
    l = np.linspace(0,1,5)[:,None,None]
    chart = spline(inside,k)*(1-l)+spline(outside,k)*l
    d,y = chart.transpose(2,0,1)
    normal = unit(np.array([1.,0,.79]))
    plate = world(np.stack((79+.85*(d-220)+.42*np.maximum(0,211-d),y,d),-1))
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
    c = world((84,144,231))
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
