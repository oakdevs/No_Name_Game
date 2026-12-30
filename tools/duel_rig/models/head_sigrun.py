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
        (255,101,146,146,157,190,270,382),
        (285,111,126,126,139,177,274,392),
        (311,111,121,123,138,182,276,395),
        (323,109,123,129,145,191,277,396),
        (334,107,129,139,156,198,278,394),
        (345,106,130,140,162,205,278,391),
        (355,105,125,140,157,195,277,386),
        (368,104,117,134,145,182,275,380),
        (382,102,108,129,142,180,273,368),
        (391,100,101,127,141,179,271,359),
        (396,99,98,126,141,179,270,355),
        (400,98,99,125,141,179,269,348),
        (403,97,103,124,141,179,268,345),
        (407,96,113,124,141,179,267,342),
        (412,94,118,124,140,178,264,329),
        (419,91,123,125,140,177,260,314),
        (429,87,119,124,141,178,253,298),
        (435,84,118,124,142,179,247,288),
        (440,80,124,129,146,181,238,278),
        (445,76,122,128,147,181,231,270),
        (449,73,124,130,148,181,226,263),
        (455,68,133,135,149,181,220,253),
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
    alpha = np.clip((dx-54)/19,0,1)*np.clip((218-d)/6,0,1)
    band = np.clip((34-abs(y-329))/5,0,1)
    mix = (alpha*band)[...,None]
    patch = np.asarray(p.atlas[0],float)[300:395,:384]
    p.atlas[0].paste(Image.fromarray(np.uint8(patch*(1-mix)+photo*mix)),(0,300))
    # Reflect after alignment so the centre join never clips a brow.
    for i,atlas in enumerate(p.atlas):
        buf = np.array(atlas)
        buf[290:381,104:192] = buf[290:381,280:192:-1]
        # Feather out the sliver of blue fringe from the portrait.
        y,x = np.mgrid[378:437,108:277]
        fade = np.clip((abs(x-192)-39)/10,0,1)*np.clip((y-378)/13,0,1)
        cheek = buf[378:437,108:277]
        base = np.array(skin)*(1-.16*np.maximum(y-430,0)/110)[...,None]
        cheek[:] = cheek+(base-cheek)*fade[...,None]
        # Clear portrait hair beyond the canthus and below the wing.
        yy,xx = np.mgrid[300:390,80:305]
        edge = np.interp(yy,[300,326,345,352,363,385],[52,75,76,66,54,46])
        fade = np.clip((abs(xx-192)-edge)/5,0,1)
        area = buf[300:390,80:305]
        area[:] = area+(np.array(skin)-area)*fade[...,None]
        if i == 2:
            # Align the raised nose with the shared nose tip, then open
            # down toward the chin. Leave the closed eyes in registration.
            y,x = np.mgrid[376:480,146:239]
            src = np.interp(y,[376,408,423,456,480],[376,397,414,447,480])
            weight = np.clip((46-abs(x-192))/12,0,1)
            buf[376:480,146:239] = pick(buf.astype(float),y+(src-y)*weight,x)
        # Let the nostril fall around the wing into the side view. Follow
        # the existing dark line on each tile without darkening bare skin.
        y,x = np.mgrid[403:417,174:211]
        nose = buf[403:417,174:211]
        shadow = np.clip((150.-nose[...,1])/70,0,1)
        dab = np.exp(-((abs(x-192)-9)/4.7)**2-((y-410)/2.6)**2)
        nose[:] = nose*(1-.35*(shadow*dab)[...,None])
        p.atlas[i] = Image.fromarray(buf)
    # Shade the turning underside and continue its cast shadow on the neck.
    jaw = F.M.parts[-1]
    def survey(part):
        return (part['P']-p.origin)/[scale,-scale,-scale]+[0,p.sy,p.zero]
    def margin(y,d):
        return y-np.interp(d,[145,170,210,250,270,290,335],[501,493,478,457,442,413,401])
    x,y,d = np.moveaxis(survey(jaw),-1,0)
    shade = np.clip((margin(y,d)+16)/19,0,1)*np.clip((d-144)/46,0,1)
    jaw['col'] *= 1-shade[...,None]*[.61,.78,.77]
    p.neck(.039,.038,-.015,.812,.948)
    neck = F.M.parts[-1]
    x,y,d = np.moveaxis(survey(neck),-1,0)
    neck['uv'] = np.stack((d-150,(y-350)/6+710),-1)/1024
    y,d = np.mgrid[350:680:6,150:390]
    shadow = np.clip((46-margin(y,d))/50,0,1)
    tone = np.array(skin)*(1-shadow[...,None]*[.55,.71,.67])
    for atlas in p.atlas:
        atlas.paste(Image.fromarray(np.uint8(tone)),(0,710))
    p.paint(lambda r,g,b: (b>r+35) & (b>g+40))
    # Keep the underlayer dark beneath the swept temple hair.
    p.front = .4*p.front + .6*np.array([65,46,125])
    p.clean[:305] *= np.interp(np.arange(305),[0,225,268,304],[.95,.80,.78,1])[:,None,None]
    p.volume("crown", [
        (154,-24,24,217,275),(162,-63,63,188,316),
        (182,-99,99,158,359),(210,-121,121,142,389),
        (235,-126,126,141,405,12),(255,-128,128,144,417,48),
        (285,-127,127,163,425,119),(319,-130,130,204,431,117),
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
                     mat='Pearl',sides=8,turn=-22.5)
        facets = F.M.parts[-1]
        light = np.array([1.2,.32,1.2,.24]*2 + [.85,.16,.72,.22]*2)
        facets['col'] = np.ones_like(facets['P']) * light[:,None,None]
        # White cuts on the upper facets catch light against the grey field.
        faces = facets['P'][[0,2,4,6]]
        inset = faces.mean(1,keepdims=True)
        normals = facets['N'][[0,2,4,6]]
        flash = inset+.76*(faces-inset)+normals*.00010
        F.add('diamond_flash','head','Skin',flash,normals,np.full((4,3,2),.96),ao=0)
    for atlas in p.atlas:
        ImageDraw.Draw(atlas).rectangle((968,968,1000,1000),(255,255,255))
    p.finish()

    # Continuous hair colour along each sweep. Repeat the light on both
    # broad faces so the same bolt reads in either duel direction.
    v,u = np.mgrid[:1024,:256]/np.array([1023,255])[:,None,None]
    hair = Image.new('RGB',(1536,1024))
    for j in range(6):
        drift = .06*np.sin(v*7+j)
        light = .32+.59*(1-(2*u-1)**2)+.18*np.exp(-((u-.34+drift)/.14)**2)
        light += .17*np.exp(-((u-.31+drift)/.065)**2) -.13*np.exp(-((u-.73+drift)/.07)**2)
        light += .045*np.sin(u*36+drift*12)+.025*np.cos(u*65+v*6)
        light = .90*light**1.55+.09
        light *= .8+.27*np.sin(v*np.pi)+.16*np.sin(v*3*np.pi)
        if j == 5:
            # A wide flat light plane and a thin, curved highlight on the
            # leading edge. Both narrow as the lock runs into its tip.
            band = u-.13*np.sin(v*4.3)
            light = .47+.44*np.sin(np.pi*u)+.23*np.exp(-((band-.26)/.10)**2)
            light += .11*np.exp(-((band-.22)/.027)**2)-.15*np.exp(-((band-.66)/.075)**2)
            light *= .89+.16*np.cos(5*v-1.2)
        rgb = np.array([26,15,63])+light[...,None]*[116,110,173]
        strip = Image.fromarray(np.uint8(np.clip(rgb,0,255)))
        if 0 < j < 5:
            # Measured in the moving frame of each lock. The inner corners
            # overlap along the tangent, leaving a narrow zigzag at the waist.
            bolts = [
                [],
                [(.39,.255),(.23,.515),(.47,.435),(.59,.59),(.82,.31),(.55,.39)],
                [(.78,.38),(.18,.57),(.47,.518),(.33,.70),(.86,.49),(.55,.536)],
                [(.75,.24),(.16,.422),(.475,.403),(.25,.56),(.84,.365),(.52,.384)],
                [(.16,.327),(.23,.568),(.46,.489),(.81,.66),(.79,.40),(.55,.49)]]
            ImageDraw.Draw(strip).polygon([(u0*255,v0*1023) for u0,v0 in bolts[j]],(255,231,218))
        hair.paste(strip,(256*j,0))
    hair.save(F.picture('sigrun_hair.png'))

    def wave(path, normal=(1,0,0), steps=14, sides=7, strip=0, tint=1, tail=False, outer=False):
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
        lateral = np.cos(a)
        if strip in (1,2) and not outer:
            # A broad rear plane keeps its design off the side silhouette.
            lateral[7:9] = [-.61,.61]
        grid = c[:,None]+(n*row[:,3:4])[:,None]*lateral[:,None]+(b*row[:,4:])[:,None]*np.sin(a)[:,None]
        grid[:,-1] = grid[:,0]
        grid[-1] = c[-1]
        grid[0] = c[0]
        pos = grid_tris(p.world(grid))
        U,V = np.meshgrid(.5+.48*np.sin(a),t)
        uv = grid_tris(np.stack(((strip+U)/4,.005+.99*V),-1))
        if strip in (1,2):
            # Unwrap the exposed faces separately. Recess the rear motif
            # between the two rear edges so it cannot split the profile.
            charts = [(9,[.04,.5,.80,.98]), (3,[.98,.80,.5,.04])]
            if not outer:
                charts.append((7,[.02,.98]))
            else:
                charts = [(2,[.98,.83,.68,.43,.16,.02])]
            # Use unmarked hair on inward faces.
            uv[...,0] -= strip/4
            sectors = grid_tris(np.broadcast_to(np.arange(sides+1)[None,:,None],grid.shape[:2]+(1,)))[...,0]
            for first,values in charts:
                for k,(lo,hi) in enumerate(zip(values,values[1:])):
                    sector = (first+k)%sides
                    mask = (np.arange(len(uv))%sides)==sector
                    island = 4 if first==7 else strip
                    uv[mask,:,0] = (island+np.where(sectors[mask]==sector,lo,hi))/4
        uv[...,0] *= 4/6
        share = grid_tris(np.broadcast_to(np.clip((t-.07)*2,0,1)[:,None,None],grid.shape[:2]+(1,)))[...,0] if tail else None
        F.add('hair_tail' if tail else 'curl','dyn:hairtail0' if tail else 'head',
              'Hair',pos,corner_normals(pos,110),uv,np.full_like(pos,tint),share=share,ao=.24)

    # Parting, lifted wings and the S curls running in front of the ears.
    for s in (-1,1):
        def curl(rows, **kw):
            wave([(s*x,y,d,h,w) for x,y,d,h,w in rows],**kw)
        # Flatten each blade along the skull normal. Turn the normal from
        # forehead to temple so the wide face stays visible through the turn.
        def blade(rows, tint):
            a = np.linspace(0,1,17)
            normals = np.stack((s*np.sin(a*1.65),-.22*(1-a),-np.cos(a*1.65)),1)
            curl(rows,normal=normals,steps=len(a),sides=8,tint=tint,strip=5)
        blade([(0,253,145,0,0),(30,210,142,11,31),(70,193,176,9,36),
               (102,190,232,8,37),(119,190,279,6,33),(127,198,315,5,28),
               (119,199,341,3,15),(97,187,359,0,0)],.96)
        blade([(1,254,142,0,0),(25,232,142,9,15),(60,240,155,9,21),
               (101,248,204,8,23),(128,275,255,6,27),(138,302,310,5,25),
               (143,313,365,3,14),(129,286,402,0,0)],1.17)
        blade([(2,254,143,0,0),(27,238,135,7,12),(56,250,157,7,14),
               (94,279,205,7,17),(120,313,246,6,20),(135,336,288,4,15),
               (144,341,340,0,0)],1.24)
        cheek = [(85,281,234,0,0),(108,323,255,20,26),(115,360,257,22,24),
                 (121,389,244,18,21),(134,414,222,16,17),(144,441,211,13,13),
                 (153,468,217,11,10),(157,497,228,9,8),(142,526,217,6,6),(117,548,187,0,0)]
        if s < 0:
            cheek = [(86,279,221,0,0),(107,321,238,21,26),(109,354,230,19,22),
                     (97,385,196,15,18),(80,410,167,11,12),(70,431,169,6,7),(68,451,173,0,0)]
        curl(cheek,steps=26,sides=7,tint=1.12)
    wave([(7,254,155,0,0),(-12,218,150,18,24),(-39,201,130,25,27),
          (-72,211,106,26,28),(-105,239,86,23,27),(-132,276,73,19,23),
          (-155,317,76,14,17),(-179,343,91,9,10),(-214,333,115,0,0)],
          normal=(0,0,-1),strip=3,steps=24)
    wave([(4,242,155,1,1),(-26,218,144,16,17),(-52,237,120,14,15),
          (-65,269,100,11,12),(-73,300,94,7,8),(-83,323,111,0,0)],
          normal=(0,0,-1),steps=14)
    # Gathered root and alternating broad arcs of the ponytail.
    axis = unit(np.array([-.18,.80,-.59]))
    ring = p.world((-24,177,343))
    tail_ring(H,H.local(ring),axis,70*scale/H.s,32*scale/H.s,thick=7*scale/H.s,count=20)
    band = F.M.parts[-1]
    local = (band['P']-ring)/scale
    height = local @ axis
    rim = np.interp(height,[-16,-13,0,13,16],[.22,.44,.91,2.85,.32])
    glint = .32+1.57*np.exp(-((local[...,2]+12)/30)**2)
    band['col'] = (rim*glint)[...,None]*[.99,1.04,1.15]
    # Pick out the upper chamfer with a thin continuous line, embedded
    # in the same cross section as the metal.
    metal = band['P']
    top = (height.min(axis=1)>11) & (height.max(axis=1)>15)
    top &= np.linalg.norm(local-height[...,None]*axis,axis=-1).min(axis=1)>69
    edge = metal[top]
    ns = band['N'][top]
    if len(edge):
        F.add('tie_glint','head','Skin',edge+ns*.00007,ns,
              np.full((*edge.shape[:2],2),.96),ao=0)
    def plume(rows, **kw):
        wave(rows,tail=True,steps=20 if kw.get("strip") else 16, sides=10 if kw.get("strip") else 8,**kw)

    # Two arcs roll over the tie and merge into the upper fan.
    plume([(-18,203,322,10,10),(-32,141,360,61,52),(-80,92,409,81,65),
           (-127,121,472,78,72),(-149,215,482,68,65),(-158,300,485,52,48),
           (-151,397,505,0,0)],tint=.75)
    plume([(-21,186,338,8,8),(-48,132,325,44,32),(-89,81,360,57,35),
           (-123,52,425,69,33),(-157,67,492,57,31),(-172,113,514,40,23),
           (-164,177,514,0,0)],tint=1.13)
    plume([(-22,172,349,10,10),(-42,108,385,56,39),(-65,82,458,77,45),
           (-129,103,536,76,43),(-184,172,572,62,40),(-197,251,567,46,33),
           (-185,325,524,0,0)],tint=.89)
    # Continuous leading faces, each with its own exposed bolt.
    plume([(-21,174,343,10,10),(-80,157,416,58,51),(-91,193,501,93,67),
           (-25,262,566,95,74),(6,331,592,74,54),(-18,380,599,41,29),
           (-92,430,573,0,0)],strip=1)
    plume([(-51,155,355,4,4),(-146,129,405,57,48),(-222,164,480,76,65),
           (-255,229,550,72,69),(-298,301,575,47,53),(-322,370,557,27,30),
           (-307,445,514,0,0)],strip=1,tint=1.13,outer=True)
    # Separate hooks with increasingly long returns toward the cape.
    plume([(-63,170,379,4,5),(-81,242,420,68,46),(-111,325,441,64,42),
           (-141,400,457,54,36),(-154,460,465,42,27),(-152,505,450,23,16),
           (-125,530,420,0,0)],tint=.88)
    plume([(-121,170,432,5,7),(-177,259,461,70,53),(-207,350,474,63,47),
           (-238,426,497,54,43),(-247,492,522,45,37),(-232,555,516,34,27),
           (-195,586,495,18,15),(-155,599,461,0,0)],tint=1.25)
    plume([(-57,210,445,6,5),(-84,291,490,62,52),(-138,370,550,84,60),
           (-177,445,586,87,60),(-174,519,586,80,52),(-126,578,574,60,38),
           (-71,621,548,31,23),(-16,656,506,0,0)],strip=2)
