"""Winged paladin on a chestnut charger."""
from kit import *

PAINTS = {
    "skin": ("Skin", "#f5b58a"), "lip": ("Skin", "#773928"),
    "hair": ("Hair", "#422925"), "brow": ("Hair", "#301b1a"),
    "coat": ("Hair", "#a85e3e"), "shade": ("Hair", "#87432e"),
    "mane": ("Hair", "#412929"), "mane_light": ("Hair", "#634039"),
    "muzzle": ("Hair", "#653f39"), "hoof": ("Cloth", "#392f35"),
    "plate": ("Metal", "#dfdee7"), "steel": ("Metal", "#fffaf6"),
    "shadow": ("Metal", "#9998b0"), "gold": ("Metal", "#ffc352"),
    "bronze": ("Metal", "#c57a21"), "blue": ("Cloth", "#284fad"),
    "fold": ("Cloth", "#1c3785"), "navy": ("Cloth", "#202540"),
    "ivory": ("Cloth", "#fff1cd"), "leather": ("Cloth", "#6c3927"),
    "dark": ("Cloth", "#191526"), "white": ("Cloth", "#ffffff"),
    "iris": ("Cloth", "#954b21"),
}


def mount(f, stride, trim):
    horse(f, "coat", "shade", "mane", "hoof", "muzzle", "dark", "mane_light")
    # Move each hoof with its fetlock. Bend the raised foreleg forward at the knee.
    for name, _, points, _ in f.parts:
        if name not in ("horse_leg", "hoof"):
            continue
        x, _, z = points.mean(axis=0)
        lead = x * stride > 0
        for p in points:
            t = max(0, 1 - p[1] / .33)
            if z > 0 and lead:
                p[2] += np.interp(p[1], [0, .098, .18, .33], [.062, .044, .103, 0])
                p[1] += .081 * t
            else:
                p[2] += t * (-.062 if z > 0 else -.079 if lead else .068)
    with f.at(*HORSE_HEAD):
        f.rings("browband", "gold", [(.034,.055,.059),(.047,.051,.053)], n=8, hide="ab")
        f.tube("noseband", "leather", [(0,-.009,.069),(0,-.009,.092)], [.050,.049], n=8, hide="ab")
        with f.both_sides():
            f.tube("cheekpiece","leather",[(.049,-.010,.082),(.063,-.003,0),(.048,.046,-.030)],
                   [.010]*3,n=4,hint=(1,0,0),hide="ab")
            f.stud("bit","gold",(.048,-.008,.080),(1,0,0),.018,.011)
            f.tube("rein","leather",[(.054,-.008,.08),(.103,-.145,.013),(.10,-.143,-.183),(.0,-.106,-.193)],
                   [.009]*4,n=4,hide="ab")
    # A pointed caparison on each flank.
    with f.both_sides():
        with f.at((.125,.423,-.170),turned(y=90,z=0) @ turned(x=-7)):
            for paint, inset in ((trim,0),("blue",.015)):
                w = .112-inset
                f.plate("housing",paint,[(-w,0),(w,0),(w,-.148+inset),(0,-.203+inset),(-w,-.148+inset)],
                        (0,0,inset*.35),(1,0,0),(0,1,0),.012)
            star(f,"gold","bronze",(0,-.092,.018),(0,0,1),4,.056,.020,.012,tall=1.28)
    f.loft("breastplate", [trim,"blue",trim], [[(x,y+.037,.042),(x,y+.02,.158),
          (.070,y,.234),(-.070,y,.234),(-x,y+.02,.158),(-x,y+.037,.042)]
          for y,x in ((.284,.126),(.3,.132),(.374,.132),(.39,.125))],"ab")
    sun(f,"gold","bronze",(0,.337,.235),(0,0,1),.067,heart="ivory")
    with in_saddle(f):
        f.rings("saddle","leather",[(.324,.162,.158),(.392,.133,.145),(.416,.112,.108)],n=8,hide="a")


def helmet(f):
    f.loft("helm", ["shadow","plate","plate","plate"], [
        skull_ring(y,w,z,b,.028,o) for y,w,z,b,o in (
        (-.078,.138,.134,.116,True),(.013,.15,.14,.144,True),
        (.073,.148,.133,.141,False),(.152,.116,.104,.11,False),(.207,.038,.04,.048,False))])
    with f.both_sides():
        f.plate("cheek","plate",[(-.042,.045),(.031,.046),(.05,-.09),(.017,-.134),(-.031,-.087)],
                (.122,0,.074),(.42,0,-1),(0,1,0),.023)
        f.stud("hinge","gold",(.17,.038,.038),(1,0,.18),.035,.016)
        for j in range(4):
            lock(f,"gold",[(.148,.033,.01),(.206,.075-j*.023,.018),
                (.267-j*.009,.166-j*.039,-.006),(.263-j*.011,.296-j*.062,-.042)],
                [.022,.041,.032,0],.63,out=(.25,.1,1),name="wing")
    f.tube("comb","gold",[(0,.153,.146),(0,.225,.02),(0,.186,-.117),(0,.066,-.184),(0,-.048,-.157)],
           [.016,.022,.016,.013,.012],n=5,hint=(0,1,-1))
    # Raised visor with a peaked gold edge and seven dark vents.
    def point(t,h,d=0):
        return (.181*t,.085-.055*abs(t)+h*(.119-.055*abs(t)),.212-.111*abs(t)**2.1-.026*h+d)
    f.loft("visor",["shadow","plate","gold"],[[point(t,h) for t in np.linspace(-1,1,9)] +
            [point(t,h,-.038) for t in [1,-1]] for h in (0,.12,.84,1)])
    for t in np.linspace(-.78,.78,7):
        ring = [point(t+a,h,.004) for a,h in ((-.057,.23),(.057,.23),(.057,.67),(0,.78),(-.057,.67))]
        f.loft("vent","dark",[[np.array(p)-(0,0,.005) for p in ring],ring],"a")
        name, colors, vertices, faces = f.parts.pop()
        f.parts.append((name, colors[-1:], vertices, faces[-1:]))


def paladin():
    f = Figure("mini_paladin",MATTE,PAINTS,source="tools/mini_mesh/build_paladin.py")
    mount(f,1,"gold")
    with in_saddle(f):
        riding_legs(f,"navy","plate","gold","plate","shadow")
        cuirass(f,"ivory","blue","gold",rows=((.386,.14,.11),(.46,.12,.1),(.575,.155,.122),(.632,.14,.102),(.68,.08,.07)))
        belt(f,"leather","gold")
        cloak(f,"blue","fold","gold","ivory",[(.695,.135,-.052,.018),(.548,.214,-.21,-.07),
              (.292,.269,-.355,-.166),(.252,.284,-.374,-.189)],wave=.022)
        cowl(f,"blue","fold")
        neck(f,"navy",high=.785)
        for s in (-1,1):
            pauldron(f,"plate","gold",s,size=1.15,lames=1)
            f.stud("clasp","gold",(.101*s,.63,.113),(.3*s,.2,1),.034,.02)
        hand = (-.31,.568,.16)
        axis = (-.22,1,.32)
        plated_arm(f,"navy","plate","gold","shadow",(-.266,.494,-.005),hand,-1,axis=axis,grip=1.29)
        with f.at(hand,aimed(axis,(.32,0,1))):
            sword(f,"steel","gold","leather",length=.55,wide=.052,thick=.022,span=.105,handle=.134,core="shadow")
        plated_arm(f,"navy","plate","gold","shadow",(.251,.51,-.016),(.257,.467,.156))
        with f.at(*shield(f,HEATER,"blue","gold","leather",(.27,.468,.187),(.57,.13,1),grow=1.42)):
            sun(f,"gold","bronze",(0,0,0),(0,0,1),.095,tall=1.41,heart="ivory")
        with f.at((0,.873,.031),turned(x=-15,y=-7),1.115):
            head(f,ears=False)
            plain_face(f,"iris","brow",open=.026,frown=.013,thick=.021,round=.016)
            mouth_line(f,"lip",[(-.032,-.083),(-.014,-.091),(.02,-.09),(.034,-.084)])
            with f.both_sides():
                lock(f,"hair",[(.07,0,-.11),(.08,-.077,-.121),(.057,-.144,-.105)],[.07,.068,0],.8)
            helmet(f)
    f.run()


if __name__ == "__main__":
    paladin()
