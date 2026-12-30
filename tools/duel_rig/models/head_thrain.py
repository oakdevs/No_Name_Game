"""Thrain. Survey coordinates in the 700 px portrait: lateral, down, back."""
import numpy as np
from PIL import Image
from kit import grid_tris, corner_normals, spline, frames, dome
from face_drawn import pick


def head(F, H):
    scale = .00078
    eye = H.place((0, .8765, 0)) * [1, 1, 0]

    def world(g):
        return eye + (np.asarray(g)-[0,264,405])*[scale,-scale,-scale]

    def mesh(name, g, mat, uv=None, flip=False, crease=95, tint=1, region='head'):
        q = grid_tris(g, flip)
        p = world(q)
        share = None
        if 'braid' in region:
            # Carry the plaits forward as they leave the cheek, towards the front of the cuirass.
            p[...,2] += scale*41*np.clip((q[...,1]-407)/74,0,1)
            share = np.clip((q[...,1]-412)/88,0,1)
        if 'plume' in region:
            share = np.clip((q[...,2]-405)/145,0,1)
        if mat=='Hair':
            along = (grid_tris(uv,flip)[...,1]*4)%1
            tint = tint*(.56+.56*np.sin(np.pi*along))[...,None]
        if name in ('plait','twist','curl','fork','moustache','beard'):
            tint *= (.56+.54*np.sin(np.pi*along)**.65)[...,None]
        if name=='horn':
            f=np.clip((205-q[...,1])/140,0,1)[...,None]
            tint=[.69,.37,.20]+f*np.array([.47,.57,.68])
        if name in ('band','socket','cuff','piping','rear_trim'):
            tint=np.array([1,.8,.53])
        F.add(name,region,mat,p,corner_normals(p,crease),
              grid_tris(uv,flip) if uv is not None else None,
              np.ones_like(p)*tint, share=share,ao=.28)

    def stack(*args):
        return np.stack(np.broadcast_arrays(*args),-1)

    def ring(name, rows, mat, n=16, **kw):
        y,x,d,w,r = np.asarray(rows,float).T[:,:,None]
        a = np.linspace(0,np.pi*2,n+1)
        g = stack(x+w*np.sin(a),y,d-r*np.cos(a))
        mesh(name,g,mat,flip=True,**kw)

    # A single continuous chart from temple to temple. Resample the profile
    # through lateral stations at the eye, keeping the mouth independent.
    portrait = np.asarray(Image.open(F.picture('drawn/profile_thrain.png')).convert('RGB'),float)
    expressions = np.asarray(Image.open(F.picture('drawn/thrain_expressions.png')).convert('RGB'),float)
    y,x = np.mgrid[0:768,0:768]/3
    x -= 128
    y += 160
    ax = abs(x)
    def mix(a,b,f):
        t = np.clip(f,0,1)[...,None]
        return a+(b-a)*t*t*(3-2*t)
    skin = np.array([250,152,104])
    eye_depth = np.interp(ax,[0,26,39,49,62,76,91,115],[192,201,211,222,229,237,257,287])
    side = pick(portrait,(264+(y-264)*.89)*1024/700,eye_depth*1024/700)
    side = mix(side,side*1.46,(1-((y-265)/15)**2-((ax-55)/36)**2)*2)
    base = mix(skin,side,np.minimum.reduce([(y-242)/9,(302-y)/13,(106-ax)/14,(ax-26)/13]))
    front = np.asarray(Image.open(F.picture('drawn/front_thrain.png')).convert('RGB'),float)
    nose = pick(front,246+(y-263)*.83,317+x*.9)
    nose = mix(skin,nose,np.minimum((y-268)/13,(47-ax)/7))
    # Side pigment for the outer surface of each nostril.
    wing_paint = pick(portrait,(y+1)*1024/700,(x+112)*1024/700)
    nose = mix(nose,skin,.50*np.clip((y-301)/12,0,1)*np.clip((43-ax)/12,0,1))
    nose = mix(nose,skin,.76*np.clip((ax-21)/10,0,1))
    nose = mix(nose,wing_paint,(x-49)/5)
    tiles = []
    for i in range(4):
        tile = base.copy()
        cell = expressions[:,1024*i:1024*(i+1)]
        if i==2:
            lids = pick(front,250+(y-263)*.79,316+x*.94)
            tile = mix(tile,lids,np.minimum.reduce([(y-243)/9,(299-y)/11,(103-ax)/10,(ax-23)/10]))
        elif i:
            lids = pick(cell,353+(y-264)*2.45,512+x*1.85)
            tile = mix(tile,lids,np.minimum.reduce([(y-240)/9,(298-y)/14,(103-ax)/12]))
        # The short lower lip rolls into the central tuft in repose.
        lip = pick(portrait,(354+(y-351)*.83+ax*.095)*1024/700,(184+ax*.44)*1024/700)
        lip = mix(skin,lip,np.minimum((y-335)/9,(56-ax)/18))
        beard = pick(front,389+(y-362)*1.24,321+x*.95)
        lip = mix(lip,beard,(y-357-ax*.115)/5)
        if i==1:
            lip = pick(cell,518+(y-355)*2.35,512+x*1.94)
        if i==2:
            lip = pick(front,345+(y-357)*1.23,319+x*.86)*1.18
        # Reserve a separate chart for the nose above each face.
        tile = mix(tile,skin,np.minimum((44-ax)/12,(y-268)/12))
        tile = mix(tile,lip,np.minimum.reduce([(y-324)/6,(89-ax)/10,(402-y)/8]))
        tile = np.vstack((nose[294:486],tile))
        tile[:6,:24]=skin
        tile[192:210]=skin
        tiles.append(tile)
    Image.fromarray(np.concatenate(tiles,1).clip(0,255).astype('uint8')).save(F.picture('thrain_face.png'))
    # Forward depth at the ridge, alae, inner and outer lids and temple.
    rows = [
        (183,212,215,218,223,231,253,303),
        (219,197,201,207,214,224,248,298),
        (244,191,198,207,217,245,266,302),
        (259,187,201,209,218,247,273,308),
        (268,180,198,208,219,247,274,306),
        (277,174,193,204,217,243,267,300),
        (291,174,183,184,190,213,251,306),
        (303,171,178,181,192,215,253,308),
        (318,177,182,190,200,222,263,314),
        (337,159,168,180,207,237,273,318),
        (345,158,168,185,211,240,277,320),
        (351,166,177,191,214,242,278,322),
        (359,170,180,195,218,242,280,326),
        (368,161,172,188,211,244,282,326),
        (380,153,163,180,203,249,289,331),
        (395,158,167,182,204,262,298,338)]
    stations = [0,19,32,50,79,102,120]
    xs = np.linspace(-120,120,25)
    g = np.array([stack(xs,y0,np.interp(abs(xs),stations,ds)) for y0,*ds in rows])
    uv = stack((g[...,0]+128)/256,(g[...,1]-96)/320)
    mesh('face',g,'Skin',uv,True)
    # Curved alae turn back towards the cheek below the nostrils.
    yy,ww,dd,rr=np.array([(254,9,202,6),(264,17,197,16),(272,27,186,38),
        (280,36,177,44),(290,42,171,46),(300,43,169,47),(311,39,166,38),
        (318,29,165,27),(322,15,164,15),(323,0,164,0)],float).T[:,:,None]
    ang=np.linspace(0,2*np.pi,21)
    bulb=stack(ww*np.sin(ang),yy,dd-rr*np.cos(ang))
    # Turn out the nostril wings and tuck the crease into each cheek.
    bulb[...,2] += 2*np.cos(ang)*np.sin(ang)**2
    nose_uv=stack((bulb[...,0]+128)/256,(bulb[...,1]-258)/320)
    mesh('nose',bulb,'Skin',nose_uv,True)
    ring('neck',[(256,0,358,118,87),(348,0,361,119,99),(390,0,427,80,76),
                 (451,0,440,65,60)],'Skin',region='neck')
    # Longitudinal bands run continuously round each curved lock.
    t,u = np.mgrid[0:512,0:1024]/512
    a = np.pi*u+.13*np.sin(4*t)
    light = .61+.41*np.sin(np.pi*t)+.16*np.cos(6*a+1.8*np.sin(5*t))+.042*np.sin(17*a-4*t)+.022*np.sin(40*a)
    light -= .09*np.maximum(0,np.cos(5*a+2*t))**8
    paint = np.concatenate([np.array(c)*light[...,None] for c in
                            [(255,120,4),(191,56,3),(210,33,14),(248,84,2)]])
    Image.fromarray(paint.clip(0,255).astype('uint8')).save(F.picture('thrain_hair.png'))

    def lock(name,path,strip=0,n=8,steps=9,region='head',mat='Hair',tint=1,normal=None):
        # Each knot supplies centre and radius, optionally a second radius.
        knots = spline(path,np.linspace(0,1,steps)) if steps else np.array(path,float)
        c = knots[:,:3]
        _,b,h = frames(c,normal)
        ang = np.linspace(0,np.pi*2,n+1)
        g = c[:,None]+(b*knots[:,3:4])[:,None]*np.cos(ang)[:,None]+(h*knots[:,-1:])[:,None]*np.sin(ang)[:,None]
        uv = stack(.003+.994*ang/(2*np.pi), (strip+np.linspace(.01,.99,len(c))[:,None])/4)
        mesh(name,g,mat,uv if mat=='Hair' else None,region=region,tint=tint)

    ring('beard',[(303,0,321,119,75),(348,0,321,137,105),(396,0,302,131,101),
                  (446,0,269,103,84),(486,0,243,69,46),(503,0,230,0,0)],'Hair',
                  uv=stack(np.linspace(.01,.99,17),np.linspace(.26,.49,6)[:,None]))
    lock('fork',[(0,394,163,6),(0,413,151,36),(0,438,151,47),(0,475,169,30),(0,506,180,0)],n=12,steps=12)
    for j,s in enumerate((1,-1)):
        def pair(name,path,*args,**kw):
            lock(name,[(s*x,*p) for x,*p in path],*args,**kw)
        wing_y,wing_w,wing_d,wing_r=np.array([(281,0,190,0),(286,10,190,13),(294,16,191,21),
            (301,17,191,22),(308,13,188,17),(313,0,185,0)],float).T[:,:,None]
        a=np.linspace(0,2*np.pi,11)
        wing=stack(37*s+wing_w*np.sin(a),wing_y,wing_d-9-wing_r*np.cos(a))
        mesh('ala',wing,'Skin',stack((wing[...,2]+25)/256,(wing[...,1]-258)/320),True)
        pair('auricle',[(101,254,349,0),(108,275,347,18),(110,305,349,17),(103,326,346,0)],mat='Skin',n=5,steps=4)
        pair('brow',[(8,252,192,5),(26,240,198,17),(58,224,216,18),(88,224,246,12),(104,242,269,0)],3,10)
        pair('moustache',[(-5,318,166,14),(27,316,165,19),(58,313,193,24),(95,336,231,29),
                          (128,341,266,24),(147,318,289,15),(136,295,272,0)],0,12,17,normal=[0,0,1],tint=1.13)
        pair('sideburn',[(94,216,300,19),(110,264,311,24),(116,314,311,29),(113,360,300,26),(102,398,264,0)],1,6,6)
        pair('beard',[(74,331,210,11),(81,365,204,21),(83,404,198,35),(65,432,188,37),(38,462,195,0)],0,10,12)
        pair('beard',[(99,325,290,16),(121,360,274,35),(131,388,301,37),(116,423,298,24),(87,445,255,0)],3)
        pair('curl',[(88,346,246,11),(110,371,242,29),(122,406,249,36),
                     (104,443,222,30),(77,470,202,0)],0,8,11)
        pair('whisker',[(99,316,327,13),(116,355,317,31),(137,386,339,34),(141,417,334,20),(127,445,318,0)],1)
        pair('whisker',[(90,336,358,16),(113,369,375,26),(149,388,410,20),(192,370,433,15),(209,350,449,0)],3)
        for k in range(2):
            pair('nape',[(84-31*k,296,409,21),(77-28*k,335,418,27),(96-35*k,379,450,32),
                         (113-46*k,367+4*k,476,24),(148-70*k,348+8*k,507-8*k,0)],1,5,5)
        pair('temple',[(94,233,326,19),(98,280,340,30),(106,337,366,32),(88,387,394,26),(101,421,367,0)],1,6,6)
        tag='dyn:hairbraid'+str(j)
        pair('plait',[(50,421,197,10),(61,445,203,27),(76,470,196,34),(65,492,183,29),(38,514,196,0)],0,10,11,tag)
        pair('plait',[(101,391,256,19),(93,431,243,35),(73,466,233,39),(54,493,218,34),(43,518,190,0)],3,9,10,tag)
        pair('twist',[(10,448,213,12),(24,470,194,29),(42,485,178,32),(54,501,188,29),(43,525,199,0)],0,10,10,tag)
        ring('cuff',[(y0,46*s,191,w,w) for y0,w in [(508,26),(511,34),(522,34),(525,29),(543,29),
             (546,33),(557,33),(560,26)]],'Gold',12,region=tag,crease=48)
        pair('tassel',[(46,547,191,22),(47,578,194,36),(49,602,194,32),(52,627,192,15),(55,645,192,0)],0,10,9,tag)

    # Helm. The brow band rises at the front, the guards flare at the jaw.
    a = np.linspace(0,2*np.pi,33)
    def helm(a,r):
        return stack(151*r*np.sin(a),188+55*r*r-55*r*np.cos(a)+3*(r*np.sin(a))**2,337-133*r*np.cos(a))
    crown = []
    for r,y0,front_y in [(0,117,117),(.35,123,124),(.62,141,138),(.82,166,154),(.94,196,173),(1,237,201)]:
        q=helm(a,r)
        q[:,1]=y0-54*r**3*np.cos(a)-13*r**3*np.sin(a)**2
        # Recede under the setting without folding the dome back on itself.
        falloff = np.maximum(np.cos(a),0)
        q[:,1] += (front_y-y0+54*r**3)*falloff**2
        q[:,2] += 20*r**2*falloff**10
        crown.append(q)
    mesh('helm',np.array(crown),'Dark',flip=True)
    mesh('band',np.array([helm(a,r)+stack(0,h,23*np.maximum(0,np.cos(a))**15) for r,h in [(.94,-21),(1.04,-21),(1.055,-17),(1.04,-13),(1.04,13),(1.055,17),(1.04,21),(.92,21)]]),'Gold',flip=True,crease=48)
    for angle in np.arange(22)*np.pi/11:
        if angle==0: continue
        p,n=dome(world(helm(angle,1.044)+[0,0,23*max(0,np.cos(angle))**15]),(np.sin(angle),0,np.cos(angle)),8*scale,7*scale,7,3)
        F.add('stud','head','Gold',p,n)
    # Back skirt
    b=np.linspace(1.38,2*np.pi-1.38,21)
    mesh('skirt',np.array([helm(b,r)*[1,0,1]+stack(0,y0-20*np.cos(b),0) for r,y0 in
          [(.92,201),(.986,293),(1.01,316),(1.09,331),(.88,334)]]),'Dark',flip=True,crease=54)
    b=np.linspace(2.02,2*np.pi-2.02,17)
    lip=helm(b,1.077)*[1,0,1]+stack(0,321-20*np.cos(b),0)
    lock('rear_trim',[(*p,5) for p in lip],n=6,steps=None,mat='Gold')
    for s in (1,-1):
        panel=[]
        for f in (0,.3,.65,1):
            d=np.linspace(316+13*np.sin(f*np.pi)-15*f,391+31*f,8)
            u=np.linspace(0,1,8)
            x= (142+27*f-16*u**2+10*np.sin(f*np.pi))*s
            y=(246+26*u)*(1-f)+(329+41*u+6*np.sin(np.pi*u))*f
            panel.append(stack(x,y,d))
        panel=np.array(panel)
        mesh('visor',panel,'Steel',flip=s>0)
        mesh('lining',panel-[33*s,0,0],'Dark',flip=s<0)
        edge=np.concatenate([panel[:-1,0],panel[-1],panel[-2::-1,-1]])
        mesh('binding',np.array([edge,edge-[33*s,0,0]]),'Dark',flip=s<0)
        lock('piping',[(*p,6) for p in edge],n=6,steps=None,mat='Gold')
        lock('horn',[(s*x,y0,d,w) for x,y0,d,w in [(130,188,382,53),(166,164,408,56),
             (182,120,428,41),(175,73,424,26),(147,39,396,14),(115,18,368,0)]],n=14,steps=13,mat='Ivory')
        lock('socket',[(s*x,y0,d,w) for x,y0,d,w in [(111,206,368,46),(125,195,377,60),
             (139,185,386,61),(148,178,391,58),(145,180,390,46)]],n=14,steps=None,mat='Gold')
    # Solid diamond plinth extending back through the front of the band.
    diamond = np.array([(0,-1),(1,0),(0,1),(-1,0),(0,-1)])
    def facet(w,h,d):
        return np.array([0,169,d])+diamond@np.array([[w,0,0],[0,h,-.53*h]])
    mesh('seat',np.array([facet(29,41,211),facet(34,47,207),facet(40,52,211),
                          facet(40,52,224),facet(31,44,248),facet(0,0,248)]),'Gold',crease=35)
    # Split the four faces so each catches a different amount of light.
    gem=np.array([facet(0,0,179),facet(28,38,204),facet(31,43,213)])
    for k,value in enumerate((2.9,.45,.12,1.1)):
        mesh('jewel',gem[:,k:k+2],'Ruby',crease=12,tint=value)
    # Three strokes of the crest, each returning towards the neck.
    for path in [
        [(0,151,345,0),(0,125,369,27),(0,177,428,23),(9,170,485,28),(17,176,530,31),(23,197,555,21),(24,225,582,14),(19,213,620,0)],
        [(0,163,404,21),(-16,211,471,33),(-26,249,524,35),(-45,270,564,33),(-54,279,610,34),(-34,309,644,31),(-27,365,662,23),(-55,430,634,0)],
        [(16,188,432,22),(38,236,469,36),(58,297,491,35),(56,326,513,33),(39,346,549,32),(29,368,576,27),(42,395,598,18),(65,419,590,0)]]:
        lock('crest',[(x,y,d,1.08*r,r) for x,y,d,r in path],2,9,23,'dyn:hairplume0',normal=[1,0,0])
    lock('plume_root',[(0,154,350,0),(0,132,371,32),(2,143,400,30),(6,178,440,26),(0,216,464,0)],2,10,10,'dyn:hairplume0')

