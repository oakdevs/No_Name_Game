"""Vanguard with a round sun shield and a windblown blue cloak."""
from kit import *

paints = {
    "skin": ("Skin","#fac09c"), "lip": ("Skin","#923842"),
    "brown": ("Hair","#92542e"), "shade": ("Hair","#603621"),
    "light": ("Hair","#bd7840"), "brow": ("Hair","#532923"),
    "white": ("Cloth","#ffffff"), "dark": ("Cloth","#19182a"),
    "iris": ("Cloth","#3384d9"), "blue": ("Cloth","#365ca7"),
    "deep": ("Cloth","#274584"), "navy": ("Cloth","#192949"),
    "steel": ("Metal","#a7bdd9"), "silver": ("Metal","#dbe8fa"),
    "iron": ("Metal","#7288ab"), "gold": ("Metal","#ffca53"),
    "bronze": ("Metal","#c78022")
}
f = Figure("mini_vanguard", MATTE, paints, max_height=1.10, source="tools/mini_mesh/build_vanguard.py")

boots(f, "deep", "navy", x=.124)
legs(f, "navy", bottom=.218, x=.122, top=.426)
greaves(f, "steel", "iron", "gold", x=.122)
f.rings("coat", ["deep","blue"], [(.305,.184,.142),(.39,.146,.118),(.46,.116,.098)], hide="b")
tiers(f, "fauld", ["steel","iron"], [(.365,.162,.126),(.43,.132,.107),(.466,.12,.1)])
cuirass(f, "steel", "iron")
tabard(f, "deep", "gold", .429, .231, wide=.066, z=(.122,.157))
f.rings("surcoat", "deep", [(.44,.074,.122),(.574,.078,.142),(.64,.076,.12),(.67,.062,.085)], n=8, square=.45, hide="ab")
belt(f, "navy", y=.448, rx=.147, rz=.131, high=.051)
f.stud("buckle", "gold", (0,.45,.148), (0,0,1), .034,.016,8)
neck(f, "skin", "navy")
cloak(f, "blue","deep","gold","navy", [
    (.67,.12,-.09,-.016),(.53,.19,-.14,-.064),(.34,.224,-.22,-.105),
    (.162,.276,-.298,-.155),(.143,.283,-.306,-.157)], folds=6, wave=.033, edge=.06)
# Pull the lower folds toward the shield and lift the windward corner.
cloth = f.parts[-1][2]
fall = np.clip((.58-cloth[:,1])/.44,0,1)**2
cloth[:,1] += fall*(.48*cloth[:,0]**2-.15*cloth[:,0])
cloth[:,0] -= .061*fall
cowl(f,"blue","deep",front=.63,far=.205,near=.163,trim="gold")
for side in (-1,1):
    pauldron(f,"steel","gold",side,size=.92,lames=1)

def sun_badge(pos, size):
    with f.at(pos, scale=size):
        f.tube("roundel","gold",[(0,0,-.014),(0,0,.004)],[.056,.056],n=12)
        f.tube("enamel","deep",[(0,0,0),(0,0,.008)],[.045,.045],n=12)
        star(f,"gold","bronze",(0,0,.009),(0,0,1),6,.045,.019,.014,short=1)

sun_badge((0,.552,.132),1)
hand = (.265,.525,.208)
direction = (.21,1,-.02)
plated_arm(f,"deep","steel","gold","navy",(.218,.449,.071),hand,axis=direction)
with f.at(hand,aimed(direction,(-.25,0,1))):
    sword(f,"silver","gold","navy",length=.474,wide=.044,handle=.135,span=.087,core="iron")
    star(f,"blue","deep",(0,.077,.017),(0,0,1),2,.024,.015,.012)
plated_arm(f,"deep","steel","gold","navy",(-.213,.494,-.014),(-.244,.386,.108),-1,axis=(1,.1,.4))
with f.at(*shield(f,disc(.154,.154,16),"steel","silver","navy",(-.255,.386,.143),(-.46,.15,1),shade="iron")):
    sun_badge((0,0,0),1.56)

with in_head(f,lift=-12,side=6):
    head(f)
    face(f,"iris","brow",frown=.004,open=1.1,size=1.17)
    hair_cap(f,"shade",grow=.018,puff=.009,hairline=.11)
    strands(f,["brown","brown","light","brown","shade"],[
        (-30,14,10,.061),(-24,44,8,.066),(-35,-26,8,.058),
        (-32,-57,2,.055),(5,62,0,.068),
        (40,91,-24,.074),(80,122,-39,.077),(133,158,-48,.072),
        (169,190,-52,.078),(211,222,-44,.073),(245,251,-36,.071),(298,278,-22,.065)])
    with f.both_sides():
        lock(f,"brown",[(.112,.102,.078),(.15,.02,.093),(.16,-.09,.098),(.183,-.21,.112)],
             [.03,.045,.041,0],.65,out=(.6,0,1))
f.run()
