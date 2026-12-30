"""Dancer mid-turn, with a curved sword, silk streamers and a two-tier skirt."""
from kit import *

paints = {
    "skin": ("Skin","#edac80"), "lip": ("Skin","#ab2846"),
    "hair": ("Hair","#332339"), "shadow": ("Hair","#211827"),
    "shine": ("Hair","#51354b"), "dark": ("Cloth","#180f23"),
    "iris": ("Cloth","#a94a22"), "white": ("Cloth","#fff9ec"),
    "red": ("Cloth","#e73247"), "ruby": ("Cloth","#bd1b38"),
    "wine": ("Cloth","#851738"), "pink": ("Cloth","#ff6470"),
    "gold": ("Metal","#ffca57"), "bronze": ("Metal","#c47828"),
    "silver": ("Metal","#b3cbdf"), "steel": ("Metal","#39495e")
}
f = Figure("mini_dancer", MATTE, paints, max_height=1.1, source="tools/mini_mesh/build_dancer.py")

# Supporting foot and the trailing pointed toe.
for ankle, knee, angle in [
    ((.052,.068,.042),(.027,.248,.059),turned(y=14)),
    ((-.216,.149,-.084),(-.087,.225,-.027),turned(y=-32,x=55))]:
    arm(f,"skin",[(0,.388,0),knee,ankle],[.067,.055,.035],name="leg")
    with f.at(ankle,angle):
        f.rings("slipper",["wine","red","ruby","gold"],[
            (-.068,.049,.093,0,.036),(-.052,.054,.098,0,.038),
            (-.024,.051,.087,0,.032),(.008,.043,.046),(.028,.043,.046)],n=8)
        f.stud("toe","gold",(0,-.027,.114),(0,.55,1),.021,.016)

def skirt(name, cloth, shade, rows):
    rings = []
    for y,w,flare in rows:
        row = []
        for i in range(20):
            a = i*np.pi/10
            x,z = np.cos(a),np.sin(a)
            lift = .023*np.sin(2*a+.45)-.048*x+.012*np.sin(5*a)
            r = w*(1+(-1)**i*.064*flare)
            row.append((r*x+.026*flare,y+lift*flare,r*.83*z-.032*flare))
        rings.append(row)
    f.loft(name,lambda b,i: "gold" if b==0 else shade if i%2 else cloth,rings,"ab")

skirt("petticoat","ruby","wine",[(.105,.236,1),(.122,.234,1),(.31,.155,.4),(.413,.122,0)])
skirt("silk","red","ruby",[(.174,.255,1),(.196,.249,1),(.335,.176,.46),(.451,.116,0)])
f.rings("dress", "red", [(.384,.143,.12),(.465,.105,.094),(.571,.136,.106,-.014,.01),
    (.622,.126,.09,-.021,.01),(.681,.056,.06,-.022,.01)], n=12)
f.rings("girdle",["gold","bronze","gold"],[(.406,.144,.123),(.424,.139,.116),
    (.461,.117,.103),(.473,.116,.102)],n=12)
for a in np.radians(np.arange(0,360,36)):
    x,z = np.sin(a),np.cos(a)
    star(f,"gold","bronze",(.137*x,.411,.119*z),(x,.25,z),2,.036,.025,.019)
neck(f,"skin","ruby")
standing_collar(f,"ruby","gold",low=.635,high=.707,wide=.07)
star(f,"gold","bronze",(-.012,.604,.108),(0,.22,1),4,.048,.023,.016)

grip = np.array([-.297,.565,.174])
for side, shoulder, elbow, hand in [
    (-1,(-.12,.607,0),(-.23,.507,.033),grip),
    (1,(.087,.608,.002),(.246,.679,-.002),np.array([.294,.863,.055]))]:
    s,e = np.array(shoulder),np.array(elbow)
    arm(f,"skin",[s,e,e+(hand-e)*.55,hand],[.049,.047,.041,.026])
    arm(f,["ruby","red","gold"],[s+(e-s)*t for t in (0,.3,.55,.69)],[.052,.066,.062,.056],name="sleeve",hide="")
    arm(f,["gold","bronze","gold"],[e+(hand-e)*t for t in (.48,.56,.69,.81)],
        [.048,.048,.043,.042],name="cuff",hide="")
fist(f,"skin",hand,axis=(-.32,1,.13),side=1,size=1.13)
axis = (-.046,1,.035)
fist(f,"skin",grip,axis,-1,1.08)
with f.at(grip,aimed(axis,(.23,0,1))):
    pole(f,"wine","gold",-.078,.085,.015)
    f.tube("guard","gold",[(-.096,.099,0),(-.068,.067,0),(.068,.067,0),(.099,.096,0)],
           [0,.022,.022,0],hint=(0,0,1))
    with f.at(turn=turned(y=90)):
        curved_blade(f,"silver","steel",[(.074,0,.022,.014),(.162,-.027,.043,.018),
            (.26,-.046,.049,.019),(.331,-.04,.038,.013),(.396,-.017,.023,.009),(.46,.043,0,0)])
    star(f,"ruby","red",(0,.068,.018),(0,0,1),2,.028,.019,.013)

# Two silk tails stream out of the hair tie.
sash(f,["ruby","red","red","ruby","gold","ruby"],[(0,.917,-.122),(.158,.98,-.179),
    (.307,.88,-.214),(.349,.645,-.283),(.257,.439,-.193),(.24,.418,-.18)],
    [.039,.067,.071,.066,.057,.055],tip=.095)
sash(f,["wine","ruby","red","gold","ruby"],[(0,.885,-.125),(-.14,.85,-.215),
    (-.202,.686,-.283),(-.146,.43,-.24),(-.138,.408,-.234)],[.04,.065,.062,.05,.05],tip=.064)

# Roll the fabric around its path so the broad side turns into view in profile.
for _, _, vertices, _ in f.parts[-2:]:
    sections = vertices.reshape(-1, 4, 3)
    for i, section in enumerate(sections[1:-1], 1):
        centre = section.mean(axis=0)
        roll = 42*np.sin(i*np.pi/(len(sections)-1))*np.sign(centre[0])
        section[:] = centre + (section-centre) @ turned(y=roll).T

with f.at((-.022,.857,.023),turned(x=-14,y=-11,z=-6),.98):
    head(f)
    face(f,"iris","shadow",mouth="grin",open=1.15,frown=-.004,size=1.19)
    hair_cap(f,"shadow",grow=.021,puff=.02,hairline=.114)
    strands(f,["hair","shine","hair"],[(0,52,14,.061),(30,76,-9,.068),
        (70,108,-28,.069),(115,151,-42,.075),(157,185,-45,.086),
        (210,219,-38,.073),(240,260,-30,.07),(320,288,-12,.061),(355,307,13,.063)],
        size=(.175,.197,.17))
    with f.both_sides():
        lock(f,"hair",[(.123,.094,.072),(.145,-.014,.09),(.141,-.129,.094),(.183,-.199,.065)],
            [.036,.037,.028,0],.64,out=(.6,0,1))
        f.gem("earring","gold",(.168,-.079,.025),(0,1,0),.023,.112)
    f.rings("knot","hair",[(.016,.057,.066,0,-.156),(.087,.112,.112,0,-.164),
        (.164,.091,.095,0,-.152),(.19,.042,.046,0,-.149)],n=10)
    f.rings("diadem","gold",[(.058,.177,.155),(.058,.203,.193),(.095,.202,.192),(.095,.165,.148)],n=16,hide="ab")
    star(f,"gold","bronze",(0,.082,.19),(0,0,1),4,.061,.033,.021,tall=1.16)
    star(f,"pink","ruby",(0,.082,.206),(0,0,1),2,.037,.023,.019)
f.run()
