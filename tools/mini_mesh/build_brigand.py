"""Brigand with a swept topknot, tusk necklace and a bearded axe."""
from kit import *

paints = {
    "skin": ("Skin","#b2aa4c"), "olive": ("Skin","#847b35"), "scar": ("Skin","#974d39"),
    "hair": ("Hair","#35252b"), "shine": ("Hair","#724a49"),
    "dark": ("Cloth","#211821"), "white": ("Cloth","#fff5da"), "iris": ("Cloth","#ed9b28"),
    "coat": ("Cloth","#8f4932"), "hide": ("Cloth","#ac6340"), "belt": ("Cloth","#56312a"),
    "boot": ("Cloth","#734534"), "pants": ("Cloth","#504046"), "sole": ("Cloth","#392932"),
    "fur": ("Cloth","#d6a888"), "shadow": ("Cloth","#b68164"),
    "iron": ("Metal","#78717e"), "steel": ("Metal","#bcb5bc"), "edge": ("Metal","#ece2d9"),
    "brass": ("Metal","#da9651"),
}
f = Figure("mini_brigand", MATTE, paints, max_height=1.10, source="tools/mini_mesh/build_brigand.py")

for s in (-1,1):
    with f.at((s*.132,0,s*.058),turned(y=17*s)):
        f.rings("boot",["sole","boot","boot","hide","belt"],[
            (0,.084,.112,0,.032),(.027,.084,.112,0,.032),(.074,.079,.105,0,.026),
            (.117,.066,.074),(.192,.081,.085),(.219,.085,.088)],n=8,square=.76)
        f.rings("leg","pants",[(.19,.073,.076),(.265,.086,.09,0,.015),(.39,.092,.09,-s*.05,-s*.04)],n=8,hide="ab")
f.rings("coat",["hide","coat","coat","coat","belt"],[
    (.296,.202,.158),(.32,.197,.154),(.438,.149,.123),(.564,.185,.143),
    (.635,.18,.124),(.684,.11,.094)],n=12)
tabard(f,"boot","hide",.43,.248,.068,z=(.13,.176))
belt(f,"belt","steel",.444,.169,.14,.057)
for back in (False,True):
    strap(f,"belt",(-.139,.627),(.118,.468),"coat",.025,.014,7,back)
    strap(f,"hide",(.139,.627),(-.118,.468),"coat",.022,.017,7,back)
star(f,"steel","iron",(0,.541,.158),(0,0,1),2,.052,.037,.018)
fur_mantle(f,"fur","shadow",wide=.243,deep=.165,first=26,counts=(14,10),drop=.078,width=.07)
standing_collar(f,"coat","brass",.643,.742,.111,.103)
f.tube("cord","belt",[(-.129,.65,.093),(-.086,.627,.151),(0,.603,.159),(.086,.627,.151),(.129,.65,.093)],
       [.011]*5,n=6,hint=(0,0,1),hide="ab")
for i in range(-2,3):
    x=i*.043
    f.stud("fang","white",(x,.603+.006*i*i,.158-.004*i*i),(.12*i,-1,.65),.016,.064,n=5)

hand=(.272,.462,.168)
axis=(-.047,1,.30)
for s,e,h,d in [(1,(.249,.443,-.02),hand,axis),(-1,(-.257,.465,.002),(-.28,.363,.129),(0,.8,.65))]:
    plated_arm(f,"coat","boot","iron","belt",e,h,s,shoulder=(.174,.61,0),axis=d,grip=1.43,thick=1.24)
    pauldron(f,"iron" if s<0 else "coat","steel" if s<0 else "hide",s,at=(.192,.613,.0),size=1.1,lames=1)
for x,y,z in [(-.236,.679,0),(-.214,.661,.06),(-.212,.659,-.06)]:
    f.stud("spike","steel",(x,y,z),(-.55,1,z*7),.032,.083,n=5)

with f.at(hand,aimed(axis,(.33,0,1))):
    pole(f,"hide","belt",-.29,.399,.022,bands=(.172,.27))
    f.rings("socket","iron",[(.278,.042,.041),(.39,.042,.041)],n=8)
    # Sweep the cutting edge around the eye and draw the lower horn back.
    def section(x,y,t):
        return [(max(0,x-.142),.334+(y-.334)*.40,0),(x*.76,y*.76+.334*.24,t),(x,y,0),(x*.76,y*.76+.334*.24,-t)]
    f.loft("axe",lambda b,i: "edge" if i in (1,2) else "iron",[
        section(x,y,t) for x,y,t in [(.108,.458,.008),(.15,.396,.021),(.164,.318,.026),
                                    (.146,.242,.022),(.102,.178,.016),(.033,.125,.006)]])
    f.rings("poll","iron",[(.31,.053,.036),(.369,.053,.036)],n=6)
    for s in (-1,1):
        f.stud("pin","steel",(.077,.332,.012*s),(0,0,s),.013,.015)

with f.at((0,.844,.027),turned(x=-12,y=7),1.02):
    bald_head(f,rows=[(-.158,.071,.123,.023),(-.12,.127,.148,.092),(-.05,.151,.147,.129),
        (.035,.166,.137,.154),(.104,.145,.119,.135),(.15,.094,.078,.094)],ears=False,nose=False)
    plain_face(f,"iris","hair",x=.06,slant=.22,frown=.017,thick=.022,open=.022)
    f.rings("nose",["olive","skin"],[(-.063,.022,.02,0,.148),(-.038,.04,.032,0,.153),(.009,.012,.012,0,.133)],n=6)
    with f.both_sides():
        f.gem("ear","skin",(.169,-.022,0),(.56,1,-.18),.041,.127,n=6)
        f.stud("ear_fold","olive",(.17,-.019,.03),(.3,0,1),.024,.012)
        f.stud("nostril","olive",(.018,-.047,.175),(.2,0,1),.007,.003)
    f.decal("smirk","dark",[(-.08,-.071),(-.055,-.108),(.052,-.102),(.085,-.058),(.026,-.073),(-.04,-.081)],"head",.005)
    f.decal("teeth","white",[(-.057,-.087),(-.045,-.101),(.049,-.095),(.063,-.078)],"head",.009)
    with f.both_sides():
        f.stud("tusk","white",(.061,-.099,.153),(.16,1,.24),.017,.053)
    for s in (-1,1):
        f.decal("scar","scar",[(s*.084,-.055),(s*.127,-.035),(s*.134,-.026)],"head",.008)
    with f.both_sides():
        points=[(.177+.025*np.sin(a),-.075+.026*np.cos(a),.017) for a in np.linspace(0,2*np.pi,9)]
        f.tube("hoop","steel",points,[.007]*9,n=4,hint=(0,0,1),hide="ab")
    f.rings("tie",["hair","iron","hair"],[(.123,.055,.054,0,-.066),(.164,.059,.056,0,-.082),
        (.186,.057,.052,0,-.092),(.2,.047,.048,0,-.106)],n=8)
    for i in range(-2,3):
        lock(f,"hair" if i%2==0 else "shine",[(0,.17,-.09),(.09+i*.024,.231,-.139),
            (.196+i*.029,.198-.02*abs(i),-.215),(.229+i*.036,.091+.024*i,-.242),
            (.19+i*.048,.02+.025*i,-.191)],[.032,.057,.071,.049,0],.68,out=(0,1,-1))
f.run()
