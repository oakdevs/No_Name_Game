"""Sigrun. Measurements in a 690 square profile, x across, y down, d back."""
import numpy as np
from PIL import Image, ImageDraw
from kit import grid_tris, corner_normals, spline, frames, unit, sweep, round_profile
from parts_profile import Profile
from parts_frost import long_crystal, tail_ring


def head(F, H):
    scale = H.s * .103 / 155
    registration = [(0, 0), (690, 430)]
    skin = (248, 197, 177)
    p = Profile(F.M, 'sigrun', (248,443,155/120), (345,236),
                H.place((0,.91593,.010)), scale, skin, (75,61,145),
                (registration, registration))
    p.face([
        (193,52,190,190,200,224,265,328),
        (224,94,158,158,169,199,267,362),
        (255,107,139,139,148,186,270,382),
        (285,111,126,126,139,177,274,392),
        (311,111,121,123,138,182,276,395),
        (323,109,123,129,145,191,277,396),
        (334,107,129,139,153,198,278,394),
        (345,106,130,143,157,204,278,391),
        (355,105,125,141,153,192,277,386),
        (368,104,117,134,145,182,275,380),
        (382,102,108,129,142,180,273,368),
        (395,99,98,126,141,179,270,355),
        (400,98,98,125,141,179,269,348),
        (405,96,104,124,141,179,267,342),
        (412,94,118,124,140,178,264,329),
        (419,91,123,125,140,177,260,314),
        (428,87,122,124,141,178,253,298),
        (433,84,122,124,142,179,247,288),
        (438,81,123,126,145,180,240,281),
        (441,79,125,128,147,181,236,276),
        (449,73,128,131,148,181,226,263),
        (454,69,131,133,149,181,220,253),
        (462,61,136,137,151,179,210,237),
        (478,45,135,136,150,172,196,213),
        (490,31,136,137,145,161,179,193),
        (498,17,141,142,146,154,162,170),
        (501,2,150,150,151,152,153,154)
    ], [(380,0),(395,49),(409,71),(430,75),(450,72),(466,62),
        (491,59),(515,58),(540,35),(562,10)],
        (405,17,9,6), [(310,24),(345,13),(390,12),(405,14),(418,21)],
        (440,32,0))
    # Follow the drawn lash outwards through the temple. The outer lid
    # advances towards the cheek as it rises, unlike a vertical UV edge.
    from face_drawn import pick
    yy,xx = np.mgrid[300:395, :384]
    dx = np.abs(xx-192)*p.ratio
    y = (yy-360)*p.ratio + p.sy
    # Match the depth stations at the brow and canthus, including
    # the strongly curved last ten percent of the temple.
    fraction = np.clip((y-311)/34,0,1)
    knots = [0,28,54,90,98,104,110]
    brow = np.interp(dx,knots,[121,129,138,180,194,223,264])
    lid = np.interp(dx,knots,[130,148,159,205,227,262,278])
    d = brow + fraction*(lid-brow)
    # Reconcile the height of the brow arch before blending portraits.
    arch = np.clip((332-y)/10,0,1)*np.clip((212-d)/52,0,1)
    photo = pick(np.array(p.side,float),y+6*arch,d)
    alpha = np.clip((dx-54)/19,0,1)*np.clip((220-d)/9,0,1)
    band = np.clip((34-abs(y-329))/5,0,1)
    mix = (alpha*band)[...,None]
    patch = np.asarray(p.atlas[0],float)[300:395,:384]
    p.atlas[0].paste(Image.fromarray(np.uint8(patch*(1-mix)+photo*mix)),(0,300))
    # Reflect after alignment so the centre join never clips a brow.
    for i,atlas in enumerate(p.atlas):
        buf = np.array(atlas)
        buf[290:381,104:192] = buf[290:381,280:192:-1]
        if i == 2:
            # Drop the lower lip and painted chin shadow in the open tile.
            y,x = np.mgrid[408:477,152:233]
            source = buf[408:477,152:233].copy()
            buf[408:477,152:233] = pick(source.astype(float),(y-408)*.89,x-152)
        p.atlas[i] = Image.fromarray(buf)
    p.neck(.039,.038,-.015,.812,.948)
    p.paint(lambda r,g,b: (b>r+35) & (b>g+40))
    # Keep the underlayer dark beneath the bright rolled locks.
    p.front = .4*p.front + .6*np.array([65,46,125])
    p.clean[:305] *= np.interp(np.arange(305),[0,225,268,304],[.95,.80,.78,1])[:,None,None]
    p.volume("crown", [
        (154,-24,24,217,275),(162,-63,63,188,316),
        (182,-99,99,158,359),(210,-121,121,142,389),
        (235,-132,132,132,405,12),(255,-136,136,131,417,48),
        (285,-136,136,154,425,119),(319,-130,130,204,431,117),
        (347,-118,118,258,430,82),(377,-108,108,287,419,55),
        (402,-94,94,300,402,40),(427,-77,77,304,377,27),
        (446,-55,55,311,354,13),(462,-26,26,313,337,6),
        (470,-8,8,319,328)],n=28,tint=1.09)
    # Ear island uses the same orthographic chart, shifted down for this survey.
    ear = np.array(p.side.crop((180,320,400,480)))
    ear[(ear[:,:,2]>ear[:,:,0]) | (ear[:,:,0]<89)] = (202,139,122)
    for a in p.atlas:
        a.paste(Image.fromarray(ear),(400,545))
    p.ears([(340,99,5,294,320),(348,102,12,277,331),
            (362,104,17,265,338),(378,103,18,264,338),
            (396,102,16,268,327),(414,102,12,278,307),
            (422,102,6,285,298)],n=12)
    for part in F.M.parts[-2:]:
        part['uv'][...,1] -= 220/1024
    for s in (-1,1):
        wire = p.world([(112*s,410,295),(115*s,421,295),(115*s,430,295)])
        F.add('ear_wire','head','Silver',*sweep(wire,round_profile(6)*.0019,(0,0,1)))
        long_crystal(F,p.world((115*s,418,295)),np.array((0,-1,0)),76*scale,16*scale,
                     mat='Pearl',sides=6,turn=15)
        facets = F.M.parts[-1]
        light = np.array([.94,.59,1.15,.72,1.22,.54, .63,.4,.84,.54,.86,.37])
        facets['col'] = np.ones_like(facets['P']) * light[:,None,None]
    p.finish()

    # Continuous hair colour along each sweep. Repeat the light on both
    # broad faces so the same bolt reads in either duel direction.
    v,u = np.mgrid[:1024,:256]/np.array([1023,255])[:,None,None]
    hair = Image.new('RGB',(1024,1024))
    for j in range(4):
        drift = .06*np.sin(v*7+j)
        light = .32+.59*(1-(2*u-1)**2)+.18*np.exp(-((u-.34+drift)/.14)**2)
        light += .17*np.exp(-((u-.31+drift)/.065)**2) -.13*np.exp(-((u-.73+drift)/.07)**2)
        light += .045*np.sin(u*36+drift*12)+.025*np.cos(u*65+v*6)
        light = .90*light**1.55+.09
        light *= .8+.27*np.sin(v*np.pi)+.16*np.sin(v*3*np.pi)
        rgb = np.array([26,15,63])+light[...,None]*[116,110,173]
        strip = Image.fromarray(np.uint8(np.clip(rgb,0,255)))
        if j:
            start,end = [(0,0),(.25,.66),(.39,.73),(.24,.56)][j]
            ImageDraw.Draw(strip).polygon([(128+x*(220 if j==1 else 200),(start+(end-start)*y)*1023)
                for x,y in [(.29,0),(-.40,.57),(-.03,.51),(-.29,1),(.40,.39),(.025,.45)]],
                (251,224,215))
        hair.paste(strip,(256*j,0))
    hair.save(F.picture('sigrun_hair.png'))

    def wave(path, normal=(1,0,0), steps=14, sides=7, strip=0, tint=1, tail=False, rear_panel=False):
        # Each station carries the two radii in the moving normal and binormal.
        t = np.linspace(0,1,steps)
        row = spline(path,t)
        c = row[:,:3]
        if tail:
            # Hold the profile section perpendicular to the projected arc.
            planar = c.copy()
            planar[:,0] = 0
            _,n,b = frames(planar,(1,0,0))
        else:
            _,n,b = frames(c,normal)
        a = np.arange(sides+1)*2*np.pi/sides
        grid = c[:,None]+(n*row[:,3:4])[:,None]*np.cos(a)[:,None]+(b*row[:,4:])[:,None]*np.sin(a)[:,None]
        grid[:,-1] = grid[:,0]
        grid[-1] = c[-1]
        grid[0] = c[0]
        pos = grid_tris(p.world(grid))
        U,V = np.meshgrid(.5+.48*np.sin(a),t)
        if rear_panel:
            # Wrap another lightning panel around the rear-facing quadrant.
            panel = np.interp(np.arange(11),[0,2,5,6,9,10],[.5,.98,.5,.03,.97,.5])
            U[:] = panel
        uv = grid_tris(np.stack(((strip+U)/4,.005+.99*V),-1))
        share = grid_tris(np.broadcast_to(np.clip((t-.07)*2,0,1)[:,None,None],grid.shape[:2]+(1,)))[...,0] if tail else None
        F.add('hair_tail' if tail else 'curl','dyn:hairtail0' if tail else 'head',
              'Hair',pos,corner_normals(pos,110),uv,np.full_like(pos,tint),share=share,ao=.24)

    # Parting, lifted wings and the S curls running in front of the ears.
    for s in (-1,1):
        def curl(rows, **kw):
            if s < 0 and rows[-1][1] == 548:
                rows = rows[:5]+[(140,459,221,11,10),(131,481,223,6,5),(124,497,207,0,0)]
            wave([(s*x,y,d,h,w) for x,y,d,h,w in rows],**kw)
        curl([(0,246,156,6,6),(27,209,161,31,30),(70,194,184,34,36),
              (104,202,232,34,37),(124,224,277,26,35),(132,232,320,21,32),
              (123,218,353,13,22),(97,193,367,0,0)],normal=(.8*s,-.5,-.4),tint=.83,steps=16)
        curl([(2,258,155,3,3),(23,231,162,22,19),(55,242,182,28,27),
              (93,265,221,31,32),(125,283,278,30,35),(143,284,332,24,32),
              (142,265,373,15,21),(119,224,387,0,0)],normal=(.78*s,0,-.62),sides=8,steps=17,tint=1.18)
        curl([(3,257,150,1,1),(24,235,164,13,13),(56,254,194,20,19),
              (82,298,222,23,24),(110,325,261,26,28),(141,329,313,18,23),
              (153,296,384,0,0)],normal=(.8*s,0,-.6),tint=1.32,sides=8)
        curl([(81,266,233,10,10),(101,313,248,24,28),(112,353,263,23,26),
              (117,387,248,19,23),(139,427,212,16,14),(143,461,209,14,11),
              (139,501,213,11,9),(123,530,192,7,6),(115,548,161,0,0)],steps=19)
    wave([(7,254,155,0,0),(-11,213,139,23,25),(-50,201,115,28,28),
          (-94,234,92,32,31),(-135,274,87,27,24),(-149,312,85,21,20),(-137,337,97,12,12),
          (-114,355,117,0,0)],normal=(0,0,-1),strip=3,steps=21)
    wave([(4,242,155,1,1),(-27,221,141,15,16),(-54,245,121,12,13),
          (-71,285,120,8,8),(-78,332,132,0,0)],normal=(0,0,-1),steps=11)
    # Gathered root and alternating broad arcs of the ponytail.
    axis = unit(np.array([-.18,.80,-.59]))
    ring = p.world((-24,177,343))
    tail_ring(H,H.local(ring),axis,70*scale/H.s,32*scale/H.s,thick=7*scale/H.s)
    def plume(rows, **kw):
        wave(rows,tail=True,steps=23,sides=10 if kw.get("strip") else 8,**kw)

    # Two arcs roll over the tie and merge into the upper fan.
    plume([(-18,203,322,10,10),(-32,141,360,61,52),(-80,92,409,81,65),
           (-151,121,472,92,72),(-200,215,482,91,65),(-202,300,485,68,48),
           (-151,397,505,0,0)],tint=.63)
    plume([(-21,186,338,8,8),(-48,132,325,44,32),(-89,81,360,57,35),
           (-123,52,425,69,33),(-178,67,492,65,31),(-204,121,529,52,28),
           (-210,205,537,36,22),(-195,288,513,0,0)],tint=1.13)
    plume([(-22,172,349,10,10),(-42,108,385,56,39),(-65,82,458,77,45),
           (-106,103,536,82,43),(-149,172,577,75,40),(-187,251,570,56,33),
           (-201,325,524,0,0)],tint=.89)
    # Bolt-bearing leading lock turns in behind the outer curl.
    plume([(-21,174,343,10,10),(-13,157,416,51,51),(-3,193,501,77,67),
           (4,262,566,82,74),(-12,331,601,74,54),(-32,394,614,41,29),
           (-96,444,594,0,0)],strip=1)
    plume([(-51,152,365,4,4),(-138,148,417,50,38),(-214,181,479,74,55),
           (-256,238,524,76,59),(-276,302,555,66,51),(-265,370,553,47,39),
           (-216,443,532,0,0)],strip=1,rear_panel=True)
    # Separate hooks with increasingly long returns toward the cape.
    plume([(-63,170,379,4,5),(-92,242,420,68,46),(-108,325,454,82,44),
           (-111,410,474,74,35),(-99,475,464,52,25),(-76,494,446,26,14),
           (-47,507,420,0,0)],tint=.68)
    plume([(-121,170,432,5,7),(-177,259,465,70,53),(-217,355,515,90,53),
           (-230,442,537,93,46),(-221,505,539,72,32),(-195,559,519,47,22),
           (-166,587,489,22,11),(-131,589,472,0,0)],tint=.86)
    plume([(-57,210,445,6,5),(-64,291,494,62,52),(-54,370,558,86,60),
           (-42,445,592,92,57),(-35,520,611,86,47),(-31,586,602,58,34),
           (-19,632,570,33,19),(6,657,516,0,0)],strip=2,rear_panel=True)
