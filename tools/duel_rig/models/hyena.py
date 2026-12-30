"""Striped hyena. Build with Blender Python, then build_mounts.py hyena.
Coordinates in the tables are lateral offset, sheet column (profile), row.
The rest pose has paired legs. Guard splits their tracks at the same height.
"""
from PIL import Image, ImageDraw
from beast import *
from beast import Beast, SWATCH, paint_swatches
from hair_paint import ribbons

PX = .00125
MID, SOLE = 933, 770


def at(x, u, v):
    return v3(x, SOLE-v, MID-u)*PX


JOINTS = []
def branch(parent, *rows):
    for name,x,u,v in rows:
        JOINTS.append((name,parent,at(x,u,v)))
        parent=name


branch(None, ('root',0,MID,SOLE), ('body',0,930,372), ('chest',0,810,353),
       ('neck_0',0,691,307), ('neck_1',0,593,296), ('head',0,510,292), ('jaw',0,464,355))
branch('head', ('bite',0,381,372))
branch('head', ('ear_l',57,502,245))
branch('body', ('hips',0,1060,378), ('tail_0',0,1180,354), ('tail_1',0,1270,404),
       ('tail_2',0,1325,508), ('tail_3',0,1356,616))
for i,(parent,u,v) in enumerate([('chest',828,272),('neck_0',717,240),('neck_1',605,223),('head',493,224)]):
    branch(parent, ('mane_'+str(i),0,u,v))
branch('chest', ('fscap_l',66,776,268), ('fhum_l',72,710,399), ('farm_l',73,754,498),
       ('fcan_l',72,704,663), ('fpas_l',72,682,727), ('fhoof_l',72,652,750))
branch('hips', ('hfem_l',65,1136,393), ('hshin_l',71,1122,516), ('hcan_l',70,1234,602),
       ('hpas_l',70,1214,727), ('hhoof_l',70,1186,750))

TAN, BROWN = '#e7a566','#542e26'
PLAIN=[TAN,BROWN,'#201718','#86472a','#33171a','#833939','#fff0ce','#f38a88','#f6c387','#40211e']
B = Beast("hyena", JOINTS, {"Coat": painted("hyena_coat.png", .80,.05),
    "Face": painted("hyena_face.png", .70,.06, faces=4),
    "Hair": painted("hyena_hair.png", .70,.05), "Nose": matte("#241b1d", .86)})


def solid(rings, crease=75):
    """Wrap a series of section curves and close both poles."""
    R=np.array(rings)
    P=grid_tris(R,wrap_u=True)
    for i in (0,-1):
        q=R[i]
        fan=np.stack([np.broadcast_to(q.mean(0),q.shape),q,np.roll(q,-1,0)],1)
        P=np.concatenate([P,fan[:,::-1] if i==0 else fan])
    P=outward(P,R.mean((0,1)))
    return P,corner_normals(P,crease)


def closed_lock(*args,**kw):
    """Close both ends, including buried roots exposed by a raised neck."""
    P,N,U,t=lock(*args,**kw)
    extra=[]
    for e in [0,1]:
        a,b=np.where((t==e)&(np.roll(t,-1,axis=1)==e))
        ring=P[a,b]
        tex=U[a,b]
        cap=np.stack([P[a,(b+1)%3],ring,np.broadcast_to(ring.mean(0),ring.shape)],1)
        uv_cap=np.stack([U[a,(b+1)%3],tex,np.broadcast_to(tex.mean(0),tex.shape)],1)
        extra.append((cap,corner_normals(cap,85),uv_cap,np.full(cap.shape[:2],e)))
    return tuple(np.concatenate(g) for g in zip((P,N,U,t),*extra))


def power(a,k):
    return np.sign(a)*abs(a)**k


def loft(rows,vertical=False,n=24,k=1,muscle=None):
    """Longitudinal sections (column, top, bottom, radius, offset).
    Vertical sections instead give row, front and back edges."""
    ang=np.arange(n)*2*np.pi/n
    rings=[]
    for t,a,b,r,*rest in rows:
        x=(rest[0] if rest else 0)+r*power(np.cos(ang),k)
        q=(a+b)/2+(b-a)/2*power(np.sin(ang),k)
        if not vertical and 605<=t<=805 and n==26:
            # Pull the ventral sections in toward the keel of the chest.
            x*=1-.46*np.maximum(0,np.sin(ang))**3*np.exp(-((t-695)/99)**2)
        if muscle:
            # Shallow relief along the scapular spine, triceps, quadriceps and tendons.
            def ridge(start,end,span,mid,slope,width):
                return np.exp(-((t-mid)/span)**2-((q-start-(t-mid)*slope)/width)**2)*end
            if muscle=='fscap':
                relief=(ridge(744,16,87,315,-.57,30)-ridge(766,13,72,329,-.52,16)
                        +ridge(780,14,71,387,-.35,29)-ridge(769,9,57,434,.33,14)+ridge(718,8,78,528,-.22,17)
                        -ridge(739,7,69,541,-.24,12)+ridge(700,5,46,653,-.3,9))
            else:
                relief=(ridge(1110,9,73,414,.28,32)-ridge(1150,8,61,437,.36,18)
                        +ridge(1196,7,62,420,-.13,24)+ridge(1178,10,53,553,1.2,20)
                        -ridge(1200,5,46,553,1.2,14)+ridge(1226,3,46,635,-.17,8))
            x+=np.sign(x)*relief*abs(np.cos(ang))
            # Raised extensor cords spread over the front of the pastern.
            q-=2.8*np.exp(-((t-704)/37)**2)*np.maximum(0,-np.sin(ang))*(1-np.cos(10*ang))
        rings.append([at(i,j,t) if vertical else at(i,t,j) for i,j in zip(x,q)])
    return solid(rings)


def chain_rule(names,half):
    def weights(p):
        out=np.zeros((len(p),len(B.names)))
        out[:,[B.names.index(b) for b in names]]=B.along(names,p,np.array(half)*PX)
        return out
    return weights


def uv(p,face=False):
    x,y,z=np.moveaxis(p,-1,0)/PX
    u,v=MID-z,SOLE-y
    if face:
        # Keep the lids on a shallow diagonal across the forward-facing planes.
        q=u+.83*abs(x)
        eye=np.exp(-((q-457)/37)**4-((v-297)/23)**4)
        v+=eye*(.24*(v-296)-.15*(q-457))
        u=(q-310)/360
        v=(v-175)/250
    else:
        u=(u-400)/1024
        v=(v-120)/680
    return np.stack([np.clip(u,.002,.998),.1+.895*np.clip(v,0,1)],-1)


def texture(face=False,mood=0):
    w,h=(720,500) if face else (1536,1020)
    im=Image.new('RGB',(w,h),TAN)
    d=ImageDraw.Draw(im)
    def xy(x,y):
        return ((x-310)*2,(y-175)*1.79+50) if face else ((x-400)*1.5,(y-120)*1.3425+102)
    def poly(pts,c=BROWN):
        d.polygon([xy(*p) for p in pts],fill=c)
    def oval(x,y,r,t,c):
        d.ellipse([xy(x-r,y-t),xy(x+r,y+t)],fill=c)
    if not face:
        for stripe in [
            [(625,182),(689,182),(605,291),(591,340),(569,286)],
            [(741,173),(807,180),(689,309),(646,380),(643,302)],
            [(848,223),(887,285),(793,337),(715,408),(686,451),(680,401),(728,343)],
            [(978,254),(1034,274),(949,335),(850,430),(865,353)],
            [(1110,280),(1154,290),(1043,358),(936,425),(986,348)],
            [(1070,403),(1145,323),(1269,383),(1273,437),(1152,365),(1090,454)],
            [(1124,497),(1171,416),(1287,459),(1288,504),(1178,460),(1119,537)],
            [(655,560),(731,438),(805,509),(798,518),(732,461)],
            [(792,514),(784,541),(732,574),(690,604),(726,550)],
            [(526,650),(698,619),(719,609),(758,652),(1120,644),(1233,595),(1277,620),(1350,628),(1350,820),(500,820)]
        ]: poly(stripe)
    else:
        poly([(300,270),(387,294),(413,275),(430,300),(454,319),(491,334),(516,361),(525,414),(300,420)],'#492722')
        poly([(394,304),(412,288),(480,245),(491,241),(484,254),(421,294)])
        poly([(511,293),(561,296),(598,331),(544,312)])
        poly([(493,322),(531,321),(557,354),(527,339)])
        poly([(330,373),(419,370),(466,355),(482,357),(449,362),(410,375),(340,378)],'#201315')
        ink='#261316'
        poly([(423,295),(476,263),(502,267),(514,278),(488,277),(453,297),(430,305)],'#482420')
        if mood<2:
            poly([(428,297),(489,273),(479,296),(469,310),(452,316),(437,312)],ink)
            eye=im.copy()
            oval(457,294,23,18,'#ffe3a2')
            oval(453,295,15,16,'#ac4c0b')
            oval(453,296,13,13,'#ffb61c')
            oval(453,293,8,12,ink)
            oval(448,298,3,3,'white')
            mask=Image.new('L',im.size,0)
            ImageDraw.Draw(mask).polygon([xy(x,y) for x,y in [(436,299+3*mood),(484,278+5*mood),(472,299),(463,307),(450,310),(442,307)]],255)
            im.paste(eye,(0,0),Image.eval(mask,lambda v:255-v))
        else:
            poly([(431,301),(451,306),(482,288),(462,306),(450,312)],ink)
            if mood==2: poly([(432,305),(477,311),(459,303)],ink)
    return im.resize((w//2,h//2),Image.Resampling.LANCZOS)


for name,ims in [('coat',[texture()]),('face',[texture(True,i) for i in range(4)])]:
    pic=np.concatenate([np.asarray(im) for im in ims],1)
    Image.fromarray(paint_swatches(pic,PLAIN,len(ims))).save(B.picture('hyena_'+name+'.png'))


def coat(name,mesh,rule,distal=False):
    P,N=mesh
    tex=uv(P)
    if distal:
        # Separate the markings across the sliding joint surfaces.
        v=SOLE-P[...,1]/PX
        tex[...,1]=.1+.895*(np.maximum(v,552)-120)/680
    if name=='ribcage':
        low=(P.mean(1)[:,1]<.419)&(P.mean(1)[:,2]>.10)
        tex[low]=B.swatch(0,(1,3))[0]
    B.add(name,'skin','Coat',P,N,tex,rule=rule,ao=.65)


spine=chain_rule(['hips','body','chest','neck_0','neck_1','head'],[105,105,85,74,55])
coat('ribcage',loft([
    (455,284,345,36),(477,257,363,60),(522,237,370,73),(565,231,378,77),
    (609,226,403,82),(639,221,444,87),(670,216,473,90),(716,212,498,93),
    (760,210,512,96),(802,221,506,98),(841,245,499,97),(884,275,492,91),
    (928,295,474,78),(973,306,458,70),(1019,310,451,65),(1054,310,453,69),
    (1090,307,465,78),(1132,309,472,85),(1175,322,464,75),(1211,350,444,56),
    (1233,379,415,21)],n=26),spine)

# Paired legs. The scapular and femoral caps penetrate the ribcage.
fore=[
 (210,774,798,10,47),(216,750,813,24,51),(236,720,833,38,54),
 (267,696,838,48,57),(304,673,831,53,62),(346,658,818,57,68),
 (376,650,812,57,68),(400,652,805,54,68),(420,661,800,52,71),(441,674,795,48,73),
 (465,689,792,43,74),(484,697,794,41,74),(498,696,804,40,74),
 (510,693,797,37,74),(524,696,779,36,75),(546,695,761,32,75),
 (575,693,742,27,74),(607,687,728,20,72),(631,680,721,18,72),
 (648,673,724,22,72),(660,671,731,24,72),(670,670,723,22,72),(680,669,711,17,72),
 (695,662,702,17,72),(712,650,692,21,72),(729,637,684,26,72),
 (744,629,677,28,72),(758,630,673,27,72),(767,639,669,21,72),(769,648,662,12,72)]
hind=[
 (313,1113,1150,17,38),(322,1090,1179,32,49),(345,1066,1212,45,55),
 (376,1050,1233,51,58),(408,1051,1237,54,63),(439,1061,1229,54,66),
 (469,1077,1216,51,68),(495,1086,1202,47,70),(514,1085,1188,42,71),
 (533,1092,1172,34,71),(545,1107,1151,23,71),(550,1121,1138,12,71)]
shin=[
 (465,1126,1150,14,70),(488,1105,1187,33,70),(515,1089,1206,42,71),
 (536,1095,1216,44,72),(552,1112,1228,39,72),(569,1146,1246,33,71),
 (582,1174,1261,26,70),(594,1196,1269,22,70),(605,1206,1266,22,70),
 (617,1214,1256,19,70),(636,1216,1247,16,70),(667,1211,1240,14,70),
 (694,1203,1236,17,70),(715,1189,1231,21,70),(732,1169,1227,28,70),
 (747,1154,1222,30,70),(761,1162,1216,26,70),(769,1176,1203,19,70)]

for s,side in [(1,'_l'),(-1,'_r')]:
    for upper,rows,names,half,heel,x in [
        (None,fore,['fscap','fhum','farm','fcan','fpas','fhoof'],[92,70,44,37,24],682,72),
        (hind,shin,['hfem','hshin','hcan','hpas','hhoof'],[52,40,24],1214,70)]:
        bones=[b+side for b in names]
        def leg(sections):
            return loft([(t,a,b,r,s*i) for t,a,b,r,i in sections],True,n=20,k=.97,muscle=names[0])
        if upper:
            coat(names[0],leg(upper),B.stiff(bones[0]))
            bones=bones[1:]
        rule=chain_rule(bones,half)
        coat(names[0],leg(rows),rule,bool(upper))
        for dx in (-30,-10,10,30):
            off=x*s+dx
            outer=abs(dx)==30
            u=heel+(11 if outer else -5)+dx*s*.26
            toe=loft([(u+d,a+(6 if outer else 0),b,r*(.88 if outer else 1),off+dx*(-d-55)*.006) for d,a,b,r in [
                (-78,751,759,4),(-75,742,766,8),(-68,734,770,11),(-58,726,770,12),
                (-49,725,770,12),(-39,731,768,11),(-25,724,760,10),(-12,712,741,6)]],n=12,k=.94)
            B.add('toe','skin','Coat',*toe,plain=1,rule=rule)
            claw=loft([(u+d,a-(4 if outer else 0),b-(4 if outer else 0),r,off) for d,a,b,r in [
                (-89,766,769,1),(-87,754,765,3),(-83,745,757,5),(-76,741,754,6),(-70,743,754,5)]],n=6)
            B.add('claw',bones[-1],'Nose',*claw)

# Flat biting surfaces with a rolling lip at each edge.
for region,rows in [
 ('head',[(343,339,357,17),(350,328,369,28),(361,322,370,35),(377,316,364,39),
          (395,309,361,40),(404,298,359,42),(411,282,360,45),(425,267,356,55),
          (444,252,359,65),(463,241,369,74),(484,235,372,78),(508,240,365,72),
          (533,250,353,58),(550,274,336,38),(557,292,320,17)]),
 ('jaw',[(357,368,377,14),(363,365,385,24),(376,358,394,32),(390,355,396,34),
         (406,353,388,35),(423,349,382,36),(440,345,379,38),(456,335,376,41),
         (469,316,372,45),(483,312,366,42),(498,319,355,28)])]:
    rings=[]
    for u,a,b,r in rows:
        ang=np.arange(28)*np.pi/14
        edge=power(np.sin(ang),.54 if u<450 else .85)
        rings.append([at(r*power(c,.78)-np.sign(c)*abs(c)*(5*np.exp(-((u-421)/22)**2-((a+(b-a)*(1+t)/2-293)/13)**2)-2*np.exp(-((u-419)/23)**2-((a+(b-a)*(1+t)/2-301)/6)**2)),u,a+(b-a)*(1+t)/2) for c,t in zip(np.cos(ang),edge)])
    P,N=solid(rings)
    B.add(region,region,'Face',P,N,uv(P,True),ao=.42)

for s in (-1,1):
    for path,w,h in [
        ([(36,444,291),(66,477,296),(78,512,311),(72,544,337)],24,19),
        ([(38,435,318),(61,466,324),(65,496,337),(59,521,356)],23,18),
        ([(15,409,295),(30,411,283),(50,429,268),(67,461,278)],9,5)]:
        P,N,_,_=closed_lock(np.array([at(x*s,u,v) for x,u,v in path]),w*PX,h*PX,normals=v3(s,.3,.45),steps=9,sides=8,flat=.95)
        if w==9:
            B.add('brow','head','Face',P,N,plain=1,ao=.55)
        else:
            B.add('ruff','head','Face',P,N,uv(P,True),ao=.65)

# Flattened nasal plane with side wings and inset nostrils.
P,N=loft([(331,337,341,15),(334,331,349,23),(340,327,358,28),
          (347,327,363,32),(355,330,357,28)],n=16,k=.67)
B.add('nose','head','Nose',P,N,ao=.38)
for s in (-1,1):
    P,N=loft([(330,339,343,4,s*15),(333,336,348,8,s*17),
              (342,337,348,9,s*21),(346,340,345,5,s*24)],n=10)
    B.add('nostril','head','Nose',P,N,None,np.full_like(P,.04))

for region,direction in [('head',1),('jaw',-1)]:
    shift=0 if direction==1 else 11
    def lip(u):
        return np.interp(u,[360,378,400,423,440,465],[370,363,360,357,354,354])-(1 if direction<0 else 0)
    gums=loft([(u,lip(u)-8,lip(u)+3,r) for u,r in [(358+shift,12),(369+shift,26),(390+shift,30),(416,32),(440,36),(460,32),(472,20)]],n=16,k=.7)
    B.add('gum',region,'Face',*gums,plain=4,ao=.3)
    for s in (1,-1):
        for x,u,w,h in [(4,364,4,9),(11,365,4,10),(18,368,4,11),(17,381,9,29),
                        (22,394,5,10),(21,403,6,11),(23,416,6,10),(27,429,7,10),(27,442,6,9)]:
            u+=shift if u<390 else shift*.48
            if direction<0:
                x*=.91
                h*=1.14
            tooth=loft([(lip(u)+direction*f-(7 if direction<0 else 0),u+z-w*r,u+z+w*r,xr*w*r,x*s)
                        for f,z,r,xr in [(-5,0,.75,.8),(2,0,1,.9),(.48*h,-1,.76,.82),(.82*h,2,.39,.86),(h,.24*h,.07,1)]],True,n=6)
            B.add('fang',region,'Face',*tooth,plain=6,ao=.02)
B.add('tongue','jaw','Face',*loft([(397,349,370,10),(401,338,372,15),(408,327,372,17),
    (425,318,367,20),(444,309,360,24),(464,320,355,24),(481,332,350,11)],n=20),plain=7,ao=.10)
# The cheek stretches from the rear of the mandible to the throat.
def cheek_weights(p):
    w=np.zeros((len(p),len(B.names)))
    jaw=smoothstep(0,1,(p[:,2]-.516)/.104)
    w[:,B.names.index('jaw')]=jaw
    w[:,B.names.index('head')]=1-jaw
    return w
P,N=loft([(426,360,380,16),(436,344,381,27),(444,328,384,35),
          (455,321,383,43),(477,319,381,46),(503,316,367,43),(523,316,352,32)],n=20)
cheek_uv=uv(P,True)
# Keep the swept transition from lip to cheek on the dark muzzle.
cheek_uv[...,0]=np.minimum(cheek_uv[...,0],.51)
B.add('cheek','skin','Face',P,N,cheek_uv,rule=cheek_weights,ao=.48)
# Ears: deep shells that look forward and a little outwards.
for s in (1, -1):
    e = np.linspace(0, 1, 12)
    half = np.interp(e, [0, 0.12, 0.30, 0.48, 0.66, 0.82, 0.93, 1], [0.60, 0.84, 1.0, 0.98, 0.80, 0.52, 0.27, 0.04]) * 0.055
    low, high = at(53, 504, 273) * [s, 1, 1], at(75, 484, 128) * [s, 1, 1]
    axis = unit(high - low)
    ahead = unit(v3(1.23 * s, 0.05, 1.0) - axis * (v3(1.23 * s, 0.05, 1.0) @ axis))
    wide = np.cross(axis, ahead)
    line = low + (high - low) * e[:, None] + v3(s, 0, 0) * (0.012 * np.sin(np.pi * e))[:, None]
    u = np.linspace(-1, 1, 9)
    cup = half * 0.80
    G = line[:, None] + wide * (u[None] * half[:, None])[..., None] - ahead * ((1 - np.abs(u[None]) ** 2.2) * cup[:, None])[..., None]
    P, N = sheet(G, 0.014, center=G.mean((0, 1)) - ahead * 0.06, crease=75)
    B.add("ear", "ear_l" if s > 0 else "ear_r", "Coat", P, N, plain=0, ao=0.6)
    w = np.linspace(-0.74, 0.74, 7)
    K = (e > 0.02) & (e < 0.94)
    Q = line[K][:, None] + wide * (w[None] * half[K][:, None])[..., None] - ahead * ((1 - np.abs(w[None]) ** 2.2) * cup[K][:, None])[..., None] + ahead * 0.0016
    T,_ = sheet(Q,.0025,center=G.mean((0,1))-ahead*.06)

    depth = np.clip(((T - low) @ axis) / np.linalg.norm(high - low), 0, 1)
    B.add("ear_in", "ear_l" if s > 0 else "ear_r", "Coat", T, corner_normals(T, 80), None, np.repeat((0.62 + 0.46 * depth)[..., None], 3, -1), plain=3, ao=0.5)

    for j in (-1,1):
        path=np.array([line[k]-ahead*cup[k]*.73+wide*half[k]*j*f for k,f in [(0,.1),(2,.24),(3,.31),(5,.47)]])
        P,N,_,_=closed_lock(path,.013,.010,normals=ahead,steps=6,sides=6)
        B.add('ear_tuft','ear_l' if s>0 else 'ear_r','Coat',P,N,plain=3 if j<0 else 1)

# ---------------------------------------------------------------- mane and tail
M1, M2, M3 = ("#321713", "#54302a", "#77473c", "#4c2923"), ("#2c1411", "#4b2a25", "#6b4036", "#442520"), ("#381b16", "#5c362f", "#835144", "#542f28")
ribbons(B.picture("hyena_hair.png"), [M1, M2, M3, M1, M2, M3, M2, M1], dark=0.40, shine=0.42)


def tuft(name, way, w, h, normal, foot, end, strip, rule=None, **k):
    """A pointed bundle of hair whose root moves with one bone and whose end follows another."""
    way = np.array(way, float)
    k = {"steps": 9, "sides": 6, "root": 0.55, "belly": 0.42, "point": 1.9, "flat": 0.9, **k}
    if np.ndim(normal) == 2 and len(normal) > 1:
        g = np.linspace(0, 1, len(normal))
        normal = unit(np.stack([np.interp(np.linspace(0, 1, k["steps"]), g, np.asarray(normal)[:, i]) for i in range(3)], 1))
    P, N, uv, t = closed_lock(way, w, h, normals=normal, strip=strip, **k)
    a, b = way[0], way[-1] - way[0]
    ia, ib = B.names.index(foot), B.names.index(end)

    def lead(p):
        f = smoothstep(0.10, 0.70, ((p - a) @ b) / (b @ b))
        out = np.zeros((len(p), len(B.names)))
        out[:, ia] += 1 - f
        out[:, ib] += f
        return out
    B.add(name, "skin", "Hair", P, N, uv, rule=rule or lead, ao=0.6)


UP = v3(0, 1, 0)
for i,(a,b,c,w,h) in enumerate([
 ((445,263),(448,191),(508,134),21,18),((469,247),(489,147),(580,104),34,29),
 ((500,236),(572,137),(697,105),43,34),((526,240),(663,157),(798,137),48,37),
 ((573,246),(730,191),(878,179),52,35),((653,241),(820,214),(962,245),52,32),
 ((737,247),(877,245),(1005,293),44,25),((801,283),(916,286),(1034,313),36,19)]):
    foot,end=[('head','mane_3'),('neck_1','mane_2'),('neck_0','mane_1'),('chest','mane_0')][i//2]
    way=spline(np.array([at(0,*p) for p in (a,b,c)]),np.linspace(0,1,9))
    normal=unit(np.cross(v3(1,0,0),way[-1]-way[0]))
    tuft('mane',way,w*PX,h*PX,normal,foot,end,i,steps=12,sides=8,point=1.48)
    if i in (1,3,4,5,6):
        for s in (-1,1):
            q=way[0]+.86*(way-way[0])+np.linspace(.4,1,9)[:,None]*v3(s*w*PX,-.026,.003)
            tuft('mane_side',q,w*PX*.59,h*PX*.75,unit(normal+v3(s,.1,0)),foot,end,(i+2)%8,steps=10,sides=7,point=1.55)
tuft('forelock',[at(0,474,140),at(0,433,188),at(0,433,241),at(0,410,285)],
     .035,.028,v3(0,.3,1),'head','head',2,point=1.25,steps=11,sides=8)
tail=B.chained(['hips','tail_0','tail_1','tail_2','tail_3'])
way=spline(np.array([at(0,*p) for p in [(1142,354),(1244,380),(1300,461),(1330,561),(1352,626)]]),np.linspace(0,1,19))
back=unit(np.stack([way[:,0],-np.gradient(way[:,2]),np.gradient(way[:,1])],1))
tuft('brush',way,.074,.081,back,'hips','tail_3',0,rule=tail,steps=21,sides=12,point=1.26,root=.44)
for i,(u,v,w) in enumerate([(1300,407,26),(1346,486,30),(1351,575,31)]):
    for s in (1,-1):
        q=spline(np.array([at(s*10,1150,355),at(s*32,1246+i*16,349+i*39),at(s*9,u,v)]),np.linspace(0,1,11))
        tuft('brush_side',q,w*PX,.027,unit(v3(s,.6,-.5)),'hips','tail_2',i+2,rule=tail,steps=11,sides=7,point=1.55)
B.save()
