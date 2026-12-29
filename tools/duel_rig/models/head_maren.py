"""Maren's head in side-view pixels. Depth increases towards the nape."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from kit import sweep, round_profile, grid_tris, frames, spline, corner_normals, outward
from parts_profile import Profile
from parts_finery import ball_mesh
from face_drawn import pick


def maren(F, H):
    # Register the large painting directly at the pupil and chin.
    p = Profile(F.M, 'maren', (214,387.5,72/126.5), (146,265),
                (0,.9794,.0056), .0824/72, (248,182,145), (48,13,62),
                ([(137,0),(449,430)], [(9,0),(321,430)]))
    p.face([
        (65,12,242,242,244,251,270,300),(84,48,214,214,220,241,273,330),
        (101,57,204,204,209,229,268,341),(118,56,201,201,209,235,264,340),
        (129,54,201,201,212,240,261,339),(135,53,203,205,215,241,259,337),
        (140,52,205,210,218,241,259,336),(146,52,204,211,218,241,259,334),
        (151,51,201,208,218,241,259,332),(157,50,197,205,211,232,258,327),
        (164,49,193,203,208,227,257,320),(167,48,190.5,202,207,226,256,314),
        (169,48,189.3,202,207,226,256,312),
        (171,47,189.7,202,207,226,255,310),(173,46,191.6,202,207,226,254,305),
        (175,46,196,202,207,226,254,303),(177,45,199,202,207,226,254,299),(181,44,201,202,207,226,253,298),
        (186,42,199,201,208,226,252,293),(188,41,200,202,208,226,251,290),
        (191,40,202,204,210,227,250,286),(195,38,201,203,210,227,249,281),
        (198,36,201,203,211,227,247,276),(202,33,208,208,213,226,245,267),
        (207,29,206,207,212,224,239,255),(211,24,206,207,211,221,232,245),
        (214,19,207,208,211,219,226,235),
        (216,14,209,210,212,217,222,228),(218,1,214,215,215,216,217,218)],
        [(290,0),(307,42),(320,61),(352,82),(370,86),(380,89),(399,85),(420,76),(450,70),(470,60),(490,47),(505,26),(514,0)],
        (173,7,4,1.5),[(130,9),(151,5),(170,5),(175,4),(185,11)],(191,17,2),
        [[(179,279),(249,279),(216,349)]])
    # The throat rounds into the underside of the jaw before widening
    # inside the collar. Retain the original neck joint and skin island.
    angle = np.arange(16)*np.pi/8
    throat = np.array([np.stack([w*np.sin(angle),0*angle+h,
                         near+(far-near)*(.5-.5*np.cos(angle))],1)
        for h,w,near,far in [(179,25,226,295),(202,27,229,303),
                            (212,27,235,306),(216,27,240,307),
                            (222,27,243,309),(232,28,245,312),(274,31,258,325)]])
    mesh = grid_tris(p.world(throat),True,wrap_u=True)
    F.M.add('neck','neck','Skin',mesh,corner_normals(mesh),
            np.full((*mesh.shape[:2],2),.004),ao=.5)
    # Repaint the outer cheek with a soft falloff into the ear shadow.
    Y,X = np.mgrid[:710,:384]
    x,y = abs(X-192)*p.ratio, (Y-360)*p.ratio+146
    for i,atlas in enumerate(p.atlas):
        a = np.asarray(atlas.crop((0,0,384,710)),float)
        edge = np.interp(y,[80,115,130,143,151,160,181,205,219],
                          [0,40,46,49,47,42,37,27,8])
        fade = np.clip((x-edge+6)/6,0,1)[...,None]
        blush = np.exp(-((y-169)/25)**2-((x-36)/18)**2)
        shade = np.clip((y-174)/60,0,1)*.23+np.clip((x-40)/19,0,1)*.24
        skin = (np.array(p.skin)-blush[...,None]*[0,13,9])*(1-shade[...,None])
        a += (skin-a)*fade
        if i == 0:
            source = pick(np.asarray(p.sheet.crop((0,0,384,768)),float),Y+27.5,X+22)
            inner = np.clip((39-x)/6,0,1)*np.clip((12-abs(y-146))/4,0,1)
            a += (source-a)*inner[...,None]
            # Hold pupil and lash registration across the socket. Use the
            # high resolution painting for the taper at the outer canthus.
            depth = np.interp(x,[0,10,18,25,34,43,49],[204,211,214,218,230,241,253])
            mask = np.clip((x-31)/7,0,1)*np.clip((47-x)/3,0,1)
            mask *= np.clip((12-abs(y-144))/3,0,1)
            ref = np.asarray(Image.open(Path(__file__).parent/'drawn/profile_maren.png').convert('RGB'),float)
            liner = pick(ref,(y-9)*ref.shape[0]/312,(depth-137)*ref.shape[1]/312)
            a += (liner-a)*mask[...,None]
            nose = a.copy()
        else:
            mask = np.clip((13-abs(y-170))/4,0,1)*np.clip((17-x)/5,0,1)
            a += (nose-a)*mask[...,None]
        if i == 1:
            # Narrow the exposed enamel within the lip contour.
            source = pick(a,360+(y-146+.32*(y-191))/p.ratio,X)
            blend = np.clip((16-abs(y-191))/7,0,1)*np.clip((26-x)/6,0,1)
            a += (source-a)*blend[...,None]
        # Remove the painted setting and its cast shadow under the real gem.
        mask = np.clip((121-y)/4,0,1)*np.clip((32-x)/8,0,1)
        a += (skin-a)*mask[...,None]
        a[:23,:23] = p.skin
        atlas.paste(Image.fromarray(np.uint8(a)))

    def violet(r,g,b):
        return (b>g*1.38)&(b>=r*.98)&(b<170)&(g<90)&(r<164)

    p.paint(violet, ear_mask=lambda r,g,b:(r>b*1.27)&(r>g*1.12))
    # The painted ear is partially covered by a lock. Extend the concha
    # into that occluded wedge to avoid a skin-coloured outline.
    Y,D = np.mgrid[130:190,250:310]
    start = np.interp(Y,[130,155,162,171,180],[278,278,275,269,268])
    stop = np.interp(Y,[130,154,160,169,177,185],[282,282,298,293,284,281])
    ear = pick(np.asarray(p.side,float),np.maximum(Y,157),np.clip(D,start,stop))
    ear *= (1-.4*np.clip((start-D)/10,0,1))[...,None]
    for atlas in p.atlas:
        atlas.paste(Image.fromarray(np.uint8(ear)),(470,575))
    p.ears([(143,52,4,273,288),(150,55,8,267,301),(157,56,9,265,301),
            (169,56,8,265,296),(178,53,7,270,287),(182,52,2,276,282)])

    # The lower edge of the cap is also the centre line of the silver band.
    n = 48
    a = np.linspace(-np.pi,np.pi,n+1)
    u,v = np.sin(a),np.cos(a)
    depth = 292-89*v
    brow = np.interp(depth,[203,218,237,261,286,315,352,376,381],
                     [92,94,102,111,122,124,122,125,135])
    depth += 17*np.sin(2*a)**2*np.maximum(v,0)
    rim = np.stack([u*(86-4*np.maximum(v,0)),brow,depth],1)
    rows = []
    for y0,w,near,far,shift in [
            (18,2,293,298,6),(20,21,272,320,6),(26,40,250,342,4),
            (36,56,230,355,0),(49,70,212,366,-3),(63,79,204,374,-4),
            (78,86,202,378,-2),(84,87,203,380,0)]:
        rows.append(np.stack([w*u+shift,0*u+y0,(far+near-v*(far-near))/2],1))
    rows.extend([.47*rows[-1]+.53*rim,rim,rim+[0,6,0]])
    # Under the band the hairline recedes over the temples and ear.
    for y0,w,near,far,recess in [(138,81,222,381,54),(151,75,256,378,42),
                                (171,63,291,369,25),(194,51,310,360,0)]:
        rows.append(np.stack([w*u,0*u+y0,(far+near-v*(far-near))/2+
                              recess*np.maximum(v,0)**4],1))
    rings = np.array([np.tile(rows[0].mean(0),(n+1,1)),*rows,
                      np.tile(rows[-1].mean(0),(n+1,1))])
    # Lift the swept sections along the part, fading into the band.
    side_weight = np.sin(a)**2
    for j in range(2,10):
        section = rings[j]
        h = section[:,1]
        d = section[:,2]
        flow = (h-.42*(d-218))*.19
        swell = np.sin(np.pi*(j-1)/9)*(1.0*np.sin(flow)+.3*np.sin(2*flow))
        section[:,0] += swell*u
        section[:,1] -= swell*side_weight
        section[:,2] -= swell*v
    # Unwrap once. Use registered portraits on all three faces of the cap.
    # The duplicate rear meridian gets identical colour and padding.
    A,V = np.meshgrid(np.linspace(10,1014,n+1),np.linspace(774,1017,len(rings)))
    Y,X = np.mgrid[768:1024,:1024]
    col = ((X-10)%1004)*n/1004
    row = np.interp(Y,V[:,0],np.arange(len(rings)))
    x,y,d = pick(rings,row,col).transpose(2,0,1)
    angle = abs(col*2*np.pi/n-np.pi)

    def pigment(img):
        rgb = np.asarray(img,float)
        mask = violet(*rgb.transpose(2,0,1))
        valid = Image.fromarray(np.uint8(mask)*255).filter(ImageFilter.MinFilter(5))
        src = Image.new('RGB',img.size)
        src.paste(img,mask=valid)
        fill = np.full_like(rgb,p.hair)
        for radius in (12,4,1):
            blur = ImageFilter.GaussianBlur(radius)
            weight = np.asarray(valid.filter(blur),float)[...,None]/255
            value = np.asarray(src.filter(blur),float)/np.maximum(.015,weight)
            fill += (value-fill)*np.clip(weight*2,0,1)
        return np.where(np.asarray(valid)[...,None]>0,rgb,fill)

    back = Image.open(Path(__file__).parent/'drawn/back_maren.png')
    rear = pick(pigment(back),y-3,160-x)
    front = pick(pigment(p.sheet.crop((0,0,384,768))),
                 387.5+(y-146)/p.ratio,214+x/p.ratio)
    side = pick(p.clean,y,d)
    paint = side+(front-side)*np.clip((1.38-angle)/.61,0,1)[...,None]
    paint += (rear-paint)*np.clip((angle-1.83)/.56,0,1)[...,None]
    tex = Image.fromarray(np.uint8(np.clip(paint,0,255)))
    for atlas in p.atlas:
        atlas.paste(tex,(0,768))
    p.add('crown',grid_tris(p.world(rings),True),
          grid_tris(np.stack([A,V],-1),True)/1024)

    # Longitudinal texture around each wave. The four lobes place a glint
    # on both the side and rear, with a dark groove between adjacent locks.
    Y,X = np.mgrid[:532,:580]
    t = Y/532
    q = (X-290)/550*2*np.pi
    phase = q+.055*np.sin(t*11+q*2)
    light = (.5+.5*np.cos(4*phase))**1.1
    light *= .67+.33*np.cos(t*15+2*q)
    light *= .92+.08*np.cos(phase*37)+.055*np.sin(phase*83+5*t)
    light += .15*(.5+.5*np.cos(phase*4-.85))**18
    dye = [17,3,24]+light[...,None]*[104,35,113]
    for atlas in p.atlas:
        atlas.paste(Image.fromarray(np.uint8(dye)),(410,4))

    def wave(path, normal, chain=None, steps=21, sides=8, tint=1):
        # Each control point carries its two radii through the curl.
        t = np.linspace(0,1,steps)
        pts = spline(path,t)
        c = p.world(pts[:,:3])
        T,N,B = frames(c,normal)
        if chain:
            # Parallel transport avoids a sudden twist when the tip turns
            # through the normal used at the root.
            for k in range(1,len(c)):
                axis = N[k-1]-T[k]*np.dot(N[k-1],T[k])
                N[k] = axis/np.linalg.norm(axis)
            B = np.cross(T,N)
        theta = np.linspace(-np.pi,np.pi,sides+1)
        pts[[0,-1],3:] = 0
        ring = c[:,None]+p.scale*(
            N[:,None]*np.cos(theta)[None,:,None]*pts[:,None,3:4]+
            B[:,None]*np.sin(theta)[None,:,None]*pts[:,None,4:5])
        if chain:
            # Draping limit measured along the back edge of the mantle.
            # A soft maximum preserves round sections clear of the cloth.
            x,y,d = ((ring-p.origin)/p.scale*[1,-1,-1]+[0,p.sy,p.zero]).transpose(2,0,1)
            limit = np.interp(y,[180,203,221,243,258,279,297,321,375,405],
                              [266,321,341,345,361,378,373,391,390,398])
            limit -= np.clip((abs(x)-40)*.31,0,24)
            ring[...,2] -= p.scale*4*np.logaddexp(0,(limit-d)/4)
        U,V = np.meshgrid(np.linspace(425,975,sides+1),12+510*t)
        # One triangle per sector at the two poles.
        mesh = grid_tris(ring)
        uv = grid_tris(np.stack([U,V],-1))/1024
        ids = slice(sides,-sides)
        p.add('wave',mesh[ids],uv[ids],
              chain=chain,tint=tint)

    # Dark underlayer behind the ear, enclosed by the cascading S bends.
    p.volume('waves',[(120,-51,51,281,363),(153,-72,72,292,372),
             (182,-77,77,291,379),(210,-72,72,333,383),(237,-82,82,349,393),
             (267,-95,95,378,428),(305,-88,88,386,440),(352,-64,64,399,433),
             (404,-2,2,411,416)],24,chain='hair1',mode=(492,276))
    for s,ch,c in ((1,'hair3','hair0'),(-1,'hair4','hair2')):
        def lock(path,chain=None,**kw):
            wave(np.array(path)*[s,1,1,1,1],(s,0,0),chain,**kw)

        lock([(52,101,244,3,5),(56,121,258,8,9),(56,148,267,9,10),
              (55,174,255,7,7.6),(52,190,254,5,4),(47,202,264,.1,.1)],steps=18)
        lock([(49,100,241,2,4),(68,116,257,11,12),(81,137,283,12,15),
              (89,151,322,13,14),(92,163,350,12,12),
              (94,182,362,8,9),(91,208,371,.1,.1)],steps=24)
        lock([(52,122,291,3,5),(75,141,330,14,15),(89,157,371,14,14),
              (102,174,395,9,9),(102,195,403,6,6),(87,211,395,.1,.1)],ch)
        lock([(48,132,313,8,11),(72,163,313,17,19),(83,192,321,20,20),
              (98,217,349,21,21),(116,235,377,18,18),(121,268,404,19,20),
              (100,302,386,17,19),(97,333,382,12,14),(111,349,401,.1,.1)],c,steps=30)
        lock([(50,141,340,5,7),(73,175,358,18,19),(87,206,381,19,22),
              (100,245,412,21,23),(106,285,419,17,19),(84,333,410,.1,.1)],c)
        lock([(50,162,305,7,9),(66,199,309,18,18),(80,227,339,18,19),
              (81,246,354,16,18),(80,274,378,18,19),(74,305,391,15,16),
              (62,332,393,.1,.1)],ch,tint=.8)
        # Back-facing curls, staggered across the centre rather than mirrored.
        wave([(s*49,123,346,5,8),(s*67,150,361,17,19),(s*59,184,378,19,23),
              (s*69,213,387,20,22),(s*87,253,427,23,26),(s*88,291,437,22,26),
              (s*72,330,408,18,20),(s*76,358,407,12,14),(s*102,364,428,.1,.1)],
             (0,0,-1),c,steps=29)
    # Offset the crests and cross the central parting at different heights.
    def cascade(path):
        wave(path,(0,0,-1),'hair1',steps=37,sides=8)

    cascade([(-49,120,344,4,6),(-46,149,367,18,21),(-32,180,379,18,24),
             (-40,216,390,22,26),(-61,248,416,25,26),(-61,290,426,24,26),
             (-36,335,421,23,25),(-35,375,414,18,21),(-50,397,422,9,10),(-67,390,425,0,0)])
    cascade([(5,120,359,4,6),(1,150,370,18,23),(-4,191,384,21,26),
             (14,228,391,20,25),(9,267,421,25,29),(-12,315,430,27,30),
             (3,364,423,24,27),(11,402,420,20,21),(-5,425,431,11,12),(-29,416,443,0,0)])
    cascade([(49,120,349,4,6),(45,151,366,19,23),(33,191,376,18,23),
             (48,222,391,21,25),(59,259,423,24,28),(52,302,432,24,26),
             (27,351,415,22,26),(38,389,413,12,14),(61,389,418,0,0)])
    cascade([(53,120,343,3,5),(42,149,374,13,17),(13,182,395,13,17),
             (-13,201,403,14,17),(-17,229,411,11,14),(-7,255,407,7,10),
             (6,275,392,0,0)])
    cascade([(-66,174,359,3,5),(-61,217,410,15,18),(-51,253,446,19,22),
             (-20,286,457,21,23),(5,318,445,20,23),(6,347,435,19,21),
             (-4,372,449,13,15),(-19,374,471,8,9),(-26,355,485,0,0)])

    normals = np.stack([u,0*u,v],1)
    path = p.world(rim)+normals*.0024
    F.add('circlet','head','Silver',*sweep(path[:-1],round_profile(8)*[.0056,.004],
                                           normals[:-1],closed=True))
    # Bevelled diamond with a closed seat sunk through the band.
    diamond = np.array([[0,-23,0],[14,0,0],[0,23,0],[-14,0,0]])
    layers = np.array([p.world(diamond*k+[0,99,d]) for k,d in
                       [(0,213),(.85,208),(1,199),(.9,196),(.76,194)]])
    facets = outward(grid_tris(layers,wrap_u=True),p.world([0,99,201]))
    F.add('bezel','head','Silver',facets,corner_normals(facets,25))
    rim = layers[-1]
    facets = outward(np.array([[p.world([0,99,186]),rim[i-1],rim[i]]
                              for i in range(4)]),p.world([0,99,198]))
    F.add('brow_gem','head','Amethyst',facets,corner_normals(facets,10),
          col=np.ones_like(facets)*np.array([.95,.68,.29,.53])[:,None,None])
    for index in (19,29):
        # Place the studs just forward of the temple on the underside.

        start = path[index]+normals[index]*.003
        end = start-[0,.032,.013]
        F.add('drop_link','head','Silver',*sweep([start,end],round_profile(6)*.002))
        F.add('drop_hook','head','Silver',*ball_mesh(start+.25*(end-start),.004,8,5))
        F.add('drop','head','Amethyst',*ball_mesh(end,.0066,10,6))
    p.finish()
