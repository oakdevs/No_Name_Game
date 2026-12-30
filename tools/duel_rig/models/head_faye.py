"""Faye. Coordinates in the 760 square profile, measured down and back."""
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, frames, sweep, round_profile, spline, unit
from parts_profile import Profile
from parts_finery import ball_mesh
from parts_puffs import plume
from hair_paint import ribbons


def head(F, H):
    scale = H.s * .103 / 160
    reg = [(0, 0), (760, 430)]
    p = Profile(F.M, 'faye', (196,382,160/97.5), (410,301),
                H.place((0,.879,0)), scale, (191,99,58), (54,29,25), (reg,reg))
    world = p.world
    p.face([
        (238,44,239,240,245,256,299,372),
        (283,89,187,188,202,238,300,411),
        (322,104,170,171,182,223,301,433),
        (349,110,162,163,176,215,303,438),
        (370,111,159,160,171,209,301,438),
        (383,112,159,160,171,210,301,436),
        (394,112,162,166,186,225,301,432),
        (407,111,167,176,192,230,301,427),
        (417,111,167,177,192,230,302,423),
        (427,110,163,175,191,227,303,420),
        (440,108,154,169,181,224,303,412),
        (450,106,142,166,180,224,303,405),
        (455,105,135,165,180,224,303,399),
        (461,104,133,163,180,224,303,393),
        (467,102,135,161,180,223,302,386),
        (473,100,140,160,180,222,301,381),
        (480,97,150,160,179,222,300,376),
        (486,94,152,159,178,220,298,369),
        (493,91,149,156,177,218,294,360),
        (497,89,145,154,176,216,292,356),
        (503,86,148,154,176,213,288,348),
        (508,83,154,155,176,211,285,341),
        (511,81,155,156,176,210,283,336),
        (517,77,152,156,176,207,278,326),
        (523,72,154,157,176,205,273,317),
        (532,64,161,162,177,203,264,303),
        (540,56,163,163,177,200,254,290),
        (552,41,161,162,170,192,235,269),
        (561,29,165,166,172,185,215,243),
        (568,17,173,174,177,183,196,212),
        (570,3,181,181,182,184,186,188)],
        [(318,0),(337,34),(350,57),(364,67),(383,67),(393,65),
         (403,52),(418,48),(431,52),(451,42),(469,26),(480,0)],
        (470,15,7,7), [(370,23),(411,10),(441,11),(462,14),(478,10),(497,23)],
        (509,30,2), [[(165,314),(193,338),(218,314)]])
    # Roll the lip towards the cheeks within the first few millimetres.
    face = F.M.parts[-1]
    P = face['P']
    X,Y,D = ((P-p.origin)/[scale,-scale,-scale]+[0,410,301]).transpose(2,0,1)
    strength = np.interp(Y,[467,473,511,540,552],[0,1,1,1,0])*(D<210)
    first = (abs(X)<8.1) & (D<210)
    rim = first.all(1) & (Y.mean(1)>472) & (Y.mean(1)<545)
    face['uv'][rim,:,0] = (480+np.abs(X[rim])*3)/1024
    P[...,0] *= 1-.996*strength*first
    face['uv'][~rim,:,0] -= (.996*strength*first*X/p.ratio/1024)[~rim]
    P[...,2] -= scale*strength*np.interp(abs(X),[0,6,14,28,50],[0,6,5,4,0])
    P[...,1] -= scale*np.interp(Y,[523,570],[0,5])
    p.neck(.034,.033,-.015,.84,.969)
    # Repack the profile ear into the shared ear island.
    ear = np.empty((200,220,3),dtype=np.uint8)
    ear[:] = p.skin
    ear[0:110,130:220] = np.asarray(p.side.crop((310,390,400,500)))
    # Remove gold from the painted lobe. The hinged piece is solid.
    red,green,blue = ear.astype(float).transpose(2,0,1)
    ear[(green > .56*red) | (red < 72)] = p.skin
    for index,tile in enumerate(p.atlas):
        # Suppress vertical fragments of the illustrated side locks just
        # beyond the lash. Feather at a different width under the brow.
        y,x = np.mgrid[:710,:384]
        edge = np.interp(y,[330,344,350,357,370,395],[63,61,65,62,57,54])
        mix = np.clip((edge-abs(x-192))/5,0,1)[...,None]
        rgb = np.array(tile.crop((0,0,384,710)),float)
        rgb = p.skin + (rgb-p.skin)*mix
        from face_drawn import pick
        tip = abs(x-192)
        # A separate chart for the two steep lip returns. The central
        # teeth can then meet in front without painting over the lip.
        if index == 2:
            # Let the lower lip descend over the chin in the shout.
            rgb = pick(rgb,y-np.interp(y,[389,406,428,440,454,470],[0,5,2,3,2,0])*np.clip((40-tip)/10,0,1),x)
        rim_color = rgb[:,192:193].copy()
        if index in (1,2):
            top,base = [(408,435),(402,445)][index-1]
            v = (np.arange(710)-top)/(base-top)
            mask = np.clip(np.minimum(v,1-v)*12+1,0,1)[:,None,None]
            shade = np.interp(v,[0,.28,.78,1],[1,.72,.88,1.28])
            rim_color += (shade[:,None,None]*[154,63,40]-rim_color)*mask
        tile.paste(Image.fromarray(np.repeat(rim_color.astype('uint8'),60,1)),(467,0))
        if index in (0,1):
            # Keep the iris upright through the concave upper socket.
            w = np.clip((16-abs(y-360))/5,0,1)*np.clip((20-abs(tip-35))/7,0,1)
            col = tip+.24*(tip-35)-.8-.045*(360-y)
            rgb += (pick(rgb,y,192+np.sign(x-192)*col)-rgb)*w[...,None]
        # Fade the blunt end of the painted liner under the fine tip.
        if index in (0,1):
            erase = np.clip((tip-50)/6,0,1)*np.clip((y-343)/5,0,1)*np.clip((368-y)/6,0,1)
            rgb += (np.array([163,80,48])-rgb)*erase[...,None]
        center = [350,353,358,365][index] - .69*(tip-54)
        line = np.clip((62-tip)*.55-abs(y-center),0,1)*np.clip((tip-46)/6,0,1)
        rgb += (np.array([15,6,6])-rgb)*line[...,None]
        tile.paste(Image.fromarray(rgb.astype('uint8')))
        tile.paste(Image.fromarray(ear),(400,835))
    p.ears([(393,118,4,355,373),(399,122,12,342,381),(410,125,17,331,388),
            (427,126,19,325,391),(445,124,17,320,386),(462,129,18,319,372),
            (477,132,15,323,355),(483,134,10,332,344)],n=10)
    p.finish()

    brown = ('#211011','#3c211b','#825246','#452820')
    dark = ('#190d0d','#321b18','#73453a','#36201b')
    ribbons(F.picture('faye_hair.png'), [brown,dark], shine=.90,dark=.83)

    def curl(path, normal, steps=10, sides=8, strip=0, thick=.85):
        # Radius is traced together with the centreline. Carry pigment around
        # each bend without projecting the farther curls onto the near ones.
        t = np.linspace(0,1,steps)
        q = spline(path,t)
        c = world(q[:,:3])
        _, n, b = frames(c,normal)
        a = np.arange(sides)*2*np.pi/sides
        r = np.maximum(q[:,3:4],0)*scale
        G = c[:,None]+r[:,:,None]*(b[:,None]*np.cos(a)[:,None]+thick*n[:,None]*np.sin(a)[:,None])
        uv = np.stack(np.broadcast_arrays((strip+.5+.48*np.cos(a))/2,.02+.96*t[:,None]),-1)
        # Radial normals stay smooth at the very tight return of a curl.
        radial = b[:,None]*np.cos(a)[:,None]+n[:,None]*np.sin(a)[:,None]/thick
        tangent = unit(np.gradient(c,axis=0))
        slope = np.gradient(r[:,0])/np.linalg.norm(np.gradient(c,axis=0),axis=1)
        N = unit(radial-tangent[:,None]*np.clip(slope,-1,1)[:,None,None])
        P = grid_tris(G,True,True)
        F.add('curl','head','Hair',P,grid_tris(N,True,True),grid_tris(uv,True,True),
              np.broadcast_to([.85,.59,.50],P.shape),ao=.55)

    # Tilted rings follow the band, then contract towards the neckline.
    a = np.arange(32)*np.pi/16
    rows = []
    for w,y,d,r,h in [(0,196,314,0,0),(71,204,312,67,0),(111,229,309,104,10),
                       (137,275,310,130,28),(145,320,316,143,60),
                       (146,362,319,145,77),(139,389,325,144,66),
                       (124,422,354,106,54),(107,462,368,85,39),
                       (80,506,377,59,18),(46,535,379,37,6),(0,557,376,0,0)]:
        rows.append(np.stack([w*np.sin(a),y-h*np.cos(a),d-r*np.cos(a)],-1))
    G = world(rows)
    p.add('cap',grid_tris(G,True,True),np.broadcast_to([.75,.48],(2*(len(rows)-1)*32,3,2)),'Hair')
    for s in (-1,1):
        def lock(path, normal, *args, **kw):
            curl([(s*x,y,d,w) for x,y,d,w in path],(s*normal[0],*normal[1:]),*args,**kw)
        for j in range(3):
            lock([(0,221+j*25,245-j*28,16),(47,221+j*24,230-j*22,26),
                  (100,244+j*26,249-j*13,27),(132,269+j*27,297,22),(125,260+j*33,377,0)],
                 (.45,.64,.68),8,6,j%2,.63)
        lock([(38,286,192,18),(17,313,172,19),(0,338,167,0)],(0,0,1),8)
        lock([(58,285,203,11),(81,329,208,14),(103,352,228,0)],(.5,0,1),7)
        lock([(91,303,227,21),(117,345,260,31),(128,382,293,25),
              (133,423,299,25),(119,442,282,24),(100,454,253,22),
              (98,474,242,20),(111,490,255,16),(124,505,274,15),
              (122,517,265,10),(111,524,248,7),(106,536,245,5),(102,533,258,0)],
             (1,0,.55),28,9,0,.81)
        lock([(111,320,249,16),(134,371,295,27),(130,393,329,25),(109,392,380,3)],
             (1,0,.3),8,6,1)
        lock([(5,204,321,8),(24,212,374,18),(65,248,426,23),
              (81,308,445,20),(89,372,437,0)],(.4,.55,-1),8,6,1)
        for j in range(3):
            lock([(26+j*34,411,440-j*9,17),(22+j*35,469,446-j*11,29),
                  (13+j*33,512,433-j*10,26),(j*29,552-j*11,386,0)],
                 (.22,0,-1),8,6,j%2)
        lock([(62,458,401,20),(76,499,436,35),(72,526,425,29),
              (58,531,394,19),(49,513,384,0)],(.86,-.3,-.4),10)
        lock([(29,487,377,20),(33,536,398,28),(25,546,380,20),(19,517,360,0)],(1,0,0),9)
        # Shorter curl on the feather side.
        if s < 0:
            lock([(116,328,261,13),(138,372,274,19),(150,397,286,18),
                  (168,416,298,16),(173,443,313,13),(162,464,319,10),(144,472,322,0)],
                 (.35,0,1),15)
    # Stagger the rolls in latitude. Each spirals out of the core and
    # returns beneath the next roll, with a narrower inner tip.
    for s in (-1,1):
        center = np.array([s*157,231,521 if s>0 else 380])
        size = np.array([141,182,152 if s>0 else 142])
        a,t = np.meshgrid(np.arange(10)*np.pi/5,np.linspace(-np.pi/2,np.pi/2,7))
        core = np.stack([np.sin(a)*np.cos(t),np.sin(t),np.cos(a)*np.cos(t)],-1)
        G = world(center+core*size*.81)
        P = grid_tris(G,False,True)
        p.add('puff',P,np.broadcast_to([.75,.48],(*P.shape[:2],2)),'Hair')
        k = 0
        for elev,count,phase in [(-66,2,.3),(-31,6,.08),(12,6,.56),(57,3,.1)]:
            for j in range(count):
                angle = 2*np.pi*(j+phase)/count
                lat = np.radians(elev+5*np.sin(k*4))
                n = np.array([s*np.sin(angle)*np.cos(lat),np.sin(lat),-np.cos(angle)*np.cos(lat)])
                u = np.array([s*np.cos(angle),0,np.sin(angle)])
                v = np.cross(u,n)*s
                path = []
                # A broad arch with both tips buried. Rotate each arch in
                # the local tangent plane to break up the rows of curls.
                turn = np.radians(-82+38*np.sin(k*4)+156*(k%3==0))
                for b in np.linspace(-1,1,9):
                    along = 68*np.sin(1.47*b)
                    across = 48*(1-np.cos(1.95*b))
                    c = center+n*(size*.61+31-55*b**4)
                    c += u*(along*np.cos(turn)-across*np.sin(turn))
                    c += v*(along*np.sin(turn)+across*np.cos(turn))
                    c[0] -= s*.10*(c[1]-228)
                    path.append([*c,58*np.sqrt(1-b*b)*(1-.14*b)])
                curl(path,n*[1,-1,-1],10 if k%4 else 9,8,int(k%5==1),.98)
                k += 1

    def band(a):
        return np.stack([157*np.sin(a),360-78*np.cos(a)-13*np.sin(a)**2,323-157*np.cos(a)],-1)
    a = np.arange(48)*np.pi/24
    c = world(band(a))
    _,n,b = frames(c,np.stack([np.sin(a),a*0,np.cos(a)],-1),True)
    profile = np.array([(-23,-28),(-23,5),(-21,9),(21,9),(23,5),(23,-28)])
    P,N = sweep(c,profile*scale,n,closed=True)
    F.add('band','head','Tabard',P,N,ao=.35)

    def jewel(c,x,y,n,w,h):
        corners = np.array([x*w,y*h,-x*w,-y*h])*scale
        P = np.stack([corners,np.roll(corners,1,0),np.tile(n*scale*10,(4,1))],1)
        if np.cross(P[0,1]-P[0,0],P[0,2]-P[0,0])@n < 0:
            P = P[:,::-1]
        if h>20:
            back = P[:,::-1].copy()
            back[:,0] = -n*scale*14
            P = np.concatenate([P,back])
        p.add('stud',P+c,mat='Gold',crease=12)
    for k in range(0,48,3):
        jewel(c[k]+n[k]*scale*8,unit(c[(k+1)%48]-c[k-1]),b[k],n[k],19,17)
    clip = world((-125,290,191))
    plume(H.add,H.local(clip),H.local(world((-229,32,163))),unit(np.array([-.72,0,1.])),
          .032,('Turquoise','Turquoise'),bend=-.007,ao=.35)
    P,N = ball_mesh(clip+[.003,0,-.005],.009,7,4)
    F.add('mount','head','Gold',P,N,ao=.3)
    jewel(clip+scale*np.array([-3,16,4]),np.array([.89,0,.45]),np.array([-.29,1,0]),np.array([-.5,0,1]),17,44)
    for s in (-1,1):
        a = np.arange(18)*np.pi/9
        loop = world(np.stack([145*s+18*s*np.cos(a),506+24*np.sin(a),340+21*np.cos(a)],-1))
        P,N = sweep(loop,round_profile(6)*scale*6,[s,0,.41],closed=True,crease=80)
        F.add('hoop','head','Gold',P,N,ao=.3)
        for y,r,elong,mat in [(483,9,1.48,'Gold'),(532,6,1.85,'Gold'),(553,18,1,'Turquoise')]:
            P,N = ball_mesh(world((145*s,y,340)),r*scale,10 if r>10 else 7,7 if r>10 else 5,elong)
            F.add('drop','head',mat,P,N,ao=.3)
    print('head triangles',F.M.tris())
