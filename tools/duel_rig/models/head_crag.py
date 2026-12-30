"""Crag. Stations in the 750 px side study, measured down and back."""
import numpy as np
from PIL import Image
from kit import corner_normals, grid_tris, spline, sweep, frames, round_profile
from parts_profile import Profile, pick


def build_head(F, H):
    first_part = len(F.M.parts)
    skin = (236, 137, 86)
    brown = (39, 23, 21)
    reg = [(0, 0), (750, 430)]
    p = Profile(F.M, 'crag', (200, 420, 1.29), (400, 442),
                H.origin + [0, .088, 0], .000426, skin, brown, (reg, reg))
    # Frontal sections from ridge through wing, pupil, outer eye and sideburn.
    # The lower sections include the body of the beard.
    rows = [
        (210, 52, 276, 278, 290, 322, 355, 420),
        (246, 107, 213, 218, 233, 269, 341, 477),
        (266, 119, 201, 203, 219, 259, 334, 492),
        (293, 128, 190, 191, 207, 246, 330, 502),
        (320, 135, 176, 180, 198, 239, 326, 508),
        (342, 139, 166, 170, 189, 231, 324, 510),
        (356, 141, 154, 158, 182, 229, 324, 510),
        (370, 142, 147, 151, 174, 224, 326, 509),
        (382, 143, 145, 148, 165, 227, 329, 506),
        (389, 143, 146, 160, 181, 236, 330, 503),
        (395, 143, 152, 179, 196, 244, 332, 500),
        (402, 144, 162, 178, 196, 245, 332, 496),
        (411, 145, 156, 184, 197, 239, 332, 493),
        (420, 146, 149, 179, 192, 235, 333, 490),
        (435, 145, 139, 179, 190, 236, 334, 487),
        (449, 143, 130, 179, 192, 237, 334, 482),
        (459, 142, 124, 180, 195, 238, 334, 477),
        (467, 142, 126, 179, 196, 240, 332, 470),
        (475, 141, 136, 166, 192, 242, 331, 464),
        (480, 141, 146, 154, 189, 242, 330, 454),
        (491, 142, 138, 146, 183, 239, 329, 445),
        (503, 144, 134, 144, 182, 235, 327, 430),
        (510, 144, 138, 147, 185, 235, 325, 420),
        (514, 145, 145, 152, 190, 235, 323, 412),
        (522, 146, 137, 147, 186, 233, 320, 400),
        (531, 148, 136, 145, 185, 230, 315, 388),
        (542, 149, 140, 148, 181, 224, 306, 374),
        (560, 152, 133, 141, 175, 216, 294, 354),
        (579, 149, 123, 133, 160, 203, 276, 326),
        (600, 128, 114, 122, 147, 192, 250, 297),
        (618, 111, 110, 117, 138, 177, 225, 268),
        (637, 85, 118, 120, 143, 167, 190, 235),
        (651, 55, 130, 132, 141, 160, 178, 207),
        (658, 14, 141, 142, 146, 150, 155, 166)]
    y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
    f = np.array([0,.07,.14,.21,.28,.36,.45,.54,.64,.74,.82,.89,.95,.986,1])
    x = w*f
    d = np.where(f<.46, b+(m-b)*(f/.46)**1.45,
                 np.where(f<.82,m+(o-m)*(f-.46)/.36,
                          o+(t-o)*((f-.82)/.18)**2))
    radius = np.interp(y,[300,400,445,462,480,510],[65,19,21,26,16,29])
    d += (r-b)*np.exp(-(x/radius)**2)
    d -= 19*np.exp(-((x-30)/12)**2-((y-461)/12)**2)
    d[:,1:-1] = .75*d[:,1:-1]+.125*(d[:,:-2]+d[:,2:])
    a = np.arange(1,7)*np.pi/12
    X = np.column_stack((x,w*np.cos(a)))
    D = np.column_stack((d,t+(h-t)*np.sin(a)))
    U = np.column_stack((x,w+50*a))
    def mirror(z, sign=1):
        return np.column_stack((sign*z[:,1:][:,::-1],z))
    G = np.stack([mirror(X,-1),mirror(X)*0+y,mirror(D)],-1)
    uv = np.stack([256+mirror(U,-1),G[...,1]],-1)
    p.add('head',grid_tris(p.world(G),True),grid_tris(uv,True)/1024)
    # Tuck the top of the neck under the occiput at full forward pitch.
    theta = np.arange(16)*np.pi/8
    neck = np.array([H.origin+np.stack([rx*np.sin(theta),theta*0+y0,rz*np.cos(theta)+z],-1)
                     for y0,rx,rz,z in [(.061,.047,.038,.014),(.023,.056,.048,.006),
                                        (-.02,.063,.055,0),(-.076,.068,.059,0)]])
    neck = grid_tris(neck,True,wrap_u=True)
    F.add('neck','neck','Skin',neck,corner_normals(neck),np.full((*neck.shape[:2],2),.004),ao=.5)

    # Map the four mouths and brows continuously around the cheek.
    Y,X = np.mgrid[180:690,:512]
    u = X-256
    fy = np.interp(Y,[210,258,294,350,400,476,511,539,660],
                       [267,313,334,375,420,480,509,531,635])
    fx = 200+u/1.29
    edge = np.interp(fy,[285,314,332,376,421,465,506,560,600,630,638],
                        [42,65,79,94,102,100,96,122,95,48,5])
    fade = np.clip((edge-abs(fx-200))/9,0,1)
    # Find the depth of each texel on the facial sections for lateral paint.
    station = np.array([np.interp(Y[:,0],y[:,0],col) for col in d.T]).T
    frac = abs(u)/np.interp(Y,y[:,0],w[:,0])
    depth = np.array([np.interp(row,f,ds) for row,ds in zip(frac,station)])

    cut = np.interp(Y,[250,284,315,338,373,390,431,438,472,487,499,518,544],
                         [220,273,312,284,308,318,307,295,296,291,287,252,219])
    # Broaden the transition where the temple turns away from the camera.
    dark = np.clip((depth-cut+8)/16,0,1)
    dark = np.maximum(dark,np.clip((fy-504)/3,0,1))
    ground = [237,143,90]+(np.subtract(brown,[237,143,90]))*dark[...,None]
    ground = np.where((Y>544)[...,None],brown,ground)
    fade *= np.clip((cut-depth+12)/19,0,1)
    # Allow eyebrow tips to run out to the temple.
    fade = np.maximum(fade,np.clip((395-Y)/8,0,1)*np.clip((Y-341)/10,0,1)*np.clip((106-abs(fx-200))/3,0,1))
    ear = p.side.crop((326,370,455,520))
    for i,atlas in enumerate(p.atlas):
        src = np.asarray(p.sheet.crop((384*i,0,384*i+384,768)),float)
        # Pull the outer ends of the brow around the temple. The stripe
        # travels with the eyebrow so its borders remain continuous.
        rise = np.clip((395-Y)/47,0,1)*np.clip((Y-278)/35,0,1)
        stretch = np.clip((abs(u)-25)/60,0,1)*rise
        sample = fx-np.sign(u)*stretch*8
        color = pick(src,fy+stretch*4,sample)
        # Keep the inner eye in front registration and carry the iris
        # toward the bridge as the lid turns into profile.
        if i == 0:
            lid = np.clip((23-abs(Y-401))/9,0,1)*np.clip((abs(u)-20)/20,0,1)*np.clip((105-abs(u))/25,0,1)
            eye = pick(src,fy+(Y-401)*.13-1,sample+np.sign(u)*2.5)
            eye = np.clip((eye-88)*1.15+89,0,255)
            color += (eye-color)*lid[...,None]
        # Stop before the painted sideburn on the front sheet.
        limit = np.interp(fy,[340,363,383,398,418,474,489,510],[84,90,96,97,98,96,95,99])
        alpha = np.clip((limit-abs(sample-200))/4,0,1)
        color += (ground-color)*(1-alpha[...,None])
        # Do not roll the grey backdrop around the underside of the jaw.
        backdrop = (fy>563)&(color[...,0]-color[...,2]<10)
        color[backdrop] = brown
        rgb = ground+(color-ground)*fade[...,None]
        if i == 0:
            # Continue the brow wedge over the outer turn of the skull.
            reach = np.clip((depth-201)/20,0,1)*np.clip((abs(u)-74)/30,0,1)
            top = 334+.36*(249-depth)
            bottom = 369+.22*(270-depth)
            tip = 246+.96*(Y-344)
            wedge = np.minimum.reduce([Y-top,bottom-Y,tip-depth])
            wedge = np.maximum(wedge,np.minimum.reduce([Y-top,349-Y,249-.28*(Y-334)-depth]))
            mask = np.clip((wedge+1)/2,0,1)*reach
            bristles = (.78+.14*np.sin(.85*Y+.29*depth)+.12*np.cos(.33*Y+.12*depth))
            rgb += (bristles[...,None]*brown-rgb)*mask[...,None]
        atlas.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))),(0,180))
        atlas.paste(ear,(520,20))
        # Longitudinal brush strokes, repeated around each lock.
        v,j = np.mgrid[:360,:384]
        v,j = v/360,j/384*2*np.pi
        J = j+.08*np.sin(6*v+j*2)
        light = (.67+.39*np.sin(v*3.5)+.14*np.sin(v*8)
                 +.23*np.cos(2*J)+.055*np.cos(9*J+2*v)
                 +.055*np.sin(17*J)+.045*np.sin(28*J+5*v)
                 +.028*np.sin(47*J-6*v))
        light += .12*np.cos(5*J+v*3)+.07*np.cos(12*J-v*4)
        strokes = np.maximum(light,.24)[...,None]*[60,36,33]
        atlas.paste(Image.fromarray(strokes.astype('uint8')),(580,230))
        atlas.paste(brown,(40,730,160,850))
        atlas.paste((217,115,54),(200,730,320,850))

    for sign in (-1,1):
        rings = []
        for yy,c,r0,lo,hi in [(389,151,5,388,409),(396,155,15,373,424),
                              (411,158,22,358,434),(430,159,26,347,438),
                              (450,157,26,343,433),(476,155,22,344,415),
                              (496,150,15,350,391),(504,146,5,361,377)]:
            a = np.arange(14)*np.pi/7
            xx = sign*(c+5)+r0*1.26*np.sin(a)
            xx -= sign*12*np.maximum(0,sign*np.sin(a))**5*np.exp(-((yy-447)/26)**2)
            rings.append(np.stack([xx,a*0+yy,(lo+hi)/2-(hi-lo)/2*np.cos(a)],-1))
        q = grid_tris(np.array(rings),True,wrap_u=True)
        ear_uv = (q[...,[2,1]]+[194,-350])/1024
        q[...,2] -= 9
        q[...,0] += sign*(q[...,2]-380)*.32
        p.add('ear',p.world(q),ear_uv)

    p.volume('scalp',[(196,-20,20,308,346),(209,-77,77,273,402),
              (225,-110,110,242,459),(249,-129,129,216,496),
              (280,-145,145,203,520,12),(318,-155,155,210,538,87),
              (360,-154,154,236,549,151),(406,-145,145,282,552,137),
              (459,-138,138,318,549,126),(492,-119,119,370,533,77),
              (519,-93,93,421,513,36),(534,-56,56,461,498)],26,mode=(100,790))

    def lock(path, normal, steps=7, sides=7, tint=1):
        # Width and lift are measured independently at each bend.
        t = np.linspace(0,1,steps)
        q = spline(path,t)
        c = p.world(q[:,:3])
        _,n,b = frames(c,normal)
        a = np.linspace(0,2*np.pi,sides+1)
        rad = np.maximum(q[:,3:],.6)*p.scale
        rings = (c[:,None]+b[:,None]*(rad[:,0,None]*np.cos(a))[...,None]
                 +n[:,None]*(rad[:,1,None]*np.sin(a))[...,None])
        uv = np.stack(np.meshgrid(582+a*380/(2*np.pi),233+t*354),-1)
        tri = grid_tris(rings)
        ref = grid_tris(np.broadcast_to(c[:,None],rings.shape))
        if (np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])*(tri-ref).mean(1)).sum()<0:
            rings,uv = rings[:,::-1],uv[:,::-1]
        p.add('lock',grid_tris(rings),grid_tris(uv)/1024,tint=tint)

    # Temple fans and nape. Tips curl away from the ear.
    for s in (-1,1):
        def pair(path, normal=(1,0,0), **kw):
            lock([(s*x,*rest) for x,*rest in path],np.multiply(normal,[s,1,1]),**kw)
        pair([(79,257,250,2,2),(116,245,302,28,19),(127,237,355,24,16),
              (90,222,414,6,5)],(.65,1,0))
        pair([(95,266,267,3,3),(128,270,294,29,24),(149,268,345,28,25),(151,263,405,1,1)],(.85,.48,.15))
        pair([(107,283,288,1,1),(149,257,365,34,33),(140,263,451,33,32),(99,289,544,1,1)])
        pair([(109,283,288,1,1),(159,302,360,33,33),(152,312,437,27,28),(128,323,499,1,1)])
        pair([(122,301,369,16,16),(152,310,463,37,33),(165,347,538,28,25),(199,340,589,1,1)])
        pair([(131,338,284,2,2),(156,356,355,34,24),(160,378,431,36,30),(147,422,520,1,1)])
        pair([(127,331,377,17,20),(151,345,455,37,32),(161,388,546,35,30),(215,383,603,1,1)])
        pair([(117,375,412,18,17),(132,420,487,37,35),(152,470,548,34,30),(197,479,597,1,1)])
        pair([(115,417,403,10,12),(140,466,435,30,22),(135,500,461,23,20),(130,526,483,1,1)])
        pair([(107,420,424,15,15),(124,467,490,37,29),(143,509,532,28,23),(183,523,559,1,1)])
        pair([(126,360,342,7,7),(144,402,342,27,10),(145,440,326,22,10),(150,477,349,1,1)])
        pair([(19,223,401,20,15),(73,298,495,50,31),(102,388,526,49,36),(143,456,576,1,1)],(.5,0,-1))
        pair([(17,352,504,25,19),(60,426,544,49,32),(82,496,542,43,33),(114,545,558,1,1)],(.4,0,-1))
        pair([(25,411,507,22,14),(34,481,542,39,29),(46,555,521,1,1)],(0,0,-1))
        for x0,y0,d0 in [(14,277,210),(76,254,255)]:
            pair([(x0,y0,d0,3,2),(x0+43,239,d0+52,32,19),(x0+18,220,d0+118,36,21),
                  (x0*.46,211,416,23,17)],(0,1,1))
        # Sideburn, outer jaw, chin and swept beard.
        pair([(145,436,295,1,1),(149,485,318,29,11),(147,528,335,31,10),(143,556,363,1,1)])
        pair([(131,485,249,1,1),(144,531,259,33,13),(137,561,283,36,15),(120,590,325,1,1)])
        pair([(90,520,230,1,1),(107,569,232,37,26),(109,600,252,1,1)],(.8,0,.6))
        pair([(42,566,173,2,2),(56,596,149,38,28),(64,628,141,40,24),(71,646,130,2,2)],(.45,0,1))
    lock([(0,388,508,22,20),(0,454,553,48,31),(0,512,546,39,30),(0,556,522,1,1)],(0,0,-1))
    lock([(0,292,191,2,2),(0,230,217,43,24),(0,204,303,43,19),(0,202,407,31,15)],(0,1,1))
    lock([(0,218,434,16,15),(0,288,521,49,39),(0,364,562,44,34),(0,432,573,1,1)],(0,0,-1))
    lock([(0,536,146,14,8),(0,581,135,36,21),(0,628,112,46,14),(0,646,119,36,11),(0,668,124,2,2)],(0,0,1),steps=9)

    # Tilted leather binding and five swept points of the topknot.
    axis = np.array([0,.88,-.475])
    center = p.world((0,202,426))
    a = np.arange(20)*np.pi/10
    # Hair gathered through the centre of the binding.
    lock([(0,242,391,45,43),(0,202,426,60,57),(0,183,442,43,37),
          (-19,160,466,20,16)],(1,0,0),6,12,.8)
    for k in (-9,9):
        path = center + p.scale*(k*axis+np.stack([67*np.cos(a),-36*np.sin(a),-66*np.sin(a)],-1))
        tri,_ = sweep(path,round_profile(6)*p.scale*11,axis,closed=True)
        p.add('binding',tri,np.broadcast_to([.25,.78],tri.shape[:2]+(2,)))
    for path in [
        [(0,208,422,39,42),(10,133,407,32,43),(52,83,412,20,28),(39,38,440,1,1)],
        [(0,199,420,35,41),(-7,93,452,36,52),(-59,43,528,27,38),(-131,42,604,1,1)],
        [(-18,182,430,43,47),(-72,112,497,44,52),(-135,104,590,34,41),(-198,155,661,1,1)],
        [(-19,186,441,31,34),(-86,157,529,44,48),(-152,186,608,46,44),(-181,297,637,1,1)],
        [(18,195,431,23,24),(0,184,512,29,29),(-60,251,578,1,1)]]:
        lock(path,(1,0,0),12,10)
    # Keep the lower sideburns inside the fur when the head nods.
    for part in F.M.parts[first_part:]:
        if part['region'] == 'head':
            xyz = part['P']
            taper = np.clip((H.origin[1]+.045-xyz[...,1])/.027,0,1)
            xyz[...,0] *= 1-.06*taper*np.clip((abs(xyz[...,0])-.04)/.02,0,1)
    p.finish()
