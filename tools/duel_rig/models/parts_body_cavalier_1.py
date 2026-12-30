"""Fitted riding harness. Dimensions in metres, forward +Z."""
from parts import *


def hip_plates(F, s):
    # Blend the upper edges into the pelvis and roll the top
    # back into the belt instead of stretching across the saddle.
    u = np.linspace(0, 1, 11)
    a = np.radians(-17 + 214*u)
    for name, high, end, extra in [
        ("skirt", .547, .441, .000),
        ("tasset", .578, .471, .006),
        ("fauld", .614, .537, .012),
    ]:
        G = []
        for v in np.linspace(0, 1, 5):
            y = high + v*(end - high + .015*np.cos(u*np.pi) - .012*np.sin(u*np.pi))
            # The middle leaf must reach behind the upper rim all the
            # way to the tabard, including at the front of the bent hip.
            if name == "skirt":
                y -= .016*(1-v)*np.maximum(0,np.cos(a))**2
            k = smoothstep(.597, .483, y)
            radius = .041 + .030*k + extra - .011*smoothstep(.574,.615,y)
            x = .072+.013*k+radius*np.sin(a)
            z = (.078+.009*k+extra)*np.cos(a)+.005
            G.append(np.stack([x*s,y,z],1))
        trim = None if not extra else ("Gold","lb",.0075,.004)
        F.plate(name,"tasset",G,"Steel",(.078*s,.53,0),.005,trim,
                [(0.14,.52,.008)] if extra else [],side=TAG[s])


def seat_flap(F):
    u = np.linspace(-1,1,7)
    G = []
    for y,z,w in [(.601,-.098,.042),(.552,-.092,.048),(.490,-.105,.044),(.441,-.116,.042)]:
        G.append(np.stack([w*u, y+.009*u**2, z+.009*u**2+.002*np.cos(6*u)],1))
    F.plate("seat_flap","robe",G,"Enamel",(0,.52,0),.005,
            ("Gold","lbr",.013,.003),back=True)


def calf(F,s):
    tag = TAG[s]
    knee, ankle = F.j("shin_"+tag), F.j("foot_"+tag)
    a = np.linspace(-np.pi,np.pi,20,endpoint=False)
    d = np.maximum(0,1-np.abs(a)/1.43)
    # Radius across, sagittal depth, rearwards displacement. The muscle
    # peaks in the upper third and narrows into the Achilles tendon.
    rings = []
    for y,w,r,dz,notch,turn in [
        (.322,.055,.061, .002,.066,0),
        (.300,.060,.066,-.003,.055,0),
        (.272,.061,.068,-.006,.039,0),
        (.249,.058,.063,-.008,.022,0),
        (.216,.049,.053,-.006,.007,0),
        (.182,.045,.048,-.004,0,.003),
        (.154,.048,.056,-.006,0,.008),
        (.125,.057,.069,-.006,0,.013)]:
        h = y - notch*d + turn*np.cos(a)
        c = ankle + (knee-ankle)*((h-ankle[1])/(knee[1]-ankle[1]))[:,None]
        rings.append(np.stack([c[:,0]+w*np.sin(a),h,c[:,2]+dz+r*np.cos(a)],1))
    F.tube("greave","shin","Steel",rings,55,2,[(0,"Gold",.018,.006),(-1,"Gold",.017,.006)],side=tag)


def lower_body(F):
    seat_flap(F)
    F.trousers("Shirt",hip_r=(.093,.052,.060),r=(.030,.050,.045,.026),
               puff=.001,folds=.002,tris=1070,to=.34)
    for s in (1,-1):
        hip_plates(F,s)
        calf(F,s)
        poleyn(F,s)
        F.boot(s,(1.17,1.17,1.065),turn=7,shift=.005,shaft=-.016,tris=420,toe=None)
        sabaton(F,s)
    F.tabard(.599,.445,half=(.044,.054),point=.026,
             z=([.40,.49,.55,.60],[.130,.121,.109,.102]),mat="Enamel",nv=7)


def poleyn(F,s):
    t = TAG[s]
    c = F.j("shin_"+t)
    a = np.linspace(-1,1,13)
    # The side wings turn around the knee. The crown and point share
    # a broken central ridge with the two facets of the shield.
    G = []
    for y, slope, depth, w in [(.052,-.050,.048,.063),(.038,-.037,.063,.065),
                               (.0,-.003,.075,.064),(-.035,.026,.065,.059),
                               (-.074,.053,.055,.051)]:
        G.append(c + np.stack([w*np.sin(a*1.36), y+slope*abs(a),
                               .009+(depth-.009)*np.cos(a*1.51)],1))
    F.plate("knee_cap","kneecap",G,"Steel",c,.008,("Gold","ltr",.011,.005),side=t,crease=24)


def sabaton(F,s):
    # Horizontal sections of a rounded shell from welt to instep.
    tag = TAG[s]
    origin = F.j("foot_"+tag)*[1,0,1]+[0,0,.005]
    a = np.linspace(-np.pi/2,np.pi/2,15)
    rows = []
    for t in np.linspace(0,1.567,9):
        r = np.cos(t)
        rows.append(np.stack([.077*r*np.sin(a),np.full_like(a,.037+.073*np.sin(t)),
                              .043+.109*r*np.cos(a)],1))
    turn = rot((0,1,0),7*s)
    G = np.array(rows)@turn.T+origin
    P = outward(grid_tris(G),origin+[0,.036,.048])
    local = (P-origin)@turn - [0,.037,.043]
    N = unit(local / np.square([.077,.073,.109]))@turn.T
    F.add("toe_cap","foot","Steel",P,N,side=tag)

    # Turn the rear seam into the vamp, including the sides at the sole.
    seam = np.concatenate([G[:,0],G[::-1,-1]])
    inside = origin + (((seam-origin)@turn)*[.68,.82,1]-[0,0,.012])@turn.T
    P = outward(grid_tris(np.stack([seam,inside])),origin+[0,.038,.094])
    F.add("toe_return","foot","Steel",P,corner_normals(P,55),side=tag)
