"""Riding clothes. Coordinates in metres, +Z forward."""
import numpy as np
from parts import TAG, smoothstep


def mantle(F):
    # Across each half, from the spine to the leading border. The centre
    # of the hem bridges the tail while the two deep folds flank it.
    u = np.linspace(-1, 1, 33)
    t = abs(u)
    a = 1.55*u
    grid, tone = [], []
    for j, (height, width, rear, front) in enumerate([
            (.823,.149,.124,.013), (.782,.192,.148,.044),
            (.720,.210,.181,.069), (.650,.229,.191,.084),
            (.594,.249,.211,.087), (.535,.270,.248,.071),
            (.467,.296,.284,.050), (.392,.317,.319,.044),
            (.317,.336,.350,.047), (.232,.355,.378,.055),
            (.143,.365,.390,.063)]):
        v = j/10
        phase = (u*3.24+.075*np.sin(7*u-2*v)+.04*v)*np.pi
        ridge = np.sqrt(.015+np.cos(phase)**2)
        fold = (.009+.022*v)*(ridge-.61)
        x = (width + fold)*np.sin(a)
        y = height + .002*v*(ridge-.6)
        depth = front+(rear-front+fold)*np.cos(a)**.93
        if j >= 6:
            # Stations on the saddle arch, then the return towards the leg.
            knots = [0,.125,.25,.375,.5,.625,.75,.875,1]
            h, d, w = [
                ([467]*9,[282,278,269,252,226,191,150,100,55],[0,55,107,157,203,241,270,288,296]),
                ([422,418,401,391,392,395,401,405,408],[305,304,301,288,263,225,177,118,55],[0,55,111,164,213,255,289,309,317]),
                ([403,398,363,331,317,322,335,348,355],[312,312,323,332,323,294,224,143,56],[0,57,116,175,226,273,314,332,336]),
                ([390,381,327,259,230,236,256,278,292],[310,316,337,366,368,336,257,157,60],[0,57,119,183,234,289,334,349,355]),
                ([376,362,296,212,163,166,195,223,251],[309,315,340,385,396,361,273,166,67],[0,60,125,192,242,302,350,364,365])
            ][j-6]
            y = np.interp(t,knots,h)*.001
            depth = np.interp(t,knots,d)*.001 + fold*np.cos(a)
            x = np.interp(t,knots,w)*.001*np.sign(u)+fold*np.sin(a)
        # Raise the saddle opening where the right chain fans out.
        y += .048*smoothstep(.32,.82,v)*(1-smoothstep(.23,.47,t))
        # Leave a channel inside the lance arm in the bind pose.
        x += np.maximum(0,-np.sin(a))**2 * max(0,width-.222)
        grid.append(np.stack([x,y,-depth],-1))
        tone.append(.26+.74*ridge)
    F.cloth_on_chain("cape","Cloak",np.array(grid),
                     np.broadcast_to(smoothstep(.16,.54,np.linspace(0,1,len(grid)))[:,None],(len(grid),len(u))),
                     .007,("Gold","blr",.030,.004),tone=np.array(tone))


def skirts(F, s):
    # Open at the saddle. Stop below the hip crease so that a raised
    # knee carries the whole plate instead of folding its lip in half.
    side = TAG[s]
    hip, knee = F.j("thigh_" + side), F.j("shin_" + side)
    a = np.radians(np.linspace(-6, 114, 17))
    grid = []
    for y, w, d, drop in [(.541, .072, .082, .012),
                          (.512, .076, .084, .010),
                          (.486, .077, .082, .012),
                          (.466, .078, .081, .021),
                          (.450, .078, .080, .027)]:
        h = y - drop * np.cos(a - .56)
        c = hip + (knee - hip) * (hip[1] - h[:, None]) / (hip[1] - knee[1])
        grid.append(c + np.stack([s*w*np.sin(a), 0*a, d*np.cos(a)], -1))
    F.plate("cuisses", "thigh", grid, "Steel", hip, .006,
            trim=("Gold", "b", .019, .005), side=side, back=True)
    lip = np.array(grid[:3])
    lip += np.stack([s*.008*np.sin(a), 0*a, .008*np.cos(a)], -1)
    lip[-1,:,1] += .009*np.cos(a-.32)
    F.plate("hip_flap", "thigh", lip, "Shirt", hip, .006,
            trim=("Gold", "b", .011, .004), side=side)


def lance_hand(F):
    """Fit the inner glove to the original shaft in the weapon frame."""
    from surfaces import closed_fist, field_mesh, carve, unit

    center, frame = F.bones["weapon"]
    forearm = F.forearm_frame(-1)[2]
    wrist = unit((-forearm @ frame) * [.6, .45, 1]) * .052
    scale = 1.28

    def glove(p):
        local = (p - center) @ frame
        d, seams = closed_fist(local / scale, wrist, .0155 / scale)
        bore = np.hypot(local[..., 0], local[..., 2]) - .0157
        return carve(d * scale, bore, .002), seams

    P, N = field_mesh(lambda p: glove(p)[0], center - .092, center + .092, .0024, 1240)
    tone = 1 - glove(P)[1][..., None] * [.34, .48, .52]
    F.add("fist", "hand", "Glove", P, N, col=tone, side="r", ao=.9)


def riding_greave(F, s):
    # Crest turned over the outside of the kneecap, visible in profile.
    side = TAG[s]
    knee, ankle = F.j("shin_" + side), F.j("foot_" + side)
    a = np.linspace(0, 2*np.pi, 24, endpoint=False)
    angle = np.abs(np.angle(np.exp(1j*(a-s*np.pi/4))))
    edge = knee[1] - .025 + .066*np.maximum(0, 1-angle/1.14) + .012*np.cos(a)
    grid = []
    for t, r in zip(np.linspace(0,1,8), (.064,.064,.066,.068,.064,.060,.056,.059)):
        y = edge*(1-t) + (ankle[1]+.019)*t
        c = ankle + (knee-ankle)*((y-ankle[1])/(knee[1]-ankle[1]))[:,None]
        grid.append(c+np.stack([np.sin(a)*r,0*a,np.cos(a)*(r+.005)],-1))
    F.tube("greave","shin","Steel",np.array(grid),45,2,
           [(0,"Gold",.024,.005),(-1,"Gold",.024,.005)],side=side)
