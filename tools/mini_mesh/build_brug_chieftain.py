"""Brug Chieftain with swept crest, steel piercings and a double axe."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#c1ae39"), "shade": ("Skin", "#83712b"), "ear": ("Skin", "#96812f"),
    "hair": ("Hair", "#251f2c"), "lock": ("Hair", "#413847"), "shave": ("Hair", "#9c8169"),
    "red": ("Cloth", "#df3126"), "fur": ("Cloth", "#d9ac89"), "tan": ("Cloth", "#b1836b"),
    "leather": ("Cloth", "#894d30"), "rim": ("Cloth", "#ae6943"), "pants": ("Cloth", "#403644"),
    "wood": ("Cloth", "#8a4c2e"), "bone": ("Cloth", "#ffe0a4"), "white": ("Cloth", "#fff0cd"),
    "dark": ("Cloth", "#1e1520"), "iris": ("Cloth", "#f79713"), "steel": ("Metal", "#e2d4c5"),
    "iron": ("Metal", "#514858"), "edge": ("Metal", "#a4969a"), "plate": ("Metal", "#756574"),
}
f = Figure("mini_brug_chieftain", MATTE, PAINTS, max_height=1.1, source="tools/mini_mesh/build_brug_chieftain.py")

for s in (-1,1):
    z = s*.047
    with f.at((s*.132,0,z),turned(y=s*16)):
        f.rings("boot",["dark","plate","iron","iron","edge","plate","edge"],
                [(0,.091,.113,0,.029),(.03,.092,.115,0,.03),(.075,.087,.102,0,.024),
                 (.11,.071,.075),(.142,.079,.083),(.159,.09,.095),(.202,.093,.096),
                 (.22,.094,.097)],n=6,square=.8,hide="b")
        f.stud("nail","steel",(0,.183,.085),(0,0,1),.019,.017)
    f.rings("leg","pants",[(.202,.082,.088,s*.13,z),(.263,.093,.104,s*.12,z+.01),
                          (.35,.097,.097,s*.079,0)],n=7,hide="ab")
f.rings("coat","pants",[(.28,.199,.15),(.39,.167,.133),(.52,.21,.149),
                       (.602,.205,.135),(.65,.119,.095)],n=12)
tassets(f,"iron","edge",y=.376,rx=.18,rz=.137,wide=.069,long=.108,skip=(0,3,4,5))
for k in range(-2,3):
    x=k*.045
    y=.197+abs(k)*.026
    z=.199-abs(k)*.015
    sash(f,"rim" if k%2 else "leather",[(x*.86,.373,.132-abs(k)*.009),(x,y,z)],.023,tip=.025)
    f.stud("nail","steel",(x,y+.01,z+.009),(0,.2,1),.011,.009,n=5)
for back in (True,False):
    for s in (-1,1):
        stripe(f,"leather",[(s*(.163-.291*t),.58-.178*t) for t in np.linspace(0,1,9)],
               "coat",.032,.013 if s==1 else .009,back)
belt(f,"leather",y=.38,rx=.185,rz=.154,high=.061)
studs_around(f,"edge",.38,.182,.151,8,radius=.016,n=4)
f.rings("skull","edge",[(.323,.034,.017,0,.157),(.356,.039,.026,0,.16),
                         (.375,.063,.031,0,.16),(.41,.059,.03,0,.157),(.434,.028,.018,0,.151)],n=8,square=.65)
with f.both_sides():
    f.decal("socket","dark",[(.004,.377),(.045,.399),(.043,.372),(.021,.365)],"skull",.006)
    f.decal("teeth","iron",[(.009,.324),(.011,.346),(.015,.324)],"skull")
f.decal("nose","dark",[(-.01,.353),(0,.37),(.01,.353)],"skull")
f.rings("neck","skin",[(.584,.108,.107),(.743,.114,.114,0,.03)],n=8,hide="ab")
def limb(s, elbow, hand, axis, out):
    e,h = np.array(elbow),np.array(hand)
    d = h-e
    shoulder = np.array([s*.205,.556,0])
    arm(f,"pants",[shoulder,(shoulder+e)/2,e,e+d*.38],[.09,.091,.079,.064],n=8,name="sleeve")
    for x in (.006,.047):
        stripe(f,"red",[(s*(.218+x),.521),(s*(.248+x),.454)],"sleeve",.013,.009)
    f.tube("cuff",["edge","iron","edge"],[e+d*t for t in (.04,.18,.7,.83)],
           [.093,.094,.076,.077],n=6)
    for a in (0,.84,1.68):
        v = (s*np.sin(a),0,np.cos(a))
        normal = unit(np.cross(d,np.cross(v,d)))
        f.stud("boss","steel",e+d*.4+normal*.073,normal,.019,.019)
    fist(f,"skin",h,axis,s,1.82,out)
    pauldron(f,"iron","edge",s,at=(.216,.572,0),size=1.43,lames=0,axis=(.54,-.84,0))
    for x,y,dx,r,l in ((.254,.666,.24,.047,.124),(.322,.606,.83,.032,.089)):
        f.stud("spike","edge",(s*x,y,0),(s*dx,1,0),r,l,n=6)
    for x,y,z in ((.255,.59,.126),(.316,.573,.099)):
        f.stud("nail","steel",(s*x,y,z),(s*.3,.4,1),.016,.015)
hand = (-.284,.425,.233)
axis = (.004,1,.22)
limb(-1,(-.291,.393,-.014),hand,axis,(0,0,1))
limb(1,(.301,.392,-.039),(.31,.268,.075),(0,.45,1),(.4,-1,0))
fur_mantle(f,"fur","tan",y=.61,wide=.213,deep=.163,first=24,counts=(10,6),drop=.08,width=.057)
f.tube("cord","rim",[(-.15,.586,.097),(-.116,.535,.15),(0,.503,.167),(.116,.535,.15),
                     (.15,.586,.097)],[.012]*5,n=4,hint=(0,0,1),hide="ab")
for k in range(-2,3):
    x=k*.058
    y=.503+.016*abs(k)
    z=.172-.009*abs(k)
    f.gem("bead","red",(x,y,z),(1,0,0),.023,.044,n=4)
    lock(f,"bone",[(x,y-.011,z),(x,y-.047,z+.012),(x*1.26,y-.109+.018*abs(k),z+.035)],
         [.014,.025,0],.84,out=(0,0,1),n=4)
with f.at(hand,aimed(axis,(.67,0,1))):
    pole(f,"wood","edge",-.358,.42,.024,bands=(.129,))
    f.rings("socket","iron",[(.226,.04,.044),(.412,.04,.044)],n=8,square=.55)
    f.stud("point","steel",(0,.409,0),(0,1,0),.033,.084)
    for y in (.267,.321,.375):
        f.stud("bolt","steel",(0,y,.041),(0,0,1),.014,.011,n=6)
    with f.both_sides():
        rings=[]
        for y,a,b,t in ((.14,.098,.098,0),(.205,.093,.134,.012),(.252,.052,.15,.022),
                        (.27,.013,.154,.027),(.374,.013,.152,.027),(.39,.069,.148,.021),
                        (.43,.108,.134,.014),(.482,.118,.118,0)):
            c=b-.27*(b-a)
            rings.append([(a,y,t),(c,y,t*.66),(b,y,0),(c,y,-t*.66),(a,y,-t)])
        f.loft("blade",lambda b,i:"steel" if i in (1,2) else "plate",rings)

def hoop(x,y,z,r):
    points=[(x+r*np.sin(a),y+r*np.cos(a),z) for a in np.linspace(0,2*np.pi,8)]
    f.tube("ring","steel",points,[.009]*8,n=3,hint=(0,0,1),hide="ab")

JAW = ((-.171,.088,.149,.029),(-.133,.145,.18,.079),(-.081,.155,.166,.115),
       (-.016,.15,.144,.141),(.05,.148,.14,.142),(.11,.132,.115,.13),(.147,.096,.083,.103))
with f.at((.017,.794,.048),turned(x=-11,y=6),.99):
    f.loft("head",lambda b,i: "shave" if (b>=4 and i not in (0,8,9)) or (b==3 and 2<=i<=6) else "skin",
           [skull_ring(*row) for row in (*JAW,(.163,.048,.042,.052))])
    with f.both_sides():
        f.rings("ear","skin",[(-.089,.023,.023,.164,.008),(-.037,.046,.039,.169,.014),
                 (.015,.043,.033,.168,.013),(.037,.016,.017,.177,.01)],n=6)
        f.gem("ear_fold","ear",(.175,-.021,.045),(.24,1,0),.025,.08,n=4)
        hoop(.184,-.085,.036,.025)
    stripe(f,"red",[(-.012,.103),(-.06,.05),(-.098,-.016),(-.122,-.08,.001)],"head",.021,.004)
    plain_face(f,"iris","hair",x=.061,y=.013,open=.022,wide=.035,slant=.31,
               frown=.022,thick=.009,round=.016)
    with f.both_sides():
        lock(f,"hair",[(.016,.024,.146),(.059,.055,.152),(.095,.068,.135),(.131,.055,.102)],
             [.008,.02,.017,0],.85,out=(0,.1,1),name="ridge")
    f.rings("nose",["shade","skin"],[(-.051,.044,.023,0,.169),(-.027,.057,.037,0,.171),
              (.028,.015,.011,0,.138)],n=6)
    hoop(0,-.052,.204,.025)
    f.decal("mouth","dark",[(-.089,-.116),(-.061,-.083),(0,-.076),(.064,-.083),(.089,-.116),(0,-.109)],"head",.009)
    for k in range(-2,3):
        x=k*.02
        f.decal("teeth","bone",[(x-.01,-.104),(x,-.083-abs(k)*.003),(x+.01,-.104)],"head",.012)
    with f.both_sides():
        lock(f,"bone",[(.073,-.119,.169),(.085,-.078,.196),(.079,-.014,.193)],
             [.029,.024,0],.86,n=6,out=(0,0,1))
    f.stud("fang","bone",(0,-.117,.175),(0,-1,.29),.014,.036,n=5)
    # The studded band follows the shallow oval at the base of the crest.
    f.rings("band",["iron","hair"],[(.119,.134,.135),(.13,.138,.14),
            (.167,.118,.124)],n=12)
    studs_around(f,"steel",.144,.127,.131,12,n=4,radius=.011,height=.011)
    for k in range(7):
        t=k/6
        z=.091-.214*t
        high=.266+.075*np.sin(np.pi*t)-.045*t
        lock(f,"hair" if k%2 else "lock",[(0,.141,z),(-.029+t*.065,.207-.024*t,z-.003),
             (-.064+.158*t,high-.057,z-.03),(-.072+.245*t,high-.027*t,z-.082)],
             [.055,.076,.042,0],.69,out=(0,.23,1),n=5,name="crest")
f.run()
