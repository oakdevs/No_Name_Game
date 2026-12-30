"""Akane. Measurements in pixels of the 1024px side portrait, x lateral, y down, d posterior."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from kit import v3, unit, grid_tris, corner_normals, spline, frames, dome, outward
from parts_profile import Profile
from face_drawn import pick
from parts_shrine import cord, cord_knot, tassel


def head(F, H):
    scale = H.s * .103 / 210
    skin = (243,161,124)
    axis = [(0,0),(1024,430)]
    p = Profile(F.M,'akane',(197,389,210/121),(420,455),H.place((0,.909,-.027)),
                scale,skin,(118,22,38),(axis,axis))
    world = p.world
    # The side portrait has a longer nose and higher lip than the expression sheet.
    # Keep the landmarks of the sheet in UV space and interpolate between them.
    rows = [
        # y   half  tip base pupil lash temple back
        (155,  53, 345,345,355,378,434,515),
        (220, 121, 289,289,303,343,426,586),
        (290, 141, 262,262,282,327,421,604),
        (340, 145, 252,252,286,352,416,606),
        (368, 145, 250,250,284,355,416,601),
        (388, 145, 251,267,301,367,420,595),
        (405, 144, 253,273,304,373,419,587),
        (420, 143, 254,275,305,374,418,579),
        (438, 141, 251,272,302,367,414,574),
        (452, 139, 245,260,282,344,410,568),
        (470, 135, 233,251,268,316,405,554),
        (486, 131, 218,248,266,315,402,541),
        (494, 129, 209,247,266,313,399,534),
        (500, 127, 207,246,265,310,394,527),
        (507, 125, 211,244,264,309,391,520),
        (514, 122, 218,241,264,308,388,515),
        (522, 119, 231,239,266,309,384,507),
        (530, 115, 236,239,271,309,380,499),
        (538, 111, 236,240,278,314,376,490),
        (544, 108, 233,240,292,317,373,482),
        (550, 104, 236,243,298,321,371,477),
        (556, 100, 245,249,301,324,369,470),
        (561,  96, 246,249,294,324,366,461),
        (568,  91, 243,248,291,321,360,451),
        (575,  85, 247,251,289,318,355,438),
        (584,  77, 255,258,284,312,346,422),
        (596,  65, 256,259,276,304,335,397),
        (609,  50, 256,258,269,290,317,370),
        (619,  36, 259,260,267,282,303,340),
        (626,  23, 266,267,271,279,293,310),
        (630,   5, 278,278,279,280,282,285)]
    y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
    f = np.array([0,.07,.14,.21,.29,.38,.48,.58,.68,.78,.86,.93,.98,1])
    x = w*f
    d = np.where(f<.48,b+(m-b)*(f/.48)**1.55,
                 np.where(f<.86,m+(o-m)*(f-.48)/.38,o+(t-o)*np.maximum(0,(f-.86)/.14)**1.65))
    d += (r-b)*np.exp(-(x/np.interp(y,[390,480,500,517,530],[25,16,18,20,26]))**2)
    # Keep the iris plane nearly frontal. The temple turns away more
    # steeply beyond the iris, giving the fine lash a longer profile.
    eye_depth = np.interp(f,[0,.14,.29,.38,.48,.58,.68,.78,.86,1],
                         [0,1,4,2,-3,-10,-10,-4,0,0])
    d += eye_depth*np.exp(-((y-421)/31)**4)
    d -= 7*np.exp(-((x-19)/9)**2-((y-512)/8)**2)
    d[:,1:-1] = .6*d[:,1:-1]+.2*(d[:,:-2]+d[:,2:])
    a = np.arange(1,4)*np.pi/6
    X = np.column_stack((x,w*np.cos(a)))
    Z = np.column_stack((d,t+(h-t)*np.sin(a)))
    U = np.column_stack((x,w*(1+a)))
    def mirror(q,sign=1):
        return np.column_stack((sign*q[:,1:][:,::-1],q))
    G = np.stack((mirror(X,-1),y+0*mirror(X),mirror(Z)),-1)
    u = np.clip(mirror(U,-1)/p.ratio,-175,175)
    v = np.interp(G[...,1],[155,420,500,514,556,630],[236,389,431,439,466,510])
    uv = np.stack((192+u,v),-1)
    P = grid_tris(world(G),True)
    N = corner_normals(P,115)
    # Broad, softly lit cheek planes leave the drawn lashes and lip in charge of expression.
    local = (P-p.origin)/scale
    soft = unit(local*[1, .54, .72]+[0,15,0])
    F.add('head','head','Skin',P,unit(N*.33+soft*.67),grid_tris(uv,True)/1024,ao=.18)
    # Paint only the exposed features. Isolate brows from the overlapping fringe.
    yy,xx = np.mgrid[:700,:384]
    dx = abs(xx-192)
    # Register the painted outer lash through the actual depths of the eye sections.
    screen_y = np.interp(yy,[236,389,431,439,466,510],[155,420,500,514,556,630])
    fractions = dx*p.ratio/np.interp(screen_y,y[:,0],w[:,0])
    depths = np.array([np.interp(screen_y[:,0],y[:,0],q) for q in d.T]).T
    columns = np.array([np.interp(u,f,q) for u,q in zip(fractions,depths)])
    side = np.asarray(Image.open(F.picture('drawn/profile_akane.png')).convert('RGB'),float)
    lash = pick(side,screen_y,columns)
    # Keep front iris registration. Carry the outer liner toward the temple
    # along the painted side contour, stopping before the cheek lock.
    mix = np.clip((columns-305)/20,0,1)*np.clip((380-columns)/9,0,1)
    mix *= np.clip((34-abs(screen_y-416))/9,0,1)
    # The painted hairline runs diagonally behind the outer corner.
    edge = np.interp(screen_y,[390,405,420,442],[378,384,375,362])
    mix *= np.clip((edge-columns)/8,0,1)
    for i,atlas in enumerate(p.atlas):
        cx = [197,196,196,196][i]
        src = np.asarray(p.sheet.crop((384*i+cx-192,0,384*i+cx+192,700)),float)
        if i == 1:
            # The left brow is partly obscured by the painted fringe.
            src = np.where(((xx<192)&(yy<372))[...,None],src[yy,192+np.minimum(dx,191)],src)
        mask = Image.new('L',(384,700))
        brush = ImageDraw.Draw(mask)
        for s in (-1,1):
            brow = [
                [(16,377),(25,366),(36,349),(61,355),(66,370),(78,375),(69,391),(60,403),(16,407)],
                [(9,397),(12,386),(27,375),(49,357),(63,352),(66,370),(79,376),(64,405),(18,407)],
                [(9,357),(13,336),(30,347),(57,353),(65,370),(77,381),(63,401),(18,403)],
                [(16,377),(25,366),(36,349),(61,355),(66,370),(78,375),(69,397),(55,411),(16,407)]][i]
            brush.polygon([(192+s*x,y) for x,y in brow],255)
        brush.ellipse((174,411,210,454),255)
        brush.ellipse((149,431,235,495),255)
        alpha = np.asarray(mask.filter(ImageFilter.GaussianBlur(1.55)),float)/255
        alpha *= 1-np.clip((yy-404)/10,0,1)*(1-np.clip((44-dx)/15,0,1)*np.clip((497-yy)/13,0,1))
        base = np.array([255,190,148])-np.clip((yy-425)/100,0,1)[...,None]*[12,24,19]
        base = base - np.clip((dx-44)/55,0,1)[...,None]*[10,22,16]
        base += np.exp(-((yy-438)/38)**2-(dx/50)**2)[...,None]*[0,9,9]
        alpha = np.maximum(alpha,np.clip((24-abs(yy-465))/6,0,1)*np.clip((36-dx)/9,0,1))
        rgb = base+(src-base)*(alpha*np.where((yy>409)&(i!=1),np.clip((228-src[...,1])/97,.2,1),1))[...,None]
        if i == 0:
            wing = np.clip((dx-43)/27,0,1)
            lid = np.clip((23-abs(yy-388))/9,0,1)*np.clip((dx-12)/9,0,1)
            row = yy+lid*((yy-389)*.13+wing*3-1)
            rgb = pick(rgb,row,xx)
            # Clear the residual front lashes outside the registered contour.
            clear = np.clip((dx-52)/9,0,1)*np.clip((26-abs(yy-388))/8,0,1)
            rgb += (base-rgb)*clear[...,None]
            rgb += (lash-rgb)*mix[...,None]
            rgb += (rgb-135)*(.23*lid[...,None])
        atlas.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))))
        ImageDraw.Draw(atlas).rectangle((0,0,30,30),skin)
        ImageDraw.Draw(atlas).rectangle((500,750,700,850),(84,9,21))
        ImageDraw.Draw(atlas).rectangle((440,0,1023,730),(247,172,128))
    p.finish()
    p.ears([(385,134,6,414,434),(401,143,17,400,459),(441,145,18,399,451),
            (471,138,13,403,433),(478,132,5,410,423)],10)
    # Flare the neck into the opening of the kimono.
    a = np.arange(16)*np.pi/8
    neck = np.array([p.origin+[0,y-p.origin[1],z]+np.stack((rx*np.sin(a),0*a,rz*np.cos(a)),1)
                     for y,z,rx,rz in [(.961,-.009,.031,.034),(.92,-.006,.030,.035),
                                       (.892,-.007,.030,.033),(.867,.002,.036,.040),(.843,.009,.042,.046)]])
    neck = grid_tris(neck,True,wrap_u=True)
    F.add('neck','neck','Skin',neck,corner_normals(neck),np.full((*neck.shape[:2],2),.004),ao=.38)

    # A continuous pigment strip wraps each curl. Longitudinal brush marks
    # follow the sweep even where the tips double back on themselves.
    V,A = np.mgrid[0:512,0:768]
    V = V/512
    A = (A-8)/751*2*np.pi
    u = np.sin(A+.075*np.sin(V*8))
    light = (.13+.54*(1-u*u)**1.4+.32*np.exp(-((u+.27)/.23)**2)+.145*np.exp(-((u-.17)/.14)**2))
    light *= .86+.14*np.sin(V*np.pi)+.11*np.sin(V*13-2+u*.5)
    light += (.04*np.sin(A*22+V*4)+.031*np.sin(A*48+V*7)+.009*np.cos(A*109-V*7))*(1-u*u)
    palette = [(47,4,13),(111,13,27),(181,35,52),(222,59,77),(252,108,125),(255,171,167)]
    pigment = np.stack([np.interp(light,[0,.25,.55,.8,1,1.23],c) for c in zip(*palette)],-1)
    edge = np.abs(u)
    glint = np.exp(-((edge-.99)/.134)**2)*(.32+.05*np.sin(10*V-1))
    side_light = light+glint+.022*np.sin(A*26-V*4)
    secondary = np.stack([np.interp(side_light,[0,.25,.55,.8,1,1.23],c)
                          for c in zip(*palette)],-1)
    tex = Image.fromarray(np.uint8(np.concatenate([pigment,secondary],axis=0)))
    ImageDraw.Draw(tex).rectangle((0,480,767,511),(141,104,43))
    tex.save(F.picture('akane_hair.png'))

    def wave(path,normal,steps,chain=None,tone=1,n=8):
        # x, height, depth, half breadth in the view, relief
        if not chain:
            steps = round(steps*.79)
        t = np.linspace(0,1,steps)
        q = spline(path,t)
        c = world(q[:,:3])
        guide = normal
        if chain == 'hair1':
            # Turn the highlights over the crown as the strands descend.
            guide = np.tile(np.array(normal,float),(steps,1))
            guide[:,1] = np.clip((275-q[:,1])/108,0,1)
        _,N,B = frames(c,guide)
        a = np.linspace(0,2*np.pi,n+1)
        R = c[:,None]+scale*(N[:,None]*np.cos(a)[None,:,None]*q[:,None,4:5]
                            +B[:,None]*np.sin(a)[None,:,None]*q[:,None,3:4])
        uv = np.stack(np.meshgrid(np.linspace(8,759,n+1),8+462*t),-1)/[768,512]
        uv[...,1] = (uv[...,1]+int(abs(normal[0])>.9))*.5
        if chain == 'chest':
            # The lapel curl rests on the robe. Bury its root under the
            # temple locks so it can stay on the chest as the chin lowers.
            tris = grid_tris(R)
            F.add('lapel_curl','chest','Hair',tris,corner_normals(tris,115),grid_tris(uv),ao=.28)
        else:
            p.add('hair_wave',grid_tris(R),grid_tris(uv),'Hair',tone,chain,115)

    # Underpainting and volume under the part, narrowing behind the jaw.
    p.volume('under',[(97,-20,20,366,490),(163,-130,130,308,581),
                      (264,-171,171,298,650),(368,-175,175,322,687,145),
                      (450,-166,166,382,666,105),(566,-160,160,438,679,66),
                      (690,-167,167,617,740),(840,-159,159,675,780),
                      (992,-110,110,691,749),(1110,-39,39,702,729)],16,mode=(600,800),tint=.72,chain='hair1')
    # The central bang, then the parted temples and the small cheek hooks.
    wave([(0,164,323,5,6),(-8,214,269,47,42),(-6,280,246,64,53),
          (-3,350,230,49,39),(10,402,231,22,20),(23,449,260,1,1)],(0,0,1),17,n=10)
    for s in (-1,1):
        side = 'hair0' if s==1 else 'hair2'
        def lock(points,normal,steps,chain=None,tone=1,n=8):
            wave([(x*s,*rest) for x,*rest in points],(s*normal[0],*normal[1:]),steps,chain,tone,n)
        lock([(1,168,336,18,23),(49,208,289,41,40),(75,278,269,38,28),
              (69,344,254,25,15),(42,402,262,1,1)],(.35,0,1),14)
        lock([(3,167,327,14,15),(67,199,331,49,47),(113,287,336,55,48),
              (140,337,384,47,42),(155,363,438,30,24),(181,395,498,1,1)],(.78,0,1),17,n=10)
        lock([(104,272,394,11,14),(146,350,398,37,32),(144,411,420,30,23),
              (139,461,380,19,13),(102,488,329,1,1)],(1,0,.6),13)
        lock([(132,313,444,15,10),(145,391,445,42,28),(142,459,421,35,22),
              (137,511,382,22,16),(130,546,375,11,9),(146,574,390,1,1)],(1,0,.55),15)
        # Upper rolls curl away from the centre part.
        lock([(0,189,337,16,14),(51,158,333,41,40),(104,157,365,51,49),
              (141,202,430,49,45),(155,266,531,45,40),(173,345,550,6,7)],(.38,.66,1),17,n=10)
        lock([(0,144,347,19,17),(45,110,395,53,46),(111,103,478,60,56),
              (157,136,556,64,55),(177,199,608,52,47),(163,308,649,7,6)],(.75,.9,.35),18)
        # Broad concentric arcs. Keep their cross sections round through the
        # return so that a second wave can grow over the tip of the first.
        lock([(40,197,371,8,8),(95,130,481,52,51),(119,114,607,67,62),
              (136,151,687,67,64),(132,234,717,55,45),(54,322,701,4,4)],(1,.22,0),25)
        lock([(99,250,429,11,14),(149,221,554,61,53),(164,245,666,74,61),
              (158,319,751,73,61),(142,410,750,59,51),(118,500,689,36,28),
              (94,567,696,2,2)],(1,0,0),28,n=10)
        lock([(135,295,439,14,16),(176,352,568,61,48),(198,404,690,72,54),
              (197,470,751,69,56),(181,546,739,56,50),(159,635,667,41,35),
              (133,719,683,2,2)],(1,0,0),26,side,n=9)
        lock([(122,357,464,10,14),(162,472,565,64,50),(199,535,649,76,65),
              (244,615,745,79,67),(270,709,751,73,62),(250,804,706,64,51),
              (223,897,703,50,41),(190,943,725,27,21),(155,973,736,1,1)],(1,0,0),32,side,n=9)
        lock([(141,368,467,10,12),(157,478,481,49,40),(173,585,493,58,49),
              (216,667,549,58,52),(284,724,638,65,56),(332,801,681,68,56),
              (333,881,654,58,49),(292,944,625,42,35),(238,994,638,24,21),
              (209,1009,699,1,1)],(1,0,0),34,"hair3" if s==1 else "hair4",n=9)
        # A pair of offset rear waves follows the same bend as the centre.
        lock([(60,119,501,12,10),(79,156,654,68,61),(93,245,719,86,73),
              (91,380,710,91,77),(75,516,693,87,81),(142,674,739,103,86),
              (184,806,762,99,82),(154,922,726,88,74),(128,1039,721,77,68),
              (148,1132,732,57,49),(218,1160,745,32,27),(286,1118,727,1,1)],
              (0,0,-1),42,'hair1',.91)
        if s<0:
            # Follow the right collar forward, then dip over the embroidered lapel.
            lock([(132,512,435,6,6),(147,572,423,31,23),(137,637,388,31,24),
                  (134,698,316,31,24),(145,756,262,33,25),(171,826,224,35,24),
                  (172,905,194,36,25),(137,985,159,31,25),(143,1047,154,21,17),
                  (192,1089,145,1,1)],(0,0,1),34,'chest')
    wave([(-48,86,525,8,9),(-40,160,700,72,63),(-16,254,740,84,71),
          (29,371,740,85,68),(25,477,744,75,61),(-26,592,746,73,61),
          (-43,719,789,75,64),(5,851,785,79,70),(27,949,754,70,60),
          (-21,1070,767,63,57),(-21,1158,782,56,47),(30,1241,785,44,39),
          (19,1310,759,30,24),(-55,1340,742,1,1)],(0,0,-1),52,'hair1')

    for s in (-1,1):
        normal = unit(v3(s*.66,0,.751))
        back = v3(.751*s,0,-.66)
        up = v3(0,1,0)
        c = world((207*s,284,474))
        k = world((209*s,417,479))
        for length,height in [(91,162),(195,81),(213,-48)]:
            way = back*length+up*height
            cross = unit(np.cross(way,normal))
            mid = c-normal*scale*14
            rings = np.array([[mid+scale*(way*t+cross*u*w+normal*(1-abs(u))*h)
                               for u in (-1,0,1)] for t,w,h in
                              [(0,1,0),(.4,37,15),(.66,39,18),(.85,20,11),(1,.2,0)]])
            P = grid_tris(rings)
            P = np.concatenate((P,P[:,::-1]))
            p.add('leaf',P,np.broadcast_to([.5,.485],(*P.shape[:2],2)),'Hair',crease=40)
        # Five solid petals, each tapering into the centre, with round raised pollen.
        for j in range(5):
            angle = np.deg2rad(72*j+6)
            axis = back*np.sin(angle)+up*np.cos(angle)
            tangent = np.cross(normal,axis)
            phi = np.arange(10)*np.pi/5
            rim = c+scale*(axis*52+normal*(13+j%2*5))
            rings = []
            for h,radius in [(-12,.03),(-8,.86),(1,1),(10,.91),(15,.56),(17,.01)]:
                u = radius*np.cos(phi)[:,None]
                v = radius*np.sin(phi)[:,None]
                rings.append(rim+scale*(axis*u*42+tangent*v*43*(1+.22*u)+normal*(h+9*u+6*v*v)))
            P = outward(grid_tris(np.array(rings),wrap_u=True),rim)
            tone = .74+.26*np.clip(((P-c)@axis)/scale/65,0,1)
            F.add('camellia','head','Petal',P,corner_normals(P,83),col=tone[...,None]*[1,.98,.96],ao=.32)
        for j in range(8):
            angle = j*2*np.pi/7
            off = (up*np.cos(angle)+back*np.sin(angle))*20 if j else up*0
            center = c+scale*(off+normal*(33 if j else 41))
            F.add('stamen','head','Yellow',*dome(center,normal,scale*12,scale*14,6,2),ao=.3)
        cord(F,'stem','head','Cord',[c,k,world((193*s,489,463))],scale*14,normal,steps=6)
        cord_knot(F,k,normal,scale*108,scale*12.5,loops=[(32,1,.32),(148,1,.32),
                  (-24,.95,.31),(204,.95,.31)],ao=.26)
        tassel(F,world((193*s,471,463)),(0,-1,0),scale*170,scale*47,'Cord',front=normal,cap_ln=.27,ao=.3,folds=9)
        threads = F.M.parts[-2]
        radii = np.linalg.norm((threads['P']-world((193*s,417,463)))[...,[0,2]],axis=-1)/scale
        drop = (k[1]-threads['P'][...,1])/scale
        ref = np.interp(drop,[105,128,176,241,244],[21,28,40,47,42])
        threads['col'] = np.repeat(np.clip(1+3*(radii/ref-1),.26,1)[...,None],3,-1)
