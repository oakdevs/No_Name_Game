"""Goblin shaman with a patched cap and forked crystal staff."""
from kit import *

paints = {
    "skin": ("Skin", "#c0c355"), "olive": ("Skin", "#969b40"), "ear": ("Skin", "#e59a71"),
    "dark": ("Cloth", "#301725"), "white": ("Cloth", "#fff9d9"), "iris": ("Cloth", "#ffbd24"),
    "tongue": ("Skin", "#e36463"), "lip": ("Skin", "#641931"),
    "robe": ("Cloth", "#664279"), "fold": ("Cloth", "#513460"),
    "red": ("Cloth", "#be3647"), "wine": ("Cloth", "#8d2137"), "scarlet": ("Cloth", "#df4951"),
    "fur": ("Hair", "#d6af94"), "shade": ("Hair", "#b98e7a"),
    "boot": ("Cloth", "#98614a"), "wood": ("Cloth", "#784334"), "hide": ("Cloth", "#50303a"),
    "leaf": ("Cloth", "#719344"), "patch": ("Cloth", "#576947"), "bone": ("Cloth", "#ffe0ac"),
    "gold": ("Metal", "#f9ba60"), "lime": ("Metal", "#a2ce24"), "moss": ("Metal", "#64852b"),
}
f = Figure("mini_goblin_shaman", dict(MATTE, Light=("#fff985", 0, .45, .35)), paints,
           max_height=1.10, source="tools/mini_mesh/build_goblin_shaman.py")

for s in (-1, 1):
    with f.at((s*.119, 0, -s*.031), turned(y=s*14)):
        f.rings("shoe", ["hide","boot","boot","wood","boot"], [
            (0,.079,.106,0,.025),(.026,.079,.106,0,.025),(.065,.076,.096,0,.018),
            (.097,.058,.065),(.119,.065,.07),(.148,.069,.073)], n=8, square=.76)
        f.stud("button","gold",(0,.11,.064),(0,0,1),.014,.01)
        f.rings("pants","fold",[(.14,.058,.059),(.19,.071,.073,-s*.017,0),(.31,.048,.051,-s*.073,s*.03)],n=8,hide="ab")
f.rings("coat",lambda b,i: "red" if b==0 else "fold" if i%3==0 else "robe",[
    (.217,.202,.151),(.241,.198,.15),(.38,.128,.106),(.50,.148,.12),(.582,.13,.1),(.61,.081,.076)
],n=14,fold=[.05,.05,.01,0,0,0],hide="b")
tabard(f,"robe","red",.38,.182,.057,z=(.104,.163))
belt(f,"hide","gold",.378,.144,.122,.049)
fur_mantle(f,"fur","shade",y=.567,wide=.213,deep=.155,counts=(12,9),first=30,drop=.067,width=.061)
drape(f,"collar",["wine","red","wine"],[
    (.527,.59,.59,.117,.143,.116),(.57,.63,.625,.132,.155,.125),
    (.596,.665,.658,.141,.153,.132),(.61,.655,.652,.089,.086,.081)],hide="")
# Tooth necklace with a carved skull pendant
with f.both_sides():
    for i in range(4):
        x,y,z=.029+.027*i,.498+.015*i,.137-.01*i
        f.gem("bead",["leaf","red","gold","red"][i],(x,y,z),(0,1,0),.022,.046,5)
        if i%2:
            f.tube("tooth","bone",[(x,y,z),(x+.006,y-.032,z+.009),(x+.018,y-.076,z+.014)],[.009,.017,0],5,hint=(0,0,1))
for s,colour in [(-1,"leaf"),(1,"scarlet")]:
    lock(f,colour,[(s*.112,.541,.11),(s*.127,.494,.131),(s*.136,.442,.146)],
         [.009,.019,0],out=(0,0,1))
f.rings("skull","bone",[(.443,.021,.016,0,.145),(.466,.024,.019,0,.146),(.48,.041,.026,0,.146),(.508,.036,.022,0,.146),(.52,.019,.013,0,.146)],8)
with f.both_sides():
    f.decal("socket","dark",oval(.015,.489,.01,.012),"skull")
    f.decal("groove","wood",[(.004,.444),(.008,.444),(.006,.462)],"skull")

grip=(-.292,.477,.18)
axis=(-.072,1,.025)
for s,e,h in [(-1,(-.219,.423,.02),grip),(1,(.222,.421,-.014),(.248,.333,.103))]:
    e=np.array(e)
    d=np.array(h)-e
    arm(f,["robe","fold","robe","red","wine"],[(s*.11,.558,0),e,e+d*.25,e+d*.6,e+d*.76,e+d*.77],
        [.069,.073,.068,.078,.081,.043],8,hide="a")
    fist(f,"skin",h,axis if s<0 else (.55,1,.1),s,1.48)

with f.at(grip,aimed(axis)):
    f.tube("staff",["wood","boot","wood","boot","wood","wood","red","wine"],[
        (.012,-.414,0),(0,-.32,0),(.016,-.20,0),(0,-.12,0),(0,.075,0),(-.017,.154,0),
        (.003,.243,0),(.003,.278,0),(0,.299,0)],[.026,.021,.024,.022,.022,.026,.031,.037,.036],7,hint=(0,0,1))
    with f.both_sides():
        f.tube("fork",["wood","boot","wood"],[(0,.28,0),(.055,.334,0),(.075,.386,0),(.055,.428,0)],[.03,.024,.019,0],6,hint=(0,0,1))
    crystal(f,"Light","lime","moss",(0,.315,0),(.12,1,0),.222,.061)
    lock(f,"leaf",[(0,.274,.022),(.038,.247,.04),(.057,.177,.037)],[.013,.029,0],out=(0,0,1))

with f.at((0,.758,.029),turned(x=-15,y=5,z=4),1.1):
    bald_head(f,"skin",GOBLIN,.151,False,False)
    big_ears(f,"skin","ear",.305,.054,1.15)
    spike_nose(f,"skin","olive",.074,.049,.039)
    plain_face(f,"iris","dark",x=.05,y=.002,wide=.034,open=.029,round=.014,frown=.012,thick=.018)
    with f.both_sides():
        f.decal("mouth","dark",[(0,-.052),(.066,-.045),(.048,-.108),(.03,-.124),(0,-.125)],"head",.005)
        f.decal("corner","dark",[(.065,-.045),(.086,-.038),(.061,-.095),(.047,-.109)],"head",.006)
        f.decal("tongue","tongue",[(0,-.089),(.03,-.093),(.045,-.108),(.026,-.121),(0,-.121)],"head",.009)
        for x,y,dy in [(.016,-.052,-.016),(.049,-.048,-.022),(.063,-.046,-.013),(.022,-.121,.016),(.048,-.107,.022)]:
            f.decal("tooth","bone",[(x-.01,y),(x+.01,y+.003),(x,y+dy)],"head",.012)
        f.stud("wart","olive",(.099,-.043,.102),(.6,0,1),.01,.009)
        f.gem("bead","scarlet",(.171,-.047,.025),(0,1,0),.017,.04)
        f.gem("drop","bone",(.172,-.08,.025),(0,-1,0),.013,.07,5,.25)
    # Diagonal brim and trailing crown
    with f.at((0,.028,0),turned(z=33)):
        f.rings("hat",lambda b,i: "wine" if b==0 or i%5==0 else "red",[
            (0,.145,.148),(0,.18,.18),(.047,.181,.178),(.124,.153,.151,.022,-.01),
            (.168,.105,.105,.067,-.027),(.18,.064,.064,.1,-.038)],12,hide="a")
        f.tube("hook","red",[(.084,.173,-.031),( .165,.153,-.04),(.226,.128,-.05),(.268,.052,-.046)],
               [.073,.058,.038,0],7,hint=(0,0,1))
        f.tube("short_hook","wine",[(.115,.108,.038),(.19,.092,.04),(.238,.038,.035)],
               [.049,.032,0],6,hint=(0,0,1))
        with f.at((.031,.101,.147),turned(x=-18,z=-10)):
            f.plate("patch","patch",disc(.062,.053,4),(0,0,-.012),(1,0,0),(0,1,0),.022)
            for x in (-.025,.02):
                for y in (-.036,.036):
                    f.box("stitch","bone",(x,y,.012),(.004,.015,.003))
        f.stud("pin","gold",(-.147,.073,.069),(-.7,0,1),.023,.021)
        lock(f,"leaf",[(-.146,.073,.074),(-.131,.147,.111),(-.092,.239,.116)],[.009,.03,0],out=(0,0,1))
f.run()
