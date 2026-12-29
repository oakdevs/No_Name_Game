"""Neris. Survey in an 810 pixel square, with a half-size Profile chart."""
from parts import *
from parts_profile import Profile
from parts_magic import rhomb_drop
from parts_witch import WitchHat, bird_skull, chain_of, flower, lavender, long_bone
from parts_finery import small_leaf
from parts_hair import Mane
from hair_paint import ribbons
from face_drawn import pick
from PIL import Image, ImageFilter


def head_neris(F, H):
    start = len(F.M.parts)
    eye = H.place((0, .879, 0))
    scale = .0825 / 150
    axis = [(0, 0), (405, 430)]
    p = Profile(F.M, 'neris', (206.5, 395, .75), (176, 166), eye, scale*2,
                (240,171,142), (116,124,112), (axis,axis))

    def world(x,y,d):
        return p.world(np.array([x,y,d])*.5)

    def local(x,y,d):
        return H.local(world(x,y,d))

    # Height, half span and depths at bridge, nose root, iris, lash, ear and nape.
    rows = [
        (185,65,285,285,298,330,372,450),
        (245,97,255,255,268,307,366,491),
        (291,107,249,249,261,300,359,504),
        (310,108,246,246,261,306,358,507),
        (328,108,247,249,260,296,356,506),
        (341,107,247,254,278,322,355,501),
        (352,106,245,255,281,325,354,498),
        (363,105,241,251,274,317,353,493),
        (376,103,232,246,258,298,352,485),
        (390,100,220,244,257,296,351,480),
        (398,98,211,243,256,295,350,474),
        (403,97,210,242,256,294,349,469),
        (410,95,216,241,256,293,348,461),
        (417,93,229,240,258,292,346,453),
        (424,91,233,239,261,293,345,446),
        (431,88,232,236,264,294,343,437),
        (435,86,229,234,265,295,342,430),
        (441,83,233,238,266,295,339,420),
        (444,81,240,240,266,293,338,414),
        (450,78,237,241,265,291,334,402),
        (455,75,239,244,262,287,331,391),
        (461,71,246,248,260,284,326,379),
        (470,63,248,250,260,280,318,360),
        (484,49,247,249,258,274,301,335),
        (495,31,251,253,261,275,286,303),
        (501,13,258,260,265,270,275,280),
        (502,1,264,264,265,266,267,268)]
    p.face(np.array(rows)*.5,
           [(318,43),(364,63),(383,73),(398,69),(413,63),(428,50),
            (446,48),(466,43),(487,27),(498,10)],
           (204,8,5,2.2), [(150,10),(180,6),(201,7),(212,10),(224,15)], (221,18,1),
           exceptions=[[(163,320),(240,320),(220,371),(213,401),(187,372),(166,362)]])
    # Set the eye socket in profile independently of the nose. The iris
    # sits on a shallow part of the curve and the lash wraps around it.
    face = F.M.parts[-1]
    pos = face['P']
    x,y,d = ((pos-eye)/[scale,-scale,-scale]+[0,352,332]).transpose(2,0,1)
    ax = abs(x)
    orbit = np.interp(ax,[0,12,24,38,49,64,78,90,106],
                      [246,258,272,280,284,291,308,331,354])
    blend = np.interp(y,[310,328,343,363,376,390],[0,.56,1,1,.60,0])
    blend *= np.interp(ax,[0,14,95,107],[0,1,1,0])*(d<355)
    d += (orbit-d)*blend
    # Recess the seam between the vermilion edges.
    d += np.interp(y,[435,441,444,450,455],[0,4,3,3,0],left=0,right=0)*np.clip(1-ax/19,0,1)
    # Tuck the ramus up into the neck, retaining the frontal width.
    y -= np.interp(d,[260,305,353,392,450],[0,4,12,20,0])*np.clip((y-413)/42,0,1)
    pos[:] = eye + (np.stack([x,y,d],-1)-[0,352,332])*[scale,-scale,-scale]
    face['N'] = corner_normals(pos,100)
    # Exclude the wisps on the painted cheeks. Preserve lashes and the beauty spot.
    for tile in p.atlas:
        area = np.array(tile.crop((0,0,384,710)),float)
        yy,xx = np.mgrid[:710,:384]
        edge = np.interp(yy,[368,378,385,395,404],[64,54,47,37,35])
        edge -= (xx<192)*np.interp(yy,[369,383,395],[0,10,3])
        fade = np.clip((abs(xx-192)-edge)/5,0,1)*np.clip((yy-368)/6,0,1)
        fade *= np.clip((416-yy)/13,0,1)
        area += (np.array([248,177,147])-area)*fade[...,None]
        # The painted bang crosses the nose bridge. Keep the wrinkles on
        # the effort tile and let the mesh supply the overlapping fringe.
        x = xx-192
        brow = np.interp(x,[-68,-45,-19,0,19,43,66],[328,329,334,339,332,328,330])
        hairline = np.clip((brow-yy)/4,0,1)
        if tile is not p.atlas[2]:
            hairline *= np.clip((335-yy)/5,0,1)
        else:
            hairline *= np.clip((328-yy)/6,0,1)
        area += (np.array([236,161,134])-area)*hairline[...,None]
        left = np.clip((yy-366)/9,0,1)*np.clip((411-yy)/10,0,1)
        area += (np.array([248,177,147])-area)*(left*np.clip((-x-38)/6,0,1))[...,None]
        # Trace the neutral liner from inner corner to outer wing. The
        # slope is measured along the new socket, before the cheek turns.
        if tile is p.atlas[0]:
            span=abs(x)
            seam=np.interp(span,[13,20,29,41,52,60,65],[359,355,351,349,347,344,340])
            thick=np.interp(span,[13,22,34,50,59,65],[.7,2,3.1,3.8,2.5,.5])
            ink=np.clip(thick+.6-abs(yy-seam),0,1)*np.clip((span-12)/3,0,1)*np.clip((66-span)/3,0,1)
            area+=([17,8,12]-area)*ink[...,None]
        # Keep a round spot at the outer cheek as the section turns.
        spot = np.clip(6-np.hypot(x-52,yy-374),0,1)
        area += ([247,174,144]-area)*spot[...,None]
        ink = np.clip(2.92-np.hypot((x-52)*1.54,yy-374-.51*(x-52)),0,1)
        area += ([28,14,13]-area)*ink[...,None]
        if tile is p.atlas[0]:
            neutral=area.copy()
        if tile is p.atlas[1] or tile is p.atlas[2]:
            # Compress the painted aperture into the shared lip contour.
            # Keep the neutral nose and philtrum above the upper lip.
            shout = tile is p.atlas[2]
            src_y=np.interp(yy,[401,410,416,422,428,435,459],
                [389,397,405,415,428,441,459] if shout else
                [397,407,412,419,427,433,459])
            mouth=pick(area,src_y,192+x*(1.05 if shout else 1.02))
            border=np.clip((yy-373)/7,0,1)*np.clip((40-abs(x))/7,0,1)
            muzzle=neutral+(mouth-neutral)*np.clip((yy-406)/4,0,1)[...,None]
            area += (muzzle-area)*border[...,None]
            if not shout:
                # Shade the enamel under the lips, keeping the bite inside
                # the shadow cast by the upper and lower edges.
                edge_light=np.interp(yy,[414,417,421,425,428,431],[0,.55,1,1,.48,0])
                mask=np.clip((area[...,1]-95)/70,0,1)*np.clip((23-abs(x))/4,0,1)
                area+=([86,36,40]-area)*(mask*(1-edge_light)*np.clip((10-abs(yy-423))/3,0,1))[...,None]
        else:
            lift=4.25*np.clip((abs(x)-9)/17,0,1)**2*np.clip((19-abs(yy-420))/10,0,1)
            area=pick(area,yy+lift,xx)
        patch = Image.fromarray(area.astype('uint8'))
        tile.paste(patch.filter(ImageFilter.UnsharpMask(radius=1.1,percent=58,threshold=4)))
        tile.paste(p.skin,(0,0,23,23))
    p.neck(.036,.039,-.030,.84,.932)
    p.paint(lambda r,g,b:(g>r)&(g>b), ear_mask=lambda r,g,b:(r>g+20)&(g>b)&(r>90))
    p.ears(np.array([(348,109,5,395,413),(360,110,13,366,438),
                     (379,110,17,356,442),(400,107,15,365,426),
                     (420,104,12,378,405),(428,102,5,386,398)])*.5,n=9)
    # The two small flower colours share the static portion of each expression.
    for tile in p.atlas:
        tile.paste((255,240,220),(700,800,800,900))
        tile.paste((173,109,163),(800,800,900,900))
    p.finish()

    pale = ('#4a5047','#a4aa9d','#e6e8da','#b0b8a9')
    shade = ('#363d34','#81897c','#c4cdbd','#90998c')
    ribbons(F.picture('neris_hair.png'), [pale,shade]*4, shine=.68,dark=.72)
    M = Mane(H, seed=6)

    def lock(s, path, w, h, normal, strip=0, steps=11, point=1.85):
        M.raw([local(s*x,y,d) for x,y,d in path],w*scale/H.s,h*scale/H.s,
              normals=v3(s*normal[0],0,normal[1]),strip=strip,
              steps=steps,sides=5,root=.74,belly=.4,point=point,flat=.75)

    # Parting and swept forelock.
    lock(-1, [(14,160,322),(28,224,260),(27,286,235),(11,331,240),(-19,360,264)],34,18,(0,1))
    lock(1, [(18,166,314),(14,222,271),(12,281,246),(20,324,255)],20,14,(0,1),2)
    lock(-1, [(49,164,300),(70,235,246),(86,285,214),(85,310,215)],19,12,(.25,1),2)
    lock(-1, [(90,178,335),(125,258,300),(169,306,303),(187,300,314)],22,14,(.4,1))
    for s in (1,-1):
        lock(s,[(37,163,325),(62,228,295),(88,284,299),(99,325,337)],35,22,(.6,1),2)
        lock(s,[(79,176,349),(105,246,324),(119,307,359),(121,363,370),(115,393,360),(103,406,342),(84,411,312)],32,24,(1,.24),0,17,1.45)
        lock(s,[(92,182,372),(127,266,339),(145,332,402),(155,382,474),(151,427,489),(138,466,460)],36,24,(1,.3),2,14)
        # The underside of the raised brim exposes the root above the far temple.
        lock(s,[(65,172,386),(109,209,411),(110,263,433),(102,308,456),
                (123,366,465),(116,407,427)],62,26,(1,.05),3,10,2.4)
        lock(s,[(37,170,319),(66,220,269),(72,262,254),(78,290,271),
                (89,314,307)],26,16,(.4,1),2,9)
        for i in range(4):
            d=421+i*36
            x=[128,122,91,48][i]
            lock(s,[(x*.6,253,d-47),(x,292,d),(x+9,382,d+37),
                    (x,435,d+20),(87,477,467+i*14),(90,546,492)],
                 44,31,(1,-.2-i*.45),1+i%3,7,3)
        lock(s,[(17,261,507),(22,356,556),(31,440,542),(67,514,514),(94,562,533)],46,32,(.1,-1),1,10,3)
        # A single fluted roll between cuffs. Parallel transport keeps all six
        # grooves continuous around the bend, including the inside of the loop.
        loop=[(128,553,391),(164,522,454),(186,518,519),(188,543,582),
              (166,582,602),(119,599,601),(85,605,586)]
        t=np.linspace(0,1,15)
        center=spline([world(s*x,y,d) for x,y,d in loop],t)
        tangent=unit(np.gradient(center,axis=0))
        r=spline([34,57,74,87,77,49,18],t)*scale
        prev=v3(0,1,0)
        rings=[]
        for c,d,radius,v in zip(center,tangent,r,t):
            prev=unit(prev-d*(prev@d))
            a=np.arange(24)*np.pi/12
            depth=radius*(1-.095*np.maximum(0,np.cos(6*a)))
            a=a+s*v*1.48
            rings.append(c+prev*(np.cos(a)*depth)[:,None]+np.cross(d,prev)*(np.sin(a)*depth)[:,None])
        grid=np.array(rings)[:,np.arange(25)%24]
        uv=np.stack(np.meshgrid((np.arange(25)+.01)/32,.12+.78*t),-1)
        triangles=grid_tris(grid)
        F.add('rolled_hair','head','Hair',triangles,corner_normals(triangles,85),grid_tris(uv),ao=.45)
        ch = "hair3" if s > 0 else "hair4"
        # Ring in front, below it one long lock down each side of the clasps.
        S = dict(chain=ch, fall=(0.745, 0.640), sides=6, root=0.60, belly=0.30, point=2.2)
        M.raw([v3(x * s, y, z) for x, y, z in ((.088, .742, -.041), (.084, .702, .047), (.101, .671, .076), (.098, .626, .109), (.062, .560, .102), (.066, .500, .096), (.096, .436, .090), (.093, .396, .110), (.077, .361, .145), (.075, .349, .157))], 0.0330, 0.0250, steps=19, normals=v3(0.35 * s, 0, 1), **S)
        M.raw([v3(x * s, y, z) for x, y, z in ((.080, .742, -.028), (.076, .703, .030), (.098, .668, .082), (.080, .618, .103), (.048, .560, .110), (.054, .510, .100), (.084, .462, .084))], 0.0190, 0.0160, steps=12, normals=v3(0.15 * s, 0, 1), **S)
        # Behind: broad waves fan out below the ring, close again and cross in the middle.
        ch = "hair0" if s > 0 else "hair2"
        S = dict(chain=ch, fall=(0.720, 0.560), sides=5, root=0.45, belly=0.36, point=2.2, normals=unit(v3(0.30 * s, 0.10, -1)))
        tail = ((.070, .738, -.158), (.104, .665, -.208), (.084, .590, -.241), (.022, .520, -.266), (-.046, .455, -.241), (-.038, .392, -.195), (.013, .332, -.211), (-.016, .285, -.224))
        curl = ((.070, .738, -.158), (.100, .665, -.212), (.094, .590, -.241), (.046, .522, -.216), (-.027, .462, -.198), (-.046, .408, -.202), (-.011, .372, -.212))
        M.raw([local(s*x,y,d) for x,y,d in [(21,389,543),(29,501,550),
               (39,592,562),(33,678,618),(19,788,629)]],.032,.022,
              steps=9,**S)
        for w, step, way in ((.0420, 15, ((.074, .738, -.150), (.118, .672, -.182), (.146, .595, -.208), (.116, .520, -.204), (.066, .460, -.182), (.050, .400, -.180), (.084, .345 - .02 * s, -.188))),
                             (.0480, 17 if s > 0 else 15, tail if s > 0 else curl),
                             (.0380, 14, ((.062, .738, -.154), (.034, .665, -.196), (.011, .590, -.247), (.042, .520, -.229), (.080, .455, -.212), (.064, .400, -.194), (.026, .355, -.186))),
                             (.0300, 10, ((.078, .734, -.144), (.140, .665, -.170), (.166, .600, -.186), (.144, .545, -.194), (.166, .490, -.196)))):
            M.raw([v3(x * s, y, z-.018-.011*smoothstep(.74,.61,y)) for x, y, z in way], w, w * 0.70, steps=step, **S)
    M.body([(0.850, 0.080, 0.104), (0.780, 0.070, 0.112), (0.680, 0.064, 0.140), (0.560, 0.060, 0.168)], chain="hair0", arc=(110, 250), tint=0.7, count=9, fall=(0.720, 0.560))
    M.done(hide=False)
    # Let the wave settle against the coat between the rigid cuff and tip.
    for piece in F.M.parts[start:]:
        if piece['region'] in ('dyn:hair3','dyn:hair4'):
            pts=piece['P']
            height,depth=pts[...,1],pts[...,2]
            fit=np.clip((.83-height)/.060,0,1)*np.clip((height-.615)/.050,0,1)
            depth-=.006*fit*np.clip((depth-.032)/.026,0,1)
    for s in (1,-1):
        for pos, axis in [((128*s,554,389),(.29*s,-.58,.95)),((93*s,583,611),(-.35*s,-1,-.15))]:
            n=unit(v3(*axis))
            b=unit(np.cross(n,v3(0,0,1)))
            a=np.arange(14)[:,None]*np.pi/7
            r=b*np.cos(a)+np.cross(n,b)*np.sin(a)
            # Close the cuff around the gathered ends on both sides.
            for side in (-1,1):
                c=world(*pos)+n*side*.009
                cap=np.stack([np.tile(c,(14,1)),c+r*.023,c+np.roll(r,-1,axis=0)*.023],1)
                direction=np.broadcast_to(side*n,cap.shape)
                F.add('hair_cuff','head','Gold',facing(cap,direction),direction,ao=.45)
            F.add('hair_ring','head','Gold',*sweep(world(*pos)+r*.024,half_round(.024,.004,4),r,closed=True,crease=60),ao=.5)

    # Twist the brim to show the lining in profile while clearing the far eye.
    u=scale/H.s
    def brim(x,z):
        lateral=x/u
        back=(local(0,352,415)[2]-z)/u

        side=lateral/292
        far=np.maximum(-side,0)
        y=301+.375*back+106*side+101*far**4-68*far**3*back/342
        y+=26*np.maximum(-back/342,0)**4*np.exp(-(side/.54)**2)
        y+=50*np.maximum(back/342,0)**2*far
        return .879+(352-y)*u

    path=[(0,238,415),(6,165,419),(61,131,485),(128,128,579),
          (186,150,650),(229,198,709),(238,279,726)]
    hat=WitchHat(H,brim,[local(*q) for q in path],np.array([181,166,135,107,82,47,4])*u,
                 size=(292*u,342*u),centre=(0,local(0,352,415)[2]),hole=173*u)
    hat_start=len(F.M.parts)
    hat.build(nu=40,rings=4,steps=16,sides=16,crease=.13,trim=('Gold',.006))
    # Skew the outer rings toward the pendant, leaving the crown seated.
    def shift(x,back):
        radius=np.hypot(x/292,back/342)
        return np.clip((radius-.47)/.53,0,1)*(223*x/292-.245*back)
    for piece in F.M.parts[hat_start:]:
        if piece['name']=='hat_crown':
            continue
        points=piece['P']
        points[...,2]-=scale*shift(points[...,0]/scale,(world(0,352,415)[2]-points[...,2])/scale)
        piece['N']=corner_normals(points,75)
        if piece['name']=='hat_under':
            piece['col']=np.full_like(points,.29)
    for piece in F.M.parts[start:hat_start]:
        if piece['name']=='hair' and piece['region']=='head':
            points=piece['P']
            x,y,z=H.local(points).transpose(2,0,1)
            # End the roots inside the lining, culling fully covered facets.
            ceiling=H.place(np.stack([x,brim(x,z)-.005,z],-1))[...,1]
            keep=(points[...,1]<ceiling).any(axis=1)
            points[...,1]=np.minimum(points[...,1],ceiling)
            for attr in ('P','N','uv','col'):
                if piece[attr] is not None:
                    piece[attr]=piece[attr][keep]
    K=dict(region='head',ao=.5)
    n=unit(v3(.36,.02,.99))
    beak=unit(v3(.39,-.72,-.55))
    skull=local(175,143,388)
    bird_skull(H,skull,beak,n,.041,dark=.075)
    for end,base in [((66,92,263),(215,165,409)),((22,127,229),(204,186,396))]:
        long_bone(H,local(*end),local(*base),.007)
    for base,tip in [
            ((217,178,453),(155,87,324)),((220,174,455),(187,68,411)),
            ((225,180,453),(215,91,450)),((214,180,451),(154,128,312)),
            ((194,186,437),(136,165,260)),((194,184,421),(131,203,329)),
            ((201,192,409),(162,223,351)),((215,179,426),(216,252,439)),
            ((256,208,543),(266,298,638)),((251,196,540),(247,276,683)),
            ((249,215,558),(234,328,690))]:
        a,b=world(*base),world(*tip)
        if base[2]<500:
            a += v3(-.029,0,.039)
            b += v3(-.026,0,.048)
        else:
            a=world(219,210,448)
        small_leaf(F,a,unit(b-a),n,np.linalg.norm(b-a),.010,.004,'Leaf',name='herb',**K)
    flower(F,world(145,197,273),n,.017,**K)
    for a,b in [((230,182,424),(261,288,475)),((220,181,458),(269,267,636))]:
        lavender(F,world(*a),world(*b),n,buds=8,size=.006,**K)

    def rim(d):
        x=292*math.sqrt(1-((d-415)/342)**2)
        z=local(0,352,d)[2]
        return H.place((x*u,brim(x*u,z),z-shift(x,d-415)*u))
    charm=rim(310)
    chain_of(F,[H.place(skull+beak*.084),world(253,288,487),charm],r=.0042,**K)
    chain_of(F,[world(166,209,285),world(189,279,323),world(236,338,422),charm],r=.0042,**K)
    rhomb_drop(F,charm,v3(.84,0,.82),size=(.012,.021),gem='Amber',beads=(.003,),tail=.0026,almond=.7,ao=.5)
    for s in (1,-1):
        wire=[world(104*s,411,391),world(125*s,424,377)]
        F.add('ear_pin','head','Gold',*sweep(wire,round_profile(5)*.002,v3(0,1,0)))
        rhomb_drop(F,world(125*s,417,377),v3(.96*s,0,.85),size=(.011,.019),gem='Amber',
                   beads=(.004,),tail=.0024,almond=.7,ao=.5)
    for piece in F.M.parts[start:]:
        if piece['mat'] in ('Petal','Lavender'):
            pixel=(750 if piece['mat']=='Petal' else 850,850)
            piece['mat']='Skin'
            piece['uv']=np.broadcast_to(np.array(pixel)/1024,piece['P'].shape[:2]+(2,))
