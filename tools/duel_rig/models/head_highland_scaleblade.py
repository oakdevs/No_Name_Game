"""Scaleblade, surveyed in a 600 px square profile. Coordinates are lateral, down, aft."""
from pathlib import Path
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, spline, unit
from face_drawn import pick


def head(F, H):
    # The joint is inside the nape. Keep the painted pupil and chin on the old rig.
    scale = H.s * .000615
    origin = H.place((0, .877, 0))
    def world(g):
        return origin + (g - [0, 225, 327]) * [scale, -scale, -scale]

    # Unrolled face coordinates. The outside of the lip continues behind the tusk.
    sheet = np.asarray(Image.open(Path(__file__).parent/'drawn/faces_highland_scaleblade.png').convert('RGB'))
    atlas = Image.new('RGBA', (4096, 1024))
    y, u = np.mgrid[:880,:800] / 2
    u -= 200
    a = abs(u)
    clip = lambda v: np.clip(v, 0, 1)
    def mix(base, paint, weight):
        return base + (paint-base)*clip(weight)[...,None]
    for i in range(4):
        src = sheet[:,384*i:384*i+384].astype(float)
        row = np.interp(y,[0,154,195,224,253,288,440],[100,267,311,333,355,393,520])
        face = pick(src,row,193+u)
        # Retain the dark slit under the projecting brow.
        eye = clip((y-186)/20)*clip((261-y)/12)*clip((a-20)/12)
        face = mix(face,np.maximum(0,1.17*face-20),eye)
        face = mix(face,np.array([67,80,119]),clip((a-45)/7)*clip((y-258)/11))
        # Register the slit independently of the snout and keep the nose fixed.
        if i==2:
            shut = pick(sheet[:,1152:].astype(float),row,193+u)
            face = mix(shut,face,clip((a-29)/9)*clip((248-y)/15)*clip((y-191)/12))
        face = mix(face,pick(sheet[:,:384].astype(float),row,193+u),clip((y-252)/7)*clip((49-a)/6))
        skin = np.array([73,88,129])*(1-.27*clip((a-70)/85)-.18*clip((y-286)/66))[...,None]
        # Mask the eyes separately from the bridge, excluding the silhouette of the fins.
        cheek = np.interp(y,[115,145,186,222,250,271,290,315],[0,52,106,105,91,54,49,45])
        skin = mix(skin,face,(cheek-a)/12*clip((y-124)/20)*clip((302-y)/16))
        if i<2:
            # A rounded inner canthus and a high outer corner.
            x = (a-37)/51
            top = 225-24*x-6*np.sin(np.pi*x)-i*5
            low = 249-46*((x-.31)/.69)**2
            dist = np.minimum.reduce([y-top,low-y,12-np.hypot(np.minimum(0,a-49),(y-231)*.63)+clip((a-49)/8)*30])
            skin = mix(skin,np.array([65,79,116]),clip((a-13)/9)*clip((103-a)/8)*clip((y-183)/10)*clip((262-y)/8))
            rim = np.minimum(dist+10, (a-29)-.037*(y-229)**2)
            skin = mix(skin,np.array([13,12,21]),rim/4)
            iris = mix(np.array([154,66,3]),np.array([255,199,5]),(y-top)/16)
            iris = mix(iris,np.array([255,236,44]),(y-232)/17)
            iris = mix(iris,np.array([26,13,9]),(1-((a-52)/5.2)**2-((y-224)/18)**2)*4)
            iris = mix(iris,np.array([255,255,242]),3-np.hypot(a-47,y-222))
            skin = mix(skin,iris,dist/1.25)
        # Recessed inner surface below the fixed upper lip.
        skin = mix(skin,np.array([24,15,25]),clip((y-300)/6)*clip((98-a)/15))
        if i in (1,2):
            my = np.interp(y,[304,337 if i==1 else 372],[392,430] if i==1 else [364,412])
            mouth = pick(src,my,193+u*.79)
            skin = mix(skin,mouth,clip((y-305)/3)*clip((83-a)/9))
        tile = Image.new('RGB',(1024,1024),(57,69,102))
        tile.paste(Image.fromarray(np.uint8(np.clip(skin,0,255))))
        for j,color in enumerate([(79,95,138),(255,212,149),(57,69,103),(161,180,211)]):
            tile.paste(color,(830,160*j,1010,160*j+150))
        tile = tile.convert('RGBA')
        for j in range(3):
            for k,col in enumerate([(164,184,216),(255,218,160)]):
                tile.paste((*col,255 if i%3==j else 0),(j*320,884+k*70,j*320+310,954+k*70))
        tile.paste((207,94,93,255 if i==2 else 0),(830,650,1010,850))
        atlas.paste(tile,(i*1024,0))
    atlas.save(F.picture('highland_scaleblade_face.png'))

    def mesh(name,g,uv,shade=1,crease=103):
        p = world(g)
        mid = np.broadcast_to(p.mean(1,keepdims=True),p.shape)
        tris = grid_tris(p,wrap_u=True)
        n = np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0])
        flip = (n*(tris-grid_tris(mid,wrap_u=True)).mean(1)).sum()<0
        def tri(q):
            return grid_tris(q,flip,wrap_u=True)
        if np.isscalar(uv):
            swatch = [920,75+160*uv] if uv<4 else [155+320*((uv-4)//2),919+70*(uv%2)]
            if uv==10: swatch = [920,750]
            uv = np.broadcast_to(swatch,g.shape[:2]+(2,))
        P = tri(p)
        tex = tri(uv).copy()
        if name=='head':
            tex[np.ptp(tex[...,0],axis=1)>400,:,0] = 16
        if name=='neck':
            # Split the pigment at the edge of the throat without splitting its normals.
            throat = np.tile(np.abs(np.arange(32)-15.5)>=10,2*(len(g)-1))
            tex[throat,:,1]=555
        F.add(name,'neck' if name=='neck' else 'head','Skin',P,corner_normals(P,crease,weld=1e-6),tex/1024,
              tri(np.ones_like(p)*np.asarray(shade)[...,None]),ao=.24)

    # Row, half width, muzzle centre, nostril, pupil, fang, orbit, cheek, widest, rear.
    rows = [
        (100,2,291,291,292,293,294,295,296,299),
        (113,66,232,235,243,252,265,279,308,373),
        (135,104,191,195,205,218,235,251,315,404),
        (162,126,162,166,178,196,220,250,312,427),
        (188,138,152,157,177,202,227,258,313,437),
        (207,143,151,158,183,209,235,261,313,443),
        (222,145,148,160,188,211,238,262,315,447),
        (230,146,143,157,188,211,238,263,316,449),
        (236,147,121,155,191,210,235,262,316,450),
        (244,148,105,151,194,209,228,259,316,451),
        (253,148,96,150,185,201,217,253,315,452),
        (264,148,89,109,149,180,208,244,314,453),
        (278,147,84,96,135,178,205,240,312,453),
        (294,145,82,93,131,177,204,238,310,451),
        (303,144,82,93,130,177,203,236,310,450),
        (307,143,84,95,132,178,204,236,309,449),
        (311,142,78,90,129,176,202,236,307,447),
        (318,141,76,88,127,174,201,236,305,443),
        (333,137,79,91,130,176,204,242,301,431),
        (347,128,83,95,136,181,213,249,295,410),
        (357,118,87,99,142,189,222,251,276,356),
        (365,103,90,103,147,190,211,230,244,275),
    ]
    f = np.array([0,.21,.43,.58,.72,.9,1])
    t = np.linspace(0,1,16)
    rings, maps = [], []
    for h,w,*ds in rows:
        d = np.interp(t,f,ds[:-1])
        if h>307:
            d += np.interp(h,[307,311,318,347,365],[0,14,18,19,8])*np.interp(t,[0,.43,.7,1],[1,1.3,.3,0])
        d[1:-1] = .25*d[:-2]+.5*d[1:-1]+.25*d[2:]
        b = np.linspace(0,np.pi/2,6)[1:]
        if h>=318:
            # Keep the mouth lining behind the tongue at the centre of the bite.
            d += np.interp(h,[318,333,347,365],[0,6,27,25])*clip(1-t/.63)
        if 264<=h<=307:
            d += 25*clip((h-253)/18)*np.exp(-((t-.52)/.17)**2)
        if h>=311:
            w -= min(17,(h-307)*.9)
        x = w*np.r_[t,np.cos(b)]
        d = np.r_[d,ds[-2]+(ds[-1]-ds[-2])*np.sin(b)]
        u = np.r_[np.interp(t,f,[0,26,53,72,91,115,153]),153+20*b]
        both = lambda q,s: np.r_[s*q[-2:0:-1],q]
        rings.append(np.stack([both(x,-1),both(d,1)*0+h,both(d,1)],-1))
        maps.append(np.stack([400+2*both(u,-1),2*h+0*both(u,1)],-1))
    # Roll the back of the palate under the tongue and into the neck.
    inside = rings[-1].copy()
    inside[:,1] += 12
    inside[:,2] += 58
    rings.extend([inside,np.broadcast_to([0,380,217],inside.shape)])
    maps.extend([maps[-1],maps[-1]])
    mesh('head',np.array(rings),np.array(maps))

    # Sweep elliptical sections with the long dimension aligned to the indicated axis.
    def sweep(name,path,axis,paint,steps=10,n=10,power=1):
        q = spline(path,np.linspace(0,1,steps))
        c = q[:,:3]
        tangent = unit(np.gradient(c,axis=0))
        v = unit(np.cross(tangent,axis))
        b = np.cross(v,tangent)
        angle = np.arange(n)*2*np.pi/n
        shape = lambda a: np.sign(a)*abs(a)**power
        g = c[:,None]+(b*q[:,3:4])[:,None]*shape(np.cos(angle))[:,None]+(v*q[:,4:5])[:,None]*shape(np.sin(angle))[:,None]
        light = (.68+.44*clip((c[:,None,1]-g[...,1])/np.maximum(q[:,3:4],1)+.45))
        if paint==1 or name=='tusk':
            light = (.61+.58*clip((c[:,None,1]-g[...,1])/np.maximum(q[:,3:4],1)+.5))
            light *= np.interp(np.linspace(0,1,steps),[0,.25,.55,.63,1],[.47,.73,1,1.18,1.23])[:,None]
        if name=='horn':
            # Pale inner arc along the length of the horn.
            light *= np.interp(np.sin(angle),[-1,-.35,0,.35,1],[1.37,1.31,1.15,.58,.45])
        light *= .82+.29*clip((c[:,None,1]-g[...,1])/14+.5)
        # Bury the ends of broad sections and close every pointed tip.
        ends = c[[0,-1]]+tangent[[0,-1]]*np.array([[-3],[.35]])
        if name=='brow':
            ends[-1] -= [11,0,0]
        poles = np.broadcast_to(ends[:,None],(2,n,3))
        g = np.concatenate([poles[:1],g,poles[1:]])
        light = np.concatenate([light[:1]*.74,light,light[-1:]])
        for s in (-1,1):
            mesh(name,g*[s,1,1],paint,light)

    sweep('horn',[(78,160,307,32,36),(116,157,340,54,53),(150,146,388,55,50),
        (171,116,426,44,41),(166,76,437,33,27),(146,44,423,17,14),(111,18,396,.3,.3)],(1,0,-.66),1,18,14)
    sweep('brow',[(6,218,158,4,6),(19,210,161,21,23),(51,191,183,22,30),
        (93,170,229,27,32),(122,164,268,22,31),(133,183,295,5,9)],(0,1,0),0,14,10,.78)
    for path in [
        [(113,266,242,10,11),(141,247,274,35,24),(158,243,319,27,19),(192,250,378,.5,.5)],
        [(119,282,252,10,9),(139,290,286,23,17),(156,294,326,24,19),(191,306,371,.5,.5)]]:
        sweep('cheek',path,(0,1,0),0,10,8,1.77)
    # Nape, dipped throat stripes and nested shields over the spine.
    angle = np.arange(32)*2*np.pi/32
    def oval(y,w,front,rear,dip=0):
        return np.stack([w*np.sin(angle),y+dip*(1-abs(np.sin(angle))),
                         (front+rear-(rear-front)*np.cos(angle))/2],-1)
    # The shout has a separate tongue inside the lower dental arc.
    angle = np.arange(16)*2*np.pi/16
    tongue = [oval(y,w,d,r) for y,w,d,r in [
        (341,0,149,149),(343,47,114,188),(353,65,99,208),
        (365,73,98,213),(378,64,105,211),(381,0,155,155)]]
    for ring in tongue:
        ring[:,1]+=3*np.exp(-(ring[:,0]/11)**2)
    mesh('tongue',np.array(tongue),10,np.array([[.64],[.96],[1.15],[.83],[.36],[.23]]))
    # Paired ivory and jaw swatches select the pose as the UV offset changes.
    for j,drop in enumerate([0,29,66]):
        lip = []
        angle = np.arange(24)*2*np.pi/24
        for y,w,d,r,lift in [
                (309,0,158,158,0),(306,98,83,232,21),(311,111,77,242,23),(322,122,75,251,14),
                (341,124,80,253,7),(362,109,87,235,3),(382,72,115,205,0),(392,0,151,151,0)]:
            ring = oval(y,w,d,r)
            side = np.sin(angle)**2
            ring[:,1] += lift*(.46*side-1.06*side**6)
            ring[:,2] += side*(58 if w else 0)
            ring[:,1] += drop*clip((318-ring[:,2])/178)
            ring[:,2] += drop*.15
            lip.append(ring)
        mesh('jaw',np.array(lip),4+2*j,np.array([[.24],[.33],[1.24],[1.13],[1.02],[.77],[.31],[.4]]))
        sweep('tusk',[(x,y+drop*.67,d+drop*.15,w,b) for x,y,d,w,b in [
            (77,325,172,21,21),(81,308,180,25,21),(79,290,182,21,17),
            (74,275,186,11,10),(69,262,188,.6,.6)]],(0,0,1),5+2*j,8,10)
    angle = np.arange(32)*2*np.pi/32
    # An unbroken neck with four raised scutes. The chest takes over at the collar.
    neck, values = [], []
    for h in (319,373,427,481):
        for y,offset,tone in [(h,0,.83),(h+44,0,1),(h+49,2,.81),(h+52,6,.45)]:
            front = np.interp(y,[319,370,410,460,535],[154,156,168,180,204])
            width = np.interp(y,[319,375,430,480,535],[109,124,137,134,112])
            ring = oval(y,width,front,457-max(y-420,0)*.31)
            k = np.minimum(np.arange(32),32-np.arange(32))
            ring[:,1]+=52*clip(1-k/7)
            ring[:,2]+=(offset+max(0,y-380)*.02)*clip(7-k)
            ring[:,0]*=1-.13*clip((9-k)/3)
            neck.append(ring)
            values.append(np.where(k<=6,tone,.88))
    mesh('neck',np.array(neck),2,np.array(values))
    for i,(h,start,end) in enumerate([(104,323,475),(164,318,486),(248,339,495)]):
        g = []
        for v,w in [(0,.005),(.12,.49),(.32,.84),(.55,1),(.78,1),(.93,.94),(1,.87),(1.04,.55)]:
            y = h+v*(136+14*i)
            rear = start+(end-start)*np.sin(min(1,v*(1.08 if not i else 1.57))*1.52)
            ring = oval(y, (105+17*i)*w, start-(151 if not i else 70)*np.sin(v*3.14)+v*46,rear)
            if i:
                ring[:,0]*=1-.21*clip((np.cos(angle)+.38)*2)
            ring[:,1]-= (55*v**2)*abs(np.sin(angle))
            if v>1: ring[:,2]-=30
            if not i:
                ring[:,1]+=9*(1-v)*np.cos(angle)*clip(v*8)
                ring[:,2]+=23*(1-v)**4
            ring[:,2]+=6*clip(-np.cos(angle))*(1-abs(np.sin(angle)))**5
            if not v: ring[:]=ring.mean(axis=0)
            g.append(ring)
        g.append(np.broadcast_to(g[-1].mean(axis=0)+[0,-10,0],g[-1].shape))
        mesh('crest',np.array(g),0,(.86+.35*(1-abs(np.sin(angle)))**5)*np.array([[1.12],[1.09],[1],[.96],[.92],[.79],[.37],[.4],[.36]]))
    for h,d,end in [(165,508,221),(243,530,321),(335,529,422)]:
        sweep('mane',[(70,h-26,332,12,12),(94,h-7,388,52,37),(112,h+8,d-69,45,42),
                      (130,end-30,d-20,21,19),(144,end,d,.35,.35)],(0,1,0),0,11,10,1.46)


if __name__=='__main__':
    # The shared exporter assumes opaque paint. Enable cutouts only on this atlas.
    import sys, json, struct
    path = Path(sys.argv[1])
    raw = path.read_bytes()
    length = struct.unpack_from('<I',raw,12)[0]
    doc = json.loads(raw[20:20+length])
    next(m for m in doc['materials'] if m['name']=='Skin_faces4').update(alphaMode='MASK',alphaCutoff=.5)
    data = json.dumps(doc,separators=(',',':')).encode()
    data += b' '*(-len(data)%4)
    body = raw[20+length:]
    path.write_bytes(raw[:8]+struct.pack('<II',20+len(data)+len(body),len(data))+b'JSON'+data+body)
