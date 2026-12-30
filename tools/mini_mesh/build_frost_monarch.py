"""Ice-crowned swordsman with a star on the breastplate."""
from kit import *

paints={
    "bone":("Skin","#b9daf4"), "jaw":("Skin","#87a9d3"), "socket":("Skin","#334972"),
    "dark":("Cloth","#111a33"), "midnight":("Cloth","#18294d"), "fold":("Cloth","#243968"),
    "blue":("Cloth","#365589"), "sky":("Cloth","#77bde4"),
    "armor":("Metal","#304975"), "shade":("Metal","#1b2e51"), "rim":("Metal","#8dc6ee"),
    "silver":("Metal","#e0f7ff"), "ice":("Ice","#70eaff"), "light":("Ice","#daffff")
}
f=Figure("mini_frost_monarch",{**MATTE,"Ice":(None,.08,.25,.32)},paints,1.1,
         "tools/mini_mesh/build_frost_monarch.py")

# The brow, upper jaw and chin frame a narrow smile.
def skull():
    rows=[(-.135,.065,.117,.046),(-.108,.097,.141,.067),(-.076,.111,.143,.091),
          (-.042,.149,.146,.124),(.021,.163,.144,.15),(.077,.159,.131,.148),
          (.122,.116,.097,.116),(.142,.062,.058,.06)]
    f.loft("head","bone",[skull_ring(*r) for r in rows])
    with f.both_sides():
        outline=[(.011,-.004),(.026,-.049),(.069,-.052),(.103,-.032),(.12,.01),(.084,.018)]
        f.decal("socket","socket",outline,"head",.007)
        f.decal("hollow","dark",[(.015,-.004),(.033,-.04),(.071,-.046),(.106,.002),(.096,.014)],"head",.01)
        f.decal("eye","ice",[(.025,-.005),(.04,-.036),(.067,-.039),(.087,.001)],"head",.014)
        f.decal("light","light",oval(.056,-.021,.006,.012,6),"head",.017)
        lock(f,"shade",[(.005,.006,.152),(.04,.026,.155),(.089,.027,.149),(.136,.025,.089)],
             [.002,.015,.015,0],.45,(0,0,1),name="brow")
        f.gem("cheek","jaw",(.103,-.061,.109),(1,.45,-.67),.019,.092,5)
        f.decal("nose","socket",[(0,-.037),(.018,-.067),(.009,-.067),(0,-.062)],"head")
    f.rings("chin","jaw",[(-.149,.052,.038,0,.073),(-.127,.083,.058,0,.081),
                        (-.105,.09,.052,0,.071)],8,square=.74)
    f.emblem("smile","dark",[(-.069,-.062),(-.046,-.107),(0,-.115),(.046,-.107),
              (.069,-.062),(.041,-.085),(0,-.091),(-.041,-.085)],"head",.008)
    for i in range(-2,3):
        x,y=i*.02,-.097+i*i*.0035
        f.decal("tooth","silver",[(x-.008,y+.012),(x-.007,y-.006),
                (x+.007,y-.006),(x+.008,y+.012)],"head",.012)

def crown():
    # Graduated crystals set between two metal lips, tallest above the brow.
    f.rings("cap",["shade","armor","blue"],[(.085,.177,.165),(.118,.15,.142),(.145,.11,.101),(.163,.044,.041)],14,hide="a")
    star(f,"sky","rim",(0,.149,0),(0,1,0),8,.082,.034,.032,up=(0,0,1))
    for i in range(14):
        with f.at(turn=turned(y=i*360/14)):
            h=[.175,.132,.111,.087,.089,.084,.098,.118][min(i,14-i)]
            crystal(f,"silver","rim","sky",(0,.086,.142),(.0,1,.16+i%3*.13),h,.033,6,.235)
    f.rings("circlet",["shade","rim","armor","silver"],[
        (.046,.164,.155),(.055,.191,.18),(.065,.19,.179),(.091,.19,.179),(.101,.183,.172)],16,hide="ab")
    star(f,"rim","silver",(0,.071,.177),(0,.04,1),2,.057,.044,.019)
    star(f,"ice","blue",(0,.071,.19),(0,.04,1),2,.041,.031,.016)

with f.at((0,.806,.025),turned(-13,5,3)):
    skull()
    crown()
neck(f,"jaw","shade")
with f.at(turn=turned(y=10)):
    boots(f,"armor","dark","blue",x=.117)
    legs(f,"midnight",x=.116)
    greaves(f,"armor","shade","rim",wide=.068,knee=.244,top=.24,gem="sky")
cuirass(f,"armor","shade")
drape(f,"skirt",["rim","fold","midnight"],[(.276,.345,.289,.198,.168,.143),
      (.291,.36,.304,.196,.165,.14),(.38,.393,.38,.162,.133,.119),
      (.438,.438,.438,.12,.097,.094)],14)
tabard(f,"blue","rim",.427,.212,.054,1.32,.05,(.106,.172))
belt(f,"dark",y=.431,rx=.144,rz=.12,high=.053)
f.gem("buckle","rim",(0,.432,.12),(1,0,0),.027,.086,8)
with f.both_sides():
    stripe(f,"rim",[(.073,.456),(.082,.50),(.092,.575),(.085,.62)],"chest",.005,.005)
f.tube("roundel","rim",[(0,.526,.096),(0,.526,.125)],[.061,.061],14)
f.stud("field","midnight",(0,.526,.125),(0,0,1),.051,.01,14)
star(f,"light","ice",(0,.526,.134),(0,0,1),4,.047,.018,.012)
cloak(f,"fold","midnight","blue","dark",[(.657,.14,-.108,-.03),(.525,.211,-.172,-.068),
      (.323,.258,-.236,-.109),(.136,.304,-.282,-.14),(.114,.309,-.286,-.143)],folds=6,wave=.018)
cowl(f,"blue","fold",front=.605,side=.642,back=.492,wide=.206,near=.151,far=.201,trim="rim")
for s,elbow,hand in [(-1,(-.221,.458,-.016),(-.267,.36,.123)),(1,(.226,.47,-.014),(.288,.504,.157))]:
    axis=(.164,1,.32) if s==1 else (-.18,1,-.24)
    plated_arm(f,"midnight","armor","rim","dark",elbow,hand,s,axis=axis,grip=1.25)
    pauldron(f,"armor","rim",s,at=(.151,.583,0),size=.91,lames=0)
    if s==1:
        with f.at(hand,aimed(axis,(.66,0,1))):
            sword(f,"silver","rim","dark",.49,.043,.017,.141,.105,"rim")
            star(f,"ice","blue",(0,.083,.019),(0,0,1),2,.044,.028,.016)
f.run()
