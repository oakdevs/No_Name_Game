"""Leona in the 430-pixel profile coordinate system."""
import numpy as np
from PIL import Image
from face_drawn import pick
from kit import frames, grid_tris, spline, unit, v3, sweep, round_profile
from parts_profile import Profile
from pathlib import Path
from parts_props import turned_piece
from hair_paint import ribbons


def build_head(F, H):
    scale = H.s * .120 / 104
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'leona', (219,381,104/116.5), (198,168),
                H.place((0,.879,0)) + v3(0,.029,0), scale, (251,143,68), (31,33,26), (identity,identity))
    p.face([
        (80,22,160,160,162,171,200,243),
        (104,56,131,131,140,162,198,268),
        (129,68,113,113,121,150,196,283),
        (150,71,108,108,116,144,192,285),
        (167,72,108,108,115,143,190,283),
        (178,72,109,110,116,144,189,280),
        (187,72,111,114,123,153,187,277),
        (198,71,111,116,126,155,185,272),
        (205,70,107,113,122,148,183,268),
        (212,69,99,110,118,143,181,264),
        (218,68,89,108,116,141,181,260),
        (222,67,86,107,116,141,181,257),
        (227,66,87,106,116,142,182,254),
        (232,65,91,105,116,143,182,250),
        (237,64,97,104,115,143,181,246),
        (242,63,98,103,114,143,180,241),
        (248,61,94,99,111,143,179,235),
        (252,59,93,97,110,143,178,230),
        (257,56,98,100,111,143,176,224),
        (262,53,96,98,111,142,173,216),
        (267,49,98,100,112,141,170,207),
        (272,44,103,104,114,139,165,197),
        (279,38,102,104,113,134,157,184),
        (287,29,101,102,109,124,145,168),
        (294,21,102,103,107,118,132,150),
        (299,13,106,106,109,114,122,134),
        (302,2,112,112,113,114,115,117)],
        [(302,0),(316,24),(333,54),(345,69),(360,75),(380,74),(394,71),
         (412,69),(425,66),(449,58),(470,45),(490,24),(498,0)],
        (232,10,5,6),[(175,14),(203,7),(225,9),(235,7),(247,16)],(257,21,1.3),
        exceptions=[[(134,290),(216,290),(213,336),(213,355),(180,341),(161,331),(133,351)],
                    [(242,292),(292,292),(292,335),(277,324),(261,332),(270,312)]])
    face = F.M.parts[-1]
    # Use a larger island for the face, keeping the ear and swatches separate.
    face['uv'] = (face['uv']*1024*[2,2]+[108,-435])/1024
    p.neck(.032,.034,-.030,.834,.984)
    # Use the profile painting for the concha. A rounded outer surface keeps
    # the helix proud of the hair without turning the ear inside out.
    ear_rows = [(198,72,6,219,239),(203,76,9,212,246),(214,80,11,207,253),
            (224,81,11,205,251),(235,78,10,205,244),(246,69,8,208,231),
            (252,66,5,212,221)]
    # The braid crosses the front rim in the drawing. Fit only the
    # exposed portion to each section so no braid or mask edge is baked in.
    ey,ed = np.mgrid[190:260,196:260]
    levels,_,_,start,end = np.array(ear_rows).T
    lo = np.interp(ey,levels,start)
    hi = np.interp(ey,levels,end)
    u = np.clip((ed-lo)/(hi-lo),0,1)
    sy = np.interp(ey,levels,[205,208,215,224,234,242,247])
    near = np.interp(ey,levels,[225,223,223,222,222,221,220])
    far = np.interp(ey,levels,[239,244,250,248,242,232,225])
    concha = pick(np.asarray(p.side,float),sy,near+(far-near)*u)
    for tile in p.atlas:
        tile.paste(Image.fromarray(np.uint8(concha)),(416,635))
        tile.paste(p.hair,(400,0,432,32))
    for sign in (-1,1):
        p.volume('ear',[(y,sign*x-r,sign*x+r,d,e) for y,x,r,d,e in ear_rows],12)
        ear = F.M.parts[-1]
        ear['uv'] += np.array([-180,445])/1024
        ear['col'] *= 1.14
    # Dark continuous undercoat, kept inside the large sweeps.
    p.volume('undercoat',[
        (57,-40,37,160,240),(74,-68,60,155,282),(101,-86,76,144,304),
        (133,-95,79,133,318,17),(168,-96,78,159,318,50),
        (196,-95,74,194,320,53),(225,-88,70,229,311,33),
        (252,-84,70,236,311,24),(272,-67,66,236,296,25),
        (290,-49,49,242,275,14),(300,-22,22,245,265)],n=20,mode=(416,16),tint=.8)
    # Restore contrast in the fine, dark lashes after texture filtering.
    v,u = np.mgrid[286:499,98:286]
    for i,tile in enumerate(p.atlas):
        panel = np.array(tile.crop((98,286,286,499)),float)
        # Feather away the ends of the painted cheek curl and forelock.
        cheek = np.clip((137-u)/7,0,1)*np.clip((10-abs(v-396))/6,0,1)
        brow = np.clip((332+.44*(u-180)-v)/3,0,1)*np.clip((191-u)/7,0,1)
        mask = np.maximum(cheek,brow if i<2 else 0)
        panel += (p.skin-panel)*mask[...,None]
        dark = np.clip((150-panel[...,0])/90,0,1)
        panel *= 1-.23*dark[...,None]
        tile.paste(Image.fromarray(panel.astype('uint8')),(98,286))
    drawings = Path(__file__).parent/'drawn'
    profile = np.asarray(Image.open(drawings/'profile_leona.png').convert('RGB'),float)
    for i,tile in enumerate(p.atlas):
        patch = tile.crop((0,234,384,503)).resize((768,538),Image.Resampling.BICUBIC)
        rgb = np.array(patch,float)
        v,u = np.mgrid[:538,:768]
        x = (u/2-192)*p.ratio
        y = (v/2+234-360)*p.ratio+198
        if i==0:
            # Map the arch and liner through the brow and canthus stations.
            d = np.interp(abs(x),[0,10,20,32,40,52,60,65,69],[106,111,120,129,136,148,156,164,177])
            paint = pick(profile,y*len(profile)/430,d*len(profile)/430)
            mask = np.interp(abs(x),[8,14,65,68],[0,1,1,0])*np.interp(y,[155,161,208,212],[0,1,1,0])
            # Keep the frontal iris and shade the arch independently.
            # Sample the original lower lid once to avoid a doubled edge.
            front = pick(np.asarray(p.sheet.crop((0,0,384,768)),float),381+(y-198)/p.ratio,219+x/p.ratio)
            lid = np.interp(abs(x),[15,22,53,59],[0,1,1,0])*np.interp(y,[180,186,205,210],[0,1,1,0])
            rgb += (front-rgb)*lid[...,None]
            arch = np.clip((187-y)/5,0,1)
            wing = np.clip((abs(x)-48)/10,0,1)*np.clip((200-y)/5,0,1)
            mask *= arch + (1-arch)*wing
            mask *= np.clip((y-153-np.maximum(0,abs(x)-49)*.82)/3,0,1)
            mask *= np.clip((y-170+np.maximum(0,abs(x)-14)*.82)/4,0,1)
            pupil = ((abs(x)-33)/3.3)**2+((y-198)/5.3)**2
            rgb += ([15,7,4]-rgb)*np.clip((1.25-pupil)*2,0,1)[...,None]
            rgb += (paint-rgb)*mask[...,None]
        tile.paste(Image.fromarray(np.uint8(np.clip(rgb,0,255))),(108,33))
    p.finish()


    light = ('#181913','#282921','#93958b','#4c5046')
    shade = ('#12130e','#191b15','#5d6255','#35392f')
    ribbons(F.picture('leona_hair.png'), [light,shade]*4, shine=.91, dark=.87)
    # Each fourth coordinate is the local radius. Transport a continuous
    # pigment band around the bend, including the return side of the curl.
    def curl(path, normal=(0,0,1), strip=0, depth=.83, steps=13, sides=6, braid_strand=False):
        t = np.linspace(0,1,steps)
        q = spline(path,t)
        if not braid_strand:
            q[:,0] *= 1.055
        c = p.world(q[:,:3])
        tangent,n,b = frames(c,normal)
        # Parallel transport keeps the highlighted band from folding over
        # where a lock turns through the starting normal.
        for j in range(1,len(c)):
            axis = np.cross(tangent[j-1],tangent[j])
            cross = np.cross(axis,n[j-1])
            n[j] = unit(n[j-1]+cross+np.cross(axis,cross)/(1+tangent[j-1]@tangent[j]))
        b = np.cross(tangent,n)
        a = np.arange(sides)*2*np.pi/sides
        r = np.maximum(q[:,3],.28)*scale
        g = c[:,None]+r[:,None,None]*(b[:,None]*np.cos(a)[None,:,None]+
                                       n[:,None]*depth*np.sin(a)[None,:,None])
        u,v = np.meshgrid((strip+.5+.46*np.cos(a))/8,.01+.98*t)
        tri = lambda grid: grid_tris(grid,True,wrap_u=True)
        p.add('curl',tri(g),tri(np.stack((u,v),-1)),'Hair',crease=125)

    # Off-centre part and hooked fringe above the right eyebrow.
    curl([(19,132,142,10),(7,104,134,20),(-10,94,109,23),(-28,106,87,21),(-35,132,81,18),(-31,157,87,13),(-10,178,107,0)],(1,0,.2),steps=21,sides=9)
    curl([(17,135,132,3),(4,130,104,4),(-11,146,97,3),(-9,168,104,0)],steps=9,sides=5)
    curl([(16,129,143,12),(-8,79,122,28),(-51,85,120,27),(-87,128,122,31),
          (-111,165,109,22),(-138,176,104,14),(-152,164,107,8),(-151,141,114,0)],steps=18)
    curl([(12,112,158,14),(-25,64,132,28),(-67,65,113,23),(-114,89,116,20),(-141,87,132,11),(-155,68,148,0)],strip=2)
    curl([(12,106,162,15),(-16,67,151,25),(-60,52,158,22),(-97,49,130,12),(-112,27,123,0)],strip=4)
    curl([(-32,86,156,16),(-91,103,135,21),(-138,127,118,22),(-166,121,93,11),(-170,99,81,0)],strip=1)
    curl([(18,114,153,10),(46,65,193,23),(46,30,201,14),(27,20,189,8),(15,23,170,0)],strip=6)
    curl([(-28,70,152,18),(-69,93,146,30),(-102,145,162,35),
          (-129,166,168,23),(-167,159,143,14),(-172,181,140,8),(-165,195,150,0)],(-.72,0,1),strip=3)
    curl([(16,136,144,5),(22,94,136,25),(12,67,173,31),
          (-10,57,220,30),(-28,70,264,23),(-23,114,312,0)],(1,.1,0),steps=14)
    curl([(13,119,146,12),(-6,71,143,24),(-26,60,115,21),
          (-43,68,97,13),(-56,94,90,0)],(1,0,0),strip=2,steps=15)
    # Left temple. One small return curl, then three overlapping waves.
    curl([(19,127,127,4),(38,127,131,5),(46,142,125,4),(38,155,115,0)],steps=9,sides=5)
    curl([(17,136,127,6),(49,133,157,23),(76,163,178,23),(105,178,220,21),(132,184,259,12),(143,170,276,0)],
         (.75,.1,.85),steps=16)
    curl([(15,125,131,16),(55,111,167,25),(87,130,205,24),(106,151,230,15),(130,164,252,0)],(.65,0,1),strip=2)
    curl([(16,113,157,10),(59,83,222,24),(94,95,274,23),(119,126,308,19),(139,132,342,10),(146,108,354,0)],(.75,0,1),strip=4)
    for s in (-1,1):
        side = (s,.1,.18)
        curl([(69*s,160,192,12),(77*s,196,192,17),(79*s,217,177,16),(71*s,227,161,9),(59*s,225,150,0)],side,strip=1)
        # Sweeps from the part to the occiput.
        curl([(10,110,161,12),(36*s,62,226,25),(56*s,53,270,22),(64*s,69,302,14),(70*s,86,320,0)],side,strip=2)
        curl([(13,112,163,10),(62*s,80,223,25),(88*s,83,279,26),(101*s,115,322,21),(105*s,125,353,14),(100*s,92,372,0)],side,strip=3)
        curl([(45*s,116,174,12),(91*s,110,228,24),(109*s,135,266,23),(124*s,148,313,19),(128*s,131,342,0)],side)
        curl([(71*s,125,224,14),(102*s,146,277,27),(116*s,166,324,24),(125*s,179,372,17),(128*s,169,391,10),(122*s,147,394,0)],side,strip=5)
        curl([(80*s,143,209,15),(114*s,166,258,26),(135*s,182,303,20),
              (160*s,209,334,13),(163*s,229,335,7),(151*s,245,328,0)],side)
        curl([(83*s,164,230,15),(104*s,198,264,21),(117*s,235,286,21),
              (115*s,255,317,13),(100*s,260,336,6),(93*s,254,344,0)],side,strip=4,steps=16)
        curl([(71*s,191,248,15),(87*s,236,254,19),(87*s,263,260,15),
              (74*s,280,274,10),(58*s,283,295,0)],side,strip=3)
        for x,d,y in [(68,250,295),(40,265,310),(13,286,308)]:
            curl([(x*s,214,d,14),((x+5)*s,258,d+2,18),((x+16)*s,y-34,d+18,15),
                  ((x+18)*s,y-13,d+22,9),((x+6)*s,y,d+5,0)],(s*.55,0,-1),strip=1,steps=11)
        # Staggered hooks break the back silhouette at different depths.
        curl([(0,76,223,15),(39*s,108,302,33),(65*s,153,349,29),
              (101*s,185,370,21),(121*s,213,378,20),(124*s,250,383,13),(112*s,275,364,0)],(s*.45,0,-1),steps=17)
        curl([(0,90,251,15),(28*s,129,315,30),(43*s,189,345,24),
              (67*s,236,347,21),(84*s,277,353,15),(66*s,305,336,0)],(s*.45,0,-1),strip=3)
        curl([(0,98,257,15),(13*s,167,315,27),(15*s,229,320,21),
              (35*s,266,312,17),(45*s,298,320,12),(27*s,322,307,0)],(s*.45,0,-1),strip=2)
    curl([(0,76,265,14),(-21,119,324,30),(-35,162,359,29),(-22,218,364,21),
          (6,247,366,12),(29,251,352,0)],(0,0,-1),strip=4)
    curl([(14,67,236,13),(32,104,320,30),(41,141,360,25),(68,181,367,16),
          (103,193,355,9),(120,185,336,0)],(0,.2,-1),strip=1)
    # Laurel, following the diagonal ridge of the right-hand fringe.
    stem = p.world(np.array([(-119,177,90),(-107,160,86),(-94,141,94),(-78,116,92),(-58,87,94)])*[1.055,1,1])
    F.add('laurel_stem','head','Gold',*sweep(stem,round_profile(5)*.0017,(0,0,1)))
    for j in range(4):
        for sign in ((-1,1) if j<3 else (0,)):
            a = stem[j]+sign*(stem[j+1]-stem[j])*.09
            b = a+unit(v3(.50+.54*sign,.89-.32*sign,-.13))*scale*(37 if sign else 43)
            path = spline([a,(a+b)*.5+v3(0,.001,.003),b],np.linspace(0,1,6))
            radii = scale*np.array([1,5,7,6,4,.25])[:,None]*[1,.48]
            F.add('laurel','head','Gold',*sweep(path,round_profile(4),(0,0,1),scale=radii,crease=40))
            leaf = F.M.parts[-1]
            across = (leaf['P']-a)@unit(np.cross(b-a,v3(0,0,1)))
            leaf['col'] = 1.23-np.clip(across[...,None]/(.006),0,1)*v3(.43,.7,.9)

    # Three continuous interlacing strands. Twice the frequency in the
    # normal direction puts each strand alternately over and under.
    region = 'dyn:hairbraid0'
    t = np.linspace(0,1,32)
    way = spline([(84,182,209),(91,224,206),(90,260,208),(89,298,209)],t)
    for i in range(3):
        phase = 2*np.pi*(t*1.62+i/3)
        strand = way + np.sin(phase)[:,None]*[3,0,-5.4]+np.sin(2*phase)[:,None]*[4,0,2.2]
        curl(np.column_stack((strand,7.3-.6*t)),(1,0,.5),i,1,len(t),6,braid_strand=True)
        braid = F.M.parts[-1]
        braid['region'] = region
        braid['share'] = np.clip((1.005-braid['P'][...,1])/.064,0,1)
    c = p.world(way[-1])
    down = v3(0,-1,0)
    turned_piece(F,'tassel_knob',region,'Gold',scale*np.array([(4,0),(10,4),(12,11),(9,19),(6,21)]),c,down,12,crease=60)
    turned_piece(F,'tassel',region,'Gold',scale*np.array([(6,18),(13,26),(19,38),(22,48),(14,50),(1,51)]),c,down,16,crease=50)
    brush = F.M.parts[-1]
    x,y,z = (brush['P']-c).transpose(2,0,1)
    flutes = (.5+.5*np.cos(8*np.arctan2(z,x)))[...,None]
    brush['col'] = 1.65-flutes*v3(.77,1.2,1.4)
