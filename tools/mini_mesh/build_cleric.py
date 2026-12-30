"""Sun cleric with copper hair, a blue stole and an amber staff."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f9c19c"), "lip": ("Skin", "#963f43"), "rose": ("Skin", "#e78976"),
    "dark": ("Cloth", "#25182a"), "white": ("Cloth", "#ffffff"), "iris": ("Cloth", "#368eab"),
    "hair": ("Hair", "#b45732"), "light": ("Hair", "#d87139"), "brow": ("Hair", "#803625"),
    "ivory": ("Cloth", "#fff4dd"), "shade": ("Cloth", "#e3d6c5"), "blue": ("Cloth", "#508fda"),
    "azure": ("Cloth", "#70b2f6"), "deep": ("Cloth", "#305f9d"), "boot": ("Cloth", "#754731"),
    "gold": ("Metal", "#efb239"), "bronze": ("Metal", "#b57522"), "lemon": ("Metal","#ffe27a"),
    "amber": ("Flame", "#ff8624"), "spark": ("Flame","#ffda68"),
}
f = Figure("mini_cleric", {**MATTE, "Flame": ("#ff932f",.04,.26,.55)}, PAINTS,
           max_height=1.10, source="tools/mini_mesh/build_cleric.py")

boots(f,"boot","brow",x=.106,z=.053,top=.16)
f.rings("alb",lambda b,i: ["gold","ivory","bronze","shade" if i%3==1 else "ivory"][min(b,3)],[
    (.082,.216,.178),(.127,.211,.175),(.153,.206,.171),(.165,.204,.17),(.309,.16,.133),
    (.462,.115,.095),(.574,.14,.112),(.641,.124,.091),(.68,.078,.064)],n=16,
    fold=[.046,.046,.046,.046,.028,0,0,0,0],hide="b")
sash(f,"gold",[(0,.588,.098),(0,.452,.109),(0,.311,.145),
    (0,.14,.184),(0,.093,.196)], [.066,.064,.068,.075,.075],tip=.024)
sash(f,"blue",[(0,.588,.111),(0,.452,.122),(0,.311,.158),(0,.14,.197),(0,.102,.209)],
    [.051,.049,.053,.06,.06],tip=.021)
star(f,"lemon","gold",(0,.154,.208),(0,.22,1),2,.047,.035,.014)
star(f,"deep","blue",(0,.154,.219),(0,.22,1),2,.029,.022,.011)
cloak(f,"blue","deep","gold","ivory",[(.658,.106,-.08,-.014),(.535,.172,-.141,-.056),
    (.346,.212,-.196,-.116),(.177,.247,-.244,-.122),(.154,.252,-.252,-.126)],wave=.018)
neck(f,"blue",high=.756)
drape(f,"mantle",["gold","blue","azure","blue","gold"],[
    (.552,.58,.448,.183,.151,.183),(.575,.60,.473,.18,.15,.18),(.635,.655,.595,.144,.121,.134),
    (.677,.687,.675,.098,.09,.087),(.708,.72,.725,.095,.087,.086),(.712,.724,.729,.074,.068,.065)],n=14)
sun(f,"lemon","gold",(0,.617,.134),(0,.35,1),.048,heart="amber")

def sleeve(s, elbow, hand, axis):
    e, h = np.array(elbow),np.array(hand)
    arm(f,"ivory",[(s*.104,.62,0),(s*.166,.597,0),e,e+.45*(h-e),h],
        [.062,.084,.076,.06,.035],n=8)
    f.rings("elbow","ivory",[(e[1]+y,r,r,e[0],e[2]) for y,r in [(-.073,.031),(-.044,.069),(.018,.078),(.061,.049)]],n=8)
    bell_sleeve(f,"ivory","gold",e,e+.74*(h-e),.073,.078,.063,"shade")
    fist(f,"skin",hand,axis,s,1.13)

hand=(-.297,.54,.208)
axis=(-.008,1,.025)
sleeve(-1,(-.211,.493,.011),hand,axis)
sleeve(1,(.224,.462,.008),(.113,.539,.19),(.44,1,.04))
with f.at(hand,aimed(axis)):
    pole(f,"bronze","gold",-.512,.326,.019,bands=(-.455,-.071,.081,.254))
    f.rings("cup",["gold","bronze","lemon"],[(.268,.024,.024),(.296,.046,.046),(.327,.04,.04),(.345,.06,.06)],n=8)
    with f.at((0,.402,0)):
        for a in range(-120,121,30):
            with f.at(turn=turned(z=a)):
                f.gem("ray","gold" if a%60 else "lemon",(0,.063,0),(0,1,0),.019,.075 if a%60 else .091,n=4,waist=.28)
        f.rings("sunstone",["amber","amber","spark"],[(-.077,.021,.021),(-.028,.065,.065),
            (.034,.054,.054),(.093,.008,.008)],n=8)
        star(f,"white","lemon",(0,.004,.056),(0,.13,1),4,.045,.014,.012,tall=1.34)

with in_head(f,lift=-12,side=-9):
    head(f)
    face(f,"iris","brow",slant=.02,open=1.08,size=1.21,frown=-.006)
    with f.both_sides():
        f.decal("blush","rose",oval(.057,-.061,.012,.008),"head")
    hair_cap(f,"hair",hairline=.104,puff=.006,top=.179)
    strands(f,["hair","light","hair"],[(12,-21,12,.052),(20,48,0,.042),(-25,-55,-10,.05),
        (55,72,-21,.054),(-65,-85,-22,.046),(98,106,-23,.053),(-113,-115,-30,.056),
        (150,153,-33,.062),(-166,-160,-28,.062)],size=(.178,.198,.171))
    for i in range(7):
        a=np.radians(66+i*38)
        d=np.array([np.sin(a),0,np.cos(a)])
        lock(f,"light" if i%3==0 else "hair",
            [d*.137+(0,.084,0),d*.17+(0,-.045,0),d*.185+(0,-.174,-.028),d*.205+(0,-.282,-.04)],
            [.066,.075,.072,0],.68,out=d,n=5)
    with f.both_sides():
        lock(f,"light",[(.12,.084,.082),(.149,.016,.096),(.155,-.156,.088),(.175,-.233,.112)],
            [.033,.047,.044,0],.76,out=(.45,0,1),n=6)
    f.rings("circlet",["bronze","bronze","gold","lemon"],[(.057,.148,.148),(.05,.19,.19),(.059,.201,.201),(.089,.198,.198),
        (.099,.15,.15)],n=14,hide="ab")
    for a in (-60,-30,0,30,60):
        with f.at(turn=turned(y=a)):
            star(f,"lemon","gold",(0,.082,.196),(0,.08,1),2,.059 if not a else .038,.032,.02)
    star(f,"spark","amber",(0,.079,.214),(0,0,1),2,.033,.019,.013)
f.run()
