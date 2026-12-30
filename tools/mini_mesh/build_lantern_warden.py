"""Lantern warden in blue and silver, advancing with a light and a spear."""
from kit import *

paints = {
    "amber": ("Light","#ffb744"), "honey": ("Light","#ffcf63"),
    "skin": ("Skin","#f2b78c"), "lip": ("Skin","#974b40"),
    "hair": ("Hair","#624131"), "low": ("Hair","#422f2d"), "shine": ("Hair","#865b41"),
    "dark": ("Cloth","#191b31"), "white": ("Cloth","#fffafa"), "iris": ("Cloth","#357db4"),
    "blue": ("Cloth","#355fa9"), "azure": ("Cloth","#4d7bc6"), "navy": ("Cloth","#233e78"),
    "glove": ("Cloth","#27304a"), "wood": ("Cloth","#895337"),
    "silver": ("Metal","#c2d5f0"), "steel": ("Metal","#839abb"), "bright": ("Metal","#eff6ff"),
    "gold": ("Metal","#f9c451"), "brass": ("Metal","#ba772c"),
}
f = Figure("mini_lantern_warden",{**MATTE,"Light":("#ffae38",0,.32,.55)},paints,
           max_height=1.10,source="tools/mini_mesh/build_lantern_warden.py")

for s in (-1,1):
    with f.at((s*.112,0,-s*.065),turned(y=s*14)):
        f.rings("boot",["glove","navy","blue"],[(0,.08,.104,0,.031),(.024,.08,.104,0,.031),
            (.064,.075,.095,0,.025),(.107,.056,.059)],n=8,square=.74)
        f.rings("greave",["steel","silver","gold","silver"],[(.088,.061,.063),(.109,.062,.064),
            (.196,.072,.076),(.209,.073,.077),(.239,.068,.075)],n=8,hide="a")
        f.rings("thigh","glove",[(.219,.061,.062),(.27,.069,.071,0,.018),(.38,.078,.079,-s*.036,s*.04)],n=8,hide="ab")
        f.stud("knee","silver",(0,.253,.051),(0,.15,1),.058,.049)
        star(f,"gold","brass",(0,.26,.093),(0,.2,1),2,.024,.013,.009)

f.rings("coat",["navy","blue","navy","blue","blue"],[(.305,.185,.145),(.33,.18,.143),
    (.435,.13,.104),(.488,.122,.102),(.583,.148,.119),(.67,.09,.073)],n=12)
with f.both_sides():
    stripe(f,"silver",[(.082,.48),(.096,.583),(.078,.631)],"coat",.017,.008)
    f.plate("skirt_plate","silver",[(-.048,0),(.038,0),(.061,-.12),(-.059,-.107)],
            (.108,.442,.08),(.8,0,-.6),(-.29,1,-.34),.02,.005,hide="")
tabard(f,"blue","gold",.426,.229,.053,flare=1.32,z=(.115,.173),rim=.008)
belt(f,"glove",y=.449,rx=.149,rz=.123,high=.053)
f.stud("buckle","gold",(0,.45,.118),(0,0,1),.037,.019,n=10)
neck(f,"skin","navy")
standing_collar(f,"navy","gold",high=.727)
# Radiant wheel on the surcoat
with f.at((0,.562,.117),turned(x=-5)):
    f.tube("badge","navy",[(0,0,-.024),(0,0,0)],[.057,.057],n=12,hide="a")
    ring=[(.055*np.sin(a),.055*np.cos(a),0) for a in np.linspace(0,2*np.pi,13)]
    f.tube("halo","gold",ring,[.007]*13,n=4,hint=(0,0,1),hide="ab")
    sun(f,"gold","brass",(0,0,.003),(0,0,1),.055,heart="bright")

with f.at(turn=turned(y=13)):
    cloak(f,"blue","azure","navy","navy",[(.681,.1,-.074,-.02),(.59,.181,-.15,-.049),
        (.432,.218,-.193,-.091),(.276,.255,-.278,-.136),(.155,.287,-.331,-.17),
        (.131,.294,-.342,-.17)],folds=8,wave=.039)
    for name,paint,v,faces in f.parts:
        if name=="cloak":
            v[:,1]+=(.067*np.sin(6*v[:,0])+.051*np.cos(26*v[:,0]))*(.68-v[:,1])
            v[:,0]-=.111*(.68-v[:,1])

lamp=(-.265,.485,.19)
hand=(.285,.545,.127)
axis=(.085,1,.025)
for s,e,h,d in [(-1,(-.214,.476,.026),lamp,(1,0,0)),(1,(.217,.49,-.013),hand,axis)]:
    plated_arm(f,"navy","silver","gold","glove",e,h,s,axis=d,grip=1.2)
    pauldron(f,"silver","gold",s,size=.92,lames=1)
    f.stud("pin","gold",(s*.15,.635,.078),(s*.4,.36,1),.022,.014)

with f.at(hand,aimed(axis)):
    pole(f,"wood","gold",-.533,.341,.017,bands=(-.278,.165,.298))
    f.rings("socket",["brass","gold"],[(.316,.024,.024),(.342,.05,.05),(.363,.049,.049)],n=8)
    with f.at(turn=turned(y=12)):
        f.loft("spear",lambda band,side: "bright" if side%2 else "steel", [
            [(w,y,0),(0,y,t),(-w,y,0),(0,y,-t)]
            for y,w,t in [(.354,.016,.019),(.368,.055,.024),(.544,0,0)]],hide="a")
    f.stud("rivet","blue",(0,.35,.044),(0,0,1),.011,.008)
    lock(f,"gold",[(0,.319,0),(-.061,.323,0),(-.097,.253,.015)],[.012,.016,0],.54,out=(0,0,1))

# Bail, pitched roof, luminous glass and four corner rails
with f.at(lamp,turned(y=-15)):
    f.tube("bail","brass",[(-.052,-.088,0),(-.052,-.013,0),(-.034,0,0),(.034,0,0),
        (.052,-.013,0),(.052,-.088,0)],[.009]*6,n=5,hint=(0,0,1),hide="ab")
    f.rings("lamp",lambda b,i: ("navy","gold","amber" if i%2 else "honey","gold","navy","gold")[b],[
        (-.252,.063,.063),(-.229,.092,.092),(-.21,.092,.092),(-.105,.092,.092),
        (-.093,.104,.104),(-.063,.052,.052),(-.05,.036,.036)],n=4)
    with f.both_sides():
        for z in (-.064,.064):
            f.tube("rail","navy",[(.064,-.217,z),(.064,-.098,z)],[.013,.013],n=5,hide="ab")
    star(f,"bright","bright",(0,-.16,.065),(0,0,1),4,.036,.013,.006,tall=1.27)

with in_head(f,lift=-12,side=-8):
    head(f)
    face(f,"iris","low",mouth="smile",size=1.21,frown=.003,slant=.07)
    hair_cap(f,"low",grow=.018,hairline=.105,top=.186,nape=-.124,puff=.014)
    strands(f,["hair","hair","shine"],[(a-18,a,-40-(i%3)*6,.068,.12)
            for i,a in enumerate(range(66,312,25))],size=(.18,.196,.181))
    for x,y,w in [(-.121,-.153,.038),(-.079,.019,.041),(.038,.023,.043),(.124,-.101,.047)]:
        lock(f,"hair",[(x*.5-.048,.132,.087),(x*.78-.037,.115,.134),(x-.005,.073,.148),
            (x,y,.144 if abs(x)<.1 else .118)],[.028,w,w*.72,0],.5,out=(0,.3,1))
    f.stud("whorl","hair",(0,.19,0),(0,1,0),.072,.027,n=9)
    lock(f,"shine",[(-.08,.135,.103),(.006,.119,.149),(.091,.059,.147)],[.02,.023,0],.35,out=(0,.4,1))
f.run()
