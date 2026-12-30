"""Berserker in a horned iron helm with a long-hafted axe."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#99b74f"), "shade": ("Skin", "#738e37"), "tusk": ("Skin", "#fff2d2"),
    "lip": ("Skin", "#512b32"), "brow": ("Hair", "#392732"), "hair": ("Hair", "#4a3033"),
    "red": ("Skin", "#ce4235"), "dark": ("Cloth", "#201922"), "white": ("Cloth", "#fffffa"),
    "iris": ("Cloth", "#ff8527"), "oxblood": ("Cloth", "#87382d"), "wine": ("Cloth", "#592827"),
    "leather": ("Cloth", "#523736"), "fur": ("Cloth", "#b19570"), "umber": ("Cloth", "#896b50"),
    "shaft": ("Cloth", "#916046"), "iron": ("Metal", "#52596e"), "steel": ("Metal", "#838ea9"),
    "edge": ("Metal", "#e4eafa"), "gold": ("Metal", "#ebb44d"), "horn": ("Metal", "#332d3d"),
}
f = Figure("mini_berserker", MATTE, PAINTS, max_height=1.10, source="tools/mini_mesh/build_berserker.py")

boots(f,"leather","dark",x=.132,wide=.084)
legs(f,"wine",bottom=.21,top=.42,x=.129,radii=(.071,.082,.082))
greaves(f,"iron","steel","gold",x=.13,wide=.075)
f.rings("tunic",["wine","oxblood"],[(.288,.192,.146),(.318,.19,.144),(.45,.143,.116)],n=12,hide="b")
tassets(f,"iron","steel",rx=.146,rz=.12,y=.439,wide=.059,long=.094,skip=(0,4))
tabard(f,"wine","gold",.419,.224,wide=.07,z=(.126,.158))
cuirass(f,"oxblood","wine",rows=[(.43,.142,.117),(.505,.151,.123),(.58,.18,.137),
                                (.634,.163,.12),(.67,.09,.08)])
with f.both_sides():
    stripe(f,"iron",[(.087,.46),(.094,.505),(.109,.58),(.118,.633)],"chest",.022,.008)
belt(f,"dark",rx=.154,rz=.13,high=.056)
f.stud("buckle","gold",(0,.445,.134),(0,0,1),.039,.018,8)
f.stud("boss","gold",(0,.55,.13),(0,.03,1),.055,.019,10)
f.stud("enamel","wine",(0,.55,.138),(0,.03,1),.04,.018,10)
star(f,"gold","gold",(0,.55,.152),(0,0,1),2,.031,.014,.009)
neck(f,"skin","wine",.76)
fur_mantle(f,"fur","umber",y=.623,wide=.257,deep=.154,first=31,counts=(16,12),width=.06)
plated_arm(f,"oxblood","iron","gold","leather",(-.257,.472,0),(-.292,.344,.096),-1,
           shoulder=(.174,.602,0),axis=(.86,.3,.22),out=(-.25,-.65,1),thick=1.22,grip=1.45)
hand = (.278,.526,.169)
axis = (.054,1,.04)
plated_arm(f,"oxblood","iron","gold","leather",(.26,.436,.005),hand,
           shoulder=(.174,.602,0),axis=axis,thick=1.22,grip=1.45)
with f.at(hand,aimed(axis,(-1,0,-.66))):
    pole(f,"shaft","iron",-.523,.461,.022,bands=(.242,))
    f.rings("socket",["iron","leather","iron"],[(.258,.032,.032),(.28,.038,.038),
            (.416,.038,.038),(.45,.034,.034)],8)
    f.stud("pin","gold",(0,.35,-.035),(0,0,-1),.026,.014,8)
    # Flared axe cheek and curved cutting edge.
    def section(x,low,high,t):
        mid = (low+high)/2
        bow = min(0, x)*.11
        return [(x,low,t),(x+bow,mid,t),(x,high,t),
                (x,high,-t),(x+bow,mid,-t),(x,low,-t)]
    f.loft("axe",["iron","iron","steel","edge"],[
        section(.021,.294,.405,.028),section(-.054,.303,.418,.025),
        section(-.121,.261,.455,.022),section(-.146,.22,.488,.016),
        section(-.187,.198,.508,.002)])
    spear_head(f,"steel","iron",.445,.074,.028,.02)

JAW = ((-.161,.069,.117,.032),(-.122,.107,.146,.078),(-.052,.146,.143,.128),
       (.035,.151,.138,.145),(.105,.14,.127,.133),(.15,.095,.086,.098))
with f.at((0,.852,.037),turned(-10,-6),1.04):
    bald_head(f,rows=JAW,ears=False,nose=False)
    plain_face(f,"iris","brow",open=.027,round=.016,wide=.034,thick=.021,frown=.006,slant=.14)
    f.stud("nose","shade",(0,-.045,.14),(0,.25,1),.031,.034,5)
    grin(f,"lip",wide=.056,y=-.089,deep=.035)
    with f.both_sides():
        for a,b,c,d in [((.071,-.036),(.088,-.02),(.085,-.064),(.076,-.076)),
                        ((.088,-.02),(.129,.004),(.127,-.042),(.085,-.064))]:
            f.decal("warpaint","red",[a,b,c,d],"head",.009)
        lock(f,"tusk",[(.063,-.11,.123),(.069,-.089,.162),(.061,-.035,.173)],
             [.018,.023,0],.86,out=(0,0,1),n=6)
        lock(f,"hair",[(.137,.068,.05),(.152,-.023,.052),(.115,-.123,.066)],
             [.044,.052,0],.65)
    f.loft("helmet",["gold","gold","iron","iron","iron"],[skull_ring(*r) for r in [
        (.055,.161,.153,.157),(.061,.173,.164,.17),(.083,.171,.161,.169),
        (.126,.151,.138,.151),(.17,.109,.098,.113),(.196,.047,.044,.05)]])
    # Overlapping plates protect the nape under the gold rim.
    def guard(y, radius):
        arc = [np.array((np.sin(a),0,-np.cos(a))) for a in np.linspace(-1.41,1.41,9)]
        return [(0,y,0)+d*radius for d in arc]+[(0,y,0)+d*(radius-.023) for d in arc[::-1]]
    f.loft("nape",["iron","steel","iron","steel"],[
        guard(.063,.169),guard(.001,.182),guard(-.012,.182),
        guard(-.079,.156),guard(-.093,.155)])
    star(f,"steel","iron",(0,.065,.166),(0,0,1),2,.069,.046,.036)
    with f.both_sides():
        f.plate("cheek","iron",[(-.047,.066),(.048,.066),(.042,-.064),(-.024,-.105),(-.05,-.061)],
                (.145,0,.016),(.18,0,-1),(0,1,0),.033,.01,hide="")
        f.tube("horn",["horn","horn","horn","horn"],
               [(.125,.081,-.03),(.207,.099,-.031),(.265,.161,-.03),(.29,.21,-.02),(.284,.243,-.024)],
               [.053,.061,.044,.022,0],n=7,hint=(0,0,1))
        f.stud("rivet","gold",(.204,.102,.025),(.1,0,1),.021,.019)
f.run()
