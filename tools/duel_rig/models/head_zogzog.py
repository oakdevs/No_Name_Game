"""Zogzog. Measurements in a 650 px copy of the left-facing painting."""
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, sheet, sweep, round_profile, unit
from parts_profile import Profile
from face_drawn import pick
from parts_charms import bead, spike


def head(F, H):
    scale = .00088
    p = Profile(F.M, 'zogzog', (198,373,1.36), (329,365),
                H.origin + [0,.162,.032], scale, (186,190,19), (56,26,22),
                [[(0,0),(650,430)]]*2)
    world = p.world
    p.neck(.051,.064,.009,.605,.77)
    p.face([
        (211,47,248,248,260,277,310,371),
        (245,77,220,220,227,248,306,415),
        (277,94,187,187,197,232,302,433),
        (295,116,177,177,181,214,300,450),
        (305,117,178,181,186,222,300,451),
        (316,117,180,185,200,246,301,451),
        (328,118,179,185,201,246,303,450),
        (333,118,157,184,201,246,303,450),
        (338,118,141,183,200,244,303,448),
        (345,118,127,174,195,237,302,446),
        (355,118,116,168,185,225,302,445),
        (366,118,110,165,176,217,302,443),
        (378,117,108,166,177,217,300,440),
        (384,116,109,166,177,218,299,437),
        (389,116,111,166,177,218,299,434),
        (397,115,119,165,176,218,297,428),
        (403,114,128,160,176,219,296,420),
        (406,113,152,158,175,219,295,412),
        (418,111,154,157,175,220,293,405),
        (428,109,149,154,176,220,291,396),
        (435,106,152,156,178,220,289,385),
        (440,104,157,158,181,222,286,372),
        (444,102,154,157,180,222,283,358),
        (451,99,152,157,180,222,280,344),
        (458,95,156,161,182,222,277,335),
        (468,88,164,166,185,223,271,320),
        (480,77,162,165,180,215,260,295),
        (492,62,162,165,176,204,244,271),
        (502,44,167,169,178,199,226,247),
        (509,24,176,177,182,195,210,228),
        (512,2,190,190,191,193,195,197)],
        [(288,65),(329,78),(370,84),(420,86),(450,81),(472,72),(492,54),(509,20)],
        (376,34,17,12), [(326,12),(344,21),(365,30),(390,30),(405,17)], (440,57,1.5))
    # Pull the hidden temple in beneath the low fold.
    skull = F.M.parts[-1]
    x,y,z = skull['P'].transpose(2,0,1)
    z -= .028*np.clip((z-.012)/.040,0,1)*np.clip((-x-.013)/.037,0,1)*np.clip((y-.818)/.022,0,1)
    skull['N'] = corner_normals(skull['P'],100)
    # Keep the scarlet brim out of the facial paint.
    for expression,tile in enumerate(p.atlas):
        a = np.array(tile)
        # The bulb hangs lower in profile than on the expression sheet.
        area = a[330:460,126:258].copy()
        Y,X = np.mgrid[330:460,126:258]
        offset = 8*np.exp(-((Y-407)/26)**2-((X-192)/42)**4)
        a[330:460,126:258] = pick(area,Y-330-offset,X-126)
        y,x = np.mgrid[:710,:384]
        edge = np.interp(x,[90,117,132,150,175,195,218,244,260,280,290],
                           [465,446,424,400,377,359,344,331,331,364,410])-13
        mask = np.clip((y-edge)/5,0,1)
        a[:710,:384] = a[:710,:384]*mask[...,None]+np.array(p.skin)*(1-mask[...,None])
        # Clear the painted moles under the relief geometry.
        Y,X = np.mgrid[390:455,109:276]
        mix = np.clip((14-np.hypot(abs(X-192)-67,Y-428))/6,0,1)[...,None]
        clean = a[412,X]*(1-(Y-412)/32)[...,None]+a[444,X]*((Y-412)/32)[...,None]
        a[390:455,109:276] = a[390:455,109:276]*(1-mix)+clean*mix
        # Register the painted mouth below the return of the nose.
        # Lift the outer corners of the open mouth and taper it toward the jaw.
        Y,X = np.mgrid[335:485,105:280]
        u = abs(X-192)
        if expression in (1,2):
            if expression == 2:
                source = np.interp(Y,[335,390,416,423,442,466,485],
                                     [335,365,393,404,429,468,485])
                source += np.minimum(1,(u/45)**2)*np.interp(Y,[395,423,450,472],[0,6,17,0])
                col = 192+(X-192)*np.interp(Y,[396,424,457,482],[1,.95,1.33,1])
            else:
                source = np.interp(Y,[335,390,420,446,485],[335,383,417,446,485])
                col = X
            a[335:485,105:280] = pick(a,source,col)
        # All tiles share one bulb, including the shadow under each ala.
        if expression == 0:
            nose = a[335:485,105:280].copy()
        region = a[335:485,105:280]
        def paint(rgb,weight):
            m = np.clip(weight,0,1)[...,None]
            region[:] = region*(1-m)+rgb*m
        paint(nose,np.minimum((Y-362)/9,(418-Y)/5)*np.clip((40-u)/8,0,1))
        # Keep dark socket pigment off the bridge and soften the lower lid.
        paint([202,202,20],np.exp(-((u-26)/12)**2-((Y-373)/8)**2)*.98)
        wing = np.exp(-((u-26)/10)**2-((Y-396)/10)**2)
        paint([221,217,29],wing*.85)
        paint([148,142,8],np.exp(-((u-23)/11)**2-((Y-405)/5)**2))
        arch = Y-403-.055*(u-23)**2
        paint([48,33,8],np.exp(-(arch/1.65)**2-((u-23)/6)**4)*.42)
        # Extend the lower shading smoothly across the returning jaw.
        a[467:550,:384] = (a[467:550,:384] * np.interp(np.arange(467,550),[467,493,550],[1,.84,.84])[:,None,None])
        a[:24,:24] = (146,162,14)
        tile.paste(Image.fromarray(a))

    def mesh(name, G, mat, tint=1, wrap=True, flip=True, uv=None):
        def tris(g):
            return grid_tris(g,flip,wrap_u=wrap)
        P = tris(world(G))
        F.add(name,'head',mat,P,corner_normals(P,95),
              None if uv is None else tris(uv)/1024,
              tris(np.broadcast_to(tint,np.shape(G))),ao=.32)

    # Round wing with a curved nostril registered in depth under its rim.
    lat = np.linspace(-np.pi/2,np.pi/2,9)[:,None]
    lon = np.arange(12)*np.pi/6
    x = 31+17*np.cos(lat)*np.sin(lon)
    y = 377+19*np.sin(lat)+lon*0
    d = 158-31*np.cos(lat)*np.cos(lon)
    v,u = np.mgrid[-40:40,-51:51]
    arch = v-10-.038*(u+4)**2
    light = 1+.19*np.exp(-((v+8)/8)**2)-.23*np.clip((v-2)/15,0,1)
    shadow = np.exp(-(arch/2.9)**2-((u+4)/13)**4)
    pigment = light[...,None]*[197,197,18]*(1-.82*shadow[...,None])
    for tile in p.atlas:
        tile.paste(Image.fromarray(np.uint8(pigment)),(460,840))
    for sign in (-1,1):
        mesh('ala',np.stack((sign*x,y,d),-1),'Skin',flip=sign>0,
             uv=np.stack((511+d-158,880+y-377),-1))

    # Brim and crown share rings. Each fold runs from the lifted brow
    # down behind the ears and across the back of the head.
    angles = np.arange(-180,180,10)
    a = np.radians(angles)
    s,c = np.sin(a),np.cos(a)
    def edge(values):
        return np.interp(angles,np.arange(-180,181,20),values)
    hem = edge([439,437,415,377,345,393,447,418,358,313,287,276,283,303,339,388,420,437,439])
    radius = edge([151,152,153,149,162,176,174,173,166,160,154,149,147,149,146,147,151,152,151])
    hem = .5*hem+.25*(np.roll(hem,1)+np.roll(hem,-1))
    depth = np.where(c>0,191,170)
    rings, lights = [], []
    def ring(x,y,d,v):
        rings.append(np.stack(np.broadcast_arrays(x,y,d),-1))
        lights.append(v*(.90+.22*np.cos(a+.38)-.13*np.sin(2*a)))
    for t,g,v in [(0,-85,.36),(0,-32,.45),(.0,-11,.60),(.02,-3,.9),
                  (.08,1,1.1),(.17,1,1.35),(.24,-3,.97),(.30,-12,.57),
                  (.37,-5,1.23),(.46,-6,1.35),(.56,-19,.71),(.59,-24,.44),
                  (.65,-18,1.12),(.75,-16,1.1),(.91,-20,1.02),(1,-25,.95)]:
        x = s*(radius+g)+t*6
        d = 318-(depth+g)*c+t*(37+25*c)+t*(1-t)*26*c-9*t**5*np.maximum(0,-c)
        y = hem*(1-t)+t*(186-14*c)
        # A gathered fold carries the sprig against the left side.
        gather = np.exp(-((angles+58)/24)**2-((y-230)/56)**2)
        ring(x-16*gather,y,d-21*gather,v)
    # Bend the cross sections of the taper through the hook.
    # Each pair traces the outer and inner silhouette of the curl.
    for x,w,outer,inner in [
            (15,117,(252,142),(485,178)),
            (29,110,(292,104),(487,159)),
            (48,102,(337,75),(492,147)),
            (69,93,(383,52),(501,140)),
            (92,84,(425,37),(515,136)),
            (118,72,(461,34),(527,136)),
            (144,60,(497,38),(539,139)),
            (165,48,(525,49),(550,144)),
            (184,35,(550,67),(561,153)),
            (200,24,(571,94),(569,164)),
            (211,15,(583,126),(575,176)),
            (216,8,(587,159),(578,183)),
            (218,2,(584,181),(581,185))]:
        d,y = np.array(outer)[:,None]*(1+c)/2 + np.array(inner)[:,None]*(1-c)/2
        ring(x+w*s-min(25,x*.32)+43*(x/218)**3,y+23*(x/218)**4,d,1.04+.55*c)
    ring(236+0*c,207,582,.77)
    cap = np.array(rings)
    mesh('cap',cap[::-1],'Red',np.array(lights)[::-1,:,None]*[1.44,.63,.79])

    # The short second point grows from the outer fold under the hook.
    path = np.array([(79,167,435,55,43),(129,174,441,39,39),
                     (165,190,447,26,32),(188,210,452,17,22),
                     (198,228,458,9,13),(203,246,463,1,1)])
    x,y,d,w,r = path.T[:,:,None]
    arc = np.arange(14)*np.pi/7
    mesh('fold',np.stack((x+.45*w*np.sin(arc),y-w*np.sin(arc),d+r*np.cos(arc)),-1),
         'Red',(.85+.37*np.sin(arc))[None,:,None]*[1.44,.63,.79])

    # Project a rounded patch and thread loops onto the same cloth rings.
    def patch(u,v,h):
        i = 16.32 + 1.18*v + .26*u
        j = 23.92 + 2.36*u - 1.57*v
        point = pick(cap,i,j)
        n = unit(np.cross(pick(cap,i+.1,j)-point,pick(cap,i,j+.1)-point))
        return world(point-n*h)
    u,v = np.meshgrid(np.linspace(-1,1,7),np.linspace(-1,1,7))
    panel = patch(u*(1-.12*v*v),v*(1-.12*u*u),5)
    P,N = sheet(panel,.005,center=world([0,240,330]))
    F.add('patch','head','Leaf',P,N,col=np.full_like(P,[1.9,.99,.5]))
    for angle in np.arange(10)*np.pi/5+.14:
        u,v = np.cos(angle),np.sin(angle)
        r = np.array([.70,.78,1.,1.19,1.25])/(u**6+v**6)**(1/6)
        path = patch(u*r,v*r,np.array([-3,8,9,5,-5])[:,None])
        P,N = sweep(path,round_profile(6)*.0029,[1,1,0],crease=90)
        F.add('thread','head','Bone',P,N,col=np.full_like(P,[1,.84,.35]))

    # A recessed shell with a rolled rim and a convex green back.
    for sign in (1,-1):
        ear = []
        for x,d,top,low,k in [
                (91,311,356,410,.35),(109,329,333,438,.66),
                (127,349,319,443,.88),(150,372,309,439,1),
                (174,397,303,424,1),(192,419,302,401,.91),
                (208,440,304,372,.77),(223,460,310,351,.52),
                (237,479,317,338,.31),(245,490,327,333,.1),
                (246,491,330,330,0)]:
            t,b = np.array([(0,0),(.045,12),(.13,15),(.205,11),(.255,2),
                            (.36,-10),(.55,-15),(.72,-10),(.81,2),(.87,10),
                            (.94,10),(1,0),(.9,-14),(.67,-29),(.43,-32),(.18,-23)]).T
            ear.append(np.stack([sign*(x+b*k*.65+.20*max(0,x-109)),top+t*(low-top),d-b*k*.76],-1))
        cols = np.array([(209,211,40),(238,234,66),(201,195,14),(155,148,4),
                         (128,67,22),(211,114,50),(250,157,76),(250,166,85),
                         (195,118,47),(172,173,7),(161,162,9),(115,112,5),
                         (149,151,8),(184,187,16),(200,202,28),(201,203,24)])
        for tile in p.atlas:
            tile.paste(Image.fromarray(np.uint8(cols[None,:,:])).resize((512,48)),(410,780))
        uv = np.broadcast_to(np.stack((426+32*np.arange(16),804+0*t),-1),np.shape(ear)[:2]+(2,))
        mesh('ear',ear,'Skin',flip=sign>0,uv=uv)

    # Paint strands in the direction of growth. The padded chart
    # repeats across the seam, with darker ends at root and tip.
    v,u = np.mgrid[-8:264,-8:520]
    t = v/256
    phase = 2*np.pi*u/512 + .13*np.sin(6*t)
    shade = (1+.13*np.cos(7*phase)+.06*np.sin(16*phase+2*t)
             +.045*np.sin(27*phase-3*t)+.03*np.sin(42*phase))
    shade *= .62+.58*np.sin(np.pi*t)+.19*np.exp(-((t-.32)/.11)**2)
    hair = Image.fromarray(np.uint8(shade[...,None]*[79,41,33]))
    for tile in p.atlas:
        tile.paste(hair,(410,440))

    # Hair under the brim, with curved tips at the cheek and nape.
    def tuft(name,rows,n=12,mat='Dark'):
        angle = np.arange(n)*2*np.pi/n
        x,y,d,w,r = np.array(rows).T[:,:,None]
        G = np.stack((x+w*np.sin(angle),y+0*angle,d-r*np.cos(angle)),-1)
        shade = 1.16+.39*np.cos(4*angle+.014*y)+.28*np.cos(2*angle)
        if mat=='Dark':
            u,v = np.meshgrid(np.linspace(418,930,n+1),448+256*(y[:,0]-y.min())/np.ptp(y))
            mesh(name,np.concatenate((G,G[:,:1]),axis=1),'Skin',
                 tint=1 if name=='temple' else .60,wrap=False,uv=np.stack((u,v),-1))
        else:
            mesh(name,G,mat,shade[...,None]*[1.45,1,.66])
    tuft('nape',[(0,309,361,99,84),(0,389,375,109,88),(0,434,381,96,71),
                 (0,450,379,78,58),(0,456,381,53,38),(0,465,397,6,7)],18)
    for sign in (-1,1):
        tuft('temple',[(sign*x*(.74 if sign<0 else 1),y-.31*max(0,y-339),d,w,r) for x,y,d,w,r in [
            (95,237,274,17,41),(108,274,298,25,52),(115,304,309,25,49),
            (117,331,315,23,36),(118,354,312,22,28),(118,384,302,20,18),(118,401,302,18,16),(118,418,308,14,15),
            (119,435,319,9,11),(120,444,334,1,1)]],16)
        p.lock([(sign*70,377,394),(sign*80,420,423),(sign*62,430,420),
                (sign*42,439,397)],32,17,(sign*.55,0,-1),mat='Dark',steps=8)
    # Two leaves and the pearl clasp on the low side of the hat.
    for rows in [
            [(-150,86,221,1,1),(-164,110,202,10,11),(-174,151,185,22,23),
             (-172,180,185,25,25),(-165,207,189,18,18),(-159,231,198,5,6)],
            [(-115,147,231,1,1),(-132,170,213,12,14),(-145,195,200,13,16),
             (-155,225,196,5,7)]]:
        tuft('sprig',[(x+25,y,d+8,w,r) for x,y,d,w,r in rows],10,'Leaf')
    def ball(x,y,d,r,mat='Bead',n=12):
        bead(F,world((x,y,d)),r*scale,mat,'head',sides=n,rows=7 if n>=12 else 5)
    ball(-135,226,216,20,'Bone')
    for x,d,y in [(152,348,283),(-168,312,384)]:
        ball(x,y,d,20)
        ball(x,y+26,d,10,'Gold',8)
        if x>0:
            spike(F,world((x,y+31,d)),world((x,y+90,d-2)),11*scale)
            y,d = 385,346
            ball(x,y,d,20)
            ball(x,y+26,d,10,'Gold',8)
        spike(F,world((x,y+34,d)),world((x,y+91,d)),18*scale)
    # The pearl is pinned through both leaves into the gathered fold.
    spike(F,world((-110,242,249)),world((-140,222,207)),12*scale,'Gold')
    # The cheek mole sits at the station between the lip and ear.
    for sign in (-1,1):
        bead(F,world((sign*104,407,245)),10*scale,'Skin','head',name='mole',sides=10,rows=5,uv=np.full((80,3,2),[.333,.31]))
    p.finish()
