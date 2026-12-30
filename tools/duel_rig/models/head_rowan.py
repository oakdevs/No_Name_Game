"""Rowan's head in 430-pixel profile coordinates (lateral, down, back)."""
import numpy as np
from PIL import Image
from kit import frames, grid_tris, spline
from parts_profile import Profile


def build_head(F, H):
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'rowan', (214.5, 446.7, 110/133.3), (233, 190),
                H.place((0, .9005, 0)), H.s*.103/110, (246, 167, 115),
                (104, 40, 19), (identity, identity))
    p.face([
        (121,34,144,144,155,175,201,247),
        (150,69,112,113,123,151,202,285),
        (180,83,101,102,112,143,201,302),
        (198,85,100,101,110,140,198,301),
        (211,85,100,102,110,138,196,298),
        (218,85,102,108,120,145,197,295),
        (226,85,105,119,124,146,198,291),
        (233,85,105,119,124,147,198,287),
        (240,84,103,119,124,146,199,282),
        (249,83,97,114,122,142,199,276),
        (258,81,90,104,113,140,199,269),
        (265,79,83,103,112,139,198,263),
        (269,78,81,102,111,138,198,258),
        (273,77,83,101,110,137,198,253),
        (277,76,89,101,110,137,198,249),
        (281,75,96,102,111,137,198,244),
        (286,73,98,102,112,137,198,239),
        (292,71,97,102,115,137,197,234),
        (295,70,97,102,115,137,196,231),
        (298,68,101,104,117,138,195,227),
        (301,66,103,105,117,139,194,223),
        (305,64,101,104,115,140,192,218),
        (309,61,103,106,117,141,189,213),
        (314,57,106,108,119,142,185,206),
        (320,50,107,109,119,141,178,195),
        (327,41,106,108,118,138,166,182),
        (334,30,107,109,116,132,150,166),
        (339,22,110,111,116,127,139,151),
        (342,13,114,115,119,124,130,137),
        (343,1,120,120,120,121,122,123)],
        [(361,0),(393,66),(412,88),(450,86),(474,81),(503,75),
         (520,66),(540,52),(561,24),(575,0)],
        (274,10,6,4), [(210,11),(238,7),(267,8),(278,6),(289,15)], (298,21,1.8),
        [[(120,354),(293,354),(257,396),(206,450),(198,426),(147,403)],
         [(100,380),(154,380),(131,446),(141,484),(100,494)],
         [(330,380),(290,380),(301,442),(284,486),(330,493)]])
    # Smooth the lighting across the rows around the mouth. Keep the
    # original normals on the nose, eyelids and lip seam.
    face = F.M.parts[-1]
    points, indices = np.unique(face['P'].reshape(-1,3), axis=0, return_inverse=True)
    indices = indices.reshape(-1,3)
    normals = np.zeros_like(points)
    np.add.at(normals, indices, face['N'])
    normals /= np.linalg.norm(normals, axis=1, keepdims=True).clip(1e-8)
    for _ in range(4):
        neighbours = np.zeros_like(normals)
        np.add.at(neighbours, indices, normals[np.roll(indices, 1, axis=1)])
        normals = normals + neighbours / 6
        normals /= np.linalg.norm(normals, axis=1, keepdims=True).clip(1e-8)
    x = np.abs(points[:,0])/p.scale
    y = p.sy+(p.origin[1]-points[:,1])/p.scale
    blend = np.clip((x-10)/12,0,1)*np.clip((y-267)/16,0,1)
    face['N'] += blend[indices,None]*(normals[indices]-face['N'])
    face['N'] /= np.linalg.norm(face['N'], axis=-1, keepdims=True).clip(1e-8)

    # Bleed plain skin past the outer lash. The projected side portrait
    # would otherwise carry the first strands of the sideburn onto the temple.
    for tile, atlas in enumerate(p.atlas):
        patch = np.array(atlas.crop((0, 290, 384, 402)), float)
        y,x = np.mgrid[290:402, :384]
        fade = np.clip((np.abs(x-192)-83)/5, 0, 1)
        patch += (p.skin-patch)*fade[...,None]
        # Use the unobstructed brow above the lid on the fringe side.
        blend = np.clip((348-y)/7, 0, 1)*np.clip((188-x)/8, 0, 1)
        patch += (patch[:,::-1]-patch)*blend[...,None]
        if tile == 0:
            # Lift the inner brow without displacing the upper lash.
            shift = 5*np.clip((350-y)/10,0,1)*np.clip((y-306)/14,0,1)
            patch = patch[y-290+np.rint(shift).astype(int),x]
        atlas.paste(Image.fromarray(patch.astype('uint8')), (0,290))

    p.neck(.044,.043,-.024,.831,.968)
    p.paint(lambda r,g,b: (r>g*1.7)&(g>b*1.3))
    p.ears([(220,86,4,226,240),(224,90,9,220,248),(234,93,13,217,254),
            (247,93,14,214,256),(259,91,13,211,251),(271,86,11,209,240),
            (280,81,7,212,227),(282,79,3,217,222)],10)
    p.finish()

    # Stripes wrap around each curl. A dark groove along each edge and
    # a wandering lighter strand run into the tapered end.
    v,u = np.mgrid[0:512,0:160]/np.array([511,159])[:,None,None]
    a = (u-.5)*2*np.pi
    panels = []
    for i,base in enumerate([(119,45,22),(169,71,31),(202,94,43),(196,85,36),(105,42,24)]):
        k = np.sin(a+.08*np.sin(6*v+i))
        light = (.32+.68*np.cos(a)**2+.19*np.exp(-((k+.25)/.32)**2)
                 +.032*np.cos(14*k+4*v)+.065*np.exp(-((k-.35)/.11)**2)+.022*np.cos(32*k-3*v)+.05*np.cos(9*k+2*v))
        light *= .44+.60*np.sin(np.pi*v)**.75+.14*v
        light += (.10+.21*v)*np.exp(-((k+.48)/.14)**2)
        if i == 3:
            light += .31*v**3
        color = np.broadcast_to(base, (*u.shape,3))
        if i==3:
            t = np.clip((v-.49)*2.7,0,1)[...,None]
            color = color*(1-t)+[255,179,51]*t
        panels.append(color*light[...,None])
    Image.fromarray(np.uint8(np.clip(np.hstack(panels),0,255))).save(F.picture('rowan_hair.png'))

    # Foundation hidden underneath the lifted points.
    p.volume('roots',[(91,-18,40,178,246),(106,-61,63,140,284),
        (126,-91,91,132,326),(143,-106,106,111,345),(171,-111,111,103,355,34),
        (193,-112,112,96,355,88),(213,-106,106,119,349,106),
        (231,-96,96,161,343,100),(250,-86,86,222,333,54),
        (272,-76,76,239,314,31),(301,-54,54,254,286,8),
        (315,-23,23,260,274)], n=14, mode=(405,5))

    def curl(path, width, depth, normal, shade=1, count=11, sides=7, fine=False):
        t = np.linspace(0,1,count)
        c = p.world(spline(path,t))
        _,n,b = frames(c,normal)
        a = np.linspace(-np.pi,np.pi,sides+1)
        r = np.interp(t,[0,.18,.39,.55,.7,.84,1],[0,.85,1,.88,.59,.28,0])
        if fine:
            r *= np.interp(t,[0,.55,.8,.95,1],[1,1,.50,.25,0])
        surface = c[:,None]+p.scale*r[:,None,None]*(
            width*np.sin(a)[None,:,None]*b[:,None]+depth*np.cos(a)[None,:,None]*n[:,None])
        uv = np.stack(np.meshgrid((shade+.5+.49*a/np.pi)/5,.01+.98*t),-1)
        triangles = grid_tris(surface)
        # Each collapsed end ring contributes one fan of triangles.
        valid = np.linalg.norm(np.cross(triangles[:,1]-triangles[:,0],
                                        triangles[:,2]-triangles[:,0]),axis=1)>1e-12
        p.add('curl',triangles[valid],grid_tris(uv)[valid],'Hair',crease=135)

    front = (0,0,1)
    rear = (0,0,-1)
    # Occipital waves and nape.
    for s in (-1,1):
        def flank(points,w,h,shade=1,count=9):
            curl([(s*x,y,d) for x,y,d in points],w,h,(s,0,0),shade,count,6 if shade in (0,4) else 7)
        flank([(50,202,300),(59,254,297),(54,295,284),(44,322,273),(38,340,277)],19,14,4,7)
        flank([(71,218,310),(80,265,296),(76,301,284),(69,316,292),(63,318,309)],20,16,4)
        flank([(68,202,279),(84,251,275),(83,285,261),(76,302,249),(69,311,231)],23,17,0)
        flank([(37,189,323),(60,240,340),(66,282,323),(63,294,341)],21,14,0)
        flank([(61,185,259),(92,231,274),(99,261,300),(100,266,321)],21,15,0)
        flank([(68,161,196),(92,210,201),(88,248,198),(78,273,185)],20,14,0)
        flank([(65,146,169),(91,193,181),(93,234,182),(87,259,163)],18,17,1)
        flank([(26,104,240),(62,105,298),(89,143,349),(93,193,373),(83,212,365)],27,18,1)
        flank([(45,113,209),(97,144,259),(116,200,315),(122 if s==1 else 147,207,370),(133 if s==1 else 166,180,399)],32,22,1,11)
        flank([(28,109,192),(90,163,206),(112,201,250),(125,224,297),(130,214,350)],28,19,1,12)
        flank([(33,105,224),(88,122,184),(117,160,185),(133,188,218),(134,202,260)],31,19,2,13)
        flank([(36,112,181),(77,125,151),(96,174,148),(85,220,181)],23,18,1)
        flank([(31,105,231),(90,117,220),(124,148,230),(139,169,258),(139,168,296)],27,18,2,13)
        flank([(38,103,235),(76,103,288),(100,139,332),(115,150,365),(117 if s==1 else 126,122,385)],27,18,2,10)
    for x in (-55,-26,0,27,52):
        curl([(x,195,307),(x,241,328-abs(x)*.3),(x-9,282,302),(x+9,334-abs(x)*.52,270)],
             24,17,rear,4,6,6)
    for x in (-93,-50,-5,44,84):
        curl([(26,102,242),(x*.58+23,112,316),(x,174,359-abs(x)*.35),
              (x-9,228,360-abs(x)*.32),(x-32,273-abs(x)*.29,327)],35,22,rear,0,7,6)
    curl([(42,104,289),(23,151,360),(-13,196,374),(-58,211,362)],30,18,rear,1)
    # Fringe and the lifted tips above the part.
    curl([(-49,123,220),(-89,158,193),(-116,201,171),(-146,220,166),(-170,205,175)],23,14,front,1,11)
    curl([(39,109,205),(72,114,143),(93,145,102),(95,192,79),(82,230,79)],20,17,front,1,9)
    curl([(45,116,174),(-14,120,105),(-68,150,85),(-107,176,76),(-143,174,65)],26,21,front,1)
    curl([(49,113,159),(5,132,103),(-29,166,78),(-55,193,71),(-86,216,99)],22,20,front,1)
    curl([(50,112,158),(32,142,97),(-8,174,78),(-29,210,99)],19,16,front,2)
    curl([(48,106,154),(44,136,99),(26,191,95),(-6,225,104)],17,18,front,1)
    curl([(36,111,154),(67,138,100),(78,173,95),(78,209,104),(69,235,110)],22,19,front,1)
    curl([(44,113,180),(83,123,131),(106,154,123),(119,181,150),(111,219,184)],20,17,front,2)
    curl([(42,115,178),(-20,106,113),(-89,128,82),(-141,169,60),(-168,169,40),(-169,151,35)],23,18,front,3,12)
    curl([(46,135,220),(15,91,195),(-44,84,157),(-95,94,108),(-120,81,78),(-128,53,79)],29,32,front,3,15)
    curl([(40,121,239),(29,83,224),(-7,57,211),(-41,42,185),(-67,35,157),(-80,39,138)],25,31,(.4,0,1),2,14)
    curl([(35,126,236),(42,87,245),(51,59,265),(48,35,261),(29,19,246),(0,13,225)],23,24,(1,0,0),2,15)
    curl([(28,116,226),(45,98,252),(63,76,287),(74,64,315),(80,56,327),(83,41,314)],18,17,(1,0,0),3,17,fine=True)
