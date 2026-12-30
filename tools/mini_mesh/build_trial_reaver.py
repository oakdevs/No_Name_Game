"""Trial reaver and the common orc anatomy and equipment for the armory."""
from kit import *

PAINTS = {
    "skin": ("Skin","#b9b446"), "shade": ("Skin","#888331"), "scar": ("Skin","#d95c48"),
    "bone": ("Skin","#ffe4ae"), "hair": ("Hair","#37272a"), "light": ("Hair","#543c39"),
    "dark": ("Cloth","#20171d"), "white": ("Cloth","#fff4da"), "iris": ("Cloth","#e23121"),
    "fur": ("Cloth","#ffe0b4"), "under": ("Cloth","#c89974"), "red": ("Cloth","#d43430"),
    "wine": ("Cloth","#96222a"), "hide": ("Cloth","#673a2a"), "strap": ("Cloth","#aa5935"),
    "pants": ("Cloth","#402a28"), "wood": ("Cloth","#563224"),
    "iron": ("Metal","#504751"), "rim": ("Metal","#897986"), "edge": ("Metal","#dad1ca"),
    "gold": ("Metal","#eba54e"), "ruby": ("Metal","#ff3321"), "rust": ("Metal","#b74928")
}

def portrait(f, veteran):
    rows = [(-.17,.075,.135,.03),(-.127,.124,.16,.088),(-.065,.14,.144,.129),
            (.032,.151,.14,.141),(.102,.137,.123,.132),(.15,.09,.08,.09)]
    f.loft("head","skin",[skull_ring(*r) for r in rows],"b")
    big_ears(f,"skin","shade",long=.231,rise=.056,x=.131)
    plain_face(f,"iris","dark",x=.051,y=.002,wide=.032,open=.024,slant=.27,
               frown=.019,thick=.023,round=.016)
    f.rings("snout",["shade","skin","skin"],[
        (-.062,.029,.017,0,.15),(-.046,.045,.031,0,.159),
        (-.028,.033,.028,0,.16),(.018,.013,.012,0,.138)],n=7,hide="ab")
    mouth_line(f,"dark",[(-.09,-.111),(-.048,-.097),(0,-.092),(.048,-.097),(.09,-.111)],.006)
    with f.both_sides():
        f.stud("nostril","shade",(.023,-.048,.181),(.35,-.2,1),.008,.005,n=4)
        f.tube("fang","bone",[(.071,-.112,.144),(.077,-.084,.166),(.07,-.024 if veteran else -.052,.171)],
               [.022,.016,0],n=6,hint=(0,0,1))
        if veteran:
            f.stud("fang","bone",(.042,-.098,.159),(0,1,.4),.011,.032,n=5)
    for s in ([-1,1] if veteran else [-1]):
        for x,y in ([(.169,-.038)] if veteran else [(.17,-.034),(.194,-.008)]):
            f.tube("hoop","edge" if veteran else "gold",
                   [(s*x,y+.026,.008),(s*x,y,.038),(s*x,y-.026,.01),(s*x,y,-.016),(s*x,y+.026,.008)],
                   [.009]*5,n=4,hint=(1,0,0),hide="ab")
    if not veteran:
        stripe(f,"scar",[(-.07,-.025),(-.03,-.019),(.036,-.025),(.089,-.047),(.12,-.077,.001)],"head",.006)
        stripe(f,"scar",[(-.019,-.019),(.0,-.021),(.022,-.026)],"snout",.006)
    hair_cap(f,"hair",grow=.015,hairline=.099,nape=-.102,top=.177)
    wisps(f,["hair","light"],[(a,a+13,45,2,-36,.053,1.06) for a in range(102,260,35)],
          size=(.164,.178,.156))
    if veteran:
        f.loft("band",["dark","iron","rim"],[skull_ring(y,w,z,w) for y,w,z in
               [(.058,.161,.15),(.069,.175,.164),(.118,.171,.155),(.128,.156,.138)]])
        for side in (-1,1):
            f.stud("stud","rim",(side*.163,.084,.024),(side,0,.2),.023,.019,n=4)
        for x in [-.09,0,.09]:
            f.stud("stud","edge",(x,.091,.159),(0,0,1),.024,.018,n=4)
        for i in range(-2,3):
            x=.05*i
            lock(f,"light" if i%2 else "hair",[(x,.117,.102),(x,.162,.086),
                 (x+.027,.19-.013*abs(i),.018),(x+.081,.228-.03*abs(i),-.095)],
                 [.045,.06,.056,0],.68,out=(0,1,.3))
    else:
        wisps(f,["hair","light","hair"],[(a,a-37,80,46,h+4,.058,1.12) for a,h in
              [(-56,4),(-30,14),(-5,18),(19,12),(44,18),(69,3),(95,0)]]
              +[(a,a-20,86,46,16,.065,1.23) for a in range(113,270,33)],
              size=(.17,.183,.16))
        lock(f,"light",[(.093,.142,.035),(.017,.193,.053),(-.125,.211,.083)],[.055,.061,0],.56,out=(0,1,0))

def lower(f,veteran):
    for s in [-1,1]:
        with f.at((s*.135,0,-s*.048),turned(y=s*13)):
            f.rings("boot",lambda b,i: "dark" if b==0 else "rim" if i<3 and b<3 else "hide",
                [(0,.087,.115,0,.022),(.028,.088,.116,0,.022),(.065,.084,.103,0,.018),
                 (.094,.072,.074),(.162,.071,.076)],n=8,square=.76,hide="b")
            f.rings("cuff","hide" if veteran else "fur",[(.121,.085,.088),(.155,.1,.098),
                (.194,.085,.086)],n=8,fold=.06)
            f.rings("thigh"+str(s),"pants",[(.164,.077,.08),(.244,.092,.096),(.405,.098,.107,-s*.046,s*.04)],n=8,hide="ab")
            if not veteran:
                for d in [-1,1]:
                    stripe(f,"strap",[(x,.26+d*x*.74) for x in (-.063,-.032,0,.032,.063)],"thigh"+str(s),.014,.01 if d==1 else .014)
    f.rings("hips","pants",[(.32,.174,.126),(.44,.157,.124)],hide="b")
    belt(f,"pants" if veteran else "dark",y=.435,rx=.178,rz=.15,high=.059)
    tassets(f,"hide" if veteran else "iron","strap",y=.41,rx=.163,rz=.13,
            wide=.059,long=.125 if veteran else .074,skip=(0,4),tip=.003)
    for d in [-1,1]:
        sash(f,["red","bone" if veteran else "red"],[(0,.416,d*.134),(0,.215,d*.163),(0,.196,d*.165)],.067)
    star(f,"edge" if veteran else "ruby","rim" if veteran else "wine",(0,.434,.153),(0,0,1),2,.046,.046,.024)

def limb(f,s,elbow,hand,axis,veteran):
    e,h=np.array(elbow),np.array(hand)
    a=np.array([s*.185,.608,0])
    arm(f,"skin",[a,(a+e)/2,e,e+.38*(h-e)],[.084,.092,.073,.071],n=8)
    if veteran:
        arm(f,"hide",[a+.39*(e-a),a+.57*(e-a)],[.096,.095],n=8,hide="")
    if not veteran:
        arm(f,["red","wine"],[a,a+.46*(e-a),a+.59*(e-a)],[.101,.102,.098],n=8,hide="a")
    f.tube("bracer",["bone","rust","iron"] if veteran else ["rim","iron","rim"],
           [e+t*(h-e) for t in (.08,.23,.61,.73)],[.084,.083,.071,.075],n=8)
    ex,ey,_=frame(h-e)
    for normal in [ex*s,unit(ex*s+ey),ey]:
        f.stud("bracer_stud","edge" if veteran else "rim",e+.42*(h-e)+normal*.07,normal,.016,.014,n=5)
    fist(f,"skin",h,axis,s,1.68,(s*.26,0,1))

def axe(f,hand,axis,veteran):
    # The blade sweeps forward as well as out to clear the ear.
    with f.at(hand,aimed(axis,(.65 if veteran else 1.03,0,1))):
        pole(f,"wood","iron",-.374,.398,.024,bands=(.112,.234))
        if veteran:
            f.rings("wrap","bone",[(.07,.029,.029),(.149,.028,.028)],n=6)
        f.rings("socket",["strap","iron","rim"],[(.229,.04,.04),(.267,.04,.04),
                (.435,.038,.037),(.45,.033,.033)],n=6)
        with f.at(turn=turned(y=180 if veteran else 0),scale=(.82 if veteran else 1,1,1)):
            # Six cross-sections from heel to toe, each with a sharp silver bevel.
            rings=[]
            for y,inner,shoulder,edge in [
                    (.162,.142,.142,.142),(.258,.106,.164,.192),
                    (.313,.023,.183,.215),(.411,.021,.177,.21),
                    (.458,.108,.16,.186),(.51,.142,.142,.142)]:
                t=.021 if shoulder!=edge else 0
                rings.append([(-inner,y,t),(-shoulder,y,t),(-edge,y,0),
                              (-shoulder,y,-t),(-inner,y,-t)])
            f.loft("axe",lambda b,i: ("iron" if veteran else "edge") if i in (1,2) else "rust" if veteran else "iron",rings)
            if veteran:
                star(f,"bone","bone",(-.085,.35,-.022),(0,0,-1),2,.048,.031,.004)
                for y in [.32,.394]:
                    f.stud("stud","edge",(-.143,y,-.021),(0,0,-1),.02,.015,n=4)
            for y in [.32,.39]:
                f.stud("rivet","edge",(-.025,y,.031),(0,0,1),.019,.014,n=4)

def build(veteran=False):
    key="armory_reaver" if veteran else "trial_reaver"
    f=Figure("mini_"+key,MATTE,dict(PAINTS),max_height=1.10,source="tools/mini_mesh/build_"+key+".py")
    lower(f,veteran)
    cuirass(f,"skin" if veteran else "red","shade" if veteran else "wine",
       rows=[(.428,.16,.13),(.506,.176,.142),(.59,.211,.162),(.648,.202,.128),(.693,.117,.09)])
    neck(f,"skin",high=.784)
    fur_mantle(f,"fur","under",wide=.242,deep=.171,first=43,counts=(11,6),drop=.078,width=.062)
    with f.at((0,.855,.047),turned(x=-12,y=-6 if veteran else 7),1.035):
        portrait(f,veteran)
    return f

def trial():
    f=build()
    for back in (True,False):
        stripe(f,"dark",[(0,.45),(0,.506),(0,.59),(0,.647)],"chest",.018,back=back)
        strap(f,"strap",(-.138,.461),(.147,.648),"chest",.034,.018,6,back)
    f.plate("badge","iron",disc(.054,.055,6),(0,.558,.161),(1,0,0),(0,1,.24),.028,.008)
    f.stud("stud","edge",(0,.558,.188),(0,0,1),.024,.014,n=4)
    f.tube("cord","hide",[(-.121,.688,.054),(-.086,.672,.124),(0,.661,.145),
            (.086,.672,.124),(.121,.688,.054)],[.016]*5,n=5,hide="ab")
    for back in [False,True]:
        for x,y in [(-.123,.553),(.077,.503),(.13,.534),(.115,.488)]:
            pos=f.surface_points([(x,y)],"chest",.002,back)[0]
            f.stud("rivet","rim",pos,(x*5,0,-1 if back else 1),.019,.016,n=5)
    for i in range(-2,3):
        x=i*.042
        f.tube("necklace","bone",[(x,.67+.006*abs(i),.134-.006*abs(i)),(x*1.16,.604+.026*abs(i),.181)],
               [.019,0],n=5,hint=(0,0,1))
    pauldron(f,"iron","rim",1,(.211,.637,0),1.29,1,axis=(.59,-.81,0))
    for z in [-.072,0,.072]:
        f.stud("spike","edge",(.281,.686,z),(.57,1,z*6),.036,.103 if not z else .079,n=5)
    hand=(-.264,.534,.192)
    axis=(.006,1,.015)
    limb(f,-1,(-.294,.477,.007),hand,axis,False)
    axe(f,hand,axis,False)
    limb(f,1,(.307,.467,-.048),(.284,.362,.096),(.7,.6,.24),False)
    f.run()

if __name__=="__main__":
    trial()
