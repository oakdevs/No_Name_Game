"""The Queen in 650-pixel profile coordinates. Positive d points to the nape."""
import numpy as np
from PIL import Image
from face_drawn import pick
from kit import bar, corner_normals, frames, grid_tris, outward, round_profile, spline, sweep, unit, v3
from hair_paint import ribbons
from parts_magic import crescent
from parts_profile import Profile
from parts_veil import veil_picture


def build_head(F, H):
    k = H.s * .1045 / 116
    reg = [(0, 0), (650, 430)]
    p = Profile(F.M, 'veil_queen', (192.5,374,116/105), (274,266),
                H.place((0,.879,0))+v3(0,.017,.004), k, (233,179,206), (53,20,64), (reg,reg))
    world = p.world
    p.face([
        (109,22,248,248,250,264,277,332),
        (140,73,220,220,227,241,275,380),
        (176,87,191,193,211,236,273,393),
        (209,88,179,179,191,224,270,385),
        (230,86,174,176,191,220,266,379),
        (246,85,172,176,192,221,265,373),
        (255,84,173,182,197,224,264,370),
        (264,84,176,185,201,229,263,368),
        (274,84,177,185,201,229,263,365),
        (282,84,174,185,201,229,262,361),
        (291,83,167,180,190,218,261,357),
        (297,82,160,178,188,215,259,354),
        (303,81,151,176,188,214,257,350),
        (308,80,151,175,188,214,256,346),
        (314,79,155,173,187,213,255,342),
        (319,78,161,172,186,212,254,339),
        (323,77,166,172,185,211,253,335),
        (328,76,165,171,183,210,250,330),
        (335,73,169,172,182,208,247,325),
        (340,71,170,173,181,206,245,320),
        (344,69,174,175,182,205,243,316),
        (350,66,173,175,182,205,241,310),
        (355,63,172,175,185,207,240,305),
        (361,58,172,176,189,209,238,297),
        (370,48,177,179,189,207,233,282),
        (380,33,178,180,188,201,221,259),
        (386,21,183,184,189,198,211,230),
        (392,1,192,192,193,194,195,196)],
        [(304,0),(315,30),(332,48),(348,60),(360,69),(371,76),(381,75),
         (392,72),(417,70),(436,60),(455,45),(470,24),(477,0)],
        (316,10,6,4),[(236,16),(275,9),(301,10),(319,9),(333,17)],(343,24,1),
        exceptions=[[(151,289),(234,289),(192,331)]])
    # Use the registered outer eyelid in the neutral tile. Follow the
    # actual cheek stations so this stays continuous as the camera turns.
    mesh = F.M.parts[-1]['P'].reshape(-1,3)
    x,y,d = ((mesh-p.origin)/[k,-k,-k]+[0,p.sy,p.zero]).T
    # Narrow the iris in depth while keeping the front pupil spacing.
    dx = np.abs(x)-40
    weight = np.interp(y,[252,264,282,291],[0,1,1,0])*np.clip((239-d)/12,0,1)
    mesh[:,2] += k*.34*dx*np.exp(-(dx/17)**2)*weight
    F.M.parts[-1]['N'] = corner_normals(F.M.parts[-1]['P'],100)
    x,y,d = ((mesh-p.origin)/[k,-k,-k]+[0,p.sy,p.zero]).T
    yy,xx = np.mgrid[310:383,:384]
    row = p.sy+(yy-360)*p.ratio
    side_x = []
    for h in np.unique(y):
        mask = (y==h)&(x>=0)
        mask &= d<=d[mask][x[mask].argmax()]  # discard the rear half of the ring
        u,idx = np.unique(x[mask],return_index=True)
        side_x.append(np.interp(abs(xx[0]-192)*p.ratio,u,d[mask][idx]))
    sample = pick(np.array(side_x),np.interp(row,np.unique(y),np.arange(len(side_x))),xx)
    # Use the portrait across the arch and the lash, fading before the hair.
    r = abs(xx-192)
    edge = np.interp(row,[224,240,255,266,282,293],[202,221,232,239,234,227])
    alpha = np.interp(r,[18,32,43,53,74,82],[0,0,.09,.93,1,0])
    alpha *= np.interp(row,[219,225,285,294],[0,1,1,0])*np.clip((edge-sample)/5,0,1)
    alpha = np.maximum(alpha, np.clip((r-13)/15,0,1)*np.clip((254-row)/6,0,1)
                       *np.clip((row-220)/5,0,1)*np.clip((edge-sample)/4,0,1))
    tile = np.array(p.atlas[0])
    rgb = pick(np.asarray(p.side,float),row,sample)
    tile[yy,xx] = tile[yy,xx]+alpha[...,None]*(rgb-tile[yy,xx])
    p.atlas[0] = Image.fromarray(tile)
    # Leave room between nostril, upper lip, lower lip and the chin.
    v,u = np.mgrid[389:465,150:235]
    for index,src,dst in [
            (1,[389,406,442,455,464],[389,408,438,455,464]),
            (2,[389,393,451,459,464],[389,405,441,459,464])]:
        tile = np.array(p.atlas[index])
        mapped = np.interp(v,dst,src)
        weight = np.clip((41-abs(u-192))/8,0,1)
        tile[v,u] = pick(tile.astype(float),v+(mapped-v)*weight,u)
        p.atlas[index] = Image.fromarray(tile)
    p.neck(.035,.032,-.029,.836,.95)
    p.ears([(268,81,4,274,283),(278,85,9,263,299),(300,86,10,260,296),
            (320,82,7,263,287),(326,78,4,267,276)],8)
    p.finish()

    plum = ('#291033','#57225f','#903c92','#471950')
    shade = ('#1b0b24','#391640','#692b76','#310f3e')
    ribbons(F.picture('veil_queen_hair.png'), [plum,shade]*4, shine=.9, dark=.82)
    veil_picture(F,'veil_queen_veil.png')
    F.M.materials['Silk'] = dict(F.M.materials['Veil'],texture='veil_queen_silk.png')
    veil_picture(F,'veil_queen_silk.png',deep='#994ba1',body='#c478c6',light='#ffbbfa')
    silk = Image.open(F.picture('veil_queen_silk.png')).convert('RGB')
    v,u = np.mgrid[:512,:256]
    seam = np.exp(-np.minimum(np.minimum(u,255-u),511-v)/5)
    silk.putalpha(Image.fromarray(np.uint8(93+140*seam+18*np.cos(u*.055))))
    silk.save(F.picture('veil_queen_silk.png'))

    def tube(path, normal, strip=0, chain=None, steps=17, sides=9):
        # Radii travel with each control point, across and out of the roll.
        t = np.linspace(0,1,steps)
        q = spline(path,t)
        # The skirt flares behind the waist. Follow its outer envelope.
        if chain:
            q[:,2] += np.interp(q[:,1], [334,404,500,608,740,920], [0,16,42,60,73,99])
        c = world(q[:,:3])
        n = np.asarray(normal)
        _, out, across = frames(c, spline(n,t) if n.ndim==2 else n)
        a = np.arange(sides)*2*np.pi/sides
        u = np.cos(a)
        G = c[:,None] + k*(across[:,None]*q[:,None,3:4]*u[None,:,None]
                           + out[:,None]*q[:,None,4:5]*np.sin(a)[None,:,None])
        uv = np.stack(np.meshgrid((strip+.5+.465*u)/8,.04+.92*t),-1)
        P = grid_tris(G,wrap_u=True)
        U = grid_tris(uv,wrap_u=True)
        delta = P-grid_tris(np.broadcast_to(c[:,None],G.shape),wrap_u=True)
        if (np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*delta.mean(1)).sum()<0:
            P,U = P[:,::-1],U[:,::-1]
        # Cap the buried roots and the fine ends on the same strip.
        for end in (0,-1):
            fan = np.array([[0,i,i+1] for i in range(1,sides-1)])
            cap = G[end,fan]
            axis = c[end]-c[1 if end==0 else -2]
            if np.cross(cap[0,1]-cap[0,0],cap[0,2]-cap[0,0]) @ axis < 0:
                fan = fan[:,::-1]
            P = np.concatenate((P,G[end,fan]))
            U = np.concatenate((U,uv[end,fan]))
        share = dict(share=np.clip((p.origin[1]-P[...,1]+.025)/.115,0,1)) if chain else {}
        F.add('roll','dyn:'+chain if chain else 'head','Hair',P,corner_normals(P,115),
              U,np.ones_like(P)*[.78,.46,.80],ao=.58,**share)

    # Dense underlayer at the temples and down the back.
    tube([(0,83,332,8,8),(0,112,328,84,90),(0,170,328,136,125),
          (0,239,350,134,108),(0,315,377,126,87),(0,396,428,141,69),
          (0,493,455,133,48),(0,610,465,119,42),(0,723,463,89,35),
          (0,775,457,55,30),(0,796,469,1,1)],(0,0,-1),1,'hair1',22,14)
    for s in (1,-1):
        def roll(path,n,*args,**kwargs):
            tube(np.array(path)*[s,1,1,1,1],np.array(n)*[s,1,1],*args,**kwargs)
        roll([(3,153,210,19,16),(39,177,210,28,25),(68,212,238,34,22),(85,251,267,40,23),
              (94,301,277,36,21),(94,371,277,35,19),(97,410,297,26,16),
              (103,436,338,1,1)],(1,0,.55),1)
        roll([(9,144,232,22,15),(68,132,244,28,23),(116,143,305,36,28),
              (117,174,377,36,28),(85,205,445,34,30),(33,213,471,30,23),
              (-29,197,466,4,3)],[(0,.3,1),(.65,.35,.7),(1,.25,0),(.8,.2,-.6),(0,0,-1)],0,steps=20)
        roll([(0,152,235,22,14),(48,113,266,36,27),(77,108,334,39,30),
              (80,132,400,42,27),(55,172,451,37,25),(-14,194,465,19,14),
              (-52,187,448,1,1)],[(0,1,1),(.65,1,0),(.75,.6,-.6),(0,.2,-1)],1)
        ch = 'hair0' if s>0 else 'hair2'
        roll([(77,182,306,27,24),(112,248,343,47,35),(156,304,395,56,44),
              (177,352,448,55,49),(157,402,466,43,37),(120,436,440,22,18),
              (118,462,394,1,1)],(1,0,-.25),0,ch,19,10)
        roll([(81,234,316,30,25),(127,350,366,51,39),(179,412,420,60,46),
              (195,473,458,63,48),(163,533,471,57,41),(110,572,448,32,27),
              (104,617,412,15,14),(122,640,396,1,1)],(1,0,-.26),2,'hair3' if s<0 else ch,21,10)
        roll([(79,401,397,32,21),(114,510,424,62,42),(155,592,456,74,51),
              (136,663,477,64,45),(75,717,459,45,34),(60,765,445,20,17),
              (88,789,437,1,1)],(1,0,-.32),0,ch,19)
    tube([(0,141,230,19,12),(0,93,289,52,19),(0,88,354,69,22),
          (0,120,416,60,25),(0,171,454,34,22),(0,193,452,1,1)],(0,1,-.4),2)
    for j,path in enumerate([
        [(-8,172,433,30,22),(-45,252,471,65,42),(-18,319,489,75,47),
         (53,380,510,69,44),(100,431,498,48,33),(82,497,483,25,22),(34,520,470,1,1)],
        [(-73,244,434,32,25),(-90,351,479,61,42),(-56,417,520,69,46),
         (24,484,551,66,46),(56,546,558,51,37),(42,606,544,29,24),(6,631,508,1,1)],
        [(103,346,446,25,18),(121,467,489,66,43),(108,561,519,71,49),
         (51,625,530,67,48),(-21,675,536,52,39),(-51,740,514,29,23),(-26,785,482,1,1)],
        [(-86,394,447,25,18),(-126,512,492,66,43),(-106,604,529,65,43),
         (-43,656,556,66,47),(18,708,559,60,43),(49,764,543,42,35),
         (43,817,505,22,17),(9,838,466,1,1)]]):
        tube(path,(0,0,-1),2*j,'hair1',21,9)

    up = v3(0,1,0)
    a = np.linspace(0,2*np.pi,40,endpoint=False)
    d = 335-145*np.cos(a)
    y = np.interp(d,[192,212,240,270,325,393,447,478],[163,158,161,170,197,229,248,255])
    band = world(np.stack([(149-5*np.cos(a))*np.sin(a),y,d],1))
    n = np.stack([np.sin(a),.32*np.cos(a),np.cos(a)],1)
    section = bar(k*19,k*8,.35,.8)
    section = np.roll(section, 2, axis=0)  # start on the bevel, keep the underside
    F.add('circlet','head','Gold',*sweep(band,section,n,closed=True,crease=44),ao=.5)
    start = len(F.M.parts)
    crescent(F,world((0,86,230)),unit(v3(0,.43,1)),up,84*k,depth=13*k,
             hollow=.72,shift=.314,region='head',back=True,rows=19,ao=.45)
    # Bow the arms outward in depth, staggering their taper in profile.
    for part in F.M.parts[start:]:
        P = part['P']
        axis = unit(v3(0,.43,1))
        centre = world((0,86,230))
        # Taper thickness along the moon plane, leaving the tips almost edge-on.
        rise = np.clip(((P-centre)@unit(v3(0,1,-.43))/k+84)/160,0,1)
        P -= axis*(((P-centre)@axis)*rise**5*.97)[...,None]
        P[...,1] += k*rise**3*(6*np.sign(P[...,0])-5)
        P[...,2] += k*(-11*np.sin(np.pi*rise) - 10*rise**2*np.sign(P[...,0]))
        part['N'] = corner_normals(P,48)
    F.M.material('Crystal',(1,.67,1),.09,.22,glow=.025)
    def jewel(c, normal, width, height, depth, bezel=False):
        across = unit(np.cross(up,normal))
        vertical = np.cross(normal,across)
        diamond = k*np.array([vertical*height,across*width,-vertical*height,-across*width])
        def shell(rows,mat):
            g = np.array([c+diamond*w+normal*k*z for w,z in rows])
            P = grid_tris(g,wrap_u=True)
            P = outward(P,c)
            area = np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])
            P = P[np.linalg.norm(area,axis=1)>1e-10]
            nn = corner_normals(P,22)
            light = np.clip(.58+1.1*nn[...,1]-.49*nn[...,0],.13,1.65)
            col = np.repeat(light[...,None],3,axis=2) if mat=='Amethyst' else None
            if col is not None:
                rim = np.linalg.norm((P-c)-normal*((P-c)@normal)[...,None],axis=-1)
                col *= [.94,.046,.95]
                col[(rim.min(1)>k*width*.70) & bezel] = [1,.54,1]
                mat = 'Crystal'
            F.add('jewel','head',mat,P,nn,col=col,ao=.36)
        if bezel:
            shell([(0,-8),(1.13,-8),(1.22,-5),(1.22,0),(1.14,4),(.96,4),(.94,0)],'Gold')
        shell([(0,-depth if not bezel else -4),(1,0),(.87,5),(0,depth)],'Amethyst')
    jewel(world((0,164,188)),unit(v3(0,.34,1)),30,39,23,True)
    for s in (1,-1):
        n = unit(v3(1.05*s,.05,1))
        c = world((s*108,179,237))
        crescent(F,c,n,up,33*k,turn=90*s,depth=7*k,hollow=.72,shift=.4,
                 region='head',back=True,rows=13,name='side_crescent',ao=.4)
        m = world((s*111,253,244))
        F.add('drop_link','head','Gold',*sweep([c-up*29*k+v3(-.002*s,0,-.003),m+up*18*k],round_profile(6)*k*3),ao=.5)
        jewel(m,n,18,27,15)
        # Each row follows the cloth from the edge near the face to the
        # trailing edge over the hair. Turn the last two rows under the hem.
        root = (m+[0,.017,-.008])*[s,1,1]
        guides = np.array([
            [root+[.002,0,-.003],root+[.007,0,-.009],root+[.007,0,-.014],root+[.004,0,-.021]],
            [(.116,.942,.008),(.144,.946,-.025),(.142,.948,-.048),(.156,.947,-.096)],
            [(.137,.878,.012),(.177,.886,-.056),(.185,.895,-.102),(.184,.893,-.171)],
            [(.178,.825,.021),(.211,.829,-.065),(.214,.834,-.144),(.184,.832,-.206)],
            [(.222,.758,.016),(.242,.759,-.077),(.231,.765,-.166),(.164,.775,-.257)],
            [(.235,.705,.006),(.258,.681,-.111),(.225,.687,-.194),(.132,.736,-.281)],
            [(.230,.690,-.017),(.255,.637,-.161),(.202,.644,-.230),(.142,.721,-.280)],
            [(.218,.682,-.063),(.223,.595,-.178),(.180,.625,-.234),(.169,.719,-.267)],
        ])
        u,t = np.linspace(0,1,14),np.linspace(0,1,16)
        rows = np.array([spline(g,u) for g in guides])
        G = np.stack([spline(path,t) for path in rows.transpose(1,0,2)],axis=1)
        U,T = np.meshgrid(u,t)
        fold = .012*np.sin(U*3.5*np.pi+T*2)*np.sin(T*2.6)
        G[...,0] += fold*(1-U)
        G[...,2] -= fold*U
        G[...,0] *= s
        P = grid_tris(G)
        uv = grid_tris(np.stack((U,T),-1))
        if s<0:
            P,uv = P[:,::-1],uv[:,::-1]
        chain = 'hairveil0' if s>0 else 'hairveil1'
        F.add('veil','dyn:'+chain,'Silk',P,corner_normals(P,95),
              np.clip(uv,.002,.998),share=np.clip(uv[...,1]/.07,0,1),ao=.3)
