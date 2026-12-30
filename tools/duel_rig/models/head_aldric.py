"""Aldric. Coordinates are lateral offset, row and column in the 430 px profile."""
import numpy as np
from PIL import Image
from kit import frames, grid_tris, corner_normals, spline, sweep, bar, round_profile
from parts_profile import Profile


def build_head(F, H):
    k = H.s * .103 / 116
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'aldric', (195, 421, 116/133), (208, 195),
                H.place((0, .879, 0)) + np.array([0, 38*k, 0]), k, (250, 178, 126), (150, 78, 27),
                (identity, identity))
    # Keep the pupil plane upright from upper lid to lower lid.
    p.face([
        (70, 35, 154,154,158,172,200,257),
        (112,71, 122,122,127,148,212,302),
        (130,78, 115,115,121,143,211,310),
        (151,81, 111,111,118,141,210,312),
        (175,82, 106,106,114,140,210,311),
        (191,81, 105,111,121,146,209,308),
        (199,80, 108,116,123,145,208,305),
        (208,79, 110,116,123,145,207,301),
        (216,78, 107,116,123,145,206,297),
        (225,77, 102,107,116,142,206,293),
        (236,76, 93,105,116,142,207,284),
        (244,75, 85,105,116,143,209,276),
        (248,74, 84,105,116,144,211,271),
        (253,73, 88,104,116,145,213,264),
        (260,71, 98,103,116,146,214,256),
        (268,69, 100,102,116,147,213,247),
        (273,67, 100,102,116,147,211,240),
        (277,66, 105,105,117,148,210,235),
        (282,64, 103,105,118,150,208,228),
        (291,59, 108,109,121,151,201,214),
        (298,50, 109,110,121,147,186,198),
        (308,36, 107,109,118,138,163,173),
        (316,24, 106,108,114,126,143,153),
        (322,15, 110,111,114,120,129,136),
        (324, 3, 115,115,116,118,120,122)],
        [(369,0),(380,69),(386,81),(406,83),(426,80),(445,78),
         (470,67),(497,69),(518,53),(540,27),(553,0)],
        (253,9,5,3), [(190,13),(216,7),(247,6),(255,8),(261,12)], (275,30,1),
        [[(80,340),(300,340),(300,371),(80,371)],
         [(150,340),(195,403),(240,340)],[(236,355),(241,393),(247,389),(271,381),(277,350)]])
    p.neck(.052,.051,-.026,.85,1.009)
    ear = p.side.crop((180,100,400,300))
    for tile in p.atlas:
        tile.paste(ear,(400,545))
    p.ears([(209,78,3,230,244),(216,82,9,221,252),(231,85,13,216,257),
            (245,84,13,213,253),(261,80,10,216,239),(268,77,5,220,230)],10)

    # The underlayer recedes behind the temples and narrows into the neck.
    p.volume('underlayer', [
        (66,-47,52,166,291),(79,-72,76,128,321),(100,-93,96,107,341),
        (127,-99,101,110,351,29),(152,-102,102,139,355,42),
        (190,-105,105,165,358,49),(212,-109,109,196,358,41),
        (247,-98,98,237,347,24),(281,-77,77,248,318,12),
        (283,-41,41,267,301)],20,mode=(397,740))
    for tile in p.atlas:
        tile.paste((137,69,25),(386,725,408,760))

    # Longitudinal painted locks. Each ribbon has its own curved highlights
    # and warm reflected light, with darker pigment under the overlapping tips.
    v,u = np.mgrid[0:512,0:128]
    v,u = v/511, u/63.5-1
    swatches = []
    for j in range(6):
        a = u + .09*np.sin(v*6+j)
        light = .74-.58*u**2 + .17*np.exp(-((a+.24)/.35)**2)
        light += .06*np.sin(19*a+j)+.024*np.cos(41*a)
        light += .17*np.exp(-((a-.46)/.065)**2)-.18*np.exp(-((a+.64)/.055)**2)
        light += .27*np.exp(-((v-.33-.06*np.sin(j+u*3))/.15)**2)
        light -= .39*(2*v-1)**2 + .05*(j%3)
        rgb = np.stack([np.interp(light,[0,.38,.78,1,1.25],c) for c in
                        [(78,162,237,255,255),(34,80,151,194,234),(10,23,52,100,171)]],-1)
        swatches.append(rgb)
    Image.fromarray(np.uint8(np.hstack(swatches))).save(F.picture('aldric_hair.png'))

    def lock(points, width, height, normal, j, steps=10, sides=6, tint=1):
        t = np.linspace(0,1,steps)
        path = p.world(spline(np.array(points,float),t))
        _,n,b = frames(path,normal)
        radius = k*np.interp(t,[0,.21,.46,.72,.89,1],[.36,.94,1,.76,.34,.006])
        a = np.arange(sides)*2*np.pi/sides
        offset = b[:,None]*np.cos(a)[:,None]*width + n[:,None]*np.sin(a)[:,None]*height
        grid = path[:,None]+offset*radius[:,None,None]
        uv = np.stack(np.broadcast_arrays((j+.5+.47*np.cos(a))/6,.01+.98*t[:,None]),-1)
        P = grid_tris(grid,wrap_u=True)
        U = grid_tris(uv,wrap_u=True)
        if (np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*grid_tris(offset,wrap_u=True).mean(1)).sum()<0:
            P,U = P[:,::-1],U[:,::-1]
        F.add('hair','head','Hair',P,corner_normals(P,125),U,np.full_like(P,tint),ao=.42)

    # Swept quiff and off-centre part. Roots meet under the gold band.
    front = (0,.18,1)
    lock([(-15,126,142),(-9,72,127),(19,45,152),(62,57,205),(99,103,285),
          (105,150,343),(74,199,382)],37,25, (.63,.72,.25),0,22,8)
    lock([(-16,123,130),(-6,83,116),(28,77,127),(68,103,172),
          (94,137,218),(110,170,265),(123,198,300)],32,23, (.6,.4,.72),3,19,8)
    lock([(-17,126,122),(2,86,119),(29,82,123),(55,110,127),
          (62,153,145),(51,179,133)],15,11,front,0,21)
    lock([(-20,122,141),(-36,84,116),(-71,83,156),(-105,109,219),
          (-116,155,275),(-109,189,332)],29,22,(-.6,.4,.72),1,14,8)
    lock([(-19,113,149),(-36,57,143),(-77,48,169),(-111,80,210)],10,8,front,3,11)
    for s in (-1,1):
        def wave(path,w,h,j,steps=11,normal=(1,0,0),tint=1):
            lock([(s*x,y,d) for x,y,d in path],w,h,np.array(normal)*[s,1,1],j,steps,6,tint)
        wave([(10,94,139),(41,70,165),(77,75,226),(102,106,278),
              (110,150,335),(88,191,361)],36,26,1,14,(1,.56,0))
        wave([(18,119,127),(50,89,148),(79,104,189),(105,142,244),
              (120,161,296)],26,19,3,12,(1,.2,.25))
        # Back, then the three tiers above and behind the ear.
        wave([(5,94,201),(27,69,274),(48,99,327),(40,170,358),
              (26,228,351),(19,265,319),(0,336,275)],47,27,2,14,(.4,.28,-1),.84)
        wave([(32,65,229),(70,83,296),(91,142,337),(87,194,361),
              (66,247,351),(29,334,287)],43,23,4,13,(.7,.25,-1))
        wave([(57,137,267),(87,192,291),(92,238,312),(79,286,309),(47,329,265)],34,21,5,11,(1,0,-.4),.84)
        wave([(68,164,255),(95,211,266),(112,252,280),(100,282,270),(69,305,232)],22,15,1)
        wave([(65,107,212),(108,143,260),(129,186,334),(143,224,364),
              (156,253,383),(146,273,365)],29,17,3,14)
        wave([(64,111,169),(111,158,224),(130,184,300),(136,222,349),
              (133,266,364),(106,302,330)],30,19,1,15)
        wave([(68,133,159),(105,172,211),(123,205,277),(129,236,314),
              (122,277,331),(86,318,297)],26,19,0,15)
        wave([(79,143,167),(104,184,190),(109,202,240),(116,205,282)],17,12,4,9)
        wave([(74,135,159),(89,175,191),(93,214,207),(85,244,205),(70,263,193)],16,11,2)
        wave([(63,126,156),(81,163,171),(87,205,183),(82,237,181),(67,257,172)],13,10,0)
        # Turn the fringe across the forehead into the temple.
        wave([(14,122,126),(36,95,111),(62,110,134),(82,151,173),
              (86,192,184),(75,248,178)],16,11,4,12,(.35,0,1))
    lock([(-17,122,134),(-42,96,104),(-65,110,99),(-78,132,135),(-87,171,180)],22,17,front,0,12)
    # A central curl fills the parting behind the high wave.
    lock([(-25,120,181),(-18,75,195),(2,45,214),(27,53,254),
          (48,94,305),(37,138,349)],31,16,(.12,.85,-.45),4,13)
    lock([(4,79,264),(-13,63,301),(-45,94,351),(-42,150,378),
          (5,202,384),(60,253,360)],32,15,(0,.3,-1),0,16)
    lock([(19,60,274),(46,76,321),(73,128,360),(78,185,367),
          (55,233,365),(-11,290,335)],27,17,(.2,.28,-1),3,14)
    # Circlet follows the forehead section. The slopes of the setting and
    # forehead agree so that the lower corner beds into the brow.
    x = np.linspace(-80,80,19)
    band = p.world(np.stack([x,150+.00045*x*x,110+.0061*x*x+6*np.exp(-(x/20)**4)],-1))
    F.add('circlet','head','Gold',*sweep(band,bar(12*k,7*k),[0,0,1]))

    def diamond(w,h,top,side,bottom):
        return [(0,153-h,top),(w,153,side),(0,153+h,bottom),(-w,153,side)]
    seat = diamond(17,30,121,116,111)
    edge = diamond(24,34,111,111,103)
    bevel = diamond(22,32,107,106,98)
    stone = diamond(17,25,106,102,97)
    gold = grid_tris(p.world([seat,edge,bevel,stone]),True,wrap_u=True)
    p.add('circlet_setting',gold,mat='Gold',crease=28)
    # Project the painted facets onto the four planes, leaving the surround in gold.
    for tile in p.atlas:
        tile.paste(p.sheet.crop((96,310,230,390)),(640,560))
    facet = np.array([[stone[i],(0,153,89),stone[(i+1)%4]] for i in range(4)])
    gem_uv = (facet[...,:2]-[0,153])*[1.02,1.01]+[739,606]
    p.add('circlet_gem',p.world(facet),gem_uv/1024,crease=8)
    for s in (-1,1):
        pos = p.world((82*s,155,142))
        normal = np.array([s*.53,0,.85])
        F.disc('circlet_stud','head','Gold',pos,normal,15*k,10*k,ring='Gold')
        boss = next(part for part in reversed(F.M.parts) if part["name"] == "circlet_stud_boss")
        xy = (boss['P']-pos) @ np.array([[.85,0],[0,-1],[-s*.53,0]])
        boss['mat'] = 'Skin'
        boss['uv'] = np.float32(([661.5,613.5]+xy*(.91/k))/1024)
        for y,d,w in [(99,279,9),(125,276,8)]:
            t = np.linspace(0,1,11)
            path = p.world(spline(np.array([(85*s,155,145),(116*s,154+(y-99)*.60,184),
                           (135*s,140+(y-99)*.84,225),(146*s,y+19,d-12),(155*s,y,d)]),t))
            scale = k*np.interp(t,[0,.27,.65,.88,1],[.55,1,1,.65,.02])[:,None]*[w,8]
            P,N = sweep(path,round_profile(6),[s*.86,.08,.51],scale=scale,crease=85)
            shadow = np.clip(-N[...,1]*1.5,0,1)**2
            F.add('circlet_wing','head','Ivory',P,N,col=1-shadow[...,None]*[.8,.89,.94],ao=.45)
    p.finish()
