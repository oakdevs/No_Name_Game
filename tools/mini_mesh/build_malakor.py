"""Malakor, calling violet fire into his left hand."""
from kit import *

paints = {
    "void": ("Skin", "#16101e"), "facet": ("Skin", "#43314d"),
    "bone": ("Skin", "#dfcbd1"), "joint": ("Skin", "#aa8ba4"),
    "snow": ("Hair", "#fff3ec"), "ash": ("Hair", "#d3bfd5"),
    "night": ("Cloth", "#241330"), "shade": ("Cloth", "#391c50"),
    "plum": ("Cloth", "#52256e"), "fold": ("Cloth", "#673583"),
    "hem": ("Cloth", "#c356d9"), "boot": ("Cloth", "#413047"),
    "silver": ("Metal", "#ebd6e0"), "iron": ("Metal", "#ac8eb2"),
    "amethyst": ("Fire", "#ac34f1"), "lilac": ("Fire", "#e877ff"),
}
f = Figure("mini_malakor", {**MATTE, "Fire": ("#9b16df", 0, .4, .42),
           "Spark": ("#ffe1ff", 0, .4, .8)}, paints, max_height=1.10,
           source="tools/mini_mesh/build_malakor.py")

# Boots and split coat
feet(f, "boot", "night", x=.123, z=.043, wide=.079, long=.110, top=.14)
with f.both_sides():
    f.rings("boot welt","iron",[(.062,.076,.098,.123,.038),(.074,.074,.095,.123,.036)],n=8,square=.75,hide="ab")
    f.rings("leg", ["boot","iron","night"], [(.085,.06,.064,.12,0),(.148,.074,.076,.12,0),
            (.16,.077,.079,.12,0),(.25,.085,.087,.10,0)], n=7, hide="ab")
f.rings("coat", lambda b,i: ("hem" if b==0 else "plum" if i%2 else "shade") if i!=3 else "night", [
    (.192,.239,.176),(.214,.232,.172),(.356,.166,.134),(.467,.118,.103),
    (.586,.157,.123),(.663,.134,.099),(.70,.084,.075)], n=16, fold=[.06,.06,.03,0,0,0,0],hide="b")
cloak(f,"plum","shade","hem","night",[(.65,.16,-.10,.006),(.47,.20,-.161,-.068),
      (.20,.277,-.245,-.105),(.172,.281,-.254,-.107)], folds=6,wave=.026,edge=.065)
tabard(f,"night","iron",.459,.183,.052,1.47,.052,(.108,.182),.009)
star(f,"silver","iron",(0,.27,.178),(0,.27,1),2,.046,.027,.012)
star(f,"plum","shade",(0,.27,.185),(0,.27,1),2,.027,.014,.007)
with f.both_sides():
    stripe(f,"hem",[(.117,.212,.008),(.086,.356,.007),(.059,.456,.006)],"coat",lift=.008)
    for y in (.36,.403,.51,.55,.59):
        stripe(f,"silver",[(0,y,.01),(.046,y+.026,.007)],"coat",lift=.009)
    strap(f,"boot",(.02,.464),(.135,.377),"coat",.016)
belt(f,"boot","silver",y=.46,rx=.139,rz=.127,high=.061)
with f.both_sides():
    stripe(f,"fold",[(.085,.187,.01),(.062,.32,.009),(.05,.471,.008)],"cloak",back=True,lift=.008)
    stripe(f,"iron",[(.134,.222,.012),(.114,.25,.005),(.105,.308,.002)],"coat",lift=.012)
neck(f,"night")
# Hooded shoulder mantle
drape(f,"mantle",["hem","plum","shade","fold","plum"],[
    (.57,.524,.414,.267,.146,.213),(.586,.545,.437,.263,.145,.211),
    (.615,.60,.516,.218,.144,.195),(.606,.635,.553,.226,.155,.193),
    (.64,.671,.605,.214,.15,.184),(.705,.712,.711,.135,.12,.122)],n=16)
def setting(y,z,w,h,slope,depth):
    f.plate("bezel","iron",[(0,h),(w,0),(0,-h),(-w,0)],
            np.array((0,y,z))-depth*unit((0,slope,1)),(1,0,0),(0,1,-slope),depth,hide="")

setting(.596,.155,.068,.058,.18,.05)
setting(.596,.171,.051,.044,.18,.017)
star(f,"silver","iron",(0,.596,.155),(0,.18,1),2,.058,.068,.018)
star(f,"night","shade",(0,.596,.171),(0,.18,1),2,.044,.051,.013)
f.stud("brooch","amethyst",(0,.597,.182),(0,.18,1),.029,.019,8)

def sleeve(s, elbow, wrist, hand):
    e,w,h=map(np.array,(elbow,wrist,hand))
    arm(f,"shade",[(s*.144,.607,0),e,e+(w-e)*.32],[.072,.067,.059])
    bell_sleeve(f,"plum","hem",e,w,.067,.082,.094,"night")
    f.tube("cuff",["night","iron","bone"],[w+(h-w)*t for t in (-.6,.14,.32,.95)],
           [.042,.04,.041,.026],n=7,hint=(1,0,0),hide="ab")

sleeve(-1,(-.221,.446,-.007),(-.256,.385,.099),(-.27,.34,.15))
sleeve(1,(.23,.436,.006),(.268,.469,.182),(.29,.502,.265))

# Open skeletal hands. Bend the phalanges in the local palm frame.
def bones(at,reach,up,s):
    with f.at(at,np.column_stack(frame(reach,up))):
        f.rings("palm","bone",[(-.018,.036,.04),(0,.046,.048),(.015,.033,.038)],n=6)
        for i in range(4):
            x=(i-1.5)*.022
            d=.013*abs(i-1.4)
            f.tube("finger",["bone","joint","bone","bone"],
                  [(x,0,.019),(x*1.27,.008,.068-d),(x*1.27,.014,.074-d),
                   (x*1.29,.043,.094-d),(x*1.14,.073,.083-d)],
                  [.012,.012,.01,.011,0],n=5,hint=(1,0,0),hide="a")
        f.tube("thumb","bone",[(s*.024,0,-.022),(s*.057,.025,-.012),(s*.071,.055,.013),(s*.068,.073,.027)],
              [.017,.014,.011,0],n=5,hint=(0,0,1),hide="a")
bones((.29,.502,.265),(.12,.1,1),(0,1,0),1)
bones((-.27,.334,.151),(-.20,-1,.32),(1,0,0),-1)

# Twisting tongues around a bright core
with f.at((.295,.546,.295)):
    for i in range(4):
        with f.at(turn=turned(y=i*90)):
            h=(.16,.193,.15,.176)[i]
            f.tube("flame",["amethyst","amethyst","lilac","amethyst","amethyst"],
                 [(0,0,0),(.022,.036,.036),(-.012,.069,.069),(-.026,h*.62,.077),(.008,h*.85,.072),(-.011,h,.054)],
                 [.018,.045,.032,.022,.012,0],n=5,hint=(0,0,1))
    f.rings("blaze",["lilac","lilac","amethyst","lilac"],
            [(.005,.026,.026),(.065,.071,.071),(.127,.045,.044,.023,0),
             (.192,.021,.021,-.022,0),(.257,0,0,.016,0)],n=7)
    lock(f,"Spark",[(0,.018,.044),(.006,.055,.089),(-.011,.088,.102),(.014,.134,.041)],[.01,.022,.014,0],.5,out=(0,0,1))

with f.at((0,.807,.026),turned(x=-10,y=5),.96):
    # A deep, angular opening with a bent peak trailing behind the head
    outline=[(0,.163),(.088,.105),(.134,.035),(.173,-.066),(.142,-.13),(.088,-.177),
             (0,-.189),(-.088,-.177),(-.142,-.13),(-.173,-.066),(-.134,.035),(-.088,.105)]
    def hood_ring(z,w,t,b):
        ring=[]
        for x,y in outline:
            rise=max(y/.163,0)**2 if z<.1 else 0
            ring.append((x*w*(1-.39*rise),y*(t if y>0 else b),z+.025*(1-abs(x)/.173)-rise*(.145 if z<-.18 else .082)))
        return ring
    f.loft("hood",lambda b,i: "night" if b==0 else "hem" if b<3 else "fold" if i in (0,2,9) else "shade" if i in (3,6,10) else "plum",[
        hood_ring(.051,.87,.94,.86),hood_ring(.146,1,1,1),hood_ring(.15,1.105,1.13,1.08),
        hood_ring(.123,1.17,1.18,1.12),hood_ring(.004,1.29,1.56,1.11),
        hood_ring(-.126,1.22,1.88,1.03),hood_ring(-.202,.83,2.13,.76),
        [(x*.37,.053+y*.65,-.257) for x,y in outline]],"a")
    setting(.161,.18,.026,.038,.25,.022)
    star(f,"lilac","amethyst",(0,.161,.18),(0,.25,1),2,.038,.026,.019)
    head(f,"void",False)
    with f.both_sides():
        f.decal("eye","amethyst",[(.017,-.004),(.049,-.026),(.078,-.02),(.094,.01)],"head",.007)
        f.decal("glow","Spark",oval(.056,-.01,.012,.009),"head",.009)
        lock(f,"snow",[(.012,.013,.146),(.060,.04,.145),(.116,.062,.116)],
             [.004,.014,0],.62,out=(0,0,1))
        f.decal("cheek","facet",[(.089,-.021),(.126,.006),(.093,-.083)],"head",.006)
    spike_nose(f,"facet","void",.044,.053,.021)
    mouth_line(f,"facet",[(-.034,-.09),(0,-.082),(.034,-.09)],.005)
    whiskers(f,"snow",0,.077,.035,.015,-.062)
    beard(f,"snow","ash",[(-.108,.066,.138,.07),(-.147,.071,.168,.103),(-.191,.036,.185,.13)])
    for x,y,z in [(-.182,-.182,.176),(-.152,-.233,.198),(-.091,-.275,.211),(.029,-.207,.183)]:
        lock(f,"snow",[(.012,-.12,.134),(.014+x*.16,-.167,.169),(x*.60,-.197,z), (x,y,z+.012)],
             [.029,.04,.024,0],.57,out=(0,0,1))
f.run()
