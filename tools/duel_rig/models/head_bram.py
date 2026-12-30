"""Bram. Measurements in a 520 px side portrait, positive depth toward the nape."""
import numpy as np
from PIL import Image, ImageFilter
from parts_profile import HERE, Profile
from face_drawn import pick
from kit import corner_normals, grid_tris, sweep, spline, round_profile


def build_head(F, H):
    knots = [(0, 0), (520, 430)]
    p = Profile(F.M, 'bram', (203, 367, .89), (238, 333),
                H.place((0, .879, 0)) + [0, .013, 0], H.s * .00074,
                (234, 146, 106), (144, 51, 16), (knots, knots))
    # The neck leans into the occiput above the fixed collar.
    angle = np.arange(24)*np.pi/12
    neck = np.array([np.stack((r*np.sin(angle),0*angle+yy,c-rz*np.cos(angle)),-1)
                     for yy,c,r,rz in [(212,315,58,60),(274,313,78,67),
                                       (314,309,80,62),(346,311,83,65),
                                       (384,329,91,76),(490,353,95,85)]])
    q = grid_tris(neck,True,True)
    F.M.add('neck','neck','Skin',p.world(q),corner_normals(p.world(q)),
            np.full((*q.shape[:2],2),.004),ao=.5)
    # Each section samples the median, bridge, wing, inner and outer eye,
    # cheek, sideburn, ear and rear. More depth at the corners exposes
    # the changing mouth from a grazing angle.
    rows = [
        (75,46,205,206,208,212,218,230,245,270,335),
        (110,91,174,174,176,181,192,209,231,270,375),
        (140,101,163,163,165,170,181,205,231,270,392),
        (158,104,154,154,156,162,175,196,224,271,399),
        (177,105,146,147,149,154,166,189,221,271,402),
        (190,106,142,143,145,149,157,178,216,271,403),
        (200,106,137,138,139,143,151,174,213,271,403),
        (208,106,131,132,133,137,148,171,212,271,403),
        (215,105,128,129,131,136,149,174,213,271,402),
        (220,105,128,128,130,135,153,180,215,271,401),
        (225,105,130,131,134,142,164,190,218,271,401),
        (230,104,136,141,151,163,177,196,220,271,400),
        (238,104,141,146,153,164,178,197,220,271,398),
        (246,103,132,141,152,163,177,196,217,271,396),
        (256,102,120,129,148,151,162,182,210,271,393),
        (261,102,109,118,144,148,161,181,210,271,391),
        (267,102,103,109,130,145,159,182,211,271,389),
        (274,102,101,104,123,139,157,182,212,271,386),
        (280,103,104,108,126,141,157,181,211,270,383),
        (286,104,112,116,131,142,159,182,210,270,380),
        (290,106,116,119,129,138,156,180,206,269,377),
        (298,110,111,114,122,132,151,177,200,267,374),
        (306,113,115,118,124,130,149,175,198,264,369),
        (313,116,121,123,128,134,150,176,196,260,359),
        (317,117,119,122,128,136,152,177,194,256,349),
        (322,118,122,125,130,137,153,178,193,253,330),
        (329,120,122,125,130,137,153,178,192,249,308),
        (335,121,123,125,130,136,154,178,191,245,295),
        (341,122,123,125,130,136,154,177,190,241,292),
        (349,123,115,117,124,135,153,175,188,237,290),
        (361,125,108,110,116,125,143,165,182,224,288),
        (380,120,95,96,98,100,111,133,164,211,281),
        (400,110,90,91,92,96,107,128,157,197,264),
        (420,91,91,92,93,96,105,121,145,179,234),
        (437,68,96,97,98,100,106,119,134,157,202),
        (450,39,104,105,106,107,111,116,124,138,161),
        (462,14,115,115,116,117,118,119,121,125,131),
        (470,.3,124,124,124,124,124,124,124,124,125)]
    y,w,*depths = np.array(rows).T
    f = np.array([0,.105,.21,.32,.50,.73,.92,1])
    u = np.linspace(0,1,19)
    a = np.arange(1,10)*np.pi/18
    X = w[:,None]*np.r_[u,np.cos(a)]
    D = np.array([np.interp(u,f,r[2:-1]) for r in rows])
    D = np.c_[D, depths[-2][:,None]+(depths[-1]-depths[-2])[:,None]*np.sin(a)]
    X = np.c_[-X[:,:0:-1],X]
    D = np.c_[D[:,:0:-1],D]
    G = np.stack((X,y[:,None]+0*X,D),-1)
    U = np.linspace(8,1016,X.shape[1])
    V = np.interp(y,[75,177,361,470],[30,115,455,548])
    uv = np.stack(np.meshgrid(U,V),-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)
    Y,U0 = np.mgrid[24:554,:1024]
    x,h,d = pick(G,np.interp(Y,V,np.arange(len(V))),
                 np.interp(U0,U,np.arange(len(U)))).transpose(2,0,1)
    def ramp(q,l,r):
        t = np.clip((q-l)/(r-l),0,1)
        return t*t*(3-2*t)
    def mix(a,b,t):
        return a+(b-a)*t[...,None]
    # The stubble continues behind the ear. Re-use a patch above the ear
    # to fill the hidden scalp without repeating the ear itself.
    side = np.array(p.side,float)
    def copper(r,g,b):
        return (r>b*1.8)&(g<b*3+28)&(b<85)&(r>g*1.46)
    p.paint(copper)
    clean = p.clean.copy()
    clean[220:311,269:336] = side[220:311,269:336]
    pigment = pick(side,h,d)
    pigment = mix(pigment,pick(clean,h,d),ramp(h,341,369))
    stub = pick(side,183+abs((h-183+0.22*d)%66-33),260+abs((d-260)%110-55))
    stub *= (1-.31*ramp(d,300,390))[...,None]
    pigment = mix(pigment,stub,ramp(d,265,282)*ramp(h,210,226)*ramp(h,342,306))
    pigment = mix(pigment,stub,ramp(d,365,397)*ramp(h,140,240))
    pigment = mix(pigment,np.array(p.skin),ramp(h,298,334)*ramp(d,321,352))
    # Keep the front drawing through the pupils, arc to the lateral portrait
    # across the cheek. Use front lids and lips on every changing frame.
    fy = np.interp(h,[75,142,238,286,316,342,470],[198,267,367,420,455,479,631])
    fx = 203+x/.89
    lateral = abs(U0-512)/336
    blend = ramp(lateral,.58,.96)
    tuft = np.array(p.sheet.crop((0,90,384,340)),float)
    valid = copper(*tuft.transpose(2,0,1))
    # Bleed the painted ends into the hidden sides of each curl.
    mask = Image.fromarray(np.uint8(valid)*255)
    cut = Image.fromarray(np.uint8(tuft*valid[...,None]))
    bleed = np.array(cut.filter(ImageFilter.GaussianBlur(6)),float)
    amount = np.array(mask.filter(ImageFilter.GaussianBlur(6)),float)
    extended = (bleed*255+np.array([134,48,17])*16)/(amount[...,None]+16)
    tuft = mix(extended,tuft,np.array(mask.filter(ImageFilter.GaussianBlur(1)))/255)
    for i,atlas in enumerate(p.atlas):
        cell = np.array(p.sheet.crop((384*i,0,384*(i+1),768)),float)
        # Keep the moustache below the nostrils even as the mouth opens.
        shift = [0,6,13,0][i]*ramp(h,250,283)*ramp(h,355,295)
        front = pick(cell,fy-shift,fx)
        front = mix(front,pick(clean,h,d),ramp(h,370,410)*ramp(1.7*front[...,2]-front[...,0],-30,0))
        photo = pigment.copy()
        # Leave one continuous brow, scar and lash per eye. Extend the
        # cheek midtone across the old lateral brow and scar.
        bare = pick(side,h,np.maximum(d,220+4*np.sin(h*.08)))
        eye = ramp(h,145,163)*ramp(h,295,264)
        photo = mix(photo,bare,eye*ramp(d,230,214))
        weight = blend.copy()
        weight = weight+(ramp(lateral,.79,.93)-weight)*eye
        weight += (ramp(lateral,.54,.77)-weight)*ramp(h,205,185)
        if i:
            weight *= 1-ramp(h,265,290)*ramp(h,379,352)*ramp(lateral,.92,.57)
        rgb = mix(front,photo,weight)
        # Compensate for filtering over the narrow eyelids and whiskers.
        rgb = (rgb-90)*1.06+90
        atlas.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))),(0,24))
        atlas.paste(Image.fromarray(np.uint8(clean[:461,60:520])),(0,560))
        atlas.paste(Image.fromarray(np.uint8(tuft)),(480,560))
    # External ears, including the rolled edge of the helix.
    def side_uv(q):
        return np.stack((q[...,2]-60,560+q[...,1]),-1)/1024
    for s in (-1,1):
        angle = np.arange(16)*np.pi/8
        ear = []
        for yy,c,r,b,e in [(226,102,4,300,319),(230,104,9,290,324),
                            (240,110,15,279,330),(253,112,17,274,332),
                            (265,111,17,272,330),(281,108,16,273,323),
                            (296,103,11,275,307),(304,100,7,280,296),(307,99,2,285,292)]:
            xx = s*c+r*np.sin(angle)
            xx -= s*10*np.maximum(s*np.sin(angle),0)**6*np.exp(-((yy-265)/17)**2)
            ear.append(np.stack((xx,0*xx+yy,(b+e)/2-(e-b)/2*np.cos(angle)),-1))
        # Close the rim at each pole.
        ear = np.array(ear)
        ear = np.concatenate((np.broadcast_to(ear[0].mean(0),(1,16,3)),ear,
                              np.broadcast_to(ear[-1].mean(0),(1,16,3))))
        q = grid_tris(ear,True,True)
        q = q[np.linalg.norm(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]),axis=1)>1e-7]
        p.add('ear',p.world(q),side_uv(q))
    # Crown base. The side painting continues over the rear turnover.
    def lock(path,width,thick,front=False,steps=11):
        t = np.linspace(0,1,steps)
        env = np.interp(t,[0,.23,.47,.74,1],[.32,.86,1,.69,.01])
        curve = spline(np.array(path,float),t)
        mesh,_ = sweep(p.world(curve),round_profile(8),
                       (0,0,1) if front else (1,0,0),
                       scale=env[:,None]*p.scale*[width,thick],crease=90)
        q = (mesh-p.origin)/[p.scale,-p.scale,-p.scale]+[0,p.sy,p.zero]
        tex = side_uv(q)
        if front:
            tex = np.stack((683+q[...,0]/.89,837+(q[...,1]-238)/.89),-1)/1024
        p.add('lock',mesh,tex)
    # A domed base under the swept locks.
    rings = []
    theta = np.linspace(0,2*np.pi,33)
    for yy,ww,b,e in [(43,.1,277,278),(61,56,214,357),(82,95,179,393),
                       (110,116,159,417),(132,118,167,430),(145,110,176,433),
                       (154,100,234,432),(173,88,291,431),(196,65,346,426),
                       (222,36,379,417),(248,.1,402,403)]:
        rings.append(np.stack((ww*np.sin(theta),0*theta+yy,(b+e)/2-(e-b)/2*np.cos(theta)),-1))
    q = grid_tris(np.array(rings),True)
    # Unroll the dome to transition to the rear drawing around each side.
    back = np.array(Image.open(HERE/'drawn/back_bram.png').convert('RGB'),float)
    back = np.where(copper(*back.transpose(2,0,1))[...,None],back,[104,39,18])
    Y,X = np.mgrid[818:1024,470:1024]
    row = np.clip((Y-824)/19,0,10)
    col = np.clip((X-475)/17,0,32)
    xx,yy,dd = pick(np.array(rings),row,col).transpose(2,0,1)
    behind = pick(back,5+.47*yy,80-.457*xx)
    rgb = mix(pick(clean,yy,dd),behind,ramp(-np.cos(col*np.pi/16),-.08,.51))
    for atlas in p.atlas:
        atlas.paste(Image.fromarray(rgb.astype('uint8')),(470,818))

    uv = np.stack(np.meshgrid(475+17*np.arange(33),824+19*np.arange(11)),-1)
    p.add('crown',p.world(q),grid_tris(uv,True)/1024)
    # The high arcs share a hairline. The long lateral sweep
    # turns inward before it reaches the tip seen above the nape.
    lock([(-3,145,173),(-37,111,166),(-47,70,185),(-24,43,223),
          (16,31,267),(50,21,303),(74,24,323)],25,25,True,19)
    lock([(0,146,177),(14,94,183),(45,66,225),(87,60,272),
          (117,60,311),(131,76,334)],28,31,True,17)
    lock([(0,142,179),(51,114,194),(98,108,241),(118,116,275),
          (131,154,314)],24,23,True,15)
    lock([(-5,142,174),(-58,125,183),(-85,94,196),(-81,60,219)],20,22,True,13)
    lock([(-32,133,181),(-90,141,211),(-125,129,245),(-132,103,284)],19,20,True,13)
    lock([(22,119,191),(44,74,233),(52,58,300),(44,56,355),(33,34,379)],19,24,False,17)
    for s in (-1,1):
        lock([(s*51,129,188),(s*91,103,246),(s*107,109,335),
              (s*86,127,405),(s*64,132,440),(s*50,117,458)],24,29,False,17)
        lock([(s*86,248,249),(s*104,294,246),(s*116,325,266),(s*132,352,298)],16,12)
        lock([(s*92,284,209),(s*114,323,221),(s*126,354,245),(s*131,380,257)],19,14)

        lock([(s*46,346,157),(s*55,362,127),(s*54,381,101),(s*47,409,83)],9,9)
    p.finish()
