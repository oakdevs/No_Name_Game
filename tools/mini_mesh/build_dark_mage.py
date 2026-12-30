"""Violet conjurer. The outer coat opens over a pleated cassock."""
from kit import *

paints = {
    "skin":("Skin","#211729"), "shadow":("Skin","#100d19"), "facet":("Skin","#513651"),
    "lip":("Skin","#8d637e"), "bone":("Skin","#ecd3cc"), "joint":("Skin","#a48291"),
    "white":("Hair","#fff1df"), "silver":("Hair","#d1b3c3"), "iris":("Hair","#ce73ff"),
    "dark":("Cloth","#130e20"), "fold":("Cloth","#2e193f"), "plum":("Cloth","#582669"),
    "purple":("Cloth","#803c8b"), "hem":("Cloth","#bc65be"), "black":("Cloth","#211730"),
    "night":("Cloth","#32244c"), "briar":("Cloth","#49314a"),
    "metal":("Metal","#c2a3bc"), "steel":("Metal","#796484"),
    "fire":("Magic","#da59fa"), "hot":("Magic","#ffd3fe")
}
f=Figure("mini_dark_mage",{**MATTE,"Magic":(None,0,.3,.38)},paints,1.10,
         "tools/mini_mesh/build_dark_mage.py")

feet(f,"night","dark",z=.065,wide=.068,long=.096)
f.rings("cassock",lambda b,i:"purple" if b==0 else ("night" if i%2 else "black"),[
    (.062,.227,.186,0,-.018),(.083,.224,.182,0,-.017),(.231,.174,.144,0,-.01),
    (.432,.114,.095),(.578,.136,.119),(.65,.105,.09)],16,fold=[.052,.052,.04,0,0,0])
# A pair of cutaway fronts, swept down behind the legs.
def skirt(y,w,d,angle,drop):
    ring=[]
    for a in np.linspace(angle,360-angle,17):
        s,c=np.sin(np.radians(a)),np.cos(np.radians(a))
        ring.append(np.array([s*w,y-drop*(1-c)*.5,c*d-.018*(1-c)]))
    return ring+[p*(.94,1,.94) for p in ring[::-1]]

f.loft("coat",lambda b,i:"fold" if i>=16 else "hem" if b==0 or i in (0,15) else
       ("plum" if i%3 else "purple"),[skirt(*row) for row in [
       (.224,.247,.202,34,.122),(.247,.24,.195,33,.122),
       (.334,.186,.153,23,.068),(.447,.122,.109,15,0)]], "b")
tabard(f,"fold","metal",.435,.119,.047,1.39,.061,(.104,.159),.009,"fire")
belt(f,"dark","steel",.448,.139,.118,.056)
star(f,"fire","purple",(0,.448,.135),(0,0,1),2,.023,.014,.009)
cloak(f,"plum","fold","purple","black",[(.655,.125,-.097,-.031),(.538,.206,-.155,-.06),
      (.326,.274,-.217,-.114),(.112,.313,-.291,-.165),(.085,.32,-.299,-.17)],folds=6,wave=.02)
for y,w in [(.47,.066),(.514,.078),(.558,.09)]:
    with f.both_sides():
        stripe(f,"metal",[(0,y),(w*.55,y+.026),(w,y+.053)],"cassock",.006,.008)
drape(f,"mantle",["hem","plum","purple","fold","plum"],[
    (.577,.503,.397,.258,.161,.219),(.593,.525,.419,.256,.156,.216),
    (.626,.583,.497,.228,.144,.19),(.639,.607,.52,.224,.153,.195),
    (.64,.63,.555,.196,.138,.167),(.697,.696,.689,.116,.091,.096)],16)
neck(f,"skin","dark")
f.tube("clasp","steel",[(0,.572,.098),(0,.572,.157)],[.038,.05],4,turn=0)
star(f,"metal","steel",(0,.572,.155),(0,.2,1),2,.066,.073,.026)
star(f,"purple","fold",(0,.572,.165),(0,.2,1),2,.05,.055,.02)
f.stud("jewel","fire",(0,.577,.183),(0,.2,1),.026,.014,8)

grip=(-.278,.514,.134)
for side,wrist in [(-1,(-.261,.513,.099)),(1,(.246,.52,.147))]:
    elbow=(side*.202,.447,.008)
    arm(f,"fold",[(side*.117,.6,0),elbow,wrist],[.068,.074,.044],hide="a")
    bell_sleeve(f,"plum","hem",elbow,wrist,.074,.091,.134,"dark")
fist(f,"black",grip,(0,1,0),-1,1.24)
with f.at(grip,turned(z=4)):
    pole(f,"briar","metal",-.504,.322,.018,bands=(-.206,.19,.286))
    f.rings("socket",["steel","metal"],[(.29,.024,.024),(.335,.051,.051),(.351,.042,.042)],6)
    with f.both_sides():
        f.tube("prong",["steel","metal","steel"],[(0,.336,0),(.084,.374,0),
               (.064,.454,0),(.014,.528,0)],[.028,.024,.018,0],5,hint=(0,0,1))
    crystal(f,"hot","fire","purple",(0,.345,0),high=.198,wide=.06)

# Outstretched hand with a curling flame.
with f.at((.274,.579,.211),turned(0,16,-10)):
    f.tube("palm","bone",[(-.02,-.052,-.063),(0,-.016,-.011),(0,0,.026)],
           [ .026,(.045,.021),(.051,.017)],6)
    for i in range(4):
        x=(i-1.5)*.025
        y=.084-abs(x)*.65
        f.tube("finger",["joint","bone","joint","bone"],[(x,0,.019),(x*1.23,.019,.051),
             (x*1.34,y*.68,.063),(x*1.3,y,.05),(x*1.16,y+.013,.026)],
             [.013,.014,.011,.012,.004],5,hint=(1,0,0))
    f.tube("thumb","bone",[(-.03,-.02,-.012),(-.062,.022,-.012),(-.056,.052,.004)],[.019,.016,.008],5)
    f.rings("flame",["purple","fire","fire","fire","fire"],[(.036,.012,.012),(.078,.056,.054),
          (.122,.064,.055),(.165,.043,.036,.015,0),(.205,.022,.018,-.016,0),(.271,0,0,.012,0)],8)
    lock(f,"fire",[(-.014,.072,0),(-.061,.128,0),(-.079,.163,0),(-.05,.21,0)],[.025,.029,.017,0],.86,(0,0,1))
    lock(f,"hot",[(0,.065,.032),(0,.099,.061),(.027,.138,.051),(.009,.183,.032)],
         [.009,.032,.022,0],out=(0,0,1))

with f.at((0,.832,.004),turned(-13,10),.98):
    head(f,ears=False)
    plain_face(f,"iris","white",white="silver",slant=.22,frown=.011,wide=.034,open=.017,round=.015)
    with f.both_sides():
        f.decal("cheek","facet",[(.02,-.04),(.102,-.025),(.074,-.079)],"head",.005)
        lock(f,"white",[(.016,.012,.145),(.067,.046,.146),(.119,.064,.106)],
             [.005,.014,0],.55,(0,.2,1))
        lock(f,"white",[(0,-.069,.145),(.041,-.065,.148),(.072,-.081,.137),(.083,-.108,.13)],
             [.012,.014,.01,0],.68,(0,0,1))
    f.gem("nose","facet",(0,-.036,.144),(0,1,-.32),.021,.091,4,waist=.28)
    mouth_line(f,"lip",[(-.041,-.098),(0,-.086),(.039,-.098)])
    for x,h,paint in [(.038,.216,"silver"),(-.034,.268,"silver"),(.019,.318,"white"),(-.005,.248,"white")]:
        lock(f,paint,[(x,-.105,.124),(x,-.144,.171),(x-.077,-h*.76,.186),
             (x-.145-(h-.265)*.48,-h+.047,.16),(x-.193-(h-.265)*.94,-h,.131)],
             [.019,.034,.027,.016,0],.61,(0,0,1),name="beard")

    def arch(z,w,hi,low,point):
        return [(w*x,low+(hi-low)*y,z+point*p) for x,y,p in [
            (0,1,1),(.57,.78,.56),(.92,.59,.3),(1,.34,0),(.96,.05,-.45),(.5,0,-.6),
            (-.5,0,-.6),(-.96,.05,-.45),(-1,.34,0),(-.92,.59,.3),(-.57,.78,.56)]]
    f.loft("hood",lambda b,i: ("dark","hem","purple")[b] if b<3 else
           "fold" if i in (2,4,5,6,8) else "plum",[
        arch(.024,.138,.14,-.154,.025),arch(.146,.166,.157,-.183,.042),
        arch(.15,.179,.175,-.199,.044),arch(.13,.19,.207,-.208,.052),
        arch(.011,.218,.248,-.202,.056),arch(-.127,.214,.208,-.195,.046),
        arch(-.209,.15,.094,-.17,.03),arch(-.251,.046,-.041,-.133,.011)],"a")
    f.gem("setting","metal",(0,.171,.188),(0,1,0),.021,.067,4)
    star(f,"fire","purple",(0,.171,.201),(0,.24,1),2,.032,.021,.015)
f.run()
