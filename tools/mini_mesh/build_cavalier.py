"""Cavalier with a plumed sallet and a streaming lance pennon."""
from kit import *
from build_paladin import mount, PAINTS

colors = dict(PAINTS,
    coat=("Hair","#c48756"), shade=("Hair","#9e603e"), hair=("Hair","#733722"),
    highlight=("Hair","#ae5a30"), iris=("Cloth","#2263cc"), skin=("Skin","#ffbd90"),
    azure=("Cloth","#5989ed"), wood=("Cloth","#995032"), plate=("Metal","#c9c4d6"))
f = Figure("mini_cavalier", MATTE, colors, source="tools/mini_mesh/build_cavalier.py")


def sallet():
    f.loft("sallet",["gold","shadow","plate","plate","plate"],[
        skull_ring(y,w,z,b,.029,o) for y,w,z,b,o in (
        (-.076,.158,.12,.15,True),(-.065,.156,.12,.15,True),(.036,.15,.14,.145,True),
        (.106,.14,.129,.126,False),(.167,.098,.086,.084,False),(.195,.045,.035,.04,False))])
    with f.both_sides():
        f.plate("ear_guard","plate",[(-.073,-.108),(-.038,.034),(.025,.055),(.082,-.092),(.025,-.078)],
                (.147,0,.014),(.37,0,-1),(0,1,0),.025,hide="")
        f.stud("rivet","gold",(.184,-.01,.016),(1,0,0),.023,.015)
    f.tube("peak","gold",[(.179*np.sin(a),.038+.081*np.cos(a),.188*np.cos(a))
           for a in np.linspace(-1.38,1.38,7)],[(.022,.018)]*9,n=5)
    f.rings("socket",["bronze","gold"],[(.186,.045,.045),(.21,.047,.047),(.229,.038,.038)],n=6)
    for x,h,z,y,c in [(0,.314,-.305,.038,"blue"),(.058,.309,-.262,.011,"azure"),
                      (-.058,.302,-.26,.018,"azure"),(.114,.258,-.205,-.016,"blue"),(-.118,.259,-.206,-.024,"fold")]:
        lock(f,c,[(0,.214,0),(x*.65,h,-.033),(x,h-.024,z*.58),(x*1.23,y+.103,z),(x,y,z+.022)],
             [.022,.057,.072,.051,0],.78,out=(0,1,-.86),name="plume")


def curls():
    with f.both_sides():
        lock(f,"hair",[(.072,.106,.11),(.127,.067,.136),(.117,-.014,.117),(.087,-.056,.119)],
             [.038,.045,.029,0],.74,out=(1,0,1))
        lock(f,"highlight",[(.045,.106,.144),(.109,.069,.157),(.15,.032,.138),(.209,.083,.122)],
             [.019,.038,.028,0],.8,out=(0,0,1))
        for a in (.52,1.22):
            x,z=.147*np.sin(a),-.149*np.cos(a)
            lock(f,"hair" if a!=.52 else "highlight",[(x,-.036,z),(x,-.105,z),(x*1.13,-.15,z*1.11),
                  (x*1.37,-.114,z*1.32)],[.052,.061,.034,0],.77,out=(x,0,z))
    lock(f,"hair",[(-.04,.116,.14),(-.027,.075,.167),(.012,.035,.168),(.054,.074,.163)],
         [.025,.035,.024,0],.69,out=(0,0,1))


mount(f,-1,"ivory")
with in_saddle(f):
    riding_legs(f,"navy","plate","gold","leather","shadow")
    cuirass(f,"plate","shadow",rows=((.386,.14,.11),(.46,.12,.1),(.575,.155,.122),(.632,.14,.102),(.68,.08,.07)))
    belt(f,"leather","gold")
    strap(f,"blue",(.099,.608),(-.089,.469),"chest",wide=.025,steps=4)
    for x,y,u,v in ((.082,.617,.034,.575),(.034,.575,-.033,.515),(-.033,.515,-.079,.462)):
        f.decal("back_strap","blue",[(x-.03,y),(x+.03,y),(u+.03,v),(u-.03,v)],"chest",.013,True)
    for s in (-1,1):
        pauldron(f,"plate","gold",s,lames=1,size=1.1)
        f.stud("sapphire","blue",(s*.191,.679,.052),(s*.5,.65,.5),.041,.027)
    cowl(f,"blue","fold",back=.546)
    neck(f,"navy",high=.762)
    f.stud("brooch","gold",(0,.623,.12),(0,.2,1),.042,.016,n=8)
    f.stud("enamel","blue",(0,.625,.132),(0,.2,1),.029,.011,n=8)
    hand = (-.285,.527,.157)
    axis = (-.115,1,.468)
    plated_arm(f,"navy","plate","gold","leather",(-.244,.484,-.036),hand,-1,axis=axis,grip=1.28)
    with f.at(hand,aimed(axis,(-.09,0,1))):
        pole(f,"wood","gold",-.391,.498,.021,bands=(.478,))
        spear_head(f,"steel","shadow",.493,long=.212,wide=.058,thick=.029)
        for s,c in ((1,"azure"),(-1,"blue")):
            lock(f,c,[(0,.46,0),(-.065,.414,-.04),(-.097,.322,-.037),(-.122+s*.04,.119+s*.041,-.052)],
                 [.021,.046,.044,0],.22,out=(.3,.12,1),name="pennon")
    plated_arm(f,"navy","plate","gold","leather",(.243,.494,-.008),(.113,.515,.154),axis=(.4,1,.2))
    with f.at((0,.869,.028),turned(x=-13,y=10),1.03):
        head(f,ears=False)
        plain_face(f,"iris","brow",open=.025,round=.016,wide=.035,frown=.014,thick=.019,slant=.16)
        grin(f,"lip",wide=.044,deep=.016)
        sallet()
        curls()
f.run()
