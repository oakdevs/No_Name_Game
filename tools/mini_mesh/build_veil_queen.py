"""The Veil Queen in her crescent diadem and divided veil."""
from kit import *

paints = {
    "skin": ("Skin","#f0bbd1"), "lip": ("Skin","#9d416f"), "blush": ("Skin","#cd799d"),
    "dark": ("Hair","#1c1027"), "raven": ("Hair","#321738"),
    "wave": ("Hair","#512354"), "gloss": ("Hair","#71376f"),
    "white": ("Cloth","#fff6ee"), "iris": ("Cloth","#b356c3"),
    "dress": ("Cloth","#4b204f"), "shadow": ("Cloth","#301536"),
    "mantle": ("Cloth","#692b6e"), "glove": ("Cloth","#532858"),
    "veil": ("Cloth","#a258a7"), "gauze": ("Cloth","#cd85c1"),
    "gold": ("Metal","#ffd9b6"), "rose": ("Metal","#ca8e87"),
    "violet": ("Jewel","#a526ac"), "light": ("Jewel","#ed70df"),
}
f=Figure("mini_veil_queen",{**MATTE,"Jewel":("#a526ac",.18,.29,.17),
         "Moon":("#ffeae0",0,.35,.4)},paints,max_height=1.1,
         source="tools/mini_mesh/build_veil_queen.py")

def jewel(p, size):
    x,y,z=p
    f.plate("setting","rose",[(0,size),(size*.76,0),(0,-size),(-size*.76,0)],
            (x,y,z-.028),(1,0,0),(0,1,0),.029,hide="")
    star(f,"gold","rose",p,(0,0,1),2,size,size*.76,.013)
    star(f,"light","violet",(x,y,z+.006),(0,0,1),2,size*.79,size*.56,size*.42)

feet(f,"glove","gold",x=.104,z=.05,long=.113,wide=.081,top=.127)
f.rings("gown",lambda b,i: "gold" if b==0 else "dress" if i%2 else "shadow",[
    (.087,.244,.19),(.112,.24,.188),(.287,.193,.151),(.38,.151,.125),
    (.46,.106,.09),(.572,.133,.11),(.633,.126,.088),(.681,.067,.06)],
    n=18,fold=[.063,.063,.04,.024,0,0,0,0],hide="b")
# Open overskirt swept up at the waist
with f.both_sides():
    for a,b in [(.082,.135),(.135,.192)]:
        f.decal("panel","veil",[(a,.152), (b,.175), (b*.58,.352), (a*.57,.38)],"gown",.009)
    stripe(f,"gold",[(.083,.146),(.071,.287),(.048,.382)],"gown",.007,.013)
    stripe(f,"gold",[(.083,.151),(.132,.161),(.193,.18)],"gown",.007,.014)
    for color,dy in [("mantle",0),("gold",.021)]:
        lock(f,color,[(.042,.465,.08),(.105,.383+dy,.126+dy),(.187+dy*.63,.316+dy,.079+dy),
                (.221,.261+dy,-.025),(.19,.205,-.159)],
                [.016,.061 if not dy else .014,.074 if not dy else .014,.074 if not dy else .016,0],
                .29 if not dy else .63,out=(.58,0,1))
    for y in (.487,.526,.565):
        stripe(f,"gold",[(0,y),(.044,y+.03)],"gown",.006,.008)
stripe(f,"gold",[(0,.45),(0,.572),(0,.608)],"gown",.005)
tabard(f,"shadow","gold",.455,.151,.041,1.75,.061,(.098,.195),.009)
with f.at((0,.255,.185),turned(x=-18)):
    jewel((0,0,0),.057)
    for y in (.085,-.074):
        star(f,"gold","rose",(0,y,0),(0,0,1),2,.02,.013,.009)
belt(f,"shadow",y=.452,rx=.124,rz=.115,high=.036)
cloak(f,"dress","shadow","gold","shadow",[(.652,.123,-.076,.01),(.47,.195,-.151,-.052),
      (.203,.267,-.25,-.114),(.18,.271,-.258,-.116)],folds=4,wave=.022,edge=.055)
neck(f,"shadow",high=.754)
standing_collar(f,"shadow","gold",low=.63,high=.748)
drape(f,"capelet",["gold","dress","mantle","shadow"],[
      (.591,.523,.424,.235,.148,.211),(.611,.545,.445,.232,.15,.21),
      (.618,.617,.548,.199,.145,.186),(.632,.65,.583,.18,.137,.162),
      (.691,.68,.689,.099,.102,.116)],n=16)
with f.both_sides():
    f.plate("collar","shadow",[(.045,.615),(.089,.718),(.219,.744),(.16,.626)],
            (0,0,.106),(1,0,0),(0,1,0),.019,hide="")
    f.tube("piping","gold",[(.045,.615,.124),(.089,.718,.124),(.158,.738,.124),(.22,.744,.124)],
           [.006,.01,.01,.006],n=4,hint=(0,0,1))
f.tube("brooch",["gold","gold","shadow"],[(0,.601,z) for z in (.121,.151,.155,.158)],
       [.05,.055,.045,.042],n=8,hide="a")
star(f,"gold","rose",(0,.604,.159),(0,.1,1),4,.033,.011,.009)

def sleeve(s,elbow,wrist,hand):
    e,w,h=map(np.array,(elbow,wrist,hand))
    arm(f,"dress",[(.103*s,.603,0),e,e+(w-e)*.35],[.059,.055,.049])
    f.tube("cuff",["dress","gold","shadow"],[e,e*.21+w*.79,w,w*.94+e*.06],
           [.053,.068,.069,.048],n=6,hint=(1,0,0),hide="a")
    arm(f,"glove",[w*.22+e*.78,w,h],[.04,.041,.033],n=6)

hand=(.294,.518,.132)
sleeve(1,(.201,.457,-.023),(.262,.493,.088),hand)
axis=(.049,1,.048)
fist(f,"glove",hand,axis,size=1.28)
with f.at(hand,aimed(axis)):
    pole(f,"raven","gold",-.49,.33,.018,bands=(-.083,.081,.288))
    f.rings("socket",["rose","gold","rose"],[(.298,.023,.023),(.325,.043,.043),(.34,.041,.041),(.368,.022,.022)],n=7)
    with f.at((0,.435,0),turned(z=90)):
        crescent(f,"gold",.079,.022,open=54)
    f.tube("orb","Moon",[(0,y,0) for y in (.374,.399,.427,.456,.476)],
           [.019,.043,.048,.039,.011],n=8)
    jewel((0,.326,.041),.029)
sleeve(-1,(-.209,.456,-.023),(-.263,.406,.114),(-.289,.401,.164))
palm(f,"glove",(-.289,.402,.17),(-.5,.08,1),side=-1,size=1.34)

with f.at((0,.821,.029),turned(x=-11,y=-7),1.02):
    head(f,ears=False)
    face(f,"iris","raven",open=.68,slant=.20,frown=.009,size=1.09,x=.049)
    f.parts.pop()  # replace the kit's straight mouth with a tilted lip
    f.decal("lip","lip",[(-.033,-.082),(-.008,-.098),(.012,-.097),(.042,-.074),(.007,-.084),(-.007,-.081)],"head",.006)
    mouth_line(f,"dark",[(-.033,-.082),(0,-.089),(.025,-.082),(.042,-.074)],.0026,.008)
    f.decal("beauty spot","dark",oval(.085,-.056,.0065,.0065),"head",.007)
    with f.both_sides():
        for x in (.047,.06,.073):
            f.decal("blush","blush",[(x,-.05),(x+.012,-.039),(x+.005,-.051)],"head")
    hair_cap(f,"raven",puff=.019,grow=.019,hairline=.103)
    with f.both_sides():
        lock(f,"wave",[(0,.147,.099),(.063,.134,.13),(.138,.075,.107),(.182,.052,.023),(.166,.007,-.067)],
             [.043,.052,.06,.059,0],.59,out=(.3,.5,1))
        lock(f,"raven",[(.011,.123,.126),(.083,.087,.139),(.132,.017,.11),(.104,-.078,.092)],
             [.026,.034,.028,0],.58,out=(.3,.2,1))
        lock(f,"raven",[(.137,.065,.075),(.15,-.04,.086),(.142,-.164,.105),(.17,-.283,.111)],
             [.039,.034,.026,0],.68,out=(.4,0,1))
        lock(f,"wave",[(.004,.185,.008),(.099,.142,.082),(.17,.111,-.003),(.14,.068,-.123)],
             [.053,.075,.06,0],.54,out=(.3,1,.2))
        lock(f,"gloss",[(.005,.177,.07),(.087,.173,.071),(.15,.116,.077),(.192,.076,.044)],
             [.009,.024,.019,0],.55,out=(.3,1,1))
    f.loft("circlet","gold",[[ (x,y-.055*abs(x)/.19,z) for x,_,z in skull_ring(0,.196,.165,.217)]
           for y in (.117,.141)],"ab")
    with f.at((0,.207,.152),turned(z=90)):
        crescent(f,"gold",.075,.022,open=63)
    jewel((0,.113,.172),.052)
    with f.both_sides():
        with f.at((.136,.074,.152),turned(y=28,z=35)):
            crescent(f,"gold",.028,.009,open=57)
        f.tube("chain","gold",[(.13,.055,.154),(.145,.008,.145)],[.004,.004],n=4)
        f.gem("drop","violet",(.145,.003,.145),(0,1,0),.019,.057,n=5)

# Heavy curls underneath two falls of gauze.
waves(f,["raven","wave","raven","wave","raven"],[
    ((x*.066,.923-abs(x)*.036,-.105+abs(x)*.037),
     (x*.106,.355+abs(x)*.058,-.262+abs(x)*.076),.106-abs(x)*.009,1)
    for x in range(-2,3)],swing=.038,count=6,n=4,thick=1.05)
with f.both_sides():
    lock(f,"wave",[(.14,.861,-.004),(.21,.754,-.044),(.191,.65,-.094),(.263,.529,-.103),(.217,.408,-.126)],
         [.044,.082,.083,.079,0],.81,out=(1,0,0))
    # The near and far falls share the same wind and a light selvedge.
    def veil(rows):
        rings=[]
        for x,y,z,w,dx,dy,dz in rows:
            edge=[np.array([x+w*t*dx,y+w*t*dy,z+w*t*dz+(.014 if i%2 else 0)])
                  for i,t in enumerate((-1,-.85,-.32,.4,.89,1))]
            rings.append(edge+ [v+(0,0,-.006) for v in edge[::-1]])
        # The kit exports double-sided materials, so keep only one face of the gauze.
        f.loft("veil",lambda b,i:"gauze" if i in (0,4) else "veil",rings,"ab")
        name,colors,verts,faces=f.parts.pop()
        keep=[i for i in range(len(faces)) if i%12<5]
        f.parts.append((name,[colors[i] for i in keep],verts,[faces[i] for i in keep]))
    veil([(.151,.90,.123,.019,1,0,0),(.201,.743,.107,.048,1,0,-.32),
          (.265,.618,.056,.059,1,.24,-.48),(.307,.536,-.023,.051,1,.58,-.56),(.296,.464,-.086,.03,1,1,-.56)])
    veil([(.083,.901,-.145,.021,1,0,0),(.148,.802,-.204,.055,1,.05,.28),
          (.193,.665,-.236,.076,1,.18,.52),(.235,.583,-.222,.064,1,.48,.58),(.245,.53,-.171,.032,1,.95,.58)])
f.run()
