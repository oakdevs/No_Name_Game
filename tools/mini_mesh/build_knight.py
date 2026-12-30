"""Foot soldier with an open sallet and a round shield."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#ffbf99"), "lip": ("Skin", "#913b39"),
    "hair": ("Hair", "#613131"), "brow": ("Hair", "#482029"),
    "plate": ("Metal", "#bccbe1"), "shade": ("Metal", "#8495b1"),
    "steel": ("Metal", "#eef6ff"), "gold": ("Metal", "#ffc65b"),
    "brass": ("Metal", "#c38337"), "dark": ("Cloth", "#211d2e"),
    "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#b86623"),
    "boot": ("Cloth", "#454960"), "belt": ("Cloth", "#3d2532"),
    "cloth": ("Cloth", "#d32938"), "deep": ("Cloth", "#941f36"),
    "lining": ("Cloth", "#531c34"), "wood": ("Cloth", "#875333"),
    "light": ("Cloth", "#ff5c39"),
}
f = Figure("mini_knight", MATTE, PAINTS, max_height=1.1, source="tools/mini_mesh/build_knight.py")

# Advance the shield foot, turning the trailing toe out.
boots(f, "boot", "dark", x=.12)
greaves(f, "plate", "shade", "shade", x=.12)
legs(f, "boot", bottom=.205, top=.42, x=.12, radii=(.064,.078,.079))
for name, _, v, _ in f.parts:
    side = np.sign(v[:,0].mean())
    pivot = np.array([side*.12,0,0])
    v[:] = (v-pivot) @ turned(y=7 if side>0 else -23).T + pivot
    v[:,2] += side*.049*np.clip((.42-v[:,1])/.15,0,1)

f.rings("hips", "deep", [(.303,.184,.134),(.43,.124,.104)], n=12)
tassets(f,"plate","shade", y=.443, rx=.126, rz=.105, wide=.053, skip=(0,4))
tabard(f,"cloth","gold",.439,.211,wide=.06,z=(.12,.175))
cuirass(f,"plate","shade", rows=((.432,.126,.104),(.5,.133,.119),(.571,.163,.141),
                                 (.631,.15,.114),(.677,.082,.072)))
strap(f,"cloth",(0,.638),(0,.444),"chest",wide=.062)
belt(f,"belt",y=.445,rx=.143,rz=.136,high=.047)
f.gem("clasp","gold",(0,.444,.14),(1,0,0),.027,.093,n=8)
neck(f,"skin","boot")
cloak(f,"cloth","deep","gold","lining",[
    (.684,.11,-.079,-.023),(.565,.178,-.163,-.064),(.38,.214,-.202,-.103),
    (.158,.265,-.305,-.175),(.138,.27,-.321,-.182)],folds=6,wave=.026)
# Lift the corners of the hem and blow the cloth to one side.
for p in f.parts[-1][2]:
    t = (.684-p[1])/.546
    p[1] += t*t*(.056*(p[0]/.27)**2+.032*np.sin(26*p[0]))
    p[0] += .073*t*t
cowl(f,"cloth","deep",front=.601,near=.157,far=.194,neck=.721)
f.tube("brooch", "gold", [(0,.57,.136),(0,.57,.163)],[.047,.042], n=10)
star(f,"light","deep",(0,.57,.163),(0,0,1),2,.035,.021,.015)
for s in (-1,1):
    pauldron(f,"plate","gold",s,at=(.159,.623,0),size=1.04,lames=1)

plated_arm(f,"deep","plate","gold","lining",(.245,.49,-.01),(.21,.42,.153),1,grip=1.29)
with f.at(*shield(f,disc(.164,.164,16),"cloth","steel","wood",(.231,.422,.186),(.55,.12,1),shade="cloth",border=.19)):
    f.tube("boss","gold",[(0,0,-.009),(0,0,.014),(0,0,.039)],[.076,.068,.041],n=10)
    star(f,"steel","plate",(0,0,.039),(0,0,1),2,.041,.025,.015)

with f.at((0,.851,.022),turned(x=-11,y=-7)):
    head(f,ears=False)
    plain_face(f,"iris","brow",open=.029,wide=.034,round=.018,slant=.15,frown=.007)
    mouth_line(f,"lip",[(-.034,-.08),(-.014,-.09),(.012,-.091),(.035,-.077)],.005)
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
    star(f,"light","deep",(0,.091,.199),(0,.22,1),2,.028,.019,.015)

hand = np.array([-.303,.505,.182])
axis = (-.154,1,.04)
plated_arm(f,"deep","plate","gold","lining",(-.252,.473,-.02),hand,-1,axis=axis,grip=1.3)
with f.at(hand,aimed(axis)):
    pole(f,"wood","gold",-.507,.438,.016,bands=(.337,.421))
    spear_head(f,"steel","shade",.427,.164,.041,.02)
    for i in range(2):
        f.loft("streamer",["cloth","light","cloth"],[
            [(x,h,z),(x,h-w,z),(x,h-w,z-.012),(x,h,z-.012)]
            for x,h,z,w in [(0,.418-i*.028,0,.046),(.068-i*.019,.456-i*.048,-.028,.061),
                            (.138-i*.024,.432-i*.068,-.019,.056),(.173-i*.078,.389-i*.082,.009,0)]])
f.run()
