"""Thorne, measured in the 430-square left profile. Coordinates are lateral, down, back."""
from pathlib import Path
import numpy as np
from PIL import Image
from parts_profile import Profile
from kit import frames, spline, grid_tris, corner_normals


def commander(F, H):
    here = Path(__file__).parent
    # The original portrait sheet is shared with the previous model.
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'commander_thorne', (213, 400, .85), (186, 220),
                H.place((0, .879, 0)), .00078, (246,161,109), (81,69,81),
                (identity, identity))
    p.origin[1] += .024
    # Full under the jaw, drawn back inside the standing collar at its rim.
    a = np.arange(16)*np.pi/8
    neck = np.array([p.origin + [0,y-p.origin[1],z] +
                     np.stack([rx*np.sin(a),a*0,rz*np.cos(a)],1)
                     for y,rx,rz,z in [(1.012,.049,.058,-.005),
                                        (.949,.058,.068,-.007),
                                        (.919,.060,.061,-.011),
                                        (.842,.058,.063,-.012)]])
    triangles = grid_tris(neck,True,wrap_u=True)
    F.M.add('neck','neck','Skin',triangles,corner_normals(triangles),
            np.full((*triangles.shape[:2],2),.004),ao=.5)
    p.face([
        (67,38,145,145,153,171,210,293),
        (99,74,121,122,130,150,205,318),
        (122,81,112,112,118,141,202,321),
        (145,82,99,101,109,132,201,320),
        (158,82,94,95,101,126,199,315),
        (166,82,89,89,95,123,195,310),
        (173,82,86,86,91,129,193,306),
        (179,82,86,87,94,137,193,302),
        (185,82,92,98,106,147,192,300),
        (194,83,89,102,108,143,191,295),
        (204,82,83,101,105,137,190,287),
        (211,82,75,94,103,135,190,279),
        (217,81,71,96,103,135,190,273),
        (224,80,71,96,102,135,190,266),
        (229,78,76,93,101,134,190,258),
        (234,77,85,91,101,134,190,252),
        (239,76,85,88,100,134,191,246),
        (245,75,82,84,99,135,192,239),
        (250,75,85,87,100,136,191,233),
        (254,75,83,85,99,136,190,228),
        (258,76,81,84,99,135,188,224),
        (267,77,83,85,102,134,186,219),
        (278,77,77,81,99,133,189,215),
        (288,75,72,76,93,130,180,202),
        (295,65,71,74,88,119,158,187),
        (302,49,73,76,86,109,142,165),
        (308,38,79,81,90,106,128,150),
        (312,32,89,91,99,111,123,137),
        (314,3,114,114,115,116,117,118)],
        [(306,0),(329,52),(355,79),(380,88),(408,86),(440,83),(469,89),
         (503,85),(530,60),(547,36),(552,0)],
        (221,17,10,7), [(170,13),(190,11),(218,19),(226,19),(235,14)], (250,34,1),
        exceptions=[[(134,307),(220,311),(170,335),(143,361)]])
    # Ear island has its own bleed, so the hair above the helix cannot repeat on the lobe.
    p.paint(lambda r,g,b: (b>g+2)&(r<b+24),
            lambda r,g,b: (r>g+18)&(g>b+6))
    p.ears([(189,84,4,226,239),(194,88,9,218,246),(205,91,13,209,251),
            (217,90,15,202,252),(231,88,14,201,247),(244,85,11,202,232),
            (250,82,6,207,221)], n=9)
    for atlas in p.atlas:
        # Keep the lower cheek and temple free of paint from the sideburns.
        rgb = np.array(atlas.crop((0,0,384,710)),float)
        y,x = np.mgrid[:710,:384]
        u = np.abs(x-192)
        blend = np.clip((u-68)/14,0,1)*np.clip((y-367)/13,0,1)*np.clip((445-y)/15,0,1)
        rgb += blend[...,None]*(np.array(p.skin)-rgb)
        # The dark stroke below the silver curl belongs to the hair.
        cover = np.clip((305-y)/14,0,1)
        rgb += cover[...,None]*(np.array(p.skin)-rgb)
        # Feather the bottom edge of the painted jaw into the actual underside.
        mask = np.clip((y-452)/20,0,1)*np.clip((u+(y-470)*1.5-35)/26,0,1)
        rgb += mask[...,None]*(np.array(p.skin)*.90-rgb)
        # Lift the outer lid and carry the brow around the temple.
        offset = np.rint(np.interp(y,[320,342,354,364],[0,0,-1,0])*np.clip((u-6)/16,0,1)).astype(int)
        outer = np.clip((u-51)/26,0,1)*np.clip((358-y)/12,0,1)*np.clip((y-308)/12,0,1)
        rgb = rgb[y-offset,x-np.rint(np.sign(x-192)*5*outer).astype(int)]
        if atlas is p.atlas[0]:
            white = np.clip((rgb[...,2]-108)/65,0,1)*np.clip((y-355)/4,0,1)*np.clip((372-y)/4,0,1)
            rgb += .78*white[...,None]*([255,247,234]-rgb)
        # Darken the nostril under the projecting alar wing.
        nostril = np.exp(-((u-19)/8)**2-((y-406+.19*(u-14))/3.6)**2)
        rgb += .95*nostril[...,None]*([64,31,29]-rgb)
        # The crease runs around the wing where it turns into the cheek.
        crease = np.exp(-((u-27+.034*(y-399)**2)/2.0)**2-((y-399)/10)**4)
        rgb *= 1-.31*crease[...,None]
        atlas.paste(Image.fromarray(rgb.astype('uint8')))

        atlas.paste((64,52,66),(625,760,665,800))
    p.finish()

    # The recessed cap sits below the locks, tapering towards the collar.
    p.volume('mane',[(39,-22,22,188,285),(55,-73,73,154,322),
                     (85,-96,96,130,332),(109,-101,101,122,337,10),
                     (131,-99,99,123,338,80),(158,-96,96,129,337,117),
                     (180,-93,93,142,334,127),(200,-91,91,232,329,65),
                     (228,-88,88,247,316,37),(254,-86,86,237,320),
                     (270,-56,56,263,307),(283,-25,25,276,299)],
             mode=(644,780), n=10, tint=.78)

    # Pigment follows each sweep from the root through the hook. Use the same
    # colour on the two sides of the ridge at the UV wrap.
    v,u = np.mgrid[:512,:128]
    v,u = v/511, (u-64)/64
    swatches = [(79,65,81),(112,94,111),(142,121,139),(181,161,177),
                (221,201,200),(248,231,224),(96,81,97),(57,46,61)]
    hair = Image.new('RGB',(1024,512))
    for i,c in enumerate(swatches):
        t = u+.09*np.sin(5*v+i)
        light = .22+.70*(1-u*u)+.30*np.exp(-((t+.35)/.24)**2)
        light += .088*np.cos(12*t+2*v)+.022*np.sin(31*t+v*3)+.016*np.cos(55*t)
        light *= np.interp(v,[0,.22,.45,.75,1],[.39,.99,1.06,.92,1.05])
        hair.paste(Image.fromarray(np.clip(light[...,None]*c,0,255).astype('uint8')),(128*i,0))
    hair.save(here/'trial_commander_hair.png')

    def lock(path, width, depth, normal, color, steps=10, sides=7):
        t = np.linspace(0,1,steps)
        c = p.world(spline(path,t))
        _,n,b = frames(c,normal)
        a = np.arange(sides)*2*np.pi/sides
        env = np.sin(np.pi*t)**.82 * (1.38-.84*t)
        R = c[:,None]+p.scale*env[:,None,None]*(
            width*np.cos(a)[:,None]*b[:,None]+depth*np.sin(a)[:,None]*n[:,None])
        U,V = np.meshgrid((128*color+64+59*np.cos(a))/1024,.01+.98*t)
        # Collapse both ends to avoid open rings at the tips.
        R[-1]=c[-1]
        R[0]=c[0]
        tri = lambda q: grid_tris(q, True, wrap_u=True)
        P = tri(R)
        valid = np.linalg.norm(np.cross(P[:,1]-P[:,0], P[:,2]-P[:,0]), axis=1) > 1e-12
        p.add('mane_lock', P[valid], tri(np.stack((U,V),-1))[valid], mat='Hair', crease=120)

    for s in [-1,1]:
        def side(color, w, h, *points, steps=8):
            lock([(s*x,y,d) for d,y,x in points],w,h,(s,0,0),color,steps,6)
        side(6,16,11,(147,137,66),(179,166,81),(201,195,81),(198,215,83),(182,226,81))
        side(0,26,19,(236,166,83),(263,216,77),(275,245,74),(262,276,68), steps=7)
        side(6,25,20,(254,158,90),(294,204,101),(307,257,85),(310,307,56), steps=7)
        side(0,26,23,(261,154,98),(314,199,113),(341,240,96),(329,286,81), steps=7)
        side(1,25,23,(251,143,98),(315,165,123),(355,197,134),(373,230,129),(367,263,117), steps=10)
        side(6,26,21,(171,142,81),(244,166,110),(311,205,137),(333,248,147))
        side(1,30,24,(174,121,88),(258,117,114),(321,134,139),(366,158,147),(392,169,158),(409,155,169),steps=13)
        side(2,26,22,(145,111,67),(233,78,103),(314,91,123),(357,112,134),(387,114,146),(402,98,155),steps=12)
        side(1,25,22,(143,118,50),(223,79,111),(292,90,132),(343,118,140),(375,156,145),steps=10)
        side(3,25,19,(162,121,78),(224,128,112),(277,143,136),(307,165,150),(327,181,167),steps=10)
        side(2,21,18,(157,137,75),(194,160,107),(229,169,130),(253,162,141),(281,152,155),steps=10)
        side(4,25,17,(136,120,61),(181,103,101),(219,110,124),(263,121,142),(309,102,170), steps=12)

    # Overlapping diagonals from the part to the nape.
    for s in (-1,1):
        for k in range(2):
            x = 43*k
            lock([(s*(x+10),153,303),(s*(x+32),212,334-x*.14),
                  (s*(x+28),264-k*6,328-x*.18),(s*(x+7),306-k*9,305)],
                 26,20,(0,0,-1),[0,6][k],6,5)
        lock([(s*53,90,308),(s*94,146,335),(s*107,203,335),(s*86,255,322)],
             28,17,(0,0,-1),1,9)
    # The rear whorl sits on his left. The long rays bury their roots
    # under the returning crest, then cross the nape in a single direction.
    lock([(46,94,312),(54,165,345),(17,221,355),(-6,283,323)],33,19,(0,0,-1),6,9)
    lock([(48,100,296),(-18,144,351),(-42,211,354),(-32,260,341)],36,22,(0,0,-1),1,10)
    lock([(55,81,317),(-5,104,349),(-70,143,346),(-100,204,339)],30,18,(0,0,-1),2,10)
    lock([(54,80,317),(83,145,340),(60,201,353),(24,249,344)],28,19,(0,0,-1),1,10)
    lock([(55,78,322),(57,127,354),(18,164,358),(-7,197,361)],28,14,(0,0,-1),3,10)
    lock([(56,82,320),(0,68,346),(-74,88,352),(-115,137,344)],27,21,(0,0,-1),2,10)
    lock([(-14,92,155),(-40,56,191),(-55,57,257),(-44,67,324),(34,98,342)],
         34,26,(0,1,0),2,13)
    lock([(3,92,153),(0,62,185),(15,56,253),(50,48,307),(60,105,350)],
         29,23,(0,1,0),2,12)
    # Crest and swept layers at the part.
    lock([(32,117,143),(55,83,176),(95,58,213),(120,63,265),(141,69,311)],
         20,20,(1,0,0),3,11)
    lock([(12,124,129),(22,70,154),(-5,42,209),(-41,37,263),(-72,49,297),(-100,44,320),(-120,28,336)],
         24,25,(1,0,0),3,17)
    lock([(-7,129,128),(-16,79,119),(-50,47,156),(-92,29,211)],
         18,23,(-1,0,0),3,11)
    lock([(24,117,143),(53,74,171),(81,65,230),(104,73,300),(122,79,345),(137,82,365),(150,59,377)],
         23,28,(1,0,0),2,16)
    lock([(-21,119,139),(-58,80,167),(-86,59,244),(-123,66,314)],
         23,25,(-1,0,0),3,10)
    lock([(22,124,130),(4,68,117),(-60,55,127),(-109,55,148),(-135,36,157)],
         20,19,(0,0,1),2,12)
    lock([(24,122,130),(9,90,109),(-43,79,111),(-111,93,126),(-161,80,148)],
         22,17,(0,0,1),3,12)
    lock([(26,125,136),(42,80,127),(32,46,146),(1,30,187)],
         17,18,(0,0,1),2,10)
    lock([(31,127,130),(63,98,124),(97,81,154),(105,77,160)],
         18,18,(0,0,1),2)
    lock([(15,128,125),(-5,92,103),(-35,100,79),(-51,132,76),(-58,157,83)],
         20,16,(.82,0,.57),5,15)
    lock([(14,111,128),(7,68,126),(-30,38,139),(-84,41,171),(-109,31,203)],
         20,16,(0,0,1),4,12)
