"""Samira. Measurements in the 430 square profile, positive depth towards the tail."""
import math
import numpy as np
from PIL import Image
from face_drawn import pick
from kit import grid_tris, corner_normals, unit, v3, sweep, spline, frames, round_profile
from parts_profile import Profile
from parts_props import turned_piece
from parts_dancer import ray, sun, engraved_band, hang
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
        (251,32,103,106,111,126,153,179),
        (256,29,107,109,114,126,148,174),
        (262,24,108,109,113,124,141,166),
        (268,18,107,108,112,121,134,155),
        (272,12,109,110,113,119,127,142),
        (274,7,112,113,115,118,122,132),
        (275,1,118,118,119,120,121,123)],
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
    target = np.interp(lateral,[0,8,16,22,28,34,40,46,53],[108,109,113,116,121,128,137,148,161])
    mix = np.interp(height,[160,177,187,202,212],[0,.65,1,1,0])*np.clip((167-depth)/17,0,1)
    pos[...,2] += (depth-target)*scale*mix
    # A broad, continuous cheek plane from lower lid to jaw. Retain
    # the nose ridge, lips, silhouette and side profile.
    x = pos[...,0]/scale
    front = np.clip((168-depth)/23,0,1)
    cheek = np.interp(height,[194,207,225,242,257,270],[0,.47,1,1,.74,0])
    cheek *= np.interp(lateral,[0,8,16,24,36,49],[0,.06,.67,1,.79,0])
    base = np.interp(height,[194,208,219,229,241,250,262,270],[110,108,106,105,104,106,110,112])
    pos[...,2] += (depth-base-.018*x*x)*scale*front*cheek*.72
    # Stylised diffuse normals avoid the cel terminator cutting across
    # the smile and down the middle of the chin under side lighting.
    normal = corner_normals(pos,100)
    ny = np.interp(height,[150,190,210,230,252,267,275],[.17,.03,0,-.03,-.12,-.27,-.65])
    soft = unit(np.stack((x/55,ny,np.ones_like(x)),axis=-1))
    bridge = np.exp(-(x/8)**2-((height-221)/10)**2)
    mix = front*np.interp(height,[144,176,205,224,240,259,275],[0,.64,.78,.82,.87,.88,.77])
    width = np.interp(height,[200,220,230,241,251,262,268,274,275],[54,51,47,40,32,24,18,7,1])
    mix *= np.interp(lateral/width,[0,.56,.82,1],[1,1,.86,.25])
    face['N'] = unit(normal+(soft-normal)*(mix*(1-.44*bridge))[...,None])
    # Ease the outer tilt of the eyes on the mesh across all four
    # expressions, retaining the alignment at the nose and hairline.
    eye = np.interp(height,[148,170,185,196,202,216],[0,.8,1,1,1,0])
    tilt = np.interp(lateral,[0,10,19,27,38,45,55],[0,6,3,0,-4,-6,0])
    face['uv'][...,1] += eye*front*tilt/1024
    # Lift the inner brow line a little on the high forehead.
    brow = np.interp(height,[138,162,179,188],[0,1,.62,0])
    face['uv'][...,1] += brow*front*np.interp(lateral,[0,12,28,45],[0,3,0,-2])/1024
    smile = np.interp(height,[227,236,245,252,265],[0,.8,1,1,0])
    face['uv'][...,1] += smile*front*np.interp(x,[-30,-19,0,23,32],[0,-2,1.5,-.5,0])/1024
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
            fade = np.clip((15-x)/5,0,1)*np.clip(x/5,0,1)*np.clip((351-y)/8,0,1)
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
        # Fade the drawn silhouette before it wraps under the jaw.
        ax = np.abs(x)
        fade = np.clip((y-468+.82*ax)/13,0,1)
        pixels += ([199,89,49]-pixels)*fade[...,None]
        if i in (0,1):
            # Narrow and raise only the outer third of the lash.
            w = np.clip((ax-53)/14,0,1)
            row = y + w*(7+1.2*(y-344))
            taper = np.clip((ax-61)/8,0,1)
            lid = pick(pixels,row,x+192)
            lid += (np.array(p.skin)-lid)*taper[...,None]
            mask = np.clip((y-331)/8,0,1)*np.clip((380-y)/10,0,1)
            pixels += (lid-pixels)*mask[...,None]
            # Draw the wing as a narrowing curve past the outer canthus.
            t = np.clip((ax-50)/19,0,1)
            line = 349-2*t-12*t*t
            fill = np.clip((ax-54)/7,0,1)*np.clip((y-332)/6,0,1)*np.clip((362-y)/8,0,1)
            pixels += (np.array(p.skin)-pixels)*fill[...,None]
            wing = np.clip(5*(1-t)+.68-np.abs(y-line),0,1)*np.clip((ax-47)/5,0,1)*(ax<70)
            pixels += ([26,4,19]-pixels)*wing[...,None]
        if i in (0,1):
            # Repaint the arch independently of the lash, leaving a skin gap.
            edge = np.interp(ax,[0,18,33,48,68,82],
                             [354,352,343,337,331,331] if not i else [375,370,358,348,335,330])
            clear = np.clip((edge-y+4)/3,0,1)*np.clip((y-288)/9,0,1)
            skin = np.array(p.skin)+np.exp(-((ax-25)/28)**2)[...,None]*[12,16,9]
            pixels += (skin-pixels)*clear[...,None]
            t = np.clip((ax-12)/55,0,1)
            arch = (344-71*t+53*t*t if not i else 359-39*t-3*np.sin(np.pi*t))
            half = 3.55*np.sin(np.pi*t)**.66
            brow = np.clip(half+.6-abs(y-arch),0,1)*(t>0)*(t<1)
            pixels += ([48,7,32]-pixels)*brow[...,None]
            if not i:
                # Lift the outer corner and narrow the iris toward the bridge.
                src = np.interp(ax,[0,17,32,46,55,72],[0,17,36,49,55,72])
                lift = np.interp(ax,[0,19,33,50,62],[0,-2,-1,4,3])
                lid = pick(pixels,y+lift,192+np.sign(x)*src)
                mask = np.clip((y-edge-3)/5,0,1)*np.clip((389-y)/10,0,1)
                pixels += (lid-pixels)*mask[...,None]
            else:
                # Asymmetric smile, a single uninterrupted wedge of enamel.
                neutral = np.asarray(p.atlas[0].crop((0,0,384,500)),float)
                mask = np.clip((y-408)/8,0,1)*np.clip((50-ax)/10,0,1)
                pixels += (neutral-pixels)*mask[...,None]
                t = np.clip((x+31)/70,0,1)
                seam = 428+5*np.sin(np.pi*t)-12*t**3
                span = np.sin(np.pi*t)**.85
                dy = y-seam
                for low,high,col in [(-7*span,14*span,[154,6,54]),
                                     (-4*span,12*span,[218,22,78]),
                                     (-2*span,8*span,[75,4,31]),
                                     (-.8*span,6.5*span,[255,246,226])]:
                    alpha = np.clip(np.minimum(dy-low,high-dy)+.5,0,1)*(t>0)*(t<1)
                    pixels += (col-pixels)*alpha[...,None]
        atlas.paste(Image.fromarray(pixels.astype('uint8')))
    p.paint(lambda r,g,b:(b>g*1.22)&(r>g*1.22)&(b>r*.58)&(r<146),
            lambda r,g,b:(r>g*1.42)&(r>b*1.6)&(g>b)&(r>88))
    # The original head field also supplied the neck inside the collar.
    p.neck(.0335,.030,-.023,.813,.923)
    p.ears([(186,53,2,197,204),(189,61,7,192,210),(196,62,10,188,214),
            (205,62,10,185,213),(216,60,8,183,206),(225,59,6,184,198),(228,58,2,189,194)])
    # Stack the knot along the tilt of the upper cuff. The first
    # coordinate is height, the next two give the centre and half-width.
    def mass(name,rows,n,tilt=0):
        y,x,w,d,r,cut = np.array(rows,float).T[:,:,None]
        a = np.linspace(0,2*np.pi,n+1)
        D = d-r*np.cos(a)+cut*np.maximum(np.cos(a),0)**5
        X = x+w*np.sin(a)
        Y = y+tilt*(D-240)
        if name=='bun':
            Y += np.clip((y-18)/26,0,1)*(9*((X+12)/52)**2-.12*(D-240)*np.clip((55-y)/32,0,1))
        G = p.world(np.stack([X,Y,D],-1))
        if name=='crown':
            # Keep the hair below the underside of the sloped rim.
            floor = 86+.15*(D-240)-.10*(X+12)+10*((X+12)/52)**2
            edge = np.hypot(X+12,D-240)
            G[...,1] -= scale*np.maximum(floor-Y,0)*np.exp(-((edge-50)/20)**2)
        if name in ('bun','tie'):
            u = .80+.17*(D-260)/80
            v = .225+.0058*(Y-.008*(D-254)**2-.006*(X+12)**2+.18*X)
        else:
            u = .49+.14*(D-202)/110
            v = .07+.0028*(Y+.009*(D-214)**2+.001*X**2)
        T = grid_tris(np.stack([u,v],-1),True)
        p.add(name,grid_tris(G,True),T,'Hair')
    mass('crown',[
        (67,-10,.05,219,.05,0),(76,-9,37,198,42,0),(81,-9,54,189,64,0),
        (90,-9,64,188,78,0),(107,-9,74,189,87,4),(125,-6,80,192,89,12),
        (143,-6,82,198,91,24),(162,-3,82,207,85,38),(181,-1,73,222,69,40),
        (199,-1,67,232,54,25),(218,-2,66,235,44,18),(238,-4,65,234,33,12),
        (252,-5,58,227,27,12),(262,-6,50,220,19,0),(273,-5,37,215,16,0),
        (280,-2,.05,211,.05,0)],24)
    mass('bun',[
        (8,-15,.05,250,.05,0),(11,-16,25,250,21,0),(20,-18,43,249,38,0),
        (31,-20,60,246,49,0),(43,-18,63,243,53,0),(51,-15,58,240,50,0),
        (59,-13,45,240,44,0),(68,-12,44,240,42,0),(78,-11,45,239,43,0),
        (87,-9,45,235,43,0),(96,-7,34,231,33,0)],22,.15)
    # The tail turns down behind the broad band into the narrow one.
    mass('tie',[(31,-13,.05,264,.05,0),(38,-13,29,276,24,0),
                (52,-9,34,288,29,0),(69,-5,32,299,25,0),
                (82,-2,28,304,20,0),(94,0,25,300,17,0),(106,0,22,300,15,0)],16)
    def cuff(*args,**kwargs):
        engraved_band(F,*args,**kwargs)
        ring = F.M.parts[-2]
        c,axis,r,h = args
        axis = unit(v3(*axis))
        offset = ring['P']-c
        axial = offset@axis
        radial = offset-axial[...,None]*axis
        bulge = np.interp(abs(axial)/h,[0,.24,.42,.50],[1,1,1.061,.951])
        ring['P'] = c+axial[...,None]*axis+unit(radial)*(r*bulge[...,None])
        ring['N'] = corner_normals(ring['P'],115)

    cuff(p.world((-12,69,240)),(-.10,1,-.15),52*scale,26*scale,region='head',zigs=10,sides=24,ao=.5)

    # Bow the two rims and their engraving together over the forehead.
    for part in F.M.parts[-2:]:
        offset = (part['P'][...,0]/scale+12)/52
        part['P'][...,1] -= scale*(12*offset**2-1)
        part['N'][...,0] += (24/52)*offset*part['N'][...,1]
        part['N'] = unit(part['N'])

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
    rgb = np.asarray(hair)*grain[...,None]
    # A continuous combed pattern for the swept crown and bun.
    t = v/512
    a = 2*np.pi*(t*7+.06*np.sin(u*.033)+.08*np.cos(t*25+u*.012))
    glow = (.5+.5*np.cos(a))**1.65
    strands = 1+.19*np.sin(a*8)+.09*np.cos(a*4+u*.013)+.12*np.sin(a*13)
    rgb[:,256:] = (([48,1,44]+glow[...,None]*[58,8,52])*strands[...,None])[:,256:]
    # Longitudinal fibres and a transverse highlight around each lobe.
    q = (u-320)/60
    glint = np.exp(-((t-.41+.025*q*q)/.111)**2)
    color = [44,5,34]+(np.sin(np.pi*t)**2)[...,None]*[33,9,29]+glint[...,None]*[33,11,30]
    color *= (grain*(1-.38*q*q)*(1+.12*np.cos(13*q)))[...,None]
    rgb[:,256:360] = color[:,256:360]
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(F.picture('samira_hair.png'))
    def wave(points, normal=(0,0,1), chain=None, strip=0, steps=17, sides=8):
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
    wave([(18,143,126,6,8),(12,128,113,12,14),(0,117,105,15,19),
          (-16,119,107,17,18),(-25,132,110,14,16),(-49,137,112,14,18),
          (-69,149,112,15,18),(-78,145,157,14,16),(-79,168,215,17,14),
          (-101,231,229,17,16),(-113,257,224,13,13),(-105,278,218,7,8),
          (-92,273,211,.4,.4)],chain='hair1',steps=33,sides=8)
    wave([(41,114,151,10,16),(23,99,136,18,21),(0,96,121,21,23),
          (-26,100,115,21,21),(-50,115,110,22,21),(-73,122,115,22,22),
          (-89,140,146,21,22),(-98,161,182,17,18),(-103,189,200,14,16),
          (-117,201,211,10,12),(-128,194,210,5,5),(-126,185,207,.3,.3)],
         chain='hair1',strip=1,steps=30,sides=8)
    wave([(-50,137,118,8,8),(-56,147,110,13,13),(-64,149,102,13,12),
          (-67,158,99,9,10),(-62,163,107,6,6),(-54,158,123,.3,.3)],strip=1,steps=12,sides=8)
    wave([(-56,189,234,16,14),(-65,218,242,20,22),(-67,253,233,21,19),
          (-88,275,226,18,17),(-93,298,221,13,12),(-83,311,213,7,8),
          (-72,307,208,.3,.3)],chain='hair1')
    wave([(14,127,129,9,12),(23,117,126,15,15),(36,127,162,14,14),
          (43,138,183,14,14),(49,144,204,13,13),(48,139,226,12,12),
          (41,123,245,9,9),(32,112,255,6,6),(26,95,275,.4,.4)],chain='hair2',steps=15,sides=8)
    wave([(24,133,122,6,6),(27,145,108,5,5),(13,162,104,3,3),(7,181,109,.2,.2)],steps=12)
    for s in (-1,1):
        wave([(49*s,147,148,12,9),(55*s,174,171,15,10),(56*s,194,181,14,9),
              (51*s,208,166,10,7),(46*s,218,153,8,6),(45*s,230,152,6,5),
              (46*s,243,163,5,4),(44*s,252,161,3,3),(39*s,257,151,.3,.3)],
             (s,0,0),strip=1,steps=20)
    # On the sun side the low wave returns into the tail above the collar.
    wave([(54,177,210,13,13),(70,196,226,18,17),(84,216,242,18,18),
          (85,222,257,15,16),(72,217,270,13,14),(52,203,275,11,12),(28,185,276,.3,.3)],
         normal=(1,0,0),chain='hair2',strip=1,steps=16)
    wave([(-45,200,231,14,15),(-54,231,253,21,19),
          (-60,259,247,24,18),(-69,291,236,24,18),
          (-59,306,235,16,12),(-38,307,232,3,3)],
         chain='hair1',strip=1,steps=11)
    # Wrap the underside around the collar, including the rear lip.
    curl = F.M.parts[-1]
    points = curl['P']
    offset = points[...,::2] - [0,-.022]
    radius = np.linalg.norm(offset,axis=-1)
    clearance = np.interp(points[...,1],[.815,.84,.864,.875],[.062,.055,.051,0])
    points[...,::2] += offset*np.maximum(clearance/radius-1,0)[...,None]
    curl['N'] = corner_normals(points,95)
    # Tail centres follow the existing seven-joint chain.
    for i,(y,r,h,z) in enumerate(((.990,.050,.049,-.137),(.888,.049,.053,-.146),
                                  (.780,.049,.055,-.151),(.669,.048,.056,-.158),
                                  (.557,.047,.056,-.174),(.436,.046,.065,-.194))):
        r *= .90
        angle = np.linspace(0,2*np.pi,21)
        lat = np.linspace(1.14,-1.14,10)[:,None]
        v = np.sin(lat)/np.sin(1.14)
        radius = r*np.cos(lat)**1.24
        if i==5:
            v,radius = np.array([(1,.43),(.85,.70),(.63,.91),(.36,1),(.08,.98),
                                 (-.2,.85),(-.51,.62),(-.86,.31),(-1.13,.12),(-1.42,.005)]).T[:,:,None]
            radius *= r
        G = np.stack([radius*np.sin(angle),y+v*h+0*angle,z+radius*np.cos(angle)],-1)
        U = np.stack([np.broadcast_to((2.45+.31*np.cos(angle*5))/8,G.shape[:2]),
                      .5-.38*v+0*angle],-1)
        P = grid_tris(G,True)
        N = corner_normals(P,100)
        if i<5:
            N = unit((P-[0,y,z])/[r*r,(h/np.sin(1.14))**2,r*r])
        F.add('tuft','dyn:hairtail0','Hair',P,N,grid_tris(U,True))
    for y,r,z in ((1.044,.033,-.139),(.941,.034,-.143),(.835,.032,-.149),
                  (.725,.030,-.154),(.613,.029,-.166),(.501,.029,-.184)):
        cuff((0,y,z),(0,1,.04),r*.90,.022,zigs=5,sides=13)
    hang(F,'dyn:hairtail0',1,.86)
    n = unit(v3(1, 0.04, 1))
    centre = p.world((67,128,157))
    start = len(F.M.parts)
    turned_piece(F,'sun_back','head','Gold',[(.003,-.029),(.021,-.007),(.025,.004)],
                 centre,n,sides=18,ao=.5)
    up = unit(v3(0,1,0)-n*n[1])
    for angle,length in [(-6,.083),(34,.066),(74,.061),(114,.065),(154,.050),
                         (194,.052),(234,.057),(274,.061),(314,.067)]:
        a = math.radians(angle)
        direction = math.cos(a)*up + math.sin(a)*np.cross(n,up)
        ray(F,centre,n,direction,.0198,length,.014,wave=.0056,steps=10,
            region='head',name='sun_ray',ao=.5)
    sun(F,centre,n,up,.023,[],region='head',ao=.5)
    # Broaden the relief along its horizontal tangent so both orthogonal
    # projections retain the circular disk of the two drawings.
    tangent = unit(np.cross(v3(0,1,0),n))
    for part in F.M.parts[start:]:
        part['P'] += .32*((part['P']-centre)@tangent)[...,None]*tangent
        part['N'] = unit(part['N']-(.32/1.32)*(part['N']@tangent)[...,None]*tangent)
        if part['name'] in ('sun','sun_curl'):
            part['P'] += (.76*((part['P']-centre)@n-.004))[...,None]*n
            part['N'] = unit(part['N']-.43*(part['N']@n)[...,None]*n)
        if part['name'] == 'sun_curl':
            part['col'] = np.broadcast_to([.85,.55,.23],part['P'].shape)
        if part['name'] == 'sun_ray':
            part['P'] += .001*n
            part['N'] = corner_normals(part['P'],100)
        if part['name'] == 'sun_rim':
            part['P'] += .0033*n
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
        if part['name'] in ('sun','sun_ray','band','sun_rim'):
            # A polished ridge runs along each ray and both cuff rims.
            normal = part['N']
            if part['name']=='band':
                shine = np.exp(-((normal[...,1:2]-.24)/.35)**2)
            else:
                shine = np.clip(normal@unit(n+.30*up),0,1)[...,None]**4
            part['col'] = [.87,.45,.12]+shine*[.13,.55,.88]
            part['ao'] = .12
            if part['name']=='sun':
                part['col'] = [.94,.74,.34]+shine*[.06,.26,.66]
        if part['mat'] == 'Gold' and part['region'] in ('head','dyn:hairtail0') and part['col'] is None:
            lit = np.clip(.6+.55*part['N'][...,1:2],0,1)
            part['col'] = np.array([.74,.37,.12])+lit*[.26,.61,.64]
    p.finish()
