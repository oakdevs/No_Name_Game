"""Watchman Fenn. Kettle helm, mail, teal mantle and a recurved yew bow."""
from PIL import Image, ImageDraw, ImageFilter
from parts import *
from parts_bow import bow, bow_table, arrow, quiver
from parts_curls import Curls
from parts_finery import buckle, strap
from parts_tome import loose_hand
from parts_props import turned_piece, stand_collar
from parts_man import man
from face_drawn import drawn_face
from hair_paint import ribbons

LIMB = [(0, 0), (.068, -.003), (.151, .009), (.240, .002), (.328, -.032), (.407, -.090)]
SKELETON = {
    "hip": (.061, .572, 0), "knee": (.084, .315, .008), "ankle": (.101, .112, -.012),
    "shoulder": (.104, .761, -.009), "elbow": (.158, .668, -.022), "hand": (.244, .483, .024),
    "neck": (0, .883, -.036), "waist": .605,
    "weapon": bow_table(LIMB, -.095),
    "cape": [(.092, .790, -.090), (.139, .56, -.151), (.224, .177, -.176)],
    "chains": {"tabard0": ("hips", 4, [(0, .605, .090), (0, .475, .112), (0, .319, .117)])}
}
F = Fighter("wall_archer", SKELETON, {
    "Skin": painted("wall_archer_face.png", .62, .17, faces=4),
    "Hair": painted("wall_archer_hair.png", .58, .09),
    "Mail": painted("wall_archer_mail.png", .55, .04),
    "Steel": metal("#aca8bb", .33, .68), "Gold": GOLD,
    "Cloak": matte("#074550", .82), "Turquoise": metal("#16b5bc", .25, .36, glow=.09),
    "Shirt": matte("#333948", .82), "Leather": matte("#69402f", .62),
    "Glove": matte("#392628", .64), "Wood": matte("#ab582c", .48),
    "Fletch": matte("#ffe6bc", .75), "Boot": matte("#523126", .58)
})

from head_wall_archer import build_head
build_head(F, F.head(scale=.95))

# Repeating rows of interlocked links. Unwrap each triangle about the limb axis.
tile = Image.new("RGB",(512,512),"#252331")
ink = ImageDraw.Draw(tile)
for j in range(-2,11):
    for i in range(-1,9):
        x,y = 64*i+32*(j%2),64*j
        path = [(x+24*math.sin(a)+(-1)**j*12*math.cos(a), y+41*math.cos(a)) for a in np.linspace(0,2*np.pi,33)]
        for w,c in [(18,"#14121a"),(12,"#696676"),(7,"#9894a6")]:
            ink.line(path,c,w)
        ink.line(path[9:17],"#e6dfee",5)
        ink.line(path[24:30],"#cec9da",4)
atlas = Image.new("RGB",(1024,1024))
for u in range(4):
    for v in range(4):
        atlas.paste(tile.resize((256,256), Image.Resampling.LANCZOS),(256*u,256*v))
atlas.save(F.picture("wall_archer_mail.png"))

def mail(o,up,count):
    x = unit(np.cross(up,v3(0,0,1)))
    z = np.cross(x,up)
    for p in F.M.parts:
        if p["mat"]=="Mail" and p["uv"] is None:
            q = p["P"]-o
            u = np.unwrap(np.arctan2(q@x,q@z),axis=1)*count/(2*np.pi)
            u -= np.floor(u.mean(1,keepdims=True)+.5)
            p["uv"] = (.5+np.stack([u,q@up/.091],-1)/4).astype(np.float32)

F.trunk([(.545,.081,.072,.071),(.608,.073,.073,.064),(.653,.078,.086,.072),
         (.703,.093,.098,.078),(.76,.090,.084,.076),(.811,.055,.049,.050)])
F.cuirass(.568,.787,count=22)
def baseline(a):
    return .592+.021*np.minimum(1,abs(a)/60)
F.trunk_plate("fauld",baseline,.655,-110,110,off=.013,bulge=.08,keel=.004,trim=("Gold","b",.008,.004))
F.trunk_plate("breast",lambda a:baseline(a)+.042,.779,-85,85,off=.014,bulge=.14,keel=.005,
              rivets=[(.31,.16,.005),(.69,.16,.005)])
F.trunk_band("chevron",lambda a:.718-.052*(abs(a)/69)**1.4,-69,69,"Gold",.011,.006,.019,19)
F.tabard(.614,.370,(.035,.059),([.32,.48,.57,.614],[.106,.102,.086,.068]),point=.048,mat="Shirt",
         trim=("Gold",.012,.005),nv=8)
for s in (-1,1):
    for i,(h,l,r,a) in enumerate([(.536,.477,.104,32),(.567,.532,.100,24),(.616,.566,.076,20)]):
        F.tasset("tasset",s,h,lambda u:l-.023*np.sin(u*np.pi),a,135,r=(r,.070 if i==2 else .081),
                 off=.006,flare=.30,nu=10,nv=4,back=True,trim=("Gold" if i<2 else "Steel","lb",.010,.004))
# Retain the drawn front harness over the left shoulder.
angles = np.radians([61,47,32,19,7,-5,-18,-31,-47,-65,-86,-114])
ys = np.linspace(.781,.539,len(angles))
p,n = F.T.on(ys,angles,.026)
p[:2] -= n[:2]*.012
p[9:] += n[9:]*.007
strap(F,p,n,.036,.009,edge="Boot")
buckle(F,p[7]+n[7]*.013,n[7],p[6]-p[8],(.022,.021),wire=.008,pin=False)

# Collar, mantle and cloak.
stand_collar(F,.772,.86,(.060,.058),(.051,.048),-.016,open_=.6,open_top=3,
             mat="Mail",trim=("Steel",.006,.003),notch=.018)
mail(v3(0,.81,-.016),v3(0,1,0),3)
F.cape(width=(.117,.164,.229),wrap=(61,73,82),depth=(.056,.091,.130),z=(-.059,-.069,-.085),
       top=.794,hem=.175,folds=5,fold=.028,wave=.007,trim=("Gold","b",.022,.005),nu=27,nv=9)
# Cross sections of the three continuous folds, from the turned-in neck
# edge to the underside. The back comes down in a shallow V behind the case.
rows = [
    # width, shoulder level, front depth and level, back depth and level, tint
    (44,798,44,782,64,788,.48),(54,836,52,791,78,833,.70),
    (68,854,73,793,94,850,1),(81,855,86,790,103,844,1),
    (92,844,93,786,110,823,.87),(92,828,91,780,110,798,.46),
    (107,836,103,787,127,799,.93),(119,832,110,784,138,785,1),
    (127,821,117,780,142,760,1),(129,808,114,774,137,745,.65),
    (127,801,109,768,132,737,.40),(139,806,123,773,147,739,.85),
    (150,798,132,765,155,714,1),(157,786,134,756,159,687,1),
    (161,770,129,748,154,667,.86),(160,755,119,746,146,660,.68),
    (151,755,105,751,131,665,.45),(129,776,82,759,108,703,.44),
    (92,782,60,775,84,756,.44),(44,798,44,782,64,788,.48)]
a = np.linspace(0,2*np.pi,48,endpoint=False)
sn,cs = np.sin(a),np.cos(a)
f = np.maximum(cs,0)**2.1
b = np.maximum(-cs,0)**2
G = []
for w,sy,rz,fy,back,by,tint in rows:
    y = sy+(fy-sy)*f+(by-sy)*b**1.55+4*sn*cs
    z = -13+cs*np.where(cs>0,rz,back)
    G.append(np.stack([sn*w,y,z],-1)*.001)
G = np.array(G)
P = grid_tris(G,wrap_u=True)
color = grid_tris(np.broadcast_to(np.array(rows)[:,6,None,None],G.shape),wrap_u=True)
if np.mean(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])[:,2]*P.mean(1)[:,2])<0:
    P,color = P[:,::-1],color[:,::-1]
F.add("mantle","chest","Cloak",P,corner_normals(P,85),col=color)
turned_piece(F,"mount","chest","Gold",[(.018,-.028),(.024,-.006),(.020,.001),(.0001,.001)],
             v3(0,.772,.121),v3(0,.25,1),12)
F.gem("clasp","chest","Turquoise",v3(0,.772,.122),v3(0,.20,1),v3(0,1,0),.020,.023,.015,"Gold",.009)

for s in (1,-1):
    F.arm(s,"Mail",r=(.031,.034,.034,.026),to=.58,tris=520)
    mail(F.j("farm_"+TAG[s]),unit(F.j("uarm_"+TAG[s])-F.j("farm_"+TAG[s])),2.5)
    F.shoulder_plate("lame",s,[(.046,.004),(.051,-.023),(.059,-.051)],(-138,138),
                     region="lame",center=(.015,-.014,0),lean=(-.23,.974,0),trim=("Gold","lbr",.010,.005),nu=13,nv=4)
    F.shoulder_plate("pauldron",s,[(.001,.038),(.039,.035),(.058,.015),(.069,-.017)],
                     (-142,142),center=(.014,-.014,0),lean=(.01,1,0),closed=True,trim=("Gold","b",.011,.005),nu=17,nv=5,
                     rivets=[(.185,.845,.009),(.815,.845,.009)])
    F.vambrace(s,r=(.041,.036,.032,.035),start=.26,end=.79,crest=.003,notch=0,count=16,
               trims=(("Gold",.015,.006),("Gold",.014,.006)))
    F.vambrace(s,r=(.023,.024,.025,.024),start=.70,end=.95,crest=0,count=12,rows=3,mat="Glove",trims=(None,None))
F.fist(1,"Glove",.98,grip=.015,tris=1040)
loose_hand(F,-1,"Glove",.94,curl=.68,tris=890)

F.trousers("Shirt",hip_r=(.087,.055,.071),r=(.044,.046,.045,.032),puff=.009,to=.28,tris=1040)
for s in (-1,1):
    F.greave(s,top=-.008,bottom=-.009,r=(.051,.048,.038,.037,.046),dip=.048,count=18,
             trims=(("Gold",.013,.005),("Gold",.019,.005)))
    F.kneecap(s,w=.049,up=.054,down=.060,out=.062,ridge=.012,full=True,count=16,trim=("Gold",.011,.005))
    F.boot(s,(1.01,1.02,.96),turn=14,shaft=-.031,toe=None,sole="Glove",tris=440)

# Quiver, with alternating ivory and teal flights.
low, high = v3(.055,.561,-.182),v3(-.115,.804,-.155)
def shafts(add,mouth,d):
    x = unit(np.cross(d,v3(0,0,1)))
    z = np.cross(d,x)
    for i,(u,v,h) in enumerate([(-.023,0,.112),(-.011,.018,.126),(0,-.018,.115),(.009,.013,.121),(.023,-.009,.095)]):
        w = unit(d+x*u*6+z*v*6)
        m = "Turquoise" if i%2 else "Fletch"
        arrow(add,mouth+x*u+z*v+w*h,-w,x+.13*i*z,h+.035,
              fletch=((m,10),(m,145),(m,255)),size=(.070,.015),head=None,ring=None,back=-.004,sides=5)

n,x,d = quiver(F,low,high,(.035,.043),bands=(.025,.903,1.),inside="Glove",arrows=(shafts,),sides=16)
def on_case(t,a):
    return low+(high-low)*t+(.038+.008*t)*(n*.92*np.cos(a)+x*np.sin(a))
panel = np.array([[on_case(v-.105*(1-abs(a))*(1-v)**4,a) for a in np.linspace(-1,1,9)]
                  for v in (.905,.73,.54,.38,.25)])
F.plate("quiver_field","chest",panel,"Cloak",(low+high)/2,.003,trim=("Gold","lbr",.006,.003))
for a in np.linspace(-1.5,1.5,5):
    F.add("case_stud","chest","Gold",*dome(on_case(.95,a)-.003*(n*np.cos(a)+x*np.sin(a)),n*np.cos(a)+x*np.sin(a),.006,.004,8,2))
strap(F,[on_case(.68+.10*a,a)+.002*n for a in np.linspace(-1.9,1.9,9)],
      [n*np.cos(a)+x*np.sin(a) for a in np.linspace(-1.9,1.9,9)],.026,.008,region="chest")
# Anchor the lower end on the back of the cloak.
anchor = v3(.094,.571,-.156)
strap(F,[low+v3(-.014,.043,-.021),low+v3(.009,.019,-.031),
         low+v3(.034,.012,-.015),anchor,anchor+v3(-.004,.004,.035)],
      [(0,0,-1),(.4,0,-1),(.88,0,-.60),(1,0,0),(1,0,0)],
      .022,.006,region="chest")
bow(F,LIMB,w=(.0115,.011,.0075),d=(.0115,.011,.0075),grip_=None,grip_y=(-.061,.061),rings="Turquoise",
    tips=None,string=(-.095,.0016),string_mat="Fletch",steps=16)
F.grip(-.064,.064,.015,mat="Leather",pitch=.015,rows=23,sides=9,groove=.0016)
for p in F.M.parts:
    if p["name"]=="bow_ring":
        p["region"]="bow"
for s in (-1,1):
    curve = [(0,s*y,z) for y,z in [(.399,-.085),(.418,-.095),(.434,-.095),(.447,-.084),
                                      (.451,-.072),(.448,-.062),(.441,-.058),(.436,-.062)]]
    F.add("scroll","bow","Wood",*sweep(F.wp(curve),round_profile(8),F.bones["weapon"][1][:,0],
           scale=np.array([.0078,.008,.008,.0075,.006,.005,.003,.0004])[:,None],crease=75))
    for i in range(3):
        o = F.wp((0,s*(.373+i*.008),-.069-i*.005))
        turned_piece(F,"binding","bow","Turquoise",[(.007,-.005),(.010,-.003),(.010,.003),(.007,.005)],
                     o,F.bones["weapon"][1]@unit(v3(0,s,-.54)),8)
F.save()
