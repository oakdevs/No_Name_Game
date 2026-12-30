"""The Reaver's hanging hand and overlapping leather hip guards."""
from parts_orc import *


def loose_hand(F, wr):
    # Back of the hand faces out. Stagger the knuckles and turn the tips in.
    def field(p):
        q = p - wr
        d = bone(q, (-.013,.065,-.013), (.008,-.004,.003), .056, .048)
        d = join(d, ball(q, (.010,-.005,.004), (.041,.053,.071)), .015)
        thumb = chain(q, [(-.014,.008,.033), (-.043,-.018,.061),
                          (-.058,-.053,.071), (-.051,-.068,.076)],
                      [.031,.024,.020,.017], .008)
        d = join(d, thumb, .014)
        for i, reach in enumerate([.095,.113,.121,.104]):
            z = (i-1.5)*.036
            x = .029 - .006*i
            curl = .013 + .005*i
            f = chain(q, [(x,-.019,z), (x+.017,-.052,z+.002),
                          (x+.014-curl*.42,-reach+.017,z+.006),
                          (x-.010-curl,-reach+.004,z+.009)],
                      [.024,.020,.019,.017], .004)
            d = join(d, f, .004)
        return d
    P,N = field_mesh(field, wr-.152, wr+.13, .003, 2040)
    F.add("fingers", "hand", "Skin", P,N, np.full(P.shape[:2]+(2,),.004),
          crease(field,P,N,.005,.65),side="l")


def hip_leaves(F, s):
    # Belt flap stays put while the long leather panel yields to the thigh. Ease corners up into the hem.
    for top in (False,True):
        region = "hips" if top else "tasset"
        name = "flap_top" if top else "flap_low"
        u = np.linspace(0,1,13)
        grid = []
        for v in (0,.24,.55,.83,1):
            a = np.radians(33 + 114*u + 22*v*(1-2*u) if top else
                           22 + 101*u - 9*u*(1-v) - 10*u**4*np.sin(np.pi*v))
            y = .538 - (.076 if top else .206-.047*u)*v + .016*v**3*(2*u-1)**8
            w = .172 + (.054 if top else .054)*v + .012*np.sin(v*np.pi)
            z = .171 + (.039 if top else .028)*v
            grid.append(np.stack([s*w*np.sin(a)**(.55 if top else .84), y, z*np.cos(a)-.008],-1))
        G = np.array(grid)
        c = (0,.45,0)
        F.plate(name,region,G,"Leather",c,.012,("Leather","lbr",.012,.004),
                back=True,side=TAG[s])
        for u in (.14,.46,.83) if not top else (.12,.81):
            p,n = at(G,u,.65),at(surface_normals(G,c),u,.65)
            F.pyramid(name+"_stud",region,"Steel",p,n,.021,.024,.015,side=TAG[s])


def reaver_boot(F, s):
    """Boot built from the ground up. The vamp folds over the tongue of the steel cap."""
    tag = TAG[s]
    ankle = F.j("foot_" + tag)
    knee = F.j("shin_" + tag)
    ground = ankle * [1,0,1]
    turn = rot((0,1,0), s*4)

    def place(q):
        return ground + np.asarray(q) @ turn.T

    def shell(name, region, mat, rows, c, closed=True, shade=1., angle=55):
        P = outward(grid_tris(place(rows), wrap_u=closed),place(c))
        F.add(name,region,mat,P,corner_normals(P,angle),side=tag,col=shade)

    # Cross sections along the sole. The waist is lifted between heel and tread.
    rows = []
    for z,w,h in [(-.124,.001,0),(-.12,.059,0),(-.108,.082,0),(-.084,.090,0),
                  (-.043,.092,0),(-.039,.092,.020),(.002,.095,.020),(.008,.096,0),
                  (.069,.108,0),(.117,.107,0),(.145,.092,0),(.157,.063,0),(.162,.001,0)]:
        rows.append([(x*w,y,z) for x,y in [(-.94,h),(.94,h),(1,h+.005),(1,.038),
                                          (.95,.045),(-.95,.045),(-1,.038),(-1,h+.005)]])
    rows = [np.tile([0,.021,-.124],(8,1)),*rows,np.tile([0,.021,.162],(8,1))]
    shell("sole","foot","Iron",rows,(0,.024,0),angle=36,shade=.45)

    a = np.arange(20)*np.pi/10
    x,z = np.sin(a),np.cos(a)
    rows = []
    for y,w,r,f,fold in [(.034,.093,.114,.125,0),(.067,.092,.112,.121,0),
                         (.096,.087,.100,.092,0),(.113,.084,.092,.083,.004),
                         (.151,.081,.080,.074,.003),(.192,.085,.084,.080,0),
                         (.213,.085,.087,.088,0),(.239,.075,.079,.078,0)]:
        rows.append(np.stack([x*w,y+fold*np.sin(2*a+.3*s),
                              z*np.where(z>0,f,r)+.018*max(0,(y-.13)/.09)],-1))
    shell("upper","boot","Wood",rows,(0,.10,0),angle=66)

    a = np.linspace(-np.pi/2,np.pi/2,15)
    rows = []
    for d,w,h in [(.045,.094,.067),(.055,.101,.075),(.066,.101,.075),
                  (.092,.100,.074),(.122,.094,.067),(.144,.074,.053),
                  (.154,.043,.029),(.156,.001,.001)]:
        rows.append(np.stack([w*np.sin(a),.039+h*np.cos(a),d+np.cos(a)*.014*max(0,1-(d-.045)/.08)],-1))
    shell("toe_cap","foot","Steel",rows,(0,.036,.08),False,.70)
    for i in (-1,1):
        c = place((i*.057,.080,.137))
        n = unit(v3(i*.43,.60,.68)) @ turn.T
        F.add("toe_rivet","foot","Steel",*dome(c,n,.011,.010,9,2),side=tag)

    # The leather heel counter rises at the Achilles tendon.
    a = np.linspace(-1.43,1.43,13)
    rows = []
    for y,r in [(.038,1),(.062,1),(.089,.94),(.096,.88)]:
        rows.append(np.stack([.095*r*np.sin(a),.04+(y-.04)*np.cos(a*.94)**.52,
                              -.118*r*np.cos(a)],-1))
    shell("counter","boot","Leather",rows,(0,.06,0),False,.88)

    # A double return at the lip and a V cut just outside the shin.
    a = np.linspace(-np.pi,np.pi,29)[:-1]
    x,z = np.sin(a),np.cos(a)
    cut = np.maximum(0,1-np.abs(a-s*3*np.pi/14)/.216)
    rows = []
    for y,r in [(.235,.074),(.254,.089),(.262,.098),(.259,.106),(.248,.110),
                (.221,.114),(.187,.122),(.174,.125),(.166,.121),(.165,.108),(.171,.075)]:
        d = (y-ankle[1])/(knee[1]-ankle[1])
        k = np.clip((.224-y)/.05,0,1)
        # Ease in the folded edge above the moving toe cap and heel.
        end = np.clip((.282-y)/.060,0,1)
        rise = k*(.034*cut + .025*z**4) + .002*z
        depth = r*z*.96 - .008 - end*.026*z**3
        rows.append((knee-ankle)*[d,0,d] + np.stack([r*x,y+rise,depth],-1))
    shell("cuff","boot","Leather",rows,(0,.21,0),angle=68)


def axe_hand(F, wr, fa):
    """Use the original grip frame. Keep the palm clear of the shaft centreline."""
    basis = F.bones["weapon"][1]
    wrist = unit((-fa @ basis) * [1, .35, 1]) * .046
    scale = 1.22

    def field(p):
        q = (p - wr) @ basis
        palm = big_fist(q/scale, wrist, .022/scale) * scale
        # Four knuckles across the back of the grip.
        for i in range(4):
            y = (i-1.5)*.034
            ridge = bone(q,(-.064,y,-.002),(-.056,y,-.042+.004*abs(i-2)),.021,.022)
            palm = join(palm,ridge,.005)
        return common(palm, .0205 - np.hypot(q[...,0], q[...,2]), .002)

    P, N = field_mesh(field, wr-.123, wr+.134, .0036, 1650)
    F.add("fist", "hand", "Skin", P, N, np.full(P.shape[:2]+(2,), .004),
          crease(field, P, N, .0065, .75), side="r", ao=.9)

def breeches(F):
    # Gather each leg above the boot, narrowing inside the cuff and hip guard.
    def field(q):
        p = mirror(q)
        x,y,z = np.moveaxis(p,-1,0)
        seat = ball(p,(0,.499,-.012),(.145,.074,.130))
        h = [.21,.248,.262,.282,.302,.328,.352,.39,.46,.54]
        cx = np.interp(y,h,[.134,.125,.120,.113,.109,.106,.104,.101,.096,.084])
        w = np.interp(y,h,[.055,.078,.088,.103,.105,.101,.091,.080,.071,.067])
        depth = np.interp(y,h,[.055,.078,.084,.104,.113,.108,.102,.090,.075,.069])
        fold = .004*np.sin(164*y+18*x+np.sin(28*z))*np.exp(-((y-.31)/.054)**2)
        d = (np.hypot((x-cx)/w,(z-np.interp(y,[.35,.41],[.004,-.010]))/depth)-1)*.095 + fold
        d = common(d, np.maximum(.212-y,y-.52), .018)
        return join(d,seat,.022)
    P,N = field_mesh(field,(-.25,.19,-.18),(.25,.59,.18),.005,1520)
    for s in (1,-1):
        mask = (P.mean(1)[:,0]>0)==(s>0)
        F.add("trousers","leg","Dark",P[mask],N[mask],side=TAG[s])


def upper_arm(F, s, sh, el):
    # Round the exposed muscle below the leather, easing it back into the elbow.
    F.bare_arm(s, r=(.080,.059,.067,.057), tris=594,
               to=.581 if s < 0 else .855, muscle=.017)
    if not F.M.parts or F.M.parts[-1]["name"] != "arm":
        return
    arm = F.M.parts[-1]
    P = arm["P"]
    axis = unit(el-sh)
    h = ((P-sh) @ axis)[...,None]
    radial = P-sh-h*axis
    bulge = .013*np.exp(-((h-.110)/.029)**2) - .003*np.exp(-((h-.15)/.018)**2)
    # Leave the inside of the elbow free for the bracer in guard.
    P += unit(radial)*bulge*np.clip((.022-radial[...,2:])/.040,0,1)
    arm["N"] = corner_normals(P,78).astype(np.float32)


def drape(F):
    # Give the lower fold some shape memory. Apply the same falloff to the
    # cloth, the woven mark and the turned hem, including their back faces.
    for part in F.M.parts:
        if part["region"] == "dyn:tabard0":
            y = part["P"][...,1]
            part["share"] = 1 - .22*np.clip((.357-y)/.15,0,1)**1.5
