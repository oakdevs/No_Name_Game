"""Eira's profile. Survey positions are in the 620 px portrait."""
import numpy as np
from PIL import Image
from kit import spline, frames, grid_tris, unit, rot
from parts_profile import Profile


def head(F, H):
    scale = H.s * .103 / 127
    ratio = 127 / 106.7
    knots = [(0, 0), (620, 430)]
    p = Profile(F.M, 'eira', (241,393,ratio), (298,248), H.place((0,.9082,0)),
                scale, (238,172,148), (156,132,169), (knots, knots))
    # Forehead to chin. Keep the eye recessed and carry the lash out
    # around the orbit. Depth increases from the nose towards the ear.
    rows = [
        (137,35,182,184,190,204,237,294),
        (176,78,146,147,156,175,234,329),
        (206,94,138,140,149,175,230,345),
        (229,97,131,133,144,175,227,351),
        (252,96,123,125,139,173,225,350),
        (274,94,118,121,132,169,222,344),
        (284,92,118,125,144,181,220,340),
        (293,90,124,138,153,189,221,335),
        (299,89,125,139,153,189,222,334),
        (308,88,121,132,151,183,221,329),
        (316,87,116,127,142,174,220,324),
        (328,85,108,124,139,173,219,316),
        (338,83,99,122,139,173,217,307),
        (342,82,98,121,138,172,217,303),
        (348,81,101,120,138,171,217,298),
        (353,80,109,119,137,171,216,291),
        (358,78,116,119,136,171,215,283),
        (364,76,117,118,135,171,211,272),
        (370,74,113,116,132,170,205,259),
        (374,72,115,117,133,169,201,251),
        (377,70,116,118,134,169,198,244),
        (381,67,117,119,134,168,193,236),
        (386,62,120,121,135,166,188,225),
        (393,54,125,126,138,164,181,210),
        (399,47,126,127,137,159,173,198),
        (410,33,124,125,133,148,160,174),
        (417,24,125,126,131,141,150,158),
        (423,14,130,130,133,138,143,146),
        (425,3,135,135,136,137,138,139)]
    p.face(rows, [(320,0),(330,44),(350,57),(363,68),(381,73),(401,72),
                  (417,69),(452,56),(464,44),(480,28),(497,4)],
           (350,12,7,4), [(250,28),(295,11),(340,9),(357,14),(390,25)], (376,28,2),
           exceptions=[[(185,310),(267,313),(257,347),(238,335),(188,341)]])
    # Sweep the outer eyelid up around the socket and lower the iris.
    from face_drawn import pick
    y,x = np.mgrid[330:382,104:281]
    w = np.abs(x-192)
    for i,a in enumerate(p.atlas[:2]):
        k = np.interp(w,[0,17,31,42,59,76],[0,0,3,1,-4,0])
        k *= np.clip((22-np.abs(y-360))/10,0,1)
        patch = pick(np.asarray(a,float),y-k,x)
        if i == 0:
            # Reproject the outer lash through the actual face sections.
            part = F.M.parts[-1]
            points = (part['P'].reshape(-1,3)-p.origin)/[scale,-scale,-scale]+[0,298,248]
            stations = []
            heights = np.unique(points[:,1])
            for row in heights:
                section = points[(points[:,1]==row)&(points[:,0]>=0)]
                section = section[section[:,2]<235]
                lateral,idx = np.unique(section[:,0],return_index=True)
                stations.append(np.interp(w[0]*ratio,lateral,section[idx,2]))
            sy = 298+(y-360)*ratio
            d = np.array([np.interp(sy[:,0],heights,col) for col in np.array(stations).T]).T
            src = pick(np.asarray(p.side,float),sy,d)
            weight = np.interp(w,[0,18,35,49,69,76],[0,0,.5,.95,.95,0])
            weight *= np.interp(sy,[277,284,307,317],[0,1,1,0])
            weight *= np.clip((206-d)/9,0,1)
            patch += (src-patch)*weight[...,None]
        contrast = np.interp(w,[17,28,60,70],[0,1,1,0])*np.clip((15-np.abs(y-360))/6,0,1)
        patch = np.clip(patch+(patch-115)*.23*contrast[...,None],0,255)
        a.paste(Image.fromarray(patch.astype('uint8')),(104,330))
    # Keep the teeth behind the vermilion edge at grazing angles.
    y,x = np.mgrid[402:457,153:232]
    for i,a in enumerate(p.atlas[1:3]):
        edge = np.exp(-((y-426)/14)**4)
        patch = pick(np.asarray(a,float),y-i*4*edge,(x-192)*(1+(.12-.08*i)*edge)+192)
        shade = np.exp(-((x-192)/8)**2)*edge
        patch *= 1-(.31 if not i else .12)*shade[...,None]
        a.paste(Image.fromarray(patch.astype('uint8')),(153,402))
    p.neck(.033,.031,-.030,.858,.972)
    # Ear chart cropped at survey scale, insulated from the silver curl.
    ear = np.array(p.side.crop((180,240,400,440)))
    r,g,b = ear.astype(float).transpose(2,0,1)
    ear[(r-b<22)|(r-g<18)] = (187,115,93)
    for a in p.atlas:
        a.paste(Image.fromarray(ear),(400,685))
        a.paste((127,105,145),(0,900,30,940))
    p.ears([(278,84,3,230,253),(285,89,9,223,277),(297,93,12,220,287),
            (312,94,12,224,283),(330,90,10,234,271),(345,84,8,242,260),(349,81,3,247,254)],n=9)
    p.finish()

    # Longitudinal brush strokes. V follows each wave so the colour
    # continues round the bends and onto the reverse of the free tips.
    v,u = np.mgrid[0:512,0:512]
    x = ((u%128)-64)/59
    t = v/511
    phase = (u//128)*1.7
    z = x+.08*np.sin(7*t+phase)*(1-x*x)
    light = (.25+.64*(1-z*z)+.08*np.sin(10*t+phase)
             +.13*np.exp(-((z+.34)/.17)**2)-.09*np.exp(-((z-.49)/.09)**2)
             +.036*np.cos(23*z+phase)+.013*np.cos(41*z+3*t))
    light += .15*t**5-.22*(1-t)**7
    paint = [95,72,116]+np.clip(light[...,None],0,1.09)*[154,163,140]
    Image.fromarray(np.clip(paint,0,255).astype('uint8')).save(F.picture('eira_hair.png'))

    def wave(path, normal, chain=None, shade=1, depth=.72, steps=17, sides=6, strip=0):
        # Control stations give lateral offset, row, depth, half breadth.
        steps = round(steps*.90) + (2 if steps>=23 else 0)
        path = np.array(path,float)
        # Round the bends before sampling the sweep.
        for _ in range(2):
            l,r=path[:-1],path[1:]
            path=np.vstack((path[0],np.stack((.75*l+.25*r,.25*l+.75*r),1).reshape(-1,4),path[-1]))
        t = np.linspace(0,1,steps)
        q = spline(path,t)
        c = p.world(q[:,:3])
        tangent,n,b = frames(c,normal)
        # Transport the section through turns to avoid flipping the stripes.
        for i in range(1,len(c)):
            n[i] = unit(n[i-1]-tangent[i]*np.dot(n[i-1],tangent[i]))
        b = np.cross(tangent,n)
        angle = np.arange(sides)*2*np.pi/sides
        radius = np.maximum(q[:,3],.35)*scale
        g = c[:,None]+radius[:,None,None]*(np.cos(angle)[None,:,None]*b[:,None]
                          +depth*np.sin(angle)[None,:,None]*n[:,None])
        uv = np.stack(np.broadcast_arrays(64+128*strip+58*np.cos(angle),4+t[:,None]*502),-1)
        P = grid_tris(g,wrap_u=True)
        U = grid_tris(uv,wrap_u=True)/512
        # b cross n points against the tangent.
        if np.dot(np.cross(P[0,1]-P[0,0],P[0,2]-P[0,0]),P[0,0]-c[0])<0:
            P,U=P[:,::-1],U[:,::-1]
        p.add('hair',P,U,'Hair',shade,chain,130)

    # Foundation under the parting and down into the nape.
    p.volume('underhair',[(115,-18,18,227,259),(132,-61,61,184,322),
             (160,-90,90,144,360),(186,-101,101,133,382),
             (215,-107,107,140,395,29),(249,-110,110,154,408,74),
             (283,-121,121,211,432,63),(340,-96,96,264,435),
             (370,-72,72,297,421),(391,-41,41,340,393),(405,-13,13,364,377)],
             n=15,mode=(10,915))

    # High arch, forelock and lifted crest.
    wave([(26,209,149,12),(39,157,175,20),(35,106,173,16),(18,63,203,10),
          (-21,35,263,6),(-65,36,313,5),(-99,55,345,4),(-112,84,359,0)],
         (.68,.6,.45),depth=1,steps=25)
    wave([(17,218,140,7),(32,147,175,27),(13,99,215,31),(-38,68,278,22),
          (-87,60,328,10),(-112,84,358,0)],(.5,.6,.4),strip=2)
    wave([(14,211,143,10),(-14,165,189,36),(-60,112,287,41),(-112,106,370,32),
          (-150,148,413,24),(-181,167,448,16),(-191,155,468,12),(-193,130,470,7),(-184,111,445,0)],
         (-.5,.8,.4),steps=32,strip=1)
    wave([(15,219,142,6),(8,165,127,22),(-44,129,139,41),(-103,150,186,44),
          (-144,196,250,29),(-181,193,306,15),(-204,152,339,0)],(-.45,.55,1),strip=1,steps=22)
    # Hair rolls outward over the brow. The inner edge returns under the crest.
    wave([(17,220,140,6),(-4,173,122,22),(-43,164,94,23),(-80,200,92,24),
          (-112,246,143,24),(-161,281,183,20),(-211,272,209,21),(-229,231,243,14),
          (-192,179,259,0)],(-.22,.15,1),'hair4',strip=2,steps=29)
    wave([(17,219,141,6),(-13,178,131,17),(-47,189,105,15),(-78,231,139,18),
          (-98,259,166,18),(-99,294,202,0)],(-.4,.15,1),'hair4',strip=1)
    wave([(19,220,137,6),(39,186,145,17),(68,175,175,21),(98,209,227,21),
          (125,249,294,16),(132,257,367,10),(139,242,408,0)],(.5,.06,1),strip=1,steps=21)
    wave([(22,222,135,4),(51,195,156,17),(76,204,179,19),(97,248,211,15),
          (115,293,237,13),(181,325,258,12),(197,370,301,7),(172,396,337,0)],
         (.51,.1,1),'hair3',steps=22)
    # Long overlapping waves over the mantle, with distinct free ends.
    for j,path in enumerate([
        [(15,124,263,21),(3,155,344,48),(-47,215,399,59),(-62,284,438,59),
         (-17,365,503,72),(-32,450,546,65),(-94,522,547,49),(-124,597,521,32),(-81,641,491,0)],
        [(-29,134,296,27),(-18,204,379,60),(46,297,423,67),(55,390,493,70),
         (31,472,550,57),(7,551,545,39),(18,617,515,22),(63,641,501,0)],
        [(-52,192,353,26),(-84,247,397,47),(-52,302,495,52),
         (39,353,552,46),(55,437,580,44),(-30,496,609,43),
         (-81,567,591,41),(-67,642,567,35),(-12,716,528,30),(18,780,553,20),(-64,783,606,0)],
        [(48,218,383,21),(97,297,433,42),(122,354,482,43),
         (119,412,529,41),(82,468,583,33),(79,536,583,28),
         (98,578,554,19),(157,552,514,0)]]):
        wave(path,(0,.3,-1),'hair0' if j%2 else 'hair1',.89,steps=31 if j==2 else 20,strip=j)
    for s in (1,-1):
        back = 'hair0' if s==1 else 'hair1'
        front = 'hair3' if s==1 else 'hair4'

        def side(path, chain=None, shade=1, depth=.76, strip=0, steps=22):
            path=np.array(path,float)
            if s<0:
                path[:,0]+=np.linspace(0,32,len(path))
                path[:,1]+=np.linspace(0,-18,len(path))
                path[:,2]-=np.linspace(0,18,len(path))
            path[:,0]*=s
            wave(path,(s,.16,-.14),chain,shade,depth,steps,strip=strip)

        side([(46,145,229,18),(75,141,297,43),(82,180,367,47),(85,249,411,52),
              (98,314,453,48),(111,389,488,39),(105,466,511,25),(91,529,485,0)],back,.83,strip=3,steps=15)
        side([(58,227,238,22),(80,276,302,47),(85,318,379,56),(88,384,426,59),
              (92,467,478,49),(111,539,465,35),(143,582,487,22),(171,564,533,0)],back,.94,strip=2,steps=17)
        side([(78,254,286,15),(94,322,313,41),(85,401,379,55),(63,478,445,45),
              (46,546,423,31),(25,592,465,15),(22,584,508,0)],back,.84,strip=1,steps=15)
        side([(52,174,191,15),(89,211,270,42),(103,247,370,42),(117,284,472,38),
              (133,341,503,31),(146,373,526,22),(157,371,563,15),(159,350,577,11),(159,326,568,6),(150,313,536,0)],back,strip=1,steps=31)
        side([(76,223,221,15),(107,268,294,44),(117,304,385,45),(121,350,454,41),
              (120,417,478,37),(116,484,422,28),(139,530,460,18),(169,521,514,0)],back,strip=3,steps=25)
        side([(74,277,279,19),(94,339,332,40),(108,399,412,44),(105,458,420,37),
              (79,495,427,28),(68,543,409,20),(81,582,434,12),(120,555,492,0)],back,.91,strip=2)
        side([(70,290,281,13),(103,343,310,35),(139,406,381,37),(149,456,350,29),
              (173,452,308,23),(180,475,264,18),(169,509,264,10),(132,528,310,0)],back,steps=26)
        if s>0:
            side([(33,199,151,11),(62,154,225,32),(69,126,298,35),(72,119,367,32),
                  (77,154,420,22),(92,170,455,13),(107,140,466,7),(114,114,446,0)],strip=2)
        side([(23,202,163,5),(63,163,205,32),(99,148,281,42),(112,167,360,40),
              (119,223,421,34),(122,254,481,22),(125,251,511,14),(126,227,526,8),(120,205,501,0)],steps=24)
        side([(69,222,184,11),(93,266,222,13),(108,296,227,11),(113,331,207,7),
              (109,362,236,7),(107,389,314,8),(101,419,326,6),(88,442,299,0)],front,strip=3)
        side([(31,215,159,13),(74,226,198,28),(102,269,247,30),(125,299,303,29),
              (140,323,386,22),(144,356,423,14),(130,405,434,0)],strip=1)
        side([(21,217,140,4),(56,181,173,24),(92,193,222,31),(124,241,274,34),
              (143,264,342,29),(146,249,407,15),(139,258,457,0)],strip=3)
    wave([(-76,213,175,7),(-97,269,177,17),(-134,293,202,21),
          (-205,321,259,21),(-236,362,314,15),(-224,402,349,9),(-176,410,376,0)],
         (-.35,.05,1),'hair4',strip=3,steps=24)
    wave([(-84,294,187,8),(-116,327,211,20),(-178,363,251,22),
          (-201,427,283,22),(-226,441,324,15),(-245,407,356,0)],
         (-.53,.1,1),'hair4',strip=2,steps=21)
    # Six bevelled crystal petals with a closed blue underside.
    center=p.world((-119,232,122))
    n=unit(np.array([-.53,.09,1.]))
    up=unit(np.array([0,1,0])-n*n[1])
    for i in range(6):
        a=rot(n,i*60)@up
        b=np.cross(a,n)
        tip=51 if i%3==0 else 48
        ring=[center+scale*(a*l+b*w+n*h) for l,w,h in
              [(3,0,1),(23,11,1),(tip,0,-3),(23,-11,1)]]
        for j in range(4):
            for k,h in enumerate((10,-9)):
                tri=np.array([[ring[j],ring[(j+1)%4],center+scale*(a*24+n*h)]])
                if np.dot(np.cross(*np.diff(tri[0],axis=0)),n)*(-1)**k<0:
                    tri=tri[:,::-1]
                p.add('ice_flower',tri,mat='Ice' if k or j%2 else 'Frost')
    from parts_finery import ball_mesh
    # The recessed socket overlaps the rolled lock under the petals.
    p.add('ice_flower_base',ball_mesh(center-scale*13*n,scale*15,8,5)[0],mat='Ice')
    p.add('ice_flower_heart',ball_mesh(center+scale*6*n,scale*9,10,6)[0],mat='Frost')
