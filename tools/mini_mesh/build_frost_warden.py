"""Frost Warden with a winged ice lance and a windblown mantle."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#ffcfbf"), "lip": ("Skin", "#a5445c"), "rose": ("Skin", "#f49e9b"),
    "snow": ("Hair", "#f6f9ff"), "silver": ("Hair", "#cfdef6"), "shadow": ("Hair", "#97acd1"),
    "brow": ("Hair", "#50587c"), "dark": ("Cloth", "#151930"), "white": ("Cloth", "#ffffff"),
    "iris": ("Cloth", "#16a6e9"), "blue": ("Cloth", "#3978bf"), "azure": ("Cloth", "#5498de"),
    "navy": ("Cloth", "#20375d"), "boot": ("Cloth", "#385889"), "lining": ("Cloth", "#255292"),
    "steel": ("Metal", "#bbcfea"), "rim": ("Metal", "#edf7ff"), "slate": ("Metal", "#809bc2"),
    "ice": ("Ice", "#65cdfa"), "glint": ("Ice", "#d7fcff"),
}
f = Figure("mini_frost_warden", {**MATTE, "Ice": (None, .12, .24, .18)}, PAINTS,
           max_height=1.10, source="tools/mini_mesh/build_frost_warden.py")

boots(f, "boot", "navy", x=.111, wide=.073)
legs(f, "navy", bottom=.215, x=.11, radii=(.060,.071,.075))
greaves(f, "steel", "slate", "rim", x=.11, wide=.066)
f.rings("coat", "lining", [(.296,.169,.134),(.45,.114,.096)], hide="b")
tassets(f, "steel", "rim", y=.438, skip=(0,4), long=.10)
tabard(f, "blue", "silver", .423, .215, wide=.063)
cuirass(f, "blue", "lining")
with f.both_sides():
    stripe(f, "steel", [(.075,.46),(.082,.50),(.091,.575),(.092,.631)], "chest", .017)
belt(f, "navy", rx=.13, rz=.112, high=.052)
f.stud("clasp", "rim", (0,.446,.114), (0,0,1), .036,.016,8)
star(f,"ice","glint",(0,.446,.13),(0,0,1),2,.024,.014,.009)
f.stud("roundel","navy",(0,.554,.114),(0,0,1),.054,.014,12)
with f.at((0,.554,.126), turned(z=64)):
    crescent(f,"rim",.046,thick=.012)
neck(f,"navy",high=.765)
cloak(f, "blue","lining","azure","lining", [
    (.664,.115,-.086,-.018),(.54,.178,-.158,-.058),
    (.35,.232,-.205,-.098),(.176,.286,-.30,-.142),(.151,.294,-.32,-.15)
], folds=6, wave=.031)
# Wind takes the bottom of the cloak to the free-hand side.
v = f.parts[-1][2]
swing = np.clip((.55-v[:,1])/.4,0,1)
v[:,1] += swing * (.32*v[:,0]**2 - .12*v[:,0])
v[:,1] += .018*swing**2*np.cos(10*np.pi*v[:,0])
v[:,0] -= .084*swing**2
for side in (-1,1):
    pauldron(f,"steel","rim",side,at=(.14,.605,0),size=.84,lames=0)
cowl(f,"silver","shadow",front=.615,side=.631,neck=.7,wide=.168,near=.132,far=.19)
plated_arm(f,"blue","steel","rim","navy",(-.226,.48,-.01),(-.263,.368,.083),-1,
           axis=(0,.5,1),out=(-.2,-1,.3),grip=1.21)
hand = (.284,.551,.168)
axis = (.153,1,-.03)
plated_arm(f,"blue","steel","rim","navy",(.238,.463,.018),hand,axis=axis,grip=1.23)
with f.at(hand,aimed(axis,(.32,0,1))):
    pole(f,"boot","steel",-.543,.29,.018,bands=(.242,))
    f.rings("socket",["rim","slate"],[(.261,.026,.026),(.29,.039,.033),(.321,.029,.025)],n=6)
    spear_head(f,"glint","ice",.295,.253,.063,.033,.21)
    with f.both_sides():
        crystal(f,"glint","ice","steel",(.013,.305,0),(.9,-.38,0),.085,.022,4)
    star(f,"ice","glint",(0,.29,.032),(0,0,1),4,.029,.01,.012)

with f.at((0,.864,.024),turned(-11,-5),1.01):
    head(f, ears=False)
    face(f,"iris","brow",open=1.16,slant=.13,size=1.19)
    with f.both_sides():
        f.decal("blush","rose",oval(.068,-.055,.012,.006),"head",.004)
    hair_cap(f,"silver",grow=.012,puff=.004,hairline=.101,top=.171)
    strands(f,["silver","snow","silver"],[
        (-68,-78,-44,.064),(-35,-59,-26,.055),(-54,-27,3,.052),
        (-48,14,4,.066),(-30,42,14,.054),(46,65,-30,.06),(65,80,-44,.057),
        *[(a,a+6,-60,.073) for a in range(96,270,26)]],size=(.182,.208,.181))
    with f.both_sides():
        lock(f,"snow",[(.109,.112,.095),(.15,.012,.096),(.17,-.124,.098),(.19,-.216,.132)],
             [.032,.055,.047,0],.55,out=(.55,0,1))
    for i, angle in enumerate(range(105,270,25)):
        s,c = np.sin(np.radians(angle)),np.cos(np.radians(angle))
        lock(f, "silver" if i%2 else "snow", [
            (s*.105,.134,c*.108),(s*.145,.028,c*.14),
            (s*.148,-.086,c*.148),(s*.136,-.182+.022*(i%2),c*.144)
        ], [.028,.054,.051,0],.46,out=(s,0,c))
    star(f,"glint","ice",(-.126,.07,.15),(-.6,.35,1),6,.046,.015,.019,short=1)
f.run()
