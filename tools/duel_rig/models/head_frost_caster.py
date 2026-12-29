"""Rime Acolyte. Measurements in the 430 square side portrait."""
import numpy as np
from PIL import Image
from parts_profile import Profile
from kit import grid_tris, corner_normals, spline, sweep, round_profile, unit, frames, outward
from parts_finery import ball_mesh


def build_head(F, H):
    scale = H.s * .1035 / 106
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'frost_caster', (200,361,106/119), (195,193),
                H.place((0,.879,0)), scale, (246,199,174), (150,139,157),
                (identity, identity))
    p.face([
        (93,44,125,125,135,155,200,265),
        (128,67,102,103,111,140,194,279),
        (154,71,98,99,105,127,183,279),
        (167,72,97,102,119,143,180,278),
        (177,72,98,106,120,146,180,275),
        (183,72,100,108,119,148,180,274),
        (191,72,102,108,119,149,181,273),
        (196,72,101,108,119,149,182,272),
        (203,71,97,108,119,149,182,270),
        (211,70,91,103,115,141,182,264),
        (218,68,85,98,106,133,182,258),
        (224,66,77,97,106,134,182,250),
        (228,65,77,96,105,135,181,245),
        (233,64,80,96,105,135,180,238),
        (237,63,89,96,104,134,178,232),
        (242,62,92,95,103,132,177,225),
        (249,60,91,94,101,131,175,215),
        (253,58,89,92,100,130,173,208),
        (257,56,91,93,100,129,170,201),
        (260,54,94,95,100,128,167,197),
        (265,51,92,94,101,128,164,191),
        (269,48,93,95,103,127,159,185),
        (275,43,95,97,105,125,153,178),
        (282,36,96,97,104,122,144,167),
        (289,28,95,96,102,117,133,154),
        (295,19,97,97,101,111,122,143),
        (299,11,101,101,104,110,116,130),
        (301,1,110,110,110,111,112,114)],
        [(285,0),(314,45),(330,66),(350,72),(368,73),(383,65),
         (396,59),(410,64),(430,60),(451,45),(470,26),(480,5)],
        (234,10,5,3), [(162,16),(188,8),(212,7),(228,9),(237,6),(250,14)],
        (260,20,1), exceptions=[[(174,287),(226,287),(200,338)]])
    # Sharpen the lash and narrow the iris about its forward edge.
    from PIL import ImageFilter
    for i,tile in enumerate(p.atlas):
        box=(119,333,266,380)
        eye=tile.crop(box)
        if i==0:
            from face_drawn import pick
            yy,xx=np.mgrid[:eye.height,:eye.width]
            offset=abs(xx-73)
            amount=np.interp(offset,[15,23,46,60],[0,1,1,0])*np.clip((yy-14)/5,0,1)
            sample=xx+np.sign(xx-73)*amount*(offset-23)*.15
            eye=Image.fromarray(np.uint8(pick(np.asarray(eye,float),yy,sample)))
        tile.paste(eye.filter(ImageFilter.UnsharpMask(1.0,50,4)),box)
    # Split the centre seam so that the lip edge has a separate UV return.
    face=F.M.parts[-1]
    P=face['P']
    x,y,d=((P-p.origin)/[scale,-scale,-scale]+[0,p.sy,p.zero]).transpose(2,0,1)
    side=np.sign(x.mean(axis=1))
    heights=[237,242,249,253,257,260,265,269,275,282,289]
    returns=[0,1,3,4,3,2,4,3,2,1,0]
    depth=np.interp(y.round(3),heights,returns)
    centerline=(abs(x)<.01)&(d<110)&np.isin(y.round(),heights)
    seam=centerline&(depth>0)
    rows=np.unique(np.column_stack([y[centerline],d[centerline],depth[centerline]]),axis=0)
    P[...,0]+=seam*side[:,None]*.025*scale
    # Blend the recess across the muzzle to keep the front tangent smooth.
    P[...,2]-=(d<120)*np.exp(-(x/12)**2)*depth*scale
    face['N']=corner_normals(P)
    face['N'][seam]=[0,0,1]
    for sign in (-1,1):
        strip=[]
        for height,ridge,length in rows:
            strip.append([(0,height,ridge),(.025*sign if length else 0,height,ridge+length)])
        q=grid_tris(np.array(strip),sign>0)
        uv=np.stack([np.full_like(q[...,1],460),360+(q[...,1]-p.sy)/p.ratio],-1)
        p.add('lip_edge',p.world(q),uv/1024)
    for i,tile in enumerate(p.atlas):
        for row in range(395,474):
            color=tile.getpixel((192,row))
            if i in (1,2) and (419<=row<=449 if i==1 else 409<=row<=461):
                color=(55,64,112) if row<437 else (82,103,174)
            tile.paste(color,(440,row,480,row+1))
    # Close the small underside visible when looking up at the jaw.
    jaw = face['P']
    chin = jaw[np.abs(jaw[...,1]-p.world((0,301,0))[1])<1e-6]
    ring = np.unique(chin,axis=0)
    center = ring.mean(0)
    ring = ring[np.argsort(np.arctan2(*(ring-center)[:,[2,0]].T))]
    cap = np.stack([np.broadcast_to(center,ring.shape),ring,np.roll(ring,-1,axis=0)],axis=1)
    p.add('chin',cap,np.full((len(cap),3,2),.004))
    # Reduce the lower radius inside the high collar as the neck bends.
    angle=np.arange(18)*np.pi/9
    neck=np.array([np.stack([r*np.sin(angle),0*angle+y,z+r*np.cos(angle)],-1)
          for y,r,z in [(.96,.034,-.002),(.922,.036,.003),(.905,.034,.006),(.894,.031,0),
                        (.884,.027,.004),(.871,.021,.004),(.845,.018,0)]])
    P=grid_tris(neck,True,wrap_u=True)
    F.M.add('neck','neck','Skin',P,corner_normals(P),np.full((*P.shape[:2],2),.004),ao=.45)

    # Cross sections along the pointed helix, hollow in front, convex behind.
    for s in [-1,1]:
        rings = []
        for x,d,top,bot,r in [(56,174,205,235,10),(75,196,198,242,14),
                               (92,216,195,243,15),(106,235,193,238,14),
                               (126,263,190,225,11),(146,291,187,209,7),
                               (159,313,184,196,4),(163,322,185,190,2),(164,324,187,188,.3)]:
            rings.append([((x+b*r*.78)*s, top+(bot-top)*a,d-b*r*.63)
                          for a,b in [(0,0),(.05,.74),(.14,1),(.23,.91),(.32,.28),
                                      (.56,.12),(.78,.66),(.9,.72),(1,.1),(.91,-.56),(.55,-.86),(.14,-.6)]])
        g = np.array(rings)
        q = grid_tris(g, s==1, wrap_u=True)
        # Orient from the centreline.
        if np.cross(*(p.world(q[1,1:])-p.world(q[1,0])))[2]<0:
            q=q[:,::-1]
        uv = np.stack([220+q[...,2],445+q[...,1]],-1)
        p.add('ear',p.world(q),uv/1024)
        for y,radius in [(246,10),(264,6),(275,4.7)]:
            F.add('ear_bead','head','Silver',*ball_mesh(p.world((99*s,y,236)),radius*scale,9,6),ao=.12)
        F.add('ear_wire','head','Silver',*sweep(p.world([(99*s,231,236),(99*s,285,236)]),
              round_profile(5)*.0012,[0,0,1]),ao=.1)
    ear=np.array(p.side.crop((180,100,400,300)),float)
    r,g,b=ear.transpose(2,0,1)
    for atlas in p.atlas:
        atlas.paste(Image.fromarray(np.uint8(np.where(((r>g+12)&(g>b))[:,:,None],ear,p.skin))),(400,545))
        atlas.paste((181,166,193),(380,490,400,510))
    p.volume('hair_base',[(79,-27,27,121,226),(96,-64,64,102,258),
             (131,-83,83,92,278,25),(163,-91,91,99,283,80),
             (195,-88,88,123,282,99),(228,-79,79,151,273,91),
             (250,-61,61,163,239,64),(269,-31,31,188,223,27)],mode=(390,500),tint=.85)
    # Vary the streaks across the strand, following its moving frame.
    v,u=np.mgrid[0:512,0:256]/np.array([511,255])[:,None,None]
    a=u+.025*np.sin(v*6+u*4)
    light=.57+.42*np.sin(np.pi*u)+.014*np.sin(a*22)+.008*np.sin(a*47)
    light*=.75+.27*np.sin(v*3.1)+.065*np.sin(10*v)
    Image.fromarray(np.uint8(np.clip(light[...,None]*[241,231,244],0,255))).save(F.picture('frost_caster_hair.png'))

    def strand(path,w,h,n,steps=16):
        t=np.linspace(0,1,steps)
        c=p.world(spline(np.array(path,float)*[s,1,1],t))
        normal=np.array(n)*[s,1,1]
        env=np.interp(t,[0,.2,.38,.62,.82,1],[.43,.92,1,.89,.54,.006])
        _,N,B=frames(c,normal)
        angle=np.arange(12)*np.pi/6
        G=c[:,None]+scale*env[:,None,None]*(w*B[:,None]*np.cos(angle)[None,:,None]+h*N[:,None]*np.sin(angle)[None,:,None])
        uv=np.stack(np.broadcast_arrays(.5+.486*np.cos(angle),.01+.98*t[:,None]),-1)
        P=grid_tris(G,wrap_u=True)
        U=grid_tris(uv,wrap_u=True)
        if np.cross(*(P[0,1:]-P[0,0]))@B[0]<0:
            P,U=P[:,::-1],U[:,::-1]
        p.add('silver_lock',P,U,'Hair')
    for s in [-1,1]:

        strand([(59,154,171),(79,198,187),(84,235,193),(82,273,190),(78,301,166)],24,18,(.7,0,1))
        strand([(56,153,150),(72,186,160),(72,218,164),(52,237,151)],13,12,(1,0,1))
        strand([(43,124,142),(71,164,169),(89,205,179),(107,229,219)],26,19,(1,0,1))
        strand([(0,111,106),(29,104,116),(57,123,142),(81,151,179),(91,190,210)],27,20,(1,0,1))
        strand([(1,122,113),(28,112,116),(58,134,128),(85,163,157),(120 if s<0 else 104,165 if s<0 else 182,202)],28,21,(.55,0,1))

    s=-1
    strand([(5,108,123),(22,121,99),(44,144,82),(58,167,79),(66,185,87)],13,11,(.2,0,1))
    # Closed faceted stones. The painted ridge lines follow shared edges.
    def jewel(name,center,w,h,depth,slope):
        ring=np.array([(0,-h,h*slope),(w,0,0),(0,h,-h*slope),(-w,0,0)])
        for sign in (-1,1):
            peak=np.array([0,0,depth*sign])
            for k in range(4):
                q=np.array([ring[k],ring[(k+1)%4],peak])+center
                Q=p.world(q)[None]
                if np.cross(*(Q[0,1:]-Q[0,0]))[2]*sign>0:
                    Q=Q[:,::-1]
                uv=np.array([[[12,12],[136,12],[12,136]]],float)
                if k>=2:
                    uv=uv[:,[1,0,2]]
                tint=[1,.68,.83,1.15][k]
                p.add(name,Q,(uv+[420,775])/1024,tint=tint,crease=5)
    v,u=np.mgrid[:150,:150]
    edge=np.minimum(np.minimum(abs(u-12),abs(v-12)),abs(u+v-148)*.707)
    light=.92+.26*v/136+.52*np.exp(-(edge/4)**2)+.22*np.exp(-(u/30)**2)
    for atlas in p.atlas:
        atlas.paste(Image.fromarray(np.uint8(np.clip(light[...,None]*[141,193,255],0,255))),(420,775))
    jewel('brow_gem',(0,132,91),20,39,19,.36)
    for s in (-1,1):
        jewel('ear_ice',(99*s,309,236),13,29,12,0)

    # The hood runs from the face opening over the crown into a folded back.
    lip=np.array([(0,82,102),(25,85,106),(49,94,117),(69,109,137),
                  (85,129,161),(98,154,190),(103,182,229),(105,211,258),
                  (120,240,273),(136,268,283),(146,295,292),(144,318,288),
                  (131,336,275),(109,349,253),(79,357,225),(41,362,191),(0,366,175)],float)
    arch=np.array([(0,44,197),(34,49,200),(65,63,209),(90,85,227),
                   (108,112,250),(119,141,276),(126,174,294),(136,203,310),
                   (148,233,321),(157,261,328),(161,291,330),(157,320,323),
                   (140,343,307),(116,358,283),(84,368,256),(44,374,222),(0,377,190)],float)
    def loop(a):
        return np.vstack([a,a[-2:0:-1]*[-1,1,1]])
    L,A=loop(lip),loop(arch)
    L[:,1]-=7*np.clip((155-L[:,1])/60,0,1)
    mid=np.array([0,220,380])
    sections=[L,(L+A)*.5-[0,7,0],A]
    for t in np.linspace(.09,1,15):
        k=np.cos(t*np.pi*.5)
        q=mid+(A-mid)*[k,k,1-np.sin(t*np.pi*.5)]
        q[:,2]+=5*np.sin(t*np.pi)*np.cos((q[:,1]-249)*.024)
        sections.append(q)
    G=np.array(sections)
    # Rounded drape across the back, below the turned point.
    X,Y,Z=G.transpose(2,0,1)
    # Pull the back hem down into a V behind the shoulder line.
    back=np.clip((Z-248)/87,0,1)
    fall=np.clip((Y-215)/115,0,1)
    Y+=back*fall*(15+65*np.exp(-(abs(X)/87)**1.35))
    fold=Y+.004*X**2
    Z+=back*(2*np.sin((fold-203)*.049)+8*fall)
    # Round the silhouette between successive control sections.
    def subdivide(R):
        T=np.roll(R,-1,axis=1)
        return np.stack((R,(9*(R+T)-np.roll(R,1,axis=1)-np.roll(T,-1,axis=1))/16),2).reshape(len(R),-1,3)
    def cloth(name,mat,g):
        tris=outward(grid_tris(p.world(g),wrap_u=True),p.world(mid-[0,0,100]))
        if mat=='Dark':
            tris=tris[:,::-1]
        color=np.ones_like(tris)
        if name=='hood':
            x,y,z=((tris-p.origin)/[scale,-scale,-scale]+[0,p.sy,p.zero]).transpose(2,0,1)
            fold=y+.004*x**2
            shade=.59*np.cos((fold-174)*.049)-.02
            color*=1+np.clip((z-275)/70,0,1)[...,None]*shade[...,None]
        F.add(name,'head',mat,tris,corner_normals(tris,95),col=color,ao=.36)
    cloth('hood','Navy',subdivide(G))
    cloth('lining','Dark',(G-[0,220,254])*.93+[0,220,254])
    # A second fold returns behind the pendants to the collar.
    fold=[]
    for y,w,d in [(172,104,247),(212,111,248),(254,115,236),(300,119,225),(331,104,222),(345,73,211),(350,42,201)]:
        a=np.linspace(-1,1,17)
        fold.append(np.stack([w*a,y+0*a,d+np.interp(y,[300,345],[75,43])*a**2],-1))
    fold=p.world(np.array(fold))
    tris=grid_tris(fold,True)
    F.add('cowl_return','head','Dark',tris,corner_normals(tris),ao=.5)
    border=[]
    for t,h in [(0,-7),(-.055,0),(0,5),(.15,6),(.32,5),(.36,0),(.35,-6)]:
        R=L+(A-L)*t
        R[:,1]-=4*t
        border.append(R+unit((L-[0,225,0])*[1,1,0])*h)
    B=np.array(border)

    cloth('snow_edge','White',subdivide(B))
    rim=loop(lip)[10:23]
    rim[:,2]-=7
    rim[:,2]+=26*np.exp(-(rim[:,0]/36)**2)
    F.add('hood_roll','head','Navy',*sweep(p.world(rim),round_profile(8),[0,0,1],
          scale=scale*np.interp(np.arange(13),[0,2,4,6,8,10,12],[1,8,11,10,11,8,1]),crease=95))
    c=p.world(spline(np.array([(0,71,185),(0,63,254),(0,79,311),(0,112,354),(0,132,375)]),np.linspace(0,1,14)))
    F.add('hood_tail','head','Navy',*sweep(c,round_profile(16),[1,0,0],
          scale=scale*np.array([[a,b] for a,b in zip(np.interp(np.arange(14),[0,4,9,12,13],[27,43,37,16,1]),
          np.interp(np.arange(14),[0,4,9,12,13],[36,61,44,20,1]))]),crease=95))
    p.finish()
