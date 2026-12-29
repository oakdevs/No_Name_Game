"""Dolgrim. Sections in pixels of a 430-wide left profile, depth increases rearwards."""
import numpy as np
from PIL import Image
from parts_profile import Profile
from kit import grid_tris, unit, dome, sweep, bar
from face_drawn import pick
from parts_props import turned_piece


# As large as the old head and as far back, so that the beard leaves room for the stock of the crossbow at his cheek.
SIZE, BACK = .92, .065


def build_head(F, H):
    scale = H.s * .00108 * SIZE
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'dolgrim', (192,306,.60), (177,279), H.place((0,.879,0))-[0,0,BACK],
                scale, (220,130,92), (60,47,51), (identity, identity))
    src = np.asarray(Image.open(F.picture('drawn/profile_dolgrim.png')),float)
    front = np.asarray(p.sheet,float)
    clip = lambda x: np.clip(x,0,1)
    mix = lambda a,b,k: a+(b-a)*clip(k)[...,None]
    side = lambda d,y: pick(src,y*1024/430,d*1024/430)
    def sheet(x,y,i=0):
        row=np.interp(y,[28,65,115,143,177,201,213,241,269,326,353,404],
                        [119,170,227,252,306,345,362,395,435,525,566,643])
        return pick(front,row,384*i+192+x/.60)

    # Unwrap each loft in section coordinates. Evaluate both paintings at the
    # same surface point, with guard pixels around each island.
    def chart(name,G,box,paint,flip=True,chain=None,animated=False,crease=105):
        l,t,w,h=box
        m,n=G.shape[:2]
        v,u=np.mgrid[0:h,0:w]
        a,b=clip((u-3)/(w-7)),clip((v-3)/(h-7))
        x,y,d=pick(G,b*(m-1),a*(n-1)).transpose(2,0,1)
        for i,atlas in enumerate(p.atlas):
            if not i or animated:
                rgb=paint(x,y,d,a,b,i)
                patch=Image.fromarray(np.clip(rgb,0,255).astype('uint8'))
            atlas.paste(patch,(l,t))
        V,U=np.meshgrid(np.linspace(t+3.5,t+h-3.5,m),np.linspace(l+3.5,l+w-3.5,n),indexing='ij')
        p.add(name,grid_tris(p.world(G),flip),grid_tris(np.stack([U,V],-1),flip)/1024,
              chain=chain,crease=crease)

    # Centre, nose wing, inner eye, pupil, canthus, cheek, temple and return.
    rows=np.array([
        (106,162,163,164,167,174,185,203,222,245,289),
        (131,134,135,136,138,145,158,182,212,242,295),
        (144,128,129,129,131,139,152,175,202,235,298),
        (153,125,125,124,125,133,147,173,198,232,300),
        (165,122,123,127,134,145,156,174,195,231,301),
        (170,123,126,134,142,151,159,175,196,230,301),
        (177,126,133,140,149,157,163,176,195,230,300),
        (181,123,131,140,149,157,163,175,194,230,298),
        (187,108,116,130,136,148,160,173,192,228,295),
        (195,96,100,125,133,144,157,170,188,227,290),
        (201,92,95,118,131,142,155,167,185,224,287),
        (206,91,93,113,124,136,150,166,181,222,283),
        (211,93,95,110,116,130,146,161,178,220,280),
        (216,98,100,110,115,126,143,158,176,217,276),
        (220,110,110,112,116,125,141,156,175,214,271),
        (227,110,111,115,120,124,139,154,174,212,265),
        (231,112,116,122,130,131,139,153,173,211,262),
        (238,106,111,121,132,139,145,153,172,210,257),
        (242,105,111,121,132,139,145,154,173,210,254),
        (246,104,110,121,132,139,145,154,174,210,250),
        (258,99,106,117,128,137,145,156,178,211,244),
        (270,95,101,110,120,131,149,167,188,212,236),
        (282,92,95,100,107,117,145,164,191,211,230),
        (289,101,97,95,97,106,135,156,183,208,225),
        (296,124,110,98,94,100,130,150,177,204,222),
        (308,129,121,111,104,106,131,158,177,195,212)])
    rings=[]
    for y,*depth,rear in rows:
        w=np.interp(y,[106,146,183,208,232,250,270,282,289,308],[74,83,82,86,87,83,77,70,65,43])
        half=[(x*w/84,y,d) for x,d in zip([0,10,21,33,45,55,66,77,84],depth)]
        half.extend((w*np.cos(a),y,depth[-1]+(rear-depth[-1])*np.sin(a)) for a in np.arange(1,6)*np.pi/10)
        rings.append([(-x,y,d) for x,y,d in half[:0:-1]]+half)
    def complexion(x,y,d,u,v,i):
        # Lifted in the hurt drawing, the nose must still land on the tip.
        offset=np.interp(y,[173,191,211,224,245],[0,5,7,4,0]) if i==2 else 0
        f=sheet(x,y-offset,i)
        ax=np.abs(x)
        s=side(np.maximum(d,161),y)
        # The temple and whiskers are static. Keep the moving eyelids
        # and the full mouth on the registered frontal chart.
        edge=np.interp(y,[130,157,182,201,215,242,268],[60,65,62,54,41,54,54])
        k=clip((ax-edge+7)/15)
        k=np.maximum(k,clip((np.abs(u-.5)-.30)*12))
        skin=np.array([236,148,108])
        s=mix(s,skin,clip((d-186)/15)*clip((189-y)/8))
        s=mix(s,np.array([53,41,44]),(d-192)/10)
        rgb=mix(f,s,k)
        # Fair the brow into the temple without painting a second eye.
        cheek=mix(np.array([240,153,111]),np.array([238,150,110]),(ax-43)/26)
        cheek*=.99+.01*clip((y-146)/31)[...,None]
        rgb=mix(rgb,cheek,clip((ax-40)/6)*clip((70-ax)/10)*clip((31-abs(y-168))/11))
        rgb=mix(rgb,side(np.clip(d,141,180),y),clip((ax-38)/11)*clip((191-d)/13)*clip((y-181)/8)*clip((218-y)/7))
        # Extend the beard under the helix without copying the lobe
        # onto the cheek when the head turns away from profile.
        flank=np.array([66,51,56])*(.91+.10*np.cos((y-d)*.16))[...,None]
        rgb=mix(rgb,flank,clip((ax-49)/15)*clip((y-204)/12)*clip((271-y)/14))
        rgb=mix(rgb,np.array([238,150,110]),(150-y)/6)  # skin up to the cap
        # Carry the rounded underside of the nose past the moustache root.
        nose=clip((218-y)/3)*clip((y-203)/7)*clip((113-d)/7)*clip((19-ax)/11)
        rgb=mix(rgb,side(np.maximum(d,94),np.minimum(y,212)),nose*.53)
        return rgb
    chart('head',np.array(rings),(0,25,1000,330),complexion,animated=True)
    F.M.parts[-1]['extra']['ao'] = .12  # the cap would darken the forehead to brown
    p.neck(.069,.049,-.031+BACK,.554,.663)

    # Raised helix with a scooped concha.
    a=np.linspace(-np.pi,np.pi,15)
    for s in (-1,1):
        g=np.array([np.stack([s*(x+w*np.sin(a)),y+0*a,(b+h)/2-(h-b)/2*np.cos(a)],-1)
                    for y,x,w,b,h in [(172,86,1,218,225),(175,88,7,209,234),(182,89,11,202,239),
                    (190,90,12,199,240),(198,90,12,200,238),(207,89,11,204,233),
                    (216,86,8,206,225),(221,83,3,210,217),(222,82,0,214,214)]])
        g[...,0]+=s*(6+.34*(g[...,2]-218))
        g[...,0]-=s*9*np.maximum(0,np.sin(a))**4*np.exp(-((g[...,1]-195)/10)**2)
        chart('ear',g,(0,360,180,138),lambda x,y,d,*_:side(219+.94*(d-219),y),s==1)

    # Paired heavy lobes. The upper corners run back beneath the ears.
    def oval(rows,n=20):
        a=np.linspace(-np.pi,np.pi,n+1)
        return np.array([np.stack([x+w*np.sin(a),y+0*a,(b+h)/2-(h-b)/2*np.cos(a)],-1)
                         for y,x,w,b,h in rows])
    for j,s in enumerate((1,-1)):
        g=oval([(235,36,27,143,203),(243,36,31,139,224),(252,36,34,135,236),
                (265,36,36,124,236),(278,36,36,109,226),(286,36,36,99,220),(295,36,35,92,204),
                (307,35,33,94,182),(318,33,26,101,164),(325,32,18,111,146),(337,32,13,113,140)])
        # Clear a continuous opening around even the widest expression.
        g[...,2]+=clip((282-g[...,1])/7)*clip((45-g[...,0])/12)*4
        g[...,2]+=clip((35-g[...,0])/16)*clip((291-g[...,1])/9)*8
        g[...,2]-=clip((g[...,1]-311)/14)
        g[...,2]+=(j-.5)*34*clip((g[...,1]-302)/23)
        g[...,2]+=4*clip((g[...,1]-300)/25)*(1-j)
        g[...,2]-=2*clip((g[...,1]-300)/25)*j
        g[...,0]*=s
        def beard(x,y,d,u,v,i):
            f=sheet(abs(x),np.clip(y,244,318))
            k=clip((abs(u-.5)-.12)*7)
            c=side(np.maximum(94,d-(j-.5)*34*clip((y-298)/27)),np.minimum(y,323))
            c=mix(c,np.array([48,37,42]),(d+1.4*(y-265)-221)/14)
            return mix(f,c,k)*.78
        chart('beard',g,(185,360,475,195),beard,s==1)
        chain='hairbraid'+str(j)
        g=oval([(343,32,15,100,173),(353,32,20,95,177),(363,32,24,91,182),
                (374,32,24,91,183),(385,32,20,96,179),(394,32,14,110,161),
                (401,31,6,125,148),(405,30,0,132,132)],16)
        # Narrow each tail in profile, leaving space between the clasps.
        g[...,2]=g[...,2]*.48+40+j*33
        g[...,2]+=clip((g[...,1]-381)/23)*4
        g[...,2]-=clip((354-g[...,1])/10)*2
        g[...,0]*=s
        def tail(x,y,d,u,v,i):
            a=(u-.5)*np.pi*2
            return np.array([68,53,58])*(.73+.20*np.cos(a*7+1.8*v)+.12*np.cos(a*4-v)+.30*np.sin(v*np.pi))[...,None]
        chart('tail',g,(665,360,345,145),tail,s==1,chain)
        reg='dyn:'+chain
        c=p.world((32*s,339,105+j*33))
        turned_piece(F,'clasp',reg,'Copper',[(r*scale,h*scale) for r,h in
                     [(17,-15),(22,-13),(22,-10),(20,-8),(20,8),(22,10),(22,13),(16,15)]],c,sides=16)
        for az in (np.arange(6)+.5)*np.pi/3:
            n=np.array([np.sin(az),0,np.cos(az)])
            F.add('stud',reg,'Gold',*dome(c+n*19*scale,n,5*scale,5*scale,8,2))

    # Moustache tufts turn down and outward over the cheek. Roll
    # the lower edge away from the changing mouth on all four tiles.
    for s in (-1,1):
        a=np.linspace(-np.pi,np.pi,13)
        sections=[(3,217,113,1,1),(12,217,114,5,4),(23,218,120,9,8),
                  (37,221,130,12,12),(50,232,144,16,15),(62,246,155,14,16),
                  (70,258,167,8,11),(76,268,184,0,0)]
        g=np.array([np.stack([s*(x-.40*r*np.sin(a)),y+r*np.sin(a),d-w*np.cos(a)],-1)
                    for x,y,d,r,w in sections])
        def whisker(x,y,d,u,v,i):
            c=np.array([77,61,67])
            shade=.75+.36*np.cos((u-.45)*7)+.15*np.sin(u*31+v*2)+.09*np.cos(52*u)
            return c*shade[...,None]*(1.15-.36*v[...,None])
        chart('moustache',g,(0,502,184,55),whisker,s==1)
    # Soft crown. The roll and leather welt dip at the back and right ear.
    a=np.linspace(-np.pi,np.pi,37)
    def millinery(rows):
        return np.array([np.stack([cx+w*np.sin(a),
                y-slope*np.cos(a)-lean*np.sin(a),
                (b+h)/2-(h-b)/2*np.cos(a)],-1)
                for y,cx,w,b,h,slope,lean in rows])
    cap=millinery([(38,7,0,242,242,0,0),(39,6,26,199,261,-1,1),
        (44,4,42,174,272,-1,2),(55,-3,64,149,287,-2,6),
        (68,-8,83,131,307,0,9),(85,-8,98,118,323,8,11),
        (103,-6,105,114,334,14,12),(119,-5,106,116,340,19,12),
        (126,-4,102,124,339,21,11),(129,-4,95,132,331,19,11),
        (130,-2,86,146,314,18,10),(128,0,0,225,225,0,0)])
    def cloth(x,y,d,u,v,i):
        # Paint the bolt on the crown itself. Its broad tail follows
        # the roll towards the lens, with no lifted decal edges.
        base=np.array([109,84,36])*(1.28-.73*v+.055*np.sin(v*20+3*np.cos(12*u))
                                      +.04*np.cos(40*u+6*v))[...,None]
        outline=[(107,198),(131,166),(152,150),(142,165),(170,158),(211,147),
                 (189,160),(212,160),(241,165),(205,174),(164,183),(175,170),
                 (149,179),(157,169),(130,180)]
        X=192+x/.60
        Y=146+(y-53)*1.28
        mask=np.zeros(x.shape,bool)
        for (l,t),(r,b) in zip(outline,outline[1:]+outline[:1]):
            if t!=b:
                mask^=((Y>t)!=(Y>b)) & (X<l+(r-l)*(Y-t)/(b-t))
        # The side panel curves up over the temple.
        bolt=[(192,89),(229,61),(255,54),(231,68),(272,63),(290,64),
              (260,72),(305,80),(266,79),(220,91),(241,75),(216,79)]
        mark=np.zeros(x.shape,bool)
        for (l,t),(r,b) in zip(bolt,bolt[1:]+bolt[:1]):
            if t!=b:
                mark^=((y>t)!=(y>b)) & (d<l+(r-l)*(y-t)/(b-t))
        return mix(base,np.array([215,163,94]),(mask & (d<188)) | (mark & (x>0)))
    chart('cap',cap,(0,560,1015,220),cloth)
    band=millinery([(120,0,87,134,313,26,9),(124,0,94,128,324,26,9),
                    (148,0,95,127,324,26,9),(150,0,91,129,319,26,9),
                    (144,0,0,211,211,0,0)])
    def leather(x,y,d,u,v,i):
        return np.array([111,57,34])*(.67+.38*np.sin(v[...,None]*np.pi*1.45))
    chart('band',band,(0,785,400,54),leather,crease=45)
    q=np.linspace(-1.55,1.55,25)
    peak=[]
    for t,dy in [(0,0),(.55,0),(.96,0),(1,3),(.98,7),(.5,13),(0,15)]:
        x=(89+8*t)*np.sin(q)
        d=220-(93+38*t)*np.cos(q)
        y=151-30*np.cos(q)-.085*x+t**1.6*16*np.cos(q)+dy*(.10+.90*np.cos(q))
        peak.append(np.stack([x,y,d],-1))
    chart('peak',np.array(peak),(0,843,400,80),
          lambda x,y,d,u,v,i:np.array([131,104,53])*(.32+.75*clip((.62-v[...,None])*6)),crease=50)

    # Studded plates and hinged viewing glass.
    def gold(name,path,size,n,mat='Gold'):
        F.add(name,'head',mat,*sweep(p.world(path),bar(size[0]*scale,size[1]*scale,.28),n,crease=40))
    for deg in (-150,-43,29,59,150):
        t=np.radians(deg)
        n=np.array([np.sin(t),0,np.cos(t)])
        c=np.array([94*np.sin(t),136-26*np.cos(t)-9*np.sin(t),224-101*np.cos(t)])
        tangent=np.array([np.cos(t),.27*np.sin(t)-.1*np.cos(t),np.sin(t)])
        if abs(deg)<100:
            gold('band_plate',[c-13*tangent,c+13*tangent],(16,6),n)
        for k in ([0] if abs(deg)>100 else [-8,8]):
            F.add('rivet','head','Gold',*dome(p.world(c+k*tangent)+n*scale*4,n,5.5*scale,6.5*scale,9,2))
    ln=unit(np.array([.68,.05,1.]))
    lens=p.world((69,62,155))
    gold('arm',[(43,108,138),(48,94,139),(55,82,150)],(13,10),ln)
    turned_piece(F,'hinge','head','Gold',[(r*scale,h*scale) for r,h in
                 [(0,-13),(7,-12),(7,12),(0,13)]],p.world((51,91,140)),unit(np.array([1,0,-.56])),10)
    turned_piece(F,'rim','head','Gold',[(r*scale,h*scale) for r,h in
                 [(25,-7),(30,-7),(33,-5),(33,6),(30,10),(26,10),(25,6),(25,-7)]],lens,ln,26)
    for s in (-1,1):
        F.add('glass','head','Glass',*dome(lens+s*ln*scale*5,s*ln,26*scale,3*scale,20,2))
    axis=unit(np.cross([0,1,0],ln))
    ray=unit(axis+np.cross(ln,axis))
    mid=lens+ln*scale*8.3
    F.add('glint','head','Shine',*sweep([mid-ray*scale*24,mid+ray*scale*24],bar(6*scale,scale,.2),ln,crease=45))

    # Undercoat, then successive swept-back waves with raised tips.
    base=oval([(119,0,72,167,292),(146,0,82,169,301),(170,0,85,179,308),
               (193,0,77,204,309),(204,0,61,217,293),(211,0,44,220,281),
               (215,0,31,247,275),(216,0,0,270,270)],24)
    chart('undercoat',base,(405,785,400,112),
          lambda x,y,d,u,v,i:np.array([97,78,83])*(1.3-.83*v[...,None]))
    locks=[
        [(64,171,139,1),(75,182,153,13),(86,203,159,17),(98,228,160,14),(102,246,152,8),(106,256,142,0)],
        [(68,175,159,2),(76,185,172,10),(82,201,179,11),(85,224,186,6),(85,237,182,0)],
        [(70,212,157,4),(80,238,174,17),(88,261,177,16),(88,281,172,10),(109,297,160,0)],
        [(56,258,166,6),(65,278,185,16),(62,304,194,18),(60,326,193,12),(89,342,181,0)],
        [(71,223,186,3),(79,242,194,14),(84,268,202,16),(85,294,209,10),(90,315,204,0)],
        [(48,269,187,4),(61,285,205,16),(63,307,218,18),(61,325,222,13),(74,338,210,0)],
        [(71,215,198,3),(79,233,211,14),(84,254,224,16),(88,270,231,9),(91,287,223,0)],
        [(60,162,201,1),(76,178,217,12),(85,195,236,14),(84,208,251,9),(82,218,265,0)],
        [(68,185,188,2),(78,196,206,13),(84,211,225,16),(79,222,243,11),(73,229,258,0)]]
    def trim(g):
        # Fold lower layers inside the upturned collar.
        x,y,d=g.transpose(2,0,1)
        g[...,2]-=clip((y-192)/47)*np.maximum(0,d-268)*.42
        g[...,0]*=1-.22*clip((y-200)/53)*clip((d-220)/60)
        # Sweep the nape up behind the ears to clear the shoulders
        # when the head pitches forward on its existing joint.
        k=clip((d-206)/35)
        g[...,1]=y+k*(np.interp(y,[140,180,205,237,275],[140,180,195,205,214])-y)
        g[...,0]*=1-k*clip((g[...,1]-190)/24)*.28
        return g
    for j,path in enumerate(locks):
        for s in (-1,1):
            a=np.linspace(-np.pi,np.pi,11)
            g=np.array([np.stack([s*(x+r*.78*np.cos(a)),y+r*np.sin(a),d+0*a],-1) for x,d,y,r in path])
            def streak(x,y,d,u,v,i):
                c=np.array([190,166,167] if j<4 else [96,76,80] if j<7 else [66,52,55])
                b=c*(.68+.36*np.cos((u-.44)*7)+.14*np.sin(17*u)+.10*v)[...,None]
                c=side(d,y)
                r,g,blue=c.transpose(2,0,1)
                weight=clip((39-r+blue)/18)*clip((r-41)/35)*clip((.32-abs(u-.5))*8)
                return mix(b,c,.82*weight)
            chart('wave',trim(g) if j<7 else g,(j*90,925,89,98),streak,s==-1)
    # Back layers fan out from the centre under the band.
    for j,(y,d,w) in enumerate([(169,312,17),(183,318,16),(199,303,13)]):
        for s in (-1,1):
            for k in (0,1):
                root=24*k-7
                start=y+4*k+2*s
                path=[(s*(root+dx),start+dy,d+dd-13*k-7*j) for dx,dy,dd in
                      [(0,-11,-20),(10,-2,-5),(26,6,2),(46,12,-2),(65,8,-19),(76,1,-35)]]
                p.lock(path,w-2*k,12,(0,.2,-1),steps=8,sides=7,strip=j,tint=.89)
                uv=F.M.parts[-1]['uv']
                uv[...,0]=(828+j*49+(uv[...,0]*1024-660-j*62)*.72)/1024
                uv[...,1]=(790+(uv[...,1]*1024-554)*.60)/1024
        V,U=np.mgrid[0:209,0:60]
        U=(U-30)/30
        tone=.7+.34*(1-U**2)+.1*np.sin(U*8+V*.015)-.23*abs(V/105-1)
        c=[(172,146,150),(121,101,106),(86,67,73),(71,55,59)][j]
        patch=Image.fromarray(np.uint8(tone[...,None]*c))
        # Use unused chart space away from the cap and beard.
        for tile in p.atlas:
            tile.paste(patch.resize((44,126)),(806+j*49,787))
    p.finish()
    print('Head triangles',F.M.tris())
