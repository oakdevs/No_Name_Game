"""Silvan, satyr archer. The travel lute and the arrow case ride on the same harness."""
from parts import *
from parts_man import man
from parts_bow import arrow, bow, bow_table, quiver
from parts_curls import Curls
from parts_props import turned_piece, ring, stand_collar
from parts_fur import strokes, cuff
from face_drawn import drawn_face
from hair_paint import ribbons
from PIL import Image, ImageDraw

LIMB = [(0., 0.), (.070, -.006), (.180, -.030), (.270, -.050), (.350, -.062), (.395, -.084)]
SKELETON = {
    "hip": (.064, .555, .000), "knee": (.090, .345, .008), "ankle": (.128, .102, -.012),
    "shoulder": (.136, .710, -.012), "elbow": (.169, .595, -.022), "hand": (.277, .419, .020),
    "neck": (0, .859, -.036), "waist": .588, "weapon": bow_table(LIMB, -.088),
}
F = Fighter("silvan", SKELETON, {
    "Skin": painted("silvan_face.png", .62, .155, faces=4),
    "Hair": painted("silvan_hair.png", .62, .095),
    "Horn": matte("#edb27f", .60), "Wine": matte("#8c2134", .86),
    "Quilt": painted("silvan_quilt.png", .83, .06),
    "Gold": GOLD, "Patch": matte("#c37839", .74),
    "Leather": matte("#543329", .74), "Hoof": matte("#392122", .52),
    "Fur": painted("silvan_fur.png", .82, .08),
    "Wood": matte("#8b4324", .57), "Maple": matte("#f7b766", .55),
    "Fletch": matte("#ffe1b7", .78),
})
# Face sheet in head coordinates, chin behind the small beard.
FACE = ((.7735,.009),(.780,.022),(.790,.036),(.803,.051),(.816,.058),
        (.835,.062),(.855,.065),(.880,.068),(.900,.069),(.930,.068),(.950,.062))
H = F.head(scale=1.085, **man(FACE, ear=0, width=.81, neck=(.050,.045),
                               nose=dict(y=.850, z=.104, tip=.0075), lips=.45))
pix = .103 / 113
def mask(*pts):
    return [((x-196)*pix, .879+(403-y)*pix) for x,y in pts]

drawn_face(H, "silvan_face.png", "faces_silvan.png", (196,403,516), FACE,
    hide=[mask((90,320),(290,320),(265,375),(253,362),(223,352),(215,372),
               (192,369),(180,373),(154,362),(128,381)),
          mask((100,360),(136,378),(142,413),(145,443),(138,470),(100,470)),
          mask((290,360),(258,378),(251,401),(253,419),(246,440),(255,463),(290,470)),
          mask((161,510),(177,494),(184,500),(196,485),(210,499),(216,493),(228,510))],
    keep=[mask((155,435),(237,435),(232,481),(211,486),(181,486),(159,481)),
          mask((141,418),(250,418),(249,433),(142,433))],
    only={"effort":[mask((142,343),(218,343),(211,375),(175,381),(153,372))]},
    hold=.46, rose=.24, gain=.96)
H.build(3200, hide=lambda p: (p[:,1]>.956) | ((p[:,2]<-.042)&(p[:,1]>.855)))
# Drooping ears have a thin rolled edge and a pink recess.
for s in (-1,1):
    g=[]
    for x,top,bottom,z in [(61,397,447,.017),(80,398,464,.015),(101,416,476,.009),
                           (124,432,480,-.007),(148,447,473,-.035),(170,455,456,-.066)]:
        g.append([v3(x*s*pix,.879+(403-(top+(bottom-top)*u))*pix,z+d*(bottom-top)*pix)
                  for u,d in [(0,0),(.13,.045),(.28,-.10),(.71,-.02),(.86,.13),(1,.05)]])
    P,N=sheet(np.array(g),.007,center=(0,.84,-.10),crease=62)
    # Colour the recessed rows, leaving both rolled lips skin coloured.
    rim=np.array(g)
    inside=np.linalg.norm(P[...,None,:]-rim[:,2:4].reshape(-1,3),axis=-1).min(-1)
    shade=(inside<.004)[...,None].astype(float)
    H.add("ear","Skin",P,N,np.full(P.shape[:2]+(2,),.004),1-shade*[.00,.78,.49])


# Spiral horns. Each annular growth groove has a warmer shadow on the trailing lip.
for s in (-1,1):
    guide = np.array([(.049,.948,.003,.037),(.087,.964,.018,.041),
                      (.125,.966,.003,.038),(.143,.943,-.029,.034),
                      (.145,.904,-.046,.031),(.129,.875,-.030,.028),
                      (.104,.873,.005,.023),(.089,.890,.034,.018),
                      (.090,.910,.033,.010),(.101,.919,.017,.001)])
    q = np.r_[0, np.array([[j-.14,j,j+.17] for j in range(1,11)]).ravel(),11]/11
    line = spline(guide,q)
    xyz = line[:,:3]*[s,1,1]
    groove = np.isclose(q*11,np.round(q*11)) & (q>0)
    radius = line[:,3]*(1-.05*groove)
    _,n,b = frames(xyz, None, False)
    a = np.linspace(0,2*np.pi,13,endpoint=False)[:,None]
    G = xyz[:,None]+radius[:,None,None]*(n[:,None]*np.cos(a)+b[:,None]*np.sin(a))
    A = grid_tris(np.concatenate([G,np.broadcast_to((1-.24*groove)[:,None,None],G.shape[:2]+(1,))],-1),wrap_u=True)
    mid = grid_tris(np.broadcast_to(xyz[:,None],G.shape),wrap_u=True)
    P = A[...,:3]
    if (np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*(P-mid).mean(1)).sum()<0:
        A = A[:,::-1]
    P=A[...,:3]
    H.add("horn","Horn",P,corner_normals(P,85), col=np.repeat(A[...,3:],3,-1))

auburn = ("#411409","#8b321b","#d65c29","#78230e")
chestnut = ("#371108","#712411","#b74621","#67200e")
ribbons(F.picture("silvan_hair.png"),[auburn,chestnut]*4,shine=.56,dark=.4)
H.hair_cap(tint=.86,uv=(.19*8/11,.45),ears=False,cut=(.931,.070,.76,.68),
           center=(0,.911,-.024),radii=(.121,.121,.121),tris=540)
C = Curls(H, pixel=pix, middle=196, eyes=403-.005/pix, seed=17)
# Staggered tiers of hooked curls. Sweep out from the nape and
# turn back towards the crown, leaving space between successive tips.
for i,(top,low,r,w) in enumerate(((.922,.771,.095,.038),(.975,.818,.116,.041),(1.007,.867,.120,.040))):
    for j in (-2,-1,0,1,2):
        a = D(j*30+(-6,6,0)[i])
        out = v3(math.sin(a),0,-math.cos(a))
        right = v3(math.cos(a),0,math.sin(a)) * (1 if j>0 else -1)
        y = low+.008*abs(j)+.005*math.sin(j*3+i*2)
        radius = r-.006*abs(j)
        pts = [v3(0,h,-.024)+out*(radius+d)+right*x for h,d,x in
               [(top,-.053,-.025),(top-.034,-.015,-.018),
                (y+.046,.002,-.012),(y+.013,.009,.009),
                (y+.006,.011,.039),(y+.022,.013,.061)]]
        C.add(pts,w,.035,normals=out,strip=(0,1,2),steps=12,belly=.46,point=2.25,flat=.83)
# Crown locks meet in a central wave above the second tier.
for s in (-1,1):
    C.add([v3(s*x,y,z) for x,y,z in
           [(.009,1.011,-.047),(.030,.994,-.111),(.061,.958,-.132),
            (.085,.941,-.125),(.111,.951,-.108)]],
          .035,.033,normals=v3(s*.36,.4,-1),strip=0,steps=11,point=2.1)
C.add([v3(*q) for q in [(0,1.014,-.057),(.010,.995,-.123),(.004,.953,-.155),
       (-.005,.915,-.165),(-.030,.892,-.164),(-.060,.890,-.151)]],
      .052,.035,normals=v3(0,.28,-1),strip=0,steps=14,belly=.5,point=2.1)
# Keep the side tiers behind the ears and inside the horn silhouette.
for P,N,_,_ in C.items:
    P *= [.84,1,.91]
    N[:] = unit(N/[.84,1,.91])
rear=C.items[-3:]
nape,C.items=C.items,[]
# Locks specified as (sheet column, row, depth).
def curl(w,*path,**kw):
    kw.setdefault("strip",(0,1,2))
    C.front(path,w,h=.78,**dict(dict(steps=13,point=2.05,flat=.78),**kw))

for s in (1,-1):
    curl(.024,(196+64*s,353,.011),(196+85*s,389,.002),(196+81*s,418,.013),(196+74*s,430,.023),lean=.7,strip=1)
    def cheek(w,*path):
        curl(w,*[(196+x*s,y,z) for x,y,z in path],lean=.56,steps=11)
    cheek(.021,(70,375,.009),(80,423,.028),(75,460,.027),(78,482,.034),(56,492,.036))
    cheek(.020,(64,386,.018),(81,423,.031),(68,453,.044),(84,463,.044))
    cheek(.020,(55,350,.028),(76,387,.031),(78,419,.044),(66,436,.049),(54,425,.052))
    cheek(.021,(36,316,.029),(72,327,.032),(97,353,.017),(113,354,.021))
curl(.028,(234,332,.047),(223,270,.023),(202,246,.009),(151,253,.016),(139,238,.017),(148,224,.014))
curl(.029,(229,318,.046),(246,272,.019),(231,247,.004),(200,243,.007),(177,267,.021),strip=0)
curl(.023,(225,345,.059),(254,310,.043),(281,321,.030),(292,354,.027))
curl(.024,(229,348,.060),(253,334,.063),(273,351,.054),(274,377,.044),(255,397,.046))
curl(.029,(224,321,.061),(190,305,.084),(146,313,.062),(113,313,.042),(99,290,.044))
curl(.029,(222,326,.068),(204,288,.067),(162,290,.067),(126,329,.069),(96,351,.062),(74,339,.047),strip=0)
curl(.023,(224,339,.070),(202,307,.086),(162,329,.092),(129,361,.073),(123,382,.057),(138,399,.054))
curl(.020,(223,341,.074),(204,316,.087),(175,327,.097),(165,351,.102),(181,364,.102))
curl(.018,(230,347,.064),(222,319,.088),(201,323,.104),(195,350,.107),(216,362,.105))
# Project the copper flash into the UV strips belonging to the five forelocks.
atlas = Image.open(F.picture("silvan_hair.png"))
canvas = ImageDraw.Draw(atlas)
flash = Image.new("1",(384,550))
ImageDraw.Draw(flash).polygon([(119,303),(164,279),(148,305),(186,284),(172,311),
                             (212,297),(188,329),(191,312),(157,339),(162,313),(120,334),(143,303)],1)
flash = np.asarray(flash)
for strip,(P,N,uv,t) in enumerate(C.items[-5:],start=3):
    uv[...,0]=(uv[...,0]*8%1+strip)/8
    # The rear three sides reuse the front UV range. Paint only the convex fan.
    for idx,(tri,tex) in enumerate(zip(P,uv)):
        if idx%7>=4:
            continue
        if tri[:,1].max()<.930:
            continue
        a,b,c=tex*atlas.size
        m=np.stack([b-a,c-a],1)
        if abs(np.linalg.det(m))<.01:
            continue
        x,y=np.mgrid[np.floor(np.minimum(a,np.minimum(b,c))[0]):np.ceil(np.maximum(a,np.maximum(b,c))[0]),
                     np.floor(np.minimum(a,np.minimum(b,c))[1]):np.ceil(np.maximum(a,np.maximum(b,c))[1])]
        q=np.stack([x.ravel(),y.ravel()],1)
        w=(q+.5-a)@np.linalg.inv(m).T
        pos=tri[0]+w@(tri[1:]-tri[0])
        marks=flash[(403-(pos[:,1].clip(.80,1.06)-.879)/pix).astype(int),(196+pos[:,0].clip(-.16,.16)/pix).astype(int)]
        valid=marks & (w.min(1)>=-.012)&(w.sum(1)<=1.012)
        if valid.any():
            canvas.point(list(map(tuple,q[valid].astype(int))),fill="#ff9c57")
# Reserve three independent strips for a continuous lightning mark across
# the crown. Rasterise in head space so it crosses the curved seams.
wide=Image.new("RGB",(11*128,atlas.height))
wide.paste(atlas)
for i,(P,N,uv,t) in enumerate(rear):
    wide.paste(atlas.crop((0,0,128,atlas.height)),((8+i)*128,0))
    uv[...,0]+=1+i/8
    for k,(tri,tex) in enumerate(zip(P,uv)):
        if k%7>=4:
            continue
        a,b,c=tex*atlas.size
        m=np.stack([b-a,c-a],1)
        if abs(np.linalg.det(m))<.01:
            continue
        lo=np.floor(np.min([a,b,c],0)).astype(int)
        hi=np.ceil(np.max([a,b,c],0)).astype(int)
        q=np.mgrid[lo[0]:hi[0],lo[1]:hi[1]].reshape(2,-1).T
        w=(q+.5-a)@np.linalg.inv(m).T
        pos=tri[0]+w@(tri[1:]-tri[0])
        x=np.abs(pos[:,0])
        y=np.interp(x,[0,.016,.049],[.946,.967,.939])
        thick=np.interp(x,[0,.016,.049],[.012,.010,0])
        valid=(x<.049)&(abs(pos[:,1]-y)<thick)&(w.min(1)>=-.018)&(w.sum(1)<=1.018)
        if valid.any():
            ImageDraw.Draw(wide).point(list(map(tuple,q[valid])),fill="#ffa65e")
wide.save(F.picture("silvan_hair.png"))
def finish_hair(name, **kw):
    for _,_,uv,_ in C.items:
        uv[...,0]*=8/11
    C.done(name,**kw)

fringe,C.items=C.items,nape
finish_hair("nape")
C.items=fringe
finish_hair("fringe")
for x in [-15,15,0]:
    curl(.014 if x==0 else .010,(196+x,486+abs(x)*.56,.072),(196+1.1*x,512,.084),
         (196+x,529,.087),(196+x*.83,546-abs(x)*.72,.081),root=.18,steps=9)
finish_hair("goatee",hide=False)

# The padded doublet. Both halves use the same unfolded coordinate system.
u,v = np.meshgrid(np.linspace(-6,6,1024),np.linspace(0,6,512))
value = 1.
for d in (u+v,u-v):
    valley = d-np.round(d)
    value *= 1-.21*np.exp(-(valley/.035)**2)-.075*np.exp(-(valley/.16)**2)
    value += .125*np.exp(-((valley-.025)/.017)**2)*(np.cos(2*np.pi*18*v)>-.55)
Image.fromarray((value[...,None]*[144,36,55]).astype('uint8')).save(F.picture("silvan_quilt.png"))
F.trunk([(.395,.166,.124,.117),(.44,.154,.117,.114),(.53,.123,.096,.096),
         (.588,.093,.081,.080),(.657,.108,.093,.092),(.720,.124,.099,.098),
         (.754,.117,.080,.086),(.79,.064,.061,.068),(.798,.053,.051,.059)],power=2.12,z=-.007)
for s in (-1,1):
    for region,ys in (("torso",np.linspace(.797,.588,12)),("tasset",np.linspace(.588,.410,9))):
        # Like the captain's hip plates, each panel and all its trim
        # share one thigh and fade to the hips at the waist.
        side = dict(side=TAG[s]) if region=="tasset" else {}
        a = np.array([s*np.linspace(.157*max(0,(.543-y)/.133)**1.5,np.pi-.174*max(0,(.486-y)/.076),21) for y in ys])
        y = ys[:,None]+.024*np.sin(a)**2*smoothstep(.588,.41,ys[:,None])
        G = F.T.at(y,a)
        P,N = sheet(G,.006,center=(0,.61,0),crease=68,back=region=="tasset")
        angle = np.arctan2(P[...,0]*s,P[...,2]+.007)%(2*np.pi)
        angle = np.where(angle>4,angle-2*np.pi,angle)
        uv = np.stack([.5+s*angle/(2*np.pi),(.82-P[...,1])/.46],-1)
        F.add("doublet",region,"Quilt",P,N,uv,**side)
        for j in ([0] if region=="torso" else [0,-1]):
            if j==0 and s==-1 and region=="torso":
                continue
            p,n = F.T.on(y[:,j],a[:,j],.0025)
            if j==-1:
                p,n=p[-5:],n[-5:]
            F.add("piping",region,"Gold",*sweep(p,bar(.017,.007),n),**side)
        if region=="tasset":
            p,n = F.T.on(y[-1],a[-1],.001)
            # Let the hem cover the square ends of both vertical trims.
            p[0] += .009*unit(p[0]-p[1])
            p[-1] += .009*unit(p[-1]-p[-2])
            F.add("hem",region,"Gold",*sweep(p,bar(.022,.008),n),**side)
F.trunk_band("waist",.588,0,360,"Wine",.015,.006,.002,32,closed=True)
stand_collar(F,.777,.825,(.068,.066),(.065,.064),-.016,open_=1,open_top=4,
             mat="Wine",trim=("Gold",.013,.004),notch=.012)
for y in (.619,.668,.714,.754):
    p,n = F.T.on(y,.165,.002)
    F.add("button","torso","Gold",*dome(p,n,.013,.010,14,4))
    ring(F,"button_rim","torso","Gold",p,n,.012,.0018,4,12)

# Little repaired squares with two thick stitches per edge.
def patch(on,region,theta,**k):
    def at_patch(x,y,h):
        return on(x*math.cos(theta)-y*math.sin(theta),x*math.sin(theta)+y*math.cos(theta),h)
    grid = np.linspace(-1,1,5)
    G = np.array([[at_patch(x,y,.003) for x in grid] for y in grid])
    F.plate("patch",region,G,"Patch",at_patch(0,0,-.07),.004,**k)
    for i in (-1,1):
        for j in (-.5,.5):
            for swap in (False,True):
                path = [at_patch(*((j,i*a) if swap else (i*a,j)),h)
                        for a,h in ((.71,.002),(.82,.006),(1.08,.006),(1.2,-.001))]
                F.add("stitch",region,"Maple",*sweep(path,round_profile(5)*.0036,crease=72),**k)

patch(lambda x,y,h:F.T.on(.657+y*.029,-.495+x*.272,h)[0],"torso",.38)
patch(lambda x,y,h:F.T.on(.481+y*.027,.71+x*.21,h)[0],"tasset",.31,side=TAG[1])

# Two puffs and a gold wrist band per sleeve.
for s in (-1,1):
    t = TAG[s]
    el,wr,fa = F.forearm_frame(s)[:3]
    sh = F.j("uarm_"+t)
    axis = unit(el-sh)
    c = sh+.033*axis
    turned_piece(F,"cap","sleeve","Wine",[(.001,-.077),(.034,-.069),(.056,-.042),(.064,.0),
        (.062,.041),(.053,.073),(.034,.094),(.001,.102)],c,axis,22,75,side=t)
    q = unit(v3(.46*s,.54,1))
    x = unit(np.cross(v3(0,1,0),q))
    up = np.cross(q,x)
    def cap(u,v,h):
        d = unit(q+.395*(u*x+v*up))
        return c+d*(1/math.sqrt((d@axis/.077)**2+(1-(d@axis)**2)/.064**2)+h)
    patch(cap,"sleeve",-.33*s,side=t)
    turned_piece(F,"puff","sleeve","Wine",[(.001,-.037),(.039,-.023),(.060,.005),
        (.072,.047),(.067,.08),(.050,.111),(.037,.125),(.016,.134),(.001,.135)],el,fa,22,76,side=t)
    turned_piece(F,"bracelet","farm","Gold",[(.030,.116),(.042,.119),(.045,.123),(.045,.148),(.040,.152),(.029,.152)],el,fa,20,48,side=t)
    P,N = sweep([el+fa*.108,wr],round_profile(14)*.031,crease=75)
    F.add("wrist","glove","Skin",P,N,np.full(P.shape[:2]+(2,),.004),side=t)
    F.fist(s,"Skin",1.09,grip=.015,uv=.004,tint=(.80,.57,.44),tris=1150)

# The breeches gather above the hock. One continuous undercoat passes through the
# knee and ankle. The transition between weight regions is on a rigid shin ring.
# Only the seat is needed between the two puffs. Keep its front edge
# behind the hip pivot so the raised panel can fold over the waist.
a = np.linspace(0,2*np.pi,20,endpoint=False)
seat = np.array([np.stack([rx*np.sin(a),0*a+y,z+rz*np.cos(a)],-1)
                 for y,z,rx,rz in [(.542,-.032,0,0),(.519,-.034,.061,.021),
                                   (.489,-.033,.068,.028),(.460,-.032,.057,.022),
                                   (.435,-.033,.042,.019),(.420,-.030,0,0)]])
P = outward(grid_tris(seat,wrap_u=True),v3(0,.48,-.032))
N = corner_normals(P,85)
for s in (-1,1):
    sel = P[...,0].mean(1)*s>0
    F.add("trousers","leg","Leather",P[sel],N[sel],side=TAG[s])
strokes(F.picture("silvan_fur.png"),"#632411","#a34b25","#c06331","#ab5027",contrast=.14)
for s in (-1,1):
    t=TAG[s]
    # Rounded lower edge. Keep several rings in the knee weight blend.
    a=np.linspace(0,2*np.pi,22,endpoint=False)
    G=[]
    for y,x,rx,rz in [(.477,.070,0,0),(.458,.070,.048,.049),(.418,.076,.059,.070),(.391,.080,.071,.081),
                      (.363,.085,.080,.088),(.342,.087,.081,.088),(.323,.088,.079,.084),
                      (.302,.089,.070,.074),(.284,.091,.055,.060),(.275,.092,.040,.046),
                      (.274,.092,.034,.038),(.283,.092,0,0)]:
        G.append(np.stack([x*s+rx*np.sin(a),0*a+y,(.001 if y>.45 else .008)+rz*np.cos(a)],-1))
    P=outward(grid_tris(np.array(G),wrap_u=True),v3(s*.086,.361,.008))
    F.add("breeches","leg","Leather",P,corner_normals(P,85),side=t)
    rings=[(v3(x*s,y,z),r) for y,x,z,r in [
        (.362,.089,.008,.052),(.305,.093,.009,.045),(.269,.098,.004,.043),
        (.238,.104,-.019,.041),(.212,.109,-.046,.040),(.188,.112,-.052,.035),
        (.156,.119,-.038,.030),(.123,.124,-.019,.028),(.100,.128,-.004,.030),
        (.079,.130,.012,.037),(.052,.132,.033,.042),(.038,.132,.043,.034)]]
    a=np.linspace(0,2*np.pi,18,endpoint=False)
    G=np.array([c+r*np.stack([np.sin(a),0*a,np.cos(a)],-1) for c,r in rings])
    for region,g in (("leg",G[:6]),("boot",G[5:])):
        P=grid_tris(g,wrap_u=True)
        P=facing(P,grid_tris(g-g.mean(1,keepdims=True),wrap_u=True))
        uv=np.stack([.48+.10*np.sin(P[...,0]*100),.47+.07*np.cos(P[...,1]*31)],-1)
        N=corner_normals(P,90)
        edge=np.isclose(P[...,1],.188)
        N[edge]=unit(P[edge]-rings[5][0])
        F.add("hock",region,"Fur",P,N,uv,side=t)
    cuff(F,"ruff","leg",rings[1:6],[(0,1,10,1)],thick=.019,side=t,turn=s*39,
         across=6,along=6,droop=.016,jitter=.19,seed=11,curl=.24)
    cuff(F,"fetlock","boot",rings[5:11],[(0,1,10,1)],thick=.009,side=t,
         across=4,along=7,droop=.004,jitter=.075,curl=.18)
    # Two claws sharing the heel, flattened inside edges. Toe offset 0.149 m.
    for d in (-1,1):
        G=[]
        for y,rx,rz,z in [(0,.030,.087,.049),(.006,.031,.088,.049),(.033,.030,.079,.043),
                          (.061,.026,.061,.026),(.076,.021,.044,.013),(.084,.012,.028,.007),(.086,0,0,0)]:
            x=d*((.023+.006*math.cos(y*28))+.009*np.cos(a)+rx*np.sin(a))
            G.append(np.stack([s*.128+x+s*.18*(z+rz*np.cos(a)),0*a+y,z+rz*np.cos(a)],-1))
        G=np.array(G)
        G=np.concatenate([G[:1].mean(1,keepdims=True)+np.zeros_like(G[:1]),G])
        P=outward(grid_tris(G,wrap_u=True),G.mean((0,1)))
        F.add("claw","foot","Hoof",P,corner_normals(P,55),side=t)

# Left-hand bow and case over his right shoulder.
low, high = v3(-.008,.569,-.126),v3(-.142,.795,-.157)
def shafts(add, mouth, d):
    x = unit(np.cross(d, v3(0, 0, 1)))
    y = np.cross(d, x)
    for i, (u, v, h, red) in enumerate(((-.019, .012, .112, 0), (.006, .017, .118, 1), (.023, -.002, .106, 0), (-.010, -.008, .124, 1), (.010, -.015, .116, 0))):
        o = mouth + x * u + y * v
        w = unit(d + x * u * 7 + y * v * 7)
        arrow(add, o + w * h, -w, x + y * 0.3 * i, h + 0.030, fletch=((("Wine" if red else "Fletch"), 20), (("Wine" if red else "Fletch"), 140), ("Fletch", 260)), size=(0.066, 0.0150), head=None, ring=None, back=-0.010, sides=4)


quiver(F, low, high, (0.0345, 0.0385), "Leather", bands=(0.10, 0.80, 1.0), stitches=("Maple", 4, 0.30, 0.68), arrows=(shafts,), out=(-0.1, 0, -1), inside="Hoof")
bow(F, LIMB, w=(0.0125, 0.0120, 0.0065), d=(0.0130, 0.0115, 0.0065), string=(-0.088, 0.0017), grip_y=(-0.058, 0.058), steps=14, string_mat="Fletch")
# Pear-shaped travel lute, face out. A short strap bridges the two cases.
origin = v3(.057,.564,-.178)
up = unit(v3(-.16,1,0))
out = v3(0,0,-1)
across = np.cross(up,out)
def lute(x,y,z=0):
    return origin+across*x+up*y+out*z

def rod(name,mat,points,r,n=6):
    F.add(name,"chest",mat,*sweep(points,round_profile(n)*r,crease=75))

# The outline narrows into the fingerboard. The bowl sinks into a leather pad.
a=np.linspace(0,2*np.pi,28,endpoint=False)
def bowl(r,h):
    return np.array([lute(.063*r*math.sin(q)*(1-.33*math.cos(q)),r*.098*math.cos(q),h) for q in a])
for mat,rows in [("Wood",[(0,-.072),(.57,-.064),(.87,-.042),(1,-.014),(1,-.003),(.97,0)]),
                 ("Maple",[(.97,0),(.0,0)])]:
    P=outward(grid_tris(np.array([bowl(r,h) for r,h in rows]),wrap_u=True),lute(0,0,-.028))
    F.add("lute","chest",mat,P,corner_normals(P,58))
F.add("soundhole","chest","Hoof",*dome(lute(0,-.006,.0004),out,.026,.0006,22,2))
ring(F,"rosette","chest","Wood",lute(0,-.006,.001),out,.030,.0015,4,22)
F.add("fingerboard","chest","Wood",*sweep([lute(0,.030,-.007),lute(0,.157,-.007)],bar(.029,.013),out))
F.add("bridge","chest","Leather",*sweep([lute(-.025,-.055,.002),lute(.025,-.055,.002)],bar(.013,.010),out))
scroll = [(0,.146),(.002,.166),(.017,.188),(.031,.210),(.031,.226),(.021,.240),
          (.004,.243),(-.009,.235),(-.010,.222),(.000,.216),(.008,.222)]
rod("scroll","Wood",[lute(x,y,-.006) for x,y in scroll],.012,9)
for i in range(4):
    x=(i-1.5)*.008
    rod("course","Fletch",[lute(x,-.055,.012),lute(x*.64,.151,.011),lute(x*.64+.017,.189,.005)],.0011,4)
for i in range(3):
    x,y=.010*i,.165+i*.017
    rod("peg","Wood",[lute(x,y,-.006),lute(x-.028,y+.007,-.006)],.004)
    turned_piece(F,"peg_knob","chest","Gold",[(.0,-.009),(.008,-.005),(.009,.002),(.006,.007),(0,.009)],lute(x-.028,y+.007,-.006),out,8,75)
for y in (.599,.733):
    F.add("harness","chest","Leather",*sweep([v3(-.104 if y>.7 else -.024,y,-.143),
        v3(-.03,y,-.088),v3(.028,y,-.088),v3(.034,y,-.175)],bar(.022,.012),v3(0,1,0)))
F.save()
