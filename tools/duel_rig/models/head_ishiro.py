"""Ishiro. Survey coordinates are lateral, down, back on a 900 px portrait."""
from pathlib import Path

import numpy as np
from PIL import Image

from face_drawn import pick
from kit import corner_normals, frames, sheet, grid_tris, smoothstep, spline, unit
from parts_profile import Profile


def build_head(F, H):
    scale = H.s * .103 / 197
    origin = H.place((0, .879, 0))
    origin[2] = 0
    reg = [(0, 0), (899, 430)]
    p = Profile(F.M, 'ishiro', (211, 402, 1.33), (443, 425), origin,
                scale, (255, 165, 106), (231, 217, 220), (reg, reg))
    source = Path(__file__).parent / 'drawn/profile_ishiro.png'
    side = np.asarray(Image.open(source).convert('RGB').resize((900, 900)), float)
    # Width in front sheet pixels. Depth stations at bridge, nose wing,
    # inside lid, pupil, outer lash, temple, ear and back of skull.
    rows = [
        (225, 36, 311,314,318,326,345,366,399,480),
        (272, 86, 264,265,269,278,304,333,379,523),
        (311, 97, 248,249,252,261,280,311,364,543),
        (336,102, 237,238,241,250,271,303,366,550),
        (365,105, 225,226,230,242,269,302,369,552),
        (384,106, 220,221,226,240,269,304,370,552),
        (401,106, 213,214,218,228,264,303,370,550),
        (419,105, 211,216,225,242,278,302,370,547),
        (429,104, 214,228,241,258,292,311,370,543),
        (443,103, 224,233,241,258,292,315,370,536),
        (449,102, 226,233,241,258,292,314,370,532),
        (460,101, 218,231,241,258,292,310,370,525),
        (478,100, 206,227,234,249,275,309,370,515),
        (492, 98, 197,221,233,250,281,319,371,506),
        (502, 96, 191,216,232,252,291,330,373,498),
        (509, 94, 192,216,232,255,296,334,374,493),
        (515, 93, 198,221,233,254,298,334,374,487),
        (521, 92, 211,227,236,252,295,331,373,481),
        (527, 91, 222,227,235,250,291,329,373,475),
        (539, 89, 218,222,231,252,289,327,373,463),
        (550, 87, 214,220,233,258,291,327,372,447),
        (558, 86, 217,222,236,262,294,328,370,430),
        (562, 85, 218,223,237,263,295,329,368,419),
        (568, 83, 214,219,233,258,292,327,365,402),
        (577, 80, 214,218,231,253,290,328,355,376),
        (587, 74, 220,222,231,249,284,313,336,352),
        (599, 65, 220,222,228,243,270,294,313,330),
        (616, 49, 217,218,222,234,253,270,284,306),
        (626, 39, 218,219,222,229,244,256,267,293),
        (635, 28, 225,226,229,234,243,251,259,275),
        (640, 17, 239,240,241,243,247,251,256,264),
        (641,  1, 251,251,251,251,251,252,252,253)]
    y, w, *depth = np.array(rows, float).T
    f = np.array([0,.055,.11,.17,.23,.32,.41,.50,.60,.70,.81,.89,.95,.985,1])
    d = np.array([np.interp(f, [0,.11,.23,.5,.81,.95,1], r[:-1]) for r in zip(*depth)])
    d[:,1:-1] = .66*d[:,1:-1]+.17*(d[:,:-2]+d[:,2:])
    x = w[:,None]*f
    d -= 5*np.exp(-((y[:,None]-509)/9)**2-((x-17)/5)**2)
    # A shallow plane across the iris turns steeply at the outer canthus.
    # The separate superciliary ridge carries the long outer brow.
    for j,h in enumerate(y):
        if 365 <= h <= 478:
            eye = np.interp(x[j], [0,11,24,34,43,55,63,74,85,99,105],
                            [d[j,0],235,246,251,254,259,263,279,301,337,370])
            brow = np.interp(x[j],[0,12,25,46,69,86,100,106],
                             [d[j,0],d[j,0]+5,231,257,284,309,332,370])
            k = np.interp(h,[365,384,419,429,460,478],[0,.8,1,1,.92,0])
            t = np.interp(h,[419,429],[0,1])
            d[j] += k*((1-t)*brow+t*eye-d[j])
    a = np.arange(1,7)*np.pi/12
    x = np.c_[x,w[:,None]*np.cos(a)]
    d = np.c_[d,d[:, -1:]+(depth[-1][:,None]-d[:, -1:])*np.sin(a)]
    x = np.c_[-x[:, :0:-1], x]
    d = np.c_[d[:, :0:-1], d]
    Y = np.broadcast_to(y[:,None], x.shape)
    G = np.stack([1.33*x,Y,d], -1)
    uv = np.stack([np.broadcast_to(480+22*np.arange(-20,21), x.shape), (Y-180)*1.65], -1)
    p.add('head', grid_tris(p.world(G), True), grid_tris(uv, True)/1024)
    # Tuck the throat under the jaw and flare towards the collar.
    a = np.arange(24)*np.pi/12
    neck = np.array([np.stack([rx*np.sin(a),h+0*a,mid-rz*np.cos(a)],-1)
                     for h,rx,mid,rz in [(470,74,394,81),(545,78,392,91),
                                         (610,80,396,92),(672,88,406,89),
                                         (731,91,415,92)]])
    q = grid_tris(p.world(neck),True,True)
    throat = .68+.22*smoothstep(.767,.844,q[...,1])
    F.add('neck','neck','Skin',q,corner_normals(q),np.full((*q.shape[:2],2),.004),
          np.repeat(throat[...,None],3,-1),ao=.6)

    # Rasterise in section coordinates. This gives the temple its own
    # texels even where the frontal projection folds back behind the ear.
    v,u = np.mgrid[:800,:960]
    sy = v/1.65+180
    row = np.interp(sy,y,np.arange(len(y)))
    col = (u-480)/22+20
    fx,_,sd = pick(G,row,col).transpose(2,0,1)
    fx /= 1.33
    fy = np.interp(sy, [280,312,350,375,413,440,460,520,560,587,641],
                        [261,294,326,351,386,402,418,461,490,516,560])
    edge = np.interp(fy,[287,300,324,350,380,401,420,450,470,488,510,540,560],
                         [0,57,78,91,100,99,96,94,90,82,72,45,20])
    blend = smoothstep(0,9,edge-abs(fx))*smoothstep(15,12,abs(col-20))
    skin = np.array(p.skin)*(1-.25*smoothstep(525,638,sy))[...,None]
    cheek = pick(side,sy,sd)
    weight = (smoothstep(270,319,sd)*smoothstep(376,351,sd)*
              smoothstep(449,472,sy)*smoothstep(584,554,sy))
    weight *= smoothstep(20,55,cheek[...,0]-cheek[...,2])
    for i, tile in enumerate(p.atlas):
        src = np.asarray(p.sheet.crop((i*384,0,(i+1)*384,768)),float)
        # Register the raised nose to the rigid whisker roots on the cry tile.
        sample_y = fy
        if i == 2:
            sample_y = fy-11*smoothstep(427,458,fy)*smoothstep(486,464,fy)*smoothstep(43,20,abs(fx))
        paint = pick(src,sample_y,fx+211)
        # Keep the eyebrow, scar and eyes. Clear the painted sideburn
        # and the parts of the whiskers that continue off the jaw.
        mask = blend.copy()
        mask *= 1-smoothstep(53,65,abs(fx))*smoothstep(461,489,fy)
        mask *= 1-smoothstep(45,52,abs(fx))*smoothstep(465,480,fy)*smoothstep(65,22,paint[...,0]-paint[...,2])
        mask *= 1-smoothstep(57,74,abs(fx))*smoothstep(491,523,fy)
        mask *= smoothstep(300,316,fy)
        mask *= 1-smoothstep(35,57,abs(fx))*smoothstep(459,475,fy)*smoothstep(534,509,fy)
        mask *= 1-smoothstep(16,32,abs(fx))*smoothstep(455,464,fy)*smoothstep(497,476,fy)
        # Remove silver underpainting where the sculpted pair takes over.
        mask *= 1-smoothstep(452,459,fy)*smoothstep(483,470,fy)*smoothstep(73,28,paint[...,0]-paint[...,2])
        pix = skin+(paint-skin)*mask[...,None]
        pix += (cheek-pix)*weight[...,None]
        tile.paste(Image.fromarray(np.uint8(pix)))
        tile.paste(p.skin,(0,0,24,24))
        tile.paste(Image.fromarray(np.uint8(side[430:570,340:470])),(20,830))
    p.finish()

    for s in (-1,1):
        ear = [(454,141,5,397,421),(460,145,12,386,434),(470,150,18,377,442),
               (486,152,22,369,447),(503,150,22,365,444),(523,145,21,364,434),
               (540,137,18,368,417),(551,131,10,375,400),(554,128,3,382,390)]
        a = np.arange(18)*np.pi/9
        rings = []
        for h,c,r,b,e in ear:
            recess = 14*np.exp(-((h-502)/24)**2)*np.maximum(0,s*np.sin(a))**5
            rings.append(np.stack([s*(c-recess)+r*np.sin(a),0*a+h,(b+e-(e-b)*np.cos(a))/2],-1))
        rings.insert(0,np.full_like(rings[0],[141*s,453,409]))
        rings.append(np.full_like(rings[0],[128*s,555,386]))
        q = grid_tris(np.array(rings),True,True)
        p.add('ear',p.world(q),np.stack([q[...,2]-320,q[...,1]+400],-1)/1024)

    # Continuous silver ground. The strip follows the section across
    # each sweep so its edges darken towards the neighbouring lock.
    v,u = np.mgrid[:256,:256]/255
    light = 1-.53*(2*u-1)**4+.036*np.sin(np.pi*v)-.07*v**6
    Image.fromarray(np.uint8(light[...,None]*[235,220,222])).save(F.picture('ishiro_hair.png'))

    def silver(name, q, tone=1, uv=None):
        if uv is None:
            uv = np.full((*q.shape[:2],2),.5)
        p.add(name,p.world(q),uv,'Hair',tone,crease=130)

    def lock(name, path, normal, tone=1, steps=14, sides=10):
        # Each station gives centre, transverse radius, outward radius.
        t = np.linspace(0,1,steps)
        stations = spline(path,t)
        c = stations[:,:3]
        radii = np.maximum(.2,stations[:,3:])
        _, n, b = frames(c, normal)
        a = np.arange(sides)*2*np.pi/sides
        strip = radii[:, :1]*np.cos(a)
        relief = radii[:, 1:]*np.sin(a)
        surface = c[:, None]+b[:, None]*strip[..., None]+n[:, None]*relief[..., None]
        # Collapse the first and last rings to close the root and the point.
        surface = np.concatenate([np.broadcast_to(c[:1], (1,sides,3)), surface,
                                  np.broadcast_to(c[-1:], (1,sides,3))])
        uv = np.stack(np.meshgrid(.5+.46*np.cos(a), .03+.94*t), -1)
        uv = np.pad(uv, ((1,1),(0,0),(0,0)), mode='edge')
        uv[[0,-1],:,0] = .5
        silver(name, grid_tris(surface, True, True), tone, grid_tris(uv, True, True))

    # Cap recedes behind each ear and narrows into the nape.
    crown = [(190,35,340,439),(211,94,287,487),(248,143,262,538),
             (282,167,250,562),(302,174,254,574),(315,181,290,579),
             (343,188,328,590),(382,192,358,598),(423,185,372,596),
             (459,174,389,588),(495,158,400,568),(530,137,405,536),
             (556,113,410,501),(576,87,417,498),(599,65,425,497),(612,38,446,497)]
    a = np.arange(36)*np.pi/18
    rings = [np.stack([r*np.sin(a),h+0*a,(b+e-(e-b)*np.cos(a))/2],-1)
             for h,r,b,e in crown]
    rings.insert(0,np.full_like(rings[0],[0,186,390]))
    rings.append(np.full_like(rings[0],[0,614,469]))
    silver('crown',grid_tris(np.array(rings),True,True),.83)
    lock('widow_peak',[(0,221,482,48,31),(0,217,376,81,38),
                       (0,248,279,75,36),(0,301,241,44,21),(0,338,237,1,1)],
         (0,-1,-1),steps=18,sides=14)
    for s in (-1,1):
        def strand(name, path, normal=(1,0,0), **kw):
            lock(name,[(s*x,*r) for x,*r in path],(s*normal[0],*normal[1:]),**kw)

        strand('ridge',[(26,313,266,3,3),(66,268,278,22,24),
                        (113,233,344,33,30),(167,230,425,30,31),
                        (166,254,491,23,24),(74,259,537,2,2)],(1,-1,0),steps=21,sides=14)
        strand('part',[(29,309,260,3,3),(92,287,304,24,23),
                       (157,281,377,41,46),(167,298,463,58,56),
                       (124,301,525,51,47),(56,272,535,22,21),
                       (8,238,526,3,4)],(1,-.6,-.25),steps=22,sides=16)
        strand('temple',[(87,309,315,2,2),(130,329,344,23,25),
                         (178,368,401,47,48),(173,414,492,46,48),
                         (126,425,568,28,25),(77,412,606,1,1)],steps=19,sides=14)
        strand('sweep',[(105,362,345,5,5),(129,407,384,26,26),
                        (143,469,480,48,54),(123,465,546,46,35),
                        (67,410,575,24,23),(17,329,557,4,6)],tone=.86,steps=16,sides=14)
        strand('sideburn',[(119,357,343,8,9),(135,402,362,23,19),
                           (144,451,372,19,14),(139,488,363,12,11),
                           (128,523,350,.4,.4)],(1,0,-.35),steps=13)
        strand('flick',[(140,441,411,8,7),(157,432,389,14,12),
                        (149,406,352,12,10),(134,369,320,.4,.4)],steps=10)
        strand('nape',[(26,605,464,2,2),(84,552,473,34,26),
                       (112,509,502,43,33),(99,467,543,37,26),
                       (48,398,568,8,10)],tone=.72,steps=12)
        # The farther whisker curves forward, showing both points in profile.
        delta = 0 if s==1 else -46
        strand('whisker',[(-3,532,224,13,12),(22,535,227+delta*.14,17,15),
                           (57,550,249+delta*.52,18,17),(86,596,269+delta,18,16),
                           (96,661,257+delta,17,16),(94,741,226+delta,13,13),
                           (76,822,212+delta*.72,.4,.4)],(.3,0,-1),steps=24,sides=12)

    # Offset rounded rolls along the diagonal of the tie.
    axis = unit(np.array([0,-.69,.724]))
    base = np.array([0,216,510])
    a = np.arange(36)*np.pi/18
    o = np.stack([np.sin(a),.724*np.cos(a),.69*np.cos(a)],-1)
    rings, shade = [], []
    # Stacked rolls with curved boundaries across the side of the knot.
    for theta in np.linspace(-np.pi/2,np.pi/2,30):
        arc = theta+.55*np.cos(theta)*np.sin(a)**2+.37*np.cos(theta)*np.cos(a)+.23*np.sin(a)*np.cos(theta)
        groove = (.5+.5*np.cos(8*arc-.6))**3
        radius = 1-.046*groove*np.cos(theta)
        x = 155*np.cos(theta)*np.sin(a)
        h = 129*np.sin(theta)+4*np.cos(theta)*np.cos(a)
        d = -128*np.cos(theta)*np.cos(a)
        roll = [0,150,602]+radius[:,None]*np.stack([x,h,d],-1)
        # Flatten the underside against the slanted top of the binding.
        z = (roll-base) @ axis
        roll += axis*np.logaddexp(0,(30-z[:,None])/9)*9
        rings.append(roll)
        shade.append(1-.44*groove)
    silver('bun',grid_tris(np.array(rings),True,True),
           grid_tris(np.repeat(np.array(shade)[...,None],3,-1),True,True))
    band = np.array([base+axis*z+o[::2]*r*(1+.42*np.maximum(0,np.cos(a[::2,None]))**2) for z,r in
                     [(-31,75),(-29,83),(-24,86),(26,86),(32,82),(36,73),
                      (32,44),(-30,44)]])
    p.add('binding',p.world(grid_tris(band,True,True,True)),mat='Sash',tint=2.15,crease=48)

    for s in (-1,1):
        path = ([(11,252,565,12),(29,344,598,27),(43,477,611,32),
                 (47,541,635,30),
                 (50,604,676,30),(54,669,688,36)] if s==1 else
                [(12,251,562,14),(32,316,618,27),(47,397,675,30),
                 (53,473,705,29),(58,538,719,26)])
        t = np.linspace(0,1,13)
        x,h,d,r = spline(path,t).T
        q = np.linspace(-1,1,5)[:,None]
        G = np.stack([s*(x+q*r*1.04),h+s*q*32*t**4,
                      d+q*r*.86+5*(1-q*q)],-1).transpose(1,0,2)
        cloth, normals = sheet(p.world(G),.0045,crease=60,center=(0,.9,0))
        F.add('ribbon','dyn:ribbon0','Sash',cloth,normals,
              col=np.full_like(cloth,1.52),ao=.46)
