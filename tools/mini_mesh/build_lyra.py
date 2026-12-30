"""Lyra, forest archer with a copper plait and a winged leaf clasp."""
from kit import *

PAINTS = {
    "skin": ("Skin","#f4b68e"), "freckle": ("Skin","#b66040"), "lip": ("Skin","#722b26"),
    "red": ("Hair","#b64120"), "copper": ("Hair","#da5926"), "shade": ("Hair","#83291d"),
    "dark": ("Cloth","#21161b"), "white": ("Cloth","#fffbee"), "iris": ("Cloth","#75b246"),
    "pine": ("Cloth","#304627"), "leaf": ("Cloth","#476436"), "inside": ("Cloth","#233822"),
    "cream": ("Cloth","#fce0bb"), "hide": ("Cloth","#875033"), "edge": ("Cloth","#ac6942"),
    "boot": ("Cloth","#603626"), "pants": ("Cloth","#64503c"), "wood": ("Cloth","#c67b38"),
    "gold": ("Metal","#ffc359"), "brass": ("Metal","#c28932"), "stone": ("Metal","#85c83c")
}
f = Figure("mini_lyra", MATTE, PAINTS, max_height=1.10, source="tools/mini_mesh/build_lyra.py")

# Stagger the boots and turn the trailing toe out.
for s in (-1,1):
    x,z = s*.106,s*.045
    with f.at((x,0,z),turned(y=12*s)):
        f.rings("boot",["boot","hide","boot","hide","edge"],[
            (0,.066,.098,0,.022),(.024,.066,.098,0,.022),(.064,.062,.087,0,.018),
            (.104,.052,.056),(.174,.062,.064),(.208,.061,.064)],n=8,square=.78)
        f.rings("cuff",["edge","hide"],[(.164,.075,.081),(.18,.074,.079),(.22,.079,.081)],n=7)
        buckle(f,"brass","boot",(0,.132,.052),(.019,.016),thick=.010)
    f.rings("leg","pants",[(.19,.055,.058,x,z),(.259,.067,.072,x,z+.014),(.391,.078,.074,x*.64,0)],n=7,hide="ab")

f.rings("jerkin",["brass","hide","hide","hide","hide"],[
    (.332,.158,.132),(.345,.155,.129),(.446,.109,.092),(.5,.104,.088),(.58,.138,.116),(.674,.092,.076)],n=12)
f.decal("split","pants",[(-.034,.333),(.034,.333),(0,.428)],"jerkin",.008)
belt(f,"boot","gold",rx=.123,rz=.105)
strap(f,"boot",(-.105,.417),(.073,.619),"jerkin",.022,.018)
buckle(f,"gold","boot",(.015,.551,.118),(.026,.022),(.76,-.65,0),(.65,.76,0),.012)
cloak(f,"leaf","pine","brass","inside",[
    (.66,.116,-.072,-.024),(.49,.183,-.144,-.046),(.32,.226,-.205,-.069),
    (.147,.28,-.255,-.095),(.132,.284,-.259,-.096)],folds=6,edge=.05,wave=.022)
drape(f,"mantle",["gold","pine","leaf","pine"],[
    (.617,.536,.502,.22,.148,.17),(.632,.55,.516,.217,.145,.166),
    (.66,.64,.61,.184,.134,.149),(.669,.657,.635,.168,.112,.13),(.694,.69,.677,.087,.086,.09)])
neck(f,"pine")
standing_collar(f,"pine","gold",high=.748)
with f.both_sides():
    lock(f,"gold",[(.012,.627,.146),(.055,.64,.142),(.092,.664,.114)],[.009,.019,0],out=(0,0,1))
f.stud("clasp","gold",(0,.629,.14),(0,.2,1),.037,.025,8)
star(f,"stone","leaf",(0,.632,.155),(0,.2,1),2,.024,.019,.018)
quiver(f,"boot","brass","wood","cream",(-.222,.756,-.174),(-.72,1,.03),long=.366,wide=.052,arrows=5)

def sleeve(s, elbow, hand, axis):
    e,h = np.array(elbow),np.array(hand)
    d = h-e
    arm(f,"cream",[(s*.136,.608,0),e,e+d*.29],[.058,.061,.054])
    f.tube("guard",["edge","hide","edge"],[e+d*t for t in (.13,.25,.71,.83)],
           [.063,.061,.043,.05],n=7)
    fist(f,"boot",h,axis,s,1.15)

# Bow in her left hand, arrow ready in her right.
grip = (.286,.518,.172)
axis = (.045,1,.11)
sleeve(1,(.216,.477,.012),grip,axis)
with f.at(grip,aimed(axis,(.14,0,1))):
    bow(f,"wood","boot","cream",up=.537,down=.455,deep=.099,wide=.024,bands="brass",tips="hide")
hand = (-.269,.43,.175)
axis = (-.18,1,-.12)
sleeve(-1,(-.212,.486,-.006),hand,axis)
with f.at(hand,aimed(axis)):
    f.tube("shaft","wood",[(0,-.286,0),(0,.191,0)],[.009,.009],n=5)
    with f.at(turn=turned(z=180)):
        spear_head(f,"gold","brass",.277,.083,.032)
    with f.both_sides():
        f.plate("vanes","cream",[(0,.097),(.021,.128),(.021,.195),(0,.175)],
                (0,0,-.004),(1,0,0),(0,1,0),.008,hide="")

with in_head(f,lift=-13,side=7):
    head(f)
    face(f,"iris","shade",mouth="grin",open=.95,slant=.18,frown=.01)
    f.parts = [p for p in f.parts if p[0] not in ("mouth","teeth")]
    f.decal("smirk","dark",[(-.05,-.077),(-.021,-.102),(.016,-.105),(.042,-.088),(.052,-.067)],"head")
    f.decal("teeth","white",[(-.039,-.079),(-.019,-.096),(.016,-.098),(.038,-.085),(.044,-.073)],"head",.007)
    with f.both_sides():
        for x,y in ((.041,-.056),(.058,-.063),(.07,-.051),(.082,-.057)):
            f.decal("freckle","freckle",oval(x,y,.0038,.0035,4),"head")
    with f.both_sides():
        f.gem("lobe","skin",(.147,-.038,.054),(0,-.35,1),.017,.096,n=4)
    with f.at((0,0,.039)):
        earrings(f,"gold",y=-.07,size=.024)
    with f.both_sides():
        lock(f,"red",[(.127,.113,.036),(.179,.068,.061),(.226,.046,.067),(.243,.001,.064),(.222,-.045,.05)],
             [.031,.041,.024,.013,0],out=(.3,0,1))
        lock(f,"copper",[(.109,.089,-.077),(.194,.036,-.054),(.207,-.048,-.049),(.179,-.111,-.04),(.213,-.135,-.026)],
             [.044,.046,.036,.021,0],out=(1,0,-.6))
    hair_cap(f,"shade",puff=.009,hairline=.094)
    strands(f,["red","copper","red"],[
        (48,78,-23,.062,.15),(84,118,-36,.071,.11),(115,162,-42,.072),
        (162,199,-39,.08),(206,221,-42,.074),(258,235,-39,.077),
        (284,261,-32,.073,.17),(-38,-79,-20,.062,.14)],size=(.182,.191,.172))
    wisps(f,["copper","red"],[(142,198,69,15,-17,.06,1.19),(191,237,66,14,-13,.059,1.21),
        (106,141,55,11,-16,.055,1.25)])
    # Fringe sweeping across the brow, loose curls at the ears.
    for color,pts,w in [
        ("red",[(.045,.158,.07),(-.035,.159,.14),(-.122,.089,.15),(-.207,.073,.103),(-.263,.129,.086)],.061),
        ("copper",[(.039,.173,.055),(-.063,.191,.088),(-.163,.147,.08),(-.209,.208,.042)],.046),
        ("red",[(.033,.164,.095),(-.041,.108,.168),(-.037,.048,.181),(.008,.009,.17)],.041),
        ("copper",[(.027,.154,.082),(.085,.137,.136),(.161,.069,.113),(.221,.032,.056)],.048),
        ("red",[(.038,.17,.041),(.044,.211,.038),(-.033,.229,.019),(-.111,.207,0),(-.137,.154,0)],.024)]:
        lock(f,color,pts,[w*.55,w]+[w*.68]*(len(pts)-3)+[0],.47,out=(0,.24,1))
    with f.both_sides():
        lock(f,"red",[(.127,.082,.091),(.156,.018,.104),(.116,-.061,.106),(.141,-.128,.091)],
             [.027,.031,.018,0],out=(.5,0,1))
braid(f,"red","copper","gold",[(-.106,.803,-.062),(-.152,.756,.021),(-.148,.719,.105),
    (-.107,.674,.159),(-.128,.622,.173),(-.137,.575,.181),(-.128,.53,.176)],wide=.048,tip=.08)
f.run()
