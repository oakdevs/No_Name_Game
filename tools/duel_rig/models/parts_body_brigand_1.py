"""River raider. Bind positions and the layered courses of fur under each shoulder guard."""
from kit import *
from parts_tufts import pelt_surface, tufts


def stance(table):
    table.update(skirt=dict(follow=.89), waist=.516)
    for key, point in dict(hip=(.131,.494,-.008), knee=(.144,.282,.028),
                           ankle=(.164,.106,.012), shoulder=(.244,.718,-.043),
                           elbow=(.349,.599,.002), hand=(.293,.455,.105)).items():
        table[key] = point
        table[key+'_r'] = (-point[0], *point[1:])
    # The pivot sits forward of the deltoid centre. This keeps the elbow
    # below the cap during forward elevation.
    table.update(shoulder=(.258,.694,.031), neck=(0,.806,.048), elbow_r=(-.338,.599,.007), hand_r=(-.261,.681,.237))


def seat_head(model):
    def place(p):
        return (p - [0,.81,0]) * .98 + [0,.814,.061]
    for part in model.parts:
        part['P'] = place(part['P']).astype(np.float32)
    for key, points in model.guides.items():
        model.guides[key] = place(points)
        if model.skeleton:
            model.skeleton['chains'][key][2] = model.guides[key].tolist()


def shoulder(M, fighter, studs, s, tag):
    mid = v3(.218*s,.718,-.033)
    keys = [(-22,(-.080,.112,.066),(-.053,-.009,.132)),
            (24,(-.016,.125,.055),(.080,-.005,.121)),
            (90,(.011,.136,0),(.127,.014,0)),
            (156,(-.016,.125,-.055),(.080,-.005,-.123)),
            (202,(-.080,.112,-.066),(-.053,-.009,-.132))]
    if s < 0:
        keys = [(360-a, tuple(np.array(p)*[-1,1,1]), tuple(np.array(q)*[-1,1,1])) for a,p,q in keys[::-1]]
    on = pelt_surface(keys,.045)
    tufts(fighter,'pad_fur',keys,((.69,.36,13),(.56,.31,12),(.02,.28,10)),
          w=.037,bulge=.045,lift=.009,seed=6+s,base=.99,region='chest',center=tuple(mid),
          side=tag,jitter=.09,lean=-54,steps=5,sides=5,thick=.42,point=3.8,hook=-1.40)
    # Turn the fleece under the guard, bridging the individual locks.
    a=np.linspace(keys[0][0]+6,keys[-1][0]-6,23)
    radial=unit(on(a,.94)*[1,0,1])
    roll=[]
    for v,r in ((.73,.008),(.81,.019),(.91,.021),(.99,.016),(1.035,.005),(1.04,-.010)):
        roll.append(mid+on(a,v)+radial*(r+.002*np.sin(np.radians(12*a)))[:,None])
    P=outward(grid_tris(np.array(roll)),mid)
    M.add('pad_roll','chest','Fur',P,corner_normals(P,80),
          np.full(P.shape[:2]+(2,),(.0625,.48)),side=tag)
    rows=[]
    for t in np.linspace(0,1,5):
        a=np.linspace(keys[0][0]+10+7*t,keys[-1][0]-10-7*t,17)
        v=.23+.50*t+.066*np.cos(np.radians(2*a))
        p=on(a,v)
        rows.append(mid+p+unit(p)*(.027+.004*np.sin(np.pi*t)))
    G=np.array(rows)
    M.add('pad_leather','chest','Leather',*sheet(G,.013,crease=55,center=mid),side=tag)
    edge=np.concatenate([G[0],G[1:-1,-1],G[-1,::-1],G[-2:0:-1,0]])
    M.add('pad_edge','chest','Leather',*sweep(edge,round_profile(5)*.004,unit(edge-mid),closed=True,crease=75),side=tag)
    for i in (2,8,14):
        p=G[2,i]
        n=unit(np.cross(G[2,i+1]-G[2,i-1],G[3,i]-G[1,i]))
        studs('pad_stud','chest',p,n if n@(p-mid)>0 else -n,.019,.013,side=tag)


def sash(M):
    a=np.linspace(0,2*np.pi,36,endpoint=False)
    rows=[]
    for i,(y,r) in enumerate(((.436,-.014),(.438,.004),(.448,.010),(.462,.014),(.475,.004),(.490,.013),(.501,.012),(.507,.003),(.508,-.015))):
        c=np.cos(a)
        rows.append(np.stack([(.210+r)*np.sin(a), y+.030-.041*c+.006*np.sin(2*a+i*.52),
                              .025+(.190+r+.002*np.maximum(-c,0))*c],-1))
    P=outward(grid_tris(np.array(rows),False,wrap_u=True),v3(0,.47,0))
    M.add('sash','hips','Red',P,corner_normals(P,70))


def fist_field(q, wrist, grip=0.020, full=False):
    """Four curled fingers and an opposing thumb. Fill the centre of the empty hand."""
    d = ball(q, (-0.037, -0.001, -0.004), (0.025, 0.061, 0.044))
    d = join(d, bone(q, wrist * 1.25, (-0.030, 0.0, -0.010), 0.047, 0.036), 0.022)
    if full:
        d = join(d, bone(q, (0, -0.036, 0), (0, 0.034, 0), 0.024), 0.004)
    fingers = None
    for y, r, back in ((0.0470, 0.0160, -40), (0.0157, 0.0166, -48), (-0.0157, 0.0162, -44), (-0.0460, 0.0146, -34)):
        a = np.radians(np.linspace(188, back, 8))
        ring = np.stack([np.cos(a) * (grip + 0.0125), np.full(8, y), np.sin(a) * (grip + 0.0165)], 1)
        ring[0] += v3(-0.010, 0, 0)
        g = chain(q, ring, r * np.array([1.0, 1.10, 1.08, 1.02, 1.0, 1.0, 0.96, 0.88]))
        fingers = g if fingers is None else join(fingers, g, 0.0018)
    d = join(d, fingers, 0.0030)
    thumb = chain(q, [v3(-0.034, 0.018, -0.036), v3(-0.012, 0.038, -0.053), v3(0.018, 0.047, -0.044), v3(.051, .041, -.016), v3(.060, .024, .012) if full else v3(.057,.032,.033)], [.0215, .023, .022, .020, .017], 0.006)
    return join(d, thumb, 0.0045)


def fit_panels(model):
    """Flare the lower course and recess the front roots inside the sash."""
    for part in model.parts:
        if part['name'].startswith(('back_panel','hip_')):
            x,y,z=np.moveaxis(part['P'],-1,0)
            y += .034*smoothstep(.325,.471,y)*smoothstep(.090,-.112,z)
        if part['name'].startswith('hip_low'):
            x, y, z = np.moveaxis(part['P'], -1, 0)
            z *= 1 + .095*smoothstep(.48,.35,y)
            z -= .026*smoothstep(.315,.392,y)*smoothstep(.48,.425,y)*smoothstep(.065,.170,z)
            x *= 1 + .04*smoothstep(.46,.35,y)


def armhole(model):
    """Roll the leading edge up and back to clear the raised arm."""
    for part in model.parts:
        if part['name'].startswith('pad_'):
            P = part['P']
            lead = smoothstep(-.08,.11,P[...,2])
            P[...,1] += .037*lead
            P[...,2] -= .018*lead


def trousers(M,s,tag):
    # Continuous puff from inside the boot to the underside of the skirt.
    a=np.linspace(0,2*np.pi,20,endpoint=False)
    rows=[]
    for y,x,w,z,d in [
        (.211,.154,.060,.007,.057),(.227,.152,.075,.008,.083),
        (.239,.151,.087,.008,.106),(.253,.149,.095,.008,.124),
        (.270,.146,.100,.009,.135),(.285,.142,.101,.006,.138),
        (.300,.139,.100,.002,.136),(.315,.136,.097,-.010,.122),
        (.332,.133,.090,-.013,.103),(.350,.130,.081,-.011,.080),
        (.373,.123,.067,-.004,.056),(.401,.116,.051,0,.036),
        (.436,.110,.040,0,.026)]:
        X=x+w*np.sin(a)
        Z=z+d*np.cos(a)
        Z-=.052*smoothstep(.132,.045,X)*smoothstep(.0,.085,Z)
        Z-=.023*smoothstep(.294,.329,y)*smoothstep(.398,.36,y)*smoothstep(.0,.061,Z)
        rows.append(np.stack([s*X,y+.004*np.sin(a)*np.cos(2*a),Z],-1))
    P=outward(grid_tris(np.array(rows),False,wrap_u=True),v3(.14*s,.32,.01))
    M.add('trousers','leg','Trousers',P,corner_normals(P,75),side=tag)
