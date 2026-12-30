"""Scarlet guard. Local dimensions in millimetres."""
from kit import *

paints = {
    "ivory": ("Skin", "#f4dfbf"), "bone": ("Skin", "#dac29f"), "umber": ("Skin", "#987558"),
    "ink": ("Cloth", "#211627"), "red": ("Cloth", "#b62d31"), "ruby": ("Cloth", "#84202c"),
    "wine": ("Cloth", "#531c29"), "strap": ("Cloth", "#452c31"), "oak": ("Cloth", "#934431"),
    "iron": ("Metal", "#9b8780"), "edge": ("Metal", "#dfbd92"), "steel": ("Metal", "#d6e4f7"),
    "blue": ("Metal", "#8795af"), "shade": ("Metal", "#554e58"), "fire": ("Spark", "#ff5709"), "hot": ("Spark", "#ffeca9"),
}
f = Figure("mini_skeleton_warrior", {**MATTE, "Spark": (None,0,.4,.65)}, paints, 1.1,
           "tools/mini_mesh/build_skeleton_warrior.py")

def skull():
    # A broad frontal plane narrows sharply under the cheekbones.
    rows = [(-111,79,136,34),(-65,104,148,94),(-36,153,149,135),
            (34,180,149,158),(98,169,141,149),(151,132,109,119),
            (182,75,62,71),(190,44,42,44)]
    f.loft("skull","ivory",[[p*1000 for p in skull_ring(*(v/1000 for v in row))] for row in rows])
    with f.both_sides():
        with f.at((57,0,149),turned(z=7)):
            f.loft("orbit",["bone","ivory","umber","ink"],[
                [(x,y,z) for x,y in oval(0,0,r,r*.96,12)]
                for z,r in [(-34,60),(2,54),(8,47),(5,44),(1,38)]])
            f.rings("flame","fire",[(-18,5,4,-3,6),(-4,16,9,-3,7),(8,14,8,-3,7),(17,4,3,-3,6)],8)
            f.stud("spark","hot",(-6,4,15),(0,0,1),6,4)
        f.gem("cheek","ivory",(105,-48,112),(1,.35,-.65),23,92)
        f.decal("nose","ink",[(0,-39),(22,-71),(8,-71),(0,-64)],"skull",3)
    f.rings("jaw","bone",[(-155,61,43,0,78),(-142,87,62,0,77),(-104,89,58,0,67)],10,square=.74)
    f.rings("smile","ink",[(-137,72,16,0,131),(-94,85,20,0,131),(-83,82,17,0,130)],10,square=.6)
    for i in range(-2,3):
        x = 29*i
        f.rings("tooth","ivory",[(-125+3*i*i,10,8,x,150-i*i),(-119+3*i*i,12,10,x,150-i*i),
                                (-83+2*i*i,13,11,x,143-i*i)],6,square=.65)
    f.emblem("crack","umber",[(-63,170),(-25,119),(-49,103),(-19,64),(-35,102),(-10,117)],"skull",4)

with f.at(scale=.001):
    for s in (-1,1):
        with f.at((s*112,0,s*41),turned(y=s*12)):
            f.rings("boot",["strap","shade","iron"],[(0,78,112,0,27),(24,79,113,0,27),
                    (64,76,100,0,17),(105,57,60)],8,square=.7)
            f.rings("greave",["edge","iron","shade","iron"],[(88,66,70),(104,66,71),
                    (213,75,79,0,14),(228,74,79,0,15),(259,66,63,0,16)],8)
            f.tube("leg","strap",[(0,224,16),(-s*42,400,0)],[59,69],8,hide="ab")
            f.gem("knee","edge",(0,253,69),(0,1,0),49,109,6)
    f.rings("coat",["ruby","red","red","ruby"],[(310,171,140),(436,121,104),
            (517,131,107),(606,155,115),(659,77,64)],12)
    for s in (-1,1):
        stripe(f,"edge",[(s*65,442),(s*58,517),(s*89,606)],"coat",6,5)
    f.rings("belt","strap",[(407,141,119),(460,135,117)],12)
    f.gem("buckle","edge",(0,435,117),(1,0,0),27,81,8)
    sash(f,"red",[(0,417,111),(0,328,145),(0,250,157)],[64,80,82],13,tip=44)
    for s in (-1,1):
        with f.at((s*131,415,0),turned(y=s*58,z=s*18)):
            f.plate("hip","iron",[(-68,0),(66,0),(81,-111),(-81,-111)],(0,0,-10),(1,0,0),(0,1,0),23,6,hide="")
    f.rings("gorget",["shade","iron"],[(622,114,100),(654,111,99),(699,72,69)],10)
    f.rings("neck","bone",[(626,58,54),(762,48,51)],8)
    drape(f,"collar",["shade","iron","edge","shade"],[(572,594,511,180,125,152),
        (590,612,551,211,132,166),(621,693,719,232,140,177),
        (637,707,731,221,132,166),(616,657,681,94,72,78)],14)
    f.stud("seal","edge",(0,531,105),(0,0,1),48,14,12)
    f.stud("inset","wine",(0,531,114),(0,0,1),36,11,12)
    f.gem("drop","edge",(0,531,126),(0,1,0),16,58,6)
    with f.at((0,822,24),turned(-16,6,-3)):
        skull()

    # Torn half cape behind the shield, blown away from the rear foot.
    folds=[]
    for y,w,x,z in [(636,98,-67,-98),(467,123,-101,-158),(339,137,-135,-212),(136,150,-164,-259)]:
        row=[(x+w*t,y+(0,66,133,95,43,0,68,113,76)[i]*(y==136),
              z+53*t*t+14*(i%2)) for i,t in enumerate(np.linspace(-1,1,9))]
        folds.append(row+[np.array(a)+(0,0,13) for a in row[::-1]])
    f.loft("cloak",lambda b,i:"wine" if i>=8 else "ruby" if i%2 else "red",folds,"ab")
    hem = folds[-1]
    for i in range(8):
        f.add("hem","ruby",[hem[i],hem[i+1],hem[-2-i],hem[-1-i],folds[-2][i]],
              [(0,1,2,3),(1,0,4),(2,1,4),(3,2,4),(0,3,4)], [1,2,3,4])

    # Sword raised on the class icon's right. Shield carried low and angled out.
    for s,elbow,hand in [(-1,(-219,462,-32),(-232,382,113)),(1,(222,483,2),(277,543,158))]:
        e,h=np.array(elbow),np.array(hand)
        arm(f,"red",[(s*140,603,0),e,h],[58,52,30],8)
        f.tube("bracer",["edge","iron","shade"],[e+(h-e)*t for t in (.03,.15,.69,.81)],[60,58,47,48],7)
        axis=(.19,1,.14) if s==1 else (0,1,0)
        with f.at(hand,scale=1000):
            fist(f,"wine",(0,0,0),axis,s,1.3)
        if s==1:
            with f.at(hand,aimed(axis,(.38,0,1)),1000):
                sword(f,"steel","edge","strap",.454,.042,.015,.136,.098,"blue")
                star(f,"iron","shade",(0,.078,.017),(0,0,1),2,.036,.025,.013)
        else:
            with f.at(scale=1000):
                with f.at(*shield(f,disc(.164,.164,16),"red","edge","oak",(-.248,.386,.153),(-.48,.18,1),.21)):
                    f.stud("boss","iron",(0,0,0),(0,0,1),.088,.038,10)
                    star(f,"edge","ivory",(0,0,.032),(0,0,1),4,.054,.025,.015)
                    for x,y in oval(0,0,.149,.149,8):
                        f.stud("rivet","shade",(x,y,-.011),(0,0,1),.011,.009,5)
f.run()
