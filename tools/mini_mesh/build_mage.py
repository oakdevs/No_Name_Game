"""Violet mage with an orrery staff."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#ffcca6"), "lip": ("Skin", "#993d46"), "rose": ("Skin", "#ed917e"),
    "dark": ("Cloth", "#211932"), "white": ("Cloth", "#fffdf4"), "iris": ("Cloth", "#9066ed"),
    "hair": ("Hair", "#7660ae"), "light": ("Hair", "#a891d7"), "brow": ("Hair", "#413368"),
    "cloth": ("Cloth", "#494193"), "shade": ("Cloth", "#302961"), "bright": ("Cloth", "#655bc0"),
    "belt": ("Cloth", "#211d40"), "boot": ("Cloth", "#403979"), "wood": ("Cloth", "#524b85"),
    "gold": ("Metal", "#f6c559"), "sun": ("Metal", "#ffdf81"), "violet": ("Moon", "#7753ed"), "lilac": ("Moon", "#ab87ff"),
}
f = Figure("mini_mage", {**MATTE, "Moon": ("#9361ff", .08, .24, .22)}, PAINTS, max_height=1.10, source="tools/mini_mesh/build_mage.py")

# Staggered stance and turned out toes
for s in (-1, 1):
    with f.at((s*.115, 0, s*.044), turned(y=s*16)):
        f.rings("shoe", ["belt","boot","boot"], [(0,.079,.107,0,.028),(.026,.080,.107,0,.028),
            (.069,.074,.096,0,.025),(.105,.064,.068)], n=8, square=.75, hide="b")
    f.rings("legging", ["bright","gold","cloth","bright","shade"], [
        (.076,.053,.055,s*.115,s*.044),(.184,.066,.068,s*.114,s*.036),
        (.198,.068,.070,s*.114,s*.036),(.244,.068,.071,s*.112,s*.032+.012),
        (.30,.074,.076,s*.096,s*.018),(.398,.076,.076,s*.069,0)], n=8, hide="ab")
    f.gem("knee","gold",(s*.112,.238,.083+s*.032),(0,.16,1),.046,.057,n=8,waist=.68)
    f.stud("knee_inset","bright",(s*.112,.239,.092+s*.032),(0,.16,1),.029,.015,n=8)
f.rings("coat", ["gold","cloth","cloth","cloth","cloth","shade"], [
    (.302,.185,.141),(.319,.181,.138),(.44,.119,.097),(.50,.116,.099),
    (.57,.14,.114),(.625,.135,.095),(.682,.075,.066)],n=12,hide="b")
tabard(f,"cloth","gold",.436,.242,.058,z=(.098,.155),rim=.009)
belt(f,"belt",y=.442,rx=.133,rz=.111,high=.049)
f.stud("buckle","gold",(0,.45,.126),(0,0,1),.033,.016,n=10)
with f.both_sides():
    stripe(f,"gold",[(.068,.466),(.07,.50),(.078,.57),(.086,.625)],"coat",wide=.006)
cloak(f,"cloth","shade","bright","shade",[(.665,.114,-.077,-.015),(.54,.184,-.142,-.056),
    (.36,.222,-.19,-.09),(.178,.277,-.255,-.128),(.151,.283,-.264,-.134)],wave=.019)
neck(f,"shade",high=.758)
cowl(f,"cloth","shade",front=.626,side=.623,back=.51,wide=.198,near=.15,neck=.723,trim="bright")
f.stud("seal","gold",(0,.56,.109),(0,.1,1),.045,.012,n=10)
f.stud("field","shade",(0,.56,.117),(0,.1,1),.036,.009,n=10)
star(f,"gold","gold",(0,.56,.125),(0,.1,1),4,.030,.009,.007)

def sleeve(s, elbow, hand, axis):
    e, h = np.array(elbow), np.array(hand)
    arm(f, ["cloth","bright","bright","shade","bright","gold","belt"],
        [(s*.111,.607,0),(s*.167,.569,.006),e]+[e+(h-e)*t for t in (.20,.29,.63,.74,.94)],
        [.066,.073,.062,.065,.063,.051,.052,.038],n=8)
    fist(f,"belt",h,axis,s,1.2)

hand = (.303,.565,.183)
axis = (.009,1,.02)
sleeve(1,(.205,.452,.039),hand,axis)
with f.at(hand, aimed(axis)):
    pole(f,"wood","gold",-.533,.331,.018,bands=(-.32,-.12,.1,.288))
    f.rings("socket", ["gold","shade","gold"], [(.298,.023,.023),(.322,.037,.037),
        (.333,.035,.035),(.359,.048,.048)],n=8)
    with f.at((0,.408,0),turned(z=-14)):
        f.rings("orb",["violet","violet","lilac","lilac"],[(y,r,r) for y,r in [(-.072,.021),(-.046,.056),(0,.073),(.046,.056),(.072,.021)]],n=10)
        for angle in range(0,360,120):
            with f.at(turn=turned(z=angle)):
                f.tube("orbit",["shade","sun","gold"],[(-.082,.025,0),(-.024,.071,0),(.055,.084,0),(.102,.026,0)],
                       [.016,.020,.024,0],hint=(0,0,1))
        f.stud("glow","white",(-.023,.024,.061),(-.25,.35,1),.022,.012,n=7)
sleeve(-1,(-.21,.45,.018),(-.269,.363,.147),(.4,1,-.14))

with in_head(f,lift=-13,side=-6):
    head(f,ears=False)
    face(f,"iris","brow",slant=.08,frown=-.003,size=1.13,x=.048)
    with f.both_sides():
        f.decal("cheek","rose",oval(.057,-.061,.012,.009),"head")
    hair_cap(f,"brow",grow=.006,hairline=.089,top=.155)
    wisps(f,["hair","light"],[(-26,9,42,26,4,.053,1.01),(6,37,43,26,6,.046,1.04),
        (32,45,38,16,-11,.041,1.02),(-42,-49,37,10,-27,.04,1.08)])
    hood(f,"cloth","shade","gold","shade",top=.213,wide=.193,near=.157,open_top=.122,peak=.024)
    f.gem("pin","gold",(0,.193,.139),(0,.5,1),.021,.048,n=8,waist=.6)
f.run()
