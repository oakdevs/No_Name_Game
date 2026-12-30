"""Orc brigand in a fur harness, carrying a single-bit axe."""
from kit import *

paints = {}
for mat, colours in {
    "Skin": dict(skin="b4b94c", scar="994e42", shadow="808232"),
    "Hair": dict(hair="35232b", sheen="674438"),
    "Metal": dict(iron="777587", steel="bab6c3", edge="eee4d8", stud="ded5ce"),
    "Cloth": dict(red="d82d34", wine="961e2f", hide="824631", tan="b66c43",
                  boot="613933", sole="392931", pants="493138", fur="d5a27e",
                  mink="976451", dark="231921", iris="fba825", white="fff2d6")
}.items():
    paints.update({k:(mat, "#"+v) for k,v in colours.items()})
f = Figure("mini_brigand_1", MATTE, paints, 1.10, "tools/mini_mesh/build_brigand_1.py")

# Split stance, steel toes and turned boot cuffs.
for s in (-1,1):
    with f.at((s*.135,0,s*.044), turned(y=s*14)):
        f.rings("shoe",["sole","steel","boot"],[(0,.084,.117,0,.026),(.032,.085,.117,0,.026),
            (.083,.08,.103,0,.021),(.119,.067,.07)],n=8,square=.7,hide="b")
        f.rings("boot",["boot","tan","hide"],[(.095,.069,.075),(.154,.076,.08),(.158,.093,.096),(.211,.085,.09)],n=8,hide="a")
    f.rings("leg","pants",[(.18,.071,.076,s*.135,s*.044),(.25,.098,.1,s*.124,s*.038),
        (.378,.105,.103,s*.093,0)],n=8,hide="ab")
drape(f,"skirt",["tan","hide","boot","hide"],[
    (.342,.28,.31,.235,.15,.164),(.36,.30,.33,.23,.149,.16),
    (.388,.35,.375,.209,.143,.15),(.392,.351,.38,.222,.15,.16),(.422,.422,.422,.175,.14,.14)],n=14,hide="b")
for s in (-1,1):
    sash(f,"red" if s>0 else "wine",[(s*.038,.412,.138),(s*.042,.324,.165),(s*.052,.267-s*.02,.176)],[.034,.042,.046],tip=.036)
    f.stud("button","red",(s*.163,.331,.107),(s*.6,.2,1),.023,.018)
f.rings("belly","skin",[(.397,.172,.126),(.483,.187,.151),(.578,.202,.149),
    (.637,.182,.124),(.701,.095,.091)],n=14,hide="ab")
f.rings("belt",["wine","red","wine","red"],[(.39,.184,.148),(.401,.193,.153),(.426,.19,.158),(.431,.196,.158),(.454,.19,.152)],n=12)
buckle(f,"steel","boot",(0,.422,.148),(.05,.038))
for back in (True,False):
    for s in (-1,1):
        strap(f,"hide",(s*.14,.635),(-s*.15,.466),"belly",.028,.015,6,back)
    f.stud("boss","steel",(0,.557,-.16 if back else .16),(0,0,-1 if back else 1),.042,.02,5)
neck(f,"skin")
fur_mantle(f,"fur","mink",y=.662,wide=.248,deep=.178,counts=(14,8),width=.071,first=35)
for i in range(-2,3):
    x=i*.044
    z=.153-i*i*.009
    y=.605+i*i*.008
    if i<2:
        f.tube("cord","boot",[(x,y,z),(x+.044,.605+(i+1)**2*.008,.153-(i+1)**2*.009)],[.011]*2,n=5)
    f.tube("tooth","white",[(x,y,z),(x,y-.022,z+.016),(x*.88,y-.066+abs(i)*.009,z+.029)],[.012,.017,0],n=5)
hand=(-.297,.37,.205)
axis=(.014,1,.23)
for s,h,e in [(-1,hand,(-.277,.433,.018)),(1,(.267,.344,.128),(.289,.461,-.016))]:
    h,e=np.array(h),np.array(e)
    d=h-e
    a=np.array([s*.196,.61,0])
    arm(f,"skin",[a,a*.52+e*.48,e,e+d*.42,h],[.081,.084,.073,.076,.044],n=7)
    f.tube("band","red",[a+(e-a)*t for t in (.43,.62)],[.098,.093],n=7)
    f.tube("bracer",["tan","hide","tan"],[e+d*t for t in (.32,.4,.68,.76)],[.081,.08,.068,.067],n=8)
    for v in ((s,0,0),(s*.58,-.75,.47)):
        f.stud("rivet","steel",e+d*.53+unit(v)*.064,v,.016,.015)
    fist(f,"skin",h,axis if s<0 else (0,.75,.65),s,1.59,(s*.42,-.22,1))
    pauldron(f,"iron" if s<0 else "hide","steel" if s<0 else "tan",s,(.209,.62,0),1.24,0)
    for z in (-.075,0,.075):
        f.stud("spike" if s<0 else "stud","steel", (s*(.256-abs(z)*.46),.683-abs(z)*.31,z),
               (s*(.19+abs(z)*3),1,z*6),.036 if s<0 else .021,(.137-abs(z)*.5) if s<0 else .042)
with f.at(hand,aimed(axis,(.69,0,1))):
    pole(f,"tan","iron",-.294,.41,.023,bands=(.073,.239))
    f.rings("socket","iron",[(.272,.039,.036),(.388,.04,.036)],n=7)
    # The beard of the axe sweeps back toward the haft.
    f.loft("bit", lambda band,side: "edge" if side in (1,2) else "iron", [
        [(root,y,t),(rim,y,t*.59),(edge,y,0),(rim,y,-t*.59),(root,y,-t)]
        for y,root,rim,edge,t in [
            (.187,-.061,-.061,-.061,0),(.26,-.065,-.101,-.133,.016),
            (.306,-.005,-.11,-.143,.026),(.382,-.005,-.1,-.132,.026),
            (.417,-.073,-.083,-.114,.012),(.449,-.082,-.082,-.082,0)]])
    for z in (-1,1):
        for x in (-.045,-.091):
            f.stud("pin","iron",(x,.342,z*.02),(0,0,z),.012,.008)

with f.at((0,.803,.042),turned(x=-12,y=-7),1.06):
    bald_head(f,rows=[(-.162,.074,.121,.04),(-.117,.125,.148,.088),(-.042,.145,.137,.125),
        (.04,.153,.137,.147),(.109,.132,.112,.136),(.155,.084,.068,.09)],ears=False,nose=False)
    big_ears(f,"skin","shadow",.209,.051,.91)
    with f.at((0,0,-.023)):
        earrings(f,"steel",-.063,.025)
    plain_face(f,"iris","hair",x=.052,open=.02,wide=.031,slant=.20,frown=.014,thick=.018)
    f.rings("nose",["shadow","skin"],[(-.065,.019,.015,0,.143),(-.04,.036,.03,0,.15),(.005,.014,.009,0,.132)],n=6)
    for s in (-1,1):
        f.decal("scar","scar",[(s*.084,-.064),(s*.124,-.039),(s*.133,-.029),(s*.094,-.047)],"head",.008)
        f.tube("tusk","white",[(s*.054,-.109,.146),(s*.057,-.087,.165),(s*.051,-.051,.179)],[.014,.015,0],n=6)
    f.decal("mouth","dark",[(-.076,-.08),(-.047,-.106),(.045,-.1),(.082,-.065),(.025,-.074)],"head",.007)
    f.decal("teeth","white",[(-.059,-.085),(-.04,-.098),(.044,-.094),(.065,-.073)],"head",.011)
    f.tube("tie",["hair","boot","hair"],[(0,.149,-.02),(0,.183,-.031),(0,.2,-.05),(0,.213,-.062)],[.062,.041,.045,.05],n=8)
    for i in range(-2,3):
        x=i*.042
        lock(f,"hair" if i%2==0 else "sheen",[(0,.193,-.047),(x*.57,.248-abs(x)*.44,-.107),
            (x,.22-abs(x)*.5,-.196),(x*1.2,.128-abs(x)*.80,-.251),(x*1.32,.043-abs(x)*.4,-.177)],
            [.032,.05,.054,.04,0],.81,out=(1,.1,0),n=5)
f.run()
