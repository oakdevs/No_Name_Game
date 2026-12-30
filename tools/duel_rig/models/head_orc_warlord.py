"""Grommash. Sections in the 720 pixel left-facing profile, x to his left."""
from pathlib import Path

import numpy as np
from PIL import Image

from face_drawn import pick
from hair_paint import columns
from kit import bar, corner_normals, dome, frames, grid_tris, round_profile, spline, sweep, unit


def build_head(F, H):
    scale = .00071
    eye = H.place((0, .9335, -.030))

    def world(q):
        return eye + (np.asarray(q) - [0, 286, 448]) * [scale, -scale, -scale]

    def mesh(name, points, uv, region='head'):
        p = world(points)
        F.add(name, region, 'Skin', p, corner_normals(p, 95), uv / 1024, ao=.24)

    # Height, half-width, depths at the midline, nose wing, eye,
    # outer cheek, temple and occiput. The lip curls up around the tusk.
    sections = np.array([
        [138, 70, 312,315,320,329,340,352,363,374,401,442],
        [166,102, 284,286,290,300,309,320,334,354,396,466],
        [190,116, 266,268,273,280,289,301,321,344,390,482],
        [216,123, 251,252,257,264,271,285,307,334,384,496],
        [227,125, 246,247,250,256,264,275,295,327,380,500],
        [237,126, 241,242,243,246,253,266,286,320,378,502],
        [248,126, 236,235,236,238,244,260,287,322,376,504],
        [258,126, 227,224,226,231,242,266,301,328,376,505],
        [269,125, 222,222,225,235,254,280,306,329,376,506],
        [278,124, 224,226,233,246,264,284,304,327,375,507],
        [284,124, 229,231,239,249,264,284,304,325,375,507],
        [289,124, 228,230,237,248,263,284,304,323,375,507],
        [299,124, 213,217,229,243,262,282,301,319,375,507],
        [304,125, 201,204,220,239,256,272,289,315,373,506],
        [312,126, 192,195,208,220,249,269,289,315,372,504],
        [321,127, 189,191,201,215,248,272,295,317,371,502],
        [330,128, 192,195,208,222,249,274,299,319,370,500],
        [337,128, 199,203,217,232,249,273,296,316,366,495],
        [344,128, 211,214,223,235,248,269,290,311,360,490],
        [357,128, 205,208,216,230,247,263,285,307,350,480],
        [369,127, 199,201,209,226,245,258,279,301,340,468],
        [376,126, 211,213,222,231,246,254,274,296,335,455],
        [379,126, 213,215,224,234,245,252,269,290,331,449],
        [383,126, 212,214,223,233,244,249,263,286,327,442],
        [391,125, 207,209,217,228,243,254,262,278,321,435],
        [396,124, 188,191,199,208,216,222,234,270,316,430],
        [404,122, 182,183,188,197,207,216,229,271,316,425],
        [413,119, 183,185,190,199,210,219,234,277,317,419],
        [420,114, 193,196,202,217,230,244,258,287,320,410],
        [435,102, 207,209,215,227,240,254,274,298,325,390],
        [454, 80, 224,227,233,244,257,273,290,308,330,369],
        [467, 36, 262,264,270,278,285,292,302,313,331,350],
    ], float)
    y, w = sections[:, :2].T[:, :, None]
    a = np.linspace(0, np.pi/2, 9)[1:]
    x = w * np.r_[0,.12,.24,.35,.46,.59,.72,.88,1,np.cos(a)]
    d = np.c_[sections[:,2:-1], sections[:, -2:-1] + np.diff(sections[:,-2:])*np.sin(a)]
    # Recess the jaw beneath the two shafts, returning forward at the lip.
    d += 18*np.exp(-((x-73)/22)**2)*np.interp(y,[325,346,385,397,404],[0,.6,1,.18,0])
    drop = np.interp(y, [320,362,396,420,454],[0,14,26,23,0]) * np.minimum(x/91,1)**1.7
    # Carry the lower lip out beyond each tusk and turn up at the corner.
    corner = np.exp(-((x-94)/16)**2)
    d -= corner*np.interp(y,[369,383,391,396,404,413,420,435],[0,5,12,14,11,9,4,0])
    drop -= corner*np.interp(y,[357,379,396,413,435],[0,8,13,9,0])
    half = np.stack([x, y+drop, d], -1)
    rings = np.concatenate([half[:, :0:-1]*[-1,1,1], half],1)
    # Unroll by station so a recessed socket and a projecting brow both
    # have independent texels. The duplicate rear edge gets plain pigment.
    U = np.arange(-16,17)*30+512
    V = (y[:,0]-138)*1.96+24
    top = world([-13,200,395])
    axis = unit(np.array([-.145,1.,-.26]))
    # Fit the skull under the continuous lining of the tilted helmet.
    offset = world(rings)-top
    height = offset @ axis / scale
    radial = offset - scale*height[...,None]*axis
    length = np.linalg.norm(radial,axis=-1)/scale
    limit = np.interp(height,[-59,-41,-23,5],[170,123,120,116])
    rings -= radial*np.maximum(0,1-limit/np.maximum(length,1))[...,None]/[scale,-scale,-scale]
    mesh('head', grid_tris(rings,True), grid_tris(np.stack(np.meshgrid(U,V),-1),True))
    yy,xx = np.mgrid[:688,:1024]
    row = np.interp(yy,V,np.arange(len(V)))
    col = (xx-512)/30+16
    X,Y,D = pick(rings,row,col).transpose(2,0,1)
    lateral = abs(col-16)
    r = abs(X)
    root = Path(__file__).parent/'drawn'
    front = np.asarray(Image.open(root/'front_orc_warlord.png').convert('RGB'),float)
    side = np.asarray(Image.open(root/'profile_orc_warlord.png').convert('RGB').resize((720,720)),float)

    def fade(t,lo,hi):
        u = np.clip((t-lo)/(hi-lo),0,1)
        return u*u*(3-2*u)

    def mix(a,b,f):
        return a+(np.asarray(b)-a)*f[...,None]

    skin = np.array([187,131,57])
    base = mix(skin, [222,158,74],fade(Y,405,220))
    fy = np.interp(Y,[138,187,226,269,286,300,321,344,365,395,425],
                   [133,153,179,212,225,233,249,269,285,317,339])
    fx = 311+X/1.26
    # Mirror under the leather and remove the ivory from the complexion.
    frontal = mix(pick(front,fy,fx),pick(front,fy,622-fx),fade(X,-74,-92))
    mask = fade(lateral,7.9,6.2)*fade(Y,185,207)*fade(Y,362,334)
    mask *= 1-fade(r,31,47)*fade(Y,332,344)
    mask *= 1-fade(r,75,97)*fade(Y,229,198)
    mask *= 1-fade(r,63,89)*fade(Y,245,217)*(X<0)
    face = mix(base,frontal,mask)
    portrait = pick(side,Y,D)
    valid = fade(lateral,9,7.5)*fade(D,360,331)*fade(Y,194,223)*fade(Y,364,334)
    nose = fade(Y,299,315)*fade(Y,350,335)*.23
    face = mix(face,portrait,valid*fade(lateral,4.2-2*nose,6.6-2.5*nose))
    # Limit the nostril to the underside of the nose wing.
    wing = fade(Y,295,315)*fade(Y,359,337)*fade(r,81,55)
    nose_color = mix([146,78,28],[248,184,92],fade(Y,345,310))
    nose_color = mix(nose_color,[105,49,19],.7*np.exp(-((Y-340+.19*r)/4)**2))
    nose_color = mix(nose_color,[216,146,62],fade(r,38,57)*fade(Y,350,331))
    face = mix(face,nose_color,wing)
    # Keep brow pigment off the central bridge and shade the alar fold.
    bridge = fade(r,36,12)*fade(Y,271,281)*fade(Y,309,296)
    face = mix(face,[220,149,63],bridge)
    fold = np.hypot((r-32)/16,(Y-326)/12)
    face = mix(face,[101,47,16],fade(abs(fold-1),.37,.05)*fade(r,30,45)*.55)
    face = mix(face,[59,24,8],fade(np.hypot((r-34)/9,(Y-330+.2*(r-34))/4.5),1.3,.65))
    # Wrap the eye around the orbital ridge. Use depth on the outer lid.
    u = (r-56)*.55+(D-264)*.45
    mid = 287-.185*u
    span = np.sqrt(np.maximum(0,1-((u-5)/26)**2))
    aperture = abs(Y-mid)-10*span
    socket = fade(abs(u-5),34,26)*fade(abs(Y-mid),18,12)
    eye_color = mix([141,80,33],[255,246,218],fade(aperture,3,-1))
    eye_color = mix(eye_color,[51,20,8],fade(abs(aperture),3,.8))
    iris = np.hypot((u+6)*.95,Y-mid)
    eye_color = mix(eye_color,[55,19,5],fade(iris,12,10))
    eye_color = mix(eye_color,[246,116,12],fade(iris,10,8))
    eye_color = mix(eye_color,[33,11,4],fade(iris,5,3))
    eye_color = mix(eye_color,[255,255,240],fade(np.hypot(u+9,Y-mid+3),2.8,1))
    face = mix(face,eye_color,socket)
    # Follow the scar down the right cheek without carrying the
    # adjacent tusk or leather pixels across it.
    scar_x = np.interp(fy,[233,241,253,276,301],[278,263,246,232,223])
    scar = pick(front,fy,311+X/1.26)
    face = mix(face,scar,fade(Y,303,318)*fade(fy,300,277)*fade(abs(311+X/1.26-scar_x),13,6))
    # Lower muzzle with a separate seam and painted lip roll.
    seam = 376+30*(r/90)**2
    lip = mix([174,103,40],[233,170,85],np.exp(-((Y-seam+10)/10)**2))
    lip = mix(lip,[246,183,102],.88*np.exp(-((Y-seam-9)/9)**2))
    lip = mix(lip,[209,143,61],fade(Y-seam,12,22))
    face = mix(face,lip,fade(Y,340,361)*fade(lateral,8,5))
    # A raised lower lip sweeps around the corners of the mouth.
    roll = Y-seam + 19*fade(r,82,108)
    line = fade(lateral,7,5.7)
    face = mix(face,[106,54,24],line*fade(roll,28,44)*fade(roll,52,42))
    face = mix(face,[249,187,102],line*.75*np.exp(-((roll-21)/6)**2))
    atlas = Image.new('RGB',(4096,1024),tuple(skin))
    for i in range(4):
        rgb = face.copy()
        if i in (2,3):
            lid = 287 - (r-54)*.14 + (1 if i==2 else -1)*3*np.cos((r-54)/24)
            closed = mix([183,113,52],[227,161,83],fade(Y-lid,-10,6))
            closed = mix(closed,[57,24,12],fade(abs(Y-lid),4,.8)*fade(abs(r-57),37,25))
            rgb = mix(rgb,closed,fade(abs(Y-mid),22,12)*fade(lateral,6.9,6)*fade(r,10,29))
        if i in (1,2):
            h = 13 if i==1 else 16
            v = (Y-seam+1)/h
            mouth = pick(front,304+v*13,315+X*.68)
            opening = fade(abs(v),1.1,.87)*fade(lateral,4.8,3.9)
            rgb = mix(rgb,[55,20,11],fade(abs(v),1.21,1)*fade(lateral,5.6,4))
            rgb = mix(rgb,mouth,opening)
        else:
            rgb = mix(rgb,[54,22,9],fade(abs(Y-seam),3.6,.7)*fade(lateral,5.5,4))
        tile = Image.fromarray(np.uint8(np.clip(rgb,0,255)))
        tile.paste(tuple(skin),(0,0,26,26))
        atlas.paste(tile,(1024*i,0))
        ear_paint = side[220:380,330:475].copy()
        ey,ed = np.mgrid[220:380,330:475]
        edge = np.interp(ed,[360,380,400,435,455,465],[291,268,257,244,244,248])
        ear_paint[(ey<edge+2)|(ed>454)|((ey>322)&(ed>398))] = [211,145,62]
        atlas.paste(Image.fromarray(ear_paint.astype('uint8')),(1024*i+30,720))
    atlas.save(F.picture('orc_warlord_face.png'))

    # A continuous roll passes in front of the tooth sockets and curls
    # back along their outer walls. Sample the plain skin swatch.
    rim = [(0,406,195),(35,410,201),(66,422,215),(84,424,232),
           (93,415,251),(94,393,266),(92,374,278)]
    path = [(-x,h,z) for x,h,z in rim[:0:-1]]+rim
    t = np.linspace(0,1,41)
    P,N = sweep(spline(world(path),t),round_profile(10),
                scale=scale*np.interp(abs(t-.5),[0,.2,.31,.42,.5],[14,15,14,10,2]),crease=80)
    shade = np.clip(.96+.22*N[...,1],.65,1)
    F.add('lip','head','Skin',P,N,np.full(P.shape[:2]+(2,),.004),
          col=np.stack([shade,shade**1.55,shade**2],-1),ao=.24)

    angles = np.arange(16)*np.pi/8
    neck = np.array([np.stack([np.sin(angles)*rx,0*angles+y,d-np.cos(angles)*rz],-1)
                     for y,rx,d,rz in [(320,86,403,84),(410,98,403,97),(530,110,423,116),(570,109,438,111)]])
    mesh('neck',grid_tris(neck,True,True),np.full((96,3,2),4.),'neck')

    # Rim, bowl and back of the pointed ears. The earring crosses the lobe.
    outline = np.array([(363,300,113),(365,284,123),(377,269,143),(403,254,169),
                        (435,243,197),(454,241,210),(459,245,212),(457,256,206),
                        (448,281,194),(439,308,181),(427,332,168),(413,349,151),
                        (399,354,140),(383,352,131),(371,340,123),(364,321,115)])
    for s in (-1,1):
        ear = []
        for k,bump in [(0,-17),(.31,-15),(.55,1),(.79,13),(.93,9),(1,0),(.91,-14),(.5,-32),(0,-41)]:
            d,y0,x = ([401,308,143]+(outline-[401,308,143])*k).T
            ear.append(np.stack([s*(x+bump),y0,d],-1))
        g = grid_tris(np.array(ear),s<0,True)
        uv = g[..., [2,1]]+[-300,500]
        uv[6*2*len(outline):] = 4
        mesh('ear',g,uv)
        H.hoop(H.local(world([s*159,355,411])),28*scale,9*scale,axis=(s*.74,0,.8),mat='Gold')
        path = [(s*68,406,249),(s*69,391,244),(s*71,372,246),(s*58,331,247)]
        # The left tooth has a chipped, uneven tip.
        t = np.linspace(0, .75 if s>0 else 1, 10)
        tooth = spline(world(path),t)
        radius = np.interp(t,[0,.27,.58,.75,1],[12,19,16,11,1])
        P,N = sweep(tooth,round_profile(12),scale=radius*scale,crease=70)
        if s>0:
            at = np.abs((P-tooth[-1]) @ unit(tooth[-1]-tooth[-2]))<1e-7
            P[...,1] += at*scale*(5*np.sin((P[...,0]-tooth[-1,0])/scale*.36))
            N = corner_normals(P,58)
        shade = np.interp(P[...,1],tooth[:,1],[.52,.62,.75,.87,.96,1,1,1,1,1])
        F.add('tusk','head','Ivory',P,N,col=np.stack([shade,shade**1.35,shade**2],-1),ao=.4)

    # The brim is a tilted plane shared by the cap, ridge and rivets.

    def spin(name,mat,rows,n=28,crease=45):
        return F.spin(name,'head',mat,np.array(rows)*scale,top,axis,sides=n,crease=crease,ao=.48)

    spin('helm','Plate',[(121,5),(118,23),(110,45),(95,64),(76,82),(52,93),(29,97),(1,99)],crease=65)
    hx,hz = spin('brim','Steel',[(85,-23),(128,-23),(134,-19),(135,-13),(134,17),(130,22),(114,22)],32)
    spin('boss','Steel',[(40,91),(45,95),(45,102),(41,105),(35,106),(34,110),(1,110)],20)
    spin('spike','Ivory',[(34,108),(21,136),(2,183),(.2,184)],18,65)
    for a in np.arange(15)*np.pi*2/15+.09:
        n = hx*np.cos(a)+hz*np.sin(a)
        P,N = dome(top+(n*133+axis*5)*scale,n,11*scale,10*scale,10,3)
        value = .07+.93*np.clip(N @ n+.32*N[...,1],0,1)**2
        F.add('stud','head','Gold',P,N,col=np.stack([value,value**1.5,value**2],-1))

    # Leather edging and the hanging right strap.
    spin('lining','Strap',[(79,-44),(124,-41),(129,-35),(129,-21),(115,-14)])
    leather = world([(-85,180,297),(-100,200,307),(-116,221,319),
                     (-122,272,319),(-126,310,324),(-129,338,327),(-128,348,329)])
    normal = unit(np.array([[-.66,0,.75],[-.7,0,.72],[-.76,0,.65],[-.83,0,.56],
                            [-.88,0,.47],[-.9,0,.42],[-.9,0,.42]]))
    F.add('chin_strap','head','Strap',*sweep(leather,bar(.025,.007),normal))
    F.loop('chin_buckle','head','Gold',leather[2]+normal[2]*.006,normal[2],
           leather[1]-leather[3],(.022,.021),.0055,.005,pin=False)
    for j in [3,4,5]:
        F.add('eyelet','head','Dark',*dome(leather[j]+normal[j]*.0069,normal[j],.0018,.0006,7,2))
    rear = world([(-12,219,501),(1,254,501),(25,288,505),(55,319,517),(83,353,516),(99,380,486)])
    F.add('rear_strap','head','Strap',*sweep(rear,bar(.024,.007),(.4,0,-1)))

    # Sweep the pigment along each lock from its embedded root to its point.
    B = ('#451511','#8b3829','#be5c45','#592015')
    C = ('#401610','#72291d','#ac4936','#4a1913')
    columns(F.picture('orc_warlord_hair.png'),[B,C,B,C,B,C,B,C],contrast=.28,lines=5)

    def lock(path, width, thick, out, strip, root=.025, end=.025, swing=False, steps=10):
        t = np.linspace(0,1,steps)
        c = spline(world(path),t)
        _,n,b = frames(c,np.array(out,float))
        size = np.interp(t,[0,.15,.36,.53,.72,.88,1],[root,.56,.93,1,.83,.48,end])
        a = np.arange(10)*2*np.pi/10
        u = np.cos(a)
        ridge = np.sin(a)*(1+.105*np.cos(6*a))
        rings = c[:,None]+scale*size[:,None,None]*(width*b[:,None]*u[None,:,None]+thick*n[:,None]*ridge[None,:,None])
        p = grid_tris(rings,True,True)
        uv = grid_tris(np.stack(np.meshgrid((strip+.5+.475*u)/8,.01+.98*t),-1),True,True)
        weights = {} if not swing else dict(share=.05+.5*np.clip((.775-p[...,1])/.075,0,1))
        F.add('beard_tail' if swing else 'lock','dyn:hair0' if swing else 'head','Hair',
              p,corner_normals(p,85),uv,ao=.42,**weights)

    for s in (-1,1):
        def tuft(path,w,h,angle,j,**kw):
            lock([(s*x,y,d) for x,y,d in path],w,h,(s*np.sin(angle),0,np.cos(angle)),j,**kw)
        tuft([(110,294,365),(117,341,361),(126,383,387),(116,424,389)],29,19,1.6,1)
        tuft([(117,358,296),(128,392,350),(133,433,376),(109,490,358)],41,24,1.25,2)
        tuft([(113,385,281),(117,435,323),(109,485,321),(87,527,279)],44,31,1.1,3)
        tuft([(93,389,290),(93,444,291),(81,488,293),(53,531,245)],38,33,.85,4)
        tuft([(30,418,239),(43,460,248),(39,506,242),(16,535,218)],37,38,.45,5)
        tuft([(99,278,437),(127,341,451),(151,363,454),(152,397,440)],36,23,1.8,2)
        tuft([(90,274,445),(127,324,485),(141,357,518),(147,386,504)],41,30,2.13,3)
        tuft([(73,264,451),(104,305,493),(133,322,548),(133,361,567)],25,20,2.05,4)
        tuft([(56,269,478),(80,330,516),(90,366,540),(85,390,540)],38,28,2.55,5)
        tuft([(23,271,484),(30,337,516),(28,364,536),(15,399,523)],37,27,2.94,3)
        tuft([(9,260,487),(11,291,499),(17,334,513),(6,395,536)],25,18,3.02,2)
        tuft([(45,270,480),(48,325,510),(53,370,526),(50,435,507)],31,23,2.72,0)
    lock([(0,406,203),(0,466,200),(0,514,196),(0,568,202)],59,35,(0,0,1),0,end=.49)
    for s in (-1,1):
        lock([(s*68,426,240),(s*52,467,201),(s*34,511,184),(s*9,550,188)],
             23,18,(s*.45,0,1),4)
    for s in (0,-1,1):
        x,y,d = (s*94,526,221) if s else (0,568,202)
        if s:
            tuft_path = [(x*1.12,402,261),(x*1.05,454,244),(x,495,228),(x,y,221)]
            lock(tuft_path,35,39,(s*.35,0,1),6,end=.58)
        reg = 'head' if s else 'dyn:hair0'
        band = [(20,-22),(32,-22),(34,-18),(34,-14),(31,-11),(31,10),
                (34,13),(34,18),(32,22),(20,22)]
        F.spin('beard_ring',reg,'Gold',np.array(band)*scale,world([x,y,d]),
               (s*.09,-1,.19),sides=16,**({} if s else {'share':.05}))
        lock([(x,y+9,d),(x*.99,y+38,d-24),(x*.97,y+65,d-46),
              (x*.90,618 if s else 656,d-63 if s else d-14)],36,35,(0,0,1),2 if s else 0,root=.86,swing=not s)
