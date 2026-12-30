"""Vexis. Coordinates are measured on the 430 square side portrait."""
import numpy as np
from PIL import Image
from kit import spline, grid_tris, frames
from parts_profile import Profile


def build_head(F, H):
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'vexis', (234,375,100/122), (196,193),
                H.place((0,.879,0)), H.s*.00103, (250,181,129),
                (134,94,123), (identity,identity))
    p.face([
        (85,25,137,137,141,153,182,224),
        (113,61,117,117,124,144,186,256),
        (132,67,107,107,115,140,187,268),
        (151,69,99,99,108,136,186,269),
        (169,69,91,91,102,132,184,267),
        (181,69,88,95,109,135,181,264),
        (187,69,90,100,111,136,180,261),
        (193,68,94,105,112,136,180,258),
        (198,68,95,105,112,136,180,255),
        (203,68,92,104,112,136,180,252),
        (209,67,88,100,111,136,180,248),
        (216,66,82,94,108,137,179,243),
        (225,64,74,93,108,137,178,235),
        (229,63,72,92,108,137,178,231),
        (232,62,74,92,108,137,178,227),
        (236,61,79,92,108,137,178,222),
        (240,60,86,92,108,137,178,215),
        (243,59,87,92,109,137,178,207),
        (248,58,92,95,110,138,177,199),
        (252,56,87,91,110,138,176,193),
        (255,54,95,97,111,138,175,188),
        (258,52,91,94,112,138,173,183),
        (262,50,90,93,111,136,170,178),
        (266,46,97,98,110,133,162,170),
        (270,42,97,98,109,130,155,163),
        (279,32,96,98,106,121,138,145),
        (287,22,96,97,102,112,122,129),
        (292,15,98,99,102,108,115,120),
        (295,9,102,102,104,108,111,114),
        (296,1,108,108,108,109,109,110)],
        [(310,0),(325,45),(350,76),(364,79),(383,74),(414,68),(442,60),(475,32),(494,0)],
        (236,7,4,3),[(180,12),(199,6),(226,5),(233,6),(243,10)],(255,24,1),
        [[(140,282),(253,282),(247,322),(214,371),(184,352),(154,364)],
         [(275,286),(340,295),(335,422),(311,408),(309,360)]])
    p.neck(.044,.039,-.029,.84,.966)
    p.paint(lambda r,g,b:b>g+8,lambda r,g,b:(r>g+29)&(g>b+10))
    p.ears([(187,68,3,203,217),(192,71,8,196,225),(201,73,10,190,230),
            (212,73,10,187,229),(222,72,9,184,224),(235,69,8,185,212),
            (242,65,5,192,205)],10)
    # The dark core stops above the nape. The separate waves overlap below it.
    p.volume('underhair',[(46,-25,25,165,224),(67,-67,67,119,269),
             (107,-91,91,112,296),(132,-94,94,119,308,22),
             (158,-94,94,128,308,44),(183,-87,87,163,302,53),
             (203,-76,76,198,296,24),(223,-54,54,231,280)],8,mode=(950,510))
    # Pull the inner lid down and keep the amber centre on the
    # flatter part of the orbital section. Raise the outer smile.
    from face_drawn import pick
    yy,xx = np.mgrid[:710,:384]
    u = np.abs(xx-192)
    for i, tile in enumerate(p.atlas[:3]):
        src = np.asarray(tile)[:710,:384].astype(float)
        if i == 0:
            eye = np.clip((u-4)/7,0,1)*np.clip((78-u)/10,0,1)
            eye *= np.clip((379-yy)/9,0,1)*np.clip((yy-302)/15,0,1)
            # Map the brow and lash separately so the gap follows
            # the diagonal of the drawing throughout the socket.
            inner = np.interp(u,[12,23,40,65],[360,356,345,329])
            lash = np.interp(u,[12,23,40,65],[369,364,354,346])
            lift = np.interp(u,[15,28,45,65],[3,3,2,-1])
            blend = np.clip((yy-inner+6)/(lash+lift-inner+6),0,1)
            shift = -6*(1-blend) + blend*lift
            mask = np.exp(-((yy-433)/14)**6-(u/46)**8)
            y = yy-shift*eye + mask*(2+10*np.minimum(1,(u/35)**3))
            x = xx-.18*(xx-192)*mask + np.sign(xx-192)*eye*blend*np.interp(u,[18,27,43,57,68],[0,0,6,2,0])
            # The portrait fringe hides his right eyebrow. Sample
            # the exposed brow across the centre for the uncovered area.
            mirror = np.clip((362-yy)/8,0,1)*np.clip((yy-298)/17,0,1)
            mirror *= np.clip((192-xx)/10,0,1)
            rgb = pick(src,y,x)
            rgb += mirror[...,None]*(pick(src,y,384-x)-rgb)
            rgb -= mask[...,None]*np.clip((168-rgb[...,1:2])*.9,0,72)
        else:
            # Leave a dark lip margin around the enamel and tongue.
            mask = np.clip((u-18)/-12,0,1)*np.exp(-((yy-435)/23)**8)
            rgb = pick(src,yy+mask*(yy-435)*.13,xx)
            edge = np.clip((np.abs(yy-435)-(7 if i==1 else 11))/4,0,1)
            rgb *= 1-.48*(mask*edge)[...,None]
            # Carry the lower lip and its shadow down on the open tile.
            if i == 2:
                lower = np.clip((yy-437)/10,0,1)*np.clip((480-yy)/16,0,1)
                lower *= np.clip((41-u)/17,0,1)
                rgb = pick(rgb,yy-6*lower,xx)
        tile.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))))
    p.finish()

    # A continuous wrap around each wave, with a pale ridge and a plum underside.
    v,u = np.mgrid[0:512,0:512]/511
    phase = 2*np.pi*(u-.5) + .15*np.sin(7*v)
    shade = .5+.5*np.cos(phase)
    shade = .58*shade**2.6+.42*np.clip((shade-.77)*12,0,1)
    shade *= .80+.20*np.sin(np.pi*v)
    shade += .09*np.exp(-((np.cos(phase)-.85)/.11)**2)
    dye = np.array([67,40,66])+shade[...,None]*[177,168,163]
    Image.fromarray(np.uint8(np.clip(dye,0,255))).save(F.picture('vexis_hair.png'))

    def wave(points, normal, tone=1, hanging=False, steps=16, sides=7, extend=True):
        # Each knot gives lateral offset, height, depth, radius.
        t = np.linspace(0,1,round(.89*steps))
        path = spline(points,t)
        if hanging and extend:
            # Give the roots room above the collar and space out the
            # flowing lower sections without stretching the high locks.
            path[:,2] += np.interp(path[:,1], [145,190,222,255,290,329,370,420,467],
                                    [0,14,19,12,-9,-16,-3,-7,-12])
            path[:,1] += np.interp(path[:,1], [155,210,255,307,360,420,467],
                                    [0,-9,1,35,48,44,49])
        c = p.world(path[:,:3])
        # A fixed light direction can line up with a tangent and flip
        # adjacent rings. Smooth the twist in a transported frame.
        tangent,axis,other = frames(c)
        angle = np.unwrap(np.arctan2(other @ normal,axis @ normal))
        for _ in range(3):
            angle = np.convolve(np.pad(angle,1,mode='edge'),[.25,.5,.25],'valid')
        n = axis*np.cos(angle[:,None])+other*np.sin(angle[:,None])
        b = np.cross(tangent,n)
        a = np.linspace(-np.pi,np.pi,sides+1)[None,:,None]
        radius = np.maximum(0,path[:,3])*p.scale
        radius[[0,-1]]=0
        rings = c[:,None]+radius[:,None,None]*(n[:,None]*np.cos(a)+b[:,None]*np.sin(a))
        uv = np.stack(np.meshgrid(np.linspace(.002,.998,sides+1),.005+.99*t),-1)
        P,T = grid_tris(rings),grid_tris(uv)
        keep = np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=1)>1e-11
        p.add('wave',P[keep],T[keep],'Hair',tone,'hair0' if hanging else None)

    # Nape. Cross sections from the occiput to the inside of the hanging
    # waves. The shoulder feathers sit higher than the centre of the ruff.
    from kit import corner_normals
    rows = [
        # depth, top, width, lower edge at cheek, quarter and centre
        (208,199,48,254,251,247),
        (238,177,65,269,267,261),
        (259,166,78,269,268,284),
        (285,166,77,265,266,266),
        (305,175,75,265,272,270),
        (329,183,75,273,290,302),
        (351,195,78,289,291,305),
        (375,213,80,304,305,323),
        (384,221,79,315,317,334),
        (400,231,77,354,359,408),
        (432,246,62,391,389,418)]
    rings, tex = [], []
    for d,top,w,edge,quarter,mid in rows:
        # Two broad ridges on each cheek with a recessed line between.
        side = [(.76*w,top),(.97*w,.71*top+.29*edge),
                (1.09*w,.54*top+.46*edge),(.91*w,.39*top+.61*edge),
                (1.02*w,.23*top+.77*edge),(.94*w,edge-5),
                (.81*w,edge),(.48*w,quarter),(0,mid)]
        section = side + [(-x,y) for x,y in side[-2::-1]]
        rings.append([(x,y,d-({259:9,285:14}.get(d,0) if x==0 else 0)+max(0,245-d)*max(0,249-y)*.009) for x,y in section])
        u = [.08,.32,.50,.14,.46,.28,.1,.06,.01]
        tex.append([(a,(d-207)/226) for a in u+u[-2::-1]])
    rings = p.world(rings)
    def closed(grid):
        grid = np.asarray(grid)
        ends = [np.stack([np.repeat(row.mean(0)[None],len(row),0),row,
                          np.roll(row,-1,axis=0)],1) for row in (grid[0],grid[-1])]
        return np.concatenate([grid_tris(grid,wrap_u=True),ends[0][:,::-1],ends[1]])
    skin = closed(rings)
    # Follow the head under the ear, blending to the chest where the
    # hair rests on the fur, so the collar can rise during a forward bend.
    share = np.clip((skin[...,1]-.925)/.069,0,1)
    p.model.add('nape','neck','Hair',skin,corner_normals(skin,80),closed(tex),
                np.full_like(skin,.64),ao=.28,share=share)

    # Parting, lifted crest and the forward curl on his right.
    wave([(22,146,143,0),(31,100,140,30),(20,70,162,34),
          (-12,50,219,35),(-48,62,269,27),(-63,106,306,0)],(.25,1,.6),steps=24,sides=10)
    wave([(20,129,124,0),(1,86,117,23),(-31,63,148,26),
          (-66,63,202,23),(-91,101,261,0)],(-.55,1,.4),steps=17)
    wave([(19,131,123,0),(7,94,108,26),(-26,81,93,28),
          (-65,95,73,28),(-106,111,68,18),(-128,91,76,11),(-128,60,95,0)],(0,.5,1),steps=23,sides=9)
    wave([(18,123,122,0),(8,102,98,21),(-25,97,73,25),(-59,124,60,24),
          (-88,142,70,20),(-128,147,95,0)],(-.4,.35,1),steps=18)
    wave([(18,127,120,0),(6,116,95,17),(-24,136,77,23),(-65,139,83,19),
          (-104,147,107,16),(-121,178,140,14),(-110,212,163,0)],(-.5,.25,1),steps=20,sides=8)
    wave([(8,119,110,0),(4,119,90,13),(-12,135,83,12),(-28,163,89,0)],(0,0,1),steps=14)
    wave([(21,124,123,0),(5,103,90,17),(-26,105,63,22),(-63,143,48,18),
          (-76,181,54,12),(-77,215,75,0)],(-.5,.25,1),steps=24,sides=10)
    for s in (-1,1):
        def lock(knots,axis=(.81,.77,.1),*args,**kw):
            wave([(s*x,y,d,r) for x,y,d,r in knots],(s*axis[0],*axis[1:]),*args,**kw)
        # The high swept-back wave and two smaller tiers above the ear.
        lock([(18,133,119,0),(43,100,133,28),(62,73,194,30),(71,79,238,34),
              (81,108,286,34),(97,112,332,23),(106,82,367,0)],steps=22,sides=8)
        lock([(18,133,119,0),(56,108,144,22),(80,106,184,28),
              (99,130,228,29),(112,151,274,19),(124,161,330,0)],steps=18)
        lock([(18,133,119,0),(58,118,132,22),(83,135,171,23),
              (103,166,204,21),(119,185,243,12),(129,213,262,0)])
        lock([(44,123,123,0),(70,133,148,16),(87,151,182,17),
              (100,160,220,12),(111,153,262,0)],steps=13)
        lock([(18,134,119,0),(49,122,128,16),(65,149,157,17),
              (73,181,166,13),(68,203,159,8),(59,218,146,0)],(.85,.1,.65))
        lock([(67,144,169,0),(81,175,193,15),(78,208,185,12),(68,231,173,6),(61,243,163,0)],
             (.9,0,.6),.83,steps=12)
        # The near lock sweeps over the darker nape into the long mane.
        lock([(56,161,232,0),(72,199,255,21),(79,211,284,22),
              (83,211,319,19),(84,231,356,18),(79,253,383,14),(73,281,412,0)],
             (.97,.18,.25),.80,True,9,6,extend=False)
        # The lower waves turn out over the fur before dropping behind it.
        lock([(68,114,213,0),(90,146,278,26),(109,171,323,27),(120,183,370,26),
              (130,198,412,17),(126,235,454,0)],(.95,.6,-.2),.94,True,19)
        lock([(68,151,236,0),(85,188,285,28),(98,211,343,33),
              (111,223,403,29),(122,265,448,21),(122,302,460,13),(111,341,450,0)],
             (.97,.45,-.35),.76,True,21)
        lock([(56,174,230,0),(77,201,291,25),(93,232,353,30),
              (103,256,409,30),(107,280,459,26),(109,316,490,20),(106,343,499,13),(128,365,475,0)],
             (.97,.4,-.35),.76,True,24)
        lock([(42,174,232,0),(66,196,297,25),(79,228,366,28),(87,268,430,28),
              (88,319,456,24),(90,371,449,18),(81,402,456,11),(103,420,478,0)],
             (1,.32,.25),.86,True,23)
        lock([(18,68,214,0),(31,95,265,37),(48,131,351,40),
              (58,185,355,40),(56,230,399,38),(50,279,449,30),(39,375,467,0)],
             (.55,.3,-1),.74,True,20)
    wave([(-2,87,226,0),(-22,136,320,35),(-14,194,387,39),(14,242,424,34),
          (23,292,450,34),(-15,351,461,33),(-44,409,447,18),(3,476,432,0)],
         (0,.35,-1),.84,True,26,9)
