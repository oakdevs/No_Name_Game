"""The archer in 650-pixel profile coordinates. Positive d points to the nape."""
import numpy as np
from PIL import Image
from parts_profile import Profile, HERE
from face_drawn import pick
from kit import grid_tris, sweep, round_profile, dome, unit, corner_normals


def build_head(F, H):
    scale = H.s * .00071 / 1.2
    knots = [(0, 0), (650, 430)]
    p = Profile(F.M, 'archer_1', (197,431,1.46), (352,310),
                H.place((0,.879,0)) + [0,.02426,.028], scale, (143,153,41), (89,46,34), (knots, knots))
    side = np.asarray(Image.open(HERE/'drawn/profile_archer_1.png').resize((650,650)),float)
    def paste(rgb, pos, tiles=p.atlas):
        patch = Image.fromarray(np.clip(rgb,0,255).astype('uint8'))
        for tile in tiles:
            tile.paste(patch,pos)

    def grid(name, g, uv, wrap=False, flip=True, tint=1):
        p.add(name, grid_tris(p.world(g),flip,wrap),
              grid_tris(uv,flip,wrap)/1024,tint=tint)

    def cord(name, path, radius, mat, normal=None, n=7, loop=False, tint=1):
        q,_ = sweep(p.world(path),round_profile(n),normal,closed=loop,
                    scale=np.broadcast_to(radius,len(path))*scale,crease=100)
        p.add(name,q,mat=mat,tint=tint)

    # Blend from the jaw into a swept throat, returning to the collar centre.
    a = np.arange(24)*np.pi/12
    neck = [(435,48,251,377),(475,49,246,379),(502,50,235,380),
            (514,52,245,378),(519,54,252,378),(530,56,261,382),
            (542,58,269,389),(554,59,280,399),(568,60,296,411),
            (589,61,313,426),(608,62,320,438),(641,66,323,447)]
    g = np.array([np.stack((w*np.sin(a),y+0*a,(b+h)/2-(h-b)/2*np.cos(a)),1)
                  for y,w,b,h in neck])
    q = grid_tris(p.world(g),True,wrap_u=True)
    F.M.add('neck','neck','Skin',q,corner_normals(q),np.full((*q.shape[:2],2),.004),ao=.5)
    # Forehead, recessed sockets, cheek and the forward curl of the jaw.
    # y, half width, midline, inner eye, pupil, canthus, temple, back
    rows = [
        (195,66,239,240,249,270,310,390),(240,114,186,187,201,244,315,432),
        (271,131,174,176,191,236,317,455),(300,137,163,164,181,233,320,454),
        (320,138,155,158,184,251,316,453),(330,137,156,161,185,259,314,452),
        (341,136,161,171,201,275,312,449),(352,135,165,178,206,275,310,446),
        (364,133,165,175,204,268,307,443),(374,130,163,170,193,239,306,439),
        (390,125,156,162,185,234,305,433),(412,118,152,156,182,232,304,414),
        (430,110,151,157,191,245,302,394),(440,105,155,161,198,248,301,377),
        (449,99,154,164,201,246,299,356),(454,95,159,173,205,245,297,346),
        (457,92,166,176,204,243,295,344),(462,88,160,170,201,244,293,342),
        (468,82,161,169,200,243,291,340),(481,70,165,172,203,249,286,332),
        (496,54,162,168,199,246,281,318),(510,39,160,164,185,226,260,286),
        (519,28,163,165,178,200,220,239),(525,16,171,172,178,186,191,198),
        (528,2,181,181,182,183,184,185)]
    y,w,r,b,m,o,t,h = np.array(rows,float).T[:,:,None]
    f = np.array([0,.08,.16,.24,.33,.42,.5,.58,.66,.74,.81,.87,.92,.96,.99,1])
    x = w*f
    d = np.array([np.interp(f,[0,.19,.47,.84,.94,.99,1],[R,B,M,O,O+.34*(T-O),T-15,T])
                  for _,_,R,B,M,O,T,_ in rows])
    d[:,1:-1] = .2*d[:,:-2]+.6*d[:,1:-1]+.2*d[:,2:]
    # Broaden the part of each socket behind the iris in front projection.
    for j in range(6,10):
        d[j] = np.interp(f,[0,.19,.30,.43,.57,.70,.84,.94,.99,1],
                         [r[j,0],b[j,0],191,199,210,238,o[j,0],289,297,t[j,0]])
    a = np.linspace(0,np.pi/2,7)[1:]
    X = np.c_[x,w*np.cos(a)]
    D = np.c_[d,t+(h-t)*np.sin(a)]
    U = np.c_[x,w*(1+a)]
    both = lambda q,s: np.c_[s*q[:,1:][:,::-1],q]
    G = np.stack((both(X,-1),np.broadcast_to(y,both(X,-1).shape),both(D,1)),-1)
    # Tuck the underside above the collar through the forward tilt.
    G[...,1] -= 9*np.clip((G[...,2]-186)/55,0,1)*np.clip((G[...,1]-473)/29,0,1)
    grid('head',G,np.stack((np.clip(192+both(U,-1),4,380),G[...,1]-90),-1))
    yy,xx = np.mgrid[90:550,-192:192]
    fy,fx = 431+(yy-352)/1.46,197+xx/1.46
    edge = np.interp(fy,[374,390,414,433,450,470,490,510,530,550],
                       [23,65,77,79,77,72,65,56,35,12])
    alpha = np.clip((edge-abs(fx-197))/np.interp(fy,[390,419,440,460,500],[14,5,5,10,12]),0,1)
    plain = (1-.28*np.clip((yy-410)/130,0,1))[...,None]*[161,174,49]
    for i,tile in enumerate(p.atlas):
        rgb = pick(np.asarray(p.sheet,float)[:,384*i:384*(i+1)],fy,fx)
        if i == 0:
            stations = np.stack([np.interp(yy[:,0],y[:,0],q) for q in d.T],1)
            fraction = abs(xx)/np.interp(yy,y[:,0],w[:,0])
            depth = np.array([np.interp(u,f,row) for u,row in zip(fraction,stations)])
            arch = np.clip((343-yy)/21,0,1)
            brow = np.interp(abs(xx),[0,18,31,68,109,133],[169,172,181,216,263,292])
            pigment = pick(side,yy+4*arch,depth+(brow-depth)*arch)
            mix = np.clip((abs(xx)-10)/10,0,1)*np.clip((122-abs(xx))/12,0,1)
            mix *= np.clip((yy-290)/12,0,1)*np.clip((377-yy)/10,0,1)
            rgb += (pigment-rgb)*mix[...,None]
        if i == 1:
            # Lift the corners of the grin around a row of pointed teeth.
            neutral = pick(np.asarray(p.sheet,float)[:,:384],fy,fx)
            mask = np.clip((89-abs(xx))/15,0,1)*np.clip((yy-410)/15,0,1)
            rgb += (neutral-rgb)*mask[...,None]
            u = xx/74
            lip = 454-24*u**4-5*u
            gap = 30*np.maximum(0,1-u*u)
            dist = yy-lip
            alpha_m = np.clip(np.minimum(dist+3,gap-dist+3),0,1)*(abs(u)<1)
            shade = np.zeros_like(rgb)+[39,17,16]
            for c in [-54,-36,-15,8,31,51]:
                k = 1-abs(xx-c)/(8 if abs(c)>40 else 10)
                tooth = np.clip(np.minimum(k*gap*.93-dist,dist-1),0,1)
                enamel = np.clip(dist/12+.45,0,1)[...,None]*[234,202,149]
                shade += (enamel-shade)*tooth[...,None]
            rgb += (shade-rgb)*alpha_m[...,None]
        paste(plain+(rgb-plain)*alpha[...,None],(0,0),[tile])
        tile.paste(p.skin,(0,0,24,24))

    # The two moles follow the painted cheek, with just enough relief to
    # lift the edge at grazing angles.
    for s in (-1,1):
        for dx,dy,rad in [(103,378,10),(93,400,11)]:
            depth = np.interp(dy,y[:,0],[np.interp(dx,line,q) for line,q in zip(x,d)])
            n = unit(np.array([s*.84,.02,.54]))
            q,_ = dome(p.world([s*dx,dy,depth])-n*scale*2,n,rad*scale,rad*.83*scale,12,4)
            local = (q-p.origin)/[scale,-scale,-scale]
            uv = np.stack([192+local[...,0],262+local[...,1]],-1)
            p.add('mole',q,uv/1024)
    # Bridge with a free, undercut tip. Cross sections perpendicular to depth.
    nose = [(59,445,445.2,.1),(60,442,448,3),(62,432,451,7),(69,416,450,12),(80,401,445,15),
            (95,384,439,19),(114,370,433,23),(136,358,430,26),(151,352,432,30),
            (163,343,438,35),(174,336,432,39),(183,346,425,38),(199,369,419,24)]
    a = np.arange(18)*2*np.pi/18
    z,top,low,width = np.array(nose,float).T[:,:,None]
    G = np.stack((width*np.sin(a)*1.08,(top+low)/2-(low-top)/2*np.cos(a),z+0*a),-1)
    Y,Z = np.mgrid[310:475,40:220]
    u,l = [np.interp(Z,z[:,0],v[:,0]) for v in (top,low)]
    col = pick(side,np.clip(Y,u+11,l-5),np.clip(Z,75,181))
    col = np.where((col[...,2]>100)[...,None],[198,202,60],col)
    col = np.where((col[...,1]>col[...,2]*1.45)[...,None],col,[187,192,54])
    # Roll a soft highlight across the ridge, away from the painted silhouette.
    col = col*.78 + np.array([176,184,47])*.22
    col += (np.clip((Z-168)/12,0,1)*np.clip((383-Y)/24,0,1))[...,None]*([168,174,46]-col)
    tip = np.clip((92-Z)/27,0,1)
    col += tip[...,None]*([185,192,52]-col)
    paste(col,(400,0))
    grid('beak',G,np.stack((360+G[...,2],G[...,1]-310),-1),True,False)
    # Tapered hollow pinnae. Each station gives lateral and rear reach,
    # upper helix, lower edge and the depth of the bowl.
    stations = [(98,309,368,432,8),(113,333,344,447,14),(138,355,324,453,19),
                (161,377,311,455,21),(189,409,301,446,23),(216,448,292,423,22),
                (242,477,287,405,18),(251,487,286,395,16),(258,495,286,381,15),
                (273,511,287,360,12),(295,536,290,341,9),(319,560,296,329,6),
                (342,582,305,323,3),(355,591,317,319,.6)]
    v = np.array([0,.05,.13,.19,.24,.32,.47,.65,.79,.86,.94,1,.92,.72,.45,.18])
    curve = np.array([0,.86,1,.85,.44,-.17,-.47,-.46,-.17,.25,.41,0,-.69,-1.12,-1.35,-1.04])
    colors = [[181,189,57],[208,211,79],[190,192,56],[126,132,32],[66,46,15],
              [171,78,57],[229,124,94],[239,139,105],[224,123,88],[173,169,53],
              [147,153,38],[114,117,28],[136,145,42],[153,164,46],[160,169,44],[173,181,51],[181,189,57]]
    V,U = np.mgrid[:181,:321]
    paint = np.stack([np.interp(V/11,np.arange(17),c) for c in zip(*colors)],-1)
    bowl_shadow = np.exp(-((U-77)/43)**2-((V-68)/27)**2)
    root = np.clip((80+15*np.sin((V-31)*.12)-U)/8,0,1)*np.clip((V-13)/9,0,1)
    paint += (np.array([153,157,40])-paint)*root[...,None]
    paint *= (.82+.18*np.clip((U-33)/120,0,1)-.21*bowl_shadow)[...,None]
    # Trace the scalloped inner rim of the concha from the profile.
    rim = np.interp(V,[0,22,33,47,54,61,66,73,79,87,100],
                      [99,96,85,73,78,74,59,52,59,95,105])
    cavity = np.clip((U-rim)/5,0,1)*np.clip((89-V)/9,0,1)*np.clip((V-23)/9,0,1)
    cavity *= np.clip((145-U)/49,0,1)
    inside = np.array([76,35,22]) + np.clip((U-77)/50,0,1)[...,None]*[129,60,48]
    paint += (inside-paint)*cavity[...,None]
    paste(paint,(400,190))
    for s in (-1,1):
        x,z,top,low,bowl = np.array(stations,float).T[:,:,None]
        off = curve*bowl
        x = x + np.interp(z,[309,333,355,377,448,591],[12,20,25,23,13,0])
        G = np.stack((s*(x+off*.82),top+(low-top)*v,z-off*.58),-1)
        # Local undercut on the rim only, keeping the helix continuous.
        G[7,:,0] += s*9*v**6
        G[7,:,2] += 9*v**6
        G[8,:,0] -= s*6*v**6
        G[8,:,2] -= 7*v**6
        G = G[:,np.r_[0:16,0]]
        grid('ear',G,np.stack([410+(z-309)+0*G[...,1],190+np.arange(17)*11+0*z],-1),flip=s<0)
        a = np.arange(20)*np.pi/10
        cord('earring',np.stack([s*(145+18*np.sin(a)),461-25*np.cos(a),374+16*np.sin(a)],-1),
             6.8-1.5*np.cos(a),'Gold',loop=True)
    # Hood, from the rolled brow up to the crown. The hem drops behind
    # the ears, then turns inward under the leather.
    def hood(a, v):
        sn,cs = np.sin(a),np.cos(a)
        hem = np.interp(abs(a),[0,.35,.7,1,1.28,1.55,2,2.5,np.pi],
                        [266,272,293,323,349,362,377,388,392])
        rise = np.sin(v*np.pi/2)
        radius = np.cos(v*np.pi/2)**.83
        fold = 1+.018*np.sin(v*18+cs*3)*np.sin(np.pi*v)
        tuck = np.maximum(0,-cs)**2 * (1-rise)**4
        # Roll the brim under the helix. The binding and thread paths
        # use the same surface, including this return.
        ear = np.exp(-((abs(a)-1.68)/.27)**2-(v/.094)**2)
        return np.stack(((168*radius*fold-9*tuck-32*ear)*sn,hem+(102-hem)*rise,
                         354+15*rise-40*tuck-(202-11*rise)*cs*radius*fold),-1)

    a = np.linspace(-np.pi,np.pi,45)
    v = np.array([0,.035,.095,.17,.25,.34,.43,.52,.61,.7,.8,.9,.97,.9999])
    A,V = np.meshgrid(a,v)
    G = hood(A,V)
    hem = G[0]
    G = np.concatenate([(hem+[0,3,0]+np.stack((-22*np.sin(a),0*a,25*np.cos(a)),-1))[None],G])
    Y,X = np.mgrid[:470,:1024]
    angle = (X-512)/160
    height = (Y-30)/420
    grain = np.random.default_rng(15).normal(0,2,height.shape)
    tone = .77+.23*np.cos(angle)+.21*height+.07*np.sin(height*17+3*np.cos(angle))
    fold = height-.54+.24*(1-np.cos(angle))
    tone += .12*np.exp(-((fold-.055)/.058)**2)-.16*np.exp(-(fold/.038)**2)
    # Contact shadow of the diagonal return at the back of the hood.
    across = (angle % (2*np.pi))-np.pi
    edge_v = .09+.30*(across+.17)
    tone -= .32*np.exp(-((height-edge_v+.014)/.046)**2)*np.clip((.44-abs(across-.23))/.05,0,1)
    # Soft occlusion beneath the sewn square and its leather welt.
    outside = np.hypot(np.maximum(abs(angle-.915)-.445,0)*147,
                       np.maximum(abs(height-.311)-.127,0)*280)
    tone *= 1-.38*np.exp(-(outside/9)**2)
    tone += .12*np.exp(-((height-.018)/.013)**2)-.32*np.exp(-((height+.01)/.018)**2)
    seam = abs(abs(angle)-2.93+.14*np.sin(height*4))
    tone += -.26*np.exp(-(seam/.018)**2)+.15*np.exp(-((seam-.027)/.02)**2)
    paste(tone[...,None]*[104,56,43]+grain[...,None],(0,540))
    cord('binding',hem[:-1]+[0,-3,0],4.6,'Hood',loop=True,n=7,tint=1.22)
    grid('hood',G,np.stack((512+160*np.broadcast_to(a,G.shape[:2]),
          570+420*np.broadcast_to(np.r_[-.05,v][:,None],G.shape[:2])),-1),flip=False)
    def rings(name,rows,n,color):
        a = np.arange(n)*np.pi*2/n
        y,x,w,b,h = np.array(rows,float).T[:,:,None]
        g = np.stack((x+w*np.sin(a),y+0*a,(h+b)/2-(h-b)/2*np.cos(a)),-1)
        g = np.concatenate((np.broadcast_to(g[:1].mean(1,keepdims=True),g[:1].shape),g,
                            np.broadcast_to(g[-1:].mean(1,keepdims=True),g[:1].shape)))
        grid(name,g,np.broadcast_to(color,g.shape[:2]+(2,)),True)
    rings('nape',[(262,0,133,286,502),(327,0,139,287,518),(363,0,134,307,516),
                  (399,0,126,323,514),(430,0,112,332,499),(454,0,85,339,471),
                  (481,0,69,346,433),(505,0,45,357,404),(524,0,5,389,395)],28,(185,650))
    for s in (-1,1):
        rings('hood_flap',[(272,s*127,25,265,334),(317,s*135,24,284,365),
             (353,s*135,21,295,357),(385,s*128,23,297,344),
             (416,s*115,14,291,318),(432,s*108,2,287,291)],14,(318,680))
        rings('lock',[(337,s*76,26,386,471),(386,s*80,39,376,498),
              (427,s*77,42,373,481),(452,s*68,33,374,467),(478,s*57,26,371,430),
              (506,s*49,15,376,402),(524,s*47,1,392,394)],16,(185,650))
    # Curl lofted along its sweep to allow a concave underside.
    # Each cross section joins a point on the crest to the inner curve.
    # Tilt the lateral axis into the turn as the tip sweeps to the left.
    curl = [(-19,153,255,190,469,111),(-18,119,284,145,478,105),
            (-16,89,307,121,463,92),(-10,62,336,103,451,75),
            (2,42,368,85,457,56),(20,30,402,70,469,38),
            (45,23,436,62,483,25),(73,25,467,57,498,17),
            (99,34,495,55,512,10),(118,45,515,56,521,5),
            (128,57,526,59,526,1)]
    x,top,near,low,far,w = np.array(curl,float).T[:,:,None]
    a = np.arange(24)*np.pi/12
    t = (1-np.cos(a))/2
    turn = np.array([0,0,12,37,46,38,28,19,10,4,0])[:,None]
    g = np.stack((x+w*np.sin(a)-turn*t,top+(low-top)*t,near+(far-near)*t),-1)
    # A continuous tonal falloff to the underside of the hooked peak.
    v,u = np.mgrid[:112,:216]
    light = .70+.46*np.cos(np.pi*v/112)+.12*np.sin(u/85)
    paste(light[...,None]*[110,57,44],(735,235))
    uv = np.stack((740+np.linspace(0,205,len(x))[:,None]+0*t,240+100*t+0*x),-1)
    grid('curl',g,uv,True,False)
    cord('horn',[(-108,231,238),(-132,211,217),(-151,186,203),(-164,157,197),
                 (-169,130,200),(-170,104,211),(-165,82,224)],[37,34,29,23,16,9,1],'Horn',n=13)

    def on(a,v,lift):
        a,v,lift = np.broadcast_arrays(a,v,lift)
        normal = np.stack((np.sin(a)*np.cos(v),-np.sin(v),-np.cos(a)*np.cos(v)),-1)
        return hood(a,v)+normal*lift[...,None]
    # An overlapping leather panel with its own turned hem.
    u,v = np.meshgrid(np.linspace(0,1,13),np.linspace(0,1,13))
    A = (np.pi-.17+.8*u+2*np.pi)%(2*np.pi)
    A = np.where(A>np.pi,A-2*np.pi,A)
    V = (.09+.24*u)*(1-v)+.89*v
    flap = on(A,V,10*(1-v)**.6-4*v)
    grid('back_fold',flap,np.stack((765+160*u,25+110*v),-1),flip=False)
    Y,X = np.mgrid[-5:125,-5:170]
    value = .93+.20*np.exp(-((Y-3)/2)**2)-.23*np.exp(-(Y/2)**2)-.17*Y/120
    paste(value[...,None]*[109,56,42],(760,20))
    rim = np.concatenate((flap[::-1,0],flap[0,1:],flap[1:,-1]))
    inside = rim+([0,220,350]-rim)*.14
    p.add('back_edge',grid_tris(p.world(np.stack((rim,inside))),True),mat='Hood',tint=.64)
    cord('back_welt',rim,3,'Hood',n=6,tint=1.48)
    A,V = np.meshgrid(np.linspace(.47,1.36,12),np.linspace(.184,.438,7))
    patch = on(A,V,5)
    p.add('patch',grid_tris(p.world(patch)),mat='Cloth',tint=1.27)
    border = np.concatenate([patch[0,:-1],patch[:-1,-1],patch[-1,:0:-1],patch[:0:-1,0]])
    # Turn the edge down through the cap so it closes at grazing angles.
    inset = border + ([0,275,354]-border)*.065
    p.add('turned_edge',grid_tris(p.world(np.stack((border,inset))),True,True),
          mat='Cloth',tint=.65)
    cord('welt',border,3,'Cloth',loop=True,n=6,tint=.73)
    k = np.linspace(-1,1,6)
    for v,angles in [(.184,[.60,.89,1.20]),(.438,[.57,.81,1.06,1.28])]:
        for a in angles:
            cord('stitch',on(a-.022*k,v+.057*k,12-17*k*k),5,'Beige',n=6)
    for s in (-1,1):
        for a,v in [(1.45,.059),(1.67,.15)]:
            cord('stitch',on(s*(a-.06*k),v+.062*k,10-17*k*k),6,'Beige')
    p.finish()
