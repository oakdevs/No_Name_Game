"""Crag in a wolf mantle, with tied hair and a single bearded axe."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#eea064"), "shade": ("Skin", "#ac5e40"), "scar": ("Skin", "#883e30"),
    "hair": ("Hair", "#39272a"), "lock": ("Hair", "#503537"), "brow": ("Hair", "#281b21"),
    "red": ("Cloth", "#cb3035"), "wine": ("Cloth", "#971e2d"), "light": ("Cloth", "#ec4740"),
    "fur": ("Cloth", "#e1b184"), "tan": ("Cloth", "#b88160"), "leather": ("Cloth", "#704132"),
    "rim": ("Cloth", "#995e41"), "pants": ("Cloth", "#453139"), "wood": ("Cloth", "#965735"),
    "bone": ("Cloth", "#ffe6b7"), "white": ("Cloth", "#fff6ea"), "dark": ("Cloth", "#20151c"),
    "iris": ("Cloth", "#743d26"), "steel": ("Metal", "#ded3c9"), "iron": ("Metal", "#514959"),
    "edge": ("Metal", "#958997"), "gold": ("Metal", "#eb9e50"),
}
f = Figure("mini_crag", MATTE, PAINTS, max_height=1.10, source="tools/mini_mesh/build_crag.py")

# Offset the feet and bend both knees under the load.
for s in (-1, 1):
    z = .052*s
    with f.at((s*.122, 0, z), turned(y=s*15)):
        f.rings("boot", ["dark","edge","leather","leather","tan"], [
            (0,.082,.112,0,.03),(.028,.084,.114,0,.03),(.071,.078,.1,0,.026),
            (.105,.066,.073),(.149,.074,.08),(.189,.086,.09)], n=8, square=.78)
        for a in np.arange(5)*np.pi/2.5:
            d = np.array([np.sin(a),0,np.cos(a)])
            lock(f,"fur", [d*.053+(0,.19,0),d*.082+(0,.16,0),d*.088+(0,.118,0)],
                 [.028,.052,0],.5,out=d,name="pelt")
    f.rings("leg","pants",[(.166,.071,.076,s*.122,z),(.224,.092,.093,s*.119,z+.018),
                          (.337,.089,.093,s*.082,0)],n=8,hide="ab")
f.rings("coat","leather",[(.268,.186,.146),(.393,.145,.119),(.495,.177,.128),
                         (.575,.191,.13),(.63,.114,.087)],n=12)
for y,r in ((.345,.166),(.397,.151)):
    tassets(f,"leather","rim",count=8,y=y,rx=r,rz=r*.79,wide=.061,long=.076,skip=(0,3,4,5),tip=.003)
    with f.both_sides():
        f.stud("nail","steel",(r*.76,y-.045,r*.64),(.7,0,1),.016,.012,n=4)
for s in (-1,1):
    sash(f,"red" if s<0 else "wine",[(.018,.39,.123),(.029*s,.31,.16),(.055*s,.21-s*.03,.173)],
         [.043,.047,.043],tip=.036)
    strap(f,"wine",(.151*s,.568),(-.085*s,.433),"coat",.037,.016,5)
belt(f,"red",y=.392,rx=.164,rz=.141,high=.062)
stripe(f,"light",[(-.123,.376),(0,.39),(.118,.411)],"belt",.008)
sash(f,"red",[(.03,.426,.13),(.055,.4,.16),(.074,.329,.178)],[.027,.04,.022],tip=.03)
cloak(f,"red","wine","wine","wine",[(.624,.121,-.087,-.034),(.49,.201,-.164,-.068),
       (.29,.242,-.224,-.106),(.124,.282,-.26,-.132)],folds=6,wave=.026,hem=False)
standing_collar(f,"leather","rim",low=.563,high=.674,wide=.112,deep=.102)
f.rings("neck","skin",[(.585,.09,.089),(.734,.084,.076,0,.025)],n=8,hide="ab")

def limb(s, elbow, hand, axis, out):
    shoulder = np.array([s*.178,.561,-.01])
    e,h = np.array(elbow),np.array(hand)
    d = h-e
    arm(f,"skin",[shoulder,shoulder*.45+e*.55,e,e+d*.44],[.082,.086,.069,.062],n=8)
    f.tube("bracer",["rim","leather","rim","leather","rim"],
           [e+d*t for t in (.06,.14,.44,.51,.74,.8)],[.083,.085,.076,.076,.065,.066],n=6)
    for t,r in ((.28,.075),(.62,.066)):
        normal = unit(np.cross(d,np.cross((s*.65,0,1),d)))
        f.stud("stud","steel",e+t*d+r*normal,normal,.022,.017,n=4)
    fist(f,"skin",h,axis,s,1.6,out)

hand = (-.233,.444,.207)
axis = (-.075,1,.12)
limb(-1,(-.269,.39,-.012),hand,axis,(0,0,1))
limb(1,(.279,.421,-.042),(.294,.31,.09),(0,.45,1),(.4,-1,0))
fur_mantle(f,"fur","tan",y=.603,wide=.259,deep=.165,first=29,counts=(13,10),drop=.103,back=.067,width=.068)
for x in (-.072,0,.072):
    y=.525+abs(x)*.32
    f.stud("tooth","bone",(x,y,.155),(-x*2,-1,.23),.022,.087-abs(x)*.42)
    f.gem("bead","rim",(x,y,.15),(1,0,0),.023,.05,n=5)

# Blade sections run from the thick spine to the sharpened edge.
def cheek(rows):
    def section(y,inside,edge,t):
        edge *= 1.32
        inside = inside*1.32 if inside<0 else inside
        bevel = edge + (inside-edge)*.28
        return [(x,y,z) for x,z in ((inside,t),(bevel,t*.63),(edge,0),(bevel,-t*.63),(inside,-t))]
    f.loft("bit",lambda b,i: "steel" if i in (1,2) else "iron",
           [section(*row) for row in rows])

with f.at(hand,aimed(axis,(.45,0,1))):
    pole(f,"wood","iron",-.347,.44,.023,bands=(.106,))
    f.rings("socket","iron",[(.177,.041,.04),(.401,.041,.04)],n=8,square=.55)
    f.stud("point","edge",(0,.423,0),(0,1,0),.033,.096)
    for y in (.217,.358):
        f.stud("pin","steel",(0,y,.038),(0,0,1),.023,.016,n=4)
    cheek([(.094,-.033,-.033,0),(.161,-.074,-.092,.012),(.208,-.037,-.124,.021),
           (.239,.029,-.135,.028),(.334,.04,-.132,.029),(.371,-.047,-.12,.021),
           (.424,-.064,-.095,.01),(.457,-.035,-.035,0)])

with f.at((0,.793,.047),turned(x=-12,y=7),.94):
    head(f,ears=False)
    hair_cap(f,"hair",hairline=.102,nape=-.09)
    with f.both_sides():
        f.gem("ear","skin",(.154,-.024,.024),(.18,1,0),.034,.108,n=6)
        f.gem("ear_fold","shade",(.16,-.021,.047),(.18,1,0),.015,.059,n=4)
        for k in range(3):
            lock(f,"lock" if k==1 else "hair",[(.072,.15-.039*k,.085),(.142,.106-.05*k,.02),
                 (.169,.05-.055*k,-.084)],[.03,.053,0],.62,out=(1,.6,0))
    for a in range(120,250,60):
        wisps(f,"lock" if a%60 else "hair",[(a,a,56,10,-23,.057,1.2)])
    lock(f,"lock",[(0,.17,-.04),(0,.154,.104),(.015,.081,.15)],[.066,.096,0],.4,out=(0,1,1))
    f.tube("tie","gold",[(0,.146,-.043),(0,.19,-.068)],[.065,.059],n=8)
    for k in range(5):
        x=(k-2)*.035
        lock(f,"hair" if k%2==0 else "lock",[(0,.18,-.064),(x*.65, .291-abs(x)*.6,-.106),
             (x-.05,.315-abs(x),-.188),(x*1.54-.068,.236-abs(x)*1.3,-.267+abs(x))],
             [.029,.054,.046,0],.8,out=(.3*k-.6,1,0))
    stripe(f,"red",[(.052,.097),(.07,.04),(.079,-.045),(.088,-.087,.009)],"head",.02,.005)
    stripe(f,"scar",[(-.036,.1),(-.064,.04),(-.079,-.043),(-.102,-.077)],"head",.004,.005)
    plain_face(f,"iris","brow",open=.021,slant=.24,y=-.009,thick=.026,frown=.022,round=.016)
    f.rings("nose",["shade","skin"],[(-.063,.028,.018,0,.148),(-.044,.039,.029,0,.15),
             (.013,.012,.013,0,.134)],n=5)
    beard(f,"hair","hair",((-.123,.126,.123,.038),(-.16,.118,.154,.028),(-.204,.061,.138,.051)))
    with f.both_sides():
        lock(f,"hair",[(.14,.009,.067),(.131,-.078,.084),(.092,-.175,.103)],
             [.012,.054,.023],.64,out=(1,0,.5))
        lock(f,"brow",[(0,-.073,.145),(.057,-.077,.146),(.101,-.136,.117)],
             [.013,.024,0],.72,out=(0,0,1))
        lock(f,"lock",[(.073,-.12,.134),(.076,-.157,.146),(.046,-.207,.137)],
             [.014,.03,0],.45,out=(0,0,1))
    f.plate("lip","skin",[(-.06,-.119),(-.05,-.079),(.05,-.079),(.06,-.119),(0,-.127)],
            (0,0,.128),(1,0,0),(0,1,0),.02)
    f.plate("frown","dark",[(-.041,-.11),(-.023,-.099),(.024,-.099),(.041,-.11)],
            (0,0,.146),(1,0,0),(0,1,0),.006)
    mouth_line(f,"dark",[(-.049,-.107),(-.018,-.099),(.023,-.099),(.05,-.108)],.005,.009)
f.run()
