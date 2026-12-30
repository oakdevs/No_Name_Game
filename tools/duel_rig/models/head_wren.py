"""Wren's portrait. Coordinates in the 430px profile, x toward her left."""
import numpy as np
from parts_profile import Profile
from parts_finery import small_leaf
from hair_paint import columns
from kit import frames, spline, grid_tris, sweep, bar, unit, v3


def head(F, H):
    scale = H.s * .103 / 98
    identity = [(0,0),(429,429)]
    p = Profile(F.M, 'wren', (210.5,457,.8), (232,179), H.place((0,.879,0))+v3(0,.014,0),
                scale, (255,196,163), (8,121,130), (identity,identity))
    p.face([
        (100,24,166,166,170,179,205,255),
        (130,59,165,165,168,176,205,285),
        (160,70,146,146,151,162,204,294),
        (180,72,126,126,133,151,204,294),
        (198,72,125,125,136,167,204,292),
        (209,71,126,127,138,170,204,290),
        (216,71,128,134,141,169,205,288),
        (222,71,129,137,147,177,206,286),
        (231,70,129,138,149,174,207,284),
        (239,70,126,135,148,174,208,281),
        (247,69,119,131,145,166,208,276),
        (255,68,111,128,139,162,209,271),
        (259,67,109,127,138,161,209,267),
        (263,66,110,126,137,161,209,263),
        (267,65,113,125,136,161,209,259),
        (271,64,119,124,135,161,209,256),
        (275,63,121,123,134,160,209,252),
        (279,62,120,122,133,159,209,248),
        (283,61,119,121,133,158,209,244),
        (286,60,120,122,134,158,208,239),
        (290,58,124,125,135,158,206,233),
        (293,56,123,124,135,158,205,227),
        (297,53,123,125,136,157,202,219),
        (302,49,127,128,137,156,198,211),
        (307,44,129,130,138,155,191,201),
        (313,37,129,130,137,153,182,192),
        (319,29,129,130,136,149,172,181),
        (324,21,131,132,136,145,162,173),
        (328,12,135,136,139,144,154,162),
        (330,3,141,142,143,145,146,148)],
        [(380,0),(395,48),(416,71),(440,84),(460,86),(480,74),(498,73),
         (513,72),(530,63),(550,44),(568,20),(580,0)],
        (269,9,5,3),[(195,12),(230,7),(260,6),(269,5),(281,13)],(290,19,1),
        [[(180,380),(241,380),(211,420)],[(110,394),(174,394),(119,448)],
         [(265,385),(321,385),(321,451)]])
    # Flatten the cornea across the iris, turning sharply at the outer lash.
    from kit import corner_normals
    face = F.M.parts[-1]
    P = face['P']
    x,y,d = np.moveaxis((P-p.origin)/[scale,-scale,-scale]+[0,232,179],-1,0)
    depth = np.interp(abs(x),[0,10,20,30,40,46,53,59,65,70],[129,137,144,146,149,152,164,177,191,205])
    weight = np.clip((26-abs(y-232))/14,0,1)*np.clip((205-d)/12,0,1)*np.clip(abs(x)/16,0,1)
    P[...,2] -= scale*weight*(depth-d)
    face['N'] = corner_normals(P,100)
    p.neck(.032,.031,-.042,.827,.971)
    p.paint(lambda r,g,b:(g>r+25)&(b>r+28),lambda r,g,b:(r>g+32)&(r>120))
    p.ears([(233,69,3,243,254),(237,72,6,235,261),(244,74,8,230,266),
            (252,74,9,226,268),(262,73,10,223,266),(272,71,10,221,260),
            (282,68,8,222,247),(288,65,4,225,236)],16)

    # Shadow mass under the sweeps. Recede behind the concha.
    # Keep the shadow cap quiet under the sculpted fringe.
    p.front[:430] = [6,126,136]
    p.volume('crown',[(72,-20,20,192,251),(81,-51,54,161,278),
        (99,-75,77,150,301),(121,-94,91,161,316),(149,-103,103,160,329),
        (163,-109,107,155,334),(174,-110,107,146,337,39),
        (193,-107,103,167,338,54),(218,-96,94,198,335,58),
        (231,-85,84,225,332,35),(251,-78,77,249,323),
        (275,-66,65,251,308),(294,-47,46,253,289),(307,-21,22,258,273)],32,tint=.87)
    columns(F.picture('wren_hair.png'),[
        ('#045258','#0096a1','#17bfc6','#099ba4'),
        ('#05626c','#11aeb5','#36d6d8','#45c9cd'),
        ('#066872','#19b2bc','#4be6e9','#d6ffff'),
        ('#034a53','#097a85','#15a2ae','#087280')],contrast=.15)

    # Each control station gives x, row, depth and the two lock radii.
    def curl(stations, strip=0, normal=(0,0,1), steps=14, sides=8):
        t = np.linspace(0,1,steps)
        a = spline(stations,t)
        path = p.world(a[:,:3])
        tangent, n, b = frames(path,normal)
        # Transport the frame around upturned tips, even where the
        # tangent points directly at the viewer.
        for j in range(1,steps):
            n[j] = unit(n[j-1] - tangent[j]*np.dot(n[j-1],tangent[j]))
            b[j] = np.cross(tangent[j],n[j])
        theta = np.arange(sides)*2*np.pi/sides
        u,v = np.cos(theta),np.sin(theta)
        rings = path[:,None]+scale*(
            b[:,None]*(np.maximum(.2,a[:,3:4])*u)[...,None] +
            n[:,None]*(np.maximum(.2,a[:,4:5])*v)[...,None])
        uv = np.stack([(strip+.5+.47*u+0*t[:,None])/4,.01+.98*t[:,None]+0*u],-1)
        tri = lambda g:grid_tris(g,wrap_u=True)
        P = tri(rings)
        Q = tri(uv)
        delta = P-tri(np.broadcast_to(path[:,None],rings.shape))
        if (np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*delta.mean(1)).sum()<0:
            P,Q = P[:,::-1],Q[:,::-1]
        # Collapse the last ring to one tip and discard the redundant
        # half of its quads. Close the buried root with a triangle fan.
        tip = np.linalg.norm(P-path[-1],axis=-1)<scale*.3
        P[tip] = path[-1]
        keep = tip.sum(1)<2
        fan = np.array([[0,j,j+1] for j in range(1,sides-1)])
        if np.dot(np.cross(rings[0,1]-rings[0,0],rings[0,2]-rings[0,0]),tangent[0])>0:
            fan = fan[:,::-1]
        p.add('curl',np.concatenate((P[keep],rings[0,fan])),
              np.concatenate((Q[keep],uv[0,fan])),'Hair',crease=110)

    # Nested waves. Each starts under the cap and turns forward over the band.
    curl([(51,128,237,11,12),(63,83,287,26,25),(52,52,272,20,18),
          (30,40,240,12,10),(18,51,213,0,0)],1,steps=22)
    curl([(37,136,235,12,15),(50,93,246,31,30),(23,70,216,27,25),
          (-20,61,178,17,17),(-41,43,165,11,10),(-36,23,177,5,5),(-9,15,202,0,0)],2,steps=26)
    curl([(25,158,217,9,10),(34,117,211,27,27),(5,90,181,27,26),
          (-44,97,145,22,20),(-86,101,126,16,16),(-104,78,119,8,8),(-94,52,130,0,0)],2,steps=26)
    curl([(12,157,190,7,9),(-3,120,173,22,24),(-50,111,147,21,20),
          (-95,117,134,17,17),(-127,107,127,13,12),(-139,91,119,6,6),(-135,73,130,0,0)],2,steps=25)
    curl([(-8,152,186,7,8),(-35,125,166,16,18),(-85,120,165,16,16),
          (-126,133,206,13,13),(-153,136,218,8,8),(-162,110,230,0,0)],2,steps=23)
    curl([(-18,155,153,5,5),(-55,177,145,10,10),(-97,193,175,14,13),
          (-135,202,190,11,11),(-149,201,187,6,6),(-156,185,179,0,0)],1,steps=19)
    curl([(-79,182,201,8,10),(-97,211,208,12,13),(-110,240,245,9,10),
          (-114,258,253,6,7),(-105,271,251,0,0)],1)
    for s in (-1,1):
        def wave(points, shade=0, steps=14):
            curl([(s*x,y,d,w,h) for x,y,d,w,h in points],shade,(s,0,0),steps)
        # Temple, swept over and under the circlet.
        wave([(49,150,167,13,11),(73,190,194,21,16),(84,224,214,19,15),
              (79,252,208,13,11),(61,277,187,0,0)],1)
        wave([(55,169,176,12,9),(73,200,199,13,11),(79,227,206,12,10),
              (74,250,193,8,7),(60,265,177,0,0)],1)
        wave([(77,171,193,13,9),(88,211,226,19,14),(82,244,233,11,10),(70,271,212,0,0)])
        wave([(74,157,198,14,13),(94,189,227,24,17),(99,218,261,20,16),(87,234,300,0,0)])
        wave([(70,144,187,13,15),(109,146,229,23,22),(120,168,278,23,20),
              (123,215,310,13,12),(112,245,292,0,0)],0,17)
        wave([(52,138,216,12,12),(86,111,264,23,24),(85,101,311,20,18),
              (90,108,348,14,12),(87,137,371,0,0)],1)
        wave([(53,133,181,12,16),(94,130,243,27,24),(107,147,299,29,21),
              (110,171,348,23,19),(108,181,382,12,11),(96,160,399,0,0)],1,19)
        wave([(74,115,255,11,13),(97,135,303,24,17),(102,174,346,20,17),
              (98,211,374,14,12),(83,241,367,0,0)])
        wave([(86,165,249,16,13),(99,185,298,27,21),(100,229,340,22,18),
              (87,254,346,12,11),(69,279,334,0,0)])
        wave([(67,183,262,11,12),(87,225,300,24,19),(80,265,310,20,15),
              (68,280,308,10,9),(64,298,313,0,0)],3)
        wave([(62,212,264,11,11),(78,249,283,18,15),(72,272,277,16,11),(66,294,242,0,0)],3)
        wave([(39,220,282,12,13),(51,260,304,23,20),(49,285,302,15,16),
              (48,295,302,8,9),(42,302,311,0,0)],3)
        for j in range(3):
            x = 5+29*j
            curl([(s*(x+6),95+7*j,257,7,7),(s*(x+15),131,319-6*j,27,24),
                  (s*(x+27),188,325-7*j,26,20),(s*(x+10),238,325-7*j,21,18),
                  (s*(x-7),280-10*j,320,0,0)],0,(0,0,-1),steps=10)
    curl([(0,212,293,15,10),(0,254,313,28,21),(0,281,313,20,17),(0,307,309,0,0)],3,(0,0,-1))

    curl([(-17,95,254,5,6),(-8,125,316,25,22),(8,169,328,26,17),
          (0,217,331,18,15),(-9,274,337,0,0)],0,(0,0,-1))

    curl([(58,147,215,7,9),(72,110,242,23,23),(66,83,231,21,20),
          (42,65,205,12,11),(18,62,178,0,0)],1,(.7,0,1),steps=21)

    curl([(30,157,183,9,9),(20,114,141,23,23),(-20,103,128,20,19),
          (-61,109,113,17,16),(-96,116,87,11,10),(-116,94,80,0,0)],1,steps=21)

    def band(a):
        return p.world(np.stack([(114+10*np.maximum(0,-np.cos(a)))*np.sin(a),200-39*np.cos(a)-17*np.maximum(0,-np.cos(a)),
                                 235-108*np.cos(a)+4*np.maximum(0,np.cos(a))**24+12*np.maximum(0,-np.cos(a))],-1))
    angles = np.linspace(0,2*np.pi,56,endpoint=False)
    out = np.stack([np.sin(angles),angles*0,np.cos(angles)],-1)
    F.add('circlet','head','Gold',*sweep(band(angles),bar(14*scale,7*scale,.3),out,closed=True,crease=40))
    for s in (-1,1):
        for angle,length,lift in [(12,55,.82),(36,54,.57),(138,49,.87),(162,44,.76)]:
            a = np.radians(s*angle)
            n = v3(np.sin(a),0,np.cos(a))
            t = unit(band(a+s*.03)-band(a))*(1 if angle<90 else -1)
            if angle<90:
                # Aim the blades back along the temple as well as outwards.
                t = v3(.89*s,0,-.92) if angle==12 else v3(.78*s,0,-1)
                n = unit(v3(.62*s,0,.79)) if angle==12 else unit(v3(.84*s,0,.54))
            for f in (-1,1):
                small_leaf(F,band(a)+n*scale*(8 if angle<90 else 5),t+v3(0,lift,0),n*f,
                           length*scale,9*scale,5*scale,region='head',name='laurel')
    # Closed bezel. Ease the lateral corners back so both facets of the
    # turquoise are visible edge on.
    def diamond(w,h,d,bevel):
        return p.world([(0,161-h,d+6),(w,161,d+bevel),(0,161+h,d-6),(-w,161,d+bevel)])
    rings = [diamond(23,34,123,11),diamond(25,36,119,12),
             diamond(23,34,118,9),diamond(18,26,118,5)]
    for outer,inner in zip(rings,rings[1:]):
        p.add('setting',grid_tris(np.array([outer,inner]),True,wrap_u=True),mat='Gold',crease=20)
    for ring,mat,d,reverse in [(rings[0],'Gold',130,False),(rings[-1],'Gem',106,True)]:
        fan=np.array([[q,r,p.world((0,161,d))] for q,r in zip(ring,np.roll(ring,-1,0))])
        p.add('diadem',fan[:,::-1] if reverse else fan,mat=mat,crease=10)
        if mat=='Gem':
            F.M.parts[-1]['col'] *= np.array([.93,.46,.65,1.12])[:,None,None]
    # A thin folded gold lip along the forward ridge of the stone.
    spine = p.world([(0,127,124),(0,135,123),(0,161,105),(0,187,111),(0,195,112)])
    F.add('bezel_lip','head','Gold',*sweep(spine,bar(1.65*scale,3.7*scale,.22),
                                           v3(0,0,1),crease=35))
    # Reinforce the dark lash in the eye patch on all four tiles.
    from PIL import Image
    for tile in p.atlas:
        patch = np.asarray(tile.crop((109,340,275,380)),float)
        darkness = np.clip((106-patch.max(axis=2))/55,0,1)
        patch *= 1-.48*darkness[...,None]
        tile.paste(Image.fromarray(patch.astype('uint8')),(109,340))
    p.finish()
