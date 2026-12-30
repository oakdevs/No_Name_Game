"""Malakor. Coordinates are lateral distance, row, profile column at 800 px."""
from pathlib import Path
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, frames, spline, sweep, round_profile
from face_drawn import pick


def build_head(F, H):
    source = Path(__file__).parent / 'drawn'
    sheet = np.asarray(Image.open(source/'faces_malakor.png').convert('RGB'), float)
    side = np.asarray(Image.open(source/'profile_malakor.png').convert('RGB'), float)
    scale = .000566
    origin = H.place((0, .879, 0))
    F.M.materials["Hair"]["roughness"] = .87
    F.M.materials["Skin"]["roughness"] = .84
    def world(q):
        return origin + (np.asarray(q)-[0,328,456])*[scale,-scale,-scale]

    def part(name, G, uv, mat='Skin', flip=True, tint=1):
        p = grid_tris(world(G), flip)
        F.add(name, 'head', mat, p,
              corner_normals(p,110), grid_tris(uv,flip), tint, ao=.18)

    # Horizontal sections. Stations follow the nose, alar fold, eye and jaw.
    rows = [
        (215,70,335,338,351,370,402,491),
        (245,103,282,284,298,320,375,506),
        (277,115,266,268,283,307,359,513),
        (295,117,258,259,276,301,355,515),
        (310,117,252,257,276,302,354,515),
        (319,117,255,264,282,306,355,515),
        (329,116,257,268,289,315,354,514),
        (341,115,249,268,285,309,353,509),
        (354,114,239,263,280,305,353,504),
        (366,111,231,258,277,304,354,497),
        (377,108,224,254,275,303,353,490),
        (384,106,226,252,273,302,351,483),
        (391,104,237,252,272,300,349,475),
        (396,103,250,253,269,299,348,470),
        (408,101,244,249,267,297,346,457),
        (416,99,245,250,270,298,345,446),
        (422,98,252,255,274,300,344,436),
        (430,96,248,251,274,300,343,426),
        (439,92,253,256,276,302,342,416),
        (453,80,256,261,282,309,341,398),
        (469,62,265,272,291,316,339,371),
        (482,36,284,290,303,318,332,350),
        (486,3,311,312,314,316,318,320)]
    y,w,r,b,m,o,t,h = np.asarray(rows,float).T[:,:,None]
    f = np.array([0,.07,.14,.21,.29,.39,.49,.59,.69,.8,.9,.97,1])
    x = f*w
    d = np.where(f<.49,b+(m-b)*(f/.49)**1.6,
                 np.where(f<.8,m+(o-m)*(f-.49)/.31,o+(t-o)*np.maximum(0,(f-.8)/.2)**1.65))
    d += (r-b)*np.exp(-(x/np.interp(y,[325,370,388,397],[10,16,18,11]))**2)
    d -= 13*np.exp(-((x-22)/10)**2-((y-379)/10)**2)
    d -= 9*np.exp(-((y-316+.39*x)/15)**2)*np.exp(-((x-24)/48)**2)
    a = np.arange(1,5)*np.pi/8
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((d,t+(h-t)*np.sin(a)))
    U = np.column_stack((x,w*(1+a)))
    def mirror(q,s=1):
        return np.column_stack((q[:,1:][:,::-1]*s,q))
    G = np.stack((mirror(X,-1),np.broadcast_to(y,mirror(X).shape),mirror(D)),-1)
    uv = np.stack((np.clip(192+mirror(U,-1)/1.4,3,380),334+(G[...,1]-328)/1.4),-1)
    part('head',G,uv/512)

    # A single continuous painting across the cheek for each expression.
    Y,X = np.mgrid[:512,:512]
    x = X-192
    mask = np.clip((np.interp(Y,[245,280,310,355,391,421,456],[48,69,78,78,72,64,44])-abs(x))/9,0,1)
    tiles = []
    for i in range(4):
        sy = np.interp(Y,[250,334,359,374,398,411,445,512],
                       [[250,334,359,374,398,411,445,512],
                        [250,335,356,370,402,421,449,512],
                        [250,334,350,361,408,437,457,512],
                        [250,334,359,374,398,411,445,512]][i])
        if i == 0:
            sy = sy - 4.2*np.exp(-((Y-326)/7)**2-((abs(x)-35)/25)**2)
        rgb = pick(sheet,sy,x+195.5+i*384)
        alpha = np.clip((438-Y-.28*abs(x))/11,0,1)*mask*np.clip((Y-274)/16,0,1)*np.clip((462-Y)/12,0,1)
        rgb = np.array([32,15,40])+(rgb-[32,15,40])*alpha[...,None]
        tiles.append(np.clip(rgb*.99,0,255).astype('uint8'))
    Image.fromarray(np.hstack(tiles)).save(F.picture('malakor_face.png'))

    # Ears in the shadow of the opening.
    for s in (-1,1):
        a = np.linspace(0,2*np.pi,9)
        ear = np.array([np.stack((s*(c+w*np.cos(a)),0*a+y,d+r*np.sin(a)),1)
                        for y,c,w,d,r in [(321,113,1,380,1),(340,117,14,373,26),
                                           (375,115,14,366,22),(399,106,2,359,3)]])
        part('ear',ear,np.full((*ear.shape[:2],2),.004),flip=s<0)
    # Hood: opening radius, maximum radius, leading and trailing depths.
    hood = np.array([
        (30,0,0,636,636),(38,0,8,585,640),(54,0,24,522,630),
        (78,0,45,454,617),(104,0,66,393,605),(139,0,91,332,593),
        (175,0,111,286,586),(205,0,124,256,583),(222,0,131,249,582),
        (231,36,135,261,582),(248,69,141,288,583),(271,97,151,319,585),
        (300,118,170,348,588),(335,141,183,374,582),(371,164,202,394,584),
        (400,179,217,405,605),(422,183,222,407,619),(444,180,218,402,628),
        (472,166,205,384,625),(502,144,182,356,605),(531,115,155,327,574),
        (557,89,123,302,540),(585,66,95,282,496),(609,45,75,268,449)],float)
    # Side pigment occupies the first 800 pixels. Extend the fabric underneath
    # the piping and beyond the outline so filtering never samples the sky.
    canvas = np.zeros((1024,1024,3))
    Y,D = np.mgrid[:800,:800]
    front = np.interp(Y,hood[:,0],hood[:,3])
    rear = np.interp(Y,hood[:,0],hood[:,4])
    lo = front+np.interp(Y,[30,175,207,224,580],[3,8,39,38,29])
    rgb = pick(side,np.clip(Y,36,560)*1.28,np.minimum(np.maximum(D,lo),rear-6)*1.28)
    rgb = np.where((rgb[...,2]-rgb[...,1]<14)[...,None],[55,25,73],rgb)
    canvas[:800,:800] = rgb*1.015
    a = np.linspace(0,np.pi,15)
    y,e,w,b,h = hood.T[:,:,None]
    x = w*np.sin(a)
    x = np.where(a<np.pi/2,e+(w-e)*np.sin(a)**1.3,x)
    d = b+(h-b)*(.5-.5*np.cos(a))
    grid = np.stack((x,np.broadcast_to(y,x.shape),d),-1)
    # Unwrap by azimuth. The back folds turn down on the spine.
    u = np.clip((D-10)/780,0,1)
    depth = front+(rear-front)*(.5-.5*np.cos(u*np.pi))
    pigment = pick(canvas[:800,:800],Y,depth)
    ridge = np.clip((.31-u)/.24,0,1)*np.clip((224-Y)/18,0,1)
    fold = Y-86*(1-np.sin(u*np.pi))
    value = np.interp(fold,[0,90,170,221,244,290,345,398,412,450,530],
                      [.78,.87,.68,.47,.85,.72,.56,1.03,.98,.45,.36])
    value += .21*np.exp(-((1-u)/.045)**2)*np.clip((195-Y)/110,0,1)
    back = value[...,None]*[95,45,123]
    fade = np.clip((u-.58)/.27,0,1)[...,None]
    pigment = pigment*(1-fade)+back*fade
    tone = np.interp(Y-51*np.sin(u*np.pi),[30,80,138,173,186,220],[1.05,.7,.77,.89,.69,.48])
    canvas[:800,:800] = pigment*(1-ridge[...,None])+ridge[...,None]*tone[...,None]*[101,43,131]
    chart = np.stack(np.broadcast_arrays(10+780*a/np.pi,y),-1)
    for s in (-1,1):
        g = grid*[s,1,1]
        part('hood',g,chart/1024,'Hair',s>0)
        inside = g[8:,[0,3,7,11,14]].copy()
        inside[:,1:-1,0] *= .79
        inside[:,1,2] += 12
        inside[:,3,2] -= 32
        inside[:,-1,2] -= 44
        p = grid_tris(world(inside),s<0)
        F.add('lining','head','Dark',p,corner_normals(p,125),ao=.25)
    # Close the underside of the opening in the shadow of the jaw.
    throat = np.array([[(x*w,row+lift*abs(x),depth+recess*abs(x))
                        for x in np.linspace(-1,1,13)]
                       for w,row,depth,lift,recess in [
                           (132,404,375,-12,52),(132,451,314,-13,97),
                           (118,491,304,-10,84),(92,540,293,-9,48),
                           (64,592,282,-10,24)]])
    p = grid_tris(world(throat),True)
    F.add('cowl','head','Dark',p,corner_normals(p,100),ao=.5)
    path = np.vstack((grid[:8:-1,0]*[-1,1,1],grid[8:,0]))
    path[:,2] -= np.interp(path[:,1],[222,250,320,420,500,585],[0,3,6,2,0,0])
    path[:,0] *= np.interp(path[:,1],[222,400,446,480,520],[1,1,1.01,1.065,1.04])
    P,N = sweep(world(path),round_profile(8)*scale*14.5,crease=95)
    # Raised binding with a lighter welt along the outside edge.
    canvas[820:990,20:220] = np.interp(np.arange(170),[0,42,68,87,124,159],
                                     [.5,.76,1.18,.87,.82,.48])[:,None,None]*[222,76,255]
    edge = np.argmin(np.linalg.norm(P[...,None,:]-world(path),axis=-1),axis=-1)
    normal = np.column_stack((np.sign(path[:,0]),np.zeros(len(path)),np.ones(len(path))))
    pos = np.sum((P-world(path)[edge])*normal[edge],axis=-1)
    uv = np.stack((np.full_like(pos,100),907-pos*7200),-1)
    F.add('piping','head','Hair',P,N,uv/1024,ao=.15)
    # A solid diamond with its back seated inside the raised edge.
    # Deep folded facing returns behind the violet cord into the lining.
    facing = grid[8:14,:2].copy()
    inner = grid[8:14,0].copy()
    inner[:,1] += [34,32,26,21,15,9]
    inner[:,2] += [19,14,10,10,9,8]
    for sign in (-1,1):
        band = np.stack((facing[:,0],inner,facing[:,1]),1)*[sign,1,1]
        p = grid_tris(world(band),sign<0)
        F.add('rim_shadow','head','Dark',p,corner_normals(p,70))
    ring = [(0,174,283),(26,211,239),(0,252,233),(-26,211,239)]
    seat = [(0,254,236),(0,212,251),(0,230,293)]
    p = world([[seat[j-1],seat[j],(s*28,229,267)] for s in (-1,1) for j in range(3)])
    p[3:] = p[3:,::-1]
    F.add('gem_seat','head','Dark',p,corner_normals(p,60))
    stone = []
    for i in range(4):
        l,r = ring[i-1],ring[i]
        stone.extend([[l,(0,209,227),r],[l,r,(0,226,286)]])
    p = world(stone)
    canvas[820:1000,300:500] = [225,83,255]
    canvas[833:852,300:500] = [255,209,255]
    uv = np.full((*p.shape[:2],2),[400,900])/1024
    uv[::2,1,1] = 833/1024
    tone = np.array([1,.45,.82,.44,.54,.36,.73,.49])[:,None,None]
    F.add('hood_gem','head','Hair',p,corner_normals(p,8),uv,np.ones_like(p)*tone,ao=.08)

    # The silver fibre strip follows each lock end to end.
    Y,X = np.mgrid[:1024,:220]
    u = X/110-1
    v = Y/1024
    light = .90+.13*np.cos(2.7*u)+.071*np.cos(11*u+2*v)+.03*np.sin(21*u+3*v)
    canvas[:,804:] = (light*(.88+.14*np.sin(v*np.pi)))[...,None]*[251,230,252]
    Image.fromarray(np.clip(canvas,0,255).astype('uint8')).save(F.picture('malakor_hair.png'))

    # Path controls give x, y, d, then two radii in a transported frame.
    def lock(points,steps=13,n=8,tint=1,static=False):
        t = np.linspace(0,1,steps)
        q = spline(points,t)
        q[:,2] -= np.interp(q[:,1],[435,480,540,610],[0,18,13,4])
        path = world(q[:,:3])
        _,normal,across = frames(path)
        a = np.linspace(0,np.pi*2,n+1)
        g = path[:,None]+scale*(normal[:,None]*np.cos(a)[None,:,None]*q[:,None,3:4]
                               +across[:,None]*np.sin(a)[None,:,None]*q[:,None,4:5])
        uv = np.stack(np.broadcast_arrays(914+103*np.sin(2*a+.7),12+999*t[:,None]),-1)
        p = grid_tris(g,False)
        if static:
            F.add('moustache','head','Hair',p,corner_normals(p,110),
                  grid_tris(uv,False)/1024,tint,ao=.12)
            return
        F.add('beard','dyn:hairbeard0','Hair',p,corner_normals(p,115),
              grid_tris(uv,False)/1024,tint,share=np.clip((.815-p[...,1])/.08,0,.9),ao=.15)

    for sign in (-1,1):
        lock([(sign*x,y,d,r,r) for x,y,d,r in [
            (1,400,250,5),(20,400,251,11),(42,407,262,13),
            (56,414,275,14),(63,428,288,12),(65,441,292,7),(65,457,291,0)]],13,8,1,True)
    lock([(0,435,275,22,18),(5,465,274,42,37),(-13,498,261,46,44),
          (-51,531,218,37,33),(-86,550,195,25,23),(-99,579,183,14,12),
          (-88,606,196,0,0)],25,12)
    lock([(-10,443,272,18,19),(-39,483,238,24,23),(-90,512,204,19,18),
          (-145,514,180,15,14),(-170,526,164,8,8),(-183,545,153,0,0)],17,10)
    lock([(-15,444,266,14,16),(-56,480,238,17,17),(-111,458,218,12,12),
          (-144,462,204,7,7),(-159,469,201,0,0)],14,8,.97)
    lock([(15,444,290,22,22),(37,475,290,28,27),(44,506,276,20,18),
          (21,552,247,0,0)],14,8,.92)
    lock([(34,441,297,15,15),(54,467,295,19,17),(62,490,300,13,12),
          (62,521,285,0,0)],11,8,.96)
