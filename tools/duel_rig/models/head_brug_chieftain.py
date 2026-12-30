"""Brug's head. Coordinates are lateral offset, row and column in the 1024 profile."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from kit import grid_tris, corner_normals, round_profile, sweep, spline, dome, unit, frames
from face_drawn import pick
from hair_paint import clumps


def head(F):
    H = F.head(scale=1.31)
    H.origin = H.origin + [0, .040, .004]
    origin = H.place((0, .879, 0))
    scale = .00048
    zero = 656 - origin[2]/scale
    ratio = 1.61

    def world(q):
        return origin + (np.asarray(q)-[0,535,zero])*[scale,-scale,-scale]

    def add(name, mat, p, uv=None, tint=1., crease=95):
        F.M.add(name, 'head', mat, p, corner_normals(p, crease), uv,
                np.ones_like(p)*tint, ao=.3)

    # Sections through the forehead, orbital shelf, nose, lips and mandible.
    # Row, radius, depths at centre, ala, pupil, outer cheek, temple and rear.
    rows = np.array([
        (302,84,390,395,410,439,500,595),
        (345,128,338,345,361,407,500,642),
        (380,147,326,331,349,393,496,667),
        (406,157,321,324,336,376,485,682),
        (436,165,292,298,312,357,481,692),
        (463,170,276,277,279,322,478,696),
        (485,171,264,258,253,311,475,697),
        (505,171,255,249,248,318,473,697),
        (519,170,254,260,276,346,474,697),
        (535,169,263,280,292,358,475,696),
        (550,173,238,267,298,348,477,694),
        (561,176,216,233,292,328,476,692),
        (569,177,208,220,287,323,473,690),
        (580,177,204,212,284,321,470,688),
        (591,174,206,215,283,330,465,684),
        (598,172,213,231,281,338,465,684),
        (605,171,228,255,280,345,465,680),
        (614,168,234,251,278,352,469,674),
        (636,166,222,237,271,347,474,665),
        (658,166,215,230,264,339,476,655),
        (671,167,221,236,265,335,477,646),
        (677,168,205,221,261,331,477,638),
        (690,170,195,203,238,311,473,622),
        (704,171,195,201,223,298,467,595),
        (717,170,205,211,222,290,460,553),
        (733,165,215,219,229,290,451,505),
        (754,150,210,218,236,289,421,470),
        (776,129,213,220,240,282,388,429),
        (798,95,224,229,244,278,353,390),
        (812,62,244,248,257,283,326,353),
        (818,28,266,269,275,285,302,321),
        (819,0,290,290,290,290,290,290)],float)
    y,w,r,b,m,o,t,h = rows.T[:,:,None]
    f = np.array([0,.08,.16,.23,.30,.37,.44,.51,.58,.66,.74,.82,.89,.95,.985,1])
    x = w*f
    d = b+(m-b)*(f/.46)**1.65
    d = np.where(f>.46,m+(o-m)*(f-.46)/.36,d)
    d = np.where(f>.82,o+(t-o)*np.array([0]*12+[.23,.49,.75,1]),d)
    d += (r-b)*np.exp(-(x/33)**2)
    d -= 18*np.exp(-((x-49)/17)**2-((y-578)/18)**2)
    d[:,1:-1] = .18*d[:,:-2]+.64*d[:,1:-1]+.18*d[:,2:]
    a = np.arange(1,8)*np.pi/14
    x = np.c_[x,w*np.cos(a)]
    d = np.c_[d,t+(h-t)*np.sin(a)]
    half = np.stack([x,y+0*x,d],-1)
    # A single continuous chart. Allocate more texels to the turn at the temple.
    u = np.r_[f[:12]*220,214,252,293,336, np.linspace(358,492,7)]
    G = np.concatenate([half[:,1:][:,::-1]*[-1,1,1],half],1)
    uv = np.stack([512+np.r_[-u[:0:-1],u]+0*G[...,1],G[...,1]-260],-1)
    add('face','Skin',grid_tris(world(G),True),grid_tris(uv,True)/1024)

    refs = Path(__file__).parent/'drawn'
    sheet = np.asarray(Image.open(refs/'faces_orc_chieftain.png').convert('RGB'),float)
    side = np.asarray(Image.open(refs/'profile_brug_chieftain.png').convert('RGB'),float)
    Y,U = np.mgrid[280:840,-512:512]
    X,_,D = pick(half,np.interp(Y,y[:,0],np.arange(len(y))),
                 np.interp(abs(U),u,np.arange(len(u)))).transpose(2,0,1)
    fx,fy = np.sign(U)*X/ratio,387+(Y-535)/ratio

    def fade(a,b,q):
        v = np.clip((q-a)/(b-a),0,1)
        return v*v*(3-2*v)

    def mix(a,b,v):
        return a+(b-a)*v[...,None]

    # Cropped hair follows the zigzag temple and wraps around the occiput.
    line = np.interp(Y,[375,401,461,495,526,532,578,625,680,706],
                     [406,446,400,426,430,484,568,599,647,705])
    shorn = fade(-3,3,D-line+3*np.sin(Y*.72))
    skin = np.array([190,156,27])*(1-.24*fade(559,811,Y))[...,None]
    # Cut strokes in the unfolded chart. They turn downwards towards
    # the centre of the nape, independent of occlusion by the ears.
    rng = np.random.default_rng(17)
    marks = Image.new('L',(1024,560))
    pen = ImageDraw.Draw(marks)
    for sign in (-1,1):
        for row in range(65,437,11):
            for col in range(190,500,22):
                u0 = col+rng.uniform(-10,10)
                v0 = row+rng.uniform(-5,5)
                theta = np.interp(u0,[180,285,355,420,490],[-.16,.08,.48,1.12,1.56])
                theta += rng.uniform(-.18,.18)
                dx,dy = np.cos(theta),np.sin(theta)
                length = rng.uniform(6,15)
                width = rng.uniform(.8,2.0)
                pen.polygon([(512+sign*(u0+dx*t-dy*h),v0+dy*t+dx*h)
                             for t,h in [(-length,1),(0,-width),(length,1),(0,width)]],
                            fill=int(rng.uniform(27,73)))
    shade = 1-np.array(marks)/255
    crop = np.array([197,164,139])*(shade*(1-.34*fade(409,702,Y)))[...,None]
    lateral = mix(skin,crop,shorn)
    edge = np.interp(fy,[282,301,338,366,387,412,445,505,539,562],
                     [75,79,87,96,99,103,98,101,77,25])
    edge += 6*np.exp(-((fy-360)/18)**2)
    weight = fade(edge,edge-10,X/ratio)*fade(285,206,abs(U))
    # Separate the moving expression paint from the solid rings and teeth.
    atlas = Image.new('RGB',(4096,1024),(153,128,29))
    for i in range(4):
        source_y = fy + (i==2)*np.interp(fy,[423,443,475,495,563],[0,13,22,28,0])
        # Carry the tail of the brow around the outer orbit.
        brow = fade(323,346,fy)*fade(386,368,fy)*fade(66,93,abs(fx))
        rgb = pick(sheet,source_y,196+384*i+fx*(1-.105*brow))
        rgb = mix(rgb,skin,fade(543,555,fy)*fade(24,8,abs(fx))*(i==2))
        R,B = rgb[...,0],rgb[...,2]
        tooth = (B>65)&(R>155)&(fy>425)&((abs(fx)>43)|((abs(fx)<17)&(fy>493+9*(i==1))))
        ring = (B>55)&(R<215)&(abs(fx)<26)&(fy>404)&(fy<450-8*(i==2))
        rgb = np.where((tooth|ring)[...,None],skin,rgb)
        # Keep the metal and the little central tooth entirely in relief.
        rgb = mix(rgb,skin,fade(32,18,abs(fx))*fade(414,422,fy)*fade(454,444,fy))
        rgb = mix(rgb,skin,fade(21,13,abs(fx))*fade(491,501,fy)*fade(563,547,fy))
        # Extend the lower lip up under each planted tusk.
        gap = abs(fx)-65
        base = 488+.36*gap
        mask = fade(25,15,abs(gap))*fade(base-19,base,fy)*fade(base+13,base+6,fy)
        lip_paint = pick(sheet, np.maximum(source_y,base+13+10*(i==1)+29*(i==2)),196+384*i+fx)
        rgb = mix(rgb,lip_paint,mask)
        # Blend the outer lip corner into the cheek below the war paint.
        corner = fade(63,83,abs(fx))*fade(451,482,fy)*fade(522,498,fy)
        rgb = mix(rgb,skin,corner)
        rgb = mix(rgb,skin,fade(493,502,fy)*fade(532,515,fy)*fade(42,72,abs(fx))*(i==2))
        pixels = mix(lateral,rgb,weight*(1-shorn))
        # Register the arch against depth as it turns out of frontal view.
        if i in (0,3):
            # Blend only past the ridge. Stay inside the painted silhouette.
            orbit = fade(91,120,X)*fade(385,351,D)*fade(436,458,Y)*fade(523,505,Y)
            tail = pick(side,Y,np.maximum(D,277))
            # Carry the dark arch across the change in projection.
            bridge = fade(78,95,X)*fade(134,115,X)*fade(461,473,Y)*fade(503,486,Y)
            pixels = mix(pixels,np.minimum(pixels,[62,49,55]),bridge)
            tail = mix(tail,np.minimum(tail,[66,54,61]),bridge)
            pixels = mix(pixels,tail,orbit)
        if i in (0,1):
            eye = fade(503,521,Y)*fade(564,548,Y)*fade(32,66,X)*fade(355,334,D)
            col = np.interp(X,[0,65,81,120,145],[0,40,48,68,97])
            detail = pick(sheet,387+(fy-387)*.86,196+384*i+np.sign(U)*col)
            pixels = mix(pixels,detail*np.array([1.28,1.29,1.13]),eye)
        # Fixed nose lighting above the expression-dependent upper lip.
        nose = fade(549,565,Y)*fade(615,594,Y)*fade(68,48,X)
        gold = np.array([213,173,28])*(1-.32*fade(579,604,Y))[...,None]
        nostril = np.exp(-((X-33)/13)**2-((Y-590)/9)**2)
        pixels = mix(pixels,gold*(1-.87*nostril[...,None]),nose)
        pixels = mix(pixels,np.array([43,34,40]),fade(355,343,Y-80*fade(525,695,D)))
        tile = Image.fromarray(np.uint8(np.clip(pixels,0,255)))
        atlas.paste((204,168,31),(i*1024+300,660,i*1024+330,690))
        atlas.paste(tile,(1024*i,20))
        atlas.paste(Image.fromarray(side[470:670,430:620].astype('uint8')),(1024*i+20,620))
    atlas.save(F.picture('brug_chieftain_face.png'))

    # Neck sinks into the collar and the rear of the jaw.
    a = np.arange(16)*np.pi/8
    neck = np.array([np.stack([rx*np.sin(a),0*a+yy,dd-rz*np.cos(a)],-1)
                     for yy,rx,dd,rz in [(567,140,510,155),(696,137,520,146),
                                         (809,140,560,151),(900,148,581,151)]])
    p = grid_tris(world(neck),True,True)
    F.M.add('neck','neck','Skin',p,corner_normals(p),np.full((*p.shape[:2],2),.004),ao=.5)

    # Slanted ear bowls. The inner rings roll over into the concha.
    for s in [-1,1]:
        a = np.arange(16)*np.pi/8
        ear = []
        for radius,lift in [(0,7),(.38,14),(.62,44),(.82,53),(1,24),(.87,-12),(0,-32)]:
            yy = 570+82*radius*np.sin(a)
            dd = 524+65*radius*np.cos(a)-.34*(yy-570)
            xx = 183+.53*(dd-524)+lift
            ear.append(np.stack([s*xx,yy,dd],-1))
        q = grid_tris(np.array(ear),s<0,True)
        uv = np.stack([q[...,2]-410,q[...,1]+150],-1)
        add('ear','Skin',world(q),uv/1024)

    def tube(name,mat,path,radii,axis,n=9):
        p,_ = sweep(world(path),round_profile(n),axis,scale=np.array(radii)*scale,crease=85)
        add(name,mat,p)

    def hoop(name,c,axis,r,w):
        a = np.arange(18)*np.pi/9
        tangent = unit(np.cross([0,1,0],axis))
        up = np.cross(axis,tangent)
        path = world(c)+scale*r*(np.sin(a[:,None])*tangent+np.cos(a[:,None])*up)
        if name=='nose_ring':
            # Tilt the hoop out of the sagittal projection to show the return.
            path = world(c)+scale*np.stack([r*np.sin(a),23*np.cos(a)-6*np.sin(a),
                                   -21*np.cos(a)-10*np.sin(a)],-1)
        p,_ = sweep(path,round_profile(7),axis,closed=True,scale=w*scale*(1-.1*np.cos(a)))
        add(name,'Steel',p)

    for s in [-1,1]:
        tube('tusk','Ivory',[(s*99,702,297),(s*104,695,285),(s*107,672,285),
                             (s*110,644,289),(s*109,617,287),(s*108,601,284)],
             [28,36,30,21,11,1],[0,0,1],11)
        hoop('earring',[208*s,650,501],unit([1.1*s,0,1]),41,11)
        # Roll the vermilion around the outside of the socket.
        roll = [(26,699,225),(54,700,224),(79,706,240),(102,713,260),
                (124,713,286),(138,706,309),(138,696,324),(126,680,332)]
        lip,_ = sweep(world(np.array(roll)*[s,1,1]),round_profile(8),[0,1,0],
                      scale=scale*np.array([7,15,18,19,18,15,10,2]))
        add('lip','Skin',lip,np.broadcast_to([.305,.66],(*lip.shape[:2],2)))
    tube('fang','Ivory',[(0,707,224),(0,721,215),(0,744,210),(0,767,207)],
         [18,19,12,1],[0,0,1])
    hoop('nose_ring',[0,603,219],unit([0,.95,1]),33,10.8)

    # Inclined studded band with rolled edges.
    def band(a):
        return np.stack([166*np.sin(a),397-61*np.cos(a)-23*np.sin(a)**2,
                         515-184*np.cos(a)],-1)

    a = np.arange(32)*np.pi/16
    normal = np.stack([np.sin(a),0*a,np.cos(a)],-1)
    path = world(band(a))
    prof = np.array([[39,-22],[39,2],[34,10],[26,10],[23,4],[-23,4],
                     [-26,10],[-34,10],[-39,2],[-39,-22]])
    p,_ = sweep(path,prof*scale,normal,closed=True)
    add('band','Shirt',p,crease=50)
    for i in range(12):
        a = i*np.pi/6
        n = np.array([np.sin(a),0,np.cos(a)])
        p,_ = dome(world(band(a))+scale*2*n,n,19*scale,16*scale,9,2)
        add('band_stud','Steel',p)

    # Fill the opening inside the band with a domed root.
    a = np.arange(20)*np.pi/10
    cap = np.array([band(a)+np.stack([(k-1)*166*np.sin(a),0*a+off,
                                       (1-k)*184*np.cos(a)],-1)
                    for k,off in [(0,-72),(.72,-55),(.955,-28),(.95,20),(0,22)]])
    p = grid_tris(world(cap),True,True)
    add('roots','Hair',p,np.full((*p.shape[:2],2),.05))

    # The fan sweeps both back and to his left. Each lock has its own
    # longitudinal chart, continuous across the back of the sweep.
    clumps(F.picture('brug_chieftain_hair.png'),[25,15,22],[57,46,54],[115,101,114],[54,41,52],7,contrast=.18)
    locks = [
        (44, [(-32, 334, 432), (-92, 236, 358), (-156, 198, 341), (-173, 120, 377)]),
        (53, [(-41.76, 349, 446.94), (-112, 223, 409), (-131, 126, 450), (-72, 69, 502), (-24, 44, 545)]),
        (58, [(9, 342, 392), (-51, 217, 471), (-40, 123, 552), (0, 80, 614), (62, 65, 698)]),
        (59, [(44, 336, 404), (31, 238, 520), (67, 173, 631), (117, 142, 713), (177, 145, 804)]),
        (62, [(77, 343, 437), (97, 284, 616), (154, 236, 721), (203, 236, 803), (251, 304, 875)]),
        (56, [(64.08, 383, 563.97), (124, 299, 675), (191, 319, 768), (220, 342, 808), (248, 419, 843)]),
        (49, [(56, 425, 610), (73, 332, 706), (176, 420, 766), (185, 511, 767)]),
        (48, [(-60,330,450),(-148,228,401),(-188,178,415),(-204,134,466)]),
        (51, [(-73,344,505),(-151,260,489),(-198,202,532),(-211,183,619)]),
        (56, [(-67,365,557),(-119,264,594),(-156,216,688),(-177,261,790)]),
        (54, [(-29,395,601),(-65,292,684),(-84,308,771),(-96,385,827)]),
        (61, [(0,365,523),(-43,249,531),(-80,165,597),(-100,137,697)]),
    ]
    for i, (width, way) in enumerate(locks):
        v = np.linspace(0,1,10) ** .89
        c = world(spline(np.array(way,float),v))
        _,n,b = frames(c)
        a = np.arange(9)*np.pi*2/9
        radius = scale*width*np.interp(v,[0,.32,.55,.73,.9,1],[.54,1,.95,.63,.22,0])
        ring = c[:,None]+radius[:,None,None]*(n[:,None]*np.cos(a[:,None])+b[:,None]*np.sin(a[:,None]))
        tex = np.stack(np.meshgrid((i%8+.5+.47*np.cos(a))/8,.02+.96*v),-1)
        ring = np.concatenate([np.broadcast_to(c[0],ring[:1].shape),ring])
        tex = np.concatenate([tex[:1],tex])
        c = np.vstack([c[0],c])
        q = grid_tris(ring,False,True)
        uv = grid_tris(tex,False,True)
        axes = grid_tris(np.broadcast_to(c[:,None],ring.shape),False,True)
        normals = np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])
        if np.sum(normals*(q[:,0]-axes[:,0])) < 0:
            q,uv = q[:,::-1],uv[:,::-1]
        add('topknot','Hair',q,uv,.64)
    return H
