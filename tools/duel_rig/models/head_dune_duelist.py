"""Dune duelist. Coordinates are lateral offset, row and column of the 650 px portrait."""
import numpy as np
from PIL import Image, ImageFilter
from parts_profile import Profile
from kit import grid_tris, corner_normals, frames, spline, dome, sweep, round_profile
from face_drawn import pick


def build_head(F, H):
    scale = H.s*.103/144
    knots = [(0,0),(650,430)]
    skin = (211,121,67)
    p = Profile(F.M, 'dune_duelist', (175,400,1.07), (304,262),
                H.place((0,.879,0)), scale, skin, (48,35,34), (knots,knots))
    world = p.world
    p.face([
        (185,69,181,184,193,223,266,363),
        (232,86,151,153,164,202,263,388),
        (254,87,151,152,161,192,255,382),
        (270,86,148,151,166,209,250,379),
        (284,86,142,148,162,209,248,375),
        (293,85,141,156,163,204,248,370),
        (298,85,145,161,164,203,248,365),
        (305,85,146,161,164,205,249,362),
        (313,85,140,158,166,199,248,355),
        (321,86,134,155,162,195,246,350),
        (334,87,125,152,159,189,241,344),
        (344,86,117,149,158,189,239,340),
        (351,85,112,146,156,190,239,337),
        (355,85,113,145,157,191,241,334),
        (360,84,119,145,158,192,243,331),
        (364,84,132,146,159,193,244,327),
        (371,83,137,141,159,195,246,321),
        (380,82,133,137,160,197,247,314),
        (385,82,134,138,161,198,248,308),
        (390,81,136,140,162,198,247,301),
        (396,80,133,137,162,198,246,293),
        (402,78,136,141,161,198,239,278),
        (408,75,144,146,161,195,233,255),
        (418,64,143,145,157,186,212,228),
        (430,47,140,143,152,172,187,198),
        (440,32,144,146,151,160,172,181),
        (445,19,149,150,153,158,162,169),(447,6,156,156,157,158,160,162)],
        [(351,0),(362,0),(370,76),(385,77),(420,76),(477,70),(502,66),(534,24)],
        (351,18,9,10), [(280,14),(310,10),(346,14),(357,15),(370,8)], (385,37,1))
    p.neck(.042,.048,-.014,.921,1.07)
    # Preserve the expression beneath the raised whiskers. Extend cheek tone
    # across the beard in the source so whiskers never repeat on the jaw.
    for i,atlas in enumerate(p.atlas):
        patch = np.array(atlas.crop((0,0,384,710)),float)
        y,x = np.mgrid[:710,:384]
        r = abs(x-192)
        row = y+40
        if i==2:
            # Align the nose tip with its geometry despite the raised lip.
            weight = np.clip((row-417)/9,0,1)*np.clip((458-row)/8,0,1)*np.clip((53-r)/10,0,1)
            patch += (np.asarray(p.atlas[0].crop((0,0,384,710)),float)-patch)*weight[...,None]
        # Reproject the outer brow along the receding temple.
        brow = np.clip((r-19)/23,0,1)*np.clip((394-row)/5,0,1)*np.clip((row-362)/9,0,1)*np.clip((77-r)/6,0,1)
        depth = np.interp(r,[27,39,52,63,72,77],[151,162,180,196,212,221])
        pigment = pick(np.asarray(p.side,float),304+(row-400)*1.07,depth)
        if i in (0,1):
            if i==1:
                # Lift the inner end of the effort brow off the lid.
                arch = np.clip((42-r)/19,0,1)*np.clip((row-365)/12,0,1)*np.clip((405-row)/8,0,1)
                patch = pick(patch,y+6*arch,x)
            patch += brow[...,None]*(pigment-patch)
        if i<2:
            # Move the iris towards the bridge without shifting the outer lid.
            weight = np.clip((r-18)/9,0,1)*np.clip((52-r)/12,0,1)*np.clip((13-abs(row-401))/6,0,1)
            patch += weight[...,None]*(pick(patch,y,x+np.sign(x-192)*4)-patch)
        beard = ((row>=446)&(row<490)&(r>np.interp(row,[446,460,468,480,490],[0,0,29,44,46]))) | ((row>=488)&(r<31))
        # Feather the painted transition around each follicle.
        mask = Image.fromarray(np.uint8(beard)*255).filter(ImageFilter.GaussianBlur(3))
        patch += (np.array(skin)*.94-patch)*(np.asarray(mask)[:,:,None]/255)
        # Remove the painted jewel above the bridge and the lower expression's
        # old mouth outline. The faceted setting supplies its own shadow.
        occluded = (row<378-r*.95) | ((row>=480)&(r<61)&(i in (1,2)))
        mask = Image.fromarray(np.uint8(occluded)*255).filter(ImageFilter.GaussianBlur(2))
        patch += (np.array(skin)*.93-patch)*(np.asarray(mask)[:,:,None]/255)
        if i in (1,2):
            # Re-space the mouth between the moustache and the goatee root.
            src = np.asarray(p.sheet.crop((384*i,0,384*i+384,768)),float)
            v = np.interp(row,[463,467,490,497],[461 if i==2 else 465,466 if i==2 else 470,499 if i==2 else 493,505])
            mouth = pick(src,v,x-17)
            a = np.clip(np.minimum(40-r,(row-463)*2)/4,0,1)*np.clip((496-row)/4,0,1)
            patch += a[...,None]*(mouth-patch)
        atlas.paste(Image.fromarray(np.uint8(patch)))
        atlas.paste(skin,(400,545,620,755))
    p.ears([(316,78,6,255,276),(326,85,11,244,288),(344,86,13,245,291),
            (360,86,11,251,284),(370,84,7,259,275)],10)

    # Longitudinal hair pigment, varying through each curl.
    v,u = np.mgrid[:220,:120]
    t,b = v/219,(u-60)/60
    light = (.63+.47*(1-b*b)+.31*np.exp(-((b+.28)/.27)**2))
    light *= .75+.25*np.sin(t*np.pi)+.11*np.cos(11*t)
    light *= 1+.13*np.sin(29*b+3*np.sin(t*5))+.055*np.cos(58*b+8*t)
    strip = Image.fromarray(np.uint8(light[...,None]*[76,63,59]))
    for atlas in p.atlas:
        atlas.paste(strip,(640,550))

    def curl(path,normal,n=8):
        q = np.array(path,float)
        q = spline(q,np.linspace(0,1,len(q)+2))
        c = world(q[:,:3])
        _,a,b = frames(c,normal)
        angle = np.arange(n)*2*np.pi/n
        g = c[:,None]+scale*(a[:,None]*np.cos(angle)[None,:,None]*q[:,None,4:5]+
                              b[:,None]*np.sin(angle)[None,:,None]*q[:,None,3:4])
        uv = np.stack(np.broadcast_arrays(700+54*np.sin(angle),np.linspace(554,765,len(c))[:,None]),-1)
        p.add('whisker',grid_tris(g,wrap_u=True),grid_tris(uv,wrap_u=True)/1024)
    for s in (-1,1):
        def pair(rows):
            return [(s*x,y,d,w,h) for x,y,d,w,h in rows]
        curl(pair([(-1,365,139,7,6),(9,364,138,10,8),(19,366,139,12,10),
                   (33,372,145,15,12),(49,382,159,15,12),(61,388,178,14,12),
                   (72,388,196,10,9),(78,382,208,8,7),(80,372,215,5,4),(79,361,213,.5,.5)]),
             (s*.55,0,1),10)
        for j in range(3):
            curl(pair([(76,288,223+9*j,6,4),(83,315,236+8*j,10,5),
                       (84,335,234+9*j,8,4),(81,345+4*j,226+9*j,.3,.3)]),(s,0,.2),6)
    # Horizontal sections keep the front and underside continuous across the bend.
    sections = np.array([(398,5,141,151),(407,10,132,152),(418,16,124,154),
                         (432,24,117,158),(445,28,114,157),(456,26,114,146),
                         (471,19,118,138),(485,9,126,135),(494,.5,133,134)])
    y,w,f,r = spline(sections,np.linspace(0,1,15)).T[:,:,None]
    theta = np.arange(14)*np.pi/7
    g = np.stack(np.broadcast_arrays(w*np.sin(theta),y,(f+r)/2-(r-f)/2*np.cos(theta)),-1)
    uv = np.stack(np.broadcast_arrays(700+54*np.sin(theta),554+2.18*(y-398)),-1)
    p.add('goatee',grid_tris(world(g),True,wrap_u=True),grid_tris(uv,True,wrap_u=True)/1024)

    def surface(name,g,mat='Cream',flip=True,loop=False,color=None,crease=95,veil=False,uv=None):
        def tris(a):
            return grid_tris(a,flip,wrap_u=loop)
        q = tris(world(g))
        kw = {}
        if veil:
            kw['share'] = .8*np.clip((1.064-q[...,1])/.14,0,1)
        F.add(name,'dyn:veil' if veil else 'head',mat,q,corner_normals(q,crease),
              None if uv is None else tris(uv)/1024,None if color is None else tris(color),ao=.38,**kw)

    # Continuous stepped cross-section of overlapping turban folds.
    a = np.arange(32)*np.pi/16
    def wrap(rx,front,back,y,tilt,lean):
        d = (front+back)/2-(back-front)/2*np.cos(a)
        return np.stack([rx*np.sin(a),y+tilt*np.sin(a)+lean*(d-300),d],-1)
    rolls = [(1,291,293,254,0,0),(135,160,453,253,0,.21),
             (140,154,459,239,1,.22),(147,149,469,214,0,.23),(150,155,476,200,0,.24),
             (142,166,461,192,-2,.23),(134,184,441,190,-4,.23),
             (140,185,462,184,-7,.23),(138,193,466,162,-10,.25),
             (120,218,448,144,-12,.23),(102,243,418,134,-10,.22),
             (94,244,409,122,1,.12),(76,251,385,107,1,.07),
             (48,253,350,96,1,.04),(20,273,310,90,1,.02),(1,290,292,89,0,0)]
    layers = spline(np.array(rolls[::-1]), np.linspace(0,1,29))
    pigment = np.interp(np.linspace(0,14,29),[0,3,4,5,7,8,9,11,14],
                        [1,1,.73,1,1,.68,.92,1,.75])
    crown = np.array([wrap(*r) for r in layers])
    surface('turban',crown,loop=True,color=np.ones_like(crown)*pigment[:,None,None])
    def band(rx,front,back,dy):
        g = wrap(rx,front,back,249+dy,0,.21)
        g[:,1] += 9*np.sin(a)**2 + .00030*(g[:,2]-300)**2
        return g
    for mat,rows in [('Bronze',[(-19,0),(19,0),(19,-14),(-19,-14),(-19,0)]),
                     ('Gold',[(-24,0),(-22,4),(-15,4),(-13,0),(-13,-7),(-24,-7),(-24,0)]),
                     ('Gold',[(13,0),(15,4),(22,4),(24,0),(24,-7),(13,-7),(13,0)])]:
        surface('band',np.array([band(149+r,150-r,468+r,y) for y,r in rows]),mat,loop=True,crease=40)
    for deg in [0,55,-55,180,26,-26,94,-94,123,-123,149,-149]:
        a0 = np.radians(deg)
        n = np.array([np.sin(a0),0,np.cos(a0)])
        d = 309-159*np.cos(a0)
        c = world((149*np.sin(a0),249+9*np.sin(a0)**2+.21*(d-300)+.0003*(d-300)**2,d))
        if abs(deg) in (0,55,180):
            if deg and deg!=180:
                # Turn the side stones outwards on their seats.
                n = np.array([np.sign(deg)*.69,0,.724])
                c[1] += 3*scale
            if deg==0:
                # Fold the frame around a horizontal ridge. Its top and bottom
                # return to the band while both lateral corners stand proud.
                outline = np.array([[0,-55,0],[39,0,-14],[0,55,0],[-39,0,-14]])
                def bezel(size,off):
                    return outline*size+[0,225,146+off]
                surface('brow_frame',np.array([bezel(k,z) for k,z in [
                    (.75,23),(1,21),(1,1),(.95,-2),(.77,-2),(.72,1),(.75,23)]]),
                    'Gold',loop=True,crease=30)
                surface('brow_jewel',np.array([bezel(.76,2),bezel(.01,-33)]),
                        'Gem',loop=True,crease=10)
                continue
            w,h = 24,32
            F.gem('band_gem','head','Gem',c+n*scale*6,n,(0,1,0),w*scale,h*scale,
                  scale*20,setting='Gold',setting_w=scale*9,setting_h=scale*9)
        else:
            F.add('stud','head','Gold',*dome(c,n,scale*12,scale*11,8,2))
    for s in (-1,1):
        g = np.array([[[s*94+r*np.sin(a),y,267-r*np.cos(a)] for a in np.arange(4)*np.pi/2]
                      for y,r in [(357,2),(366,5),(372,5),(397,18),(432,.4)]])
        surface('pendant',g,'Gold',loop=True,crease=10)

    # Nested veil panels. Each row runs from the temple round to the spine.
    # Pull the rear point down and alternate the angle of each folded hem.
    for controls in [
        [[(87,252,244),(118,267,303),(89,283,386),(0,289,429)],
         [(102,329,278),(127,332,338),(92,354,405),(0,368,434)],
         [(116,425,302),(140,397,383),(102,414,440),(0,426,470)],
         [(136,493,349),(160,447,461),(111,480,504),(0,511,522)],
         [(151,549,413),(158,510,484),(100,540,513),(0,585,528)],
         [(150,604,452),(133,571,480),(56,598,496),(0,669,516)]],
        [[(87,252,230),(125,262,307),(92,277,393),(0,287,442)],
         [(98,300,247),(139,309,341),(100,325,414),(0,346,458)],
         [(118,359,299),(156,358,393),(109,380,447),(0,401,480)],
         [(140,406,371),(159,408,449),(105,437,496),(0,464,524)],
         [(135,456,420),(142,451,455),(91,483,510),(0,554,536)]],
        [[(86,248,215),(129,262,305),(98,279,406),(0,292,450)],
         [(92,284,226),(143,292,328),(108,316,433),(0,332,466)],
         [(113,333,257),(161,329,364),(118,354,454),(0,365,477)],
         [(136,382,317),(168,364,404),(121,383,483),(0,396,507)],
         [(151,423,392),(150,400,423),(106,420,480),(0,454,521)]]]:
        u = np.linspace(-1,1,23)
        g = []
        for j,row in enumerate(controls):
            q = spline(np.array(row,float),1-abs(u))
            q[:,0] *= np.sign(u)
            q[:,1] += 12*u*(1-abs(u))*j
            q[:,0] += (1-abs(u))*j**2*(.85 if len(controls)==6 else -1.6)
            g.append(q)
        # Smooth the drape vertically and keep the creases at the central points.
        g = np.array([spline(np.array(curve),np.linspace(0,1,len(g)+2))
                      for curve in zip(*g)]).transpose(1,0,2)
        normal = np.stack([np.sin(u*1.88),u*0,np.cos(u*1.88)],-1)
        inside = g-15*normal
        shell = np.concatenate([g,inside[::-1],g[:1]])
        colors = np.ones_like(shell)
        colors[len(g):]*=.71
        colors[-1]=colors[0]
        colors[-2]=colors[1]=.90
        colors[len(g)-1]*=.68
        surface('veil',shell,flip=False,veil=True,crease=58,color=colors)
        for k in (0,-1):
            surface('selvedge',np.stack([g[:,k],inside[:,k]]),flip=k==0,veil=True)

    # Rolled leading edges follow the long diagonal arcs of the side view.
    for s in (-1,1):
        for path in [
            [(87,240,222,4,4),(99,287,236,15,13),(121,338,279,24,18),
             (146,378,340,25,20),(155,404,390,25,19),(152,431,418,20,16),
             (146,460,431,16,12),(138,483,437,1,1)],
            [(106,251,247,5,6),(128,291,288,14,16),(147,325,343,23,20),
             (163,348,396,23,19),(159,373,432,16,14),(150,402,453,1,1)],
            [(102,343,283,4,5),(115,412,316,18,14),(133,468,356,24,18),
             (150,506,411,29,23),(159,541,446,26,21),(157,578,459,18,15),
             (148,609,453,1,1)]]:
            q = spline(np.array(path,float),np.linspace(0,1,len(path)+3))
            q[:,0]*=s
            c = q[:,:3]
            _,n,b = frames(c,(s,0,-.25))
            a = np.arange(10)*np.pi/5
            g = c[:,None]+n[:,None]*q[:,None,4:5]*np.cos(a)[None,:,None]+b[:,None]*q[:,None,3:4]*np.sin(a)[None,:,None]
            color = np.ones_like(g)*(.76+.24*np.cos(a)[None,:,None])
            surface('veil_roll',g,flip=False,loop=True,color=color,veil=True)

    # Vanes traced in side projection. Rounded transverse sections give
    # the plumes a changing thickness and a raised central shaft.
    source = np.asarray(Image.open(F.picture('drawn/profile_dune_duelist.png')).convert('RGB'),float)
    for teal,stations in enumerate([
        [(194,226,228,230,106),(211,221,224,227,108),(239,213,218,223,111),(265,207,210,215,116),(295,165,186,207,144),
         (330,130,161,197,158),(370,103,140,193,171),(410,84,125,193,181),
         (450,72,113,185,188),(486,66,105,174,193),(510,65,101,160,197),
         (526,63,97,146,199),(528,63,96,141,200),(550,58,89,129,202),
         (570,48,75,108,204),(584,36,57,81,205),(590,28,30,33,206)],
        [(303,190,195,200,107),(326,153,159,163,119),(343,101,126,142,124),(361,73,100,120,128),
         (390,47,69,99,136),(420,32,48,76,145),(450,23,34,50,155),
         (478,21,27,32,163),(503,27,28,29,172)]
    ]):
        off = teal*250
        yy,xx = np.mgrid[:235,:365]
        paint = pick(source,(yy+.5)*1024/650,(xx+(200 if teal else 239))*1024/650)
        ok = (paint[:,:,0]<68)&(paint[:,:,1]>57) if teal else (paint[:,:,0]>153)&(paint[:,:,0]>paint[:,:,2]+25)
        paint[~ok] = (13,106,128) if teal else (239,215,188)
        for atlas in p.atlas:
            atlas.paste(Image.fromarray(np.uint8(paint)),(405,off))
        g = []
        for d,top,y,low,x in stations:
            a = np.arange(12)*np.pi/6
            h = min(1,(low-top)/68)
            lift = np.sin(a)*np.where(np.sin(a)>0,low-y,y-top)
            axis = x-25*h+max(0,d-360)*.21 if teal else np.interp(d,[194,239,265,295,330,410,486,550,590],
                                                 [114,136,150,155,165,205,234,263,281])
            tilt = .64 if teal else np.interp(d,[260,310,400,490,590],[0,.36,.65,.66,.53])
            # Curl the inner vane down against the wrap.
            curve = 0 if teal else -np.maximum(-np.sin(a),0)**2*h*np.interp(
                d,[260,310,370,410,486,590],[0,34,40,24,0,0])
            g.append(np.stack((axis+np.cos(a)*h*14+lift*tilt+curve,
                               y+lift,a*0+d),-1))
        g = np.array(g)
        uv = np.stack([405+np.maximum(g[:,:,2]-(200 if teal else 239),4),off+g[:,:,1]*.94+np.array(stations)[:,None,2]*.06],-1)
        surface('plume',g,'Skin',False,True,uv=uv)
    # Gold pin securing the quills at the left setting.
    pin = world([(121,226,226),(132,221,236),(145,216,253),(154,210,292),
                 (165,203,335),(186,193,397)])
    F.add('plume_pin','head','Gold',*sweep(pin,round_profile(8),(1,0,0),
          scale=scale*np.array([[4,4],[8,7],[8,6],[7,6],[5,4],[1,1]])))
    p.finish()
