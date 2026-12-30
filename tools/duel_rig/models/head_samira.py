"""Samira. Measurements in the 430 square profile, positive depth towards the tail."""
import math
import numpy as np
from PIL import Image, ImageFilter
from face_drawn import pick
from kit import corner_normals, unit, v3, sweep, spline, frames, round_profile
from parts_profile import Profile
from parts_props import turned_piece
from parts_dancer import ray, sun, tuft, engraved_band, hang
from hair_paint import ribbons


def head(F, H):
    first = len(F.M.parts)
    scale = H.s * .103 / 78
    identity = [(0, 0), (429, 429)]
    p = Profile(F.M, 'samira', (215, 389, 78/118), (196, 165), H.place((0,.879,0)),
                scale, (230,113,59), (56,15,44), (identity, identity))
    p.face([
        (104,29,130,130,136,151,175,218),
        (124,47,115,115,119,143,179,240),
        (143,53,109,109,115,138,178,245),
        (162,55,106,108,118,139,178,246),
        (179,55,106,110,121,143,178,244),
        (187,55,108,111,122,144,177,242),
        (196,55,108,111,122,144,176,238),
        (202,54,105,111,122,144,175,232),
        (209,53,100,109,119,141,174,229),
        (216,52,94,105,112,136,173,225),
        (220,51,90,105,112,135,172,222),
        (223,50,91,105,112,135,171,219),
        (226,49,94,105,112,135,170,214),
        (230,47,101,105,111,134,168,207),
        (234,45,101,104,110,132,166,202),
        (238,42,99,102,109,130,163,196),
        (241,40,99,102,109,128,161,191),
        (244,38,103,104,108,127,158,187),
        (248,35,102,104,109,126,155,181),
        (251,32,103,106,111,125,151,176),
        (256,30,107,109,114,125,146,170),
        (262,25,108,109,113,122,139,161),
        (268,18,107,108,111,119,130,148),
        (272,12,108,109,111,116,124,135),
        (275,7,111,112,113,116,119,124),
        (276,1,115,115,115,116,116,117)],
        [(300,9),(343,50),(370,74),(389,80),(406,76),(425,66),(443,67),(470,56),(510,22)],
        wing=(225,7,4,3), socket=[(160,11),(194,6),(221,5),(230,4),(238,14)],
        lip=(242,16,.6), exceptions=[
            [(90,300),(213,300),(213,315),(184,343),(147,361),(137,378),(90,381)],
            [(218,300),(321,300),(321,371),(287,368),(275,344),(247,354),(222,376)]])
    # Reduce foreshortening changes through the iris, then turn quickly
    # under the outer lash. Use the same depth stations across both lids.
    face = F.M.parts[-1]
    pos = face['P']
    height = 196 + (p.origin[1]-pos[...,1])/scale
    lateral = np.abs(pos[...,0])/scale
    depth = 165 + (p.origin[2]-pos[...,2])/scale
    target = np.interp(lateral,[0,8,16,22,28,34,40,46,53],[108,110,116,119,121,124,133,146,161])
    mix = np.interp(height,[160,177,187,202,212],[0,.65,1,1,0])*np.clip((167-depth)/17,0,1)
    pos[...,2] += (depth-target)*scale*mix
    face['N'] = corner_normals(pos,100)
    # Remove the painted fringe where the solid curls meet the brow. On
    # the hurt tile the right brow is partly covered, borrow the left arch.
    y,x = np.mgrid[0:500,-192:192]
    for i,atlas in enumerate(p.atlas):
        pixels = np.array(atlas.crop((0,0,384,500)),float)
        if i == 2:
            weight = np.clip((350-y)/9,0,1)*np.clip(x/6,0,1)
            pixels += (pixels[:,::-1]-pixels)*weight[...,None]
        else:
            line = np.interp(x,[-80,-51,-30,0,10,26,44,70],[346,320,315,326,339,328,316,336])
            weight = np.clip((line-y)/6,0,1)
            pixels += (np.array(p.skin)-pixels)*weight[...,None]
        if i != 2:
            # Thin line of painted bang at the inside brow.
            fade = np.clip((13-x)/5,0,1)*np.clip(x/5,0,1)*np.clip((351-y)/8,0,1)
            pixels += (pixels[:,::-1]-pixels)*fade[...,None]
        # Feather away the painted sideburn outside the lashes.
        fade = np.clip((y-374)/12,0,1)*np.clip((np.abs(x)-50)/9,0,1)
        pixels += (np.array(p.skin)-pixels)*fade[...,None]
        # Keep the nostrils on the nose ridge, with the lip below the dip.
        if i == 2:
            src = np.asarray(p.sheet.crop((768,0,1152,768)),float)
            row = np.interp(y+29,[395,415,433,443,446,486,510],[395,403,417,425,428,490,510])
            mouth = pick(src,row,215+x)
            blend = np.clip((y+29-396)/12,0,1)*np.clip((56-np.abs(x))/17,0,1)*np.clip((470-y)/10,0,1)
            pixels += (mouth-pixels)*blend[...,None]
            # Use the same jaw shading below the open mouth. The source
            # outline of the shout narrows too early across the underside.
            neutral = np.asarray(p.atlas[0].crop((0,0,384,500)),float)
            jaw = np.clip((y-455+np.maximum(np.abs(x)-29,0)*1.6)/5,0,1)
            pixels += (neutral-pixels)*jaw[...,None]
        # Retain the painted liner through mip filtering and lift the
        # inside of the effort brow away from the bridge.
        if i == 1:
            dy = 5*np.clip((26-np.abs(x))/14,0,1)*np.clip((363-y)/10,0,1)*np.clip((y-308)/18,0,1)
            pixels = pick(pixels,y+dy,x+192-0.48*dy*np.clip(x/6,-1,1))
        ink = np.clip((126-pixels[...,0])/76,0,1)*np.clip((379-y)/9,0,1)
        pixels *= 1-.54*ink[...,None]
        atlas.paste(Image.fromarray(pixels.astype('uint8')))
    p.paint(lambda r,g,b:(b>g*1.22)&(r>g*1.22)&(b>r*.58)&(r<146),
            lambda r,g,b:(r>g*1.42)&(r>b*1.6)&(g>b)&(r>88))
    # The original head field also supplied the neck inside the collar.
    p.neck(.0335,.030,-.023,.813,.923)
    p.ears([(186,53,2,197,204),(189,61,7,192,210),(196,62,10,188,214),
            (205,62,10,185,213),(216,60,8,183,206),(225,59,6,184,198),(228,58,2,189,194)])
    # Deep wine in the unlit grooves between the swept-back sections.
    p.clean = np.clip((p.clean-[56,22,47])*1.32+[53,16,42], 5, 245)
    p.front = np.clip((p.front-[56,22,47])*1.15+[54,16,43], 5, 245)
    # Suppress isolated flecks of the painted rim light in the hair part.
    front = Image.fromarray(p.front.astype('uint8'))
    p.front = np.asarray(front.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(2)),float)
    p.volume('crown',[
        (72,-22,14,136,170),(77,-42,32,122,219),(89,-61,49,112,259),
        (104,-77,60,106,278),(122,-81,68,105,284,9),(143,-88,75,111,289,24),
        (162,-85,79,122,292,38),(181,-74,72,153,291,40),
        (199,-68,66,178,287,25),(218,-68,63,191,279,18),
        (238,-69,61,201,267,12),(252,-63,53,200,254,12),
        (262,-56,44,201,239),(273,-43,32,199,231),(277,-26,18,205,223),
        (280,-10,6,207,214)],n=28)
    # Profile-pigmented topknot, leaning back over the first tie.
    p.volume('bun',[(9,-24,-6,245,264),(13,-46,14,228,281),(23,-63,30,212,298),
                    (38,-77,40,202,308),(53,-84,43,204,319),(69,-80,40,227,324),
                    (83,-67,31,247,321),(94,-54,24,254,310),(99,-34,12,273,301)],n=22)
    # Wrap the painted arch over both the front and rear of the bun.
    bun = F.M.parts[-1]
    x = bun['P'][...,0]/scale + 20
    depth = bun['uv'][...,0]*1024-400
    bun['uv'][...,0] = (655 + .59*x + .28*(depth-259))/1024
    p.volume('gather',[(42,-39,19,203,257),(55,-55,28,189,270),
                       (75,-57,30,189,284),(88,-55,39,181,310),
                       (101,-39,33,226,323),(111,-34,32,248,328)],n=18)
    engraved_band(F,p.world((-14,68,231)),(.04,1,-.17),47*scale,27*scale,region='head',zigs=10,sides=20,ao=.5)

    # Follow the curl centreline with a varying elliptical section. The strip
    # coordinate is measured across each section so highlights turn with it.
    plum = ('#200619','#511740','#b35399','#320d2c')
    dark = ('#180413','#421032','#973779','#300921')
    ribbons(F.picture('samira_hair.png'), [plum,dark]*4, shine=.62, dark=1.05)
    # Vary the fine strands along each painted ribbon.
    hair = Image.open(F.picture('samira_hair.png')).convert('RGB')
    v,u = np.mgrid[:hair.height,:hair.width]
    phase = 2*np.pi*(u/128 + .018*np.sin(v*.023))
    grain = 1+.06*np.sin(phase*9)+.045*np.cos(phase*16+v*.009)
    Image.fromarray(np.uint8(np.asarray(hair)*grain[...,None])).save(F.picture('samira_hair.png'))
    def wave(points, normal=(0,0,1), chain=None, strip=0, steps=18, sides=8):
        t = np.linspace(0,1,steps)
        q = spline(points,t)
        centers = p.world(q[:,:3])
        radii = np.maximum(.28,q[:,3:])*scale
        if normal == (0,0,1):
            normal = unit(np.stack([.74*np.clip(q[:,0]/80,-1,1),0*t,1+0*t],-1))
        tri,_ = sweep(centers,round_profile(sides),normal,scale=radii,crease=95)
        _,out,across = frames(centers,normal)
        # Assign UVs by actual ring vertices. Near a tight bend another
        # ring's centre can be closer than the one owning the vertex.
        rings = centers[:,None]+(across*radii[:,:1])[:,None]*round_profile(sides)[:,:1]
        rings += (out*radii[:,1:])[:,None]*round_profile(sides)[:,1:]
        j = np.linalg.norm(tri[...,None,:]-rings.reshape(-1,3),axis=-1).argmin(-1)//sides
        j[-2*sides:-sides] = 0
        j[-sides:] = steps-1
        u = ((tri-centers[j])*across[j]).sum(-1)/radii[j,0]
        uv = np.stack(((strip+.5+.46*np.clip(u,-1,1))/8,.05+.9*t[j]),-1)
        p.add('wave',tri,uv,'Hair',chain=chain)
    wave([(18,142,122,7,9),(8,125,110,16,18),(-9,125,107,19,19),
          (-24,140,104,18,17),(-60,145,119,18,19),(-78,151,169,16,15),
          (-79,199,216,17,14),(-101,231,229,17,16),(-113,257,224,13,13),
          (-105,278,218,7,8),(-92,273,211,.4,.4)],chain='hair1',steps=31,sides=10)
    wave([(33,118,147,10,16),(9,102,130,19,22),(-23,102,120,24,22),
          (-58,129,119,22,22),(-91,125,152,21,21),(-104,143,191,19,20),
          (-99,184,201,15,17),(-115,201,211,10,12),(-126,194,210,5,5),
          (-124,185,207,.3,.3)],chain='hair1',strip=1,steps=27,sides=10)
    wave([(-56,189,234,16,14),(-65,218,242,20,22),(-67,253,233,21,19),
          (-88,275,226,18,17),(-93,298,221,13,12),(-83,311,213,7,8),
          (-72,307,208,.3,.3)],chain='hair1')
    wave([(14,127,129,9,12),(23,117,126,15,15),(36,127,162,14,14),
          (54,149,195,15,16),(70,166,217,15,16),(66,199,240,15,17),
          (82,233,242,11,12),(84,252,234,6,7),(73,256,225,.4,.4)],chain='hair2',steps=25,sides=10)
    wave([(24,133,122,6,6),(27,145,108,5,5),(13,162,104,3,3),(7,181,109,.2,.2)],steps=12)
    for s in (-1,1):
        wave([(49*s,147,148,12,9),(55*s,174,171,15,10),(56*s,194,181,14,9),
              (51*s,208,166,10,7),(46*s,218,153,8,6),(45*s,230,152,6,5),
              (46*s,243,163,5,4),(44*s,252,161,3,3),(39*s,257,151,.3,.3)],
             (s,0,0),strip=1,steps=22)
    for s in (-1,1):
        wave([(45*s,200,231,14,15),(54*s,240,233,24,21),
              (60*s,268,235,27,19),(69*s,291,236,24,18),
              (59*s,306,235,16,12),(38*s,307,232,3,3)],
             chain='hair1' if s<0 else 'hair2',strip=1,steps=15)
        # Wrap the underside around the collar, including the rear lip.
        curl = F.M.parts[-1]
        points = curl['P']
        offset = points[...,::2] - [0,-.022]
        radius = np.linalg.norm(offset,axis=-1)
        clearance = np.interp(points[...,1],[.815,.84,.864,.875],[.062,.055,.051,0])
        points[...,::2] += offset*np.maximum(clearance/radius-1,0)[...,None]
        curl['N'] = corner_normals(points,95)
    # Tail centres follow the existing seven-joint chain.
    for i,(y,r,h,z) in enumerate(((.990,.061,.049,-.137),(.888,.061,.053,-.146),
                                  (.780,.060,.055,-.151),(.669,.059,.056,-.158),
                                  (.557,.057,.056,-.174),(.436,.057,.065,-.194))):
        tuft(F,(0,y,z),r,h,ribs=9,strip=1,tip=.018 if i==5 else 0)
        # Bulb shoulders taper inside the gold collars.
        lobe = F.M.parts[-1]
        pos = lobe['P']
        v = (pos[...,1]-y)/h
        old = np.array([1,.86,.58,.20,-.20,-.58,-.86,-1])
        if i < 5:
            factor = np.interp(v,old[::-1],[1,.79,.87,.99,1,.92,.76,1])
        else:
            factor = np.interp(v,[-1.5,-1.3,-.8,-.34,.12,.52,.84,1],[1,1.48,1.08,1.04,1,.94,.78,1])
        pos[...,0] *= factor
        pos[...,2] = z+(pos[...,2]-z)*factor
        lobe['N'] = corner_normals(pos,80)
    for y,r,z in ((1.04,.033,-.139),(.941,.034,-.143),(.835,.032,-.149),
                  (.725,.030,-.154),(.613,.029,-.166),(.501,.029,-.184)):
        engraved_band(F,(0,y,z),(0,1,.04),r,.022,zigs=5,sides=14)
    hang(F,'dyn:hairtail0',1,.86)
    n = unit(v3(1, 0.04, 1))
    centre = p.world((67,128,157))
    start = len(F.M.parts)
    turned_piece(F,'sun_back','head','Gold',[(.003,-.029),(.021,-.007),(.025,.004)],
                 centre,n,sides=18,ao=.5)
    up = unit(v3(0,1,0)-n*n[1])
    for angle,length in [(-6,.083),(34,.066),(74,.061),(114,.065),(154,.056),
                         (194,.056),(234,.057),(274,.061),(314,.067)]:
        a = math.radians(angle)
        direction = math.cos(a)*up + math.sin(a)*np.cross(n,up)
        ray(F,centre,n,direction,.0198,length,.014,wave=.0047,steps=10,
            region='head',name='sun_ray',ao=.5)
    sun(F,centre,n,up,.023,[],region='head',ao=.5)
    # Broaden the relief along its horizontal tangent so both orthogonal
    # projections retain the circular disk of the two drawings.
    tangent = unit(np.cross(v3(0,1,0),n))
    for part in F.M.parts[start:]:
        part['P'] += .32*((part['P']-centre)@tangent)[...,None]*tangent
        part['N'] = unit(part['N']-(.32/1.32)*(part['N']@tangent)[...,None]*tangent)
        if part['name'] == 'sun_curl':
            part['col'] = np.broadcast_to([.72,.48,.29],part['P'].shape)
        if part['name'] == 'sun_ray':
            part['P'] += .004*n
        if part['name'] == 'sun':
            part['col'] = np.broadcast_to([1,.78,.46],part['P'].shape)
        if part['name'] == 'sun_rim':
            part['col'] = np.broadcast_to([.82,.52,.26],part['P'].shape)
    for s in (1, -1):
        c, m = p.world((59*s,250,192)), unit(v3(1.12 * s, 0, 1))
        x = np.cross(v3(0, 1, 0), m)
        a = np.linspace(0, 2 * np.pi, 16, endpoint=False)
        oval = np.array([c + x * math.sin(q) * (0.0180 - 0.0026 * math.cos(q)) + v3(0, math.cos(q) * 0.0205, 0) for q in a])
        F.add("hoop", "head", "Gold", *sweep(oval, round_profile(6) * [0.0045, 0.0046], m, closed=True, crease=70), ao=0.5)
        F.add("hoop_link", "head", "Gold", *sweep([c + v3(0, 0.0195, 0), c + v3(0, 0.0275, -0.003), c + v3(0, 0.034, -0.006)], round_profile(5) * 0.0038, m), ao=0.5)
        for q in (1, -1):
            F.gem("hoop_gem", "head", "Ruby", c, m * q, v3(0, 1, 0), 0.0125, 0.018, 0.0080, ao=0.5)
            gem = F.M.parts[-1]
            gem['col'] = np.where(gem['N'][...,1:2] > 0,
                                  [1,.95,1],[.56,.30,.50])
    # Slight amber shading along the lower faces of the chased metal.
    for part in F.M.parts[first:]:
        if part['mat'] == 'Gold' and part['region'] in ('head','dyn:hairtail0') and part['col'] is None:
            lit = np.clip(.6+.55*part['N'][...,1:2],0,1)
            part['col'] = np.array([.81,.47,.24])+lit*[.19,.49,.56]
    p.finish()
