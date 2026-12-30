"""Night ranger, silver-haired archer of the crescent moon."""
from kit import *

paints = {
    "skin": ("Skin","#ffddcf"), "blush": ("Skin","#e9939a"), "lip": ("Skin","#8c334d"),
    "white": ("Cloth","#fffaff"), "dark": ("Cloth","#16162f"), "iris": ("Cloth","#5362c5"),
    "hair": ("Hair","#eef7ff"), "shadow": ("Hair","#b3c7e8"),
    "midnight": ("Cloth","#233356"), "blue": ("Cloth","#415780"), "ink": ("Cloth","#182844"),
    "teal": ("Cloth","#398296"), "sea": ("Cloth","#295669"), "edge": ("Cloth","#75bfd0"),
    "silver": ("Metal","#d9edff"), "steel": ("Metal","#7294c2"), "gold": ("Metal","#f7b856"),
    "bowwood": ("Cloth","#506ba0"), "shaft": ("Cloth","#cf924f"), "string": ("Cloth","#e5f6ff")
}
f = Figure("mini_night_ranger", MATTE, paints, max_height=1.10, source="tools/mini_mesh/build_night_ranger.py")

# A forward step, with the quiver slung over the trailing foot.
for s in (-1,1):
    with f.at((s*.122,0,s*.038),turned(y=s*13)):
        f.rings("boot",["ink","blue","blue","midnight","teal","edge","sea"],[
            (0,.07,.1,0,.022),(.026,.07,.1,0,.022),(.062,.066,.089,0,.02),
            (.096,.053,.061),(.114,.056,.061),(.201,.066,.072,0,.012),
            (.222,.075,.079,0,.015),(.249,.073,.076,0,.016)],8,square=.8)
        f.rings("leg","midnight",[(.24,.056,.059,0,.018),(.28,.063,.069,0,.022),
            (.33,.057,.06,-s*.032,-s*.031),(.398,.054,.058,-s*.063,-s*.039)],8,hide="ab")
        f.tube("knee",["sea","edge","sea"],[(0,.25,z) for z in (.05,.083,.093,.099)],
               [.047,.054,.043,.038],8)
f.rings("tunic",["ink","teal","sea","teal","teal","sea"],[
    (.304,.189,.135),(.332,.184,.133),(.439,.113,.093),(.497,.114,.094),
    (.567,.142,.114),(.632,.139,.098),(.681,.08,.07)],12,hide="b")
tabard(f,"blue","silver",.433,.251,.066,z=(.094,.163),rim=.009)
belt(f,"ink",y=.438,rx=.133,rz=.11,high=.057)
f.tube("clasp","silver",[(0,.438,.102),(0,.438,.125)],[(.039,.024),(.034,.02)],8)
f.plate("bib","midnight",[(-.068,0),(.068,0),(.079,.144),(-.079,.144)],(0,.46,.092),(1,0,0),(0,1,.115),.018)
with f.both_sides():
    stripe(f,"edge",[(.059,.466),(.071,.596)],"bib",wide=.006)
with f.at((0,.542,.12),turned(x=-6,z=90)):
    crescent(f,"silver",.039,.014,49)
cloak(f,"blue","midnight","teal","ink",[(.65,.162,-.097,.008),(.512,.18,-.151,-.056),
    (.303,.226,-.206,-.105),(.153,.265,-.267,-.162),(.133,.27,-.276,-.166)],folds=6,wave=.024)
quiver(f,"sea","steel","shaft","silver",(-.205,.699,-.162),(-.57,1,-.025),.328,.055,4)
neck(f,"midnight")
cowl(f,"teal","sea",.607,.61,.55,.201,.165,.17,.727,trim="edge")

left=(.344,.522,.201)
right=(-.25,.425,.152)
bow_axis=(.165,1,.112)
arrow_axis=(-.235,1,-.14)
for s,e,h,axis in [(1,(.257,.495,.058),left,bow_axis),(-1,(-.199,.493,-.04),right,arrow_axis)]:
    e=np.array(e)
    d=np.array(h)-e
    arm(f,["blue","midnight","midnight"],[(s*.117,.619,0),e,e+d*.46,e+d*.815],[.067,.054,.043,.033])
    f.tube("bracer",["edge","teal","sea"],[e+d*t for t in (.09,.21,.59,.714)],[.059,.058,.047,.049],7)
    fist(f,"ink",h,axis,s,1.26)
    pauldron(f,"midnight","steel",s,size=.82,lames=0)
with f.at(left,aimed(bow_axis,(.18,0,1))):
    with f.swapped():
        bow(f,"bowwood","ink","string",up=.512,down=.454,deep=.124,wide=.026,bands="steel",tips="silver")
with f.at(right,aimed(arrow_axis)):
    f.tube("arrow","shaft",[(0,-.215,0),(0,.246,0)],[.01,.01],6)
    spear_head(f,"silver","steel",.23,.101,.034)
    for angle in (0,90):
        with f.at(turn=turned(y=angle)):
            blade(f,"edge",[(-.031,-.23),(0,-.208),(.031,-.23),(.026,-.157),(0,-.128),(-.026,-.157)],.005)

with f.at((0,.856,.027),turned(x=-13,y=8,z=-3),1.0):
    head(f,ears=False)
    face(f,"iris","dark",open=1.18,slant=.19,frown=.005,size=1.19)
    with f.both_sides():
        f.decal("cheek","blush",oval(.084,-.056,.019,.009,8),"head",.006)
    hood(f,"sea","midnight","teal","ink",wide=.193,near=.139,open_wide=.15,open_top=.148,peak=.014)
    f.loft("fringe","shadow",[skull_ring(y,w,z,.072) for y,w,z in [
        (.068,.106,.14),(.116,.11,.138),(.156,.052,.124)]])
    with f.both_sides():
        lock(f,"shadow",[(.093,.092,.11),(.119,.026,.124),(.124,-.102,.152),(.14,-.196,.16)],
             [.031,.032,.027,0],.6,out=(.5,0,1))
        lock(f,"hair",[(.065,.114,.122),(.106,.061,.143),(.126,-.026,.138),(.145,-.183,.171)],
             [.03,.038,.024,0],.54,out=(.4,0,1))
    for points,w in [
        ([(-.083,.109,.111),(-.038,.115,.145),(.005,.086,.158),(.04,.009,.155)],.046),
        ([(0,.137,.112),(.046,.112,.139),(.079,.084,.154),(.084,.023,.153)],.043),
        ([(-.018,.131,.11),(-.068,.101,.143),(-.09,.065,.153),(-.111,-.003,.147)],.035)]:
        lock(f,"hair",points,[.028,w,w*.78,0],.49,out=(0,0,1))
    with f.at((-.119,.127,.133),turned(x=-19,y=-22,z=18)):
        f.tube("badge","midnight",[(0,0,-.026),(0,0,.019)],[.047,.048],10)
        with f.at((0,0,.022),turned(z=24)):
            crescent(f,"silver",.035,.009,51)
    star(f,"silver","steel",(0,.187,.144),(0,.24,1),4,.029,.011,.014)
f.run()
