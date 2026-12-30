"""Eira in silver plate with a windswept white mane, fur and an ice staff."""
from kit import *

PAINTS = {
    "skin": ("Skin","#e8aa89"), "lip": ("Skin","#843e30"),
    "snow": ("Hair","#f7eef1"), "silver": ("Hair","#e3ddf0"), "shadow": ("Hair","#c1b3d5"),
    "dark": ("Cloth","#191628"), "white": ("Cloth","#ffffff"), "iris": ("Cloth","#56bdff"),
    "blue": ("Cloth","#214998"), "fold": ("Cloth","#183676"), "navy": ("Cloth","#242845"),
    "belt": ("Cloth","#684238"), "fur": ("Cloth","#f4dfd4"), "taupe": ("Cloth","#decccf"),
    "plate": ("Metal","#c1c2da"), "steel": ("Metal","#8588a6"), "gold": ("Metal","#f8b94f"),
    "rim": ("Metal","#fff0b2"), "ice": ("Ice","#67ccff"), "deep": ("Ice","#2677cb"),
    "light": ("Ice","#c5fcff")
}
f = Figure("mini_eira",{**MATTE,"Ice":(None,.1,.23,0)},PAINTS,max_height=1.10,
           source="tools/mini_mesh/build_eira.py")

for s in (-1,1):
    x,z = .114*s,.042*s
    with f.at((x,0,z),turned(y=s*14)):
        f.rings("sabatons",["steel","plate","steel","gold","plate","gold"],[
            (0,.071,.101,0,.028),(.022,.071,.101,0,.028),(.066,.067,.091,0,.023),
            (.092,.057,.059),(.108,.059,.06),(.216,.073,.076),(.235,.07,.071)],n=7,square=.78)
        f.plate("knee","gold",[(0,.069),(.064,0),(0,-.069),(-.064,0)],
                (0,.239,.042),(1,0,0),(0,1,-.09),.034,hide="")
        star(f,"plate","steel",(0,.239,.076),(0,.1,1),2,.054,.052,.036)
    f.rings("leg","navy",[(.21,.064,.066,x,z),(.284,.08,.084,x,z),(.413,.076,.08,x*.59,0)],n=7,hide="ab")

drape(f,"hip plates",["gold","plate","steel"],[
    (.346,.313,.344,.178,.148,.139),(.364,.33,.363,.173,.14,.132),
    (.402,.39,.39,.151,.129,.117),(.451,.451,.451,.124,.099,.097)],hide="b")
cuirass(f,"plate","steel","gold")
with f.both_sides():
    stripe(f,"gold",[(0,.518),(.058,.56),(.11,.588)],"chest",.011,.009)
    f.stud("rivet","gold",(.106,.391,.095),(.5,.2,1),.016,.016)
tabard(f,"blue","gold",.445,.183,.053,z=(.105,.174),mark="gold")
belt(f,"belt","gold",rx=.136,rz=.113,high=.046)
cloak(f,"blue","fold","gold","navy",[
    (.66,.122,-.079,-.03),(.48,.193,-.164,-.092),(.15,.293,-.26,-.119),
    (.127,.3,-.266,-.12)],edge=.074,folds=6,wave=.022)
neck(f,"steel")
standing_collar(f,"steel","gold",low=.618,high=.748,wide=.092,deep=.096)
f.box("seam","gold",(0,.676,.101),(.007,.047,.006))
for s in (-1,1):
    pauldron(f,"plate","gold",s,at=(.158,.609,0),size=.92,lames=1,axis=(.51,-.86,.05))
fur_mantle(f,"fur","taupe",y=.665,wide=.231,deep=.159,counts=(11,),width=.066,drop=.065)
with f.both_sides():
    for i,(x,y,z) in enumerate(((.061,.526,.148),(.133,.553,.13),(.228,.591,.107),(.276,.635,.033))):
        lock(f,["taupe","fur","fur"],[(.108,.68,.021),(.153,.7,.071),
             (.112+i*.043,.626+i*.009,.139-i*.019),(x,y,z)],
             [.03,.057,.06,0],.69,out=(.4,.3,1),name="ruff")
# Expose the gorget in the gap between the front tufts.
for name, paints, verts, faces in f.parts:
    if name == "fur_shell":
        for i, face_indices in enumerate(faces):
            x,y,z = verts[face_indices].mean(axis=0)
            if z > .06 and abs(x) < .078:
                paints[i] = "steel"
grip = (-.305,.529,.165)
axis = (-.082,1,.04)
plated_arm(f,"navy","plate","gold","navy",(-.232,.475,.01),grip,-1,axis=axis)
with f.at(grip,aimed(axis)):
    pole(f,"navy","gold",-.505,.343,.018,bands=(-.116,.245))
    f.rings("socket",["steel","gold"],[(.292,.026,.026),(.355,.054,.047),(.372,.053,.044)],n=6)
    crystal(f,"light","ice","deep",(0,.36,0),high=.2,wide=.074)
    with f.both_sides():
        lock(f,"plate",[(.024,.326,0),(.062,.383,0),(.075,.45,0)],[.02,.022,0],.85,out=(0,0,1))
plated_arm(f,"navy","plate","gold","navy",(.223,.461,-.01),(.221,.421,.139))
with f.at(*shield(f,disc(.138,.159,8),"blue","plate","steel",(.231,.435,.173),(.51,.14,1),shade="fold")):
    star(f,"light","ice",(0,0,0),(0,0,1),6,.106,.04,.032,short=1)
    f.stud("boss","deep",(0,0,.026),(0,0,1),.033,.024)

with in_head(f,lift=-12,side=-6):
    head(f)
    face(f,"iris","shadow",mouth="line",slant=.26,frown=.016,open=.8)
    with f.both_sides():
        f.decal("white brow","snow",[(.02,.009),(.09,.046),(.081,.052),(.023,.023)],"head",.008)
    mouth_line(f,"lip",[(-.032,-.093),(-.014,-.089),(.014,-.089),(.032,-.093)])
    hair_cap(f,"shadow",grow=.01,puff=.003,hairline=.113,top=.17,crown="silver")
    # Sweep the longer layers towards her right shoulder.
    waves(f,["silver","snow","silver","shadow"],[
        ((-.115,.087,-.03),(-.343,-.216,-.106),.079),
        ((-.105,.076,-.11),(-.25,-.389,-.212),.082),
        ((-.047,.115,-.132),(-.112,-.47,-.276),.09),
        ((.031,.098,-.137),(-.045,-.368,-.253),.088),
        ((.111,.078,-.092),(.082,-.296,-.212),.087),
        ((.135,.063,-.013),(.167,-.239,-.141),.066)],swing=.033,n=4)
    strands(f,["snow","silver","snow"],[
        (56,88,-17,.069,.08),(97,134,-22,.068,.12),(134,192,-12,.076,.17),
        (184,226,-23,.074,.2),(242,258,-26,.085,.28),(-57,-90,-12,.068,.23)
    ],size=(.197,.194,.191))
    for s in (-1,1):
        lock(f,"snow",[(.013,.086,.161),(.066*s,.146,.144),(.14*s,.12,.125),(.211*s,.065,.059)],
            [.008,.042,.039,0],out=(0,.44,1))
        lock(f,"silver",[(.116*s,.109,.093),(.149*s,.044,.12),(.189*s,-.008,.098),(.166*s,-.113,.093)],
            [.026,.034,.026,0],out=(.5*s,0,1))
    lock(f,"snow",[(.036,.159,.078),(-.041,.19,.066),(-.151,.164,.097),(-.243,.143,.037),(-.277,.181,0)],
         [.027,.05,.052,.025,0],out=(0,.4,1))
    lock(f,"silver",[(.02,.1,.139),(-.037,.169,.136),(-.135,.115,.146),(-.194,.035,.116),(-.267,.026,.078),(-.295,.072,.045)],
         [.014,.044,.046,.034,.016,0],out=(0,.42,1))
    lock(f,"snow",[(.02,.135,.094),(-.05,.19,.094),(-.167,.178,.077),(-.245,.123,.069),(-.302,.134,.036)],
         [.02,.042,.042,.019,0],out=(0,.4,1))
    lock(f,"snow",[(-.112,.075,.023),(-.2,-.04,.052),(-.303,-.071,.017),(-.349,-.134,-.014),(-.329,-.196,-.041)],
         [.04,.053,.044,.019,0],out=(0,0,1))
    lock(f,"silver",[(.017,.181,.022),(.046,.193,.099),(.008,.103,.153)],
         [.046,.044,0],out=(0,.61,1))
    pin = np.array([-.138,.093,.163])
    star(f,"gold","gold",pin,(-.42,.2,1),6,.064,.03,.016,short=1)
    star(f,"ice","deep",pin+(0,0,.008),(-.42,.2,1),6,.053,.022,.018,short=1)
    f.stud("pin","light",pin+(0,0,.021),(0,0,1),.015,.012)
f.run()
