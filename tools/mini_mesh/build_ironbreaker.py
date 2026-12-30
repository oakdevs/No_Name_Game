"""Foot soldier with an open sallet and a round shield."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f39967"), "lip": ("Skin", "#913b39"),
    "hair": ("Hair", "#472022"), "brow": ("Hair", "#482029"),
    "plate": ("Metal", "#9aacc6"), "shade": ("Metal", "#627492"),
    "steel": ("Metal", "#eef6ff"), "gold": ("Metal", "#ffc65b"),
    "brass": ("Metal", "#c38337"), "dark": ("Cloth", "#211d2e"),
    "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#b86623"),
    "boot": ("Cloth", "#454960"), "belt": ("Cloth", "#3d2532"),
    "cloth": ("Cloth", "#924728"), "deep": ("Cloth", "#683123"),
    "lining": ("Cloth", "#3c2125"), "wood": ("Cloth", "#875333"),
    "cape": ("Cloth","#523a42"), "fold": ("Cloth","#382936"), "ginger": ("Hair","#bb5126"), "ivory": ("Cloth","#fff1cb"), "bone": ("Cloth","#e6c795"),
    "light": ("Cloth", "#e67832"),
}
f = Figure("mini_ironbreaker", MATTE, PAINTS, max_height=1.1, source="tools/mini_mesh/build_ironbreaker.py")

# Advance the shield foot, turning the trailing toe out.
boots(f, "boot", "dark", x=.135)
greaves(f, "plate", "shade", "shade", x=.135)
legs(f, "boot", bottom=.205, top=.42, x=.135, radii=(.064,.078,.079))
for name, _, v, _ in f.parts:
    side = np.sign(v[:,0].mean())
    pivot = np.array([side*.135,0,0])
    v[:] = (v-pivot) @ turned(y=7 if side>0 else -23).T + pivot
    v[:,2] += side*.065*np.clip((.42-v[:,1])/.15,0,1)

f.rings("hips", "deep", [(.303,.184,.134),(.43,.124,.104)], n=12)
tassets(f,"plate","shade", y=.443, rx=.126, rz=.105, wide=.053, skip=(0,4))
tabard(f,"cloth","gold",.439,.211,wide=.06,z=(.12,.175))
cuirass(f,"plate","shade", rows=((.432,.126,.104),(.5,.133,.119),(.571,.177,.146),
                                 (.631,.166,.118),(.677,.082,.072)))
strap(f,"cloth",(0,.638),(0,.444),"chest",wide=.062)
belt(f,"belt",y=.445,rx=.143,rz=.136,high=.047)
f.gem("clasp","gold",(0,.444,.14),(0,1,0),.042,.072,n=4)
neck(f,"skin","boot")
cloak(f,"cape","fold","brass","lining",[
    (.684,.11,-.079,-.023),(.565,.178,-.163,-.064),(.38,.214,-.202,-.103),
    (.158,.283,-.305,-.175),(.138,.29,-.321,-.182)],folds=6,wave=.026)
# Lift the corners of the hem and blow the cloth to one side.
for p in f.parts[-1][2]:
    t = (.684-p[1])/.546
    p[1] += t*t*(.056*(p[0]/.27)**2+.032*np.sin(26*p[0]))
    p[0] += -.058*t*t
cowl(f,"cloth","deep",front=.601,near=.157,far=.194,neck=.721)
f.tube("brooch", "brass", [(0,.55,.136),(0,.55,.163)],[.041,.036], n=10)
star(f,"light","deep",(0,.55,.163),(0,0,1),2,.03,.017,.015)
for s in (-1,1):
    pauldron(f,"plate","gold",s,at=(.172,.613,0),size=1.18,lames=1)

plated_arm(f,"deep","plate","gold","lining",(.265,.478,-.012),(.21,.45,.169),1,grip=1.36,thick=1.13)
with f.at(*shield(f,disc(.174,.174,12),"cloth","steel","wood",(.235,.451,.205),(.63,.14,1),shade="cloth",border=.19)):
    f.tube("boss","brass",[(0,0,-.009),(0,0,.014),(0,0,.039)],[.076,.068,.041],n=10)
    star(f,"steel","plate",(0,0,.039),(0,0,1),2,.041,.025,.015)

with f.at((0,.837,.032),turned(x=-12,y=6)):
    head(f,ears=False)
    plain_face(f,"iris","brow",open=.025,wide=.035,round=.016,slant=.09,frown=.009,thick=.019)
    mouth_line(f,"lip",[(-.034,-.08),(-.014,-.09),(.012,-.091),(.035,-.077)],.005)
    beard(f,"light","ginger",rows=((-.06,.118,.108,.051),(-.115,.102,.14,.063),(-.163,.081,.155,.062),(-.225,.037,.14,.085)))
    f.loft("coif","hair",[skull_ring(y,w,.135,d,.016,True) for y,w,d in
                          [(-.123,.1,.089),(-.041,.14,.126),(.046,.141,.136),(.102,.116,.109)]])
    # The brim arches over the eyebrows and drops behind the ears.
    rings=[]
    for y,r,drop in [(.071,.175,.141),(.074,.192,.141),(.09,.19,.14),
                     (.15,.16,.078),(.19,.105,.029),(.211,.035,0)]:
        ring = level_ring(y,r,r,n=16,turn=0)
        for p in ring:
            p[1] -= drop*(1-p[2]/r)*.5
        rings.append(ring)
    f.loft("sallet",["brass","gold","plate","plate","steel"],rings)
    with f.both_sides():
        f.plate("cheek","plate",[(-.048,.043),(.054,.044),(.058,-.064),(-.026,-.113),(-.064,-.075)],
                (.134,-.013,.073),(.44,0,-1),(0,1,0),.032,.009,hide="")
        f.stud("hinge","gold",(.17,-.021,.053),(1,0,.35),.024,.016,n=8)
        lock(f,"hair",[(.054,.081,.131),(.101,.053,.137),(.122,-.032,.121)],[.027,.028,0])
    f.plate("brow","steel",[(0,.065),(.048,.003),(0,-.083),(-.048,.003)],
            (0,.084,.166),(1,0,0),(0,1,-.22),.032,.009,hide="")

    with f.both_sides():
        f.tube("socket","brass",[(.149,.05,0),(.196,.07,0)],[.07,.065],n=6)
        f.tube("horn",lambda b,j: "bone" if j in (3,4,5) else "ivory",
               [(.184,.065,0),(.231,.111,-.006),(.26,.177,-.024),(.274,.223,-.046),(.265,.277,-.057)],
               [.06,.049,.034,.018,0],n=6,hint=(0,0,1),hide="a")

hand = np.array([-.295,.45,.174])
axis = (-.012,1,.21)
plated_arm(f,"deep","plate","gold","lining",(-.273,.425,.008),hand,-1,axis=axis,grip=1.38,thick=1.15)
with f.at(hand,aimed(axis,(.29,0,1))):
    pole(f,"wood","brass",-.454,.421,.021,bands=(.302,))
    f.rings("socket",["gold","brass","gold"],[(.299,.042,.042),(.325,.049,.059),
              (.438,.049,.059),(.452,.034,.04)],n=8,square=.6)
    f.stud("pin","gold",(0,.382,.056),(0,0,1),.026,.012,n=8)
    with f.both_sides():
        with f.at((0,.382,0),turned(z=-90)):
            f.rings("hammer",["gold","shade","plate","steel"],[
                (.021,.068,.055),(.044,.069,.057),(.056,.06,.047),
                (.094,.068,.053),(.106,.057,.046)],n=8,square=.48,hide="a")
f.run()
